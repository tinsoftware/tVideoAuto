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
