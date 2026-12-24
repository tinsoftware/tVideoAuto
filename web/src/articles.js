// tVideoAuto web – blog theo chuyên mục (SEO), đường dẫn blog chung tinsoftware (TS-SKILL mục 5) – cùng khuôn tFolderAudit:
// /blog · /blog/<slug> · /blog/cat/<chuyên mục> (vi) · /en/blog · /en/blog/<slug> · /en/blog/cat/<category> (en)
// (cat = category – chữ viết tắt chung mọi site tinsoftware; /chuyen-muc/, /category/ và đường dẫn cũ /bai-viet, /en/guides → 301 – worker.js).
// NỘI DUNG CÔNG KHAI: chỉ mô tả tính năng thật của tVideoAuto (đối chiếu docs/huong-dan-su-dung.md), không hứa vượt DRM, xoá watermark,
// né Content ID; luôn nhắc chỉ tải / ghi / đăng lại nội dung mình sở hữu hoặc được phép. Ví dụ dùng tên giả (@kenhmau, Kênh Mẫu).
// Mỗi bài: id cố định (khoá nội bộ, liên kết `rel`), topic, icon, date (đăng) / upd (sửa), web = làm được ngay ở bản web,
// vi / en: slug riêng từng ngôn ngữ, name (tên ngắn – thẻ, breadcrumb), title (≤ ~75 ký tự), desc (≤ 165 ký tự), lead,
// s = các phần: [tiêu đề, khối…] – khối: chuỗi = đoạn văn · mảng = danh sách · { ol: […] } = các bước · { code } · { tip },
// faq = [[hỏi, đáp]] (JSON-LD FAQPage), cta = câu dẫn tới tính năng của app.
// Thêm bài: thêm một mục ARTICLES (id, slug vi / en chưa dùng) – test/worker.test.js kiểm tra đủ trường, slug, rel, độ dài.

import { ic } from './icons.js';

export const ART_DATE = '2026-12-20';

/** chủ đề (chuyên mục) – thứ tự hiện ở trang Blog và trang chính; id = khoá nội bộ (bài trỏ tới), slug = /blog/cat/<vi> · /en/blog/cat/<en> */
export const TOPICS = [
  { id: 'tai-video', slug: { vi: 'tai-video', en: 'downloading' }, icon: 'download', vi: ['Tải video', 'Lưu video TikTok, Facebook, Instagram, YouTube về máy đúng chất lượng, đúng cách.'], en: ['Downloading videos', 'Save TikTok, Facebook, Instagram and YouTube videos at the right quality, the right way.'] },
  { id: 'ghi-live', slug: { vi: 'ghi-livestream', en: 'livestream-recording' }, icon: 'radio', vi: ['Ghi livestream', 'Tự ghi live khi kênh lên sóng, nối đoạn bị ngắt, cắt clip hay từ buổi live dài.'], en: ['Recording livestreams', 'Record lives automatically when a channel goes live, join dropped parts, cut highlight clips.'] },
  { id: 'dang-video', slug: { vi: 'dang-video', en: 'publishing' }, icon: 'cloud-upload', vi: ['Đăng video & lịch đăng', 'Tự đăng lên YouTube và nhiều nền tảng, đặt lịch, chọn giờ đăng, kiếm tiền.'], en: ['Publishing & scheduling', 'Auto-publish to YouTube and other platforms, schedule posts, pick the best time, monetization.'] },
  { id: 'xu-ly', slug: { vi: 'xu-ly-video', en: 'video-processing' }, icon: 'wand-sparkles', vi: ['Xử lý video', 'Chuyển dọc 9:16, phụ đề tự động, ảnh bìa, cắt ghép không nén lại.'], en: ['Video processing', 'Convert to vertical 9:16, auto subtitles, thumbnails, lossless cut and join.'] },
  { id: 'quan-ly', slug: { vi: 'theo-doi-kenh-luu-tru', en: 'channels-storage' }, icon: 'hard-drive', vi: ['Theo dõi kênh & lưu trữ', 'Tự tải video mới của kênh, quản lý thư viện video, dọn ổ đĩa an toàn.'], en: ['Channel watching & storage', 'Auto-download new channel videos, manage your video library, clean up disk space safely.'] },
];

/** chữ giao diện của trang bài viết */
export const ART_UI = {
  vi: {
    hub: 'Blog', hubTitle: 'Blog: hướng dẫn tải video, ghi livestream, đăng YouTube tự động | tVideoAuto',
    hubDesc: 'Hướng dẫn thực tế: tải video TikTok, Facebook, YouTube, tự ghi livestream TikTok, đăng YouTube theo lịch, chuyển video dọc 9:16, phụ đề tự động.',
    hubH1: 'Bài viết & hướng dẫn', hubLead: 'Hướng dẫn thực tế về tải video, ghi livestream, đăng và lên lịch video, xử lý video và lưu trữ – kèm cách làm nhanh bằng tVideoAuto.',
    toc: 'Trong bài', topic: 'Chuyên mục', topicTitle: '{t} – bài viết & hướng dẫn | tVideoAuto', others: 'Chuyên mục khác', upd: 'Cập nhật', related: 'Bài liên quan', more: 'Bài khác cùng chủ đề', all: 'Tất cả bài viết', faq: 'Hỏi đáp',
    doH: 'Làm nhanh với tVideoAuto', tryWeb: 'TẢI NGAY TRÊN TRÌNH DUYỆT', desk: 'TẢI BẢN MÁY TÍNH', webOk: 'Làm được ngay ở bản web – không cần cài, không cần đăng nhập.',
    deskOnly: 'Cần bản máy tính (Windows / macOS / Linux) – trình duyệt không làm được phần này.', homeH: 'Bài viết hướng dẫn', homeAll: 'Xem tất cả bài viết',
    web: 'Bản web', pc: 'Bản máy tính',
  },
  en: {
    hub: 'Blog', hubTitle: 'Blog: guides to download videos, record livestreams, auto-publish to YouTube | tVideoAuto',
    hubDesc: 'Practical guides: download TikTok, Facebook and YouTube videos, auto-record TikTok lives, schedule YouTube uploads, make 9:16 vertical videos, auto subtitles.',
    hubH1: 'Blog & guides', hubLead: 'Practical guides on downloading, recording livestreams, publishing and scheduling, video processing and storage – with the quick way to do each in tVideoAuto.',
    toc: 'In this guide', topic: 'Category', topicTitle: '{t} – guides & how-tos | tVideoAuto', others: 'Other categories', upd: 'Updated', related: 'Related guides', more: 'More in this topic', all: 'All guides', faq: 'FAQ',
    doH: 'Do it with tVideoAuto', tryWeb: 'DOWNLOAD NOW IN YOUR BROWSER', desk: 'GET THE DESKTOP APP', webOk: 'Works right now in the web version – nothing to install, no sign-in.',
    deskOnly: 'Needs the desktop app (Windows / macOS / Linux) – a browser cannot do this.', homeH: 'Guides', homeAll: 'See all guides',
    web: 'Web', pc: 'Desktop',
  },
};

export const ARTICLES = [
  /* ───── Tải video ───── */
  {
    id: 'tiktok-dl', topic: 'tai-video', icon: 'smartphone', web: true, rel: ['tiktok-live', 'vertical', 'watch-new'],
    vi: {
      slug: 'cach-tai-video-tiktok', name: 'Cách tải video TikTok về máy',
      title: 'Cách tải video TikTok về điện thoại, máy tính – chất lượng gốc, có nhạc',
      desc: 'Tải video TikTok công khai về iPhone, Android, máy tính bằng link chia sẻ: lấy MP4 gốc, nhạc nền MP3, ảnh bìa. Kèm cách tải cả kênh và tự tải video mới.',
      lead: 'Nút Lưu video của TikTok hay bị chủ kênh tắt, và chỉ lưu từng video một. Chỉ cần link chia sẻ là lấy được file MP4 gốc, nhạc nền và ảnh bìa – trên điện thoại hay máy tính đều được.',
      s: [
        ['Lấy link video TikTok', { ol: ['Mở video trong app TikTok, bấm Chia sẻ › Sao chép liên kết (link dạng vt.tiktok.com/… hoặc tiktok.com/@kenhmau/video/…).', 'Trên máy tính: chép địa chỉ trên thanh trình duyệt khi đang xem video.', 'Link rút gọn vt.tiktok.com, vm.tiktok.com đều dùng được – tVideoAuto tự mở ra link thật.'] }],
        ['Tải bằng bản web (không cài app)', { ol: ['Mở tvideoauto.tinsoftware.net/tiktok, dán link vào ô.', 'Trang tự nhận nền tảng và hiện tiêu đề, tác giả, thời lượng.', 'Bấm TẢI VIDEO (MP4), hoặc tải nhạc nền (MP3), ảnh bìa.'] }, 'File tải về là bản TikTok cho phép tải công khai – có logo TikTok như khi bấm Lưu video trong app. tVideoAuto không xoá watermark của người khác.'],
        ['Tải nhiều video, cả kênh', 'Bản máy tính nhận cả link kênh (tiktok.com/@kenhmau): tải toàn bộ video công khai, bỏ qua video đã tải trước đó. Thêm kênh vào Kênh theo dõi để app tự tải video mới mỗi khi kênh đăng – không phải vào kiểm tra hằng ngày.'],
        ['Lưu ý bản quyền', ['Chỉ tải để xem lại, lưu trữ nội dung của bạn hoặc nội dung được chủ kênh cho phép.', 'Đăng lại video người khác lên kênh mình dễ bị báo vi phạm bản quyền và bị YouTube / TikTok coi là nội dung dùng lại – không kiếm tiền được.', 'Video riêng tư, video cần đăng nhập: bản web không tải; bản máy tính dùng cookie của tài khoản bạn được xem.']],
      ],
      faq: [['Tải video TikTok trên iPhone được không?', 'Được: mở bản web bằng Safari, dán link, bấm tải – iPhone lưu vào app Tệp; từ Tệp chọn Lưu video để đưa vào Ảnh. Có thể tạo Phím tắt iOS để chia sẻ thẳng từ TikTok.'], ['Có tải được video TikTok không logo không?', 'tVideoAuto chỉ lấy đúng file TikTok cho tải công khai, không xoá watermark của người khác. Video của chính bạn thì tải bản gốc từ TikTok Studio / bản nháp.']],
      cta: 'Bản web: dán link tải MP4, MP3, ảnh bìa. Bản máy tính: tải cả kênh, Kênh theo dõi tự tải video mới, ghi live.',
    },
    en: {
      slug: 'how-to-download-tiktok-videos', name: 'How to download TikTok videos',
      title: 'How to download TikTok videos to your phone or PC – original quality, with sound',
      desc: 'Download public TikTok videos to iPhone, Android or PC from the share link: original MP4, music as MP3, cover image – plus whole channels and new uploads.',
      lead: 'TikTok\'s Save video button is often turned off by the creator and saves one video at a time. With just the share link you can get the original MP4, the background music and the cover – on a phone or a computer.',
      s: [
        ['Get the TikTok link', { ol: ['In the TikTok app tap Share › Copy link (vt.tiktok.com/… or tiktok.com/@channel/video/…).', 'On a computer copy the address bar while watching the video.', 'Short links (vt.tiktok.com, vm.tiktok.com) work – tVideoAuto expands them for you.'] }],
        ['Download in the web version (no install)', { ol: ['Open tvideoauto.tinsoftware.net/en/tiktok and paste the link.', 'The page recognises the platform and shows the title, author and length.', 'Click DOWNLOAD (MP4), or get the music (MP3) or the cover image.'] }, 'You get the file TikTok makes publicly downloadable – with the TikTok logo, just like Save video in the app. tVideoAuto does not remove other people\'s watermarks.'],
        ['Many videos or a whole channel', 'The desktop app accepts a channel link (tiktok.com/@channel): it downloads every public video and skips ones you already have. Add the channel to Watched channels and new uploads are downloaded automatically – no daily checking.'],
        ['Copyright reminder', ['Download to watch later or to archive your own content, or content the creator allows.', 'Re-uploading other people\'s videos easily gets copyright claims, and YouTube / TikTok treat it as reused content – not monetizable.', 'Private or sign-in-only videos: the web version cannot get them; the desktop app uses the cookies of an account that can watch them.']],
      ],
      faq: [['Does it work on iPhone?', 'Yes: open the web version in Safari, paste the link and download – the iPhone saves it to Files; from Files choose Save Video to put it in Photos. An iOS Shortcut can share straight from TikTok.'], ['Can I download TikTok videos without the logo?', 'tVideoAuto only gets the file TikTok offers for public download and never removes other people\'s watermarks. For your own videos download the original from TikTok Studio / your drafts.']],
      cta: 'Web: paste a link to get MP4, MP3 and the cover. Desktop: whole channels, Watched channels for new uploads, live recording.',
    },
  },
  {
    id: 'fb-dl', topic: 'tai-video', icon: 'video', web: true, rel: ['tiktok-dl', 'yt-hd', 'library'],
    vi: {
      slug: 'cach-tai-video-facebook', name: 'Cách tải video Facebook, Reels',
      title: 'Cách tải video Facebook, Reels về máy – HD, cả video trong nhóm và bình luận',
      desc: 'Tải video Facebook công khai, Reels, Watch bằng link chia sẻ; video trong nhóm, bình luận, story bạn xem được thì lấy qua mã nguồn trang – không đưa mật khẩu.',
      lead: 'Facebook không có nút tải video. Với video công khai chỉ cần link; với video trong nhóm kín, bình luận hay story mà tài khoản bạn xem được, có cách lấy an toàn mà không phải đưa mật khẩu cho trang web nào.',
      s: [
        ['Video công khai, Reels, Watch', { ol: ['Bấm Chia sẻ › Sao chép liên kết (link fb.watch/…, facebook.com/share/v/…, /reel/…, /watch/?v=…).', 'Dán vào tvideoauto.tinsoftware.net/facebook.', 'Chọn bản HD hoặc SD – trang ghi rõ độ phân giải thật đo từ file.'] }],
        ['Video trong nhóm, bình luận, story', 'Những video này chỉ người đăng nhập mới xem được. Trang Facebook của bản web có mục riêng: tạo link view-source để bạn tự mở bằng trình duyệt đang đăng nhập, chép mã nguồn dán lại – trang tìm link video ngay trên máy bạn, mã nguồn không gửi lên máy chủ. Bản máy tính có Trình duyệt trong app (Windows) và Tìm video trong mã nguồn trang.'],
        ['Tải nhiều video, cả trang', 'Bản máy tính nhận link Page / hồ sơ / playlist, tải hàng loạt, đặt tên file theo mẫu ({channel} {date} – {title}) và có thể tự tải video mới của Page bằng Kênh theo dõi.'],
      ],
      faq: [['Có cần đăng nhập Facebook trên trang tải không?', 'Không. Video công khai chỉ cần link. Video riêng tư thì bạn tự mở mã nguồn bằng trình duyệt của mình – tVideoAuto không bao giờ hỏi mật khẩu.'], ['Vì sao báo cần đăng nhập dù video mở được?', 'Video đó không công khai (nhóm, bạn bè xem được). Dùng mục Video riêng tư / bình luận ở trang Facebook của bản web hoặc cookie trình duyệt ở bản máy tính.']],
      cta: 'Bản web: link công khai + mục Video riêng tư / bình luận. Bản máy tính: tải cả Page, Trình duyệt trong app, cookie.',
    },
    en: {
      slug: 'how-to-download-facebook-videos', name: 'How to download Facebook videos & Reels',
      title: 'How to download Facebook videos and Reels – HD, including groups and comments',
      desc: 'Download public Facebook videos and Reels from the share link; for videos in groups, comments or stories you can see, use the page source – no password.',
      lead: 'Facebook has no download button. Public videos only need the link; for videos in private groups, comments or stories your account can see, there is a safe way that never asks for your password.',
      s: [
        ['Public videos, Reels, Watch', { ol: ['Tap Share › Copy link (fb.watch/…, facebook.com/share/v/…, /reel/…, /watch/?v=…).', 'Paste it into tvideoauto.tinsoftware.net/en/facebook.', 'Pick HD or SD – the page shows the real resolution measured from the file.'] }],
        ['Videos in groups, comments, stories', 'Only signed-in viewers can see these. The web version\'s Facebook page has a section that builds a view-source link for you to open in your own signed-in browser; paste the source back and the page finds the video right on your device – the source is never sent to a server. The desktop app has an in-app browser (Windows) and Find videos in page source.'],
        ['Many videos or a whole Page', 'The desktop app takes Page / profile / playlist links, downloads in bulk, names files by template ({channel} {date} – {title}) and can fetch new Page videos automatically with Watched channels.'],
      ],
      faq: [['Do I sign in to Facebook on the download page?', 'No. Public videos need only the link. For private ones you open the source in your own browser – tVideoAuto never asks for passwords.'], ['Why does it say sign-in is required when I can watch it?', 'The video is not public (group, friends only). Use the Private videos / comments section of the web Facebook page, or browser cookies in the desktop app.']],
      cta: 'Web: public links + the Private videos / comments section. Desktop: whole Pages, in-app browser, cookies.',
    },
  },
  {
    id: 'yt-hd', topic: 'tai-video', icon: 'monitor-play', web: false, rel: ['tiktok-dl', 'library', 'subs'],
    vi: {
      slug: 'tai-video-youtube-1080p-4k', name: 'Tải video YouTube Full HD, 4K',
      title: 'Tải video YouTube Full HD 1080p, 4K có tiếng – vì sao web chỉ được 360p',
      desc: 'YouTube tách hình và tiếng ở 1080p, 4K nên trang web tải thường chỉ có 360p. Cách tải đúng chất lượng, playlist, phụ đề, chỉ lấy MP3 bằng bản máy tính.',
      lead: 'Nhiều trang tải YouTube chỉ cho 360p hoặc 720p. Lý do không phải trang yếu: từ 1080p trở lên YouTube để hình và tiếng thành hai luồng riêng – phải ghép lại trên máy mới có file xem được.',
      s: [
        ['Vì sao bản web chỉ có 360p', 'YouTube chỉ đưa sẵn file liền tiếng ở chất lượng thấp. Bản web tVideoAuto không giả ứng dụng YouTube, không giải mã chữ ký, không dùng proxy vượt chặn – nên chỉ lấy được những định dạng YouTube đưa link trực tiếp (thường 360p + âm thanh M4A) và ảnh bìa.'],
        ['Tải 1080p, 4K bằng bản máy tính', { ol: ['Dán link video, playlist hoặc kênh vào ô, chọn Chất lượng (Tốt nhất theo nguồn, 4K, 1080p…).', 'Định dạng Tự động (MP4) – app ghép hình + tiếng bằng ffmpeg, không nén lại nên không giảm chất lượng.', 'Tích Ảnh bìa, chọn Phụ đề nếu cần; bấm TẢI XUỐNG.'] }, 'App dùng yt-dlp + ffmpeg (tự tải về lần đầu, tự cập nhật yt-dlp khi YouTube thay đổi).'],
        ['Chỉ lấy âm thanh, playlist dài', ['Loại: MP3 / M4A / WAV để lấy riêng tiếng (podcast, nhạc của bạn).', 'Playlist: tải hết, bỏ qua video đã có (archive), đặt tên file kèm số thứ tự.', 'Hồ sơ tải: lưu sẵn bộ tuỳ chọn (VD 1080p + phụ đề tiếng Việt) để chọn một lần.']],
      ],
      faq: [['Tải YouTube có bị bắt đăng nhập không?', 'Đôi khi YouTube yêu cầu xác minh "không phải bot" – dùng cookie trình duyệt (Cài đặt › Đăng nhập & cookies), cập nhật yt-dlp và giảm tần suất tải.'], ['Video có bản quyền (phim, nhạc trả phí) tải được không?', 'Không. tVideoAuto không vượt DRM hay nội dung trả phí; chỉ tải video công khai bạn được phép lưu.']],
      cta: 'Ô Chất lượng (tới 8K), Định dạng MP4 / MKV, Phụ đề, Hồ sơ tải, tải playlist & kênh.',
    },
    en: {
      slug: 'download-youtube-1080p-4k', name: 'Download YouTube in 1080p & 4K',
      title: 'Download YouTube videos in 1080p or 4K with sound – why websites give 360p',
      desc: 'YouTube splits video and audio at 1080p and 4K, so download sites stop at 360p. Get full quality, playlists, subtitles or MP3 with the desktop app.',
      lead: 'Many YouTube download sites only offer 360p or 720p. It is not that the site is weak: from 1080p up YouTube serves picture and sound as separate streams that must be merged on your computer.',
      s: [
        ['Why the web version stops at 360p', 'YouTube only offers ready-made files with sound at low quality. The tVideoAuto web version does not impersonate the YouTube app, decrypt signatures or use proxies to dodge blocks – so it only gets formats YouTube links directly (usually 360p + M4A audio) and the thumbnail.'],
        ['1080p and 4K with the desktop app', { ol: ['Paste a video, playlist or channel link and pick a Quality (Best available, 4K, 1080p…).', 'Format Auto (MP4) – the app merges picture + sound with ffmpeg without re-encoding, so nothing is lost.', 'Tick Thumbnail, choose Subtitles if needed, click DOWNLOAD.'] }, 'The app uses yt-dlp + ffmpeg (downloaded on first run; yt-dlp updates itself when YouTube changes).'],
        ['Audio only, long playlists', ['Type: MP3 / M4A / WAV for sound only (podcasts, your own music).', 'Playlists: download everything, skip what you have (archive), number the file names.', 'Download profiles: save a set of options (e.g. 1080p + English subtitles) and pick it in one click.']],
      ],
      faq: [['Does YouTube ask me to sign in?', 'Sometimes YouTube asks to confirm you are not a bot – use browser cookies (Settings › Sign-in & cookies), update yt-dlp and download less often.'], ['Can I download copyrighted films or paid music?', 'No. tVideoAuto does not bypass DRM or paid content; it only downloads public videos you are allowed to save.']],
      cta: 'Quality (up to 8K), MP4 / MKV format, Subtitles, Download profiles, playlists & channels.',
    },
  },
  /* ───── Ghi livestream ───── */
  {
    id: 'tiktok-live', topic: 'ghi-live', icon: 'radio', web: false, rel: ['live-merge', 'highlights', 'watch-new'],
    vi: {
      slug: 'tu-dong-ghi-livestream-tiktok', name: 'Tự động ghi livestream TikTok',
      title: 'Tự động ghi livestream TikTok khi kênh lên live – không phải canh máy',
      desc: 'Thêm kênh TikTok vào danh sách theo dõi, app tự phát hiện khi kênh lên live và ghi lại thành MP4, nối đoạn bị ngắt, ghi nhiều kênh cùng lúc, báo qua Telegram.',
      lead: 'Buổi live bán hàng, buổi chia sẻ của chính bạn hay của kênh đối tác thường không báo trước. Thay vì canh điện thoại, để máy tính tự phát hiện khi kênh lên sóng và ghi lại từ đầu đến cuối.',
      s: [
        ['Thiết lập một lần', { ol: ['Thẻ Kênh theo dõi › Thêm kênh: dán tiktok.com/@kenhmau (hoặc @kenhmau), bật Live.', 'Chọn quy tắc xử lý: thư mục, tên file, đổi MP4, nối live bị ngắt, chia phần, tự đăng lên YouTube…', 'Tuỳ chọn: khung giờ theo dõi (VD 19:00–23:59) để bớt gọi TikTok vào giờ kênh không live.'] }],
        ['App làm gì khi kênh lên live', ['Hỏi trạng thái qua API web của TikTok (không mở trình duyệt), chờ ngẫu nhiên vài giây rồi ghi – giống người thật, ít bị chặn.', 'Ghi thẳng luồng phát gốc: mặc định lấy luồng nét nhất (H.264 hoặc H.265 bản gốc), hoặc Ưu tiên H.264 trong Cài đặt.', 'Ghi nhiều kênh cùng lúc (Cài đặt › Số livestream ghi cùng lúc), live luôn được ưu tiên hơn tải video thường.', 'Báo khi kênh bắt đầu live / ghi xong qua thông báo máy tính hoặc bot Telegram.']],
        ['Máy chủ, máy không màn hình', 'Bản dòng lệnh tVideoAuto-cli --watch chạy nền trên máy chủ Windows / Linux / NAS, dùng chung danh sách kênh và quy tắc – máy tính cá nhân tắt vẫn ghi.'],
      ],
      faq: [['Có ghi được live của kênh khác không?', 'Về kỹ thuật ghi được live công khai, nhưng chỉ nên ghi nội dung của bạn hoặc được chủ kênh đồng ý. Đăng lại live người khác dễ bị khiếu nại bản quyền.'], ['Báo "TikTok báo kênh đang live nhưng chưa lấy được luồng phát" là sao?', 'TikTok chưa đưa link luồng (hay gặp ở một số vùng, hoặc kênh chỉ phát H.265 khi ffmpeg cũ). App giữ một thẻ và tự thử lại giãn dần 5 → 30 phút; cập nhật ffmpeg ở Cài đặt › Công cụ.']],
      cta: 'Kênh theo dõi (bật Live), quy tắc xử lý, Số livestream ghi cùng lúc, Luồng live TikTok, bot Telegram, --watch.',
    },
    en: {
      slug: 'auto-record-tiktok-live', name: 'Auto-record TikTok lives',
      title: 'Automatically record TikTok livestreams the moment a channel goes live',
      desc: 'Add TikTok channels to a watch list: the app detects when they go live, records to MP4, joins dropped parts, handles several channels and pings Telegram.',
      lead: 'Sales lives, your own sessions or a partner\'s stream rarely come with notice. Instead of watching your phone, let the computer detect when the channel goes live and record it from start to finish.',
      s: [
        ['Set it up once', { ol: ['Watched channels › Add channel: paste tiktok.com/@channel (or @channel) and turn on Live.', 'Pick a processing rule: folder, file name, convert to MP4, join dropped lives, split, auto-publish to YouTube…', 'Optional: watch hours (e.g. 19:00–23:59) so TikTok is not polled when the channel never streams.'] }],
        ['What happens when the channel goes live', ['The app checks status through TikTok\'s web API (no browser), waits a few random seconds, then records – human-like, less likely to be blocked.', 'It records the original stream: by default the sharpest one (H.264 or H.265 original), or Prefer H.264 in Settings.', 'Several channels at once (Settings › Livestreams recorded at once); lives always take priority over normal downloads.', 'You get notified when a live starts / finishes via desktop notifications or a Telegram bot.']],
        ['Servers and headless machines', 'The command-line build tVideoAuto-cli --watch runs in the background on Windows / Linux servers or a NAS with the same channels and rules – it keeps recording when your PC is off.'],
      ],
      faq: [['Can I record other people\'s lives?', 'Technically public lives can be recorded, but only record your own content or content the creator agrees to. Re-uploading someone else\'s live easily draws copyright claims.'], ['What does "TikTok reports the channel is live but no stream could be fetched yet" mean?', 'TikTok has not provided a stream link (common in some regions, or an H.265-only channel with an old ffmpeg). The app keeps one card and retries at 5 → 30 minute intervals; update ffmpeg in Settings › Tools.']],
      cta: 'Watched channels (Live on), processing rules, Livestreams recorded at once, TikTok live stream, Telegram bot, --watch.',
    },
  },
  {
    id: 'live-merge', topic: 'ghi-live', icon: 'layers', web: false, rel: ['tiktok-live', 'highlights', 'cleanup'],
    vi: {
      slug: 'livestream-bi-ngat-noi-thanh-mot-file', name: 'Live bị ngắt: nối thành một file',
      title: 'Livestream bị ngắt, rớt mạng giữa chừng: ghi tiếp và nối thành một file',
      desc: 'Live TikTok, YouTube hay rớt mạng làm bản ghi vỡ thành nhiều đoạn. Cách tự chờ live lên lại, ghi tiếp và nối thành một video MP4 liền mạch, không nén lại.',
      lead: 'Người phát rớt Wi-Fi 30 giây là bản ghi thường dừng hẳn, hoặc ra cả chục file lẻ. Cài đặt đúng thì app chờ live lên lại, ghi tiếp rồi tự nối thành một video duy nhất.',
      s: [
        ['Bật nối live trong quy tắc', { ol: ['Thẻ Quy tắc › Sửa quy tắc của kênh.', 'Nối live bị ngắt: đặt số phút chờ (VD 5 phút) – trong khoảng này live lên lại thì ghi tiếp.', 'Bỏ bản ghi quá ngắn (VD < 60 giây) để không lưu đoạn thử micro.', 'Đổi sang MP4: nối bằng ffmpeg -c copy – không nén lại, giữ nguyên chất lượng.'] }],
        ['Cắt file trong lúc đang ghi', 'Live dài nhiều giờ? Nút Cắt trên thẻ đang ghi kết thúc file hiện tại (xử lý, đăng như bình thường) và ghi tiếp sang file mới ngay – không mất đoạn nào. Quy tắc có Chia phần N phút để tự cắt đều.'],
        ['Sửa quy tắc khi đang ghi', 'Đổi thư mục, tên file, xử lý thêm hay nơi đăng trong lúc live vẫn đang ghi: phần nối, xử lý và đăng dùng thiết lập mới nhất, không cần dừng ghi.'],
      ],
      faq: [['Nối file có làm giảm chất lượng không?', 'Không. Các đoạn cùng luồng được nối bằng -c copy (không mã hoá lại), nhanh và giữ nguyên hình, tiếng.'], ['Dừng ghi một phiên thì app có tự ghi lại không?', 'Không: Dừng ghi một kênh đang live sẽ tạm hoãn kênh đó tới khi phiên live kết thúc, lần live sau ghi bình thường.']],
      cta: 'Quy tắc: Nối live bị ngắt, Bỏ bản ghi ngắn, Chia phần, MP4; nút Cắt trên thẻ Hàng đợi.',
    },
    en: {
      slug: 'livestream-dropped-join-into-one-file', name: 'Dropped lives: join into one file',
      title: 'Livestream dropped mid-way? Keep recording and join it into one file',
      desc: 'Lives often drop and split the recording into pieces. Wait for the live to return, keep recording and join it into one seamless MP4 – no re-encoding.',
      lead: 'If the streamer\'s Wi-Fi drops for 30 seconds the recording usually stops or turns into a dozen files. Set it up right and the app waits for the live to return, keeps recording and joins it into a single video.',
      s: [
        ['Turn on joining in the rule', { ol: ['Rules › edit the channel\'s rule.', 'Join dropped lives: set the wait in minutes (e.g. 5) – if the live returns within that time recording continues.', 'Drop recordings shorter than e.g. 60 seconds so mic tests are not kept.', 'Convert to MP4: joined with ffmpeg -c copy – no re-encoding, no quality loss.'] }],
        ['Cut while recording', 'Hours-long live? The Cut button on the recording card closes the current file (processed and published as usual) and continues into a new file immediately – nothing is lost. Rules also have Split every N minutes.'],
        ['Edit the rule while recording', 'Change the folder, file name, extra processing or destinations while the live is still recording: joining, processing and publishing use the latest settings – no need to stop.'],
      ],
      faq: [['Does joining reduce quality?', 'No. Parts of the same stream are joined with -c copy (no re-encoding), fast and identical in picture and sound.'], ['If I stop a recording, will it start again by itself?', 'No: stopping a live channel holds that channel until the session ends; the next live records normally.']],
      cta: 'Rules: Join dropped lives, Drop short recordings, Split, MP4; the Cut button on Queue cards.',
    },
  },
  {
    id: 'highlights', topic: 'ghi-live', icon: 'scissors', web: false, rel: ['live-merge', 'vertical', 'multi-post'],
    vi: {
      slug: 'cat-clip-noi-bat-tu-livestream', name: 'Cắt clip nổi bật từ livestream',
      title: 'Cắt clip nổi bật từ livestream dài thành Shorts, Reels, TikTok tự động',
      desc: 'Từ buổi live 2–3 giờ, tự tìm các đoạn sôi động nhất (tiếng to, chuyển cảnh), cắt thành clip 30–60 giây dọc 9:16, chỉnh điểm cắt trực quan rồi xuất và đăng.',
      lead: 'Buổi live dài ít ai xem lại, nhưng vài khoảnh khắc hay nhất có thể thành chục video ngắn. Thay vì tua từng phút, để app chấm điểm từng giây và gợi ý đoạn đáng cắt.',
      s: [
        ['App chọn đoạn thế nào', ['Đo độ to tiếng từng giây và chỗ chuyển cảnh, so với mức trung bình của cả video.', 'Chấm điểm 0–100, chọn các cửa sổ có điểm cao nhất, không chồng nhau, khoảnh khắc chính rơi vào khoảng 60% clip.', 'Chạy ngay trên máy bằng ffmpeg – không gửi video đi đâu.']],
        ['Các bước', { ol: ['Lịch sử hoặc Thư viện › chọn video › Clip nổi bật (hoặc nút nhỏ trên thẻ live vừa ghi xong).', 'Chọn số clip và độ dài; xem khung hình lớn, kéo mép đoạn trên thanh thời gian, Phát đoạn để nghe lại.', 'Xử lý thêm mỗi đoạn: Dọc 9:16 hoặc bộ xử lý đã lưu.', 'Xuất, hoặc Xuất & đăng theo quy tắc (YouTube Shorts, Reels, TikTok…).'] }],
        ['Tự động sau mỗi buổi live', 'Bật Cắt clip nổi bật trong quy tắc (số clip, độ dài, dọc): ghi live xong app tự cắt và có thể tự đăng. Chế độ Chia phần (tự chọn) để cắt theo điểm bạn đánh dấu.'],
      ],
      faq: [['Clip có bị nén lại không?', 'Cắt thuần thì không; nếu chọn Dọc 9:16 hay đổi cỡ thì app mã hoá lại đoạn đó (cần thiết khi đổi khung hình).'], ['Dùng cho video không phải live được không?', 'Được – mọi video trong Lịch sử, Thư viện; dòng lệnh: --highlights <file>.']],
      cta: 'Clip nổi bật (Lịch sử / Thư viện / thẻ live), quy tắc Cắt clip nổi bật, Xuất & đăng.',
    },
    en: {
      slug: 'cut-highlight-clips-from-livestreams', name: 'Highlight clips from livestreams',
      title: 'Turn long livestreams into Shorts, Reels and TikTok highlight clips automatically',
      desc: 'From a 2–3 hour live, find the most exciting parts, cut 30–60 s vertical 9:16 clips, adjust the cuts visually, then export and publish.',
      lead: 'Few people rewatch a long live, but its best moments can become a dozen short videos. Instead of scrubbing minute by minute, let the app score every second and suggest what to cut.',
      s: [
        ['How the app picks moments', ['It measures loudness per second and scene changes against the video\'s own average.', 'It scores 0–100, picks the highest windows without overlap, with the key moment about 60% into the clip.', 'Runs locally with ffmpeg – your video is not sent anywhere.']],
        ['Steps', { ol: ['History or Library › select a video › Highlight clips (or the small button on a finished live card).', 'Choose clip count and length; check the large frame preview, drag segment edges on the timeline, Play segment to listen.', 'Extra processing per segment: Vertical 9:16 or a saved preset.', 'Export, or Export & publish by a rule (YouTube Shorts, Reels, TikTok…).'] }],
        ['Automatically after every live', 'Turn on Highlight clips in the rule (count, length, vertical): after recording the app cuts and can publish. Split (manual) mode cuts at points you mark.'],
      ],
      faq: [['Are clips re-encoded?', 'Plain cuts are not; choosing Vertical 9:16 or resizing re-encodes that segment (required when the frame changes).'], ['Does it work on non-live videos?', 'Yes – any video in History or Library; command line: --highlights <file>.']],
      cta: 'Highlight clips (History / Library / live card), the Highlight clips rule option, Export & publish.',
    },
  },
  /* ───── Đăng video ───── */
  {
    id: 'yt-schedule', topic: 'dang-video', icon: 'calendar-clock', web: false, rel: ['best-time', 'multi-post', 'monetize'],
    vi: {
      slug: 'tu-dong-dang-video-len-youtube-theo-lich', name: 'Tự đăng video lên YouTube theo lịch',
      title: 'Tự động đăng video lên YouTube theo lịch: tiêu đề, mô tả, playlist, giờ đăng',
      desc: 'Video tải / ghi xong tự đăng lên YouTube: tiêu đề, mô tả, thẻ theo mẫu, playlist, chế độ hiển thị, mỗi video một khung giờ, YouTube tự công khai đúng giờ.',
      lead: 'Đăng tay từng video mất thời gian và hay quên. Gắn một quy tắc có tải lên YouTube cho kênh: video xong là được tải lên với đủ tiêu đề, mô tả, thẻ, playlist – và công khai đúng giờ bạn đặt.',
      s: [
        ['Kết nối YouTube', { ol: ['Cài đặt › Tải lên & đăng: nhập Client ID / Secret của dự án Google của bạn (nút Hướng dẫn chỉ từng bước), bấm Kết nối tài khoản.', 'Đăng nhập Google trong trình duyệt – token lưu mã hoá trên máy, không qua máy chủ trung gian.', 'Kết nối nhiều kênh YouTube được; bảng tài khoản hiện số video đã đăng hôm nay và hạn mức.'] }],
        ['Mẫu tiêu đề, mô tả', ['Biến: {title} {channel} {date} {time} {platform}… và biến ngẫu nhiên {random1} (mỗi video lấy một câu khác nhau).', '{chapters}: chương tự động từ phụ đề (đủ luật YouTube: 00:00, ≥ 3 chương).', 'Nội dung đăng chốt một lần – đăng lại / đăng nơi khác vẫn cùng tiêu đề.']],
        ['Lịch đăng', 'Đăng mỗi N giờ trong khung Từ – Đến: mỗi video được giao một khung giờ. YouTube nhận ngay ở Riêng tư và tự công khai đúng giờ (máy tắt cũng được). Thẻ Lịch đăng cho xem, Đăng ngay hoặc Bỏ khỏi lịch.'],
        ['Hạn mức YouTube', 'Mỗi dự án Google có hạn mức số video tải lên / ngày. Hết hạn mức app giữ file, hẹn tự tải lên lại sau giờ đặt lại (0h giờ Thái Bình Dương) – không mất video.'],
      ],
      faq: [['Có cần trả phí API YouTube không?', 'Không. Dự án Google Cloud miễn phí; chỉ bị giới hạn số video mỗi ngày theo hạn mức.'], ['Video đăng qua API có bị YouTube khoá không?', 'Dự án chưa được Google xác minh có thể bị đặt video ở Riêng tư – làm theo Hướng dẫn kết nối để gửi xác minh, hoặc dùng cho kênh của chính bạn ở chế độ Riêng tư / Không công khai.']],
      cta: 'Cài đặt › Tải lên & đăng, quy tắc (tải lên YouTube, mẫu tiêu đề, Đăng mỗi … giờ), thẻ Lịch đăng.',
    },
    en: {
      slug: 'auto-upload-to-youtube-on-schedule', name: 'Auto-upload to YouTube on a schedule',
      title: 'Automatically upload videos to YouTube on a schedule: titles, playlists, times',
      desc: 'Finished videos upload to YouTube by themselves: title, description and tags from templates, playlist, one time slot per video, published on time.',
      lead: 'Uploading videos one by one takes time and gets forgotten. Attach a rule with YouTube upload to a channel: every finished video is uploaded with title, description, tags and playlist – and goes public when you planned.',
      s: [
        ['Connect YouTube', { ol: ['Settings › Upload & publish: enter your Google project\'s Client ID / Secret (the Guide button walks you through it), click Connect account.', 'Sign in to Google in your browser – the token is stored encrypted on your computer, no middleman server.', 'Several YouTube channels can be connected; the account table shows today\'s uploads and the quota.'] }],
        ['Title and description templates', ['Variables: {title} {channel} {date} {time} {platform}… and random variables {random1} (a different line per video).', '{chapters}: automatic chapters from subtitles (YouTube rules: 00:00, ≥ 3 chapters).', 'The post text is fixed once – re-posts and other platforms get the same title.']],
        ['Posting schedule', 'Post every N hours between From and To: each video gets a slot. YouTube receives it right away as Private and makes it public on time (even with your PC off). The Posting schedule tab lets you Post now or Remove from schedule.'],
        ['YouTube quota', 'Each Google project has a daily upload limit. When it is reached the app keeps the file and retries after the reset (midnight Pacific time) – no video is lost.'],
      ],
      faq: [['Do I pay for the YouTube API?', 'No. A Google Cloud project is free; only the number of uploads per day is limited.'], ['Will uploads via the API be locked?', 'Projects Google has not verified may have videos set to Private – follow the connection guide to apply for verification, or use it for your own channel as Private / Unlisted.']],
      cta: 'Settings › Upload & publish, rules (YouTube upload, title templates, Post every … hours), Posting schedule tab.',
    },
  },
  {
    id: 'best-time', topic: 'dang-video', icon: 'trending-up', web: false, rel: ['yt-schedule', 'multi-post', 'thumb'],
    vi: {
      slug: 'gio-dang-video-youtube-tot-nhat', name: 'Giờ đăng video YouTube tốt nhất',
      title: 'Giờ đăng video YouTube tốt nhất cho kênh của bạn – dựa trên dữ liệu thật',
      desc: 'Không có giờ vàng chung cho mọi kênh. Cách tìm khung giờ video kênh bạn được xem nhiều nhất trong 24 giờ đầu và để app tự đăng vào các giờ đó.',
      lead: 'Các bảng "giờ đăng tốt nhất" trên mạng là trung bình của hàng triệu kênh khác. Khán giả của bạn có thể xem vào giờ hoàn toàn khác – cách đúng là đo trên chính video của kênh.',
      s: [
        ['App đo thế nào', ['Sau khi đăng, tVideoAuto hỏi YouTube lượt xem của từng video sau 24 giờ và 7 ngày.', 'So mỗi video với mức trung vị của kênh, làm mượt theo giờ (±2 giờ) và theo thứ trong tuần.', 'Cần ít nhất 20 video YouTube đã có lượt xem – chưa đủ thì vẫn đăng theo lưới cách đều.']],
        ['Xem bản đồ giờ đăng', 'Thẻ Lịch đăng › Giờ đăng tốt nhất: bản đồ giờ × thứ, ô càng đậm càng nhiều lượt xem 24 giờ đầu; chọn từng kênh YouTube để xem riêng.'],
        ['Để app tự chọn giờ', { ol: ['Quy tắc › Lịch đăng: đặt Đăng mỗi … giờ, khung Từ – Đến.', 'Tích Chọn giờ theo dữ liệu (giờ đăng tốt nhất).', 'Video mới được xếp vào các giờ tốt nhất trong khung – YouTube tự công khai đúng giờ.'] }],
      ],
      faq: [['Giờ đăng ảnh hưởng nhiều không?', 'Ảnh hưởng chủ yếu tới lượt xem những giờ đầu (thông báo, đề xuất ban đầu). Nội dung, tiêu đề và ảnh bìa vẫn quan trọng hơn.'], ['Bật Theo dõi lượt xem ở đâu?', 'Cài đặt › Tải lên & đăng › Theo dõi lượt xem sau khi đăng – chỉ tính video đăng qua tVideoAuto.']],
      cta: 'Theo dõi lượt xem sau khi đăng, bản đồ Giờ đăng tốt nhất (thẻ Lịch đăng), quy tắc Chọn giờ theo dữ liệu.',
    },
    en: {
      slug: 'best-time-to-post-on-youtube', name: 'Best time to post on YouTube',
      title: 'The best time to post on YouTube for your channel – based on real data',
      desc: 'There is no golden hour for every channel. Find when your videos get the most first-day views and let the app post at those times.',
      lead: '"Best time to post" charts online average millions of other channels. Your audience may watch at completely different hours – the right way is to measure your own channel\'s videos.',
      s: [
        ['How the app measures', ['After posting, tVideoAuto asks YouTube for each video\'s views after 24 hours and 7 days.', 'It compares each video with the channel\'s median and smooths by hour (±2 h) and weekday.', 'It needs at least 20 YouTube videos with view data – until then posts use an evenly spaced grid.']],
        ['See the posting-time map', 'Posting schedule › Best time to post: an hour × weekday map, darker cells = more first-24-hour views; pick a YouTube channel to see it alone.'],
        ['Let the app pick the times', { ol: ['Rule › Posting schedule: set Post every … hours and the From – To window.', 'Tick Pick times from data (best time to post).', 'New videos are placed into the best hours in the window – YouTube publishes on time.'] }],
      ],
      faq: [['Does posting time matter much?', 'Mostly for views in the first hours (notifications, initial recommendations). Content, titles and thumbnails still matter more.'], ['Where do I turn on view tracking?', 'Settings › Upload & publish › Track post-upload views – only videos posted through tVideoAuto count.']],
      cta: 'Track post-upload views, the Best time to post map (Posting schedule tab), the Pick times from data rule option.',
    },
  },
  {
    id: 'multi-post', topic: 'dang-video', icon: 'cloud-upload', web: false, rel: ['yt-schedule', 'vertical', 'cleanup'],
    vi: {
      slug: 'dang-mot-video-len-nhieu-nen-tang', name: 'Đăng một video lên nhiều nền tảng',
      title: 'Đăng một video lên YouTube, Facebook, Instagram Reels, TikTok cùng lúc',
      desc: 'Một quy tắc đăng video lên YouTube, Facebook Page, Instagram Reels, TikTok, Vimeo, Telegram, chép lên Google Drive, OneDrive, FTP – có chống đăng trùng.',
      lead: 'Mỗi nền tảng một trang tải lên, một ô tiêu đề, một giới hạn riêng. Gom vào một quy tắc: video xong là lên đủ nơi bạn chọn, cùng một tiêu đề, và không đăng trùng cái đã đăng.',
      s: [
        ['Nơi đăng hỗ trợ', ['YouTube (nhiều kênh), Facebook Page (video + Reels), Instagram Reels (tài khoản Business nối Page), TikTok (Hộp thư nháp hoặc Đăng thẳng).', 'Vimeo, Dailymotion, PeerTube, kênh Telegram.', 'Chép file lên Google Drive, OneDrive, Dropbox, FTP, SFTP (lưu trữ).']],
        ['Thiết lập', { ol: ['Cài đặt › Tải lên & đăng › Thêm tài khoản cho từng nền tảng (khoá lưu mã hoá trên máy).', 'Quy tắc › Nơi đăng: tích các tài khoản; Lịch đăng nếu muốn rải giờ.', 'Gắn quy tắc cho kênh theo dõi, hoặc Lịch sử / Thư viện › Tải lên / đăng cho video có sẵn.'] }],
        ['Không đăng trùng nội dung', 'Trước khi đăng, app so dấu vân tay hình ảnh với video đã đăng lên cùng tài khoản – nhận ra cả bản cắt bớt, đổi độ phân giải. Trùng thì không đăng và báo rõ; muốn đăng vẫn được bằng "Vẫn đăng dù trùng nội dung". Bản ghi live trùng có thể tự vào Thùng rác.'],
      ],
      faq: [['TikTok có cho đăng thẳng công khai không?', 'Ứng dụng TikTok chưa được duyệt chỉ đăng được ở chế độ Chỉ mình tôi hoặc vào Hộp thư nháp để bạn đăng từ app – tVideoAuto tự chọn đúng chế độ TikTok cho phép.'], ['Một nơi lỗi thì sao?', 'Nơi khác vẫn đăng; nơi lỗi ghi vào Lịch sử, file giữ lại để đăng tiếp chỉ những nơi còn thiếu.']],
      cta: 'Cài đặt › Tải lên & đăng (tài khoản), quy tắc › Nơi đăng, Kiểm tra trùng nội dung, Lịch sử › Tải lên / đăng.',
    },
    en: {
      slug: 'post-one-video-to-many-platforms', name: 'Post one video to many platforms',
      title: 'Post one video to YouTube, Facebook, Instagram Reels and TikTok at once',
      desc: 'One rule posts a video to YouTube, a Facebook Page, Instagram Reels, TikTok, Vimeo and Telegram and copies it to Drive or FTP – with duplicate checks.',
      lead: 'Every platform has its own upload page, title box and limits. Put them in one rule: a finished video goes everywhere you chose, with the same title, and never re-posts what was already posted.',
      s: [
        ['Supported destinations', ['YouTube (several channels), Facebook Page (video + Reels), Instagram Reels (Business account linked to a Page), TikTok (Inbox drafts or Direct post).', 'Vimeo, Dailymotion, PeerTube, Telegram channels.', 'File copies to Google Drive, OneDrive, Dropbox, FTP, SFTP (archive).']],
        ['Setup', { ol: ['Settings › Upload & publish › Add account for each platform (keys stored encrypted on your computer).', 'Rule › Destinations: tick the accounts; add a Posting schedule to spread times.', 'Attach the rule to watched channels, or History / Library › Upload / publish for existing videos.'] }],
        ['No duplicate posts', 'Before posting the app compares a visual fingerprint with videos already posted to the same account – it catches trimmed or resized copies. Duplicates are not posted and are reported; post anyway with "Post even if duplicate content". Duplicate live recordings can go to the Trash automatically.'],
      ],
      faq: [['Can TikTok posts go public directly?', 'TikTok apps not yet audited can only post as Only me or to the Inbox for you to finish in the app – tVideoAuto picks the mode TikTok allows.'], ['What if one destination fails?', 'The others still post; the failure is recorded in History and the file is kept so only the missing destinations are retried.']],
      cta: 'Settings › Upload & publish (accounts), Rule › Destinations, duplicate content check, History › Upload / publish.',
    },
  },
  {
    id: 'monetize', topic: 'dang-video', icon: 'circle-dollar-sign', web: false, rel: ['yt-schedule', 'multi-post', 'thumb'],
    vi: {
      slug: 'bat-kiem-tien-video-youtube-dang-tu-dong', name: 'Bật kiếm tiền cho video đăng tự động',
      title: 'Video đăng tự động lên YouTube có tự bật kiếm tiền không? Cách làm đúng',
      desc: 'YouTube Data API không cho bật quảng cáo từng video. Cách dùng Tải lên mặc định trong YouTube Studio, tự đánh giá nội dung và tránh bị coi là nội dung dùng lại.',
      lead: 'Kênh đã bật kiếm tiền, video đăng qua công cụ tự động có tự có quảng cáo không? Câu trả lời nằm ở cài đặt mặc định của YouTube Studio – và ở việc nội dung có phải của bạn không.',
      s: [
        ['API làm được gì, không làm được gì', ['YouTube Data API (công cụ đăng tự động dùng) đăng video, tiêu đề, mô tả, playlist, giờ công khai, ảnh bìa, phụ đề – nhưng không có trường bật / tắt quảng cáo cho kênh thường.', 'Cài đặt quảng cáo từng video qua API chỉ dành cho đối tác quản lý nội dung (tài khoản CMS – Partner API).', 'Vì vậy không công cụ nào "bật kiếm tiền" thay bạn bằng API thường.']],
        ['Đặt mặc định trong YouTube Studio', { ol: ['YouTube Studio › Cài đặt › Tải lên mặc định › thẻ Kiếm tiền: Bật, chọn loại quảng cáo.', 'Đăng thử 1 video qua tVideoAuto rồi mở Studio › Nội dung › video › Kiếm tiền để kiểm tra mặc định có được áp dụng.', 'Hoàn tất Tự đánh giá nội dung (bảng câu hỏi mức phù hợp quảng cáo) trong Studio – chưa đánh giá thường chỉ có quảng cáo hạn chế.'] }],
        ['Nội dung dùng lại', 'Video tải lại từ kênh khác (live TikTok, video của người khác) thường bị từ chối kiếm tiền theo chính sách nội dung dùng lại, kênh có thể bị gỡ khỏi Chương trình Đối tác. Chỉ bật kiếm tiền cho nội dung bạn sở hữu hoặc có quyền – tVideoAuto có Kiểm tra trùng nội dung để tránh tự đăng trùng chính video của mình.'],
      ],
      faq: [['Có cách nào bật kiếm tiền hàng loạt không?', 'Trong YouTube Studio › Nội dung: chọn nhiều video › Chỉnh sửa › Kiếm tiền. Việc này làm trong Studio, không qua API.'], ['Video lên ở Riêng tư rồi tự công khai có ảnh hưởng kiếm tiền không?', 'Không – YouTube kiểm tra video trong lúc ở Riêng tư; khi tới giờ công khai, quảng cáo theo cài đặt kiếm tiền của video.']],
      cta: 'Đăng YouTube theo quy tắc, ảnh bìa tự động, Kiểm tra trùng nội dung; kiếm tiền đặt trong YouTube Studio.',
    },
    en: {
      slug: 'monetization-for-auto-uploaded-youtube-videos', name: 'Monetization for auto-uploaded videos',
      title: 'Do auto-uploaded YouTube videos get monetization turned on? Doing it right',
      desc: 'The YouTube Data API cannot turn ads on per video. Use Upload defaults in YouTube Studio, complete self-certification and avoid being treated as reused content.',
      lead: 'Your channel is monetized – will videos posted by an automation tool show ads by themselves? The answer is in YouTube Studio\'s defaults – and in whether the content is yours.',
      s: [
        ['What the API can and cannot do', ['The YouTube Data API (what upload tools use) sets the video, title, description, playlist, publish time, thumbnail and captions – but has no ads on / off field for regular channels.', 'Per-video ad settings via API are only for content-owner partners (CMS accounts – Partner API).', 'So no tool can "turn on monetization" for you through the normal API.']],
        ['Set defaults in YouTube Studio', { ol: ['YouTube Studio › Settings › Upload defaults › Monetization tab: On, choose ad types.', 'Post one test video through tVideoAuto, then open Studio › Content › the video › Monetization to check the default was applied.', 'Complete Self-certification (the ad-suitability questionnaire) in Studio – unrated videos usually get limited ads.'] }],
        ['Reused content', 'Videos re-uploaded from other channels (TikTok lives, other people\'s videos) are usually denied monetization under the reused content policy, and the channel can be removed from the Partner Program. Only monetize content you own or have rights to – tVideoAuto\'s duplicate check keeps you from re-posting your own videos by accident.'],
      ],
      faq: [['Can I turn on monetization in bulk?', 'In YouTube Studio › Content: select videos › Edit › Monetization. This is done in Studio, not through the API.'], ['Does uploading as Private and auto-publishing affect monetization?', 'No – YouTube checks the video while it is private; at publish time ads follow the video\'s monetization settings.']],
      cta: 'YouTube publishing by rule, auto thumbnails, duplicate content check; monetization is set in YouTube Studio.',
    },
  },
  /* ───── Xử lý video ───── */
  {
    id: 'vertical', topic: 'xu-ly', icon: 'smartphone', web: false, rel: ['highlights', 'subs', 'thumb'],
    vi: {
      slug: 'chuyen-video-ngang-thanh-doc-9-16', name: 'Chuyển video ngang thành dọc 9:16',
      title: 'Chuyển video ngang 16:9 thành dọc 9:16 cho Shorts, Reels, TikTok – không mất nét',
      desc: 'Cắt khung 9:16 đúng giữa, nền mờ hoặc viền, đổi 1080×1920, tăng tốc, cắt đầu đuôi – xem trước kết quả từng khung hình rồi xử lý hàng loạt bằng một chuỗi bước.',
      lead: 'Video ngang đăng lên Shorts, Reels, TikTok sẽ bị viền đen to hoặc chữ nhỏ xíu. Chuyển sang khung dọc 9:16 đúng cách để nội dung chính nằm giữa màn hình điện thoại.',
      s: [
        ['Các cách chuyển dọc', ['Cắt khung (crop) 9:16: lấy phần giữa – hợp với video có người nói ở giữa.', 'Nền mờ: giữ nguyên khung ngang, phía trên – dưới là chính video phóng to làm mờ – không mất nội dung hai bên.', 'Đổi cỡ 1080×1920 để đúng chuẩn các nền tảng video ngắn.']],
        ['Làm trong thẻ Xử lý video', { ol: ['Kéo thả file vào thẻ Xử lý video (hoặc chọn từ Lịch sử / Thư viện).', 'Thêm bước: Cắt khung hình 9:16, Đổi cỡ 1080, Tốc độ, Cắt đoạn đầu / cuối…', 'Xem trước kết quả: ảnh GỐC / KẾT QUẢ, khung đầu – khung cuối, thời lượng ra.', 'Lưu thành mẫu để dùng lại, bấm XỬ LÝ – mọi bước gộp trong một lần nén.'] }],
        ['Tự động cho mọi video', 'Đặt chuỗi bước vào quy tắc (Xử lý thêm sau khi tải), có tuỳ chọn giữ bản gốc. Dòng lệnh: tVideoAuto-cli --process "crop=9:16;scale=1080" <file>.'],
      ],
      faq: [['Có mất chất lượng không?', 'Đổi khung hình phải mã hoá lại; app gộp mọi bước vào một lần nén để giữ chất lượng tốt nhất. Cắt / nối thuần thì không nén lại.'], ['Xử lý được nhiều file một lúc không?', 'Được – thêm nhiều file vào danh sách, mỗi file có thể có chuỗi riêng.']],
      cta: 'Thẻ Xử lý video (chuỗi bước, Xem trước kết quả, mẫu), quy tắc Xử lý thêm sau khi tải, --process.',
    },
    en: {
      slug: 'convert-horizontal-video-to-vertical-9-16', name: 'Convert horizontal video to 9:16',
      title: 'Convert 16:9 horizontal video to vertical 9:16 for Shorts, Reels, TikTok',
      desc: 'Centre-crop to 9:16 or use a blurred background, resize to 1080×1920, speed up, trim – preview the result, then batch-process with one chain of steps.',
      lead: 'Horizontal videos on Shorts, Reels or TikTok get huge black bars or tiny text. Convert them to vertical 9:16 properly so the main subject sits in the middle of the phone screen.',
      s: [
        ['Ways to go vertical', ['Crop 9:16: keep the centre – good when someone talks in the middle.', 'Blurred background: keep the full horizontal frame, with an enlarged blurred copy above and below – nothing on the sides is lost.', 'Resize to 1080×1920 to match short-video platforms.']],
        ['In the Video tools tab', { ol: ['Drop files into Video tools (or send them from History / Library).', 'Add steps: Crop 9:16, Resize 1080, Speed, Trim start / end…', 'Preview: ORIGINAL / RESULT frames, first and last frame, output length.', 'Save as a preset, click PROCESS – all steps run in a single encode.'] }],
        ['Automatically for every video', 'Put the chain in a rule (Extra processing after download), optionally keeping the original. Command line: tVideoAuto-cli --process "crop=9:16;scale=1080" <file>.'],
      ],
      faq: [['Is quality lost?', 'Changing the frame requires re-encoding; the app combines every step into one encode for the best quality. Plain cuts / joins are not re-encoded.'], ['Can I process many files at once?', 'Yes – add several files; each can have its own chain.']],
      cta: 'Video tools tab (step chain, Preview, presets), the Extra processing rule option, --process.',
    },
  },
  {
    id: 'subs', topic: 'xu-ly', icon: 'captions', web: false, rel: ['vertical', 'yt-schedule', 'yt-hd'],
    vi: {
      slug: 'tao-phu-de-tieng-viet-tu-dong', name: 'Tạo phụ đề tiếng Việt tự động',
      title: 'Tạo phụ đề tiếng Việt tự động cho video, chương YouTube – chạy ngay trên máy',
      desc: 'Nhận dạng giọng nói bằng whisper.cpp ngay trên máy: xuất SRT, ghi cứng phụ đề, tải phụ đề lên YouTube, tạo chương {chapters} – âm thanh không gửi đi đâu.',
      lead: 'Phần lớn người xem video ngắn tắt tiếng. Phụ đề giúp giữ chân người xem và giúp YouTube hiểu nội dung – mà không cần gõ tay hay gửi file lên dịch vụ trên mạng.',
      s: [
        ['Cài một lần', { ol: ['Cài đặt › Công cụ › Mô hình nhận dạng giọng nói: chọn Nhanh (base), Cân bằng (small – khuyên dùng) hoặc Chính xác nhất.', 'Chọn ngôn ngữ nói (Tiếng Việt, English… hoặc Tự nhận ra).', 'Bấm Tải mô hình / cài whisper.cpp – mô hình lưu trong thư mục dữ liệu, chạy ngoại tuyến.'] }],
        ['Ba cách dùng phụ đề', ['File .srt cạnh video (bước subs=srt ở Xử lý video).', 'Ghi cứng chữ vào hình (subs=burn) – hợp với Shorts, Reels, TikTok.', 'Quy tắc Tải phụ đề lên YouTube: phụ đề chuẩn của YouTube, người xem bật / tắt được.']],
        ['Chương YouTube tự động', 'Thêm {chapters} vào mẫu mô tả: app chia chương từ phụ đề theo đúng luật YouTube (bắt đầu 00:00, ít nhất 3 chương, mỗi chương ≥ 10 giây) – không đủ điều kiện thì để trống.'],
      ],
      faq: [['Có tốn phí hay cần Internet không?', 'Không. whisper.cpp chạy trên máy bạn; chỉ cần mạng để tải mô hình lần đầu.'], ['Độ chính xác tiếng Việt thế nào?', 'Mô hình Cân bằng / Chính xác nhất cho kết quả tốt với giọng rõ, ít nhạc nền; nên xem lại tên riêng trước khi ghi cứng.']],
      cta: 'Cài đặt › Công cụ (mô hình), bước subs ở Xử lý video, quy tắc Tải phụ đề lên YouTube, biến {chapters}.',
    },
    en: {
      slug: 'auto-generate-subtitles-for-videos', name: 'Auto-generate subtitles',
      title: 'Auto-generate subtitles and YouTube chapters for your videos – fully offline',
      desc: 'Speech recognition with whisper.cpp on your PC: export SRT, burn in subtitles, upload captions to YouTube and build {chapters} – audio never leaves your PC.',
      lead: 'Most short-video viewers watch muted. Subtitles keep them watching and help YouTube understand the content – without typing or uploading files to an online service.',
      s: [
        ['Set up once', { ol: ['Settings › Tools › Speech recognition model: Fast (base), Balanced (small – recommended) or Most accurate.', 'Pick the spoken language (English, Vietnamese… or Auto-detect).', 'Click Get model / install whisper.cpp – the model lives in the data folder and runs offline.'] }],
        ['Three ways to use subtitles', ['An .srt next to the video (subs=srt step in Video tools).', 'Burned into the picture (subs=burn) – ideal for Shorts, Reels, TikTok.', 'Rule option Upload subtitles to YouTube: standard YouTube captions viewers can toggle.']],
        ['Automatic YouTube chapters', 'Add {chapters} to the description template: the app builds chapters from the subtitles following YouTube\'s rules (start at 00:00, at least 3 chapters, each ≥ 10 seconds) – otherwise it stays empty.'],
      ],
      faq: [['Does it cost money or need the Internet?', 'No. whisper.cpp runs on your computer; the Internet is only needed to download the model once.'], ['How accurate is it?', 'The Balanced / Most accurate models do well with clear speech and little music; check names before burning subtitles in.']],
      cta: 'Settings › Tools (model), the subs step in Video tools, Upload subtitles to YouTube, the {chapters} variable.',
    },
  },
  {
    id: 'thumb', topic: 'xu-ly', icon: 'image-plus', web: false, rel: ['yt-schedule', 'best-time', 'vertical'],
    vi: {
      slug: 'tao-anh-bia-youtube-tu-dong', name: 'Tạo ảnh bìa YouTube tự động',
      title: 'Tạo ảnh bìa YouTube tự động từ khung hình đẹp nhất của video',
      desc: 'Tự chọn khung hình nét, sáng, có nội dung (bỏ khung đen, khung một màu), thêm chữ tiêu đề, xuất 1280×720 và đặt làm ảnh bìa YouTube ngay sau khi đăng.',
      lead: 'Ảnh bìa mặc định YouTube chọn thường là khung mờ hoặc chuyển cảnh. Một ảnh bìa rõ nét, có chữ, làm tự động cho mọi video giúp kênh nhìn đồng bộ hơn mà không tốn công thiết kế.',
      s: [
        ['App chọn khung thế nào', ['Lấy 16 mốc rải đều + các khoảnh khắc sôi động nhất của video.', 'Chấm điểm độ nét × tương phản × độ sáng, loại khung đen, trắng, một màu.', 'Dựng ảnh 1280×720: nền là chính khung đó làm mờ, chữ phông Exo 2 đậm, tự xuống dòng tối đa 3 dòng.']],
        ['Bật cho quy tắc', { ol: ['Quy tắc › phần YouTube: tích Ảnh bìa tự động.', 'Chữ trên ảnh bìa: để {title} hoặc câu riêng (trống = không chữ).', 'Đăng xong app đặt ảnh bìa qua API (cần kênh đã xác minh số điện thoại để dùng ảnh bìa tuỳ chỉnh).'] }],
        ['Tạo riêng một ảnh', 'Dòng lệnh: tVideoAuto-cli --thumb video.mp4 --text "Tiêu đề" --out bia.jpg – tiện thử nhiều câu chữ trước khi đăng.'],
      ],
      faq: [['Vì sao đặt ảnh bìa báo lỗi 403?', 'Kênh chưa được phép dùng ảnh bìa tuỳ chỉnh – vào youtube.com/verify xác minh số điện thoại.'], ['Có làm ảnh bìa cho video dọc không?', 'Có – nền mờ lấp đầy khung 16:9, hình dọc nằm giữa, chữ không đè lên mặt người.']],
      cta: 'Quy tắc › Ảnh bìa tự động + Chữ trên ảnh bìa; dòng lệnh --thumb.',
    },
    en: {
      slug: 'auto-generate-youtube-thumbnails', name: 'Auto-generate YouTube thumbnails',
      title: 'Auto-generate YouTube thumbnails from the best frame of each video',
      desc: 'Picks a sharp, bright frame (no black or single-colour frames), adds title text, exports 1280×720 and sets it as the YouTube thumbnail after upload.',
      lead: 'YouTube\'s default thumbnail is often a blurry or transition frame. A clear thumbnail with text, made automatically for every video, keeps the channel consistent without design work.',
      s: [
        ['How the frame is chosen', ['16 evenly spaced points plus the video\'s most exciting moments.', 'Scored on sharpness × contrast × brightness, dropping black, white and single-colour frames.', 'Built at 1280×720: a blurred copy of the frame as background, bold Exo 2 text wrapped to at most 3 lines.']],
        ['Turn it on in a rule', { ol: ['Rule › YouTube section: tick Auto thumbnail.', 'Thumbnail text: {title} or your own line (empty = no text).', 'After upload the app sets it via the API (custom thumbnails need a phone-verified channel).'] }],
        ['Make one on its own', 'Command line: tVideoAuto-cli --thumb video.mp4 --text "Title" --out cover.jpg – handy for trying wording before posting.'],
      ],
      faq: [['Why does setting the thumbnail fail with 403?', 'The channel is not allowed custom thumbnails yet – verify your phone number at youtube.com/verify.'], ['Does it work for vertical videos?', 'Yes – a blurred background fills the 16:9 frame with the vertical picture centred, text kept off faces.']],
      cta: 'Rule › Auto thumbnail + Thumbnail text; command line --thumb.',
    },
  },
  /* ───── Theo dõi kênh & lưu trữ ───── */
  {
    id: 'watch-new', topic: 'quan-ly', icon: 'radio', web: false, rel: ['tiktok-live', 'tiktok-dl', 'library'],
    vi: {
      slug: 'tu-dong-tai-video-moi-cua-kenh', name: 'Tự động tải video mới của kênh',
      title: 'Tự động tải video mới của kênh TikTok, YouTube, Facebook về máy',
      desc: 'Theo dõi nhiều kênh: app tự kiểm tra và tải video mới theo lịch, bỏ qua video đã có, xếp thư mục theo kênh / nhóm, báo qua Telegram, nhập kênh từ CSV.',
      lead: 'Lưu trữ kênh của chính bạn, của khách hàng hay của đội nhóm mà phải vào từng kênh kiểm tra mỗi ngày thì rất dễ sót. Một bảng kênh theo dõi làm thay việc đó.',
      s: [
        ['Thêm kênh', { ol: ['Thẻ Kênh theo dõi › Thêm kênh: dán link kênh (TikTok, YouTube, Facebook Page, Instagram…), bật Video mới và / hoặc Live.', 'Đặt Nhóm, thư mục, tên file riêng nếu cần; chọn quy tắc xử lý.', 'Nhiều kênh: Nhập CSV (mẫu docs/kenh-mau.csv) hoặc Lịch sử › chọn video › Theo dõi kênh.'] }],
        ['Lịch và tần suất', ['Lập lịch tải video mới (VD 01:00–06:00 lúc mạng rảnh); live luôn kiểm tra theo chu kỳ riêng.', 'Lịch theo dõi theo thứ / giờ (T2–T6 18:00–23:59…) và khung giờ riêng từng kênh.', 'App giãn cách, nghỉ khi nền tảng báo gọi quá dày – không cố vượt giới hạn.']],
        ['Không tải trùng', 'Mỗi video ghi vào archive và Lịch sử theo khoá video (cùng video dù khác dạng link) – kênh đăng lại, đổi link vẫn không tải hai lần. Nút Tải toàn bộ kênh để lấy cả video cũ, bỏ qua video đã có.'],
      ],
      faq: [['Máy tắt thì có tải không?', 'Không – chạy trên máy chủ / NAS bằng tVideoAuto-cli --watch nếu cần 24/7, hoặc bật Khởi động cùng máy tính.'], ['Có giới hạn số kênh không?', 'Không giới hạn cứng; nhiều kênh thì nên tăng khoảng kiểm tra để tránh bị nền tảng giới hạn tần suất.']],
      cta: 'Thẻ Kênh theo dõi (Video mới, Live, Nhóm, CSV), Lập lịch tải video mới, Khởi động cùng máy, --watch.',
    },
    en: {
      slug: 'auto-download-new-channel-videos', name: 'Auto-download new channel videos',
      title: 'Automatically download new videos from TikTok, YouTube and Facebook channels',
      desc: 'Watch many channels: new uploads download on a schedule, existing ones are skipped, files are sorted by channel / group, with Telegram alerts and CSV import.',
      lead: 'Archiving your own channels, clients\' or your team\'s by checking each one every day is easy to miss. A watched-channels table does it for you.',
      s: [
        ['Add channels', { ol: ['Watched channels › Add channel: paste a channel link (TikTok, YouTube, Facebook Page, Instagram…), turn on New videos and / or Live.', 'Set a Group, custom folder and file name if needed; pick a processing rule.', 'Many channels: Import CSV (template docs/kenh-mau.csv) or History › select videos › Watch channels.'] }],
        ['Schedule and frequency', ['Schedule new-video downloads (e.g. 01:00–06:00 when the network is idle); lives keep their own check cycle.', 'Watch schedule by weekday / time (Mon–Fri 18:00–23:59…) and per-channel hours.', 'The app spaces requests and backs off when a platform says too many requests – no limit dodging.']],
        ['No duplicates', 'Every video goes into the archive and History by its video key (same video even with a different link form) – re-posts or changed links are not downloaded twice. Download whole channel fetches older videos, skipping what you have.'],
      ],
      faq: [['Does it download when my PC is off?', 'No – run tVideoAuto-cli --watch on a server / NAS for 24/7, or turn on Start with the computer.'], ['Is there a channel limit?', 'No hard limit; with many channels increase the check interval so platforms do not rate-limit you.']],
      cta: 'Watched channels (New videos, Live, Groups, CSV), schedule new-video downloads, Start with the computer, --watch.',
    },
  },
  {
    id: 'library', topic: 'quan-ly', icon: 'folder-open', web: false, rel: ['cleanup', 'watch-new', 'vertical'],
    vi: {
      slug: 'quan-ly-thu-vien-video-tren-may', name: 'Quản lý thư viện video trên máy',
      title: 'Quản lý video trên máy: tìm nhanh, đổi tên hàng loạt, xếp thư mục',
      desc: 'Thư viện quét mọi video trong máy: tìm tên không dấu, lọc thời gian / dung lượng, xem ảnh bìa, đổi tên hàng loạt theo mẫu, chuyển thư mục kèm phụ đề.',
      lead: 'Sau vài tháng tải và ghi live, video nằm rải ở Tải về, Desktop, thư mục lưu – tên file khó đọc. Thư viện gom tất cả vào một chỗ để tìm, đổi tên, sắp xếp và đăng lại.',
      s: [
        ['Tìm và lọc', ['Quét nền thư mục lưu, Video, Tải về, Màn hình nền (thêm thư mục khác ở Thư mục quét).', 'Tìm theo tên không cần dấu, lọc Hôm nay / 7 ngày / 30 ngày, theo dung lượng, theo nguồn (đã tải bằng tVideoAuto / thư mục khác).', 'Kiểu xem thẻ có ảnh bìa, nhóm theo thư mục hoặc ngày.']],
        ['Đổi tên hàng loạt', 'Chọn nhiều video › Thao tác khác › Đổi tên theo mẫu: {name} {date} {channel} {title} {n} {random1}… xem trước tên cũ → tên mới, ảnh bìa và phụ đề cùng tên đổi theo, Lịch sử tự sửa đường dẫn.'],
        ['Chuyển thư mục, dọn bớt', 'Chuyển vào thư mục (khác ổ thì chép xong, so dung lượng rồi mới xoá bản cũ), Chuyển vào Thùng rác, Xuất CSV. Cần phân tích sâu hơn (file trùng, video đã đổi đuôi, thống kê theo loại / tuổi) thì nút Tìm nâng cao mở tFolderAudit.'],
      ],
      faq: [['Thư viện có tự xoá file không?', 'Không. Thư viện chỉ đọc; mọi thao tác xoá đều vào Thùng rác và hỏi trước.'], ['Đổi tên xong Lịch sử có còn đúng?', 'Có – Lịch sử được sửa theo đường dẫn mới để Mở file, Tải lên / đăng vẫn chạy.']],
      cta: 'Thẻ Thư viện (tìm, lọc, Đổi tên theo mẫu, Chuyển vào thư mục), Tìm nâng cao → tFolderAudit.',
    },
    en: {
      slug: 'manage-your-video-library', name: 'Manage your video library',
      title: 'Manage the videos on your computer: quick search, bulk rename, organise folders',
      desc: 'The Library scans every video on your PC: quick search, date / size filters, thumbnails, bulk rename by template, moving files with their subtitles and covers.',
      lead: 'After months of downloads and recorded lives, videos sit in Downloads, the Desktop and save folders with unreadable names. The Library brings them together to search, rename, organise and re-post.',
      s: [
        ['Search and filter', ['Background scan of the save folder, Videos, Downloads and the Desktop (add more under Scan folders).', 'Accent-insensitive name search, filters for Today / 7 / 30 days, size, and source (downloaded with tVideoAuto / other folders).', 'Card view with thumbnails, grouped by folder or date.']],
        ['Bulk rename', 'Select videos › More actions › Rename by template: {name} {date} {channel} {title} {n} {random1}… preview old → new names; same-name covers and subtitles follow, and History paths are updated.'],
        ['Move and tidy up', 'Move to folder (across drives it copies, compares sizes, then removes the original), Move to Trash, Export CSV. For deeper analysis (duplicates, renamed videos, stats by type / age) Advanced search opens tFolderAudit.'],
      ],
      faq: [['Does the Library delete files by itself?', 'No. It only reads; every delete goes to the Trash and asks first.'], ['Is History still right after renaming?', 'Yes – History is updated to the new paths so Open file and Upload / publish keep working.']],
      cta: 'Library tab (search, filters, Rename by template, Move to folder), Advanced search → tFolderAudit.',
    },
  },
  {
    id: 'cleanup', topic: 'quan-ly', icon: 'hard-drive', web: false, rel: ['library', 'live-merge', 'multi-post'],
    vi: {
      slug: 'o-dia-day-vi-luu-video', name: 'Ổ đĩa đầy vì lưu video',
      title: 'Ổ đĩa đầy vì video tải về, video ghi live: tự dọn an toàn sau khi đã đăng',
      desc: 'Ghi live và tải video làm ổ đầy rất nhanh. Cách tự dọn chỉ những video đã đăng xong, chuyển sang Drive / NAS trước khi xoá, giữ mức trống tối thiểu cho bản ghi.',
      lead: 'Một buổi live 2 giờ có thể nặng vài GB; ghi vài kênh mỗi ngày là ổ đầy sau một tuần – và bản ghi đang chạy sẽ hỏng giữa chừng. Đặt dọn tự động đúng cách để ổ luôn còn chỗ.',
      s: [
        ['Giữ chỗ cho bản ghi', 'Cài đặt › Tải xuống › Giữ trống tối thiểu: khi ổ lưu còn dưới mức này app không bắt đầu tải / ghi mới (kênh hiện "ổ lưu sắp đầy – chưa ghi") thay vì ghi rồi hỏng. Thanh Ổ lưu ở dưới cửa sổ cho biết còn bao nhiêu.'],
        ['Tự dọn ổ đĩa', { ol: ['Cài đặt › Tải xuống › Tự dọn ổ đĩa (hoặc bấm thanh Ổ lưu).', 'Chọn cách: chuyển vào Thùng rác, xoá hẳn, hoặc chép lên Google Drive / OneDrive / FTP rồi mới xoá.', 'Dọn khi đã đăng xong quá N ngày, hoặc khi ổ còn dưới N GB (cũ nhất trước).', 'Xem trước & dọn ngay để kiểm tra danh sách trước lần đầu.'] }, 'Chỉ dọn video đã đăng xong nằm trong thư mục lưu; video chưa đăng, đang chờ đăng, có khung giờ Lịch đăng không bao giờ bị dọn.'],
        ['Dọn rác khác trên máy', 'File tạm, cache trình duyệt, Windows Update, Zalo, cache AI: nút Dọn rác khác… mở tCleanKit (cùng hệ sinh thái tKit) – xem trước, cách ly, hoàn tác được. Muốn biết thư mục nào đang chiếm chỗ: tFolderAudit.'],
      ],
      faq: [['Chuyển vào Thùng rác có giải phóng dung lượng không?', 'Chưa – Thùng rác vẫn nằm trên ổ cho tới khi làm trống. Chọn Xoá hẳn hoặc chép lên lưu trữ nếu cần giải phóng ngay.'], ['Bản ghi live trùng có tự xoá không?', 'Bật Bản ghi live trùng nội dung: chuyển vào Thùng rác trong quy tắc – bản ghi trùng video đã đăng ở mọi nơi sẽ vào Thùng rác.']],
      cta: 'Giữ trống tối thiểu, Tự dọn ổ đĩa, Dọn rác khác… (tCleanKit), bản ghi live trùng → Thùng rác.',
    },
    en: {
      slug: 'disk-full-from-saved-videos', name: 'Disk full from saved videos',
      title: 'Disk full of downloaded and recorded videos? Clean up safely after posting',
      desc: 'Live recordings fill a drive fast. Automatically clean only fully posted videos, archive to Drive / NAS before deleting, keep free space for recordings.',
      lead: 'A 2-hour live can weigh several GB; recording a few channels a day fills a drive in a week – and the running recording breaks half-way. Set up automatic cleanup properly so there is always room.',
      s: [
        ['Keep room for recordings', 'Settings › Download › Keep at least free: below this the app starts no new downloads / recordings (channels show "storage almost full – not recording") instead of failing half-way. The Storage bar at the bottom shows what is left.'],
        ['Auto disk cleanup', { ol: ['Settings › Download › Auto disk cleanup (or click the Storage bar).', 'Pick an action: move to Trash, delete, or copy to Google Drive / OneDrive / FTP first, then delete.', 'Clean when fully posted more than N days ago, or when the drive drops below N GB (oldest first).', 'Use Preview & clean up now to check the list the first time.'] }, 'Only fully posted videos in the save folder are cleaned; unposted, waiting or scheduled videos are never touched.'],
        ['Other junk on the PC', 'Temp files, browser caches, Windows Update, Zalo, AI caches: Clean other junk… opens tCleanKit (same tKit family) – preview, quarantine, undo. To see which folders use the space: tFolderAudit.'],
      ],
      faq: [['Does moving to the Trash free space?', 'Not yet – the Trash stays on the drive until emptied. Choose Delete or archive copies if you need space right away.'], ['Are duplicate live recordings removed?', 'Turn on Duplicate live recordings: move to Trash in the rule – recordings that duplicate already posted videos everywhere go to the Trash.']],
      cta: 'Keep at least free, Auto disk cleanup, Clean other junk… (tCleanKit), duplicate live recordings → Trash.',
    },
  },
  /* ───── Đợt 2 (21/12/2026) ───── */
  {
    id: 'ig-dl', topic: 'tai-video', icon: 'smartphone', web: true, date: '2026-12-21', rel: ['tiktok-dl', 'fb-dl', 'audio'],
    vi: {
      slug: 'cach-tai-video-instagram-reels-threads', name: 'Tải video Instagram Reels, Threads',
      title: 'Cách tải video Instagram, Reels và Threads về máy – không cần đăng nhập',
      desc: 'Tải Reels, video bài viết Instagram và video Threads công khai bằng link chia sẻ: đúng độ phân giải, kèm ảnh bìa. Bài riêng tư thì dùng cookie ở bản máy tính.',
      lead: 'Instagram và Threads không có nút tải video. Với bài công khai chỉ cần link chia sẻ là lấy được file MP4 – không phải đăng nhập, không cài app trên điện thoại.',
      s: [
        ['Lấy link', { ol: ['Instagram: bấm ⋯ hoặc Chia sẻ › Sao chép liên kết (instagram.com/reel/…, /p/…, link /share/…).', 'Threads: bấm Chia sẻ › Sao chép liên kết (threads.net/@ten/post/…).', 'Link instagr.am, link chia sẻ rút gọn đều dùng được – tVideoAuto tự mở ra link thật.'] }],
        ['Tải bằng bản web', { ol: ['Mở tvideoauto.tinsoftware.net/instagram (hoặc /threads), dán link.', 'Trang đọc trang nhúng công khai của bài, hiện tiêu đề và các bản chất lượng – độ phân giải đo từ chính file, không đoán.', 'Bài có nhiều video (carousel): mỗi video một nút tải; có thêm ảnh bìa.'] }],
        ['Bài riêng tư, tài khoản khoá', 'Bản web chỉ tải bài công khai. Bản máy tính dùng cookie của tài khoản bạn đang xem được (Cài đặt › Đăng nhập & cookies, hoặc Trình duyệt trong app trên Windows) – không gửi mật khẩu đi đâu. Theo dõi tài khoản Instagram trong Kênh theo dõi để tự tải bài mới.'],
      ],
      faq: [['Tải Story Instagram được không?', 'Story cần đăng nhập và tự hết hạn sau 24 giờ – dùng bản máy tính với cookie của tài khoản xem được story đó.'], ['Vì sao báo "cần đăng nhập" với bài công khai?', 'Instagram đôi khi chặn trang nhúng theo vùng hoặc theo tài khoản. Thử lại sau ít phút, hoặc dùng bản máy tính với cookie.']],
      cta: 'Bản web: trang Instagram, Threads (dán link, nhiều video, ảnh bìa). Bản máy tính: cookie, Kênh theo dõi Instagram.',
    },
    en: {
      slug: 'download-instagram-reels-threads-videos', name: 'Download Instagram Reels & Threads',
      title: 'How to download Instagram videos, Reels and Threads videos – no sign-in',
      desc: 'Download public Reels, Instagram post videos and Threads videos from the share link, with real resolution and cover image. Private posts: use the desktop app.',
      lead: 'Instagram and Threads have no download button. For public posts the share link is enough to get the MP4 – no sign-in, no app to install on your phone.',
      s: [
        ['Get the link', { ol: ['Instagram: tap ⋯ or Share › Copy link (instagram.com/reel/…, /p/…, /share/… links).', 'Threads: tap Share › Copy link (threads.net/@name/post/…).', 'instagr.am and short share links work – tVideoAuto expands them for you.'] }],
        ['Download in the web version', { ol: ['Open tvideoauto.tinsoftware.net/en/instagram (or /en/threads) and paste the link.', 'The page reads the post\'s public embed and lists the qualities – resolution measured from the file itself, not guessed.', 'Posts with several videos (carousels) get one button per video, plus the cover image.'] }],
        ['Private posts, locked accounts', 'The web version only downloads public posts. The desktop app uses the cookies of an account that can see the post (Settings › Sign-in & cookies, or the in-app browser on Windows) – no password leaves your PC. Add an Instagram account to Watched channels to fetch new posts automatically.'],
      ],
      faq: [['Can I download Instagram Stories?', 'Stories need sign-in and expire after 24 hours – use the desktop app with cookies of an account that can see the story.'], ['Why does a public post say sign-in is required?', 'Instagram sometimes blocks the embed by region or account. Try again in a few minutes, or use the desktop app with cookies.']],
      cta: 'Web: Instagram and Threads pages (paste, multi-video, cover). Desktop: cookies, Instagram in Watched channels.',
    },
  },
  {
    id: 'x-dl', topic: 'tai-video', icon: 'video', web: true, date: '2026-12-21', rel: ['ig-dl', 'audio', 'library'],
    vi: {
      slug: 'tai-video-x-twitter-pinterest-telegram', name: 'Tải video X (Twitter), Pinterest, Telegram',
      title: 'Tải video X (Twitter), Pinterest, kênh Telegram công khai, Streamable, Imgur',
      desc: 'Tải video từ bài đăng X (Twitter) mọi độ phân giải, video Pinterest, bài kênh Telegram công khai, Streamable, Imgur – dán link là có file MP4.',
      lead: 'Ngoài TikTok, Facebook, YouTube, nhiều video hay nằm trên X, Pinterest hay kênh Telegram. Các nền tảng này đều có file MP4 công khai – chỉ cần đúng link bài đăng.',
      s: [
        ['Nền tảng và link dùng được', ['X (Twitter): x.com/<tên>/status/<số> – cả link fxtwitter, vxtwitter, fixupx (tự đổi về x.com). Có đủ các bản độ phân giải, cao nhất trước.', 'Pinterest: trang pin (pinterest.com/pin/…, pin.it/…).', 'Telegram: bài trong kênh công khai (t.me/<kênh>/<số>) – nhóm, chat riêng không tải được.', 'Streamable, Imgur: link trang video.']],
        ['Các bước', { ol: ['Dán link vào ô ở trang chính bản web – trang tự nhận nền tảng.', 'Chọn bản chất lượng (bản đầu là cao nhất), tải MP4 hoặc ảnh bìa.', 'Bài có nhiều video: mỗi video một nhóm nút, tên file thêm số thứ tự.'] }],
        ['Khi cần bản máy tính', 'Tài khoản X riêng tư, video cần đăng nhập, tải hàng loạt cả tài khoản, nền tảng khác (Reddit, Bluesky, Vimeo, Twitch, Bilibili…) – bản máy tính dùng yt-dlp hỗ trợ hàng nghìn trang và cookie của bạn.'],
      ],
      faq: [['Tải video trong Space hoặc livestream X được không?', 'Bản web chỉ tải video đăng trong bài. Live / Space dùng bản máy tính (nếu nền tảng có bản ghi công khai).'], ['Tải video nhóm Telegram riêng được không?', 'Không qua web. Bản web chỉ đọc trang nhúng công khai của kênh.']],
      cta: 'Bản web: X, Pinterest, Telegram, Streamable, Imgur. Bản máy tính: tài khoản riêng tư, tải hàng loạt, hàng nghìn trang khác.',
    },
    en: {
      slug: 'download-x-twitter-pinterest-telegram-videos', name: 'Download X (Twitter), Pinterest, Telegram videos',
      title: 'Download X (Twitter), Pinterest, public Telegram, Streamable and Imgur videos',
      desc: 'Download videos from X (Twitter) posts in every resolution, Pinterest pins, public Telegram channel posts, Streamable and Imgur – paste the link, get the MP4.',
      lead: 'Beyond TikTok, Facebook and YouTube, lots of good videos live on X, Pinterest or Telegram channels. They all have public MP4 files – you only need the right post link.',
      s: [
        ['Supported platforms and links', ['X (Twitter): x.com/<name>/status/<id> – fxtwitter, vxtwitter and fixupx links too (turned back into x.com). Every resolution, highest first.', 'Pinterest: pin pages (pinterest.com/pin/…, pin.it/…).', 'Telegram: posts in public channels (t.me/<channel>/<id>) – groups and private chats are not supported.', 'Streamable, Imgur: video page links.']],
        ['Steps', { ol: ['Paste the link into the box on the web version\'s home page – the platform is detected.', 'Pick a quality (the first is the highest), download the MP4 or the cover.', 'Posts with several videos get one group of buttons each, numbered file names.'] }],
        ['When you need the desktop app', 'Private X accounts, sign-in-only videos, downloading a whole account, other sites (Reddit, Bluesky, Vimeo, Twitch, Bilibili…) – the desktop app uses yt-dlp, which supports thousands of sites, with your own cookies.'],
      ],
      faq: [['Can I download Spaces or X livestreams?', 'The web version only gets videos posted in tweets. For lives / Spaces use the desktop app (when a public recording exists).'], ['Can I download from private Telegram groups?', 'Not through the web. The web version only reads a channel\'s public embed page.']],
      cta: 'Web: X, Pinterest, Telegram, Streamable, Imgur. Desktop: private accounts, bulk downloads, thousands of other sites.',
    },
  },
  {
    id: 'audio', topic: 'tai-video', icon: 'music', web: true, date: '2026-12-21', rel: ['tiktok-dl', 'yt-hd', 'lossless'],
    vi: {
      slug: 'tach-nhac-mp3-tu-video', name: 'Tách nhạc, âm thanh MP3 từ video',
      title: 'Tách nhạc, lấy âm thanh MP3 từ video TikTok, YouTube, Facebook – và file trên máy',
      desc: 'Lấy nhạc nền TikTok dạng MP3, âm thanh M4A của YouTube, Facebook ngay trên trình duyệt; đổi video trên máy sang MP3, M4A, WAV bằng bản máy tính.',
      lead: 'Cần đoạn nhạc nền, bản ghi âm buổi nói chuyện hay podcast từ video? Không cần tải cả video rồi tìm phần mềm chuyển đổi – lấy thẳng phần âm thanh.',
      s: [
        ['Trên trình duyệt (bản web)', ['TikTok: nút tải nhạc nền MP3 (bản nhạc gốc của video).', 'YouTube: âm thanh M4A / WebM mà YouTube đưa link trực tiếp.', 'Facebook: bản âm thanh riêng (M4A) khi video có.', 'Dán link như tải video – các nút âm thanh nằm cạnh nút tải video.']],
        ['Bằng bản máy tính', { ol: ['Ô Loại: chọn MP3, M4A hoặc WAV rồi TẢI XUỐNG – lấy âm thanh từ mọi trang yt-dlp hỗ trợ, cả playlist.', 'Video đã có trên máy: thẻ Xử lý video › bước Chuyển thành âm thanh (audio=mp3 / m4a / wav).', 'Bot Telegram: gửi "mp3 <link>" để máy nhà tải riêng âm thanh.'] }],
        ['Lưu ý bản quyền', 'Nhạc trong video thường thuộc bản quyền của người khác. Chỉ dùng để nghe riêng hoặc khi bạn có quyền – đăng lại nhạc có bản quyền dễ bị Content ID chặn hoặc tắt tiếng.'],
      ],
      faq: [['MP3 hay M4A tốt hơn?', 'M4A (AAC) thường là bản gốc nền tảng phát nên giữ chất lượng tốt nhất; MP3 tương thích mọi thiết bị. WAV không nén, file lớn – dùng khi cần chỉnh sửa.'], ['Lấy âm thanh có làm giảm chất lượng không?', 'Lấy bản M4A gốc thì không. Đổi sang MP3 / WAV là chuyển định dạng một lần.']],
      cta: 'Bản web: MP3 TikTok, M4A YouTube / Facebook. Bản máy tính: Loại MP3 / M4A / WAV, bước audio=mp3, lệnh "mp3" của bot Telegram.',
    },
    en: {
      slug: 'extract-mp3-audio-from-video', name: 'Extract MP3 audio from videos',
      title: 'Extract music and MP3 audio from TikTok, YouTube, Facebook videos – and local files',
      desc: 'Get TikTok background music as MP3 and YouTube / Facebook M4A audio right in the browser; convert local videos to MP3, M4A or WAV with the desktop app.',
      lead: 'Need the background music, a talk recording or a podcast from a video? No need to download the whole video and hunt for a converter – grab the audio directly.',
      s: [
        ['In the browser (web version)', ['TikTok: a download button for the background music as MP3 (the video\'s original sound).', 'YouTube: the M4A / WebM audio YouTube links directly.', 'Facebook: the separate audio track (M4A) when the video has one.', 'Paste the link as usual – the audio buttons sit next to the video ones.']],
        ['With the desktop app', { ol: ['Type: choose MP3, M4A or WAV, then DOWNLOAD – audio from every site yt-dlp supports, playlists too.', 'Videos already on your PC: Video tools › Convert to audio step (audio=mp3 / m4a / wav).', 'Telegram bot: send "mp3 <link>" and your home PC downloads the audio only.'] }],
        ['Copyright note', 'Music in videos usually belongs to someone else. Use it for personal listening or when you have the rights – re-posting copyrighted music easily gets blocked or muted by Content ID.'],
      ],
      faq: [['MP3 or M4A?', 'M4A (AAC) is usually the platform\'s original track, so quality is best; MP3 plays everywhere. WAV is uncompressed and large – use it for editing.'], ['Does extracting audio lose quality?', 'Taking the original M4A does not. Converting to MP3 / WAV is a single conversion.']],
      cta: 'Web: TikTok MP3, YouTube / Facebook M4A. Desktop: MP3 / M4A / WAV type, the audio=mp3 step, the Telegram bot "mp3" command.',
    },
  },
  {
    id: 'live-server', topic: 'ghi-live', icon: 'hard-drive', web: false, date: '2026-12-21', rel: ['tiktok-live', 'telegram', 'cleanup'],
    vi: {
      slug: 'ghi-livestream-24-7-tren-may-chu-nas', name: 'Ghi livestream 24/7 trên máy chủ, NAS',
      title: 'Ghi livestream 24/7 trên máy chủ, NAS, máy không màn hình – không bỏ lỡ buổi live nào',
      desc: 'Chạy tVideoAuto-cli --watch trên máy chủ Windows / Linux hoặc NAS để theo dõi kênh, ghi live và đăng tự động cả ngày đêm, điều khiển từ xa qua Telegram.',
      lead: 'Laptop tắt, máy ngủ, Windows tự khởi động lại để cập nhật – là lỡ buổi live. Một máy chạy liên tục (máy chủ nhỏ, NAS, máy tính cũ) với bản dòng lệnh giải quyết chuyện này.',
      s: [
        ['Cách chạy', { ol: ['Cài tVideoAuto (portable) lên máy chủ, mở bản giao diện một lần để thêm kênh, quy tắc, kết nối YouTube – hoặc chép thư mục dữ liệu từ máy bạn.', 'Chạy tVideoAuto-cli --watch: theo dõi kênh, ghi live, tải video mới, đăng, dọn ổ – cho tới khi tắt.', 'Cho chạy cùng hệ thống: Task Scheduler (Windows), systemd hoặc lệnh @reboot (Linux / NAS).'] }, { code: 'tVideoAuto-cli --watch' }],
        ['Điều khiển từ xa', ['Bot Telegram chạy cùng --watch: gửi link để tải, /tlive <link> để thêm kênh ghi live, /tjob xem đang làm gì.', 'Trợ lý AI (MCP từ xa): hỏi "kênh nào đang live?", "việc nào lỗi?" từ điện thoại.', 'Thông báo khi kênh bắt đầu live, khi ghi xong, khi hết hạn mức YouTube.']],
        ['Giữ máy chạy bền', ['Đặt Giữ trống tối thiểu và Tự dọn ổ đĩa (--watch chạy dọn mỗi 6 giờ).', 'Giới hạn Số livestream ghi cùng lúc theo băng thông mạng (mỗi luồng 1–4 Mbit/s).', 'yt-dlp tự cập nhật; ffmpeg mới để ghi được luồng H.265.']],
      ],
      faq: [['Có chạy trên Synology / QNAP được không?', 'Bản Linux x86-64 chạy được trên NAS có CPU Intel / AMD (qua SSH hoặc Docker); NAS chip ARM thì chưa có bản dựng sẵn.'], ['Máy chủ và máy cá nhân chạy cùng lúc có ghi trùng không?', 'Nên chỉ để một máy theo dõi một kênh. Mỗi máy chống trùng trong danh sách việc của chính nó, không biết máy kia đang ghi.']],
      cta: 'Bản dòng lệnh --watch, bot Telegram, MCP từ xa, Tự dọn ổ đĩa, Số livestream ghi cùng lúc.',
    },
    en: {
      slug: 'record-livestreams-24-7-on-server-nas', name: 'Record lives 24/7 on a server or NAS',
      title: 'Record livestreams 24/7 on a server, NAS or headless PC – never miss a live',
      desc: 'Run tVideoAuto-cli --watch on a Windows / Linux server or NAS to watch channels, record lives and publish around the clock, controlled remotely via Telegram.',
      lead: 'A laptop that sleeps, shuts down or reboots for Windows Update misses lives. One always-on machine (small server, NAS, old PC) with the command-line build fixes that.',
      s: [
        ['How to run it', { ol: ['Install tVideoAuto (portable) on the server and open the GUI once to add channels, rules and connect YouTube – or copy the data folder from your PC.', 'Run tVideoAuto-cli --watch: it watches channels, records lives, downloads new videos, publishes and cleans up until stopped.', 'Start it with the system: Task Scheduler (Windows), systemd or @reboot (Linux / NAS).'] }, { code: 'tVideoAuto-cli --watch' }],
        ['Remote control', ['The Telegram bot runs with --watch: send links to download, /tlive <link> to add a live channel, /tjob to see what is running.', 'AI assistant (remote MCP): ask "which channels are live?" or "which jobs failed?" from your phone.', 'Notifications when a live starts, a recording finishes or the YouTube quota runs out.']],
        ['Keep it running', ['Set Keep at least free and Auto disk cleanup (--watch cleans every 6 hours).', 'Limit Livestreams recorded at once to your bandwidth (1–4 Mbit/s per stream).', 'yt-dlp updates itself; a recent ffmpeg is needed for H.265 streams.']],
      ],
      faq: [['Does it run on Synology / QNAP?', 'The Linux x86-64 build runs on Intel / AMD NAS units (via SSH or Docker); ARM NAS units have no ready-made build yet.'], ['Will a server and my PC record the same live twice?', 'Watch each channel on one machine only. Each machine prevents duplicates within its own queue but cannot see the other.']],
      cta: 'Command-line --watch, Telegram bot, remote MCP, Auto disk cleanup, Livestreams recorded at once.',
    },
  },
  {
    id: 'random-title', topic: 'dang-video', icon: 'layers', web: false, date: '2026-12-21', rel: ['yt-schedule', 'best-time', 'multi-post'],
    vi: {
      slug: 'tieu-de-ngau-nhien-khi-dang-nhieu-video', name: 'Tiêu đề ngẫu nhiên khi đăng nhiều video',
      title: 'Đăng nhiều video không trùng tiêu đề: biến ngẫu nhiên và đo câu nào hiệu quả',
      desc: 'Mỗi video một tiêu đề, mô tả khác nhau bằng biến ngẫu nhiên {random1}, rồi xem câu nào cho lượt xem 24 giờ cao nhất để bỏ câu kém – tự động trong tVideoAuto.',
      lead: 'Đăng hằng ngày cùng một mẫu tiêu đề thì danh sách video nhìn lặp lại và khó biết câu nào thu hút. Biến ngẫu nhiên vừa đổi câu chữ, vừa cho bạn dữ liệu để chọn câu tốt.',
      s: [
        ['Biến ngẫu nhiên là gì', ['Mỗi biến là một danh sách giá trị, mỗi dòng một câu. VD {random1} = "hôm nay · sáng nay · bữa nay".', 'Mẫu tiêu đề "{channel} live {random1}" → "Shop A live sáng nay", lần sau "Shop A live bữa nay".', 'Dùng được ở thư mục, tên file, tiêu đề, mô tả, thẻ – mỗi chỗ lấy giá trị riêng.']],
        ['Thiết lập', { ol: ['Thẻ Quy tắc › Biến ngẫu nhiên: nhập các câu cho {random1}, {random2}…', 'Sửa quy tắc: chèn biến vào Tiêu đề, Mô tả (nút chèn biến có sẵn).', 'Tiêu đề chốt một lần lúc đăng – mọi nền tảng của lần đăng đó cùng một tiêu đề, đăng lại không bốc câu mới.'] }],
        ['Đo câu nào hiệu quả', 'Bật Theo dõi lượt xem sau khi đăng: hộp Biến ngẫu nhiên hiện lượt xem 24 giờ trung bình của từng câu. Nút Bỏ giá trị kém xoá các câu thấp hơn hẳn mức chung – để lại câu kéo được người xem.'],
      ],
      faq: [['Bản miễn phí dùng được mấy biến?', 'Một biến ({random1}). Từ {random2} trở đi là tính năng PRO (trong thời gian dùng thử Pro dùng được hết).'], ['Có phải "spam" tiêu đề không?', 'Không – mỗi video vẫn một tiêu đề đúng nội dung; biến chỉ đổi cách diễn đạt. Không nên chèn từ khoá không liên quan.']],
      cta: 'Quy tắc › Biến ngẫu nhiên, mẫu tiêu đề / mô tả, Theo dõi lượt xem sau khi đăng, Bỏ giá trị kém.',
    },
    en: {
      slug: 'random-titles-for-many-videos', name: 'Random titles for many videos',
      title: 'Post many videos without repeating titles: random variables and what works',
      desc: 'Give every video a different title and description with random variables like {random1}, then see which line gets the most 24-hour views and drop weak ones.',
      lead: 'Posting daily with one title template makes your video list look repetitive and hides which wording works. Random variables vary the wording and give you data to pick winners.',
      s: [
        ['What a random variable is', ['Each variable is a list of values, one per line. E.g. {random1} = "today · this morning · tonight".', 'Title template "{channel} live {random1}" → "Shop A live this morning", next time "Shop A live tonight".', 'Works in folders, file names, titles, descriptions and tags – each spot picks its own value.']],
        ['Setup', { ol: ['Rules › Random variables: enter lines for {random1}, {random2}…', 'Edit the rule: insert variables into Title and Description (insert-variable buttons are there).', 'The title is fixed once at posting – every platform of that post gets the same title, and re-posts do not pick a new line.'] }],
        ['See which lines work', 'Turn on Track post-upload views: the Random variables box shows the average 24-hour views of each line. Drop poor values removes lines that are clearly below the rest – keeping the ones that pull viewers.'],
      ],
      faq: [['How many variables are free?', 'One ({random1}). {random2} and up are PRO (all available during the Pro trial).'], ['Is this title spam?', 'No – each video still has a title that matches its content; variables only change the wording. Do not stuff unrelated keywords.']],
      cta: 'Rules › Random variables, title / description templates, Track post-upload views, Drop poor values.',
    },
  },
  {
    id: 'yt-quota', topic: 'dang-video', icon: 'triangle-alert', web: false, date: '2026-12-21', rel: ['yt-schedule', 'multi-post', 'monetize'],
    vi: {
      slug: 'het-han-muc-tai-len-youtube-api', name: 'Hết hạn mức tải lên YouTube (API)',
      title: 'Hết hạn mức tải lên YouTube (quotaExceeded, uploadLimitExceeded): vì sao và xử lý',
      desc: 'Đăng tự động báo hết hạn mức YouTube? Phân biệt hạn mức dự án Google và giới hạn của kênh, xem số thật trên Google Cloud, để video tự đăng lại sau giờ đặt lại.',
      lead: 'Công cụ đăng tự động dùng YouTube Data API, và API có hạn mức mỗi ngày. Hiểu đúng loại hạn mức đang chạm là biết nên chờ, đổi dự án hay xin tăng.',
      s: [
        ['Hai loại giới hạn', ['quotaExceeded – hạn mức của dự án Google Cloud (Client ID / Secret bạn nhập): số video tải lên mỗi ngày và số đơn vị truy vấn mỗi ngày, tính chung mọi kênh dùng khoá đó.', 'uploadLimitExceeded – giới hạn của riêng kênh YouTube (kênh mới, chưa xác minh thường thấp hơn).', 'Cả hai đặt lại lúc 0h giờ Thái Bình Dương (khoảng 14–15h giờ Việt Nam).']],
        ['tVideoAuto xử lý thế nào', ['Đếm số video đã tải lên hôm nay theo từng khoá – nhiều máy dùng chung khoá cộng chung một số.', 'Kết nối Google Cloud (tuỳ chọn) để đọc đúng số Video Uploads per day và Queries per day như trang Quotas.', 'Hết hạn mức: giữ file (không bao giờ xoá), hẹn tự tải lên lại sau giờ đặt lại 10 phút; nền tảng khác vẫn đăng bình thường.']],
        ['Muốn đăng nhiều hơn', { ol: ['Xem số thật: Cài đặt › Tải lên & đăng › Xem hạn mức trên Google Cloud.', 'Rải video bằng Lịch đăng thay vì dồn một lúc.', 'Xin tăng hạn mức / audit qua biểu mẫu YouTube API Services của Google – dự án chưa được duyệt chỉ đăng được Riêng tư.'] }],
      ],
      faq: [['Tạo thêm dự án Google để có thêm hạn mức được không?', 'Về kỹ thuật mỗi dự án có hạn mức riêng, nhưng chính sách YouTube API cấm chia nhỏ để lách hạn mức – nên xin tăng chính thức.'], ['Vì sao video lên ở Riêng tư dù đặt Công khai?', 'Dự án chưa qua audit của YouTube: mọi video tải lên qua API bị khoá ở Riêng tư. Gửi audit để đăng công khai.']],
      cta: 'Bảng tài khoản & hạn mức hôm nay, kết nối Google Cloud (--yt-quota), tự tải lên lại sau giờ đặt lại, Lịch đăng.',
    },
    en: {
      slug: 'youtube-upload-quota-exceeded', name: 'YouTube upload quota exceeded (API)',
      title: 'YouTube upload quota exceeded (quotaExceeded, uploadLimitExceeded): why and fixes',
      desc: 'Uploads hitting the YouTube quota? Tell the project quota from the channel limit, see real numbers in Google Cloud, and let videos retry after the reset.',
      lead: 'Upload tools use the YouTube Data API, and the API has daily limits. Knowing which limit you hit tells you whether to wait, spread uploads or request more.',
      s: [
        ['Two kinds of limits', ['quotaExceeded – the Google Cloud project quota (the Client ID / Secret you entered): uploads per day and query units per day, shared by every channel using that key.', 'uploadLimitExceeded – the YouTube channel\'s own limit (new or unverified channels are usually lower).', 'Both reset at midnight Pacific time.']],
        ['What tVideoAuto does', ['Counts today\'s uploads per key – several PCs using one key add up to one number.', 'Optionally connects to Google Cloud to read the real Video Uploads per day and Queries per day from the Quotas page.', 'On quota errors it keeps the file (never deletes it) and retries 10 minutes after the reset; other platforms still post.']],
        ['To upload more', { ol: ['Check the real numbers: Settings › Upload & publish › View quota on Google Cloud.', 'Spread videos with a Posting schedule instead of uploading all at once.', 'Request a quota increase / audit via Google\'s YouTube API Services form – unaudited projects can only upload as Private.'] }],
      ],
      faq: [['Can I create more Google projects for more quota?', 'Each project technically has its own quota, but YouTube API policy forbids splitting work across projects to get around limits – request an increase instead.'], ['Why are uploads Private even when set to Public?', 'The project has not passed YouTube\'s audit: every API upload is locked to Private. Apply for the audit to publish publicly.']],
      cta: 'Account & today\'s quota table, Google Cloud connection (--yt-quota), automatic retry after reset, Posting schedule.',
    },
  },
  {
    id: 'lossless', topic: 'xu-ly', icon: 'scissors', web: false, date: '2026-12-21', rel: ['vertical', 'highlights', 'live-merge'],
    vi: {
      slug: 'cat-noi-chia-video-khong-nen-lai', name: 'Cắt, nối, chia video không nén lại',
      title: 'Cắt, nối, chia nhỏ video không nén lại – nhanh, giữ nguyên chất lượng',
      desc: 'Cắt đầu / đuôi, nối nhiều file, chia video dài thành từng phần N phút bằng ffmpeg -c copy: xong trong vài giây, không giảm chất lượng, có xem trước.',
      lead: 'Cắt bớt 30 giây đầu mà phần mềm dựng phim bắt xuất lại cả video mất nửa tiếng? Khi chỉ cắt, nối, chia thì không cần nén lại – chép thẳng luồng hình và tiếng.',
      s: [
        ['Các thao tác không nén lại', ['Cắt đoạn: trim=0:30-2:15 (giữ từ 0:30 tới 2:15), trim=-5:00 (5 phút đầu).', 'Chia phần: split=10 (mỗi phần 10 phút) hoặc split=3x (3 phần đều nhau).', 'Nối file: join – nối nhiều file cùng định dạng thành một (chạy trước các bước khác).']],
        ['Làm trong thẻ Xử lý video', { ol: ['Thêm file, chọn bước Cắt đoạn / Chia thành từng phần / Nối file.', 'Xem trước kết quả: đoạn giữ lại, từng phần, thời lượng ra.', 'XỬ LÝ – kết quả đặt tên "<tên gốc> (…)", "… - phần 1".'] }, { tip: 'Điểm cắt không nén lại rơi vào khung hình khoá gần nhất nên có thể lệch vài giây. Cần cắt đúng từng khung thì thêm một bước hình (VD đổi cỡ) – app sẽ nén lại một lần.' }],
        ['Tự động cho video tải / ghi', 'Quy tắc có Chia phần N phút và Nối live bị ngắt (cũng -c copy). Dòng lệnh: tVideoAuto-cli --process "trim=0:30-;split=10" video.mp4 --dry-run để xem trước.'],
      ],
      faq: [['Nối được các file khác độ phân giải không?', 'Nối không nén lại cần các file cùng định dạng (codec, độ phân giải). Khác nhau thì thêm bước đổi cỡ để app nén lại một lần.'], ['Cắt có mất phụ đề, ảnh bìa không?', 'File mới không mang phụ đề rời theo; tạo lại phụ đề bằng bước subs nếu cần.']],
      cta: 'Thẻ Xử lý video (trim, split, join, Xem trước kết quả), quy tắc Chia phần, --process … --dry-run.',
    },
    en: {
      slug: 'cut-join-split-video-without-re-encoding', name: 'Cut, join, split without re-encoding',
      title: 'Cut, join and split videos without re-encoding – fast, no quality loss',
      desc: 'Trim the start / end, join files, split long videos into N-minute parts with ffmpeg -c copy: done in seconds, no quality loss, preview before processing.',
      lead: 'Trimming 30 seconds off the start shouldn\'t mean exporting the whole video for half an hour. When you only cut, join or split there is no need to re-encode – copy the streams.',
      s: [
        ['Lossless operations', ['Trim: trim=0:30-2:15 (keep 0:30 to 2:15), trim=-5:00 (first 5 minutes).', 'Split: split=10 (10-minute parts) or split=3x (3 equal parts).', 'Join: join – merge several files of the same format into one (runs before other steps).']],
        ['In the Video tools tab', { ol: ['Add files and choose Trim / Split into parts / Join files.', 'Preview the result: kept range, each part, output length.', 'PROCESS – results are named "<original> (…)", "… - part 1".'] }, { tip: 'Lossless cuts snap to the nearest keyframe, so they may be a few seconds off. For frame-exact cuts add a picture step (e.g. resize) – the app then re-encodes once.' }],
        ['Automatically for downloads / lives', 'Rules have Split every N minutes and Join dropped lives (also -c copy). Command line: tVideoAuto-cli --process "trim=0:30-;split=10" video.mp4 --dry-run to preview.'],
      ],
      faq: [['Can I join files with different resolutions?', 'Lossless joining needs files with the same format (codec, resolution). Otherwise add a resize step so the app re-encodes once.'], ['Do cuts keep subtitles or covers?', 'New files do not carry separate subtitle files; regenerate them with the subs step if needed.']],
      cta: 'Video tools tab (trim, split, join, Preview), rule Split option, --process … --dry-run.',
    },
  },
  {
    id: 'telegram', topic: 'quan-ly', icon: 'smartphone', web: false, date: '2026-12-21', rel: ['live-server', 'watch-new', 'mcp'],
    vi: {
      slug: 'gui-link-tu-dien-thoai-qua-telegram', name: 'Gửi link từ điện thoại qua Telegram',
      title: 'Gửi link video từ điện thoại qua bot Telegram để máy tính ở nhà tự tải',
      desc: 'Tạo bot Telegram riêng ghép với tVideoAuto: gửi link từ điện thoại là máy nhà tải ngay, nhận file ≤ 50 MB, thêm kênh theo dõi – không mở cổng mạng.',
      lead: 'Lướt TikTok trên điện thoại thấy video cần lưu bản chất lượng cao hay kênh cần theo dõi live? Gửi link cho bot Telegram của riêng bạn – máy tính ở nhà làm phần còn lại.',
      s: [
        ['Thiết lập một lần', { ol: ['Telegram: nhắn @BotFather › /newbot › đặt tên → nhận mã bot.', 'tVideoAuto › Cài đặt › Telegram: tích Nhận link qua bot Telegram, dán mã bot, LƯU CÀI ĐẶT.', 'Nhắn cho bot: /start <mã ghép 6 số> – chỉ tài khoản đã ghép mới ra lệnh được.'] }],
        ['Lệnh hay dùng', ['Gửi link: tải với chất lượng mặc định · "mp3 <link>": chỉ lấy âm thanh.', '/tlive <link>: theo dõi kênh, tự ghi live · /tvid <link>: tự tải video mới · /tvdls: cả hai.', '/tdlp <link>: tải cả kênh / playlist · /tjob: xem đang tải gì · /thelp: hướng dẫn.']],
        ['Thông báo và gửi file', 'Bot báo khi kênh theo dõi bắt đầu live, khi tải xong; tuỳ chọn Gửi kèm file về Telegram (tối đa 50 MB – giới hạn của Telegram). Máy chỉ gọi ra Telegram, không mở cổng; mã bot lưu mã hoá. Nơi Telegram bị chặn: điền Proxy.'],
      ],
      faq: [['Người khác nhắn bot của tôi có tải được không?', 'Không. Chỉ chat đã ghép bằng mã /start mới được nhận lệnh; xoá số trong ô Tài khoản được phép để thu hồi.'], ['Máy tính phải mở app không?', 'Phải có tVideoAuto (giao diện hoặc --watch) đang chạy để nhận link; bật Khởi động cùng máy tính để luôn sẵn sàng.']],
      cta: 'Cài đặt › Telegram (mã bot, mã ghép, Tài khoản được phép, Gửi kèm file), lệnh /tlive /tvid /tdlp /tjob.',
    },
    en: {
      slug: 'send-video-links-from-phone-via-telegram', name: 'Send links from your phone via Telegram',
      title: 'Send video links from your phone to a Telegram bot and let your home PC download',
      desc: 'Pair your own Telegram bot with tVideoAuto: send a link from your phone and your home PC downloads it, sends files ≤ 50 MB back, watches channels.',
      lead: 'Scrolling TikTok on your phone and spot a video to save in high quality, or a channel whose lives you want? Send the link to your own Telegram bot – your home computer does the rest.',
      s: [
        ['Set up once', { ol: ['In Telegram message @BotFather › /newbot › choose a name → get the bot token.', 'tVideoAuto › Settings › Telegram: tick Receive links via Telegram bot, paste the token, SAVE SETTINGS.', 'Message the bot: /start <6-digit pairing code> – only paired accounts can give commands.'] }],
        ['Common commands', ['Send a link: download at the default quality · "mp3 <link>": audio only.', '/tlive <link>: watch the channel and record lives · /tvid <link>: download new videos · /tvdls: both.', '/tdlp <link>: download a whole channel / playlist · /tjob: what is downloading · /thelp: help.']],
        ['Notifications and files', 'The bot tells you when a watched channel goes live and when downloads finish; optionally Send the file back to Telegram (max 50 MB – Telegram\'s limit). The PC only calls out to Telegram, no open ports; the token is stored encrypted. Where Telegram is blocked, set a Proxy.'],
      ],
      faq: [['Can strangers use my bot?', 'No. Only chats paired with the /start code can give commands; remove an ID from Allowed accounts to revoke access.'], ['Does the PC need the app open?', 'tVideoAuto (GUI or --watch) must be running to receive links; turn on Start with the computer so it is always ready.']],
      cta: 'Settings › Telegram (token, pairing code, Allowed accounts, Send file back), /tlive /tvid /tdlp /tjob commands.',
    },
  },
  {
    id: 'mcp', topic: 'quan-ly', icon: 'monitor-play', web: false, date: '2026-12-21', rel: ['telegram', 'live-server', 'library'],
    vi: {
      slug: 'dung-tro-ly-ai-dieu-khien-tai-video-mcp', name: 'Dùng trợ lý AI điều khiển tải video (MCP)',
      title: 'Dùng trợ lý AI (Claude, Copilot, Cursor) điều khiển tải video, ghi live qua MCP',
      desc: 'Nối tVideoAuto với Claude, VS Code Copilot, Cursor qua MCP: hỏi kênh nào đang live, việc nào lỗi, ra lệnh tải bằng lời – việc quan trọng luôn hỏi lại.',
      lead: 'Thay vì mở app, bấm từng nút, bạn có thể nói với trợ lý AI: "tải mấy link này bản 1080p vào quy tắc Shorts" hay "tuần này video nào lỗi, vì sao?". MCP là cách chuẩn để trợ lý AI gọi công cụ trên máy bạn.',
      s: [
        ['Kết nối trong một lần bấm', { ol: ['tVideoAuto › Cài đặt › Trợ lý AI (MCP) › Thêm vào mọi trợ lý AI có trên máy.', 'App tự ghi cấu hình cho Claude Desktop, Claude Code, Cursor, Windsurf, VS Code (Copilot), Gemini CLI, Codex, LM Studio… (có sao lưu trước).', 'Thoát hẳn trợ lý AI rồi mở lại – thấy công cụ tvideoauto là xong.'] }],
        ['Trợ lý AI làm được gì', ['Chỉ đọc: trạng thái, hàng đợi, Lịch sử, kênh theo dõi, video trên máy, quy tắc / hồ sơ.', 'Thao tác: thêm link tải, xử lý video, thử lại việc lỗi; dừng việc, thêm kênh luôn 2 bước (đưa kế hoạch + mã xác nhận, bạn đồng ý mới làm).', 'Tải lên / đăng chỉ khi bạn bật riêng, cũng 2 bước. Mỗi lần gọi ghi vào mcp-log.csv.']],
        ['Từ điện thoại, trình duyệt', 'Bật Nhận lệnh từ xa: trợ lý AI trên web / điện thoại gọi qua tvideoauto.tinsoftware.net, máy nhà chỉ gọi ra, máy chủ chỉ chuyển lệnh, không lưu. Link kết nối là chìa khoá – lộ thì Tạo mã mới.'],
      ],
      faq: [['Dữ liệu có gửi cho nhà cung cấp AI không?', 'Có – những gì công cụ trả về (tên video, kênh, đường dẫn) đi tới trợ lý AI bạn dùng. tVideoAuto không bao giờ trả cookie, mật khẩu, mã đăng nhập.'], ['Có mất phí không?', 'Trợ lý AI (MCP) là tính năng PRO của tVideoAuto (có dùng thử 30 ngày); phí của trợ lý AI tuỳ nhà cung cấp.']],
      cta: 'Cài đặt › Trợ lý AI (MCP): Thêm vào mọi trợ lý AI, quyền thao tác / tải lên, Nhận lệnh từ xa, nhật ký MCP.',
    },
    en: {
      slug: 'control-video-downloads-with-ai-assistant-mcp', name: 'Control downloads with an AI assistant (MCP)',
      title: 'Use an AI assistant (Claude, Copilot, Cursor) to download videos and record lives via MCP',
      desc: 'Connect tVideoAuto to Claude, VS Code Copilot or Cursor via MCP: ask which channels are live or what failed, start downloads in words – risky actions ask first.',
      lead: 'Instead of clicking through the app you can tell your AI assistant "download these links in 1080p into the Shorts rule" or "which videos failed this week, and why?". MCP is the standard way for assistants to call tools on your PC.',
      s: [
        ['Connect in one click', { ol: ['tVideoAuto › Settings › AI assistant (MCP) › Add to every AI assistant on this computer.', 'The app writes the config for Claude Desktop, Claude Code, Cursor, Windsurf, VS Code (Copilot), Gemini CLI, Codex, LM Studio… (backing it up first).', 'Fully quit the assistant and reopen it – once you see the tvideoauto tools you are done.'] }],
        ['What the assistant can do', ['Read-only: status, queue, History, watched channels, videos on the PC, rules / profiles.', 'Actions: add links, process videos, retry failed jobs; stopping jobs and adding channels always take 2 steps (a plan + confirmation code, it runs only after you agree).', 'Upload / publish only when you enable it separately, also 2 steps. Every call is logged to mcp-log.csv.']],
        ['From your phone or browser', 'Turn on Remote commands: web / mobile assistants call through tvideoauto.tinsoftware.net; your PC only calls out and the server only relays, storing nothing. The connection link is the key – if it leaks, click Create new code.'],
      ],
      faq: [['Is data sent to the AI provider?', 'Yes – whatever the tools return (video names, channels, paths) goes to the assistant you use. tVideoAuto never returns cookies, passwords or sign-in tokens.'], ['Does it cost anything?', 'The AI assistant (MCP) is a tVideoAuto PRO feature (30-day trial); the assistant\'s own pricing depends on its provider.']],
      cta: 'Settings › AI assistant (MCP): Add to every AI assistant, action / upload permissions, Remote commands, MCP log.',
    },
  },
  {
    id: 'pc-live', topic: 'ghi-live', icon: 'laptop', web: false, date: '2026-12-22', rel: ['tiktok-live', 'live-server', 'tiktok-18'],
    vi: {
      slug: 'ghi-live-tiktok-tren-may-tinh-hay-dien-thoai', name: 'Ghi live TikTok: máy tính hay điện thoại?',
      title: 'Ghi live TikTok trên máy tính hay điện thoại – cách nào đủ nét, không sót phút đầu?',
      desc: 'So sánh quay màn hình điện thoại với ghi luồng gốc trên máy tính: chất lượng, dung lượng, pin, sót đầu live – và cách để máy tính tự ghi mỗi khi kênh lên sóng.',
      lead: 'Quay màn hình điện thoại là cách nhanh nhất, nhưng hình bị nén lại lần nữa, dính thông báo, hết pin giữa chừng và thường mất mấy phút đầu vì phải chờ bạn mở app. Máy tính ghi thẳng luồng gốc thì khác hẳn.',
      s: [
        ['Hai cách khác nhau ở đâu', ['Quay màn hình: ghi lại những gì màn hình hiện – nén lần 2, độ phân giải theo màn hình, kèm thanh trạng thái, bình luận nổi.', 'Ghi luồng: lưu đúng dữ liệu TikTok phát (FLV H.264 / H.265) – nét như lúc xem, không đè gì lên hình, không tốn CPU để mã hoá lại.', 'Điện thoại phải mở app và đứng yên suốt buổi; máy tính chạy nền, bạn vẫn làm việc khác.']],
        ['Để máy tính tự ghi', { ol: ['Thêm kênh vào Kênh theo dõi, bật Tự ghi khi live.', 'tVideoAuto kiểm tra theo chu kỳ bạn đặt, kênh lên sóng là bắt đầu ghi ngay – không cần ai bấm.', 'Live bị ngắt rồi phát lại: app nối thành một file; xong có thể đổi MP4, cắt clip nổi bật, đăng theo quy tắc.'] }],
        ['Chọn chất lượng luồng', 'Cài đặt › Theo dõi kênh & live › Luồng live TikTok: Nét nhất (thường là bản gốc H.265) hoặc Ưu tiên H.264 cho máy / trình phát cũ. Live giới hạn độ tuổi cần cookie tài khoản đã đăng nhập – xem bài riêng.'],
      ],
      faq: [['Máy tính phải bật suốt?', 'Có – app chỉ ghi khi đang chạy. Máy ít khi bật thì dùng máy chủ / máy mini chạy chế độ dòng lệnh --watch.'], ['Có ghi được live của người khác?', 'Kỹ thuật thì được, nhưng chỉ ghi và đăng lại nội dung bạn sở hữu hoặc được chủ kênh cho phép.']],
      cta: 'Kênh theo dõi › Thêm kênh TikTok › Tự ghi khi live – để máy tự ghi từ phút đầu.',
    },
    en: {
      slug: 'record-tiktok-live-pc-vs-phone', name: 'Record TikTok lives: PC or phone?',
      title: 'Record a TikTok live on a PC or a phone – which keeps full quality and the first minutes?',
      desc: 'Phone screen recording vs. saving the original stream on a PC: quality, size, battery, missed starts – and how to let your PC record every live automatically.',
      lead: 'Screen recording on a phone is quick, but the picture is compressed a second time, notifications get captured, the battery runs out and you usually miss the first minutes while opening the app. Recording the original stream on a PC is a different story.',
      s: [
        ['How the two differ', ['Screen recording: captures whatever the screen shows – re-encoded, limited to screen resolution, with status bar and floating comments.', 'Stream recording: saves exactly what TikTok broadcasts (FLV H.264 / H.265) – as sharp as watching, nothing drawn on top, no CPU spent re-encoding.', 'A phone must keep the app open the whole time; a PC records in the background while you keep working.']],
        ['Let your PC record automatically', { ol: ['Add the channel to Watched channels and turn on Auto-record lives.', 'tVideoAuto checks on your schedule and starts recording as soon as the channel goes live – nobody has to click.', 'If the live drops and resumes, the app joins it into one file; afterwards it can convert to MP4, cut highlights and publish by rule.'] }],
        ['Pick the stream quality', 'Settings › Channel watch & live › TikTok live stream: Best quality (often the original H.265) or Prefer H.264 for older PCs / players. Age-restricted lives need cookies from a signed-in account – see the separate article.'],
      ],
      faq: [['Does the PC have to stay on?', 'Yes – the app only records while it runs. If your PC is rarely on, use a server / mini PC with the --watch command-line mode.'], ['Can I record other people\'s lives?', 'Technically yes, but only record and repost content you own or have the creator\'s permission for.']],
      cta: 'Watched channels › Add a TikTok channel › Auto-record lives – let the PC record from the first minute.',
    },
  },
  {
    id: 'tiktok-18', topic: 'ghi-live', icon: 'lock', web: false, date: '2026-12-22', rel: ['tiktok-live', 'cookies-file', 'pc-live'],
    vi: {
      slug: 'ghi-live-tiktok-gioi-han-do-tuoi-18', name: 'Ghi live TikTok giới hạn độ tuổi (18+)',
      title: 'Live TikTok giới hạn độ tuổi (18+) không ghi được? Dùng cookie tài khoản đã đăng nhập',
      desc: 'Live bị TikTok giới hạn độ tuổi chỉ trả luồng cho tài khoản đã đăng nhập, đủ tuổi. Cách cho tVideoAuto dùng cookie trình duyệt của bạn để ghi được.',
      lead: 'Có kênh báo đang live nhưng app không lấy được luồng: TikTok đánh dấu buổi live là giới hạn độ tuổi, chỉ người đã đăng nhập (đủ 18 tuổi) mới xem được. Khi đó app cần cookie của chính tài khoản bạn – giống bạn mở live trên trình duyệt.',
      s: [
        ['Nhận ra trường hợp này', ['Thẻ ghi live báo "Live giới hạn độ tuổi – cần đăng nhập TikTok".', 'Mở link live trên trình duyệt chưa đăng nhập cũng bị yêu cầu đăng nhập / xác nhận tuổi.', 'Kênh khác vẫn ghi bình thường – không phải lỗi mạng hay lỗi app.']],
        ['Cho app dùng đăng nhập của bạn', { ol: ['Đăng nhập TikTok trên trình duyệt quen dùng (Chrome, Edge, Firefox…) bằng tài khoản đủ tuổi.', 'tVideoAuto › Cài đặt › Đăng nhập & cookies: chọn trình duyệt đó – hoặc chọn file cookies.txt bạn xuất ra.', 'Lần kiểm tra sau app gửi cookie cùng yêu cầu tới TikTok và ghi được luồng.'] }],
        ['An toàn với cookie', 'Cookie như chìa khoá tài khoản: app chỉ đọc trên máy bạn, gửi đúng tới TikTok, không gửi về tinsoftware. Đừng chia sẻ file cookies; đăng xuất trên trình duyệt là cookie cũ hết hiệu lực.'],
      ],
      faq: [['Có vượt được giới hạn tuổi không cần tài khoản?', 'Không – tVideoAuto không vượt giới hạn của nền tảng. Cần tài khoản đã đăng nhập, đủ điều kiện xem.'], ['File cookies báo sai định dạng?', 'App nhận cookies.txt kiểu Netscape và JSON của Cookie-Editor, tự đổi khi thiếu dòng đầu – xem bài về lỗi file cookies.']],
      cta: 'Cài đặt › Đăng nhập & cookies – chọn trình duyệt đã đăng nhập TikTok.',
    },
    en: {
      slug: 'record-age-restricted-tiktok-live', name: 'Record age-restricted (18+) TikTok lives',
      title: 'Age-restricted (18+) TikTok live won\'t record? Use cookies from your signed-in account',
      desc: 'TikTok only serves age-restricted lives to signed-in adult accounts. How to let tVideoAuto use your browser cookies so it can record them.',
      lead: 'A channel shows as live but the app can\'t get the stream: TikTok marked the live as age-restricted, so only signed-in viewers aged 18+ can watch. The app then needs your own account cookies – just like opening the live in your browser.',
      s: [
        ['Recognise the case', ['The live card says "Age-restricted live – TikTok sign-in needed".', 'Opening the live link in a signed-out browser also asks you to sign in / confirm your age.', 'Other channels record fine – it is not a network or app error.']],
        ['Let the app use your sign-in', { ol: ['Sign in to TikTok in your usual browser (Chrome, Edge, Firefox…) with an adult account.', 'tVideoAuto › Settings › Sign-in & cookies: choose that browser – or pick a cookies.txt file you exported.', 'On the next check the app sends the cookies with its requests to TikTok and records the stream.'] }],
        ['Keep cookies safe', 'Cookies work like a key to your account: the app reads them only on your PC, sends them only to TikTok and never to tinsoftware. Don\'t share cookie files; signing out in the browser invalidates old cookies.'],
      ],
      faq: [['Can it bypass the age limit without an account?', 'No – tVideoAuto does not bypass platform restrictions. You need a signed-in account that is allowed to watch.'], ['Cookie file says wrong format?', 'The app accepts Netscape cookies.txt and Cookie-Editor JSON, and fixes files missing the header line – see the article on cookie file errors.']],
      cta: 'Settings › Sign-in & cookies – choose the browser signed in to TikTok.',
    },
  },
  {
    id: 'cookies-file', topic: 'tai-video', icon: 'file-code', web: false, date: '2026-12-22', rel: ['yt-bot', 'tiktok-18', 'fb-dl'],
    vi: {
      slug: 'loi-file-cookies-netscape-cach-xuat-dung', name: 'Lỗi file cookies (Netscape) & cách xuất đúng',
      title: 'Lỗi "file cookies không đúng định dạng" khi tải video – cách xuất cookies.txt đúng chuẩn',
      desc: 'yt-dlp chỉ đọc cookies.txt kiểu Netscape. Nguyên nhân hay gặp (JSON, thiếu dòng đầu, chép sai) và cách tVideoAuto tự đổi file để tải được video cần đăng nhập.',
      lead: 'Video riêng tư, nhóm kín, live giới hạn tuổi… đều cần cookie đăng nhập. Nhưng chỉ một file cookies sai định dạng là mọi lượt tải đều báo lỗi – kể cả video công khai. Phần lớn trường hợp là do tiện ích xuất ra JSON hoặc file bị mất dòng đầu.',
      s: [
        ['Định dạng đúng trông thế nào', ['Dòng đầu: # Netscape HTTP Cookie File.', 'Mỗi cookie một dòng, 7 cột cách nhau bằng phím Tab: tên miền, TRUE/FALSE, đường dẫn, TRUE/FALSE, hạn, tên, giá trị.', 'Chép qua ứng dụng ghi chú / chat thường đổi Tab thành dấu cách – file hỏng.']],
        ['tVideoAuto tự sửa giúp', ['File JSON xuất từ Cookie-Editor → tự đổi sang Netscape.', 'File thiếu dòng đầu → tự thêm.', 'File hỏng hẳn → bỏ qua cookie (video công khai vẫn tải được) và báo ngay khi bạn lưu Cài đặt, không âm thầm làm hỏng mọi lượt tải.']],
        ['Cách dễ nhất: khỏi xuất file', 'Cài đặt › Đăng nhập & cookies › chọn trình duyệt bạn đã đăng nhập – app tự lấy cookie mỗi lần cần, luôn mới. Trên Windows còn có Trình duyệt trong app: đăng nhập ngay trong tVideoAuto.'],
      ],
      faq: [['Chrome báo không đọc được cookie?', 'Chrome mới khoá cơ sở dữ liệu cookie khi đang mở – đóng Chrome rồi tải lại, hoặc dùng Firefox / Trình duyệt trong app.'], ['Bao lâu phải xuất lại?', 'Khi bạn đăng xuất hoặc phiên đăng nhập hết hạn. Chọn trình duyệt thay vì file thì không phải xuất lại.']],
      cta: 'Cài đặt › Đăng nhập & cookies – chọn trình duyệt hoặc file cookies (Netscape / JSON).',
    },
    en: {
      slug: 'cookies-file-error-netscape-format', name: 'Cookie file errors (Netscape) & exporting correctly',
      title: '"Cookies file is not in a supported format" – how to export cookies.txt properly',
      desc: 'yt-dlp only reads Netscape cookies.txt. Common causes (JSON, missing header, bad copy) and how tVideoAuto converts the file so sign-in videos download.',
      lead: 'Private videos, closed groups, age-restricted lives… all need sign-in cookies. But one badly formatted cookie file makes every download fail – even public videos. Usually the extension exported JSON or the file lost its header line.',
      s: [
        ['What the right format looks like', ['First line: # Netscape HTTP Cookie File.', 'One cookie per line, 7 Tab-separated columns: domain, TRUE/FALSE, path, TRUE/FALSE, expiry, name, value.', 'Copying through notes / chat apps often turns Tabs into spaces – the file breaks.']],
        ['tVideoAuto fixes it for you', ['JSON exported by Cookie-Editor → converted to Netscape automatically.', 'File missing the header line → header added.', 'Completely broken file → cookies are skipped (public videos still download) and you are told when saving Settings, instead of silently breaking every download.']],
        ['Easiest: no file at all', 'Settings › Sign-in & cookies › choose the browser you are signed in to – the app reads fresh cookies whenever needed. On Windows there is also the In-app browser: sign in right inside tVideoAuto.'],
      ],
      faq: [['Chrome says cookies can\'t be read?', 'Recent Chrome locks its cookie database while open – close Chrome and retry, or use Firefox / the In-app browser.'], ['How often must I re-export?', 'When you sign out or the session expires. Choosing a browser instead of a file means no re-exporting.']],
      cta: 'Settings › Sign-in & cookies – choose a browser or a cookies file (Netscape / JSON).',
    },
  },
  {
    id: 'yt-bot', topic: 'tai-video', icon: 'shield-check', web: false, date: '2026-12-22', rel: ['cookies-file', 'yt-hd', 'live-server'],
    vi: {
      slug: 'loi-sign-in-to-confirm-youre-not-a-bot-youtube', name: 'Lỗi "Sign in to confirm you\'re not a bot"',
      title: 'Lỗi YouTube "Sign in to confirm you\'re not a bot" khi tải video – nguyên nhân & cách xử lý',
      desc: 'YouTube bắt đăng nhập khi thấy quá nhiều yêu cầu từ một địa chỉ IP. Cách giảm tần suất, dùng cookie tài khoản của bạn và cập nhật yt-dlp trong tVideoAuto.',
      lead: 'Thông báo này nghĩa là YouTube nghi địa chỉ IP của bạn là máy tự động – thường do tải dồn dập, dùng chung IP (VPN, máy chủ thuê, mạng công ty) hoặc công cụ tải đã cũ. Cách xử lý đúng là tải chậm lại và tải như một người dùng đã đăng nhập.',
      s: [
        ['Vì sao bị', ['Nhiều yêu cầu liên tục từ một IP – tải cả danh sách phát, theo dõi quá nhiều kênh với chu kỳ ngắn.', 'IP của trung tâm dữ liệu / VPN bị YouTube kiểm soát chặt hơn IP nhà.', 'yt-dlp cũ chưa theo kịp thay đổi của YouTube.']],
        ['Cách xử lý trong tVideoAuto', { ol: ['Cài đặt › Công cụ › cập nhật yt-dlp (app cũng tự kiểm tra).', 'Cài đặt › Đăng nhập & cookies: chọn trình duyệt đã đăng nhập YouTube – tải bằng phiên của chính bạn.', 'Giãn chu kỳ theo dõi kênh; app đã tự giãn cách yêu cầu mỗi nền tảng và nghỉ lùi dần khi bị giới hạn.', 'Tạm tắt VPN / dùng mạng nhà nếu đang chạy trên máy chủ thuê.'] }],
        ['Không nên làm', 'Không xoay vòng IP, proxy để né chặn hay dùng tài khoản của người khác. tVideoAuto không có tính năng vượt kiểm tra – chậm lại và đăng nhập đúng cách là đủ cho nhu cầu cá nhân.'],
      ],
      faq: [['Dùng cookie có bị khoá tài khoản không?', 'Tải ở nhịp vừa phải bằng tài khoản của bạn thường không sao; tải ồ ạt thì nên dùng tài khoản phụ. Tuân thủ điều khoản YouTube.'], ['Bao lâu thì hết?', 'Thường vài giờ sau khi ngừng tải dồn dập; có cookie thì gần như tải lại được ngay.']],
      cta: 'Cài đặt › Đăng nhập & cookies + Công cụ › cập nhật yt-dlp.',
    },
    en: {
      slug: 'youtube-sign-in-to-confirm-not-a-bot-error', name: '"Sign in to confirm you\'re not a bot" error',
      title: 'YouTube "Sign in to confirm you\'re not a bot" when downloading – causes and fixes',
      desc: 'YouTube asks you to sign in when it sees too many requests from one IP. How to slow down, use your own account cookies and update yt-dlp in tVideoAuto.',
      lead: 'This message means YouTube suspects your IP address is a bot – usually from bursts of downloads, a shared IP (VPN, rented server, office network) or an outdated downloader. The proper fix is to slow down and download as a signed-in user.',
      s: [
        ['Why it happens', ['Many requests in a row from one IP – whole playlists, too many watched channels on short intervals.', 'Datacenter / VPN IPs are checked more strictly than home IPs.', 'An old yt-dlp that has not caught up with YouTube changes.']],
        ['Fixing it in tVideoAuto', { ol: ['Settings › Tools › update yt-dlp (the app also checks by itself).', 'Settings › Sign-in & cookies: choose a browser signed in to YouTube – downloads use your own session.', 'Lengthen channel check intervals; the app already spaces out requests per platform and backs off when limited.', 'Turn off the VPN / use your home network if running on a rented server.'] }],
        ['What not to do', 'Don\'t rotate IPs or proxies to dodge blocks, or use someone else\'s account. tVideoAuto has no bypass feature – slowing down and signing in properly is enough for personal use.'],
      ],
      faq: [['Can using cookies get my account locked?', 'Moderate downloading with your own account is usually fine; for heavy use consider a secondary account. Follow YouTube\'s terms.'], ['How long does it last?', 'Usually a few hours after the bursts stop; with cookies you can usually download again right away.']],
      cta: 'Settings › Sign-in & cookies + Tools › update yt-dlp.',
    },
  },
  {
    id: 'fb-page', topic: 'dang-video', icon: 'cloud-upload', web: false, date: '2026-12-22', rel: ['multi-post', 'yt-schedule', 'dup-check'],
    vi: {
      slug: 'dang-video-tu-dong-len-facebook-page-reels', name: 'Đăng video tự động lên Facebook Page & Reels',
      title: 'Tự động đăng video lên Facebook Page và Reels từ máy tính – không cần mở Facebook',
      desc: 'Nối Facebook Page một lần, mỗi video tải / ghi xong tự đăng thành video thường hoặc Reels theo quy tắc, kèm tiêu đề, mô tả lấy từ mẫu – tVideoAuto.',
      lead: 'Đăng tay từng video lên Page vừa mất thời gian vừa dễ quên. Với tVideoAuto, bạn nối Page qua ứng dụng Meta của chính mình một lần; sau đó quy tắc lo phần còn lại: video xong là lên Page, dọc ngắn thì lên Reels.',
      s: [
        ['Chuẩn bị một lần', { ol: ['Tạo ứng dụng Meta (loại Business) và lấy mã truy cập Page – hướng dẫn từng bước có trong app.', 'tVideoAuto › Cài đặt › Tải lên & đăng › Thêm tài khoản › Facebook Page.', 'Bấm Kiểm tra – app báo tên Page nếu mã đúng.'] }],
        ['Đăng theo quy tắc', ['Quy tắc › Tải lên: tích Page, chọn Video hoặc Reels (Reels cần video dọc, ngắn).', 'Tiêu đề, mô tả lấy từ mẫu ({title}, {channel}, biến ngẫu nhiên…), chốt một lần cho mọi nơi đăng.', 'Đặt Lịch đăng để video lên Page theo khung giờ thay vì dồn một lúc.']],
        ['Cùng lúc lên nhiều nơi', 'Một quy tắc có thể đăng YouTube, Facebook Page, Instagram Reels, TikTok (nháp) và chép lên Drive. App kiểm tra trùng nội dung trước khi đăng để Page không bị đăng lại video cũ.'],
      ],
      faq: [['Đăng được lên trang cá nhân / nhóm không?', 'Không – Meta chỉ cho đăng qua API lên Page. Trang cá nhân và nhóm phải đăng tay.'], ['Video lớn có lên được?', 'App gửi video theo từng phần nên file dài, nặng vẫn đăng được, mạng chập chờn thì gửi tiếp phần còn lại.']],
      cta: 'Cài đặt › Tải lên & đăng › Thêm tài khoản › Facebook Page, rồi chọn Page trong quy tắc.',
    },
    en: {
      slug: 'auto-post-video-facebook-page-reels', name: 'Auto-post videos to a Facebook Page & Reels',
      title: 'Automatically post videos to a Facebook Page and Reels from your PC – no Facebook tab needed',
      desc: 'Connect a Facebook Page once; every downloaded / recorded video posts as a video or Reel by rule, with title and description from your template.',
      lead: 'Posting each video to a Page by hand takes time and is easy to forget. With tVideoAuto you connect the Page through your own Meta app once; then rules do the rest: finished videos go to the Page, short vertical ones go to Reels.',
      s: [
        ['One-time setup', { ol: ['Create a Meta app (Business type) and get a Page access token – step-by-step guide inside the app.', 'tVideoAuto › Settings › Upload & publish › Add account › Facebook Page.', 'Click Test – the app shows the Page name if the token is valid.'] }],
        ['Post by rule', ['Rules › Upload: tick the Page, choose Video or Reels (Reels need short vertical videos).', 'Title and description come from templates ({title}, {channel}, random variables…), fixed once for every destination.', 'Use the Posting schedule so videos reach the Page in time slots instead of all at once.']],
        ['Many destinations at once', 'One rule can publish to YouTube, Facebook Page, Instagram Reels, TikTok (draft) and copy to Drive. The app checks for duplicate content first so the Page doesn\'t get an old video again.'],
      ],
      faq: [['Can it post to a profile or group?', 'No – Meta only allows API posting to Pages. Profiles and groups must be posted to by hand.'], ['Do large videos work?', 'The app uploads in chunks, so long, heavy files work; on a flaky connection it resumes the remaining parts.']],
      cta: 'Settings › Upload & publish › Add account › Facebook Page, then pick the Page in a rule.',
    },
  },
  {
    id: 'dup-check', topic: 'dang-video', icon: 'copy', web: false, date: '2026-12-22', rel: ['fb-page', 'multi-post', 'yt-quota'],
    vi: {
      slug: 'kiem-tra-trung-noi-dung-truoc-khi-dang-video', name: 'Kiểm tra trùng nội dung trước khi đăng',
      title: 'Tránh đăng trùng video lên cùng kênh: kiểm tra trùng nội dung bằng dấu vân tay video',
      desc: 'Bản cắt bớt, đổi độ phân giải hay ghi lại live vẫn bị nhận là cùng nội dung. tVideoAuto so dấu vân tay video với những gì đã đăng trước khi tải lên.',
      lead: 'Đăng lại cùng một video lên một kênh làm giảm uy tín kênh và phí hạn mức tải lên. So tên file không đủ – bản ghi lại, bản cắt bớt có tên khác hẳn. tVideoAuto so chính hình ảnh trong video.',
      s: [
        ['Cách hoạt động', ['App lấy 16 khung hình đều nhau, tạo dấu vân tay nhỏ cho mỗi khung.', 'So với dấu vân tay các video đã đăng lên cùng kênh / tài khoản; đủ nhiều khung khớp là coi là trùng.', 'Nhận ra cả bản đổi độ phân giải, nén lại, cắt bớt đầu / cuối. Chạy hoàn toàn trên máy bạn.']],
        ['Khi phát hiện trùng', ['Không đăng lên nơi đó, giữ file, báo trong Lịch sử và thông báo.', 'Muốn đăng thì Lịch sử › Tải lên / đăng › Vẫn đăng dù trùng nội dung.', 'Tuỳ chọn trong quy tắc: bản ghi live trùng ở mọi nơi đăng thì chuyển vào Thùng rác cho đỡ chật ổ.']],
        ['Bật / tắt', 'Quy tắc › Tải lên: "Không đăng video trùng nội dung đã đăng lên cùng kênh" (mặc định bật). Nơi chỉ chép file (Drive, FTP…) không kiểm tra.'],
      ],
      faq: [['Có chặn video giống của người khác?', 'Không – chỉ so với video chính app đã đăng lên kênh của bạn. Đây không phải công cụ né Content ID.'], ['Có chậm không?', 'Vài giây mỗi video, chạy trước khi tải lên.']],
      cta: 'Quy tắc › Tải lên – bật Không đăng video trùng nội dung.',
    },
    en: {
      slug: 'check-duplicate-content-before-posting-video', name: 'Check duplicate content before posting',
      title: 'Avoid posting the same video twice: duplicate content check with video fingerprints',
      desc: 'Trimmed copies, other resolutions or re-recorded lives are still recognised as the same. tVideoAuto compares video fingerprints with what you already posted.',
      lead: 'Reposting the same video to a channel hurts the channel and wastes upload quota. Comparing file names isn\'t enough – re-recordings and trimmed copies have different names. tVideoAuto compares the pictures in the video itself.',
      s: [
        ['How it works', ['The app takes 16 evenly spaced frames and makes a small fingerprint of each.', 'It compares them with fingerprints of videos already posted to the same channel / account; enough matching frames means duplicate.', 'It catches re-sized, re-compressed and start / end-trimmed copies. Everything runs on your PC.']],
        ['When a duplicate is found', ['It is not posted there; the file is kept and History plus a notification tell you.', 'To post anyway: History › Upload / publish › Post even if duplicate content.', 'Rule option: live recordings that duplicate every destination go to the Recycle Bin to save disk space.']],
        ['Turn it on / off', 'Rules › Upload: "Don\'t post videos that duplicate content already posted to the same channel" (on by default). Copy-only destinations (Drive, FTP…) are not checked.'],
      ],
      faq: [['Does it block videos similar to other people\'s?', 'No – it only compares with videos the app posted to your own channels. It is not a Content ID workaround.'], ['Is it slow?', 'A few seconds per video, before uploading.']],
      cta: 'Rules › Upload – turn on Don\'t post duplicate content.',
    },
  },
  {
    id: 'cloud-save', topic: 'quan-ly', icon: 'hard-drive', web: false, date: '2026-12-22', rel: ['cleanup', 'live-server', 'multi-post'],
    vi: {
      slug: 'tu-luu-video-len-google-drive-onedrive-nas', name: 'Tự lưu video lên Google Drive, OneDrive, NAS',
      title: 'Tự động sao lưu video tải về / ghi live lên Google Drive, OneDrive, Dropbox, NAS (FTP / SFTP)',
      desc: 'Mỗi video xong tự chép lên Google Drive, OneDrive, Dropbox hoặc NAS qua FTP / SFTP bằng rclone; kết hợp Tự dọn ổ đĩa để máy không bao giờ đầy.',
      lead: 'Ghi live mỗi ngày thì ổ cứng đầy rất nhanh. tVideoAuto có thể tự chép từng video lên kho đám mây hoặc NAS ngay khi xong, rồi dọn bản trên máy theo quy tắc bạn đặt.',
      s: [
        ['Thêm nơi lưu', { ol: ['Cài đặt › Tải lên & đăng › Thêm tài khoản: Google Drive, OneDrive, Dropbox, FTP hoặc SFTP.', 'App tự tải rclone và mở trang đăng nhập (đám mây) hoặc hỏi địa chỉ, tài khoản (FTP / SFTP / NAS).', 'Đặt thư mục đích, bấm Kiểm tra.'] }],
        ['Chép tự động', ['Quy tắc › Tải lên: tích nơi lưu – video xử lý xong là chép lên, cùng lúc đăng YouTube / Page nếu có.', 'Thư mục con theo kênh / ngày lấy từ mẫu tên.', 'Mạng lỗi thì thử lại; Lịch sử ghi rõ đã chép tới đâu.']],
        ['Kết hợp Tự dọn ổ đĩa', 'Cài đặt › Tải xuống › Tự dọn ổ đĩa: video đã đăng / đã chép quá N ngày hoặc ổ sắp đầy thì chuyển vào Thùng rác, xoá hẳn hoặc chép lên kho rồi xoá. Ổ đầy thì app cũng tạm không ghi live để tránh file hỏng.'],
      ],
      faq: [['Thông tin đăng nhập lưu ở đâu?', 'Trên máy bạn, đã mã hoá trong tài khoản tải lên. Không gửi về tinsoftware.'], ['NAS Synology / QNAP dùng được?', 'Được – bật SFTP hoặc FTP trên NAS rồi thêm tài khoản SFTP / FTP.']],
      cta: 'Cài đặt › Tải lên & đăng › Thêm tài khoản › Google Drive / OneDrive / Dropbox / FTP / SFTP.',
    },
    en: {
      slug: 'auto-save-videos-google-drive-onedrive-nas', name: 'Auto-save videos to Google Drive, OneDrive, NAS',
      title: 'Auto-backup downloaded / recorded videos to Google Drive, OneDrive, Dropbox or a NAS',
      desc: 'Every finished video is copied to Google Drive, OneDrive, Dropbox or a NAS via FTP / SFTP using rclone; pair it with Auto disk cleanup so the PC never fills up.',
      lead: 'Recording lives every day fills a disk fast. tVideoAuto can copy each video to cloud storage or a NAS as soon as it is done, then clean up the local copy by your rules.',
      s: [
        ['Add a storage destination', { ol: ['Settings › Upload & publish › Add account: Google Drive, OneDrive, Dropbox, FTP or SFTP.', 'The app downloads rclone and opens the sign-in page (cloud) or asks for host and login (FTP / SFTP / NAS).', 'Set the target folder and click Test.'] }],
        ['Copy automatically', ['Rules › Upload: tick the destination – processed videos are copied, alongside YouTube / Page posts if any.', 'Subfolders per channel / date come from the name template.', 'Network errors are retried; History shows where each file was copied.']],
        ['Pair with Auto disk cleanup', 'Settings › Downloads › Auto disk cleanup: posted / copied videos older than N days, or when the disk is nearly full, go to the Recycle Bin, are deleted, or are archived then deleted. On a full disk the app also pauses live recording to avoid broken files.'],
      ],
      faq: [['Where are the credentials stored?', 'On your PC, encrypted in the upload account. Nothing is sent to tinsoftware.'], ['Does a Synology / QNAP NAS work?', 'Yes – enable SFTP or FTP on the NAS, then add an SFTP / FTP account.']],
      cta: 'Settings › Upload & publish › Add account › Google Drive / OneDrive / Dropbox / FTP / SFTP.',
    },
  },
  {
    id: 'bulk-dl', topic: 'tai-video', icon: 'layers', web: false, date: '2026-12-24', rel: ['playlist-dl', 'tiktok-dl', 'rate-limit'],
    vi: {
      slug: 'tai-nhieu-video-cung-luc-tu-danh-sach-link', name: 'Tải nhiều video cùng lúc từ danh sách link',
      title: 'Tải nhiều video cùng lúc từ danh sách link (TikTok, YouTube, Facebook) – không trùng, không sót',
      desc: 'Dán cả đoạn tin nhắn hay file .txt chứa nhiều link: tVideoAuto lọc link, gộp link trùng, bỏ video đã tải rồi tải lần lượt theo hồ sơ bạn chọn.',
      lead: 'Khách gửi một tin nhắn Zalo có 30 link, hay bạn gom link cả tuần vào một file ghi chú – mở từng link tải tay vừa lâu vừa dễ sót, dễ tải trùng. tVideoAuto có hộp Tải nhiều link để xử lý cả đợt trong một lần.',
      s: [
        ['Ba cách đưa link vào', ['Dán từ 2 link trở lên vào ô Dán link – hộp Tải nhiều link tự mở.', 'Bấm nút danh sách cạnh TẢI XUỐNG rồi dán cả đoạn văn lẫn lộn – app tự lọc ra link.', 'Kéo thả file .txt / .csv vào cửa sổ, hoặc Mở file .txt / .csv… trong hộp.']],
        ['Xem trước trước khi tải', ['Mỗi link một dòng, có nền tảng và tình trạng: Mới · Đang trong Hàng đợi · Đã tải (có trong Lịch sử).', 'Link trùng – kể cả cùng video nhưng khác dạng link (youtu.be và youtube.com/watch) – tự gộp.', 'Video đã tải mặc định bỏ qua; tích lại nếu muốn tải bản khác.', 'Chọn Hồ sơ tải (1080p MP4, MP3…) và Quy tắc (thư mục, tên file, đăng sau khi tải) cho cả đợt.']],
        ['Không bị nền tảng chặn', 'Các video tải lần lượt theo Cài đặt › Tải xuống: số tải cùng lúc, tối đa mỗi nền tảng và Mức thận trọng. Đợt lớn trên cùng một nền tảng (VD 50 link TikTok) được giãn ra thay vì gửi một lúc; lỗi mạng tự thử lại.'],
      ],
      faq: [['Dán link kênh vào có tải cả kênh không?', 'Không – hộp này dành cho link video. Tải cả kênh / playlist dùng nút Tải toàn bộ kênh.'], ['Giới hạn bao nhiêu link?', 'Không giới hạn cứng; vài trăm link vẫn chạy được, chỉ mất thời gian theo mức giãn cách để không bị chặn.']],
      cta: 'Dán nhiều link vào ô Dán link, hoặc nút danh sách cạnh TẢI XUỐNG.',
    },
    en: {
      slug: 'download-many-videos-from-link-list', name: 'Download many videos from a list of links',
      title: 'Download many videos at once from a list of links (TikTok, YouTube, Facebook) – no duplicates',
      desc: 'Paste a whole message or a .txt file of links: tVideoAuto picks out the links, merges duplicates, skips what you already have and downloads in turn.',
      lead: 'A client sends a message with 30 links, or you collect links in a note all week – opening each one by hand is slow, easy to miss and easy to download twice. tVideoAuto\'s Download many links box handles the whole batch at once.',
      s: [
        ['Three ways to add links', ['Paste 2 or more links into the link box – the Download many links box opens.', 'Click the list button next to DOWNLOAD and paste even mixed text – the app picks out the links.', 'Drag a .txt / .csv file onto the window, or use Open .txt / .csv file… in the box.']],
        ['Preview before downloading', ['One row per link with platform and status: New · Already in the Queue · Already downloaded (in History).', 'Duplicates – even the same video in a different link form (youtu.be vs youtube.com/watch) – are merged.', 'Already-downloaded videos are skipped by default; tick them to download another copy.', 'Pick a Download profile (1080p MP4, MP3…) and a Rule (folder, file name, publish after download) for the batch.']],
        ['Without getting blocked', 'Videos download in turn per Settings › Download: simultaneous downloads, per-platform maximum and the Caution level. A big batch on one platform (say 50 TikTok links) is spaced out instead of sent at once; network errors are retried automatically.'],
      ],
      faq: [['Does pasting a channel link download the whole channel?', 'No – this box is for video links. For a whole channel / playlist use the Download entire channel button.'], ['How many links can I add?', 'There is no hard limit; a few hundred links work fine, it just takes longer because of the spacing that avoids blocks.']],
      cta: 'Paste several links into the link box, or use the list button next to DOWNLOAD.',
    },
  },
  {
    id: 'playlist-dl', topic: 'tai-video', icon: 'layout-grid', web: false, date: '2026-12-24', rel: ['bulk-dl', 'watch-new', 'yt-hd'],
    vi: {
      slug: 'tai-toan-bo-kenh-playlist-youtube-tiktok', name: 'Tải toàn bộ kênh / playlist',
      title: 'Tải toàn bộ video của kênh / playlist YouTube, TikTok – bỏ qua video đã tải, tải tiếp video mới',
      desc: 'Một nút tải cả kênh hay playlist, nhớ video đã có để lần sau chỉ tải phần mới; kết hợp Theo dõi kênh để video mới tự về máy.',
      lead: 'Muốn lưu trữ cả kênh của mình, hay một playlist bài giảng dài trăm video? Tải từng video là không thể. tVideoAuto tải cả kênh / playlist bằng một nút và nhớ những gì đã tải.',
      s: [
        ['Cách tải', { ol: ['Dán link kênh hoặc playlist vào ô Dán link.', 'Bấm nút Tải toàn bộ kênh / playlist (cạnh TẢI XUỐNG).', 'App lấy danh sách rồi tải lần lượt theo hồ sơ đang chọn, giãn cách theo Mức thận trọng.'] }],
        ['Không tải lại video đã có', ['Mỗi video tải xong được ghi vào danh sách đã tải (archive) – bấm lại nút chỉ tải video còn thiếu.', 'Bị ngắt giữa chừng (tắt máy, mất mạng) thì bấm lại là tải tiếp.', 'Thư mục và tên file theo quy tắc: tách thư mục theo kênh / tháng, đặt tên kèm ngày đăng.']],
        ['Về sau: chỉ lấy video mới', 'Thêm kênh vào Kênh theo dõi, bật Tự tải video mới: lần đầu app chỉ đánh dấu video cũ, từ đó video mới đăng tự tải về – không phải nhớ bấm.'],
      ],
      faq: [['Kênh có hàng nghìn video thì sao?', 'Vẫn tải được, chỉ lâu. Nên đặt Mức thận trọng Cân bằng / Cẩn thận và để chạy qua đêm; xem dung lượng ổ trước.'], ['Có tải được video riêng tư / hội viên không?', 'Video riêng tư cần cookie tài khoản có quyền xem; nội dung hội viên / trả phí thì tVideoAuto không tải.']],
      cta: 'Dán link kênh / playlist → nút Tải toàn bộ kênh / playlist.',
    },
    en: {
      slug: 'download-entire-channel-playlist-youtube-tiktok', name: 'Download an entire channel / playlist',
      title: 'Download a whole YouTube / TikTok channel or playlist – skip what you have, get new ones',
      desc: 'One button downloads a whole channel or playlist and remembers what is done, so next time only new videos come down; pair it with channel watching.',
      lead: 'Want to archive your own channel, or a 100-video lecture playlist? Downloading one by one is not realistic. tVideoAuto downloads a whole channel / playlist with one button and remembers what it already has.',
      s: [
        ['How to download', { ol: ['Paste the channel or playlist link into the link box.', 'Click Download entire channel / playlist (next to DOWNLOAD).', 'The app fetches the list and downloads in turn with the current profile, spaced per the Caution level.'] }],
        ['No repeats', ['Each finished video goes into the downloaded list (archive) – clicking again only gets missing videos.', 'Interrupted (PC off, network lost)? Click again to continue.', 'Folders and names follow your rule: subfolders per channel / month, names with the upload date.']],
        ['Later: only new videos', 'Add the channel to Watched channels with Auto-download new videos: the first check only marks old videos, then every new upload downloads by itself.'],
      ],
      faq: [['What about channels with thousands of videos?', 'It works, it just takes time. Use Balanced / Careful caution, let it run overnight and check disk space first.'], ['Private or members-only videos?', 'Private videos need cookies from an account allowed to watch; members-only / paid content is not downloaded by tVideoAuto.']],
      cta: 'Paste the channel / playlist link → Download entire channel / playlist.',
    },
  },
  {
    id: 'watch-hours', topic: 'ghi-live', icon: 'calendar', web: false, date: '2026-12-24', rel: ['rate-limit', 'tiktok-live', 'live-server'],
    vi: {
      slug: 'dat-khung-gio-theo-doi-kenh-ghi-live-dung-gio', name: 'Khung giờ theo dõi kênh: ghi live đúng giờ',
      title: 'Đặt khung giờ theo dõi kênh – ghi live TikTok đúng giờ, không bỏ sót, không bị chặn',
      desc: 'Kênh hay live giờ cố định (5–11h sáng, 20–23h tối): đặt khung giờ để tVideoAuto ưu tiên kiểm tra đúng lúc đó, các kênh khác giãn ra để tránh giới hạn.',
      lead: 'Theo dõi vài chục kênh mà kênh nào cũng kiểm tra mỗi phút thì nền tảng sẽ coi là gọi quá dày. Phần lớn kênh lại live theo giờ quen thuộc. Khung giờ theo dõi giúp app dồn sức vào đúng lúc cần.',
      s: [
        ['Đặt khung giờ cho kênh', ['Kênh theo dõi › Sửa kênh › Khung giờ theo dõi.', 'Ví dụ: 05:00-11:00 · nhiều khung 19:00-23:59;05:00-08:00 · qua nửa đêm 22:00-02:00 · theo thứ T2-T6 19:00-23:00; T7+CN.', 'Để trống = cả ngày.']],
        ['App ưu tiên thế nào', ['Trong khung giờ của mình, kênh được kiểm tra đúng chu kỳ (VD mỗi phút) và hỏi trước.', 'Kênh cả ngày chia phần còn lại theo Kiểm tra live tối đa (lượt / phút mỗi nền tảng) – nhiều kênh thì chu kỳ tự giãn, rải ngẫu nhiên.', 'Nền tảng báo giới hạn thì kênh cả ngày giãn thêm, kênh có khung giờ vẫn được ưu tiên khi hết nghỉ.']],
        ['Mẹo', 'Nhóm kênh theo giờ live (cột Nhóm) để sửa khung giờ cả nhóm nhanh. Kênh live bất chợt cứ để cả ngày – app vẫn kiểm tra, chỉ thưa hơn vài phút.'],
      ],
      faq: [['Ngoài khung giờ kênh live thì có ghi không?', 'Không kiểm tra ngoài khung giờ nên sẽ không ghi. Kênh hay live lệch giờ thì nới khung hoặc để cả ngày.'], ['Có khác Lịch theo dõi kênh trong Cài đặt?', 'Lịch theo dõi kênh là giờ chung cho mọi kênh (VD chỉ theo dõi buổi tối); khung giờ là riêng từng kênh.']],
      cta: 'Kênh theo dõi › Sửa kênh › Khung giờ theo dõi.',
    },
    en: {
      slug: 'set-channel-watch-hours-record-lives-on-time', name: 'Channel watch hours: record lives on time',
      title: 'Set channel watch hours – record TikTok lives on time without missing or getting blocked',
      desc: 'Channels that go live at fixed times (5–11 am, 8–11 pm): set watch hours so tVideoAuto checks them first then, and spaces out the rest to avoid limits.',
      lead: 'Watching dozens of channels and checking each every minute looks like too many calls to a platform. Yet most channels go live at familiar times. Watch hours let the app focus where it matters.',
      s: [
        ['Set hours for a channel', ['Watched channels › Edit channel › Watch hours.', 'Examples: 05:00-11:00 · several ranges 19:00-23:59;05:00-08:00 · across midnight 22:00-02:00 · by weekday Mon-Fri 19:00-23:00; Sat+Sun.', 'Empty = all day.']],
        ['How the app prioritises', ['Inside its hours a channel is checked on its own interval (e.g. every minute) and asked first.', 'All-day channels share the rest of Max live checks (per minute per platform) – with many channels the interval stretches automatically, at random times.', 'When a platform rate-limits, all-day channels stretch further; channels with hours still go first when the pause ends.']],
        ['Tip', 'Group channels by live time (Group column) to edit a whole group quickly. Channels that go live at random can stay all-day – they are still checked, just a few minutes apart.'],
      ],
      faq: [['Will it record a live outside the hours?', 'It does not check outside the hours, so no. Widen the hours or use all-day for channels with irregular times.'], ['How is this different from the channel watch schedule in Settings?', 'The watch schedule is one time window for every channel (e.g. evenings only); watch hours are per channel.']],
      cta: 'Watched channels › Edit channel › Watch hours.',
    },
  },
  {
    id: 'rate-limit', topic: 'quan-ly', icon: 'clock', web: false, date: '2026-12-24', rel: ['watch-hours', 'yt-bot', 'bulk-dl'],
    vi: {
      slug: 'tiktok-gioi-han-tan-suat-429-khi-theo-doi-nhieu-kenh', name: 'TikTok giới hạn tần suất (429) khi theo dõi nhiều kênh',
      title: 'Lỗi "nền tảng đang giới hạn tần suất" (429) khi theo dõi nhiều kênh TikTok – cách tránh',
      desc: 'Theo dõi nhiều kênh, tải nhiều video một lúc dễ bị TikTok / YouTube báo gọi quá dày. Cách chỉnh Mức thận trọng, khung giờ, số tải cùng lúc để hết bị chặn.',
      lead: 'Bảng Kênh theo dõi toàn dòng "Nền tảng đang giới hạn tần suất – tạm nghỉ tới…"? Đó là nền tảng báo bạn gọi quá dày (HTTP 429 / captcha). App đã tự nghỉ, nhưng chỉnh vài cài đặt sẽ giúp hiếm khi gặp lại.',
      s: [
        ['Vì sao bị', ['Mỗi kênh theo dõi live là một lượt hỏi mỗi chu kỳ: 50 kênh × mỗi phút = 50 lượt / phút tới cùng nền tảng.', 'Tải nhiều video cùng lúc trên một nền tảng, tải cả kênh dài.', 'Nhiều máy / app cùng một mạng (cùng địa chỉ IP) cùng hỏi.']],
        ['Chỉnh trong tVideoAuto', { ol: ['Cài đặt › Tải xuống › Mức thận trọng: chọn Cẩn thận (giãn 5 giây, 1 tải / nền tảng, 6 lượt kiểm tra live / phút).', 'Đặt Khung giờ theo dõi cho kênh live giờ cố định – được ưu tiên, kênh cả ngày tự giãn ra.', 'Giảm Số video tải cùng lúc khi tải đợt lớn.'] }],
        ['App tự làm gì khi bị giới hạn', 'Nghỉ cả nền tảng 1 → 2 → 4… phút (tối đa 30), sau đó không hỏi dồn mọi kênh một lúc mà rải dần; chu kỳ kiểm tra kênh cả ngày giãn thêm và chỉ rút lại sau 30 phút yên ổn. Không né bằng đổi IP / giả danh – chỉ giãn cách cho đúng mức.'],
      ],
      faq: [['Có làm chậm phát hiện live không?', 'Kênh có khung giờ vẫn được kiểm tra đúng chu kỳ; kênh cả ngày có thể phát hiện trễ vài phút.'], ['Đang bị giới hạn thì có mất bản ghi live đang ghi không?', 'Không – việc đang ghi vẫn chạy; chỉ lượt kiểm tra kênh mới tạm dừng.']],
      cta: 'Cài đặt › Tải xuống › Mức thận trọng – chọn Cẩn thận nếu hay bị giới hạn.',
    },
    en: {
      slug: 'tiktok-rate-limit-429-many-channels', name: 'TikTok rate limits (429) with many watched channels',
      title: '"Platform is rate-limiting" (429) when watching many TikTok channels – how to avoid it',
      desc: 'Watching many channels or downloading a lot at once makes TikTok / YouTube say you call too often. Tune Caution level, watch hours and parallel downloads.',
      lead: 'Is your Watched channels table full of "Platform is rate-limiting – pausing until…"? The platform says you call too often (HTTP 429 / captcha). The app already pauses, but a few settings make it rare.',
      s: [
        ['Why it happens', ['Each live-watched channel is one request per interval: 50 channels × every minute = 50 requests / minute to one platform.', 'Many simultaneous downloads on one platform, or a long channel download.', 'Several PCs / apps on the same network (same IP address) asking at once.']],
        ['Fix it in tVideoAuto', { ol: ['Settings › Download › Caution level: choose Careful (5 s spacing, 1 download / platform, 6 live checks / minute).', 'Set Watch hours for channels with fixed live times – they get priority and all-day channels are spaced out.', 'Lower Videos downloaded at once for big batches.'] }],
        ['What the app does when limited', 'Pauses that platform 1 → 2 → 4… minutes (max 30), then resumes gradually instead of asking every channel at once; all-day check intervals stretch and only shrink after 30 quiet minutes. No IP changing or impersonation – just proper spacing.'],
      ],
      faq: [['Will lives be detected later?', 'Channels with watch hours keep their interval; all-day channels may be detected a few minutes later.'], ['Does a limit stop a recording in progress?', 'No – recordings continue; only new channel checks pause.']],
      cta: 'Settings › Download › Caution level – pick Careful if you are often limited.',
    },
  },
  {
    id: 'h265', topic: 'ghi-live', icon: 'monitor-play', web: false, date: '2026-12-24', rel: ['tiktok-live', 'pc-live', 'lossless'],
    vi: {
      slug: 'live-tiktok-h265-hay-h264-chon-luong-net-nhat', name: 'Live TikTok H.265 hay H.264?',
      title: 'Ghi live TikTok: luồng H.265 hay H.264 – chọn sao cho nét nhất mà vẫn mở được mọi nơi',
      desc: 'TikTok phát live song song H.264 và H.265 (thường thêm bản gốc nét nhất). Khác nhau thế nào, khi nào chọn Nét nhất, khi nào Ưu tiên H.264.',
      lead: 'Cùng một buổi live, TikTok có thể phát nhiều luồng: H.264 quen thuộc và H.265 (HEVC) nén tốt hơn – đôi khi chỉ H.265 mới có bản gốc 1080p. tVideoAuto cho bạn chọn.',
      s: [
        ['Khác nhau ở đâu', ['H.265: cùng độ nét, file nhỏ hơn khoảng 30–50%; thường có thêm bản gốc nét nhất.', 'H.264: mở được ở mọi máy, TV, điện thoại cũ, trình chỉnh sửa video.', 'Một số kênh chỉ phát H.265 – khi đó app ghi H.265.']],
        ['Chọn trong tVideoAuto', ['Cài đặt › Theo dõi kênh & live › Luồng live TikTok.', 'Nét nhất (mặc định): lấy luồng gần chất lượng bạn chọn nhất; bằng nhau thì H.264.', 'Ưu tiên H.264: máy / trình phát cũ, cần đăng lại ngay không xử lý.']],
        ['Cần ffmpeg mới', 'Ghi FLV H.265 cần ffmpeg đời mới – bản app tự tải về đã đáp ứng. Nếu ffmpeg trên máy quá cũ, app tự chuyển sang H.264 khi kênh có.'],
      ],
      faq: [['File H.265 có đăng YouTube được không?', 'Được – YouTube nhận H.265. Một số nền tảng / trình chỉnh sửa cũ thì không, khi đó chọn Ưu tiên H.264.'], ['Đổi lựa chọn có áp dụng cho live đang ghi?', 'Không – áp dụng từ lần ghi tiếp theo.']],
      cta: 'Cài đặt › Theo dõi kênh & live › Luồng live TikTok.',
    },
    en: {
      slug: 'tiktok-live-h265-or-h264-best-quality', name: 'TikTok live: H.265 or H.264?',
      title: 'Recording TikTok lives: H.265 or H.264 stream – sharpest picture that still plays everywhere',
      desc: 'TikTok broadcasts lives in both H.264 and H.265 (often with an extra original-quality stream). The difference, and when to pick Best quality or Prefer H.264.',
      lead: 'The same live can come in several streams: familiar H.264 and better-compressed H.265 (HEVC) – sometimes only H.265 carries the original 1080p. tVideoAuto lets you choose.',
      s: [
        ['What differs', ['H.265: same sharpness at roughly 30–50% smaller files; often an extra original-quality stream.', 'H.264: plays on every PC, TV, older phone and video editor.', 'Some channels broadcast only H.265 – then the app records H.265.']],
        ['Choose in tVideoAuto', ['Settings › Channel watch & live › TikTok live stream.', 'Best quality (default): the stream closest to your chosen quality; on a tie, H.264.', 'Prefer H.264: older PCs / players, or reposting without processing.']],
        ['Needs a recent ffmpeg', 'Recording H.265 FLV needs a recent ffmpeg – the one the app downloads is fine. If the PC\'s ffmpeg is too old, the app falls back to H.264 when available.'],
      ],
      faq: [['Can I upload H.265 files to YouTube?', 'Yes – YouTube accepts H.265. Some older platforms / editors do not; choose Prefer H.264 then.'], ['Does changing it affect a live being recorded?', 'No – it applies from the next recording.']],
      cta: 'Settings › Channel watch & live › TikTok live stream.',
    },
  },
  {
    id: 'disk-full', topic: 'quan-ly', icon: 'hard-drive', web: false, date: '2026-12-24', rel: ['cleanup', 'cloud-save', 'live-server'],
    vi: {
      slug: 'ghi-live-dai-bi-day-o-cung-cach-xu-ly', name: 'Ghi live dài bị đầy ổ cứng',
      title: 'Ghi live dài bị đầy ổ cứng, file hỏng? Giữ trống tối thiểu, tự dọn và chuyển ổ lưu',
      desc: 'Live nhiều giờ mỗi ngày làm ổ đầy nhanh, ghi tới hết ổ thì file hỏng. Cách tVideoAuto giữ trống, tự dọn video đã đăng và báo khi ổ dữ liệu đầy.',
      lead: 'Một buổi live 1080p vài giờ có thể nặng vài GB; theo dõi nhiều kênh thì ổ đầy trong vài ngày. Ghi đến byte cuối cùng của ổ là file hỏng, app cũng không lưu được cài đặt.',
      s: [
        ['Phòng trước', ['Cài đặt › Tải xuống › Giữ trống tối thiểu (mặc định 2 GB): ổ còn ít hơn thì không bắt đầu việc mới, dừng an toàn việc đang ghi.', 'Thanh Ổ lưu ở góc dưới cho biết dung lượng; chuyển đỏ khi sắp đầy.', 'Chọn thư mục lưu ở ổ lớn (ổ D:, ổ ngoài) thay vì ổ hệ thống.']],
        ['Tự dọn', ['Cài đặt › Tải xuống › Tự dọn ổ đĩa: video đã đăng xong quá N ngày hoặc khi ổ còn dưới N GB → Thùng rác / xoá hẳn / chép lên Drive, NAS rồi xoá.', 'Chỉ dọn video đã đăng, không đụng video chưa đăng hay đang chờ Lịch đăng.']],
        ['Ổ chứa dữ liệu app đầy', 'Nếu ổ chứa thư mục dữ liệu của app (cấu hình, Lịch sử) đầy, app báo "Không ghi được dữ liệu – ổ đĩa đầy?" kèm dung lượng còn trống, giữ nguyên dữ liệu cũ; giải phóng ổ là app tự lưu lại.'],
      ],
      faq: [['File live đang ghi dở khi ổ đầy có dùng được không?', 'App dừng an toàn trước khi hết ổ nên phần đã ghi vẫn mở được.'], ['Có chuyển cả thư mục cài sang ổ khác được không?', 'Được – Cài đặt › Bản quyền & cập nhật › Thư mục cài › Di chuyển…']],
      cta: 'Cài đặt › Tải xuống › Giữ trống tối thiểu + Tự dọn ổ đĩa.',
    },
    en: {
      slug: 'long-live-recordings-disk-full-fix', name: 'Long live recordings fill the disk',
      title: 'Long live recordings fill your disk and break files? Keep space free, auto-clean, move storage',
      desc: 'Hours of lives every day fill a disk fast, and recording to the last byte breaks files. How tVideoAuto keeps space free, cleans up and warns when full.',
      lead: 'A multi-hour 1080p live can weigh several GB; watch many channels and the disk is full in days. Recording to the last byte breaks the file, and the app cannot save its settings either.',
      s: [
        ['Prevent it', ['Settings › Download › Keep at least free (default 2 GB): below that no new job starts and recordings stop safely.', 'The Storage bar at the bottom shows free space and turns red when nearly full.', 'Save to a big drive (D:, external) rather than the system drive.']],
        ['Clean up automatically', ['Settings › Download › Auto disk cleanup: posted videos older than N days, or when free space drops below N GB → Recycle Bin / delete / copy to Drive, NAS then delete.', 'Only posted videos are cleaned – never unposted ones or those waiting in the Posting schedule.']],
        ['When the app\'s data drive is full', 'If the drive holding the app data (settings, History) is full, the app says "Could not save data – drive full?" with the free space and keeps the old data; free up space and it saves again.'],
      ],
      faq: [['Is a recording cut off by a full disk usable?', 'The app stops safely before the disk runs out, so the recorded part plays.'], ['Can I move the whole install folder to another drive?', 'Yes – Settings › License & updates › Install folder › Move…']],
      cta: 'Settings › Download › Keep at least free + Auto disk cleanup.',
    },
  },
  {
    id: 'dl-errors', topic: 'tai-video', icon: 'circle-help', web: false, date: '2026-12-24', rel: ['yt-bot', 'cookies-file', 'rate-limit'],
    vi: {
      slug: 'tai-video-bi-loi-giua-chung-tu-thu-lai', name: 'Tải video bị lỗi: đọc lỗi & tự thử lại',
      title: 'Tải video bị lỗi giữa chừng – đọc thông báo lỗi, tự thử lại và gửi file chẩn đoán',
      desc: 'Lỗi mạng, máy chủ 503, video riêng tư, cần đăng nhập… tVideoAuto dịch lỗi dễ hiểu, tự tải lại lỗi tạm thời và có file chẩn đoán để gửi hỗ trợ.',
      lead: 'Thẻ đỏ "Lỗi" trong Hàng đợi không phải lúc nào cũng cần bạn làm gì. Có lỗi tự hết khi thử lại, có lỗi cần cookie, có lỗi là video đã bị xoá. Biết loại nào giúp xử lý nhanh.',
      s: [
        ['Lỗi tạm thời – app tự thử lại', ['Mất mạng, hết thời gian chờ, máy chủ 5xx: chờ 1 → 2 → 4 phút rồi tự tải lại, tối đa 3 lần (Cài đặt › Tải xuống › Tự thử lại khi lỗi tạm thời).', 'Thẻ lỗi ghi rõ "tự thử lại lúc 21:12 (lần 2/3)".']],
        ['Lỗi cần bạn xử lý', ['Cần đăng nhập / giới hạn tuổi / xác minh không phải bot → chọn cookie trình duyệt ở Cài đặt › Đăng nhập & cookies.', 'Video riêng tư, đã xoá, chặn theo quốc gia → không tải được bằng link đó.', 'Bị từ chối (403) → cập nhật yt-dlp ở Cài đặt › Công cụ.', 'Nền tảng giới hạn tần suất (429) → app tự nghỉ; chỉnh Mức thận trọng.']],
        ['Vẫn chưa rõ?', 'Chọn thẻ lỗi xem dải lỗi bên dưới (đủ lý do + dòng gốc, Sao chép lỗi, Nhật ký). Hoặc Cài đặt › Bản quyền & cập nhật › Lưu file chẩn đoán… rồi gửi tinsoftware – file không chứa token, mật khẩu, cookie.'],
      ],
      faq: [['Chọn nhiều thẻ lỗi để tải lại một lần được không?', 'Được – chọn nhiều mục (Ctrl / Shift + bấm) rồi bấm Tải lại trên thanh "N mục đã chọn".'], ['Lỗi do nền tảng chặn có tự thử lại không?', 'Không – thử lại chỉ làm bị chặn lâu hơn; app nghỉ theo giới hạn của nền tảng.']],
      cta: 'Hàng đợi › chọn thẻ lỗi; Cài đặt › Bản quyền & cập nhật › Lưu file chẩn đoán…',
    },
    en: {
      slug: 'video-download-failed-errors-auto-retry', name: 'Failed downloads: errors & auto-retry',
      title: 'Video download failed halfway – read the error, let it retry, send a diagnostics file',
      desc: 'Network drops, server 503, private videos, sign-in required… tVideoAuto explains errors plainly, retries temporary ones and has a diagnostics file for support.',
      lead: 'A red "Error" card in the Queue does not always need you. Some errors vanish on retry, some need cookies, some mean the video is gone. Knowing which is which saves time.',
      s: [
        ['Temporary errors – the app retries', ['Network loss, timeouts, server 5xx: waits 1 → 2 → 4 minutes and downloads again, up to 3 times (Settings › Download › Auto-retry on temporary errors).', 'The error card says "auto-retry at 21:12 (2/3)".']],
        ['Errors that need you', ['Sign-in / age limit / "not a bot" check → choose browser cookies in Settings › Sign-in & cookies.', 'Private, deleted or geo-blocked video → cannot be downloaded from that link.', 'Forbidden (403) → update yt-dlp in Settings › Tools.', 'Rate-limited (429) → the app pauses; tune the Caution level.']],
        ['Still unclear?', 'Select the error card to see the error strip below (full reason + original line, Copy error, Log). Or Settings › License & updates › Save diagnostics file… and send it to tinsoftware – it holds no tokens, passwords or cookies.'],
      ],
      faq: [['Can I retry many failed cards at once?', 'Yes – select several (Ctrl / Shift + click) and click Download again on the "N selected" bar.'], ['Are platform blocks retried automatically?', 'No – retrying only prolongs the block; the app pauses per the platform\'s limit.']],
      cta: 'Queue › select the error card; Settings › License & updates › Save diagnostics file…',
    },
  },
];

const BY_ID = new Map(ARTICLES.map((a) => [a.id, a]));
export const articleById = (id) => BY_ID.get(id) || null;
export const articleBySlug = (lang, slug) => ARTICLES.find((a) => a[lang === 'en' ? 'en' : 'vi'].slug === slug) || null;
/** đường dẫn trang bài viết / trang Bài viết theo ngôn ngữ */
export const artPath = (lang, a) => (lang === 'en' ? '/en/blog' : '/blog') + (a ? '/' + a[lang === 'en' ? 'en' : 'vi'].slug : '');
/** trang chuyên mục: /blog/cat/<slug vi> · /en/blog/cat/<slug en> */
export const topicPath = (lang, tp) => (lang === 'en' ? '/en/blog/cat/' : '/blog/cat/') + tp.slug[lang === 'en' ? 'en' : 'vi'];
export const topicById = (id) => TOPICS.find((x) => x.id === id) || null;
export const topicBySlug = (lang, slug) => TOPICS.find((x) => x.slug[lang === 'en' ? 'en' : 'vi'] === slug) || null;

const escH = (x) => String(x).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);

/** khối "Bài viết hướng dẫn" ở trang chính: mỗi chủ đề một cột, liệt kê tên bài */
export function homeGuidesHtml(lang) {
  const L = lang === 'en' ? 'en' : 'vi', u = ART_UI[L];
  const col = (tp) => `<div class="gtopic"><h3>${ic(tp.icon)}<a href="${topicPath(L, tp)}">${escH(tp[L][0])}</a></h3><ul>${ARTICLES.filter((a) => a.topic === tp.id)
    .map((a) => `<li><a href="${artPath(L, a)}">${escH(a[L].name)}</a></li>`).join('')}</ul></div>`;
  return `<section class="box sec guides" id="blog"><h2>${ic('book-open')}${escH(u.homeH)}</h2><div class="gcols">${TOPICS.map(col).join('')}</div>
<p><a class="btn sm" href="${artPath(L)}">${ic('arrow-right')}<span>${escH(u.homeAll)}</span></a></p></section>`;
}
