#!/usr/bin/env python3
"""whisper-cli giả cho e2e (TVA_WHISPER): nhận các tham số như whisper.cpp
(-m <mô hình> -f <wav 16 kHz> -l <ngôn ngữ> -t <luồng> -osrt -of <tên ra>), đọc thời lượng file WAV rồi ghi <tên ra>.srt:
mỗi 6 giây một câu, cứ 40 giây có một khoảng lặng 3 giây (chỗ chuyển ý để thử chương tự động).
In "auto-detected language: vi" như whisper thật khi -l auto. Ghi tham số vào $FAKE_WHISPER_LOG nếu có."""
import json, os, sys, wave

a = sys.argv[1:]
opt = lambda k, d="": a[a.index(k) + 1] if k in a else d
wav, out, lang = opt("-f"), opt("-of"), opt("-l", "auto")
if os.environ.get("FAKE_WHISPER_LOG"):
    with open(os.environ["FAKE_WHISPER_LOG"], "a") as f:
        f.write(json.dumps({"args": a}) + "\n")
if not wav or not out or "-osrt" not in a:
    print("error: bad args", file=sys.stderr)
    sys.exit(2)
with wave.open(wav) as w:
    assert w.getframerate() == 16000 and w.getnchannels() == 1, "cần WAV 16 kHz mono"
    dur = w.getnframes() / w.getframerate()

def ts(t):
    ms = int(round(t * 1000))
    return "%02d:%02d:%02d,%03d" % (ms // 3600000, ms // 60000 % 60, ms // 1000 % 60, ms % 1000)

TOPICS = ["chào mọi người, hôm nay mình mở hộp sản phẩm mới", "đầu tiên là phần thiết kế bên ngoài của máy",
          "tiếp theo mình thử hiệu năng khi chơi game", "bây giờ là phần camera chụp ban đêm",
          "cuối cùng là thời lượng pin sau một ngày dùng", "cảm ơn mọi người đã xem video"]
lines, t, n, first = [], 0.0, 0, True
while t + 2 < dur:
    block = int(t // 40)
    text = TOPICS[min(block, len(TOPICS) - 1)] + "." if first else "Nội dung tiếp theo của phần này."
    first = False
    end = min(t + 5, dur)
    if opt("-ml") == "1":
        # -ml 1 -sow: mỗi mục một chữ, chia đều thời gian câu
        ws = text.split()
        for k, wd in enumerate(ws):
            a0 = t + (end - t) * k / len(ws)
            a1 = t + (end - t) * (k + 1) / len(ws)
            n += 1
            lines += [str(n), ts(a0) + " --> " + ts(a1), (" " if k else "") + wd, ""]
    else:
        n += 1
        lines += [str(n), ts(t) + " --> " + ts(end), text, ""]
    t += 6
    if int(t // 40) != block:
        t = end + 3   # khoảng lặng 3 giây
        first = True
with open(out + ".srt", "w", encoding="utf-8") as f:
    f.write("\n".join(lines))
if lang == "auto":
    print("whisper_full_with_state: auto-detected language: vi (p = 0.970000)", file=sys.stderr)
print("output_srt: saving output to '%s.srt'" % out, file=sys.stderr)
