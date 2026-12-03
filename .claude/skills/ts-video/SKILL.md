---
name: ts-video
description: Bộ kỹ năng làm video hướng dẫn / giới thiệu và ảnh chia sẻ (og-image) chung của tinsoftware (tVietCalendar, tKaraokeList, tThiLaiXe, tGioThanhLe, tBox) – chụp màn hình app thật bằng Playwright, dựng khung hình 16:9 theo thương hiệu, ghép video mp4 bằng ffmpeg (thu phóng chậm + chuyển cảnh), minh hoạ các bước cài app (PWA) trên iPhone/Android. Dùng khi người dùng muốn làm video giới thiệu, video hướng dẫn, ảnh chia sẻ link, ảnh bìa, hoặc gọi /ts-video.
---

# TS-VIDEO – video hướng dẫn & ảnh chia sẻ của tinsoftware

Đi kèm **TS-SKILL** (thuật ngữ, thương hiệu, quy trình commit/PR). Mã ở `scripts/video/` (repo tVietCalendar):

| Tệp | Việc |
|---|---|
| `scripts/video/stories/<id>.json` | **Kịch bản**: app, ảnh cần chụp, các cảnh, ảnh chia sẻ |
| `scripts/video/shots.mjs` | Bước 1 – chụp màn hình app thật (khung điện thoại 390×844, dpr 3) |
| `scripts/video/templates.mjs` | Mẫu khung hình HTML 1920×1080 + bảng màu từng app (`APPS`) + lớp minh hoạ thao tác cài app |
| `scripts/video/render.mjs` | Bước 2 – render cảnh (3840×2160) → ffmpeg ghép mp4 1920×1080 30 fps; `--og` xuất ảnh chia sẻ |
| `scripts/video/out/<id>/` | Kết quả (không commit – nằm trong .gitignore): `shots/`, `frames/`, `<id>.mp4` |

## Quy trình

```bash
npx vite build && npx wrangler dev --port 8787        # chạy app thật ở máy (sau mỗi lần build phải chạy lại wrangler)
node scripts/video/shots.mjs scripts/video/stories/tviet-pwa.json
node scripts/video/render.mjs scripts/video/stories/tviet-pwa.json --only=3   # xem thử 1 cảnh → out/<id>/frames/03.png
node scripts/video/render.mjs scripts/video/stories/tviet-pwa.json --og        # toàn bộ video + ảnh chia sẻ
```
- App riêng: chụp theo tên miền con ở máy – `"base": "http://tkaraokelist.localhost:8787"` (tKaraokeList cần bật tạm `karaokePublic` – không commit), `thilaixe.localhost`, `giothanhle.localhost`, `tbox.localhost`.
- **Luôn xem lại khung hình** (`--only`, ghép ảnh thu nhỏ) trước khi ghép cả video; xong gửi video cho người dùng (SendUserFile).
- Video ≤ ~60 giây, mỗi cảnh 3,5–6 giây, chuyển cảnh mờ 0,6 giây. Không nhạc mặc định (thêm `"music": "<tệp>"` nếu có nhạc **được phép dùng**).

## Giọng đọc (Vbee) – `scripts/video/tts.mjs`
- Mỗi cảnh thêm `"say": "…"` (câu ngắn, viết như nói: tên miền đọc "chấm", không ký hiệu). Kịch bản có `"voice": { "code": "sg_female_tuongvy_call_44k-fhg", "speed": 1.0 }` – giọng chuẩn tinsoftware **SG - Tường Vy**. Muốn thử giọng khác theo tên: thêm `"prefer": "<tên giọng>"` (tra danh sách giọng, cần secret cho `vbee.vn`; không có thì dùng `code`).
- **Cách đọc tên** (tự áp, `SAY_AS` trong `tts.mjs`): tVietCalendar = "t Việt Calendar", tinsoftware = "tín software", tKaraokeList = "t Karaoke List", tThiLaiXe = "t Thi Lái Xe", tGioThanhLe = "t Giờ Thánh Lễ", tBox = "t Box". Viết `say` bằng tên thật, không cần phiên âm. Giọng khác: đặt `"code"` (lấy ở AIVoice Studio), hoặc `"name"` để tự tra qua danh sách giọng (lưu `out/<id>/tts/voices.json`, cần secret cho `vbee.vn`).
- Cảnh tự kéo dài cho đủ lời (đầu 0,4 giây, cuối 0,6 giây); nhạc nền (`music`) tự nhỏ lại (`musicVolume`, mặc định 0,12).
- Khoá: biến môi trường `VBEE_APP_ID` (App-Id) + token ở network secret của môi trường cho `api.vbee.vn` (hoặc `VBEE_TOKEN`). **Không** ghi khoá vào repo.
- Mặc định gọi **Batch API** (async, mọi giọng): gửi → hỏi `GET /v1/tts/requests/<id>` tới COMPLETED → tải `audioLink` (sống 3 phút). Realtime (sync ≤ 300 ký tự) chỉ khi gói hỗ trợ: `"mode": "sync"` (gói thường báo "This feature is not supported in user package").
- Network secret: host `*.vbee.vn` **và** `vbee.vn` (danh sách giọng ở `vbee.vn/api/public/v1/voices`), header `Authorization: Bearer <token>` + `App-Id: <app id>`.
- Lưu đệm theo nội dung ở `out/<id>/tts/` – sửa câu nào mới tốn credit câu đó. `VBEE_DRYRUN=1` = âm báo thay giọng để canh nhịp, không tốn credit; `--no-voice` bỏ tiếng; `--voice-required` dừng nếu Vbee lỗi.
- Video có lời đọc dài hơn (~70–90 giây là hợp lý); câu thoại ngắn hơn chữ trên khung.

## Khung dọc 9:16 (Shorts, Reels, TikTok)
- Kịch bản `"format": "9x16"` → 1080×1920: chữ trên, điện thoại dưới (CSS `VCSS` trong `templates.mjs`).
- Dùng lại bản 16:9: `{ "extends": "tviet-pwa.json", "id": "…-9x16", "format": "9x16", "shotsDir": "../out/<id 16:9>/shots", "ttsDir": "../out/<id 16:9>/tts", "og": null }` – không chụp lại, không tốn thêm credit giọng đọc. Có sẵn `stories/tviet-pwa-9x16.json`.

## Kịch bản (JSON)
```jsonc
{ "id": "tviet-gioi-thieu-cai-app", "app": "tviet",          // khoá trong APPS: tviet | tkara | lx | gtl | tbox
  "shots": [{ "name": "bloc", "url": "/" }, { "name": "hub", "url": "/tien-ich", "wait": 3000 }],  // + device, viewport, storage, eval, dark
  "og": { "out": "../../../public/og-image.jpg", "shot": "bloc", "title": "…<em>nhấn</em>…", "sub": "…", "chips": [], "foot": "…" },
  "scenes": [
    { "type": "title",   "dur": 4.5, "title": "…", "sub": "…", "chips": ["Miễn phí"] },
    { "type": "feature", "dur": 5,   "shot": "bloc", "kicker": "…", "title": "…<em>…</em>", "bullets": ["…"] },
    { "type": "big",     "dur": 4,   "kicker": "…", "title": "…", "sub": "…" },
    { "type": "step",    "dur": 4,   "platform": "iPhone · iPad – Safari", "n": 1, "shot": "bloc", "overlay": "ios-share", "title": "…", "sub": "…<b>…</b>" },
    { "type": "outro",   "dur": 5.5, "title": "…", "sub": "…" } ] }
```
- `<em>` = chữ vàng nhấn mạnh (tiêu đề), `<b>` = chữ vàng đậm (mô tả). Câu ngắn, chữ to, đọc kịp trong thời lượng cảnh.
- Loại cảnh thêm: `trio` (3 điện thoại cạnh nhau + chú thích: `"items": [{ "shot", "label" }]`, gom nhóm tính năng) · `desk` (màn hình máy tính, ảnh chụp `device: "Desktop Chrome"` + `bullets`).
- Ảnh chụp công cụ: dùng trang thật (`https://tvietcalendar.tinsoftware.net/<nhóm>/<tool>`, có dữ liệu trực tuyến) + `"eval": "document.querySelector('[data-hfull]')?.click()"` (phóng to, ẩn danh sách tiện ích). Kiểu xem: `[data-tpl=month|week|year|compact]`, đồng hồ `[data-tog=showClock]`.
- `stories/tviet-gioi-thieu.json` – giới thiệu chung tVietCalendar (lịch, nhắc nhở, tiện ích, tin cập nhật, trò chơi, tKaraokeList, tThiLaiXe, đa thiết bị, đồng bộ), ~113 giây, giọng Tường Vy.
- **Ảnh thu nhỏ tự tạo mỗi lần dựng video** (cả `--only=none --thumb` để làm riêng): 16:9 → 1280×720, 9:16 → 1080×1920 (Shorts; kịch bản `extends` thừa hưởng `thumb`). Không có `thumb` → lấy tiêu đề cảnh đầu + ảnh chụp đầu.
- **Ảnh thu nhỏ YouTube** (1280×720 JPEG): `"thumb": { "title": "…<br><em>…</em><br><span class=\"hl\">…</span>", "sub", "badge", "shots": ["bloc", { "shot": "bloc", "overlay": "home" }] }` + `--thumb` → `out/<id>/<id>-thumb.jpg`. Chữ lớn ≤ 3 dòng, nói đúng ("hơn 100", không "tất cả", "100%").
- Lớp minh hoạ `overlay` có sẵn: `ios-open` (thanh địa chỉ Safari) · `ios-share` (nút Chia sẻ) · `ios-sheet` (Thêm vào MH chính) · `ios-add` (bấm Thêm) · `and-open` (thanh địa chỉ Chrome) · `and-menu` (⋮ → Cài đặt ứng dụng) · `and-dlg` (bấm Cài đặt) · `home` (biểu tượng app trên màn hình chính). Hình minh hoạ **chung chung** – không dùng logo/ảnh chụp giao diện hãng (Apple, Google).
- Thêm loại cảnh / lớp minh hoạ mới: viết hàm trong `templates.mjs`, thêm vào `SCENES` hoặc `overlay()`; ghi lại ở bảng trên.

## Thương hiệu (theo TS-SKILL)
- Tên luôn viết đúng: tVietCalendar, tKaraokeList, tThiLaiXe, tGioThanhLe, tBox, tinsoftware (viết thường).
- Phông mặc định của app: **Chakra Petch** (tiêu đề, nhãn, chip, nút, số) + **Exo 2** (nội dung) – tệp TTF đủ dấu tiếng Việt ở `scripts/video/fonts/` nhúng thẳng vào khung hình (không cần mạng); `render.mjs` kiểm tra đã nạp đủ phông, thiếu thì dừng; chữ `t` vàng `#FDE047` trên nền tối; màu nhấn vàng; nền theo `APPS[app].bg1/bg2` (tVietCalendar: xanh lá `#3E8C66` – màu chủ đề mặc định).
- Logo app lấy từ `public/icons/<app>-512.png` (tVietCalendar: `tvc-512.png` – logo mới; **không** dùng `icon-512.png` cũ).
- Số liệu nêu trong video phải đúng dữ liệu thật (VD 3.898 nhà thờ, 100+ tiện ích).
- Ảnh chia sẻ (og-image 1200×630): `--og` ghi thẳng `public/og-image.jpg` = **ảnh mặc định** (Worker `worker/seo.ts` dùng khi Quản trị › SEO để trống). Người dùng có thể *Tải ảnh mặc định* về chỉnh rồi tự tải lên, hoặc bấm *Dùng ảnh mặc định* để bỏ ảnh tự tải lên trước đó. Đổi logo / giao diện lớn → chạy lại `--og` và commit ảnh.
- Ảnh chụp app phải dùng bản build mới nhất (phông mặc định Chakra Petch + Exo 2, số lớn trên tờ lịch cũng là Chakra Petch) – build lại, chạy lại wrangler rồi mới `shots.mjs`.

## Có sẵn
- `stories/tviet-pwa.json` – giới thiệu tVietCalendar + cách cài bản web (PWA) thành app trên iPhone (Safari) và Android (Chrome) + ảnh chia sẻ tVietCalendar.

## Link ngắn trong video / ảnh
- Lời dẫn, chữ trên hình, khung cuối video, ảnh chia sẻ, ấn phẩm in: dùng **tên miền ngắn, viết HOA chữ đầu** cho dễ đọc (tránh nhầm l/I/1) – `L.tinsoftware.net` (tVietCalendar), `K.tinsoftware.net` (tKaraokeList), `X.tinsoftware.net` (tThiLaiXe), `C.tinsoftware.net` (tGioThanhLe), `B.tinsoftware.net` (tBox). VD: "Truy cập **K.tinsoftware.net** để vào nhanh tKaraokeList". Không `https://`, không dấu `/` cuối; tên miền không phân biệt hoa thường nên gõ kiểu nào cũng vào được.
- Link sâu: chữ đầu HOA, đường dẫn giữ chữ thường – `K.tinsoftware.net/?k=phong-1234`, `L.tinsoftware.net/2026-12-01`. Mã QR vẫn dùng link chữ thường (app tạo sẵn). Mô tả YouTube / trang web dùng link đầy đủ hoặc link ngắn đều được (chuyển hướng 301).
