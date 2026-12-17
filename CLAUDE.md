# tVideoAuto – quy ước khi phát triển

> Gọi tắt khi trao đổi với AI: **tva**. Giao diện, tài liệu, commit luôn ghi tên thật **tVideoAuto**.
> Thương hiệu & quy tắc chung hệ sinh thái tinsoftware: skill **TS-SKILL** (`.claude/skills/ts-skill/SKILL.md`, bản gốc ở repo
> `tinsoftware/tVietCalendar` – sửa bên đó trước rồi chép sang), tóm tắt `docs/BRAND.md`, `docs/DESIGN.md`.
> Video giới thiệu / ảnh chia sẻ: skill **TS-VIDEO** (`.claude/skills/ts-video/SKILL.md`).
> **Giao diện app PC theo tGKIT** – `docs/tGKIT.md` (bộ giao diện chung mọi app máy tính tinsoftware; bản gốc ở tFolderAudit, sửa ở đó rồi chép y nguyên sang): hộp thoại mới theo mẫu thanh đầu · nội dung cuộn · chân cố định, không ký hiệu ô vuông (`SymFont` / `SafeSym` trong `tva_ui`), thử ở 1400×1000 & 1280×620.

## Ghi nhớ – vai trò của Claude

- Ý tưởng là của người dùng; Claude **tư vấn** để làm đúng chuẩn, đúng thuật ngữ, đề xuất cách tốt hơn khi thấy chưa ổn –
  không làm máy móc. Tham chiếu các tool chuyên nghiệp cùng loại (4K Video Downloader, JDownloader, Stacher, streamlink /
  ytarchive cho ghi live) về bố cục & quy trình.
- Mục tiêu **ra thị trường quốc tế**: mọi chữ hiển thị dịch được (Tiếng Việt + English trước), thuật ngữ theo `docs/thuat-ngu.md`.
- Thương hiệu: chữ **t** đỏ `#F87171` (nền sáng) / vàng `#FDE047` (nền tối) + phần còn lại xanh `#3d9bff`; phông Chakra Petch
  (tiêu đề, nút, số) + Exo 2 (nội dung); biểu tượng Lucide; nút chính viết HOA; màu live `#E11D48`; dữ liệu cá nhân xanh lá
  `#3E8C66`; nhà phát triển "tinsoftware" (https://tinsoftware.net · tinsoftware89@gmail.com).
- Trang giới thiệu chính (tải bản máy tính, Mua Pro): `https://tinsoftware.net/app/tvideoauto`; bản web GĐ2: `https://tvideoauto.tinsoftware.net`
  (+ API `/api/v1`). Tên miền ngắn `V.tinsoftware.net` hiện → trang giới thiệu (`SHORT_PAGES`, Worker tvietcalendar), khi bản web chạy
  chuyển sang `SHORT_DOMAINS` → bản web (`docs/gd2-web.md` mục 0); tFolderAudit: `https://tinsoftware.net/app/tfolderaudit` (`TfaUrl`, link ngắn `F.`).
  Ô giới thiệu app ở thanh trạng thái (`TTvaPromo.AddApp`, xoay vòng 30 giây, không hiện trên macOS): tFolderAudit (`TFA_LOGO_64`) ·
  tNetKit `https://tinsoftware.net/app/tnetkit` (`TnkUrl`, logo `assets/brand/tnk-logo.svg` → `TNK_LOGO_64` trong `gen_assets.py`) · tCleanKit `https://tinsoftware.net/app/tcleankit` (`TckUrl`, logo `assets/brand/tck-logo.svg` – bản gốc tFolderAudit `assets/brand/apps/tcleankit.svg` → `TCK_LOGO_64`).
  Gọi tCleanKit: Cài đặt › Tải xuống › Tự dọn ổ đĩa › **Dọn rác khác…** (`SCleanKitClick` → `--page clean`, không có cap → mở thường).
- **Pháp lý:** app chỉ là công cụ; luôn nhắc người dùng chỉ tải / đăng lại nội dung mình sở hữu hoặc được phép
  (`RightsNote` trong `tva_brand.pas`). Không thêm tính năng vượt DRM, vượt đăng nhập trả phí, hay xóa watermark người khác.
  Không đưa dữ liệu thật của người dùng (tên kênh, cookie, token) vào repo / ảnh chụp – dùng kênh mẫu `tests/demo`.

## Sản phẩm

- **GĐ1 – Bản máy tính** (đang làm – **thử nghiệm**, `docs/gd1-desktop.md`): Windows 10+ / macOS 11+ / Linux, Lazarus / Free Pascal, portable.
  Tải video đa nền tảng qua **yt-dlp + ffmpeg** (app tự tải về `tools/`), **bảng mapping kênh** (CSV nhập / xuất, Nhân bản cấu hình kênh, chống trùng kênh `FindDuplicate` ở mọi chỗ thêm / sửa) + **quy tắc xử lý**
  (thư mục, tên file, đổi MP4, nối live bị ngắt, cắt phần, tải lên YouTube), tự ghi **livestream TikTok**, tự tải video mới,
  hàng đợi + chống tải trùng, chạy nền khay hệ thống, khởi động cùng máy + lịch theo dõi theo thứ / giờ, bản dòng lệnh `--watch` cho máy chủ; **bộ xử lý video** (thẻ *Xử lý video*,
  quy tắc *Xử lý thêm sau khi tải*, `--process`).
- **GĐ2 – Bản web + API** (`docs/gd2-web.md`; bước 1 đã có ở **`web/`**): `tvideoauto.tinsoftware.net` – Cloudflare Worker + D1 + R2 (miễn phí), API cho Phím tắt iOS;
  xử lý bằng chính máy chạy tVideoAuto ("máy nhà", tải file lên R2) – Containers trả phí chỉ cho render; YouTube không xử lý trên
  máy chủ ngoài định dạng YouTube đưa link trực tiếp (không giải mã chữ ký, không giả ứng dụng, không proxy vượt chặn IP).

## Kiến trúc (src/)

| Unit | Vai trò | LCL? |
|---|---|---|
| `tva_brand` | tên, phiên bản, màu, logo SVG, ghi chú pháp lý | không |
| `tva_sys` | `TLineProcess` (chạy & đọc từng dòng, dừng cả cây tiến trình), `DataDir`, `FindTool`, `SafeFileName`, khóa 1 phiên | không |
| `tva_model` | `TChannel` (bảng mapping), `TRule`, `TSettings`, `TStore` (JSON + CSV), `ExpandTpl`; biến ngẫu nhiên `{random1}`… trong `ExpandTpl` (`Settings.RandomVars`, `SetRandomVars` – Store.Load tự nạp; `SetRandomLimit`: miễn phí `FREE_RANDOM_VARS` = 1, Pro không giới hạn – tva.lpr / CLI đặt theo `ProActive` của `tva_license`); `VideoKey` (cùng video dù khác dạng link – `JobMgr.HasUrl` chống trùng theo khoá này), `NormalizeVideoUrl` (fxtwitter / vxtwitter / fixupx → x.com, instagr.am → instagram.com – áp ở `AddUrl`) | không |
| `tva_library` | Thư viện: `TLibScan` (luồng quét nền theo đuôi file `LIB_EXTS`, bỏ thư mục ẩn / hệ thống, không theo symlink), `DefaultLibDirs` (thư mục lưu + Video + Tải về + Màn hình nền), `FoldText` (không dấu, cả NFD), `TrashFile` (Thùng rác: SHFileOperation / Finder / gio), CSV; CLI `--find-videos [<thư mục>] [--csv <file>]`. Kiểu xem thẻ: `TLibThumbs` (luồng ffmpeg → `DataDir/library-thumbs/<FNV của đường dẫn+cỡ+ngày>.png`, 0 byte = không tạo được), nhóm thư mục / ngày; **Đổi tên theo mẫu** `LibTplName` (+ biến Lịch sử, `{random}` cùng hạt giống ở xem trước và lúc đổi) · **Chuyển vào thư mục** – `TLibMover` (luồng nền, `LibMoveFile`: rename / chép + so cỡ + giữ ngày sửa, không ghi đè; `LibSidecars` file đi kèm cùng tên) → `HistRenameFiles` sửa đường dẫn Lịch sử. Giao diện ở `tva_main_lib.inc` (`{$I}` trong tva_main; `TVA_DLG=rename`). Tìm nâng cao → mở tFolderAudit qua tKit Link (`--source-file <csv thư mục quét> --name tVideoAuto`, không có cap → `"<thư mục>" --page types`; chưa cài → hộp thoại cài kèm danh sách tính năng tFA đang có – gồm nhận diện loại thật / video đã đổi đuôi) | không |
| `tva_license` | mã kích hoạt Pro (bản quyền chung tKit): `ProState` / `ProActive` (dùng thử 30 ngày / có mã) – hiện mở biến ngẫu nhiên thứ 2+, Trợ lý AI (MCP). Xác minh qua lõi chung **`tkit_license`** (+ `tkit_ed25519`, `tkit_sha256` – **chép y nguyên** từ tFolderAudit, không sửa ở đây): mã lẻ `TVA-` / `TVA1-` (v:1) **và mã trọn bộ tKit `TKS-` / `TKS1-`** (v:2, `apps:["*"]`, lưu kho chung `tkit.lic` – `KitSuiteSave/Load`, mã máy chung `KitSuiteMachineId`, gỡ = app `tks`); `ProSettingsText` = tình trạng + "Áp dụng cho: …" (TS-SKILL mục bản quyền) | không |
| `tva_mcp` | **Trợ lý AI – máy chủ MCP (PRO)**, theo quy ước chung tNetKit / tFolderAudit: JSON-RPC 2.0 (protocol 2025-06-18 / 03-26 / 2024-11-05), một bộ xử lý `McpHandle(body, transport)` cho stdio `tVideoAuto-cli --mcp` (stdout CHỈ JSON; công cụ cần Hàng đợi `McpNeedsApp` chuyển tới app qua 127.0.0.1, app chưa chạy thì tự mở ở khay `--tray --mcp-serve` / `--watch --mcp-serve`), HTTP 127.0.0.1 và từ xa. Công cụ chỉ đọc: get_status, list_queue, get_job, get_history, list_channels, find_videos, list_options; thao tác (`Settings.McpWrite`, mặc định bật): download, process_video, retry_job, stop_job, watch_channel; `upload_video` (`McpUpload`, mặc định tắt). stop_job / watch_channel / upload_video **luôn 2 bước** (`plan` + `confirm_code`, lần 2 `confirm`), `destructiveHint`; công cụ chưa được phép không có trong tools/list. Kết quả `structuredContent` + text JSON; prompts download_videos / channel_report / queue_check; nhật ký `mcp-log.csv`; mô tả công cụ tiếng Anh. Công cụ mới → `TOOLS` + `CallTool` + `scripts/test_mcp.py` + hướng dẫn mục 18 | không |
| `tva_mcpclients` | **Thêm vào mọi trợ lý AI có trên máy** (skill tkit-link mục 7a – **chép từ tFolderAudit `tfa_mcpclients.pas`**, chỉ đổi tên unit / `tvideoauto` / `.bak-tva-`): tự ghi `mcpServers.tvideoauto` vào cấu hình Claude Desktop (cả bản Store), Claude Code, Cursor, Windsurf, Antigravity, Gemini CLI, VS Code, Cline, Codex, LM Studio – sao lưu, gộp tệp hai khối `{ }`, dời `mcpServers` khỏi `preferences`; trang Cài đặt › Trợ lý AI (MCP) (`SMcpCli`, `McpCliRefresh`); CLI `--mcp-clients` · `--mcp-install <key\|all>` · `--mcp-uninstall <key\|all>` (e2e mục 7, HOME giả) | không |
| `tva_mcpserver` | máy chủ MCP 127.0.0.1 (cổng 47863…47872, `POST /mcp`, Bearer token trong `DataDir/mcp-local.json` chmod 600, chặn Host / Origin lạ, thông báo → 202) trong app / `--watch`; **MCP từ xa** `TMcpRemote` (curl hỏi vòng `TVA_MCP_BASE` mặc định tvideoauto.tinsoftware.net `/api/v1/home/poll` → `McpHandle` → `/api/v1/home/reply`; mã `tva_` + 40 ký tự ngẫu nhiên hệ điều hành, lưu `Settings.McpToken` mã hoá); `StartMcp` / `StopMcp` / `RestartMcp`; Cài đặt › **Trợ lý AI (MCP)** (trang 6, `TVA_SETPAGE=6`); CLI `--mcp-config`, `--mcp-remote-url` | không |
| `tva_proform` | màn hình **Kích hoạt Pro** (`ShowProActivate` – Giới thiệu › Kích hoạt Pro, nút trong hộp Biến ngẫu nhiên; `TVA_DLG=pro`): trạng thái, mã máy, mã ngắn online / mã dài · .lic offline, link trang kích hoạt, gỡ mã; `ApplyProState` đặt lại `SetRandomLimit`; `ProLockedDlg` | có |
| `tva_ytdlp` | dựng tham số yt-dlp, kiểm tra live, lấy video mới, `archive.txt`, cài / cập nhật công cụ | không |
| `tva_ffmpeg` | đo thời lượng, đổi MP4, nối, cắt (đều `-c copy`) | không |
| `tva_proc` | bộ xử lý video: chuỗi `crop=9:16;scale=1080;…` (parse / tóm tắt), chạy một lần ffmpeg, chia phần, nối | không |
| `tva_tiktok` | live TikTok qua API web (`api-live/user/room`, dự phòng `webcast/room/info`) bằng curl: trạng thái, giờ bắt đầu, link FLV | không |
| `tva_polite` | giãn cách yêu cầu / giới hạn mỗi nền tảng, nghỉ lùi dần khi bị 429 / captcha (không né phát hiện) | không |
| `tva_update` | tự cập nhật từ GitHub Releases (`UpdateRepo`), SHA-256, thay file + `--relaunch`; `Notes` = nội dung Release / `notes` (≤ 6000 ký tự) → khung **Có bản mới** (`tva_dialogs.UpdateDialog`: Có gì mới cuộn được, Cập nhật ngay / Để sau, Bỏ qua bản này; `PlainNotes` bỏ ký hiệu markdown; `TVA_DLG=update`) | không |
| `tva_telegram` | bot Telegram (long polling bằng curl): ghép `/start <mã>`, nhận link / lệnh, báo xong / live, gửi file ≤ 50 MB | không |
| `tva_startup` | khởi động cùng máy (Run / LaunchAgent / autostart), tham số `--tray` | không |
| `tva_youtube` | OAuth Desktop (loopback 127.0.0.1 + PKCE – `GoogleSignIn` / `GoogleAccessToken` dùng chung; `TVA_GOOGLE_TOKEN_URL` khi thử), tải lên resumable qua curl, DPAPI; lỗi `quotaExceeded` / `uploadLimitExceeded` → `QuotaErr` | không |
| `tva_ytquota` | **đếm lượt tải lên YouTube & hạn mức theo khoá Google** (Client ID + Secret = một dự án; đặt lại 0h giờ Thái Bình Dương – `YtqPtDay`): nhật ký `DataDir/yt-uploads.csv` + bộ đếm dùng chung `POST <TVA_YTQ_BASE>/api/v1/ytq` (Bearer = SHA-256 "client_id\|client_secret", `Settings.YtQuotaSync`) – nhiều máy cùng khoá ra một tổng; `YtqCanUpload` chặn chỉ khi Google đã báo hết (tới giờ đặt lại), `YtqWarning` cảnh báo (còn ≤ 10%) theo `Settings.YtDailyMax` (= "Video Uploads per day" của dự án ở Google Cloud › Quotas, mặc định 100; giá trị cũ 6 tự đổi 100); `YtqRetryTime` = giờ đặt lại + 10 phút; giao diện: `YtqCached` + `YtqRefreshAsync` (luồng nền) → bảng tài khoản ở Cài đặt › Tải lên & đăng (`ShowYtq`) | không |
| `tva_gcquota` | **hạn mức YouTube THẬT** từ Google Cloud (đúng số trang Quotas & System Limits): đăng nhập thêm tài khoản quản lý dự án (`GoogleSignIn` của tva_youtube, quyền `monitoring.read openid email`, lưu `DataDir/gcloud-quota.json`), Cloud Monitoring API `timeSeries.list` – `quota/rate/net_usage` cộng từ 0h PT (REDUCE_SUM theo `quota_metric`) + `quota/limit` (`limit_name` …PerDay…); metric chứa "upload" = Video Uploads, `…/default` = Queries; số dự án = phần đầu Client ID. `tva_ytquota.ApplyG` gắn vào `TYtqState.G` (đọc lại mỗi 5 phút): Max = Video Uploads per day, Total ≥ số Google. CLI `--yt-quota`; thử `TVA_GMON_BASE` + `TVA_GOOGLE_TOKEN_URL` (`tests/fake_gcloud.py`, e2e mục 6) | không |
| `tva_uploaders` | đăng lên Vimeo (tus) / Dailymotion (private API key – thử nghiệm) / PeerTube / kênh Telegram / Facebook Page (Graph API, video theo phần + Reels; `TVA_FB_API`) / **Instagram Reels** (Graph API qua Page nối tài khoản Business: vùng chứa REELS resumable → `rupload` → chờ FINISHED → `media_publish`; luôn Công khai) / **TikTok** (Content Posting API: OAuth loopback cổng cố định `TIKTOK_PORT` 47890 + PKCE hex – `tva_youtube.OAuthLoopback`, Secret = `key\|secret\|refresh`, mã làm mới lưu lại mỗi lần đăng; Extra `inbox` = Hộp thư (nháp) / `direct` = Đăng thẳng – `creator_info` không cho PUBLIC thì SELF_ONLY; `TVA_TIKTOK_API`, `TVA_TIKTOK_CODE` khi thử) qua curl; chép lên Google Drive / OneDrive / Dropbox / FTP / SFTP bằng rclone (tự tải về tools/, cấu hình remote mã hóa trong tài khoản, giả lập `TVA_RCLONE=tests/fake_rclone.py`); tài khoản `DataDir/upload-accounts/*.json` (mã bí mật `Protect`), quy tắc chọn ở `TRule.Dests`; Lịch sử lưu `links` ("Tên\|link" mỗi dòng). Kiểm thử: `tests/fake_upload.py` + `tests/uptest.lpr` (e2e mục 5), `TVA_VIMEO_API` / `TVA_DM_API` / `TVA_TG_API` | không |
| `tva_jobs` | `TJobMgr` (hàng đợi, khóa, `Version`) + `TJobThread` (tải / ghi live / xử lý / tải lên); hết hạn mức YouTube (`YtUploadQuotaHit`) → `QuotaHold`: giữ file (không xoá khi chưa lên đủ nơi), sự kiện '⏸' (bóng tray luôn hiện), ghi lịch "retry" vào lịch sử; **nội dung đăng chốt một lần** (`TJob.PostTitle/PostDesc/PostTags` + `THistItem.Post*` – mẫu quy tắc điền biến, cả `{random…}`, lúc bắt đầu đăng; `AddUpload` đăng tiếp lần trước dùng lại, không bốc lại; tiêu đề thật từng nơi `UpPostedTitle` / `CleanTitle` hiện ở thông báo); `QueueDueUploads` (timer GUI 5 phút / `--watch`) tự xếp lại chỉ các nơi còn thiếu | không |
| `tva_dupcheck` | **Kiểm tra trùng nội dung** (dấu vân tay video): ffmpeg lấy 16 khung đều nhau → dHash 64 bit/khung; so tập khung (Hamming ≤ 10, ≥ 80% khung khớp) với `DataDir/posted-fingerprints.jsonl` theo nơi đăng (`yt:<kênh>` / `up:<tài khoản>`) – nhận ra bản cắt bớt / đổi độ phân giải. `TRule.NoDupPost` (mặc định bật), bỏ qua một lần: `TJob.AllowDup` (Lịch sử › Tải lên / đăng › "Vẫn đăng dù trùng nội dung", CLI `--allow-dup`); không áp cho nơi chỉ chép file (`FpDestChecks`). Trùng → giữ file, sự kiện ⚠, không hẹn đăng lại; `TRule.DupTrash` – bản ghi live trùng ở mọi nơi đăng → Thùng rác (`TrashFile` + `LibSidecars`; thử `TVA_TEST_DUPTRASH=1` cho cả `--upload`) (e2e mục 5c) | không |
| `tva_ytstats` | **Lượt xem sau khi đăng**: Lịch sử `yt` {at, acc, d1, d7} (giờ công khai + tài khoản – `HistSetYt` lúc đăng); 24 giờ / 7 ngày sau hỏi `videos.list?part=statistics` (≤ 50 id / lần, `TVA_YT_API` khi thử), lỡ mốc (> 48 giờ / > 10 ngày) → -2; GUI `YtViewsCheckAsync` mỗi 30 phút, `--watch` mỗi 5 phút, CLI `--yt-views`; `Settings.TrackViews`. `RandomValueStats` / `IsPoorValue` – hiệu quả từng giá trị biến ngẫu nhiên (hộp Biến ngẫu nhiên: số trung bình + "Bỏ giá trị kém") (e2e mục 6b) | không |
| `tva_subs` | **Phụ đề tự động + Chương tự động**: whisper.cpp ngoại tuyến (`WhisperExe`: `TVA_WHISPER` → tools/whisper → PATH `whisper-cli`; Windows tự tải `whisper-bin-x64.zip`, macOS `brew install whisper-cpp`), mô hình ggml `DataDir/models` (base / small / turbo – `Settings.SubModel`, `SubLang`; Cài đặt › Công cụ); `Transcribe` → `<tên>.<ngôn ngữ>.srt`; bước xử lý `subs=srt\|burn` (`tva_proc.ProcessOne` chạy sau các bước khác); `MakeChapters` → biến `{chapters}` (luật YouTube: 00:00, ≥ 3 chương, ≥ 10 giây – không đạt thì trống; `TJobThread.PrepSubs`); `TRule.UploadSubs` → `tva_youtube.YtUploadCaption` (captions.insert, quyền youtube.force-ssl – tài khoản cũ phải kết nối lại). Thử: `tests/fake_whisper.py`, `tests/subtest.lpr` (e2e mục 6c) | không |
| `tva_postsched` | **Lịch đăng**: `TRule.PostEvery` (giờ, 0 = tắt) / `PostFrom` / `PostTo` (HH:MM) → `NextPostSlot` (lưới từ PostFrom mỗi N giờ tới PostTo, ≥ bây giờ + 10 phút, ≥ khung cuối đã giao + N giờ – đọc Lịch sử `sched`); YouTube đăng ngay ở Riêng tư + `publishAt` = khung giờ (> 15 phút), nơi khác hoãn (`TJobThread.FDeferred`) → `HistSetRetry(khung giờ)` → `QueueDueUploads` đăng khi tới giờ (sự kiện "Tới giờ đăng theo lịch"); `SchedList` cho thẻ **Lịch đăng** (thẻ 6, sau Xử lý video – `TsSched`: Đăng ngay / Bỏ khỏi lịch; số chờ đăng trên thẻ). **Giờ đăng tốt nhất**: `BestTimes` (Lịch sử `yt` d1 so trung vị từng kênh, chặn 5× → hiệu ứng giờ làm mượt ±2 giờ × hiệu ứng thứ, co về 1; ≥ `BEST_MIN_VIDEOS` = 20) → bản đồ giờ × thứ dưới danh sách thẻ Lịch đăng (`BestPaint`, màu xanh lá dữ liệu cá nhân, chọn kênh); `TRule.PostBest` → `BestSlotMinutes` + `NextPostSlotEx` (`tva_jobs.RuleSlot`). File chưa có trong Lịch sử (Thư viện, `--upload`) → `RunUpload` ghi một dòng Lịch sử trước (e2e mục 5d) | không |
| `tva_thumb` | **Ảnh bìa tự động**: `ThumbBestTime` (16 mốc đều + 4 khoảnh khắc `HlMeasure` có điểm cộng; ảnh xám 160×90 → độ nét × tương phản × độ sáng, loại khung đen / trắng / một màu) → `ThumbRender` (1280×720 JPG, nền chính nó làm mờ, `drawtext` phông Exo 2 Bold từ `AssetFile` – CLI không có thì fontconfig, `WrapThumbText` ≤ 3 dòng); `TRule.AutoThumb` / `ThumbText` ({title}) → `tva_youtube.YtSetThumbnail` (thumbnails.set, 50 đơn vị) sau khi đăng; CLI `--thumb <file> [--text] [--out]` (e2e mục 6c) | không |
| `tva_cleanup` | **Tự dọn ổ đĩa** (Cài đặt › Tải xuống › Tự dọn ổ đĩa; bấm thanh Ổ lưu → `UsageClick`): `CleanPlan` chỉ video đã đăng (Upload / Links) trong `OutputDir`, không retry / không khung Lịch đăng sắp tới; quá `CleanDays` ngày hoặc ổ < `CleanFreeGB` (cũ nhất trước, ≥ 1 ngày) → `CleanRun`: Thùng rác (`TrashFile`) / xóa hẳn / chép lên tài khoản rclone (`CleanArchive`, `UpUpload`) rồi xóa; file đi kèm (`LibSidecars`) đi theo; nhật ký `cleanup-log.csv`; `TCleanThread` (GUI 2 phút sau khi mở rồi mỗi 6 giờ, `--watch` như vậy), CLI `--cleanup [--dry-run]` (e2e mục 6e) | không |
| `tva_highlight` | **Cắt clip nổi bật**: `HlMeasure` (ffmpeg: RMS mỗi giây – `astats` 8 kHz; chuyển cảnh `-skip_frame nokey` + `select=gt(scene,0.3)`) → điểm từng giây (so trung vị + bùng lên so với 10 giây trước + chuyển cảnh) → `HlPick` (cửa sổ ClipSec cao nhất, không chồng, khoảnh khắc ở ~60% clip, Score 0–100) ; bước xử lý `highlights=NxS` (`tva_proc.ProcessOne` → mỗi đoạn chạy các bước còn lại kèm `trim`, ra `… - clip N`); quy tắc `Highlights` / `HlSec` / `HlVertical` → `TJobThread.MakeLiveHighlights` sau khi ghi live; CLI `--highlights <file> [--count] [--sec]` (e2e mục 6d) | không |
| `tva_hldlg` | hộp thoại **Cắt clip nổi bật** (Lịch sử › nút *Clip nổi bật* / chuột phải, Thư viện › chuột phải, nút nhỏ `raHighlight` trên thẻ live xong ở Hàng đợi; `TVA_DLG=highlights` + `TVA_HL_FILE=<video>`): 2 chế độ – *Clip nổi bật (tự tìm)* (phân tích nền, đổi số clip / độ dài chọn lại ngay) · *Chia phần (tự chọn)* (điểm cắt, chia đều; `TVA_HL_MODE=1`); trình sửa chung: khung hình lớn tại vị trí đang xem (`TFrameThread` → `GrabFrame`), `TSegBar` (đường sôi động, kéo mép đoạn, tua), đoạn có ô tích, Phát từ đây / Phát đoạn (`tva_proc.PlayAt`: ffplay → mpv → VLC, không có → ứng dụng mặc định; Windows tải kèm `ffplay.exe`), phím ← → Space I O S, *Xử lý thêm mỗi đoạn* (Dọc 9:16 / bộ xử lý đã lưu); Xuất → `AddProcess(…, AOutName, AUpRule)` (Xuất & đăng: `TJob.UpRule` – xong thì `AddUpload`) | có |
| `tva_monitor` | luồng theo dõi kênh (live + video mới), tối đa 4 kiểm tra song song | không |
| `tva_history` | `history.jsonl` (+ đối tượng `retry` {at, rule, dests} – `HistSetRetry`; `post` {title, desc, tags} – nội dung đăng đã chốt, `HistSetPost`; `yt` {at, acc, d1, d7} – `HistSetYt` / `HistSetViews`; `sched` {at, rule} – khung giờ Lịch đăng, `HistSetSched`; sửa chung `HistEdit`) | không |
| `tva_cli` | bản dòng lệnh (`--upload <file> --rule <tên> [--allow-dup]`, `--yt-views`, `--highlights <file>`, `--thumb <file>`, `--cleanup [--dry-run]`, `--capabilities`, `--find-app tfa\|tnk\|tva` – mã thoát 0 có · 1 chưa có · 2 sai tên) | không |
| `tkit_link` | **tKit Link** – các app máy tính tinsoftware tự tìm nhau (ghi danh `HKCU\Software\tinsoftware\Apps\<Tên>` / `~/.config/tinsoftware/apps.ini`, `KitFind` thủ công → ghi danh → cạnh nhau → nơi cài → chỗ quen, `KitHasCap`, `KitLaunch`, `KitInstall` từ GitHub Release + SHA-256; thử `TKIT_APPS_INI`). **Chép y nguyên** từ tFolderAudit (bản gốc) cùng skill `.claude/skills/tkit-link` – không sửa ở đây | không |
| `tva_kitlink` | phần tVA của tKit Link: `KitLinkInit` (curl tải, SHA-256, dịch, ghi danh `TVA_CAPS` – thêm tham số CLI mới cho app khác gọi thì thêm ở đây + bảng hợp đồng trong skill bản gốc), `KitOpenApp` / `KitInstallDialog` / `KitChooseExe`; trang Cài đặt › **Ứng dụng liên kết** (trang 7) dựng theo skill tkit-link mục 6a – mọi chữ & biểu tượng lấy từ `tkit_link` (`KitLinkTitle`, `KitLinkIntro`, `KitAppDesc`, `KitStatusText`, `KitActionCaption`), giống hệt tFolderAudit / tNetKit | có (tắt khi `TVA_CONSOLE`) |
| `tva_joblist` | danh sách hàng đợi kiểu thẻ (`TJobList`: ảnh bìa, thanh tiến độ, dòng lỗi, nút chính bên phải + hàng nút nhỏ dưới thanh tiến độ theo trạng thái – `MiniActs`) | có |
| `tva_combo` | ô chọn xổ xuống tự vẽ `TTvaCombo` (thay `TComboBox` – giống nhau mọi hệ điều hành; `csDropDown` = ô gõ được) | có |
| `tva_field` | ô nhập đồng bộ: `TEdit` / `TMemo` lớp chèn (khung bo tròn), `TTvaSpin` (ô số − +), `TTabBar` (hàng thẻ trang), `TCheckBox` tự vẽ, `WrapBox` (khung bảng + `TTableHead` tiêu đề cột) | có |
| `tva_menu` | menu bật lên tự vẽ `TTvaPopup` (thay menu hệ điều hành: nền trắng, chữ cỡ giao diện, biểu tượng Lucide, ✓) | có |
| `tva_pagesrc` | tìm video trong mã nguồn trang đã lưu / outerHTML (Facebook: bình luận, story, bài nhóm) – `FindVideos`, `FoundUrl`; CLI `--scan-html <file> [--best] [--download]`; mẫu tổng hợp `tests/fb-sample.html` (không commit HTML thật – chứa mã phiên) | không |
| `tva_browser` | Trình duyệt trong app (chỉ Windows – WebView2 qua `third_party/webview4delphi`, ghim, MIT): đăng nhập, ghi cookie `AppCookiesFile` cho yt-dlp (`CookiesBrowser = 'app'`), *Tìm video trên trang* (outerHTML + phản hồi GraphQL), tự cài WebView2 Runtime rồi mở lại app; `NetscapeCookies` | có |
| `tva_clipnote` | gợi ý tải từ bảng tạm: thẻ nổi góc dưới phải (`TClipNotes`, tối đa `clipMax` – mặc định 5), `LinksInText`; chỉ link nền tảng video (`ClipSite` – bảng `CLIP_SITES`), thẻ tự ẩn khi link đã vào Hàng đợi / có trong Lịch sử (`Prune` + `ClipIsDone`, so theo `VideoKey`) hoặc sau `CLIP_TTL_MIN` (60 phút); link rút gọn chung (`IsShortLink` – bit.ly, t.co…) mở bằng `TExpandThread` (curl đọc từng bước chuyển hướng, không theo -L) rồi mới gợi ý, link chia sẻ của nền tảng (`NeedsExpand`) mở để biết link thật (`SetAlt`); giả lập `TVA_CLIP="link1;link2"` | có |
| `tva_procview` | *Xem trước kết quả* ở thẻ Xử lý video (`TProcPreview`: ảnh GỐC/KẾT QUẢ, dòng thời gian, ghi chú từ `PlanProcess`); giả lập `TVA_PROC="chuỗi|file|giây"` (kèm `TVA_TAB=5`); CLI `--process … --dry-run` | có |
| `tva_guide` | *Hướng dẫn* nhúng trong exe (`assets/tva_guide.res`): `GuideDoc` (bản khối GDOC_VI / GDOC_EN / GDOC_YT cho cửa sổ tự vẽ), `GuideFile` (giải nén trang HTML GUIDE_* + phông ra `AssetDir` – nút *Mở trong trình duyệt (in)*) | không |
| `tva_guideform` | cửa sổ *Hướng dẫn* tự vẽ kiểu tFolderAudit (`ShowGuide(gkUser / gkYouTube, mục)`): mục lục, tìm không dấu (Enter / F3), khối lệnh có nút Sao chép, link bấm được, ngôn ngữ hướng dẫn; **F1** ở cửa sổ chính mở mục của thẻ đang xem; `TVA_DLG=guide` (+ `TVA_GUIDE=<số mục>` / `yt`, `TVA_GUIDE_FIND=<chữ>`) | có |
| `tva_subnav` | cột trái / thanh thẻ con (`TTvaSubNav`, dọc = thẻ Cài đặt) – bản chép `tfa_subnav` | có |
| `tva_pagedlg` | hộp thoại *Tìm video trong mã nguồn trang* (nút `file-code` cạnh Dán link; Dán link tự nhận HTML; kéo thả .html) | có |
| `tva_ui`, `tva_dialogs`, `tva_main` | giao diện | có |

- Luồng nền **không gọi ngược** vào giao diện: giao diện hỏi `JobMgr.Version` mỗi 500 ms rồi vẽ lại. Thứ tự khóa: `Store` → `JobMgr`.
- Không giữ khóa trong lúc chờ mạng / tiến trình con.

## Bản web (`web/`)

- Cloudflare Worker **`tvideoauto`** (JS thuần, không bước build). `web/src/worker.js`: định tuyến, API `/api/v1/resolve` · `/api/v1/file` ·
  `/api/v1/status`, `/privacy` `/terms` → trang của tinsoftware.net, `/sitemap.xml`; **bảng nền tảng `P`** (mỗi mục: `parse` → `{id}|{short}|{other}`,
  `expand` link rút gọn / chia sẻ, `info` → `files[]`, `allowed` – danh sách máy chủ file chống SSRF, `id` – mẫu id cho `/api/v1/file?p=&id=&i=&l=`).
  Thêm nền tảng = thêm một mục `P` + một mục `PLATS` trong `page.js` + máy chủ giả trong kiểm thử. Chỉ nhận nền tảng có **sẵn file MP4 liền tiếng công khai**
  (không ghép / render, không đăng nhập):
  `tiktok.js` (`__UNIVERSAL_DATA_FOR_REHYDRATION__`, chỉ `downloadAddr` – giữ watermark), `x.js` (`cdn.syndication.twimg.com/tweet-result`),
  `fb.js` (trang `/watch/?v=`, `browser_native_hd_url`… quanh `"videoId":"<id>"`; link Chia sẻ `/share/v/` · `/share/r/` · fb.watch → theo chuyển hướng, bị đưa sang `/login/?next=` thì lấy số video trong `next`, trả trang thì đọc og:url / al:android:url; không thấy link quanh id → quét cả trang bằng `scanFb` (cả `progressive_urls` kiểu mới) → khung nhúng công khai `/plugins/video.php`; vẫn không có → `fbnourl` (log đếm khoá trên trang); bắt đăng nhập → `fblogin`), `meta.js` (Instagram `/p/<mã>/embed/captioned/`,
  Threads `/@tên/post/<mã>/embed` – trang nhúng công khai; `flat()` gỡ chuỗi JSON thoát lồng nhau), `more.js` (Pinterest trang pin – MP4 `v1.pinimg.com`,
  Telegram kênh công khai `t.me/<kênh>/<số>?embed=1`, Streamable `api.streamable.com/videos/`, Imgur `i.imgur.com/<id>.mp4`), `yt.js` (YouTube: trang `/watch` bằng UA thật →
  `ytInitialPlayerResponse`, **chỉ định dạng có `url` trực tiếp** – MP4 liền tiếng (thường 360p) + âm thanh M4A; không giải mã `signatureCipher`, không giả
  ứng dụng YouTube, không proxy; YouTube không cho thì còn ảnh bìa `i.ytimg.com` maxres → sd → hq, `note` = `ythd` / `ytnovid` / `ytlive`; Full HD / 4K cần ghép → bản máy tính).
  `files[]` có `kind` video / audio / image (+ `ext`, `q`, `hd`): `info()` trong worker tự thêm ảnh bìa (`it.cover`) cho mọi nền tảng, máy chủ ảnh kiểm bằng
  `P[p].img` (mặc định `allowed`); âm thanh: TikTok `music.playUrl` (MP3), Facebook bản `audio/mp4` trong `dash_manifest` (`findFbAudio`), YouTube M4A + WebM.
  **Mọi bản chất lượng, cao nhất trước:** file video có `part` (video thứ mấy trong bài – các bản kích thước của cùng video chung `part`, module tự xếp cao → thấp),
  `q` (720p / HD / 130 kbps…), `size` (byte, nếu biết): X mọi biến thể MP4 (`/vid/WxH/`), YouTube mọi định dạng có `url` trực tiếp (MP4 liền tiếng + M4A / WebM),
  Facebook HD + SD, Pinterest, Streamable `mp4` + `mp4-mobile`, Threads `video_versions`; TikTok vẫn chỉ `downloadAddr`. Giao diện: bản đầu mỗi `part` nút chính, còn lại nút phụ;
  tên file thêm `-<part>` khi bài nhiều video, `-<q>` khi có nhiều bản cùng đuôi.
  **Nhãn chất lượng phải đúng:** nền tảng không ghi rõ độ phân giải (Facebook "hd"/"sd", Instagram, Threads, Telegram…) → `realQuality` (worker) đọc 256 KB đầu file
  (`probe.js` – hộp `tkhd`), `q` = cạnh ngắn + `p`, HD chỉ khi ≥ 720; không đo được thì bỏ nhãn HD/SD. Chỉ ở `resolve` (không ở `/api/v1/file`), giữ `f.index`.
- **Facebook riêng tư / nhóm / bình luận / story** (mục `#private` chỉ ở `/facebook`): trang tạo link `view-source:<link bài>` để người dùng tự mở trên trình duyệt
  đang đăng nhập, chép mã nguồn dán về → `scan.js` `scanFb` (bản JS của `tva_pagesrc.pas`) chạy **trên trình duyệt** (nhúng bằng `scanFb.toString()`, hàm phải tự chứa);
  mã nguồn có mã phiên đăng nhập → **không bao giờ gửi lên máy chủ**, quét xong xoá khỏi ô. Kết quả là link fbcdn mở thẳng (HD / SD / Chép link); chỉ có mã video → THỬ TẢI qua `/watch/?v=`.
- `page.js`: trang `/` · `/en` + **trang riêng từng nền tảng** `/<slug>` · `/en/<slug>` (`PLATS`: tên, cách lấy link, ghi chú – vi / en) cho SEO: title / description
  riêng, canonical + hreflang vi / en / x-default, og (ảnh `public/og.png` 1200×630), JSON-LD WebApplication + FAQPage (+ BreadcrumbList), mục *Nền tảng hỗ trợ*,
  *Câu hỏi thường gặp* (`T.faq`, trang riêng thêm câu "Cách lấy link …"). Slug mới phải thêm vào `run_worker_first` trong `wrangler.jsonc`.
  H1 & title theo chuẩn `tVideoAuto • <chức năng>`. Dán link tự nhận nền tảng (`PLATS[].re` + `DESK_RE`) và tự lấy thông tin; bài nhiều video → nhiều nút. Lỗi khi mở file bằng trình duyệt → 302 về trang
  `?e=<mã>` (không trả JSON – trình duyệt sẽ lưu thành file). Lỗi ghi `console.log` (Cloudflare › Workers › tvideoauto › Logs). `icons.js` (Lucide),
  phông `web/public/fonts` chép từ tinsoftware.net.
- **Quản trị** (tVietCalendar › Quản trị › tVideoAuto › Thiết lập – `cfg.sites.tva`): `basic.js` đọc `GET https://tvietcalendar.tinsoftware.net/api/site?id=tva`
  (`{ basic }`, nhớ 60 s; `env.TVA_SITE_API` thay địa chỉ, mặc định chỉ gọi khi có `env.ASSETS`; lỗi → trang giữ nguyên) rồi áp: `/ads.txt` (trống → 404),
  `/robots.txt` (Worker dựng – không còn file tĩnh; noindex / Disallow thêm), `/sitemap.xml` (smOff / smAdd), mọi trang HTML: noindex, từ khoá, ảnh chia sẻ, mã chèn
  head / body / chân trang (CSP tự mở host trong mã chèn – `cspWith`, AdSense thêm các host Google), tiêu đề & mô tả SEO chỉ ở trang chủ `/`. **Khu vực chèn** (như bản web tFolderAudit): API trả thêm `zones` { top, mid, foot, css, js } đã dựng → `zonesWith` thay dấu `<!--z:top-->` (dưới phần giới thiệu) · `<!--z:mid-->` (dưới ô dán link, trên Nền tảng hỗ trợ) · `<!--z:foot-->` (trước chân trang) trong `page.js`, mọi trang (cả `/en`, trang từng nền tảng). Chép theo tinsoftware.net `src/basic.js`.
- **Link chia sẻ / rút gọn:** `short.js` – link rút gọn chung (`SHORT_HOSTS`: bit.ly, t.co, tinyurl…) → `unshorten` đọc chuyển hướng (cả meta refresh), chỉ đi tiếp khi
  đích vẫn là dịch vụ rút gọn (không gọi tới trang đích – chống SSRF) rồi nhận dạng lại trong `target()` (`env.TVA_SHORT_BASE` khi kiểm thử); trang tự lấy thông tin cả với link rút gọn.
  Từng nền tảng: TikTok `vt.` / `vm.` / `tiktok.com/t/…`, Facebook `fb.watch` + `/share/v|r|p/`, Instagram `/share/…` (`expandIg`) + `instagr.am`, X + fxtwitter / vxtwitter / fixupx / fixvx,
  Pinterest `pin.it`, YouTube `youtu.be` / shorts / live. Kiểm thử `test/short.test.js`.
- Triển khai: Cloudflare Workers Builds nối repo, thư mục gốc `web/`, lệnh `npx wrangler deploy` – đẩy lên main là tự lên.
- Gọi ra ngoài bằng UA thật `tVideoAuto-web/1.0` (không giả trình duyệt); không lưu link / file. `env.RL` (Rate Limiting) dùng nếu có.
- **Bộ đếm tải lên YouTube dùng chung** (`src/ytq.js`): `POST /api/v1/ytq` (Bearer = SHA-256 hex của khoá Google, không nhận khoá thật) → Durable Object `YtQuota` (binding `YT_QUOTA`, migration v2, lưu bền 8 ngày): `ev` ok / quota / limit + kênh + máy → tổng ngày giờ PT, theo kênh / máy, `quota` (đã hết), `resetAt`. Kiểm thử `test/ytq.test.js` (`YTQ_NOW`).
- **MCP từ xa** (`src/mcp.js`): `POST /mcp` (Bearer `tva_…`) hoặc `/mcp/<tva_…>` → Durable Object `McpRelay` (binding `MCP_RELAY`, phòng = SHA-256 của mã, chỉ bộ nhớ) ← máy nhà hỏi vòng `/api/v1/home/poll` + `/api/v1/home/reply`; máy nhà chưa kết nối → lỗi JSON-RPC -32000; không SSE, CORS mở (xác thực bằng token). Kiểm thử `test/mcp.test.js` (`TVA_MCP_POLL_MS`, `TVA_MCP_CALL_MS`).
- Kiểm thử: `cd web && node --test test/*.test.js` (máy chủ giả cho mọi nền tảng qua `env.TVA_<NỀN TẢNG>_BASE` – TIKTOK, X, FB, YT, YTIMG, YTV, IG, TH, PIN, TG, SA, IM; quản trị: `test/basic.test.js`, `TVA_SITE_API`); CI chạy ở job Linux.

## Quy ước mã

- Giao diện dựng bằng code (không .lfm); DPI: `S()`; màu / phông / biểu tượng: `src/tva_ui.pas`, hằng thương hiệu `src/tva_brand.pas`.
- Biểu tượng Lucide đóng gói trong `assets/tva_assets.res` – **dùng biểu tượng mới phải thêm tên vào `ICONS`
  trong `scripts/gen_assets.py` rồi chạy `scripts/build-assets.sh`** (commit cả `.res`).
- Lõi không phụ thuộc LCL để `tVideoAuto-cli` build bằng `fpc` thường. Biến cục bộ không đặt tên `s`/`Icon`/`Hint`/`Text`/`Monitor`
  trong form (trùng `S()` / thuộc tính TForm).
- **i18n:** chuỗi hiển thị viết tiếng Việt trong `_('…')`; sửa xong chạy `python3 scripts/i18n.py` rồi **dịch mục mới trong
  `lang/en.po`** theo `docs/thuat-ngu.md` (commit `.pot`, `.po`, `src/tva_lang_data.inc`; script quét cả `src/*.inc`, VD `tva_main_lib.inc`). Chuỗi kỹ thuật không dịch: thêm
  `{noi18n}` cuối dòng. CI chạy `scripts/i18n.py --check`.
- Tùy chọn tải của một việc nằm trong `TJob.Opts` (chụp lúc thêm) – tham số yt-dlp mới về định dạng: thêm vào `TDlOpts` +
  `TProfile` (JSON) + hộp sửa hồ sơ, không đọc `Store.Settings` trong luồng tải.
- Thêm trường vào kênh / quy tắc / cài đặt: sửa `Create`, `Assign`, `LoadJson`, `SaveJson` (+ cột CSV nếu là kênh), hộp thoại
  `tva_dialogs.pas`, cờ CLI nếu cần.
- `TJob.Error` giữ lỗi **gốc** (tiếng Anh của yt-dlp – `tva_polite` dò 429 / captcha trên đó); chỉ dịch khi hiển thị bằng
  `FriendlyErr` (`tva_ytdlp`; giao diện `en` trả nguyên văn). Mẫu lỗi mới: thêm nhánh trong `FriendlyErr`.
- Tham số yt-dlp mới: chỉ thêm trong `tva_ytdlp.pas` (một chỗ), giữ `--print after_move:[tvajson]…` và `--progress-template`.

## Kiểm tra

- Linux: `lazbuild --ws=gtk2 tva.lpi`; dòng lệnh `fpc -O2 -dTVA_CONSOLE -Fusrc -FUlib/cli -FEbin tvacli.lpr`.
- **Mã chỉ-Windows** (`{$IFDEF MSWINDOWS}`, VD `tva_browser`): kiểm tra biên dịch bằng `bash scripts/cross-win64.sh` (biên dịch chéo
  `bin/tVideoAuto.exe` trên Linux, lần đầu ~5 phút; không chạy thử được – không có Windows). `third_party/` không sửa tay.
- **Chạy thử trọn quy trình** (máy chủ video + live HLS giả, không cần mạng): `bash tests/e2e.sh` (~2 phút).
- Ảnh giao diện: `TVA_DATA=tests/demo TVA_TAB=0..7 xvfb-run ./bin/tVideoAuto` (0 Hàng đợi · 1 Lịch sử · 2 Thư viện · 3 Kênh theo dõi · 4 Quy tắc · 5 Xử lý video · 6 Lịch đăng · 7 Cài đặt – theo quy trình tải → đăng; F1 `TabSec` theo thứ tự này).
- Hộp thoại khi chụp ảnh / kiểm thử: `TVA_DLG=opts` (Tùy chọn tải) · `channel` (Thêm kênh) · `watch` (chọn hết Lịch sử → Theo dõi kênh) · `queue` (hàng đợi mẫu + menu chuột phải; kiểu xem theo `queueMode` trong settings.json: 0 thẻ · 1 bảng rút gọn · 2 bảng chi tiết; `TVA_QMENU=0` bỏ menu) · `ytguide` (Hướng dẫn kết nối YouTube) · `rule` (sửa quy tắc đầu tiên – nút chèn biến + ví dụ) · `random` (Quy tắc › Biến ngẫu nhiên) · `pro` (Kích hoạt Pro) · `rename` (Thư viện › chọn hết › Đổi tên theo mẫu – chờ quét xong) · `profiles` (Quản lý hồ sơ tải) · `combo` (mở danh sách ô Chất lượng) · `tghelp` (Tùy chỉnh bot Telegram – nội dung /thelp, menu lệnh) · `about` (Giới thiệu – Kiểm tra bản mới, phím tắt) · `guide` (cửa sổ Hướng dẫn – `TVA_GUIDE=4` mở mục 4, `TVA_GUIDE=yt`, `TVA_GUIDE_FIND=chữ`) · `highlights` (Cắt clip nổi bật – `TVA_HL_FILE=<video>`, `TVA_HL_MODE=1` chế độ Chia phần).
- Icon exe: Lazarus lấy `tva.ico` cạnh `tva.lpi` (sinh từ logo bởi `scripts/gen_assets.py`, cùng `assets/brand/tva.icns` cho .app).
- Thanh đầu đồng bộ tFolderAudit: nút `bkGhost` chỉ biểu tượng (`IconOnly`, tên ở `Hint`) – Ngôn ngữ (VI / EN) · Cỡ chữ · Hướng dẫn ·
  Giới thiệu (có *Kiểm tra bản mới*) · Cài đặt (Ctrl+,, ngoài cùng bên phải – tGKIT mục 5); nút cập nhật (`BtnUpd`, cam) chỉ hiện khi có bản mới.
- Ô chọn: luôn dùng `TTvaCombo` (`tva_combo`), không dùng `TComboBox` của LCL; độ rộng vừa chữ: `IdealWidth`.
- Ô nhập: unit giao diện dùng `tva_field` **sau** `StdCtrls` → `TEdit` / `TMemo` tự có khung; `Left/Top/Width/Height` là phần chữ bên
  trong – đặt nút cạnh ô theo `OuterRect`. Ô số dùng `TTvaSpin` (không dùng `TSpinEdit`). Cỡ chữ: `FS(pt)` đã cộng 1.
  `TCheckBox` là ô tự vẽ của `tva_field` (chỉ có `Checked` / `Caption` / `OnChange` / `OnClick`). Bảng / danh sách mới: gọi
  `WrapBox(ctl)` sau khi đặt Parent + Align (bọc khung; TListView ẩn tiêu đề gốc, dùng tiêu đề tự vẽ) – ẩn / hiện bảng thì ẩn cả `Parent`.
- Hàng thẻ trang: biểu tượng theo vị trí trang ở `TabBar.Icons` (tên phải có trong màu `M` + `B` của `gen_assets.py`).
- Hồ sơ kênh: Nhóm / Khung giờ / Thư mục / Tên file gợi ý giá trị đã từng nhập (`Settings.Remember` / `RecentOf`, khóa `recent`
  trong settings.json + giá trị của các kênh khác). `TChannel.LastOk` / `LastOkTitle` (JSON `lastOk`) ghi khi tải / ghi xong.
- Kênh báo live mà lần ghi trước kết thúc không có dữ liệu (bỏ qua / lỗi): monitor gọi `JobMgr.ReuseFailedLive` – thử lại **chính thẻ đó** (giãn 5 → 10 → 20 → 30 phút theo `TJob.LiveTries`; `LiveStart` khác = phiên mới → thử ngay), gỡ thẻ trùng – không thêm thẻ mới mỗi lần kiểm tra. TikTok API báo live nhưng không có link luồng → `LiveNoStream`, thông báo riêng.
- Ghi live: `JobMgr.Stop` việc live của kênh → `TChannel.LiveHold` (monitor không tự ghi lại; hết live tự bỏ; `ResumeLiveWatch`);
  `JobMgr.Cut` → `CutReq` + `StartAfterCut` (việc mới `Continued`, nhả `LiveKey`). e2e giả lập bấm bằng `TVA_TEST_LIVE="cut@14,stop@28"` (`--watch`).
- Thẻ hàng đợi: nút "Theo dõi kênh này" chỉ hiện khi kênh chưa có trong Kênh theo dõi (`CanWatchJob` + `WatchKeys`, chụp trước khi khóa JobMgr).
- Menu: dùng `MkMenu` / `TTvaPopup` (`tva_menu`), không tạo `TPopupMenu` thường (trừ menu khay – giữ menu gốc vì cửa sổ có thể ẩn);
  biểu tượng: `MenuIcons(menu, ['tên-lucide', '', …])` theo vị trí mục (dòng `-` để `''`). Không hỗ trợ menu con.
- Nút trong hộp thoại: xếp trong `OnResize` (không neo `akRight` lúc tạo – Windows co giãn DPI làm nút ra ngoài khung).
- Chuỗi trong `_('…')` **không quá 255 byte** (tra bản dịch nhúng bị hỏng) – chia thành 2 câu nếu dài.
- Telegram: `TVA_TG_API=<url>` thay `api.telegram.org` (e2e dùng `tests/fake_telegram.py`); `TVA_SCROLL=<px>` cuộn trang Cài đặt đang xem khi chụp ảnh. `TVA_DLG_SCROLL=<px>` cuộn hộp thoại (VD `TVA_DLG=rule` xem phần Tải lên YouTube).
- Thẻ **Cài đặt**: cột trái + mỗi nhóm một trang cuộn riêng (`tva_subnav` – chép từ tFolderAudit `tfa_subnav`, thêm co chiều cao mục khi cửa sổ thấp);
  trang: 0 Chung · 1 Tải xuống · 2 Theo dõi kênh & live · 3 Đăng nhập & cookies · 4 Tải lên & đăng · 5 Telegram · 6 Trợ lý AI (MCP) · 7 Ứng dụng liên kết · 8 Công cụ · 9 **Bản quyền & cập nhật** (Kích hoạt Pro, Mua bản quyền, cập nhật app – như tFolderAudit; trang MCP có nhãn PRO)
  (`SetPages`, chụp ảnh `TVA_SETPAGE=n`). Thêm ô cài đặt: đặt vào đúng trang trong `BuildSettings` (sau `Page(…)`).
- `TVA_DATA=<thư mục>` tách dữ liệu thử khỏi dữ liệu thật (cũng tắt tự kiểm tra cập nhật); `TVA_LANG=vi|en`; `TVA_HFILTER=5,6` – Lịch sử lọc sẵn theo dạng (`HistCat`: 0 Đã tải … 5 Chờ đăng · 6 Lỗi).
- `Application.Scaled := False` (tva.lpr): kích thước đã nhân DPI qua `S()` – bật lại sẽ phóng 2 lần ở màn hình 125–150%.
  Chụp thử DPI cao: thêm `-dpi 120` vào `xvfb-run -s`.
- Tự cập nhật: 3 nguồn theo thứ tự `UpdateRepo` (kho phát hành công khai) → `UpdateRepo2` (kho mã nguồn) → `UpdateJsonUrl`
  (tinsoftware.net) – dừng ở nguồn đầu tiên trả lời được; chi tiết `docs/gd1-desktop.md`. Kho mã nguồn có thể để private.
- Phát hành: Actions › Run workflow › tích *Phát hành bản mới* – số tự tăng `VERSION` + `.n` (1.0.0, 1.0.1…), CI tự ghi vào
  `AppVersion` rồi tạo thẻ + Release. **Không** tự đổi `VERSION` (1.0) khi chủ dự án chưa yêu cầu.
- Tên quy tắc / mẫu xử lý mặc định lưu bằng tiếng Việt (msgid) – hiển thị qua `_()`, ô chọn tra theo **vị trí**, không theo chữ.
- **Hướng dẫn sử dụng** `docs/huong-dan-su-dung.md` (vi) + `docs/user-guide.md` (en, dùng đúng tên giao diện tiếng Anh trong `lang/en.po`):
  thêm / đổi tính năng người dùng thấy → **sửa cả 2 bản** rồi chạy **`scripts/build-guide.sh`** (md → `assets/guide/*.html` + `*.txt`
  (bản khối) → `assets/tva_guide.res`, commit cả 3; CI `gen_guide.py --check` báo nếu quên). Nút *Hướng dẫn* ở thanh đầu / **F1** mở cửa sổ
  tự vẽ `tva_guideform` (không cần mạng; giữ số mục `## 4. …` giống nhau ở 2 bản – F1 tra theo số mục);
  CI vẫn chép bản .md sang kho phát hành công khai (`GuideUrlVi` / `GuideUrlEn` – link chia sẻ, dự phòng) và kèm trong zip.
- CI `.github/workflows/build.yml`: Linux (e2e + `tVideoAuto-linux-x86_64.tar.gz`, GTK2, build trên Ubuntu 24.04), Windows (exe + zip portable, **tạo Release**),
  macOS (`tVideoAuto-macos.zip` – .app chưa ký, FPC Homebrew + lazbuild từ mã nguồn như tFolderAudit, `continue-on-error`). Linux / macOS chờ Release của
  Windows rồi thêm file bằng `scripts/release-add.sh` (kho mã nguồn + `tVideoAuto-releases`). Ghi chú phát hành **Có gì mới** tự sinh bởi `scripts/release-notes.sh` (tiêu đề commit từ bản cuối đã lên `tVideoAuto-releases` – lần phát hành hỏng thì thay đổi gộp vào lần sau; dự phòng thẻ `v*` trước, bỏ commit chỉ sửa `web/` / gộp) → Release 2 kho + `tVideoAuto-update.json` → app hiện trong khung Có bản mới – **viết tiêu đề commit dễ hiểu với người dùng**. App tự cập nhật: Windows / macOS (`AssetKey`); Linux chỉ mở trang.
