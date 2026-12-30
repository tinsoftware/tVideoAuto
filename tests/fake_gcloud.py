#!/usr/bin/env python3
"""Máy chủ Google giả cho e2e mục 6 (hạn mức YouTube thật – tva_gcquota):
POST /token (đổi refresh token "rt-test" → access token "at-test"),
GET /v3/projects/<số>/timeSeries (Cloud Monitoring: quota/rate/net_usage + quota/limit),
POST /upload/youtube/v3/captions (tải phụ đề lên – tests/subtest.lpr), POST /upload/youtube/v3/thumbnails/set (Ảnh bìa tự động),
GET /youtube/v3/videos?part=statistics&id=a,b (lượt xem – e2e mục 6b, VIEWS bên dưới; id lạ = video đã xoá → không trả).
Ghi từng yêu cầu vào <log.jsonl>. Dùng: fake_gcloud.py <cổng> <log.jsonl>"""
import json, sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import urlparse, parse_qs

PORT, LOG = int(sys.argv[1]), sys.argv[2]

def ts(qm, value, limit_name=None):
    labels = {"quota_metric": qm}
    if limit_name:
        labels["limit_name"] = limit_name
    return {"metric": {"labels": labels},
            "resource": {"type": "consumer_quota", "labels": {"service": "youtube.googleapis.com"}},
            "points": [{"interval": {}, "value": {"int64Value": str(value)}}]}

VIEWS = {"vidAAAAAA01": 1200, "vidAAAAAA02": 900, "vidAAAAAA03": 150, "vidAAAAAA04": 100, "vidAAAAAA05": 130,
         "vidAAAAAA06": 5000}

class H(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def send(self, code, obj):
        b = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def log(self, d):
        with open(LOG, "a") as f:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")

    def do_POST(self):
        n = int(self.headers.get("Content-Length", 0))
        raw = self.rfile.read(n)
        u = urlparse(self.path)
        if u.path == "/upload/youtube/v3/thumbnails/set":
            ok = self.headers.get("Content-Type", "") == "image/jpeg" and raw[:2] == b"\xff\xd8" and len(raw) < 2 * 1024 * 1024
            self.log({"step": "thumbnail", "query": u.query, "ok": ok, "bytes": len(raw)})
            if self.headers.get("Authorization", "") != "Bearer at-test":
                return self.send(401, {"error": {"code": 401, "message": "bad auth"}})
            return self.send(200 if ok else 400, {"items": [{"default": {"url": "https://i.ytimg.com/x.jpg"}}]})
        if u.path == "/upload/youtube/v3/captions":
            # captions.insert (multipart/related): phần 1 JSON snippet, phần 2 nội dung .srt
            ct = self.headers.get("Content-Type", "")
            body = raw.decode("utf-8", "replace")
            bnd = ct.split("boundary=")[-1]
            parts = [p for p in body.split("--" + bnd) if p.strip() and p.strip() != "--"]
            snip = json.loads(parts[0].split("\r\n\r\n", 1)[1]) if parts else {}
            srt = parts[1].split("\r\n\r\n", 1)[1] if len(parts) > 1 else ""
            self.log({"step": "caption", "auth": self.headers.get("Authorization", ""), "ct": ct.split(";")[0],
                      "query": u.query, "snippet": snip.get("snippet", {}), "cues": srt.count("-->")})
            if self.headers.get("Authorization", "") != "Bearer at-test":
                return self.send(401, {"error": {"code": 401, "message": "bad auth"}})
            return self.send(200, {"id": "cap1", "snippet": snip.get("snippet", {})})
        q = parse_qs(raw.decode())
        self.log({"step": "token", "grant": q.get("grant_type", [""])[0], "rt": q.get("refresh_token", [""])[0]})
        if q.get("refresh_token", [""])[0] != "rt-test":
            return self.send(400, {"error": "invalid_grant", "error_description": "Bad Request"})
        self.send(200, {"access_token": "at-test", "expires_in": 3599})

    def do_GET(self):
        u = urlparse(self.path)
        q = {k: v[0] for k, v in parse_qs(u.query).items()}
        auth = self.headers.get("Authorization", "")
        self.log({"step": "ts", "path": u.path, "auth": auth, **q})
        if auth != "Bearer at-test":
            return self.send(401, {"error": {"code": 401, "message": "Request had invalid authentication credentials."}})
        if u.path == "/youtube/v3/videos":
            ids = q.get("id", "").split(",")
            if "status" in q.get("part", ""):
                # Theo dõi sau khi đăng: 02 bị từ chối (bản quyền), 05 xử lý lỗi, 04 bị chặn ở VN + US, 07 đang xử lý, 08 không còn
                def item(i):
                    st = {"uploadStatus": "processed", "privacyStatus": "public"}
                    cd = {}
                    if i.endswith("02"): st = {"uploadStatus": "rejected", "rejectionReason": "claim", "privacyStatus": "public"}
                    if i.endswith("05"): st = {"uploadStatus": "failed", "failureReason": "codec", "privacyStatus": "public"}
                    if i.endswith("07"): st = {"uploadStatus": "uploaded", "privacyStatus": "public"}
                    if i.endswith("04"): cd = {"regionRestriction": {"blocked": ["VN", "US"]}}
                    return {"id": i, "status": st, "contentDetails": cd}
                return self.send(200, {"items": [item(i) for i in ids if not i.endswith("08")]})
            return self.send(200, {"items": [{"id": i, "statistics": {"viewCount": str(VIEWS[i])}} for i in ids if i in VIEWS]})
        if not u.path.startswith("/v3/projects/123456789/timeSeries"):
            return self.send(404, {"error": {"code": 404, "message": "not found"}})
        f = q.get("filter", "")
        if "quota/rate/net_usage" in f:
            return self.send(200, {"timeSeries": [ts("youtube.googleapis.com/video_uploads", 9),
                                                  ts("youtube.googleapis.com/default", 50)]})
        if "quota/limit" in f:
            return self.send(200, {"timeSeries": [
                ts("youtube.googleapis.com/video_uploads", 100, "VideoUploadsPerDayPerProject"),
                ts("youtube.googleapis.com/video_uploads", 100, "VideoUploadsPerMinutePerProject"),
                ts("youtube.googleapis.com/default", 10000, "defaultPerDayPerProject"),
                ts("youtube.googleapis.com/default", 1800000, "defaultPerMinutePerProject")]})
        self.send(400, {"error": {"code": 400, "message": "bad filter"}})

HTTPServer(("127.0.0.1", PORT), H).serve_forever()
