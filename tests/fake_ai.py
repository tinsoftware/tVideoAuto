#!/usr/bin/env python3
"""Máy chủ Claude Messages API giả cho e2e (TVA_AI_API=http://127.0.0.1:<cổng>/v1/messages – tva_ai.AiSuggest).
Kiểm: x-api-key = sk-test, anthropic-version 2026-10-21, beta server-side-fallback, model, output_config (effort + json_schema),
fallbacks "default". Ghi mỗi yêu cầu vào <log> (JSON mỗi dòng). Tiêu đề chứa "REFUSE" → stop_reason refusal.
Cách chạy: fake_ai.py <cổng> <log>"""
import json, sys
from http.server import BaseHTTPRequestHandler, HTTPServer

PORT, LOG = int(sys.argv[1]), sys.argv[2]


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

    def do_POST(self):
        n = int(self.headers.get("Content-Length", 0))
        body = json.loads(self.rfile.read(n) or b"{}")
        h = {k.lower(): v for k, v in self.headers.items()}
        rec = {"path": self.path, "key": h.get("x-api-key", ""), "ver": h.get("anthropic-version", ""),
               "beta": h.get("anthropic-beta", ""), "model": body.get("model"), "oc": body.get("output_config"),
               "fallbacks": body.get("fallbacks"), "text": body["messages"][0]["content"][0]["text"]}
        with open(LOG, "a") as f:
            f.write(json.dumps(rec, ensure_ascii=False) + "\n")
        if self.path != "/v1/messages":
            return self.send(404, {"type": "error", "error": {"type": "not_found_error", "message": "not found"}})
        if rec["key"] != "sk-test":
            return self.send(401, {"type": "error", "error": {"type": "authentication_error", "message": "invalid x-api-key"}})
        if "REFUSE" in rec["text"]:
            return self.send(200, {"type": "message", "role": "assistant", "content": [], "stop_reason": "refusal",
                                   "stop_details": {"type": "refusal", "category": None, "explanation": "test"}})
        out = {"titles": ["Mở hộp sản phẩm mới – cảm nhận đầu tiên", "Thiết kế, hiệu năng, camera: có đáng mua?",
                          "Thử chơi game và chụp đêm", "Pin dùng cả ngày thế nào?", "Đánh giá nhanh trong 2 phút"],
               "description": "Mở hộp và trải nghiệm nhanh sản phẩm mới: thiết kế, hiệu năng, camera ban đêm và thời lượng pin.",
               "hashtags": ["#mohop", "#danhgia", "review", "#congnghe"]}
        self.send(200, {"type": "message", "role": "assistant", "stop_reason": "end_turn",
                        "content": [{"type": "thinking", "thinking": ""}, {"type": "text", "text": json.dumps(out, ensure_ascii=False)}],
                        "usage": {"input_tokens": 300, "output_tokens": 120}})


HTTPServer(("127.0.0.1", PORT), H).serve_forever()
