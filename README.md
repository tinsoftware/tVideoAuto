# tVideoAuto – Tải video HD & tự ghi livestream

Công cụ tải video chất lượng cao trên **Windows và macOS**, hỗ trợ TikTok, YouTube, Facebook, Instagram, Twitch, Kick,
Douyin, Bilibili… và hơn 1.000 trang khác (nhờ [yt-dlp](https://github.com/yt-dlp/yt-dlp)). Không chỉ tải video – tVideoAuto
**theo dõi kênh**, **tự ghi livestream** ngay khi kênh lên sóng, tự xử lý và có thể **tự tải lên YouTube** của bạn.

Phát triển bởi **tinsoftware** · https://tinsoftware.net · tinsoftware89@gmail.com

> ⚠️ Chỉ tải, lưu trữ và đăng lại nội dung **bạn sở hữu hoặc được chủ sở hữu cho phép**. Tôn trọng bản quyền và điều khoản
> của từng nền tảng. tVideoAuto không vượt DRM hay nội dung trả phí.

## Tải về & chạy

- **Windows 10/11 (64-bit):** tải `tVideoAuto-win64.zip` ở trang
  [Releases](https://github.com/tinsoftware/tVideoAuto/releases/latest) → giải nén → chạy `tVideoAuto.exe`. Không cần cài.
  SmartScreen có thể hỏi vì file chưa ký số: *More info* → *Run anyway*.
- **macOS 11+:** tải `tVideoAuto-macos.zip` → kéo `tVideoAuto.app` vào Applications → lần đầu **chuột phải › Open**.
- Lần đầu mở, app tự tải **yt-dlp**, **ffmpeg** và **deno** (cần cho YouTube) vào thư mục dữ liệu. Cập nhật yt-dlp:
  *Cài đặt › Công cụ › Cập nhật* (nên làm khi một nền tảng đột nhiên tải lỗi).
- Bản thử nghiệm theo từng lần đẩy mã: tab **Actions** → lần chạy có ✓ → **Artifacts**.

## Tính năng (giai đoạn 1 – bản máy tính)

- **Tải nhanh**: dán link → chọn chất lượng (Tốt nhất · 4K · 2K · 1080p · 720p · 480p · Chỉ âm thanh) → **TẢI XUỐNG**.
  Hình và tiếng được ghép tự động thành **MP4** (ưu tiên H.264 + AAC để mở được mọi nơi). Dán nhiều link cùng lúc được.
- **Tải toàn bộ kênh / playlist**, bỏ qua video đã tải (danh sách `archive.txt` – không bao giờ tải trùng).
- **Bảng mapping kênh** (thẻ *Kênh theo dõi*): mỗi kênh có nền tảng, tên hiển thị, **nhóm**, theo dõi live / video mới,
  chất lượng, **quy tắc xử lý**, chu kỳ kiểm tra, **khung giờ** (VD chỉ kiểm tra `19:00-23:59`), ghi chú.
  Nhập / xuất **CSV** để soạn bằng Excel – mẫu: [`docs/kenh-mau.csv`](docs/kenh-mau.csv).
- **Tự ghi livestream** (TikTok trước hết): kiểm tra mỗi 60 giây (± ngẫu nhiên để tránh bị chặn), kênh lên sóng là ghi ngay,
  live luôn được ưu tiên không phải xếp hàng. Live **rớt mạng / ngắt giữa chừng** → chờ nối lại (mặc định 5 phút) rồi
  **nối thành một file**. Bỏ bản ghi quá ngắn.
- **Tự tải video mới đăng** của kênh theo lịch (VD chỉ tải ban đêm `01:00-06:00`). Lần đầu thêm kênh chỉ đánh dấu video cũ –
  không tải lại cả kênh.
- **Quy tắc xử lý** (thẻ *Quy tắc*): thư mục & tên file theo mẫu (`{group}/{channel}/{yyyy}-{mm}` ·
  `{channel} {date} {time}`), đổi MP4 không nén lại, nối live, cắt thành phần N phút, **tải lên YouTube** (tiêu đề, mô tả,
  thẻ, quyền riêng tư, playlist), xoá file sau khi tải lên.
- **Chạy nền** ở khay hệ thống, hàng đợi có giới hạn song song, lịch sử tải, cửa sổ chỉ cho chạy một phiên.
- **Tiếng Việt / English**, cỡ chữ chỉnh được, giao diện theo nhận diện tinsoftware.

### Biến trong mẫu thư mục / tên file

`{platform}` nền tảng · `{channel}` tên kênh · `{group}` nhóm · `{title}` tiêu đề · `{id}` mã video · `{kind}` video/live ·
`{date}` 2026-12-03 · `{time}` 19h05 · `{yyyy}` `{mm}` `{dd}` `{hh}` `{nn}`.

## Tải lên YouTube

1. Vào [Google Cloud Console](https://console.cloud.google.com/) → tạo project → bật **YouTube Data API v3**.
2. *OAuth consent screen*: loại *External*, thêm email của bạn vào *Test users*.
3. *Credentials › Create credentials › OAuth client ID* → loại **Desktop app** → chép **Client ID** và **Client secret**
   vào *Cài đặt › YouTube* của tVideoAuto → **KẾT NỐI TÀI KHOẢN** → đăng nhập trong trình duyệt.
4. Chọn tài khoản trong quy tắc xử lý (VD quy tắc mẫu *Live → YouTube (riêng tư)*).

Giới hạn của Google: project **chưa được YouTube kiểm duyệt** chỉ đăng được video **riêng tư**; hạn mức mặc định
10.000 đơn vị / ngày ≈ **6 video / ngày**. Muốn đăng công khai / nhiều hơn: gửi YouTube API audit. Mã đăng nhập (refresh token)
được mã hoá bằng DPAPI trên Windows, lưu trong thư mục dữ liệu, không gửi đi đâu ngoài Google.

## Dòng lệnh (máy chủ, Task Scheduler, launchd)

```
tVideoAuto-cli --download <URL> [--quality best|2160|1440|1080|720|480|audio] [--rule <tên>] [--out <thư mục>]
tVideoAuto-cli --all <URL kênh / playlist>
tVideoAuto-cli --check-live @kenh            # mã thoát 0 = đang live
tVideoAuto-cli --watch                       # theo dõi bảng kênh & tự ghi live tới khi Ctrl+C
tVideoAuto-cli --channels | --add-channel <URL|@kênh> [--name ..] [--group ..] [--new] [--no-live]
tVideoAuto-cli --import kenh.csv | --export kenh.csv
tVideoAuto-cli --install-tools [--force] | --version | --help
```

## Dữ liệu

- Windows: `%APPDATA%\tVideoAuto\` – hoặc **portable**: tạo file `portable.txt` cạnh `tVideoAuto.exe` → dữ liệu nằm ngay
  thư mục `data\` bên cạnh (mang theo USB được).
- macOS: `~/Library/Application Support/tVideoAuto/`.
- Gồm: `channels.json`, `rules.json`, `settings.json`, `archive.txt` (video đã tải), `history.jsonl`, `tools/`, `youtube/`.
- Video lưu mặc định ở `Videos/tVideoAuto` (Windows) hoặc `~/Movies/tVideoAuto` (macOS); file đang tải nằm trong
  `.tva-work/`, nếu app bị tắt ngang sẽ được chuyển vào `_Chưa xử lý` ở lần mở sau.

## Phát triển

Xem [`CLAUDE.md`](CLAUDE.md) (quy ước), [`docs/gd1-desktop.md`](docs/gd1-desktop.md) (thiết kế bản máy tính),
[`docs/gd2-web.md`](docs/gd2-web.md) (kế hoạch bản web), [`docs/thuat-ngu.md`](docs/thuat-ngu.md) (thuật ngữ Việt ↔ Anh).

```
lazbuild --ws=gtk2 tva.lpi                                         # Linux (Windows: lazbuild tva.lpi; macOS: --ws=cocoa)
fpc -O2 -dTVA_CONSOLE -Fusrc -FUlib/cli -FEbin tvacli.lpr          # bản dòng lệnh
python3 scripts/i18n.py --check                                    # bản dịch
bash tests/e2e.sh                                                  # chạy thử trọn quy trình (không cần mạng)
```

Phông chữ Chakra Petch & Exo 2: SIL Open Font License (`assets/fonts/OFL-*.txt`). Biểu tượng: Lucide (ISC).
yt-dlp (Unlicense), ffmpeg (LGPL/GPL), deno (MIT) được tải riêng về máy người dùng, không đóng gói trong app.
