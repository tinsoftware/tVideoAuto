# tVideoAuto – Giai đoạn 2: bản web "tải nhanh" (kế hoạch)

> Trạng thái: **thiết kế** – chưa làm. Tên miền đề xuất: `V.tinsoftware.net` (chưa dùng), giao diện theo `docs/DESIGN.md`.

## 1. Phạm vi

- Dán link → xem trước (ảnh bìa, tiêu đề, thời lượng, các mức chất lượng) → **TẢI XUỐNG** MP4 Full HD (hoặc MP3/M4A).
- Không đăng nhập, không lưu lịch sử trên máy chủ. Theo dõi kênh / ghi live / tải lên YouTube **chỉ có ở bản máy tính**
  (bản web dẫn link tải app).
- Mobile-first, PWA cài được (theo TS-VIDEO / các app tinsoftware khác).

## 2. Vấn đề kỹ thuật chính: ghép hình + tiếng

| Nền tảng | Full HD có sẵn file liền? | Cách làm |
|---|---|---|
| TikTok | Có (MP4 H.264/H.265 liền tiếng) | trả thẳng link / proxy luồng, không cần ffmpeg |
| YouTube | **Không** – ≥ 720p là DASH tách hình (`137`/`248`/`399`) + tiếng (`140`/`251`) | máy chủ ghép `ffmpeg -c copy` |
| Facebook | Thường tách DASH ở HD | ghép như YouTube |
| Instagram | Reels thường liền; một số tách | tuỳ định dạng yt-dlp trả về |
| X / Twitter | HLS / MP4 liền | remux HLS → MP4 |

→ Cần một **máy chủ chạy yt-dlp + ffmpeg**. Cloudflare Workers / Pages Functions (nền tảng hiện tại của tinsoftware.net)
**không chạy được** tiến trình ffmpeg/yt-dlp.

## 3. Kiến trúc đề xuất

```
Trình duyệt (Pages: V.tinsoftware.net)
   │  POST /api/info {url}            → yt-dlp -J (cache 10 phút) → danh sách chất lượng
   │  GET  /api/dl?url=&q=1080&sig=   → stream MP4
   ▼
Cloudflare Worker (tên miền, giới hạn tần suất, Turnstile chống bot, ký URL ngắn hạn)
   ▼
Máy chủ xử lý (container): yt-dlp + ffmpeg + deno
   ffmpeg -i <video> -i <audio> -c copy -movflags frag_keyframe+empty_moov -f mp4 pipe:1  → stream thẳng về người dùng
```

- **Stream, không lưu file:** fragmented MP4 (`frag_keyframe+empty_moov`) cho phép gửi về ngay khi đang ghép → không tốn
  đĩa, người dùng thấy tải ngay. Đổi lại trình duyệt không biết trước dung lượng (ước tính từ `filesize_approx`).
- **Chạy ở đâu** (chọn 1):
  1. **Cloudflare Containers** – cùng hệ Cloudflare, gọi từ Worker, trả theo thời gian chạy. *Ưu tiên* nếu giá hợp lý.
  2. VPS nhỏ (2 vCPU / 2 GB) + Docker + Caddy – rẻ, chủ động; cần tự lo cập nhật & băng thông.
  3. Fly.io / Railway – trung gian.
- **IP máy chủ dễ bị chặn** (YouTube chặn IP datacenter mạnh): cần proxy dân cư hoặc cookie tài khoản phụ, cập nhật yt-dlp
  hằng ngày (cron `yt-dlp -U`). Đây là chi phí vận hành lớn nhất – cần cân nhắc trước khi mở công khai.
- **Phương án không máy chủ:** `ffmpeg.wasm` ghép ngay trong trình duyệt (tải 2 luồng qua proxy CORS của Worker rồi ghép).
  Ưu: không tốn CPU máy chủ. Nhược: tải ~30 MB wasm, chậm trên điện thoại, giới hạn bộ nhớ (~2 GB) → chỉ hợp video ngắn.
  Có thể dùng làm **dự phòng** cho video < 10 phút.

## 4. Giới hạn & an toàn

- Turnstile + giới hạn theo IP (VD 20 lượt / giờ), tối đa thời lượng (VD 60 phút / Full HD), từ chối playlist / live.
- Chỉ nhận link http(s) từ danh sách tên miền nền tảng hỗ trợ (chống SSRF – không cho tải `http://127.0.0.1`, IP nội bộ).
- Không ghi log URL kèm IP lâu dài; ghi chú pháp lý `RightsNote` ngay dưới ô dán link.
- Không xử lý nội dung DRM / trả phí; tôn trọng yêu cầu gỡ bỏ (trang liên hệ tinsoftware89@gmail.com).

## 5. Các bước làm

1. Container `tva-web-worker` (Dockerfile: python yt-dlp, ffmpeg tĩnh, deno) + API `/info`, `/dl` + test ghép YouTube 1080p.
2. Worker cổng: Turnstile, giới hạn, ký URL, CORS.
3. Giao diện (dùng chung DESIGN.md, Chakra Petch + Exo 2, Lucide) + PWA + i18n vi/en.
4. Đo chi phí 1 tháng thử nghiệm kín → quyết định mở công khai / gắn quảng cáo / gói trả phí.
5. Liên kết qua lại: web → "Tải app để tự ghi live", app → "Tải nhanh trên web".
