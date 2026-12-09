# Kết nối YouTube – hướng dẫn cho người dùng

> Trong app: **Cài đặt › YouTube › Hướng dẫn** (từng bước, có nút mở đúng trang Google + nút **Nhập file JSON**).
> English summary at the end.

tVideoAuto tải video lên **kênh YouTube của chính bạn** qua YouTube Data API v3. Google bắt buộc mỗi ứng dụng gọi API phải có
một **khóa OAuth** (Client ID + Client secret). Mỗi người dùng **tự tạo khóa trong tài khoản Google của mình** – miễn phí,
làm **một lần**, sau đó kết nối được **nhiều kênh, nhiều tài khoản**.

Vì sao không dùng chung một khóa của tinsoftware? Hạn mức tải lên của YouTube tính **theo khóa (dự án Google Cloud)**: dùng chung thì
mọi người dùng tranh nhau một hạn mức nhỏ. Khóa riêng → hạn mức riêng, và tinsoftware không bao giờ nhận tài khoản, mật khẩu hay
mã truy cập của bạn (mã lưu trên máy bạn; Windows mã hóa bằng DPAPI).

## Các bước (khoảng 10 phút)

| # | Việc | Trang |
|---|---|---|
| 1 | **Tạo dự án** – đăng nhập Google (tài khoản nào cũng được), đặt tên VD "tVideoAuto của tôi" › *Create*. Không cần thẻ thanh toán. | https://console.cloud.google.com/projectcreate |
| 2 | **Bật YouTube Data API v3** – chọn đúng dự án vừa tạo ở thanh trên cùng › *Enable*. | https://console.cloud.google.com/apis/library/youtube.googleapis.com |
| 3 | **Khai báo ứng dụng** (Google Auth Platform) – *Get started*: App name `tVideoAuto`, email hỗ trợ = email của bạn › Audience **External** › email liên hệ › đồng ý › *Create*. | https://console.cloud.google.com/auth/overview |
| 4 | **Audience** – nên bấm **Publish app** (*In production*) để đăng nhập không hết hạn. Nếu giữ *Testing*: thêm vào *Test users* email **mọi tài khoản Google có kênh** sẽ kết nối, và phải kết nối lại sau 7 ngày. | https://console.cloud.google.com/auth/audience |
| 5 | **Tạo khóa** – *Clients › Create client* › Application type **Desktop app** › *Create* › **Download JSON** (tệp `client_secret_….json`). | https://console.cloud.google.com/auth/clients |
| 6 | **Nạp khóa vào app** – Cài đặt › YouTube › *Hướng dẫn* › **Nhập file JSON** (hoặc chép Client ID + Client secret vào 2 ô). | – |
| 7 | **Kết nối kênh** – *Kết nối tài khoản* › trình duyệt mở › chọn tài khoản / kênh. Google báo *"Google chưa xác minh ứng dụng này"* vì khóa là của chính bạn: bấm **Nâng cao › Đi tới tVideoAuto** › tích hết quyền › *Tiếp tục*. | – |

Giao diện Google Cloud thỉnh thoảng đổi tên mục; nếu không thấy đúng chữ, tìm *Google Auth Platform* (trước đây là *OAuth consent screen*
và *Credentials*).

## Nhiều kênh, nhiều tài khoản

- **Một khóa dùng cho mọi kênh** – không cần tạo khóa mới.
- Mỗi kênh: bấm **Kết nối tài khoản** thêm một lần.
  - Kênh ở tài khoản Google khác: đăng nhập tài khoản đó (nếu khóa còn ở *Testing*, tài khoản đó phải có trong *Test users*).
  - Nhiều kênh trong cùng một tài khoản (kênh thương hiệu / Brand Account): Google hiện màn hình **chọn kênh** – mỗi lần kết nối chọn một kênh.
  - Mỗi lần bấm, Google luôn hỏi chọn tài khoản rồi chọn kênh → muốn thêm kênh khác cùng email: bấm lại, chọn cùng email, chọn kênh kia.
  - Mỗi dòng trong danh sách (và trong ô *Tài khoản* của quy tắc) là **một kênh** – tên hiện là tên kênh YouTube, không phải email.
- Danh sách kênh đã kết nối hiện ngay dưới nút; *Gỡ tài khoản* để bỏ một kênh.

## Video nào lên kênh nào

- Tạo **mỗi kênh YouTube đích một quy tắc**: thẻ *Quy tắc* › bật *Tải lên YouTube* › chọn tài khoản (kênh), mẫu tiêu đề, chế độ hiển thị,
  playlist (tùy chọn).
- **Video thêm tay**: chọn quy tắc ở ô cạnh ô dán link rồi *Tải xuống* – xong là tự tải lên kênh của quy tắc đó.
- **Kênh theo dõi**: gán quy tắc cho từng kênh – video mới / bản ghi live của kênh đó tự lên đúng kênh YouTube.

## Lưu ý của YouTube

- **Hạn mức** tính theo dự án (khóa), dùng chung cho mọi kênh đã kết nối bằng khóa đó. Xem số còn lại ở
  [Quotas](https://console.cloud.google.com/apis/api/youtube.googleapis.com/quotas). Google đã đổi cách tính vài lần – con số chính xác
  xem trên trang Quotas của dự án bạn.
- **Dự án chưa qua kiểm duyệt (audit) của YouTube**: video tải lên qua API bị đặt **Riêng tư**. Muốn đăng Công khai hoặc xin thêm hạn mức:
  gửi [đơn audit](https://support.google.com/youtube/contact/yt_api_form) (miễn phí; khai cách bạn dùng – tải video của chính mình
  lên kênh của chính mình).
- Chỉ tải lên nội dung bạn sở hữu hoặc được phép, theo điều khoản YouTube.

## Lỗi thường gặp

| Hiện tượng | Cách xử lý |
|---|---|
| *Tệp này không có Client ID / Client secret* | Tải lại JSON của khóa loại **Desktop app** (không phải Web application / API key). |
| *invalid_request … doesn't comply with Google's OAuth 2.0 policy* | Cập nhật tVideoAuto bản mới nhất (từ 1.0.10 đã sửa lỗi này). Kiểm tra khóa là **Desktop app**; nếu vẫn lỗi, tạo khóa Desktop app mới, nhập lại file JSON rồi kết nối lại. |
| *access_denied* / *Ứng dụng đang thử nghiệm* | Khóa còn *Testing* mà tài khoản chưa có trong *Test users* → thêm vào, hoặc *Publish app*. |
| Kết nối được nhưng sau 7 ngày báo hết hạn | Khóa còn *Testing* → *Publish app* rồi kết nối lại. |
| *quotaExceeded* | Hết hạn mức ngày của dự án → chờ Google làm mới (nửa đêm giờ Thái Bình Dương) hoặc gửi đơn audit xin thêm. |
| Video lên kênh nhưng luôn ở Riêng tư | Dự án chưa audit (xem trên). |

---

## English summary

Every user creates their **own Google OAuth key** once (free): 1) create a Google Cloud project, 2) enable *YouTube Data API v3*,
3) *Google Auth Platform › Get started* (External), 4) *Audience › Publish app* (or add every channel's Google account to *Test users*),
5) *Clients › Create client › Desktop app › Download JSON*, 6) in tVideoAuto: *Settings › YouTube › Guide › Import JSON file*,
7) *Connect account* for **each channel** (other Google accounts or brand channels – one key serves them all; Google always asks which account, then which channel; each list entry is one channel). Pick the target channel per
video with a **rule** (*Upload to YouTube* + account). Quota is per project; unaudited projects upload as Private until the YouTube
API audit is passed.
If connecting fails with *invalid_request … doesn't comply with Google's OAuth 2.0 policy*, update tVideoAuto (fixed in 1.0.10); also make sure the key is a
**Desktop app** client, or create a new Desktop app client and import its JSON again.
