// tVideoAuto web – trang chính (vi: "/", en: "/en") + trang riêng từng nền tảng (/tiktok, /en/tiktok…) cho SEO.
// Dựng sẵn trên Worker; script nội tuyến nhỏ gọi /api/v1/resolve. Chữ hiển thị ở T (vi / en) và PLATS.
import { ic } from './icons.js';
import { scanFb } from './scan.js';
import { SHORT_RE } from './short.js';
import { ARTICLES, TOPICS, artPath, topicPath, homeGuidesHtml } from './articles.js';

export const SITE = 'https://tvideoauto.tinsoftware.net';
export const INTRO_URL = 'https://tinsoftware.net/app/tvideoauto';
export const INTRO_URL_EN = 'https://tinsoftware.net/en/app/tvideoauto';

// Nền tảng bản web tải được (mode: video | thumb). key = mã nền tảng của API (worker.js), re = máy chủ để trang tự nhận link.
export const PLATS = [
  {
    slug: 'tiktok', has: ['video', 'audio', 'image'], key: 'tiktok', name: 'TikTok', mode: 'video', re: '^(?:www\\.|m\\.|vt\\.|vm\\.)?tiktok\\.com$',
    vi: { how: 'Mở video trong app TikTok → Chia sẻ → Sao chép liên kết (link vt.tiktok.com cũng được).', note: 'Tải video (giữ watermark như nút Tải của TikTok), nhạc nền MP3 và ảnh bìa; video tác giả tắt tải thì không tải được.' },
    en: { how: 'Open the video in TikTok → Share → Copy link (vt.tiktok.com links work too).', note: 'Downloads the video (with the watermark, like TikTok’s own Download button), the MP3 sound and the cover; videos with downloads turned off can’t be downloaded.' },
  },
  {
    slug: 'facebook', has: ['video', 'audio', 'image'], key: 'fb', name: 'Facebook', mode: 'video', re: '(?:^|\\.)(?:facebook\\.com|fb\\.com|fb\\.watch)$',
    vi: { how: 'Bấm Chia sẻ dưới video → Sao chép liên kết. Hỗ trợ video, Watch, Reels và link fb.watch.', note: 'Lấy bản Full HD 1080p (ghép ngay trên trình duyệt) hoặc HD, kèm âm thanh M4A / MP3 và ảnh bìa. Chỉ video công khai – video trong nhóm kín / riêng tư dùng bản máy tính.' },
    en: { how: 'Tap Share under the video → Copy link. Works with videos, Watch, Reels and fb.watch links.', note: 'Gets Full HD 1080p (merged in your browser) or HD, plus M4A / MP3 audio and the cover. Public videos only – private or closed-group videos need the desktop app.' },
  },
  {
    slug: 'instagram', has: ['video', 'image'], key: 'ig', name: 'Instagram', mode: 'video', re: '^(?:www\\.|m\\.)?(?:instagram\\.com|instagr\\.am)$',
    vi: { how: 'Bấm biểu tượng chia sẻ của bài / Reels → Sao chép liên kết.', note: 'Chỉ bài và Reels công khai – Story, tài khoản riêng tư dùng bản máy tính.' },
    en: { how: 'Tap the share icon on the post / Reel → Copy link.', note: 'Public posts and Reels only – Stories and private accounts need the desktop app.' },
  },
  {
    slug: 'threads', has: ['video', 'image'], key: 'th', name: 'Threads', mode: 'video', re: '^(?:www\\.)?threads\\.(?:net|com)$',
    vi: { how: 'Bấm biểu tượng chia sẻ dưới bài → Sao chép liên kết.', note: 'Chỉ bài công khai; bài nhiều video có nhiều nút tải.' },
    en: { how: 'Tap the share icon under the post → Copy link.', note: 'Public posts only; posts with several videos get several buttons.' },
  },
  {
    slug: 'x-twitter', has: ['video', 'image'], key: 'x', name: 'X (Twitter)', mode: 'video', re: '^(?:www\\.|mobile\\.|d\\.)?(?:x|twitter|fxtwitter|vxtwitter|fixupx|fixvx)\\.com$',
    vi: { how: 'Bấm Chia sẻ dưới bài → Sao chép liên kết.', note: 'Tải bản chất lượng cao nhất; bài nhiều video có nhiều nút tải.' },
    en: { how: 'Tap Share under the post → Copy link.', note: 'Downloads the highest quality; posts with several videos get several buttons.' },
  },
  {
    slug: 'youtube', has: ['video', 'audio', 'image'], key: 'yt', name: 'YouTube', mode: 'video', re: '(?:^|\\.)(?:youtube\\.com|youtu\\.be|youtube-nocookie\\.com)$',
    vi: { how: 'Bấm Chia sẻ dưới video → Sao chép (video thường, Shorts đều được).', note: 'Tải video ở chất lượng YouTube có sẵn liền tiếng (thường 360p), âm thanh M4A và ảnh bìa tới 1280×720. Full HD / 4K cần ghép hình + tiếng → bản máy tính.' },
    en: { how: 'Tap Share under the video → Copy (videos and Shorts both work).', note: 'Downloads the video in the quality YouTube serves with sound built in (usually 360p), M4A audio and the thumbnail up to 1280×720. Full HD / 4K needs video + audio merged → desktop app.' },
  },
  {
    slug: 'pinterest', has: ['video', 'image'], key: 'pin', name: 'Pinterest', mode: 'video', re: '(?:^|\\.)(?:pinterest\\.[a-z.]{2,6}|pin\\.it)$',
    vi: { how: 'Mở Pin video → Chia sẻ → Sao chép liên kết (link pin.it cũng được).', note: 'Lấy bản MP4 lớn nhất Pinterest cung cấp.' },
    en: { how: 'Open the video Pin → Share → Copy link (pin.it links work too).', note: 'Gets the largest MP4 Pinterest provides.' },
  },
  {
    slug: 'telegram', has: ['video', 'image'], key: 'tg', name: 'Telegram', mode: 'video', re: '^(?:www\\.)?(?:t\\.me|telegram\\.me|telegram\\.dog)$',
    vi: { how: 'Nhấn giữ / chuột phải bài trong kênh công khai → Sao chép liên kết (dạng t.me/kenh/123).', note: 'Chỉ kênh công khai; video quá lớn Telegram không phát trên web thì dùng bản máy tính.' },
    en: { how: 'Long-press / right-click a post in a public channel → Copy link (like t.me/channel/123).', note: 'Public channels only; videos too large for Telegram’s web preview need the desktop app.' },
  },
  {
    slug: 'streamable', has: ['video', 'image'], key: 'sa', name: 'Streamable', mode: 'video', re: '^(?:www\\.)?streamable\\.com$',
    vi: { how: 'Dán link streamable.com/… của video.', note: 'Lấy bản MP4 gốc.' },
    en: { how: 'Paste the streamable.com/… link of the video.', note: 'Gets the original MP4.' },
  },
  {
    slug: 'imgur', has: ['video', 'image'], key: 'im', name: 'Imgur', mode: 'video', re: '^(?:www\\.|i\\.|m\\.)?imgur\\.com$',
    vi: { how: 'Dán link imgur.com/… hoặc i.imgur.com/….mp4 của một video / GIF động.', note: 'Album nhiều ảnh dùng bản máy tính.' },
    en: { how: 'Paste the imgur.com/… or i.imgur.com/….mp4 link of a single video / animated GIF.', note: 'Albums need the desktop app.' },
  },
];
export const SLUGS = PLATS.map((p) => p.slug);
// chỉ bản máy tính (yt-dlp) – trang vẫn nhận ra để báo rõ
const DESK_RE = [
  ['(?:^|\\.)vimeo\\.com$', 'Vimeo'], ['(?:^|\\.)dailymotion\\.com$|^dai\\.ly$', 'Dailymotion'], ['(?:^|\\.)reddit\\.com$|^v\\.redd\\.it$', 'Reddit'],
  ['(?:^|\\.)twitch\\.tv$', 'Twitch'], ['(?:^|\\.)bilibili\\.(?:com|tv)$', 'Bilibili'], ['(?:^|\\.)soundcloud\\.com$', 'SoundCloud'],
  ['(?:^|\\.)bsky\\.app$', 'Bluesky'], ['(?:^|\\.)linkedin\\.com$', 'LinkedIn'], ['(?:^|\\.)snapchat\\.com$', 'Snapchat'], ['(?:^|\\.)douyin\\.com$', 'Douyin'],
];
const DESK_NAMES = ['YouTube Full HD / 4K', 'Vimeo', 'Dailymotion', 'Reddit', 'Twitch', 'Bilibili', 'SoundCloud', 'Bluesky', 'LinkedIn', 'Douyin'];

export const T = {
  vi: {
    lang: 'vi',
    title: 'tVideoAuto • Tải video TikTok, YouTube, Facebook, Instagram, Threads, X – miễn phí',
    desc: 'Tải video TikTok, YouTube, Facebook, Instagram, Threads, X (Twitter), Pinterest, Telegram công khai, âm thanh và ảnh bìa về điện thoại / máy tính – miễn phí, không cần đăng nhập, không cài app.',
    sub: 'Bản web',
    h1: 'Tải video TikTok, YouTube, Facebook, Instagram…',
    lead: 'Dán link video công khai – tự nhận nền tảng và lấy thông tin ngay. Tải video MP4, âm thanh, ảnh bìa (nếu nền tảng có) – file gốc, không cần đăng nhập.',
    ph: 'Dán link TikTok, Facebook, Instagram, Threads, X, YouTube…',
    phOne: (n) => 'Dán link ' + n + '…',
    lpTitle: (n) => 'tVideoAuto • Tải video ' + n + ' – miễn phí, không cần đăng nhập',
    lpH1: (n) => 'Tải video ' + n,
    lpDesc: (n, note) => 'Tải video ' + n + ' công khai về điện thoại, máy tính – miễn phí, không cài app. ' + note,
    howQ: (n) => 'Cách lấy link ' + n + '?',
    found: 'Nhận ra link',
    part: 'Video',
    paste: 'Dán',
    go: 'TẢI',
    busy: 'Đang lấy thông tin…',
    save: 'TẢI MP4',
    saveImg: 'ẢNH BÌA',
    saveAud: 'ÂM THANH',
    mx: { av1: 'AV1 – máy này có thể không mở được, nên tải bản HD', conv: 'chuyển cho máy này (lâu hơn)', convIng: 'Đang chuyển cho máy này', convFail: 'Không chuyển được trên máy này – hãy tải bản HD hoặc dùng bản máy tính.', tag: 'ghép trên trình duyệt', get: 'Đang tải', join: 'Đang ghép hình + tiếng…', enc: 'Đang chuyển MP3', done: 'Đã lưu', fail: 'Không ghép được trên trình duyệt này – hãy tải bản HD hoặc dùng bản máy tính.', mp3fail: 'Trình duyệt này không chuyển được MP3 – hãy tải bản M4A.', big: 'Video lớn (%s) – ghép trên iPhone / iPad có thể hết bộ nhớ và đóng trang. Vẫn thử?', hint: 'Bản Full HD: Facebook để hình và tiếng riêng – trang tải cả hai rồi ghép ngay trên máy bạn (không mã hoá lại, máy chủ không lưu). Video dài cần nhiều bộ nhớ.' },
    hd: 'TẢI MP4 HD',
    notes: { ythd: 'Đây là chất lượng YouTube có sẵn liền tiếng. Full HD / 4K cần ghép hình + tiếng → dùng bản máy tính.', ytnovid: 'YouTube chưa cho máy chủ tải video này – tải ảnh bìa ở đây, video dùng bản máy tính.', ytlive: 'Đang phát trực tiếp – ghi live bằng bản máy tính.' },
    langBtn: 'English',
    guides: 'Blog',
    theme: 'Sáng / tối',
    about: 'Giới thiệu tVideoAuto',
    platH: 'Nền tảng hỗ trợ',
    tags: { video: 'Video', audio: 'Âm thanh', image: 'Ảnh bìa' },
    deskOnly: 'Chỉ bản máy tính: ',
    deskMore: ' và hàng nghìn trang khác.',
    allPlat: 'Tất cả nền tảng',
    faqH: 'Câu hỏi thường gặp',
    deskH: 'Cần nhiều hơn? Dùng bản máy tính',
    desk: [
      'Video YouTube Full HD / 4K, Story, video riêng tư / nhóm (đăng nhập bằng tài khoản của bạn) và hàng nghìn trang khác',
      'Tự ghi livestream TikTok, tự tải video mới của kênh theo dõi',
      'Xử lý video (cắt 9:16, đổi tốc độ, ghép logo…) và đăng lên YouTube, Facebook…',
    ],
    deskBtn: 'TẢI BẢN MÁY TÍNH',
    deskNote: 'Windows – miễn phí, đang thử nghiệm',
    privacy: 'Chính sách riêng tư',
    terms: 'Điều khoản',
    noStore: 'Bản web không lưu link bạn dán và không lưu file trên máy chủ.',
    rights: 'Chỉ tải, ghi và đăng lại nội dung bạn sở hữu hoặc được chủ sở hữu cho phép. Bạn chịu trách nhiệm tuân thủ điều khoản của từng nền tảng và luật bản quyền.',
    faq: [
      ['tVideoAuto bản web có miễn phí không?', 'Có. Không cần đăng ký, không cài app: mở trang trên điện thoại hoặc máy tính, dán link là tải.'],
      ['Có cần đăng nhập TikTok, Facebook, Instagram… không?', 'Không. Bản web chỉ tải nội dung công khai – thứ ai cũng xem được khi chưa đăng nhập. Video riêng tư, trong nhóm kín, Story… dùng bản máy tính (đăng nhập bằng tài khoản của chính bạn).'],
      ['Video tải về nằm ở đâu?', 'Trong thư mục Tải xuống. iPhone / iPad: Safari hỏi Tải về → mở app Tệp › Tải về, bấm Chia sẻ › Lưu video để đưa vào Ảnh. Android: thư mục Download hoặc app Files.'],
      ['Sao cách bấm tải lại hiện hộp thoại chọn nơi lưu?', 'Do cài đặt của trình duyệt, trang web không tắt được. Chrome: Cài đặt › Tệp đã tải xuống › tắt "Hỏi vị trí lưu từng tệp trước khi tải xuống". Edge: Cài đặt › Tệp tải xuống › tắt "Hỏi tôi phải làm gì với mỗi lượt tải xuống". Firefox: Cài đặt › Tệp và ứng dụng › chọn "Lưu tệp vào" Tải xuống. Tắt xong, bấm tải là file vào thẳng thư mục Tải xuống.'],
      ['Chất lượng video thế nào?', 'Là file gốc nền tảng cung cấp sẵn liền tiếng, không nén lại: Facebook ghi HD chỉ khi file thật từ 720p trở lên (web đọc độ phân giải trong file), X lấy bản bitrate cao nhất, YouTube thường là 360p. Facebook Full HD 1080p (hình + tiếng tách rời) được ghép ngay trên trình duyệt; YouTube Full HD / 4K thì dùng bản máy tính.'],
      ['Có tải riêng âm thanh hay ảnh bìa được không?', 'Có, khi nền tảng có sẵn: âm thanh với TikTok (nhạc nền MP3), YouTube và Facebook (M4A); ảnh bìa với mọi nền tảng. Nút ÂM THANH (MP3) đổi bản M4A sang MP3 ngay trên trình duyệt; cắt đoạn thì dùng bản máy tính.'],
      ['Vì sao video TikTok vẫn có watermark?', 'tVideoAuto tải đúng file TikTok cho tải (như nút Tải trong app) và giữ watermark để tôn trọng tác giả – chúng tôi không làm tính năng xóa watermark.'],
      ['Vì sao YouTube chỉ có 360p?', 'YouTube chỉ cung cấp sẵn bản liền tiếng ở chất lượng thấp; Full HD / 4K là hình và tiếng tách rời, phải ghép (render). Bản máy tính tVideoAuto ghép ngay trên máy bạn. Đôi khi YouTube không cho máy chủ tải – khi đó vẫn tải được ảnh bìa.'],
      ['Vì sao có link báo không tải được?', 'Video đã bị xóa, riêng tư, giới hạn tuổi / quốc gia, tác giả tắt tải, hoặc nền tảng tạm chặn máy chủ. Thử lại sau ít phút hoặc dùng bản máy tính.'],
      ['Bản web có lưu video hay link của tôi không?', 'Không. File được chuyển thẳng từ nền tảng về máy bạn, không lưu trên máy chủ; link bạn dán không được ghi lại.'],
      ['Tôi có được đăng lại video đã tải không?', 'Chỉ khi bạn là chủ sở hữu hoặc được chủ sở hữu cho phép. Bạn chịu trách nhiệm tuân thủ điều khoản của nền tảng và luật bản quyền.'],
      ['Tải hàng loạt, tự tải video mới, ghi livestream được không?', 'Có ở bản máy tính tVideoAuto: theo dõi kênh, tự tải video mới, tự ghi live TikTok, xử lý video và đăng lại lên YouTube, Facebook…'],
    ],
    fbs: {
      h: 'Video riêng tư, trong nhóm, bình luận, story',
      faqQ: 'Tải video Facebook riêng tư, trong nhóm, trong bình luận thế nào?',
      faqA: 'Dùng mục Video riêng tư trên trang này: mở bài trên trình duyệt đang đăng nhập Facebook, mở mã nguồn trang (link view-source: trang tạo sẵn, hoặc Ctrl+U), chép hết rồi dán vào ô Mã nguồn – trang tìm link HD / SD ngay trên máy bạn, không gửi mã nguồn lên máy chủ. iPhone / iPad: dùng máy tính hoặc bản máy tính.',
      lead: 'Các video này chỉ người đã đăng nhập Facebook mới xem được nên máy chủ không lấy được. Bạn tự mở mã nguồn trang trên trình duyệt đang đăng nhập rồi dán về đây – trang tìm link video ngay trên máy bạn.',
      steps: [
        'Mở bài / bình luận / story có video trên trình duyệt đã đăng nhập Facebook (máy tính, hoặc Chrome trên Android). Bấm phát video, mở các bình luận có video. Chép link bài.',
        'Dán link bài vào ô dưới rồi bấm SAO CHÉP LINK MÃ NGUỒN (link dạng view-source:…).',
        'Mở thẻ mới, dán vào thanh địa chỉ rồi Enter. Trên máy tính có thể bấm luôn Ctrl+U (Mac: ⌥⌘U) ngay trên bài.',
        'Ở trang mã nguồn: chọn hết (Ctrl+A, Mac ⌘A; điện thoại: nhấn giữ → Chọn tất cả) rồi sao chép.',
        'Quay lại đây, dán vào ô Mã nguồn – trang tự tìm video. Bấm HD / SD để mở video, rồi chuột phải › Lưu video thành… (điện thoại: ⋮ › Tải xuống).',
      ],
      linkPh: 'Link bài Facebook (https://www.facebook.com/…)',
      mk: 'SAO CHÉP LINK MÃ NGUỒN',
      copied: 'Đã chép – mở thẻ mới, dán vào thanh địa chỉ rồi Enter.',
      nocopy: 'Không chép tự động được – chọn ô trên rồi sao chép.',
      notFb: 'Hãy dán link bài Facebook (facebook.com, fb.watch).',
      srcPh: 'Dán mã nguồn trang vào đây (Ctrl+V / nhấn giữ › Dán)',
      scan: 'TÌM VIDEO',
      found: 'Tìm thấy video: ',
      none: 'Không thấy video trong mã nguồn. Hãy bấm phát video / mở bình luận rồi lấy lại mã nguồn, hoặc dùng bản máy tính (trình duyệt trong app tự tìm video trong bình luận, story).',
      cleared: 'Đã xoá mã nguồn khỏi ô (có mã đăng nhập của bạn).',
      copyLink: 'Chép link',
      tryId: 'THỬ TẢI',
      idOnly: 'chưa có link file (video chưa phát) – thử tải nếu công khai, hoặc bấm phát rồi lấy lại mã nguồn',
      local: 'Mã nguồn được phân tích ngay trên trình duyệt của bạn, không gửi lên máy chủ – trong đó có mã đăng nhập Facebook của bạn, đừng gửi cho ai.',
      ios: 'iPhone / iPad (Safari) không mở được mã nguồn: dùng máy tính, Chrome trên Android, hoặc bản máy tính tVideoAuto (Tìm video trong mã nguồn trang).',
      expire: 'Link video Facebook chỉ dùng được vài giờ – mở / tải ngay. Chỉ tải video bạn sở hữu hoặc được phép.',
    },
    err: {
      empty: 'Hãy dán link video.',
      badurl: 'Link chưa đúng – dán link một video / bài đăng có video (không phải link trang cá nhân hay kênh).',
      desktop: 'Bản web chưa hỗ trợ nền tảng này – hãy dùng bản máy tính (tải được hơn 1.000 trang video).',
      fblogin: 'Facebook yêu cầu đăng nhập mới xem được video này (riêng tư, trong nhóm, hoặc Facebook đang chặn máy chủ) – hãy dùng mục Video riêng tư ở trang Facebook (dán mã nguồn trang) hoặc bản máy tính.',
      novideo: 'Bài đăng này không có video.',
      notfound: 'Không tìm thấy video – có thể đã bị xóa hoặc link sai.',
      fbnourl: 'Facebook không đưa link video cho máy chủ (video giới hạn người xem, livestream cũ, hoặc Facebook đang chặn) – dùng mục Video riêng tư ở trang Facebook (dán mã nguồn trang) hoặc bản máy tính.',
      private: 'Video riêng tư, cần đăng nhập hoặc bị giới hạn – bản web không tải được, hãy dùng bản máy tính.',
      photo: 'Bài ảnh (photo mode) chưa hỗ trợ – hãy dùng bản máy tính.',
      nodownload: 'Tác giả đã tắt tải xuống video này.',
      tkshop: 'Video gắn giỏ hàng TikTok Shop: TikTok không đưa file video cho trang công khai. Dùng nút Lưu video trong app TikTok (nếu người đăng cho phép).',
      toobig: 'Video quá lớn, Telegram không cho xem trên web – hãy dùng bản máy tính.',
      notready: 'Video đang được xử lý trên nền tảng – thử lại sau ít phút.',
      blocked: 'Nền tảng chưa trả thông tin cho máy chủ – thử lại sau ít phút hoặc dùng bản máy tính.',
      busy: 'Đang có nhiều yêu cầu – thử lại sau ít phút.',
      upstream: 'Không kết nối được nền tảng – thử lại sau.',
      net: 'Mất kết nối – kiểm tra mạng rồi thử lại.',
    },
  },
  en: {
    lang: 'en',
    title: 'tVideoAuto • TikTok, YouTube, Facebook, Instagram, Threads & X video downloader – free',
    desc: 'Download public TikTok, YouTube, Facebook, Instagram, Threads, X (Twitter), Pinterest and Telegram videos, audio and thumbnails to your phone or computer – free, no login, no app to install.',
    sub: 'Web',
    h1: 'Download TikTok, YouTube, Facebook, Instagram videos…',
    lead: 'Paste a public video link – the platform is detected and the video info appears right away. Download the MP4, audio and thumbnail (when the platform has them) – original files, no login needed.',
    ph: 'Paste a TikTok, Facebook, Instagram, Threads, X, YouTube link…',
    phOne: (n) => 'Paste a ' + n + ' link…',
    lpTitle: (n) => 'tVideoAuto • ' + n + ' video downloader – free, no login',
    lpH1: (n) => 'Download ' + n + ' videos',
    lpDesc: (n, note) => 'Download public ' + n + ' videos to your phone or computer – free, no app to install. ' + note,
    howQ: (n) => 'How do I copy a ' + n + ' link?',
    found: 'Link detected',
    part: 'Video',
    paste: 'Paste',
    go: 'DOWNLOAD',
    busy: 'Getting video info…',
    save: 'DOWNLOAD MP4',
    saveImg: 'THUMBNAIL',
    saveAud: 'AUDIO',
    mx: { av1: 'AV1 – this device may not play it, get the HD version', conv: 'converted for this device (slower)', convIng: 'Converting for this device', convFail: 'Couldn’t convert on this device – get the HD version or use the desktop app.', tag: 'merged in your browser', get: 'Downloading', join: 'Merging video + audio…', enc: 'Converting to MP3', done: 'Saved', fail: 'Couldn’t merge in this browser – download the HD version or use the desktop app.', mp3fail: 'This browser can’t convert to MP3 – download the M4A.', big: 'Large video (%s) – merging on iPhone / iPad may run out of memory and close the page. Try anyway?', hint: 'Full HD: Facebook keeps video and audio separate – the page downloads both and merges them on your device (no re-encoding, nothing stored on the server). Long videos need more memory.' },
    hd: 'DOWNLOAD MP4 HD',
    notes: { ythd: 'This is the quality YouTube serves with sound built in. Full HD / 4K needs video + audio merged → use the desktop app.', ytnovid: 'YouTube didn’t let our server download this video – grab the thumbnail here, use the desktop app for the video.', ytlive: 'This is a live stream – record it with the desktop app.' },
    langBtn: 'Tiếng Việt',
    guides: 'Blog',
    theme: 'Light / dark',
    about: 'About tVideoAuto',
    platH: 'Supported platforms',
    tags: { video: 'Video', audio: 'Audio', image: 'Thumbnail' },
    deskOnly: 'Desktop app only: ',
    deskMore: ' and thousands of other sites.',
    allPlat: 'All platforms',
    faqH: 'Frequently asked questions',
    deskH: 'Need more? Use the desktop app',
    desk: [
      'YouTube videos in Full HD / 4K, Stories, private / group videos (signed in with your own account) and thousands of other sites',
      'Record TikTok livestreams automatically, download new videos from watched channels',
      'Process videos (9:16 crop, speed, logo…) and publish to YouTube, Facebook…',
    ],
    deskBtn: 'GET THE DESKTOP APP',
    deskNote: 'Windows – free, in beta',
    privacy: 'Privacy policy',
    terms: 'Terms',
    noStore: 'The web version does not keep the links you paste or store files on the server.',
    rights: 'Only download, record and re-publish content you own or are authorized by the owner to use. You are responsible for following each platform’s terms and copyright law.',
    faq: [
      ['Is the tVideoAuto web version free?', 'Yes. No sign-up and nothing to install: open the page on your phone or computer, paste a link and download.'],
      ['Do I need to log in to TikTok, Facebook, Instagram…?', 'No. The web version only downloads public content – what anyone can see without logging in. Private videos, closed groups and Stories need the desktop app (signed in with your own account).'],
      ['Where do downloaded videos go?', 'To your Downloads folder. iPhone / iPad: Safari asks to download → open the Files app › Downloads, then Share › Save Video to add it to Photos. Android: the Download folder or the Files app.'],
      ['Why does a save dialog appear when I download?', 'It is a browser setting that websites cannot override. Chrome: Settings › Downloads › turn off "Ask where to save each file before downloading". Edge: Settings › Downloads › turn off "Ask me what to do with each download". Firefox: Settings › Files and Applications › choose "Save files to" Downloads. After that, files go straight to your Downloads folder.'],
      ['What quality do I get?', 'The original file the platform provides with sound built in, not re-compressed: HD for Facebook only when the file really is 720p or higher, the highest bitrate for X, usually 360p for YouTube. Facebook Full HD 1080p (separate video + audio) is merged right in your browser; YouTube Full HD / 4K needs the desktop app.'],
      ['Can I download just the audio or the thumbnail?', 'Yes, when the platform provides them: audio for TikTok (MP3 sound), YouTube and Facebook (M4A); thumbnails for every platform. The AUDIO (MP3) button converts M4A to MP3 in your browser; trimming needs the desktop app.'],
      ['Why do TikTok videos still have a watermark?', 'tVideoAuto downloads exactly the file TikTok allows (like the Download button in the app) and keeps the watermark out of respect for creators – we don’t offer watermark removal.'],
      ['Why is YouTube only 360p?', 'YouTube only serves a low-quality version with sound built in; Full HD / 4K come as separate video and audio that must be merged (rendered). The tVideoAuto desktop app merges them on your computer. Sometimes YouTube blocks our server – the thumbnail still works then.'],
      ['Why does a link say it can’t be downloaded?', 'The video was removed, is private, age- or region-restricted, the creator turned off downloads, or the platform is temporarily blocking our server. Try again in a few minutes or use the desktop app.'],
      ['Does the web version keep my videos or links?', 'No. Files stream straight from the platform to your device and are never stored on our server; the links you paste are not recorded.'],
      ['Can I re-post videos I download?', 'Only if you own them or have the owner’s permission. You are responsible for following the platform’s terms and copyright law.'],
      ['Can I batch download, auto-download new videos or record livestreams?', 'Yes, with the tVideoAuto desktop app: watch channels, download new videos automatically, record TikTok lives, process videos and re-publish to YouTube, Facebook…'],
    ],
    fbs: {
      h: 'Private, group, comment and story videos',
      faqQ: 'How do I download private, group or comment videos from Facebook?',
      faqA: 'Use the Private videos section on this page: open the post in a browser logged in to Facebook, open the page source (the view-source: link we build, or Ctrl+U), copy all of it and paste it into the Page source box – HD / SD links are found right on your device and the source is never sent to our server. iPhone / iPad: use a computer or the desktop app.',
      lead: 'Only logged-in Facebook users can see these videos, so our server cannot fetch them. Open the page source yourself in the browser where you are logged in and paste it here – this page finds the video links right on your device.',
      steps: [
        'Open the post / comment / story with the video in a browser logged in to Facebook (computer, or Chrome on Android). Play the video and expand comments with videos. Copy the post link.',
        'Paste the post link below and press COPY SOURCE LINK (a view-source:… link).',
        'Open a new tab, paste it into the address bar and press Enter. On a computer you can also press Ctrl+U (Mac: ⌥⌘U) on the post.',
        'On the source page select all (Ctrl+A, Mac ⌘A; phone: long-press → Select all) and copy.',
        'Come back and paste into the Page source box – videos are found automatically. Press HD / SD to open a video, then right-click › Save video as… (phone: ⋮ › Download).',
      ],
      linkPh: 'Facebook post link (https://www.facebook.com/…)',
      mk: 'COPY SOURCE LINK',
      copied: 'Copied – open a new tab, paste into the address bar and press Enter.',
      nocopy: 'Could not copy automatically – select the box above and copy.',
      notFb: 'Paste a Facebook post link (facebook.com, fb.watch).',
      srcPh: 'Paste the page source here (Ctrl+V / long-press › Paste)',
      scan: 'FIND VIDEOS',
      found: 'Videos found: ',
      none: 'No video found in the source. Play the video / expand comments and copy the source again, or use the desktop app (its built-in browser finds videos in comments and stories).',
      cleared: 'The source was cleared from the box (it contains your login).',
      copyLink: 'Copy link',
      tryId: 'TRY',
      idOnly: 'no file link yet (not played) – try it if public, or play it and copy the source again',
      local: 'The source is analysed in your browser and never sent to our server – it contains your Facebook login, do not share it.',
      ios: 'iPhone / iPad (Safari) cannot show page source: use a computer, Chrome on Android, or the tVideoAuto desktop app (Find videos in page source).',
      expire: 'Facebook video links only work for a few hours – open / download right away. Only download videos you own or have permission to use.',
    },
    err: {
      empty: 'Please paste a video link.',
      badurl: 'That link doesn’t look right – paste the link of a video / a post with a video (not a profile or channel link).',
      desktop: 'The web version doesn’t support this platform yet – use the desktop app (works with 1,000+ video sites).',
      fblogin: 'Facebook requires a login to view this video (private, in a group, or Facebook is blocking our server) – use the Private videos section on the Facebook page (paste the page source) or the desktop app.',
      novideo: 'This post has no video.',
      notfound: 'Video not found – it may have been removed or the link is wrong.',
      fbnourl: 'Facebook did not give our server a video link (restricted audience, past livestream, or Facebook is blocking us) – use the Private videos section on the Facebook page (paste the page source) or the desktop app.',
      private: 'This video is private, needs a login or is restricted – the web version can’t download it, use the desktop app.',
      photo: 'Photo posts aren’t supported yet – use the desktop app.',
      nodownload: 'The creator has turned off downloads for this video.',
      tkshop: 'TikTok Shop video: TikTok doesn’t provide the video file to public pages. Use Save video in the TikTok app (if the creator allows it).',
      toobig: 'This video is too large for Telegram’s web preview – use the desktop app.',
      notready: 'The platform is still processing this video – try again in a few minutes.',
      blocked: 'The platform didn’t return the video info to our server – try again in a few minutes or use the desktop app.',
      busy: 'Too many requests right now – try again in a few minutes.',
      upstream: 'Couldn’t reach the platform – try again later.',
      net: 'Connection lost – check your network and try again.',
    },
  },
};

export const esc = (x) => String(x).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
const pathOf = (lang, slug) => (lang === 'en' ? '/en' : '') + (slug ? '/' + slug : '') || '/';
const abs = (lang, slug) => SITE + pathOf(lang, slug);
const ldj = (o) => JSON.stringify(o).replace(/</g, '\\u003c');

export const CSS = `h1 .app{color:var(--brand)}h1 .app b{color:var(--t)}#private .in{margin:10px 0 6px}#private textarea{display:block;width:100%;box-sizing:border-box;min-height:96px;margin:12px 0 8px;border:1px solid var(--line);border-radius:12px;background:var(--bg);color:var(--ink);font:12px/1.4 ui-monospace,monospace;padding:10px 12px;resize:vertical}#private textarea:focus{outline:0;border-color:var(--c)}.steps{margin:8px 0 6px;padding-left:22px}.steps li{margin:5px 0}.note.bad{color:var(--err)}.note.ok{color:var(--ok)}.found{list-style:none;padding:0;margin:8px 0 0}.found li{border-top:1px solid var(--line);padding:10px 0 2px;word-break:break-word}.found .fh span{color:var(--muted)}.found .row{display:block;margin-top:8px;line-height:0}.found .btn{vertical-align:middle;margin:0 8px 8px 0;line-height:1.3}.found .note{line-height:1.4;display:inline-block;vertical-align:middle;margin-bottom:8px}
:root{--c:#2563eb;--btn:#2563eb;--bg:#f6f8fb;--card:#fff;--ink:#0f172a;--muted:#5b6474;--line:#dfe5ee;--ok:#3E8C66;--warn:#b45309;--err:#c81e1e;--t:#F87171;--brand:#3d9bff;color-scheme:light}
:root[data-theme=dark]{--c:#60a5fa;--btn:#2563eb;--bg:#0b1220;--card:#121a2b;--ink:#e6ecf5;--muted:#9aa6b8;--line:#243049;--ok:#5fbf8f;--warn:#f59e0b;--err:#f87171;--t:#FDE047;color-scheme:dark}
*{box-sizing:border-box}html{-webkit-text-size-adjust:100%}body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.55 "Exo 2",system-ui,-apple-system,"Segoe UI",Roboto,sans-serif}
h1,h2,.brand,.btn{font-family:"Chakra Petch","Exo 2",system-ui,sans-serif}a{color:var(--c)}
.ic{width:18px;height:18px;flex:none;vertical-align:-3px}
header{display:flex;align-items:center;gap:10px;max-width:1080px;margin:0 auto;padding:14px 16px}
.brand{display:flex;align-items:center;gap:10px;text-decoration:none;color:var(--ink);font-weight:700;font-size:22px;line-height:1}
.brand img{width:38px;height:38px}.brand b{color:var(--t)}.brand i{font-style:normal;color:var(--brand)}.brand small{display:block;font:500 12px "Exo 2",sans-serif;color:var(--muted);margin-top:3px}
.eco-ics{display:flex;gap:6px;margin-left:auto}.eco-ic{display:inline-grid;place-items:center;width:34px;height:34px;border-radius:999px;border:1px solid var(--line);background:var(--card);color:var(--ink);text-decoration:none;cursor:pointer;padding:0}.eco-ic:hover{border-color:var(--c)}
main{max-width:1080px;margin:0 auto;padding:8px 16px 32px}
h1{font-size:30px;margin:18px 0 6px}.lead{color:var(--muted);margin:0 0 18px}
.box{background:var(--card);border:1px solid var(--line);border-radius:16px;padding:16px}
form{display:flex;gap:8px;flex-wrap:wrap}.in{flex:1 1 320px;display:flex;border:1px solid var(--line);border-radius:12px;background:var(--bg);min-width:0}
.in:focus-within{border-color:var(--c);box-shadow:0 0 0 3px color-mix(in srgb,var(--c) 22%,transparent)}
input{flex:1;min-width:0;border:0;background:transparent;color:var(--ink);font:inherit;padding:12px 14px;outline:0}
.btn{display:inline-flex;align-items:center;justify-content:center;gap:8px;border:1px solid var(--line);border-radius:12px;padding:11px 16px;font-weight:700;font-size:15px;letter-spacing:.3px;background:var(--card);color:var(--ink);cursor:pointer;text-decoration:none}
.btn.pri{background:var(--btn);border-color:var(--btn);color:#fff}.btn.pri:hover{filter:brightness(1.08)}.btn:disabled{opacity:.6;cursor:wait}
.btn.ghost{border:0;background:transparent;color:var(--muted);padding:8px 12px}
.msg{margin:12px 2px 0;display:none;gap:8px;align-items:flex-start}.msg.on{display:flex}.msg.err{color:var(--err)}.msg.busy{color:var(--muted)}.msg.ok{color:var(--ok)}
.spin{animation:sp 1s linear infinite}@keyframes sp{to{transform:rotate(360deg)}}
.res{display:none;margin-top:16px;gap:16px;align-items:flex-start}.res.on{display:flex}
.res img{width:132px;aspect-ratio:9/16;object-fit:cover;border-radius:12px;background:var(--line);flex:none}
.res img.wide{aspect-ratio:16/9;width:240px}#rs{display:block;line-height:0}#rs .btn{vertical-align:top;margin:0 8px 8px 0;line-height:1.3}#rn{margin:10px 0 0}#rn:empty{display:none}.res h2{font-size:17px;margin:0 0 6px;word-break:break-word}.meta{color:var(--muted);font-size:14px;display:flex;gap:14px;flex-wrap:wrap;margin-bottom:12px}
.desk{margin-top:22px}.desk h2{font-size:19px;margin:0 0 8px;display:flex;gap:8px;align-items:center}.desk ul{margin:0 0 14px;padding-left:20px;color:var(--muted)}
.row{display:flex;gap:12px;align-items:center;flex-wrap:wrap}.note{color:var(--muted);font-size:13px}
.zone{margin:16px 0}.zone:empty{display:none}
.rights{color:var(--warn);font-size:13px;margin:18px 2px 0;display:flex;gap:8px}
footer{max-width:1080px;margin:0 auto;padding:16px;border-top:1px solid var(--line);color:var(--muted);font-size:13px;text-align:center}footer a{color:var(--muted)}
.sec{margin-top:22px}.sec h2{font-size:19px;margin:0 0 10px;display:flex;gap:8px;align-items:center}
.plats{display:grid;grid-template-columns:repeat(auto-fill,minmax(160px,1fr));gap:8px;margin:0 0 10px;padding:0;list-style:none}
.plats a{display:flex;flex-direction:column;align-items:flex-start;gap:6px;height:100%;box-sizing:border-box;padding:10px 12px;border:1px solid var(--line);border-radius:12px;background:var(--bg);color:var(--ink);text-decoration:none;font-weight:600}
.plats a:hover,.plats a[aria-current]{border-color:var(--c)}.plats a[aria-current]{box-shadow:0 0 0 2px color-mix(in srgb,var(--c) 25%,transparent)}
/* nút phụ */.btn.sec{border-color:var(--btn);color:var(--c)}.btn.sec:hover{background:color-mix(in srgb,var(--btn) 10%,transparent)}
.tags{display:flex;gap:4px;flex-wrap:wrap}.plats a{flex-wrap:wrap}.tag.audio{background:color-mix(in srgb,#a855f7 16%,transparent);color:#9333ea}:root[data-theme=dark] .tag.audio{color:#c084fc}
.tag{font:600 11px "Exo 2",sans-serif;padding:2px 8px;border-radius:999px;background:color-mix(in srgb,var(--ok) 16%,transparent);color:var(--ok);white-space:nowrap}.tag.image{background:color-mix(in srgb,var(--c) 16%,transparent);color:var(--c)}
.faq details{border-top:1px solid var(--line);padding:10px 2px}.faq details:first-of-type{border-top:0}
.faq summary{cursor:pointer;font-weight:600;list-style:none;display:flex;justify-content:space-between;align-items:flex-start;gap:10px}.faq summary::-webkit-details-marker{display:none}
.faq summary .ic{margin-top:3px;transition:transform .2s;color:var(--muted)}.faq details[open] summary .ic{transform:rotate(180deg)}.faq p{margin:8px 0 2px;color:var(--muted)}
.crumb{font-size:13px;color:var(--muted);margin-top:10px}.crumb a{color:var(--muted)}
.guides .gcols{display:grid;grid-template-columns:repeat(auto-fill,minmax(220px,1fr));gap:6px 22px}.gtopic h3{font-size:15px;margin:10px 0 4px;display:flex;gap:8px;align-items:center}.gtopic h3 a{color:var(--ink);text-decoration:none}.gtopic ul{margin:0;padding-left:20px}.gtopic li{margin:3px 0;font-size:14px}
.btn.sm{padding:7px 12px;font-size:14px}.tchips{display:flex;flex-wrap:wrap;gap:8px;margin:12px 0 4px}.tchips a{display:inline-flex;gap:6px;align-items:center;border:1px solid var(--line);background:var(--card);border-radius:999px;padding:6px 12px;text-decoration:none;color:var(--ink);font-size:14px}
.atopic{margin-top:26px}.atopic h2{display:flex;gap:8px;align-items:center;font-size:20px;margin:0 0 4px}.agrid{display:grid;grid-template-columns:repeat(auto-fill,minmax(260px,1fr));gap:12px;margin-top:10px}
.acard{display:block;background:var(--card);border:1px solid var(--line);border-radius:14px;padding:14px 16px;text-decoration:none;color:var(--ink)}.acard:hover{border-color:var(--c)}.acard h3{display:flex;gap:8px;align-items:flex-start;font-size:16px;margin:0 0 6px}.acard p{margin:0;color:var(--muted);font-size:14px}
article h1{font-size:28px;line-height:1.25}.ameta{display:flex;flex-wrap:wrap;gap:10px;align-items:center;color:var(--muted);font-size:14px}.ameta .tag{border-radius:999px;padding:2px 10px;font-size:12px;font-weight:600}.tag.web{background:rgba(62,140,102,.14);color:var(--ok)}.tag.pc{background:rgba(37,99,235,.12);color:var(--c)}
.toc{margin:14px 0}.toc ol{margin:6px 0 0;padding-left:22px}.asec h2{font-size:21px;margin:26px 0 8px}.asec pre{background:var(--card);border:1px solid var(--line);border-radius:10px;padding:10px 12px;overflow:auto;font-size:13px}.tip{display:flex;gap:8px;background:var(--card);border-left:3px solid var(--c);padding:8px 12px;border-radius:8px}
.cta{margin:24px 0}.cta h2{display:flex;gap:8px;align-items:center;font-size:19px;margin:0 0 6px}.arel{margin-top:24px}.arel h2{font-size:19px}.faq details.box{margin:8px 0}.bc{font-size:13px;color:var(--muted);margin-top:10px}.bc a{color:var(--muted)}
@media (max-width:560px){h1{font-size:24px}.desk h2{font-size:17px}.brand{font-size:19px}.res img{width:96px}.res{flex-wrap:wrap}.res>div{flex:1 1 150px;min-width:0}.res img.wide{width:100%}.btn.pri[type=submit]{flex:1 1 100%}}`;


/** sitemap.xml: mọi trang vi / en kèm hreflang */
export function sitemap() {
  const xs = ['', ...SLUGS].map((s) => {
    const alt = `<xhtml:link rel="alternate" hreflang="vi" href="${abs('vi', s)}"/><xhtml:link rel="alternate" hreflang="en" href="${abs('en', s)}"/><xhtml:link rel="alternate" hreflang="x-default" href="${abs('vi', s)}"/>`;
    return ['vi', 'en'].map((l) => `<url><loc>${abs(l, s)}</loc>${alt}<changefreq>weekly</changefreq><priority>${s ? '0.8' : '1.0'}</priority></url>`).join('');
  });
  // bài viết (SEO): trang Bài viết + từng bài, cặp vi / en
  for (const a of [null, ...ARTICLES]) {
    const vi = SITE + artPath('vi', a), en = SITE + artPath('en', a);
    const alt = `<xhtml:link rel="alternate" hreflang="vi" href="${vi}"/><xhtml:link rel="alternate" hreflang="en" href="${en}"/><xhtml:link rel="alternate" hreflang="x-default" href="${vi}"/>`;
    xs.push([vi, en].map((u) => `<url><loc>${u}</loc>${alt}<changefreq>monthly</changefreq><priority>${a ? '0.7' : '0.8'}</priority>${a ? `<lastmod>${a.upd || a.date || '2026-12-20'}</lastmod>` : ''}</url>`).join(''));
  }
  for (const tp of TOPICS) {
    const vi = SITE + topicPath('vi', tp), en = SITE + topicPath('en', tp);
    const alt = `<xhtml:link rel="alternate" hreflang="vi" href="${vi}"/><xhtml:link rel="alternate" hreflang="en" href="${en}"/><xhtml:link rel="alternate" hreflang="x-default" href="${vi}"/>`;
    xs.push([vi, en].map((u) => `<url><loc>${u}</loc>${alt}<changefreq>monthly</changefreq><priority>0.6</priority></url>`).join(''));
  }
  return `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">${xs.join('')}</urlset>\n`;
}

/** lang: vi | en · slug: '' (trang chính) hoặc một PLATS[].slug */
// mục "Video riêng tư / bình luận" trang Facebook: tạo link view-source để người dùng tự mở, dán mã nguồn về → scanFb chạy trên trình duyệt
function fbSection(s) {
  return `<section class="box sec" id="private"><h2>${ic('lock')}${esc(s.h)}</h2><p class="note">${esc(s.lead)}</p><ol class="steps">${s.steps.map((x) => '<li>' + esc(x) + '</li>').join('')}</ol>
<div class="row"><div class="in"><input id="vu" type="url" inputmode="url" placeholder="${esc(s.linkPh)}" aria-label="${esc(s.linkPh)}"></div><button class="btn pri" id="vm" type="button">${ic('file-code')}<span>${esc(s.mk)}</span></button></div>
<div class="in" hidden><input id="vs" readonly aria-label="view-source"></div><p class="note" id="vn"></p>
<textarea id="sx" placeholder="${esc(s.srcPh)}" aria-label="${esc(s.srcPh)}" spellcheck="false" autocomplete="off"></textarea>
<button class="btn pri" id="sg" type="button">${ic('search')}<span>${esc(s.scan)}</span></button>
<p class="note" id="sm" role="status"></p><ul class="found" id="sl"></ul>
<p class="note">${ic('shield-check')} ${esc(s.local)}</p><p class="note">${esc(s.ios)} ${esc(s.expire)}</p></section>`;
}
const FB_JS = String.raw`const $=s=>document.getElementById(s),vu=$('vu'),vs=$('vs'),vn=$('vn'),sx=$('sx'),sm=$('sm'),sl=$('sl');
const fmt=s=>{s=Math.round(s||0);return Math.floor(s/60)+':'+String(s%60).padStart(2,'0')};
const isFb=s=>{try{return /(^|\.)(facebook\.com|fb\.watch|fb\.com)$/i.test(new URL(s).hostname)}catch(e){return false}};
const cp=async(t,el)=>{try{await navigator.clipboard.writeText(t);return true}catch(e){if(el){el.focus();el.select();try{return document.execCommand('copy')}catch(_){}}return false}};
$('vm').onclick=async()=>{const l=(vu.value.match(/https?:\/\/[^\s<>"']+/i)||[''])[0];if(!isFb(l)){vn.textContent=S.notFb;vn.className='note bad';return}
const v='view-source:'+l;vs.value=v;vs.parentNode.hidden=false;const ok=await cp(v,vs);vn.textContent=ok?S.copied:S.nocopy;vn.className=ok?'note ok':'note'};
vs.onclick=()=>vs.select();
const ok=u=>/^https:\/\//.test(u||'');
const run=()=>{const t=sx.value;if(t.length<50)return;const a=scanFb(t);sx.value='';sl.innerHTML='';
if(!a.length){sm.textContent=S.none;sm.className='note bad';return}
sm.textContent=S.found+a.length+' · '+S.cleared;sm.className='note ok';
a.forEach((v,i)=>{const li=document.createElement('li'),hd=document.createElement('div'),b=document.createElement('b');hd.className='fh';b.textContent='Video '+(i+1);hd.appendChild(b);
const meta=[v.dur?fmt(v.dur):'',v.title,v.id?'ID '+v.id:''].filter(Boolean).join(' · ');if(meta){const sp=document.createElement('span');sp.textContent=' · '+meta;hd.appendChild(sp)}li.appendChild(hd);
const row=document.createElement('div');row.className='row';
const btn=(cls,icon,txt,href)=>{const x=document.createElement(href?'a':'button');x.className='btn '+cls;if(href){x.href=href;x.target='_blank';x.rel='noopener noreferrer'}else x.type='button';x.innerHTML=icon+'<span></span>';x.lastChild.textContent=txt;row.appendChild(x);return x};
let first=true;[['HD',v.hd],['SD',v.sd]].forEach(([q,u])=>{if(!ok(u))return;btn(first?'pri':'sec',EXT,q,u);first=false});
const best=ok(v.hd)?v.hd:ok(v.sd)?v.sd:'';
if(best){const c=btn('ghost',COPY,S.copyLink);c.onclick=async()=>{if(await cp(best))c.innerHTML=CHECK+'<span>'+c.lastChild.textContent+'</span>'}}
else if(v.id){btn('sec',DL,S.tryId).onclick=()=>{$('u').value='https://www.facebook.com/watch/?v='+v.id;const F=$('f');F.requestSubmit?F.requestSubmit():F.dispatchEvent(new Event('submit',{cancelable:true}));scrollTo({top:0,behavior:'smooth'})};const n=document.createElement('span');n.className='note';n.textContent=S.idOnly;row.appendChild(n)}
li.appendChild(row);sl.appendChild(li)})};
sx.addEventListener('paste',()=>setTimeout(run,0));$('sg').onclick=run;`;
function fbScript(s) {
  const js = 'const S=' + JSON.stringify(s) + ',EXT=' + JSON.stringify(ic('external-link')) + ',COPY=' + JSON.stringify(ic('copy')) + ',CHECK=' + JSON.stringify(ic('check')) + ',DL=' + JSON.stringify(ic('download')) + ';\n' + scanFb.toString() + '\n' + FB_JS;
  return '<script>(()=>{' + js.replace(/<\//g, '<\\/') + '})();</script>';
}

/** khung trang dùng chung (trang Bài viết, từng bài): head, thanh đầu, chân trang – cùng giao diện trang chính.
 *  o: { t, title, desc, canon, alt: { vi, en }, ld (chuỗi JSON-LD), other (link ngôn ngữ kia), main, ogType, css } */
export function shell(o) {
  const { t } = o, vi = t.lang === 'vi';
  const intro = vi ? INTRO_URL : INTRO_URL_EN, home = vi ? '/' : '/en';
  return `<!doctype html>
<html lang="${t.lang}"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${esc(o.title)}</title><meta name="description" content="${esc(o.desc)}"><meta name="robots" content="index,follow,max-image-preview:large">
<link rel="canonical" href="${o.canon}"><link rel="alternate" hreflang="vi" href="${o.alt.vi}"><link rel="alternate" hreflang="en" href="${o.alt.en}"><link rel="alternate" hreflang="x-default" href="${o.alt.vi}">
<meta property="og:type" content="${o.ogType || 'website'}"><meta property="og:site_name" content="tVideoAuto"><meta property="og:locale" content="${vi ? 'vi_VN' : 'en_US'}">
<meta property="og:title" content="${esc(o.title)}"><meta property="og:description" content="${esc(o.desc)}"><meta property="og:url" content="${o.canon}"><meta property="og:image" content="${SITE}/og.png"><meta property="og:image:width" content="1200"><meta property="og:image:height" content="630">
<meta name="twitter:card" content="summary_large_image"><meta name="theme-color" content="#2563eb">
<link rel="icon" href="/favicon.svg" type="image/svg+xml"><link rel="icon" href="/icon-192.png" sizes="192x192" type="image/png"><link rel="preload" href="/fonts/exo2-lat.woff2" as="font" type="font/woff2" crossorigin><link rel="preload" href="/fonts/exo2-vi.woff2" as="font" type="font/woff2" crossorigin><link rel="stylesheet" href="/fonts/eco.css">
<script type="application/ld+json">${o.ld}</script>
<script>try{var m=localStorage.getItem('tva-theme')||(matchMedia('(prefers-color-scheme: dark)').matches?'dark':'light');document.documentElement.dataset.theme=m}catch(e){}</script>
<style>${CSS}${o.css || ''}</style></head><body>
<header><a class="brand" href="${home}"><img src="/favicon.svg" alt="" width="38" height="38"><span><b>t</b><i>VideoAuto</i><small>${esc(t.sub)}</small></span></a>
<nav class="eco-ics"><a class="eco-ic" href="${o.other}" hreflang="${vi ? 'en' : 'vi'}" title="${esc(t.langBtn)}" aria-label="${esc(t.langBtn)}">${ic('languages')}</a><a class="eco-ic" href="${artPath(t.lang)}" title="${esc(t.guides)}" aria-label="${esc(t.guides)}">${ic('book-open')}</a><button class="eco-ic" id="th" type="button" title="${esc(t.theme)}" aria-label="${esc(t.theme)}">${ic('sun')}</button><a class="eco-ic" href="${intro}" title="${esc(t.about)}" aria-label="${esc(t.about)}">${ic('info')}</a></nav></header>
<main>${o.main}<!--z:foot--></main>
<footer><a href="https://tinsoftware.net">tinsoftware</a> · <a href="${home}">${esc(t.allPlat)}</a> · <a href="${artPath(t.lang)}">${esc(t.guides)}</a> · <a href="/privacy">${esc(t.privacy)}</a> · <a href="/terms">${esc(t.terms)}</a></footer>
<script>(()=>{const th=document.getElementById('th'),S=${JSON.stringify(ic('sun'))},M=${JSON.stringify(ic('moon'))},set=()=>{th.innerHTML=document.documentElement.dataset.theme==='dark'?M:S};set();
th.onclick=()=>{const d=document.documentElement,n=d.dataset.theme==='dark'?'light':'dark';d.dataset.theme=n;try{localStorage.setItem('tva-theme',n)}catch(e){}set()}})()</script>
</body></html>`;
}

export function renderPage(lang, slug = '') {
  const t = T[lang] || T.vi;
  const pl = PLATS.find((x) => x.slug === slug) || null;
  const pt = pl ? pl[t.lang] : null;
  const intro = lang === 'en' ? INTRO_URL_EN : INTRO_URL;
  const canon = abs(t.lang, slug);
  const home = pathOf(t.lang, '');
  const other = pathOf(t.lang === 'en' ? 'vi' : 'en', slug);
  const title = pl ? t.lpTitle(pl.name) : t.title;
  // mô tả SEO ≤ 155 ký tự (Google cắt phần dư): cắt ở khoảng trắng gần nhất, thêm …
  const fit = (x) => (x.length <= 155 ? x : x.slice(0, x.lastIndexOf(' ', 152)).replace(/[\s,.;:–-]+$/, '') + '…');
  const desc = fit(pl ? t.lpDesc(pl.name, pt.note) : t.desc);
  const h1 = pl ? t.lpH1(pl.name) : t.h1;
  const lead = pl ? pt.note : t.lead;
  const fbs = slug === 'facebook' ? t.fbs : null;
  const faq = pl ? [[t.howQ(pl.name), pt.how], ...(fbs ? [[fbs.faqQ, fbs.faqA]] : []), ...t.faq] : t.faq;
  const cfg = JSON.stringify({
    lang: t.lang, busy: t.busy, err: t.err, save: t.save, part: t.part, found: t.found, saveImg: t.saveImg, saveAud: t.saveAud, mx: t.mx, hd: t.hd, notes: t.notes,
    pl: [...PLATS.map((x) => [x.re, x.name]), ...DESK_RE, [SHORT_RE.source, t.lang === 'en' ? 'Short link' : 'Link rút gọn']],
  }).replace(/</g, '\\u003c');
  const ld = [
    {
      '@context': 'https://schema.org',
      '@type': 'WebApplication',
      name: 'tVideoAuto Web',
      url: canon,
      description: desc,
      applicationCategory: 'MultimediaApplication',
      operatingSystem: 'Any',
      inLanguage: t.lang,
      offers: { '@type': 'Offer', price: '0', priceCurrency: 'USD' },
      publisher: { '@type': 'Organization', name: 'tinsoftware', url: 'https://tinsoftware.net' },
    },
    { '@context': 'https://schema.org', '@type': 'FAQPage', mainEntity: faq.map(([q, a]) => ({ '@type': 'Question', name: q, acceptedAnswer: { '@type': 'Answer', text: a } })) },
  ];
  if (pl) {
    ld.push({
      '@context': 'https://schema.org',
      '@type': 'BreadcrumbList',
      itemListElement: [
        { '@type': 'ListItem', position: 1, name: 'tVideoAuto', item: abs(t.lang, '') },
        { '@type': 'ListItem', position: 2, name: pl.name, item: canon },
      ],
    });
  }
  const chips = PLATS.map(
    (x) =>
      `<li><a href="${pathOf(t.lang, x.slug)}"${x.slug === slug ? ' aria-current="page"' : ''}>${esc(x.name)}<span class="tags">${x.has.map((k) => `<span class="tag ${k}">${esc(t.tags[k])}</span>`).join('')}</span></a></li>`,
  ).join('');
  return `<!doctype html>
<html lang="${t.lang}"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${esc(title)}</title><meta name="description" content="${esc(desc)}"><meta name="robots" content="index,follow,max-image-preview:large">
<link rel="canonical" href="${canon}"><link rel="alternate" hreflang="vi" href="${abs('vi', slug)}"><link rel="alternate" hreflang="en" href="${abs('en', slug)}"><link rel="alternate" hreflang="x-default" href="${abs('vi', slug)}">
<meta property="og:type" content="website"><meta property="og:site_name" content="tVideoAuto"><meta property="og:locale" content="${t.lang === 'en' ? 'en_US' : 'vi_VN'}">
<meta property="og:title" content="${esc(title)}"><meta property="og:description" content="${esc(desc)}"><meta property="og:url" content="${canon}"><meta property="og:image" content="${SITE}/og.png"><meta property="og:image:width" content="1200"><meta property="og:image:height" content="630">
<meta name="twitter:card" content="summary_large_image"><meta name="theme-color" content="#2563eb">
<link rel="icon" href="/favicon.svg" type="image/svg+xml"><link rel="icon" href="/icon-192.png" sizes="192x192" type="image/png"><link rel="preload" href="/fonts/exo2-lat.woff2" as="font" type="font/woff2" crossorigin><link rel="preload" href="/fonts/exo2-vi.woff2" as="font" type="font/woff2" crossorigin><link rel="stylesheet" href="/fonts/eco.css">
<script type="application/ld+json">${ldj(ld)}</script>
<script>try{var m=localStorage.getItem('tva-theme')||(matchMedia('(prefers-color-scheme: dark)').matches?'dark':'light');document.documentElement.dataset.theme=m}catch(e){}</script>
<style>${CSS}</style></head><body>
<header><a class="brand" href="${home}"><img src="/favicon.svg" alt="" width="38" height="38"><span><b>t</b><i>VideoAuto</i><small>${esc(t.sub)}</small></span></a>
<nav class="eco-ics"><a class="eco-ic" href="${other}" hreflang="${t.lang === 'en' ? 'vi' : 'en'}" title="${esc(t.langBtn)}" aria-label="${esc(t.langBtn)}">${ic('languages')}</a><a class="eco-ic" href="${artPath(t.lang)}" title="${esc(t.guides)}" aria-label="${esc(t.guides)}">${ic('book-open')}</a><button class="eco-ic" id="th" type="button" title="${esc(t.theme)}" aria-label="${esc(t.theme)}">${ic('sun')}</button><a class="eco-ic" href="${intro}" title="${esc(t.about)}" aria-label="${esc(t.about)}">${ic('info')}</a></nav></header>
<main>${pl ? `<nav class="crumb"><a href="${home}">tVideoAuto</a> › <span>${esc(pl.name)}</span></nav>` : ''}<h1><span class="app"><b>t</b>VideoAuto</span> • ${esc(h1)}</h1><p class="lead">${esc(lead)}</p><!--z:top-->
<section class="box"><form id="f" autocomplete="off"><div class="in"><input id="u" name="url" type="url" inputmode="url" placeholder="${esc(pl ? t.phOne(pl.name) : t.ph)}" aria-label="${esc(pl ? t.phOne(pl.name) : t.ph)}"><button class="btn ghost" id="pa" type="button">${ic('clipboard-paste')}<span>${esc(t.paste)}</span></button></div>
<button class="btn pri" id="go" type="submit">${ic('download')}<span>${esc(t.go)}</span></button></form>
<p class="msg" id="m" role="status"></p>
<div class="res" id="r"><img id="rc" alt="" referrerpolicy="no-referrer"><div><h2 id="rt"></h2><div class="meta"><span>${ic('user')} <span id="ra"></span></span><span>${ic('clock')} <span id="rd"></span></span></div>
<div class="row" id="rs"></div><p class="note" id="rn"></p></div></div></section>
<p class="rights">${ic('shield-check')}<span>${esc(t.rights)} ${esc(t.noStore)}</span></p>${fbs ? fbSection(fbs) : ''}<!--z:mid-->
<section class="box sec" id="platforms"><h2>${ic('layout-grid')}${esc(t.platH)}</h2><ul class="plats">${chips}</ul>
<p class="note">${esc(t.deskOnly + DESK_NAMES.join(', ') + t.deskMore)}</p></section>
<section class="box sec faq" id="faq"><h2>${ic('circle-help')}${esc(t.faqH)}</h2>${faq.map(([q, a], i) => `<details${i === 0 && pl ? ' open' : ''}><summary><span>${esc(q)}</span>${ic('chevron-down')}</summary><p>${esc(a)}</p></details>`).join('')}</section>
${homeGuidesHtml(t.lang)}
<section class="box sec desk"><h2>${ic('laptop')}${esc(t.deskH)}</h2><ul>${t.desk.map((x) => '<li>' + esc(x) + '</li>').join('')}</ul>
<div class="row"><a class="btn pri" href="${intro}">${ic('download')}<span>${esc(t.deskBtn)}</span></a><span class="note">${esc(t.deskNote)}</span></div></section><!--z:foot--></main>
<footer><a href="https://tinsoftware.net">tinsoftware</a> · <a href="${home}">${esc(t.allPlat)}</a> · <a href="${artPath(t.lang)}">${esc(t.guides)}</a> · <a href="/privacy">${esc(t.privacy)}</a> · <a href="/terms">${esc(t.terms)}</a></footer>
<script>(()=>{const C=${cfg},$=s=>document.getElementById(s),f=$('f'),u=$('u'),m=$('m'),r=$('r'),go=$('go');
const SUN=${JSON.stringify(ic('sun'))},MOON=${JSON.stringify(ic('moon'))},WARN=${JSON.stringify(ic('triangle-alert'))},LOAD=${JSON.stringify(ic('loader-circle', 'ic spin'))},DL=${JSON.stringify(ic('download'))},IMG=${JSON.stringify(ic('image'))},AUD=${JSON.stringify(ic('music'))};
const th=$('th'),setTh=()=>{th.innerHTML=document.documentElement.dataset.theme==='dark'?MOON:SUN};setTh();
th.onclick=()=>{const d=document.documentElement,n=d.dataset.theme==='dark'?'light':'dark';d.dataset.theme=n;try{localStorage.setItem('tva-theme',n)}catch(e){}setTh()};
const say=(k,txt)=>{m.className='msg on '+k;m.innerHTML=(k==='busy'?LOAD:k==='ok'?'':WARN)+'<span></span>';m.lastChild.textContent=txt};
const PL=C.pl.map(([s,n])=>[new RegExp(s,'i'),n]);
const pick=s=>{const mm=String(s).match(/https?:\\/\\/[^\\s<>"']+/i);return mm?mm[0].replace(/[),.;!?]+$/,''):''};
const plat=s=>{try{const h=new URL(s).hostname;for(const [re,n] of PL)if(re.test(h))return n}catch(e){}return ''};
const sub=()=>f.requestSubmit?f.requestSubmit():f.dispatchEvent(new Event('submit',{cancelable:true}));
let last='',dt;const auto=()=>{const l=pick(u.value);if(l&&l!==last&&plat(l)){u.value=l;sub()}};
u.addEventListener('paste',()=>{clearTimeout(dt);setTimeout(auto,0)});u.addEventListener('input',()=>{clearTimeout(dt);if(u.value.length>12)dt=setTimeout(auto,700)});
const fmt=s=>{s=Math.round(s||0);return Math.floor(s/60)+':'+String(s%60).padStart(2,'0')};const sz=b=>b>0?' · '+(b>=1e9?(b/1e9).toFixed(1)+' GB':b>=1e6?Math.round(b/1e6)+' MB':Math.max(1,Math.round(b/1e3))+' KB'):'';
$('pa').onclick=async()=>{try{u.value=(await navigator.clipboard.readText()).trim();auto()}catch(e){u.focus()}};
const sp=new URLSearchParams(location.search),q=sp.get('url'),qe=sp.get('e');if(q)u.value=q;if(qe&&C.err[qe])say('err',C.err[qe]);
// máy có phát được AV1 không (Facebook Full HD hay chỉ có AV1 – iPhone đời cũ, Windows chưa cài AV1 không mở được)
const AV1=(()=>{try{if(window.MediaSource&&MediaSource.isTypeSupported('video/mp4; codecs="av01.0.08M.08"'))return true;return !!document.createElement('video').canPlayType('video/mp4; codecs="av01.0.08M.08"')}catch(e){return false}})();
const fname=(j,sfx)=>(String(j.title||j.id).normalize('NFD').replace(/[\\u0300-\\u036f]/g,'').replace(/đ/g,'d').replace(/Đ/g,'D').replace(/[^\\x20-\\x7e]+/g,' ').replace(/[\\/:*?"<>|\\n\\r]+/g,' ').trim().slice(0,80)||'video')+' ['+j.id+']'+sfx;
const lbl=(a,t)=>{a.lastChild.textContent=t};
const IOS=/iP(hone|ad|od)/.test(navigator.userAgent)||(navigator.platform==='MacIntel'&&navigator.maxTouchPoints>1),big=x=>IOS&&(x.size||0)>350e6&&!confirm(C.mx.big.replace('%s',Math.round(x.size/1e6)+' MB'));
const mx=async(a,x,j)=>{if(a.dataset.busy||big(x))return;a.dataset.busy=1;const old=a.lastChild.textContent;try{const M=await import('/merge.js');let gv=0,ga=0,tv=0,ta=0;const pr=()=>lbl(a,C.mx.get+(tv+ta?' '+Math.min(99,Math.round((gv+ga)*100/(tv+ta)))+'%':' '+Math.round((gv+ga)/1e6)+' MB')+'…');
const [vb,ab]=await Promise.all([M.fetchBuf(x.url,(g,t)=>{gv=g;tv=t;pr()}),M.fetchBuf(x.mergeUrl,(g,t)=>{ga=g;ta=t;pr()})]);lbl(a,C.mx.join);await new Promise(r=>setTimeout(r,30));
M.saveBlob(new Blob([M.muxFmp4(vb,ab)],{type:'video/mp4'}),fname(j,'-'+(x.q||'hd')+'.mp4'));lbl(a,C.mx.done+' ✓')}catch(e){console.log(e);say('err',C.mx.fail);lbl(a,old)}finally{delete a.dataset.busy}};
// máy không phát được AV1 (iPhone…): tải hình + tiếng rồi chuyển AV1 → H.264 ngay trên máy (WebCodecs, giải AV1 bằng WebAssembly khi cần)
const tc=async(a,x,j)=>{if(a.dataset.busy||big(x))return;a.dataset.busy=1;const old=a.lastChild.textContent;try{const M=await import('/merge.js');let gv=0,ga=0,tv=0,ta=0;const pr=()=>lbl(a,C.mx.get+(tv+ta?' '+Math.min(99,Math.round((gv+ga)*100/(tv+ta)))+'%':' '+Math.round((gv+ga)/1e6)+' MB')+'…');
const [vb,ab]=await Promise.all([M.fetchBuf(x.url,(g,t)=>{gv=g;tv=t;pr()}),M.fetchBuf(x.mergeUrl,(g,t)=>{ga=g;ta=t;pr()})]);
const blob=await M.toH264(vb,ab,p=>lbl(a,C.mx.convIng+' '+Math.round(p*100)+'%…'));M.saveBlob(blob,fname(j,'-'+(x.q||'hd')+'.mp4'));lbl(a,C.mx.done+' ✓')}catch(e){console.log(e);say('err',C.mx.convFail);lbl(a,old)}finally{delete a.dataset.busy}};
const mp3=async(a,x,j)=>{if(a.dataset.busy)return;a.dataset.busy=1;const old=a.lastChild.textContent;try{const M=await import('/merge.js');const b=await M.fetchBuf(x.url,(g,t)=>lbl(a,C.mx.get+(t?' '+Math.round(g*100/t)+'%':'')+'…'));
const blob=await M.toMp3(b,p=>lbl(a,C.mx.enc+' '+Math.round(p*100)+'%…'));M.saveBlob(blob,fname(j,'.mp3'));lbl(a,C.mx.done+' ✓')}catch(e){console.log(e);say('err',C.mx.mp3fail);lbl(a,old)}finally{delete a.dataset.busy}};
let seq=0;f.onsubmit=async e=>{e.preventDefault();r.classList.remove('on');const url=pick(u.value)||u.value.trim();if(!url){say('err',C.err.empty);return}last=url;
const my=++seq;go.disabled=true;say('busy',C.busy);
try{const res=await fetch('/api/v1/resolve',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({url,lang:C.lang}),signal:window.AbortSignal&&AbortSignal.timeout?AbortSignal.timeout(30000):undefined});const j=await res.json();if(my!==seq)return;
const pn=plat(url);if(!j.ok){say('err',(pn&&j.code==='desktop'?pn+': ':'')+(C.err[j.code]||C.err.upstream));return}
if(pn)say('ok',C.found+': '+pn);else m.className='msg';$('rt').textContent=j.title||j.id;$('ra').textContent=j.author?(j.author+(j.handle&&j.handle!==j.author?' (@'+j.handle+')':'')):'';$('ra').parentNode.style.display=j.author?'':'none';$('rd').textContent=fmt(j.duration);$('rd').parentNode.style.display=j.duration?'':'none';
const c=$('rc');c.className=j.platform==='yt'?'wide':'';if(j.cover){c.src=j.cover;c.style.display=''}else c.style.display='none';$('rn').textContent=C.notes[j.note]||'';
const rs=$('rs');rs.innerHTML='';const fs=(j.files||[]).slice(),av1=x=>/^av01/.test(x.codec||'')&&!AV1,conv=x=>av1(x)&&(x.duration||j.duration||0)>0&&(x.duration||j.duration)<=180&&!!window.VideoEncoder,bad=x=>av1(x)&&!conv(x);rk=x=>x.kind==='video'?(bad(x)?1:0):2;fs.sort((a,b)=>rk(a)-rk(b));const np=new Set(fs.filter(x=>x.kind==='video').map(x=>x.part)).size,seen={};let na=0;fs.forEach(x=>{const v=x.kind==='video',top=v?!seen[x.part]:x.kind==='audio'?!na++:1;if(v)seen[x.part]=1;const q=x.q&&x.q!=='HD'?' '+x.q:'',a=document.createElement('a');a.className=v&&top?'btn pri':'btn sec';a.href=x.url;a.innerHTML=(x.kind==='image'?IMG:x.kind==='audio'?AUD:DL)+'<span></span>';a.lastChild.textContent=(x.kind==='image'?C.saveImg:x.kind==='audio'?C.saveAud+' ('+String(x.ext).toUpperCase()+q+')':!top?'MP4'+(q||(x.hd?' HD':' SD')):np>1?C.part+' '+(x.part+1)+q+(x.duration?' · '+fmt(x.duration):''):(x.hd?C.hd:C.save)+q)+sz(x.size);if(x.mergeUrl){a.removeAttribute('href');a.href='#';a.lastChild.textContent+=' · '+(bad(x)?C.mx.av1:conv(x)?C.mx.conv:C.mx.tag);a.title=C.mx.hint;a.onclick=e=>{e.preventDefault();conv(x)?tc(a,x,j):mx(a,x,j)}}rs.appendChild(a);if(x.kind==='audio'&&x.ext==='m4a'&&(x.duration||j.duration||0)<=1200&&!rs.querySelector('[data-mp3]')){const b=document.createElement('a');b.className='btn sec';b.href='#';b.dataset.mp3=1;b.innerHTML=AUD+'<span></span>';b.lastChild.textContent=C.saveAud+' (MP3)';b.onclick=e=>{e.preventDefault();mp3(b,x,j)};rs.appendChild(b)}});r.classList.add('on')}
catch(err){if(my===seq)say('err',C.err.net)}finally{if(my===seq)go.disabled=false}};if(q)sub()})();</script>${fbs ? fbScript(fbs) : ''}
</body></html>`;
}
