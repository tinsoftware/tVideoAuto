# tVideoAuto – Tải video HD & tự ghi livestream

Công cụ tải video chất lượng cao trên **Windows**, hỗ trợ TikTok, YouTube, Facebook, Instagram, Twitch, Kick,
Douyin, Bilibili… và hơn 1.000 trang khác (nhờ [yt-dlp](https://github.com/yt-dlp/yt-dlp)). Không chỉ tải video – tVideoAuto
**theo dõi kênh**, **tự ghi livestream** ngay khi kênh lên sóng, tự xử lý và có thể **tự tải lên YouTube** của bạn.

Phát triển bởi **tinsoftware** · https://tinsoftware.net · tinsoftware89@gmail.com

> ⚠️ Chỉ tải, lưu trữ và đăng lại nội dung **bạn sở hữu hoặc được chủ sở hữu cho phép**. Tôn trọng bản quyền và điều khoản
> của từng nền tảng. tVideoAuto không vượt DRM hay nội dung trả phí.

> 📖 **Hướng dẫn sử dụng đầy đủ:** [`docs/huong-dan-su-dung.md`](docs/huong-dan-su-dung.md) · English: [`docs/user-guide.md`](docs/user-guide.md)

## Tải về & chạy

- **Windows 10/11 (64-bit):** tải `tVideoAuto-win64.zip` ở trang
  [Releases](https://github.com/tinsoftware/tVideoAuto-releases/releases/latest) → giải nén → chạy `tVideoAuto.exe`. Không cần cài.
  SmartScreen có thể hỏi vì file chưa ký số: *More info* → *Run anyway*.
- **macOS:** hiện chưa phát hành bản dựng sẵn (có thể tự build từ mã nguồn: `lazbuild --ws=cocoa tva.lpi`).
- Lần đầu mở, app tự tải **yt-dlp**, **ffmpeg** và **deno** (cần cho YouTube) vào thư mục dữ liệu. Cập nhật yt-dlp:
  *Cài đặt › Công cụ tải › Cập nhật yt-dlp* (nên làm khi một nền tảng đột nhiên tải lỗi).
- Bản thử nghiệm theo từng lần đẩy mã: tab **Actions** → lần chạy có ✓ → **Artifacts**.

## Tính năng (giai đoạn 1 – bản máy tính)

- **Tải nhanh**: sao chép link → bấm **DÁN LINK** là tải ngay (hoặc dán vào ô, chọn chất lượng Tốt nhất · 4K · 2K · 1080p ·
  720p · 480p · Chỉ âm thanh → **TẢI XUỐNG**). Hình và tiếng được ghép tự động thành **MP4** (ưu tiên H.264 + AAC để mở được
  mọi nơi). Dán nhiều link cùng lúc được. Link live TikTok (`…/@kenh/live`) → tự **ghi live**; cùng kênh + cùng giờ:phút bắt đầu
  phiên thì không ghi lần hai, phiên khác vẫn ghi bình thường.
- **Thanh tùy chọn nhanh** ngay dưới ô dán link: **hồ sơ tải**, loại (Video / MP3 / M4A / WAV), chất lượng, định dạng, ảnh bìa,
  phụ đề, nơi lưu.
- **Hồ sơ tải** = bộ tùy chọn có tên, chọn một lần là điền đủ các ô: *Tốt nhất theo nguồn* · *Full HD 1080p – mở được trên TV
  (MP4 H.264)* · *HD 720p – nhẹ* · *480p* · *4K* · *Hình đẹp nhất (AV1 / VP9, MKV)* · *Video + phụ đề Việt / Anh* · *Âm thanh MP3* ·
  *Âm thanh M4A*. *Quản lý hồ sơ…*: thêm, sửa, nhân bản, xóa, ẩn / hiện, sắp xếp, đặt lại mặc định. Gán hồ sơ cho **từng kênh theo
  dõi**; mỗi việc giữ tùy chọn lúc thêm (đổi thanh tải nhanh sau đó không ảnh hưởng việc đang chờ).
- **Hàng đợi 3 kiểu xem**: *Thẻ* (mặc định – ảnh bìa, biểu tượng loại có chú thích, tiêu đề đậm, thanh tiến độ, dòng trạng thái;
  thẻ chỉ cao thêm một dòng đỏ khi có lỗi; nút **Dừng / Thử lại / Mở file** ngay trên thẻ) · *Bảng rút gọn* · *Bảng chi tiết*;
  cột thêm của bảng bật / tắt ở *Kiểu xem*: **Định dạng** · **Lưu tại** · **Thêm lúc** · **Xong lúc**.
- **Lọc hàng đợi** bằng chip có số đếm: *Tất cả · Đang chạy · Chờ · Lỗi · Đã dừng · Xong*. **Chọn nhiều dòng** (Ctrl / Shift) rồi
  *Dừng / Thử lại / Xóa* cùng lúc. **Tải ngay**: bắt đầu mục đang chọn không chờ lượt (vượt giới hạn tải cùng lúc; nền tảng đang
  yêu cầu nghỉ thì vẫn chờ). Chọn một mục **lỗi** → dải đỏ dưới bảng hiện đủ lý do + *Thử lại* / *Nhật ký* / *Sao chép lỗi*.
- **Lỗi bằng tiếng Việt**: lỗi tiếng Anh của yt-dlp (không live, video riêng tư / bị xóa, giới hạn tuổi, xác minh bot, 403 / 404 / 429,
  mạng…) hiện thành câu tiếng Việt kèm cách xử lý; dòng gốc vẫn có ở dải lỗi (*Chi tiết*). Giao diện tiếng Anh giữ nguyên lỗi gốc.
  Link live mà kênh không live → *Bỏ qua* (không tính là lỗi).
  **Menu chuột phải**: mở file / thư mục, sao chép link, mở trong trình duyệt, tải lại, dừng, **theo dõi kênh này**
  (kênh đã có thì mở hồ sơ kênh), dừng tất cả, chạy lại tất cả, xóa khỏi danh sách, xóa mục đã xong (Lịch sử và Kênh theo dõi cũng có menu).
- **Thư mục / tên file riêng cho từng kênh** (ghi đè quy tắc): thẳng vào thư mục chính, hoặc `{platform}/{group}/{channel}/{yyyy}-{mm}`…;
  tên file từ tham số `{channel} {title} {date} {time} {yyyy} {mm} {dd} {hh} {nn} {kind} {platform} {group} {id}`.
  Hộp sửa quy tắc có **nút chèn biến** (bấm để chèn vào ô thư mục / tên file / tiêu đề YouTube) và dòng **Ví dụ:** cập nhật ngay khi gõ.
- **Chờ ngẫu nhiên 3-9 giây** (chỉnh được) khi tự phát hiện live rồi mới ghi – giống người thật, ít bị chặn.
- **Bảo vệ ổ đĩa**: ổ lưu còn trống dưới mức tối thiểu (Cài đặt › Lưu trữ, mặc định 2048 MB, thấp nhất 200 MB, 0 = tắt) → không bắt đầu việc mới, dừng an toàn việc đang tải / ghi
  (file đã ghi vẫn được xử lý) – tránh ghi tới hết ổ làm hỏng file.
- **Tùy chọn tải** (nút cạnh ô chất lượng): loại **Video / Âm thanh MP3 / M4A / WAV**, chất lượng tới **8K**, định dạng
  **Tự động / MP4 / MKV** (chỉ đổi vỏ, không nén lại – không có AVI vì phải nén lại, giảm chất lượng), **ảnh bìa** (.jpg cùng tên;
  nhạc MP3 / M4A được gắn ảnh bìa & tên bài), **phụ đề** (.srt cùng tên: Tiếng Việt / English / cả hai / tất cả), nơi lưu,
  **tự cập nhật yt-dlp** mỗi ngày / mỗi tuần / tắt.
- **Lịch sử → Theo dõi kênh**: chọn một hay nhiều video đã tải → đưa kênh của chúng vào *Kênh theo dõi* (tự tải video mới,
  tự ghi live nếu nền tảng có live); kênh đã có thì bỏ qua.
- **Tải toàn bộ kênh / playlist**, bỏ qua video đã tải (danh sách `archive.txt` – không bao giờ tải trùng).
- **Kênh theo dõi** (thẻ cùng tên): mỗi kênh có nền tảng, tên hiển thị, **nhóm**, theo dõi live / video mới,
  chất lượng, **quy tắc xử lý**, chu kỳ kiểm tra, **khung giờ** (VD chỉ kiểm tra `19:00-23:59`), ghi chú.
  Nhập / xuất **CSV** để soạn bằng Excel – mẫu: [`docs/kenh-mau.csv`](docs/kenh-mau.csv).
- **Tự ghi livestream** (TikTok trước hết): kiểm tra mỗi 60 giây (± ngẫu nhiên để tránh bị chặn), kênh lên sóng là ghi ngay,
  live luôn được ưu tiên không phải xếp hàng. Live **rớt mạng / ngắt giữa chừng** → chờ nối lại (mặc định 5 phút) rồi
  **nối thành một file**. Bỏ bản ghi quá ngắn.
- **Tự tải video mới đăng** của kênh theo lịch (VD chỉ tải ban đêm `01:00-06:00`). Lần đầu thêm kênh chỉ đánh dấu video cũ –
  không tải lại cả kênh.
- **Quy tắc xử lý** (thẻ *Quy tắc*): thư mục & tên file theo mẫu (`{group}/{channel}/{yyyy}-{mm}` ·
  `{channel} {date} {time}`), đổi MP4 không nén lại, nối live, cắt thành phần N phút, **tải lên YouTube** (tiêu đề, mô tả,
  thẻ, quyền riêng tư, playlist), xóa file sau khi tải lên.
- **Bộ xử lý video** (thẻ *Xử lý video*): **chuyển thành âm thanh** (MP3 / M4A / WAV), **cắt khung** (9:16, 1:1, 16:9… hoặc
  vùng tùy ý), **đổi độ phân giải** (scale up / down: 480p → 4K), **xoay**, **lật ngang / dọc**, **tua nhanh / chậm**
  (giữ cao độ tiếng), **cắt đoạn**, **tắt tiếng**, **cắt thành nhiều phần** (mỗi N phút hoặc chia đều N phần),
  **nối nhiều file**. Dùng **riêng lẻ hoặc kết hợp** thành chuỗi (VD `crop=9:16;scale=1080;speed=1.25`) – các bước hình /
  tiếng gộp **một lần nén** nên không giảm chất lượng nhiều lần. Có sẵn mẫu (Khung dọc 9:16 cho TikTok / Shorts / Reels,
  Chuyển thành MP3, Full HD…), lưu mẫu riêng; kéo thả file vào cửa sổ hoặc chọn từ *Lịch sử*.
  Gắn chuỗi xử lý vào **quy tắc** (*Xử lý thêm sau khi tải*) → mỗi video / live tải về được **xử lý tự động** rồi mới tải lên YouTube
  (tùy chọn giữ cả file gốc).
- **Khởi động cùng máy** (*Cài đặt › Khởi động & lịch theo dõi*): bật máy là tVideoAuto tự chạy ẩn ở khay hệ thống và
  theo dõi các kênh trong bảng *Kênh theo dõi* – kênh lên live là ghi ngay (Windows: mục Run của người dùng ·
  macOS: LaunchAgent · Linux: `~/.config/autostart`; không cần quyền quản trị).
- **Lịch theo dõi kênh** chung theo thứ & giờ, VD `T2-T6 18:00-23:59; T7+CN` (hoặc `Mon-Fri 19:00-23:00`) – ngoài lịch app
  tạm nghỉ, không kiểm tra kênh; mỗi kênh vẫn có khung giờ riêng (cùng cú pháp), video mới có lịch tải riêng.
- **Chạy nền** ở khay hệ thống, hàng đợi có giới hạn song song, lịch sử tải, cửa sổ chỉ cho chạy một phiên.
- **Tiếng Việt / English** và **cỡ chữ** (90–175%) đổi bằng 2 nút trên thanh đầu – áp dụng ngay, không mở lại app (việc đang tải / ghi live vẫn chạy); nút / tiêu đề
  hộp thoại hệ thống cũng theo ngôn ngữ đã chọn. Giao diện theo nhận diện tinsoftware, hiển thị đúng ở màn hình 125–150%.
- **Lịch sự với nền tảng** (tránh bị giới hạn tạm thời): tối đa N việc tải cùng lúc trên *một* nền tảng (mặc định 2), các việc
  bắt đầu so le 2–5 giây, video của kênh theo dõi được ưu tiên trước việc thêm tay, giãn cách các lần hỏi cùng nền tảng (mặc định 2 giây), tải cả kênh có nghỉ giữa các video; nền tảng
  báo gọi quá dày (HTTP 429 / captcha) → app tự nghỉ 1 → 2 → 4… phút (tối đa 30). Không giả danh / đổi dấu vết để né phát hiện.
- **Tự cập nhật app** từ GitHub Releases: kiểm tra khi mở (tối đa 1 lần / ngày, tắt được) hoặc bấm *Cài đặt › Kiểm tra cập nhật*;
  tải bản đúng hệ điều hành, kiểm SHA-256, thay file rồi mở lại (Windows portable / macOS .app; Linux → mở trang tải).
- **Gửi link từ điện thoại qua Telegram**: tạo bot riêng (@BotFather), dán mã bot vào *Cài đặt › Telegram*, nhắn
  `/start <mã ghép>` cho bot. Sau đó gửi link → máy tính tự tải và báo lại (kèm file nếu ≤ 50 MB); `mp3 <link>`,
  `/tlive <link>` (theo dõi kênh – tự ghi live), `/tvid <link>` (tự tải video mới), `/tvdls <link>` (cả hai), `/tdlp <link>` (tải cả kênh / playlist), `/tjob` (xem video đang tải), `/thelp`; báo khi kênh theo dõi lên live. Máy chỉ gọi ra Telegram
  (không mở cổng), chạy được cả với `--watch` trên máy chủ; chat lạ bị từ chối; mã bot lưu mã hóa.
- **Video tải xong tự chuyển sang thẻ Lịch sử** sau 30 giây (Hàng đợi chỉ còn việc đang chạy / chờ / lỗi); tắt được trong Cài đặt.
- **Cứ gửi / dán link, app tự nhận loại**: link Chia sẻ từ app TikTok trên điện thoại (`vt.tiktok.com/…`) được mở ra link thật;
  link phiên live → tự ghi live (rớt mạng tự nối lại); link trang kênh TikTok → kênh đang live thì ghi live, không thì báo và gợi ý theo dõi.
- **Xoay hình** trong *Xử lý video*: xoay phải / trái 90°, 180°, lật ngang / dọc (có sẵn mẫu).

### Biến trong mẫu thư mục / tên file

`{platform}` nền tảng · `{channel}` tên kênh · `{group}` nhóm · `{title}` tiêu đề · `{id}` mã video · `{kind}` video/live ·
`{date}` 2026-12-03 · `{time}` 19h05 · `{yyyy}` `{mm}` `{dd}` `{hh}` `{nn}`.

## Tải lên YouTube

Mỗi người dùng tự tạo **khóa Google riêng** (miễn phí, làm một lần) rồi kết nối **bao nhiêu kênh / tài khoản cũng được** –
hướng dẫn đầy đủ: [`docs/huong-dan-youtube.md`](docs/huong-dan-youtube.md), trong app: *Cài đặt › YouTube › Hướng dẫn*.

1. Google Cloud: tạo dự án → bật **YouTube Data API v3** → *Google Auth Platform* (External, nên *Publish app*) →
   *Clients › Create client* loại **Desktop app** → **Download JSON**.
2. tVideoAuto: *Cài đặt › YouTube › Hướng dẫn › **Nhập tệp JSON*** → **KẾT NỐI TÀI KHOẢN** cho từng kênh.
3. Mỗi kênh đích một quy tắc (*Tải lên YouTube* + chọn tài khoản); video thêm tay chọn quy tắc cạnh ô dán link, kênh theo dõi gán quy tắc.

Giới hạn của Google: dự án **chưa được YouTube kiểm duyệt** chỉ đăng được video **riêng tư**; hạn mức tính chung cho mọi kênh của
một dự án (xem trang *Quotas*). Muốn đăng công khai / nhiều hơn: gửi YouTube API audit. Mã đăng nhập (refresh token)
được mã hóa bằng DPAPI trên Windows, lưu trong thư mục dữ liệu, không gửi đi đâu ngoài Google.

## Dòng lệnh (máy chủ, Task Scheduler, launchd)

```
tVideoAuto-cli --download <URL> [--quality best|4320|2160|1440|1080|720|480|360|audio] [--rule <tên>] [--out <thư mục>]
tVideoAuto-cli --download <URL> --profile tv1080   # theo hồ sơ tải (tên hoặc khóa – xem --profiles)
tVideoAuto-cli --profiles                    # liệt kê hồ sơ tải
tVideoAuto-cli --all <URL kênh / playlist>
tVideoAuto-cli --check-live @kenh            # mã thoát 0 = đang live
tVideoAuto-cli --watch                       # theo dõi bảng kênh & tự ghi live tới khi Ctrl+C
tVideoAuto-cli --channels | --add-channel <URL|@kênh> [--name ..] [--group ..] [--new] [--no-live]
tVideoAuto-cli --import kenh.csv | --export kenh.csv
tVideoAuto-cli --process <chuỗi xử lý | tên mẫu> <file> [file…] [--out <thư mục>]
tVideoAuto-cli --presets                     # liệt kê mẫu xử lý đã lưu
tVideoAuto-cli --startup on|off|status       # khởi động bản giao diện cùng máy (chạy ẩn ở khay: tVideoAuto --tray)
tVideoAuto-cli --install-tools [--force] | --version | --help
```

### Chuỗi xử lý

Các bước phân cách bằng `;`, chạy theo thứ tự (nối file chạy trước tiên, chia phần chạy sau cùng):

| Bước | Giá trị | Ví dụ |
|---|---|---|
| `trim` cắt đoạn | `từ-đến` (giây hoặc `h:mm:ss`), bỏ trống một đầu được | `trim=0:30-2:15` · `trim=-5:00` |
| `crop` cắt khung | tỉ lệ `a:b` (lấy giữa) hoặc `rộngxcao+x+y` | `crop=9:16` · `crop=640x360+10+20` |
| `scale` độ phân giải | cạnh ngắn (px) hoặc `rộngxcao` | `scale=1080` · `scale=1920x1080` |
| `rotate` xoay | `90` · `180` · `270` | `rotate=90` |
| `flip` lật | `h` ngang · `v` dọc · `hv` | `flip=h` |
| `speed` tốc độ | 0.25 – 4 (tiếng giữ cao độ) | `speed=2` · `speed=0.5` |
| `mute` tắt tiếng | – | `mute` |
| `audio` chỉ lấy tiếng | `mp3` · `m4a` · `wav` | `audio=mp3` |
| `split` chia phần | N phút hoặc `Nx` (N phần đều nhau) | `split=10` · `split=3x` |
| `join` nối các file | – (cần ≥ 2 file) | `join;speed=2` |
| `quality` chất lượng nén | `fast` · `normal` · `high` | `quality=high` |

Kết quả đặt tên `<tên gốc> (<tóm tắt>)`, VD `clip (9x16 1080p).mp4`; chia phần → `… - phần 1.mp4`, `… - phần 2.mp4`.

## Dữ liệu

- Windows: `%APPDATA%\tVideoAuto\` – hoặc **portable**: tạo file `portable.txt` cạnh `tVideoAuto.exe` → dữ liệu nằm ngay
  thư mục `data\` bên cạnh (mang theo USB được).
- macOS: `~/Library/Application Support/tVideoAuto/`.
- Gồm: `channels.json`, `rules.json`, `settings.json`, `presets.json` (mẫu xử lý video), `archive.txt` (video đã tải), `history.jsonl`, `tools/`, `youtube/`.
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
