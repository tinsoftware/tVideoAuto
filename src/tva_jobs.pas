{ tVideoAuto – hàng đợi công việc: tải video / playlist / cả kênh, ghi livestream, xử lý sau tải
  (đổi vỏ MP4, nối phần live khi rớt mạng, cắt đoạn, đặt tên & thư mục theo quy tắc, tải lên YouTube).
  Mỗi công việc chạy trong một luồng riêng; giao diện / CLI đọc trạng thái qua JobMgr (có khóa), không gọi ngược. }
unit tva_jobs;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Contnrs, fpjson, jsonparser, tva_model, tva_sys, tva_history;

type
  TJobKind = (jkVideo, jkPlaylist, jkLive, jkProcess, jkUpload);   // jkUpload: tải file có sẵn (Lịch sử) lên YouTube theo quy tắc
  TJobState = (jsQueued, jsRunning, jsWaiting, jsProcessing, jsUploading, jsDone, jsFailed, jsStopped, jsSkipped);

  TJob = class;

  { TJobThread }

  TJobThread = class(TThread)
  private
    FJob: TJob;
    FProc: TLineProcess;
    FPending: TStringList;     // JSON của từng video đã tải xong (chờ xử lý)
    FLiveMeta: string;
    FLiveFile: string;
    FDoneBytes: Int64;         // live: dung lượng các phần đã ghi xong
    FTik: Boolean;             // live TikTok: ghi thẳng luồng FLV lấy từ API (tva_tiktok)
    FTikMeta, FTikUrl: string;
    FDiskCheck: QWord;
    FRule: TRule;              // bản sao quy tắc lúc bắt đầu (người dùng sửa / xóa quy tắc không ảnh hưởng)
    FSlot: TDateTime;          // Lịch đăng: giờ đăng của file đang đăng (0 = đăng ngay)
    FDeferred: string;         // nơi (không phải YouTube) chờ tới giờ đăng – ",id,…"
    FRateHold: Boolean;        // UploadAll: nơi đăng báo đăng quá dày (giới hạn tần suất) → hẹn đăng lại sau UP_RATE_WAIT_MIN
    FRateAt: TDateTime;        // UploadAll: giờ hẹn đăng lại muộn nhất các nơi bị giới hạn (Dailymotion: lúc đủ chỗ trong 24 giờ)
    FRateWhy: string;          // lý do đã dịch khi chỉ Dailymotion hết lượt (sự kiện ⏸) – '' = câu chung
    FTikAudioOnly: Boolean;    // TikTok chỉ có nhạc nền (link video trống – video TikTok Shop khi chưa đăng nhập)
    FPreJson: string;          // dòng [tvapre] của yt-dlp (tiêu đề, kênh…) – dùng khi tải thẳng file từ extension
    FThumbText: string;        // chữ ảnh bìa đã điền biến (cùng lúc chốt tiêu đề – cùng giá trị {random…})
    FSrt: string;              // phụ đề của file sắp đăng (PrepSubs) – tải lên YouTube khi quy tắc bật "Tải phụ đề lên YouTube"
    FCoverKept: string;        // lần UploadAll gần nhất: ảnh bìa đã đăng (bản giữ lại trong DataDir/history-covers) – Lịch sử xem & lưu
    FYtAt, FYtAcc: string;     // lần UploadAll gần nhất: giờ video YouTube công khai (ISO) + tài khoản – đo lượt xem sau này
    procedure OnLine(const S: string);
    procedure RunThreads;
    function FetchMedia: Boolean;
    procedure RunVod;
    procedure RunLive;
    procedure StartAfterCut;
    function ResolveJobUrl: Boolean;
    function RecordPart(const WorkDir: string; First: Boolean): string;
    procedure StartLiveClip(const WorkDir, Base: string; Elapsed, Win: Double);
    function DiskStop: Boolean;
    procedure SetThumb(const Url: string);
    procedure ProcessFile(const Src: string; Meta: TJSONObject; IsLive: Boolean);
    procedure MakeLiveHighlights(Outs: TStrings; NUp: Integer; Rule: TRule; const ATitle: string);
    procedure UploadPct(Pct: Double);
    procedure LoadRule;
    procedure RefreshUploadRule;
    procedure PrepSubs(const F: string; Vars: TStringList);
    procedure SchedEvent(const ATitle: string);
    function UpAbort: Boolean;
    function UploadAll(const F, Title, Desc, Tags: string; DelAfter: Boolean; out YtUrl, Links, Errs: string;
      out Deleted: Boolean; out RetryDests: string): Boolean;
    function ThumbTextNow(const Title: string): string;
    procedure QuotaHold(const F, HistTime, Title, RetryDests: string; IsNewHist: Boolean; var H: THistItem);
    procedure RunProcess;
    procedure RunUpload;
    procedure ProcProg(Pct: Double; const M: string);
    function ProcStop: Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(AJob: TJob);
    destructor Destroy; override;
  end;

  { TJob }

  TJob = class
  public
    Id: Integer;
    Kind: TJobKind;
    State: TJobState;
    Url: string;
    { extension tKit (người dùng bấm trên trang đang xem): link file video trình phát của trang đang dùng + UA trình duyệt đó –
      TikTok để trống link video với yt-dlp (video gắn giỏ hàng TikTok Shop) → tải thẳng file này bằng cookie trình duyệt đã chọn }
    MediaUrl, MediaUA: string;
    Platform: TPlatform;
    ChannelId: string;
    ChannelName: string;
    Group: string;
    Title: string;
    Quality: TQuality;
    Opts: TDlOpts;            // tùy chọn tải chụp lúc thêm việc (hồ sơ / thanh tải nhanh)
    ProfileName: string;      // hồ sơ đã dùng ('' = tùy chỉnh)
    RuleName: string;
    LiveKey: string;          // live: kênh + giờ:phút bắt đầu phiên – chống ghi trùng
    ChannelUrl: string;       // trang kênh (để "Theo dõi kênh này")
    ThumbUrl: string;         // ảnh bìa trên mạng
    ThumbFile: string;        // ảnh bìa đã thu nhỏ (PNG 192×108) – hiện ở hàng đợi kiểu "Ảnh bìa"
    Auto: Boolean;            // do theo dõi kênh tự thêm
    Pct: Double;              // -1 = không biết tổng
    Bytes, Total: Int64;
    Speed: Double;            // byte/giây
    Eta: Integer;
    Added, Started, Finished: TDateTime;
    Priority: Boolean;        // "Tải ngay": bắt đầu ngay, không chờ lượt (vẫn tôn trọng nền tảng đang báo gọi quá dày)
    Done, Count: Integer;     // playlist: số video xong / tổng (nếu biết)
    Parts: Integer;           // live: số phần đã ghi
    LiveStart: Int64;         // live: giờ bắt đầu phiên (unix) theo API – phân biệt phiên mới khi thử lại
    LiveTries: Integer;
    SortRank: Integer;        // vị trí trong Hàng đợi theo cách sắp xếp đang chọn (giao diện tính, không lưu)
    AutoTries: Integer;       // tải: số lần đã tự thử lại sau lỗi tạm thời (Settings.RetryMax)
    ForceNow: Boolean;        // "Đăng ngay" trên thẻ hoãn: lần này bỏ qua bộ đếm giới hạn của app (nơi đăng vẫn tự chặn nếu thật sự hết)
    HoldAt: TDateTime;        // đăng bị hoãn (nơi đăng giới hạn / hết hạn mức): giờ app tự đăng lại – thẻ hiện "Chờ đăng lại" (0 = không)
    AutoRetryAt: TDateTime;   // tải lỗi: giờ sẽ tự thử lại (0 = không)       // live: số lần theo dõi kênh thử lại thẻ này vì chưa ghi được (giãn dần)
    LiveNoStream: Boolean;    // live TikTok: API báo đang live nhưng chưa đưa link luồng
    LiveAgeLimited: Boolean;  // live TikTok giới hạn độ tuổi (18+) – cần cookie tài khoản đã đăng nhập
    Files: TStringList;       // file kết quả
    Upload: string;           // link đã đăng đầu tiên (YouTube nếu có, không thì link web đầu tiên của Links)
    UploadYt: string;         // link YouTube ('' = không đăng YouTube)
    Links: string;            // link trên nền tảng khác: mỗi dòng "Tên|link" (như THistItem.Links)
    HistTime: string;         // jkUpload: thời gian của bản ghi Lịch sử (để ghi link YouTube vào đúng dòng)
    DelAfter: Boolean;
    DoneDests: string;        // jkUpload: nơi đã đăng xong (",yt,<id tài khoản>,") – Tải lại chỉ đăng nơi còn lỗi, không đăng trùng        // jkUpload: xóa file trên máy sau khi tải lên (mặc định theo quy tắc, người dùng bỏ chọn được)
    Msg: string;              // dòng trạng thái chi tiết
    { nội dung đăng đã chốt (mẫu quy tắc đã điền biến, cả {random…}) – hiện ở thẻ hàng đợi; jkUpload nối tiếp lần đăng trước: dùng lại đúng bản này }
    PostTitle, PostDesc, PostTags: string;
    AllowDup: Boolean;        // jkUpload: người dùng chọn "Vẫn đăng dù trùng nội dung" (bỏ qua tva_dupcheck)
    SchedAt: string;          // jkUpload: khung giờ đăng đã giao (Lịch sử "sched") – dùng lại, không giao slot mới
    Error: string;
    WaitWhy: string;          // jsQueued: vì sao còn chờ (Tick ghi – giao diện hiện sau "Đang chờ")
    Log: TStringList;         // 200 dòng cuối của yt-dlp
    Inputs: TStringList;      // việc xử lý video: các file đầu vào
    Spec: string;             // việc xử lý video: chuỗi xử lý (tva_proc)
    OutDir: string;           // việc xử lý video: thư mục lưu ('' = cạnh file gốc)
    OutName: string;          // việc xử lý video: tên file kết quả (không đuôi; '' = tên gốc + đuôi chuỗi xử lý) – clip nổi bật
    UpRule: string;           // việc xử lý video: xong thì đăng kết quả theo quy tắc này ('' = không) – Xuất & đăng
    UpTitle: string;          // tiêu đề (biến {title}) của kết quả khi đăng / ghi Lịch sử
    StopReq: Boolean;
    AbortReq: Boolean;        // bấm Dừng khi đang xử lý / tải lên: hủy luôn bước đó (Dừng lúc đang tải / ghi chỉ dừng tải,
                              // phần đã có vẫn xử lý + tải lên theo quy tắc)
    CutReq: Boolean;          // live: "Cắt" – kết thúc file đang ghi, việc mới ghi tiếp ngay
    Continued: Boolean;       // live: việc nối tiếp sau khi Cắt (không chờ ngẫu nhiên, không báo "bắt đầu ghi")
    Thread: TJobThread;
    constructor Create;
    destructor Destroy; override;
    function StateText: string;
    function KindText: string;
    function Active: Boolean;
    function Finished_: Boolean;
  end;

  { TJobMgr }

  TJobArray = array of TJob;

  TJobMgr = class
  private
    FLock: TRTLCriticalSection;
    FNextId: Integer;
    FEvents: TStringList;
    FEventLog: TStringList;   // 300 sự kiện gần nhất kèm giờ – cho file chẩn đoán (RecentEvents)
    FShutdown: Boolean;
    FDiskWarned: Boolean;
    FPruned: TStringList;      // VideoKey của việc lỗi đã tự rời Hàng đợi (PruneOld) – kênh theo dõi không thêm lại
    FPruneAt: QWord;
    FNextStart: array[TPlatform] of TDateTime;   // lần bắt đầu việc kế tiếp sớm nhất của từng nền tảng
  public
    DiskLow: Boolean;          // ổ lưu còn trống dưới mức tối thiểu (Cài đặt) – không bắt đầu việc mới
    CleanReq: Boolean;         // cần Tự dọn ổ đĩa ngay (ổ đầy làm lỡ live / chặn việc) – app / --watch chạy lượt dọn rồi đặt lại
    CleanReqAt: QWord;
    Jobs: TObjectList;
    Version: Integer;          // tăng mỗi khi có thay đổi – giao diện so sánh để vẽ lại
    constructor Create;
    destructor Destroy; override;
    procedure Lock;
    procedure Unlock;
    procedure Changed;
    procedure Event(const S: string);          // thông báo cho người dùng (live bắt đầu, lỗi…)
    function PopEvents: TStringArray;
    function RecentEvents: string;
    function Job(I: Integer): TJob;
    function ById(AId: Integer): TJob;
    { Opts = tùy chọn tải hiện tại (Store.CurrentOpts) với chất lượng Q; kênh có hồ sơ / AProfile có tên → theo hồ sơ đó }
    function AddUrl(const AUrl: string; AKind: TJobKind; Q: TQuality; const ARule: string; C: TChannel = nil;
      const AProfile: string = ''): TJob;
    { xử lý video có sẵn trên máy: chuỗi có bước "join" → 1 việc nối tất cả; không → mỗi file một việc. Trả về số việc }
    function AddProcess(AFiles: TStrings; const ASpec, AOutDir: string; const AOutName: string = ''; const AUpRule: string = ''; const ATitle: string = ''): Integer;
    { tải file có sẵn (từ Lịch sử) lên YouTube theo quy tắc ARule }
    function AddUpload(const H: THistItem; const ARule: string; ADelete: Boolean; const ADone: string = ''; AAllowDup: Boolean = False): TJob;
    { video chờ tự tải lên lại (hết hạn mức YouTube – Lịch sử có "retry") đã tới giờ → thêm việc tải lên.
      Gọi định kỳ (giao diện / --watch); trả số việc đã thêm }
    function QueueDueUploads: Integer;
    { Started > 0: việc của cùng phiên live (TJob.LiveStart) đang xử lý / tải lên cũng tính là "đang có" –
      ClaimLive sẽ chặn ghi trùng phiên đó, nên theo dõi kênh không thêm việc để rồi bị bỏ qua mỗi lần kiểm tra }
    function HasActiveLive(const ChannelId: string; const Url: string = ''; Started: Int64 = 0): Boolean;
    { kênh báo đang live nhưng lần ghi trước của kênh kết thúc mà không có dữ liệu (bỏ qua / lỗi):
      dùng lại thẻ đó (thử lại, giãn 5 → 10 → 20 → 30 phút; phiên mới – Started khác – thử ngay) thay vì thêm thẻ mới,
      bỏ các thẻ trùng cũ hơn. True = đã xử lý (đã thử lại / đang chờ giãn) – không thêm việc mới }
    function ReuseFailedLive(const ChannelId, Url: string; Started: Int64): Boolean;
    { giữ phiên live cho việc J: False nếu việc khác đang ghi đúng phiên này (cùng khóa) }
    function ClaimLive(J: TJob; const Key: string; out Other: TJob): Boolean;
    { CountStopped: việc người dùng đã dừng cũng tính là "đã có" (theo dõi kênh không tự thêm lại) }
    procedure RequestClean;
    function PruneOld(Days: Integer): Integer;
    function WasPruned(const AUrl: string): Boolean;
    function HasUrl(const AUrl: string; CountStopped: Boolean = False; CountFailed: Boolean = False): Boolean;
    procedure Tick;                            // khởi động việc đang chờ theo giới hạn song song
    { dừng việc; ghi live của kênh đang theo dõi → tạm hoãn ghi live kênh đó (TChannel.LiveHold) để không tự ghi lại ngay }
    procedure Stop(AId: Integer);
    { live đang ghi: kết thúc file hiện tại (xử lý như bình thường) rồi ghi tiếp sang việc / file mới. False nếu không phải live đang ghi }
    function Cut(AId: Integer): Boolean;
    procedure AutoRetry;
    procedure Retry(AId: Integer);
    { "Tải ngay": việc đang chờ / đã dừng / lỗi → bắt đầu ngay, vượt giới hạn tải cùng lúc. False nếu việc đang chạy / đã xong }
    function Prioritize(AId: Integer): Boolean;
    procedure ClearFinished;
    { xóa một việc khỏi danh sách (chỉ việc đã kết thúc) – False nếu việc còn chạy }
    function Remove(AId: Integer): Boolean;
    { bỏ khỏi danh sách các việc đã xong (jsDone) quá DelaySec giây – đã có trong Lịch sử. Trả về số việc }
    function ArchiveDone(DelaySec: Integer): Integer;
    { dừng mọi việc đang chạy / chờ (không chờ luồng kết thúc) – trả về số việc }
    function PauseAll: Integer;
    { chạy lại các việc đã dừng / lỗi – trả về số việc }
    function ResumeAll: Integer;
    function StopAll(WaitMs: Integer): Boolean;   // True = mọi luồng việc đã dừng hẳn
    { lần chạy trước bị tắt ngang (mất điện, tắt máy): chuyển file trong thư mục tạm ra "_Chưa xử lý" }
    function RecoverOrphans: Integer;
    function CountState(States: array of TJobState): Integer;
    function CountLive: Integer;
    property Shutdown: Boolean read FShutdown;
  end;

const
  ARCHIVE_DELAY = 30;   // giây – việc xong còn hiện ở Hàng đợi bao lâu trước khi chỉ còn ở Lịch sử

var
  JobMgr: TJobMgr;

function StateColorKey(S: TJobState): Char;

{ ghi chú hẹn tự thử lại sau dòng lỗi (gọi khi đang giữ JobMgr.Lock) }
function RetryNote(J: TJob): string;

{ lỗi đăng trong Lịch sử ("Nơi: lỗi" mỗi dòng) → chữ dễ hiểu, giữ tên nơi đăng (không dùng chữ của lỗi tải video) }
function UpErrText(const E: string): string;
{ lỗi có dòng "Nơi đăng: …" (YouTube / Vimeo / TikTok…) – lỗi lúc đăng, không phải lỗi tải }
function IsUpErr(const E: string): Boolean;

implementation

uses
  StrUtils, DateUtils, Math, tva_dmquota, tva_ytdlp, tva_ffmpeg, tva_youtube, tva_ytquota, tva_uploaders, tva_dupcheck, tva_subs, tva_postsched, tva_proc, tva_highlight, tva_tiktok, tva_threads, tva_i18n, tva_polite, tva_thumb, tva_library, tva_cleanup, tva_preflight;

const
  UP_RATE_WAIT_MIN = 60;   // nơi đăng báo đăng quá dày → chờ rồi tự đăng lại

{ lỗi giới hạn tần suất của nơi đăng (YouTube rateLimitExceeded, TikTok rate_limit_exceeded / spam_risk, Facebook request limit, Telegram 429…) }
function IsUpRateErr(const E: string): Boolean;
var
  l, k: string;
begin
  l := LowerCase(E);
  if (Pos('quotaexceeded', l) > 0) or (Pos('uploadlimitexceeded', l) > 0) then
    Exit(False);   // hết hạn mức ngày – QuotaErr lo
  for k in ['ratelimitexceeded', 'rate limit', 'rate_limit', 'too many requests', 'http error 429', 'http 429', ' 429',
    'spam_risk', 'request limit reached', 'retry after'] do
    if Pos(k, l) > 0 then
      Exit(True);
  Result := False;
end;

function IsUpErr(const E: string): Boolean;
var
  ln, pre, k: string;
  p: Integer;
begin
  Result := False;
  for ln in E.Split([#10]) do
  begin
    p := Pos(': ', ln);
    if (p <= 1) or (p > 30) then
      Continue;
    pre := Copy(ln, 1, p - 1);
    if pre = 'YouTube' then
      Exit(True);
    for k in UP_KINDS do
      if pre = UpKindName(k) then
        Exit(True);
  end;
end;

function UpErrText(const E: string): string;
var
  ln, pre, rest, part: string;
  p: Integer;
  dest: Boolean;
  k: string;
begin
  Result := '';
  for ln in E.Split([#10]) do
  begin
    if Trim(ln) = '' then
      Continue;
    part := '';
    p := Pos(': ', ln);
    if (p > 1) and (p <= 30) then
    begin
      pre := Copy(ln, 1, p - 1);
      rest := Trim(Copy(ln, p + 2, MaxInt));
      dest := pre = 'YouTube';
      for k in UP_KINDS do
        if pre = UpKindName(k) then
          dest := True;
      if dest then
      begin
        if IsDmqLimitErr(rest) then
          part := pre + ': ' + _('đã đủ số video được đăng trong 24 giờ – app tự đăng lại khi được.')
        else if IsUpRateErr(rest) then
          part := pre + ': ' + _('đăng quá dày – nơi đăng tạm chặn (giới hạn tần suất).')
        else
          part := pre + ': ' + FriendlyErr(rest);
      end;
    end;
    if part = '' then
      part := FriendlyErr(Trim(ln));
    Result := Result + IfThen(Result <> '', ' · ', '') + part;
  end;
end;

{ chữ trên ảnh bìa: {title} = tiêu đề đăng đã chốt, mọi biến khác như tên file / tiêu đề đăng ({channel}, {date}, {random1}…) }
function ThumbTextOf(const Tpl, PostTitle: string; Vars: TStrings): string;
begin
  Result := Tpl;
  if Trim(Result) = '' then
    Exit;
  Result := StringReplace(Result, '{title}', CleanTitle(PostTitle), [rfReplaceAll, rfIgnoreCase]);
  Result := ExpandTpl(Result, Vars);
end;

{ cỡ file đọc qua handle mở chung (không chặn tiến trình đang ghi); lỗi → Def }
function OpenFileSize(const FN: string; Def: Int64): Int64;
var
  fs: TFileStream;
begin
  Result := Def;
  try
    fs := TFileStream.Create(FN, fmOpenRead or fmShareDenyNone);
    try
      Result := fs.Size;
    finally
      fs.Free;
    end;
  except
  end;
end;

{ file của việc chưa xong – Tự dọn ổ đĩa không đụng tới (CleanBusyFiles) }
function JobBusyFiles: TStringArray;
var
  i, k: Integer;
  j: TJob;
begin
  Result := nil;
  if JobMgr = nil then
    Exit;
  JobMgr.Lock;
  try
    for i := 0 to JobMgr.Jobs.Count - 1 do
    begin
      j := TJob(JobMgr.Jobs[i]);
      if j.State in [jsDone, jsFailed, jsStopped, jsSkipped] then
        Continue;
      for k := 0 to j.Inputs.Count - 1 do
        Result := Concat(Result, [j.Inputs[k]]);
    end;
  finally
    JobMgr.Unlock;
  end;
end;

const
  QUEUE_KEEP_DAYS = 7;   // việc lỗi / dừng / bỏ qua tự rời Hàng đợi sau 7 ngày

type
  { Clip nổi bật NGAY trong lúc live (TRule.HlLiveEvery): chép đoạn [A, A+Len] của file đang ghi (TS / FLV đọc được khi còn lớn dần),
    cắt 1 clip sôi động nhất, ghi Lịch sử, đăng theo UpRule – chạy riêng, không chặn vòng ghi live; mỗi lúc một clip (nặng CPU) }
  TLiveClipThread = class(TThread)
  public
    Src, Spec, UpRule, Title, Group, OutBase: string;
    A, Len: Double;
    function Stopping: Boolean;   // tắt app → ffmpeg dừng, không ghi Lịch sử / không xếp đăng nữa
  protected
    procedure Execute; override;
  end;

var
  LiveClipRunning: LongInt = 0;

function TLiveClipThread.Stopping: Boolean;
begin
  Result := Terminated or (JobMgr = nil) or JobMgr.Shutdown;
end;

procedure TLiveClipThread.Execute;
var
  snap, err, o: string;
  pst: TProcSteps;
  clips: TStringList;
  h: THistItem;
  k: Integer;
  r: TRule;
  del: Boolean;
begin
  clips := TStringList.Create;
  snap := DataDir + 'liveclip-' + RandomToken(6) + '.ts';
  try
    try
      if RunCapture(FindTool('ffmpeg'), ['-hide_banner', '-loglevel', 'error', '-ss', FloatToStr(A, DotFmt), '-i', Src,
        '-t', FloatToStr(Len, DotFmt), '-map', '0:v?', '-map', '0:a?', '-c', 'copy', '-y', snap], o, 10 * 60 * 1000) <> 0 then   {noi18n}
        Exit;
      if (FileSizeOf(snap) <= 0) or not ParseSpec(Spec, pst, err) then
        Exit;
      ForceDirectories(ExtractFilePath(OutBase));
      if Stopping then
        Exit;
      if not ProcessOne(snap, pst, OutBase, clips, nil, @Stopping, err) then
      begin
        if not Stopping then
          JobMgr.Event(Format(_('Không cắt được clip nổi bật (%s): %s'), [Title, err]));
        Exit;
      end;
      for k := 0 to clips.Count - 1 do
      begin
        if Stopping then
          Break;
        h := Default(THistItem);
        h.Time := NowStamp;
        h.Kind := 'process';
        h.Platform := 'local';
        h.Title := Format(_('%s – clip trong lúc live %s'), [Title, FormatDateTime('hh:nn', Now)]);
        h.FilePath := clips[k];
        h.Size := FileSizeOf(clips[k]);
        h.Duration := Round(FFDuration(clips[k]));
        h.Status := 'done';
        h.Group := Group;
        h.Thumb := HistMakeThumb('', clips[k]);
        HistAdd(h);
        if UpRule <> '' then
        begin
          del := False;
          Store.Lock;
          try
            r := Store.FindRule(UpRule);
            if r <> nil then
              del := r.DeleteAfterUpload;
          finally
            Store.Unlock;
          end;
          JobMgr.AddUpload(h, UpRule, del);
        end;
        JobMgr.Event('✂ ' + Format(_('Clip nổi bật trong lúc live: %s'), [h.Title]) +
          IfThen(UpRule <> '', ' → ' + Format(_('đăng theo quy tắc "%s"'), [_(UpRule)]), ''));
      end;
      if (clips.Count > 0) and (UpRule <> '') then
        JobMgr.Tick;
    except
      on E: Exception do
        JobMgr.Event(Format(_('Không cắt được clip nổi bật (%s): %s'), [Title, E.Message]));
    end;
  finally
    DeleteFile(snap);
    clips.Free;
    InterLockedDecrement(LiveClipRunning);
  end;
end;

type
  { tải ảnh bìa & thu nhỏ (curl + ffmpeg, đọc được cả .webp) – chạy riêng để không chặn luồng tải }
  TThumbThread = class(TThread)
  private
    FJobId: Integer;
    FUrl: string;
  protected
    procedure Execute; override;
  public
    constructor Create(AJobId: Integer; const AUrl: string);
  end;

var
  ThumbsCleaned: Boolean = False;

function ThumbDir: string;
var
  sr: TSearchRec;
begin
  Result := DataDir + 'thumbs' + PathDelim;
  ForceDirectories(Result);
  // ảnh bìa chỉ dùng trong một phiên chạy → lần đầu dùng thì dọn ảnh cũ
  if not ThumbsCleaned then
  begin
    ThumbsCleaned := True;
    if FindFirst(Result + '*', faAnyFile, sr) = 0 then
    begin
      repeat
        if (sr.Attr and faDirectory) = 0 then
          DeleteFile(Result + sr.Name);
      until FindNext(sr) <> 0;
      FindClose(sr);
    end;
  end;
end;

{ ổ lưu còn trống dưới mức tối thiểu? (MinFreeMB = 0 → tắt) }
function DiskIsLow(out FreeB: Int64): Boolean;
var
  tot: Int64;
begin
  FreeB := DiskFreeOf(Store.Settings.OutputDir, tot);
  Result := (Store.Settings.MinFreeMB > 0) and (FreeB >= 0) and (FreeB < Int64(Store.Settings.MinFreeMB) * 1024 * 1024);
end;

{ khung giờ đăng kế tiếp của quy tắc: lưới cách đều, hoặc giờ đăng tốt nhất theo lượt xem (PostBest – đủ dữ liệu) }
function RuleSlot(R: TRule): TDateTime;
var
  h: THistItems;
  best: TMinutes;
begin
  h := HistLoad(3000);
  best := nil;
  if R.PostBest then
    best := BestSlotMinutes(BestTimes(h, IfThen(R.Upload, R.UploadAccount, '')), R.PostEvery, R.PostFrom, R.PostTo);
  Result := NextPostSlotEx(R.Name, R.PostEvery, R.PostFrom, R.PostTo, Now, h, best);
end;

constructor TThumbThread.Create(AJobId: Integer; const AUrl: string);
begin
  FJobId := AJobId;
  FUrl := AUrl;
  FreeOnTerminate := True;
  inherited Create(False);
end;

procedure TThumbThread.Execute;
var
  tmp, dst, o: string;
  j: TJob;
  a: array of string;
begin
  try
    tmp := ThumbDir + Format('%d-%d.img', [FJobId, Random(1000000)]);
    dst := ChangeFileExt(tmp, '.png');
    a := ['-sSL', '-m', '30', '-A', 'Mozilla/5.0', '-o', tmp];
    if Store.Settings.Proxy <> '' then
      a := Concat(a, CurlProxyArgs(Store.Settings.Proxy));   // proxy có mật khẩu: qua file cấu hình, không lộ trên dòng lệnh
    a := Concat(a, [FUrl]);
    try
      if (CurlExe = '') or (RunCapture(CurlExe, a, o, 40000) <> 0) or not FileExists(tmp) then
        Exit;
      RunCapture(FindTool('ffmpeg'), ['-y', '-hide_banner', '-loglevel', 'error', '-i', tmp, '-vf',
        'scale=192:108:force_original_aspect_ratio=decrease,pad=192:108:(ow-iw)/2:(oh-ih)/2:color=0x1F2937',
        '-frames:v', '1', dst], o, 30000);
    finally
      DeleteFile(tmp);   // cả khi tải lỗi giữa chừng (file dở)
    end;
    if not FileExists(dst) then
      Exit;
    JobMgr.Lock;
    try
      j := JobMgr.ById(FJobId);
      if j <> nil then
        j.ThumbFile := dst;
    finally
      JobMgr.Unlock;
    end;
    JobMgr.Changed;
  except
    // ảnh bìa chỉ để xem – lỗi thì bỏ qua
  end;
end;

function StateColorKey(S: TJobState): Char;
begin
  case S of
    jsRunning, jsUploading, jsProcessing: Result := 'B';
    jsWaiting: Result := 'G';
    jsDone: Result := 'O';
    jsFailed: Result := 'R';
  else
    Result := 'M';
  end;
end;

{ TJob }

constructor TJob.Create;
begin
  Files := TStringList.Create;
  Log := TStringList.Create;
  Inputs := TStringList.Create;
  Pct := -1;
  Eta := -1;
  Added := Now;
end;

destructor TJob.Destroy;
begin
  Files.Free;
  Log.Free;
  Inputs.Free;
  inherited Destroy;
end;

function TJob.StateText: string;
begin
  case State of
    jsQueued: if WaitWhy <> '' then Result := _('Đang chờ') + ' · ' + WaitWhy else Result := _('Đang chờ');
    jsRunning: if Kind = jkLive then Result := _('Đang ghi live') else Result := _('Đang tải');
    jsWaiting: Result := _('Chờ live nối lại');
    jsProcessing: Result := _('Đang xử lý');
    jsUploading: Result := _('Đang tải lên / đăng');   // có thể là TikTok, Facebook, Drive… – nơi cụ thể ở dòng chi tiết
    jsDone: Result := _('Xong');
    jsFailed: if HoldAt > 0 then Result := _('Chờ đăng lại') else Result := _('Lỗi');
    jsStopped: Result := _('Đã dừng');
    jsSkipped: Result := _('Bỏ qua');
  end;
end;

function TJob.KindText: string;
begin
  case Kind of
    jkVideo: Result := _('Video');
    jkPlaylist: Result := _('Kênh / playlist');
    jkLive: Result := _('Livestream');
    jkProcess: Result := _('Xử lý video');
    jkUpload: Result := _('Tải lên / đăng');
  end;
end;

function TJob.Active: Boolean;
begin
  Result := State in [jsRunning, jsWaiting, jsProcessing, jsUploading];
end;

function TJob.Finished_: Boolean;
begin
  Result := State in [jsDone, jsFailed, jsStopped, jsSkipped];
end;

{ TJobMgr }

constructor TJobMgr.Create;
begin
  InitCriticalSection(FLock);
  Jobs := TObjectList.Create(True);
  FEvents := TStringList.Create;
  FEventLog := TStringList.Create;
  FNextId := 1;
  FPruned := TStringList.Create;   // "khoá<TAB>yyyy-mm-dd", đọc ở lần PruneOld đầu tiên
end;

destructor TJobMgr.Destroy;
begin
  if not StopAll(15000) then
    // còn luồng việc chưa dừng (curl / ffmpeg không trả lời): KHÔNG giải phóng việc & khóa mà luồng đó còn dùng
    // (trước đây văng lỗi truy cập bộ nhớ lúc thoát) – tiến trình sắp kết thúc, hệ điều hành tự thu hồi
    Exit;
  Jobs.Free;
  FPruned.Free;
  FEvents.Free;
  FEventLog.Free;
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

procedure TJobMgr.Lock;
begin
  EnterCriticalSection(FLock);
end;

procedure TJobMgr.Unlock;
begin
  LeaveCriticalSection(FLock);
end;

procedure TJobMgr.Changed;
begin
  InterLockedIncrement(Version);
end;

procedure TJobMgr.Event(const S: string);
begin
  Lock;
  try
    FEvents.Add(S);
    FEventLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + '  ' + S);
    while FEventLog.Count > 300 do
      FEventLog.Delete(0);
  finally
    Unlock;
  end;
  Changed;
end;

function TJobMgr.RecentEvents: string;
begin
  Lock;
  try
    Result := FEventLog.Text;
  finally
    Unlock;
  end;
end;

function TJobMgr.PopEvents: TStringArray;
begin
  Lock;
  try
    Result := FEvents.ToStringArray;
    FEvents.Clear;
  finally
    Unlock;
  end;
end;

function TJobMgr.Job(I: Integer): TJob;
begin
  Result := TJob(Jobs[I]);
end;

function TJobMgr.ById(AId: Integer): TJob;
var
  i: Integer;
begin
  for i := 0 to Jobs.Count - 1 do
    if Job(i).Id = AId then
      Exit(Job(i));
  Result := nil;
end;

{ link live TikTok → chuyển việc thành ghi live (Url gọn, tên kênh @user). False nếu không phải link live }
function MakeTikTokLive(J: TJob; const Url: string): Boolean;
var
  u: string;
begin
  Result := IsTikTokLiveUrl(Url);
  if not Result then
    Exit;
  u := TikTokUserOf(Url);
  J.Kind := jkLive;
  J.Url := TikTokLiveUrl(u);
  J.Platform := plTikTok;
  if J.ChannelName = '' then
    J.ChannelName := '@' + u;
  if J.ChannelUrl = '' then
    J.ChannelUrl := 'https://www.tiktok.com/@' + u;
  J.Title := J.Url;
end;

function TJobMgr.AddUrl(const AUrl: string; AKind: TJobKind; Q: TQuality; const ARule: string; C: TChannel;
  const AProfile: string): TJob;
var
  pn: string;
  pr: TProfile;
begin
  Result := TJob.Create;
  pn := AProfile;
  if (pn = '') and (C <> nil) then
    pn := C.Profile;
  Store.Lock;
  try
    Result.Opts := Store.CurrentOpts;
    Result.Opts.Quality := Q;
    pr := Store.ProfileByName(pn);
    if pr <> nil then
    begin
      Result.Opts := pr.Opts;
      Q := pr.Opts.Quality;
      Result.ProfileName := pr.Name;
    end
    else if (C = nil) and (Store.Settings.Profile <> '') then
    begin
      // thêm tay từ thanh tải nhanh: tùy chọn khớp hồ sơ đang chọn → ghi tên hồ sơ (hiện ở cột Định dạng)
      pr := Store.ProfileByName(Store.Settings.Profile);
      if (pr <> nil) and OptsEqual(pr.Opts, Result.Opts) then
        Result.ProfileName := pr.Name;
    end;
  finally
    Store.Unlock;
  end;
  Result.Kind := AKind;
  Result.Url := NormalizeVideoUrl(AUrl);
  // dán link live TikTok (…/@user/live?enter_from…) → việc ghi live, bỏ tham số thừa
  if AKind = jkVideo then
    MakeTikTokLive(Result, Result.Url);
  Result.Quality := Q;
  Result.RuleName := ARule;
  Result.Platform := DetectPlatform(AUrl);
  Result.Title := Result.Url;
  if C <> nil then
  begin
    Result.ChannelId := C.Id;
    Result.ChannelName := C.DisplayName;
    Result.Group := C.Group;
    Result.ChannelUrl := C.Url;
    Result.Platform := C.Platform;
    Result.Auto := True;
    if Result.RuleName = '' then
      Result.RuleName := C.Rule;
  end;
  Lock;
  try
    Result.Id := FNextId;
    Inc(FNextId);
    Jobs.Add(Result);
  finally
    Unlock;
  end;
  Changed;
end;

function TJobMgr.AddUpload(const H: THistItem; const ARule: string; ADelete: Boolean; const ADone: string; AAllowDup: Boolean): TJob;
var
  p: TPlatform;
  i: Integer;
begin
  Result := TJob.Create;
  Result.Kind := jkUpload;
  Result.Inputs.Add(H.FilePath);
  Result.Url := H.Url;
  Result.Platform := plUnknown;
  for p := Low(TPlatform) to High(TPlatform) do
    if SameText(PlatformKeys[p], H.Platform) then
      Result.Platform := p;
  Result.RuleName := ARule;
  Result.Title := IfThen(H.Title <> '', H.Title, ExtractFileName(H.FilePath));
  Result.ChannelName := H.Channel;
  Result.Group := H.Group;
  Result.HistTime := H.Time;
  Result.DelAfter := ADelete;
  Result.DoneDests := ADone;
  Result.AllowDup := AAllowDup;
  Result.SchedAt := H.SchedAt;
  Result.ThumbFile := H.Thumb;
  Result.Msg := ExtractFileName(H.FilePath);
  // đăng tiếp lần trước (đã lên một phần nơi / chờ hết hạn mức) → giữ đúng tiêu đề đã chốt, không bốc biến ngẫu nhiên lại
  if (H.PostTitle <> '') and (H.PostPinned or (ADone <> '') or (H.RetryAt <> '') or (H.Upload <> '') or (H.Links <> '')) then
  begin
    Result.PostTitle := H.PostTitle;
    Result.PostDesc := H.PostDesc;
    Result.PostTags := H.PostTags;
  end;
  Lock;
  try
    // cùng file đang chờ / đang đăng (bấm 2 lần, MCP, QueueDueUploads cùng lúc) → dùng việc có sẵn, không đăng trùng
    for i := 0 to Jobs.Count - 1 do
      if (Job(i).Kind = jkUpload) and not (Job(i).State in [jsDone, jsFailed, jsStopped, jsSkipped]) and
        (Job(i).Inputs.Count > 0) and SameFileName(Job(i).Inputs[0], H.FilePath) then
      begin
        Result.Free;
        Exit(Job(i));
      end;
    // tới giờ đăng lại: thẻ "Chờ đăng lại" cũ của cùng file rời hàng đợi (việc mới thay nó)
    for i := Jobs.Count - 1 downto 0 do
      if (Job(i).Kind = jkUpload) and (Job(i).HoldAt > 0) and Job(i).Finished_ and ((Job(i).Thread = nil) or Job(i).Thread.Finished) and
        (((Job(i).Inputs.Count > 0) and SameFileName(Job(i).Inputs[0], H.FilePath)) or
         ((Job(i).Files.Count > 0) and SameFileName(Job(i).Files[Job(i).Files.Count - 1], H.FilePath))) then
      begin
        if Job(i).Thread <> nil then
        begin
          Job(i).Thread.WaitFor;
          Job(i).Thread.Free;
          Job(i).Thread := nil;
        end;
        Jobs.Delete(i);
      end;
    Result.Id := FNextId;
    Inc(FNextId);
    Jobs.Add(Result);
  finally
    Unlock;
  end;
  Changed;
end;

function TJobMgr.AddProcess(AFiles: TStrings; const ASpec, AOutDir: string; const AOutName: string; const AUpRule: string; const ATitle: string): Integer;

  function Add1(L: TStrings): Boolean;
  var
    j: TJob;
    i: Integer;
  begin
    // cùng file + cùng chuỗi + cùng tên ra đang chờ / đang chạy → không thêm lần nữa (bấm Xử lý 2 lần, sửa file khác rồi bấm lại)
    Lock;
    try
      for i := 0 to Jobs.Count - 1 do
        if (Job(i).Kind = jkProcess) and not Job(i).Finished_ and (Job(i).Inputs.Text = L.Text) and (Job(i).Spec = ASpec) and
          (Job(i).OutName = AOutName) then
          Exit(False);
    finally
      Unlock;
    end;
    Result := True;
    j := TJob.Create;
    j.Kind := jkProcess;
    j.Inputs.Assign(L);
    j.Spec := ASpec;
    j.OutDir := AOutDir;
    j.OutName := AOutName;
    j.UpRule := AUpRule;
    j.UpTitle := ATitle;
    j.Url := L[0];
    j.Platform := plUnknown;
    if L.Count > 1 then
      j.Title := Format(_('Nối %d file: %s…'), [L.Count, ExtractFileName(L[0])])
    else if AOutName <> '' then
      j.Title := AOutName
    else
      j.Title := ExtractFileName(L[0]);
    j.Msg := SpecSummary(ASpec);
    Lock;
    try
      j.Id := FNextId;
      Inc(FNextId);
      Jobs.Add(j);
    finally
      Unlock;
    end;
  end;

var
  one: TStringList;
  f: string;
begin
  Result := 0;
  if AFiles.Count = 0 then
    Exit;
  if SpecHasJoin(ASpec) and (AFiles.Count > 1) then
  begin
    if Add1(AFiles) then
      Result := 1;
  end
  else
  begin
    one := TStringList.Create;
    try
      for f in AFiles do
      begin
        one.Clear;
        one.Add(f);
        if Add1(one) then
          Inc(Result);
      end;
    finally
      one.Free;
    end;
  end;
  Changed;
end;

function TJobMgr.HasActiveLive(const ChannelId: string; const Url: string; Started: Int64): Boolean;
var
  i: Integer;
begin
  Result := False;
  Lock;
  try
    for i := 0 to Jobs.Count - 1 do
      if (Job(i).Kind = jkLive) and ((Job(i).ChannelId = ChannelId) or ((Url <> '') and SameText(Job(i).Url, Url))) and
        ((Job(i).State in [jsQueued, jsRunning, jsWaiting]) or
         ((Started > 0) and (Job(i).LiveStart = Started) and (Job(i).State in [jsProcessing, jsUploading]))) then
        Exit(True);
  finally
    Unlock;
  end;
end;

function TJobMgr.ReuseFailedLive(const ChannelId, Url: string; Started: Int64): Boolean;
const
  WAIT_MIN: array[0..3] of Integer = (5, 10, 20, 30);
var
  i, n: Integer;
  j, last: TJob;
  dups: array of Integer;
  again: Boolean;
begin
  Result := False;
  last := nil;
  dups := nil;
  again := False;
  Lock;
  try
    for i := 0 to Jobs.Count - 1 do
    begin
      j := Job(i);
      if (j.Kind <> jkLive) or not ((j.ChannelId = ChannelId) and (ChannelId <> '') or ((Url <> '') and SameText(j.Url, Url))) then
        Continue;
      if not (j.State in [jsSkipped, jsFailed]) or (j.Files.Count > 0) or (j.Parts > 0) then
        Continue;
      if (j.Thread <> nil) and not j.Thread.Finished then
        Continue;
      if (last = nil) or (j.Finished > last.Finished) then
      begin
        if last <> nil then
        begin
          SetLength(dups, Length(dups) + 1);
          dups[High(dups)] := last.Id;
        end;
        last := j;
      end
      else
      begin
        SetLength(dups, Length(dups) + 1);
        dups[High(dups)] := j.Id;
      end;
    end;
    if last <> nil then
    begin
      Result := True;
      if (Started > 0) and (last.LiveStart > 0) and (Started <> last.LiveStart) then
      begin
        last.LiveTries := 0;   // phiên live mới → thử ngay
        again := True;
      end
      else
      begin
        n := Min(last.LiveTries, High(WAIT_MIN));
        again := MinutesBetween(Now, last.Finished) >= WAIT_MIN[n];
        if again then
          Inc(last.LiveTries);
      end;
      if again then
        last.Added := Now;
    end;
  finally
    Unlock;
  end;
  for i := 0 to High(dups) do
    Remove(dups[i]);
  if again then
    Retry(last.Id)
  else if Length(dups) > 0 then
    Changed;
end;

function TJobMgr.ClaimLive(J: TJob; const Key: string; out Other: TJob): Boolean;
var
  i: Integer;
begin
  Result := True;
  Other := nil;
  Lock;
  try
    for i := 0 to Jobs.Count - 1 do
      if (Job(i) <> J) and (Job(i).Kind = jkLive) and (Job(i).LiveKey = Key) and
        (Job(i).State in [jsRunning, jsWaiting, jsProcessing, jsUploading]) then
      begin
        Other := Job(i);
        Exit(False);
      end;
    J.LiveKey := Key;
  finally
    Unlock;
  end;
end;

function PrunedFile: string;
begin
  Result := DataDir + 'queue-pruned.txt';
end;

{ bỏ khỏi Hàng đợi việc đã kết thúc không thành (lỗi / dừng / bỏ qua) quá Days ngày, không còn hẹn tự thử lại.
  Video lỗi bị bỏ: ghi khoá vào queue-pruned.txt (giữ 60 ngày) để kênh theo dõi không tự thêm lại. }
function TJobMgr.PruneOld(Days: Integer): Integer;
var
  i: Integer;
  ids: array of Integer;
  j: TJob;
  keys: TStringList;
  cutDay, e: string;
begin
  Result := 0;
  if Days <= 0 then
    Exit;
  ids := nil;
  keys := TStringList.Create;
  try
    Lock;
    try
      if (FPruned.Count = 0) and FileExists(PrunedFile) then
      try
        FPruned.LoadFromFile(PrunedFile);
      except
        FPruned.Clear;
      end;
      for i := 0 to Jobs.Count - 1 do
      begin
        j := Job(i);
        if (j.State in [jsFailed, jsStopped, jsSkipped]) and (j.Finished > 0) and (j.Finished < Now - Days) and
          (j.AutoRetryAt = 0) and ((j.Thread = nil) or j.Thread.Finished) then
        begin
          ids := Concat(ids, [j.Id]);
          if (j.State = jsFailed) and (j.Kind in [jkVideo]) and (j.Url <> '') then
            keys.Add(VideoKey(j.Url) + #9 + FormatDateTime('yyyy-mm-dd', Now));
        end;
      end;
      if keys.Count > 0 then
      begin
        // giữ 60 ngày gần nhất
        cutDay := FormatDateTime('yyyy-mm-dd', Now - 60);
        for i := FPruned.Count - 1 downto 0 do
          if Copy(FPruned[i], Pos(#9, FPruned[i]) + 1, 10) < cutDay then
            FPruned.Delete(i);
        FPruned.AddStrings(keys);
        SaveLinesSafe(FPruned, PrunedFile, e);
      end;
    finally
      Unlock;
    end;
  finally
    keys.Free;
  end;
  for i := 0 to High(ids) do
    if Remove(ids[i]) then
      Inc(Result);
  if Result > 0 then
    Changed;
end;

function TJobMgr.WasPruned(const AUrl: string): Boolean;
var
  i: Integer;
  k: string;
begin
  Result := False;
  k := VideoKey(AUrl) + #9;
  Lock;
  try
    for i := 0 to FPruned.Count - 1 do
      if StartsStr(k, FPruned[i]) then
        Exit(True);
  finally
    Unlock;
  end;
end;

{ xin một lượt Tự dọn ổ đĩa ngay – tối đa mỗi 30 phút (dọn không được gì thì không dọn dồn) }
procedure TJobMgr.RequestClean;
begin
  if (CleanReqAt <> 0) and (GetTickCount64 - CleanReqAt < 30 * 60000) then
    Exit;
  CleanReqAt := GetTickCount64;
  CleanReq := True;
end;

function TJobMgr.HasUrl(const AUrl: string; CountStopped, CountFailed: Boolean): Boolean;
var
  i: Integer;
  k: string;
begin
  Result := False;
  Lock;
  try
    k := VideoKey(AUrl);   // cùng video dù khác dạng link (youtu.be ↔ watch?v=, fxtwitter ↔ x.com…)
    for i := 0 to Jobs.Count - 1 do
      if (SameText(Job(i).Url, AUrl) or (VideoKey(Job(i).Url) = k)) and ((CountFailed or (Job(i).State <> jsFailed)) and (CountStopped or (Job(i).State <> jsStopped))) then
        Exit(True);
  finally
    Unlock;
  end;
end;

function TJobMgr.CountState(States: array of TJobState): Integer;
var
  i: Integer;
  s: TJobState;
begin
  Result := 0;
  Lock;
  try
    for i := 0 to Jobs.Count - 1 do
      for s in States do
        if Job(i).State = s then
          Inc(Result);
  finally
    Unlock;
  end;
end;

function TJobMgr.CountLive: Integer;
var
  i: Integer;
begin
  Result := 0;
  Lock;
  try
    for i := 0 to Jobs.Count - 1 do
      if (Job(i).Kind = jkLive) and (Job(i).State in [jsRunning, jsWaiting]) then
        Inc(Result);
  finally
    Unlock;
  end;
end;

{ lý do chờ của việc (gọi trong khoá); đổi thì báo giao diện vẽ lại }
procedure SetWhyRaw(J: TJob; const W: string; var Changed_: Boolean);
begin
  if J.WaitWhy <> W then
  begin
    J.WaitWhy := W;
    Changed_ := True;
  end;
end;

procedure TJobMgr.Tick;
var
  i, vod, live: Integer;
  j: TJob;
  fb: Int64;
  p: TPlatform;
  site: array[TPlatform] of Integer;
  autoWait: array[TPlatform] of Boolean;
  pass, started: Integer;
  fromSite, whyChanged: Boolean;

  procedure SetWhy(J: TJob; const W: string);
  begin
    SetWhyRaw(J, W, whyChanged);
  end;

begin
  started := 0;
  whyChanged := False;
  if FShutdown then
    Exit;
  if not ThumbsCleaned then
    ThumbDir;
  // ổ sắp đầy: không bắt đầu việc mới (ghi tới hết ổ làm hỏng file đang ghi)
  DiskLow := DiskIsLow(fb);
  if DiskLow and not FDiskWarned and (CountState([jsQueued]) > 0) then
  begin
    FDiskWarned := True;
    RequestClean;
    Event(Format(_('Ổ lưu chỉ còn trống %s (mức giữ trống: %s) – tạm không bắt đầu việc mới. Dọn bớt ổ, đổi thư mục lưu hoặc hạ mức ở Cài đặt › Tải xuống.'),
      [HumanBytes(fb), HumanBytes(Int64(Store.Settings.MinFreeMB) * 1024 * 1024)]));
  end;
  if not DiskLow then
    FDiskWarned := False;
  // việc tải xong tự rời Hàng đợi sau ARCHIVE_DELAY giây (đã ghi ở thẻ Lịch sử) – để kịp thấy dấu ✓, kịp báo Telegram
  if Store.Settings.AutoArchive then
    ArchiveDone(ARCHIVE_DELAY);
  AutoRetry;
  // việc lỗi / đã dừng / bỏ qua để quá QUEUE_KEEP_DAYS ngày tự rời Hàng đợi (Lịch sử vẫn giữ) – mỗi giờ xét một lần
  if (FPruneAt = 0) or (GetTickCount64 - FPruneAt > 3600000) then
  begin
    FPruneAt := GetTickCount64;
    PruneOld(QUEUE_KEEP_DAYS);
  end;
  Lock;
  try
    vod := 0;
    live := 0;
    for p := Low(TPlatform) to High(TPlatform) do
      site[p] := 0;
    for i := 0 to Jobs.Count - 1 do
    begin
      j := Job(i);
      if j.State in [jsRunning, jsWaiting, jsProcessing, jsUploading] then
        if j.Kind = jkLive then
          Inc(live)
        else
        begin
          Inc(vod);
          if (j.State = jsRunning) and (j.Kind in [jkVideo, jkPlaylist]) then
            Inc(site[j.Platform]);
        end;
    end;
    // 3 lượt: việc "Tải ngay" (vượt giới hạn tải cùng lúc), rồi video thuộc diện theo dõi (do theo dõi kênh tự thêm),
    // rồi việc người dùng thêm tay. Video theo dõi đang chờ suất của một nền tảng → việc thêm tay cùng nền tảng nhường suất đó.
    for p := Low(TPlatform) to High(TPlatform) do
      autoWait[p] := False;
    for pass := 0 to 2 do
    for i := 0 to Jobs.Count - 1 do
    begin
      j := Job(i);
      // ổ sắp đầy: không bắt đầu việc ghi ra ổ (tải / ghi live / xử lý) – việc đăng thì vẫn chạy (có thể còn giải phóng chỗ)
      if (j.State <> jsQueued) or (j.Thread <> nil) then
        Continue;
      // mỗi việc chỉ xét ở đúng lượt của nó (0 Tải ngay · 1 theo dõi kênh · 2 thêm tay) – lý do chờ ghi một lần, không nhấp nháy
      if pass <> IfThen(j.Priority, 0, IfThen(j.Auto, 1, 2)) then
        Continue;
      if DiskLow and (j.Kind <> jkUpload) then
      begin
        SetWhy(j, _('ổ lưu sắp đầy'));
        Continue;
      end;
      // giãn cách / giới hạn theo nền tảng chỉ áp cho việc gọi tới nền tảng nguồn (tải video / danh sách)
      fromSite := j.Kind in [jkVideo, jkPlaylist];
      if fromSite and PoliteBlockedNow(PlatformKeys[j.Platform]) then
        SetWhy(j, Format(_('%s yêu cầu tạm nghỉ (gọi quá dày)'), [_(PlatformNames[j.Platform])]))
      else
        SetWhy(j, '');
      if pass = 0 then
      begin
        if not j.Priority then
          Continue;
        // không chờ lượt, nhưng nền tảng đang yêu cầu nghỉ (429 / captcha) thì vẫn chờ
        if fromSite and PoliteBlockedNow(PlatformKeys[j.Platform]) then
          Continue;
        if j.Kind = jkLive then
          Inc(live)
        else
        begin
          if fromSite then
          begin
            FNextStart[j.Platform] := IncMilliSecond(Now, 2000 + Random(3000));
            Inc(site[j.Platform]);
          end;
          Inc(vod);
        end;
      end
      else if j.Priority or (j.Auto <> (pass = 1)) then
        Continue
      // live ưu tiên: không chờ video thường (live không xem lại được)
      else if (j.Kind = jkLive) and (live < Store.Settings.MaxLive) then
        Inc(live)
      else if (j.Kind = jkLive) then
      begin
        SetWhy(j, Format(_('đủ %d live đang ghi cùng lúc'), [Store.Settings.MaxLive]));
        Continue;
      end
      else if (vod < Store.Settings.MaxParallel) then
      begin
        // lịch sự với nền tảng: tối đa N việc / nền tảng, bắt đầu so le 2–5 giây, nền tảng đang báo gọi quá dày thì chờ
        if fromSite and (((pass = 2) and autoWait[j.Platform]) or
          ((Store.Settings.MaxPerSite > 0) and (site[j.Platform] >= Store.Settings.MaxPerSite)) or
          (Now < FNextStart[j.Platform]) or PoliteBlockedNow(PlatformKeys[j.Platform])) then
        begin
          if pass = 1 then
            autoWait[j.Platform] := True;
          if (j.WaitWhy = '') and (pass = 2) and autoWait[j.Platform] then
            SetWhy(j, _('nhường lượt cho video theo dõi kênh'))
          else if (j.WaitWhy = '') and (Store.Settings.MaxPerSite > 0) and (site[j.Platform] >= Store.Settings.MaxPerSite) then
            SetWhy(j, Format(_('chờ lượt %s (tối đa %d việc / nền tảng)'), [_(PlatformNames[j.Platform]), Store.Settings.MaxPerSite]));
          Continue;
        end;
        if fromSite then
        begin
          FNextStart[j.Platform] := IncMilliSecond(Now, 2000 + Random(3000));
          Inc(site[j.Platform]);
        end;
        Inc(vod);
      end
      else
      begin
        SetWhy(j, Format(_('chờ suất tải (%d việc đang chạy)'), [vod]));
        Continue;
      end;
      j.WaitWhy := '';
      j.State := jsRunning;
      j.Started := Now;
      j.Thread := TJobThread.Create(j);
      Inc(started);
    end;
  finally
    Unlock;
  end;
  // chỉ báo giao diện vẽ lại khi có việc bắt đầu (Tick chạy mỗi giây – trước đây Hàng đợi dựng lại liên tục dù không đổi gì)
  if (started > 0) or whyChanged then
    Changed;
end;

procedure TJobMgr.Stop(AId: Integer);
var
  j: TJob;
  ch: string;
  c: TChannel;
begin
  ch := '';
  Lock;
  try
    j := ById(AId);
    if j = nil then
      Exit;
    if (j.Kind = jkLive) and (j.ChannelId <> '') and not j.Finished_ and not j.CutReq then
      ch := j.ChannelId;
    j.StopReq := True;
    if (j.Kind in [jkProcess, jkUpload]) or (j.State in [jsProcessing, jsUploading]) then
      j.AbortReq := True;
    if j.State = jsQueued then
    begin
      j.State := jsStopped;
      j.Finished := Now;   // để tự rời Hàng đợi sau QUEUE_KEEP_DAYS (PruneOld)
    end;
  finally
    Unlock;
  end;
  // khóa Store sau khi đã nhả JobMgr (thứ tự khóa Store → JobMgr)
  if ch <> '' then
  begin
    Store.Lock;
    try
      c := Store.ChannelById(ch);
      if c <> nil then
      begin
        c.LiveHold := True;
        c.StatusText := _('Tạm hoãn ghi live – bạn đã dừng phiên này');
      end;
    finally
      Store.Unlock;
    end;
    Store.Save;
  end;
  Changed;
end;

function TJobMgr.Cut(AId: Integer): Boolean;
var
  j: TJob;
begin
  Lock;
  try
    j := ById(AId);
    Result := (j <> nil) and (j.Kind = jkLive) and (j.State in [jsRunning, jsWaiting]) and not j.StopReq;
    if Result then
    begin
      j.CutReq := True;
      j.StopReq := True;
    end;
  finally
    Unlock;
  end;
  Changed;
end;

{ tự thử lại việc tải lỗi do sự cố tạm thời: chờ 1 → 2 → 4 → 8… phút (tối đa 30), tối đa Settings.RetryMax lần;
  lỗi do video / quyền / nền tảng chặn không thử lại (IsRetryableErr) }
procedure TJobMgr.AutoRetry;
var
  i, n, mx: Integer;
  j: TJob;
  ids, tries: array of Integer;
  msg: string;
  blockEnd: TDateTime;
  noted: Boolean;
begin
  noted := False;
  mx := Store.Settings.RetryMax;
  if mx <= 0 then
    Exit;
  ids := nil;
  tries := nil;
  Lock;
  try
    for i := 0 to Jobs.Count - 1 do
    begin
      j := Job(i);
      if (j.State <> jsFailed) or not (j.Kind in [jkVideo, jkPlaylist]) or j.StopReq or (j.Finished <= 0) or
        ((j.Thread <> nil) and not j.Thread.Finished) then
        Continue;
      if j.AutoRetryAt = 0 then
      begin
        if (j.AutoTries < mx) and IsRetryableErr(j.Error) then
        begin
          j.AutoRetryAt := IncMinute(j.Finished, Min(30, 1 shl Min(j.AutoTries, 5)));
          noted := True;
        end
        else if (j.AutoTries < mx) and IsRateLimitText(j.Error) then
        begin
          // nền tảng báo gọi quá dày: thử lại SAU khi hết nghỉ (+ 2–6 phút rải) – không để video theo dõi kênh lỗi vĩnh viễn
          j.AutoRetryAt := IncMinute(j.Finished, Max(10, 5 shl Min(j.AutoTries, 3)));
          if PoliteBlocked(PlatformKeys[j.Platform], blockEnd) and (blockEnd > j.AutoRetryAt) then
            j.AutoRetryAt := blockEnd;
          j.AutoRetryAt := IncSecond(j.AutoRetryAt, 120 + Random(240));
          noted := True;
        end;
      end
      else if Now >= j.AutoRetryAt then
      begin
        ids := Concat(ids, [j.Id]);
        tries := Concat(tries, [j.AutoTries + 1]);
      end;
    end;
  finally
    Unlock;
  end;
  if noted then
    Changed;   // dòng "tự thử lại lúc …" hiện ngay
  for i := 0 to High(ids) do
  begin
    Retry(ids[i]);
    Lock;
    try
      j := ById(ids[i]);
      if j = nil then
        Continue;
      j.AutoTries := tries[i];
      n := tries[i];
      msg := Format(_('Tự thử lại lần %d/%d: %s'), [n, mx, IfThen(j.Title <> '', j.Title, j.Url)]);
    finally
      Unlock;
    end;
    Event(msg);
  end;
end;

{ "· tự thử lại lúc 14:05 (lần 2/3)" sau dòng lỗi; '' nếu không hẹn }
function RetryNote(J: TJob): string;
begin
  Result := '';
  if (J.State = jsFailed) and (J.AutoRetryAt > 0) then
    Result := ' · ' + Format(_('tự thử lại lúc %s (lần %d/%d)'), [FormatDateTime('hh:nn', J.AutoRetryAt), J.AutoTries + 1,
      Store.Settings.RetryMax]);
end;

procedure TJobMgr.Retry(AId: Integer);
var
  j: TJob;
begin
  Lock;
  try
    j := ById(AId);
    if (j = nil) or not j.Finished_ or ((j.Thread <> nil) and not j.Thread.Finished) then
      Exit;
    if j.Thread <> nil then
    begin
      j.Thread.WaitFor;
      FreeAndNil(j.Thread);
    end;
    j.State := jsQueued;
    j.StopReq := False;
    j.AbortReq := False;
    j.CutReq := False;
    j.Priority := False;
    j.Finished := 0;
    j.Error := '';
    j.Msg := '';
    j.Pct := -1;
    j.Bytes := 0;
    j.Files.Clear;
    j.AutoTries := 0;   // thử lại tay → đếm lại từ đầu (lần tự thử lại khôi phục số đếm sau khi gọi)
    j.AutoRetryAt := 0;
    j.ForceNow := j.HoldAt > 0;
    j.HoldAt := 0;
  finally
    Unlock;
  end;
  Changed;
end;

function TJobMgr.Prioritize(AId: Integer): Boolean;
var
  j: TJob;
  st: TJobState;
begin
  Result := False;
  Lock;
  try
    j := ById(AId);
    if j = nil then
      Exit;
    st := j.State;
  finally
    Unlock;
  end;
  if st in [jsStopped, jsFailed, jsSkipped] then
    Retry(AId)
  else if st <> jsQueued then
    Exit;
  Lock;
  try
    j := ById(AId);
    Result := (j <> nil) and (j.State = jsQueued);
    if Result then
      j.Priority := True;
  finally
    Unlock;
  end;
  if Result then
    Tick;
end;

function TJobMgr.ArchiveDone(DelaySec: Integer): Integer;
var
  i: Integer;
  ids: array of Integer;
  j: TJob;
begin
  Result := 0;
  ids := nil;
  Lock;
  try
    for i := 0 to Jobs.Count - 1 do
    begin
      j := Job(i);
      if (j.State = jsDone) and (j.Finished > 0) and (SecondsBetween(Now, j.Finished) >= DelaySec) and
        ((j.Thread = nil) or j.Thread.Finished) then
        ids := Concat(ids, [j.Id]);
    end;
  finally
    Unlock;
  end;
  for i := 0 to High(ids) do
    if Remove(ids[i]) then
      Inc(Result);
end;

function TJobMgr.Remove(AId: Integer): Boolean;
var
  j: TJob;
begin
  Result := False;
  Lock;
  try
    j := ById(AId);
    if (j = nil) or not j.Finished_ or ((j.Thread <> nil) and not j.Thread.Finished) then
      Exit;
    if j.Thread <> nil then
    begin
      j.Thread.WaitFor;
      FreeAndNil(j.Thread);
    end;
    Jobs.Remove(j);
    Result := True;
  finally
    Unlock;
  end;
  Changed;
end;

function TJobMgr.PauseAll: Integer;
var
  i: Integer;
begin
  Result := 0;
  Lock;
  try
    for i := 0 to Jobs.Count - 1 do
      if not Job(i).Finished_ then
      begin
        Job(i).StopReq := True;
        if Job(i).State = jsQueued then
        begin
          Job(i).State := jsStopped;
          Job(i).Finished := Now;   // để tự rời Hàng đợi sau QUEUE_KEEP_DAYS (PruneOld)
        end;
        Inc(Result);
      end;
  finally
    Unlock;
  end;
  Changed;
end;

function TJobMgr.ResumeAll: Integer;
var
  i: Integer;
  ids: array of Integer;
begin
  ids := nil;
  Lock;
  try
    for i := 0 to Jobs.Count - 1 do
      if Job(i).State in [jsStopped, jsFailed] then
      begin
        SetLength(ids, Length(ids) + 1);
        ids[High(ids)] := Job(i).Id;
      end;
  finally
    Unlock;
  end;
  for i := 0 to High(ids) do
    Retry(ids[i]);
  Result := Length(ids);
  Tick;
end;

procedure TJobMgr.ClearFinished;
var
  i: Integer;
  j: TJob;
begin
  Lock;
  try
    for i := Jobs.Count - 1 downto 0 do
    begin
      j := Job(i);
      if j.Finished_ and ((j.Thread = nil) or j.Thread.Finished) then
      begin
        if j.Thread <> nil then
        begin
          j.Thread.WaitFor;
          FreeAndNil(j.Thread);
        end;
        Jobs.Delete(i);
      end;
    end;
  finally
    Unlock;
  end;
  Changed;
end;

function TJobMgr.StopAll(WaitMs: Integer): Boolean;
var
  i: Integer;
  t: QWord;
  busy: Boolean;
begin
  FShutdown := True;
  Lock;
  try
    for i := 0 to Jobs.Count - 1 do
    begin
      Job(i).StopReq := True;
      if Job(i).State = jsQueued then
      begin
        Job(i).State := jsStopped;
        Job(i).Finished := Now;   // để tự rời Hàng đợi sau QUEUE_KEEP_DAYS (PruneOld)
      end;
    end;
  finally
    Unlock;
  end;
  t := GetTickCount64;
  repeat
    busy := False;
    Lock;
    try
      for i := 0 to Jobs.Count - 1 do
        if (Job(i).Thread <> nil) and not Job(i).Thread.Finished then
          busy := True;
    finally
      Unlock;
    end;
    if busy then
    begin
      CheckSynchronize(50);
      Sleep(50);
    end;
  until (not busy) or (GetTickCount64 - t > QWord(WaitMs));
  Result := True;
  Lock;
  try
    for i := 0 to Jobs.Count - 1 do
      if Job(i).Thread <> nil then
        if Job(i).Thread.Finished then
          FreeAndNil(Job(i).Thread)
        else
          Result := False;
  finally
    Unlock;
  end;
end;

function TJobMgr.RecoverOrphans: Integer;
var
  work, dst: string;
  d, f: TSearchRec;
begin
  Result := 0;
  work := IncludeTrailingPathDelimiter(Store.Settings.OutputDir) + '.tva-work' + PathDelim;
  if not DirectoryExists(work) then
    Exit;
  dst := IncludeTrailingPathDelimiter(Store.Settings.OutputDir) + _('_Chưa xử lý') + PathDelim;
  if FindFirst(work + '*', faDirectory, d) = 0 then
  try
    repeat
      if (d.Name = '.') or (d.Name = '..') or ((d.Attr and faDirectory) = 0) then
        Continue;
      if FindFirst(work + d.Name + PathDelim + '*', faAnyFile, f) = 0 then
      try
        repeat
          if ((f.Attr and faDirectory) <> 0) or (f.Size = 0) then
            Continue;
          ForceDirectories(dst);
          if RenameFile(work + d.Name + PathDelim + f.Name, dst + f.Name) then
            Inc(Result);
        until FindNext(f) <> 0;
      finally
        FindClose(f);
      end;
      RemoveDir(work + d.Name);
    until FindNext(d) <> 0;
  finally
    FindClose(d);
  end;
  RemoveDir(ExcludeTrailingPathDelimiter(work));
  if Result > 0 then
    Event(Format(_('Khôi phục %d file ghi dở từ lần chạy trước → thư mục "%s".'), [Result, _('_Chưa xử lý')]));
end;

{ TJobThread }

constructor TJobThread.Create(AJob: TJob);
begin
  FJob := AJob;
  FPending := TStringList.Create;
  FreeOnTerminate := False;
  inherited Create(False);
end;

destructor TJobThread.Destroy;
begin
  FPending.Free;
  FRule.Free;
  inherited Destroy;
end;

procedure SetPost(J: TJob; const T, D, Tg: string);
begin
  JobMgr.Lock;
  try
    J.PostTitle := T;
    J.PostDesc := D;
    J.PostTags := Tg;
  finally
    JobMgr.Unlock;
  end;
  JobMgr.Changed;
end;

procedure SetMsg(J: TJob; const M: string);
begin
  JobMgr.Lock;
  try
    J.Msg := M;
  finally
    JobMgr.Unlock;
  end;
  JobMgr.Changed;
end;

procedure SetState(J: TJob; S: TJobState; const Err: string = '');
begin
  JobMgr.Lock;
  try
    J.State := S;
    if Err <> '' then
      J.Error := Err;
    if S in [jsDone, jsFailed, jsStopped, jsSkipped] then
      J.Finished := Now;
  finally
    JobMgr.Unlock;
  end;
  JobMgr.Changed;
end;

function NumOr(const S: string; Def: Double): Double;
begin
  if (S = '') or (S = 'NA') or (S = 'None') then
    Result := Def
  else
    Result := StrToFloatDef(S, Def, DefaultFormatSettings);
end;

{ kiểm tra ổ lưu mỗi 10 giây; sắp đầy → dừng an toàn (file đã ghi vẫn được xử lý / giữ lại) }
function TJobThread.DiskStop: Boolean;
var
  fb: Int64;
begin
  Result := False;
  if GetTickCount64 - FDiskCheck < 10000 then
    Exit;
  FDiskCheck := GetTickCount64;
  if not DiskIsLow(fb) then
    Exit;
  Result := True;
  JobMgr.Lock;
  try
    FJob.StopReq := True;
    FJob.Error := Format(_('Ổ lưu chỉ còn trống %s (mức giữ trống: %s) – đã dừng để không hỏng file.'),
      [HumanBytes(fb), HumanBytes(Int64(Store.Settings.MinFreeMB) * 1024 * 1024)]);
  finally
    JobMgr.Unlock;
  end;
  JobMgr.Event(FJob.Title + ': ' + FJob.Error);
end;

procedure TJobThread.SetThumb(const Url: string);
var
  go: Boolean;
begin
  if not StartsText('http', Url) then
    Exit;
  JobMgr.Lock;
  try
    go := FJob.ThumbUrl = '';
    if go then
      FJob.ThumbUrl := Url;
  finally
    JobMgr.Unlock;
  end;
  if go then
    TThumbThread.Create(FJob.Id, Url);
end;

function StrOrEmpty(O: TJSONObject; const K, Def: string): string;
var
  d: TJSONData;
begin
  d := O.Find(K);
  if (d = nil) or (d.JSONType <> jtString) or (d.AsString = 'NA') then
    Result := Def
  else
    Result := d.AsString;
end;

procedure TJobThread.OnLine(const S: string);
var
  f: TStringArray;
  tot: Double;
  j: TJob;
  pre: TJSONData;
  po: TJSONObject;
begin
  j := FJob;
  // nền tảng báo gọi quá dày (HTTP 429 / captcha) → cả app tạm nghỉ với nền tảng này
  // chỉ dòng lỗi CUỐI của yt-dlp ("ERROR: …") – dòng "Retrying fragment… 429" (yt-dlp tự thử lại mảnh) hay tên file / tiêu đề
  // có chữ "captcha" không được làm cả nền tảng nghỉ (lỡ live kênh khác)
  if StartsStr('ERROR', S) and IsRateLimitText(S) then
    PoliteBackoff(PlatformKeys[j.Platform]);
  if StartsStr(PROG_TAG, S) then
  begin
    // status|downloaded|total|estimate|speed|eta|elapsed
    f := Copy(S, Length(PROG_TAG) + 1, MaxInt).Split(['|']);
    if Length(f) < 7 then
      Exit;
    JobMgr.Lock;
    try
      if j.Kind <> jkLive then   // live: đo dung lượng file trên đĩa (RecordPart)
        j.Bytes := Round(NumOr(f[1], 0));
      tot := NumOr(f[2], NumOr(f[3], 0));
      j.Total := Round(tot);
      j.Speed := NumOr(f[4], 0);
      j.Eta := Round(NumOr(f[5], -1));
      if (tot > 0) and (j.Kind <> jkLive) then
        j.Pct := Min(100, j.Bytes * 100 / tot)
      else
        j.Pct := -1;
    finally
      JobMgr.Unlock;
    end;
    JobMgr.Changed;
    Exit;
  end;
  if StartsStr(PRE_TAG, S) or (StartsStr(FILE_TAG, S) and (j.Kind = jkLive)) then
  begin
    // ảnh bìa + kênh + tiêu đề trước khi tải → hiện ngay ở hàng đợi
    try
      pre := JsonParse(Copy(S, Pos(']', S) + 1, MaxInt));
    except
      pre := nil;
    end;
    if pre is TJSONObject then
    begin
      po := TJSONObject(pre);
      JobMgr.Lock;
      try
        if j.ChannelUrl = '' then
          j.ChannelUrl := StrOrEmpty(po, 'channel_url', StrOrEmpty(po, 'uploader_url', ''));
        if j.ChannelName = '' then
          j.ChannelName := StrOrEmpty(po, 'channel', StrOrEmpty(po, 'uploader', ''));
        if (j.Kind = jkVideo) and (StrOrEmpty(po, 'title', '') <> '') then
          j.Title := StrOrEmpty(po, 'title', '');
        // TikTok chỉ đưa nhạc nền cho video này (VD video gắn giỏ hàng TikTok Shop khi chưa đăng nhập – link video để trống)
        // kiểm thử (TVA_TEST_MEDIA_HOST): file nhạc ở máy chủ giả (Generic) đóng vai TikTok chỉ đưa nhạc nền
        if (j.Kind = jkVideo) and (j.Opts.Quality <> qAudio) and (SameText(StrOrEmpty(po, 'extractor_key', ''), 'TikTok') or
          (GetEnvironmentVariable('TVA_TEST_MEDIA_HOST') <> '') and (j.MediaUrl <> '')) and
          (StrOrEmpty(po, 'vcodec', '') = 'none') then
          FTikAudioOnly := True;
      finally
        JobMgr.Unlock;
      end;
      SetThumb(StrOrEmpty(po, 'thumbnail', ''));
    end;
    pre.Free;
    if StartsStr(PRE_TAG, S) then
      FPreJson := Copy(S, Pos(']', S) + 1, MaxInt);
    if FTikAudioOnly and (FProc <> nil) then
      FProc.Stop(3000);   // ngoài khoá: không tải nhạc thay cho video (khỏi ghi Lịch sử rồi lại xoá)
    if StartsStr(PRE_TAG, S) then
    begin
      JobMgr.Changed;
      Exit;
    end;
  end;
  if StartsStr(FILE_TAG, S) then
  begin
    if j.Kind = jkLive then
      FLiveMeta := Copy(S, Length(FILE_TAG) + 1, MaxInt)
    else
      FPending.Add(Copy(S, Length(FILE_TAG) + 1, MaxInt));
    Exit;
  end;
  JobMgr.Lock;
  try
    j.Log.Add(S);
    while j.Log.Count > 200 do
      j.Log.Delete(0);
    if StartsStr('ERROR', S) then
      j.Error := S;
    // "[download] Downloading item 3 of 120"
    if Pos('Downloading item ', S) > 0 then
    begin
      f := S.Split([' ']);
      if Length(f) >= 6 then
      begin
        j.Count := StrToIntDef(f[High(f)], j.Count);
        j.Msg := Format(_('Video %s / %s'), [f[High(f) - 2], f[High(f)]]);
      end;
    end;
    if (Pos('[download] Destination:', S) > 0) and (j.Kind = jkLive) then
      FLiveFile := Trim(Copy(S, Pos(':', S) + 1, MaxInt));
  finally
    JobMgr.Unlock;
  end;
  JobMgr.Changed;
end;

function TJobThread.UpAbort: Boolean;
begin
  Result := FJob.AbortReq or JobMgr.Shutdown;
end;

{ tải một file lên YouTube (nếu quy tắc bật) và mọi đích khác của quy tắc (Vimeo, Dailymotion, PeerTube, Telegram).
  True = mọi nơi đều xong. Xóa file (DelAfter) chỉ khi tất cả thành công. Links: mỗi dòng "Tên|link". }
function TJobThread.UploadAll(const F, Title, Desc, Tags: string; DelAfter: Boolean; out YtUrl, Links, Errs: string;
  out Deleted: Boolean; out RetryDests: string): Boolean;
var
  vid, err, url, id, ln, w, failed, pt, fp, thumb: string;
  tho: TThumbOpts;
  coverJpg, coverTmp, ce: string;
  coverMs: Int64;
  coverDone: Boolean;
  lufs: Double;
  cpick: TThumbPick;
  acc: TUpAccount;
  n, ok, nDup: Integer;
  pubAt: TDateTime;
  quota, fpDone, chk: Boolean;
  side: string;
  upF, normTmp, normDir, enSrt: string;      // file thật gửi đi (bản chuẩn âm lượng nếu có) – F vẫn là file gốc
  pfInfo: TMediaInfo;
  pfDone: Boolean;
  dmDur: Double;
  dmu: TDmqUse;
  upOk: Boolean;
  rateAll: Boolean;   // mọi nơi bị hoãn đều là Dailymotion hết lượt (lý do riêng ở sự kiện ⏸)

  function DmDuration: Integer;   // đo một lần (Dailymotion tính cả tổng thời lượng trong 24 giờ)
  begin
    if dmDur < 0 then
    begin
      dmDur := FFDuration(upF);
      if dmDur < 0 then
        dmDur := 0;
    end;
    Result := Round(dmDur);
  end;

  procedure RateAt(T: TDateTime);
  begin
    FRateHold := True;
    if T > FRateAt then
      FRateAt := T;
  end;

  { Kiểm tra trước khi đăng: nơi đăng chắc chắn từ chối → bỏ qua (báo lý do, giữ file); chỉ nhắc khi là cảnh báo }
  function PfBlocked(const Kind, Extra: string): Boolean;
  var
    m: string;
    lv: Integer;
  begin
    Result := False;
    if not FRule.Preflight then
      Exit;
    if not pfDone then
    begin
      pfInfo := ProbeMedia(upF);
      pfDone := True;
    end;
    lv := PfCheck(pfInfo, Kind, Extra, m);
    if lv = PF_OK then
      Exit;
    if lv = PF_WARN then
    begin
      JobMgr.Event('ℹ ' + PfDestName(Kind) + ': ' + m);
      Exit;
    end;
    Result := True;
    w := _('Kiểm tra trước khi đăng:') + ' ' + m + ' – ' + _('không gửi.');
    Errs := Errs + IfThen(Errs <> '', LineEnding, '') + PfDestName(Kind) + ': ' + w;
    JobMgr.Event('⚠ ' + PfDestName(Kind) + ': ' + w);
  end;

  { trùng nội dung đã đăng lên Dest → bỏ qua nơi này, ghi lỗi rõ (giữ file, đăng lại được bằng "Vẫn đăng dù trùng nội dung") }
  function Dup(const Dest, DName: string): Boolean;
  var
    m: TFpMatch;
  begin
    Result := False;
    if not chk then
      Exit;
    if not fpDone then
    begin
      SetMsg(FJob, _('Kiểm tra trùng nội dung…'));
      fp := VideoFingerprint(F);
      fpDone := True;
    end;
    m := FpFindPosted(fp, Dest);
    if not m.Found then
      Exit;
    Result := True;
    Inc(nDup);
    w := Format(_('Trùng nội dung với “%s” đã đăng lúc %s'), [m.Title, m.Time]) + IfThen(m.Url <> '', ' (' + m.Url + ')', '') + ' – ' +
      _('không đăng lại. Muốn đăng vẫn được: Lịch sử › Tải lên / đăng › tích "Vẫn đăng dù trùng nội dung".');
    Errs := Errs + IfThen(Errs <> '', LineEnding, '') + DName + ': ' + w;
    JobMgr.Event('⚠ ' + DName + ': ' + w);
  end;

  procedure Posted(const Dest, PTitle, PUrl: string);
  begin
    if chk and (fp <> '') then
      FpRecordPosted(fp, Dest, PTitle, PUrl);
  end;

begin
  coverDone := False;
  coverMs := -1;
  coverJpg := '';
  coverTmp := '';
  fp := '';
  fpDone := False;
  FYtAt := '';
  FCoverKept := '';
  FYtAcc := '';
  FDeferred := '';
  chk := FRule.NoDupPost and not FJob.AllowDup;
  YtUrl := '';
  Links := '';
  Errs := '';
  RetryDests := '';
  failed := '';
  quota := False;
  FRateHold := False;
  FRateAt := 0;
  FRateWhy := '';
  rateAll := True;
  dmDur := -1;
  upF := F;
  normTmp := '';
  pfDone := False;
  pfInfo := Default(TMediaInfo);
  // chuẩn âm lượng một lần cho mọi nơi đăng (bản tạm; file gốc giữ nguyên)
  if FRule.Loudnorm and not UpAbort then
  begin
    SetMsg(FJob, _('Đo âm lượng…'));
    if PfMeasureLufs(F, lufs, @UpAbort) and PfNeedsNormalize(lufs) and not UpAbort then
    begin
      SetMsg(FJob, Format(_('Chuẩn âm lượng (%.1f → -14 LUFS)…'), [lufs]));
      // thư mục tạm riêng, GIỮ TÊN FILE GỐC – nơi lấy tên file (Drive / FTP, Telegram…) thấy đúng tên, không ghi đè nhau
      normDir := DataDir + 'up-norm-' + RandomToken(8) + PathDelim;
      ForceDirectories(normDir);
      normTmp := normDir + ChangeFileExt(ExtractFileName(F), '.mp4');
      if PfNormalize(F, normTmp, err, @UpAbort) then
      begin
        upF := normTmp;
        JobMgr.Event(Format(_('Đã chuẩn âm lượng %.1f → -14 LUFS: %s'), [lufs, ExtractFileName(F)]));
      end
      else
      begin
        JobMgr.Event('⚠ ' + _('Chuẩn âm lượng lỗi – đăng bản gốc: ') + err);
        RemoveDir(normDir);
        normTmp := '';
      end;
    end;
  end;
  Deleted := False;
  n := 0;
  ok := 0;
  nDup := 0;
  if FRule.Upload and (FRule.UploadAccount <> '') and not UpAbort and (Pos(',yt,', FJob.DoneDests) = 0) then
  begin
    Inc(n);
    if Dup('yt:' + FRule.UploadAccount, 'YouTube') then
      // trùng: không vào failed (hẹn đăng lại cũng vẫn trùng); ok < n nên file vẫn giữ
    else if PfBlocked('yt', '') then
      // nơi đăng sẽ từ chối: giữ file, không hẹn lại (sửa video rồi đăng lại từ Lịch sử)
    else
    begin
    SetMsg(FJob, 'YouTube: “' + CleanTitle(Title) + '”');
    UploadPct(0);
    pubAt := YtPublishAt(FRule.UploadSchedule, Now);
    if FSlot > IncMinute(Now, 15) then
      pubAt := FSlot;   // Lịch đăng: lên ngay ở Riêng tư, YouTube tự công khai đúng giờ
    if YtUpload(FRule.UploadAccount, upF, Title, Desc, Tags, FRule.UploadPrivacy, FRule.UploadPlaylist, pubAt, @UploadPct, vid, err, @UpAbort) then
    begin
      Inc(ok);
      YtUrl := 'https://youtu.be/' + vid;
      FYtAcc := FRule.UploadAccount;
      if pubAt > 0 then
        FYtAt := FormatDateTime('yyyy-mm-dd"T"hh":"nn":"ss', pubAt)
      else
        FYtAt := FormatDateTime('yyyy-mm-dd"T"hh":"nn":"ss', Now);
      Posted('yt:' + FRule.UploadAccount, CleanTitle(Title), YtUrl);
      if FRule.UploadSubs and (FSrt <> '') and FileExists(FSrt) then
      begin
        SetMsg(FJob, _('YouTube: tải phụ đề lên…'));
        if YtUploadCaption(FRule.UploadAccount, vid, FSrt, SrtLang(FSrt), err) then
          JobMgr.Event(Format(_('Đã tải phụ đề lên YouTube: “%s”'), [CleanTitle(Title)]))
        else
          JobMgr.Event('⚠ ' + _('Tải phụ đề lên YouTube lỗi: ') + err);   // video đã lên – không tính là lỗi đăng
        // song ngữ: thêm bản tiếng Anh dịch từ tiếng nói (nguồn đã là tiếng Anh thì thôi)
        if FRule.SubsEn and (LowerCase(SrtLang(FSrt)) <> 'en') then
        begin
          SetMsg(FJob, _('Dịch phụ đề sang tiếng Anh…'));
          enSrt := EnsureEnSrt(F, err);
          if (enSrt <> '') and YtUploadCaption(FRule.UploadAccount, vid, enSrt, 'en', err) then
            JobMgr.Event(Format(_('Đã thêm phụ đề tiếng Anh: “%s”'), [CleanTitle(Title)]))
          else
            JobMgr.Event('⚠ ' + _('Phụ đề tiếng Anh lỗi: ') + err);
        end;
      end;
      // ảnh bìa: đã chọn tay (Lịch sử / Thư viện › Ảnh bìa… → "<video>.thumb.jpg") dùng luôn; không có thì tự tạo theo quy tắc
      if FileExists(ThumbSidecar(F)) then
      begin
        SetMsg(FJob, _('YouTube: đặt ảnh bìa…'));
        if YtSetThumbnail(FRule.UploadAccount, vid, ThumbSidecar(F), err) then
        begin
          JobMgr.Event(Format(_('Đã đặt ảnh bìa đã chọn: “%s”'), [CleanTitle(Title)]));
          if FCoverKept = '' then
            FCoverKept := HistKeepCover(ThumbSidecar(F));
        end
        else
          JobMgr.Event('⚠ ' + _('Ảnh bìa tự động lỗi: ') + err);
      end
      else if FRule.AutoThumb then
      begin
        SetMsg(FJob, _('YouTube: tạo ảnh bìa…'));
        thumb := DataDir + 'yt-thumb-' + IntToStr(FJob.Id) + '.jpg';
        tho := ThumbOptsDefault;
        tho.Theme := FRule.ThumbTheme;
        tho.Layout := FRule.ThumbLayout;
        tho.Shape := FRule.ThumbShape;
        tho.Badge := FRule.ThumbBadge;
        if MakeAutoThumbEx(F, ThumbTextNow(Title), tho, thumb, err) and
          YtSetThumbnail(FRule.UploadAccount, vid, thumb, err) then
        begin
          JobMgr.Event(Format(_('Đã đặt ảnh bìa tự động: “%s”'), [CleanTitle(Title)]));
          if FCoverKept = '' then
            FCoverKept := HistKeepCover(thumb);
        end
        else
          JobMgr.Event('⚠ ' + _('Ảnh bìa tự động lỗi: ') + err);   // video đã lên – không tính là lỗi đăng
        DeleteFile(thumb);
      end;
      if FJob.Kind = jkUpload then
      begin
        JobMgr.Lock;
        FJob.DoneDests := FJob.DoneDests + ',yt,';
        JobMgr.Unlock;
      end;
      if pubAt > 0 then
        JobMgr.Event(Format(_('Đã tải lên YouTube: “%s” %s – Riêng tư, tự công khai lúc %s'),
          [CleanTitle(Title), YtUrl, FormatDateTime('hh:nn dd/mm', pubAt)]))
      else
        JobMgr.Event(Format(_('Đã tải lên YouTube: “%s” %s'), [CleanTitle(Title), YtUrl]));
      w := YtqWarning;   // gần hết / vượt số video ước tính mỗi ngày của dự án Google
      if w <> '' then
        JobMgr.Event('⚠ ' + w);
    end
    else
    begin
      Errs := Errs + IfThen(Errs <> '', LineEnding, '') + 'YouTube: ' + err;
      failed := failed + ',yt,';
      quota := YtUploadQuotaHit;   // hết hạn mức → QuotaHold báo & hẹn tự tải lên lại (không báo lỗi 2 lần)
      if not quota and IsUpRateErr(err) then
      begin
        RateAt(IncMinute(Now, UP_RATE_WAIT_MIN + Random(15)));   // đăng quá dày → QuotaHold hẹn đăng lại sau ~1 giờ
        rateAll := False;
      end
      else if not quota then
        JobMgr.Event(_('Tải lên YouTube lỗi: ') + err);
    end;
    end;
  end;
  for id in FRule.Dests.Split([',']) do
  begin
    if (Trim(id) = '') or UpAbort or (Pos(',' + Trim(id) + ',', FJob.DoneDests) > 0) then
      Continue;
    Inc(n);
    if not UpAccountById(Trim(id), acc) then
    begin
      Errs := Errs + IfThen(Errs <> '', LineEnding, '') + _('Tài khoản đăng đã bị gỡ – sửa lại quy tắc.');
      failed := failed + ',' + Trim(id) + ',';
      Continue;
    end;
    if FSlot > IncMinute(Now, 2) then
    begin
      // Lịch đăng: nơi khác chờ tới giờ (QueueDueUploads xếp việc đăng đúng lúc)
      FDeferred := FDeferred + ',' + Trim(id) + ',';
      Dec(n);
      Continue;
    end;
    if FpDestChecks(acc.Kind) and Dup('up:' + acc.Id, UpKindName(acc.Kind)) then
      Continue;   // trùng: không hẹn đăng lại, file vẫn giữ (ok < n)
    if FpDestChecks(acc.Kind) and PfBlocked(acc.Kind, acc.Extra) then
      Continue;   // nơi đăng sẽ từ chối (Kiểm tra trước khi đăng) – giữ file
    // Dailymotion: đã đủ số video / tổng thời lượng trong 24 giờ qua → không gửi (sẽ bị từ chối), hẹn đúng lúc đăng tiếp được
    if (acc.Kind = 'dailymotion') and not FJob.ForceNow then
    begin
      dmu := DmqUsage(acc, DmDuration);
      if dmu.FreeAt > 0 then
      begin
        Errs := Errs + IfThen(Errs <> '', LineEnding, '') + UpKindName(acc.Kind) + ': ' + DmqLimitErr(dmu);
        failed := failed + ',' + Trim(id) + ',';
        RateAt(dmu.FreeAt);
        FRateWhy := DmqWhy(dmu);
        Continue;
      end;
    end;
    pt := UpPostedTitle(acc.Kind, Title);
    // ảnh bìa cho nơi nhận ảnh (Vimeo, PeerTube, Facebook, Telegram) / mốc khung đẹp nhất (TikTok, Reels) – chuẩn bị một lần:
    // ảnh đã chọn tay (<video>.thumb.jpg) trước, không có thì tự tạo theo quy tắc khi bật Ảnh bìa tự động
    // phân tích khung đẹp nhất (nặng: ~20 lần ffmpeg + đo cả video) chỉ khi cần: nơi nhận mốc thời gian, hoặc phải tự dựng ảnh
    if (UpTakesCoverFile(acc.Kind) or UpTakesCoverTime(acc.Kind)) and (FileExists(ThumbSidecar(F)) or FRule.AutoThumb) then
    begin
      if not coverDone and (UpTakesCoverTime(acc.Kind) or not FileExists(ThumbSidecar(F))) then
      begin
        coverDone := True;
        SetMsg(FJob, _('Chuẩn bị ảnh bìa…'));
        if ThumbBestTime(F, cpick, ce) then
          coverMs := Round(cpick.At * 1000);
      end;
      if not UpTakesCoverFile(acc.Kind) or (coverJpg <> '') then
        // nơi chỉ nhận mốc thời gian / ảnh đã có
      else if FileExists(ThumbSidecar(F)) then
        coverJpg := ThumbSidecar(F)
      else if coverMs >= 0 then
      begin
        tho := ThumbOptsDefault;
        tho.Theme := FRule.ThumbTheme;
        tho.Layout := FRule.ThumbLayout;
        tho.Shape := FRule.ThumbShape;
        tho.Badge := FRule.ThumbBadge;
        coverTmp := DataDir + 'up-thumb-' + IntToStr(FJob.Id) + '.jpg';
        if ThumbRenderEx(F, cpick.At, ThumbTextNow(Title), tho,
          coverTmp, ce) then
          coverJpg := coverTmp
        else
          JobMgr.Event('⚠ ' + _('Ảnh bìa tự động lỗi: ') + ce);
      end;
    end;
    SetMsg(FJob, UpKindName(acc.Kind) + ': ' + IfThen(pt <> '', '“' + pt + '”', ExtractFileName(F)));
    UploadPct(0);
    if acc.Kind = 'dailymotion' then
      DmqReserve(acc.Id, DmDuration);   // việc đăng song song cùng tài khoản thấy lượt này đang dùng
    try
      upOk := UpUpload(acc, upF, Title, Desc, Tags, FRule.UploadPrivacy, @UploadPct, @UpAbort, url, err,
        IfThen(UpTakesCoverFile(acc.Kind), coverJpg, ''), IfThen(UpTakesCoverTime(acc.Kind), coverMs, -1));
    finally
      if acc.Kind = 'dailymotion' then
        DmqRelease(acc.Id, DmDuration);
    end;
    if upOk then
    begin
      Inc(ok);
      if acc.Kind = 'dailymotion' then
        DmqLog(acc.Id, DmDuration);   // đếm lượt cho giới hạn 24 giờ
      if UpCoverNote <> '' then   // video đã lên – ảnh bìa lỗi chỉ báo
        JobMgr.Event('⚠ ' + _('Ảnh bìa tự động lỗi: ') + UpCoverNote)
      else if (FCoverKept = '') and UpTakesCoverFile(acc.Kind) and (coverJpg <> '') then
        FCoverKept := HistKeepCover(coverJpg);
      if FJob.Kind = jkUpload then
      begin
        JobMgr.Lock;
        FJob.DoneDests := FJob.DoneDests + ',' + Trim(id) + ',';
        JobMgr.Unlock;
      end;
      Links := Links + IfThen(Links <> '', #10, '') + UpKindName(acc.Kind) + '|' + url;
      if FpDestChecks(acc.Kind) then
        Posted('up:' + acc.Id, pt, url);
      if pt <> '' then
        JobMgr.Event(Format(_('Đã đăng lên %s: “%s” %s'), [UpKindName(acc.Kind), pt, url]))
      else
        JobMgr.Event(Format(_('Đã đăng lên %s: %s'), [UpKindName(acc.Kind), url]));
    end
    else
    begin
      Errs := Errs + IfThen(Errs <> '', LineEnding, '') + UpKindName(acc.Kind) + ': ' + err;
      failed := failed + ',' + Trim(id) + ',';
      if (acc.Kind = 'dailymotion') and IsUpRateErr(err) then
      begin
        // Dailymotion chặn (có thể đã đăng từ Studio / máy khác) → nhớ, chờ tới lúc chắc chắn đủ chỗ
        DmqHit(acc.Id);
        dmu := DmqUsage(acc, DmDuration);
        if dmu.FreeAt > 0 then
          RateAt(dmu.FreeAt)
        else
          RateAt(IncMinute(Now, DMQ_HIT_WAIT_MIN));
        FRateWhy := _('Dailymotion báo đã đủ lượt đăng trong 24 giờ');
      end
      else if IsUpRateErr(err) then
      begin
        RateAt(IncMinute(Now, UP_RATE_WAIT_MIN + Random(15)));
        rateAll := False;
      end
      else
        JobMgr.Event(Format(_('Đăng lên %s lỗi: '), [UpKindName(acc.Kind)]) + err);
    end;
  end;
  if coverTmp <> '' then
    DeleteFile(coverTmp);
  if normTmp <> '' then
  begin
    DeleteFile(normTmp);
    RemoveDir(ExtractFilePath(normTmp));
  end;
  Result := (ok = n) and ((n > 0) or (FJob.DoneDests <> '') or (FDeferred <> ''));
  JobMgr.Lock;
  try
    if YtUrl <> '' then
      FJob.UploadYt := YtUrl;
    if Links <> '' then
      FJob.Links := HistMergeLinks(FJob.Links, Links);
    if FJob.UploadYt <> '' then
      FJob.Upload := FJob.UploadYt
    else
      for ln in FJob.Links.Split([#10]) do   // link web đầu tiên (chỗ lưu Drive / FTP không mở bằng trình duyệt được)
        if (Pos('|', ln) > 0) and (Pos('://', ln) > 0) then
        begin
          FJob.Upload := Copy(ln, Pos('|', ln) + 1, MaxInt);
          Break;
        end;
  finally
    JobMgr.Unlock;
  end;
  // KHÔNG xoá file khi còn nơi chưa đăng được (VD hết hạn mức YouTube) – chỉ xoá khi mọi nơi đều xong
  if Result and DelAfter and (FDeferred = '') then   // còn nơi chờ lịch đăng → giữ file
    Deleted := DeleteFile(F)
  else if FRule.DupTrash and ((FJob.Kind = jkLive) or (GetEnvironmentVariable('TVA_TEST_DUPTRASH') = '1')) and (nDup > 0) and (ok + nDup = n) and (failed = '') and (FDeferred = '') then
  begin
    // bản ghi live chỉ lặp lại nội dung đã đăng (VD kênh phát lại video quay sẵn) → bỏ vào Thùng rác cho đỡ đầy ổ
    if TrashFile(F, err) then
    begin
      Deleted := True;
      for side in LibSidecars(F) do
        TrashFile(side, err);
      w := Format(_('Đã chuyển bản ghi live trùng nội dung vào Thùng rác: %s'), [ExtractFileName(F)]);
      Errs := Errs + LineEnding + w;
      JobMgr.Event('🗑 ' + w);
    end
    else
      JobMgr.Event('⚠ ' + _('Không chuyển được vào Thùng rác: ') + err);
  end;
  if not rateAll then
    FRateWhy := '';
  JobMgr.Lock;
  FJob.ForceNow := False;
  JobMgr.Unlock;
  if (quota or FRateHold) and not Result then
    RetryDests := StringReplace(failed, ',,', ',', [rfReplaceAll]);
end;

{ hết hạn mức YouTube: giữ video, báo rõ chỗ lưu, hẹn tự tải lên lại sau giờ đặt lại (ghi vào Lịch sử – tắt app vẫn nhớ) }
function TJobThread.ThumbTextNow(const Title: string): string;
begin
  if FThumbText <> '' then
    Result := FThumbText
  else
    Result := ThumbTextOf(FRule.ThumbText, Title, nil);
end;

procedure TJobThread.QuotaHold(const F, HistTime, Title, RetryDests: string; IsNewHist: Boolean; var H: THistItem);
var
  at: TDateTime;
  iso: string;
  rate: Boolean;
begin
  rate := FRateHold and not YtUploadQuotaHit;
  if rate and (FRateAt > Now) then
    at := FRateAt   // nơi đăng giới hạn: lúc muộn nhất các nơi đăng lại được (Dailymotion: đủ chỗ trong 24 giờ; nơi khác ~1 giờ)
  else if rate then
    at := IncMinute(Now, UP_RATE_WAIT_MIN + Random(15))
  else
    at := Max(YtqRetryTime, FRateAt);   // hết hạn mức YouTube (+ Dailymotion chờ lượt cùng lúc → lấy giờ muộn hơn)
  JobMgr.Lock;
  FJob.HoldAt := at;   // thẻ hàng đợi: "Chờ đăng lại lúc …" (không hiện Lỗi đỏ)
  JobMgr.Unlock;
  iso := FormatDateTime('yyyy-mm-dd"T"hh":"nn":"ss', at);
  if IsNewHist then
  begin
    H.RetryAt := iso;
    H.RetryRule := FRule.Name;
    H.RetryDests := RetryDests;
  end
  else
    HistSetRetry(HistTime, F, iso, FRule.Name, RetryDests);
  if rate and (FRateWhy <> '') then
    JobMgr.Event('⏸ ' + FRateWhy + ' – ' + Format(_('tạm chưa đăng "%s" (video vẫn giữ trên máy).'), [Title]) + ' ' +
      Format(_('tự tải lên lại lúc %s.'), [FormatDateTime('hh":"nn dd"/"mm', at)]))
  else if rate then
    JobMgr.Event('⏸ ' + Format(_('Nơi đăng báo đăng quá dày – tạm chưa đăng "%s" (video vẫn giữ trên máy).'), [Title]) + ' ' +
      Format(_('tự tải lên lại lúc %s.'), [FormatDateTime('hh":"nn dd"/"mm', at)]) + ' ' +
      _('Nên giãn nhịp đăng: Quy tắc › Lịch đăng.'))
  else
    JobMgr.Event('⏸ ' + Format(_('Hết hạn mức YouTube – chưa tải lên "%s". Video vẫn giữ trên máy: %s'), [Title, F]) + ' · ' +
      Format(_('tự tải lên lại lúc %s.'), [FormatDateTime('hh":"nn dd"/"mm', at)]));
end;

var
  GDueStamp: string;        // history.jsonl (giờ sửa + cỡ) lần quét hẹn đăng lại trước
  GDueNext: TDateTime;      // hẹn sớm nhất còn ở tương lai – chưa tới thì không đọc lại Lịch sử

function HistStampOf: string;
var
  sr: TSearchRec;
begin
  Result := '';
  if FindFirst(HistFile, faAnyFile, sr) = 0 then
  begin
    Result := IntToStr(sr.Time) + ':' + IntToStr(sr.Size);
    FindClose(sr);
  end;
end;

function TJobMgr.QueueDueUploads: Integer;
var
  items: THistItems;
  h: THistItem;
  at, nxt: TDateTime;
  r: TRule;
  rname, done, id, st: string;
  del, busy: Boolean;
  i: Integer;
begin
  Result := 0;
  // chạy mỗi phút trên luồng giao diện: Lịch sử không đổi và chưa tới hẹn sớm nhất → không đọc lại (file tới 8 MB)
  st := HistStampOf;
  if (st <> '') and (st = GDueStamp) and (Now < GDueNext) then
    Exit;
  nxt := IncDay(Now, 1);   // không có hẹn nào: vẫn xem lại mỗi ngày (giờ máy đổi…)
  items := HistLoad(2000, '"retry"');   // chỉ phân tích dòng có hẹn đăng lại
  try
  for h in items do
  begin
    if (h.RetryAt = '') or h.Deleted then
      Continue;
    // "yyyy-mm-ddThh:nn:ss" giờ máy
    if not TryEncodeDateTime(StrToIntDef(Copy(h.RetryAt, 1, 4), 0), StrToIntDef(Copy(h.RetryAt, 6, 2), 0),
      StrToIntDef(Copy(h.RetryAt, 9, 2), 0), StrToIntDef(Copy(h.RetryAt, 12, 2), 0), StrToIntDef(Copy(h.RetryAt, 15, 2), 0),
      StrToIntDef(Copy(h.RetryAt, 18, 2), 0), 0, at) then
      at := Now;   // hỏng → thử ngay
    if at > Now then
    begin
      if at < nxt then
        nxt := at;
      Continue;
    end;
    if not FileExists(h.FilePath) then
    begin
      HistSetRetry(h.Time, h.FilePath, '', '', '');   // file đã bị xoá / chuyển đi → bỏ hẹn
      Continue;
    end;
    busy := False;
    Lock;
    try
      for i := 0 to Jobs.Count - 1 do
        if (Job(i).Kind = jkUpload) and not Job(i).Finished_ and ((Job(i).HistTime = h.Time) or
          ((Job(i).Inputs.Count > 0) and SameFileName(Job(i).Inputs[0], h.FilePath))) then
          busy := True;   // đang đăng file này (kể cả theo quy tắc khác) → lần sau mới xếp, không làm mất các nơi đang hẹn
    finally
      Unlock;
    end;
    if busy then
    begin
      nxt := Min(nxt, IncMinute(Now, 1));   // đang đăng file này – phút sau xem lại
      Continue;
    end;
    rname := h.RetryRule;
    done := '';
    del := False;
    Store.Lock;
    try
      r := Store.FindRule(rname);   // đã xoá / đổi tên → nil (không đăng nhầm bằng quy tắc đầu)
      if r <> nil then
      begin
        del := r.DeleteAfterUpload;
        // nơi đã đăng xong lần trước → không đăng trùng; chỉ thử lại nơi có trong RetryDests
        if r.Upload and (Pos(',yt,', h.RetryDests) = 0) then
          done := ',yt,';
        for id in r.Dests.Split([',']) do
          if (Trim(id) <> '') and (Pos(',' + Trim(id) + ',', h.RetryDests) = 0) then
            done := done + ',' + Trim(id) + ',';
      end;
    finally
      Store.Unlock;
    end;
    HistSetRetry(h.Time, h.FilePath, '', '', '');   // lần này lại hết hạn mức → việc tải lên tự hẹn lần nữa
    if r = nil then
    begin
      Event(Format(_('Quy tắc "%s" đã bị xoá – video chưa tải lên vẫn giữ ở %s (tải lên lại từ Lịch sử).'), [rname, h.FilePath]));
      Continue;
    end;
    AddUpload(h, rname, del, StringReplace(done, ',,', ',', [rfReplaceAll]));
    if (h.SchedAt <> '') and (h.SchedAt = h.RetryAt) then
      Event(Format(_('Tới giờ đăng theo lịch: %s'), [IfThen(h.PostTitle <> '', h.PostTitle, IfThen(h.Title <> '', h.Title, ExtractFileName(h.FilePath)))]))
    else
      Event(Format(_('Đã qua giờ đặt lại hạn mức YouTube – tự tải lên lại: %s'), [IfThen(h.Title <> '', h.Title, ExtractFileName(h.FilePath))]));
    Inc(Result);
  end;
  finally
    // việc vừa xếp sẽ tự ghi hẹn mới (QuotaHold) → Lịch sử đổi → lần sau đọc lại
    GDueStamp := HistStampOf;
    GDueNext := nxt;
  end;
end;

procedure TJobThread.UploadPct(Pct: Double);
begin
  JobMgr.Lock;
  try
    FJob.Pct := Pct;
  finally
    JobMgr.Unlock;
  end;
  JobMgr.Changed;
end;

{ "cứ gửi link, app tự biết là gì": link rút gọn TikTok → link thật; link live → ghi live;
  link trang kênh TikTok → đang live thì ghi live, không live thì bỏ qua (gợi ý thêm vào Kênh theo dõi).
  False = việc đã kết thúc tại đây. }
function TJobThread.ResolveJobUrl: Boolean;
var
  u: string;
  tt: TTikTokLive;
begin
  Result := True;
  if IsTikTokShortUrl(FJob.Url) then
  begin
    SetMsg(FJob, _('Đang mở link rút gọn…'));
    u := ExpandShortUrl(FJob.Url);
    SetMsg(FJob, '');
    if u <> FJob.Url then
    begin
      JobMgr.Lock;
      try
        if not MakeTikTokLive(FJob, u) then
        begin
          FJob.Url := u;
          FJob.Title := u;
          FJob.Platform := DetectPlatform(u);
        end;
      finally
        JobMgr.Unlock;
      end;
      JobMgr.Changed;
    end;
  end;
  if (FJob.Kind = jkVideo) and IsTikTokProfileUrl(FJob.Url) then
  begin
    SetMsg(FJob, _('Link trang kênh – đang kiểm tra kênh có live không…'));
    tt := TikTokLiveInfo(TikTokUserOf(FJob.Url), FJob.Quality);
    SetMsg(FJob, '');
    if tt.Ok and tt.Live then
    begin
      JobMgr.Lock;
      try
        MakeTikTokLive(FJob, TikTokLiveUrl(TikTokUserOf(FJob.Url)));
      finally
        JobMgr.Unlock;
      end;
      JobMgr.Changed;
    end
    else if tt.Ok then
    begin
      SetState(FJob, jsSkipped, Format(_('Kênh @%s hiện không live. Thêm vào Kênh theo dõi để tự ghi khi lên sóng, hoặc dùng "Tải toàn bộ kênh".'),
        [TikTokUserOf(FJob.Url)]));
      Exit(False);
    end
    else
    begin
      SetState(FJob, jsFailed, tt.Err);
      Exit(False);
    end;
  end;
  if FJob.Kind = jkLive then
    JobMgr.Event(Format(_('Link là phiên live %s – chuyển sang ghi live.'), [FJob.ChannelName]));
end;

{ Quy tắc được chụp lúc việc bắt đầu; ghi live có thể kéo dài hàng giờ – người dùng sửa tiêu đề / mô tả / thẻ / tài khoản
  tải lên trong lúc đó thì lấy bản mới nhất ngay trước khi tải lên (thư mục / tên file giữ như lúc bắt đầu). }
{ trước khi chốt nội dung đăng: cần phụ đề (quy tắc "Tải phụ đề lên YouTube" / mẫu có {chapters}) → dùng .srt đi kèm,
  chưa có thì nhận dạng giọng nói (whisper.cpp); {chapters} = chương tự động theo luật YouTube (không đạt → trống) }
procedure TJobThread.PrepSubs(const F: string; Vars: TStringList);
var
  needCh: Boolean;
  e, ch: string;
begin
  FSrt := '';
  Vars.Values['chapters'] := '';
  needCh := (Pos('{chapters}', LowerCase(FRule.UploadDesc + FRule.UploadTitle)) > 0);
  if not (needCh or (FRule.UploadSubs and FRule.Upload)) then
    Exit;
  FSrt := SidecarSrt(F);
  if FSrt = '' then
  begin
    SetMsg(FJob, _('Nhận dạng giọng nói (whisper.cpp)…'));
    FSrt := EnsureSrt(F, e);
    if FSrt = '' then
    begin
      JobMgr.Event('⚠ ' + _('Không có phụ đề: ') + e);
      Exit;
    end;
  end;
  if needCh then
  begin
    ch := MakeChapters(ParseSrt(FSrt), FFDuration(F));
    if ch = '' then
      JobMgr.Event('⚠ ' + Format(_('Không tạo được chương cho “%s” (video quá ngắn / ít lời – YouTube cần ít nhất 3 chương, mỗi chương ≥ 10 giây).'),
        [ExtractFileName(F)]));
    Vars.Values['chapters'] := ch;
  end;
end;

{ thông báo đã xếp lịch: YouTube tự công khai đúng giờ / nơi khác đăng khi tới giờ }
procedure TJobThread.SchedEvent(const ATitle: string);
begin
  if FSlot <= IncMinute(Now, 2) then
    Exit;
  JobMgr.Event(Format(_('Lịch đăng: “%s” – đăng lúc %s'), [ATitle, FormatDateTime('hh:nn dd/mm', FSlot)]) +
    IfThen(FYtAt <> '', ' ' + _('(YouTube đã nhận ở chế độ Riêng tư, tự công khai đúng giờ)'), '') +
    IfThen(FDeferred <> '', ' ' + _('(nền tảng khác: app tự đăng khi tới giờ – cần app / --watch đang chạy)'), ''));
end;

{ nạp (lại) quy tắc mới nhất: quy tắc của kênh lúc này (người dùng có thể đổi quy tắc của kênh) hoặc quy tắc của việc,
  rồi ghi đè thư mục / tên file riêng của kênh. Gọi lúc bắt đầu, lúc bắt đầu xử lý (live ghi xong) và trước khi tải lên –
  sửa quy tắc trong lúc đang ghi live / đang tải thì phần xử lý & đăng dùng thiết lập mới nhất. }
procedure TJobThread.LoadRule;
var
  r: TRule;
  ch: TChannel;
  nm: string;
begin
  if FRule = nil then
    FRule := TRule.Create;
  Store.Lock;
  try
    nm := FJob.RuleName;
    ch := nil;
    if FJob.ChannelId <> '' then
      ch := Store.ChannelById(FJob.ChannelId);
    if (ch <> nil) and (ch.Rule <> '') and (Store.FindRule(ch.Rule) <> nil) then
      nm := ch.Rule;
    if nm = '' then
      r := Store.RuleByName('')   // việc không gắn quy tắc → quy tắc mặc định (đầu tiên)
    else
      r := Store.FindRule(nm);
    if r = nil then
      Exit;   // quy tắc đã bị xóa / đổi tên giữa chừng → giữ bản đang dùng
    FRule.Assign(r);
    if nm <> FJob.RuleName then
    begin
      JobMgr.Lock;
      FJob.RuleName := nm;
      JobMgr.Unlock;
    end;
    // kênh có thư mục / tên file riêng → ghi đè quy tắc ("." = thẳng vào thư mục chính)
    if ch <> nil then
    begin
      if ch.FolderTpl = '.' then
        FRule.FolderTpl := ''
      else if ch.FolderTpl <> '' then
        FRule.FolderTpl := ch.FolderTpl;
      if ch.FileTpl <> '' then
        FRule.FileTpl := ch.FileTpl;
    end;
  finally
    Store.Unlock;
  end;
end;

procedure TJobThread.RefreshUploadRule;
begin
  LoadRule;
end;

procedure TJobThread.Execute;
begin
  try
    FRule := TRule.Create;
    Store.Lock;
    try
      FRule.Assign(Store.RuleByName(FJob.RuleName));   // bản đầu (quy tắc không còn → mặc định của TRule)
    finally
      Store.Unlock;
    end;
    LoadRule;
    if FJob.Kind = jkProcess then
    begin
      RunProcess;
      Exit;
    end;
    if FJob.Kind = jkUpload then
    begin
      RunUpload;
      Exit;
    end;
    if FindTool('yt-dlp') = '' then
    begin
      SetState(FJob, jsFailed, _('Chưa có yt-dlp – vào Cài đặt › Công cụ để cài.'));
      Exit;
    end;
    // link rút gọn của nút Chia sẻ TikTok (vt.tiktok.com/…) → mở ra link thật; là link live thì chuyển sang ghi live
    if (FJob.Kind = jkVideo) and not ResolveJobUrl then
      Exit;
    if FJob.Kind = jkLive then
      RunLive
    else
      RunVod;
  except
    on E: Exception do
      SetState(FJob, jsFailed, E.Message);
  end;
end;

function WorkDirFor(J: TJob): string;
begin
  Result := IncludeTrailingPathDelimiter(Store.Settings.OutputDir) + '.tva-work' + PathDelim + IntToStr(J.Id) + '-' +
    FormatDateTime('hhnnss', Now) + PathDelim;
  ForceDirectories(Result);
end;

{ tệp tạm của yt-dlp (.part, mảnh .part-Frag…, .ytdl, .temp.…) sau khi hủy / lỗi: lần tải lại dùng thư mục làm việc mới
  nên không nối tiếp được – để lại chỉ chiếm ổ, lần mở sau RecoverOrphans còn chuyển chúng vào "_Chưa xử lý" như bản ghi dở.
  Chỉ xoá đúng các mẫu tệp tạm – file đã tải xong (chưa kịp xử lý) vẫn giữ. }
procedure DeleteDlTemps(const D: string);
const
  PATS: array[0..3] of string = ('*.part', '*.part-Frag*', '*.ytdl', '*.temp.*');   {noi18n}
var
  sr: TSearchRec;
  p: string;
begin
  for p in PATS do
    if FindFirst(D + p, faAnyFile and not faDirectory, sr) = 0 then
    begin
      repeat
        DeleteFile(D + sr.Name);
      until FindNext(sr) <> 0;
      FindClose(sr);
    end;
end;

procedure RemoveDirIfEmpty(const D: string);
begin
  RemoveDir(ExcludeTrailingPathDelimiter(D));
  RemoveDir(ExcludeTrailingPathDelimiter(ExtractFilePath(ExcludeTrailingPathDelimiter(D))));
end;

{ Threads (yt-dlp chưa hỗ trợ): đọc trang nhúng công khai → bản cao nhất → curl tải → xử lý như video khác }
{ chỉ máy chủ video của TikTok (link do extension gửi – không tải hộ link lạ) }
function TikMediaHostOk(const Url: string): Boolean;
var
  h: string;
  p: Integer;
begin
  h := LowerCase(Url);
  if (GetEnvironmentVariable('TVA_TEST_MEDIA_HOST') <> '') and StartsStr('http://' + GetEnvironmentVariable('TVA_TEST_MEDIA_HOST') + '/', h) then
    Exit(True);   // kiểm thử: máy chủ giả http
  if not StartsStr('https://', h) then
    Exit(False);
  Delete(h, 1, 8);
  p := Pos('/', h);
  if p > 0 then
    h := Copy(h, 1, p - 1);
  if Pos('@', h) > 0 then
    Exit(False);
  p := Pos(':', h);
  if p > 0 then
    h := Copy(h, 1, p - 1);
  Result := EndsStr('.tiktok.com', h) or EndsStr('.tiktokcdn.com', h) or EndsStr('.tiktokcdn-us.com', h) or
    EndsStr('.tiktokv.com', h) or EndsStr('.tiktokv.us', h) or EndsStr('.byteoversea.com', h) or EndsStr('.ibytedtos.com', h) or
    (GetEnvironmentVariable('TVA_TEST_MEDIA_HOST') <> '') and (h = GetEnvironmentVariable('TVA_TEST_MEDIA_HOST'));
end;

{ TikTok chỉ đưa nhạc nền cho yt-dlp nhưng extension đã gửi link file video trình phát của trang đang dùng (người dùng đã
  đăng nhập, đang xem): tải thẳng bằng curl – Referer trang, UA chính trình duyệt đó, cookie trình duyệt đã chọn ở Cài đặt }
function TJobThread.FetchMedia: Boolean;
var
  work, f, ck, pv, id: string;
  args: TStringList;
  pre, d: TJSONData;
  o: TJSONObject;
  st: TSettings;
  k: Integer;
begin
  Result := False;
  if not TikMediaHostOk(FJob.MediaUrl) then
    Exit;
  FreeAndNil(FProc);
  // mã video: dãy số sau "/video/" của link trang
  id := '';
  if Pos('/video/', FJob.Url) > 0 then
  begin
    k := Pos('/video/', FJob.Url) + 7;
    while (k <= Length(FJob.Url)) and (FJob.Url[k] in ['0'..'9']) do
    begin
      id := id + FJob.Url[k];
      Inc(k);
    end;
  end;
  if id = '' then
    id := FormatDateTime('yyyymmddhhnnss', Now);
  work := WorkDirFor(FJob);
  ForceDirectories(work);
  f := IncludeTrailingPathDelimiter(work) + 'TikTok-' + SafeFileName(id) + '.mp4';
  args := TStringList.Create;
  try
    args.Add('-sS');
    args.Add('-L');
    args.Add('--fail');
    args.Add('-A');
    if FJob.MediaUA <> '' then
      args.Add(FJob.MediaUA)
    else
      args.Add('Mozilla/5.0');
    args.Add('-e');
    args.Add('https://www.tiktok.com/');
    ck := TikCookieFile;   // cookies.txt / trình duyệt đã chọn ở Cài đặt › Đăng nhập & cookies
    if ck <> '' then
    begin
      args.Add('-b');
      args.Add(ck);
    end;
    st := Store.Settings;
    for pv in CurlProxyArgs(st.Proxy) do
      args.Add(pv);
    if st.RateLimit <> '' then
    begin
      args.Add('--limit-rate');
      args.Add(st.RateLimit);
    end;
    args.Add('-o');
    args.Add(f);
    args.Add(FJob.MediaUrl);
    FProc := TLineProcess.Create(CurlExe, args);
  finally
    args.Free;
  end;
  try
    SetMsg(FJob, _('TikTok: tải file video trình phát của trang (gửi từ extension)…'));
    FProc.Start;
    while FProc.Pump do
    begin
      if FJob.StopReq or DiskStop then
        FProc.Stop(2000);
      JobMgr.Lock;
      FJob.Bytes := FileSizeOf(f);
      JobMgr.Unlock;
      JobMgr.Changed;
      Sleep(300);
    end;
    // file thật phải là video (link hết hạn → trang lỗi / vài byte)
    if FJob.StopReq or (FProc.ExitCode <> 0) or (FileSizeOf(f) < 50 * 1024) or (FFDuration(f) <= 0) then
    begin
      DeleteFile(f);
      Exit;
    end;
    SetMsg(FJob, '');
    try
      pre := JsonParse(FPreJson);
    except
      pre := nil;
    end;
    if pre is TJSONObject then
      o := TJSONObject(pre)
    else
    begin
      pre.Free;
      o := TJSONObject.Create;
      pre := o;
    end;
    try
      o.Delete('vcodec');
      if o.Find('id') = nil then
        o.Add('id', id);
      if o.Find('webpage_url') = nil then
        o.Add('webpage_url', FJob.Url);
      if o.Find('extractor_key') = nil then
        o.Add('extractor_key', 'TikTok');
      if o.Find('ext') = nil then
        o.Add('ext', 'mp4');
      if o.Find('filepath') <> nil then
        o.Delete('filepath');
      o.Add('filepath', f);
      d := o;
      ProcessFile(f, TJSONObject(d), False);
    finally
      pre.Free;
    end;
    if FJob.State <> jsFailed then
      SetState(FJob, jsDone);
    Result := True;
  finally
    FreeAndNil(FProc);
  end;
end;

procedure TJobThread.RunThreads;
var
  tp: TThreadsPost;
  work, f, js: string;
  args: TStringList;
  d: TJSONData;
begin
  SetMsg(FJob, _('Đang đọc bài Threads…'));
  tp := ThreadsPost(FJob.Url);
  SetMsg(FJob, '');
  if not tp.Ok then
  begin
    if tp.Permanent then
    begin
      JobMgr.Lock;
      FJob.AutoTries := MaxInt div 2;   // bài riêng tư / chỉ ảnh: không tự thử lại
      JobMgr.Unlock;
    end;
    SetState(FJob, jsFailed, tp.Err);
    Exit;
  end;
  if ArchiveHas('threads', tp.Code) and not FJob.Priority then
  begin
    SetMsg(FJob, _('Đã tải trước đó – bỏ qua (tránh tải trùng).'));
    SetState(FJob, jsSkipped);
    Exit;
  end;
  JobMgr.Lock;
  try
    if tp.Title <> '' then
      FJob.Title := tp.Title;
    if FJob.ChannelName = '' then
      FJob.ChannelName := '@' + tp.User;
  finally
    JobMgr.Unlock;
  end;
  SetThumb(tp.Cover);
  work := WorkDirFor(FJob);
  ForceDirectories(work);
  f := IncludeTrailingPathDelimiter(work) + SafeFileName(tp.Code) + '.mp4';
  args := TStringList.Create;
  try
    ThreadsCurlArgs(tp.VideoUrl, f, args);
    FProc := TLineProcess.Create(CurlExe, args);
  finally
    args.Free;
  end;
  try
    SetMsg(FJob, IfThen(tp.Height > 0, Format(_('Đang tải bản %dp…'), [tp.Height]), ''));
    FProc.Start;
    while FProc.Pump do
    begin
      if FJob.StopReq or DiskStop then
        FProc.Stop(2000);
      JobMgr.Lock;
      FJob.Bytes := FileSizeOf(f);
      JobMgr.Unlock;
      JobMgr.Changed;
      Sleep(300);
    end;
    if FJob.StopReq then
    begin
      DeleteFile(f);
      SetState(FJob, jsStopped);
      Exit;
    end;
    if (FProc.ExitCode <> 0) or (FileSizeOf(f) <= 0) then
    begin
      DeleteFile(f);
      SetState(FJob, jsFailed, Format('Threads: curl %d – unable to download video data', [FProc.ExitCode]));
      Exit;
    end;
    SetMsg(FJob, '');
    js := ThreadsMetaJson(tp, f);
    d := JsonParse(js);
    try
      ProcessFile(f, TJSONObject(d), False);
    finally
      d.Free;
    end;
    ArchiveAdd('threads', tp.Code);
    if FJob.State <> jsFailed then
      SetState(FJob, jsDone);
  finally
    FreeAndNil(FProc);
    RemoveDirIfEmpty(work);
  end;
end;

procedure TJobThread.RunVod;
var
  args: TStringList;
  work, js: string;
  d: TJSONData;
  toMp4: Boolean;
begin
  if (FJob.Kind = jkVideo) and IsThreadsUrl(FJob.Url) then
  begin
    RunThreads;
    Exit;
  end;
  work := WorkDirFor(FJob);
  toMp4 := FRule.ToMp4;
  args := TStringList.Create;
  try
    BuildVodArgs(args, FJob.Url, FJob.Opts, FJob.Platform, toMp4, FJob.Kind = jkPlaylist, work);
    FProc := TLineProcess.Create(FindTool('yt-dlp'), args);
  finally
    args.Free;
  end;
  try
    FProc.OnLine := @OnLine;
    FProc.Start;
    while FProc.Pump do
    begin
      if FJob.StopReq or DiskStop then
        FProc.Stop(3000);
      // video tải xong → xử lý ngay (playlist dài không phải chờ hết)
      while FPending.Count > 0 do
      begin
        js := FPending[0];
        FPending.Delete(0);
        try
          d := JsonParse(js);
        except
          d := nil;
        end;
        if d is TJSONObject then
          ProcessFile(TJSONObject(d).Get('filepath', ''), TJSONObject(d), False);
        d.Free;
        SetState(FJob, jsRunning);
      end;
      Sleep(150);
    end;
    while FPending.Count > 0 do
    begin
      js := FPending[0];
      FPending.Delete(0);
      try
        d := JsonParse(js);
      except
        d := nil;
      end;
      if d is TJSONObject then
        ProcessFile(TJSONObject(d).Get('filepath', ''), TJSONObject(d), False);
      d.Free;
    end;
    if FJob.StopReq then
      SetState(FJob, jsStopped)
    else if FTikAudioOnly and (FJob.MediaUrl <> '') and FetchMedia then
      // file video trình phát của trang đang dùng (extension gửi) – đã xử lý theo quy tắc
    else if FTikAudioOnly then
    begin
      // không lưu file chỉ có nhạc thay cho video – báo rõ lý do + cách tải được
      JobMgr.Lock;
      if (Store.Settings.CookiesBrowser <> '') or (Store.Settings.CookiesFile <> '') then
        // đã gửi cookie mà TikTok vẫn để trống link video (video gắn giỏ hàng TikTok Shop – trang web chỉ phát qua
        // trình phát có chữ ký riêng) → không có cách lấy chính đáng từ máy tính
        FJob.Error := _('Đã dùng cookie đăng nhập nhưng TikTok vẫn không đưa file video của bài này (video gắn giỏ hàng TikTok Shop) – chỉ còn nhạc nền.') + ' ' +
          _('Thử: cập nhật yt-dlp (Cài đặt › Công cụ), kiểm tra cookie còn hạn (mở video bằng trình duyệt đó); không được thì dùng nút Lưu video trong app TikTok nếu người đăng cho phép.')
      else
        FJob.Error := _('TikTok không đưa file video của bài này khi chưa đăng nhập (thường là video gắn giỏ hàng TikTok Shop / quảng cáo) – chỉ còn nhạc nền.') + ' ' +
          _('Chọn cookie trình duyệt đang đăng nhập TikTok ở Cài đặt › Đăng nhập & cookies rồi bấm Tải lại.');
      JobMgr.Unlock;
      SetState(FJob, jsFailed);
    end
    else if (FProc.ExitCode <> 0) and (FJob.Files.Count = 0) then
    begin
      if FJob.Error = '' then
      begin
        JobMgr.Lock;
        FJob.Error := _('yt-dlp lỗi, mã ') + IntToStr(FProc.ExitCode);
        JobMgr.Unlock;
      end;
      SetState(FJob, jsFailed);
    end
    else if (FJob.Files.Count = 0) and (FJob.Error = '') then
    begin
      // đã có trong danh sách tải → yt-dlp bỏ qua
      SetMsg(FJob, _('Đã tải trước đó – bỏ qua (tránh tải trùng).'));
      SetState(FJob, jsSkipped);
    end
    else
      SetState(FJob, jsDone);
  finally
    FreeAndNil(FProc);
    if FJob.StopReq or (FJob.State = jsFailed) then
      DeleteDlTemps(work);
    RemoveDirIfEmpty(work);
  end;
end;

{ ghi một phần live; trả về đường dẫn file đã ghi ('' nếu không ghi được gì) }
{ chọn file lớn nhất của phần đang ghi (file chính) rồi giao cho TLiveClipThread đoạn [Elapsed - Win, Elapsed - 3] giây }
procedure TJobThread.StartLiveClip(const WorkDir, Base: string; Elapsed, Win: Double);
var
  sr: TSearchRec;
  best: string;
  bsz: Int64;
  th: TLiveClipThread;
  spec, title: string;
begin
  best := '';
  bsz := 0;
  if FindFirst(WorkDir + Base + '.*', faAnyFile, sr) = 0 then
  try
    repeat
      if (sr.Size > bsz) and not EndsText('.json', sr.Name) and not EndsText('.ytdl', sr.Name) then
      begin
        bsz := sr.Size;
        best := WorkDir + sr.Name;
      end;
    until FindNext(sr) <> 0;
  finally
    FindClose(sr);
  end;
  if (best = '') or (Elapsed < Min(20, Win * 0.6)) then
    Exit;
  // clip không dài hơn đoạn vừa ghi (nhịp ngắn)
  spec := Format('highlights=1x%d', [EnsureRange(Min(FRule.HlSec, Trunc(Win * 0.8)), HL_MIN_SEC, HL_MAX_SEC)]);
  if FRule.HlVertical then
    spec := spec + ';crop=9:16;scale=1080';
  JobMgr.Lock;
  title := IfThen(FJob.ChannelName <> '', FJob.ChannelName, FJob.Title);
  JobMgr.Unlock;
  th := TLiveClipThread.Create(True);
  th.FreeOnTerminate := True;
  th.Src := best;
  th.A := Max(0, Elapsed - Win - 3);
  th.Len := Min(Win, Elapsed - 3);
  th.Spec := spec;
  th.UpRule := FRule.HlLiveRule;
  th.Title := title;
  th.Group := FJob.Group;
  th.OutBase := IncludeTrailingPathDelimiter(Store.Settings.OutputDir) + 'live-clips' + PathDelim +
    SafeFileName(title) + ' ' + FormatDateTime('yyyy-mm-dd hh"h"nn', Now);
  InterLockedIncrement(LiveClipRunning);
  th.Start;
end;

function TJobThread.RecordPart(const WorkDir: string; First: Boolean): string;
var
  clipT, clipEvery: QWord;
  args: TStringList;
  base, url, ts, err: string;
  sr: TSearchRec;
  t0, tChg: QWord;
  sz, lastSz: Int64;
  q: TQuality;
  tt: TTikTokLive;
  stallMs: QWord;
  stalled: Boolean;
begin
  Result := '';
  base := SafeFileName(FJob.ChannelName, 60) + '_' + FormatDateTime('yyyymmdd_hhnnss', Now);
  FLiveFile := '';
  url := FJob.Url;
  q := FJob.Quality;
  if FTik then
  begin
    // link luồng có hạn dùng → lấy mới mỗi lần ghi (lần đầu đã lấy trong RunLive)
    if not First then
    begin
      tt := TikTokLiveInfo(TikTokUserOf(FJob.Url), FJob.Quality);
      if tt.Ok and tt.Live and (tt.StreamUrl <> '') then
        FTikMeta := TikTokMetaJson(tt)
      else
        FTik := tt.Ok and tt.Live;   // API lỗi / không có link luồng → để yt-dlp tự thử
      if FTik then
        FTikUrl := tt.StreamUrl;
    end;
    if FTik and (FTikUrl <> '') then
    begin
      url := FTikUrl;     // link FLV / HLS trực tiếp
      q := qBest;           // chất lượng đã chọn khi lấy link
    end;
  end;
  args := TStringList.Create;
  try
    BuildLiveArgs(args, url, q, FJob.Platform, WorkDir, base);
    FProc := TLineProcess.Create(FindTool('yt-dlp'), args);
  finally
    args.Free;
  end;
  try
    FProc.OnLine := @OnLine;
    FProc.Start;
    t0 := GetTickCount64;
    tChg := t0;
    lastSz := -1;
    stalled := False;
    // luồng treo (kết nối còn mở nhưng không có dữ liệu): file không lớn thêm quá N giây → dừng phần này,
    // vòng ghi live kiểm tra lại & nối tiếp như khi bị ngắt (lần đầu chờ lâu hơn – có máy chủ trả byte đầu chậm)
    stallMs := StrToIntDef(GetEnvironmentVariable('TVA_STALL_SEC'), 120) * 1000;
    clipT := t0;
    clipEvery := Int64(FRule.HlLiveEvery) * 60000;
    if GetEnvironmentVariable('TVA_TEST_LIVECLIP_SEC') <> '' then   // e2e: nhịp tính bằng giây
      clipEvery := Int64(StrToIntDef(GetEnvironmentVariable('TVA_TEST_LIVECLIP_SEC'), 0)) * 1000;
    while FProc.Pump do
    begin
      // clip nổi bật trong lúc live: mỗi N phút cắt đoạn vừa ghi (luồng riêng, một clip mỗi lúc)
      if (clipEvery > 0) and (GetTickCount64 - clipT >= clipEvery) and not FJob.StopReq and (LiveClipRunning = 0) then
      begin
        clipT := GetTickCount64;
        StartLiveClip(WorkDir, base, (GetTickCount64 - t0) / 1000, clipEvery / 1000);
      end;
      if FJob.StopReq or DiskStop then
        FProc.Stop(6000)
      else if not stalled and (GetTickCount64 - tChg > stallMs + IfThen(lastSz <= 0, stallMs, 0)) then
      begin
        stalled := True;
        JobMgr.Event(Format(_('%s: luồng live đứng yên %d giây – ngắt phần này, kiểm tra lại live để nối tiếp'),
          [FJob.ChannelName, stallMs div 1000]));
        FProc.Stop(6000);
      end;
      // đo dung lượng thật trên đĩa (trình tải ffmpeg không báo tiến độ)
      if FindFirst(WorkDir + base + '.*', faAnyFile, sr) = 0 then
      begin
        sz := 0;
        repeat
          // cộng mọi file của phần đang ghi (file chính + .part / .ytdl phụ)
          {$IFDEF MSWINDOWS}
          // NTFS: cỡ trong mục thư mục của file đang mở ghi (ffmpeg / yt-dlp giữ một handle) cập nhật trễ → đọc qua handle
          Inc(sz, OpenFileSize(WorkDir + sr.Name, sr.Size));
          {$ELSE}
          Inc(sz, sr.Size);
          {$ENDIF}
        until FindNext(sr) <> 0;
        FindClose(sr);
        if sz <> lastSz then
        begin
          lastSz := sz;
          tChg := GetTickCount64;
        end;
        JobMgr.Lock;
        try
          FJob.Bytes := FDoneBytes + sz;
          FJob.Eta := (GetTickCount64 - t0) div 1000;
        finally
          JobMgr.Unlock;
        end;
        JobMgr.Changed;
      end;
      Sleep(500);
    end;
  finally
    FreeAndNil(FProc);
  end;
  if FindFirst(WorkDir + base + '.*', faAnyFile, sr) = 0 then
  begin
    if sr.Size > 0 then
      Result := WorkDir + sr.Name;
    Inc(FDoneBytes, sr.Size);
    FindClose(sr);
  end;
  if FTik and (FTikMeta <> '') then
    FLiveMeta := FTikMeta;   // yt-dlp (trình tải chung) chỉ biết tên luồng "stream-…"
  // FLV ghi dở không có thời lượng trong phần đầu file → đổi sang MPEG-TS (-c copy) để đo / nối / cắt đúng
  if (Result <> '') and SameText(ExtractFileExt(Result), '.flv') then
  begin
    ts := ChangeFileExt(Result, '.ts');
    if FFRemuxTs(Result, ts, err, @ProcStop) then
    begin
      DeleteFile(Result);
      Result := ts;
    end;
  end;
end;

procedure TJobThread.RunLive;
var
  work, part, merged, ext: string;
  parts: TStringList;
  rule: TRule;
  gapEnd, gapMax: TDateTime;
  answered: Boolean;
  li: TLiveInfo;
  meta: TJSONObject;
  d: TJSONData;
  err, key, when: string;
  dur: Double;
  tt: TTikTokLive;
  other: TJob;
  first: Boolean;
  w: Integer;
  dmin, dmax, wait: Integer;
  t0: QWord;
begin
  work := WorkDirFor(FJob);
  rule := FRule;
  // khóa phiên live: cùng kênh + cùng giờ:phút bắt đầu = cùng một phiên → không ghi 2 lần;
  // phiên khác (giờ bắt đầu khác) vẫn ghi bình thường
  key := LowerCase(PlatformKeys[FJob.Platform] + ':' + FJob.Url);
  when := '';
  FTik := (FJob.Platform = plTikTok) and (TikTokUserOf(FJob.Url) <> '');
  if FTik then
  begin
    SetMsg(FJob, _('Đang kiểm tra phiên live…'));
    tt := TikTokLiveInfo(TikTokUserOf(FJob.Url), FJob.Quality);
    SetMsg(FJob, '');
    if tt.Ok and not tt.Live then
    begin
      SetMsg(FJob, Format(_('@%s hiện không livestream.'), [tt.User]));
      SetState(FJob, jsSkipped);
      Exit;
    end;
    FTik := tt.Ok and (tt.StreamUrl <> '');
    JobMgr.Lock;
    FJob.LiveStart := tt.StartTime;
    FJob.LiveNoStream := tt.Ok and tt.Live and (tt.StreamUrl = '');
    FJob.LiveAgeLimited := FJob.LiveNoStream and tt.AgeLimited;
    JobMgr.Unlock;
    SetThumb(tt.Cover);
    if FTik then
    begin
      FTikUrl := tt.StreamUrl;
      FTikMeta := TikTokMetaJson(tt);
      JobMgr.Lock;
      if tt.Title <> '' then
        FJob.Title := tt.Title;
      JobMgr.Unlock;
    end;
    key := 'tiktok:' + LowerCase(TikTokUserOf(FJob.Url));
    if tt.StartTime > 0 then
    begin
      when := FormatDateTime('dd/mm hh:nn', UnixToDateTime(tt.StartTime, False));
      key := key + '@' + FormatDateTime('yyyy-mm-dd hh:nn', UnixToDateTime(tt.StartTime, False));
    end;
  end;
  if not JobMgr.ClaimLive(FJob, key, other) then
  begin
    if when <> '' then
      SetState(FJob, jsSkipped, Format(_('Trùng: phiên live bắt đầu %s của kênh này đang được ghi (việc #%d).'),
        [when, other.Id]))
    else
      SetState(FJob, jsSkipped, Format(_('Trùng: kênh này đang được ghi live (việc #%d).'), [other.Id]));
    Exit;
  end;
  // tự phát hiện live → chờ ngẫu nhiên vài giây rồi mới ghi (không mở luồng ngay giây đầu như bot)
  if FJob.Auto and not FJob.Continued and LiveDelayRange(Store.Settings.LiveDelay, dmin, dmax) and (dmax > 0) then
  begin
    wait := dmin + Random(dmax - dmin + 1);
    t0 := GetTickCount64;
    while (GetTickCount64 - t0 < QWord(wait) * 1000) and not FJob.StopReq and not JobMgr.Shutdown do
    begin
      SetMsg(FJob, Format(_('Phát hiện live – chờ ngẫu nhiên %d giây rồi ghi'), [wait - Integer((GetTickCount64 - t0) div 1000)]));
      Sleep(250);
    end;
    SetMsg(FJob, '');
    if FJob.StopReq then
    begin
      SetState(FJob, jsStopped);
      Exit;
    end;
  end;
  parts := TStringList.Create;
  meta := nil;
  first := True;
  try
    if not FJob.Continued then
      JobMgr.Event(Format(_('%s đang livestream – bắt đầu ghi.'), [FJob.ChannelName]));
    repeat
      SetState(FJob, jsRunning);
      part := RecordPart(work, first);
      first := False;
      if part <> '' then
      begin
        parts.Add(part);
        JobMgr.Lock;
        FJob.Parts := parts.Count;
        JobMgr.Unlock;
        if (meta = nil) and (FLiveMeta <> '') then
        begin
          try
            d := JsonParse(FLiveMeta);
          except
            d := nil;
          end;
          if d is TJSONObject then
          begin
            meta := TJSONObject(d);
            JobMgr.Lock;
            FJob.Title := meta.Get('title', FJob.Title);
            JobMgr.Unlock;
          end
          else
            d.Free;
        end;
      end;
      LoadRule;   // thời gian chờ nối live theo quy tắc mới nhất
      if FJob.StopReq or JobMgr.Shutdown or (rule.MergeGapMin <= 0) then
        Break;
      // live rớt mạng / bị ngắt: chờ một lúc, lên lại thì ghi tiếp phần sau rồi nối thành một file
      SetState(FJob, jsWaiting);
      gapEnd := IncMinute(Now, rule.MergeGapMin);
      gapMax := IncMinute(Now, Max(rule.MergeGapMin * 3, 15));
      answered := False;
      li.State := lsOffline;
      while not FJob.StopReq and not JobMgr.Shutdown do
      begin
        if Now >= gapEnd then
        begin
          // hết thời gian chờ mà CHƯA hỏi được lần nào (nền tảng đang giới hạn 429 / lỗi mạng) → chưa biết live đã hết thật:
          // chờ thêm (tối đa 3× thời gian chờ nối, ≥ 15 phút) thay vì chốt file ngắn rồi ghi phiên mới thành file riêng
          if answered or (Now >= gapMax) then
            Break;
          gapEnd := IncMinute(Now, 1);
        end;
        SetMsg(FJob, Format(_('Live đã ngắt – chờ nối lại thêm %s'), [HumanDuration(SecondsBetween(gapEnd, Now))]));
        // nền tảng đang nghỉ vì bị giới hạn: không hỏi (chờ hết nghỉ – vẫn trong thời gian chờ nối)
        if not PoliteBlockedNow(PlatformKeys[FJob.Platform]) then
        begin
          li := CheckLiveUrl(FJob.Url, FJob.Platform);
          if li.State = lsLive then
            Break;
          if li.State = lsOffline then
            answered := True;   // nền tảng trả lời rõ "không live"
        end;
        // hỏi lại mỗi 30 giây, giãn thêm khi nền tảng vừa bị giới hạn (PoliteStretch) – dừng / tắt app vẫn thoát ngay
        w := Round(30000 * PoliteStretch(PlatformKeys[FJob.Platform]));
        while (w > 0) and not FJob.StopReq and not JobMgr.Shutdown do
        begin
          Sleep(500);
          Dec(w, 500);
        end;
      end;
      SetMsg(FJob, '');
      if li.State <> lsLive then
        Break;
    until False;

    // "Cắt": file này kết thúc ở đây (xử lý bên dưới như bình thường), việc mới ghi tiếp ngay
    if FJob.CutReq and not JobMgr.Shutdown then
      StartAfterCut;

    LoadRule;   // quy tắc sửa trong lúc ghi → bỏ bản ngắn / xử lý / đăng theo thiết lập mới nhất
    if parts.Count = 0 then
    begin
      if FJob.StopReq then
        SetState(FJob, jsStopped)
      else if IsNotLiveErr(FJob.Error) then
      begin
        // link live nhưng kênh không live → Bỏ qua (không tính là lỗi)
        JobMgr.Lock;
        if FJob.LiveAgeLimited then
          // room/info 4003110: live giới hạn độ tuổi – TikTok chỉ đưa luồng cho tài khoản đã đăng nhập
          FJob.Msg := _('Live giới hạn độ tuổi (18+): TikTok chỉ đưa luồng phát cho tài khoản đã đăng nhập.') + ' ' +
            _('Đăng nhập TikTok rồi chọn nguồn cookies ở Cài đặt › Đăng nhập & cookies (Windows: Trình duyệt trong app hoặc Firefox).')
        else if FJob.LiveNoStream then
          // API TikTok báo đang live nhưng không đưa link luồng, trang live (yt-dlp) lại báo không live
          FJob.Msg := _('TikTok báo kênh đang live nhưng chưa lấy được luồng phát – tự thử lại sau ít phút trên chính thẻ này.')
        else
          FJob.Msg := FriendlyErr(FJob.Error);
        FJob.Error := '';
        JobMgr.Unlock;
        SetState(FJob, jsSkipped);
      end
      else
        SetState(FJob, jsFailed, IfThen(FJob.Error <> '', FJob.Error, _('Không ghi được dữ liệu nào từ livestream.')));
      Exit;
    end;
    SetState(FJob, jsProcessing);
    if parts.Count > 1 then
    begin
      SetMsg(FJob, Format(_('Nối %d phần livestream…'), [parts.Count]));
      ext := ExtractFileExt(parts[0]);
      merged := ChangeFileExt(parts[0], '') + '_noi' + ext;
      if FFConcat(parts, merged, err, @ProcStop) then
      begin
        for part in parts do
          DeleteFile(part);
        parts.Clear;
        parts.Add(merged);
      end
      else
        JobMgr.Event(_('Không nối được các phần live, giữ riêng từng phần: ') + err);
    end;
    for part in parts do
    begin
      dur := FFDuration(part);
      if (rule.MinLiveSec > 0) and (dur >= 0) and (dur < rule.MinLiveSec) then
      begin
        SetMsg(FJob, Format(_('Bản ghi chỉ %d giây (< %d giây) – bỏ.'), [Round(dur), rule.MinLiveSec]));
        DeleteFile(part);
        Continue;
      end;
      ProcessFile(part, meta, True);
    end;
    if FJob.Files.Count = 0 then
      SetState(FJob, jsSkipped)
    else if FJob.StopReq and (FJob.State <> jsFailed) then
      SetState(FJob, jsDone)   // người dùng dừng ghi: vẫn giữ phần đã ghi
    else if FJob.State <> jsFailed then
      SetState(FJob, jsDone);
  finally
    parts.Free;
    meta.Free;
    RemoveDirIfEmpty(work);
  end;
end;

procedure TJobThread.StartAfterCut;
var
  c: TChannel;
  nj: TJob;
begin
  // nhả khóa phiên live để việc mới giữ được (việc này còn xử lý / tải lên một lúc)
  JobMgr.Lock;
  FJob.LiveKey := '';
  JobMgr.Unlock;
  Store.Lock;
  try
    c := nil;
    if FJob.ChannelId <> '' then
      c := Store.ChannelById(FJob.ChannelId);
    nj := JobMgr.AddUrl(FJob.Url, jkLive, FJob.Quality, FJob.RuleName, c, FJob.ProfileName);
  finally
    Store.Unlock;
  end;
  JobMgr.Lock;
  try
    nj.Opts := FJob.Opts;
    nj.Auto := FJob.Auto;
    nj.Continued := True;
    nj.Priority := True;            // bắt đầu ngay, không chờ lượt
    nj.Title := FJob.Title;
    nj.ThumbUrl := FJob.ThumbUrl;
    if FJob.ChannelName <> '' then
      nj.ChannelName := FJob.ChannelName;
    FJob.Msg := Format(_('Đã cắt – ghi tiếp ở việc #%d'), [nj.Id]);
  finally
    JobMgr.Unlock;
  end;
  JobMgr.Event(Format(_('%s: đã cắt file live, ghi tiếp sang file mới.'), [IfThen(FJob.ChannelName <> '', FJob.ChannelName, FJob.Title)]));
  JobMgr.Tick;
end;

{ bỏ bước "join" (đã xử lý riêng) }
function StepsNoJoin(const St: TProcSteps): TProcSteps;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to High(St) do
    if St[i].Kind <> skJoin then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := St[i];
    end;
end;

function UniqueName(const FN: string): string;
var
  i: Integer;
begin
  Result := FN;
  i := 2;
  while FileExists(Result) do
  begin
    Result := ChangeFileExt(FN, '') + ' (' + IntToStr(i) + ')' + ExtractFileExt(FN);
    Inc(i);
  end;
end;

function CopyFileTo(const Src, Dst: string): Boolean;
var
  a, b: TFileStream;
begin
  Result := False;
  try
    a := TFileStream.Create(Src, fmOpenRead or fmShareDenyNone);
    try
      b := TFileStream.Create(Dst, fmCreate);
      try
        b.CopyFrom(a, 0);
      finally
        b.Free;
      end;
    finally
      a.Free;
    end;
    Result := True;
  except
    Result := False;
  end;
end;

{ ghép thư mục từ mẫu, bỏ đoạn rỗng (VD kênh không có nhóm) }
function BuildDir(const Tpl: string; Vars: TStrings): string;
var
  seg: string;
begin
  Result := IncludeTrailingPathDelimiter(Store.Settings.OutputDir);
  for seg in ExpandTpl(Tpl, Vars).Split(['/', '\']) do
    if Trim(seg) <> '' then
      Result := Result + SafeFileName(seg, 80) + PathDelim;
  ForceDirectories(Result);
end;

{ chuyển các file đi kèm (ảnh bìa, phụ đề) "Stem.<đuôi>" trong Dir thành "DstStem.<đuôi>" }
procedure MoveSidecars(const Dir, Stem, DstStem: string);
const
  SIDE_EXT: array[0..7] of string = ('.jpg', '.jpeg', '.png', '.webp', '.srt', '.vtt', '.ass', '.lrc');
var
  sr: TSearchRec;
  e, dst: string;
  ok: Boolean;
  k: Integer;
begin
  if FindFirst(IncludeTrailingPathDelimiter(Dir) + Stem + '.*', faAnyFile, sr) = 0 then
  try
    repeat
      e := LowerCase(ExtractFileExt(sr.Name));
      ok := False;
      for k := 0 to High(SIDE_EXT) do
        if e = SIDE_EXT[k] then
          ok := True;
      if not ok then
        Continue;
      dst := UniqueName(DstStem + Copy(sr.Name, Length(Stem) + 1, MaxInt));   // giữ ".vi.srt"
      if not RenameFile(IncludeTrailingPathDelimiter(Dir) + sr.Name, dst) then
        if CopyFileTo(IncludeTrailingPathDelimiter(Dir) + sr.Name, dst) then
          DeleteFile(IncludeTrailingPathDelimiter(Dir) + sr.Name);
    until FindNext(sr) <> 0;
  finally
    FindClose(sr);
  end;
end;

{ cắt clip nổi bật từ các file live vừa ghi (mỗi phần một lượt, chia đều số clip) → "<tên> - clip N.mp4" cạnh file live,
  ghi Lịch sử (loại "Đã xử lý") để xem / đăng từ Lịch sử }
procedure TJobThread.MakeLiveHighlights(Outs: TStrings; NUp: Integer; Rule: TRule; const ATitle: string);
var
  i, k, per: Integer;
  spec, err: string;
  pst: TProcSteps;
  clips: TStringList;
  h: THistItem;
  total: Integer;
begin
  per := Max(1, (Rule.Highlights + NUp - 1) div NUp);
  spec := Format('highlights=%dx%d', [per, EnsureRange(Rule.HlSec, HL_MIN_SEC, HL_MAX_SEC)]);
  if Rule.HlVertical then
    spec := spec + ';crop=9:16;scale=1080';
  if not ParseSpec(spec, pst, err) then
    Exit;
  total := 0;
  clips := TStringList.Create;
  try
    for i := 0 to NUp - 1 do
    begin
      if (total >= Rule.Highlights) or JobMgr.Shutdown or FJob.AbortReq then
        Break;
      SetMsg(FJob, _('Cắt clip nổi bật…'));
      clips.Clear;
      if not ProcessOne(Outs[i], pst, ChangeFileExt(Outs[i], ''), clips, @ProcProg, @ProcStop, err) then
      begin
        JobMgr.Event(Format(_('Không cắt được clip nổi bật (%s): %s'), [ATitle, err]));
        Continue;
      end;
      for k := 0 to clips.Count - 1 do
      begin
        if total >= Rule.Highlights then
        begin
          DeleteFile(clips[k]);
          Continue;
        end;
        Inc(total);
        h := Default(THistItem);
        h.Time := NowStamp;
        h.Kind := 'process';
        h.Platform := 'local';
        h.Title := Format(_('%s – clip nổi bật %d'), [ATitle, total]);
        h.Url := Outs[i];
        h.FilePath := clips[k];
        h.Size := FileSizeOf(clips[k]);
        h.Duration := Round(FFDuration(clips[k]));
        h.Status := 'done';
        h.Group := FJob.Group;
        h.Thumb := HistMakeThumb('', clips[k]);
        HistAdd(h);
      end;
    end;
    JobMgr.Lock;
    FJob.Pct := -1;
    JobMgr.Unlock;
    if total > 0 then
      JobMgr.Event(Format(_('✂ Đã cắt %d clip nổi bật: %s (Lịch sử › Đã xử lý)'), [total, ATitle]));
  finally
    clips.Free;
  end;
end;

procedure TJobThread.ProcessFile(const Src: string; Meta: TJSONObject; IsLive: Boolean);
var
  rule: TRule;
  vars, outs: TStringList;
  dt, ud: TDateTime;
  s, title, dir, base, ext, mp4, err, f, dst, vid, utitle, orig, tag, sfx, rdests: string;
  ts: Int64;
  i, nUp: Integer;
  pst: TProcSteps;
  procOk: Boolean;
  h: THistItem;
  ch: TChannel;
  dur: Double;
  lastThumb, th: string;
begin
  if (Src = '') or not FileExists(Src) then
    Exit;
  lastThumb := '';
  LoadRule;   // quy tắc sửa trong lúc đang ghi live / tải → xử lý theo thiết lập mới nhất
  rule := FRule;
  SetState(FJob, jsProcessing);
  vars := TStringList.Create;
  outs := TStringList.Create;
  try
    dt := Now;
    title := FJob.Title;
    if Meta <> nil then
    begin
      title := Meta.Get('title', title);
      // giờ của chính video: giờ đăng (timestamp) → giờ bắt đầu live (release_timestamp – video live / vừa hết live) → ngày đăng
      ts := Round(NumOr(Meta.Get('timestamp', ''), 0));
      if ts <= 0 then
        ts := Round(NumOr(Meta.Get('release_timestamp', ''), 0));
      if (not IsLive) and (ts > 0) then
        dt := UniversalTimeToLocal(UnixToDateTime(ts))
      else
      begin
        // chỉ có ngày đăng (không có giờ) → lấy ngày đăng + giờ tải. Ngày đăng của nền tảng theo múi giờ của họ (Facebook: giờ Mỹ):
        // video mới (lệch ≤ 1 ngày so với hôm nay – VD live 7h sáng VN = chiều hôm trước giờ Mỹ) → dùng hẳn ngày giờ tải trên máy,
        // không ghép "28/12 + 07h39" khi thực tế là 07h39 ngày 29/12
        s := Meta.Get('upload_date', '');
        if (not IsLive) and (Length(s) = 8) then
        begin
          ud := EncodeDate(StrToIntDef(Copy(s, 1, 4), 2000), EnsureRange(StrToIntDef(Copy(s, 5, 2), 1), 1, 12),
            EnsureRange(StrToIntDef(Copy(s, 7, 2), 1), 1, 28 + 3 * Ord(StrToIntDef(Copy(s, 5, 2), 1) <> 2)));
          if Abs(Trunc(ud) - Trunc(Now)) > 1 then
            dt := ud + Frac(Now);
        end;
      end;
    end;
    if IsLive then
      dt := FJob.Started;
    if (title = '') or (title = FJob.Url) then
      title := IfThen(IsLive, 'Live', 'Video');
    JobMgr.Lock;
    FJob.Title := title;
    JobMgr.Unlock;
    vars.Values['platform'] := PlatformNames[FJob.Platform];
    if IsThreadsUrl(FJob.Url) then
      vars.Values['platform'] := 'Threads';   {noi18n}
    vars.Values['channel'] := IfThen(FJob.ChannelName <> '', FJob.ChannelName,
      IfThen(Meta <> nil, Meta.Get('uploader', Meta.Get('channel', '')), ''));
    if vars.Values['channel'] = '' then
      vars.Values['channel'] := _('Khác');
    vars.Values['group'] := FJob.Group;
    vars.Values['title'] := title;
    vars.Values['id'] := IfThen(Meta <> nil, Meta.Get('id', ''), '');
    vars.Values['date'] := FormatDateTime('yyyy-mm-dd', dt);
    vars.Values['time'] := FormatDateTime('hh"h"nn', dt);
    vars.Values['yyyy'] := FormatDateTime('yyyy', dt);
    vars.Values['mm'] := FormatDateTime('mm', dt);
    vars.Values['dd'] := FormatDateTime('dd', dt);
    vars.Values['hh'] := FormatDateTime('hh', dt);
    vars.Values['nn'] := FormatDateTime('nn', dt);
    vars.Values['kind'] := IfThen(IsLive, 'Live', 'Video');
    dir := BuildDir(rule.FolderTpl, vars);
    base := SafeFileName(ExpandTpl(rule.FileTpl, vars), 150);
    ext := LowerCase(ExtractFileExt(Src));
    // 1. đổi vỏ sang MP4 (bản ghi live là .flv / .ts)
    f := Src;
    if rule.ToMp4 and (FJob.Quality <> qAudio) and (ext <> '.mp4') and (ext <> '.m4a') and
      (IsLive or (FJob.Opts.VideoFormat <> 'mkv')) then
    begin
      SetMsg(FJob, _('Đổi sang MP4…'));
      mp4 := ChangeFileExt(Src, '.mp4');
      if FFRemuxMp4(Src, mp4, err, @ProcStop) then
      begin
        DeleteFile(Src);
        f := mp4;
      end
      else
        JobMgr.Event(_('Không đổi được sang MP4, giữ file gốc: ') + err);
    end;
    ext := ExtractFileExt(f);
    // 1b. bộ xử lý video của quy tắc (chuyển âm thanh, khung dọc, tua nhanh…)
    orig := '';
    tag := '';
    procOk := False;
    if Trim(rule.ProcSpec) <> '' then
    begin
      if ParseSpec(rule.ProcSpec, pst, err) then
      begin
        pst := StepsNoJoin(pst);
        if Length(pst) > 0 then
        begin
          SetMsg(FJob, _('Xử lý video: ') + SpecSummary(rule.ProcSpec));
          tag := SpecTag(pst);
          if ProcessOne(f, pst, ChangeFileExt(f, '') + '.tva-proc', outs, @ProcProg, @ProcStop, err) then
          begin
            procOk := True;
            if rule.ProcKeep then
              orig := f
            else
              DeleteFile(f);
          end
          else
          begin
            outs.Clear;
            JobMgr.Event(_('Xử lý video lỗi, giữ file gốc: ') + err);
          end;
          JobMgr.Lock;
          FJob.Pct := -1;
          JobMgr.Unlock;
        end;
      end
      else
        JobMgr.Event(err);
    end;
    // 2. cắt thành từng phần (live dài nhiều giờ) – chuỗi xử lý đã chạy thì dùng kết quả của nó
    dur := -1;
    if (rule.SplitMin > 0) and not procOk then
      dur := FFDuration(f);
    if procOk then
      // đã có kết quả của bộ xử lý trong outs
    else if (rule.SplitMin > 0) and (dur > rule.SplitMin * 60 + 60) then
    begin
      SetMsg(FJob, Format(_('Chia thành từng phần %d phút…'), [rule.SplitMin]));
      if FFSplit(f, rule.SplitMin, ChangeFileExt(f, '') + '_p', Copy(ext, 2, 9), outs, err) then
        DeleteFile(f)
      else
      begin
        outs.Clear;
        outs.Add(f);
      end;
    end
    else
      outs.Add(f);
    // 3. chuyển vào thư mục lưu trữ theo quy tắc (giữ file gốc → file đã xử lý thêm đuôi " (9x16 1080p)")
    sfx := IfThen(procOk and rule.ProcKeep and (tag <> ''), ' (' + tag + ')', '');
    for i := 0 to outs.Count - 1 do
    begin
      ext := ExtractFileExt(outs[i]);
      if outs.Count > 1 then
        dst := UniqueName(dir + base + sfx + Format(_(' - phần %d'), [i + 1]) + ext)
      else
        dst := UniqueName(dir + base + sfx + ext);
      if not RenameFile(outs[i], dst) then
      begin
        // khác ổ đĩa → chép rồi xóa
        if CopyFileTo(outs[i], dst) then
          DeleteFile(outs[i])
        else
          dst := outs[i];
      end;
      if dst <> outs[i] then
        MoveSrts(outs[i], dst);   // phụ đề tự động (.srt / .vi.srt) đi cùng video
      outs[i] := dst;
    end;
    nUp := outs.Count;    // chỉ tải lên các file kết quả, không tải file gốc giữ lại
    if orig <> '' then
    begin
      dst := UniqueName(dir + base + ExtractFileExt(orig));
      if not RenameFile(orig, dst) then
        if CopyFileTo(orig, dst) then
          DeleteFile(orig)
        else
          dst := orig;
      outs.Add(dst);
    end;
    // 3b. ảnh bìa (.jpg) & phụ đề (.vi.srt…) của yt-dlp → đặt cùng tên file video để trình phát tự nhận
    if outs.Count > 0 then
      MoveSidecars(ExtractFilePath(Src), ChangeFileExt(ExtractFileName(Src), ''),
        ChangeFileExt(outs[IfThen(orig <> '', outs.Count - 1, 0)], ''));   // giữ file gốc → theo file gốc
    // 3c. clip nổi bật sau khi ghi live (Quy tắc › Xử lý thêm sau khi tải) – trước khi tải lên (có thể xoá file sau khi đăng)
    if IsLive and (rule.Highlights > 0) and (nUp > 0) and not JobMgr.Shutdown and not FJob.AbortReq then
      MakeLiveHighlights(outs, nUp, rule, title);
    // 4. tải lên YouTube + ghi lịch sử
    for i := 0 to outs.Count - 1 do
    begin
      JobMgr.Lock;
      FJob.Files.Add(outs[i]);
      JobMgr.Unlock;
      FillChar(h, SizeOf(h), 0);
      h.Time := NowStamp;
      h.Kind := IfThen(IsLive, 'live', IfThen(FJob.Kind = jkPlaylist, 'playlist', 'video'));
      h.Platform := PlatformKeys[FJob.Platform];
      h.Channel := vars.Values['channel'];
      h.Title := title;
      h.Url := IfThen(Meta <> nil, Meta.Get('webpage_url', FJob.Url), FJob.Url);
      if Meta <> nil then
        h.ChannelUrl := Meta.Get('channel_url', Meta.Get('uploader_url', ''));
      h.FilePath := outs[i];
      h.Size := FileSizeOf(outs[i]);
      h.Duration := Round(FFDuration(outs[i]));
      h.Status := 'done';
      h.Group := FJob.Group;
      h.Thumb := HistMakeThumb(FJob.ThumbFile, outs[i]);   // trước khi tải lên (có thể xóa file sau đó)
      if h.Thumb <> '' then
        lastThumb := h.Thumb;
      if i < nUp then
        RefreshUploadRule;   // quy tắc sửa trong lúc ghi live / tải → dùng mẫu tải lên mới nhất
      if (i < nUp) and rule.HasUpload and not JobMgr.Shutdown and not FJob.AbortReq then
      begin
        SetState(FJob, jsUploading);
        FSlot := 0;
        if rule.PostEvery > 0 then
        begin
          FSlot := RuleSlot(rule);
          h.SchedAt := SchedIso(FSlot);
          h.SchedRule := rule.Name;
        end;
        PrepSubs(outs[i], vars);
        // chốt nội dung đăng MỘT lần (biến ngẫu nhiên bốc ở đây) – mọi nơi đăng, thẻ hàng đợi, Lịch sử, lần thử lại dùng chung
        PickRandomVars(vars);   // {random1}… cùng giá trị ở tiêu đề, mô tả, thẻ, chữ ảnh bìa
        utitle := ExpandTpl(rule.UploadTitle, vars);
        if Trim(utitle) = '' then
          utitle := title;
        if nUp > 1 then
          utitle := utitle + Format(' (%d/%d)', [i + 1, nUp]);
        FThumbText := ThumbTextOf(rule.ThumbText, utitle, vars);
        h.PostTitle := utitle;
        h.PostDesc := ExpandTpl(rule.UploadDesc, vars);
        h.PostTags := ExpandTpl(rule.UploadTags, vars);
        SetPost(FJob, h.PostTitle, h.PostDesc, h.PostTags);
        if not UploadAll(outs[i], h.PostTitle, h.PostDesc, h.PostTags,
          rule.DeleteAfterUpload, h.Upload, h.Links, err, h.Deleted, rdests) and (err <> '') then
        begin
          h.Error := err;
          JobMgr.Lock;
          FJob.Error := err;
          JobMgr.Unlock;
          if rdests <> '' then
            QuotaHold(outs[i], h.Time, utitle, rdests, True, h);
        end;
        if FDeferred <> '' then
        begin
          if h.RetryAt = '' then
          begin
            h.RetryAt := SchedIso(FSlot);
            h.RetryRule := rule.Name;
            h.RetryDests := FDeferred;
          end
          else
            h.RetryDests := StringReplace(h.RetryDests + FDeferred, ',,', ',', [rfReplaceAll]);
          SchedEvent(h.PostTitle);
        end
        else if FSlot > 0 then
          SchedEvent(h.PostTitle);
        h.YtAt := FYtAt;
        h.YtAcc := FYtAcc;
        if FCoverKept <> '' then
        begin
          h.Cover := FCoverKept;
          th := HistMakeThumb('', FCoverKept);   // thẻ Lịch sử hiện đúng ảnh bìa đã đăng
          if th <> '' then
          begin
            if h.Thumb <> '' then
              DeleteFile(h.Thumb);
            h.Thumb := th;
          end;
        end;
        h.Views1 := -1;
        h.Views7 := -1;
      end
      else if (i < nUp) and rule.HasUpload and JobMgr.Shutdown then
        h.Error := _('Chưa tải lên (đã thoát app).')
      else if (i < nUp) and rule.HasUpload and FJob.AbortReq then
        h.Error := _('Chưa tải lên (bạn đã dừng).');
      HistAdd(h);
    end;
    // kênh theo dõi: ghi lại lần tải thành công gần nhất (hiện ở thẻ Kênh theo dõi)
    if (outs.Count > 0) and (FJob.ChannelId <> '') then
    begin
      Store.Lock;
      try
        ch := Store.ChannelById(FJob.ChannelId);
        if ch <> nil then
        begin
          ch.LastOk := Now;
          ch.LastOkTitle := h.Title;
          if lastThumb <> '' then
            ch.LastThumb := lastThumb;
        end;
      finally
        Store.Unlock;
      end;
      if ch <> nil then
        Store.Save;
    end;
    SetMsg(FJob, '');
  finally
    vars.Free;
    outs.Free;
  end;
end;

procedure TJobThread.ProcProg(Pct: Double; const M: string);
begin
  JobMgr.Lock;
  try
    FJob.Pct := Pct;
    if M <> '' then
      FJob.Msg := M;
  finally
    JobMgr.Unlock;
  end;
  JobMgr.Changed;
end;

function TJobThread.ProcStop: Boolean;
begin
  // chỉ hủy khi bấm Dừng lúc đang xử lý (hoặc việc xử lý video riêng) – Dừng lúc đang tải / ghi live vẫn xử lý phần đã có
  Result := FJob.AbortReq or JobMgr.Shutdown;
end;

{ tải file có sẵn lên YouTube theo quy tắc (Lịch sử › Tải lên YouTube) – biến mẫu lấy từ bản ghi Lịch sử }
procedure TJobThread.RunUpload;
var
  vars: TStringList;
  f, err, utitle, udesc, utags, yt, links, rdests: string;
  dt: TDateTime;
  del, ok: Boolean;
  hh: THistItem;
begin
  hh := Default(THistItem);
  f := FJob.Inputs[0];
  if not FileExists(f) then
  begin
    SetState(FJob, jsFailed, _('Không tìm thấy file: ') + f);
    Exit;
  end;
  // quy tắc đã bị xoá sau khi thêm việc: không đăng theo quy tắc đầu tiên (nơi đăng / tài khoản khác hẳn)
  if FJob.RuleName <> '' then
  begin
    Store.Lock;
    try
      ok := Store.FindRule(FJob.RuleName) <> nil;
    finally
      Store.Unlock;
    end;
    if not ok then
    begin
      SetState(FJob, jsFailed, Format(_('Quy tắc "%s" đã bị xoá – video chưa tải lên vẫn giữ ở %s (tải lên lại từ Lịch sử).'),
        [FJob.RuleName, f]));
      Exit;
    end;
  end;
  if not FRule.HasUpload then
  begin
    SetState(FJob, jsFailed, Format(_('Quy tắc "%s" chưa chọn nơi đăng (Quy tắc › Sửa › Tải lên YouTube / Đăng lên nền tảng khác).'), [FRule.Name]));
    Exit;
  end;
  if FJob.HistTime = '' then
  begin
    // file chưa có trong Lịch sử (Thư viện, --upload) → ghi một dòng để lưu kết quả đăng, giờ hẹn Lịch đăng, lượt xem
    hh.Time := NowStamp;
    hh.Kind := 'video';
    hh.Platform := 'local';
    hh.Title := FJob.Title;
    hh.Url := f;
    hh.FilePath := f;
    hh.Size := FileSizeOf(f);
    hh.Duration := Round(FFDuration(f));
    hh.Status := 'done';
    HistAdd(hh);
    JobMgr.Lock;
    try
      FJob.HistTime := hh.Time;
    finally
      JobMgr.Unlock;
    end;
    hh := Default(THistItem);
  end;
  vars := TStringList.Create;
  try
    dt := Now;
    if Length(FJob.HistTime) >= 16 then
      dt := EncodeDate(StrToIntDef(Copy(FJob.HistTime, 1, 4), 2000), StrToIntDef(Copy(FJob.HistTime, 6, 2), 1),
        StrToIntDef(Copy(FJob.HistTime, 9, 2), 1)) + EncodeTime(StrToIntDef(Copy(FJob.HistTime, 12, 2), 0),
        StrToIntDef(Copy(FJob.HistTime, 15, 2), 0), 0, 0);
    vars.Values['platform'] := PlatformNames[FJob.Platform];
    vars.Values['channel'] := IfThen(FJob.ChannelName <> '', FJob.ChannelName, _('Khác'));
    vars.Values['group'] := FJob.Group;
    vars.Values['title'] := FJob.Title;
    vars.Values['id'] := '';
    vars.Values['date'] := FormatDateTime('yyyy-mm-dd', dt);
    vars.Values['time'] := FormatDateTime('hh"h"nn', dt);
    vars.Values['yyyy'] := FormatDateTime('yyyy', dt);
    vars.Values['mm'] := FormatDateTime('mm', dt);
    vars.Values['dd'] := FormatDateTime('dd', dt);
    vars.Values['hh'] := FormatDateTime('hh', dt);
    vars.Values['nn'] := FormatDateTime('nn', dt);
    vars.Values['kind'] := 'Video';
    RefreshUploadRule;
    SetState(FJob, jsUploading);
    SetMsg(FJob, ExtractFileName(f));
    // khung giờ đã giao (Lịch đăng) – cả khi đăng tiếp lần trước (hết hạn mức…): không đăng sớm hơn lịch
    FSlot := 0;
    if FJob.SchedAt <> '' then
      SchedParse(FJob.SchedAt, FSlot);
    if FJob.PostTitle <> '' then
    begin
      // đăng tiếp lần trước → đúng nội dung đã chốt
      utitle := FJob.PostTitle;
      udesc := FJob.PostDesc;
      utags := FJob.PostTags;
    end
    else
    begin
      if FJob.SchedAt <> '' then
        SchedParse(FJob.SchedAt, FSlot)   // đã giao giờ trước đó (tới giờ / đăng tiếp) – không giao lại
      else if FRule.PostEvery > 0 then
      begin
        FSlot := RuleSlot(FRule);
        HistSetSched(FJob.HistTime, f, SchedIso(FSlot), FRule.Name);
        JobMgr.Lock;
        FJob.SchedAt := SchedIso(FSlot);
        JobMgr.Unlock;
      end;
      PrepSubs(f, vars);
      // chốt nội dung đăng MỘT lần (biến ngẫu nhiên bốc ở đây)
      PickRandomVars(vars);   // {random1}… cùng giá trị ở tiêu đề, mô tả, thẻ, chữ ảnh bìa
      utitle := ExpandTpl(FRule.UploadTitle, vars);
      if Trim(utitle) = '' then
        utitle := FJob.Title;
      FThumbText := ThumbTextOf(FRule.ThumbText, utitle, vars);
      udesc := ExpandTpl(FRule.UploadDesc, vars);
      utags := ExpandTpl(FRule.UploadTags, vars);
      SetPost(FJob, utitle, udesc, utags);
    end;
    if FThumbText = '' then   // đăng tiếp lần trước: tiêu đề đã chốt, biến còn lại điền lại
      FThumbText := ThumbTextOf(FRule.ThumbText, utitle, vars);
    HistSetPost(FJob.HistTime, f, utitle, udesc, utags);
    // bỏ hẹn đăng lại cũ (VD bấm Đăng ngay trên thẻ hoãn): lần này đăng được thì QueueDueUploads không đăng trùng;
    // vẫn bị hoãn / chờ lịch → QuotaHold / FDeferred ghi lại
    HistSetRetry(FJob.HistTime, f, '', '', '');
    ok := UploadAll(f, utitle, udesc, utags, FJob.DelAfter,
      yt, links, err, del, rdests);
    if (yt <> '') or (links <> '') or (err <> '') then
      HistSetUpload(FJob.HistTime, f, yt, links, err, del);
    if FYtAt <> '' then
      HistSetYt(FJob.HistTime, f, FYtAt, FYtAcc);
    if FCoverKept <> '' then
      HistSetCover(FJob.HistTime, f, FCoverKept);
    if FDeferred <> '' then
    begin
      if rdests <> '' then   // vừa hết hạn mức YouTube: hẹn lại gộp cả nơi chờ lịch đăng
        rdests := StringReplace(rdests + FDeferred, ',,', ',', [rfReplaceAll])
      else
        HistSetRetry(FJob.HistTime, f, SchedIso(FSlot), FRule.Name, FDeferred);
      SchedEvent(utitle);
    end
    else if (FSlot > IncMinute(Now, 15)) and (yt <> '') then
      SchedEvent(utitle);
    if rdests <> '' then
      QuotaHold(f, FJob.HistTime, utitle, rdests, False, hh);
    JobMgr.Lock;
    try
      FJob.Files.Add(f);
      if ok then
        FJob.Pct := 100;
    finally
      JobMgr.Unlock;
    end;
    SetMsg(FJob, '');
    if ok then
      SetState(FJob, jsDone)
    else if FJob.AbortReq then
      SetState(FJob, jsStopped)
    else
      SetState(FJob, jsFailed, err);
  finally
    vars.Free;
  end;
end;

procedure TJobThread.RunProcess;
var
  steps, rest: TProcSteps;
  err, outDir, base, src, joined, tag, f: string;
  outs: TStringList;
  ok: Boolean;
  i: Integer;
  h: THistItem;
begin
  if FindTool('ffmpeg') = '' then
  begin
    SetState(FJob, jsFailed, _('Chưa có ffmpeg – vào Cài đặt › Công cụ để cài.'));
    Exit;
  end;
  if not ParseSpec(FJob.Spec, steps, err) then
  begin
    SetState(FJob, jsFailed, err);
    Exit;
  end;
  for f in FJob.Inputs do
    if not FileExists(f) then
    begin
      SetState(FJob, jsFailed, _('Không tìm thấy file: ') + f);
      Exit;
    end;
  SetState(FJob, jsProcessing);
  rest := StepsNoJoin(steps);
  outDir := FJob.OutDir;
  if outDir = '' then
    outDir := ExtractFilePath(FJob.Inputs[0]);
  outDir := IncludeTrailingPathDelimiter(outDir);
  ForceDirectories(outDir);
  base := ChangeFileExt(ExtractFileName(FJob.Inputs[0]), '');
  src := FJob.Inputs[0];
  joined := '';
  outs := TStringList.Create;
  try
    ok := True;
    // 1. nối nhiều file (joiner)
    if FJob.Inputs.Count > 1 then
    begin
      base := base + Format(_(' (nối %d file)'), [FJob.Inputs.Count]);
      joined := outDir + base + '.tva-join' + IfThen((SpecOutExt(rest, ExtractFileExt(src)) = '.mp4') or
        (Length(rest) = 0), '.mp4', ExtractFileExt(src));
      ProcProg(0, _('Nối các file…'));
      ok := JoinFiles(FJob.Inputs, joined, @ProcProg, @ProcStop, err);
      if ok and (Length(rest) = 0) then
      begin
        f := UniqueName(outDir + base + ExtractFileExt(joined));
        ok := RenameFile(joined, f);
        if ok then
          outs.Add(f);
        joined := '';
      end;
      src := joined;
    end;
    // 2. các bước hình / tiếng / chia phần – một lần chạy ffmpeg
    if ok and (Length(rest) > 0) then
    begin
      tag := SpecTag(rest);
      if FJob.OutName <> '' then
        ok := ProcessOne(src, rest, outDir + SafeFileName(FJob.OutName), outs, @ProcProg, @ProcStop, err)
      else
        ok := ProcessOne(src, rest, outDir + base + IfThen(tag <> '', ' (' + tag + ')', ''), outs, @ProcProg, @ProcStop, err);
    end;
    if joined <> '' then
      DeleteFile(joined);
    if ProcStop then
      SetState(FJob, jsStopped)
    else if not ok then
      SetState(FJob, jsFailed, err)
    else
    begin
      JobMgr.Lock;
      try
        FJob.Files.Assign(outs);
        FJob.Pct := 100;
        FJob.Msg := SpecSummary(FJob.Spec);
      finally
        JobMgr.Unlock;
      end;
      for i := 0 to outs.Count - 1 do
      begin
        FillChar(h, SizeOf(h), 0);
        h.Time := NowStamp;
        h.Kind := 'process';
        h.Platform := 'local';
        h.Channel := '';
        h.Title := IfThen(FJob.UpTitle <> '', FJob.UpTitle, ExtractFileName(outs[i]));
        h.Url := FJob.Inputs[0];
        h.FilePath := outs[i];
        h.Size := FileSizeOf(outs[i]);
        h.Duration := Round(FFDuration(outs[i]));
        h.Status := 'done';
        h.Thumb := HistMakeThumb('', outs[i]);
        HistAdd(h);
        if FJob.UpRule <> '' then
          JobMgr.AddUpload(h, FJob.UpRule, False);   // Xuất & đăng (clip nổi bật)
      end;
      SetState(FJob, jsDone);
    end;
  finally
    outs.Free;
  end;
end;

initialization
  JobMgr := TJobMgr.Create;
  CleanBusyFiles := @JobBusyFiles;

finalization
  JobMgr.Free;
end.
