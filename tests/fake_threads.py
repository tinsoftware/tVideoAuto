#!/usr/bin/env python3
"""Máy chủ Threads giả cho e2e (dữ liệu tổng hợp – kênh mẫu @kenh.th, không phải bài thật).
  /share/ShareTh01                 → 302 /@kenh.th/post/THvid0001?xmt=1 (link Chia sẻ)
  /share/ShareOg01                 → 200, chỉ có og:url (trang trả thẳng)
  /@kenh.th/post/THvid0001/embed   → trang nhúng: video_versions 480p + 720p (JSON thoát lồng), tiêu đề dính giờ đăng
  /@kenh.th/post/THsrc0001/embed   → trang nhúng kiểu mới: không có video_versions, link trong <video><source src="…&amp;…">
  /@kenh.th/post/THimg0001/embed   → bài chỉ có ảnh
  /v/<file>                        → file trong thư mục argv[2]
Chạy: fake_threads.py <cổng> <thư mục file>"""
import os, sys
from http.server import BaseHTTPRequestHandler, HTTPServer

PORT = int(sys.argv[1]); DIR = sys.argv[2]
B = 'http://127.0.0.1:%d' % PORT

EMBED = ('<html><body><div><span class="BodyTextContainer">Bài <b>Threads</b> mẫu &amp; tVideoAuto 08:34 · 24-12-2026</span></div>'
         '<video poster="' + B + '/v/th.png" src="' + B + '/v/s480.mp4"></video>'
         '<script>{"x":"{\\"video_versions\\":[{\\"type\\":102,\\"width\\":480,\\"height\\":854,\\"url\\":\\"' + B.replace('/', '\\\\/') +
         '\\\\/v\\\\/s480.mp4\\"},{\\"type\\":101,\\"width\\":720,\\"height\\":1280,\\"url\\":\\"' + B.replace('/', '\\\\/') +
         '\\\\/v\\\\/h720.mp4?a=1\\\\u0026b=2\\"}]}"}</script></body></html>')

EMBED_SRC = ('<html><body><div><span class="BodyTextContainer">Bài nguồn source mẫu</span></div>'
             '<video controls="1" loop="1" class=""><source src="' + B + '/v/s480.mp4?x=1&amp;y=2" type="video/mp4"></video>'
             '</body></html>')

class H(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass
    def send(self, code, body, ctype='text/html; charset=utf-8', extra=None):
        self.send_response(code)
        self.send_header('Content-Type', ctype)
        for k, v in (extra or {}).items():
            self.send_header(k, v)
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)
    def do_GET(self):
        p = self.path
        if p.startswith('/share/ShareTh01'):
            return self.send(302, b'', extra={'Location': '/@kenh.th/post/THvid0001?xmt=1'})
        if p.startswith('/@kenh.th/post/THvid0001') and not p.endswith('/embed'):
            return self.send(200, b'<html>post</html>')
        if p.startswith('/share/ShareOg01'):
            return self.send(200, b'<html><head><meta property="og:url" content="https://www.threads.com/@kenh.th/post/THvid0001"></head></html>')
        if p == '/@kenh.th/post/THvid0001/embed':
            return self.send(200, EMBED.encode('utf-8'))
        if p == '/@kenh.th/post/THsrc0001/embed':
            return self.send(200, EMBED_SRC.encode('utf-8'))
        if p == '/@kenh.th/post/THimg0001/embed':
            return self.send(200, b'<html><img src="x.jpg"></html>')
        if p.startswith('/v/'):
            fn = os.path.join(DIR, p[3:].split('?')[0])
            if os.path.isfile(fn):
                return self.send(200, open(fn, 'rb').read(), 'video/mp4')
        self.send(404, b'not found')

HTTPServer(('127.0.0.1', PORT), H).serve_forever()
