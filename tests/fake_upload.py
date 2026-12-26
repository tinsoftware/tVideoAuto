#!/usr/bin/env python3
"""Máy chủ giả cho kiểm thử đăng video (tests/uptest.lpr): Vimeo (tus), Dailymotion (partner API), PeerTube, Telegram Bot API,
Facebook Graph API (/fb: đổi mã dài hạn, /me/accounts, video tải theo phần, Reels + /rupload), Instagram Reels (/fb/<ig>/media,
/igup, media_publish), TikTok Content Posting API (/tk: mã, hộp thư / đăng thẳng, PUT theo Content-Range, trạng thái).
Không phải bản sao API thật – chỉ đủ để kiểm tra app gửi đúng trình tự. Ghi các yêu cầu vào <log>.jsonl.
Cách chạy: fake_upload.py <cổng> <log>"""
import json, sys, re
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT = int(sys.argv[1])
LOG = sys.argv[2]
BASE = f"http://127.0.0.1:{PORT}"
TUS = {}   # id -> số byte đã nhận
IGPOLL = {"n": 0}   # lần hỏi trạng thái vùng chứa Instagram
FB = {}    # phiên tải video Facebook: số byte đã nhận
FB_CHUNK = 16384   # nhỏ để file thử đi qua nhiều phần


def field(t, name):
    m = re.search(r'name="%s"\r\n\r\n([^\r]*)' % re.escape(name), t)
    return m.group(1) if m else None


def log(**kw):
    with open(LOG, "a") as f:
        f.write(json.dumps(kw) + "\n")


class H(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def body(self):
        n = int(self.headers.get("Content-Length") or 0)
        return self.rfile.read(n) if n else b""

    def send(self, code, obj=None, headers=None):
        data = b"" if obj is None else json.dumps(obj).encode()
        self.send_response(code)
        for k, v in (headers or {}).items():
            self.send_header(k, v)
        if obj is not None:
            self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        if data:
            self.wfile.write(data)

    def auth(self):
        return self.headers.get("Authorization", "")

    def do_GET(self):
        p = self.path
        if p == "/vimeo/me":
            if self.auth().lower() != "bearer vtok":
                return self.send(401, {"error": "bad token"})
            return self.send(200, {"name": "Vimeo Mẫu"})
        if p == "/dm/rest/file/upload":
            return self.send(200, {"upload_url": BASE + "/dmup", "progress_url": BASE + "/x"})
        if p == "/api/v1/oauth-clients/local":
            return self.send(200, {"client_id": "cid", "client_secret": "csec"})
        if p == "/api/v1/users/me":
            if self.auth() != "Bearer pt-at":
                return self.send(401, {"detail": "no"})
            return self.send(200, {"username": "nguoidung", "videoChannels": [{"id": 7}]})
        if p.startswith("/fb/me/accounts"):
            if self.auth() != "OAuth fb-long":
                return self.send(400, {"error": {"message": "Invalid OAuth access token", "code": 190}})
            pages = [{"id": "555", "name": "Page Mẫu", "access_token": "fb-page"},
                     {"id": "556", "name": "Page Khác", "access_token": "fb-page2"}]
            if "instagram_business_account" in p:
                pages[0]["instagram_business_account"] = {"id": "1789", "username": "mau.ig"}
            return self.send(200, {"data": pages})
        if p.startswith("/fb/c1?"):
            IGPOLL["n"] += 1
            return self.send(200, {"status_code": "IN_PROGRESS" if IGPOLL["n"] < 2 else "FINISHED", "id": "c1"})
        if p.startswith("/fb/m5?"):
            return self.send(200, {"permalink": "https://www.instagram.com/reel/ABC/", "id": "m5"})
        if p.startswith("/tk/v2/user/info/"):
            if self.auth() != "Bearer tk-at":
                return self.send(401, {"error": {"code": "access_token_invalid", "message": "bad"}})
            return self.send(200, {"data": {"user": {"display_name": "TikTok Mẫu"}}, "error": {"code": "ok"}})
        self.send(404, {"error": "not found " + p})

    def do_HEAD(self):
        m = re.match(r"/tus/(\w+)", self.path)
        if m:
            return self.send(200, None, {"Upload-Offset": str(TUS.get(m.group(1), 0)), "Tus-Resumable": "1.0.0"})
        self.send(404)

    def do_PATCH(self):
        m = re.match(r"/tus/(\w+)", self.path)
        b = self.body()
        if not m:
            return self.send(404)
        off = int(self.headers.get("Upload-Offset", "-1"))
        if off != TUS.get(m.group(1), 0) or self.headers.get("Content-Type") != "application/offset+octet-stream":
            return self.send(409, {"error": "offset"})
        TUS[m.group(1)] = off + len(b)
        log(svc="vimeo", step="patch", bytes=len(b))
        self.send(204, None, {"Upload-Offset": str(TUS[m.group(1)]), "Tus-Resumable": "1.0.0"})

    def do_PUT(self):
        b = self.body()
        if self.path == "/vimeo/videos/123/tags":
            log(svc="vimeo", step="tags", tags=[t["name"] for t in json.loads(b)])
            return self.send(200, [])
        if self.path == "/vpic/9":
            log(svc="vimeo", step="picture", jpeg=b[:2] == b"\xff\xd8", ctype=self.headers.get("Content-Type"))
            return self.send(200, {})
        if self.path == "/tkup/p1":
            rng = self.headers.get("Content-Range", "")
            m = re.match(r"bytes (\d+)-(\d+)/(\d+)", rng)
            ok = bool(m) and int(m.group(2)) - int(m.group(1)) + 1 == len(b) and self.headers.get("Content-Type") == "video/mp4"
            log(svc="tiktok", step="put", ok=ok, range=rng)
            return self.send(201 if ok else 400, {})
        self.send(404)

    def do_POST(self):
        p = self.path
        b = self.body()
        if p == "/vimeo/me/videos":
            j = json.loads(b)
            if self.auth().lower() != "bearer vtok" or j["upload"]["approach"] != "tus":
                return self.send(400, {"error": "bad"})
            TUS["v1"] = 0
            log(svc="vimeo", step="create", name=j["name"], desc=j.get("description", ""), view=j["privacy"]["view"], size=j["upload"]["size"])
            return self.send(201, {"uri": "/videos/123", "link": "https://vimeo.com/123",
                                   "upload": {"approach": "tus", "upload_link": BASE + "/tus/v1"}})
        if p == "/vimeo/videos/123/pictures":
            ok = self.auth().lower() == "bearer vtok" and json.loads(b or b"{}").get("active") is True
            log(svc="vimeo", step="pictures", ok=ok)
            return self.send(201 if ok else 400, {"uri": "/videos/123/pictures/9", "link": BASE + "/vpic/9", "active": True})
        if p == "/fb/v99/thumbnails":
            t = b.decode("latin-1")
            log(svc="facebook", step="thumb", ok=self.auth() == "OAuth fb-page" and "\xff\xd8" in t,
                preferred=field(t, "is_preferred"))
            return self.send(200, {"success": True})
        if p == "/dm/oauth/v1/token":
            f = b.decode()
            if "client_id=dkey" not in f or "client_secret=dsec" not in f or "grant_type=client_credentials" not in f:
                return self.send(400, {"error": "invalid_client", "error_description": "bad key"})
            return self.send(200, {"access_token": "dm-at", "expires_in": 36000})
        if p == "/dmup":
            log(svc="dailymotion", step="file", bytes=len(b))
            return self.send(200, {"url": "https://upload.example/abc.mp4"})
        if p == "/dm/rest/user/x1chan/videos":
            if self.auth() != "Bearer dm-at":
                return self.send(401, {"error": {"message": "no"}})
            t = b.decode(errors="replace")
            log(svc="dailymotion", step="create", private="name=\"private\"\r\n\r\ntrue" in t,
                published="name=\"published\"\r\n\r\ntrue" in t, has_url="upload.example" in t)
            return self.send(200, {"id": "x9abc"})
        if p == "/api/v1/users/token":
            f = b.decode()
            if "grant_type=password" in f and "username=nguoidung" in f and "password=matkhau" in f:
                return self.send(200, {"access_token": "pt-at", "refresh_token": "pt-rt1"})
            if "grant_type=refresh_token" in f and "refresh_token=pt-rt" in f:
                return self.send(200, {"access_token": "pt-at", "refresh_token": "pt-rt2"})
            return self.send(400, {"detail": "bad login"})
        if p == "/api/v1/videos/upload":
            if self.auth() != "Bearer pt-at":
                return self.send(401, {"detail": "no"})
            t = b.decode(errors="replace")
            log(svc="peertube", step="upload", channel="name=\"channelId\"\r\n\r\n7" in t,
                privacy3="name=\"privacy\"\r\n\r\n3" in t, bytes=len(b),
                thumb='name="thumbnailfile"' in t and 'name="previewfile"' in t)
            return self.send(200, {"video": {"id": 5, "uuid": "u-u-i-d", "shortUUID": "abc123"}})
        if p == "/fb/oauth/access_token":
            f = b.decode()
            if "grant_type=fb_exchange_token" in f and "client_id=fbapp" in f and "client_secret=fbsec" in f \
                    and "fb_exchange_token=fb-short" in f:
                return self.send(200, {"access_token": "fb-long", "token_type": "bearer"})
            return self.send(400, {"error": {"message": "Error validating client secret.", "code": 1}})
        if p == "/fb/555/videos":
            if self.auth() != "OAuth fb-page":
                return self.send(400, {"error": {"message": "Invalid OAuth access token", "code": 190}})
            t = b.decode("latin-1")
            ph = field(t, "upload_phase")
            if ph == "start":
                size = int(field(t, "file_size"))
                FB["s1"] = {"size": size, "got": 0}
                log(svc="facebook", step="start", size=size)
                return self.send(200, {"upload_session_id": "s1", "video_id": "v99", "start_offset": "0",
                                       "end_offset": str(min(FB_CHUNK, size))})
            if ph == "transfer":
                s = FB[field(t, "upload_session_id")]
                st = int(field(t, "start_offset"))
                if st != s["got"]:
                    return self.send(400, {"error": {"message": "bad offset", "code": 6000}})
                n = min(FB_CHUNK, s["size"] - st)
                s["got"] = st + n
                log(svc="facebook", step="transfer", start=st)
                return self.send(200, {"start_offset": str(s["got"]), "end_offset": str(min(s["got"] + FB_CHUNK, s["size"]))})
            if ph == "finish":
                s = FB[field(t, "upload_session_id")]
                log(svc="facebook", step="finish", complete=s["got"] == s["size"], published=field(t, "published"),
                    title=field(t, "title"))
                return self.send(200, {"success": s["got"] == s["size"]})
        if p == "/fb/555/video_reels":
            if self.auth() != "OAuth fb-page":
                return self.send(400, {"error": {"message": "Invalid OAuth access token", "code": 190}})
            t = b.decode("latin-1")
            ph = field(t, "upload_phase")
            if ph == "start":
                return self.send(200, {"video_id": "r77", "upload_url": BASE + "/rupload/r77"})
            if ph == "finish":
                log(svc="facebook", step="reel-finish", state=field(t, "video_state"), video=field(t, "video_id"))
                return self.send(200, {"success": True})
        if p == "/rupload/r77":
            ok = self.auth() == "OAuth fb-page" and self.headers.get("offset") == "0" \
                and self.headers.get("file_size") == str(len(b))
            log(svc="facebook", step="reel-upload", ok=ok, bytes=len(b))
            return self.send(200 if ok else 400, {"success": ok})
        if p == "/fb/1789/media":
            t = b.decode("utf-8", "replace")
            if self.auth() != "OAuth fb-page":
                return self.send(400, {"error": {"message": "Invalid OAuth access token", "code": 190}})
            log(svc="instagram", step="container", reels=field(t, "media_type") == "REELS",
                resumable=field(t, "upload_type") == "resumable", caption=field(t, "caption"), thumb_offset=field(t, "thumb_offset"))
            IGPOLL["n"] = 0
            return self.send(200, {"id": "c1", "uri": BASE + "/igup/c1"})
        if p == "/igup/c1":
            ok = self.auth() == "OAuth fb-page" and self.headers.get("offset") == "0" \
                and self.headers.get("file_size") == str(len(b))
            log(svc="instagram", step="upload", ok=ok, bytes=len(b))
            return self.send(200 if ok else 400, {"success": ok})
        if p == "/fb/1789/media_publish":
            ok = field(b.decode("latin-1"), "creation_id") == "c1" and IGPOLL["n"] >= 2
            log(svc="instagram", step="publish", ok=ok)
            return self.send(200 if ok else 400, {"id": "m5"} if ok else {"error": {"message": "not ready", "code": 9007}})
        if p == "/tk/v2/oauth/token/":
            f = b.decode()
            if "client_key=tkkey" not in f or "client_secret=tksec" not in f:
                return self.send(400, {"error": "invalid_client", "error_description": "bad key"})
            if "grant_type=authorization_code" in f and "code=tkcode" in f and "code_verifier=" in f \
                    and "redirect_uri=http%3A%2F%2Flocalhost%3A47890%2Ftiktok%2F" in f:
                return self.send(200, {"access_token": "tk-at", "refresh_token": "tk-rt1", "open_id": "oid1"})
            if "grant_type=refresh_token" in f and ("refresh_token=tk-rt1" in f or "refresh_token=tk-rt2" in f):
                return self.send(200, {"access_token": "tk-at", "refresh_token": "tk-rt2", "open_id": "oid1"})
            return self.send(400, {"error": "invalid_grant", "error_description": "bad code"})
        if p.startswith("/tk/v2/post/publish/"):
            if self.auth() != "Bearer tk-at":
                return self.send(401, {"error": {"code": "access_token_invalid", "message": "bad"}})
            j = json.loads(b or b"{}")
            if p.endswith("/creator_info/query/"):
                return self.send(200, {"data": {"privacy_level_options": ["SELF_ONLY"]}, "error": {"code": "ok"}})
            if p.endswith("/video/init/"):
                si = j.get("source_info", {})
                ok = si.get("source") == "FILE_UPLOAD" and si.get("total_chunk_count") == 1 and si.get("chunk_size") == si.get("video_size")
                pi = j.get("post_info")
                log(svc="tiktok", step="init", inbox="/inbox/" in p, ok=ok,
                    privacy=pi.get("privacy_level") if pi else None, title=pi.get("title") if pi else None,
                    cover_ms=pi.get("video_cover_timestamp_ms") if pi else None)
                TUS["tkmode"] = "inbox" if "/inbox/" in p else "direct"
                return self.send(200, {"data": {"publish_id": "p1", "upload_url": BASE + "/tkup/p1"}, "error": {"code": "ok"}})
            if p.endswith("/status/fetch/"):
                if TUS.get("tkmode") == "inbox":
                    return self.send(200, {"data": {"status": "SEND_TO_USER_INBOX"}, "error": {"code": "ok"}})
                return self.send(200, {"data": {"status": "PUBLISH_COMPLETE", "publicaly_available_post_id": [7123]},
                                       "error": {"code": "ok"}})
        m = re.match(r"/bot([^/]+)/(\w+)", p)
        if m:
            tok, meth = m.groups()
            if tok != "111:tok":
                return self.send(401, {"ok": False, "description": "Unauthorized"})
            t = b.decode(errors="replace")
            if meth == "getChat":
                return self.send(200, {"ok": True, "result": {"id": -1001234, "title": "Kênh Mẫu", "username": "kenhmau"}})
            if meth == "sendVideo":
                log(svc="telegram", step="video", chat="-1001234" in t, bytes=len(b),
                    thumb="attach://cover" in t and 'name="cover"' in t)
                return self.send(200, {"ok": True, "result": {"message_id": 42, "chat": {"id": -1001234, "username": "kenhmau"}}})
        self.send(404, {"error": "not found " + p})


ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()
