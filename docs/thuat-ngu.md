# tVideoAuto – Bảng thuật ngữ Việt ↔ Anh (Glossary)

Chuẩn dịch cho `lang/*.po`. Ưu tiên từ người dùng phổ thông quen trên YouTube Studio / TikTok / các app tải video;
thuật ngữ kỹ thuật (remux, archive) chỉ dùng trong tài liệu, giao diện dùng lời dễ hiểu.

**Quy ước chung**
- Dấu thanh **kiểu mới**, thống nhất toàn app và tài liệu: *Tùy, Xóa, Hủy, mã hóa, khỏe, Thụy* (oa / oe / uy cuối âm tiết đặt dấu
  ở nguyên âm đầu; *quý, quỳ* giữ nguyên).
- Viết **file**, **link**, **cookie** (không dùng "tệp", "liên kết" trong giao diện).
- Đường dẫn trong giao diện ghi đúng tên **trang** (cột trái thẻ Cài đặt): *Cài đặt › Chung · Tải xuống · Theo dõi kênh & live ·
  Đăng nhập & cookies · Tải lên & đăng · Telegram · Trợ lý AI (MCP) · Ứng dụng liên kết · Công cụ · Bản quyền & cập nhật* (EN: *Settings › General · Download · Channel watch & live ·
  Sign-in & cookies · Upload & publish · Telegram · AI assistant (MCP) · Linked apps · Tools · License & updates*); hộp *Tùy chọn tải › Tải xuống · Lưu trữ & cập nhật*. Đổi tên một mục → tìm và sửa mọi chuỗi "Cài đặt › …" / "Settings › …".
- English: "sign in" (không "log in / login"); "video ID"; số nhiều của live là **livestreams** (không viết "lives");
  "drive" cho ổ đĩa (không "disk").

## Chung

| Tiếng Việt (nguồn) | English | Ghi chú |
|---|---|---|
| Tải xuống / tải về | Download | nút chính: TẢI XUỐNG / DOWNLOAD |
| Tải lên | Upload | YouTube |
| Hàng đợi | Queue | |
| Hồ sơ tải | Download profile | bộ tùy chọn tải có tên |
| Tải ngay | Start now | bỏ qua lượt chờ |
| Kênh theo dõi | Watched channels | thẻ danh sách kênh; giao diện, dòng lệnh và README đều gọi "Kênh theo dõi" |
| Bảng mapping kênh | channel mapping table | chỉ dùng trong tài liệu kỹ thuật (gd1-desktop.md) |
| Theo dõi kênh | Watch channels | bật / tắt toàn bộ |
| Lịch sử | History | |
| Thư viện | Library | thẻ liệt kê video đang có trên máy (Ctrl+Shift+F); không dùng "Kho video" |
| Thư mục quét · Quét lại · Dừng quét | Scan folders · Rescan · Stop scan | Thư viện |
| Đã tải bằng tVideoAuto · Thư mục lưu · Thư mục khác | Downloaded with tVideoAuto · Save folder · Other folders | nút phạm vi ở Thư viện |
| Ngày sửa · Nguồn | Modified · Source | cột Thư viện |
| Đổi tên theo mẫu · Mẫu tên · Xem trước | Rename by template · Name template · Preview | Thư viện; biến `{name}` `{folder}` `{n}` `{ext}` |
| Chuyển vào thư mục | Move to folder | Thư viện – không dùng "Di chuyển tới" |
| File đi kèm (cùng tên) | Companion files | ảnh bìa / phụ đề / .info.json đổi tên, chuyển theo video |
| Nhận diện loại thật | Real file type detection | tính năng tFolderAudit (Tìm file › Theo loại) – nhắc ở Tìm nâng cao |
| tKit Trọn bộ (mã trọn bộ tKit, TKS) | tKit Suite (tKit Suite key, TKS) | một mã mở Pro mọi app tKit – kho chung `tkit.lic` |
| Kích hoạt Pro · Mã máy · Mã ngắn · Mã dài | Activate Pro · Machine ID · Short key · Long key | Cài đặt › Bản quyền & cập nhật · Giới thiệu › Kích hoạt Pro |
| Dùng thử Pro · Mua / gia hạn Pro · Gỡ mã khỏi máy này | Pro trial · Buy / renew Pro · Remove key from this computer | |
| Chuyển vào Thùng rác | Move to Trash | không xóa hẳn; Windows: Recycle Bin – giao diện vẫn ghi "Trash" |
| Tìm nâng cao | Advanced search | → giới thiệu tFolderAudit |
| Biến (trong mẫu tên) · Chèn biến | Variable · Insert variable | `{channel}`, `{title}`… |
| Biến ngẫu nhiên | Random variables | `{random1}`, `{random2}`… – mỗi biến là danh sách giá trị, lấy ngẫu nhiên một giá trị; không gọi "quy tắc random" / "trường random" |
| Quy tắc xử lý | Processing rule | |
| Cài đặt | Settings | |
| Nhóm | Group | |
| Nhóm kênh | Channel group | "Nhóm theo" ở Lịch sử – tránh trùng ô "Nhóm" của kênh |
| Nhóm theo: Không nhóm · Ngày · Kênh · Nhóm kênh · Nền tảng · Loại | Group by: None · Day · Channel · Channel group · Platform · Type | Lịch sử |
| Kiểu xem: Thẻ (ảnh bìa) · Bảng | View: Cards (thumbnails) · Table | Lịch sử, Kênh theo dõi |
| Hôm nay · Hôm qua | Today · Yesterday | tiêu đề nhóm theo ngày |
| Khung giờ theo dõi | Watch hours | |
| Lập lịch tải video mới | Schedule new-video downloads | |
| Chất lượng / Tốt nhất | Quality / Best | 4K = 2160p, 2K = 1440p, Full HD = 1080p |
| Chỉ âm thanh | Audio only | |
| Tải toàn bộ kênh / playlist | Download entire channel / playlist | |
| Tránh tải trùng | no duplicates | kỹ thuật: download archive |
| Khởi động cùng máy tính | Start with the computer | Windows: "Run at startup" |
| Lịch theo dõi kênh | Channel watch schedule | `T2-T6` ↔ `Mon-Fri`, `T7+CN` ↔ `Sat+Sun` |
| Chạy nền / khay hệ thống | run in background / system tray | macOS: menu bar |
| Thư mục lưu | Save folder | không dùng "nơi lưu"; cột bảng: Lưu tại ↔ Saved to |
| Ổ lưu / Giữ trống tối thiểu | Save drive / Keep at least free | |
| Việc (trong hàng đợi) / mục | Job / item | |
| Tải lại | Download again | khác *Tải lại trang* = Reload page |
| Nhật ký | Log | |
| Kiểu xem: Thẻ / Bảng rút gọn / Bảng chi tiết | View: Cards / Compact table / Detailed table | |
| Đang chạy (bộ lọc) | Running | |
| Đăng nhập | Sign in | Đăng nhập nền tảng (cookies) ↔ Platform sign-in (cookies) |
| Trình duyệt trong app | In-app browser | Windows, WebView2 |
| Tìm video trong mã nguồn trang | Find videos in page source | |
| Mã video | Video ID | |
| Công cụ tải (yt-dlp, ffmpeg) | Download tools | mục Cài đặt |

## Livestream

| Tiếng Việt | English | Ghi chú |
|---|---|---|
| livestream / live | livestream / live | giữ nguyên |
| Đang live | Live now | trạng thái kênh |
| Đang ghi live | Recording live | trạng thái việc |
| Chờ live nối lại | Waiting for live to resume | |
| Nối live / nối lại nếu live ngắt | Merge live / merge if the live drops | kỹ thuật: concat; không dùng "Join" (dễ hiểu là vào xem live) |
| Chia thành từng phần / Chia phần | Split into parts | kỹ thuật: segment; không dùng "Cắt" cho nghĩa này |
| Cắt (nút ✂ khi đang ghi live) | Split recording | như OBS; kết thúc file đang ghi, ghi tiếp ngay sang file mới |
| Tạm hoãn ghi live / Tiếp tục theo dõi | Live recording on hold / Resume watching | sau khi người dùng Dừng ghi live của kênh đang theo dõi |
| Bật / Tắt theo dõi kênh · ĐÃ TẮT | Turn on / off watching · OFF | tắt = tạm dừng, giữ cấu hình |
| Bảng tạm (clipboard) · Theo dõi bảng tạm · Gợi ý tải | Clipboard · Clipboard monitoring · Download suggestion | thuật ngữ Windows tiếng Việt: "Bảng tạm"; không dùng "bộ nhớ tạm" |
| Dọn dẹp bản cũ (bản cập nhật cũ & file tạm) | Clean up old versions | |
| Xóa tất cả kênh | Delete all channels | |
| Nhân bản (kênh) | Duplicate | thêm kênh khác với cấu hình kênh đang chọn; không cho trùng kênh đã có |
| Thời lượng tối thiểu | Minimum duration | |
| Tùy chỉnh bot · Nội dung hướng dẫn (/thelp) · Menu lệnh | Customize bot · Help text · Command menu | Cài đặt › Telegram |
| Xem trước kết quả | Result preview | thẻ Xử lý video; dòng lệnh `--dry-run` |
| Gốc / Kết quả (ô ảnh xem trước) | Source / Result | |
| Khung đầu / Khung cuối (của đoạn giữ lại) | First frame / Last frame | số khung ghi `#n` (đếm từ 0) |
| Đoạn giữ lại · đoạn bị cắt bỏ | Kept segment · removed part | |
| Cắt khung hình (crop) · Cắt đoạn (trim) | Crop · Trim | không lẫn với *Chia phần* (split) |
| Khung hình khóa | Keyframe | `-c copy` chỉ cắt được ở đây |
| Nén lại | Re-encode | ngược lại: giữ nguyên luồng (`-c copy`) |

## Trạng thái việc

| Tiếng Việt | English |
|---|---|
| Đang chờ | Queued |
| Đang tải | Downloading |
| Đang xử lý | Processing |
| Đang tải lên YouTube | Uploading to YouTube |
| Xong | Done |
| Lỗi | Error |
| Đã dừng | Stopped |
| Bỏ qua | Skipped |

## Xử lý & YouTube

| Tiếng Việt | English | Ghi chú |
|---|---|---|
| Đổi sang MP4 (không nén lại) | Convert to MP4 (no re-encoding) | kỹ thuật: remux |
| Riêng tư / Không công khai / Công khai | Private / Unlisted / Public | đúng tên YouTube Studio |
| Chế độ hiển thị (YouTube) | Visibility | đúng YouTube Studio; *Quyền riêng tư* chỉ dùng cho mục giới thiệu dữ liệu ↔ Privacy |
| Kết nối tài khoản | Connect account | |
| Danh sách phát | Playlist | giao diện có thể giữ "playlist" |
| Thẻ | Tags | |
| Kết nối Telegram: Mã bot / Mã ghép | Bot token / Pairing code | |
| Duyệt (audit) của YouTube / Hạn mức | YouTube audit / Quota | "Dự án chưa được YouTube duyệt (audit)" |
| Lịch đăng (thẻ) | Posting schedule | thẻ sau Xử lý video (bước cuối của quy trình), số chờ đăng trên thẻ; quy tắc: *Đăng mỗi … giờ, từ … đến …* |
| Khung giờ đăng · Giờ đăng | Time slot · Post time | |
| Đăng ngay · Bỏ khỏi lịch | Post now · Unschedule | |
| Chờ đăng | Waiting to post | nhóm Lịch sử (gồm chờ lịch + chờ hạn mức) |
| Hẹn giờ công khai (YouTube) | Scheduled publish | YouTube: *Riêng tư* + `publishAt` |
| Lượt xem sau khi đăng (24 giờ / 7 ngày) | Views after posting (24h / 7 days) | |
| Bỏ giá trị kém (biến ngẫu nhiên) | Remove poor values | |
| Kiểm tra trùng nội dung | Duplicate content check | dấu vân tay video; không dùng "Content ID" |
| Vẫn đăng dù trùng nội dung | Post even if duplicate content | |
| Giờ đăng tốt nhất · Chọn giờ theo dữ liệu | Best time to post · Pick times from data | bản đồ giờ × thứ ở thẻ Lịch đăng (lượt xem 24 giờ đầu); không dịch "heatmap" trên giao diện |
| Ảnh bìa tự động · Chữ trên ảnh bìa | Auto thumbnail · Thumbnail text | YouTube `thumbnails.set`; "ảnh bìa" = thumbnail ở mọi chỗ |
| Instagram Reels | Instagram Reels | tài khoản Business / Creator nối Facebook Page; luôn Công khai |
| Hộp thư TikTok (nháp) · Đăng thẳng | TikTok inbox (draft) · Direct post | đúng tên TikTok (Upload to inbox / Direct Post); Chỉ mình tôi ↔ Only me |
| Tự dọn ổ đĩa | Auto disk cleanup | Cài đặt › Tải xuống; chỉ video đã đăng xong trong thư mục lưu |
| Xóa hẳn · Chuyển lên nơi lưu trữ · Nơi lưu trữ | Delete permanently · Move to archive storage · Archive storage | nơi lưu trữ = tài khoản Drive / OneDrive / Dropbox / FTP / SFTP |

## Bộ xử lý video

| Tiếng Việt | English | Ghi chú |
|---|---|---|
| Xử lý video (thẻ) | Video tools | |
| Chuỗi xử lý | Processing chain | |
| Mẫu (xử lý) | Preset | không dùng "bộ xử lý" |
| Xử lý thêm sau khi tải | Extra processing after download | trong quy tắc |
| Chuyển thành âm thanh | Convert to audio | |
| Cắt khung hình | Crop frame | |
| Đổi độ phân giải | Resize (scale up / down) | |
| Xoay / Lật ngang / Lật dọc | Rotate / Flip horizontal / Flip vertical | |
| Tua nhanh / Chậm | Speed up / Slow down | |
| Cắt đoạn | Trim | |
| Tắt tiếng | Mute | |
| Chia thành nhiều phần | Split into parts (splitter) | |
| Chia phần (tự chọn) · điểm cắt | Split (manual) · split point | chế độ 2 của hộp Cắt clip nổi bật (kiểu MP4 Splitter); chế độ 1: *Clip nổi bật (tự tìm)* – Highlights (auto) |
| Xử lý thêm mỗi đoạn | Extra processing per part | bộ xử lý đã lưu áp cho từng đoạn xuất |
| Nối các file | Merge files (merger) | |
| Chất lượng nén | Encoding quality | |
| Phụ đề tự động (nhận dạng giọng nói) | Auto subtitles (speech recognition) | whisper.cpp chạy trên máy; bước `subs=srt\|burn` |
| Phụ đề in vào hình | Burned-in subtitles | không dùng "hardsub" trên giao diện |
| Mô hình nhận dạng giọng nói | Speech recognition model | base / small / turbo |
| Chương tự động · biến `{chapters}` | Auto chapters · `{chapters}` variable | YouTube gọi *Chapters* (00:00 …) |
| Cắt clip nổi bật | Highlight clips | bước `highlights=3x45`; không dùng "auto clipper" |
| Điểm (clip nổi bật) | Score | 0–100, so với phần còn lại của chính video |
| Xuất · Xuất & đăng | Export · Export & post | hộp Cắt clip nổi bật |
| Trợ lý AI (MCP) | AI assistant (MCP) | Model Context Protocol – cùng tên với tNetKit / tFolderAudit |
| Nhận lệnh từ xa / MCP từ xa | Receive commands remotely / remote MCP | |
| Mã kết nối · Tạo mã mới | Connection token · New token | |
| Mã xác nhận (công cụ 2 bước) | Confirmation code (two-step tools) | |
| Nhật ký MCP | MCP log | `mcp-log.csv` |
