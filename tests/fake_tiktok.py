#!/usr/bin/env python3
"""Máy chủ TikTok giả cho tests/tiktest.lpr (dữ liệu tổng hợp, không phải kênh thật).
  /api-live/user/room/?uniqueId=h264  → streamData (H.264) hd + hevcStreamData origin (nét hơn)
  /api-live/user/room/?uniqueId=same  → H.264 hd + H.265 hd (bằng nhau → lấy H.264)
  /api-live/user/room/?uniqueId=hevc  → streamData trống, chỉ hevcStreamData (đối tượng) có link – kênh phát H.265
  /api-live/user/room/?uniqueId=none  → đang live nhưng không có link nào → hỏi webcast room/info
  /api-live/user/room/?uniqueId=age   → đang live, không có khối luồng nào (live giới hạn độ tuổi)
  /webcast/room/info/?room_id=…       → status 2, flv_pull_url.SD1; room_id=18 không có cookie sessionid → status_code 4003110 (18+)"""
import json, sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import urlparse, parse_qs

def sd(q, url):
    return {"data": {q: {"main": {"flv": url, "hls": ""}}, "ao": {"main": {"flv": "http://x/audio.flv"}}}}

class H(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass
    def do_GET(self):
        u = urlparse(self.path); q = parse_qs(u.query)
        if u.path.startswith('/api-live/user/room'):
            who = q.get('uniqueId', [''])[0]
            room = {"status": 2, "title": "Live thu " + who, "startTime": 1798000000, "coverUrl": ""}
            if who == 'h264':
                room["streamData"] = {"pull_data": {"stream_data": json.dumps(sd("hd", "http://fake/h264_hd.flv"))}}
                room["hevcStreamData"] = {"pull_data": {"stream_data": sd("origin", "http://fake/hevc_origin.flv")}}
            elif who == 'same':
                room["streamData"] = {"pull_data": {"stream_data": json.dumps(sd("hd", "http://fake/h264_hd.flv"))}}
                room["hevcStreamData"] = {"pull_data": {"stream_data": json.dumps(sd("hd", "http://fake/hevc_hd.flv"))}}
            elif who == 'hevc':
                room["streamData"] = {"pull_data": {"stream_data": ""}}
                room["hevcStreamData"] = {"pull_data": {"stream_data": sd("sd", "http://fake/hevc_sd.flv")}}
            body = {"message": "", "data": {"user": {"nickname": who, "roomId": "18" if who == 'age' else "123", "status": 2}, "liveRoom": room}}
        elif u.path.startswith('/webcast/room/info') and q.get('room_id', [''])[0] == '18' and 'sessionid=' not in (self.headers.get('Cookie') or ''):
            body = {"data": {"prompts": ""}, "status_code": 4003110}
        elif u.path.startswith('/webcast/room/info'):
            body = {"data": {"status": 2, "title": "", "stream_url": {"flv_pull_url": {"SD1": "http://fake/roominfo_sd1.flv"}}}}
        else:
            self.send_response(404); self.end_headers(); return
        b = json.dumps(body).encode()
        self.send_response(200); self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(b))); self.end_headers(); self.wfile.write(b)

HTTPServer(('127.0.0.1', int(sys.argv[1])), H).serve_forever()
