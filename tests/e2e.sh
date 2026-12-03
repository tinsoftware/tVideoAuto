#!/usr/bin/env bash
# tVideoAuto – chạy thử trọn quy trình bằng máy chủ video giả trên 127.0.0.1 (không cần mạng ngoài).
#  1. Tải 1 video → đặt tên / thư mục theo quy tắc → lần 2 phải bỏ qua (chống trùng).
#  2. Livestream HLS giả: phát 20 giây, ngắt 10 giây, phát lại 35 giây → --watch phải ghi và nối thành 1 file MP4.
# Cần: bin/tvacli, ffmpeg, ffprobe, yt-dlp, python3.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
CLI=$ROOT/bin/tvacli
W=$(mktemp -d)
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
[{"name":"Mặc định","folder":"{group}/{channel}/{yyyy}-{mm}","file":"{channel} {date} {time}","mp4":true,"minLiveSec":5,"mergeGapMin":1,"splitMin":0,"upload":false}]
J
cat > "$TVA_DATA/channels.json" <<J
[{"id":"t1","enabled":true,"platform":"other","handle":"","url":"http://127.0.0.1:$PORT/live/index.m3u8","name":"Kênh Thử","group":"Nhóm A","live":true,"new":false,"quality":"best","rule":"Mặc định","liveEverySec":15,"newEveryMin":30,"hours":"","baseline":false,"note":""}]
J

ffmpeg -loglevel error -f lavfi -i testsrc=size=640x360:rate=25 -f lavfi -i sine=frequency=440 -t 4 \
  -c:v libx264 -c:a aac "$W/srv/clip.mp4"
(cd "$W/srv" && exec python3 -m http.server "$PORT" --bind 127.0.0.1 >/dev/null 2>&1) &
sleep 1

fail() { echo "❌ $*"; exit 1; }
# phần 1 dài tối đa 20 giây → file > 26 giây chứng tỏ đã nối được phần 2

echo "== 1. Tải video =="
"$CLI" --download "http://127.0.0.1:$PORT/clip.mp4" --out "$OUT" | tee "$W/d1.log"
N=$(find "$OUT" -name '*.mp4' | wc -l)
[ "$N" = 1 ] || fail "cần 1 file MP4, có $N"
find "$OUT" -name '*.mp4'
"$CLI" --download "http://127.0.0.1:$PORT/clip.mp4" --out "$OUT" | tee "$W/d2.log"
[ "$(find "$OUT" -name '*.mp4' | wc -l)" = 1 ] || fail "tải trùng"
echo "✅ Tải + chống trùng OK"

echo "== 2. Ghi livestream bị ngắt giữa chừng =="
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
"$CLI" --watch --out "$LOUT" > "$W/watch.log" 2>&1 &
WP=$!
for i in $(seq 1 60); do
  sleep 5
  F=$(find "$LOUT" -name '*.mp4' -not -path '*/.tva-work/*' | head -1)
  [ -n "$F" ] && break
done
sleep 2
kill $WP 2>/dev/null || true
cat "$W/watch.log"
[ -n "${F:-}" ] || fail "không có file live"
D=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$F" | cut -d. -f1)
echo "File live: $F (${D}s)"
[ "$D" -ge 26 ] || fail "file live quá ngắn (${D}s) – chưa nối được 2 phần"
case "$F" in *"Nhóm A/Kênh Thử/"*) ;; *) fail "sai thư mục / tên có dấu: $F";; esac
echo "✅ Ghi live + nối phần OK"
