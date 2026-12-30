{ tVideoAuto – mô hình dữ liệu: nền tảng, bảng mapping kênh, quy tắc xử lý (rule), cài đặt.
  Lưu JSON trong DataDir: channels.json, rules.json, settings.json. Nhập / xuất bảng kênh dạng CSV.
  Không phụ thuộc LCL. }
unit tva_model;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpjson, jsonparser, Contnrs;

const
  CAUTION_OFF = 0;
  CAUTION_BALANCED = 1;
  CAUTION_CAREFUL = 2;
  CAUTION_CUSTOM = 3;
  { giá trị từng mức: giãn cách (giây) · tối đa tải / nền tảng · kiểm tra live / phút · chờ trước khi ghi live }
  CAUTION_GAP: array[0..2] of Integer = (0, 2, 5);
  CAUTION_SITE: array[0..2] of Integer = (0, 2, 1);
  CAUTION_BUDGET: array[0..2] of Integer = (0, 10, 6);
  CAUTION_DELAY: array[0..2] of string = ('0', '3-9', '5-15');

type
  TDaySet = set of 1..7;     // thứ trong tuần ISO: 1 = thứ Hai … 7 = Chủ nhật

  TPlatform = (plUnknown, plTikTok, plYouTube, plFacebook, plInstagram, plTwitch, plKick, plDouyin, plBilibili);

  TQuality = (qBest, q4320, q2160, q1440, q1080, q720, q480, q360, qAudio);

  { tùy chọn tải của MỘT việc (chụp lại lúc thêm việc – đổi thanh tải nhanh sau đó không ảnh hưởng việc đang chờ) }
  TDlOpts = record
    Quality: TQuality;      // qAudio = chỉ âm thanh
    AudioFormat: string;    // mp3 | m4a | wav
    VideoFormat: string;    // auto (theo quy tắc) | mp4 | mkv
    H264: Boolean;          // cùng độ phân giải thì chọn H.264 + AAC (mở được trên TV / mọi máy)
    Thumbnail: Boolean;
    SubLangs: string;       // '' | vi | en | vi,en | all
  end;

  { TProfile – hồ sơ tải có tên (thanh tải nhanh, kênh theo dõi, --profile) }
  TProfile = class
  public
    Name: string;           // hồ sơ có sẵn: tên tiếng Việt (msgid) – hiển thị qua _()
    Key: string;            // khóa hồ sơ có sẵn ('' = người dùng tạo)
    Opts: TDlOpts;
    Hidden: Boolean;        // ẩn khỏi ô chọn nhanh
    procedure Assign(Src: TProfile);
    function ToJson: TJSONObject;
    procedure FromJson(O: TJSONObject);
  end;

  { TChannel – một dòng trong bảng mapping kênh }

  TChannel = class
  public
    Id: string;
    Enabled: Boolean;
    Platform: TPlatform;
    Handle: string;         // @tenkenh, UC…, tên kênh Twitch…
    Url: string;            // link gốc người dùng nhập
    Name: string;           // tên hiển thị (dùng trong tên thư mục / file)
    Group: string;          // nhóm / dự án (thư mục cấp 1)
    WatchLive: Boolean;     // tự phát hiện & ghi livestream
    WatchNew: Boolean;      // tự tải video mới đăng
    Quality: TQuality;
    Rule: string;           // tên quy tắc xử lý
    LiveEverySec: Integer;  // chu kỳ kiểm tra live (giây)
    NewEveryMin: Integer;   // chu kỳ kiểm tra video mới (phút)
    Hours: string;          // khung giờ theo dõi, VD "19:00-23:59;06:00-08:00" – trống = cả ngày
    Baseline: Boolean;      // đã đánh dấu video cũ (chỉ tải video đăng SAU khi thêm kênh)
    AddedAt: TDateTime;
    Note: string;
    FolderTpl: string;      // thư mục lưu riêng của kênh – trống = theo quy tắc; "." = thẳng vào thư mục chính
    FileTpl: string;        // tên file riêng của kênh – trống = theo quy tắc
    Profile: string;        // hồ sơ tải – trống = Chất lượng của kênh + tùy chọn tải chung
    LastOk: TDateTime;      // lần tải / ghi thành công gần nhất (0 = chưa có)
    LastOkTitle: string;
    LastThumb: string;      // ảnh bìa video tải xong gần nhất (kiểu xem thẻ của Kênh theo dõi)
    DiskMissed: Boolean;       // (không lưu) đã báo "đang live nhưng ổ đầy – chưa ghi" cho phiên này
    LiveHold: Boolean;         // người dùng dừng ghi live → tạm hoãn ghi live kênh này tới khi phiên live kết thúc / bấm Tiếp tục theo dõi
    // trạng thái lúc chạy (không lưu)
    LastLiveCheck, LastNewCheck: TDateTime;
    NextLiveCheck: TDateTime;
    IsLive: Boolean;
    LiveTitle: string;
    StatusText: string;
    Checking: Boolean;
    LiveEffSec: Integer;    // chu kỳ kiểm tra live thực tế (giãn theo ngân sách nền tảng – tva_monitor), 0 = LiveEverySec; không lưu
    LivePrio: Boolean;      // đang trong khung giờ riêng → ưu tiên (tva_monitor); không lưu
    constructor Create;
    procedure Assign(Src: TChannel);
    function DisplayName: string;
    function LiveUrl: string;
    function VideosUrl: string;
    function InHours(T: TDateTime): Boolean;
    function ToJson: TJSONObject;
    procedure FromJson(O: TJSONObject);
  end;

  { TRule – quy tắc xử lý sau khi tải / ghi }

  TRule = class
  public
    Name: string;
    FolderTpl: string;      // thư mục con: {group}/{channel}/{yyyy}-{mm}
    FileTpl: string;        // tên file (không đuôi): {date} {time} - {title}
    ToMp4: Boolean;         // đổi vỏ sang MP4 (không nén lại)
    MinLiveSec: Integer;    // bản ghi live ngắn hơn → bỏ (rớt mạng, live thử)
    MergeGapMin: Integer;   // live bị ngắt rồi lên lại trong N phút → nối thành 1 file
    SplitMin: Integer;      // cắt file dài thành từng phần N phút (0 = không cắt)
    Upload: Boolean;        // tải lên YouTube
    UploadAccount: string;
    UploadTitle: string;    // mẫu tiêu đề: {channel} – Live {date} {title}
    UploadDesc: string;
    UploadTags: string;     // phân cách bằng dấu phẩy
    UploadPrivacy: string;  // private | unlisted | public
    UploadPlaylist: string; // ID playlist YouTube (tùy chọn)
    UploadSchedule: string; // lên lịch công khai YouTube: '' = không · 'h:N' = sau N giờ · 't:HH:MM' = lúc HH:MM lần tới (giờ máy)
    DeleteAfterUpload: Boolean;
    Dests: string;          // đăng thêm lên nền tảng khác: ID tài khoản (tva_uploaders) cách nhau dấu phẩy
    ProcSpec: string;       // chuỗi xử lý video sau khi tải (tva_proc): VD crop=9:16;scale=1080 – trống = không
    ProcKeep: Boolean;      // giữ cả file gốc bên cạnh file đã xử lý
    DupTrash: Boolean;      // bản ghi live trùng nội dung đã đăng (mọi nơi) → chuyển file vào Thùng rác
    NoDupPost: Boolean;     // không đăng video trùng nội dung đã đăng lên cùng kênh (tva_dupcheck) – mặc định bật
    SubsEn: Boolean;        // thêm phụ đề tiếng Anh dịch từ tiếng nói (whisper -tr) – song ngữ trên YouTube
    UploadSubs: Boolean;    // tải file phụ đề (.srt cùng tên – bước subs=srt / Phụ đề tự động) lên YouTube
    Preflight: Boolean;     // Kiểm tra trước khi đăng (tva_preflight): nơi đăng sẽ từ chối → không gửi – mặc định bật
    Loudnorm: Boolean;      // chuẩn âm lượng -14 LUFS trước khi đăng (bản tạm, hình giữ nguyên)
    AutoThumb: Boolean;     // Ảnh bìa tự động cho YouTube (tva_thumb: khung hình đẹp nhất + chữ ThumbText)
    ThumbText: string;      // chữ trên ảnh bìa ({title} = tiêu đề đăng; trống = không chữ; *chữ* = tô màu nhấn)
    ThumbTheme: Integer;    // tva_thumb: 0 Mặc định · 1 Bán hàng live · 2 Ẩm thực · 3 Game · 4 Vlog · 5 Tin tức · 6 Tự chọn (ngẫu nhiên)
    ThumbLayout: Integer;   // -1 tự chọn · 0 Toàn khung, chữ dưới · 1 Chữ lớn + khung hình · 2 Khung đầy, chữ nền màu · 3 Viền màu, chữ trên
    ThumbShape: Integer;    // 0 tự động (video dọc ≤ 3 phút → dọc, còn lại ngang) · 1 ngang · 2 dọc · 3 vuông
    ThumbBadge: string;     // nhãn góc ("LIVE", "MỚI"…) – trống = không
    Highlights: Integer;    // tự cắt N clip nổi bật sau khi ghi live (0 = tắt) – tva_highlight
    HlSec: Integer;         // độ dài mỗi clip nổi bật (giây)
    HlLiveEvery: Integer;   // clip nổi bật NGAY trong lúc live: mỗi N phút cắt đoạn sôi động nhất (0 = tắt)
    HlLiveRule: string;     // quy tắc đăng clip trong lúc live ('' = chỉ lưu, xem ở Lịch sử)
    HlVertical: Boolean;    // clip nổi bật cắt dọc 9:16
    PostEvery: Integer;     // Lịch đăng: đăng mỗi N giờ (0 = đăng ngay khi xong)
    PostFrom, PostTo: string;   // khung giờ đăng 'HH:MM' (giờ máy)
    PostBest: Boolean;      // chọn giờ trong khung theo dữ liệu lượt xem (tva_postsched.BestTimes); chưa đủ dữ liệu → lưới cố định
    constructor Create;
    procedure Assign(Src: TRule);
    function HasUpload: Boolean;   // tải lên YouTube (đã chọn tài khoản) hoặc có đích khác
    function ToJson: TJSONObject;
    procedure FromJson(O: TJSONObject);
  end;

  { TSettings }

  TSettings = class
  public
    OutputDir: string;
    MaxParallel: Integer;      // số video thường tải cùng lúc
    MaxPerSite: Integer;       // tối đa tải cùng lúc trên MỘT nền tảng (0 = không giới hạn riêng)
    RequestGap: Integer;       // giãn cách tối thiểu (giây) giữa 2 lần hỏi cùng một nền tảng
    RetryMax: Integer;         // tải lỗi tạm thời (mạng…) → tự thử lại tối đa N lần, chờ 1 → 2 → 4… phút; 0 = tắt
    Caution: Integer;          // mức thận trọng: 0 Tắt · 1 Cân bằng · 2 Cẩn thận · 3 Tuỳ chỉnh (ApplyCaution đặt các giá trị)
    LiveBudget: Integer;       // tối đa lượt kiểm tra live / phút mỗi nền tảng (kênh có khung giờ ưu tiên, kênh cả ngày giãn ra) – 0 = không giới hạn
    MaxLive: Integer;          // số livestream ghi cùng lúc
    PreferH264: Boolean;       // ưu tiên H.264/AAC – mở được trên mọi máy
    CookiesBrowser: string;    // '' | chrome | edge | firefox | brave | safari | app (Trình duyệt trong app – AppCookiesFile)
    CookiesFile: string;
    Proxy: string;
    RateLimit: string;         // VD 5M (yt-dlp -r)
    MonitorOn: Boolean;        // bật theo dõi kênh khi mở app
    MonitorWindow: string;     // lịch theo dõi chung (VD "T2-T6 18:00-23:59; T7+CN") – ngoài lịch không kiểm tra kênh nào
    AutoStart: Boolean;        // khởi động cùng máy (chạy ẩn ở khay, tham số --tray)
    NewWindow: string;         // khung giờ tải video mới (lập lịch), trống = bất cứ lúc nào
    AutoUpdateTools: Boolean;
    UpdateDays: Integer;       // tự cập nhật yt-dlp mỗi N ngày (1 = mỗi ngày, 7 = mỗi tuần); AutoUpdateTools = False → tắt
    LastToolUpdate: TDateTime;
    DefQuality: TQuality;      // chất lượng mặc định ở thanh tải nhanh (qAudio = chỉ âm thanh)
    AudioFormat: string;       // mp3 | m4a | wav – khi tải "chỉ âm thanh"
    VideoFormat: string;       // auto (theo quy tắc) | mp4 | mkv
    Thumbnail: Boolean;        // lưu ảnh bìa .jpg cạnh video (âm thanh MP3/M4A: gắn luôn ảnh bìa vào file)
    SubLangs: string;          // '' = không tải phụ đề · vi · en · vi,en · all
    MinimizeToTray: Boolean;
    AutoArchive: Boolean;      // việc tải xong tự rời Hàng đợi (vẫn ở thẻ Lịch sử) sau ArchiveDelaySec giây
    StartMinimized: Boolean;
    NotifyLive: Boolean;
    Lang: string;
    Zoom: Integer;
    GoogleClientId: string;    // OAuth client (Desktop app) của chính người dùng
    GoogleClientSecret: string;
    YtDailyMax: Integer;       // hạn mức "Video Uploads per day" của dự án Google (mặc định 100 – cảnh báo, tva_ytquota)
    SubModel: string;          // mô hình nhận dạng giọng nói (tva_subs.SUB_MODELS): base / small / turbo
    SubLang: string;           // ngôn ngữ nói: auto / vi / en…
    HotDir: string;            // Thư mục nóng (tva_hotdir): thả video vào → xử lý & đăng theo HotRule – '' = tắt
    HotRule: string;           // tên quy tắc của thư mục nóng
    { Nhận diện kênh (bước xử lý brand=…, tva_proc.ApplyBrand): logo góc (PNG trong suốt), đoạn mở đầu / kết thúc, thanh tên }
    BrandLogo: string;         // file ảnh logo ('' = không)
    BrandPos: Integer;         // góc logo: 0 trên phải · 1 trên trái · 2 dưới phải · 3 dưới trái
    BrandSize: Integer;        // bề rộng logo, % bề rộng video (mặc định 12)
    BrandIntro, BrandOutro: string;   // video mở đầu / kết thúc ghép vào hai đầu ('' = không)
    BrandName: string;         // chữ thanh tên (VD tên kênh / @tên) – hiện vài giây đầu ('' = không)
    BrandNameSec: Integer;     // số giây hiện thanh tên (mặc định 5)
    ThumbSwap: Boolean;        // Tự đổi ảnh bìa khi video kém sau 24 giờ (tva_ytstats → ThumbAbCheck) – mặc định tắt
    TrackViews: Boolean;       // đo lượt xem YouTube sau 24 giờ / 7 ngày (tva_ytstats) – hiện ở Lịch sử + hiệu quả biến ngẫu nhiên
    YtQuotaSync: Boolean;      // đếm chung giữa các máy dùng cùng khoá Google (bộ đếm trên tvideoauto.tinsoftware.net)
    ProcCommon: string;        // Xử lý video › Cài đặt chung: "cắt|số|giây|chuỗi|quy tắc đăng" (tva_main_proc.inc)
    ProcOutDir: string;        // thư mục lưu file đã xử lý (thẻ Xử lý video) – trống = cạnh file gốc
    TikCodec: Integer;         // live TikTok: 0 = chất lượng cao nhất (H.264 hoặc H.265) · 1 = ưu tiên H.264 (dễ phát, ffmpeg cũ)
    LiveDelay: string;         // chờ ngẫu nhiên trước khi tự ghi live, giây "3-9" (tránh bị coi là bot) – trống / "0" = không chờ
    TgOn: Boolean;             // nhận link qua bot Telegram
    McpOn: Boolean;            // Trợ lý AI (MCP) trên máy này: máy chủ 127.0.0.1 cho tVideoAuto-cli --mcp (PRO)
    McpWrite: Boolean;         // cho phép trợ lý AI thao tác: tải, xử lý, dừng / thử lại việc, theo dõi kênh (mặc định bật)
    McpUpload: Boolean;        // cho phép trợ lý AI tải lên / đăng video (mặc định tắt)
    McpRemote: Boolean;        // MCP từ xa qua tvideoauto.tinsoftware.net (máy này nhận lệnh – PRO)
    McpToken: string;          // mã kết nối MCP từ xa (đã mã hóa bằng Protect)
    AiKey: string;             // Gợi ý AI (tva_ai): khoá API Anthropic của người dùng – đã mã hoá bằng Protect, '' = chưa bật
    AiModel: string;           // mô hình Claude (mặc định claude-opus-5-6)
    TgToken: string;           // mã bot (đã mã hóa – tva_youtube.Protect)
    TgChats: string;           // chat ID được phép, cách nhau dấu phẩy
    TgPair: string;            // mã ghép 6 số (/start <mã>)
    TgLive: Boolean;           // báo khi kênh theo dõi bắt đầu live
    TgAuto: Boolean;           // báo khi video của kênh theo dõi tải xong
    TgFile: Boolean;           // gửi kèm file (≤ 50 MB) cho người gửi link
    TgHelp: string;            // nội dung /thelp tự sửa ('' = mặc định theo ngôn ngữ giao diện)
    TgMenu: Boolean;           // app tự cài menu lệnh "/" (setMyCommands) – tắt nếu tự cài ở @BotFather
    UpdateCheck: Boolean;      // tự kiểm tra bản mới (GitHub Releases) khi mở app, tối đa 1 lần / ngày
    LastUpdateCheck: TDateTime;  // lần kiểm tra gần nhất
    ShowPromo: Boolean;        // ô giới thiệu app tinsoftware ở góc phải thanh trạng thái
    ClipWatch: Boolean;        // theo dõi bảng tạm: sao chép link → gợi ý tải ở góc dưới phải (mặc định tắt)
    ClipMax: Integer;          // số gợi ý hiện cùng lúc (1–5, mới nhất ở trên)
    SkipVersion: string;       // bản người dùng chọn "bỏ qua"
    UpdLatest: string;         // bản mới nhất đã thấy lần kiểm tra gần nhất (nút phiên bản – Chuẩn tKit 12/2026)
    UpdPub: TDateTime;         // ngày phát hành bản đó (0 = không biết)
    PresetsRev: Integer;       // phiên bản bộ mẫu xử lý đã bổ sung (để người dùng cũ nhận mẫu mới đúng 1 lần)
    MinFreeMB: Integer;        // ổ lưu còn trống dưới N MB → không bắt đầu việc mới, dừng an toàn việc đang chạy (0 = tắt, tối thiểu 200)
    CleanMode: Integer;        // Tự dọn ổ đĩa (tva_cleanup): 0 tắt · 1 Thùng rác · 2 xóa hẳn · 3 chuyển lên nơi lưu trữ
    CleanDays: Integer;        // video đã đăng xong quá N ngày (0 = không dọn theo ngày)
    CleanFreeGB: Integer;      // ổ lưu còn trống dưới N GB → dọn video đã đăng lâu nhất trước (0 = không)
    CleanArchive: string;      // ID tài khoản lưu trữ (Drive / OneDrive / Dropbox / FTP / SFTP) khi CleanMode = 3
    QueueSort: Integer;        // sắp xếp Hàng đợi: 0 mới thêm trước · 1 cũ trước · 2 tiêu đề A–Z · 3 dung lượng lớn trước · 4 trạng thái · 5 tiến độ
    QueueView: Integer;        // kiểu xem hàng đợi: 0 thẻ · 1 bảng rút gọn · 2 bảng chi tiết
    HistView, ChanView: Integer;  // kiểu xem Lịch sử / Kênh theo dõi: 0 thẻ (ảnh bìa) · 1 bảng
    HistGroup: Integer;        // Lịch sử nhóm theo: 0 không nhóm · 1 ngày · 2 kênh · 3 nhóm kênh · 4 nền tảng · 5 loại
    Profile: string;           // hồ sơ tải đang chọn ở thanh tải nhanh ('' = tùy chỉnh)
    QueueCols: string;         // cột thêm đang hiện ở hàng đợi: fmt,dir,added,done (phân cách dấu phẩy)
    Recent: string;            // giá trị đã từng nhập ở hồ sơ kênh: mỗi dòng "loại<TAB>giá trị", mới nhất trước
    { Biến ngẫu nhiên {random1}, {random2}… dùng trong mẫu tên file / thư mục / tiêu đề tải lên: phần tử i = các giá trị của
      {random<i+1>}, mỗi dòng một giá trị (JSON "randomVars": [["hôm nay","sáng nay"], …]). Bản miễn phí dùng được 1 biến. }
    RandomVars: TStringArray;
    LibDirs: string;           // Thư viện: thư mục quét (mỗi dòng một thư mục; trống = mặc định – thư mục lưu, Video, Tải về, Màn hình nền)
    LibSort: Integer;          // Thư viện sắp xếp: 0 ngày sửa · 1 tên · 2 dung lượng · 3 thư mục; +10 = tăng dần
    LibView: Integer;          // Thư viện kiểu xem: 0 thẻ (ảnh bìa) · 1 bảng
    LibGroup: Integer;         // Thư viện nhóm theo: 0 không · 1 thư mục · 2 ngày sửa
    LibRenameTpl: string;      // mẫu Đổi tên theo mẫu gần nhất
    constructor Create;
    { nhớ giá trị đã nhập (group / hours / folder / file) – tối đa 12 mỗi loại }
    procedure Remember(const Kind, V: string);
    function RecentOf(const Kind: string): TStringArray;
    { mức thận trọng (Caution) → giãn cách lượt hỏi, tối đa tải mỗi nền tảng, kiểm tra live / phút, chờ trước khi ghi live }
    procedure ApplyCaution(Level: Integer);
    function DetectCaution: Integer;
    function ToJson: TJSONObject;
    procedure FromJson(O: TJSONObject);
  end;

  { TStore – toàn bộ dữ liệu đã lưu }

  TStore = class
  private
    FLock: TRTLCriticalSection;
  public
    Channels: TObjectList;   // of TChannel
    Rules: TObjectList;      // of TRule
    Settings: TSettings;
    Presets: TStringList;    // bộ xử lý video đã lưu: tên=chuỗi xử lý (presets.json)
    Profiles: TObjectList;   // of TProfile – hồ sơ tải (profiles.json)
    constructor Create;
    destructor Destroy; override;
    procedure Lock;
    procedure Unlock;
    procedure Load;
    { đọc lại riêng rules.json (giữ kênh / cài đặt) – --watch kiểm thử "sửa quy tắc trong lúc ghi live" }
    procedure ReloadRules;
    procedure Save;
    function Channel(I: Integer): TChannel;
    { kênh trùng với link / @tên kênh này (bỏ qua kênh có Id = ExceptId); nil nếu chưa có }
    function FindDuplicate(P: TPlatform; const UrlOrHandle: string; const ExceptId: string = ''): TChannel;
    function ChannelById(const Id: string): TChannel;
    function RuleByName(const Name: string): TRule;   // không có → quy tắc đầu tiên
    function FindRule(const Name: string): TRule;     // đúng tên (không phân biệt hoa thường); không có → nil
    function Rule(I: Integer): TRule;
    procedure EnsureDefaultRules;
    procedure EnsureDefaultPresets;
    function Profile(I: Integer): TProfile;
    function ProfileByName(const Name: string): TProfile;   // theo tên (gốc / đã dịch) hoặc khóa; nil nếu không có
    { thêm lại các hồ sơ có sẵn (giữ hồ sơ người dùng tạo, xếp sau) }
    procedure ResetProfiles;
    { tùy chọn tải hiện tại của thanh tải nhanh (Settings) }
    function CurrentOpts: TDlOpts;
    procedure ApplyOpts(const O: TDlOpts);
    { bảng mapping dạng CSV (UTF-8, dấu phẩy) – mở / sửa bằng Excel, Google Sheets }
    procedure ExportCsv(const FN: string);
    function ImportCsv(const FN: string; out Added, Updated: Integer): string;
  end;

const
  PlatformKeys: array[TPlatform] of string = ('other', 'tiktok', 'youtube', 'facebook', 'instagram', 'twitch', 'kick', 'douyin', 'bilibili');
  PlatformNames: array[TPlatform] of string = ('Khác', 'TikTok', 'YouTube', 'Facebook', 'Instagram', 'Twitch', 'Kick', 'Douyin', 'Bilibili');
  QualityKeys: array[TQuality] of string = ('best', '4320', '2160', '1440', '1080', '720', '480', '360', 'audio');
  QualityNames: array[TQuality] of string = ('Tốt nhất theo nguồn', '8K (4320p)', '4K (2160p)', '2K (1440p)', 'Full HD (1080p)',
    'HD (720p)', '480p', '360p', 'Chỉ âm thanh');
  { tùy chọn tải (Cài đặt › Tải xuống, hộp Tùy chọn tải) }
  AudioFormats: array[0..2] of string = ('mp3', 'm4a', 'wav');
  VideoFormats: array[0..2] of string = ('auto', 'mp4', 'mkv');
  SubLangKeys: array[0..4] of string = ('', 'vi', 'en', 'vi,en', 'all');
  SubLangNames: array[0..4] of string = ('Không tải', 'Tiếng Việt', 'English', 'Tiếng Việt + English', 'Tất cả (phụ đề gốc)');
  MIN_FREE_MB = 200;         // ngưỡng giữ trống thấp nhất cho phép (ngoài 0 = tắt)
  { nền tảng có trang live riêng mà tVideoAuto theo dõi được }
  LivePlatforms = [plTikTok, plYouTube, plTwitch, plKick, plFacebook, plDouyin, plBilibili];

{ "3-9" → 3, 9 · "5" → 5, 5 · trống / sai → False }
function LiveDelayRange(const S: string; out AMin, AMax: Integer): Boolean;
function DetectPlatform(const UrlOrHandle: string): TPlatform;
{ link → khoá nhận dạng video, cùng video dù khác dạng link (youtu.be / watch?v= / shorts, x.com / fxtwitter, instagr.am…):
  'youtube:<id>' · 'tiktok:<số>' · 'x:<số>' · 'fb:<số>' · 'ig:<mã>'; link khác → link viết thường, bỏ #… và / cuối }
function VideoKey(const Url: string): string;
{ đổi trang xem trước / tên miền phụ về tên miền gốc để yt-dlp nhận (fxtwitter.com → x.com, instagr.am → instagram.com) }
function NormalizeVideoUrl(const Url: string): string;
function PlatformFromKey(const K: string): TPlatform;
function QualityFromKey(const K: string): TQuality;
{ tách @handle / ID kênh từ link }
function ExtractHandle(P: TPlatform; const Url: string): string;
{ khóa nhận diện kênh trùng: HKey theo nền tảng + @tên kênh (không phân biệt hoa thường), UKey theo link đã chuẩn hóa
  (bỏ http(s)://, www., m., dấu / cuối, phần ?… – trừ tham số id=); khóa nào không có thì '' }
procedure ChannelKeysOf(P: TPlatform; const Url, Handle: string; out HKey, UKey: string);
function NewId: string;
// thay biến mẫu {channel} {date}… ; Vars dạng key=value
{ Thay biến {tên} bằng giá trị trong Vars; {random1}, {random2}… lấy ngẫu nhiên một giá trị của biến ngẫu nhiên tương ứng
  (SetRandomVars). Biến ngẫu nhiên không có / vượt giới hạn bản miễn phí → chuỗi trống. }
function ExpandTpl(const Tpl: string; Vars: TStrings): string;
{ bốc trước một giá trị cho mỗi biến ngẫu nhiên → Vars random1… – mọi ô (tiêu đề, mô tả, thẻ, chữ ảnh bìa) dùng CÙNG giá trị }
procedure PickRandomVars(Vars: TStrings);
{ nạp biến ngẫu nhiên dùng cho ExpandTpl (Store.Load tự gọi; gọi lại sau khi sửa) }
procedure SetRandomVars(const Vars: TStringArray);
{ số biến ngẫu nhiên được dùng: FREE_RANDOM_VARS (mặc định) hoặc MaxInt khi có Pro – app / dòng lệnh đặt lúc khởi động }
procedure SetRandomLimit(Limit: Integer);
function RandomLimit: Integer;
{ các giá trị (khác trống) của một biến ngẫu nhiên – mỗi dòng một giá trị }
function RandomValues(const V: string): TStringArray;
const
  FREE_RANDOM_VARS = 1;   // số biến ngẫu nhiên của bản miễn phí – từ biến thứ 2 là tính năng Pro
function OptsEqual(const A, B: TDlOpts): Boolean;
{ hồ sơ có sẵn: khóa → tên (msgid) + tùy chọn }
procedure DefaultProfiles(L: TObjectList);
function CsvField(const S: string): string;
{ khung giờ "T2-T6 19:00-23:00; T7+CN" – trống = luôn đúng }
function InWindow(const Spec: string; T: TDateTime): Boolean;
function WindowValid(const Spec: string): Boolean;
procedure CsvSplit(const Line: string; Dst: TStrings);

var
  Store: TStore;

var
  { lần lưu dữ liệu (settings / channels / rules…) gần nhất không ghi được – '' = ổn; giao diện đọc để báo (tva_main) }
  StoreSaveError: string = '';
  StoreSaveErrorAt: TDateTime = 0;

implementation

uses
  StrUtils, DateUtils, Math, tva_sys, tva_i18n;

function NewId: string;
var
  g: TGUID;
begin
  CreateGUID(g);
  Result := LowerCase(Copy(GUIDToString(g), 2, 8));
end;

function LiveDelayRange(const S: string; out AMin, AMax: Integer): Boolean;
var
  p: Integer;
  t: string;
begin
  t := StringReplace(Trim(S), ' ', '', [rfReplaceAll]);
  AMin := 0;
  AMax := 0;
  if t = '' then
    Exit(False);
  p := Pos('-', t);
  if p > 0 then
  begin
    AMin := StrToIntDef(Copy(t, 1, p - 1), -1);
    AMax := StrToIntDef(Copy(t, p + 1, MaxInt), -1);
  end
  else
  begin
    AMin := StrToIntDef(t, -1);
    AMax := AMin;
  end;
  Result := (AMin >= 0) and (AMax >= AMin) and (AMax <= 600);
end;

const
  X_MIRRORS: array[0..6] of string = ('fxtwitter.com', 'vxtwitter.com', 'fixupx.com', 'fixvx.com', 'twittpr.com', 'twitter.com', 'x.com');

{ tên máy (viết thường, bỏ www. / m. / mobile.) và phần sau tên máy (giữ nguyên chữ hoa – mã YouTube / Instagram phân biệt hoa thường) }
procedure SplitUrl(const Url: string; out Host, Rest: string);
var
  p, q: Integer;
begin
  Host := '';
  Rest := '';
  p := Pos('://', Url);
  if p = 0 then
    Exit;
  Host := Copy(Url, p + 3, MaxInt);
  q := 1;
  while (q <= Length(Host)) and not (Host[q] in ['/', '?', '#']) do
    Inc(q);
  Rest := Copy(Host, q, MaxInt);
  Host := LowerCase(Copy(Host, 1, q - 1));
  p := Pos('@', Host);
  if p > 0 then
    Delete(Host, 1, p);
  p := Pos(':', Host);
  if p > 0 then
    SetLength(Host, p - 1);
  if StartsStr('www.', Host) then
    Delete(Host, 1, 4)
  else if StartsStr('m.', Host) then
    Delete(Host, 1, 2)
  else if StartsStr('mobile.', Host) then
    Delete(Host, 1, 7);
end;

function HostIs(const Host, Domain: string): Boolean;
begin
  Result := (Host = Domain) or EndsStr('.' + Domain, Host);
end;

{ đoạn ngay sau Marker trong S, gồm các ký tự trong Chars }
function TakeAfter(const S, Marker: string; Chars: TSysCharSet): string;
var
  p, q: Integer;
begin
  Result := '';
  p := Pos(Marker, S);
  if p = 0 then
    Exit;
  p := p + Length(Marker);
  q := p;
  while (q <= Length(S)) and (S[q] in Chars) do
    Inc(q);
  Result := Copy(S, p, q - p);
end;

function VideoKey(const Url: string): string;
const
  YTC = ['A'..'Z', 'a'..'z', '0'..'9', '-', '_'];
  DIG = ['0'..'9'];
  YT_M: array[0..5] of string = ('?v=', '&v=', '/shorts/', '/live/', '/embed/', '/v/');
  FB_M: array[0..4] of string = ('?v=', '&v=', '/videos/', '/reel/', '/reels/');
  IG_M: array[0..3] of string = ('/p/', '/reel/', '/reels/', '/tv/');
var
  host, rest, id, m: string;
  x: string;
begin
  SplitUrl(Trim(Url), host, rest);
  id := '';
  if host = 'youtu.be' then
    id := TakeAfter(rest, '/', YTC)
  else if HostIs(host, 'youtube.com') or HostIs(host, 'youtube-nocookie.com') then
  begin
    for m in YT_M do
      if id = '' then
        id := TakeAfter(rest, m, YTC);
  end;
  if Length(id) = 11 then
    Exit('youtube:' + id);
  if HostIs(host, 'tiktok.com') then
  begin
    id := TakeAfter(rest, '/video/', DIG);
    if id = '' then
      id := TakeAfter(rest, '/photo/', DIG);
    if Length(id) >= 6 then
      Exit('tiktok:' + id);
  end;
  for x in X_MIRRORS do
    if HostIs(host, x) then
    begin
      id := TakeAfter(rest, '/status/', DIG);
      if Length(id) >= 5 then
        Exit('x:' + id);
    end;
  if HostIs(host, 'facebook.com') or HostIs(host, 'fb.com') then
  begin
    for m in FB_M do
      if id = '' then
        id := TakeAfter(rest, m, DIG);
    if Length(id) >= 5 then
      Exit('fb:' + id);
  end;
  if HostIs(host, 'instagram.com') or (host = 'instagr.am') then
  begin
    for m in IG_M do
      if id = '' then
        id := TakeAfter(rest, m, YTC);
    if Length(id) >= 5 then
      Exit('ig:' + id);
  end;
  Result := LowerCase(Trim(Url));
  if Pos('#', Result) > 0 then
    SetLength(Result, Pos('#', Result) - 1);
  while (Result <> '') and (Result[Length(Result)] = '/') do
    SetLength(Result, Length(Result) - 1);
end;

function NormalizeVideoUrl(const Url: string): string;
var
  host, rest: string;
  i: Integer;
begin
  Result := Trim(Url);
  SplitUrl(Result, host, rest);
  for i := 0 to 4 do   // trang xem trước của X (không gồm twitter.com / x.com)
    if host = X_MIRRORS[i] then
      Exit('https://x.com' + rest);
  if host = 'instagr.am' then
    Exit('https://www.instagram.com' + rest);
end;

function DetectPlatform(const UrlOrHandle: string): TPlatform;
var
  u: string;
begin
  u := LowerCase(UrlOrHandle);
  if (Pos('tiktok.com', u) > 0) then Exit(plTikTok);
  if (Pos('youtube.com', u) > 0) or (Pos('youtu.be', u) > 0) then Exit(plYouTube);
  if (Pos('facebook.com', u) > 0) or (Pos('fb.watch', u) > 0) or (Pos('fb.com', u) > 0) then Exit(plFacebook);
  if Pos('instagram.com', u) > 0 then Exit(plInstagram);
  if Pos('twitch.tv', u) > 0 then Exit(plTwitch);
  if Pos('kick.com', u) > 0 then Exit(plKick);
  if Pos('douyin.com', u) > 0 then Exit(plDouyin);
  if (Pos('bilibili.com', u) > 0) or (Pos('b23.tv', u) > 0) then Exit(plBilibili);
  // chỉ nhập "@tenkenh" → mặc định TikTok (nhu cầu chính)
  if (u <> '') and (u[1] = '@') then Exit(plTikTok);
  Result := plUnknown;
end;

function PlatformFromKey(const K: string): TPlatform;
var
  p: TPlatform;
begin
  for p := Low(TPlatform) to High(TPlatform) do
    if SameText(PlatformKeys[p], K) or SameText(PlatformNames[p], K) then
      Exit(p);
  Result := plUnknown;
end;

function QualityFromKey(const K: string): TQuality;
var
  q: TQuality;
begin
  for q := Low(TQuality) to High(TQuality) do
    if SameText(QualityKeys[q], K) then
      Exit(q);
  Result := qBest;
end;

function AfterMarker(const U, Marker: string): string;
var
  p, e: Integer;
begin
  Result := '';
  p := Pos(Marker, U);
  if p = 0 then
    Exit;
  Result := Copy(U, p + Length(Marker), MaxInt);
  e := 1;
  while (e <= Length(Result)) and not (Result[e] in ['/', '?', '#', '&']) do
    Inc(e);
  Result := Copy(Result, 1, e - 1);
end;

function ExtractHandle(P: TPlatform; const Url: string): string;
var
  u: string;
begin
  u := Trim(Url);
  Result := '';
  if (u <> '') and (u[1] = '@') then
    Exit(u);
  case P of
    plTikTok, plYouTube:
      begin
        Result := AfterMarker(u, '/@');
        if Result <> '' then
          Result := '@' + Result
        else if P = plYouTube then
        begin
          Result := AfterMarker(u, '/channel/');
          if Result = '' then
            Result := AfterMarker(u, '/c/');
          if Result = '' then
            Result := AfterMarker(u, '/user/');
        end;
      end;
    plTwitch: Result := AfterMarker(u, 'twitch.tv/');
    plKick: Result := AfterMarker(u, 'kick.com/');
    plInstagram: Result := AfterMarker(u, 'instagram.com/');
    plFacebook:
      begin
        Result := AfterMarker(u, 'facebook.com/');
        if SameText(Result, 'profile.php') then      // trang cá nhân không có tên riêng: facebook.com/profile.php?id=123
          Result := AfterMarker(u, 'id=');
      end;
    plDouyin: Result := AfterMarker(u, 'live.douyin.com/');
    plBilibili: Result := AfterMarker(u, 'live.bilibili.com/');
  end;
  if (Result = '') and (Pos('://', u) = 0) and (Pos('/', u) = 0) then
    Result := u;
end;

procedure ChannelKeysOf(P: TPlatform; const Url, Handle: string; out HKey, UKey: string);
var
  h, u, q: string;
  k: Integer;
begin
  HKey := '';
  UKey := '';
  h := Trim(Handle);
  if h = '' then
    h := ExtractHandle(P, Trim(Url));
  if (h <> '') and (h[1] = '@') then
    Delete(h, 1, 1);
  h := LowerCase(h);
  // đoạn đường dẫn chung của Facebook không phải tên trang / người
  if (h <> '') and not ((P = plFacebook) and ((h = 'profile.php') or (h = 'groups') or (h = 'watch') or (h = 'pages') or
    (h = 'people') or (h = 'share') or (h = 'reel') or (h = 'videos') or (h = 'live'))) then
    HKey := PlatformKeys[P] + ':' + h;
  u := LowerCase(Trim(Url));
  if Pos('://', u) = 0 then
    Exit;
  Delete(u, 1, Pos('://', u) + 2);
  if Copy(u, 1, 4) = 'www.' then
    Delete(u, 1, 4)
  else if Copy(u, 1, 2) = 'm.' then
    Delete(u, 1, 2)
  else if Copy(u, 1, 7) = 'mobile.' then
    Delete(u, 1, 7);
  k := Pos('#', u);
  if k > 0 then
    u := Copy(u, 1, k - 1);
  q := '';
  k := Pos('?', u);
  if k > 0 then
  begin
    q := Copy(u, k, MaxInt);
    u := Copy(u, 1, k - 1);
    if (Pos('?id=', q) = 0) and (Pos('&id=', q) = 0) then
      q := '';
  end;
  while (u <> '') and (u[Length(u)] = '/') do
    Delete(u, Length(u), 1);
  if u <> '' then
    UKey := u + q;
end;

var
  GRandLock: TRTLCriticalSection;
  GRandVars: TStringArray;
  GRandLimit: Integer = FREE_RANDOM_VARS;

function RandomValues(const V: string): TStringArray;
var
  t: string;
begin
  Result := nil;
  for t in StringReplace(V, #13, '', [rfReplaceAll]).Split([#10]) do
    if Trim(t) <> '' then
      Insert(Trim(t), Result, Length(Result));
end;

procedure SetRandomVars(const Vars: TStringArray);
begin
  EnterCriticalSection(GRandLock);
  try
    GRandVars := Copy(Vars);
  finally
    LeaveCriticalSection(GRandLock);
  end;
end;

procedure SetRandomLimit(Limit: Integer);
begin
  GRandLimit := Limit;
end;

function RandomLimit: Integer;
begin
  Result := GRandLimit;
end;

{ {randomN} → một giá trị ngẫu nhiên của biến N (mỗi chỗ xuất hiện lấy riêng) }
function ExpandRandom(const S: string): string;
var
  p, q, n: Integer;
  vals: TStringArray;
  pick: string;
begin
  Result := S;
  p := Pos('{random', LowerCase(Result));
  while p > 0 do
  begin
    q := p + 7;
    while (q <= Length(Result)) and (Result[q] in ['0'..'9']) do
      Inc(q);
    if (q > p + 7) and (q <= Length(Result)) and (Result[q] = '}') then
    begin
      n := StrToIntDef(Copy(Result, p + 7, q - p - 7), 0);
      pick := '';
      EnterCriticalSection(GRandLock);
      try
        if (n >= 1) and (n <= Length(GRandVars)) and (n <= GRandLimit) then
        begin
          vals := RandomValues(GRandVars[n - 1]);
          if Length(vals) > 0 then
            pick := vals[Random(Length(vals))];
        end;
      finally
        LeaveCriticalSection(GRandLock);
      end;
      Result := Copy(Result, 1, p - 1) + pick + Copy(Result, q + 1, MaxInt);
      p := PosEx('{random', LowerCase(Result), p + Length(pick));
    end
    else
      p := PosEx('{random', LowerCase(Result), p + 1);
  end;
end;

procedure PickRandomVars(Vars: TStrings);
var
  n: Integer;
  vals: TStringArray;
begin
  if Vars = nil then
    Exit;
  EnterCriticalSection(GRandLock);
  try
    for n := 1 to Min(Length(GRandVars), GRandLimit) do
    begin
      vals := RandomValues(GRandVars[n - 1]);
      if Length(vals) > 0 then
        Vars.Values['random' + IntToStr(n)] := vals[Random(Length(vals))];
    end;
  finally
    LeaveCriticalSection(GRandLock);
  end;
end;

function ExpandTpl(const Tpl: string; Vars: TStrings): string;
var
  i: Integer;
begin
  Result := Tpl;
  if Vars <> nil then
    for i := 0 to Vars.Count - 1 do
      Result := StringReplace(Result, '{' + Vars.Names[i] + '}', Vars.ValueFromIndex[i], [rfReplaceAll, rfIgnoreCase]);
  if Pos('{random', LowerCase(Result)) > 0 then
    Result := ExpandRandom(Result);
end;

function OptsEqual(const A, B: TDlOpts): Boolean;
begin
  Result := (A.Quality = B.Quality) and (A.Thumbnail = B.Thumbnail) and (A.SubLangs = B.SubLangs) and
    ((A.Quality <> qAudio) or (A.AudioFormat = B.AudioFormat)) and
    ((A.Quality = qAudio) or ((A.VideoFormat = B.VideoFormat) and (A.H264 = B.H264)));
end;

const
  { hồ sơ tải có sẵn – tên lưu bằng tiếng Việt (msgid), hiển thị qua _() }
  DefProfKeys: array[0..8] of string = ('best', 'tv1080', '720', '480', '4k', 'quality', 'subs', 'mp3', 'm4a');
  DefProfNames: array[0..8] of string = ('Tốt nhất theo nguồn', 'Full HD 1080p – mở được trên TV (MP4 H.264)',
    'HD 720p – nhẹ (MP4)', '480p – tiết kiệm dung lượng', '4K (2160p)', 'Hình đẹp nhất (AV1 / VP9, MKV)',
    'Video + phụ đề Việt / Anh', 'Âm thanh MP3', 'Âm thanh M4A (giữ chất lượng gốc)');
  DefProfQ: array[0..8] of TQuality = (qBest, q1080, q720, q480, q2160, qBest, qBest, qAudio, qAudio);
  DefProfFmt: array[0..8] of string = ('auto', 'mp4', 'mp4', 'mp4', 'auto', 'mkv', 'auto', 'auto', 'auto');

procedure DefaultProfiles(L: TObjectList);
var
  i: Integer;
  p: TProfile;
begin
  for i := 0 to High(DefProfKeys) do
  begin
    p := TProfile.Create;
    p.Key := DefProfKeys[i];
    p.Name := DefProfNames[i];
    p.Opts.Quality := DefProfQ[i];
    p.Opts.VideoFormat := DefProfFmt[i];
    p.Opts.H264 := DefProfKeys[i] <> 'quality';
    p.Opts.SubLangs := IfThen(DefProfKeys[i] = 'subs', 'vi,en', '');
    p.Opts.AudioFormat := IfThen(DefProfKeys[i] = 'm4a', 'm4a', 'mp3');
    p.Opts.Thumbnail := False;
    L.Add(p);
  end;
end;

function CsvField(const S: string): string;
begin
  if (Pos(',', S) > 0) or (Pos('"', S) > 0) or (Pos(#10, S) > 0) or (Pos(';', S) > 0) then
    Result := '"' + StringReplace(S, '"', '""', [rfReplaceAll]) + '"'
  else
    Result := S;
end;

procedure CsvSplit(const Line: string; Dst: TStrings);
var
  i: Integer;
  cur: string;
  q: Boolean;
  sep: Char;
begin
  Dst.Clear;
  // Excel tiếng Việt thường lưu CSV bằng dấu chấm phẩy
  if (Pos(';', Line) > 0) and (Pos(',', Line) = 0) then
    sep := ';'
  else
    sep := ',';
  cur := '';
  q := False;
  i := 1;
  while i <= Length(Line) do
  begin
    if q then
    begin
      if Line[i] = '"' then
      begin
        if (i < Length(Line)) and (Line[i + 1] = '"') then
        begin
          cur := cur + '"';
          Inc(i);
        end
        else
          q := False;
      end
      else
        cur := cur + Line[i];
    end
    else if Line[i] = '"' then
      q := True
    else if Line[i] = sep then
    begin
      Dst.Add(cur);
      cur := '';
    end
    else
      cur := cur + Line[i];
    Inc(i);
  end;
  Dst.Add(cur);
end;

{ JSON helpers }

function JStr(O: TJSONObject; const K, Def: string): string;
var
  d: TJSONData;
begin
  d := O.Find(K);
  if (d = nil) or (d.JSONType = jtNull) then
    Result := Def
  else
    Result := d.AsString;
end;

function JInt(O: TJSONObject; const K: string; Def: Integer): Integer;
var
  d: TJSONData;
begin
  d := O.Find(K);
  if (d = nil) or not (d.JSONType = jtNumber) then
    Result := Def
  else
    Result := d.AsInteger;
end;

function JBool(O: TJSONObject; const K: string; Def: Boolean): Boolean;
var
  d: TJSONData;
begin
  d := O.Find(K);
  if (d = nil) or (d.JSONType <> jtBoolean) then
    Result := Def
  else
    Result := d.AsBoolean;
end;

{ TProfile }

procedure TProfile.Assign(Src: TProfile);
begin
  Name := Src.Name;
  Key := Src.Key;
  Opts := Src.Opts;
  Hidden := Src.Hidden;
end;

function TProfile.ToJson: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('name', Name);
  if Key <> '' then
    Result.Add('key', Key);
  Result.Add('quality', QualityKeys[Opts.Quality]);
  Result.Add('audio', Opts.AudioFormat);
  Result.Add('format', Opts.VideoFormat);
  Result.Add('h264', Opts.H264);
  Result.Add('thumbnail', Opts.Thumbnail);
  Result.Add('subs', Opts.SubLangs);
  Result.Add('hidden', Hidden);
end;

procedure TProfile.FromJson(O: TJSONObject);
begin
  Name := JStr(O, 'name', '');
  Key := JStr(O, 'key', '');
  Opts.Quality := QualityFromKey(JStr(O, 'quality', 'best'));
  Opts.AudioFormat := JStr(O, 'audio', 'mp3');
  Opts.VideoFormat := JStr(O, 'format', 'auto');
  Opts.H264 := JBool(O, 'h264', True);
  Opts.Thumbnail := JBool(O, 'thumbnail', False);
  Opts.SubLangs := JStr(O, 'subs', '');
  Hidden := JBool(O, 'hidden', False);
end;


function ReadJsonFile(const FN: string): TJSONData;
var
  sl: TStringList;
begin
  Result := nil;
  RecoverTmpFile(FN);
  if not FileExists(FN) then
    Exit;
  sl := TStringList.Create;
  try
    sl.LoadFromFile(FN);
    try
      Result := JsonParse(sl.Text);
    except
      Result := nil;
    end;
  finally
    sl.Free;
  end;
end;

procedure WriteJsonFile(const FN: string; D: TJSONData);
var
  sl: TStringList;
  tmp: string;
begin
  sl := TStringList.Create;
  try
    sl.Text := D.FormatJSON([], 2);
    tmp := FN + '.tmp';
    // ổ dữ liệu đầy / file bị khoá (Stream write error): bỏ file tạm, giữ nguyên file cũ, ghi lỗi cho giao diện báo – không văng lỗi
    try
      sl.SaveToFile(tmp);
    except
      on E: Exception do
      begin
        DeleteFile(tmp);
        StoreSaveError := ExtractFileName(FN) + ': ' + E.Message;
        StoreSaveErrorAt := Now;
        Exit;
      end;
    end;
    // ghi file tạm rồi đổi tên đè một bước – không hỏng / mất dữ liệu khi mất điện giữa chừng
    if not ReplaceFileSafe(tmp, FN) then
    begin
      DeleteFile(tmp);
      StoreSaveError := ExtractFileName(FN) + ': cannot replace file';   {noi18n}
      StoreSaveErrorAt := Now;
    end;
  finally
    sl.Free;
  end;
end;

{ TChannel }

constructor TChannel.Create;
begin
  Id := NewId;
  Enabled := True;
  Platform := plTikTok;
  WatchLive := True;
  WatchNew := False;
  Quality := qBest;
  Rule := '';
  LiveEverySec := 60;
  NewEveryMin := 30;
  AddedAt := Now;
end;

procedure TChannel.Assign(Src: TChannel);
begin
  Enabled := Src.Enabled;
  Platform := Src.Platform;
  Handle := Src.Handle;
  Url := Src.Url;
  Name := Src.Name;
  Group := Src.Group;
  WatchLive := Src.WatchLive;
  WatchNew := Src.WatchNew;
  Quality := Src.Quality;
  Rule := Src.Rule;
  LiveEverySec := Src.LiveEverySec;
  NewEveryMin := Src.NewEveryMin;
  Hours := Src.Hours;
  Note := Src.Note;
  Profile := Src.Profile;
  FolderTpl := Src.FolderTpl;
  FileTpl := Src.FileTpl;
  LastOk := Src.LastOk;
  LastOkTitle := Src.LastOkTitle;
  LastThumb := Src.LastThumb;
  LiveHold := Src.LiveHold;
end;

function TChannel.DisplayName: string;
begin
  if Name <> '' then
    Result := Name
  else if Handle <> '' then
    Result := Handle
  else
    Result := Url;
end;

function StripAt(const S: string): string;
begin
  Result := S;
  if (Result <> '') and (Result[1] = '@') then
    Delete(Result, 1, 1);
end;

function TChannel.LiveUrl: string;
var
  h: string;
begin
  h := StripAt(Handle);
  case Platform of
    plTikTok: Result := 'https://www.tiktok.com/@' + h + '/live';
    plYouTube:
      if (Copy(Handle, 1, 2) = 'UC') and (Length(Handle) = 24) then
        Result := 'https://www.youtube.com/channel/' + Handle + '/live'
      else
        Result := 'https://www.youtube.com/@' + h + '/live';
    plTwitch: Result := 'https://www.twitch.tv/' + h;
    plKick: Result := 'https://kick.com/' + h;
    plDouyin: Result := 'https://live.douyin.com/' + h;
    plBilibili: Result := 'https://live.bilibili.com/' + h;
    plFacebook: Result := 'https://www.facebook.com/' + h + '/live';
  else
    Result := Url;
  end;
  if (h = '') and (Url <> '') then
    Result := Url;
end;

function TChannel.VideosUrl: string;
var
  h: string;
begin
  h := StripAt(Handle);
  case Platform of
    plTikTok: Result := 'https://www.tiktok.com/@' + h;
    plYouTube:
      if (Copy(Handle, 1, 2) = 'UC') and (Length(Handle) = 24) then
        Result := 'https://www.youtube.com/channel/' + Handle + '/videos'
      else
        Result := 'https://www.youtube.com/@' + h + '/videos';
    plInstagram: Result := 'https://www.instagram.com/' + h + '/';
    plFacebook: Result := 'https://www.facebook.com/' + h + '/videos';
    plTwitch: Result := 'https://www.twitch.tv/' + h + '/videos';
  else
    Result := Url;
  end;
  if (h = '') and (Url <> '') then
    Result := Url;
end;

function ParseHM(const S: string): Integer;   // "19:30" → phút trong ngày, -1 nếu sai
var
  p: Integer;
begin
  p := Pos(':', S);
  if p = 0 then
    Result := StrToIntDef(Trim(S), -1) * 60
  else
    Result := StrToIntDef(Trim(Copy(S, 1, p - 1)), -1) * 60 + StrToIntDef(Trim(Copy(S, p + 1, 2)), 0);
end;

{ thứ trong tuần theo ISO (1 = thứ Hai … 7 = Chủ nhật): "T2".."T7", "CN", "Mon".."Sun"; sai → 0 }
function DayNum(const S: string): Integer;
const
  EN: array[1..7] of string = ('mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun');
var
  t: string;
  i: Integer;
begin
  Result := 0;
  t := LowerCase(Trim(S));
  if t = 'cn' then
    Exit(7);
  if (Length(t) = 2) and (t[1] = 't') and (t[2] in ['2'..'7']) then
    Exit(Ord(t[2]) - Ord('0') - 1);
  for i := 1 to 7 do
    if Copy(t, 1, 3) = EN[i] then
      Exit(i);
end;

{ "T2-T6" · "T7+CN" · "Mon-Fri" → tập ngày; True nếu đọc được }
function ParseDays(const S: string; out Days: TDaySet): Boolean;
var
  grp: string;
  d, a, b, i: Integer;
begin
  Days := [];
  Result := False;
  for grp in S.Split(['+', '/']) do
  begin
    d := Pos('-', grp);
    if d > 0 then
    begin
      a := DayNum(Copy(grp, 1, d - 1));
      b := DayNum(Copy(grp, d + 1, MaxInt));
    end
    else
    begin
      a := DayNum(grp);
      b := a;
    end;
    if (a = 0) or (b = 0) then
      Exit(False);
    i := a;
    while True do
    begin
      Include(Days, i);
      if i = b then
        Break;
      i := i mod 7 + 1;   // T6-T2 = qua cuối tuần
    end;
  end;
  Result := Days <> [];
end;

{ khung giờ: "19:00-23:59;05:00-08:00" · có thể kèm thứ: "T2-T6 19:00-23:00; T7+CN" (chỉ ghi thứ = cả ngày).
  Qua nửa đêm (22:00-02:00) tính phần sau nửa đêm cho ngày hôm trước. Trống = luôn đúng. }
function InWindow(const Spec: string; T: TDateTime): Boolean;
var
  part, tok, tm: string;
  a, b, m, d, dow, prev: Integer;
  days: TDaySet;
  hasDays: Boolean;
begin
  if Trim(Spec) = '' then
    Exit(True);
  m := HourOf(T) * 60 + MinuteOf(T);
  dow := DayOfTheWeek(T);
  prev := (dow + 5) mod 7 + 1;
  for part in Spec.Split([';', ',']) do
  begin
    if Trim(part) = '' then
      Continue;
    hasDays := False;
    days := [1..7];
    tm := '';
    for tok in Trim(part).Split([' '], TStringSplitOptions.ExcludeEmpty) do
      if (tok[1] in ['0'..'9']) then
        tm := tok
      else if ParseDays(tok, days) then
        hasDays := True;
    if tm = '' then
    begin
      if hasDays and (dow in days) then
        Exit(True);
      Continue;
    end;
    d := Pos('-', tm);
    if d = 0 then
      Continue;
    a := ParseHM(Copy(tm, 1, d - 1));
    b := ParseHM(Copy(tm, d + 1, MaxInt));
    if (a < 0) or (b < 0) then
      Continue;
    if a <= b then
    begin
      if (dow in days) and (m >= a) and (m <= b) then
        Exit(True);
    end
    else if ((dow in days) and (m >= a)) or ((prev in days) and (m <= b)) then   // qua nửa đêm: 22:00-02:00
      Exit(True);
  end;
  Result := False;
end;

{ khung giờ có viết đúng không (để báo lỗi khi lưu) }
function WindowValid(const Spec: string): Boolean;
var
  part, tok: string;
  days: TDaySet;
  d: Integer;
begin
  Result := True;
  for part in Spec.Split([';', ',']) do
    for tok in Trim(part).Split([' '], TStringSplitOptions.ExcludeEmpty) do
      if tok[1] in ['0'..'9'] then
      begin
        d := Pos('-', tok);
        if (d = 0) or (ParseHM(Copy(tok, 1, d - 1)) < 0) or (ParseHM(Copy(tok, d + 1, MaxInt)) < 0) or
          (ParseHM(Copy(tok, d + 1, MaxInt)) > 24 * 60) then
          Exit(False);
      end
      else if not ParseDays(tok, days) then
        Exit(False);
end;

function TChannel.InHours(T: TDateTime): Boolean;
begin
  Result := InWindow(Hours, T);
end;

function TChannel.ToJson: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('id', Id);
  Result.Add('enabled', Enabled);
  Result.Add('platform', PlatformKeys[Platform]);
  Result.Add('handle', Handle);
  Result.Add('url', Url);
  Result.Add('name', Name);
  Result.Add('group', Group);
  Result.Add('live', WatchLive);
  Result.Add('new', WatchNew);
  Result.Add('quality', QualityKeys[Quality]);
  Result.Add('rule', Rule);
  Result.Add('liveEverySec', LiveEverySec);
  Result.Add('newEveryMin', NewEveryMin);
  Result.Add('hours', Hours);
  Result.Add('baseline', Baseline);
  Result.Add('added', FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', AddedAt));
  Result.Add('note', Note);
  if Profile <> '' then
    Result.Add('profile', Profile);
  if FolderTpl <> '' then
    Result.Add('folder', FolderTpl);
  if FileTpl <> '' then
    Result.Add('file', FileTpl);
  if LastOk > 0 then
  begin
    Result.Add('lastOk', FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', LastOk));
    Result.Add('lastOkTitle', LastOkTitle);
    if LastThumb <> '' then
      Result.Add('lastThumb', LastThumb);
  end;
  if LiveHold then
    Result.Add('liveHold', True);
end;

procedure TChannel.FromJson(O: TJSONObject);
var
  s: string;
begin
  Id := JStr(O, 'id', Id);
  Enabled := JBool(O, 'enabled', True);
  Platform := PlatformFromKey(JStr(O, 'platform', 'tiktok'));
  Handle := JStr(O, 'handle', '');
  Url := JStr(O, 'url', '');
  Name := JStr(O, 'name', '');
  Group := JStr(O, 'group', '');
  WatchLive := JBool(O, 'live', True);
  WatchNew := JBool(O, 'new', False);
  Quality := QualityFromKey(JStr(O, 'quality', 'best'));
  Rule := JStr(O, 'rule', '');
  LiveEverySec := JInt(O, 'liveEverySec', 60);
  NewEveryMin := JInt(O, 'newEveryMin', 30);
  Hours := JStr(O, 'hours', '');
  Baseline := JBool(O, 'baseline', False);
  s := JStr(O, 'added', '');
  if s <> '' then
    AddedAt := ScanDateTime('yyyy-mm-dd"T"hh:nn:ss', s);
  Note := JStr(O, 'note', '');
  Profile := JStr(O, 'profile', '');
  FolderTpl := JStr(O, 'folder', '');
  FileTpl := JStr(O, 'file', '');
  s := JStr(O, 'lastOk', '');
  LastOk := 0;
  if s <> '' then
    try
      LastOk := ScanDateTime('yyyy-mm-dd"T"hh:nn:ss', s);
    except
      LastOk := 0;
    end;
  LastOkTitle := JStr(O, 'lastOkTitle', '');
  LastThumb := JStr(O, 'lastThumb', '');
  LiveHold := JBool(O, 'liveHold', False);
end;

{ TRule }

constructor TRule.Create;
begin
  Name := _('Mặc định');
  FolderTpl := '{platform}/{channel}';
  FileTpl := '{date} {time} - {title}';
  ToMp4 := True;
  MinLiveSec := 30;
  MergeGapMin := 5;
  SplitMin := 0;
  UploadTitle := '{channel} – Live {date}';
  UploadPrivacy := 'private';
  UploadTags := '';
  NoDupPost := True;
  Preflight := True;
  ThumbLayout := -1;
  HlSec := 45;
  HlVertical := True;
  PostFrom := '07:00';
  PostTo := '22:00';
end;

function TRule.HasUpload: Boolean;
begin
  Result := (Upload and (UploadAccount <> '')) or (Trim(Dests) <> '');
end;

procedure TRule.Assign(Src: TRule);
begin
  Name := Src.Name;
  FolderTpl := Src.FolderTpl;
  FileTpl := Src.FileTpl;
  ToMp4 := Src.ToMp4;
  MinLiveSec := Src.MinLiveSec;
  MergeGapMin := Src.MergeGapMin;
  SplitMin := Src.SplitMin;
  Upload := Src.Upload;
  UploadAccount := Src.UploadAccount;
  UploadTitle := Src.UploadTitle;
  UploadDesc := Src.UploadDesc;
  UploadTags := Src.UploadTags;
  UploadPrivacy := Src.UploadPrivacy;
  UploadPlaylist := Src.UploadPlaylist;
  UploadSchedule := Src.UploadSchedule;
  DeleteAfterUpload := Src.DeleteAfterUpload;
  Dests := Src.Dests;
  ProcSpec := Src.ProcSpec;
  ProcKeep := Src.ProcKeep;
  NoDupPost := Src.NoDupPost;
  DupTrash := Src.DupTrash;
  UploadSubs := Src.UploadSubs;
  SubsEn := Src.SubsEn;
  AutoThumb := Src.AutoThumb;
  Preflight := Src.Preflight;
  Loudnorm := Src.Loudnorm;
  ThumbText := Src.ThumbText;
  ThumbTheme := Src.ThumbTheme;
  ThumbLayout := Src.ThumbLayout;
  ThumbShape := Src.ThumbShape;
  ThumbBadge := Src.ThumbBadge;
  Highlights := Src.Highlights;
  HlSec := Src.HlSec;
  HlLiveEvery := Src.HlLiveEvery;
  HlLiveRule := Src.HlLiveRule;
  HlVertical := Src.HlVertical;
  PostEvery := Src.PostEvery;
  PostFrom := Src.PostFrom;
  PostTo := Src.PostTo;
  PostBest := Src.PostBest;
end;

function TRule.ToJson: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('name', Name);
  Result.Add('folder', FolderTpl);
  Result.Add('file', FileTpl);
  Result.Add('mp4', ToMp4);
  Result.Add('minLiveSec', MinLiveSec);
  Result.Add('mergeGapMin', MergeGapMin);
  Result.Add('splitMin', SplitMin);
  Result.Add('upload', Upload);
  Result.Add('uploadAccount', UploadAccount);
  Result.Add('uploadTitle', UploadTitle);
  Result.Add('uploadDesc', UploadDesc);
  Result.Add('uploadTags', UploadTags);
  Result.Add('uploadPrivacy', UploadPrivacy);
  Result.Add('uploadPlaylist', UploadPlaylist);
  if UploadSchedule <> '' then
    Result.Add('uploadSchedule', UploadSchedule);
  Result.Add('deleteAfterUpload', DeleteAfterUpload);
  if Dests <> '' then
    Result.Add('dests', Dests);
  Result.Add('process', ProcSpec);
  Result.Add('processKeep', ProcKeep);
  Result.Add('noDupPost', NoDupPost);
  Result.Add('dupTrash', DupTrash);
  if SubsEn then
    Result.Add('subsEn', True);
  if UploadSubs then
    Result.Add('uploadSubs', True);
  if AutoThumb then
    Result.Add('autoThumb', True);
  if not Preflight then
    Result.Add('preflight', False);
  if Loudnorm then
    Result.Add('loudnorm', True);
  if ThumbText <> '' then
    Result.Add('thumbText', ThumbText);
  if ThumbTheme <> 0 then
    Result.Add('thumbTheme', ThumbTheme);
  if ThumbLayout <> -1 then
    Result.Add('thumbLayout', ThumbLayout);
  if ThumbShape <> 0 then
    Result.Add('thumbShape', ThumbShape);
  if ThumbBadge <> '' then
    Result.Add('thumbBadge', ThumbBadge);
  if Highlights > 0 then
  begin
    Result.Add('highlights', Highlights);
    Result.Add('highlightSec', HlSec);
    if HlLiveEvery > 0 then
      Result.Add('hlLiveEvery', HlLiveEvery);
    if HlLiveRule <> '' then
      Result.Add('hlLiveRule', HlLiveRule);
    Result.Add('highlightVertical', HlVertical);
  end;
  if PostEvery > 0 then
  begin
    Result.Add('postEvery', PostEvery);
    Result.Add('postFrom', PostFrom);
    Result.Add('postTo', PostTo);
    if PostBest then
      Result.Add('postBest', True);
  end;
end;

procedure TRule.FromJson(O: TJSONObject);
begin
  Name := JStr(O, 'name', Name);
  FolderTpl := JStr(O, 'folder', FolderTpl);
  FileTpl := JStr(O, 'file', FileTpl);
  ToMp4 := JBool(O, 'mp4', True);
  MinLiveSec := JInt(O, 'minLiveSec', 30);
  MergeGapMin := JInt(O, 'mergeGapMin', 5);
  SplitMin := JInt(O, 'splitMin', 0);
  Upload := JBool(O, 'upload', False);
  UploadAccount := JStr(O, 'uploadAccount', '');
  UploadTitle := JStr(O, 'uploadTitle', UploadTitle);
  UploadDesc := JStr(O, 'uploadDesc', '');
  UploadTags := JStr(O, 'uploadTags', '');
  UploadPrivacy := JStr(O, 'uploadPrivacy', 'private');
  UploadPlaylist := JStr(O, 'uploadPlaylist', '');
  UploadSchedule := JStr(O, 'uploadSchedule', '');
  DeleteAfterUpload := JBool(O, 'deleteAfterUpload', False);
  Dests := JStr(O, 'dests', '');
  ProcSpec := JStr(O, 'process', '');
  ProcKeep := JBool(O, 'processKeep', False);
  NoDupPost := JBool(O, 'noDupPost', True);
  DupTrash := JBool(O, 'dupTrash', False);
  UploadSubs := JBool(O, 'uploadSubs', False);
  SubsEn := JBool(O, 'subsEn', False);
  AutoThumb := JBool(O, 'autoThumb', False);
  Preflight := JBool(O, 'preflight', True);
  Loudnorm := JBool(O, 'loudnorm', False);
  ThumbText := JStr(O, 'thumbText', '');
  ThumbTheme := JInt(O, 'thumbTheme', 0);
  ThumbLayout := JInt(O, 'thumbLayout', -1);
  ThumbShape := JInt(O, 'thumbShape', 0);
  ThumbBadge := JStr(O, 'thumbBadge', '');
  Highlights := JInt(O, 'highlights', 0);
  HlSec := JInt(O, 'highlightSec', 45);
  HlLiveEvery := JInt(O, 'hlLiveEvery', 0);
  HlLiveRule := JStr(O, 'hlLiveRule', '');
  HlVertical := JBool(O, 'highlightVertical', True);
  PostEvery := JInt(O, 'postEvery', 0);
  PostFrom := JStr(O, 'postFrom', '07:00');
  PostTo := JStr(O, 'postTo', '22:00');
  PostBest := JBool(O, 'postBest', False);
end;

{ TSettings }

constructor TSettings.Create;
begin
  YtDailyMax := 100;   // Google Cloud › YouTube Data API v3 › Quotas: "Video Uploads per day" = 100
  YtQuotaSync := True;
  TrackViews := True;
  SubModel := 'small';
  SubLang := 'auto';
  BrandSize := 12;
  BrandNameSec := 5;
  OutputDir := DefaultOutputDir;
  MaxParallel := 3;
  MaxPerSite := 2;
  RequestGap := 2;
  LiveBudget := 10;
  RetryMax := 3;
  Caution := 1;
  McpOn := True;
  McpWrite := True;
  MaxLive := 10;
  PreferH264 := True;
  MonitorOn := True;
  AutoUpdateTools := True;
  UpdateDays := 1;
  DefQuality := qBest;
  AudioFormat := 'mp3';
  VideoFormat := 'auto';
  MinimizeToTray := True;
  AutoArchive := True;
  NotifyLive := True;
  Lang := 'auto';
  Zoom := 110;
  LiveDelay := '3-9';
  TikCodec := 0;
  MinFreeMB := 2048;
  CleanDays := 30;
  UpdateCheck := True;
  ShowPromo := True;
  ClipWatch := False;
  ClipMax := 5;
  HistGroup := 1;   // Lịch sử mặc định nhóm theo ngày
  TgLive := True;
  TgMenu := True;
end;

procedure TSettings.Remember(const Kind, V: string);
var
  sl: TStringList;
  i, n: Integer;
  line: string;
begin
  if Trim(V) = '' then
    Exit;
  line := Kind + #9 + Trim(V);
  sl := TStringList.Create;
  try
    sl.Text := Recent;
    i := sl.IndexOf(line);
    if i >= 0 then
      sl.Delete(i);
    sl.Insert(0, line);
    // bỏ bớt mục cũ nhất của loại này khi quá 12
    n := 0;
    for i := 0 to sl.Count - 1 do
      if StartsStr(Kind + #9, sl[i]) then
        Inc(n);
    i := sl.Count - 1;
    while (n > 12) and (i >= 0) do
    begin
      if StartsStr(Kind + #9, sl[i]) then
      begin
        sl.Delete(i);
        Dec(n);
      end;
      Dec(i);
    end;
    Recent := TrimRight(sl.Text);
  finally
    sl.Free;
  end;
end;

function TSettings.RecentOf(const Kind: string): TStringArray;
var
  sl: TStringList;
  i: Integer;
begin
  Result := nil;
  sl := TStringList.Create;
  try
    sl.Text := Recent;
    for i := 0 to sl.Count - 1 do
      if StartsStr(Kind + #9, sl[i]) then
        Result := Concat(Result, [Copy(sl[i], Length(Kind) + 2, MaxInt)]);
  finally
    sl.Free;
  end;
end;

procedure TSettings.ApplyCaution(Level: Integer);
begin
  Caution := Level;
  if (Level < 0) or (Level > CAUTION_CAREFUL) then
    Exit;   // Tuỳ chỉnh: giữ các giá trị người dùng đặt
  RequestGap := CAUTION_GAP[Level];
  MaxPerSite := CAUTION_SITE[Level];
  LiveBudget := CAUTION_BUDGET[Level];
  LiveDelay := CAUTION_DELAY[Level];
end;

function TSettings.DetectCaution: Integer;
var
  i: Integer;
begin
  for i := CAUTION_OFF to CAUTION_CAREFUL do
    if (RequestGap = CAUTION_GAP[i]) and (MaxPerSite = CAUTION_SITE[i]) and (LiveBudget = CAUTION_BUDGET[i]) and
      (Trim(LiveDelay) = CAUTION_DELAY[i]) then
      Exit(i);
  Result := CAUTION_CUSTOM;
end;

function TSettings.ToJson: TJSONObject;
var
  ra, rv: TJSONArray;
  i: Integer;
  v: string;
begin
  Result := TJSONObject.Create;
  Result.Add('outputDir', OutputDir);
  Result.Add('maxParallel', MaxParallel);
  Result.Add('maxPerSite', MaxPerSite);
  Result.Add('requestGap', RequestGap);
  Result.Add('liveBudget', LiveBudget);
  Result.Add('retryMax', RetryMax);
  Result.Add('caution', Caution);
  Result.Add('maxLive', MaxLive);
  Result.Add('preferH264', PreferH264);
  Result.Add('cookiesBrowser', CookiesBrowser);
  Result.Add('cookiesFile', CookiesFile);
  Result.Add('proxy', Proxy);
  Result.Add('rateLimit', RateLimit);
  Result.Add('monitorOn', MonitorOn);
  Result.Add('newWindow', NewWindow);
  Result.Add('monitorWindow', MonitorWindow);
  Result.Add('autoStart', AutoStart);
  Result.Add('autoUpdateTools', AutoUpdateTools);
  Result.Add('updateDays', UpdateDays);
  Result.Add('lastToolUpdate', LastToolUpdate);
  Result.Add('quality', QualityKeys[DefQuality]);
  Result.Add('audioFormat', AudioFormat);
  Result.Add('videoFormat', VideoFormat);
  Result.Add('thumbnail', Thumbnail);
  Result.Add('subLangs', SubLangs);
  Result.Add('minimizeToTray', MinimizeToTray);
  Result.Add('queueAutoArchive', AutoArchive);
  Result.Add('startMinimized', StartMinimized);
  Result.Add('notifyLive', NotifyLive);
  Result.Add('lang', Lang);
  Result.Add('zoom', Zoom);
  Result.Add('googleClientId', GoogleClientId);
  Result.Add('googleClientSecret', GoogleClientSecret);
  Result.Add('ytDailyMax', YtDailyMax);
  Result.Add('ytQuotaSync', YtQuotaSync);
  Result.Add('trackViews', TrackViews);
  if ThumbSwap then
    Result.Add('thumbSwap', True);
  if HotDir <> '' then
    Result.Add('hotDir', HotDir);
  if HotRule <> '' then
    Result.Add('hotRule', HotRule);
  Result.Add('brand', TJSONObject.Create(['logo', BrandLogo, 'pos', BrandPos, 'size', BrandSize, 'intro', BrandIntro,
    'outro', BrandOutro, 'name', BrandName, 'nameSec', BrandNameSec]));
  Result.Add('subModel', SubModel);
  Result.Add('subLang', SubLang);
  Result.Add('procOutDir', ProcOutDir);
  Result.Add('procCommon', ProcCommon);
  Result.Add('liveDelay', LiveDelay);
  Result.Add('tikCodec', TikCodec);
  Result.Add('minFreeMB', MinFreeMB);
  Result.Add('cleanMode', CleanMode);
  Result.Add('cleanDays', CleanDays);
  Result.Add('cleanFreeGB', CleanFreeGB);
  Result.Add('cleanArchive', CleanArchive);
  Result.Add('presetsRev', PresetsRev);
  Result.Add('updateCheck', UpdateCheck);
  Result.Add('showPromo', ShowPromo);
  Result.Add('clipWatch', ClipWatch);
  Result.Add('clipMax', ClipMax);
  Result.Add('telegramOn', TgOn);
  Result.Add('mcpOn', McpOn);
  Result.Add('mcpWrite', McpWrite);
  Result.Add('mcpUpload', McpUpload);
  Result.Add('mcpRemote', McpRemote);
  if McpToken <> '' then
    Result.Add('mcpToken', McpToken);
  if AiKey <> '' then
    Result.Add('aiKey', AiKey);
  if (AiModel <> '') and (AiModel <> 'claude-opus-5-6') then
    Result.Add('aiModel', AiModel);
  Result.Add('telegramToken', TgToken);
  Result.Add('telegramChats', TgChats);
  Result.Add('telegramPair', TgPair);
  Result.Add('telegramLive', TgLive);
  Result.Add('telegramAuto', TgAuto);
  Result.Add('telegramFile', TgFile);
  Result.Add('telegramHelp', TgHelp);
  Result.Add('telegramMenu', TgMenu);
  Result.Add('lastUpdateCheck', LastUpdateCheck);
  Result.Add('skipVersion', SkipVersion);
  Result.Add('updLatest', UpdLatest);
  Result.Add('updPub', UpdPub);
  Result.Add('queueMode', QueueView);
  Result.Add('queueSort', QueueSort);
  Result.Add('queueCols', QueueCols);
  Result.Add('histView', HistView);
  Result.Add('chanView', ChanView);
  Result.Add('histGroup', HistGroup);
  if Recent <> '' then
    Result.Add('recent', Recent);
  if Length(RandomVars) > 0 then
  begin
    ra := TJSONArray.Create;
    for i := 0 to High(RandomVars) do
    begin
      rv := TJSONArray.Create;
      for v in RandomValues(RandomVars[i]) do
        rv.Add(v);
      ra.Add(rv);
    end;
    Result.Add('randomVars', ra);
  end;
  if LibDirs <> '' then
    Result.Add('libDirs', LibDirs);
  Result.Add('libSort', LibSort);
  Result.Add('libView', LibView);
  Result.Add('libGroup', LibGroup);
  if LibRenameTpl <> '' then
    Result.Add('libRenameTpl', LibRenameTpl);
  Result.Add('profile', Profile);
end;

procedure TSettings.FromJson(O: TJSONObject);
var
  ra: TJSONArray;
  i, k: Integer;
  t: string;
begin
  OutputDir := JStr(O, 'outputDir', OutputDir);
  MaxParallel := JInt(O, 'maxParallel', 3);
  MaxPerSite := JInt(O, 'maxPerSite', 2);
  RequestGap := JInt(O, 'requestGap', 2);
  LiveBudget := JInt(O, 'liveBudget', 10);
  MaxLive := JInt(O, 'maxLive', 10);
  PreferH264 := JBool(O, 'preferH264', True);
  CookiesBrowser := JStr(O, 'cookiesBrowser', '');
  CookiesFile := JStr(O, 'cookiesFile', '');
  Proxy := JStr(O, 'proxy', '');
  RateLimit := JStr(O, 'rateLimit', '');
  MonitorOn := JBool(O, 'monitorOn', True);
  NewWindow := JStr(O, 'newWindow', '');
  MonitorWindow := JStr(O, 'monitorWindow', '');
  AutoStart := JBool(O, 'autoStart', False);
  AutoUpdateTools := JBool(O, 'autoUpdateTools', True);
  UpdateDays := JInt(O, 'updateDays', 1);
  if UpdateDays < 1 then
    UpdateDays := 1;
  LastToolUpdate := O.Get('lastToolUpdate', Double(0));
  DefQuality := QualityFromKey(JStr(O, 'quality', 'best'));
  AudioFormat := LowerCase(JStr(O, 'audioFormat', 'mp3'));
  if (AudioFormat <> 'm4a') and (AudioFormat <> 'wav') then
    AudioFormat := 'mp3';
  VideoFormat := LowerCase(JStr(O, 'videoFormat', 'auto'));
  if (VideoFormat <> 'mp4') and (VideoFormat <> 'mkv') then
    VideoFormat := 'auto';
  Thumbnail := JBool(O, 'thumbnail', False);
  SubLangs := JStr(O, 'subLangs', '');
  MinimizeToTray := JBool(O, 'minimizeToTray', True);
  AutoArchive := JBool(O, 'queueAutoArchive', True);
  StartMinimized := JBool(O, 'startMinimized', False);
  NotifyLive := JBool(O, 'notifyLive', True);
  Lang := JStr(O, 'lang', 'auto');
  Zoom := JInt(O, 'zoom', 110);
  GoogleClientId := JStr(O, 'googleClientId', '');
  GoogleClientSecret := JStr(O, 'googleClientSecret', '');
  YtDailyMax := JInt(O, 'ytDailyMax', 100);
  if YtDailyMax = 6 then
    YtDailyMax := 100;   // 6 = mặc định cũ (ước tính theo đơn vị) – Google tính riêng "Video Uploads per day" = 100
  YtQuotaSync := JBool(O, 'ytQuotaSync', True);
  TrackViews := JBool(O, 'trackViews', True);
  ThumbSwap := JBool(O, 'thumbSwap', False);
  HotDir := JStr(O, 'hotDir', '');
  HotRule := JStr(O, 'hotRule', '');
  BrandLogo := '';
  BrandPos := 0;
  BrandSize := 12;
  BrandIntro := '';
  BrandOutro := '';
  BrandName := '';
  BrandNameSec := 5;
  if O.Find('brand') is TJSONObject then
    with TJSONObject(O.Find('brand')) do
    begin
      BrandLogo := Get('logo', '');
      BrandPos := EnsureRange(Get('pos', 0), 0, 3);
      BrandSize := EnsureRange(Get('size', 12), 4, 40);
      BrandIntro := Get('intro', '');
      BrandOutro := Get('outro', '');
      BrandName := Get('name', '');
      BrandNameSec := EnsureRange(Get('nameSec', 5), 1, 60);
    end;
  SubModel := JStr(O, 'subModel', 'small');
  SubLang := JStr(O, 'subLang', 'auto');
  ProcOutDir := JStr(O, 'procOutDir', '');
  ProcCommon := JStr(O, 'procCommon', '');
  LiveDelay := JStr(O, 'liveDelay', '3-9');
  RetryMax := JInt(O, 'retryMax', 3);
  // bản cũ chưa có mức thận trọng → nhận ra từ các giá trị đang đặt (khớp mức nào thì là mức đó, không thì Tuỳ chỉnh)
  Caution := JInt(O, 'caution', -1);
  if (Caution < 0) or (Caution > CAUTION_CUSTOM) then
    Caution := DetectCaution;
  TikCodec := JInt(O, 'tikCodec', 0);
  // bản cũ lưu theo GB (minFreeGB) → đổi sang MB
  MinFreeMB := JInt(O, 'minFreeMB', JInt(O, 'minFreeGB', 2) * 1024);
  CleanMode := EnsureRange(JInt(O, 'cleanMode', 0), 0, 3);
  CleanDays := Max(0, JInt(O, 'cleanDays', 30));
  CleanFreeGB := Max(0, JInt(O, 'cleanFreeGB', 0));
  CleanArchive := JStr(O, 'cleanArchive', '');
  if MinFreeMB < 0 then
    MinFreeMB := 0
  else if (MinFreeMB > 0) and (MinFreeMB < MIN_FREE_MB) then
    MinFreeMB := MIN_FREE_MB;
  PresetsRev := JInt(O, 'presetsRev', 0);
  UpdateCheck := JBool(O, 'updateCheck', True);
  ShowPromo := JBool(O, 'showPromo', True);
  ClipWatch := JBool(O, 'clipWatch', False);
  ClipMax := JInt(O, 'clipMax', 5);
  if ClipMax < 1 then ClipMax := 1 else if ClipMax > 5 then ClipMax := 5;
  TgOn := JBool(O, 'telegramOn', False);
  McpOn := JBool(O, 'mcpOn', True);
  McpWrite := JBool(O, 'mcpWrite', True);
  McpUpload := JBool(O, 'mcpUpload', False);
  McpRemote := JBool(O, 'mcpRemote', False);
  McpToken := JStr(O, 'mcpToken', '');
  AiKey := JStr(O, 'aiKey', '');
  AiModel := JStr(O, 'aiModel', 'claude-opus-5-6');
  TgToken := JStr(O, 'telegramToken', '');
  TgChats := JStr(O, 'telegramChats', '');
  TgPair := JStr(O, 'telegramPair', '');
  TgLive := JBool(O, 'telegramLive', True);
  TgAuto := JBool(O, 'telegramAuto', False);
  TgFile := JBool(O, 'telegramFile', False);
  TgHelp := JStr(O, 'telegramHelp', '');
  TgMenu := JBool(O, 'telegramMenu', True);
  LastUpdateCheck := O.Get('lastUpdateCheck', Double(0));
  SkipVersion := JStr(O, 'skipVersion', '');
  UpdLatest := JStr(O, 'updLatest', '');
  UpdPub := O.Get('updPub', Double(0));
  if O.IndexOfName('queueMode') >= 0 then
    QueueView := JInt(O, 'queueMode', 0)
  else if JInt(O, 'queueView', 0) = 1 then   // bản cũ: 0 chi tiết · 1 rút gọn · 2 ảnh bìa
    QueueView := 1
  else
    QueueView := 0;
  QueueCols := JStr(O, 'queueCols', QueueCols);
  QueueSort := EnsureRange(JInt(O, 'queueSort', 0), 0, 5);
  HistView := EnsureRange(JInt(O, 'histView', 0), 0, 1);
  ChanView := EnsureRange(JInt(O, 'chanView', 0), 0, 1);
  HistGroup := EnsureRange(JInt(O, 'histGroup', 1), 0, 5);
  Recent := JStr(O, 'recent', Recent);
  Profile := JStr(O, 'profile', Profile);
  RandomVars := nil;
  ra := O.Find('randomVars', jtArray) as TJSONArray;
  if ra <> nil then
    for i := 0 to ra.Count - 1 do
    begin
      t := '';
      if ra.Items[i] is TJSONArray then
        for k := 0 to TJSONArray(ra.Items[i]).Count - 1 do
          t := t + TJSONArray(ra.Items[i]).Items[k].AsString + LineEnding;
      Insert(TrimRight(t), RandomVars, Length(RandomVars));
    end;
  LibDirs := JStr(O, 'libDirs', '');
  LibSort := JInt(O, 'libSort', 0);
  LibView := JInt(O, 'libView', 0);
  LibGroup := JInt(O, 'libGroup', 0);
  LibRenameTpl := JStr(O, 'libRenameTpl', '');
end;

{ TStore }

constructor TStore.Create;
begin
  InitCriticalSection(FLock);
  Channels := TObjectList.Create(True);
  Rules := TObjectList.Create(True);
  Settings := TSettings.Create;
  Presets := TStringList.Create;
  Profiles := TObjectList.Create(True);
end;

destructor TStore.Destroy;
begin
  Channels.Free;
  Rules.Free;
  Settings.Free;
  Presets.Free;
  Profiles.Free;
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

procedure TStore.Lock;
begin
  EnterCriticalSection(FLock);
end;

procedure TStore.Unlock;
begin
  LeaveCriticalSection(FLock);
end;

function TStore.FindDuplicate(P: TPlatform; const UrlOrHandle: string; const ExceptId: string): TChannel;
var
  i: Integer;
  hk, uk, ch, cu: string;
  c: TChannel;
begin
  Result := nil;
  if Trim(UrlOrHandle) = '' then
    Exit;
  ChannelKeysOf(P, UrlOrHandle, '', hk, uk);
  Lock;
  try
    for i := 0 to Channels.Count - 1 do
    begin
      c := Channel(i);
      if (ExceptId <> '') and (c.Id = ExceptId) then
        Continue;
      ChannelKeysOf(c.Platform, c.Url, c.Handle, ch, cu);
      if ((hk <> '') and (hk = ch)) or ((uk <> '') and (uk = cu)) then
        Exit(c);
    end;
  finally
    Unlock;
  end;
end;

function TStore.Channel(I: Integer): TChannel;
begin
  Result := TChannel(Channels[I]);
end;

function TStore.Rule(I: Integer): TRule;
begin
  Result := TRule(Rules[I]);
end;

function TStore.ChannelById(const Id: string): TChannel;
var
  i: Integer;
begin
  for i := 0 to Channels.Count - 1 do
    if Channel(i).Id = Id then
      Exit(Channel(i));
  Result := nil;
end;

function TStore.RuleByName(const Name: string): TRule;
var
  i: Integer;
begin
  EnsureDefaultRules;
  for i := 0 to Rules.Count - 1 do
    if SameText(Rule(i).Name, Name) then
      Exit(Rule(i));
  Result := Rule(0);
end;

{ quy tắc đã bị xoá / đổi tên → nil (RuleByName trả quy tắc đầu tiên – dùng khi cần biết chắc quy tắc còn hay không,
  VD hẹn đăng lại: không đăng nhầm theo nơi đăng của quy tắc khác) }
function TStore.FindRule(const Name: string): TRule;
var
  i: Integer;
begin
  Result := nil;
  if Name = '' then
    Exit;
  for i := 0 to Rules.Count - 1 do
    if SameText(Rule(i).Name, Name) then
      Exit(Rule(i));
  // quy tắc mặc định lưu tên tiếng Việt (msgid) – nhận cả tên đang hiển thị (VD tiếng Anh)
  for i := 0 to Rules.Count - 1 do
    if SameText(_(Rule(i).Name), Name) then
      Exit(Rule(i));
end;

function TStore.Profile(I: Integer): TProfile;
begin
  Result := TProfile(Profiles[I]);
end;

function TStore.ProfileByName(const Name: string): TProfile;
var
  i: Integer;
begin
  Result := nil;
  if Name = '' then
    Exit;
  for i := 0 to Profiles.Count - 1 do
    if SameText(Profile(i).Name, Name) or SameText(_(Profile(i).Name), Name) or
      ((Profile(i).Key <> '') and SameText(Profile(i).Key, Name)) then
      Exit(Profile(i));
end;

procedure TStore.ResetProfiles;
var
  def, keep: TObjectList;
  i: Integer;
begin
  def := TObjectList.Create(False);
  keep := TObjectList.Create(False);
  try
    DefaultProfiles(def);
    Profiles.OwnsObjects := False;
    for i := 0 to Profiles.Count - 1 do
      if Profile(i).Key = '' then
        keep.Add(Profiles[i])
      else
        Profiles[i].Free;
    Profiles.Clear;
    Profiles.OwnsObjects := True;
    for i := 0 to def.Count - 1 do
      Profiles.Add(def[i]);
    for i := 0 to keep.Count - 1 do
      Profiles.Add(keep[i]);
  finally
    def.Free;
    keep.Free;
  end;
end;

function TStore.CurrentOpts: TDlOpts;
begin
  Result.Quality := Settings.DefQuality;
  Result.AudioFormat := Settings.AudioFormat;
  Result.VideoFormat := Settings.VideoFormat;
  Result.H264 := Settings.PreferH264;
  Result.Thumbnail := Settings.Thumbnail;
  Result.SubLangs := Settings.SubLangs;
end;

procedure TStore.ApplyOpts(const O: TDlOpts);
begin
  Settings.DefQuality := O.Quality;
  if O.Quality = qAudio then
    Settings.AudioFormat := O.AudioFormat
  else
  begin
    Settings.VideoFormat := O.VideoFormat;
    Settings.PreferH264 := O.H264;
  end;
  Settings.Thumbnail := O.Thumbnail;
  Settings.SubLangs := O.SubLangs;
end;

procedure TStore.EnsureDefaultPresets;
  { mẫu xoay hình (thêm từ bản 1.x) – người dùng cũ chưa có mẫu xoay nào thì bổ sung }
  procedure AddRotate;
  begin
    if Settings.PresetsRev >= 1 then
      Exit;
    Settings.PresetsRev := 1;
    Presets.Values[_('Xoay phải 90°')] := 'rotate=90';
    Presets.Values[_('Xoay trái 90°')] := 'rotate=270';
    Presets.Values[_('Xoay 180°')] := 'rotate=180';
    Presets.Values[_('Lật dọc')] := 'flip=v';
  end;
  { mẫu clip nổi bật (thêm sau) }
  procedure AddHl;
  begin
    if Settings.PresetsRev >= 2 then
      Exit;
    Settings.PresetsRev := 2;
    Presets.Values[_('Clip nổi bật dọc 9:16 (3 × 45 giây)')] := 'highlights=3x45;crop=9:16;scale=1080';
  end;
var
  k: Integer;
begin
  // mẫu đổi tên (thuật ngữ: chia phần ≠ cắt) – giữ chuỗi xử lý, chỉ đổi tên
  k := Presets.IndexOfName('Cắt mỗi 10 phút');  {noi18n}
  if (k >= 0) and (Presets.IndexOfName(_('Chia mỗi 10 phút')) < 0) then
    Presets[k] := _('Chia mỗi 10 phút') + '=' + Presets.ValueFromIndex[k];
  if Presets.Count > 0 then
  begin
    AddRotate;
    AddHl;
    Exit;
  end;
  // bộ xử lý mẫu – người dùng sửa / xóa / thêm ở thẻ Xử lý video
  Presets.Values[_('Chuyển thành MP3')] := 'audio=mp3';
  Presets.Values[_('Khung dọc 9:16 (TikTok, Shorts, Reels)')] := 'crop=9:16;scale=1080';
  Presets.Values[_('Khung vuông 1:1')] := 'crop=1:1;scale=1080';
  Presets.Values[_('Nâng lên Full HD 1080p')] := 'scale=1080';
  Presets.Values[_('Tua nhanh ×2')] := 'speed=2';
  Presets.Values[_('Chậm ×0.5')] := 'speed=0.5';
  Presets.Values[_('Lật ngang (soi gương)')] := 'flip=h';
  AddRotate;
  AddHl;
  Presets.Values[_('Chia mỗi 10 phút')] := 'split=10';
  Presets.Values[_('Nối các file')] := 'join';
end;

procedure TStore.EnsureDefaultRules;
var
  r: TRule;
begin
  if Rules.Count > 0 then
    Exit;
  r := TRule.Create;
  r.Name := _('Mặc định');
  Rules.Add(r);
  r := TRule.Create;
  r.Name := _('Live → YouTube (riêng tư)');
  r.FolderTpl := '{group}/{channel}/{yyyy}-{mm}';
  r.FileTpl := '{channel} {date} {time}';
  r.MergeGapMin := 10;
  r.Upload := True;
  r.UploadTitle := '{channel} – Live {date} {time}';
  r.UploadDesc := _('Bản ghi livestream {channel} ngày {date}.');
  r.UploadPrivacy := 'private';
  Rules.Add(r);
end;

procedure TStore.ReloadRules;
var
  d: TJSONData;
  i: Integer;
  r: TRule;
begin
  Lock;
  try
    d := ReadJsonFile(DataDir + 'rules.json');
    try
      if not (d is TJSONArray) then
        Exit;
      Rules.Clear;
      for i := 0 to TJSONArray(d).Count - 1 do
        if TJSONArray(d).Items[i] is TJSONObject then
        begin
          r := TRule.Create;
          r.FromJson(TJSONObject(TJSONArray(d).Items[i]));
          Rules.Add(r);
        end;
      EnsureDefaultRules;
    finally
      d.Free;
    end;
  finally
    Unlock;
  end;
end;

procedure TStore.Load;
var
  d: TJSONData;
  i: Integer;
  c: TChannel;
  r: TRule;
  pr: TProfile;
begin
  Lock;
  try
    Channels.Clear;
    Rules.Clear;
    d := ReadJsonFile(DataDir + 'settings.json');
    if d is TJSONObject then
      Settings.FromJson(TJSONObject(d));
      SetRandomVars(Settings.RandomVars);
    d.Free;
    d := ReadJsonFile(DataDir + 'channels.json');
    if d is TJSONArray then
      for i := 0 to TJSONArray(d).Count - 1 do
        if TJSONArray(d).Items[i] is TJSONObject then
        begin
          c := TChannel.Create;
          c.FromJson(TJSONObject(TJSONArray(d).Items[i]));
          Channels.Add(c);
        end;
    d.Free;
    d := ReadJsonFile(DataDir + 'rules.json');
    if d is TJSONArray then
      for i := 0 to TJSONArray(d).Count - 1 do
        if TJSONArray(d).Items[i] is TJSONObject then
        begin
          r := TRule.Create;
          r.FromJson(TJSONObject(TJSONArray(d).Items[i]));
          Rules.Add(r);
        end;
    d.Free;
    EnsureDefaultRules;
    Presets.Clear;
    d := ReadJsonFile(DataDir + 'presets.json');
    if d is TJSONArray then
      for i := 0 to TJSONArray(d).Count - 1 do
        if (TJSONArray(d).Items[i] is TJSONObject) and (JStr(TJSONObject(TJSONArray(d).Items[i]), 'name', '') <> '') then
          Presets.Values[JStr(TJSONObject(TJSONArray(d).Items[i]), 'name', '')] :=
            JStr(TJSONObject(TJSONArray(d).Items[i]), 'steps', '');
    d.Free;
    EnsureDefaultPresets;
    Profiles.Clear;
    d := ReadJsonFile(DataDir + 'profiles.json');
    if d is TJSONArray then
      for i := 0 to TJSONArray(d).Count - 1 do
        if (TJSONArray(d).Items[i] is TJSONObject) and (JStr(TJSONObject(TJSONArray(d).Items[i]), 'name', '') <> '') then
        begin
          pr := TProfile.Create;
          pr.FromJson(TJSONObject(TJSONArray(d).Items[i]));
          Profiles.Add(pr);
        end;
    d.Free;
    if Profiles.Count = 0 then
      DefaultProfiles(Profiles);
  finally
    Unlock;
  end;
end;

procedure TStore.Save;
var
  a: TJSONArray;
  o: TJSONObject;
  i: Integer;
begin
  Lock;
  try
    o := Settings.ToJson;
    try
      WriteJsonFile(DataDir + 'settings.json', o);
    finally
      o.Free;
    end;
    a := TJSONArray.Create;
    try
      for i := 0 to Channels.Count - 1 do
        a.Add(Channel(i).ToJson);
      WriteJsonFile(DataDir + 'channels.json', a);
    finally
      a.Free;
    end;
    a := TJSONArray.Create;
    try
      for i := 0 to Rules.Count - 1 do
        a.Add(Rule(i).ToJson);
      WriteJsonFile(DataDir + 'rules.json', a);
    finally
      a.Free;
    end;
    a := TJSONArray.Create;
    try
      for i := 0 to Presets.Count - 1 do
      begin
        o := TJSONObject.Create;
        o.Add('name', Presets.Names[i]);
        o.Add('steps', Presets.ValueFromIndex[i]);
        a.Add(o);
      end;
      WriteJsonFile(DataDir + 'presets.json', a);
    finally
      a.Free;
    end;
    a := TJSONArray.Create;
    try
      for i := 0 to Profiles.Count - 1 do
        a.Add(Profile(i).ToJson);
      WriteJsonFile(DataDir + 'profiles.json', a);
    finally
      a.Free;
    end;
  finally
    Unlock;
  end;
end;

const
  CsvCols = 'enabled,platform,channel,name,group,live,new,quality,rule,live_every_sec,new_every_min,hours,note,folder,file,profile'; {noi18n}

function B2S(B: Boolean): string;
begin
  Result := IfThen(B, '1', '0');
end;

function S2B(const S: string; Def: Boolean): Boolean;
var
  t: string;
begin
  t := LowerCase(Trim(S));
  if t = '' then
    Exit(Def);
  Result := (t = '1') or (t = 'x') or (t = 'yes') or (t = 'true') or (t = 'có') or (t = 'co') or (t = 'bật'); {noi18n}
end;

procedure TStore.ExportCsv(const FN: string);
var
  sl: TStringList;
  c: TChannel;
  i: Integer;
begin
  sl := TStringList.Create;
  try
    sl.Add(CsvCols);
    Lock;
    try
      for i := 0 to Channels.Count - 1 do
      begin
        c := Channel(i);
        sl.Add(B2S(c.Enabled) + ',' + PlatformKeys[c.Platform] + ',' + CsvField(IfThen(c.Handle <> '', c.Handle, c.Url)) + ',' +
          CsvField(c.Name) + ',' + CsvField(c.Group) + ',' + B2S(c.WatchLive) + ',' + B2S(c.WatchNew) + ',' +
          QualityKeys[c.Quality] + ',' + CsvField(c.Rule) + ',' + IntToStr(c.LiveEverySec) + ',' +
          IntToStr(c.NewEveryMin) + ',' + CsvField(c.Hours) + ',' + CsvField(c.Note) + ',' + CsvField(c.FolderTpl) + ',' +
          CsvField(c.FileTpl) + ',' + CsvField(c.Profile));
      end;
    finally
      Unlock;
    end;
    // BOM để Excel nhận đúng UTF-8 (tiếng Việt)
    sl.Text := #$EF#$BB#$BF + sl.Text;
    sl.SaveToFile(FN);
  finally
    sl.Free;
  end;
end;

function TStore.ImportCsv(const FN: string; out Added, Updated: Integer): string;
var
  sl, f, head: TStringList;
  i: Integer;
  c, ex: TChannel;
  plat: TPlatform;
  chan: string;

  function Col(const Name: string): string;
  var
    j: Integer;
  begin
    j := head.IndexOf(Name);
    if (j >= 0) and (j < f.Count) then
      Result := Trim(f[j])
    else
      Result := '';
  end;

begin
  Result := '';
  Added := 0;
  Updated := 0;
  sl := TStringList.Create;
  f := TStringList.Create;
  head := TStringList.Create;
  try
    sl.LoadFromFile(FN);
    if sl.Count = 0 then
      Exit(_('File trống.'));
    if Copy(sl[0], 1, 3) = #$EF#$BB#$BF then
      sl[0] := Copy(sl[0], 4, MaxInt);
    CsvSplit(sl[0], head);
    for i := 0 to head.Count - 1 do
      head[i] := LowerCase(Trim(head[i]));
    if head.IndexOf('channel') < 0 then
      Exit(_('Thiếu cột "channel" (dòng đầu phải là tên cột – xem file mẫu khi Xuất CSV).'));
    Lock;
    try
      for i := 1 to sl.Count - 1 do
      begin
        if Trim(sl[i]) = '' then
          Continue;
        CsvSplit(sl[i], f);
        chan := Col('channel');
        if chan = '' then
          Continue;
        plat := PlatformFromKey(Col('platform'));
        if plat = plUnknown then
          plat := DetectPlatform(chan);
        ex := FindDuplicate(plat, chan);
        if ex = nil then
        begin
          c := TChannel.Create;
          Channels.Add(c);
          Inc(Added);
        end
        else
        begin
          c := ex;
          Inc(Updated);
        end;
        c.Platform := plat;
        c.Url := chan;
        c.Handle := ExtractHandle(plat, chan);
        c.Enabled := S2B(Col('enabled'), True);
        c.Name := Col('name');
        c.Group := Col('group');
        c.WatchLive := S2B(Col('live'), plat in LivePlatforms);
        c.WatchNew := S2B(Col('new'), False);
        c.Quality := QualityFromKey(Col('quality'));
        c.Rule := Col('rule');
        c.LiveEverySec := StrToIntDef(Col('live_every_sec'), 60);
        c.NewEveryMin := StrToIntDef(Col('new_every_min'), 30);
        c.Hours := Col('hours');
        c.Note := Col('note');
        c.FolderTpl := Col('folder');
        c.FileTpl := Col('file');
        c.Profile := Col('profile');
      end;
    finally
      Unlock;
    end;
  finally
    sl.Free;
    f.Free;
    head.Free;
  end;
end;

initialization
  InitCriticalSection(GRandLock);
  Randomize;
  Store := TStore.Create;

finalization
  Store.Free;
  DoneCriticalSection(GRandLock);
end.
