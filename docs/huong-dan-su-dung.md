# Hướng dẫn sử dụng tVideoAuto

*English: [user-guide.md](user-guide.md)*

**tVideoAuto** tải video chất lượng cao từ TikTok, YouTube, Facebook, Instagram, Twitch, Kick, Douyin, Bilibili và hơn
1.000 trang khác; **theo dõi kênh** để tự tải video mới, **tự ghi livestream** ngay khi kênh lên sóng, xử lý video
(khung dọc 9:16, cắt đoạn, MP3…) và có thể **tự tải lên YouTube** của bạn.

Trang sản phẩm: https://tinsoftware.net/app/tvideoauto · Hỗ trợ: tinsoftware89@gmail.com

> ⚠️ **Pháp lý:** chỉ tải, ghi và đăng lại nội dung **bạn sở hữu hoặc được chủ sở hữu cho phép**. Bạn chịu trách nhiệm tuân
> thủ điều khoản của từng nền tảng và luật bản quyền. tVideoAuto không vượt DRM, không vượt nội dung trả phí, không xóa watermark.

## Mục lục

1. [Cài đặt & mở lần đầu](#1-cài-đặt--mở-lần-đầu)
2. [Màn hình chính](#2-màn-hình-chính)
3. [Tải video](#3-tải-video)
4. [Hàng đợi](#4-hàng-đợi)
5. [Lịch sử](#5-lịch-sử)
6. [Thư viện – tìm video trên máy](#6-thư-viện--tìm-video-trên-máy)
7. [Kênh theo dõi – tự tải video mới, tự ghi live](#7-kênh-theo-dõi--tự-tải-video-mới-tự-ghi-live)
8. [Ghi livestream](#8-ghi-livestream)
9. [Quy tắc xử lý – thư mục, tên file, tải lên YouTube](#9-quy-tắc-xử-lý--thư-mục-tên-file-tải-lên-youtube)
10. [Xử lý video](#10-xử-lý-video)
11. [Video cần đăng nhập (Facebook, Instagram, riêng tư…)](#11-video-cần-đăng-nhập-facebook-instagram-riêng-tư)
12. [Gửi link từ điện thoại qua Telegram](#12-gửi-link-từ-điện-thoại-qua-telegram)
13. [Gợi ý tải từ bảng tạm](#13-gợi-ý-tải-từ-bảng-tạm)
14. [Tải lên YouTube & nền tảng khác](#14-tải-lên-youtube--nền-tảng-khác)
15. [Cài đặt](#15-cài-đặt)
16. [Cập nhật app](#16-cập-nhật-app)
17. [Dữ liệu, sao lưu, mang sang máy khác](#17-dữ-liệu-sao-lưu-mang-sang-máy-khác)
18. [Bản dòng lệnh (máy chủ)](#18-bản-dòng-lệnh-máy-chủ)
19. [Xử lý sự cố](#19-xử-lý-sự-cố)
20. [Câu hỏi thường gặp](#20-câu-hỏi-thường-gặp)

---

## 1. Cài đặt & mở lần đầu

**Yêu cầu:** Windows 10 / 11 bản 64-bit, có mạng.

1. Tải `tVideoAuto-win64.zip` ở trang phát hành mới nhất:
   https://github.com/tinsoftware/tVideoAuto-releases/releases/latest
2. Giải nén ra một thư mục (VD `D:\tVideoAuto`) → chạy **`tVideoAuto.exe`**. Không cần cài đặt.
3. Windows SmartScreen có thể cảnh báo vì file chưa ký số: bấm **More info › Run anyway**.
4. Lần đầu mở, app tự tải các công cụ cần thiết vào thư mục dữ liệu: **yt-dlp** (bộ tải), **ffmpeg** (ghép / xử lý hình –
   tiếng), **deno** (cần cho YouTube). Chờ dòng trạng thái báo xong là dùng được.

**Bản portable (mang theo USB):** tạo file trống tên `portable.txt` cạnh `tVideoAuto.exe` → mọi dữ liệu (kênh, cài đặt,
lịch sử, công cụ) nằm trong thư mục `data\` ngay bên cạnh.

**Đổi ngôn ngữ / cỡ chữ:** 2 nút trên thanh đầu (**VI / EN** và nút **Aa**, từ 90 tới 175%). Áp dụng ngay, không cần mở lại app – việc đang tải / ghi live / tải lên vẫn chạy tiếp, thẻ và ô đang gõ giữ nguyên.

## 2. Màn hình chính

| Vùng | Nội dung |
|---|---|
| Thanh đầu | Logo (bấm logo / tên app = **Giới thiệu**), **nút phiên bản** (luôn hiện, màu = tình trạng cập nhật – [Cập nhật app](#16-cập-nhật-app)), các nút biểu tượng (rê chuột xem tên): ngôn ngữ **VI / EN**, cỡ chữ, **Hướng dẫn** (mở hướng dẫn này ngay trong app – không cần mạng: mục lục, ô tìm không cần gõ dấu, nút *Mở trong trình duyệt (in)*; phím **F1** mở đúng mục của thẻ đang xem), **Giới thiệu** (phiên bản, **Kiểm tra bản mới**, phím tắt, liên hệ), **Cài đặt** (ngoài cùng bên phải – mở thẻ Cài đặt, **Ctrl+,**) |
| Hàng dán link | **DÁN LINK** · ô link · **TẢI XUỐNG** · *Tìm video trong mã nguồn trang* · *Trình duyệt trong app* (Windows) · ô **Quy tắc** |
| Thanh tùy chọn nhanh | **Hồ sơ** · **Loại** · **Chất lượng** · **Định dạng** · **Ảnh bìa** · **Phụ đề** · nút chọn thư mục lưu · mở thư mục lưu · **Tùy chọn tải** |
| Các thẻ | **Hàng đợi** · **Lịch sử** · **Thư viện** · **Kênh theo dõi** · **Quy tắc** · **Xử lý video** · **Lịch đăng** · **Cài đặt** – xếp theo quy trình: tải về → lưu → theo dõi → áp quy tắc → xử lý → đăng |
| Thanh trạng thái | Nút **Theo dõi: BẬT / TẮT** · số kênh đang theo dõi · dung lượng ổ lưu (thanh %) · giới thiệu tFolderAudit |

**Theo dõi: BẬT / TẮT** (góc dưới trái) bật / tắt toàn bộ việc kiểm tra kênh (live và video mới). Tắt khi bạn muốn máy
yên tĩnh – các việc đang tải vẫn chạy tiếp.

## 3. Tải video

### Cách nhanh nhất

Sao chép link video (trình duyệt, app điện thoại qua Zalo / Messenger…) → bấm **DÁN LINK**. App dán và tải ngay với tùy chọn
đang chọn ở thanh tùy chọn nhanh.

### Dán một hay nhiều link

Dán vào ô link (**mỗi dòng một link**) → bấm **TẢI XUỐNG**. App tự nhận loại link:

| Link | App làm gì |
|---|---|
| Video / Reels / Shorts | Tải video |
| Link Chia sẻ của app TikTok (`vt.tiktok.com/…`) | Tự mở ra link thật rồi tải |
| Link phiên live (VD `tiktok.com/@kenh/live`) | **Ghi live** (xem [mục 8](#8-ghi-livestream)) |
| Trang kênh TikTok (`tiktok.com/@kenh`) | Kênh đang live → ghi live; không live → báo và gợi ý theo dõi |
| Bài **Threads** (`threads.com/@tên/post/…`, link Chia sẻ `threads.com/share/…`) | Đọc trang nhúng công khai, tải bản chất lượng cao nhất Threads cho xem không cần đăng nhập (thường 720p); bài chỉ có ảnh / riêng tư → báo rõ |
| Kênh / playlist | Dùng nút **Tải toàn bộ kênh / playlist** (bên cạnh) – bỏ qua video đã tải |

**Tải nhiều link** – dán từ 2 link trở lên (hoặc bấm nút danh sách cạnh **TẢI XUỐNG**, kéo thả file `.txt` / `.csv` vào cửa sổ)
mở hộp xem trước: dán được cả đoạn văn lẫn lộn (tin nhắn, ghi chú – app tự lọc link), **Mở file .txt / .csv…**; bảng từng link
với nền tảng và tình trạng *Mới* · *Đang trong Hàng đợi* · *Đã tải (có trong Lịch sử)* (mặc định bỏ, tích để tải lại);
link trùng (cùng video dù khác dạng link) tự gộp; dòng đếm *Sẵn sàng · trùng · đang trong Hàng đợi · đã tải*; chọn **Hồ sơ tải**
và **Quy tắc** cho cả đợt → **TẢI N VIDEO**. Các video tải lần lượt theo *Cài đặt › Tải xuống* (số tải cùng lúc, mức thận trọng).

Hình và tiếng tốt nhất được ghép tự động thành **MP4**. Mặc định ưu tiên **H.264 + AAC** khi cùng độ phân giải để mở được
trên mọi máy, TV, điện thoại (tắt ở *Cài đặt › Tải xuống* nếu muốn AV1 / VP9).

### Thanh tùy chọn nhanh

- **Hồ sơ tải** – bộ tùy chọn có tên, chọn một lần là điền đủ các ô bên cạnh:
  *Tốt nhất theo nguồn* · *Full HD 1080p – mở được trên TV (MP4 H.264)* · *HD 720p – nhẹ* · *480p* · *4K* ·
  *Hình đẹp nhất (AV1 / VP9, MKV)* · *Video + phụ đề Việt / Anh* · *Âm thanh MP3* · *Âm thanh M4A*.
  Mục **Quản lý hồ sơ…** ở cuối danh sách: thêm, sửa, nhân bản, xóa, ẩn / hiện, sắp xếp, đặt lại mặc định.
  Đổi một ô bất kỳ → hồ sơ thành *(Tùy chỉnh)*.
- **Loại:** Video · Âm thanh MP3 (hợp mọi máy) · M4A (giữ nguyên chất lượng gốc) · WAV (không nén – để biên tập).
- **Chất lượng:** Tốt nhất theo nguồn · 8K · 4K · 2K · 1080p · 720p · 480p · 360p. Không nâng được cao hơn bản gốc.
- **Định dạng:** Tự động (MP4) · MP4 · MKV – chỉ đổi “vỏ”, không nén lại, không giảm chất lượng.
- **Ảnh bìa:** lưu file `.jpg` cùng tên cạnh video (MP3 / M4A được gắn ảnh bìa và tên bài vào file).
- **Phụ đề:** Không tải · Tiếng Việt · English · cả hai · tất cả (file `.srt` cùng tên).
- **Thư mục lưu:** bấm để đổi; nút bên cạnh mở thư mục trong Explorer.
- **Tùy chọn tải** (nút cuối hàng): đủ các ô trên + tự cập nhật yt-dlp (mỗi ngày / mỗi tuần / tắt).
- **Quy tắc** (ô cạnh nút TẢI XUỐNG): quy tắc xử lý dùng cho video thêm tay – xem [mục 9](#9-quy-tắc-xử-lý--thư-mục-tên-file-tải-lên-youtube).

Mỗi việc giữ tùy chọn **lúc thêm vào** – đổi thanh tùy chọn sau đó không ảnh hưởng việc đang chờ.

### Không trùng lặp

Video đã tải được ghi nhớ (`archive.txt`) – dán lại cùng link, tải cả kênh hay theo dõi kênh đều không tải lần hai.

## 4. Hàng đợi

Nơi hiện mọi việc đang tải, đang ghi live, đang xử lý, đang tải lên YouTube.

- **Kiểu xem** (nút trên thẻ): *Thẻ* (ảnh bìa + thanh tiến độ – mặc định) · *Bảng rút gọn* · *Bảng chi tiết*; bảng bật / tắt
  được cột **Định dạng · Lưu tại · Thêm lúc · Xong lúc**.
- **Sắp xếp** (nút cạnh Kiểu xem, hoặc bấm tiêu đề cột ở dạng bảng): *Mới thêm trước* (mặc định) · *Cũ trước* · *Tiêu đề A–Z* ·
  *Dung lượng lớn trước* · *Trạng thái (đang chạy → lỗi → xong)* · *Tiến độ cao trước*; cột đang sắp có ▲ / ▼, app nhớ lựa chọn.
- **Chọn nhiều mục** (Ctrl / Shift + bấm, Ctrl+A) → hiện thanh *N mục đã chọn*: **Tải ngay · Dừng · Tải lại · Mở thư mục ·
  Sao chép link** (mỗi link một dòng) **· Xóa khỏi danh sách · Bỏ chọn** – làm một lần cho cả nhóm.
- **Lọc** bằng các chip có số đếm: *Tất cả · Đang chạy · Chờ · Lỗi · Đã dừng · Xong*.
- **Chọn nhiều** (Ctrl / Shift + bấm) rồi Dừng / Tải lại / Xóa cùng lúc.
- **Tải ngay:** bắt đầu mục đang chọn không chờ lượt (vượt giới hạn tải cùng lúc).
- Nút trên thẻ theo trạng thái: **Dừng · Tải lại · Mở file · Mở thư mục · Nhật ký**.
- **Dừng lúc đang ghi live:** phần đã ghi vẫn chạy tiếp theo quy tắc – trạng thái đổi *Đang xử lý* → *Đang tải lên YouTube* (có %) →
  *Xong* kèm **link YouTube** và nhãn **Đã lên YouTube**; nút nhỏ **Mở trên YouTube** trên thẻ (file đã xóa sau khi tải lên thì nút
  chính đổi thành **YouTube**), cũng có ở menu chuột phải và thẻ **Lịch sử**. Bấm **Dừng** lần nữa khi đang xử lý / tải lên = hủy bước đó.
- **Dừng lúc đang tải video thường:** file tải dở bị bỏ, không tải lên; video đã tải xong trước đó (playlist) vẫn xử lý + tải lên.
- **Menu chuột phải:** Mở file · Mở thư mục · Sao chép link · Mở trong trình duyệt · Tải ngay · Tải lại · Dừng ·
  *Cắt – ghi tiếp sang file mới* (live) · *Tiếp tục theo dõi live kênh này* · **Theo dõi kênh này** · Dừng tất cả ·
  Chạy lại tất cả (đã dừng / lỗi) · Nhật ký · Xóa khỏi danh sách · Xóa mục đã xong.
- **Lỗi:** chọn mục lỗi → dải đỏ dưới bảng ghi lý do **bằng tiếng Việt kèm cách xử lý** (video riêng tư / bị xóa, giới hạn
  tuổi, cần đăng nhập, bị giới hạn tạm thời 429…), nút **Tải lại · Nhật ký · Sao chép lỗi**. Link live mà kênh không live
  → trạng thái *Bỏ qua* (không tính là lỗi).
- Video tải xong **tự chuyển sang Lịch sử** sau 30 giây (tắt ở *Cài đặt › Tải xuống*).

## 5. Lịch sử

Danh sách mọi video đã tải / ghi / xử lý: thời gian, nền tảng, kênh, dung lượng, nơi lưu.

- **Kiểu xem:** *Thẻ (ảnh bìa)* – mặc định, mỗi video một thẻ có ảnh bìa, tiêu đề, kênh, dung lượng, thời lượng, nơi lưu và
  nút thao tác – hoặc *Bảng* (nhiều cột, gọn).
- **Màu theo dạng** (chú giải màu ngay trên danh sách): ● Đã tải *xanh lá* ·
  ● Đã ghi live *tím* · ● Đã xử lý *xanh ngọc* ·
  ● Đã lên YouTube *đỏ* · ● Đã đăng nơi khác *xanh dương* ·
  ● Chờ đăng *vàng* (theo [Lịch đăng](#lịch-đăng) hoặc hết hạn mức YouTube – kèm giờ tự đăng) · ● Lỗi *cam*.
  Thẻ: vạch màu bên trái + chữ trạng thái; bảng: cột *Trạng thái* (trên Windows cả dòng tô theo màu đó).
- **Lọc theo dạng:** chú giải màu cũng là nút lọc, kèm số video mỗi dạng – bấm *Chờ đăng* để chỉ xem video chờ đăng, bấm thêm *Lỗi* để xem cả hai;
  bấm lại để bỏ một dạng, bấm *Tất cả* để bỏ lọc.
- **Nhóm theo:** *Không nhóm · Ngày* (mặc định – *Hôm nay*, *Hôm qua*, rồi từng ngày) *· Kênh · Nhóm kênh* (ô *Nhóm* của kênh
  theo dõi) *· Nền tảng · Loại* (Video / Livestream / Kênh – playlist / Xử lý video). Mỗi nhóm có dòng tiêu đề kèm số video;
  bấm dòng tiêu đề để chọn cả nhóm.
- Thanh nút: **Mở file** (nút chính) · **Mở thư mục** · **Tải lên / đăng** · **Clip nổi bật** · **Thao tác khác ▾** (*Mở link đã đăng · Theo dõi kênh ·
  Xử lý video · Làm mới · Xóa lịch sử*) · **Nhóm theo** · **Kiểu xem**. Hàng tùy chọn tải (Hồ sơ · Loại · Chất lượng…) chỉ hiện ở thẻ Hàng đợi.
- **Mở file · Mở thư mục · Mở link đã đăng** (YouTube hoặc nền tảng khác; đăng nhiều nơi → hiện danh sách chọn từng link + *Sao chép tất cả link*; cũng có ở menu chuột phải) · **Làm mới** · **Xóa lịch sử** (chỉ xóa danh sách, không xóa file).
- **Tải lên / đăng:** chọn một hay nhiều video (file còn trên máy) → chọn **quy tắc** có nơi đăng (YouTube và / hoặc Vimeo,
  Dailymotion, PeerTube, Telegram – mục 14) → mỗi video thành một việc *Tải lên / đăng* ở Hàng đợi. Tiêu đề, mô tả, thẻ, chế độ
  hiển thị, playlist và tài khoản lấy theo quy tắc. Ô *Xóa file trên máy sau khi tải lên thành công* tự tick nếu quy tắc có bật –
  bỏ tick để giữ file lần này. Video đã đăng trước đó vẫn chọn được (hộp thoại báo sẽ đăng thêm lần nữa). Trên thẻ còn có nút nhỏ
  *Tải lên / đăng* cho từng video. Xong, Lịch sử ghi link từng nơi (*Đã lên YouTube, Vimeo…*).
- Cột **File** ghi rõ khi file không còn: *Đã xóa sau khi tải lên YouTube – đường dẫn cũ* (quy tắc bật *Xóa file trên máy sau khi tải lên thành công*)
  hoặc *Không còn trên máy – đường dẫn cũ* (file bị xóa / chuyển đi bằng cách khác).
- **Xử lý video:** gửi các video đang chọn sang thẻ *Xử lý video*.
- **Thống kê** (nút trên thanh): số video đã tải / đã đăng, cột **theo nền tảng** (YouTube, TikTok, Facebook, Vimeo, Telegram, Lưu trữ…),
  lượt xem YouTube trung bình 24 giờ / 7 ngày + 5 video nhiều lượt xem nhất, theo kênh, 8 tuần gần nhất; chọn 7 / 30 / 90 ngày / mọi thời gian.
  **Xuất CSV…**: mỗi video một dòng (kênh, tiêu đề, nơi đã đăng, link, lượt xem, tình trạng YouTube) – mở bằng Excel / Google Sheets.
  Nền tảng khác chưa cho đọc lượt xem qua API nên chỉ đếm số video đã đăng.
- **Gợi ý tiêu đề & hashtag (AI)…** (chuột phải): xem [Gợi ý tiêu đề & hashtag bằng AI](#gợi-ý-tiêu-đề--hashtag-bằng-ai).
- **Cắt clip nổi bật…** (chuột phải): tự tìm đoạn hay của video / live dài để cắt thành clip ngắn – xem [Cắt clip nổi bật](#cắt-clip-nổi-bật).
- **Lượt xem 24h** (cột ở kiểu xem bảng) và dòng *Lượt xem: … (24 giờ) · … (7 ngày)* trên thẻ: số lượt xem YouTube sau khi đăng –
  xem [Lượt xem sau khi đăng](#lượt-xem-sau-khi-đăng).
- **Theo dõi kênh:** chọn một hay nhiều video → đưa **kênh của chúng** vào *Kênh theo dõi* (tự tải video mới, tự ghi live nếu
  nền tảng có live). Kênh đã có thì bỏ qua.

## 6. Thư viện – tìm video trên máy

Thẻ **Thư viện** (phím tắt **Ctrl+Shift+F**) liệt kê các file video **đang có trên máy** – cả video tải bằng tVideoAuto lẫn video
từ nơi khác – để tìm, sắp xếp và dùng tiếp (xử lý, tải lên) mà không phải mở trình quản lý file.

- **Thư mục quét:** mặc định là thư mục lưu của app, *Video* (macOS: *Movies*), *Tải về* (Downloads) và *Màn hình nền*. Nút
  **Thư mục quét** → *Thêm thư mục…* (ổ ngoài, thư mục NAS…), bấm tên thư mục để bỏ khỏi danh sách, *Về mặc định*. App không tự
  quét cả ổ đĩa; thêm cả ổ thì app hỏi trước (có thể lâu).
- **Quét:** lần đầu mở thẻ app tự quét; **Quét lại** khi có file mới (bấm lần nữa khi đang quét = *Dừng quét*). Quét chạy nền,
  **chỉ đọc tên, dung lượng, ngày sửa** – không mở nội dung file, không gửi gì ra ngoài. Bỏ qua thư mục ẩn / hệ thống.
- **Nhận ra video theo đuôi file:** MP4, MKV, WEBM, MOV, M4V, AVI, FLV, TS, WMV, 3GP, MPG / MPEG, M2TS / MTS, OGV, VOB, F4V.
- **Lọc:** ô **Tìm theo tên file** (không cần gõ dấu – *hom nay* khớp *Hôm nay*; **Ctrl+F** khi đang ở thẻ) · thời gian *Hôm nay /
  7 ngày qua / 30 ngày qua / 1 năm qua* · dung lượng *Dưới 100 MB / 100 MB – 1 GB / Trên 1 GB* · nút phạm vi **Tất cả · Đã tải bằng
  tVideoAuto** (file có trong Lịch sử) **· Thư mục lưu · Thư mục khác** kèm số video.
- **Sắp xếp:** *Mới sửa gần đây · Tên · Dung lượng (lớn trước) · Thư mục*, và chiều ngược lại. Cột **Nguồn** ghi kênh · nền tảng
  với video tải bằng tVideoAuto.
- **Kiểu xem:** **Thẻ (ảnh bìa)** (mặc định) hoặc **Bảng**. Ảnh bìa lấy từ Lịch sử (video tải bằng tVideoAuto); video khác app tạo
  ảnh ở nền bằng ffmpeg (khung giây thứ 3, lưu trong thư mục dữ liệu `library-thumbs`) – thẻ tự hiện ảnh khi tạo xong.
- **Nhóm theo:** *Không nhóm · Thư mục · Ngày sửa* (*Hôm nay*, *Hôm qua*, ngày). Bấm tiêu đề nhóm (kiểu thẻ) để chọn cả nhóm.
- Thanh nút: **Quét lại** · **Thư mục quét** · **Mở file** · **Mở thư mục** · **Tải lên / đăng** · **Thao tác khác ▾** (*Xử lý video ·
  Cắt clip nổi bật… · Đổi tên theo mẫu… · Chuyển vào thư mục… · Chuyển vào Thùng rác · Xuất CSV*) · Kiểu xem · Nhóm theo · Sắp xếp · **Tìm nâng cao**.
- **Thao tác** (nút trên thanh hoặc chuột phải, chọn nhiều bằng Ctrl / Shift): **Mở file** (Enter / nhấp đúp) · **Mở thư mục** ·
  *Sao chép đường dẫn* · **Xử lý video** (gửi sang thẻ Xử lý video) · **Tải lên / đăng** (theo quy tắc, như ở Lịch sử – file
  không có trong Lịch sử thì tiêu đề lấy theo tên file) · *Mở link gốc* (video tải bằng tVideoAuto) · **Chuyển vào Thùng rác**
  (phím Delete; lấy lại được từ Thùng rác, không xóa hẳn) · **Xuất CSV** (danh sách đang hiện – mở bằng Excel).
- **Đổi tên theo mẫu:** chọn các video → **Đổi tên theo mẫu** → nhập mẫu bằng biến (bấm nút để chèn): `{name}` tên cũ · `{folder}`
  tên thư mục chứa · `{date}` ngày sửa (2026-12-04) · `{time}` giờ sửa (20-15) · `{yyyy}` `{mm}` `{dd}` `{hh}` `{nn}` · `{n}` số thứ tự
  theo thứ tự đang hiện (01, 02…) · `{ext}` đuôi · `{channel}` `{title}` `{platform}` (chỉ có ở video tải bằng tVideoAuto) ·
  `{random1}`… (biến ngẫu nhiên). Không cần ghi đuôi – giữ đuôi cũ. Khung **Xem trước** hiện *tên cũ → tên mới* trước khi đổi.
  VD `{date} {channel} - {title}`, `Chuyến đi {n}`.
- **Chuyển vào thư mục:** chọn các video → **Chuyển vào thư mục** → chọn thư mục đích. Khác ổ đĩa thì app chép xong, so dung lượng
  rồi mới xóa file cũ (giữ ngày sửa).
- Đổi tên và chuyển đều **kèm file đi kèm cùng tên** (ảnh bìa `.jpg` / `.webp`, phụ đề `.srt` / `.vi.vtt`, `.info.json`…),
  **không ghi đè**: trùng tên thì thêm *(2)*, *(3)*…; video tải bằng tVideoAuto được cập nhật đường dẫn mới trong **Lịch sử**
  (vẫn mở file, tải lên được). Chạy nền – dòng trạng thái hiện tiến độ; file đang mở ở chương trình khác thì bỏ qua và báo lại.
- **Tìm nâng cao:** nút **Tìm nâng cao** mở **tFolderAudit** (cùng nhà phát triển) và gửi sang các thư mục đang quét ở Thư viện
  (tFolderAudit lưu thành bộ nguồn *tVideoAuto* rồi quét; máy chưa có thì hộp thoại hỏi **Tải & cài tự động** / **Chọn đường dẫn…** /
  **Mở trang tải** – xem *Cài đặt › Ứng dụng liên kết*). tFolderAudit: tìm file trùng lặp theo nội dung,
  **nhận diện loại thật** theo nội dung file (tìm cả video đã bị đổi đuôi, file không đuôi, file giả dạng – *Tìm file › Theo loại*),
  cây thư mục theo dung lượng, file lớn nhất, thống kê theo loại / tuổi file, quét cả ổ đĩa / ổ mạng và xuất báo cáo.
- Dòng lệnh: `tVideoAuto-cli --find-videos [<thư mục>] [--csv <file.csv>]` (xem [mục 18](#18-bản-dòng-lệnh-máy-chủ)).

## 7. Kênh theo dõi – tự tải video mới, tự ghi live

### Thêm kênh

Thẻ **Kênh theo dõi › Thêm kênh**:

| Ô | Ý nghĩa |
|---|---|
| **Link / @tên kênh** | Mỗi dòng một kênh – VD `https://www.tiktok.com/@tenkenh`, `@tenkenh`, `https://www.youtube.com/@kenh`, `https://www.twitch.tv/kenh`. Kênh đã có sẽ được bỏ qua. |
| **Nền tảng** | Dùng cho dòng chỉ ghi `@tên` (không có link) |
| **Tên hiển thị** | Dùng đặt tên thư mục / file; trống = @tên kênh |
| **Nhóm** | VD *Bán hàng*, *Đối tác A* – thư mục cấp 1 khi quy tắc có `{group}` |
| **Tự phát hiện & ghi livestream** · *Kiểm tra live mỗi (giây)* | Kênh lên live là ghi ngay. 60 giây là hợp lý – kiểm tra quá dày dễ bị chặn tạm thời |
| **Tự tải video mới đăng** · *Kiểm tra mỗi (phút)* | Lần kiểm tra đầu **chỉ đánh dấu video đã có**, không tải lại cả kênh |
| **Khung giờ theo dõi** | VD `19:00-23:59;05:00-08:00` · qua nửa đêm `22:00-02:00` · theo thứ `T2-T6 19:00-23:00; T7+CN` · trống = cả ngày. Kênh có khung giờ được **ưu tiên** kiểm tra live trong khung đó; kênh cả ngày được giãn ra (Cài đặt › Theo dõi kênh & live › Kiểm tra live tối đa) – đặt khung giờ cho kênh hay live giờ cố định để không bị chậm |
| **Hồ sơ tải / Chất lượng** | Riêng cho kênh này |
| **Quy tắc xử lý** | Thư mục, tên file, nối / chia phần live, tải lên YouTube |
| **Thư mục lưu / Tên file** | Ghi đè quy tắc cho riêng kênh (VD thẳng vào thư mục chính) |
| **Ghi chú** | Tùy ý |

Nền tảng **tự ghi live được:** TikTok, YouTube, Twitch, Kick, Facebook, Douyin, Bilibili. Instagram và trang khác: chỉ tự
tải video mới.

Cách thêm nhanh khác: menu chuột phải *Theo dõi kênh này* ở Hàng đợi, nút *Theo dõi kênh* ở Lịch sử, lệnh `/tlive`
`/tvid` `/tvdls` qua Telegram.

### Quản lý kênh

- **Sửa · Nhân bản** (thêm kênh khác với cấu hình kênh đang chọn) · **Xóa** · **Bật / tắt** (tạm dừng, giữ cấu hình – kênh
  tắt hiện nền xám, chữ *ĐÃ TẮT*) · **Kiểm tra ngay** · **Tải toàn bộ kênh**.
- **Chọn nhiều kênh** (Ctrl / Shift, **Ctrl+A** chọn hết) rồi Bật / tắt hoặc **Delete** để xóa. Menu chuột phải có
  **Xóa tất cả kênh…**.
- **Nhập CSV / Xuất CSV:** soạn danh sách kênh bằng Excel – mẫu `docs/kenh-mau.csv`.
- Cột *Tải thành công gần nhất* cho biết kênh còn hoạt động hay không.
- **Kiểu xem:** *Thẻ (ảnh bìa)* – mặc định: ảnh bìa video tải xong gần nhất, tên kênh, nhãn (nhóm, nền tảng, Live, Video mới),
  lần tải gần nhất, trạng thái (*Đang theo dõi · ĐANG LIVE · Đang kiểm tra · ĐÃ TẮT*); nút *Kiểm tra* (kênh tắt: *Bật lại*) và
  nút nhỏ Sửa · Mở trong trình duyệt · Bật / tắt · Xóa. Hoặc *Bảng* (nhiều cột).

### Lịch theo dõi chung

*Cài đặt › Theo dõi kênh & live › Lịch theo dõi kênh* – VD `T2-T6 18:00-23:59; T7+CN` hoặc `Mon-Fri 19:00-23:00`.
Ngoài lịch app tạm nghỉ, không kiểm tra kênh nào. *Lập lịch tải video mới* (VD `01:00-06:00`) để tải video mới vào ban đêm.

## 8. Ghi livestream

- **Tự động:** kênh bật *Tự phát hiện & ghi livestream* → lên live là ghi từ phút đầu. App chờ ngẫu nhiên **3–9 giây** trước khi
  ghi (giống người thật, ít bị chặn – chỉnh ở *Cài đặt › Theo dõi kênh & live*).
- **Bằng tay:** dán link live (VD `tiktok.com/@kenh/live`) → ghi ngay.
- **Live rớt mạng / ngắt giữa chừng:** app chờ live nối lại (mặc định 5 phút) rồi **nối thành một file**.
- **Cắt – ghi tiếp sang file mới** (menu chuột phải khi đang ghi): đóng file hiện tại (xử lý / tải lên được ngay) và ghi tiếp
  liền sang file mới – giống OBS.
- **Dừng** việc ghi live của kênh đang theo dõi → kênh **tạm hoãn ghi** tới khi phiên live đó kết thúc (không tự ghi lại ngay);
  *Tiếp tục theo dõi live kênh này* để ghi lại.
- Cùng kênh + cùng giờ bắt đầu phiên → không ghi lần hai.
- Live **luôn được ưu tiên**, không phải xếp hàng sau video. Số live ghi cùng lúc: *Cài đặt › Tải xuống*.
- Quy tắc xử lý của kênh quyết định: bỏ bản ghi quá ngắn, thời gian chờ nối, **chia thành từng phần N phút**.

## 9. Quy tắc xử lý – thư mục, tên file, tải lên YouTube

Thẻ **Quy tắc** – mỗi quy tắc là một cách lưu / xử lý; gán cho kênh theo dõi hoặc chọn ở ô *Quy tắc* cạnh nút TẢI XUỐNG.
Sửa quy tắc (hoặc đổi quy tắc của kênh) trong lúc đang ghi live / đang tải: phần nối, xử lý, đặt tên và đăng dùng **thiết lập mới nhất** – không cần dừng ghi.

| Mục | Nội dung |
|---|---|
| **Lưu trữ & đặt tên** | Tên quy tắc · **Thư mục con** · **Tên file** · Đổi sang MP4 (không nén lại) |
| **Livestream** | Bỏ bản ghi ngắn hơn (giây) · Nối lại nếu live ngắt dưới (phút) · Chia thành từng phần (phút) |
| **Xử lý thêm sau khi tải** | Mẫu / chuỗi xử lý (xem [mục 10](#10-xử-lý-video)) · Giữ cả file gốc |
| **Tải lên YouTube** | Tự tải lên · Tài khoản · Tiêu đề · Mô tả · Thẻ · Chế độ hiển thị · Lên lịch công khai · Playlist ID · Xóa file trên máy sau khi tải lên |

**Biến trong thư mục / tên file / tiêu đề** (bấm nút chèn biến, dòng *Ví dụ:* cập nhật ngay khi gõ):

| Biến | Ý nghĩa | Biến | Ý nghĩa |
|---|---|---|---|
| `{platform}` | nền tảng | `{date}` | 2026-12-03 |
| `{channel}` | tên kênh | `{time}` | 19h05 |
| `{group}` | nhóm | `{yyyy}` `{mm}` `{dd}` | năm, tháng, ngày |
| `{title}` | tiêu đề | `{hh}` `{nn}` | giờ, phút |
| `{id}` | mã video | `{kind}` | video / live |

VD thư mục `{group}/{channel}/{yyyy}-{mm}`, tên file `{channel} {date} {time}` → `Bán hàng/Shop A/2026-12/Shop A 2026-12-03 19h05.mp4`.
Dùng `/` để tạo nhiều cấp thư mục.

### Biến ngẫu nhiên `{random1}`, `{random2}`…

Nút **Biến ngẫu nhiên** ở thẻ Quy tắc: mỗi biến là **một danh sách giá trị** (mỗi dòng một giá trị). Mỗi lần đặt tên, biến được
thay bằng **một giá trị chọn ngẫu nhiên** – để tên file, tiêu đề, mô tả đỡ lặp lại khi đăng nhiều video.

- VD `{random1}` = *hôm nay · sáng nay · bữa nay*, tiêu đề tải lên `{channel} live {random1}` → *Shop A live sáng nay*,
  lần sau có thể là *Shop A live bữa nay*.
- Dùng được ở mọi chỗ có biến: **Thư mục con**, **Tên file** của quy tắc; **Thư mục lưu**, **Tên file** riêng trong hồ sơ
  **kênh theo dõi**; **Tiêu đề, Mô tả, Thẻ** khi tải lên YouTube / nền tảng khác. Nút `{random1}`… nằm cùng hàng *Chèn biến*
  (rê chuột xem các giá trị).
- Mỗi chỗ xuất hiện lấy giá trị riêng (thư mục và tên file có thể khác nhau). Xóa hết giá trị của một biến = bỏ biến đó; biến chưa
  có giá trị được thay bằng chuỗi trống.
- **Tiêu đề đăng được chốt một lần** lúc bắt đầu tải lên: mọi nền tảng của lần đăng đó nhận **cùng một tiêu đề / mô tả / thẻ**;
  lần tự tải lên lại (hết hạn mức YouTube) hay *Tải lên / đăng* tiếp nơi còn lỗi cũng dùng đúng bản đã chốt (không bốc giá trị mới).
  Tiêu đề thật hiện ở thẻ Hàng đợi (*YouTube: “…”* khi đang tải lên, *Đã đăng: “…”* khi xong), thông báo (*Đã tải lên YouTube: “…” link*),
  thẻ Lịch sử (*Đã đăng: “…”*), cột **Tiêu đề đã đăng** ở kiểu xem bảng; chuột phải › **Sao chép tiêu đề đã đăng** chép cả tiêu đề,
  mô tả, thẻ. Nền tảng giới hạn độ dài (YouTube 100 ký tự, PeerTube 120, Vimeo 128…) thì thông báo hiện đúng bản đã rút gọn.
- Bản miễn phí dùng **1 biến** (`{random1}`); từ `{random2}` trở đi là tính năng **PRO** (trong thời gian dùng thử Pro dùng được
  hết). Khi không có Pro, biến thứ 2 trở đi vẫn giữ giá trị nhưng được thay bằng chuỗi trống. Nút **Kích hoạt Pro…** trong hộp
  *Biến ngẫu nhiên* mở màn hình Kích hoạt Pro ([mục 16](#16-cập-nhật-app)).

## 10. Xử lý video

Thẻ **Xử lý video** – cắt và xử lý video có sẵn trên máy (hoặc tự động sau khi tải, qua quy tắc). Gộp cả việc **cắt đoạn hay / tự chọn đoạn**.

**Bên trái – danh sách video:** trên cùng là **Cài đặt chung**, dưới là từng video với nhãn **Theo chung** hoặc **Riêng** và dòng tóm
tắt cách xử lý. **Thêm video** (hoặc kéo thả vào cửa sổ, hoặc *Lịch sử / Thư viện › Cắt và xử lý…*, nút 🎬 trên thẻ live xong ở Hàng đợi).
Video mới thêm **theo Cài đặt chung** – chỉnh một lần cho cả danh sách. Video cần xử lý khác: chọn video đó, bật **Cài đặt riêng**
(góc trên phải) – hoặc cứ chỉnh, app tự chuyển video đó sang Riêng. *Áp cài đặt này cho tất cả video* (bước Nguồn) = lấy cài đặt riêng
của video đang chọn làm cài đặt chung và đưa mọi video khác về Theo chung.

**Bên phải – 4 bước** (bấm thẳng tên bước hoặc **Tiếp / Quay lại**; dòng dưới cùng tóm tắt *Cắt · Định dạng · Lưu / đăng*):

1. **Nguồn** – thông tin video (thời lượng, kích thước, độ phân giải); Cài đặt chung: số video theo chung / riêng.
2. **Cắt đoạn** – *Lấy phần nào của video?*
   - **Cả video** – giữ nguyên độ dài.
   - **Đoạn hay nhất** – app tự tìm đoạn sôi động (xem *Cắt clip nổi bật* dưới); Cài đặt chung chỉ chọn **số đoạn × số giây** (tìm lúc xử lý),
     video đang chọn thì hiện trình cắt để xem / chỉnh từng đoạn.
   - **Tự chọn đoạn** (chỉ từng video) – đặt điểm cắt, chia đều, tích đoạn cần giữ.
3. **Định dạng** – *Bạn sẽ đăng ở đâu?* **Dọc 9:16** (TikTok, Shorts, Reels) · **Ngang 16:9** · **Vuông 1:1** · **Giữ nguyên**; thêm **Nét 1080p**,
   **Tăng tốc ×1.5**, **Phụ đề tự động**. **Nâng cao** = chuỗi bước đầy đủ (bảng dưới): mẫu có sẵn 💾 / 🗑, thêm bước, ↑ ↓, chuỗi dạng chữ.
   Khung **Xem trước kết quả** (Gốc → Kết quả) ở dưới.
4. **Xuất** – **Lưu tại** (trống = cạnh video gốc), **Đăng luôn theo quy tắc** (của Cài đặt chung hoặc của video Riêng);
   **Thành phẩm sẽ như thế này**: mỗi video sẽ tạo ra là một thẻ (khung hình, kiểu khung, độ dài, nơi lưu / đăng), bấm ảnh hoặc
   **Phát thử** = app xử lý thật 6 giây đầu đoạn rồi mở cho xem. **BẮT ĐẦU TẠO N VIDEO** → việc vào Hàng đợi, video **rời danh sách**
   (không bị xếp lại lần sau – kết quả ở Lịch sử); video không có gì để làm (cả video + giữ nguyên khung) ở lại. Cùng file + cùng chuỗi đang chờ / chạy không thêm lần nữa.

### Các bước

| Bước | Giá trị | Ví dụ chuỗi |
|---|---|---|
| Chuyển thành âm thanh | MP3 · M4A · WAV | `audio=mp3` |
| Cắt khung hình (crop) | tỉ lệ (lấy giữa), tỉ lệ + tự giữ người nói, hoặc vùng `rộngxcao+x+y` | `crop=9:16` · `crop=9:16@auto` · `crop=640x360+10+20` |
| Đổi độ phân giải | cạnh ngắn hoặc `rộngxcao` | `scale=1080` · `scale=1920x1080` |
| Xoay | 90 · 180 · 270 | `rotate=90` |
| Lật | ngang · dọc · cả hai | `flip=h` · `flip=v` · `flip=hv` |
| Tua nhanh / chậm | 0.25 – 4 (tiếng giữ cao độ) | `speed=2` · `speed=0.5` |
| Cắt đoạn (trim) | từ – đến | `trim=0:30-2:15` · `trim=-5:00` |
| Tắt tiếng | – | `mute` |
| Chia thành từng phần | N phút hoặc N phần đều nhau | `split=10` · `split=3x` |
| Nối file | – (≥ 2 file, chạy trước tiên) | `join` |
| Chất lượng nén | nhanh · thường · cao | `quality=high` |
| Phụ đề tự động | file .srt · in vào hình · chạy theo từng chữ | `subs=srt` · `subs=burn` · `subs=karaoke` |
| Nhận diện kênh | logo · mở đầu · thanh tên · kết thúc (chữ cái `l i n o`) | `brand` · `brand=lo` |
| Cắt clip nổi bật | số clip × số giây | `highlights=3x45` |

Các bước hình / tiếng được gộp **một lần nén** – không giảm chất lượng nhiều lần. Chỉ cắt đoạn / chia phần thì không nén lại
(`-c copy`, rất nhanh, điểm cắt ở *khung hình khóa* nên có thể lệch vài giây).

Kết quả đặt tên `<tên gốc> (<tóm tắt>)`, VD `clip (9x16 1080p).mp4`; chia phần → `… - phần 1.mp4`, `… - phần 2.mp4`.

### Xem trước kết quả

Khung **Xem trước kết quả** dưới danh sách file (kéo thanh chia để đổi chiều cao) cho biết chính xác video sẽ ra sao
**trước khi xử lý**:

- Ô **GỐC**: khung hình gốc; **khung xanh = vùng giữ lại**, phần bị cắt khung gạch chéo đỏ.
- Ô **KẾT QUẢ**: khung hình đã qua đúng các bước (cắt khung, đổi độ phân giải, xoay, lật), kèm kích thước, thuộc *Phần* nào,
  ở thời điểm nào trong video kết quả. Tiêu đề ô ghi **thời lượng video kết quả** (đã tính cắt đoạn, tốc độ, số phần),
  VD `KẾT QUẢ · 0:30 · tốc độ ×2`; ô GỐC ghi thời lượng gốc.
- **Dòng thời gian:** đoạn bị cắt bỏ gạch xám, đoạn giữ lại / các phần P1…Pn màu xanh; mốc đầu – cuối ghi thời gian và số
  khung (VD `▲ 0:30.000 #900`). Kéo **đầu phát đỏ** để xem khung bất kỳ; nút **Khung đầu · ← · → · Khung cuối**, phím ← / →
  đi từng khung.
- **Ghi chú chi tiết:** thông tin file gốc, từng bước làm gì (bỏ bao nhiêu px mỗi bên, phóng to / thu nhỏ, thời lượng sau đổi tốc
  độ), có nén lại hay không, từng phần với mốc thời gian ở file gốc.

### Tự xử lý sau khi tải

Trong quy tắc (*Xử lý thêm sau khi tải*) chọn mẫu / chuỗi → mọi video, live của kênh gán quy tắc đó được xử lý tự động rồi mới tải
lên YouTube. Tích *Giữ cả file gốc* nếu muốn giữ bản chưa xử lý.

### Phụ đề tự động

Bước **Phụ đề tự động** (`subs`) nghe tiếng trong video và viết thành phụ đề – chạy **ngay trên máy** bằng whisper.cpp (không gửi
video đi đâu, không cần mạng sau khi tải mô hình), sau các bước khác của chuỗi.

1. *Cài đặt › Công cụ › Mô hình nhận dạng giọng nói*: chọn **Mô hình** (*Nhanh – base* · *Cân bằng – small*, khuyên dùng ·
   *Chính xác nhất – turbo*, chậm hơn), **Ngôn ngữ nói** (*Tự nhận ra* hoặc chọn sẵn) → **Tải mô hình / cài whisper.cpp** (Windows tự tải
   cả whisper.cpp; macOS: `brew install whisper-cpp`; Linux: cài gói `whisper-cpp` hoặc tự build rồi đặt `whisper-cli` vào PATH).
2. Thêm bước *Phụ đề tự động*: **.srt** → file `<tên>.<ngôn ngữ>.srt` cạnh video (trình phát và YouTube đều đọc được);
   **in vào hình** → chữ in thẳng vào video (hợp Reels / TikTok), vẫn giữ file .srt.

Video dài 10 phút mất khoảng 1–3 phút với *small* (tuỳ máy).

**Chạy theo từng chữ (kiểu Shorts)** (`subs=karaoke`): mỗi dòng 3–4 chữ giữa phía dưới khung, chữ đang được nói đổi sang màu vàng
đúng lúc nói (như phụ đề video ngắn phổ biến), phông Chakra Petch to, viền đậm – đọc được trên điện thoại cả khi tắt tiếng. Vẫn giữ file `.srt`.

### Tự giữ người nói giữa khung (dọc 9:16)

Ở bước *Định dạng*, khung **Dọc 9:16** hoặc **Vuông 1:1** có ô **Tự giữ người nói giữa khung** (`crop=9:16@auto`). Thay vì luôn cắt giữa,
app xem trước video (4 khung / giây, ảnh nhỏ) để biết chỗ nào đang có chuyển động – người nói, tay cầm sản phẩm – rồi cho khung cắt **lia mượt**
theo chỗ đó (không giật theo từng cử động nhỏ, gặp chuyển cảnh thì nhảy ngay). Chạy hoàn toàn trên máy bằng ffmpeg, không gửi video đi đâu.
Hợp nhất với video quay ngang một người nói / livestream bán hàng; cảnh nhiều người cùng cử động thì nên chọn tay bằng *Cắt khung hình*.

### Nhận diện kênh (logo, mở đầu / kết thúc, thanh tên)

Bấm nút bánh răng cạnh ô **Nhận diện kênh** ở bước *Định dạng* (hoặc thêm bước `brand` vào chuỗi xử lý của quy tắc) để thiết lập một lần:

- **Logo góc** – file PNG (nền trong suốt), vị trí 4 góc, bề rộng theo % khung; mờ nhẹ 85% để không che nội dung.
  Video dọc nên đặt góc trên – góc dưới hay bị nút của TikTok / Shorts che.
- **Video mở đầu / kết thúc** – đoạn ngắn 1–3 giây; khác khung / kích thước vẫn được tự đưa về đúng khung video.
- **Thanh tên** – VD `@kenhcuaban`, hiện vài giây đầu (hiện / ẩn dần) ở góc trên (video dọc) hoặc góc dưới (video ngang).

Phần nào để trống thì bỏ qua. `brand=lo` chỉ gắn logo + kết thúc (`l` logo · `i` mở đầu · `n` thanh tên · `o` kết thúc).

### Cắt clip nổi bật

Biến **live dài nhiều giờ thành vài clip ngắn đáng xem** (Shorts, Reels, TikTok) – app tự tìm đoạn **tiếng to / reo hò** (so với
mức thường của chính video, kèm độ "bùng lên" so với vài giây trước) và **chuyển cảnh nhiều**, không cần mạng hay AI.

- **Trình cắt** – thẻ *Xử lý video › Cắt đoạn* (mở từ *Lịch sử ›* nút **Cắt và xử lý**, chuột phải › *Cắt và xử lý…*, *Thư viện › chuột phải › Cắt và xử lý…*, nút nhỏ 🎬 trên thẻ live đã ghi xong ở Hàng đợi – video vào thẻ Xử lý video, mở sẵn bước Cắt đoạn):
  **Đoạn hay nhất** và **Tự chọn đoạn** dùng chung một trình sửa:
  - **Clip nổi bật (tự tìm)** – app phân tích (live vài giờ mất 1–3 phút) rồi gợi ý các đoạn kèm **Điểm** (0–100, so với phần còn lại
    của video) và **Vì sao** (*tiếng to / reo hò*, *N lần chuyển cảnh*). Đổi **Số clip**, **Dài (giây)** – danh sách đổi ngay, không phân tích lại;
    **Thêm** = thêm một clip tự chọn bắt đầu từ vị trí đang xem.
  - **Chia phần (tự chọn)** – kiểu *MP4 Splitter*: tự đặt **điểm cắt** để chia video thành nhiều phần liền nhau rồi tích phần cần giữ.
    **Thêm** (phím **S**) = điểm cắt tại vị trí đang xem · **Bỏ đoạn** = gộp vào phần trước · **Chia đều mỗi … giây** · **Bỏ hết điểm cắt**.
  - **Trình sửa:** khung hình lớn tại vị trí đang xem (theo khung của *Xử lý thêm* – VD dọc 9:16); **thanh thời gian** có đường xám
    = độ "sôi động" của video (âm thanh + chuyển cảnh – tìm chỗ hay bằng mắt), các đoạn tô xanh, bấm / kéo để tua, **kéo mép đoạn** đang
    chọn để chỉnh điểm cắt; nút lùi / tới 5 giây và 1 khung hình; **Đặt đầu** / **Đặt cuối** (phím **I** / **O**) = mép đoạn đang chọn tại
    vị trí đang xem. Danh sách đoạn có **ô tích** (chỉ xuất đoạn tích), **Bắt đầu · Kết thúc · Dài**; bấm đúp = phát đoạn.
  - **Phát từ đây** (phím **Space**) / **Phát đoạn** – mở cửa sổ phát đúng vị trí bằng *ffplay* (Windows: tải kèm ffmpeg), *mpv* hoặc *VLC*;
    máy không có trình phát nào thì mở bằng ứng dụng mặc định. Phím ← → lùi / tới 1 giây (Shift: 5 giây, Ctrl: 1 khung).
  - Mỗi đoạn tích chạy tiếp bước **Định dạng** của video (dọc 9:16, 1080p, phụ đề…) và ra `<tên> - clip N.mp4`; **Xuất** › *Đăng luôn theo quy tắc* = xong tự đăng từng đoạn.
- **Tự động sau khi ghi live** – *Quy tắc › Sửa › Xử lý thêm sau khi tải*: **Clip nổi bật sau khi ghi live** (số clip, 0 = tắt),
  **Độ dài mỗi clip**, **Cắt clip dọc 9:16**. Clip lưu cạnh file live và ghi vào Lịch sử (*Đã xử lý*); file live vẫn đăng như thường.
- **Ngay trong lúc live** – cùng chỗ: **Clip trong lúc live, mỗi (phút)** (0 = tắt): cứ N phút app lấy đoạn vừa ghi, cắt
  **1 clip sôi động nhất** (độ dài, khổ dọc như trên) vào thư mục `live-clips` trong thư mục lưu, ghi Lịch sử; chọn **Đăng clip live theo
  quy tắc** (quy tắc có nơi đăng Shorts / Reels / TikTok) để clip **lên ngay khi kênh đang live** – lúc người xem tìm kênh nhiều nhất.
  Việc ghi live không bị ảnh hưởng (cắt ở luồng riêng, mỗi lúc một clip).
- **Mẫu** ở thẻ Xử lý video: *Clip nổi bật dọc 9:16 (3 × 45 giây)* = `highlights=3x45;crop=9:16;scale=1080`. Bước `highlights` chạy
  trước, các bước sau (khung, độ phân giải, phụ đề…) áp cho từng clip; không dùng chung với *Cắt đoạn* / *Chia phần*.

Điểm đánh giá theo **âm thanh và hình**, không hiểu nội dung lời nói – nên xem lại clip trước khi đăng.

## 11. Video cần đăng nhập (Facebook, Instagram, riêng tư…)

Video riêng tư, giới hạn tuổi, Instagram, bài trong nhóm Facebook… cần đăng nhập. Chọn một cách ở
*Cài đặt › Đăng nhập & cookies*:

1. **Trình duyệt trong app** (Windows – khuyên dùng): bấm nút trình duyệt cạnh ô dán link → đăng nhập Facebook / Instagram… ngay
   trong app. Cookie chỉ lưu trên máy này. Lần đầu app tự cài *Microsoft Edge WebView2* nếu máy chưa có rồi mở lại.
   Đang xem trang nào, bấm **Tìm video trên trang** để liệt kê mọi video trên trang đó (kể cả video trong bình luận, story) rồi tải.
2. **Lấy cookies từ trình duyệt** (Chrome, Edge, Firefox…) – nên đóng trình duyệt trước (Chrome đang mở có thể khóa file).
3. **File cookies.txt** (định dạng Netscape, xuất bằng tiện ích trình duyệt) – ưu tiên hơn 2 cách trên. File **JSON** (VD tiện ích Cookie-Editor › Export › JSON) hoặc cookies.txt thiếu dòng đầu *# Netscape HTTP Cookie File* app tự chuyển đổi; file không đọc được thì app báo khi lưu cài đặt và tải không kèm cookie (không làm hỏng mọi lần tải).

**Tìm video trong mã nguồn trang** (nút cạnh ô dán link): trang đã lưu (.html) hoặc mã nguồn trang dán vào → liệt kê video
trong đó (video bình luận Facebook, story…). Kéo thả file `.html` vào cửa sổ cũng được.

## 12. Gửi link từ điện thoại qua Telegram

Gửi link cho bot Telegram riêng của bạn → máy tính đang chạy tVideoAuto tự tải và báo lại.

### Thiết lập (một lần)

1. Trong Telegram nhắn **@BotFather** › `/newbot` › đặt tên → nhận **mã bot (token)**.
2. tVideoAuto: *Cài đặt › Telegram* › tích **Nhận link qua bot Telegram** › dán **Mã bot** › **LƯU CÀI ĐẶT**.
3. Nhắn cho bot của bạn: `/start <mã ghép>` – mã ghép 6 số hiện ngay dưới ô mã bot. Tài khoản của bạn được thêm vào
   *Tài khoản được phép*; chat lạ bị từ chối. Xóa một số ở ô này để thu hồi quyền.

App tự cài **menu lệnh** (gõ `/` trong Telegram là thấy) – không cần cài ở @BotFather.

### Lệnh

| Lệnh | Tác dụng |
|---|---|
| *(gửi link)* | Tải video với chất lượng mặc định |
| `mp3 <link>` | Chỉ lấy âm thanh |
| `/tlive <link>` | Theo dõi kênh (tự ghi live) |
| `/tvid <link>` | Theo dõi kênh (tự tải video mới) |
| `/tvdls <link>` | Theo dõi kênh (tự tải video mới, tự ghi live) |
| `/tdlp <link>` | Tải cả kênh / playlist |
| `/tjob` | Xem video đang tải |
| `/thelp` | Hướng dẫn |

### Tùy chọn

- **Báo khi kênh theo dõi bắt đầu live** · **Báo khi tải xong video của kênh theo dõi**.
- **Gửi kèm file về Telegram** (tối đa 50 MB – giới hạn của Telegram).
- **Tùy chỉnh bot…** (nâng cao): sửa nội dung `/thelp` (có *Khôi phục mặc định*); bỏ chọn **Tự cài menu lệnh "/"** nếu bạn
  tự cài lệnh ở @BotFather (`/setcommands`) – app sẽ không ghi đè.
- Máy chỉ gọi ra Telegram, không mở cổng; mã bot lưu mã hóa. Nơi Telegram bị chặn: điền **Proxy** ở *Cài đặt › Tải xuống*.

## 13. Gợi ý tải từ bảng tạm

*Cài đặt › Tải xuống* › tích **Theo dõi bảng tạm** (mặc định tắt). Từ đó, sao chép link ở bất kỳ đâu → góc dưới
phải cửa sổ app hiện thẻ *Link mới trong bảng tạm* với nút **TẢI** (thêm vào Hàng đợi với tùy chọn đang chọn) và **×** (bỏ qua).
App không tự tải, không đổi ô dán link, không cướp con trỏ. **Số gợi ý hiện cùng lúc:** 1–5 (mặc định 5, giữ các link mới nhất).
Chỉ gợi ý link của **nền tảng video** (TikTok, YouTube, Facebook, Instagram, Threads, X, Twitch, Kick, Douyin, Bilibili, Vimeo, Dailymotion,
Reddit, Pinterest, SoundCloud, Bluesky, Telegram…) – link trang web thường, tài liệu… bị bỏ qua. Gợi ý **tự biến mất** khi link đã vào Hàng đợi /
đã tải (có trong Lịch sử) hoặc sau **1 giờ** – nhận ra cùng một video dù khác dạng link (youtu.be ↔ youtube.com/watch, fxtwitter ↔ x.com…).
**Link chia sẻ / rút gọn** cũng được nhận: vt.tiktok.com, tiktok.com/t/…, fb.watch, facebook.com/share/…, instagram.com/share/…, instagr.am, pin.it,
b23.tv…; link rút gọn chung (bit.ly, t.co, tinyurl…) được mở ra (chỉ đọc chuyển hướng, không tải trang) và chỉ gợi ý khi đích là nền tảng video.

### Gửi link từ trình duyệt – extension tKit tinsoftware

Extension **tKit tinsoftware** (Chrome, Edge, Brave, Cốc Cốc, Chromium, Firefox – dùng chung cho mọi app tKit) gửi link thẳng sang tVideoAuto:

1. *Cài đặt › Ứng dụng liên kết* › cuối trang, khối **Trình duyệt – extension tKit tinsoftware** › bấm **KẾT NỐI TRÌNH DUYỆT**
   (đăng ký cho mọi trình duyệt có trên máy, chỉ cho tài khoản Windows / người dùng hiện tại – không cần quyền quản trị). Dòng trạng thái cho biết
   trình duyệt nào đã kết nối; **Gỡ kết nối** để bỏ.
2. Cài extension tKit tinsoftware rồi bấm **Làm mới** trong extension.
3. **Chuột phải lên link / video / trang đang xem › Tải bằng tVideoAuto** – link vào **Hàng đợi** với chất lượng & quy tắc đang chọn ở thanh tải
   nhanh. tVideoAuto đang chạy (cả khi ẩn ở khay, hoặc `--watch`) thì nhận ngay; chưa chạy thì extension mở app rồi thêm link.
4. Nút **Hàng đợi tải** trong extension: đang tải gì, bao nhiêu %, xong / lỗi (20 mục gần nhất); **Mở Hàng đợi** mở cửa sổ app ở thẻ Hàng đợi.

Chỉ nhận link http(s). Extension không đọc lịch sử duyệt web, không mở cổng mạng; tVideoAuto không gửi cookie / mật khẩu / token cho extension.

**Video TikTok gắn giỏ hàng (TikTok Shop)** – TikTok không đưa file video của các bài này cho công cụ tải (kể cả có cookie), chỉ còn nhạc nền.
Mở video trên trình duyệt **đang đăng nhập TikTok**, cho phát, rồi *chuột phải › tKit tinsoftware › tVideoAuto › Tải bằng tVideoAuto*: extension
đọc link file video mà **trình phát của trang đang dùng** (chỉ tab vừa bấm) và gửi kèm; khi công cụ tải chỉ thấy nhạc nền, app tải thẳng file đó
(kèm cookie trình duyệt đã chọn ở *Cài đặt › Đăng nhập & cookies*) rồi xử lý theo quy tắc như mọi video. Dán link vào app thì không có bước này –
app báo rõ lý do.
Link chờ quá 24 giờ mà app không chạy thì bị bỏ (không tự tải bất ngờ). Dòng lệnh: `--browser-status` · `--browser-install [chrome,edge,…]` ·
`--browser-uninstall [ds]` ([mục 18](#18-bản-dòng-lệnh-máy-chủ)).

## 14. Tải lên YouTube & nền tảng khác

Mỗi người tự tạo **khóa Google riêng** (miễn phí, làm một lần) rồi kết nối bao nhiêu kênh cũng được. Hướng dẫn từng bước: [`huong-dan-youtube.md`](huong-dan-youtube.md), trong app: *Cài đặt › Tải lên & đăng › Hướng dẫn*.

1. Google Cloud: tạo dự án → bật **YouTube Data API v3** → *Google Auth Platform* (External) → tạo client loại
   **Desktop app** → **Download JSON**.
2. tVideoAuto: *Cài đặt › Tải lên & đăng › Hướng dẫn › Nhập file JSON* → **Kết nối tài khoản** (làm cho từng kênh YouTube).
3. Tạo quy tắc có *Tự tải lên YouTube* + chọn tài khoản, tiêu đề (dùng biến), mô tả, thẻ, chế độ hiển thị
   (Riêng tư / Không công khai / Công khai), Playlist ID → gán quy tắc cho kênh theo dõi hoặc chọn khi tải tay.
4. *Lên lịch công khai* (tùy chọn): **Công khai sau … giờ** (VD 3) hoặc **Công khai vào lúc …** (giờ máy, VD 20:00 – còn dưới 15 phút
   thì sang hôm sau). Video lên ở *Riêng tư*, đến giờ YouTube tự chuyển *Công khai* – trong lúc chờ bạn vẫn sửa tiêu đề, ảnh bìa ở
   YouTube Studio (YouTube không cho app tạo *bản nháp* – Riêng tư / lên lịch là cách gần nhất). Chỉ áp dụng cho YouTube.

**Giới hạn của Google:** dự án chưa được YouTube duyệt (audit) chỉ đăng được video **Riêng tư** (lên lịch công khai cũng không có tác dụng); hạn mức tải lên tính chung cho
mọi kênh của một dự án.

**Bảng tài khoản & hạn mức hôm nay** (*Cài đặt › Tải lên & đăng*): mỗi kênh đã kết nối một dòng – số video tải lên hôm nay, lần cuối,
tình trạng (*Sẵn sàng* / *Kênh hết lượt tải lên hôm nay* / *Dự án hết hạn mức*). Chọn kênh → **Kết nối lại** (phiên đăng nhập hết hạn),
**YouTube Studio** (bấm đúp cũng được – xem lại, sửa, xóa video trên YouTube), **Gỡ**.
- Hạn mức tính theo **dự án Google** (Client ID + Secret), đặt lại lúc **0h giờ Thái Bình Dương** (14h hoặc 15h giờ Việt Nam). Google không cho
  app đọc số hạn mức còn lại, nên tVideoAuto **tự đếm**: dòng trên bảng ghi *Hôm nay: 9 / 100 video · còn 91 · đặt lại lúc …*.
- **Nhiều máy dùng chung một khoá:** bật *Đếm chung mọi máy dùng khoá Google này* (mặc định bật) – mỗi lượt tải lên báo về
  tvideoauto.tinsoftware.net theo **mã băm** của khoá (không gửi khoá), kèm tên kênh và tên máy; bảng hiện tổng của mọi máy và *Theo máy*.
  Không kết nối được thì đếm trên máy này.
- *Video tải lên / ngày (hạn mức Google)*: mặc định **100** – đúng dòng *Video Uploads per day* ở Google Cloud › YouTube Data API v3 ›
  *Quotas & System Limits* (nút **Xem hạn mức trên Google Cloud** mở thẳng trang đó của dự án; cột *Current usage* là số Google đang tính,
  gồm cả video tải lên bằng công cụ khác). Google cấp thêm thì nhập số mới. Còn ≤ 10% / vượt số này
  → thông báo cảnh báo trên máy.
- **Hạn mức thật từ Google Cloud** (nên dùng): bấm **Kết nối Google Cloud** → đăng nhập tài khoản Google **quản lý dự án** (chủ dự án,
  hoặc được cấp vai trò *Monitoring Viewer*) – app chỉ xin quyền **đọc số liệu giám sát** (`monitoring.read`), không sửa được gì.
  Dự án cần bật **Cloud Monitoring API** (miễn phí – nút **Bật Cloud Monitoring API** mở thẳng trang bật). Sau đó cứ 5 phút app đọc
  đúng số ở trang *Quotas & System Limits*: *Video Uploads per day* (VD 9 / 100) và *Queries per day* (VD 50 / 10.000), tính cả video
  tải lên bằng công cụ khác; dòng trên bảng ghi *Theo Google (lúc 15:20): hôm nay đã tải lên 9 / 100 video · còn 91 · …*, giới hạn
  lấy theo Google (không cần nhập tay). Google ghi số trễ vài phút – vừa tải lên xong thì app lấy số lớn hơn giữa số Google và số tự đếm.
  Lỗi (chưa bật API, không có quyền, phiên hết hạn) hiện ngay dưới nút. **Ngắt** = quay về tự đếm. Dòng lệnh: `tVideoAuto-cli --yt-quota`.
- Khi Google **thật sự** báo hết (*quotaExceeded* – cả dự án; *uploadLimitExceeded* – riêng kênh đó), mọi máy dùng khoá **ngừng thử tải lên**
  tới giờ đặt lại.
- **Hết hạn mức thì video được giữ lại, không bao giờ bị xoá** khi chưa tải lên thành công mọi nơi của quy tắc (kể cả khi bật
  *Xoá sau khi tải lên*). App báo rõ: bong bóng thông báo ⏸ (hiện cả khi đã tắt thông báo), Telegram, dòng lỗi trong hàng đợi / *Lịch sử* –
  kèm **đường dẫn file** và giờ tự tải lên lại.
- **Tự tải lên lại:** khoảng 10 phút sau giờ đặt lại, app tự xếp video vào hàng đợi – chỉ tải lên những nơi còn thiếu (nơi đã đăng
  không đăng lại). Lịch hẹn lưu trong *Lịch sử*, nên tắt/mở app hay chạy `--watch` vẫn tiếp tục. Muốn làm ngay thì tải lên lại từ *Lịch sử*.

### Lịch đăng

Đăng đều đặn thay vì dồn một lúc (kênh đăng đều được đề xuất tốt hơn): *Quy tắc › Sửa › Lịch đăng* → **Đăng mỗi … giờ** (0 = đăng ngay
khi xong), **Từ** – **Đến** (VD mỗi 3 giờ từ 07:00 đến 22:00 → 07:00, 10:00, 13:00…). Mỗi video xong được giao **khung giờ trống kế
tiếp** của quy tắc (cách video trước ít nhất N giờ, sớm nhất 10 phút sau).

- **YouTube:** tải lên **ngay** ở *Riêng tư* + hẹn giờ công khai – tới giờ YouTube tự công khai, **máy tắt cũng được**.
- **Nền tảng khác** (Vimeo, Telegram, Facebook…): app **tự đăng khi tới giờ** – app (ở khay) hoặc `tVideoAuto-cli --watch` phải đang chạy;
  máy tắt lúc tới giờ thì đăng ngay khi mở lại. File được giữ tới khi đăng xong mọi nơi.
- **Thẻ Lịch đăng** (sau Xử lý video; số trên thẻ = video còn chờ đăng, VD *Lịch đăng (3)*): mọi video đã giao khung giờ – **Giờ đăng**, **Trạng thái** (*Chờ tới giờ đăng* · *Chờ tới giờ ·
  YouTube đã hẹn* · *YouTube tự công khai lúc …* · *Đã đăng*), tiêu đề đã chốt, nơi đăng, quy tắc, file. **Đăng ngay** = đăng luôn các
  nơi còn chờ (giờ công khai trên YouTube giữ nguyên – đổi ở YouTube Studio); **Bỏ khỏi lịch** = nơi còn chờ không tự đăng nữa
  (file vẫn giữ, đăng lại từ Lịch sử).
- **Lịch tuần** (kiểu xem mặc định; nút **Danh sách** / **Lịch tuần** để đổi): lưới 7 ngày (hôm nay → 6 ngày tới) × giờ, mỗi video là một thẻ
  nhỏ ở ô giờ đăng – **xanh** = còn nơi chờ tới giờ, **tím** = YouTube đã hẹn giờ công khai, **xám** = đã đăng; vạch đỏ = bây giờ. Nền ô tô
  xanh lá theo **Giờ đăng tốt nhất** (ô đậm = giờ video kênh hay được xem). **Kéo thẻ sang ô khác** để đổi giờ đăng (giữ phút): nơi còn chờ
  hẹn lại theo giờ mới; video YouTube đã hẹn thì app đổi luôn giờ công khai trên YouTube (50 đơn vị hạn mức). Giờ mới phải sau bây giờ
  ít nhất 15 phút. Bấm thẻ = chọn video đó cho các nút *Đăng ngay* / *Bỏ khỏi lịch* / *Mở file*; rê chuột xem tiêu đề, nơi đăng.

**Giờ đăng tốt nhất** (dưới danh sách ở thẻ Lịch đăng): bản đồ **giờ × thứ** tô màu theo **lượt xem 24 giờ đầu** của các video YouTube
đã đăng qua app – mỗi video so với mức thường của **chính kênh đó** (kênh lớn, kênh nhỏ ngang nhau), ô càng đậm càng nhiều người xem;
chấm nhỏ = đã có video đăng vào giờ đó. Dòng trên cùng ghi 3 giờ tốt nhất; ô chọn bên phải xem riêng **một kênh**; rê chuột lên ô
để xem số (VD *Thứ Bảy 20:00 – 1,4× mức thường · 3 video đã đăng*). Cần **≥ 20 video** có lượt xem 24 giờ (bật *Theo dõi lượt xem*) –
chưa đủ thì bản đồ để xám và ghi *Chưa đủ dữ liệu*.

*Quy tắc › Sửa › Lịch đăng* › **Chọn giờ theo dữ liệu (giờ đăng tốt nhất)**: trong khung *Từ – Đến*, app đăng vào **các giờ điểm cao
nhất** của kênh (vẫn cách nhau ≥ N giờ, số khung mỗi ngày như lưới cách đều) thay cho 07:00, 10:00, 13:00…; chưa đủ dữ liệu thì dùng
lưới cách đều như cũ.

### Phụ đề lên YouTube & chương tự động `{chapters}`

- *Quy tắc › Sửa › Tải lên YouTube* › **Tải phụ đề lên YouTube**: video có file `.srt` cùng tên (từ bước *Phụ đề tự động* hoặc tải kèm) →
  sau khi đăng, app thêm phụ đề vào video trên YouTube (đúng ngôn ngữ trong tên file). Tốn **400 đơn vị hạn mức** / lần (một video tải
  lên tốn 1.600). Tài khoản YouTube kết nối từ bản cũ phải **Kết nối lại** một lần để cấp thêm quyền quản lý phụ đề.
- **Thêm phụ đề tiếng Anh (song ngữ)** (cạnh ô trên): whisper.cpp **dịch tiếng nói sang tiếng Anh** ngay trên máy → app tải lên YouTube
  thêm một bản phụ đề *English* (file `<tên>.en.srt` cạnh video, 400 đơn vị hạn mức) – người xem nước ngoài hiểu video, YouTube tìm kiếm
  được bằng tiếng Anh. Video vốn tiếng Anh thì bỏ qua. Mô hình *Chính xác nhất* (turbo) không dịch được – chọn *Nhanh* / *Cân bằng* ở *Cài đặt › Công cụ*.
- **Biến `{chapters}`** trong *Mô tả*: app dựng **mục lục chương** từ phụ đề – chia theo chỗ ngắt lời dài nhất quanh mỗi mốc (khoảng
  2–3 phút một chương, 3–15 chương), tên chương là câu đầu của đoạn:

  ```
  00:00 Chào mọi người hôm nay mình review
  02:31 Thiết kế và cầm nắm
  05:12 Thời lượng pin thực tế
  ```

  Nên đặt `{chapters}` **cuối mô tả** (sau phần giới thiệu, link). YouTube chỉ hiện chương khi: chương đầu **00:00**, **≥ 3 chương**,
  mỗi chương **≥ 10 giây** – không đạt thì biến để trống (không làm hỏng mô tả). Shorts không có chương. Video chưa có phụ đề thì app
  tự nhận dạng giọng nói trước (cần mô hình ở *Cài đặt › Công cụ*). Nên sửa tên chương ở YouTube Studio nếu cần gọn hơn.

### Ảnh bìa tự động

*Quy tắc › Sửa › Tải lên YouTube* › **Ảnh bìa tự động**: sau khi đăng, app chọn **khung hình đẹp nhất** của video – rải 16 mốc đều
(bỏ đoạn đầu / cuối), video từ 1 phút thêm 4 **khoảnh khắc sôi động** nhất (tiếng to, chuyển cảnh – như *Cắt clip nổi bật*); khung tối
đen, trắng xóa, một màu hoặc nhòe bị loại, còn lại chấm theo độ nét, độ tương phản, độ sáng – rồi xuất ảnh **1280×720** đặt làm ảnh bìa.
Video dọc / vuông được đặt giữa trên nền chính nó làm mờ (không méo, không viền đen).

- **Chữ trên ảnh bìa** (tùy chọn): VD `{title}` (tiêu đề đăng) hoặc chữ cố định; dùng được mọi biến như tiêu đề đăng – `{channel}`, `{date}`, `{random1}`… (biến ngẫu nhiên cùng giá trị với tiêu đề / mô tả của lần đăng đó), VD `*{random1}* {date}`. Viết `*chữ*` để tô **màu nhấn** cụm đó (cụm nhấn
  bắt đầu dòng mới); cỡ chữ tự co cho vừa (≤ 3 dòng), không cắt chữ. Để trống = ảnh không chữ.
  **Tự xuống hàng bằng dấu `>`**: `Món ngon>Mỗi ngày>Tập 1` → 3 dòng *Món ngon* / *Mỗi ngày* / *Tập 1* đúng như viết (tối đa 5 dòng, app chỉ co cỡ chữ,
  không tự ngắt khác đi); dòng có `*…*` tô màu nhấn cả dòng.
  **Emoji** (🐸 🔥 ❤️ ✅ 🇻🇳…) hiện **có màu** đúng chỗ trong chữ – hình emoji Noto (Google) tải một lần khi cần rồi dùng lại; máy không có mạng lúc tạo ảnh thì emoji được bỏ đi (không hiện ô vuông).
- **Xem trước bố cục**: ngay dưới các ô ảnh bìa có ô xem trước minh hoạ – đổi chủ đề, bố cục, khổ ảnh, chữ hay nhãn góc là thấy ngay ảnh sẽ trông thế nào (ảnh thật dùng khung hình đẹp nhất của video).
- **Chủ đề ảnh bìa** – bộ màu: *Mặc định* · *Bán hàng live* · *Ẩm thực* · *Game / giải trí* · *Vlog / du lịch* · *Tin tức* · *Tự chọn* – mỗi video bốc ngẫu nhiên một bộ màu, ảnh bìa các video không giống nhau.
- **Bố cục ảnh bìa**: *Tự chọn* (có chữ → Chữ lớn + khung hình) · *Toàn khung, chữ dưới* · *Chữ lớn + khung hình* (cột chữ trên nền màu, khung
  hình bên phải – ảnh dọc: chữ trên, khung hình dưới) · *Khung đầy, chữ nền màu* · *Viền màu, chữ trên*.
- **Khổ ảnh bìa**: *Tự động theo video* – video **dọc / vuông và ngắn** (≤ 3 phút – Short: Shorts, Reels, TikTok) → ảnh **dọc 1080×1920**, video dài / ngang → ảnh **ngang
  1280×720**; hoặc chọn hẳn Ngang 16:9 · Dọc 9:16 · Vuông 1:1.
- **Nhãn góc ảnh bìa**: VD `LIVE`, `MỚI`, `PHẦN 2` – góc trên phải, nền màu nhấn.
- Mọi thứ chạy **ngay trên máy bằng ffmpeg** – không dùng AI, không gửi video đi đâu; phông Chakra Petch đậm (đủ dấu tiếng Việt).
- Tốn **50 đơn vị hạn mức** / video. YouTube chỉ cho đặt ảnh bìa tùy chỉnh khi kênh đã **xác minh số điện thoại**
  (youtube.com/verify) – chưa xác minh thì video vẫn đăng, app báo ⚠ *Ảnh bìa tự động lỗi*.

**Tự chọn ảnh bìa** – *Lịch sử* hoặc *Thư viện › chuột phải › Ảnh bìa…*: ngay dưới các ô chữ / chủ đề / khổ / nhãn có **dải xem nhanh 4 bố cục** dùng khung hình của chính video – gõ chữ hay đổi chủ đề là thấy ngay; bấm **Tạo phương án** để app dựng **8 phương án** (3 khung hình đẹp nhất × các bố cục)
theo chữ / chủ đề / khổ / nhãn đã nhập → bấm chọn một ảnh → **LƯU ẢNH BÌA** = file `<tên video>.thumb.jpg` cạnh video (đi theo khi đổi tên /
chuyển thư mục). Khi đăng YouTube, app dùng ảnh đã chọn này thay ảnh bìa tự động (cả khi quy tắc không bật Ảnh bìa tự động);
*Bỏ ảnh bìa đã chọn* để quay lại tự động.

**Xem / lưu ảnh bìa trong Lịch sử** – ảnh bìa đã đăng (tự động hoặc đã chọn) và ảnh vừa chọn ở *Ảnh bìa…* được app **giữ lại** trong thư mục dữ liệu
(`history-covers` – còn cả khi đã xoá video); thẻ Lịch sử hiện đúng ảnh bìa đó, có nút nhỏ hình ảnh (hoặc *chuột phải › Ảnh bìa đã đăng…*) → hộp xem
ảnh cỡ lớn: **LƯU ẢNH…** (chép ra nơi muốn lưu, tên theo tiêu đề đăng) · *Mở ảnh* (ứng dụng xem ảnh của máy).

**Test & Compare (Thử nghiệm và so sánh) của YouTube Studio** – YouTube tự thử tối đa 3 ảnh bìa với người xem và giữ ảnh có thời gian xem
tốt nhất (chính xác hơn mọi cách đoán; chỉ làm được trong Studio – API của YouTube không có): trong hộp *Ảnh bìa…* **Ctrl + bấm** để đánh dấu
3 ảnh (viền xanh lá) → **Lưu 3 ảnh cho Test & Compare** → app lưu `A.jpg`, `B.jpg`, `C.jpg` vào thư mục `<tên video> - Test & Compare` cạnh video
và mở thư mục đó; vào YouTube Studio › video › Ảnh bìa › *Thử nghiệm và so sánh* → chọn 3 ảnh (có thể thay một ảnh bằng ảnh AI gợi ý của Studio).
Không đánh dấu thì app lấy ảnh đang chọn + 2 ảnh khác khung hình / bố cục. Video này được ghi dấu (`<tên video>.abtest`) để
*Tự đổi ảnh bìa khi video kém* không chen ngang thử nghiệm của YouTube.

**Ảnh bìa ở nền tảng khác** – cùng ảnh (đã chọn tay, không có thì tự tạo khi bật *Ảnh bìa tự động*) được gửi kèm khi đăng:

| Nơi đăng | Ảnh bìa |
|---|---|
| Vimeo · PeerTube · Facebook Page (video thường) | gửi đúng ảnh |
| Telegram | ảnh thu nhỏ (cạnh dài 320 px – Telegram chỉ nhận ảnh nhỏ) |
| TikTok (đăng thẳng) · Instagram Reels | nền tảng không nhận ảnh – app đặt **khung hình đẹp nhất** của video làm ảnh bìa (mốc thời gian) |
| Dailymotion · Facebook Reels · TikTok Hộp thư (nháp) | chưa đặt được – nền tảng tự chọn |

Ảnh bìa lỗi không làm hỏng việc đăng: video vẫn lên, app báo ⚠ *Ảnh bìa tự động lỗi*.

**Tự đổi ảnh bìa khi video kém** – *Cài đặt › Tải lên & đăng › Tự đổi ảnh bìa khi video kém sau 24 giờ* (cần bật *Theo dõi lượt xem*):
video YouTube có **lượt xem 24 giờ dưới 60% mức thường của kênh** (trung vị, cần ≥ 5 video đã đo) → app dựng **ảnh bìa khác** (khung hình
đẹp khác, chủ đề / bố cục khác, chữ = vài từ đầu của tiêu đề) và thay trên YouTube (50 đơn vị hạn mức), báo ở thông báo. **7 ngày** sau app
so mức tăng lượt xem ngày 2–7 với các video khác của kênh và báo ảnh mới *hiệu quả hơn* hay *chưa hơn*. Mỗi video chỉ đổi một lần; file
video phải còn trên máy (đã bật *Xóa file sau khi tải lên* thì không đổi được).

Dòng lệnh: `tVideoAuto-cli --thumb <video> [--text "chữ *nhấn*"] [--theme 0-6] [--layout 0-3] [--shape auto|16x9|9x16|1x1] [--badge LIVE] [--out ảnh.jpg]` (`--theme 6` = Tự chọn);
thêm `--variants 8` = 8 phương án vào thư mục `--out`.

### Kiểm tra trùng nội dung

Trước khi đăng, app so **dấu vân tay video** (16 khung hình rải đều) với các video **đã đăng lên cùng kênh / tài khoản** – nhận ra cả bản
cắt bớt, đổi độ phân giải, nén lại. Trùng → **không đăng nơi đó**, giữ file, báo ⚠ *Trùng nội dung với “…” đã đăng lúc …*.
Bật / tắt ở *Quy tắc › Sửa* (**Không đăng video trùng nội dung đã đăng lên cùng kênh**, mặc định bật); đăng lần này dù trùng: *Lịch sử › Tải lên / đăng* ›
tích **Vẫn đăng dù trùng nội dung**. Kênh phát lại video quay sẵn (mỗi lần ghi live đều trùng): tích thêm
**Bản ghi live trùng nội dung: chuyển vào Thùng rác** – bản ghi live trùng ở mọi nơi đăng được bỏ vào Thùng rác (khôi phục được) cho đỡ đầy ổ. Nơi chỉ chép file (Drive, FTP…) không kiểm tra. Đây là kiểm tra **của riêng bạn** để tránh đăng nhầm
hai lần – không phải công cụ né hệ thống bản quyền của nền tảng.

### Kiểm tra trước khi đăng & chuẩn âm lượng

*Quy tắc › Sửa* › **Kiểm tra trước khi đăng** (mặc định bật): trước khi gửi, app so video với **luật của từng nơi đăng** – nơi chắc chắn
từ chối thì **bỏ qua nơi đó** và báo ⚠ lý do (file giữ nguyên, sửa rồi đăng lại từ Lịch sử) thay vì tải lên cả trăm MB rồi mới bị trả về:

| Nơi đăng | Luật kiểm tra |
|---|---|
| YouTube | ≤ 12 giờ, ≤ 256 GB · nhắc khi > 15 phút (kênh chưa xác minh số điện thoại bị từ chối) |
| TikTok | 3 giây – 10 phút, ≤ 4 GB, hình H.264 / H.265 / VP8 / VP9 |
| Instagram Reels | 3 giây – 15 phút, ≤ 1 GB, hình H.264 / H.265, tiếng AAC |
| Facebook Reels · video thường | Reels 3–90 giây, ≤ 1 GB · video ≤ 4 giờ, ≤ 10 GB |
| Telegram | ≤ 50 MB / file |
| Dailymotion | gói thường: ≤ 2 giờ, ≤ 4 GB · Premium Creators & Edge: ≤ 64 GB |

Ngoài ra **nhắc** (vẫn đăng): video ngang đăng nơi dọc 9:16 (TikTok, Reels – thêm bước *Dọc 9:16*), video không có tiếng.

**Chuẩn âm lượng trước khi đăng (-14 LUFS)** (tắt sẵn): app đo **độ to** của video (chuẩn EBU R128); lệch quá 1,5 LU so với -14 LUFS
(mức YouTube, TikTok, Spotify dùng – video quá nhỏ người xem phải tăng loa, quá to bị nền tảng hạ xuống) thì đăng **bản đã chỉnh âm lượng**
(hình giữ nguyên, chỉ làm lại tiếng AAC) – file gốc trên máy không đổi, bản tạm tự xoá sau khi đăng.

Dòng lệnh: `tVideoAuto-cli --preflight <video> [--loudness]` – in kết quả từng nơi (✅ / ⚠ / ❌) và độ to; mã thoát 1 khi có nơi từ chối.

### Thư mục nóng

*Cài đặt › Tải lên & đăng › Thư mục nóng*: chọn một thư mục + **quy tắc** → mọi video **thả vào thư mục đó** được app tự xử lý theo
*Xử lý thêm sau khi tải* của quy tắc rồi **đăng lên các nơi trong quy tắc** – hợp với thư mục **đồng bộ Google Drive / OneDrive / iCloud của
điện thoại**: quay xong, video tự lên máy tính rồi tự đăng. App quét mỗi 30 giây (app ở khay hoặc `--watch` phải đang chạy); chỉ nhận file
video nằm ngay trong thư mục (không vào thư mục con) khi đã **chép xong** (cỡ không đổi); mỗi file nhận **một lần** (nhớ ở
`hotfolder-done.txt`), file gốc giữ nguyên. Để trống ô thư mục = tắt.

### Lượt xem sau khi đăng

Bật ở *Cài đặt › Tải lên & đăng › Theo dõi sau khi đăng* (mặc định bật): **24 giờ** và **7 ngày** sau khi video YouTube công khai,
app hỏi YouTube số lượt xem (tốn 1 đơn vị hạn mức cho tối đa 50 video) → cột *Lượt xem 24h* và dòng *Lượt xem* ở Lịch sử, `get_history`
của Trợ lý AI. Lỡ mốc (máy tắt quá 2 ngày / 10 ngày) thì bỏ qua mốc đó.
Hộp **Biến ngẫu nhiên** dùng số này: mỗi giá trị hiện *lượt xem trung bình (số video)*; giá trị kém (từ 3 video, trung bình dưới một nửa
mức chung) có ô **Bỏ giá trị kém** – tích để không bốc giá trị đó nữa.

**Theo dõi tình trạng** (cùng ô, đổi tên *Theo dõi sau khi đăng: lượt xem + tình trạng video*): trong 14 ngày sau khi đăng, app báo ngay
(sự kiện ⚠ + thông báo) khi YouTube **từ chối** video (bản quyền, trùng, vi phạm điều khoản…), **xử lý lỗi** (mã hình không hỗ trợ, file hỏng),
xử lý quá 3 giờ, video **bị gỡ / bị chuyển Riêng tư**, hoặc **bị chặn ở một số nước** (ghi mã nước). Mỗi tình trạng chỉ báo một lần;
thẻ Lịch sử hiện dòng lỗi tương ứng. Video không còn trên YouTube thì thôi theo dõi.

### Gợi ý tiêu đề & hashtag bằng AI

Tuỳ chọn, dùng **khoá API Anthropic của chính bạn** (trả phí theo lượt dùng – mỗi lần gợi ý tốn rất ít):

1. Tạo khoá ở console.anthropic.com › *API Keys*, dán vào *Cài đặt › Tải lên & đăng › Gợi ý tiêu đề & hashtag (AI) › Khoá API Anthropic*
   (lưu mã hoá trên máy, chỉ gửi tới api.anthropic.com). Chọn **Mô hình**: Opus 5.6 (viết hay nhất, mặc định) · Sonnet 5.6 (rẻ hơn) · Haiku 5.5 (rẻ nhất).
2. Lịch sử › chuột phải một video › **Gợi ý tiêu đề & hashtag (AI)…** – app gửi **tiêu đề gốc, tên kênh và phụ đề** (nếu đã tạo bằng
   *Phụ đề tự động*; video dài chỉ gửi phần đầu) – **không gửi file video**.
3. Hộp kết quả: 5 tiêu đề (chọn một rồi sửa tuỳ ý), mô tả, hashtag → **DÙNG CHO LẦN ĐĂNG**: thành nội dung đăng đã chốt của video đó
   – lần *Tải lên / đăng* tiếp theo dùng đúng bản này thay cho mẫu của quy tắc.

AI có thể sai – luôn đọc lại trước khi đăng. Dòng lệnh: `--ai-suggest <file>`.

### Đăng lên nền tảng khác (Vimeo, Dailymotion, PeerTube, Telegram, Facebook, Drive…)

*Cài đặt › Tải lên & đăng › Thêm tài khoản* → chọn nền tảng → điền thông tin → **KẾT NỐI** (app kiểm tra ngay). Bảng bên dưới liệt kê
tài khoản đã thêm: chọn một dòng → **Sửa** (bấm đúp cũng được – mật khẩu / mã dùng một lần phải nhập lại; quy tắc đang dùng vẫn giữ) hoặc **Gỡ**:

| Nền tảng | Cần chuẩn bị |
|---|---|
| **Vimeo** | developer.vimeo.com › *Create an app* › *Generate an access token*: chọn *Authenticated (you)*, tích quyền **Upload** + **Edit** → dán token. Gói miễn phí giới hạn dung lượng; *Không công khai* có thể cần gói trả phí. |
| **Dailymotion** (thử nghiệm) | Dailymotion Studio › *Organization settings › API keys* › tạo **Private API key**, bật hết quyền *Manage videos* → dán khóa + bí mật, ID kênh, chọn danh mục và **gói tài khoản**. Dailymotion đang chuyển sang API mới – đăng lỗi hãy báo tinsoftware. |
| **PeerTube** | Địa chỉ máy chủ (VD `https://peertube.example.org`) + tên đăng nhập + mật khẩu – mật khẩu chỉ dùng một lần, app không lưu. |
| **Kênh / nhóm Telegram** | Thêm bot (ở *Cài đặt › Telegram* hoặc bot riêng) vào kênh làm **quản trị viên có quyền đăng bài** → điền `@tenkenh` hoặc ID `-100…`. Telegram chỉ cho bot gửi file **tối đa 50 MB**. |
| **Facebook Page** | Meta app của riêng bạn – xem [Facebook Page](#facebook-page-video--reels) bên dưới. |
| **Instagram Reels** | Tài khoản Instagram Business / Creator nối với một Facebook Page + Meta app của riêng bạn – xem [Instagram Reels](#instagram-reels) bên dưới. |
| **TikTok** | App TikTok for Developers của riêng bạn – xem [TikTok](#tiktok) bên dưới. |
| **Google Drive · OneDrive · Dropbox** | Thư mục lưu → **KẾT NỐI** → trình duyệt mở trang đăng nhập → **Cho phép** → quay lại app. Xem [Lưu lên ổ mạng](#lưu-lên-google-drive-onedrive-dropbox-ftp--sftp-rclone). |
| **FTP · SFTP** | Máy chủ (`máy:cổng`), tên đăng nhập, mật khẩu, thư mục lưu – VD ổ NAS trong nhà. |

**Giới hạn đăng của Dailymotion** (mỗi 24 giờ, tính lùi từ lúc này): gói *Users & Standard Creators* ≤ **15 video**, tổng ≤ **10 giờ**; *Premium Creators & Edge* ≤ **96 video**. App tự đếm lượt đã đăng – đủ rồi thì **không gửi** (gửi sẽ bị từ chối) mà hẹn đăng lại đúng lúc có chỗ; thẻ Hàng đợi hiện màu cam **Chờ đăng lại** · *Tự đăng lại lúc …* (không tính vào Lỗi), video giữ trên máy. Số đã đăng / giới hạn của từng tài khoản xem ở Cài đặt › Tải lên & đăng (cột thông tin). Đăng nhiều video mỗi ngày: đặt **Lịch đăng** của quy tắc (VD mỗi 2 giờ) để rải đều.

Rồi *Quy tắc › Sửa › Đăng lên nền tảng khác* → tích các tài khoản. Dùng chung tiêu đề, mô tả, thẻ, chế độ hiển thị với YouTube
(không cần bật YouTube). Có *Xóa file sau khi tải lên* thì chỉ xóa khi đăng xong **ở mọi nơi**. Đăng lỗi ở một nơi → bấm *Tải lại*
ở Hàng đợi: chỉ đăng lại nơi còn lỗi, không đăng trùng nơi đã xong. Mã bí mật lưu mã hóa trên máy.

### Facebook Page (video & Reels)

Facebook không cho app bên ngoài đăng nếu chưa qua duyệt, nên mỗi người dùng **Meta app của riêng mình** ở chế độ phát triển
(Development) – không cần duyệt khi chính bạn là quản trị app và quản trị Page:

1. **developers.facebook.com** › *My Apps* › **Create App** → chọn trường hợp sử dụng quản lý Page (*Manage everything on your
   Page*) → đặt tên app → tạo. Giữ app ở chế độ **Development**.
2. *App settings › Basic*: chép **App ID** và **App Secret**.
3. **Graph API Explorer** (developers.facebook.com/tools/explorer) › chọn app vừa tạo › *User or Page* = **Get User Access Token** →
   tích quyền **pages_show_list**, **pages_read_engagement**, **pages_manage_posts** → *Generate Access Token* → đăng nhập, chọn
   Page cho phép → chép mã.
4. tVideoAuto: *Cài đặt › Tải lên & đăng › Thêm tài khoản › Facebook Page* → dán **App ID**, **App Secret**, **mã truy cập**;
   ô *Page* điền tên hoặc ID Page (để trống nếu chỉ quản lý 1 Page) → **KẾT NỐI**.

App đổi mã ngắn hạn (1–2 giờ) sang mã dài hạn rồi lấy **mã Page không hết hạn**; chỉ lưu mã Page (mã hóa trên máy), **không
lưu App Secret**. Đổi mật khẩu Facebook hoặc gỡ quyền app → mã mất hiệu lực, kết nối lại.

- **Đăng dạng:** *Tự động* (video dọc 9:16 dài 3–90 giây → **Reels**, còn lại → **Video**) · *Video* · *Reels*. Facebook giới hạn
  **30 Reels** đăng qua API mỗi 24 giờ.
- Chế độ *Riêng tư / Không công khai* trong quy tắc → video được tải lên Page nhưng **chưa đăng** (bản nháp) – vào Meta Business
  Suite để đăng sau. *Công khai* → đăng ngay.
- Tiêu đề, mô tả lấy từ quy tắc; Reels dùng tiêu đề + mô tả làm chú thích.

### Instagram Reels

Instagram chỉ cho đăng qua API với tài khoản **Business** hoặc **Creator** đã **nối với một Facebook Page** (Instagram › *Cài đặt ›
Loại tài khoản*; nối Page ở Meta Business Suite). Dùng chung **Meta app** như Facebook Page ở trên:

1. Meta app (chế độ Development) – thêm sản phẩm **Instagram** (*Instagram API with Facebook Login*).
2. **Graph API Explorer** › *Get User Access Token* với quyền **instagram_basic**, **instagram_content_publish**,
   **pages_show_list**, **pages_read_engagement** → chép mã.
3. tVideoAuto: *Cài đặt › Tải lên & đăng › Thêm tài khoản › Instagram Reels* → dán **App ID**, **App Secret**, **mã truy cập**;
   ô *Tài khoản Instagram* điền `@tên` (để trống nếu chỉ có 1 tài khoản nối với Page) → **KẾT NỐI**.

- Đăng dạng **Reels** (hiện cả ở lưới bài đăng), video **3 giây – 15 phút**; chú thích = tiêu đề + mô tả + thẻ thành `#hashtag`
  (tối đa 30). Instagram tự cắt ảnh bìa từ video.
- Instagram **không có chế độ Riêng tư / nháp** khi đăng qua API – quy tắc phải để **Công khai**, nếu không app báo lỗi và không đăng.
- Giới hạn của Instagram: **50 bài đăng qua API mỗi 24 giờ** cho một tài khoản.

### TikTok

TikTok cho đăng qua **Content Posting API** của app TikTok for Developers **của riêng bạn**:

1. **developers.tiktok.com** › *Manage apps* › **Connect an app** → thêm sản phẩm **Login Kit** và **Content Posting API**
   (bật *Upload* – và *Direct Post* nếu muốn đăng thẳng).
2. *Login Kit › Redirect URI* (loại Desktop): thêm `http://localhost:47890/tiktok/` (app hiện sẵn địa chỉ này trong hộp thêm tài khoản).
3. tVideoAuto: *Cài đặt › Tải lên & đăng › Thêm tài khoản › TikTok* → dán **Client key**, **Client secret**, chọn **Cách đăng** →
   **KẾT NỐI** → trình duyệt mở trang đăng nhập TikTok → **Cho phép** → quay lại app.

- **Hộp thư TikTok (nháp)** (mặc định, không cần TikTok duyệt app): video gửi vào hộp thư của tài khoản – mở app TikTok trên điện thoại,
  thêm nhạc / hiệu ứng nếu muốn rồi **Đăng**. Lịch sử ghi link TikTok Studio.
- **Đăng thẳng**: đăng luôn, chú thích = tiêu đề + mô tả + thẻ thành `#hashtag`. App **chưa được TikTok duyệt** (audit) thì video chỉ ở chế độ
  **Chỉ mình tôi**; đã duyệt và quy tắc *Công khai* → công khai cho mọi người.
- Khóa đăng nhập (mã làm mới) lưu **mã hóa trên máy**, tự làm mới mỗi lần đăng; gỡ quyền app trên TikTok → kết nối lại.
- Cổng `47890` đang bị app khác dùng → app báo, đóng app đó rồi thử lại.

### Lưu lên Google Drive, OneDrive, Dropbox, FTP / SFTP (rclone)

Chép video vừa tải vào ổ mạng / NAS – dùng **rclone** (mã nguồn mở), app tự tải về thư mục `tools` khi thêm tài khoản đầu tiên.

- **Google Drive / OneDrive / Dropbox:** điền *Thư mục lưu* (VD `tVideoAuto/2026`, tự tạo) → **KẾT NỐI** → trình duyệt mở trang
  đăng nhập → **Cho phép** → quay lại app (cửa sổ chờ có nút *Hủy*). Google Drive chỉ cấp quyền **với file do app tạo**
  (`drive.file`) – app không đọc được file khác của bạn. OneDrive chọn ổ OneDrive mặc định của tài khoản.
- **FTP / SFTP:** máy chủ (`192.168.1.10:21`), tên đăng nhập, mật khẩu, thư mục lưu – mật khẩu được che theo cách của rclone và
  lưu mã hóa.
- **Tạo link chia sẻ** (Drive / OneDrive / Dropbox): bật → sau khi chép app tạo link *ai có link đều xem được* và ghi vào Lịch sử.
  Tắt → Lịch sử ghi chỗ lưu (VD `Google Drive: tVideoAuto/2026/clip.mp4`), file chỉ bạn xem.
- Khóa đăng nhập của rclone lưu **mã hóa trong tài khoản** (không dùng file `rclone.conf` chung); rclone tự làm mới khi hết hạn.
- Proxy: rclone dùng proxy của hệ thống (biến `HTTPS_PROXY`).

## 15. Cài đặt

Cột trái chọn nhóm cài đặt, mỗi nhóm một trang riêng (dài thì cuộn trong trang). Nhớ bấm **LƯU CÀI ĐẶT** (góc trên trái thẻ Cài đặt) sau khi đổi – lưu cùng lúc mọi trang.

| Trang | Nội dung chính |
|---|---|
| **Chung** | Ngôn ngữ, cỡ chữ · **Khởi động cùng máy tính** (chạy ẩn ở khay) · Đóng cửa sổ = thu xuống khay · Mở app ở dạng thu nhỏ · Thông báo khi kênh bắt đầu live, có video mới, đã tải lên YouTube |
| **Tải xuống** | Thư mục lưu video · **Giữ trống tối thiểu (MB)** – ổ còn dưới mức này thì không bắt đầu việc mới, dừng an toàn việc đang chạy (mặc định 2048, 0 = tắt) · **Tự dọn ổ đĩa** (xem dưới) · Tùy chọn tải · Video tải xong tự chuyển sang Lịch sử · Số video tải cùng lúc · **Mức thận trọng với nền tảng**: *Tắt* (không giãn cách) · *Cân bằng* (mặc định: giãn 2 giây, tối đa 2 tải / nền tảng, 10 lượt kiểm tra live / phút, chờ 3–9 giây trước khi ghi live) · *Cẩn thận* (5 giây, 1 tải / nền tảng, 6 lượt / phút, chờ 5–15 giây – khi hay bị giới hạn) · *Tuỳ chỉnh* (tự đặt các ô) · Tối đa tải cùng lúc trên một nền tảng · Giãn cách giữa các lần hỏi cùng nền tảng · **Tự thử lại khi lỗi tạm thời** (mặc định 3 lần, chờ 1 → 2 → 4… phút; không thử lại khi nền tảng chặn, video riêng tư / đã xoá, cần đăng nhập – thẻ lỗi ghi *tự thử lại lúc …*; việc lỗi / đã dừng / bỏ qua để quá 7 ngày tự rời Hàng đợi – vẫn còn ở Lịch sử, video lỗi của kênh theo dõi không bị tự thêm lại) · Ưu tiên H.264 + AAC · Giới hạn tốc độ · Proxy · Gợi ý tải từ bảng tạm ([mục 13](#13-gợi-ý-tải-từ-bảng-tạm)) |
| **Theo dõi kênh & live** | Bật theo dõi kênh khi mở app · Lịch theo dõi kênh · Lập lịch tải video mới · **Kiểm tra live tối đa (lượt / phút mỗi nền tảng)** (mặc định 10 – kênh có khung giờ riêng được ưu tiên trong khung đó; kênh cả ngày chia phần còn lại, chu kỳ tự giãn và rải ngẫu nhiên; nền tảng báo giới hạn thì giãn thêm, 30 phút yên ổn mới rút lại; 0 = không giới hạn) · Số livestream ghi cùng lúc · Chờ ngẫu nhiên trước khi ghi live · **Luồng live TikTok**: *Nét nhất* (mặc định) / *Ưu tiên H.264* |
| **Đăng nhập & cookies** | Xem [mục 11](#11-video-cần-đăng-nhập-facebook-instagram-riêng-tư) |
| **Tải lên & đăng** | Theo dõi sau khi đăng · Thư mục nóng · Gợi ý tiêu đề & hashtag (AI) · YouTube, Vimeo / Dailymotion / PeerTube / Telegram / Facebook Page / Instagram Reels / TikTok, Google Drive / OneDrive / Dropbox / FTP / SFTP – xem [mục 14](#14-tải-lên-youtube--nền-tảng-khác) |
| **Telegram** | Gửi link từ điện thoại – xem [mục 12](#12-gửi-link-từ-điện-thoại-qua-telegram) |
| **Trợ lý AI (MCP)** | PRO – cho Claude, VS Code Copilot, Cursor… điều khiển tVideoAuto: cho phép kết nối · cho thao tác · cho tải lên / đăng · đoạn cấu hình (nút Sao chép) · MCP từ xa – xem [mục 18](#18-bản-dòng-lệnh-máy-chủ), phần *Trợ lý AI* |
| **Ứng dụng liên kết** | Các app máy tính tinsoftware (tFolderAudit, tNetKit, tCleanKit) tự tìm thấy nhau trên máy (mỗi app tự ghi danh khi mở – không cần quyền quản trị): trạng thái (phiên bản, đường dẫn) · **Mở** · **Cài / cài lại…** (tải bản mới nhất từ trang phát hành chính thức, kiểm tra SHA-256 – Linux: cài gói ở trang tải) · **Chọn đường dẫn…** (app đặt ở chỗ khác) · **Di chuyển…** (chỉ hiện khi app đã có – chép sang thư mục mới, kiểm tra đủ tệp rồi xoá chỗ cũ, sửa lối tắt) · **Giới thiệu**. Tải & cài: chọn thư mục – cài **thẳng vào thư mục đó** (thư mục đã có tệp khác thì hỏi cài vào thư mục con) · cuối trang: **Trình duyệt – extension tKit tinsoftware** – **KẾT NỐI TRÌNH DUYỆT** / **Gỡ kết nối** ([mục 13](#13-gợi-ý-tải-từ-bảng-tạm), phần *Gửi link từ trình duyệt*) |
| **Công cụ** | yt-dlp, ffmpeg: **Cài / cài lại** · **Mô hình nhận dạng giọng nói** (phụ đề tự động – mô hình, ngôn ngữ nói, **Tải mô hình / cài whisper.cpp**) · **Cập nhật yt-dlp** |
| **Bản quyền & cập nhật** | **Bản quyền Pro**: trạng thái (dùng thử / Pro) · **Kích hoạt Pro…** · **Mua bản quyền** – [Kích hoạt Pro](#kích-hoạt-pro) · **Cập nhật tVideoAuto**: Tự kiểm tra bản mới khi mở app · **Kiểm tra bản mới** · **Dọn dẹp bản cũ** (bản cập nhật cũ & file tạm) · **Hỗ trợ › Lưu file chẩn đoán…**: file .zip gửi hỗ trợ khi gặp lỗi (phiên bản, dung lượng ổ, công cụ, cài đặt, lỗi & nhật ký gần đây – không chứa token, mật khẩu, cookie; tên người dùng máy → `<user>`; hỏi có kèm link & tiêu đề video lỗi không) · **Thư mục cài**: đường dẫn · **Mở thư mục** · **Di chuyển…** (chép cả thư mục cài sang chỗ mới, mở lại app ở đó rồi xoá chỗ cũ; tự sửa lối tắt, khởi động cùng máy, trợ lý AI – việc đang chạy sẽ dừng) |

### Tự dọn ổ đĩa

*Cài đặt › Tải xuống › Tự dọn ổ đĩa* (hoặc bấm thanh **Ổ lưu** ở thanh trạng thái) – dọn **video đã đăng xong** cho ổ không đầy:

- **Video đã đăng xong:** *Tắt* · **Chuyển vào Thùng rác** (khôi phục được – nhưng chưa giải phóng dung lượng tới khi dọn Thùng rác) ·
  **Xóa hẳn** · **Chuyển lên nơi lưu trữ** (chép lên tài khoản Google Drive / OneDrive / Dropbox / FTP / SFTP đã thêm ở *Tải lên & đăng*,
  chép xong mới xóa trên máy).
- **Khi đã đăng xong quá … ngày** (mặc định 30; 0 = không dọn theo ngày) và / hoặc **khi ổ lưu còn trống dưới … GB** – dọn video đã
  đăng **lâu nhất trước** cho tới khi đủ chỗ (chỉ video đã đăng từ 1 ngày trước).
- **Chỉ dọn** video có link đăng (YouTube hoặc nền tảng khác) nằm **trong thư mục lưu video**. **Không bao giờ dọn:** video chưa đăng,
  còn chờ đăng (hết hạn mức, đăng lỗi) hoặc có khung giờ Lịch đăng sắp tới, file ở thư mục khác (Thư viện, `--upload`).
  File đi kèm cùng tên (ảnh bìa, phụ đề…) đi theo video.
- **Xem trước & dọn ngay**: liệt kê video sẽ dọn (tên, dung lượng, ngày) → xác nhận. Ngoài ra app tự chạy **2 phút sau khi mở** rồi
  **mỗi 6 giờ** (cả `--watch`); kết quả hiện như thông báo, nhật ký `cleanup-log.csv` trong thư mục dữ liệu.
- **Dọn rác khác…**: mở **tCleanKit** (thẻ Dọn dẹp) để dọn file tạm, cache trình duyệt, Windows Update, Zalo, cache AI & lập trình –
  xem trước, cách ly, hoàn tác. Chưa có tCleanKit → app đề nghị tải & cài từ trang phát hành chính thức.
- Dòng lệnh: `tVideoAuto-cli --cleanup --dry-run` (chỉ liệt kê) · `tVideoAuto-cli --cleanup` (dọn theo cài đặt).

**Lịch sự với nền tảng:** app giới hạn số tải song song trên mỗi nền tảng, giãn cách các lần hỏi, bắt đầu so le vài giây; khi nền
tảng báo gọi quá dày (HTTP 429 / captcha) app **tự nghỉ** 1 → 2 → 4… phút (tối đa 30) rồi thử lại. Giữ mặc định để ít bị chặn.

## 16. Cập nhật app

- **Nút phiên bản** (đầu dãy nút bên phải thanh đầu, luôn hiện): **xanh** = đang dùng bản mới nhất (bấm → Giới thiệu, có giờ kiểm tra) ·
  **cam** = *Có bản X* / *Khởi động lại để cập nhật* (bấm → khung cập nhật) · **đỏ** = *… · đã cũ* (bản mới đã ra ≥ 30 ngày hoặc cách ≥ 2 bản) ·
  **tối** = chưa kiểm tra (bấm để kiểm tra). Cửa sổ hẹp → chỉ còn biểu tượng + số phiên bản.
- App tự kiểm tra bản mới khi mở (tối đa 1 lần / ngày). Có bản mới → nút phiên bản chuyển cam **Có bản …**; bấm vào là app tải,
  kiểm tra toàn vẹn (SHA-256), thay file và **tự mở lại**. Hoặc bấm nút **Giới thiệu** (ⓘ) › **Kiểm tra bản mới**, hay *Cài đặt › Bản quyền & cập nhật › Kiểm tra bản mới*.
- Khung **Có bản mới** hiện mục **Có gì mới** – danh sách thay đổi của bản đó (cũng có trên trang phát hành), rồi chọn **Cập nhật ngay**
  (máy không tự cập nhật được thì **Mở trang tải về**) hoặc **Để sau**; tích **Bỏ qua bản này** để không nhắc lại bản đó.
- Các video đang tải sẽ dừng khi cập nhật – nên cập nhật lúc rảnh.
- **Dọn dẹp bản cũ** xóa bản cũ và file tạm của các lần cập nhật trước (app cũng tự dọn khi mở).
- **yt-dlp** (bộ tải) nên cập nhật thường xuyên – các nền tảng hay đổi cách hoạt động. App tự cập nhật theo *Tùy chọn tải*;
  khi một nền tảng đột nhiên tải lỗi: *Cài đặt › Công cụ › Cập nhật yt-dlp*.

### Kích hoạt Pro

- Lần chạy đầu app tự **dùng thử Pro 30 ngày**; hết hạn thì các tính năng **PRO** khóa lại, phần miễn phí (tải video, ghi live,
  theo dõi kênh, quy tắc, xử lý video, Thư viện, tải lên…) vẫn dùng bình thường. Tính năng PRO hiện có: từ 2 biến ngẫu nhiên trở lên · Trợ lý AI (MCP).
- Mở *Cài đặt › Bản quyền & cập nhật* › **Kích hoạt Pro…** (hoặc **Giới thiệu** (ⓘ) › **Kích hoạt Pro**) – màn hình hiện trạng thái (*Dùng thử Pro: còn N ngày* / *Pro – tên người dùng*),
  **mã máy** (nút *Chép mã máy*) và ô nhập mã:
  - **Mã ngắn** `TVA-XXXX-XXXX-XXXX-XXXX` → **Kích hoạt** (online, máy chủ đếm số máy đã dùng mã).
  - **Mã dài** `TVA1-…` hoặc **file `.lic`** (*Mở file .lic…* / *Dán*) → kích hoạt **không cần mạng**.
  - Máy không có Internet: **Chép link trang kích hoạt** (kèm mã máy) → mở trên điện thoại / máy khác, nhập mã ngắn → nhận mã dài
    gắn máy này rồi dán vào ô.
- **Mã trọn bộ tKit** (*tKit Trọn bộ*, mã `TKS-…` / `TKS1-…`): **một mã mở Pro mọi app tKit** (tFolderAudit, tNetKit, tVideoAuto,
  tCleanKit và các app ra sau), bán **theo năm**, đếm chỗ **theo máy** (một máy dùng nhiều app vẫn tính 1 chỗ). Nhập ở ô Kích hoạt Pro
  của app tKit nào cũng được – mã lưu ở kho chung trên máy (`%APPDATA%\tinsoftware\tkit.lic` · Linux / macOS `~/.config/tinsoftware/tkit.lic`),
  các app tKit khác tự nhận. Trạng thái ghi *Pro – tKit Trọn bộ · …*; *Cài đặt › Bản quyền & cập nhật* có dòng *Áp dụng cho: …*.
  Đã có mã lẻ `TVA-…` muốn lên trọn bộ: trang mua trừ phần giá trị còn lại của mã lẻ. Gỡ mã trọn bộ = gỡ khỏi mọi app tKit trên máy.
- **Gỡ mã khỏi máy này** khi chuyển mã sang máy khác. **Mua / gia hạn Pro** mở trang tVideoAuto trên tinsoftware.net.

## 17. Dữ liệu, sao lưu, mang sang máy khác

- Thư mục dữ liệu: `%APPDATA%\tVideoAuto\` (bản portable: `data\` cạnh `tVideoAuto.exe`).
- Gồm `channels.json` (kênh), `rules.json` (quy tắc), `settings.json` (cài đặt), `presets.json` (mẫu xử lý), `archive.txt`
  (video đã tải – chống trùng), `history.jsonl` (lịch sử; khi quá 8 MB, bản ghi cũ hơn 1 năm mà file đã không còn chuyển sang `history-archive-<năm>.jsonl`), `tools\` (yt-dlp, ffmpeg), `youtube\` (đăng nhập YouTube, mã hóa).
- **Sao lưu / chuyển máy:** chép cả thư mục dữ liệu (trừ `tools\` – app tự tải lại). Đăng nhập YouTube và mã bot Telegram mã hóa
  theo tài khoản Windows – sang máy khác cần kết nối / dán lại. Danh sách kênh cũng mang đi được bằng **Xuất CSV / Nhập CSV**.
- Video lưu mặc định ở `Videos\tVideoAuto`. File đang tải nằm trong `.tva-work\`; nếu app bị tắt ngang, lần mở sau chuyển vào
  `_Chưa xử lý`.

## 18. Bản dòng lệnh (máy chủ)

`tVideoAuto-cli` dùng chung dữ liệu với bản giao diện – hợp cho máy chủ, Task Scheduler.

```
tVideoAuto-cli --download <URL> [--quality best|4320|2160|1440|1080|720|480|360|audio] [--rule <tên>] [--out <thư mục>]
tVideoAuto-cli --download <URL> --profile tv1080      # theo hồ sơ tải
tVideoAuto-cli --all <URL kênh / playlist>
tVideoAuto-cli --check-live @kenh                     # mã thoát 0 = đang live
tVideoAuto-cli --watch                                # theo dõi kênh & tự ghi live tới khi Ctrl+C (Telegram chạy cùng)
tVideoAuto-cli --channels | --add-channel <URL|@kênh> [--name ..] [--group ..] [--new] [--no-live]
tVideoAuto-cli --yt-quota                             # hạn mức YouTube hôm nay (đã kết nối Google Cloud: số thật của Google)
tVideoAuto-cli --upload <file> --rule <tên> [--title ".."] [--allow-dup]   # đăng file có sẵn theo quy tắc (theo Lịch đăng nếu có)
tVideoAuto-cli --yt-views                             # đo lượt xem 24 giờ / 7 ngày tới hạn + tình trạng video + hiệu quả từng giá trị biến ngẫu nhiên
tVideoAuto-cli --stats [--days 30] [--csv thong-ke.csv]   # thống kê chung mọi nền tảng (0 = mọi thời gian); --csv mỗi video một dòng
tVideoAuto-cli --ai-suggest <file> [--title ".."] [--target "YouTube Shorts"]   # gợi ý 5 tiêu đề, mô tả, hashtag (khoá API Anthropic ở Cài đặt)
tVideoAuto-cli --highlights <file> [--count 3] [--sec 45]   # gợi ý đoạn nổi bật (cắt: --process "highlights=3x45;crop=9:16")
tVideoAuto-cli --preflight <file> [--loudness]                # kiểm tra trước khi đăng: luật từng nơi đăng (+ độ to LUFS); mã 1 = có nơi từ chối
tVideoAuto-cli --thumb <file> [--text "chữ"] [--theme 0-6] [--layout 0-3] [--shape auto|16x9|9x16|1x1] [--badge LIVE] [--variants 8] [--out …]   # Ảnh bìa: khung hình đẹp nhất, nhiều bố cục
tVideoAuto-cli --cleanup [--dry-run]                  # Tự dọn ổ đĩa theo Cài đặt (--dry-run: chỉ liệt kê)
tVideoAuto-cli --diag [file.zip] [--no-links]         # File chẩn đoán gửi hỗ trợ (không chứa token, cookie, mật khẩu)
tVideoAuto-cli --import kenh.csv | --export kenh.csv
tVideoAuto-cli --process "<chuỗi | tên mẫu>" <file> [file…] [--out <thư mục>] [--dry-run]
tVideoAuto-cli --find-videos [<thư mục>] [--csv <file.csv>]   # Thư viện: liệt kê video trên máy (mặc định thư mục quét)
tVideoAuto-cli --capabilities                          # JSON: phiên bản & tham số nhận khi app tinsoftware khác gọi (tKit Link)
tVideoAuto-cli --find-app tfa|tnk|tva                  # tìm app tinsoftware trên máy (mã thoát 0 có · 1 chưa có · 2 sai tên)
tVideoAuto-cli --browser-status                        # extension trình duyệt tKit tinsoftware: trình duyệt nào đã kết nối
tVideoAuto-cli --browser-install [chrome,edge,brave,chromium,firefox,cốc cốc]   # kết nối (mặc định mọi trình duyệt có trên máy)
tVideoAuto-cli --browser-uninstall [ds]                # gỡ kết nối
tVideoAuto --page queue|history|library|channels|rules|process|schedule|settings   # mở cửa sổ ở thẻ đó (đang chạy → hiện cửa sổ đang mở)
tVideoAuto-cli --profiles | --presets | --startup on|off|status | --install-tools | --version | --help
```

`--dry-run` chỉ in bản xem trước (kích thước, đoạn giữ lại, từng phần) mà không xử lý.

### Trợ lý AI – máy chủ MCP (PRO)

Cho trợ lý AI (Claude Desktop / Claude Code, VS Code Copilot chế độ Agent, Cursor…) gọi tVideoAuto qua **MCP (Model Context Protocol)** –
cùng cách làm với tNetKit và tFolderAudit: *"tải mấy link này bản 1080p vào quy tắc Shorts"*, *"kênh nào đang live?"*, *"việc nào lỗi, vì sao?"*.
Trợ lý AI tự chạy chương trình – không ai phải gõ lệnh.

**Trên máy này (stdio) – cách nhanh nhất:** *Cài đặt › Trợ lý AI (MCP)* › **Thêm vào mọi trợ lý AI có trên máy** – tVideoAuto tự ghi đúng tệp
cấu hình của Claude Desktop (cả bản Microsoft Store), Claude Code, Cursor, Windsurf, Antigravity, Gemini CLI, VS Code (Copilot), Cline, Codex
(OpenAI), LM Studio – chỉ những trợ lý có trên máy. Trước khi sửa luôn **sao lưu** `<tệp>.bak-tva-<thời gian>`, giữ nguyên mọi mục khác, tự sửa
tệp lỗi do dán thêm khối `{ }` thứ hai (Claude báo *Unexpected non-whitespace character after JSON*) hoặc dán nhầm `mcpServers` vào
`"preferences"`. Mỗi trợ lý một dòng: *không thấy trên máy* · *có trên máy, chưa thêm* · **đã thêm** · *cấu hình lỗi – bấm Thêm / sửa*, kèm nút
**Thêm / sửa** · **Gỡ**. Xong: **thoát hẳn** trợ lý AI (Claude Desktop: chuột phải biểu tượng ở khay hệ thống › Quit) rồi mở lại.

Tự sửa tay (đoạn cấu hình đúng đường dẫn ở cùng trang, nút **Sao chép**) hoặc dòng lệnh:

```
tVideoAuto-cli --mcp-clients                       # liệt kê trợ lý AI trên máy + trạng thái
tVideoAuto-cli --mcp-install all                   # hoặc tên: claude-desktop, claude-code, cursor, vscode, codex…
tVideoAuto-cli --mcp-uninstall cursor
tVideoAuto-cli --mcp-config
claude mcp add --scope user tvideoauto -- "C:\Tools\tVideoAuto\tVideoAuto-cli.exe" --mcp     # Claude Code, rồi: claude mcp list
```

Claude Desktop: *Settings › Developer › Edit Config* → dán vào `claude_desktop_config.json`:
`{ "mcpServers": { "tvideoauto": { "command": "…\\tVideoAuto-cli.exe", "args": ["--mcp"] } } }`.
Công cụ chỉ đọc chạy ngay trong `--mcp`; việc tải / xử lý chạy trong app – app chưa mở thì tự mở ở khay (máy không giao diện: `--watch`).

**Từ xa (trợ lý AI trên web / điện thoại)** – *Cài đặt › Trợ lý AI (MCP)* › tích **Nhận lệnh từ xa qua tvideoauto.tinsoftware.net** › Lưu ›
**Sao chép link kết nối** rồi thêm vào trợ lý AI như máy chủ MCP kiểu HTTP (link dạng `https://tvideoauto.tinsoftware.net/mcp/tva_…`; hoặc
`https://tvideoauto.tinsoftware.net/mcp` kèm `Authorization: Bearer tva_…`). Máy này chỉ gọi ra (không mở cổng), máy chủ chỉ chuyển lệnh, không lưu.
Link là chìa khoá – lộ thì bấm **Tạo mã mới**. Máy chủ không giao diện: bật `mcpRemote` rồi `tVideoAuto-cli --mcp-remote-url` in link.

| Công cụ | Việc làm |
|---|---|
| `get_status` · `list_queue` · `get_job` | trạng thái app, hàng đợi, chi tiết một việc (tiến độ, file, lỗi) – **chỉ đọc** |
| `get_history` · `list_channels` · `find_videos` · `list_options` | Lịch sử, kênh theo dõi, Thư viện (video trên máy), hồ sơ / quy tắc / mẫu xử lý – **chỉ đọc** |
| `download` · `process_video` · `retry_job` | thêm link vào hàng đợi, xử lý video trên máy (ra file mới), thử lại việc lỗi |
| `stop_job` · `watch_channel` | dừng việc, thêm kênh theo dõi – **luôn 2 bước** |
| `upload_video` | tải lên / đăng theo quy tắc – chỉ khi bật *Cho trợ lý AI tải lên / đăng*, **luôn 2 bước** |

- **2 bước:** lần gọi đầu trả **kế hoạch + mã xác nhận**, trợ lý AI phải hỏi bạn; đồng ý thì gọi lại kèm mã mới làm. Tắt *Cho trợ lý AI thao tác*
  = chỉ đọc. Kèm mẫu lệnh (prompts): `download_videos`, `channel_report`, `queue_check`.
- Mỗi lần gọi ghi vào `mcp-log.csv` (thư mục dữ liệu, nút **Mở nhật ký MCP**). Dữ liệu trả về (tên video, kênh, đường dẫn) **được gửi tới nhà
  cung cấp AI** đó. Không bao giờ trả cookie, mật khẩu, mã đăng nhập.
- Tính năng PRO: chưa kích hoạt / hết dùng thử thì công cụ trả lời hướng dẫn kích hoạt. Thử bằng `npx @modelcontextprotocol/inspector tVideoAuto-cli --mcp`.

## 19. Xử lý sự cố

| Hiện tượng | Cách xử lý |
|---|---|
| Một nền tảng đột nhiên tải lỗi hàng loạt | *Cài đặt › Công cụ › Cập nhật yt-dlp* |
| *Cần đăng nhập* / riêng tư / giới hạn tuổi / Instagram lỗi | Dùng *Trình duyệt trong app* hoặc cookies – [mục 11](#11-video-cần-đăng-nhập-facebook-instagram-riêng-tư) |
| *Không ghi được dữ liệu của tVideoAuto* (trước đây: *Stream write error*) | Ổ chứa thư mục dữ liệu (xem Giới thiệu › Dữ liệu lưu tại) đã đầy hoặc file bị chương trình khác khoá. Dữ liệu cũ giữ nguyên; giải phóng ổ, app tự lưu lại |
| *Bị giới hạn tạm thời (429)* / captcha | App tự nghỉ rồi thử lại. Giảm số tải cùng lúc, tăng thời gian kiểm tra kênh (live ≥ 60 giây) |
| YouTube báo *xác minh bạn không phải bot* | Dùng cookies (đăng nhập), cập nhật yt-dlp, giảm tần suất |
| Kênh báo *ĐANG LIVE · ổ lưu sắp đầy – chưa ghi* | Ổ lưu còn trống dưới mức *Giữ trống tối thiểu* (Cài đặt › Tải xuống): app không ghi live để khỏi hỏng giữa chừng. Giải phóng ổ, bật *Tự dọn ổ đĩa* hoặc **Dọn rác khác…** (tCleanKit) |
| Kênh live nhưng app không ghi | Kiểm tra: nút **Theo dõi: BẬT**, kênh không bị tắt, trong *khung giờ* / *lịch theo dõi*, kênh không đang *tạm hoãn* (đã bấm Dừng phiên này) |
| Live TikTok báo *Live giới hạn độ tuổi (18+)* | Người phát đặt live chỉ cho người lớn – TikTok chỉ đưa luồng phát cho **tài khoản đã đăng nhập** (đủ tuổi). Đăng nhập TikTok rồi chọn nguồn cookies ở *Cài đặt › Đăng nhập & cookies*: Windows nên dùng **Trình duyệt trong app** hoặc **Firefox** (Chrome / Edge mới khoá cookie với công cụ khác), hoặc file cookies.txt. App tự thử lại trên chính thẻ đó |
| Live TikTok báo *chưa lấy được luồng phát* | TikTok báo kênh đang live nhưng không đưa link luồng (hay gặp ở một số vùng). Kênh chỉ phát H.265 app tự lấy luồng H.265 – cần ffmpeg mới (*Cài đặt › Công cụ › Cài / cài lại*; Linux: ffmpeg mới nhất). App giữ **một thẻ** cho kênh và tự thử lại trên chính thẻ đó, giãn dần 5 → 10 → 20 → 30 phút; phiên live mới thì thử ngay |
| Một kênh live bị ghi nhiều lần, bản sau báo *Trùng nội dung với…* | Kênh phát lại video quay sẵn, mỗi lần live ngắt / phát lại là một bản ghi. App không đăng lại bản trùng; muốn đỡ đầy ổ: quy tắc › tích *Bản ghi live trùng nội dung: chuyển vào Thùng rác* |
| Không bắt đầu việc mới, báo ổ đầy | Giải phóng ổ hoặc giảm *Giữ trống tối thiểu* |
| File live bị chia nhiều phần | Live ngắt lâu hơn thời gian *Nối lại nếu live ngắt dưới* của quy tắc – tăng số phút |
| Video mở trên TV / điện thoại không có hình | Dùng hồ sơ *Full HD 1080p – mở được trên TV (MP4 H.264)* |
| Bot Telegram không trả lời | *Cài đặt › Telegram › Trạng thái*; kiểm tra mã bot, app đang chạy, mạng / proxy |
| `/thelp` hoặc menu lệnh vẫn là bản cũ | Cập nhật app; mở lại app để bot kết nối lại |
| SmartScreen chặn khi mở | **More info › Run anyway** (file chưa ký số) |

Gửi lỗi cho nhà phát triển: chọn việc lỗi › **Sao chép lỗi** (hoặc **Nhật ký**) → gửi kèm qua email. Không gửi cookie / mã bot.

## 20. Câu hỏi thường gặp

**App có miễn phí?** Có. yt-dlp, ffmpeg, deno là phần mềm mã nguồn mở, được tải riêng về máy bạn.

**Có tải được video có DRM (Netflix…), khóa học trả phí, xóa watermark?** Không – app không hỗ trợ và sẽ không hỗ trợ.

**Tắt cửa sổ thì còn ghi live không?** Có, nếu bật *Đóng cửa sổ = thu xuống khay hệ thống*. Thoát hẳn: chuột phải biểu tượng
ở khay › *Thoát* (đang ghi live thì app hỏi lại – phần đã ghi vẫn được lưu).

**Máy tắt / ngủ thì sao?** App không chạy thì không ghi được. Để ghi 24/7: bật *Khởi động cùng máy tính*, tắt chế độ ngủ của
Windows, hoặc chạy `tVideoAuto-cli --watch` trên máy chủ.

**Tải lại video đã tải?** App chặn trùng bằng `archive.txt`. Muốn tải lại: menu chuột phải › *Tải lại*.

**Dữ liệu của tôi có gửi đi đâu không?** Không. App chỉ kết nối tới nền tảng video, Google (khi tải lên YouTube), Telegram (khi
bật bot) và GitHub (kiểm tra cập nhật). Cookie, mã bot, đăng nhập YouTube chỉ lưu trên máy bạn.
