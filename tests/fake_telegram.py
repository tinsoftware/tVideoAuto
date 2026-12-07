#!/usr/bin/env python3
"""Máy chủ Bot API Telegram giả cho tests/e2e.sh (không cần mạng / tài khoản thật).
   python3 fake_telegram.py <cổng> <updates.json> <sent.jsonl>
   - getMe / getUpdates (theo offset) / sendMessage / sendVideo / sendAudio / sendDocument
   - mọi lần gửi ghi 1 dòng JSON vào sent.jsonl: {method, chat_id, text, file}"""
import json, re, sys, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT, UPD, SENT = int(sys.argv[1]), sys.argv[2], sys.argv[3]
updates = json.load(open(UPD, encoding='utf-8'))


def field(body, name):
    m = re.search(rb'name="' + name.encode() + rb'"\r\n(?:Content-[^\r\n]*\r\n)*\r\n(.*?)\r\n--', body, re.S)
    return m.group(1).decode('utf-8', 'replace') if m else ''


class H(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def reply(self, obj):
        b = json.dumps({'ok': True, 'result': obj}).encode()
        self.send_response(200)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def do_POST(self):
        body = self.rfile.read(int(self.headers.get('Content-Length') or 0))
        method = self.path.rsplit('/', 1)[-1]
        if not self.path.startswith('/bot123:TEST/'):
            self.send_response(401); self.end_headers(); return
        if method == 'getMe':
            return self.reply({'id': 1, 'is_bot': True, 'username': 'tva_test_bot'})
        if method == 'getUpdates':
            off = int(field(body, 'offset') or 0)
            res = [u for u in updates if u['update_id'] >= off]
            if not res:
                time.sleep(1)
            return self.reply(res)
        f = re.search(rb'name="(video|audio|document)"; filename="([^"]*)"', body)
        with open(SENT, 'a', encoding='utf-8') as fp:
            fp.write(json.dumps({'method': method, 'chat_id': field(body, 'chat_id'),
                                 'text': field(body, 'text') or field(body, 'caption') or field(body, 'commands'),
                                 'file': f.group(2).decode() if f else ''}, ensure_ascii=False) + '\n')
        return self.reply({'message_id': 1})

    do_GET = do_POST   # getMe không có tham số → curl gửi GET (API thật nhận cả hai)


ThreadingHTTPServer(('127.0.0.1', PORT), H).serve_forever()
