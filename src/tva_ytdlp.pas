{ tVideoAuto – làm việc với yt-dlp: dựng tham số tải, kiểm tra kênh đang live, liệt kê video mới,
  danh sách đã tải (download archive – tránh tải trùng), cài / cập nhật công cụ (yt-dlp, ffmpeg, deno).
  Không phụ thuộc LCL. }
unit tva_ytdlp;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpjson, jsonparser, tva_model;

type
  TLiveState = (lsUnknown, lsOffline, lsLive, lsError);

  TLiveInfo = record
    State: TLiveState;
    Title: string;
    Id: string;
    Message: string;
    Started: Int64;    // giờ bắt đầu phiên live (Unix) – 0 nếu không biết
  end;

  TRecentItem = record
    Id: string;
    Extractor: string;   // khóa trong archive: "tiktok", "youtube"…
    Url: string;
    Title: string;
  end;
  TRecentItems = array of TRecentItem;

  TToolInfo = record
    YtDlp, FFmpeg, Deno: string;      // đường dẫn ('' = chưa có)
    YtDlpVer, FFmpegVer: string;
  end;

  TProgressText = procedure(const Msg: string) of object;

const
  PROG_TAG = '[tvaprog]';
  FILE_TAG = '[tvajson]';
  PRE_TAG = '[tvapre]';     // trước khi tải: ảnh bìa, kênh, tiêu đề (hiện ở hàng đợi)

{ tham số chung: ffmpeg, deno, cookies, proxy, giới hạn tốc độ }
procedure AddCommonArgs(A: TStrings; P: TPlatform);
{ tải video thường / playlist / cả kênh vào WorkDir }
procedure BuildVodArgs(A: TStrings; const Url: string; const O: TDlOpts; P: TPlatform; ToMp4, Playlist: Boolean;
  const WorkDir: string; MaxItems: Integer = 0);
{ ghi livestream vào WorkDir (tên file tạm theo thời điểm bắt đầu) }
procedure BuildLiveArgs(A: TStrings; const Url: string; Q: TQuality; P: TPlatform; const WorkDir, BaseName: string);

function CheckLive(C: TChannel): TLiveInfo;
function CheckLiveUrl(const Url: string; P: TPlatform): TLiveInfo;
{ trang kênh của một video (channel_url / uploader_url); '' nếu không lấy được }
function ChannelUrlOf(const VideoUrl: string): string;
function ListRecent(const Url: string; P: TPlatform; Count: Integer; out Err: string): TRecentItems;

{ lỗi tiếng Anh của yt-dlp / mạng → câu tiếng Việt dễ hiểu (giao diện tiếng Anh: giữ nguyên văn bản gốc).
  Lỗi đã là tiếng Việt / không nhận ra → trả lại như cũ }
function FriendlyErr(const E: string): string;
{ file cookie dùng được cho yt-dlp / curl: file Netscape đúng chuẩn → chính nó; file JSON (Cookie-Editor, EditThisCookie…) hoặc
  cookies.txt thiếu dòng đầu "# Netscape HTTP Cookie File" → chuyển sang DataDir/cookies-converted-<băm đường dẫn>.txt (làm lại khi file gốc đổi);
  không đọc được → '' (bỏ qua cookie thay vì làm hỏng mọi lần tải). Err = lý do khi '' }
function UsableCookiesFile(const Src: string; out Err: string): string;
{ lỗi tạm thời (mạng chập chờn, máy chủ 5xx, tải dở) – tự thử lại được; lỗi do video / quyền / nền tảng chặn (429, 403, bot,
  đăng nhập, riêng tư, đã xoá, không hỗ trợ, thiếu công cụ, ổ đầy) → False, không tự thử lại }
function IsRetryableErr(const E: string): Boolean;
{ lỗi "kênh không live" (yt-dlp / API) – việc ghi live nên là Bỏ qua, không phải Lỗi }
function IsNotLiveErr(const E: string): Boolean;

function ArchiveFile: string;
function ArchiveHas(const Extractor, Id: string): Boolean;
procedure ArchiveAdd(const Extractor, Id: string);

function ToolInfo(WithVersions: Boolean): TToolInfo;
function ToolsReady: Boolean;
{ tải yt-dlp, ffmpeg, deno về ToolsDir (dùng curl có sẵn trong Windows 10+ / macOS) }
function InstallTools(Force: Boolean; Log: TProgressText): Boolean;
{ rclone – chép video lên Google Drive / OneDrive / Dropbox / FTP / SFTP (tải về tools/ khi thêm tài khoản đầu tiên) }
function RcloneExe: string;
function InstallRclone(Log: TProgressText): Boolean;
function UpdateYtDlp(Log: TProgressText): string;

implementation

uses
  {$IFDEF UNIX}BaseUnix,{$ENDIF} StrUtils, Math, zipper, tva_sys, tva_i18n, tva_tiktok, tva_polite;

function UsableCookiesFile(const Src: string; out Err: string): string;
var
  sl, outl: TStringList;
  txt, ln, dom, path, nm, val, flag: string;
  i, n: Integer;
  d: TJSONData;
  arr: TJSONArray;
  o: TJSONObject;
  exp: Int64;
  host, sec, httpOnly: Boolean;
  hsh: LongWord;
begin
  Result := '';
  Err := '';
  if (Src = '') or not FileExists(Src) then
  begin
    Err := _('Không thấy file cookies.');
    Exit;
  end;
  // tên theo đường dẫn file gốc (FNV-1a) – đổi sang file khác không dùng nhầm bản đã chuyển của file cũ
  hsh := 2166136261;
  {$PUSH}{$Q-}{$R-}
  for i := 1 to Length(Src) do
    hsh := (hsh xor Ord(Src[i])) * 16777619;
  {$POP}
  Result := DataDir + 'cookies-converted-' + IntToHex(hsh, 8) + '.txt';
  // đã chuyển và file gốc chưa đổi → dùng lại
  if FileExists(Result) and (FileAge(Result) >= FileAge(Src)) then
    Exit;
  sl := TStringList.Create;
  outl := TStringList.Create;
  try
    try
      sl.LoadFromFile(Src);
    except
      Err := _('Không đọc được file cookies.');
      Exit('');
    end;
    txt := Trim(sl.Text);
    if StartsStr(#$EF#$BB#$BF, txt) then
      Delete(txt, 1, 3);
    // đã đúng chuẩn Netscape → dùng thẳng file gốc
    if StartsStr('# Netscape HTTP Cookie File', txt) or StartsStr('# HTTP Cookie File', txt) then
      Exit(Src);
    outl.Add('# Netscape HTTP Cookie File');
    n := 0;
    if (txt <> '') and (txt[1] in ['[', '{']) then
    begin
      // JSON: mảng cookie (Cookie-Editor, EditThisCookie, J2Team…) hoặc { "cookies": [...] }
      d := nil;
      try
        try
          d := JsonParse(txt);
        except
          d := nil;
        end;
        arr := nil;
        if d is TJSONArray then
          arr := TJSONArray(d)
        else if (d is TJSONObject) and (TJSONObject(d).Find('cookies') is TJSONArray) then
          arr := TJSONArray(TJSONObject(d).Find('cookies'));
        if arr <> nil then
          for i := 0 to arr.Count - 1 do
            if arr.Items[i] is TJSONObject then
            begin
              o := TJSONObject(arr.Items[i]);
              dom := o.Get('domain', '');
              nm := o.Get('name', '');
              if (dom = '') or (nm = '') then
                Continue;
              val := o.Get('value', '');
              path := o.Get('path', '/');
              sec := o.Get('secure', False);
              host := o.Get('hostOnly', False);
              httpOnly := o.Get('httpOnly', False);
              exp := 0;
              if o.Find('expirationDate') <> nil then
                exp := Trunc(o.Get('expirationDate', 0.0))
              else if o.Find('expires') <> nil then
                exp := Trunc(o.Get('expires', 0.0));
              if exp < 0 then
                exp := 0;
              if (not host) and (dom[1] <> '.') then
                dom := '.' + dom;
              flag := IfThen(dom[1] = '.', 'TRUE', 'FALSE');
              outl.Add(IfThen(httpOnly, '#HttpOnly_', '') + dom + #9 + flag + #9 + path + #9 + IfThen(sec, 'TRUE', 'FALSE') + #9 +
                IntToStr(exp) + #9 + nm + #9 + val);
              Inc(n);
            end;
      finally
        d.Free;
      end;
    end
    else
      // cookies.txt thiếu dòng đầu: giữ các dòng 7 cột tách bằng Tab
      for ln in sl do
        if (Length(ln) > 0) and (WordCount(ln, [#9]) >= 6) and ((ln[1] <> '#') or StartsStr('#HttpOnly_', ln)) then
        begin
          outl.Add(TrimRight(ln));
          Inc(n);
        end;
    if n = 0 then
    begin
      Err := _('File cookies không đúng định dạng (cần cookies.txt kiểu Netscape hoặc JSON xuất từ tiện ích Cookie-Editor).');
      Exit('');
    end;
    try
      outl.SaveToFile(Result);
      {$IFDEF UNIX}
      FpChmod(Result, &600);
      {$ENDIF}
    except
      Err := _('Không ghi được file cookies đã chuyển đổi.');
      Result := '';
    end;
  finally
    sl.Free;
    outl.Free;
  end;
end;

{ "ERROR: [tiktok:live] abc: Unable…" → "[tiktok:live] abc: Unable…" (giao diện đã ghi "Lỗi: ") }
function CleanErr(const L: string): string;
begin
  Result := Trim(L);
  if AnsiStartsText('ERROR:', Result) then
    Result := Trim(Copy(Result, 7, MaxInt));
end;

function IsNotLiveErr(const E: string): Boolean;
var
  l: string;
begin
  l := LowerCase(E);
  Result := (Pos('not currently live', l) > 0) or (Pos('is not live', l) > 0) or (Pos('not live now', l) > 0) or
    (Pos('stream is offline', l) > 0) or (Pos('user is offline', l) > 0) or (Pos('channel is offline', l) > 0);
end;

function IsRetryableErr(const E: string): Boolean;
const
  PERM: array[0..42] of string = ('not currently live', 'is not live', 'offline', 'will begin in', 'premieres in', 'scheduled to start',
    'upcoming', 'not a bot', 'confirm your age', 'age-restrict', 'age restrict', 'inappropriate', 'private', 'members',
    'join this channel', 'subscription', 'premium', 'cookies', 'login', 'log in', 'sign in', 'authentication',
    'not available in your', 'geo', 'unavailable', 'removed', 'no longer available', 'deleted', 'does not exist',
    '429', 'too many requests', 'rate-limit', 'rate limit', 'captcha', '403', 'forbidden', '404', 'unsupported url',
    'requested format', 'no video formats', 'no space left', 'disk full', 'not installed');
var
  l, k: string;
begin
  l := LowerCase(E);
  if Trim(l) = '' then
    Exit(False);
  // máy chủ lỗi tạm (5xx) – "503 Service Unavailable" không phải video không còn
  if (Pos('http error 5', l) > 0) or (Pos('internal server error', l) > 0) or (Pos('bad gateway', l) > 0) then
    Exit(True);
  for k in PERM do
    if Pos(k, l) > 0 then
      Exit(False);
  // thiếu công cụ / ổ lưu (thông báo tiếng Việt của app)
  if (Pos('cài đặt › công cụ', l) > 0) or (Pos('ổ lưu', l) > 0) or (Pos('không tìm thấy file', l) > 0) then  {noi18n}
    Exit(False);
  Result := True;
end;

function FriendlyErr(const E: string): string;
var
  l: string;

  function Has(const Keys: array of string): Boolean;
  var
    k: string;
  begin
    for k in Keys do
      if Pos(k, l) > 0 then
        Exit(True);
    Result := False;
  end;

begin
  Result := E;
  if (E = '') or (CurLang = 'en') then
    Exit;
  l := LowerCase(E);
  if IsNotLiveErr(E) then
    Result := _('Kênh hiện không livestream.')
  else if Has(['will begin in', 'premieres in', 'scheduled to start', 'upcoming live']) then
    Result := _('Phiên live / công chiếu chưa bắt đầu.')
  else if Has(['not a bot']) then
    Result := _('YouTube yêu cầu xác minh không phải bot – chọn cookie trình duyệt ở Cài đặt › Đăng nhập & cookies hoặc thử lại sau.')
  else if Has(['confirm your age', 'age-restricted', 'age restricted', 'inappropriate for some users']) then
    Result := _('Video giới hạn độ tuổi – cần cookie của tài khoản đã xác minh tuổi (Cài đặt › Đăng nhập & cookies).')
  else if Has(['private video', 'this video is private', 'is private']) then
    Result := _('Video riêng tư – chỉ tải được bằng tài khoản có quyền xem (cookie).')
  else if Has(['members-only', 'members only', 'join this channel', 'requires a subscription', 'premium']) then
    Result := _('Nội dung dành cho hội viên / trả phí – tVideoAuto không tải nội dung này.')
  else if Has(['does not look like a netscape format cookies file', 'invalid cookies file']) then
    Result := _('File cookies không đúng định dạng Netscape (cookies.txt) – chọn lại ở Cài đặt › Đăng nhập & cookies.')
  else if Has(['login required', 'log in', 'sign in', 'requires authentication', 'use --cookies']) then
    Result := _('Nền tảng yêu cầu đăng nhập – chọn cookie trình duyệt ở Cài đặt › Đăng nhập & cookies.')
  else if Has(['not available in your country', 'geo restrict', 'geo-restrict', 'not available in your region']) then
    Result := _('Video bị chặn ở quốc gia của bạn.')
  else if Has(['video unavailable', 'is unavailable', 'has been removed', 'no longer available', 'been deleted',
    'does not exist']) then
    Result := _('Video không còn (đã bị xóa, ẩn hoặc link sai).')
  else if Has(['http error 429', 'too many requests', 'rate-limit', 'rate limit']) then
    Result := _('Nền tảng báo gọi quá dày (429) – app tạm nghỉ với nền tảng này rồi tự tải lại (Tải lại để thử ngay).')
  else if Has(['http error 403', 'forbidden']) then
    Result := _('Bị từ chối truy cập (403) – cập nhật yt-dlp (Cài đặt › Công cụ) hoặc dùng cookie rồi thử lại.')
  else if Has(['http error 404']) then
    Result := _('Không tìm thấy (404) – link sai hoặc video đã bị xóa.')
  else if Has(['unsupported url']) then
    Result := _('Link này chưa được hỗ trợ.')
  else if Has(['requested format is not available', 'no video formats']) then
    Result := _('Không có định dạng / chất lượng đã chọn – thử chất lượng hoặc hồ sơ khác.')
  else if Has(['no space left', 'disk full']) then
    Result := _('Ổ lưu đã đầy.')
  else if Has(['ffmpeg']) and Has(['not found', 'not installed']) then
    Result := _('Thiếu ffmpeg – vào Cài đặt › Công cụ để cài.')
  else if Has(['timed out', 'timeout', 'connection reset', 'connection refused', 'getaddrinfo', 'name or service not known',
    'network is unreachable', 'unable to download webpage', 'temporary failure in name resolution', 'ssl:']) then
    Result := _('Lỗi mạng – kiểm tra kết nối / proxy rồi thử lại.')
  else if AnsiStartsText('ERROR:', E) then
    Result := _('Lỗi từ yt-dlp: ') + CleanErr(E);
end;

var
  ArchLock: TRTLCriticalSection;

function FormatSel(Q: TQuality): string;
var
  h: string;
begin
  case Q of
    q4320: h := '4320';
    q2160: h := '2160';
    q1440: h := '1440';
    q1080: h := '1080';
    q720: h := '720';
    q480: h := '480';
    q360: h := '360';
  else
    h := '';
  end;
  if Q = qAudio then
    Result := 'ba/b'
  else if h = '' then
    Result := 'bv*+ba/b'
  else
    Result := Format('bv*[height<=%s]+ba/b[height<=%s]/bv*+ba/b', [h, h]);
end;

procedure AddCommonArgs(A: TStrings; P: TPlatform);
var
  t: TToolInfo;
  s: TSettings;
  ck, ckErr, v: string;
begin
  t := ToolInfo(False);
  s := Store.Settings;
  A.Add('--ignore-config');
  A.Add('--no-colors');
  A.Add('--newline');
  A.Add('--encoding');
  A.Add('utf-8');
  if t.FFmpeg <> '' then
  begin
    A.Add('--ffmpeg-location');
    A.Add(ExtractFilePath(t.FFmpeg));
  end;
  // từ 2025.11 yt-dlp cần trình chạy JavaScript (deno) để lấy đủ định dạng YouTube
  if (t.Deno <> '') and (P in [plYouTube, plUnknown]) then
  begin
    A.Add('--js-runtimes');
    A.Add('deno:' + t.Deno);
  end;
  ck := '';
  if s.CookiesFile <> '' then
    ck := UsableCookiesFile(s.CookiesFile, ckErr);   // JSON / thiếu dòng đầu → bản Netscape đã chuyển; hỏng → bỏ qua cookie
  if ck <> '' then
  begin
    A.Add('--cookies');
    A.Add(ck);
  end
  else if (s.CookiesFile = '') and (s.CookiesBrowser = 'app') then
  begin
    // Trình duyệt trong app: cookie ghi ra file mỗi khi tải xong trang
    if FileExists(AppCookiesFile) then
    begin
      A.Add('--cookies');
      A.Add(AppCookiesFile);
    end;
  end
  else if (s.CookiesFile = '') and (s.CookiesBrowser <> '') then
  begin
    A.Add('--cookies-from-browser');
    A.Add(s.CookiesBrowser);
  end;
  for v in YtdlpProxyArgs(s.Proxy) do   // có mật khẩu → file cấu hình 0600, không để trên dòng lệnh
    A.Add(v);
  {$IFDEF WINDOWS}
  A.Add('--windows-filenames');
  {$ENDIF}
end;

procedure BuildVodArgs(A: TStrings; const Url: string; const O: TDlOpts; P: TPlatform; ToMp4, Playlist: Boolean;
  const WorkDir: string; MaxItems: Integer);
var
  Q: TQuality;
begin
  Q := O.Quality;
  AddCommonArgs(A, P);
  if Store.Settings.RateLimit <> '' then
  begin
    A.Add('-r');
    A.Add(Store.Settings.RateLimit);
  end;
  // cả kênh / playlist: nghỉ giữa các yêu cầu và giữa các video (tải hàng trăm video liền mạch dễ bị nền tảng chặn tạm)
  if Playlist and (Store.Settings.RequestGap > 0) then
  begin
    A.Add('--sleep-requests');
    A.Add('1');
    A.Add('--sleep-interval');
    A.Add(IntToStr(Store.Settings.RequestGap));
    A.Add('--max-sleep-interval');
    A.Add(IntToStr(Store.Settings.RequestGap * 3));
  end;
  A.Add('-f');
  A.Add(FormatSel(Q));
  if Q = qAudio then
  begin
    A.Add('-x');
    A.Add('--audio-format');
    A.Add(O.AudioFormat);
    if O.AudioFormat = 'mp3' then
    begin
      A.Add('--audio-quality');
      A.Add('0');            // MP3 VBR chất lượng cao nhất
    end;
    if O.AudioFormat <> 'wav' then
    begin
      A.Add('--embed-thumbnail');   // ảnh bìa trong file nhạc
      A.Add('--embed-metadata');    // tên bài, kênh, ngày
    end;
  end
  else
  begin
    if O.H264 then
    begin
      // cùng độ phân giải thì chọn H.264 + AAC (mở được trên mọi máy, đăng lại không lỗi)
      A.Add('-S');
      A.Add('res,vcodec:h264,acodec:m4a');
    end;
    // định dạng video: tự động = theo quy tắc (Đổi sang MP4); MP4 / MKV = luôn đổi vỏ (không nén lại)
    if O.VideoFormat = 'mkv' then
    begin
      A.Add('--merge-output-format');
      A.Add('mkv');
      A.Add('--remux-video');
      A.Add('mkv');
    end
    else if (O.VideoFormat = 'mp4') or ToMp4 then
    begin
      A.Add('--merge-output-format');
      A.Add('mp4');
      if O.VideoFormat = 'mp4' then
      begin
        A.Add('--remux-video');
        A.Add('mp4');
      end;
    end;
  end;
  // ảnh bìa: lưu .jpg cạnh video (tVideoAuto đổi tên cùng file video)
  if O.Thumbnail then
  begin
    A.Add('--write-thumbnail');
    A.Add('--convert-thumbnails');
    A.Add('jpg');
  end;
  // phụ đề: .srt cạnh video (VLC, trình phát TV tự nhận khi cùng tên)
  if O.SubLangs <> '' then
  begin
    A.Add('--write-subs');
    A.Add('--sub-langs');
    if O.SubLangs = 'all' then
      A.Add('all,-live_chat')
    else
    begin
      A.Add(StringReplace(O.SubLangs, ',', '.*,', [rfReplaceAll]) + '.*');
      A.Add('--write-auto-subs');   // YouTube thường chỉ có phụ đề tự tạo
    end;
    A.Add('--convert-subs');
    A.Add('srt');
  end;
  if Playlist then
    A.Add('--yes-playlist')
  else
    A.Add('--no-playlist');
  if MaxItems > 0 then
  begin
    A.Add('--playlist-end');
    A.Add(IntToStr(MaxItems));
  end;
  A.Add('--download-archive');
  A.Add(ArchiveFile);
  A.Add('--no-overwrites');
  A.Add('--continue');
  A.Add('-P');
  A.Add(WorkDir);
  A.Add('-o');
  A.Add('%(extractor_key)s-%(id)s.%(ext)s');
  A.Add('--progress');
  A.Add('--progress-template');
  A.Add('download:' + PROG_TAG + '%(progress.status)s|%(progress.downloaded_bytes)s|%(progress.total_bytes)s|' +
    '%(progress.total_bytes_estimate)s|%(progress.speed)s|%(progress.eta)s|%(progress.elapsed)s');
  A.Add('--print');
  A.Add('before_dl:' + PRE_TAG + '%(.{thumbnail,channel_url,uploader_url,title,channel,uploader,extractor_key,vcodec})j');
  A.Add('--print');
  A.Add('after_move:' + FILE_TAG + '%(.{id,title,uploader,channel,channel_url,uploader_url,upload_date,timestamp,release_timestamp,duration,webpage_url,extractor_key,ext,filepath,width,height})j');
  A.Add('--');
  A.Add(Url);
end;

procedure BuildLiveArgs(A: TStrings; const Url: string; Q: TQuality; P: TPlatform; const WorkDir, BaseName: string);
begin
  AddCommonArgs(A, P);
  A.Add('-f');
  A.Add(FormatSel(Q));
  // ghi thẳng ra file (không .part) dạng luồng – dừng đột ngột vẫn xem được, đổi sang MP4 sau
  A.Add('--no-part');
  A.Add('--hls-use-mpegts');
  A.Add('--no-playlist');
  A.Add('-P');
  A.Add(WorkDir);
  A.Add('-o');
  A.Add(BaseName + '.%(ext)s');
  A.Add('--progress');
  A.Add('--progress-template');
  A.Add('download:' + PROG_TAG + '%(progress.status)s|%(progress.downloaded_bytes)s|%(progress.total_bytes)s|' +
    '%(progress.total_bytes_estimate)s|%(progress.speed)s|%(progress.eta)s|%(progress.elapsed)s');
  A.Add('--print');
  A.Add('before_dl:' + FILE_TAG + '%(.{id,title,uploader,channel,channel_url,uploader_url,thumbnail,timestamp,webpage_url,extractor_key,ext,width,height})j');
  A.Add('--');
  A.Add(Url);
end;

function ChannelUrlOf(const VideoUrl: string): string;
var
  A: TStringList;
  outp, ln: string;
begin
  Result := '';
  if FindTool('yt-dlp') = '' then
    Exit;
  A := TStringList.Create;
  try
    AddCommonArgs(A, DetectPlatform(VideoUrl));
    A.Add('--skip-download');
    A.Add('--no-playlist');
    A.Add('--no-warnings');
    A.Add('--print');
    A.Add('%(channel_url,uploader_url)s');
    A.Add('--');
    A.Add(VideoUrl);
    if RunCapture(FindTool('yt-dlp'), A.ToStringArray, outp, 45000) = 0 then
      for ln in outp.Split([#10]) do
        if StartsText('http', Trim(ln)) then
          Exit(Trim(ln));
  finally
    A.Free;
  end;
end;

function CheckLiveUrl(const Url: string; P: TPlatform): TLiveInfo;
var
  A: TStringList;
  outp, low, line: string;
  code, i: Integer;
  d: TJSONData;
  lines: TStringArray;
  tt: TTikTokLive;
begin
  Result.State := lsUnknown;
  Result.Title := '';
  Result.Id := '';
  Result.Message := '';
  Result.Started := 0;
  // TikTok: hỏi thẳng API live (yt-dlp đọc trang web, hay báo nhầm "not currently live")
  if (P = plTikTok) and (TikTokUserOf(Url) <> '') then
  begin
    tt := TikTokLiveInfo(TikTokUserOf(Url), qBest);
    if tt.Ok then
    begin
      Result.Title := tt.Title;
      Result.Id := tt.RoomId;
      Result.Started := tt.StartTime;
      if tt.Live then
        Result.State := lsLive
      else
        Result.State := lsOffline;
      Exit;
    end;
    // không có tài khoản / TikTok đang giới hạn tần suất → không hỏi tiếp bằng yt-dlp (càng gọi dày càng bị chặn lâu)
    if tt.NotFound or tt.Limited then
    begin
      Result.State := lsError;
      Result.Message := tt.Err;
      Exit;
    end;
  end;
  if FindTool('yt-dlp') = '' then
  begin
    Result.State := lsError;
    Result.Message := _('Chưa có yt-dlp – vào Cài đặt › Công cụ để cài.');
    Exit;
  end;
  A := TStringList.Create;
  try
    AddCommonArgs(A, P);
    A.Add('--skip-download');
    A.Add('--no-playlist');
    A.Add('--no-warnings');
    A.Add('-J');
    A.Add('--');
    A.Add(Url);
    PoliteWait(PlatformKeys[P]);
    code := RunCapture(FindTool('yt-dlp'), A.ToStringArray, outp, 60000);
  finally
    A.Free;
  end;
  if (code <> 0) and IsRateLimitText(outp) then
    PoliteBackoff(PlatformKeys[P])
  else if code = 0 then
    PoliteOk(PlatformKeys[P]);   // trả lời bình thường → bộ đếm lỗi được xoá sau 30 phút yên ổn (không nghỉ 30 phút mãi)
  low := LowerCase(outp);
  if code = 0 then
  begin
    // dòng JSON là dòng bắt đầu bằng "{"
    lines := outp.Split([#10]);
    for i := High(lines) downto 0 do
    begin
      line := Trim(lines[i]);
      if (line <> '') and (line[1] = '{') then
      begin
        try
          d := JsonParse(line);
        except
          d := nil;
        end;
        if d is TJSONObject then
        begin
          Result.Title := TJSONObject(d).Get('title', '');
          Result.Id := TJSONObject(d).Get('id', '');
          if TJSONObject(d).Get('is_live', False) or (TJSONObject(d).Get('live_status', '') = 'is_live') then
            Result.State := lsLive
          else
            Result.State := lsOffline;   // VD YouTube /live trả về video đã phát xong
        end;
        d.Free;
        Break;
      end;
    end;
    if Result.State = lsUnknown then
      Result.State := lsOffline;
  end
  else if (Pos('not currently live', low) > 0) or (Pos('is offline', low) > 0) or (Pos('not live', low) > 0) or
    (Pos('no live', low) > 0) or (Pos('has ended', low) > 0) or (Pos('will begin', low) > 0) or
    (Pos('unable to find room', low) > 0) or (Pos('premieres in', low) > 0) or (Pos('live event will', low) > 0) or
    (Pos('does not have a live', low) > 0) or (Pos('channel is not', low) > 0) then
    Result.State := lsOffline
  // link luồng trực tiếp (.m3u8 / .flv) trả 404 = luồng đã kết thúc
  else if ((Pos('.m3u8', LowerCase(Url)) > 0) or (Pos('.flv', LowerCase(Url)) > 0)) and
    ((Pos('http error 404', low) > 0) or (Pos('http error 410', low) > 0)) then
    Result.State := lsOffline
  else
  begin
    Result.State := lsError;
    lines := outp.Split([#10]);
    for i := High(lines) downto 0 do
      if Pos('ERROR', lines[i]) > 0 then
      begin
        Result.Message := CleanErr(lines[i]);
        Break;
      end;
    if Result.Message = '' then
      Result.Message := Trim(RightStr(outp, 200));
  end;
end;

function CheckLive(C: TChannel): TLiveInfo;
begin
  Result := CheckLiveUrl(C.LiveUrl, C.Platform);
end;

function ListRecent(const Url: string; P: TPlatform; Count: Integer; out Err: string): TRecentItems;
var
  A: TStringList;
  outp, line: string;
  code, i, n: Integer;
  d: TJSONData;
  lines: TStringArray;
  it: TRecentItem;
begin
  Result := nil;
  Err := '';
  A := TStringList.Create;
  try
    AddCommonArgs(A, P);
    A.Add('--flat-playlist');
    A.Add('--no-warnings');
    A.Add('--playlist-end');
    A.Add(IntToStr(Count));
    A.Add('--print');
    A.Add('%(.{id,ie_key,url,title})j');
    A.Add('--');
    A.Add(Url);
    PoliteWait(PlatformKeys[P]);
    code := RunCapture(FindTool('yt-dlp'), A.ToStringArray, outp, 120000);
  finally
    A.Free;
  end;
  if (code <> 0) and IsRateLimitText(outp) then
    PoliteBackoff(PlatformKeys[P])
  else if code = 0 then
    PoliteOk(PlatformKeys[P]);   // trả lời bình thường → bộ đếm lỗi được xoá sau 30 phút yên ổn (không nghỉ 30 phút mãi)
  lines := outp.Split([#10]);
  n := 0;
  for i := 0 to High(lines) do
  begin
    line := Trim(lines[i]);
    if (line = '') or (line[1] <> '{') then
    begin
      if Pos('ERROR', line) > 0 then
        Err := CleanErr(line);
      Continue;
    end;
    try
      d := JsonParse(line);
    except
      d := nil;
    end;
    if d is TJSONObject then
    begin
      it.Id := TJSONObject(d).Get('id', '');
      it.Extractor := LowerCase(TJSONObject(d).Get('ie_key', ''));
      it.Url := TJSONObject(d).Get('url', '');
      it.Title := TJSONObject(d).Get('title', '');
      if it.Extractor = '' then
        it.Extractor := LowerCase(PlatformKeys[P]);
      if it.Id <> '' then
      begin
        SetLength(Result, n + 1);
        Result[n] := it;
        Inc(n);
      end;
    end;
    d.Free;
  end;
  if (code <> 0) and (n = 0) and (Err = '') then
    Err := Trim(RightStr(outp, 200));
end;

function ArchiveFile: string;
begin
  Result := DataDir + 'archive.txt';
end;

{ archive.txt giữ trong bộ nhớ (danh sách sắp xếp – tra nhị phân); đọc lại chỉ khi file đổi (yt-dlp cũng ghi vào file này) }
var
  ArchCache: TStringList = nil;
  ArchAge: LongInt = -2;
  ArchSize: Int64 = -2;

procedure ArchiveSync;
var
  age: LongInt;
  sz: Int64;
begin
  age := FileAge(ArchiveFile);
  sz := FileSizeOf(ArchiveFile);
  if (ArchCache <> nil) and (age = ArchAge) and (sz = ArchSize) then
    Exit;
  if ArchCache = nil then
  begin
    ArchCache := TStringList.Create;
    ArchCache.Sorted := True;
    ArchCache.Duplicates := dupIgnore;
    ArchCache.CaseSensitive := True;
  end;
  ArchCache.Clear;
  if age <> -1 then
  try
    ArchCache.LoadFromFile(ArchiveFile);
  except
    ArchCache.Clear;   // đang bị ghi dở / khoá → lần sau đọc lại
    age := -2;
  end;
  ArchAge := age;
  ArchSize := sz;
end;

function ArchiveHas(const Extractor, Id: string): Boolean;
var
  i: Integer;
begin
  EnterCriticalSection(ArchLock);
  try
    ArchiveSync;
    Result := ArchCache.Find(LowerCase(Extractor) + ' ' + Id, i);
  finally
    LeaveCriticalSection(ArchLock);
  end;
end;

procedure ArchiveAdd(const Extractor, Id: string);
var
  f: TextFile;
  ok: Boolean;
  sz0: Int64;
begin
  if ArchiveHas(Extractor, Id) then
    Exit;
  EnterCriticalSection(ArchLock);
  try
    sz0 := Max(0, FileSizeOf(ArchiveFile));
    // ổ đầy / file bị khoá: bỏ qua (lần sau chống trùng theo Lịch sử / Hàng đợi), không văng lỗi giữa việc tải
    AssignFile(f, ArchiveFile);
    {$I-}
    if FileExists(ArchiveFile) then
      Append(f)
    else
      Rewrite(f);
    ok := IOResult = 0;
    if ok then
    begin
      WriteLn(f, LowerCase(Extractor) + ' ' + Id);
      CloseFile(f);
      ok := IOResult = 0;
    end;
    if ok and (ArchCache <> nil) then
    begin
      ArchCache.Add(LowerCase(Extractor) + ' ' + Id);
      // file chỉ lớn thêm đúng dòng vừa ghi → bộ nhớ khớp file; yt-dlp cũng vừa ghi thêm → đọc lại lần sau (không sót id)
      if FileSizeOf(ArchiveFile) = sz0 + Length(LowerCase(Extractor) + ' ' + Id) + Length(LineEnding) then
      begin
        ArchAge := FileAge(ArchiveFile);
        ArchSize := FileSizeOf(ArchiveFile);
      end
      else
        ArchAge := -2;
    end;
    {$I+}
  finally
    LeaveCriticalSection(ArchLock);
  end;
end;

function FirstLine(const S: string): string;
var
  p: Integer;
begin
  Result := Trim(S);
  p := Pos(#10, Result);
  if p > 0 then
    Result := Trim(Copy(Result, 1, p - 1));
end;

function ToolInfo(WithVersions: Boolean): TToolInfo;
var
  o: string;
begin
  Result.YtDlp := FindTool('yt-dlp');
  Result.FFmpeg := FindTool('ffmpeg');
  Result.Deno := FindTool('deno');
  Result.YtDlpVer := '';
  Result.FFmpegVer := '';
  if not WithVersions then
    Exit;
  if (Result.YtDlp <> '') and (RunCapture(Result.YtDlp, ['--version'], o, 30000) = 0) then
    Result.YtDlpVer := FirstLine(o);
  if (Result.FFmpeg <> '') and (RunCapture(Result.FFmpeg, ['-version'], o, 15000) = 0) then
  begin
    o := FirstLine(o);
    // "ffmpeg version 7.1-full_build-www.gyan.dev Copyright…" → "7.1-full_build-www.gyan.dev"
    if Pos('version ', o) > 0 then
      o := Copy(o, Pos('version ', o) + 8, MaxInt);
    if Pos(' ', o) > 0 then
      o := Copy(o, 1, Pos(' ', o) - 1);
    Result.FFmpegVer := o;
  end;
end;

function ToolsReady: Boolean;
var
  t: TToolInfo;
begin
  t := ToolInfo(False);
  Result := (t.YtDlp <> '') and (t.FFmpeg <> '');
end;

function Curl: string;
begin
  Result := FindTool('curl');
  {$IFDEF WINDOWS}
  if Result = '' then
    Result := GetEnvironmentVariable('SystemRoot') + '\System32\curl.exe';
  {$ENDIF}
end;

function Fetch(const Url, Dest: string; Log: TProgressText): Boolean;
var
  o: string;
begin
  if Assigned(Log) then
    Log(Format(_('Đang tải %s …'), [Url]));
  // kết nối đứng yên 2 phút → dừng (trước đây treo hộp Cài công cụ không thời hạn khi mạng rớt giữa chừng)
  Result := (RunCapture(Curl, ['-L', '--fail', '--retry', '3', '-sS', '--connect-timeout', '30',
    '--speed-limit', '1', '--speed-time', '120', '-o', Dest, Url], o, 0) = 0) and
    (FileSizeOf(Dest) > 0);
  if (not Result) and Assigned(Log) then
    Log(_('Lỗi tải: ') + Trim(o));
end;

{ giải nén Wanted (tên file, bỏ qua thư mục) từ Zip vào ToolsDir }
function UnzipPick(const Zip: string; const Wanted: array of string; Log: TProgressText): Boolean;
var
  uz: TUnZipper;
  tmp, w, f: string;
  sr: TSearchRec;
  found: Integer;

  procedure Scan(const Dir: string);
  var
    s: TSearchRec;
    ww: string;
  begin
    if FindFirst(Dir + '*', faAnyFile, s) = 0 then
    try
      repeat
        if (s.Name = '.') or (s.Name = '..') then
          Continue;
        if (s.Attr and faDirectory) <> 0 then
          Scan(Dir + s.Name + PathDelim)
        else
          for ww in Wanted do
            if SameText(s.Name, ww) then
            begin
              if FileExists(ToolsDir + ww) then
                DeleteFile(ToolsDir + ww);
              if RenameFile(Dir + s.Name, ToolsDir + ww) then
                Inc(found);
            end;
      until FindNext(s) <> 0;
    finally
      FindClose(s);
    end;
  end;

begin
  tmp := ToolsDir + 'unzip' + PathDelim;
  ForceDirectories(tmp);
  uz := TUnZipper.Create;
  try
    uz.FileName := Zip;
    uz.OutputPath := tmp;
    uz.Examine;
    uz.UnZipAllFiles;
  finally
    uz.Free;
  end;
  found := 0;
  Scan(tmp);
  // dọn thư mục tạm
  f := tmp;
  if FindFirst(f + '*', faAnyFile, sr) = 0 then
    FindClose(sr);
  {$IFDEF WINDOWS}
  RunCapture('cmd', ['/c', 'rmdir', '/s', '/q', tmp], w, 30000);
  {$ELSE}
  RunCapture('rm', ['-rf', tmp], w, 30000);
  {$ENDIF}
  DeleteFile(Zip);
  Result := found = Length(Wanted);
  if (not Result) and Assigned(Log) then
    Log(_('Không tìm thấy đủ file trong gói tải về.'));
end;

procedure MakeExec(const FN: string);
{$IFNDEF WINDOWS}
var
  o: string;
{$ENDIF}
begin
  {$IFNDEF WINDOWS}
  RunCapture('chmod', ['+x', FN], o, 5000);
  {$IFDEF DARWIN}
  RunCapture('xattr', ['-d', 'com.apple.quarantine', FN], o, 5000);
  {$ENDIF}
  {$ENDIF}
end;

function InstallTools(Force: Boolean; Log: TProgressText): Boolean;
var
  d, f: string;
begin
  d := ToolsDir;
  Result := True;
  // 1. yt-dlp – bản chạy độc lập (không cần cài Python)
  f := d + ExeName({$IFDEF DARWIN}'yt-dlp_macos'{$ELSE}'yt-dlp'{$ENDIF});
  if Force or not FileExists(f) then
  begin
    {$IF defined(WINDOWS)}
    Result := Fetch('https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp.exe', f, Log) and Result;
    {$ELSEIF defined(DARWIN)}
    Result := Fetch('https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_macos', f, Log) and Result;
    {$ELSE}
    Result := Fetch('https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_linux', f, Log) and Result;
    {$ENDIF}
    MakeExec(f);
  end;
  // 2. ffmpeg + ffprobe – ghép hình & tiếng, đổi vỏ MP4, nối / cắt bản ghi live
  if Force or not FileExists(d + ExeName('ffmpeg')) then
  begin
    {$IF defined(WINDOWS)}
    if Fetch('https://github.com/yt-dlp/FFmpeg-Builds/releases/download/latest/ffmpeg-master-latest-win64-gpl.zip',
      d + 'ffmpeg.zip', Log) then
    begin
      // kèm ffplay.exe – trình phát tua được (Cắt clip / Chia phần); gói không có thì thôi
      UnzipPick(d + 'ffmpeg.zip', ['ffmpeg.exe', 'ffprobe.exe', 'ffplay.exe'], nil);
      if not (FileExists(d + 'ffmpeg.exe') and FileExists(d + 'ffprobe.exe')) then
      begin
        Result := False;
        if Assigned(Log) then
          Log(_('Không tìm thấy đủ file trong gói tải về.'));
      end;
    end
    else
      Result := False;
    {$ELSEIF defined(DARWIN)}
    if Fetch('https://evermeet.cx/ffmpeg/getrelease/zip', d + 'ffmpeg.zip', Log) then
      Result := UnzipPick(d + 'ffmpeg.zip', ['ffmpeg'], Log) and Result
    else
      Result := False;
    if Fetch('https://evermeet.cx/ffmpeg/getrelease/ffprobe/zip', d + 'ffprobe.zip', Log) then
      UnzipPick(d + 'ffprobe.zip', ['ffprobe'], Log);
    MakeExec(d + 'ffmpeg');
    MakeExec(d + 'ffprobe');
    {$ELSE}
    if FindTool('ffmpeg') = '' then
    begin
      if Assigned(Log) then
        Log(_('Linux: cài ffmpeg bằng trình quản lý gói (VD: sudo apt install ffmpeg).'));
      Result := False;
    end;
    {$ENDIF}
  end;
  // 3. deno – yt-dlp cần để giải mã chữ ký YouTube (không bắt buộc với TikTok)
  if Force or not FileExists(d + ExeName('deno')) then
  begin
    {$IF defined(WINDOWS)}
    if Fetch('https://github.com/denoland/deno/releases/latest/download/deno-x86_64-pc-windows-msvc.zip', d + 'deno.zip', Log) then
      UnzipPick(d + 'deno.zip', ['deno.exe'], Log);
    {$ELSEIF defined(DARWIN)}
    {$IFDEF CPUAARCH64}
    if Fetch('https://github.com/denoland/deno/releases/latest/download/deno-aarch64-apple-darwin.zip', d + 'deno.zip', Log) then
    {$ELSE}
    if Fetch('https://github.com/denoland/deno/releases/latest/download/deno-x86_64-apple-darwin.zip', d + 'deno.zip', Log) then
    {$ENDIF}
    begin
      UnzipPick(d + 'deno.zip', ['deno'], Log);
      MakeExec(d + 'deno');
    end;
    {$ENDIF}
  end;
  if Assigned(Log) then
    Log(IfThen(Result, _('Đã cài đủ công cụ.'), _('Chưa cài đủ công cụ – xem thông báo lỗi phía trên.')));
end;

function RcloneExe: string;
begin
  Result := GetEnvironmentVariable('TVA_RCLONE');   // kiểm thử: rclone giả (tests/fake_rclone.py)
  if Result = '' then
    Result := FindTool('rclone');
end;

function InstallRclone(Log: TProgressText): Boolean;
var
  d, url: string;
begin
  if RcloneExe <> '' then
    Exit(True);
  d := ToolsDir;
  {$IF defined(WINDOWS)}
  url := 'https://downloads.rclone.org/rclone-current-windows-amd64.zip';
  {$ELSEIF defined(DARWIN)}
  {$IFDEF CPUAARCH64}
  url := 'https://downloads.rclone.org/rclone-current-osx-arm64.zip';
  {$ELSE}
  url := 'https://downloads.rclone.org/rclone-current-osx-amd64.zip';
  {$ENDIF}
  {$ELSE}
  url := 'https://downloads.rclone.org/rclone-current-linux-amd64.zip';
  {$ENDIF}
  Result := Fetch(url, d + 'rclone.zip', Log) and UnzipPick(d + 'rclone.zip', [ExeName('rclone')], Log);
  if Result then
    MakeExec(d + ExeName('rclone'));
end;

function UpdateYtDlp(Log: TProgressText): string;
var
  y: string;
begin
  y := FindTool('yt-dlp');
  if y = '' then
  begin
    InstallTools(False, Log);
    Exit(ToolInfo(True).YtDlpVer);
  end;
  // bản tự chạy (exe / macos) tự cập nhật được bằng -U
  RunCapture(y, ['-U'], Result, 180000);
  Result := Trim(Result);
  if Assigned(Log) then
    Log(Result);
end;

initialization
  InitCriticalSection(ArchLock);

finalization
  FreeAndNil(ArchCache);
  DoneCriticalSection(ArchLock);
end.
