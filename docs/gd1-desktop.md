# tVideoAuto – Giai đoạn 1: bản máy tính (Windows / macOS)

> Trạng thái: **đã có bản chạy được** (1.0.x). Đã kiểm chứng trên Linux bằng máy chủ video / live HLS giả (`tests/e2e.sh`);
> Windows / macOS build qua CI – cần chạy thử trên máy thật với TikTok / YouTube thật.

## 1. Mục tiêu

1. Tải nhanh video từ nhiều nền tảng, chất lượng tối đa theo nguồn, luôn ra file **MP4 mở được mọi nơi**.
2. **Tự ghi livestream TikTok** (và nền tảng khác yt-dlp hỗ trợ) theo **bảng mapping kênh** – không bỏ lỡ buổi live nào.
3. **Tự tải video mới** của kênh theo lịch.
4. **Tự xử lý** theo **quy tắc riêng từng kênh**: đặt tên, phân thư mục, nối / chia phần, **tải lên YouTube**.
5. Chạy nền lâu dài (khay hệ thống hoặc `--watch` trên máy chủ), tự phục hồi sau sự cố.

## 2. Vì sao chọn yt-dlp + ffmpeg (không tự viết bộ tải)

- yt-dlp hỗ trợ >1.000 trang, được cộng đồng sửa trong vài giờ mỗi khi nền tảng đổi API. Tự viết bộ tải TikTok riêng
  sẽ hỏng liên tục. tVideoAuto đóng vai **bộ điều phối**: hàng đợi, lịch, mapping, quy tắc, xử lý, tải lên.
- ffmpeg ghép hình + tiếng (DASH / HLS tách luồng), đổi MP4, nối, cắt – đều **`-c copy`** (không nén lại → nhanh, giữ nguyên chất lượng).
- deno: yt-dlp ≥ 2025.11 cần JavaScript runtime để giải mã chữ ký YouTube.
- Cả ba được **tải về máy người dùng lúc chạy** (không đóng gói trong exe) → exe nhỏ, cập nhật yt-dlp độc lập, rõ giấy phép.

| Công cụ | Windows | macOS |
|---|---|---|
| yt-dlp | `yt-dlp.exe` (GitHub release) | `yt-dlp_macos` (universal) |
| ffmpeg / ffprobe | yt-dlp/FFmpeg-Builds `win64-gpl` | evermeet.cx (Intel; Apple Silicon chạy qua Rosetta) – hoặc Homebrew nếu có |
| deno | denoland/deno release | denoland/deno release |

## 3. Bảng mapping kênh

Mỗi dòng = một kênh. Lưu `channels.json`; nhập / xuất CSV (UTF-8 có BOM, `,` hoặc `;`) – mẫu `docs/kenh-mau.csv`.

| Cột CSV | Ý nghĩa | Mặc định |
|---|---|---|
| `enabled` | bật / tắt theo dõi | 1 |
| `platform` | tiktok, youtube, facebook, instagram, twitch, kick, douyin, bilibili, other | tự nhận từ link |
| `channel` | `@handle` hoặc link kênh | – |
| `name` | tên hiển thị (dùng cho `{channel}`) | handle |
| `group` | nhóm (`{group}`) – VD *Bán hàng*, *Đối tác A* | – |
| `live` / `new` | theo dõi live / video mới | 1 / 0 |
| `quality` | best, 2160, 1440, 1080, 720, 480, audio | best |
| `rule` | tên quy tắc xử lý | quy tắc đầu tiên |
| `live_every_sec` | chu kỳ kiểm tra live (≥ 15 giây, ± 20 % ngẫu nhiên) | 60 |
| `new_every_min` | chu kỳ kiểm tra video mới (≥ 5 phút) | 30 |
| `hours` | khung giờ theo dõi, nhiều khung cách `;`, qua đêm được (`22:00-02:00`) | cả ngày |
| `note` | ghi chú | – |

Nhập CSV: trùng kênh → **cập nhật**, chưa có → **thêm**. Không bao giờ xóa kênh khi nhập.

**Chống trùng kênh** (`TStore.FindDuplicate` / `ChannelKeysOf` trong `tva_model.pas`) – dùng ở mọi chỗ thêm / sửa kênh: Thêm, Sửa,
Nhân bản, nhập CSV, bot Telegram, "Theo dõi kênh này" (Hàng đợi / Lịch sử), `--add-channel`. Hai kênh là một nếu:
cùng nền tảng + cùng @tên (không phân biệt hoa thường), **hoặc** cùng link sau khi chuẩn hoá (bỏ `https://`, `www.` / `m.` / `mobile.`,
`/` cuối, `#…`, `?…` – giữ `?…` nếu có `id=`, VD Facebook `profile.php?id=`). Facebook `profile.php`, `groups`, `watch`… không coi là @tên.
Mỗi kênh chỉ một dòng – bật cả ghi live và tải video mới trong cùng dòng đó.

**Nhân bản** (nút trên thanh công cụ + menu chuột phải, `CDuplicate` → `DuplicateChannel`): mở form Thêm kênh điền sẵn mọi cấu hình
của kênh đang chọn trừ Link và Tên hiển thị; không chép trạng thái riêng (lần tải thành công gần nhất, tạm hoãn ghi live, mốc video cũ).
Ô link nhiều dòng – mỗi link một kênh cùng cấu hình; kênh đã có / trùng link ở trên thì bỏ qua và báo "Đã thêm N kênh · Bỏ qua M".

## 4. Quy tắc xử lý (rules.json)

| Trường | Ý nghĩa |
|---|---|
| Thư mục / tên file | mẫu có biến `{platform} {channel} {group} {title} {id} {kind} {date} {time} {yyyy} {mm} {dd} {hh} {nn}` |
| Đổi sang MP4 | remux `-c copy` + `+faststart` (live ghi dạng MPEG-TS để không hỏng file khi rớt mạng) |
| Thời lượng live tối thiểu | bỏ bản ghi ngắn hơn (live thử, rớt ngay) |
| Nối live bị ngắt (phút) | live ngắt → chờ N phút, kiểm tra mỗi 20 giây; lên lại → ghi phần tiếp, xong nối bằng concat demuxer |
| Chia thành từng phần (phút) | `-f segment` – live nhiều giờ dễ xem, dễ tải lên |
| Xử lý thêm sau khi tải | chuỗi bộ xử lý video (`process`, VD `crop=9:16;scale=1080`) + `processKeep` giữ file gốc – xem mục 4b |
| Tải lên YouTube | tài khoản, tiêu đề / mô tả / thẻ (dùng được biến), quyền riêng tư, playlist, xóa file sau khi tải lên |

Hai quy tắc mẫu: **Mặc định** (`{platform}/{channel}` · `{date} {time} - {title}`) và **Live → YouTube (riêng tư)**
(`{group}/{channel}/{yyyy}-{mm}` · `{channel} {date} {time}`, nối 5 phút, tải lên riêng tư).

## 4b. Bộ xử lý video (`src/tva_proc.pas`)

- **Một chuỗi chữ dùng chung** cho thẻ *Xử lý video*, quy tắc tự động, mẫu (`presets.json`) và dòng lệnh `--process`:
  `trim crop scale rotate flip speed mute audio split join quality` (bảng đầy đủ trong README).
- **Một lần nén:** mọi bước hình / tiếng gộp thành một filtergraph ffmpeg (`-vf trim,crop,scale,transpose,hflip,setpts` ·
  `-af atrim,atempo…`), libx264 `preset faster crf 20` (fast = veryfast/23, high = slow/18), `yuv420p`, AAC 192k.
  Không có bước đổi hình → `-c copy`. Tiến độ đọc từ `-progress pipe:1`; bấm Dừng → dừng ffmpeg, xóa file dở.
- **Crop theo tỉ lệ** lấy giữa khung, kích thước chẵn; sau crop tỉ lệ + scale → ra đúng kích thước (9:16 + 1080 = 1080×1920);
  xoay 90/270 đổi chiều tỉ lệ.
- **Tốc độ:** `setpts` + chuỗi `atempo` (mỗi khâu 0.5–2) → giữ cao độ giọng.
- **Chia phần:** `split=N` phút → `-f segment -c copy` (cắt ở keyframe); `split=Nx` → nén lại với `-force_key_frames`
  để N phần đều nhau.
- **Nối:** cùng codec / kích thước / fps / tiếng → concat `-c copy`; khác → chuẩn hóa từng file theo file đầu
  (scale + pad, 30 fps, AAC 48 kHz; file không tiếng thêm `anullsrc`) rồi nối.
- **Tự động sau khi tải:** `ProcessFile` (sau đổi MP4) chạy chuỗi của quy tắc trong `.tva-work`; lỗi → giữ file gốc + ghi sự kiện;
  `processKeep` → giữ file gốc (không tải lên), chỉ tải lên bản đã xử lý. Có chuỗi xử lý thì bỏ qua "Chia thành từng phần" của quy tắc
  (dùng `split` trong chuỗi). `join` không dùng trong quy tắc.
- Việc xử lý là loại **Xử lý video** trong hàng đợi (giới hạn song song như video), ghi lịch sử loại `process`.
- **Xem trước kết quả** (`src/tva_procview.pas`, khung dưới danh sách file của thẻ *Xử lý video*; kéo thanh chia để đổi cao):
  `ProbeMedia` (ffprobe) → `PlanProcess` tính trước mọi thứ mà không xử lý: vùng cắt khung (px, toạ độ trên khung gốc),
  kích thước kết quả, đoạn giữ lại (mốc thời gian + số khung `#n`), thời lượng sau đổi tốc độ, nén lại hay `-c copy`, từng phần.
  Hai ô ảnh **GỐC** (khung xanh = vùng giữ lại, phần bị cắt gạch chéo đỏ) / **KẾT QUẢ** (khung hình lấy qua đúng bộ lọc
  `AddVideoFilter` dùng khi xử lý thật – `GrabFrame`); dòng thời gian: đoạn bị bỏ gạch xám, đoạn giữ / phần P1…Pn màu xanh,
  đầu phát đỏ kéo được; nút *Khung đầu / ← / → / Khung cuối*, phím ←/→ = 1 khung. Dòng lệnh: `--process "<chuỗi>" <file> --dry-run`.

## 5. Luồng xử lý

```
TMonitor (1 giây/lần)                         TJobMgr.Tick
 ├─ kênh live đến hạn & trong khung giờ ──► TCheckThread: TikTok API / yt-dlp -J /live ──► đang live? ──► AddUrl(jkLive)  ─┐
 └─ kênh new đến hạn & trong lịch tải  ──► TCheckThread: --flat-playlist 15 mới nhất ──► chưa có trong archive ─┤
                                                                                                             ▼
                          hàng đợi: live riêng giới hạn (mặc định 10), video giới hạn song song (mặc định 3); live ưu tiên
                                                                                                             ▼
TJobThread ── tải / ghi vào <Lưu tại>/.tva-work/<id>/ ── ProcessFile: MP4 → cắt → chuyển vào thư mục theo mẫu
           ── tải lên YouTube (nếu quy tắc bật) ── ghi archive.txt + history.jsonl ── xóa thư mục tạm
```

- **Việc xong rời Hàng đợi, ở lại Lịch sử**: Cài đặt *Video tải xong tự chuyển sang thẻ Lịch sử* (`queueAutoArchive`, mặc định bật) –
  `TJobMgr.ArchiveDone(ARCHIVE_DELAY = 30 s)` trong `Tick` bỏ việc `jsDone` khỏi danh sách (đã có bản ghi `history.jsonl`);
  việc lỗi / dừng / bỏ qua vẫn ở Hàng đợi để thử lại. 30 giây để kịp thấy dấu xong và kịp báo Telegram.
  Thẻ Lịch sử chỉ vẽ lại khi `history.jsonl` đổi (so ngày giờ + dung lượng tệp).
- **Hồ sơ tải** (`profiles.json`, `TProfile` / `TDlOpts` trong `tva_model`): 9 hồ sơ có sẵn (khóa `best tv1080 720 480 4k quality
  subs mp3 m4a`, tên lưu bằng msgid tiếng Việt). `TJobMgr.AddUrl` **chụp** `TDlOpts` vào việc (hồ sơ của kênh / `--profile` /
  tùy chọn hiện tại) → `BuildVodArgs` đọc từ việc, không đọc `Store.Settings` lúc chạy. `Settings.profile` = hồ sơ đang chọn ở thanh
  tải nhanh; tùy chọn khác hồ sơ → ô hiện *(Tùy chỉnh)*. Đổi tên hồ sơ → cập nhật kênh đang dùng. Cột CSV `profile`.
- **Hàng đợi**: lọc theo trạng thái (`FQFilter`, đổi bộ lọc thì dựng lại danh sách), chọn nhiều (`SelJobIds`), *Tải ngay* =
  `TJobMgr.Prioritize` (cờ `Priority`: lượt 0 trong `Tick`, vượt `MaxParallel` / `MaxPerSite`, vẫn tôn trọng `PoliteBlockedNow`),
  dải lỗi `ErrBar` khi đúng một mục lỗi được chọn, cột thêm `Settings.queueCols` (`fmt,dir,added,done`, `TJob.Added`).

- **Chống trùng:** `archive.txt` (`extractor id` – cùng định dạng `--download-archive` của yt-dlp), kiểm tra cả URL đang trong hàng đợi.
- **Lần đầu thêm kênh** (Baseline): đánh dấu 15 video gần nhất là "đã có" → chỉ tải video đăng **sau** khi thêm kênh.
  Muốn tải cả kênh: nút *Tải toàn bộ*.
- **Khởi động cùng máy** (`src/tva_startup.pas`): Windows `HKCU\…\CurrentVersion\Run` · macOS
  `~/Library/LaunchAgents/net.tinsoftware.tvideoauto.plist` (RunAtLoad) · Linux `~/.config/autostart/tvideoauto.desktop`;
  lệnh mở là `tVideoAuto --tray` → ẩn ở khay, **bật theo dõi**. Mỗi lần mở app ghi lại đường dẫn (bản portable bị chuyển thư mục).
- **Lịch theo dõi chung** (`monitorWindow`): ngoài lịch, TMonitor không kiểm tra kênh nào (việc đang ghi vẫn chạy tiếp).
  Cú pháp khung giờ dùng chung cho kênh / lịch tải video mới: `[thứ] [giờ-giờ]` phân cách `;` – thứ `T2`…`T7`, `CN`
  hoặc `Mon`…`Sun`, khoảng `T2-T6`, nhiều nhóm `T7+CN`; chỉ ghi thứ = cả ngày; `22:00-02:00` qua nửa đêm tính cho ngày bắt đầu.
- **Một phiên:** khóa `running.lock` trong thư mục dữ liệu (giao diện và `--watch` không chạy chồng).
- **Phục hồi:** app bị tắt ngang → lần sau chuyển file trong `.tva-work` sang `_Chưa xử lý`.
- **Tránh bị chặn:** chu kỳ ngẫu nhiên ± 20 %, tối đa 4 kiểm tra song song, lỗi → giãn chu kỳ ×3 (tối đa 10 phút).
  Cookie trình duyệt (`--cookies-from-browser`) / file cookie / proxy trong *Cài đặt* cho nội dung cần đăng nhập.
- **Dừng / Cắt khi ghi live:** *Dừng* việc ghi live của kênh đang theo dõi → giữ phần đã ghi và **tạm hoãn ghi live kênh đó**
  (`liveHold` trong channels.json, trạng thái kênh "tạm hoãn") – theo dõi không tự ghi lại phiên đang phát; hết live (kiểm tra
  thấy không live) thì tự bỏ tạm hoãn, hoặc bấm *Tiếp tục theo dõi* (thẻ hàng đợi / menu kênh). Video thường đã *Dừng* không bị
  theo dõi kênh tự thêm lại. *Cắt* (nút ✂ trên thẻ live đang ghi / menu): kết thúc file hiện tại (xử lý như bình thường) và
  việc mới ghi tiếp ngay (không chờ ngẫu nhiên) – mất vài giây giữa 2 file. Thẻ hiện *thời lượng · dung lượng file* đang ghi.
- **Trình duyệt trong app (Windows, `tva_browser`):** nút 🌐 cạnh Dán link mở cửa sổ Microsoft Edge WebView2
  (WebView4Delphi, MIT, ghim trong `third_party/`; không cần `WebView2Loader.dll`). Đăng nhập Facebook… ngay trong app,
  hồ sơ riêng ở `data/webview2`. Tải xong mỗi trang → ghi cookie ra `browser-cookies.txt` (Netscape) → yt-dlp `--cookies`
  khi *Đăng nhập nền tảng* = *Trình duyệt trong app* (tự chọn nếu chưa chọn gì) – tránh lỗi Chrome 127+ khóa cookie.
  *Tìm video trên trang*: outerHTML + phản hồi GraphQL / JSON trang đã nhận (video bình luận nạp sau) → `tva_pagesrc`.
  Máy chưa có WebView2 Runtime → tự tải bộ cài Microsoft (Evergreen bootstrapper), cài lặng cho người dùng hiện tại, mở lại app.
  macOS / Linux: chưa có (dùng *Tìm video trong mã nguồn trang*).
- **Live TikTok (`tva_tiktok`):** không qua trang `/@user/live` như yt-dlp (trang rút gọn ở một số nơi → yt-dlp báo nhầm
  *"The channel is not currently live"*) mà hỏi API web `api-live/user/room` (trạng thái 2 = đang live, `roomId`,
  `startTime`, link FLV theo chất lượng origin/uhd/hd/sd/ld), dự phòng `webcast/room/info`. Gọi bằng curl, dùng file cookie
  (Netscape) + proxy trong Cài đặt nếu có; lỗi API → quay về yt-dlp. Ghi: yt-dlp tải thẳng link FLV (lấy link mới mỗi phần,
  link có hạn), xong đổi `.flv` → `.ts` (-c copy) để đo thời lượng / nối / cắt đúng.
- **Dán link live** (`tiktok.com/@user/live?…`) → việc *Livestream* (bỏ tham số thừa, kênh = `@user`).
- **Chờ ngẫu nhiên** (`liveDelay`, mặc định `3-9` giây) trước khi ghi live do theo dõi kênh tự phát hiện; dán link thì ghi ngay.
- **Thư mục / tên file riêng của kênh** (`folder` / `file` trong channels.json + 2 cột CSV): ghi đè mẫu của quy tắc lúc bắt đầu việc;
  `folder = "."` = thẳng vào thư mục chính.
- **Bảo vệ ổ đĩa** (`minFreeMB`, mặc định 2048 MB, thấp nhất 200 MB, 0 = tắt; bản cũ `minFreeGB` tự đổi sang MB): `TJobMgr.Tick` không khởi động việc mới khi ổ lưu còn trống dưới mức; việc đang chạy
  kiểm tra mỗi 10 giây → dừng an toàn (giống bấm Dừng: phần đã ghi vẫn được xử lý). Bản dòng lệnh thoát mã 1 thay vì treo.
- **Ảnh bìa ở hàng đợi:** yt-dlp `--print before_dl:[tvapre]{thumbnail,channel_url,…}` (TikTok live: `coverUrl` của API) →
  `TThumbThread` tải bằng curl, ffmpeg thu về PNG 192×108 trong `<dữ liệu>/thumbs` (dọn mỗi lần mở app).
- **Chống ghi trùng phiên live:** khóa = kênh + giờ:phút bắt đầu phiên (TikTok `startTime`). Việc khác đang ghi đúng khóa đó
  → việc mới *Bỏ qua* ("Trùng: …"); phiên có giờ bắt đầu khác (kênh live lại) vẫn ghi bình thường.

## 5b. Lịch sự với nền tảng & tự cập nhật

- `src/tva_polite.pas`: giãn cách các lần hỏi cùng nền tảng (`requestGap`, mặc định 2 giây + ngẫu nhiên ≤1 giây), tối đa
  `maxPerSite` việc tải thường / nền tảng (mặc định 2; live không giới hạn để không lỡ phiên), bắt đầu so le 2–5 giây.
  **Video của kênh theo dõi được ưu tiên**: xếp trước việc thêm tay; đang chờ suất của một nền tảng thì việc thêm tay cùng
  nền tảng nhường suất.
  HTTP 429 / captcha / "too many requests" (API TikTok hoặc dòng yt-dlp) → nghỉ cả nền tảng 1 → 2 → 4 … 30 phút; luồng theo dõi
  ghi trạng thái "tạm nghỉ tới hh:mm". Tải cả kênh thêm `--sleep-requests 1 --sleep-interval N --max-sleep-interval 3N`.
  **Không** đổi User-Agent / dấu vết / proxy xoay vòng để né phát hiện – chỉ giảm tần suất.
- TikTok không công bố giới hạn "3 luồng"; con số 3 là mặc định *Số video tải cùng lúc* của tVideoAuto.
- **Nguồn cập nhật** (hỏi lần lượt – nguồn đầu tiên trả lời được thì dùng luôn, không hỏi tiếp):
  1. `tinsoftware/tVideoAuto-releases` – kho **công khai** chỉ chứa bản phát hành (CI đăng bằng secret `RELEASES_TOKEN`);
  2. `tinsoftware/tVideoAuto` – kho mã nguồn (private thì GitHub trả 404 → bỏ qua);
  3. `https://www.tinsoftware.net/tVideoAuto-update.json` – Worker tinsoftware.net đọc tệp `tVideoAuto-update.json` của bản mới nhất
     (kho 1 rồi kho 2 – kho 2 private vẫn đọc được nếu Worker có secret `TVA_GH_TOKEN`, Worker tải hộ tệp zip);
     đổi nơi lưu (VD R2) chỉ sửa Worker, app không cần cập nhật. Dạng: `{version, page, notes,
     assets:[{name, url, size, sha256}]}` – CI sinh kèm mỗi bản phát hành.
  Thử: `tVideoAuto-cli --check-update` (`TVA_UPDATE_SRC=1|2|3` chỉ hỏi một nguồn, `TVA_UPDATE_JSON=<url>` thay nguồn 3).
- `src/tva_update.pas`: GitHub Releases `…/releases/latest` (hoặc JSON nguồn 3) → so `tag_name` / `version` với `AppVersion`, chọn file
  `*win64*.zip` / `*macos*.zip`, tải bằng curl, kiểm dung lượng + SHA-256 (trường `digest` của GitHub). Windows: đổi tên file đang
  chạy thành `*.old`, chép bản mới, mở lại (`--relaunch` chờ phiên cũ nhả khóa); macOS: thay gói `.app` (giải nén bằng `ditto`).
  Kho `tinsoftware/tVideoAuto` đã công khai (12/2026) nên máy người dùng hỏi được bản mới.
- **Đánh số & phát hành:** file `VERSION` giữ phần chính (`1.0` – chỉ đổi khi chủ dự án yêu cầu). Phát hành = tab Actions ›
  tVideoAuto › Run workflow › tích *Phát hành bản mới*: job `version` lấy số cuối lớn nhất trong các thẻ `v1.0.*` rồi + 1
  (chưa có → `1.0.0`), ghi vào `AppVersion` trước khi build, tạo thẻ + Release (chỉ Windows zip). Không sửa `AppVersion` bằng tay.

## 5c. Gửi link qua Telegram (`src/tva_telegram.pas`)

- Mỗi người dùng tự tạo **bot riêng** (@BotFather › /newbot) – không có máy chủ trung gian của tinsoftware, không tốn phí.
- Luồng `TTgBot`: `getMe` → vòng `getUpdates` (long polling 8 giây, curl, proxy theo Cài đặt) → xử lý tin nhắn → kiểm tra việc
  xong / kênh vừa lên live → gửi `sendMessage` / `sendVideo` / `sendAudio` / `sendDocument` (≤ 50 MB – giới hạn Bot API).
- Bảo mật: chỉ chat trong `telegramChats` được ra lệnh; ghép bằng `/start <mã 6 số>` (hiện ở Cài đặt); chat lạ nhận 1 câu từ chối.
  Mã bot lưu bằng `Protect` (DPAPI trên Windows). Tin nhắn gửi khi máy tắt vẫn được xử lý khi bật lại (Telegram giữ 24 giờ).
- **Gửi link nào app cũng tự nhận loại** (cả ô dán link, dòng lệnh – `ResolveJobUrl` trong `tva_jobs`, bot – `TTgBot.Handle`):
  link rút gọn của nút Chia sẻ TikTok (`vt.`/`vm.tiktok.com`, `tiktok.com/t/`) được mở ra link thật (`ExpandShortUrl`, chỉ đọc
  chuyển hướng); `…/@tên/live` → ghi live; trang kênh `tiktok.com/@tên` → đang live thì ghi live, không live thì báo + gợi ý
  `/live` (không tải cả kênh). Bot trả lời "🔴 Đã nhận live" cho phiên live.
- Bot tự cài menu lệnh (`setMyCommands` khi kết nối lần đầu) – không cần vào @BotFather.
- Lệnh chuẩn (menu "/" do app tự cài bằng `setMyCommands` mỗi lần kết nối – không cần @BotFather; tiền tố `t` để không trùng
  lệnh bot khác trong nhóm): `/tlive` (theo dõi – tự ghi live) · `/tvid` (tự tải video mới) · `/tvdls` (cả hai) · `/tdlp`
  (tải cả kênh / playlist) · `/tjob` (xem video đang tải) · `/thelp`. Gửi link trơn → video; `mp3 <link>` → âm thanh.
  Lệnh cũ vẫn nhận (không hiện trong menu): `/live` `/video` `/vdlive` `/theodoi` `/watch` `/tatca` `/all` `/trangthai` `/status` `/help`.
- *Cài đặt › Telegram › Tùy chỉnh bot…* (nâng cao, ít dùng): sửa nội dung `/thelp` (`telegramHelp`; trống / giống mặc định =
  mặc định theo ngôn ngữ giao diện; ghi chú bản quyền luôn tự thêm cuối) · bỏ chọn *Tự cài menu lệnh* (`telegramMenu`) nếu tự cài
  lệnh ở @BotFather – app không gọi `setMyCommands` nữa.
- Lưu ý: Telegram bị chặn ở một số nơi (gồm Việt Nam) → cần proxy / VPN; Bot API không gửi được file > 50 MB (chỉ báo đường dẫn).
- Kiểm thử: `tests/e2e.sh` phần 3 chạy `--watch` với máy chủ Bot API giả (`tests/fake_telegram.py`, `TVA_TG_API`).

## 5d. Danh sách mượt & ô giới thiệu tFolderAudit

- Hàng đợi / Kênh: `DoubleBuffered`, chỉ `BeginUpdate` khi số dòng đổi, chỉ ghi ô có giá trị đổi, không đặt lại vùng chọn;
  mỗi nhịp 500 ms chỉ vẽ lại danh sách của thẻ đang mở (`PagesChange` cập nhật khi chuyển thẻ).
- Góc phải thanh trạng thái (sau nút thư mục): `TTvaPromo` (tva_ui) giới thiệu **tFolderAudit** (`TfaUrl` trong tva_brand) – cùng kiểu
  1 dòng với `TPromoSlot` của tFolderAudit (quy ước TS-SKILL): vạch ngăn · logo 16 · tên (t đỏ, còn lại xanh) · " · Dung lượng & phân quyền
  thư mục" chữ mờ · biểu tượng `external-link`; rê chuột nền đậm + gạch chân; gợi ý ghi tên, câu giới thiệu, link. Ổ lưu còn < 10 % hoặc < 2 × `minFreeMB` (ít nhất 2 GB)
  → câu giới thiệu thành "Ổ sắp đầy – tìm thư mục chiếm chỗ" chữ cam. Chuột phải ô → *Ẩn ô giới thiệu app*; chuột phải thanh trạng thái →
  *Hiện ô giới thiệu app tinsoftware* (`showPromo` trong settings.json). Ẩn trên macOS (tFolderAudit chỉ có bản Windows).
- Thanh trạng thái **một dòng** (cao 32, như tFolderAudit): nút Theo dõi · trạng thái … "Ổ lưu: trống …" · thanh · số % (canh giữa theo
  nét chữ thật – `InkRows`) | ô giới thiệu. Nút **Mở thư mục lưu** ở hàng tùy chọn phía trên, ngay bên phải nút đổi thư mục lưu.
- Kênh theo dõi chọn được nhiều dòng (Ctrl / Shift, Ctrl+A) → Xóa / Bật / tắt cùng lúc; phím Delete = Xóa; menu chuột phải
  *Xóa tất cả kênh…* (hỏi lại, nhắc Xuất CSV trước). Vẽ tùy biến luôn đặt màu nền cụ thể (`clWindow` ra màu đen trên Windows).
- **Gợi ý tải từ bảng tạm** (`tva_clipnote`, Cài đặt › Gợi ý tải từ bảng tạm, `clipWatch` mặc định tắt, `clipMax` 1–5, mặc định 3):
  mỗi giây xem bảng tạm (Windows: `GetClipboardSequenceNumber` – chưa đổi thì không đọc); link http(s) mới → thẻ góc dưới phải
  "Link mới trong bảng tạm · <nền tảng>" + TẢI / ×. Không cướp tiêu điểm, không đổi ô Dán link, không tự tải; link có sẵn lúc mở app /
  vừa bật, link đã có trong Hàng đợi, link đã gợi ý thì bỏ qua. TẢI = thêm vào Hàng đợi với tùy chọn đang chọn (không chuyển thẻ).
  Kiểm thử / chụp ảnh: `TVA_CLIP="link1;link2"` giả lập sao chép sau ~3 giây.
- **Dọn dẹp bản cũ** (Cài đặt › Cập nhật): `UpdateLeftovers` / `CleanUpdateLeftovers` (tva_update) – bản *.old, thư mục `.tva-update`,
  gói zip / *.old / *.part còn sót trong `tools/`; tự dọn khi mở app (`CleanupUpdate`), nút dọn ngay + hiện dung lượng.
- Kênh đã tắt (Bật / tắt – `TChannel.Enabled = false`): cả dòng nền xám, chữ mờ nghiêng, tên có ⏸, cột Trạng thái "⏸ ĐÃ TẮT – không
  theo dõi" chữ cam đậm; menu chuột phải đổi chữ theo kênh: *Tắt theo dõi kênh (tạm dừng)* / *Bật theo dõi kênh*.

## 6. Tải lên YouTube

- YouTube Data API v3, **resumable upload** qua `curl` (có sẵn trên Windows 10+ / macOS) – token đưa qua file header
  tạm (không lộ trên dòng lệnh), file tạm xóa ngay.
- Đăng nhập: OAuth 2.0 *Desktop app* + **loopback** `http://127.0.0.1:<cổng ngẫu nhiên>` + PKCE + `state`.
  Phạm vi `youtube.upload` + `youtube` (cần để thêm vào playlist).
- Người dùng **tự tạo OAuth Client** trong Google Cloud của mình (tinsoftware không giữ token / hạn mức của ai).
  Hướng dẫn người dùng: `docs/huong-dan-youtube.md` + hộp thoại *Hướng dẫn* (`ShowYtGuide`, nút mở từng trang Google,
  nhập `client_secret_….json` – `ParseClientJson`). Một khóa → nhiều kênh (mỗi lần *Kết nối tài khoản* thêm 1 kênh, khóa theo ID kênh).
  Refresh token: Windows mã hóa DPAPI (chỉ tài khoản Windows đó giải được); macOS / Linux: file quyền 600.
  *Lộ trình:* macOS Keychain.
- **Giới hạn Google:** project chưa audit → video luôn *riêng tư*; hạn mức riêng *Video Uploads per day* = 100 video / ngày / dự án (Google Cloud › Quotas & System Limits) + 10.000 truy vấn / ngày.
  Lỗi hạn mức → việc vẫn **Xong** (file giữ nguyên), ghi lỗi tải lên để người dùng tải lên lại.

## 7. Pháp lý & đạo đức

- Hiển thị `RightsNote` ở hộp *Giới thiệu*, README, `--help`: chỉ tải / đăng lại nội dung mình sở hữu hoặc được phép.
- Không vượt DRM, không tải nội dung trả phí, không xóa watermark. Quy tắc "Live → YouTube" mặc định **riêng tư**.
- Tự ghi live của người khác rồi đăng công khai có thể vi phạm bản quyền / điều khoản nền tảng → gợi ý dùng cho
  **kênh của chính mình / đối tác có thỏa thuận** (lưu trữ, cắt clip, phát lại).

## 8. Lộ trình

| Ưu tiên | Việc |
|---|---|
| Cao | Chạy thử thật TikTok live trên Windows / macOS; đo tỉ lệ phát hiện live, độ trễ bắt đầu ghi |
| Cao | Ký số exe (SmartScreen) + ký & notarize app macOS |
| Vừa | Thông báo Telegram / email khi kênh lên live, khi lỗi |
| Vừa | Facebook / Instagram live (thử nghiệm – thường cần cookie đăng nhập) |
| Thấp | Ảnh bìa (thumbnail) tự chọn khi tải lên YouTube; tải lên TikTok / Facebook |
| Thấp | Cắt clip highlight theo mốc thời gian; phụ đề tự động |
| Thấp | Bộ xử lý: chèn logo / chữ, khử nhiễu tiếng, chuẩn hóa âm lượng (loudnorm), tăng tốc nén bằng GPU (NVENC / VideoToolbox) |
