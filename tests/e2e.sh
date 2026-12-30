#!/usr/bin/env bash
# tVideoAuto – chạy thử trọn quy trình bằng máy chủ video giả trên 127.0.0.1 (không cần mạng ngoài).
#  1. Tải 1 video → đặt tên / thư mục theo quy tắc → lần 2 phải bỏ qua (chống trùng).
#  1b. Quy tắc có "xử lý thêm sau khi tải" (crop 9:16 + 360p, giữ file gốc); 1c. bộ xử lý --process (tốc độ + lật, chia phần, nối).
#  2. Livestream HLS giả: phát 20 giây, ngắt 10 giây, phát lại 35 giây → --watch phải ghi và nối thành 1 file MP4.
#  3. Bot Telegram (máy chủ Bot API giả): ghép /start, từ chối chat lạ, nhận link → tải → gửi file về.
#  6b. Lượt xem sau khi đăng (--yt-views, YouTube API giả) + đánh giá giá trị biến ngẫu nhiên kém.
#  6c. Phụ đề tự động (whisper giả) → .srt / in vào hình, {chapters} theo luật YouTube, tải phụ đề lên YouTube.
#  7. Tự thêm vào cấu hình trợ lý AI (--mcp-install / --mcp-clients / --mcp-uninstall, HOME giả).
#  13. Thống kê chung + CSV (--stats).
#  12. Gợi ý tiêu đề & hashtag bằng AI (tests/fake_ai.py).
#  6f. Live TikTok: link luồng H.264 / H.265 (tests/fake_tiktok.py + tests/tiktest.lpr).
#  5c. Kiểm tra trùng nội dung: bản mã hoá lại bị chặn, video khác vẫn đăng, --allow-dup đăng được.
#  10. Extension trình duyệt tKit tinsoftware: khung tin Native Messaging (hello, tva.download → inbox → --watch tải, tva.queue), --browser-install HOME giả.
#  5. Đăng video lên Vimeo / Dailymotion / PeerTube / Telegram / Facebook Page, chép lên Drive / FTP (tests/fake_upload.py, tests/fake_rclone.py + tests/uptest.lpr).
# Cần: bin/tvacli, fpc, ffmpeg, ffprobe, yt-dlp, python3.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
CLI=$ROOT/bin/tvacli
W=$(mktemp -d)
# thư mục tạm riêng: không dùng phông app đã giải nén từ lần mở bản giao diện trước (máy CI sạch không có) – AssetDir theo TMPDIR
mkdir -p "$W/tmp"; export TMPDIR="$W/tmp"
PORT=${TVA_TEST_PORT:-8790}
export NO_PROXY=127.0.0.1 no_proxy=127.0.0.1
export TVA_DATA=$W/data TVA_LANG=vi
OUT=$W/out
mkdir -p "$W/srv/live" "$TVA_DATA/tools" "$OUT"
cleanup() { kill $(jobs -p) 2>/dev/null || true; }
trap cleanup EXIT

# công cụ có sẵn trên máy → không phải tải
ln -sf "$(command -v yt-dlp)" "$TVA_DATA/tools/yt-dlp"
ln -sf "$(command -v ffmpeg)" "$TVA_DATA/tools/ffmpeg"
ln -sf "$(command -v ffprobe)" "$TVA_DATA/tools/ffprobe"

cat > "$TVA_DATA/rules.json" <<'J'
[{"name":"Mặc định","folder":"{group}/{channel}/{yyyy}-{mm}","file":"{channel} {date} {time}","mp4":true,"minLiveSec":5,"mergeGapMin":1,"splitMin":0,"upload":false},
 {"name":"Dọc","folder":"doc","file":"clip","mp4":true,"minLiveSec":0,"mergeGapMin":0,"splitMin":0,"upload":false,"process":"crop=9:16;scale=360","processKeep":true}]
J
cat > "$TVA_DATA/channels.json" <<J
[{"id":"t1","enabled":true,"platform":"other","handle":"","url":"http://127.0.0.1:$PORT/live/index.m3u8","name":"Kênh Thử","group":"Nhóm A","live":true,"new":false,"quality":"best","rule":"Mặc định","liveEverySec":15,"newEveryMin":30,"hours":"","baseline":false,"note":"","folder":"kenh-rieng/{group}/{channel}","file":"{channel} live {yyyy}{mm}{dd}"}]
J

ffmpeg -loglevel error -f lavfi -i testsrc=size=640x360:rate=25 -f lavfi -i sine=frequency=440 -t 4 \
  -c:v libx264 -c:a aac "$W/srv/clip.mp4"
ffmpeg -loglevel error -f lavfi -i testsrc=size=640x360:rate=25 -f lavfi -i sine=frequency=550 -t 3 \
  -c:v libx264 -c:a aac "$W/srv/clip2.mp4"
cp "$W/srv/clip.mp4" "$W/srv/a3.mp4"; cp "$W/srv/clip.mp4" "$W/srv/a4.mp4"
cp "$W/srv/clip.mp4" "$W/srv/a5.mp4"; cp "$W/srv/clip.mp4" "$W/srv/a6.mp4"
# trang web có <video> + ảnh bìa + phụ đề tiếng Việt (kiểm tra Tùy chọn tải)
ffmpeg -loglevel error -f lavfi -i color=red:size=320x180 -frames:v 1 "$W/srv/th.png"
printf '1\n00:00:00,000 --> 00:00:02,000\nXin chào\n' > "$W/srv/x.srt"
cat > "$W/srv/p.html" <<H
<html><head><meta property="og:title" content="Trang thu"><meta property="og:image" content="http://127.0.0.1:$PORT/th.png"></head>
<body><video poster="http://127.0.0.1:$PORT/th.png"><source src="http://127.0.0.1:$PORT/clip2.mp4" type="video/mp4">
<track kind="subtitles" srclang="vi" src="http://127.0.0.1:$PORT/x.srt"></video></body></html>
H
(cd "$W/srv" && exec python3 -m http.server "$PORT" --bind 127.0.0.1 >/dev/null 2>&1) &
sleep 1

fail() { echo "❌ $*"; exit 1; }
# phần 1 dài tối đa 20 giây → file > 26 giây chứng tỏ đã nối được phần 2

echo "== 0. Khởi động cùng máy + lịch theo dõi =="
HOME_BAK=$HOME; export HOME=$W/home XDG_CONFIG_HOME=
"$CLI" --startup on
grep -q -- '--tray' "$HOME/.config/autostart/tvideoauto.desktop" || fail "không tạo mục khởi động cùng máy"
grep -q '"autoStart" : true' "$TVA_DATA/settings.json" || fail "chưa lưu autoStart"
"$CLI" --startup off
[ ! -f "$HOME/.config/autostart/tvideoauto.desktop" ] || fail "không gỡ được mục khởi động"
export HOME=$HOME_BAK
echo "✅ Khởi động cùng máy OK"

echo "== 1. Tải video =="
"$CLI" --download "http://127.0.0.1:$PORT/clip.mp4" --out "$OUT" | tee "$W/d1.log"
N=$(find "$OUT" -name '*.mp4' | wc -l)
[ "$N" = 1 ] || fail "cần 1 file MP4, có $N"
find "$OUT" -name '*.mp4'
"$CLI" --download "http://127.0.0.1:$PORT/clip.mp4" --out "$OUT" | tee "$W/d2.log"
[ "$(find "$OUT" -name '*.mp4' | wc -l)" = 1 ] || fail "tải trùng"
echo "✅ Tải + chống trùng OK"

dims() { ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=s=x:p=0 "$1"; }
dur() { ffprobe -v error -show_entries format=duration -of csv=p=0 "$1"; }

echo "== 1b. Quy tắc tự xử lý sau khi tải =="
"$CLI" --download "http://127.0.0.1:$PORT/clip2.mp4" --rule "Dọc" --out "$OUT" | tee "$W/d3.log"
find "$OUT/doc" -type f
[ -f "$OUT/doc/clip.mp4" ] || fail "không giữ file gốc (processKeep)"
P=$(find "$OUT/doc" -name 'clip (9x16 360p).mp4' | head -1)
[ -n "$P" ] || fail "không có file đã xử lý"
[ "$(dims "$P")" = "360x640" ] || fail "sai khung hình: $(dims "$P")"
echo "✅ Xử lý tự động sau khi tải OK"

echo "== 1d. Tùy chọn tải: ảnh bìa + phụ đề, MP3, MKV =="
TO=$W/opt-out
python3 - "$TVA_DATA/settings.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p, encoding='utf-8'))
d.update(thumbnail=True, subLangs='vi', audioFormat='mp3', videoFormat='auto')
json.dump(d, open(p, 'w', encoding='utf-8'), ensure_ascii=False)
PY
"$CLI" --download "http://127.0.0.1:$PORT/p.html" --rule "Dọc" --out "$TO" | tail -2
ls "$TO/doc"
[ -f "$TO/doc/clip.jpg" ] || fail "không có ảnh bìa cùng tên video gốc"
[ -f "$TO/doc/clip.vi.srt" ] || fail "không có phụ đề .vi.srt"
"$CLI" --download "http://127.0.0.1:$PORT/a3.mp4" --quality audio --out "$TO" | tail -1
[ -n "$(find "$TO" -name '*.mp3')" ] || fail "không tải được MP3"
python3 - "$TVA_DATA/settings.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p, encoding='utf-8'))
d.update(thumbnail=False, subLangs='', videoFormat='mkv')
json.dump(d, open(p, 'w', encoding='utf-8'), ensure_ascii=False)
PY
"$CLI" --download "http://127.0.0.1:$PORT/a4.mp4" --out "$TO" | tail -1
[ -n "$(find "$TO" -name '*.mkv')" ] || fail "không ra MKV"
python3 - "$TVA_DATA/settings.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p, encoding='utf-8'))
d.update(videoFormat='auto')
json.dump(d, open(p, 'w', encoding='utf-8'), ensure_ascii=False)
PY
# hồ sơ tải: theo hồ sơ, không theo tùy chọn chung (đang là video tự động)
"$CLI" --profiles | grep -q "^m4a" || fail "--profiles không liệt kê hồ sơ có sẵn"
"$CLI" --download "http://127.0.0.1:$PORT/a5.mp4" --profile m4a --out "$TO" | tail -1
[ -n "$(find "$TO" -name '*.m4a')" ] || fail "hồ sơ M4A không ra .m4a"
"$CLI" --download "http://127.0.0.1:$PORT/a6.mp4" --profile quality --out "$TO" | tail -1
[ "$(find "$TO" -name '*.mkv' | wc -l)" -ge 2 ] || fail "hồ sơ Hình đẹp nhất (MKV) không ra .mkv"
if "$CLI" --download "http://127.0.0.1:$PORT/a6.mp4" --profile khong-co > /dev/null 2>&1; then fail "--profile sai tên phải báo lỗi"; fi
echo "✅ Tùy chọn tải + hồ sơ OK"

echo "== 1c. Bộ xử lý video (--process) =="
PW=$W/proc
mkdir -p "$PW"
cp "$W/srv/clip.mp4" "$PW/a.mp4"
cp "$W/srv/clip2.mp4" "$PW/b.mp4"
"$CLI" --process "speed=2;flip=h" "$PW/a.mp4" --out "$PW/res"
F1=$(find "$PW/res" -name 'a (2x*.mp4' | head -1)
[ -n "$F1" ] || { ls "$PW/res"; fail "không có file tua nhanh"; }
python3 -c "import sys; d=float(sys.argv[1]); sys.exit(0 if 1.7<d<2.4 else 1)" "$(dur "$F1")" || fail "tua ×2 sai thời lượng: $(dur "$F1")"
"$CLI" --process "split=2x" "$PW/a.mp4" --out "$PW/res"
[ "$(find "$PW/res" -name 'a*phần [12].mp4' | wc -l)" = 2 ] || { ls "$PW/res"; fail "không chia được 2 phần"; }
"$CLI" --process "join;audio=mp3" "$PW/a.mp4" "$PW/b.mp4" --out "$PW/res"
M=$(find "$PW/res" -name '*.mp3' | head -1)
[ -n "$M" ] || { ls "$PW/res"; fail "không nối + chuyển MP3 được"; }
python3 -c "import sys; d=float(sys.argv[1]); sys.exit(0 if 6.5<d<7.6 else 1)" "$(dur "$M")" || fail "nối sai thời lượng: $(dur "$M")"
# xem trước (--dry-run): khớp với kết quả xử lý thật, không tạo file
"$CLI" --process "trim=1-3;crop=9:16;scale=720;split=2x" "$PW/a.mp4" --out "$PW/dry" --dry-run > "$PW/plan.txt"
cat "$PW/plan.txt"
grep -q "crop 202x360+219+0" "$PW/plan.txt" || fail "xem trước: sai vùng cắt khung"
grep -q "khung #25" "$PW/plan.txt" && grep -q "khung #75" "$PW/plan.txt" || fail "xem trước: sai số khung đầu / cuối"
grep -q "720×1280" "$PW/plan.txt" || fail "xem trước: sai kích thước kết quả"
[ "$(grep -c "^  Phần [12]:" "$PW/plan.txt")" = 2 ] || fail "xem trước: sai số phần"
[ ! -e "$PW/dry" ] || fail "xem trước: không được tạo file"
"$CLI" --process "crop=9:16" "$PW/a.mp4" --out "$PW/res"
C=$(find "$PW/res" -name 'a (9x16*.mp4' | head -1)
[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "$C")" = "202,360" ] \
  || fail "xem trước khác kết quả thật: $(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "$C")"
ls "$PW/res"
echo "✅ Bộ xử lý video OK"

echo "== 1e. Ổ lưu sắp đầy → không bắt đầu việc mới =="
python3 - "$TVA_DATA/settings.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p, encoding='utf-8'))
d.update(minFreeMB=500000000)
json.dump(d, open(p, 'w', encoding='utf-8'), ensure_ascii=False)
PY
if "$CLI" --download "http://127.0.0.1:$PORT/clip2.mp4" --out "$W/full-out" > "$W/full.log" 2>&1; then
  cat "$W/full.log"; fail "ổ 'đầy' mà vẫn báo tải thành công"
fi
cat "$W/full.log" | tail -3
grep -q "mức giữ trống: 476.8 TB" "$W/full.log" || fail "không cảnh báo ổ đầy"
[ -z "$(find "$W/full-out" -name '*.mp4' 2>/dev/null)" ] || fail "ổ 'đầy' mà vẫn tải"
python3 - "$TVA_DATA/settings.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p, encoding='utf-8'))
d.update(minFreeMB=0, liveDelay='1-2')
json.dump(d, open(p, 'w', encoding='utf-8'), ensure_ascii=False)
PY
echo "✅ Chặn khi ổ đầy OK"

echo "== 2. Ghi livestream bị ngắt giữa chừng (thư mục / tên file riêng của kênh, chờ ngẫu nhiên 1-2 giây) =="
LOUT=$W/live-out
mkdir -p "$LOUT"
(
  cd "$W/srv/live"
  ffmpeg -loglevel error -re -f lavfi -i testsrc=size=640x360:rate=25 -f lavfi -i sine=frequency=330 -t 20 \
    -c:v libx264 -g 25 -c:a aac -f hls -hls_time 1 -hls_list_size 6 index.m3u8
  mv index.m3u8 off1.m3u8
  sleep 10
  ffmpeg -loglevel error -re -f lavfi -i testsrc=size=640x360:rate=25 -f lavfi -i sine=frequency=660 -t 35 \
    -c:v libx264 -g 25 -c:a aac -f hls -hls_time 1 -hls_list_size 6 -start_number 100 index.m3u8
  mv index.m3u8 off2.m3u8
) &
sleep 2
# clip nổi bật trong lúc live: nhịp 15 giây (thật: TRule.HlLiveEvery phút)
TVA_TEST_LIVECLIP_SEC=15 "$CLI" --watch --out "$LOUT" > "$W/watch.log" 2>&1 &
WP=$!
for i in $(seq 1 60); do
  sleep 5
  F=$(find "$LOUT" -name '*.mp4' -not -path '*/.tva-work/*' -not -path '*/live-clips/*' | head -1)
  [ -n "$F" ] && break
done
sleep 2
for i in $(seq 1 30); do grep -q 'Clip nổi bật trong lúc live' "$W/watch.log" && break; sleep 1; done
kill $WP 2>/dev/null || true
cat "$W/watch.log"
[ -n "${F:-}" ] || fail "không có file live"
D=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$F" | cut -d. -f1)
echo "File live: $F (${D}s)"
[ "$D" -ge 26 ] || fail "file live quá ngắn (${D}s) – chưa nối được 2 phần"
case "$F" in *"kenh-rieng/Nhóm A/Kênh Thử/Kênh Thử live 20"*) ;; *) fail "sai thư mục / tên file riêng của kênh: $F";; esac
echo "✅ Ghi live + nối phần OK"
grep -q '"lastOk"' "$TVA_DATA/channels.json" || fail "kênh chưa ghi lần tải thành công gần nhất (lastOk)"
echo "✅ Lưu lần tải thành công gần nhất của kênh"
grep -q 'Clip nổi bật trong lúc live' "$W/watch.log" || fail "không cắt clip nổi bật trong lúc live"
ls "$LOUT/live-clips/"*clip*.mp4 > /dev/null 2>&1 || fail "không thấy file clip trong lúc live (live-clips/)"
echo "✅ Clip nổi bật ngay trong lúc live OK"

echo "== 2b. Cắt (ghi tiếp sang file mới) + Dừng → tạm hoãn ghi live kênh, hết live thì theo dõi lại =="
LOUT2=$W/live-out2
mkdir -p "$LOUT2"
rm -f "$W/srv/live/"*.ts "$W/srv/live/index.m3u8"
(
  cd "$W/srv/live"
  ffmpeg -loglevel error -re -f lavfi -i testsrc=size=640x360:rate=25 -f lavfi -i sine=frequency=500 -t 48 \
    -c:v libx264 -g 25 -c:a aac -f hls -hls_time 1 -hls_list_size 6 -start_number 300 index.m3u8
  mv index.m3u8 off3.m3u8
) &
sleep 2
TVA_TEST_LIVE="cut@14,stop@28" "$CLI" --watch --out "$LOUT2" > "$W/watch2.log" 2>&1 &
WP=$!
sleep 34
# đã dừng nhưng kênh vẫn đang live → tạm hoãn, không tự ghi lại
grep -q '"liveHold" : true' "$TVA_DATA/channels.json" || { cat "$W/watch2.log"; fail "Dừng ghi live chưa tạm hoãn theo dõi kênh (liveHold)"; }
HELD=ok
for i in $(seq 1 30); do
  sleep 3
  grep -q '"liveHold"' "$TVA_DATA/channels.json" || break
done
sleep 4
kill $WP 2>/dev/null || true
grep -E '\[test\]|cắt' "$W/watch2.log" || true
N=$(find "$LOUT2" -name '*.mp4' -not -path '*/.tva-work/*' | wc -l)
find "$LOUT2" -name '*.mp4' -not -path '*/.tva-work/*' -exec ffprobe -v error -show_entries format=duration -of csv=p=0 {} \;
grep -q '\[test\] cut' "$W/watch2.log" || fail "không chạy được lệnh Cắt"
[ "$N" -eq 2 ] || { cat "$W/watch2.log"; fail "Cắt + Dừng phải ra đúng 2 file (có $N) – Cắt không ghi tiếp hoặc Dừng xong lại tự ghi"; }
echo "✅ Cắt: ghi tiếp sang file mới OK"
grep -q '"liveHold"' "$TVA_DATA/channels.json" && fail "hết live mà chưa bỏ tạm hoãn ghi live"
echo "✅ Dừng ghi live → tạm hoãn tới khi hết live OK"
echo "== 2c. Sửa quy tắc trong lúc đang ghi live → xử lý theo quy tắc mới nhất =="
LOUT3=$W/live-out3
mkdir -p "$LOUT3"
rm -f "$W/srv/live/"*.ts "$W/srv/live/index.m3u8"
cp "$TVA_DATA/rules.json" "$W/rules.bak"
(
  cd "$W/srv/live"
  ffmpeg -loglevel error -re -f lavfi -i testsrc=size=640x360:rate=25 -f lavfi -i sine=frequency=440 -t 16 \
    -c:v libx264 -g 25 -c:a aac -f hls -hls_time 1 -hls_list_size 6 -start_number 600 index.m3u8
  mv index.m3u8 off4.m3u8
) &
sleep 2
TVA_TEST_LIVE="rule@9" "$CLI" --watch --out "$LOUT3" > "$W/watch3.log" 2>&1 &
WP=$!
sleep 5
# người dùng sửa quy tắc "Mặc định" khi đang ghi: thêm xử lý thu nhỏ 320p (giữ bản gốc)
python3 - "$TVA_DATA/rules.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p, encoding='utf-8'))
for r in d:
    if r['name'] == 'Mặc định':
        r.update(process='scale=320', processKeep=True)
json.dump(d, open(p, 'w', encoding='utf-8'), ensure_ascii=False)
PY
W320=
for i in $(seq 1 40); do
  sleep 3
  W320=$(find "$LOUT3" -name '*.mp4' -not -path '*/.tva-work/*' -exec sh -c \
    '[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=height -of csv=p=0 "$1")" = 320 ] && echo "$1"' _ {} \; | head -1)
  [ -n "$W320" ] && break
done
kill $WP 2>/dev/null || true
cp "$W/rules.bak" "$TVA_DATA/rules.json"
grep -q '\[test\] rule' "$W/watch3.log" || { cat "$W/watch3.log"; fail "không giả lập được sửa quy tắc"; }
[ -n "$W320" ] || { cat "$W/watch3.log"; find "$LOUT3"; fail "sửa quy tắc trong lúc ghi live mà vẫn xử lý theo quy tắc cũ"; }
echo "✅ Sửa quy tắc trong lúc ghi live → áp dụng quy tắc mới OK"
OUT=$(TVA_LANG=vi "$CLI" --scan-html "$ROOT/tests/fb-sample.html" --best)
grep -q "Tìm thấy 4 video" <<<"$OUT" || fail "quét mã nguồn trang: không thấy đủ 4 video – $OUT"
grep -q "\[story\]" <<<"$OUT" || fail "quét mã nguồn trang: không nhận ra story"
# Trình duyệt trong app nối phản hồi GraphQL (bình luận nạp sau) vào sau HTML
cat "$ROOT/tests/fb-sample.html" "$ROOT/tests/fb-graphql.txt" > "$W/fb-gql.html"
OUT=$(TVA_LANG=vi "$CLI" --scan-html "$W/fb-gql.html")
grep -q "Tìm thấy 5 video" <<<"$OUT" || fail "quét HTML + GraphQL: không thấy đủ 5 video – $OUT"
echo "$OUT" | grep "5000000000000005" | grep -q "story" && fail "video bình luận nạp thêm bị nhận nhầm là story"
echo "✅ Tìm video trong mã nguồn trang OK"

echo "== 3. Nhận link qua bot Telegram (máy chủ Bot API giả) =="
TGP=$((PORT + 7))
cp "$W/srv/clip.mp4" "$W/srv/tg.mp4"
cat > "$W/tg-updates.json" <<J
[{"update_id":1,"message":{"chat":{"id":555},"from":{"username":"chu_may"},"text":"/start 246810"}},
 {"update_id":2,"message":{"chat":{"id":777},"from":{"first_name":"La"},"text":"http://127.0.0.1:$PORT/a3.mp4"}},
 {"update_id":3,"message":{"chat":{"id":555},"from":{"username":"chu_may"},"text":"http://127.0.0.1:$PORT/tg.mp4"}},
 {"update_id":4,"message":{"chat":{"id":555},"from":{"username":"chu_may"},"text":"/tjob"}},
 {"update_id":5,"message":{"chat":{"id":555},"from":{"username":"chu_may"},"text":"/tlive https://www.tiktok.com/@kenhtg.live"}},
 {"update_id":6,"message":{"chat":{"id":555},"from":{"username":"chu_may"},"text":"/tvid https://www.youtube.com/@kenhtg.video"}}]
J
: > "$W/tg-sent.jsonl"
python3 "$ROOT/tests/fake_telegram.py" "$TGP" "$W/tg-updates.json" "$W/tg-sent.jsonl" &
python3 - "$TVA_DATA" <<'PY'
import json, sys
d = sys.argv[1]
s = json.load(open(d + '/settings.json', encoding='utf-8'))
s.update(telegramOn=True, telegramToken='123:TEST', telegramPair='246810', telegramChats='', telegramFile=True,
         telegramHelp='Hướng dẫn riêng của máy: gửi link là tải.')
json.dump(s, open(d + '/settings.json', 'w', encoding='utf-8'), ensure_ascii=False)
c = json.load(open(d + '/channels.json', encoding='utf-8'))
for x in c: x['enabled'] = False      # không theo dõi kênh live ở phần này
json.dump(c, open(d + '/channels.json', 'w', encoding='utf-8'), ensure_ascii=False)
PY
TOUT=$W/tg-out
mkdir -p "$TOUT"
TVA_TG_API="http://127.0.0.1:$TGP" "$CLI" --watch --out "$TOUT" > "$W/tg-watch.log" 2>&1 &
WP=$!
for i in $(seq 1 60); do
  sleep 2
  grep -q '"sendVideo"' "$W/tg-sent.jsonl" && break
done
sleep 1
kill $WP 2>/dev/null || true
cat "$W/tg-sent.jsonl"
grep -q '"chat_id": "555", "text": "Đã kết nối' "$W/tg-sent.jsonl" || fail "Telegram: không trả lời ghép /start"
grep -q '"method": "setMyCommands"' "$W/tg-sent.jsonl" || fail "Telegram: không tự cài menu lệnh"
grep -q '"text": "Đã kết nối với tVideoAuto.\\n\\nHướng dẫn riêng của máy: gửi link là tải.\\n\\nChỉ tải' "$W/tg-sent.jsonl" \
  || fail "Telegram: không dùng nội dung /thelp tự sửa (kèm ghi chú bản quyền)"
for c in tlive tvid tvdls tdlp tjob thelp; do
  grep '"method": "setMyCommands"' "$W/tg-sent.jsonl" | grep -q "$c" || fail "Telegram: menu lệnh thiếu /$c"
done
grep -q '"chat_id": "777", "text": "Chưa được phép' "$W/tg-sent.jsonl" || fail "Telegram: không từ chối chat lạ"
grep -q '"chat_id": "777".*Đã nhận' "$W/tg-sent.jsonl" && fail "Telegram: nhận link từ chat lạ"
grep -q '"chat_id": "555", "text": "📥 Đã nhận' "$W/tg-sent.jsonl" || fail "Telegram: không báo đã nhận link"
grep -q '"method": "sendVideo", "chat_id": "555", "text": "✅' "$W/tg-sent.jsonl" || fail "Telegram: không gửi file / báo xong"
[ -n "$(find "$TOUT" -name '*.mp4' -not -path '*/.tva-work/*')" ] || fail "Telegram: không tải file"
python3 -c "import json,sys; assert json.load(open(sys.argv[1]))['telegramChats']=='555'" "$TVA_DATA/settings.json" \
  || fail "Telegram: không lưu chat được phép"
# /tlive → chỉ ghi live, /tvid → chỉ tải video mới
python3 - "$TVA_DATA/channels.json" <<'PY' || fail "Telegram: /tlive /tvid không đặt đúng kiểu theo dõi"
import json, sys
c = {x.get('handle', ''): x for x in json.load(open(sys.argv[1], encoding='utf-8'))}
a, b = c['@kenhtg.live'], c['@kenhtg.video']
assert a['live'] and not a['new'], a
assert b['new'] and not b['live'], b
PY
echo "✅ Telegram OK"

echo "== 4. Chống trùng kênh (cùng nền tảng + @tên, hoặc cùng link chuẩn hoá) =="
export TVA_DATA=$W/dup; mkdir -p "$TVA_DATA"
"$CLI" --add-channel https://www.tiktok.com/@kenhthu >/dev/null || fail "không thêm được kênh đầu"
for v in https://tiktok.com/@KenhThu/ @kenhthu "https://m.tiktok.com/@kenhthu?lang=vi"; do
  if "$CLI" --add-channel "$v" >/dev/null 2>&1; then fail "thêm trùng kênh: $v"; fi
done
"$CLI" --add-channel https://www.youtube.com/@kenhthu >/dev/null || fail "YouTube cùng @tên bị coi là trùng"
"$CLI" --add-channel "https://www.facebook.com/profile.php?id=111" >/dev/null || fail "không thêm được Facebook id=111"
"$CLI" --add-channel "https://www.facebook.com/profile.php?id=222" >/dev/null || fail "Facebook id khác bị coi là trùng"
if "$CLI" --add-channel https://www.facebook.com/111 >/dev/null 2>&1; then fail "thêm trùng Facebook id=111"; fi
echo "✅ Chống trùng kênh OK"

echo "== 5. Đăng video lên Vimeo / Dailymotion / PeerTube / Telegram / Facebook / Instagram / TikTok, chép lên Drive / FTP (máy chủ + rclone giả) =="
UPP=$((PORT + 9))
mkdir -p "$W/ut/lib" "$W/ut/data"
fpc -O1 -dTVA_CONSOLE -Fu"$ROOT/src" -FU"$W/ut/lib" -o"$W/ut/uptest" "$ROOT/tests/uptest.lpr" >/dev/null || fail "không biên dịch được uptest"
python3 "$ROOT/tests/fake_upload.py" "$UPP" "$W/ut/log.jsonl" &
sleep 1
ffmpeg -loglevel error -f lavfi -i testsrc=size=360x640:rate=25 -f lavfi -i sine=frequency=330 -t 5 \
  -c:v libx264 -c:a aac "$W/ut/reel.mp4"
ffmpeg -loglevel error -f lavfi -i testsrc=size=1280x720 -frames:v 1 "$W/ut/cover.jpg"
TVA_DATA=$W/ut/data TVA_VIMEO_API=http://127.0.0.1:$UPP/vimeo TVA_DM_API=http://127.0.0.1:$UPP/dm TVA_TG_API=http://127.0.0.1:$UPP \
  TVA_FB_API=http://127.0.0.1:$UPP/fb TVA_TIKTOK_API=http://127.0.0.1:$UPP/tk TVA_TIKTOK_CODE=tkcode TVA_RCLONE="$ROOT/tests/fake_rclone.py" FAKE_RCLONE_ROOT=$W/ut/remote \
  FAKE_RCLONE_LOG=$W/ut/rclone.jsonl "$W/ut/uptest" "$UPP" "$W/srv/clip.mp4" "$W/ut/reel.mp4" "$W/ut/cover.jpg" || fail "đăng video lên nền tảng khác"
# ảnh bìa kèm khi đăng: Vimeo (pictures → PUT), PeerTube (thumbnailfile), Facebook (/thumbnails), Telegram (attach://), mốc giây TikTok / Reels
grep -q '"svc": "vimeo", "step": "picture", "jpeg": true' "$W/ut/log.jsonl" || fail "Vimeo chưa nhận ảnh bìa"
grep -q '"svc": "peertube", "step": "upload".*"thumb": true' "$W/ut/log.jsonl" || fail "PeerTube chưa nhận ảnh bìa"
grep -q '"svc": "facebook", "step": "thumb", "ok": true, "preferred": "true"' "$W/ut/log.jsonl" || fail "Facebook chưa nhận ảnh bìa"
grep -q '"svc": "telegram", "step": "video".*"thumb": true' "$W/ut/log.jsonl" || fail "Telegram chưa nhận ảnh bìa"
grep -q '"thumb_offset": "1500"' "$W/ut/log.jsonl" || fail "Instagram Reels chưa có thumb_offset"
grep -q '"cover_ms": 1500' "$W/ut/log.jsonl" || fail "TikTok chưa có video_cover_timestamp_ms"
grep -q '"svc": "vimeo", "step": "patch"' "$W/ut/log.jsonl" || fail "Vimeo chưa nhận file"
grep -q '"step": "finish", "complete": true, "published": "false"' "$W/ut/log.jsonl" || fail "Facebook video chưa nhận đủ / sai chế độ"
grep -q '"step": "reel-upload", "ok": true' "$W/ut/log.jsonl" || fail "Facebook Reels chưa nhận file"
grep -q '"step": "reel-finish", "state": "DRAFT"' "$W/ut/log.jsonl" || fail "Facebook Reels không công khai phải là bản nháp"
grep -q '"svc": "instagram", "step": "upload", "ok": true' "$W/ut/log.jsonl" || fail "Instagram Reels chưa nhận file"
grep -q '"svc": "instagram", "step": "publish", "ok": true' "$W/ut/log.jsonl" || fail "Instagram Reels đăng trước khi xử lý xong"
grep -q '"svc": "tiktok", "step": "put", "ok": true' "$W/ut/log.jsonl" || fail "TikTok chưa nhận file"
grep -q '"inbox": false, "ok": true, "privacy": "SELF_ONLY"' "$W/ut/log.jsonl" || fail "TikTok đăng thẳng khi app chưa duyệt phải là SELF_ONLY"
[ "$(grep -c '"step": "transfer"' "$W/ut/log.jsonl")" -ge 3 ] || fail "Facebook video phải gửi nhiều phần"
[ -f "$W/ut/remote/drive/tVideoAuto/2026/clip.mp4" ] || fail "Google Drive (rclone) chưa có file"
[ -f "$W/ut/remote/ftp/video/clip.mp4" ] || fail "FTP (rclone) chưa có file"
echo "✅ Đăng lên nền tảng khác OK"

echo "== 5b. Tiêu đề đăng chốt một lần (biến ngẫu nhiên) – Lịch sử / thông báo / nền tảng cùng một tiêu đề =="
PT=$W/pt
mkdir -p "$PT/tools" "$PT/out"
for t in yt-dlp ffmpeg ffprobe; do ln -sf "$(command -v $t)" "$PT/tools/$t"; done
cp -r "$W/ut/data/upload-accounts" "$PT/"
VID=$(python3 -c "import json,glob,sys; print([json.load(open(f))['id'] for f in glob.glob(sys.argv[1]+'/upload-accounts/*.json') if json.load(open(f))['kind']=='vimeo'][0])" "$PT")
cat > "$PT/rules.json" <<J
[{"name":"Đăng","folder":"","file":"post","mp4":true,"minLiveSec":0,"mergeGapMin":0,"splitMin":0,"upload":false,
  "dests":",$VID,","uploadTitle":"{title} – {random1}","uploadDesc":"Mô tả {random1}","uploadTags":"a, b",
  "autoThumb":true,"thumbText":"Món ngon>Mỗi ngày>{random1}"}]
J
echo '{"randomVars":[["Sáng nay","Chiều nay","Tối nay","Hôm nay"]]}' > "$PT/settings.json"
TVA_DATA=$PT TVA_VIMEO_API=http://127.0.0.1:$UPP/vimeo "$CLI" --download "http://127.0.0.1:$PORT/clip.mp4" --rule "Đăng" \
  --out "$PT/out" > "$PT/run.log" 2>&1 || { cat "$PT/run.log"; fail "tải + đăng theo quy tắc lỗi"; }
python3 - "$PT/history.jsonl" "$W/ut/log.jsonl" "$PT/run.log" <<'PY' || fail "tiêu đề đăng không khớp giữa Lịch sử / nền tảng / thông báo"
import json, sys
h = [json.loads(l) for l in open(sys.argv[1]) if l.strip()][-1]
post = h.get("post", {})
t = post.get("title", "")
assert any(t.endswith(" – " + v) for v in ["Sáng nay", "Chiều nay", "Tối nay", "Hôm nay"]), "post.title: " + t
assert post.get("desc", "").startswith("Mô tả "), post
sent = [json.loads(l) for l in open(sys.argv[2]) if '"step": "create"' in l][-1]["name"]
assert sent == t, (sent, t)
log = open(sys.argv[3]).read()
assert "“" + t + "”" in log, log[-600:]
print("tiêu đề đã đăng:", t)
# ảnh bìa đã đăng (Ảnh bìa tự động – Vimeo nhận file ảnh) giữ lại trong Lịch sử: cover = JPG trong history-covers, thumb thẻ làm từ ảnh bìa
c = h.get("cover", "")
assert "history-covers" in c and open(c, "rb").read(3) == b"\xff\xd8\xff", ("cover", c)
assert h.get("thumb", "") and open(h["thumb"], "rb").read(4) == b"\x89PNG", ("thumb", h.get("thumb"))
PY
echo "✅ Tiêu đề đăng chốt một lần + ảnh bìa trong Lịch sử OK"

echo "== 5c. Kiểm tra trùng nội dung (dấu vân tay video) – không đăng lại cùng nội dung lên cùng kênh =="
DP=$W/dp
mkdir -p "$DP/tools"
for t in yt-dlp ffmpeg ffprobe; do ln -sf "$(command -v $t)" "$DP/tools/$t"; done
cp -r "$W/ut/data/upload-accounts" "$DP/"
cat > "$DP/rules.json" <<J
[{"name":"Đăng","folder":"","file":"x","mp4":true,"upload":false,"dests":",$VID,","uploadTitle":"{title}"}]
J
ffmpeg -loglevel error -f lavfi -i "testsrc2=size=640x360:rate=25" -f lavfi -i sine=frequency=500 -t 12 -c:v libx264 -c:a aac "$DP/a.mp4"
# cùng nội dung nhưng mã hoá lại (cỡ khác, chất lượng thấp hơn) → vẫn phải nhận là trùng
ffmpeg -loglevel error -i "$DP/a.mp4" -vf scale=426:240 -c:v libx264 -crf 35 -c:a aac "$DP/a-reup.mp4"
ffmpeg -loglevel error -f lavfi -i "mandelbrot=size=640x360:rate=25" -f lavfi -i sine=frequency=500 -t 12 -c:v libx264 -c:a aac "$DP/b.mp4"
vc() { grep -c '"step": "create"' "$W/ut/log.jsonl"; }
up() { TVA_DATA=$DP TVA_VIMEO_API=http://127.0.0.1:$UPP/vimeo "$CLI" --upload "$@" --rule "Đăng" > "$DP/run.log" 2>&1; }
n0=$(vc)
up "$DP/a.mp4" || { cat "$DP/run.log"; fail "đăng lần đầu lỗi"; }
[ "$(vc)" -eq $((n0 + 1)) ] || fail "lần đầu phải đăng"
[ "$(wc -l < "$DP/posted-fingerprints.jsonl")" -eq 1 ] || fail "chưa ghi dấu vân tay đã đăng"
up "$DP/a-reup.mp4" && fail "bản mã hoá lại phải bị chặn (mã thoát ≠ 0)"
grep -q "Trùng nội dung" "$DP/run.log" || { cat "$DP/run.log"; fail "không báo trùng nội dung"; }
[ "$(vc)" -eq $((n0 + 1)) ] || fail "video trùng vẫn bị đăng"
[ -f "$DP/a-reup.mp4" ] || fail "video trùng phải được giữ"
up "$DP/b.mp4" || { cat "$DP/run.log"; fail "video khác bị nhận nhầm là trùng"; }
[ "$(vc)" -eq $((n0 + 2)) ] || fail "video khác phải đăng"
up "$DP/a-reup.mp4" --allow-dup || { cat "$DP/run.log"; fail "--allow-dup vẫn bị chặn"; }
[ "$(vc)" -eq $((n0 + 3)) ] || fail "--allow-dup phải đăng"
# Bản ghi live trùng → Thùng rác (TVA_TEST_DUPTRASH: áp cho cả --upload khi thử; cần gio)
if command -v gio >/dev/null; then
  sed -i 's/"dests"/"dupTrash":true,"dests"/' "$DP/rules.json"
  cp "$DP/a-reup.mp4" "$DP/a-dup2.mp4"
  TVA_TEST_DUPTRASH=1 up "$DP/a-dup2.mp4" && fail "bản trùng phải báo lỗi"
  grep -q "Thùng rác" "$DP/run.log" || { cat "$DP/run.log"; fail "không báo chuyển vào Thùng rác"; }
  [ ! -f "$DP/a-dup2.mp4" ] || fail "bản ghi trùng phải vào Thùng rác"
  [ "$(vc)" -eq $((n0 + 3)) ] || fail "bản trùng vẫn bị đăng"
fi
echo "✅ Kiểm tra trùng nội dung OK"

echo "== 5c2. Dailymotion – giới hạn 15 video / 24 giờ: đủ lượt thì không gửi, hẹn đăng lại đúng lúc =="
DM=$W/dmq
mkdir -p "$DM/tools"
for t in yt-dlp ffmpeg ffprobe; do ln -sf "$(command -v $t)" "$DM/tools/$t"; done
cp -r "$W/ut/data/upload-accounts" "$DM/"
DMID=$(python3 - "$DM/upload-accounts" <<'PY'
import json, os, sys
for f in os.listdir(sys.argv[1]):
    d = json.load(open(os.path.join(sys.argv[1], f)))
    if d.get("kind") == "dailymotion":
        print(d["id"])
PY
)
[ -n "$DMID" ] || fail "không thấy tài khoản Dailymotion thử"
cat > "$DM/rules.json" <<J
[{"name":"DM","folder":"","file":"x","mp4":true,"upload":false,"noDupPost":false,"dests":",$DMID,","uploadTitle":"{title}"}]
J
cp "$DP/b.mp4" "$DM/v.mp4"
# 15 lần đăng trong 24 giờ qua (cũ nhất 20 giờ trước) → đủ lượt
python3 - "$DM/dm-uploads.csv" "$DMID" <<'PY'
import datetime, sys
now = datetime.datetime.now()
with open(sys.argv[1], "w") as f:
    for i in range(15):
        t = now - datetime.timedelta(hours=20) + datetime.timedelta(minutes=10 * i)
        f.write(t.strftime("%Y-%m-%dT%H:%M:%S") + "|" + sys.argv[2] + "|60|ok\n")
PY
dmc() { grep -c '"svc": "dailymotion", "step": "create"' "$W/ut/log.jsonl"; }
dmup() { TVA_DATA=$DM TVA_DM_API=http://127.0.0.1:$UPP/dm "$CLI" --upload "$DM/v.mp4" --rule "DM" > "$DM/run.log" 2>&1; }
n0=$(dmc)
dmup && fail "đủ 15 video / 24 giờ – không được báo thành công"
[ "$(dmc)" -eq "$n0" ] || fail "đủ lượt vẫn gửi lên Dailymotion"
grep -q "Dailymotion đã đủ 15/15 video" "$DM/run.log" || { cat "$DM/run.log"; fail "không báo Dailymotion đủ lượt"; }
python3 - "$DM/history.jsonl" <<'PY' || fail "chưa hẹn đăng lại đúng lúc (cũ nhất + 24 giờ)"
import datetime, json, sys
h = [json.loads(l) for l in open(sys.argv[1]) if l.strip()][-1]
at = datetime.datetime.strptime(h["retry"]["at"], "%Y-%m-%dT%H:%M:%S")
d = (at - datetime.datetime.now()).total_seconds() / 3600
assert 3.5 < d < 4.5, (d, h["retry"])
PY
# gói Premium Creators & Edge (96 video / 24 giờ) → đăng được, đếm thêm 1
python3 - "$DM/upload-accounts" <<'PY'
import json, os, sys
for f in os.listdir(sys.argv[1]):
    p = os.path.join(sys.argv[1], f); d = json.load(open(p))
    if d.get("kind") == "dailymotion":
        d["extra"] = d.get("extra", "news").split("|")[0] + "|premium"; json.dump(d, open(p, "w"))
PY
dmup || { cat "$DM/run.log"; fail "Premium vẫn bị chặn"; }
[ "$(dmc)" -eq $((n0 + 1)) ] || fail "Premium phải đăng lên Dailymotion"
[ "$(grep -c "|$DMID|" "$DM/dm-uploads.csv")" -eq 16 ] || fail "chưa đếm lần đăng Dailymotion"
echo "✅ Dailymotion giới hạn 24 giờ OK"

echo "== 5d. Lịch đăng – nhịp đăng theo quy tắc: nơi khác chờ tới giờ rồi mới đăng =="
SC=$W/sc
mkdir -p "$SC/tools"
for t in yt-dlp ffmpeg ffprobe; do ln -sf "$(command -v $t)" "$SC/tools/$t"; done
cp -r "$W/ut/data/upload-accounts" "$SC/"
cat > "$SC/rules.json" <<J
[{"name":"Lịch","folder":"","file":"x","mp4":true,"upload":false,"dests":",$VID,","uploadTitle":"{title}","postEvery":3,"postFrom":"00:00","postTo":"23:59"}]
J
ffmpeg -loglevel error -f lavfi -i "testsrc=size=640x360:rate=25" -f lavfi -i sine=frequency=700 -t 8 -c:v libx264 -c:a aac "$SC/s.mp4"
n0=$(vc)
TVA_DATA=$SC TVA_VIMEO_API=http://127.0.0.1:$UPP/vimeo "$CLI" --upload "$SC/s.mp4" --rule "Lịch" > "$SC/run.log" 2>&1 \
  || { cat "$SC/run.log"; fail "--upload theo lịch lỗi"; }
[ "$(vc)" -eq "$n0" ] || fail "chưa tới giờ mà đã đăng"
python3 - "$SC/history.jsonl" <<'PY' || fail "lịch sử chưa có khung giờ đăng / hẹn đăng"
import json, sys, datetime as d
h = [json.loads(l) for l in open(sys.argv[1]) if l.strip()][-1]
at = d.datetime.fromisoformat(h["sched"]["at"])
assert at > d.datetime.now() + d.timedelta(minutes=9), at
assert at.minute == 0 and at.hour % 3 == 0, at
assert h["retry"]["at"] == h["sched"]["at"], h
PY
# tới giờ (đẩy giờ hẹn về quá khứ) → --watch xếp việc đăng ngay lúc mở
python3 - "$SC/history.jsonl" <<'PY'
import json, sys
L = [json.loads(l) for l in open(sys.argv[1]) if l.strip()]
L[-1]["retry"]["at"] = L[-1]["sched"]["at"] = "2020-01-01T00:00:00"
open(sys.argv[1], "w").write("".join(json.dumps(x, ensure_ascii=False) + "\n" for x in L))
PY
TVA_DATA=$SC TVA_VIMEO_API=http://127.0.0.1:$UPP/vimeo timeout 25 "$CLI" --watch > "$SC/watch.log" 2>&1 || true
grep -q "Tới giờ đăng theo lịch" "$SC/watch.log" || { cat "$SC/watch.log"; fail "không báo tới giờ đăng"; }
[ "$(vc)" -eq $((n0 + 1)) ] || { cat "$SC/watch.log"; fail "tới giờ mà chưa đăng"; }
grep -q '"retry"' "$SC/history.jsonl" && fail "đăng xong vẫn còn hẹn đăng"
echo "✅ Lịch đăng OK"

echo "== 6. Hạn mức YouTube thật từ Google Cloud (Cloud Monitoring API giả) =="
GCP=$((PORT + 10))
python3 "$ROOT/tests/fake_gcloud.py" "$GCP" "$W/gc.jsonl" &
sleep 1
mkdir -p "$W/gc"
python3 - "$W/gc" <<'PY'
import json, sys, base64, os
d = sys.argv[1]
json.dump({"googleClientId": "123456789-abc.apps.googleusercontent.com", "googleClientSecret": "sec-test",
           "ytQuotaSync": False}, open(os.path.join(d, "settings.json"), "w"))
json.dump({"email": "test@example.com", "refresh": "b64:" + base64.b64encode(b"rt-test").decode()},
          open(os.path.join(d, "gcloud-quota.json"), "w"))
PY
OUT=$(TVA_DATA=$W/gc TVA_LANG=vi TVA_GMON_BASE=http://127.0.0.1:$GCP TVA_GOOGLE_TOKEN_URL=http://127.0.0.1:$GCP/token \
  "$CLI" --yt-quota) || fail "--yt-quota lỗi: $OUT"
echo "$OUT"
grep -q "9 / 100 video" <<<"$OUT" || fail "chưa đọc đúng Video Uploads per day (9 / 100)"
grep -q "còn 91" <<<"$OUT" || fail "số còn lại sai"
echo "$OUT" | grep -Eq "50 / 10[.,]000" || fail "chưa đọc đúng Queries per day (50 / 10.000)"
grep -q '"aggregation.crossSeriesReducer": "REDUCE_SUM"' "$W/gc.jsonl" || fail "chưa cộng dồn lượt dùng theo quota_metric"
grep -q '"aggregation.groupByFields": "metric.label.quota_metric"' "$W/gc.jsonl" || fail "chưa nhóm theo quota_metric"
grep -q '"auth": "Bearer at-test"' "$W/gc.jsonl" || fail "chưa gửi access token"
# phiên hết hạn → báo lỗi rõ, mã thoát 1
python3 -c "import json,sys,base64; p=sys.argv[1]; d=json.load(open(p)); d['refresh']='b64:'+base64.b64encode(b'sai').decode(); json.dump(d,open(p,'w'))" "$W/gc/gcloud-quota.json"
if OUT=$(TVA_DATA=$W/gc TVA_LANG=vi TVA_GMON_BASE=http://127.0.0.1:$GCP TVA_GOOGLE_TOKEN_URL=http://127.0.0.1:$GCP/token "$CLI" --yt-quota); then
  fail "refresh token sai vẫn báo thành công"
fi
grep -q "Kết nối lại" <<<"$OUT" || fail "chưa báo kết nối lại khi phiên hết hạn: $OUT"
echo "✅ Hạn mức YouTube từ Google Cloud OK"

echo "== 6b. Lượt xem sau khi đăng (24 giờ / 7 ngày) + hiệu quả từng giá trị biến ngẫu nhiên =="
VW=$W/vw
mkdir -p "$VW/youtube"
python3 - "$VW" <<'PY'
import json, sys, base64, os, datetime as dt
d = sys.argv[1]
json.dump({"googleClientId": "123456789-abc.apps.googleusercontent.com", "googleClientSecret": "sec-test", "ytQuotaSync": False,
           "randomVars": [["Sáng nay", "Tối nay", "Nay"]]}, open(os.path.join(d, "settings.json"), "w"))
json.dump({"id": "UCtest", "title": "Kênh mẫu", "refresh": "b64:" + base64.b64encode(b"rt-test").decode()},
          open(os.path.join(d, "youtube", "UCtest.json"), "w"))
now = dt.datetime.now()
iso = lambda h: (now - dt.timedelta(hours=h)).strftime("%Y-%m-%dT%H:%M:%S")
# (id, giờ trước, tiêu đề đã đăng): 3 video "Sáng nay" nhiều lượt xem, 3 video "Tối nay" ít, 1 video 8 ngày trước (đo 7 ngày),
# 1 video mới 2 giờ (chưa tới mốc), 1 video 5 ngày trước (lỡ mốc 24 giờ → -2)
rows = [("01", 30, "Clip A – Sáng nay"), ("02", 26, "Clip B – Sáng nay"), ("03", 25, "Clip C – Tối nay"),
        ("04", 40, "Clip D – Tối nay"), ("05", 47, "Clip E – Tối nay"), ("06", 8 * 24, "Clip F – Sáng nay"),
        ("07", 2, "Clip G – Nay"), ("08", 5 * 24, "Clip H – Nay")]
with open(os.path.join(d, "history.jsonl"), "w") as f:
    for i, h, t in rows:
        f.write(json.dumps({"time": iso(h + 1), "kind": "video", "title": t, "file": "/x/" + i + ".mp4", "status": "done",
                            "upload": "https://youtu.be/vidAAAAAA" + i, "post": {"title": t, "desc": "", "tags": ""},
                            "yt": {"at": iso(h), "acc": "UCtest", "d1": 1200 if i == "06" else -1, "d7": -1}}, ensure_ascii=False) + "\n")
PY
OUT=$(TVA_DATA=$VW TVA_LANG=vi TVA_YT_API=http://127.0.0.1:$GCP/youtube/v3 TVA_GOOGLE_TOKEN_URL=http://127.0.0.1:$GCP/token \
  "$CLI" --yt-views) || fail "--yt-views lỗi: $OUT"
echo "$OUT"
python3 - "$VW/history.jsonl" <<'PY' || fail "lượt xem ghi vào Lịch sử sai"
import json, sys
h = {json.loads(l)["file"][3:5]: json.loads(l)["yt"] for l in open(sys.argv[1]) if l.strip()}
assert h["01"]["d1"] == 1200 and h["03"]["d1"] == 150, h
assert h["06"]["d7"] == 5000 and h["06"]["d1"] == 1200, h["06"]
assert h["07"]["d1"] == -1, "chưa tới 24 giờ không được đo"
assert h["08"]["d1"] == -2 and h["08"]["d7"] == -1, h["08"]
PY
grep -q "Đã ghi lượt xem cho 7 video" <<<"$OUT" || fail "số video đã đo sai"
echo "$OUT" | grep -E "Sáng nay +1\.100 +\(3 video\)" -q || fail "trung bình Sáng nay sai"
echo "$OUT" | grep -E "Tối nay .*\(3 video\) +kém" -q || fail "Tối nay phải bị đánh dấu kém"
grep -q '"path": "/youtube/v3/videos"' "$W/gc.jsonl" || fail "chưa hỏi videos.list"
# Theo dõi sau khi đăng: tình trạng từng video (yt.st) + báo một lần
python3 - "$VW/history.jsonl" <<'PY' || fail "tình trạng video sau khi đăng ghi sai"
import json, sys
h = {json.loads(l)["file"][3:5]: json.loads(l)["yt"].get("st", "") for l in open(sys.argv[1]) if l.strip()}
assert h["01"] == "ok" and h["02"] == "rej:claim" and h["05"] == "fail:codec", h
assert h["04"] == "block:VN,US" and h["07"] == "proc" and h["08"] == "gone", h
PY
grep -q "YouTube từ chối video: bản quyền" <<<"$OUT" || fail "không báo video bị từ chối"
grep -q "Video bị chặn ở: VN, US" <<<"$OUT" || fail "không báo video bị chặn theo nước"
OUT2=$(TVA_DATA=$VW TVA_LANG=vi TVA_YT_API=http://127.0.0.1:$GCP/youtube/v3 TVA_GOOGLE_TOKEN_URL=http://127.0.0.1:$GCP/token "$CLI" --yt-views)
grep -q "YouTube từ chối video" <<<"$OUT2" && fail "tình trạng không đổi – không được báo lại"
echo "✅ Lượt xem + theo dõi tình trạng sau khi đăng OK"

echo "== 6c. Phụ đề tự động (whisper giả) + chương tự động {chapters} + tải phụ đề lên YouTube + Ảnh bìa tự động =="
SB=$W/sb
mkdir -p "$SB/lib" "$SB/out"
fpc -O1 -dTVA_CONSOLE -Fu"$ROOT/src" -FU"$SB/lib" -o"$SB/subtest" "$ROOT/tests/subtest.lpr" >/dev/null || fail "không biên dịch được subtest"
ffmpeg -loglevel error -f lavfi -i testsrc=size=640x360:rate=25 -f lavfi -i sine=frequency=300 -t 130 -c:v libx264 -c:a aac "$SB/talk.mp4"
export TVA_WHISPER="$ROOT/tests/fake_whisper.py"
TVA_DATA=$VW "$CLI" --process "subs=srt" "$SB/talk.mp4" --out "$SB/out" > "$SB/p.log" 2>&1 || { cat "$SB/p.log"; fail "--process subs=srt lỗi"; }
SRT=$(ls "$SB"/out/*.vi.srt 2>/dev/null | head -1)
[ -n "$SRT" ] || { ls -la "$SB/out"; cat "$SB/p.log"; fail "chưa có phụ đề .vi.srt cạnh video kết quả"; }
[ "$(ls "$SB"/out/*.mp4 | wc -l)" -eq 1 ] || fail "phải có 1 video kết quả"
"$CLI" --thumb "$SB/talk.mp4" --text "Ảnh bìa thử nghiệm có tiếng Việt" --out "$SB/thumb.jpg" || fail "--thumb lỗi"
[ "$(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$SB/thumb.jpg")" = "1280,720" ] || fail "ảnh bìa phải 1280×720"
# chủ đề / bố cục / khổ dọc / nhãn + nhiều phương án (tva_thumb – chỉ ffmpeg)
"$CLI" --thumb "$SB/talk.mp4" --text "Bán hàng *giảm giá sốc*" --theme 1 --layout 1 --shape 9x16 --badge LIVE --out "$SB/thumb-v.jpg" || fail "--thumb dọc lỗi"
[ "$(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$SB/thumb-v.jpg")" = "1080,1920" ] || fail "ảnh bìa dọc phải 1080×1920"
"$CLI" --thumb "$SB/talk.mp4" --text "Thử *phương án*" --variants 4 --out "$SB/thumbs" > "$SB/tv.log" 2>&1 || { cat "$SB/tv.log"; fail "--thumb --variants lỗi"; }
[ "$(ls "$SB"/thumbs/*.jpg | wc -l)" -eq 4 ] || { cat "$SB/tv.log"; fail "phải có 4 phương án ảnh bìa"; }
# emoji màu trên ảnh bìa (tva_emoji): hình lấy từ thư mục giả thay kho Noto – 🐸 có hình (dán vào ảnh), 🦄 không có → bỏ, vẫn ra ảnh
mkdir -p "$SB/emo-src"
ffmpeg -loglevel error -y -f lavfi -i color=c=red:s=64x64 -frames:v 1 "$SB/emo-src/emoji_u1f438.png"
TVA_DATA="$SB/emd" TVA_EMOJI_BASE="$SB/emo-src" "$CLI" --thumb "$SB/talk.mp4" --text "🐸 Ếch giống>Món ngon 🦄" --layout 2 --out "$SB/thumb-e.jpg" > "$SB/te.log" 2>&1 \
  || { cat "$SB/te.log"; fail "--thumb có emoji lỗi"; }
[ -s "$SB/emd/emoji/emoji_u1f438.png" ] && [ -f "$SB/emd/emoji/emoji_u1f984.png.none" ] || { ls -la "$SB/emd/emoji"; fail "emoji: hình phải được lưu lại, emoji không có hình phải được nhớ"; }
# vùng đầu dòng 1 (chỗ emoji) phải có màu đỏ của hình giả
python3 - "$SB/thumb-e.jpg" <<'PY' || fail "emoji chưa được dán vào ảnh bìa"
import subprocess, sys
raw = subprocess.run(['ffmpeg', '-loglevel', 'error', '-i', sys.argv[1], '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], capture_output=True).stdout
W, H = 1280, 720
red = sum(1 for i in range(0, len(raw), 3) if raw[i] > 200 and raw[i + 1] < 60 and raw[i + 2] < 60)
sys.exit(0 if red > 2000 else 1)
PY
TVA_DATA=$VW TVA_YT_UPLOAD_API=http://127.0.0.1:$GCP/upload/youtube/v3 TVA_GOOGLE_TOKEN_URL=http://127.0.0.1:$GCP/token \
  "$SB/subtest" "$SRT" 130 "$SB/thumb.jpg" || fail "phụ đề / chương / tải phụ đề lên YouTube"
python3 - "$W/gc.jsonl" <<'PY' || fail "captions.insert gửi sai"
import json, sys
c = [json.loads(l) for l in open(sys.argv[1]) if '"step": "caption"' in l][-1]
assert c["ct"] == "multipart/related" and "uploadType=multipart" in c["query"], c
assert c["snippet"]["videoId"] == "vidAAAAAA01" and c["snippet"]["language"] == "vi", c
assert c["cues"] > 10, c
t = [json.loads(l) for l in open(sys.argv[1]) if '"step": "thumbnail"' in l][-1]
assert t["ok"] and t["query"] == "videoId=vidAAAAAA01", t
PY
# in phụ đề vào hình (cần ffmpeg có libass)
if ffmpeg -hide_banner -filters 2>/dev/null | grep -qw subtitles; then
  TVA_DATA=$VW "$CLI" --process "scale=360;subs=burn" "$SB/talk.mp4" --out "$SB/burn" > "$SB/b.log" 2>&1 || { cat "$SB/b.log"; fail "subs=burn lỗi"; }
  [ "$(ls "$SB"/burn/*.mp4 | wc -l)" -eq 1 ] && ls "$SB"/burn/*.vi.srt >/dev/null || { ls -la "$SB/burn"; fail "in phụ đề: thiếu video / .srt"; }
fi
# phụ đề chạy theo từng chữ (subs=karaoke – whisper -ml 1, .ass karaoke qua libass) + nhận diện kênh (brand) + khung dọc tự canh (crop=9:16@auto)
ffmpeg -loglevel error -y -i "$SB/talk.mp4" -t 12 -c copy "$SB/short.mp4"
if ffmpeg -hide_banner -filters 2>/dev/null | grep -qw ass; then
  TVA_DATA=$VW "$CLI" --process "subs=karaoke" "$SB/short.mp4" --out "$SB/kara" > "$SB/k.log" 2>&1 || { cat "$SB/k.log"; fail "subs=karaoke lỗi"; }
  [ "$(ls "$SB"/kara/*.mp4 | wc -l)" -eq 1 ] && ls "$SB"/kara/*.vi.srt >/dev/null || { ls -la "$SB/kara"; fail "phụ đề từng chữ: thiếu video / .srt"; }
  python3 - "$(ls "$SB"/kara/*.vi.srt)" <<'PY' || fail "phụ đề từng chữ: .srt câu thường sai"
import sys
t = open(sys.argv[1], encoding="utf-8").read()
assert "chào mọi người" in t.lower() and "-->" in t, t[:300]
PY
fi
python3 - "$VW/settings.json" "$SB" <<'PY'
import json, sys, subprocess
p, d = sys.argv[1], sys.argv[2]
subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "lavfi", "-i", "color=c=red:s=128x128", "-frames:v", "1", d + "/logo.png"], check=True)
subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "lavfi", "-i", "color=c=blue:s=1280x720:r=25", "-t", "2", "-c:v", "libx264", d + "/intro.mp4"], check=True)
s = json.load(open(p))
s["brand"] = {"logo": d + "/logo.png", "pos": 0, "size": 12, "intro": d + "/intro.mp4", "outro": "", "name": "@kenhmau", "nameSec": 3}
json.dump(s, open(p, "w"))
PY
TVA_DATA=$VW "$CLI" --process "brand=lino" "$SB/short.mp4" --out "$SB/brand" > "$SB/br.log" 2>&1 || { cat "$SB/br.log"; fail "brand lỗi"; }
BR=$(ls "$SB"/brand/*.mp4 | head -1)
python3 - "$BR" <<'PY' || fail "nhận diện kênh: thiếu mở đầu / logo"
import json, subprocess, sys
f = sys.argv[1]
d = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", f], capture_output=True, text=True).stdout)
assert 13.5 < d < 14.6, d   # 2 giây mở đầu + 12 giây video
raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-ss", "5", "-i", f, "-frames:v", "1", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True).stdout
W = 640
# logo đỏ góc trên phải
red = sum(1 for y in range(10, 90) for x in range(W - 100, W - 10) if raw[(y * W + x) * 3] > 200 and raw[(y * W + x) * 3 + 1] < 80)
assert red > 1500, red
PY
TVA_DATA=$VW "$CLI" --process "crop=9:16@auto" "$SB/short.mp4" --out "$SB/ref" > "$SB/rf.log" 2>&1 || { cat "$SB/rf.log"; fail "crop=9:16@auto lỗi"; }
[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "$(ls "$SB"/ref/*.mp4 | head -1)")" = "202,360" ] || fail "khung tự canh phải ra 9:16"
grep -q "tự giữ người nói" "$SB/rf.log" || { cat "$SB/rf.log"; fail "không báo khung tự giữ người nói"; }
# {chapters} trong mô tả khi đăng (video chưa có phụ đề → tự nhận dạng)
CH=$W/ch
mkdir -p "$CH/tools"
for t in yt-dlp ffmpeg ffprobe; do ln -sf "$(command -v $t)" "$CH/tools/$t"; done
cp -r "$W/ut/data/upload-accounts" "$CH/"
cat > "$CH/rules.json" <<J
[{"name":"Đăng","folder":"","file":"x","mp4":true,"upload":false,"dests":",$VID,","uploadTitle":"{title}","uploadDesc":"Mục lục:\n{chapters}","noDupPost":false}]
J
cp "$SB/talk.mp4" "$CH/talk2.mp4"
TVA_DATA=$CH TVA_VIMEO_API=http://127.0.0.1:$UPP/vimeo "$CLI" --upload "$CH/talk2.mp4" --rule "Đăng" > "$CH/run.log" 2>&1 || { cat "$CH/run.log"; fail "đăng có {chapters} lỗi"; }
python3 - "$W/ut/log.jsonl" <<'PY' || fail "{chapters} chưa vào mô tả"
import json, sys
d = [json.loads(l) for l in open(sys.argv[1]) if '"step": "create"' in l and '"vimeo"' in l][-1]["desc"]
assert d.startswith("Mục lục:\n00:00 Chào mọi người"), d
assert "\n00:44 Đầu tiên là phần thiết kế" in d and "\n01:22 " in d, d
print(d)
PY
[ -f "$CH/talk2.vi.srt" ] || fail "phụ đề nhận dạng lúc đăng phải giữ cạnh video"
unset TVA_WHISPER
echo "✅ Phụ đề tự động + chương OK"

echo "== 6d. Cắt clip nổi bật – tự tìm đoạn tiếng to / chuyển cảnh, cắt dọc 9:16 =="
HL=$W/hl
mkdir -p "$HL"
# 90 giây: tiếng nhỏ, riêng 50–60 giây tiếng to
ffmpeg -loglevel error -f lavfi -i "testsrc2=size=640x360:rate=25:d=90" -f lavfi -i "sine=f=300:d=90" \
  -filter_complex "[1:a]volume='if(between(t,50,60),1.0,0.05)':eval=frame[a]" -map 0:v -map "[a]" -c:v libx264 -preset ultrafast -c:a aac "$HL/live.mp4"
OUT=$("$CLI" --highlights "$HL/live.mp4" --count 2 --sec 20) || fail "--highlights lỗi: $OUT"
echo "$OUT"
python3 - "$OUT" <<'PY' || fail "gợi ý đầu không chứa đoạn tiếng to (50–60 giây)"
import sys, re
best = max(sys.argv[1].splitlines(), key=lambda l: int(re.search(r"(\d+)/100", l).group(1)))
a, b = re.findall(r"(\d+):(\d\d)", best)[:2]
s, e = int(a[0]) * 60 + int(a[1]), int(b[0]) * 60 + int(b[1])
assert s <= 50 and e >= 60 and e - s == 20, best
PY
"$CLI" --process "highlights=2x20;crop=9:16;scale=480" "$HL/live.mp4" > "$HL/p.log" 2>&1 || { cat "$HL/p.log"; fail "--process highlights lỗi"; }
N=$(ls "$HL" | grep -c ' - clip [12]\.mp4$' || true)
[ "$N" -eq 2 ] || { ls "$HL"; fail "phải ra đúng 2 clip (có $N)"; }
for f in "$HL"/*' - clip '*.mp4; do
  WH=$(ffprobe -v error -select_streams v -show_entries stream=width,height -of csv=p=0 "$f")
  D=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$f")
  [ "$WH" = "480,854" ] || fail "clip phải dọc 480×854 (có $WH)"
  python3 -c "import sys; assert 19 <= float('$D') <= 21" || fail "clip phải dài 20 giây (có $D)"
done
echo "✅ Clip nổi bật OK"

echo "== 6e. Tự dọn ổ đĩa – chỉ video đã đăng xong, trong thư mục lưu, quá hạn ngày =="
CL=$W/cl
mkdir -p "$CL/data" "$CL/out" "$CL/other"
for f in old-posted old-posted2 old-unposted old-waiting new-posted; do head -c 2048 /dev/urandom > "$CL/out/$f.mp4"; done
echo "1" > "$CL/out/old-posted.vi.srt"
head -c 2048 /dev/urandom > "$CL/other/outside.mp4"
python3 - "$CL" <<'PY'
import json, os, sys, datetime
d = sys.argv[1]
old = (datetime.datetime.now() - datetime.timedelta(days=40)).strftime("%Y-%m-%dT%H:%M:%S")
new = (datetime.datetime.now() - datetime.timedelta(days=2)).strftime("%Y-%m-%dT%H:%M:%S")
json.dump({"outputDir": d + "/out", "cleanMode": 2, "cleanDays": 30, "trackViews": False}, open(d + "/data/settings.json", "w"))
rows = [("old-posted", old, {"upload": "https://youtu.be/a"}), ("old-posted2", old, {"links": "Vimeo|https://vimeo.com/1"}),
        ("old-unposted", old, {}), ("old-waiting", old, {"upload": "https://youtu.be/b", "retry": {"at": new, "rule": "x", "dests": ",v1,"}}),
        ("new-posted", new, {"upload": "https://youtu.be/c"})]
with open(d + "/data/history.jsonl", "w") as f:
    for n, t, extra in rows:
        f.write(json.dumps(dict({"time": t, "kind": "video", "title": n, "file": d + "/out/" + n + ".mp4", "status": "done"}, **extra)) + "\n")
    f.write(json.dumps({"time": old, "kind": "video", "title": "x", "file": d + "/other/outside.mp4", "status": "done", "upload": "https://youtu.be/d"}) + "\n")
PY
OUT=$(TVA_DATA=$CL/data "$CLI" --cleanup --dry-run) || fail "--cleanup --dry-run lỗi: $OUT"
echo "$OUT"
[ "$(echo "$OUT" | grep -c '\.mp4')" -eq 2 ] || fail "dự kiến dọn đúng 2 video"
[ -f "$CL/out/old-posted.mp4" ] || fail "--dry-run không được xóa"
TVA_DATA=$CL/data "$CLI" --cleanup > "$CL/run.log" 2>&1 || { cat "$CL/run.log"; fail "--cleanup lỗi"; }
[ ! -e "$CL/out/old-posted.mp4" ] && [ ! -e "$CL/out/old-posted2.mp4" ] && [ ! -e "$CL/out/old-posted.vi.srt" ] || fail "chưa xóa video đã đăng quá hạn (kèm phụ đề)"
for f in out/old-unposted out/old-waiting out/new-posted other/outside; do [ -f "$CL/$f.mp4" ] || fail "không được xóa $f.mp4"; done
grep -q ';delete;' "$CL/data/cleanup-log.csv" || fail "chưa ghi nhật ký dọn"
echo "✅ Tự dọn ổ đĩa OK"

echo "== 6f. Live TikTok – lấy link luồng: nét nhất (H.264 / H.265), cài đặt Ưu tiên H.264, kênh chỉ phát H.265, dự phòng room/info =="
TKP=$((PORT + 11))
TK=$W/tk
mkdir -p "$TK/lib"
python3 "$ROOT/tests/fake_tiktok.py" "$TKP" &
fpc -O1 -dTVA_CONSOLE -Fu"$ROOT/src" -FU"$TK/lib" -o"$TK/tiktest" "$ROOT/tests/tiktest.lpr" >/dev/null || fail "không biên dịch được tiktest"
sleep 1
tk() { TVA_HEVC_FLV=${HEVC:-1} TVA_DATA=$TK/data TVA_TIKTOK_WEB=http://127.0.0.1:$TKP TVA_TIKTOK_WEBCAST=http://127.0.0.1:$TKP "$TK/tiktest" "$@"; }
tk h264 | grep -q 'live=1 hevc=1 age=0 url=http://fake/hevc_origin.flv' || { tk h264; fail "mặc định phải lấy luồng nét nhất (H.265 bản gốc)"; }
tk h264 h264 | grep -q 'live=1 hevc=0 age=0 url=http://fake/h264_hd.flv' || { tk h264 h264; fail "Ưu tiên H.264 phải lấy H.264"; }
HEVC=0 tk h264 | grep -q 'hevc=0 age=0 url=http://fake/h264_hd.flv' || { HEVC=0 tk h264; fail "ffmpeg cũ (không đọc FLV H.265) phải lấy H.264"; }
tk same | grep -q 'hevc=0 age=0 url=http://fake/h264_hd.flv' || { tk same; fail "chất lượng bằng nhau phải lấy H.264"; }
tk hevc | grep -q 'live=1 hevc=1 age=0 url=http://fake/hevc_sd.flv' || { tk hevc; fail "kênh chỉ phát H.265 phải lấy hevcStreamData"; }
tk none | grep -q 'url=http://fake/roominfo_sd1.flv' || { tk none; fail "không có link → phải hỏi room/info"; }
# live giới hạn độ tuổi (18+): chưa đăng nhập → AgeLimited, có cookie sessionid → lấy được luồng
tk age | grep -q 'live=1 hevc=0 age=1 url= ' || { tk age; fail "live 18+ chưa đăng nhập phải báo giới hạn độ tuổi"; }
printf '# Netscape HTTP Cookie File\n127.0.0.1\tFALSE\t/\tFALSE\t0\tsessionid\tabc\n' > "$TK/ck.txt"
tk age x "$TK/ck.txt" | grep -q 'url=http://fake/roominfo_sd1.flv' || { tk age x "$TK/ck.txt"; fail "live 18+ có cookie đăng nhập phải lấy được luồng"; }
# file cookie JSON (Cookie-Editor) / thiếu dòng đầu Netscape → app tự chuyển (yt-dlp báo "does not look like a Netscape format cookies file")
printf '[{"domain":"127.0.0.1","hostOnly":true,"name":"sessionid","path":"/","secure":false,"value":"abc"}]' > "$TK/ck.json"
tk age x "$TK/ck.json" | grep -q 'url=http://fake/roominfo_sd1.flv' || { tk age x "$TK/ck.json"; fail "cookie JSON phải được chuyển sang Netscape"; }
printf '127.0.0.1\tFALSE\t/\tFALSE\t0\tsessionid\tabc\n' > "$TK/ck-nohdr.txt"
tk age x "$TK/ck-nohdr.txt" | grep -q 'url=http://fake/roominfo_sd1.flv' || { tk age x "$TK/ck-nohdr.txt"; fail "cookies.txt thiếu dòng đầu phải dùng được"; }
echo "✅ Link luồng live TikTok OK"

echo "== 7. Tự thêm tvideoauto vào cấu hình trợ lý AI (HOME giả – skill tkit-link mục 7a) =="
H=$W/mcphome; mkdir -p $H/.config/Claude $H/.cursor $H/.codex
printf '{"preferences":{"z":1.25,"mcpServers":{"tvideoauto":{}}}}\n{"mcpServers":{"x":{"command":"y"}}}\n' > $H/.config/Claude/claude_desktop_config.json
printf 'model = "m"\n' > $H/.codex/config.toml
HOME=$H XDG_CONFIG_HOME= PATH=/usr/bin:/bin TVA_DATA=$W/mcpdata "$CLI" --mcp-install all > $W/mi.txt || { cat $W/mi.txt; fail "--mcp-install lỗi"; }
python3 -c "import json,sys; d=json.load(open(sys.argv[1])); assert d['mcpServers']['tvideoauto']['args']==['--mcp'] and 'x' in d['mcpServers'] and 'mcpServers' not in d['preferences'] and d['preferences']['z']==1.25, d" $H/.config/Claude/claude_desktop_config.json || fail "--mcp-install Claude Desktop sai"
python3 -c "import json,sys; assert 'tvideoauto' in json.load(open(sys.argv[1]))['mcpServers']" $H/.cursor/mcp.json && grep -q '^\[mcp_servers.tvideoauto\]' $H/.codex/config.toml || fail "--mcp-install Cursor / Codex sai"
ls $H/.config/Claude/ | grep -q 'claude_desktop_config.json.bak-tva-' || fail "chưa sao lưu tệp cấu hình cũ"
HOME=$H XDG_CONFIG_HOME= PATH=/usr/bin:/bin TVA_DATA=$W/mcpdata TVA_LANG=vi "$CLI" --mcp-clients | grep -q '^claude-desktop .*đã thêm' || fail "--mcp-clients sai"
HOME=$H XDG_CONFIG_HOME= PATH=/usr/bin:/bin TVA_DATA=$W/mcpdata "$CLI" --mcp-uninstall cursor > /dev/null && ! grep -q tvideoauto $H/.cursor/mcp.json || fail "--mcp-uninstall sai"
echo "✅ Thêm vào trợ lý AI OK"

echo "== 8. File chẩn đoán (--diag): có thông tin, không lộ mã bí mật =="
DG=$W/diagdata; mkdir -p $DG
printf '{"lang":"vi","telegramToken":"123:SECRETTG","googleClientSecret":"GOCSPX-SECRET","mcpToken":"tva_SECRETMCP","proxy":"http://u:pw@h:1"}\n' > $DG/settings.json
( cd $W && TVA_DATA=$DG "$CLI" --diag diag.zip > /dev/null ) || fail "--diag lỗi"
python3 - "$W/diag.zip" <<'PY' || fail "file chẩn đoán sai (thiếu thông tin hoặc lộ mã bí mật)"
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); names = z.namelist()
assert 'chan-doan.txt' in names and 'settings.json' in names, names
blob = b''.join(z.read(n) for n in names).decode('utf-8')
for bad in ('SECRETTG', 'GOCSPX-SECRET', 'SECRETMCP', 'u:pw@'):
    assert bad not in blob, bad
assert 'tVideoAuto' in blob and 'yt-dlp' in blob
PY
echo "✅ File chẩn đoán OK"

echo "== 9. Threads (bản máy tính – trang nhúng công khai, link Chia sẻ, bản cao nhất) =="
TH=$W/threads; mkdir -p $TH/v $TH/data $TH/out
cp "$W/srv/clip.mp4" $TH/v/h720.mp4; cp "$W/srv/clip2.mp4" $TH/v/s480.mp4; cp "$W/srv/th.png" $TH/v/th.png
THP=$((PORT + 37))
python3 "$ROOT/tests/fake_threads.py" $THP $TH/v & sleep 1
TVA_DATA=$TH/data TVA_THREADS_BASE=http://127.0.0.1:$THP "$CLI" --download "https://www.threads.com/share/ShareTh01" --out $TH/out > $TH/d1.log 2>&1 || { cat $TH/d1.log; fail "tải Threads (link chia sẻ) lỗi"; }
F=$(find $TH/out -name '*.mp4' | head -1)
[ -n "$F" ] || { cat $TH/d1.log; fail "Threads: không có file"; }
echo "$F" | grep -q 'Bài Threads mẫu & tVideoAuto' || fail "Threads: tên file phải là tiêu đề bài (không dính giờ đăng): $F"
[ "$(stat -c%s "$F")" = "$(stat -c%s $TH/v/h720.mp4)" ] || fail "Threads: phải tải bản 720p (cao nhất)"
TVA_DATA=$TH/data TVA_THREADS_BASE=http://127.0.0.1:$THP "$CLI" --download "https://www.threads.net/@kenh.th/post/THvid0001" --out $TH/out > $TH/d2.log 2>&1 || true
[ "$(find $TH/out -name '*.mp4' | wc -l)" = 1 ] || fail "Threads: tải lại cùng bài phải bỏ qua (chống trùng)"
TVA_DATA=$TH/data TVA_THREADS_BASE=http://127.0.0.1:$THP "$CLI" --download "https://www.threads.com/@kenh.th/post/THsrc0001" --out $TH/out > $TH/d4.log 2>&1 || { cat $TH/d4.log; fail "Threads: trang nhúng kiểu <source> lỗi"; }
find $TH/out -name '*nguồn source*.mp4' | grep -q . || { cat $TH/d4.log; fail "Threads: không tải được video trong thẻ <source>"; }
TVA_DATA=$TH/data TVA_THREADS_BASE=http://127.0.0.1:$THP "$CLI" --download "https://www.threads.com/@kenh.th/post/THimg0001" --out $TH/out > $TH/d3.log 2>&1 || true
grep -qi 'không có video\|no video' $TH/d3.log || { cat $TH/d3.log; fail "Threads: bài chỉ có ảnh phải báo rõ"; }
echo "✅ Threads OK"

echo "== 10. Extension trình duyệt tKit tinsoftware (Native Messaging) – tva.download → hộp thư inbox → Hàng đợi; tva.queue; --browser-install =="
NM=$W/nm; mkdir -p $NM/data/tools $NM/out $NM/home
for t in yt-dlp ffmpeg ffprobe; do ln -sf "$(command -v $t)" $NM/data/tools/$t; done
python3 -c "import json,sys; json.dump({'outputDir': sys.argv[1], 'telegramOn': False}, open(sys.argv[2], 'w'))" $NM/out $NM/data/settings.json
# trình duyệt chạy bản dòng lệnh với tham số chrome-extension://<id>/ (Firefox: <tệp khai báo> tkit@tinsoftware.net) – khung tin 4 byte độ dài + JSON
cat > $NM/nm.py <<'PY'
import json, struct, subprocess, sys
def enc(o):
    b = json.dumps(o).encode(); return struct.pack('<I', len(b)) + b
msgs = [dict(m, lang='vi') for m in json.loads(sys.argv[2])]
args = [sys.argv[1], 'chrome-extension://nijjajgpikhdjfnophlofihfamkgcmfd/'] if len(sys.argv) < 4 else [sys.argv[1], '/x/net.tinsoftware.tva.json', 'tkit@tinsoftware.net']
p = subprocess.run(args, input=b''.join(enc(m) for m in msgs), capture_output=True, timeout=60)
d = p.stdout; i = 0
while i < len(d):
    n = struct.unpack('<I', d[i:i + 4])[0]; print(d[i + 4:i + 4 + n].decode()); i += 4 + n
PY
export TVA_TEST_NOLAUNCH=1
TVA_DATA=$NM/data python3 $NM/nm.py "$CLI" '[{"id":1,"method":"tkit.hello"},
 {"id":2,"method":"tva.download","params":{"value":"http://127.0.0.1:'$PORT'/clip.mp4"}},
 {"id":3,"method":"tva.download","params":{"value":"file:///etc/passwd"}},
 {"id":4,"method":"tva.download","params":{"value":"https://example.com/v","rule":"Không có quy tắc này"}},
 {"id":5,"method":"tkit.status"},{"id":6,"method":"tkit.open","params":{"page":"khong-co"}},{"id":7,"method":"khong.co"}]' > $NM/o1.txt 2>&1
grep -q '"key" : "tva"' $NM/o1.txt && grep -q '"tva.download"' $NM/o1.txt && grep -q '"id" : "queue"' $NM/o1.txt || { cat $NM/o1.txt; fail "native host: tkit.hello thiếu key / actions / pages"; }
grep -q '"id" : 2, "result" : { "title" : "Đã gửi sang tVideoAuto"' $NM/o1.txt || { cat $NM/o1.txt; fail "native host: tva.download không trả kết quả"; }
grep -q '"id" : 3, "error" : { "code" : "bad_params"' $NM/o1.txt || { cat $NM/o1.txt; fail "native host: link không phải http(s) phải bị từ chối"; }
grep -q '"id" : 4, "error" : { "code" : "bad_params"' $NM/o1.txt || { cat $NM/o1.txt; fail "native host: quy tắc không có phải bị từ chối"; }
grep -q 'tVideoAuto chưa chạy' $NM/o1.txt || { cat $NM/o1.txt; fail "native host: tkit.status khi app chưa chạy"; }
grep -q '"id" : 6, "error" : { "code" : "bad_params"' $NM/o1.txt && grep -q '"code" : "unknown_method"' $NM/o1.txt || { cat $NM/o1.txt; fail "native host: trang / lệnh lạ"; }
[ "$(ls $NM/data/inbox/*.json | wc -l)" = 1 ] && grep -q "127.0.0.1:$PORT/clip.mp4" $NM/data/inbox/*.json || fail "tva.download phải ghi đúng 1 tệp inbox"
# --watch (giữ khoá một phiên như app giao diện) nhận link trong inbox → Hàng đợi → tải xong; trạng thái cho popup extension
TVA_DATA=$NM/data "$CLI" --watch > $NM/w.log 2>&1 & WP=$!
for i in $(seq 1 40); do sleep 0.5; find $NM/out -name '*.mp4' | grep -q . && break; done
TVA_DATA=$NM/data python3 $NM/nm.py "$CLI" '[{"id":8,"method":"tva.download","params":{"value":"http://127.0.0.1:'$PORT'/clip2.mp4"}},{"id":9,"method":"tva.queue"},{"id":10,"method":"tkit.status"}]' firefox > $NM/o2.txt 2>&1
for i in $(seq 1 40); do sleep 0.5; [ "$(find $NM/out -name '*.mp4' | wc -l)" -ge 2 ] && break; done
sleep 1
kill $WP 2>/dev/null; wait $WP 2>/dev/null || true
grep -q 'Nhận link từ trình duyệt' $NM/w.log || { cat $NM/w.log; fail "--watch không nhận link từ inbox"; }

[ "$(find $NM/out -name '*.mp4' | wc -l)" -ge 2 ] || { cat $NM/w.log; fail "link gửi từ extension không được tải"; }
[ -z "$(ls -A $NM/data/inbox)" ] || fail "inbox phải trống sau khi app nhận"
grep -q 'đang chạy – link vào Hàng đợi' $NM/o2.txt || { cat $NM/o2.txt; fail "native host (Firefox): app đang chạy phải báo đã gửi vào Hàng đợi"; }
grep -q '"id" : 9, "result" : { "title" : "Hàng đợi tVideoAuto"' $NM/o2.txt && grep -q '"rows"' $NM/o2.txt || { cat $NM/o2.txt; fail "tva.queue phải trả bảng rows"; }
python3 -c "import json,sys; d=json.load(open(sys.argv[1])); assert len(d['jobs'])>=2 and all('title' in j and 'state' in j and 'pct' in j for j in d['jobs']), d" $NM/data/queue-status.json || fail "queue-status.json sai"
! grep -qi 'cookie\|token\|password' $NM/o1.txt $NM/o2.txt || fail "native host không được trả cookie / token / mật khẩu"
# TikTok Shop: yt-dlp chỉ thấy nhạc nền (ở đây: file nhạc máy chủ giả) → extension gửi kèm link file video trình phát đang dùng → app tải thẳng file đó
ffmpeg -loglevel error -y -f lavfi -i sine=frequency=500 -t 3 "$W/srv/shop.mp3"
ffmpeg -loglevel error -y -f lavfi -i testsrc=size=576x1024:rate=25 -f lavfi -i sine=frequency=300 -t 4 -c:v libx264 -c:a aac "$W/srv/shopvid.mp4"
n0=$(find $NM/out -name '*.mp4' | wc -l)
export TVA_TEST_MEDIA_HOST=127.0.0.1:$PORT
TVA_DATA=$NM/data python3 $NM/nm.py "$CLI" '[{"id":11,"method":"tva.download","params":{"value":"http://127.0.0.1:'$PORT'/shop.mp3","media":"http://127.0.0.1:'$PORT'/shopvid.mp4","ua":"Mozilla/5.0 test"}}]' > $NM/o3.txt 2>&1
grep -q '"media" : "http://127.0.0.1:'$PORT'/shopvid.mp4"' $NM/data/inbox/*.json || { cat $NM/o3.txt; fail "tva.download phải ghi link file video (media) vào inbox"; }
TVA_DATA=$NM/data "$CLI" --watch > $NM/w3.log 2>&1 & WP=$!
for i in $(seq 1 60); do sleep 0.5; [ "$(find $NM/out -name '*.mp4' | wc -l)" -gt $n0 ] && break; done
sleep 1
kill $WP 2>/dev/null; wait $WP 2>/dev/null || true
unset TVA_TEST_MEDIA_HOST
[ "$(find $NM/out -name '*.mp4' | wc -l)" -gt $n0 ] || { cat $NM/w3.log; fail "chỉ có nhạc nền + media từ extension: app phải tải thẳng file video"; }
! find $NM/out -name '*.mp3' | grep -q . || fail "không được lưu file nhạc thay video"
echo "✅ TikTok Shop (file video từ extension) OK"
unset TVA_TEST_NOLAUNCH
HOME=$NM/home XDG_CONFIG_HOME= TVA_DATA=$NM/data "$CLI" --browser-install chromium > $NM/bi.txt 2>&1 || { cat $NM/bi.txt; fail "--browser-install lỗi"; }
F=$NM/home/.config/chromium/NativeMessagingHosts/net.tinsoftware.tva.json
python3 -c "import json,sys; d=json.load(open(sys.argv[1])); assert d['name']=='net.tinsoftware.tva' and d['type']=='stdio' and d['allowed_origins']==['chrome-extension://nijjajgpikhdjfnophlofihfamkgcmfd/'] and d['path'].endswith('cli'), d" $F || fail "tệp khai báo Native Messaging sai"
HOME=$NM/home XDG_CONFIG_HOME= TVA_DATA=$NM/data "$CLI" --browser-status | grep -q 'Chromium *đã kết nối' || fail "--browser-status phải báo Chromium đã kết nối"
HOME=$NM/home XDG_CONFIG_HOME= TVA_DATA=$NM/data "$CLI" --browser-uninstall chromium > /dev/null 2>&1
[ ! -f $F ] || fail "--browser-uninstall còn tệp khai báo"
echo "✅ Extension trình duyệt OK"

echo "== 11. Kiểm tra trước khi đăng (luật từng nơi đăng) + thư mục nóng =="
PF=$W/preflight
mkdir -p $PF/hot $PF/data
ffmpeg -loglevel error -y -f lavfi -i testsrc=size=1280x720:rate=30 -f lavfi -i sine=frequency=440 -t 2 -c:v libvpx-vp9 -c:a libopus $PF/short.webm
set +e
"$CLI" --preflight $PF/short.webm > $PF/o.txt 2>&1; rc=$?
set -e
[ $rc = 1 ] || { cat $PF/o.txt; fail "--preflight phải trả mã 1 khi có nơi từ chối"; }
grep -q '❌ Instagram: .*ngắn hơn mức tối thiểu.*vp9 không được nhận' $PF/o.txt || { cat $PF/o.txt; fail "--preflight: Instagram phải chặn video 2 giây VP9"; }
grep -q '✅ YouTube' $PF/o.txt || { cat $PF/o.txt; fail "--preflight: YouTube nhận video này"; }
# thư mục nóng: file video đứng yên → vào Hàng đợi một lần; file không phải video bỏ qua
cp $PF/short.webm $PF/hot/a.webm; touch -d '1 minute ago' $PF/hot/a.webm; echo x > $PF/hot/note.txt
echo "{\"hotDir\":\"$PF/hot\",\"monitorOn\":false,\"trackViews\":false}" > $PF/data/settings.json
TVA_DATA=$PF/data timeout 75 "$CLI" --watch > $PF/w.log 2>&1 || true
grep -q 'Thư mục nóng: nhận "a.webm"' $PF/w.log || { cat $PF/w.log; fail "thư mục nóng không nhận file"; }
[ "$(grep -c 'Thư mục nóng' $PF/w.log)" = 1 ] || { cat $PF/w.log; fail "thư mục nóng chỉ nhận mỗi file một lần"; }
grep -q 'a.webm|' $PF/data/hotfolder-done.txt || fail "hotfolder-done.txt phải ghi file đã nhận"
echo "✅ Kiểm tra trước khi đăng + thư mục nóng OK"

echo "== 12. Gợi ý tiêu đề & hashtag bằng AI (máy chủ Claude giả – khoá API trong file header, đầu ra có cấu trúc, từ chối) =="
AI=$W/ai; mkdir -p $AI/data
python3 "$ROOT/tests/fake_ai.py" 48771 $AI/log.jsonl & AIPID=$!
sleep 1
ffmpeg -loglevel error -y -f lavfi -i testsrc=size=320x240:rate=10 -t 1 $AI/clip.mp4
printf '1\n00:00:00,000 --> 00:00:02,000\nchào mọi người, hôm nay mình mở hộp sản phẩm mới\n' > $AI/clip.vi.srt
set +e
TVA_DATA=$AI/data TVA_AI_API=http://127.0.0.1:48771/v1/messages "$CLI" --ai-suggest $AI/clip.mp4 > $AI/o0.txt 2>&1; rc0=$?
echo '{"aiKey":"b64:c2stdGVzdA=="}' > $AI/data/settings.json
TVA_DATA=$AI/data TVA_AI_API=http://127.0.0.1:48771/v1/messages "$CLI" --ai-suggest $AI/clip.mp4 --title "Mở hộp máy mới" --target "YouTube Shorts" > $AI/o1.txt 2>&1; rc1=$?
TVA_DATA=$AI/data TVA_AI_API=http://127.0.0.1:48771/v1/messages "$CLI" --ai-suggest $AI/clip.mp4 --title "REFUSE" > $AI/o2.txt 2>&1; rc2=$?
echo '{"aiKey":"b64:c2stc2Fp"}' > $AI/data/settings.json
TVA_DATA=$AI/data TVA_AI_API=http://127.0.0.1:48771/v1/messages "$CLI" --ai-suggest $AI/clip.mp4 > $AI/o3.txt 2>&1; rc3=$?
set -e
kill $AIPID 2>/dev/null || true
[ $rc0 = 1 ] && grep -q 'Chưa có khoá API' $AI/o0.txt || { cat $AI/o0.txt; fail "--ai-suggest không có khoá phải báo"; }
[ $rc1 = 0 ] && grep -q '^1\. Mở hộp sản phẩm mới' $AI/o1.txt && grep -q '#review' $AI/o1.txt || { cat $AI/o1.txt; fail "--ai-suggest phải in 5 tiêu đề + hashtag (thêm # khi thiếu)"; }
python3 - $AI/log.jsonl <<'PY' || fail "yêu cầu gửi tới Claude sai dạng"
import json, sys
r = [json.loads(l) for l in open(sys.argv[1])][0]
assert r["key"] == "sk-test" and r["ver"] == "2026-10-21" and r["beta"] == "server-side-fallback-2026-07-01", r
assert r["model"] == "claude-opus-5-6" and r["fallbacks"] == "default", r
assert r["oc"]["effort"] == "low" and r["oc"]["format"]["type"] == "json_schema", r
assert "mở hộp sản phẩm mới" in r["text"] and "YouTube Shorts" in r["text"], r["text"]
PY
grep -q 'sk-test' $AI/data/*.txt 2>/dev/null && fail "file header chứa khoá phải bị xoá"
ls $AI/data | grep -q '^ai-' && fail "file tạm ai-* phải bị xoá"
[ $rc2 = 1 ] && grep -q 'AI từ chối' $AI/o2.txt || { cat $AI/o2.txt; fail "stop_reason refusal phải báo rõ"; }
[ $rc3 = 1 ] && grep -q 'Khoá API không hợp lệ' $AI/o3.txt || { cat $AI/o3.txt; fail "401 phải báo khoá sai"; }
echo "✅ Gợi ý AI OK"

echo "== 13. Thống kê chung mọi nền tảng + xuất CSV (--stats) =="
ST=$W/stats; mkdir -p $ST/data
python3 - $ST/data/history.jsonl <<'PY'
import json, sys, datetime
now = datetime.datetime.now()
t = lambda d: (now - datetime.timedelta(days=d)).strftime('%Y-%m-%dT%H:%M:%S')
rows = [
  dict(time=t(1), status='done', channel='@kenhmau', title='Món ngon Tập 1', upload='https://youtu.be/AAA',
       links='Vimeo chính|https://vimeo.com/1\nTikTok mẫu|https://www.tiktok.com/@kenhmau/video/2\nDrive|gdrive:/a.mp4', yt=dict(at=t(1), acc='x', d1=120, d7=-1)),
  dict(time=t(3), status='done', channel='@kenhmau', title='Món ngon Tập 2', upload='https://youtu.be/BBB', yt=dict(at=t(3), acc='x', d1=300, d7=900)),
  dict(time=t(5), status='done', channel='Kênh B', title='Video "B, có phẩy"', links='Telegram|https://t.me/kenh/5'),
  dict(time=t(6), status='failed', channel='Kênh B', title='lỗi'),
  dict(time=t(40), status='done', channel='Kênh B', title='cũ', upload='https://youtu.be/CCC'),
]
open(sys.argv[1], 'w').write('\n'.join(json.dumps(r, ensure_ascii=False) for r in rows) + '\n')
PY
TVA_DATA=$ST/data "$CLI" --stats --csv $ST/o.csv > $ST/o.txt 2>&1 || { cat $ST/o.txt; fail "--stats lỗi"; }
grep -q 'Đã tải: 3 · Đã đăng: 3 · Lỗi: 1' $ST/o.txt || { cat $ST/o.txt; fail "--stats: đếm sai (30 ngày)"; }
grep -q 'trung bình 210 lượt xem sau 24 giờ (2 video) · 900 sau 7 ngày' $ST/o.txt || { cat $ST/o.txt; fail "--stats: lượt xem YouTube sai"; }
grep -Eq '^  YouTube +2$' $ST/o.txt && grep -Eq '^  Vimeo +1$' $ST/o.txt || { cat $ST/o.txt; fail "--stats: đếm theo nền tảng sai"; }
python3 - $ST/o.csv <<'PY' || fail "CSV sai"
import csv, sys
rows = list(csv.DictReader(open(sys.argv[1], encoding='utf-8-sig')))
assert len(rows) == 3, rows
b = [r for r in rows if r['channel'] == 'Kênh B'][0]
assert b['title'] == 'Video "B, có phẩy"' and b['platforms'] == 'Telegram', b
a = [r for r in rows if r['title'] == 'Món ngon Tập 1'][0]
assert a['platforms'] == 'YouTube Vimeo TikTok Lưu trữ' and a['views_24h'] == '120' and a['views_7d'] == '', a
PY
TVA_DATA=$ST/data "$CLI" --stats --days 0 | grep -q 'Đã tải: 4' || fail "--stats --days 0 phải tính mọi thời gian"
echo "✅ Thống kê + CSV OK"
