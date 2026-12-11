# tVideoAuto – Giai đoạn 2: bản web + API (Phím tắt iOS) – phương án

> Trạng thái: **bước 1 đang làm** – `web/` (Worker `tvideoauto`, chế độ A: TikTok, Facebook, Instagram, Threads, X, Pinterest, Telegram, Streamable, Imgur + YouTube (định dạng liền tiếng có sẵn, thường 360p) công khai, kèm âm thanh / ảnh bìa nếu nền tảng có, liệt kê mọi bản chất lượng (cao nhất trước); Facebook riêng tư / bình luận: người dùng tự dán mã nguồn trang (view-source), quét ngay trên trình duyệt – `web/src/scan.js`; trang riêng từng nền tảng + FAQ (SEO), `web/src/worker.js`; YouTube Full HD / 4K (cần ghép) → bản máy tính / máy nhà hoặc "máy nhà"); phần còn lại thiết kế. Bản web: `https://tvideoauto.tinsoftware.net` (giao diện + API `/api/v1`), link ngắn
> `V.tinsoftware.net`; trang giới thiệu chính vẫn là `https://tinsoftware.net/app/tvideoauto` (mục 0).
> Giao diện theo `docs/DESIGN.md`. Số liệu Cloudflare tra ngày 04/12/2026, giá Containers kiểm lại 11/12/2026
> (developers.cloudflare.com – kiểm lại trước khi làm).

## 0. Tên miền & vai trò các trang (đã chốt 11/12/2026)

Giống tVietCalendar / tKaraokeList: trang sản phẩm ở tinsoftware.net, bản web ở tên miền riêng, link ngắn trỏ về bản web.

| Địa chỉ | Vai trò |
|---|---|
| `https://tinsoftware.net/app/tvideoauto` | **Trang giới thiệu chính**: tải bản máy tính, Mua Pro (`#mua`), hỏi đáp, chính sách; khối giới thiệu bản web + nút *Dùng bản web*. App máy tính chỉ dùng link này (`LICENSE_BUY_URL`, Giới thiệu…). |
| `https://tvideoauto.tinsoftware.net` | **Bản web rút gọn** (dán link → tải) + API `/api/v1/…` cùng tên miền (không CORS, một Worker; Phím tắt iOS, app máy tính, bot gọi về đây). Nút *Tải bản máy tính* rõ ràng → trang giới thiệu. |
| `V.tinsoftware.net` | Link ngắn cho ảnh, video, QR, lời giới thiệu. |

- **Link ngắn:** hiện `v.` nằm trong `SHORT_PAGES` (tVietCalendar `src/core/shortdomains.ts`) → trang giới thiệu. **Giữ nguyên tới khi
  bản web chạy thật**, khi đó chuyển `v.` sang `SHORT_DOMAINS` (`'v.tinsoftware.net': 'tvideoauto.tinsoftware.net'` – giữ đường dẫn,
  link chia sẻ kiểu `V.tinsoftware.net/j/42` dùng được) + sửa kiểm thử `tests/postscms.test.ts`. Ảnh / video cũ in `V.` sẽ vào bản web
  → bản web phải có nút *Tải bản máy tính*.
- **Chính sách:** `/app/tvideoauto/privacy` và `/terms` giữ nguyên (đã khai trong hồ sơ xác minh Google OAuth của bản máy tính).
  Bản web có `/privacy`, `/terms` riêng (chuyển hướng hoặc trỏ cùng nội dung) + phần riêng của bản web: dữ liệu đi qua máy chủ
  tinsoftware, file tự xóa sau 24 giờ, bot chung (nếu có).
- **tinsoftware.net:** `data/site.json` mục tVideoAuto thêm nền tảng Web vào `plat` (chưa có link → sơ đồ hệ sinh thái hiện
  "sắp có"); khi bản web chạy thêm link web để trang chủ có cả nút mở bản web lẫn *Chi tiết*.
- **Nói rõ giới hạn trên trang:** bản web rút gọn chỉ tải nền tảng có file sẵn (TikTok, Reels, X…); YouTube Full HD, xử lý video,
  ghi live cần bản máy tính (hoặc chế độ máy nhà – mục 2B).

## 1. Trả lời nhanh

| Câu hỏi | Trả lời |
|---|---|
| Gói Cloudflare **miễn phí** làm được không? | **Được một phần.** Giao diện web, API, tài khoản / token, hàng đợi đều chạy trên Workers + Pages + D1 miễn phí. **Không** chạy được yt-dlp / ffmpeg (Workers chỉ chạy JavaScript/WASM, 10 ms CPU mỗi yêu cầu) → không tự ghép YouTube Full HD, không ghi live trên Cloudflare. |
| Bật thêm **R2 miễn phí** thì sao? | R2 là **kho chứa file**, không phải máy xử lý. Nó giải bài toán *giao file* (10 GB lưu trữ / tháng, **tải ra miễn phí**, đúng chỗ Cloudflare cho phép phát video) nhưng vẫn cần một nơi chạy yt-dlp + ffmpeg. |
| Vậy làm sao vẫn **0 đồng**? | Dùng **chính máy tính đang chạy tVideoAuto làm "máy xử lý"**: máy nhận việc từ API, tải + ghép bằng yt-dlp/ffmpeg như hiện nay, đẩy file lên R2, điện thoại tải về từ R2. Máy chỉ *gọi ra* Cloudflare (không mở cổng, không cần Tunnel). |
| Bot Telegram **chung** (khỏi tự tạo bot)? | **Được, ở GĐ2** – bot `@tVideoAutoBot` (tên tạm) nhận tin qua webhook về Worker, chuyển việc tới đúng máy nhà (chế độ B). GĐ1 giữ **bot riêng** mỗi người (mục 4b). |
| Khi nào phải trả tiền? | Khi mở **xử lý trên máy chủ** (render) cho người không có máy tính chạy app: **Workers Paid (5 USD/tháng) + Cloudflare Containers** (tính theo thời gian chạy) – mục 2C. **Không** dùng proxy dân cư để vượt chặn IP máy chủ của YouTube (né phát hiện, trái điều khoản YouTube và quy tắc của tVideoAuto) → YouTube chỉ qua máy nhà. |

Giới hạn gói miễn phí liên quan: Workers 100.000 yêu cầu / ngày, 10 ms CPU / yêu cầu (thời gian chờ mạng không tính), 128 MB RAM,
50 yêu cầu con / lượt; KV 10.000 thao tác / ngày; R2 10 GB-tháng, 1 triệu thao tác ghi (Class A) + 10 triệu thao tác đọc
(Class B) / tháng, tải ra miễn phí; Containers chỉ có ở Workers Paid.

## 2. Ba chế độ (làm theo thứ tự)

### A. "Tải trực tiếp" – chỉ Worker, 0 đồng, không cần máy tính bật
Cho nền tảng có **file MP4 liền tiếng** (TikTok, phần lớn Reels, X): Worker hỏi thông tin video (như `tva_tiktok.pas` đang làm
cho live) → trả về **link gốc + header cần gửi** → **điện thoại tự tải** từ máy chủ nền tảng.

- Băng thông video không đi qua Cloudflare (không lo điều khoản CDN, không tốn hạn mức).
- Phím tắt iOS không bị CORS như trình duyệt → tải thẳng được. Bản web: link mở tab mới / tải qua R2 nếu nền tảng chặn.
- Giữ nguyên watermark như nút Tải của chính nền tảng (quy tắc pháp lý của tVideoAuto).
- Không làm được: YouTube ≥ 720p (tách hình / tiếng, cần ghép), nội dung cần đăng nhập, live.

### B. "Máy nhà xử lý" – Worker + D1 + R2 + app tVideoAuto, 0 đồng ⭐ đề xuất làm trước
```
iPhone (Phím tắt / web)                     Cloudflare (miễn phí)                       Máy tính chạy tVideoAuto
  POST /v1/jobs {url, q} ─────────────▶ Worker ─ ghi việc vào D1                        (chế độ "Nhận việc từ xa")
                                               ◀── GET /v1/agent/next (5 s / lần) ──── hỏi việc mới
                                               ──── việc #42 ───────────────────────▶ yt-dlp + ffmpeg (Full HD, ghép)
                                               ◀── PUT file (link R2 ký sẵn, 1 giờ) ── tải lên R2
  GET /v1/jobs/42 → done + link R2 ◀──────────                                       
  tải file từ R2 (miễn phí) → Lưu vào Ảnh
```
- Dùng lại toàn bộ lõi hiện có (`tva_jobs`, quy tắc, chất lượng, MP3…): chỉ thêm `tva_remote.pas` (hỏi việc, báo tiến độ,
  tải lên R2) + ô bật trong *Cài đặt › Điều khiển từ xa*. IP gia đình → ít bị YouTube chặn hơn máy chủ.
- Thêm được việc mà Cloudflare không làm được: **"Theo dõi kênh này"** từ menu Chia sẻ của iPhone, xem kênh đang live.
- Hạn mức: hỏi việc 5 giây / lần = ~17.000 yêu cầu / ngày / máy (dưới 100.000). File trên R2 tự xóa sau 24 giờ
  (Object Lifecycle) → 10 GB đủ cho cá nhân / nhóm nhỏ. File > 5 GB: tải lên nhiều phần (multipart).
- Nhược: máy tính phải bật. Phím tắt báo "máy đang tắt" nếu máy không hỏi việc quá 1 phút.

### C. Xử lý trên máy chủ – trả phí (sau khi A + B chạy ổn)
Worker + **Cloudflare Containers** (image: ffmpeg + yt-dlp) cho việc **render** (cắt 9:16, đổi tốc độ, logo…) với file người dùng
tải lên R2, hoặc file từ nền tảng có link trực tiếp (chế độ A); cùng API, cùng Phím tắt.

- **YouTube không chạy trên máy chủ:** IP máy chủ bị YouTube chặn; cách vượt phổ biến là proxy dân cư – **không làm** (né phát hiện,
  trái điều khoản YouTube, trái quy tắc `tva_polite`). YouTube Full HD / live → máy nhà (B) hoặc bản máy tính; web ghi rõ điều này.
- **Giá Containers** (tra 11/12/2026): Workers Paid 5 USD/tháng gồm 375 vCPU-phút, 25 GiB-giờ RAM, 200 GB-giờ đĩa; vượt: CPU
  0,000020 USD / vCPU-giây (tính theo lúc đang chạy), RAM 0,0000025 USD / GiB-giây, đĩa 0,00000007 USD / GB-giây; băng thông ra
  Bắc Mỹ & châu Âu 1 TB miễn phí rồi 0,025 USD/GB (nơi khác 500 GB, 0,04–0,05 USD/GB). File giao cho người dùng qua R2 (tải ra miễn phí).

| Việc (video 1080p, 10 phút) | Ước tính (tự tính, chưa đo) | Chi phí / video |
|---|---|---|
| Ghép hình + tiếng (`-c copy`) | vài chục giây CPU | < 0,005 USD |
| Render lại (x264 veryfast, 4 vCPU, 12 GiB) | ~3–4 phút | ~0,02–0,03 USD |
| 1.000 video render / tháng | | ~25–30 USD + 5 USD gói |

- VPS thay Containers: giá không còn chắc rẻ (Hetzner tăng giá 2 đợt năm 2026, gói rẻ hay hết hàng) → đo bằng Containers trước.
- Đo chi phí 1 tháng thử kín rồi mới quyết định mở công khai / gói trả phí (Pro) / giới hạn số video render mỗi ngày.

## 3. API (dùng chung web, Phím tắt iOS, sau này Android)

Gốc API: `https://tvideoauto.tinsoftware.net/api` (cùng tên miền bản web). Xác thực: `Authorization: Bearer tva_…` – token tạo trong app (*Cài đặt › Điều khiển từ xa › Tạo mã cho điện thoại*,
hiện mã QR) hoặc trên web; D1 chỉ lưu **băm SHA-256** của token. Mỗi token: giới hạn 30 việc / giờ, thu hồi được.

| Phương thức | Đường dẫn | Mô tả |
|---|---|---|
| POST | `/v1/resolve` `{url}` | Chế độ A: `{title, thumb, duration, formats:[{q, ext, size, url, headers, muxed}]}` |
| POST | `/v1/jobs` `{url, kind: video\|audio, q: "1080"\|"best", rule?}` | Chế độ B/C: tạo việc → `{id, status}` |
| GET | `/v1/jobs/{id}` | `{status: queued\|running\|uploading\|done\|error, pct, title, file:{url, name, size, expires}}` |
| GET | `/v1/jobs?limit=20` | việc gần đây |
| POST | `/v1/channels` `{url}` | thêm kênh theo dõi (máy nhà nhận ở lần hỏi kế tiếp) |
| GET | `/v1/status` | máy nhà online?, kênh đang live, dung lượng R2 còn |
| POST | `/v1/telegram` | webhook bot chung (Telegram gọi; kiểm secret header) |
| POST | `/v1/telegram/pair` | (app) tạo mã ghép 6 số → `{code, expires, link}` |
| GET | `/v1/agent/next` | (máy nhà) lấy việc kế tiếp + link tải lên R2 ký sẵn |
| POST | `/v1/agent/jobs/{id}` `{status, pct, error, file}` | (máy nhà) báo tiến độ / xong |

- Bảng D1: `users`, `tokens(hash, user, name, created, last_used)`, `agents(id, user, last_seen, version)`,
  `jobs(id, user, url, kind, q, status, pct, title, r2_key, size, error, created, updated, tg_chat)`,
  `tg_links(chat_id, user, name, created)`, `tg_pair(code, user, expires)`.
- Link tải file: URL R2 ký sẵn (S3 presigned) 24 giờ, hoặc Worker đọc R2 trả về (đọc R2 qua Worker cũng miễn phí tải ra).
- Chống lạm dụng: chỉ nhận link thuộc danh sách tên miền nền tảng (chống SSRF), Turnstile cho bản web, giới hạn theo token / IP.

## 4. Phím tắt iOS "tVideoAuto"

1. Nhận **URL** từ menu Chia sẻ (TikTok, YouTube, Facebook…) hoặc bộ nhớ tạm.
2. *Lấy nội dung URL* → `POST /v1/jobs` (header Authorization, JSON `{url, q:"1080"}`).
3. *Lặp lại* tối đa 100 lần: *Chờ* 3 giây → `GET /v1/jobs/{id}` → dừng khi `done` / `error` (hiện `pct` bằng thông báo).
4. *Lấy nội dung URL* `file.url` → *Lưu vào Album ảnh* (video) hoặc *Lưu tệp* (MP3).
5. Phím tắt thứ 2 "Theo dõi kênh này" → `POST /v1/channels`. Phím tắt chế độ A dùng `/v1/resolve` → tải `formats[0].url`
   kèm `headers`.

Phát hành: file `.shortcut` ký sẵn + link iCloud trên trang tinsoftware.net; token nhập một lần khi cài (câu hỏi lúc nhập).

## 4b. Bot Telegram chung

**Vì sao GĐ1 dùng bot riêng:** app nhận tin bằng long polling (`getUpdates`) – mỗi bot chỉ **một** chương trình được hỏi
(nhiều máy cùng hỏi → lỗi 409, tin người này rơi sang máy người kia); mã bot nhúng trong app thì ai cũng lấy ra được. Bot
chung bắt buộc phải có **máy chủ trung gian** – chính là Worker của chế độ B.

```
Telegram ──webhook──▶ Worker /v1/telegram (kiểm header X-Telegram-Bot-Api-Secret-Token)
                         │ chat_id → user (bảng tg_links) – chưa ghép thì chỉ trả lời hướng dẫn
                         ├─ link / "mp3 <link>" / "/live · /video · /vdlive <link>" → ghi việc vào D1 (như POST /v1/jobs, /v1/channels)
                         └─ "/trangthai" → đọc D1 trả lời ngay
Máy nhà ──GET /v1/agent/next──▶ nhận việc như mọi việc khác → báo tiến độ POST /v1/agent/jobs/{id}
Worker ── sendMessage ──▶ Telegram: "✅ xong: <tên> · <link R2 24 giờ>" / "❌ lỗi: …" / "🔴 <kênh> đang live"
```

- **Ghép tài khoản:** *Cài đặt › Điều khiển từ xa* hiện mã ghép 6 số (hết hạn 10 phút) + nút mở `t.me/tVideoAutoBot?start=<mã>`
  → Worker lưu `chat_id ↔ user`. Một tài khoản tVideoAuto ghép được nhiều chat (cả nhà dùng chung một máy nhà);
  `/huyghep` để gỡ. Tin từ chat chưa ghép: chỉ trả lời hướng dẫn, không tạo việc.
- **Cùng lệnh với bot riêng GĐ1** (`link`, `mp3 <link>`, `/live`, `/video`, `/vdlive`, `/tatca`, `/trangthai`) → người dùng chuyển qua lại không
  phải học lại. App có lựa chọn *Telegram: Bot riêng (mã bot của bạn) | Bot chung tVideoAuto* – không bật cả hai cùng lúc.
- **Gửi file:** gửi **link R2** (24 giờ) thay vì gửi file – Bot API chỉ cho bot gửi tối đa 50 MB; video nhỏ (≤ 20 MB) có thể
  gửi thẳng bằng `sendVideo` với URL R2 (Telegram tự tải).
- **Chế độ A qua bot:** link TikTok / Reels có MP4 sẵn → Worker trả link tải trực tiếp ngay, không cần máy nhà bật.
- **Hạn mức:** mỗi tin tới = 1 yêu cầu Worker (chung hạn 100.000 / ngày); Telegram giới hạn bot gửi ~30 tin / giây toàn bot,
  ~1 tin / giây mỗi chat → gom báo tiến độ (chỉ báo bắt đầu / xong / lỗi), không báo từng %.
- **Bảo mật:** mã bot + secret webhook là *Worker secret* (không nằm trong app / repo); chỉ nhận link thuộc danh sách nền
  tảng; giới hạn 30 việc / giờ mỗi chat; không lưu nội dung tin nhắn ngoài URL của việc.
- **Riêng tư (ghi rõ trong chính sách):** khác bot riêng, tin nhắn gửi bot chung **đi qua máy chủ tinsoftware** (Cloudflare);
  ai cần kín hoàn toàn thì dùng bot riêng.

## 5. Pháp lý & an toàn (bắt buộc trước khi mở cho người khác)

- Ghi chú `RightsNote` trên web, trong Phím tắt (lần chạy đầu) và trong phản hồi `/v1/status`.
- Không xử lý DRM / nội dung trả phí / cần đăng nhập; không xóa watermark; tôn trọng yêu cầu gỡ (tinsoftware89@gmail.com).
- Không lưu URL kèm IP lâu dài; file trên R2 tự xóa sau 24 giờ; token chỉ lưu bản băm.
- Lịch sự với nền tảng như bản máy tính (`tva_polite`): giãn cách, giới hạn mỗi nền tảng, nghỉ khi bị 429.

## 6. Các bước làm

1. Worker + D1 + R2 (wrangler, repo `tinsoftware/tVideoAuto-cloud`): xác thực token, `/v1/jobs`, `/v1/agent/*`, lifecycle 24 giờ.
2. App: `tva_remote.pas` + *Cài đặt › Điều khiển từ xa* (bật/tắt, tạo mã QR cho điện thoại) + cờ CLI `--remote` cho máy chủ.
3. Phím tắt iOS (chế độ B) + trang hướng dẫn cài.
4. Chế độ A `/v1/resolve` cho TikTok (dùng lại logic `tva_tiktok`, viết lại bằng TypeScript).
5. Giao diện web `tvideoauto.tinsoftware.net` (PWA, vi/en): dán link → chọn máy nhà / tải trực tiếp → theo dõi tiến độ; nút
   *Tải bản máy tính* → `/app/tvideoauto`. Chạy thật rồi mới chuyển link ngắn `v.` sang `SHORT_DOMAINS` (mục 0) + cập nhật
   tinsoftware.net (`plat` Web, link bản web).
6. **Bot Telegram chung** (mục 4b): webhook `/v1/telegram`, ghép mã, báo xong / lỗi / live; app thêm lựa chọn bot riêng | bot chung.
7. Thử kín 1 tháng → đo hạn mức → quyết định chế độ C (Containers render, trả phí; không xử lý YouTube trên máy chủ).
