# tVideoAuto – Bảng thuật ngữ Việt ↔ Anh (Glossary)

Chuẩn dịch cho `lang/*.po`. Ưu tiên từ người dùng phổ thông quen trên YouTube Studio / TikTok / các app tải video;
thuật ngữ kỹ thuật (remux, archive) chỉ dùng trong tài liệu, giao diện dùng lời dễ hiểu.

## Chung

| Tiếng Việt (nguồn) | English | Ghi chú |
|---|---|---|
| Tải xuống / tải về | Download | nút chính: TẢI XUỐNG / DOWNLOAD |
| Tải lên | Upload | YouTube |
| Hàng đợi | Queue | |
| Hồ sơ tải | Download profile | bộ tuỳ chọn tải có tên |
| Tải ngay | Start now | bỏ qua lượt chờ |
| Kênh theo dõi | Watched channels | thẻ bảng mapping kênh |
| Bảng mapping kênh | channel mapping table | tài liệu; giao diện dùng "Kênh theo dõi" |
| Theo dõi kênh | Watch channels | bật / tắt toàn bộ |
| Lịch sử | History | |
| Quy tắc xử lý | Processing rule | |
| Cài đặt | Settings | |
| Nhóm | Group | |
| Khung giờ theo dõi | Watch hours | |
| Lập lịch tải video mới | Schedule new-video downloads | |
| Chất lượng / Tốt nhất | Quality / Best | 4K = 2160p, 2K = 1440p, Full HD = 1080p |
| Chỉ âm thanh | Audio only | |
| Tải toàn bộ kênh / playlist | Download entire channel / playlist | |
| Tránh tải trùng | no duplicates | kỹ thuật: download archive |
| Khởi động cùng máy tính | Start with the computer | Windows: "Run at startup" |
| Lịch theo dõi kênh | Channel watch schedule | `T2-T6` ↔ `Mon-Fri`, `T7+CN` ↔ `Sat+Sun` |
| Chạy nền / khay hệ thống | run in background / system tray | macOS: menu bar |
| Lưu tại / thư mục lưu | Save to / output folder | |

## Livestream

| Tiếng Việt | English | Ghi chú |
|---|---|---|
| livestream / live | livestream / live | giữ nguyên |
| Đang live | Live now | trạng thái kênh |
| Đang ghi live | Recording live | trạng thái việc |
| Chờ live nối lại | Waiting for live to resume | |
| Nối live / nối lại nếu live ngắt | Join live / join if the live drops | kỹ thuật: concat |
| Cắt thành từng phần | Split into parts | kỹ thuật: segment |
| Cắt (khi đang ghi live) | Split | kết thúc file đang ghi, ghi tiếp ngay sang file mới |
| Tạm hoãn ghi live / Tiếp tục theo dõi | Live recording on hold / Resume watching | sau khi người dùng Dừng ghi live của kênh đang theo dõi |
| Thời lượng tối thiểu | Minimum duration | |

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
| Quyền riêng tư | Privacy | YouTube Studio: Visibility |
| Kết nối tài khoản | Connect account | |
| Danh sách phát | Playlist | giao diện có thể giữ "playlist" |
| Thẻ | Tags | |
| Công cụ (yt-dlp, ffmpeg) | Tools | |

## Bộ xử lý video

| Tiếng Việt | English | Ghi chú |
|---|---|---|
| Xử lý video (thẻ) | Video tools | |
| Chuỗi xử lý | Processing chain | |
| Mẫu (xử lý) | Preset | |
| Xử lý thêm sau khi tải | Extra processing after download | trong quy tắc |
| Chuyển thành âm thanh | Convert to audio | |
| Cắt khung hình | Crop frame | |
| Đổi độ phân giải | Resize (scale up / down) | |
| Xoay / Lật ngang / Lật dọc | Rotate / Flip horizontal / Flip vertical | |
| Tua nhanh / Chậm | Speed up / Slow down | |
| Cắt đoạn | Trim | |
| Tắt tiếng | Mute | |
| Cắt thành nhiều phần | Split into parts (splitter) | |
| Nối các file | Join files (joiner) | |
| Chất lượng nén | Encoding quality | |
