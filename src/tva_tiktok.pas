{ tVideoAuto – livestream TikTok không qua trang web.
  yt-dlp (tiktok:live) đọc room_id từ trang https://www.tiktok.com/@user/live; ở nhiều nơi (VD Việt Nam, Windows
  không có curl_cffi để giả trình duyệt) trang trả về bản rút gọn → yt-dlp báo nhầm "The channel is not currently live".
  Ở đây hỏi thẳng API web của TikTok (cùng API trình duyệt dùng):
    1. /api-live/user/room/?uniqueId=<user>  → trạng thái (2 = đang live), roomId, tiêu đề, giờ bắt đầu, link luồng FLV
    2. dự phòng webcast /room/info/?room_id=… → flv_pull_url / hls_pull_url
  Gọi bằng curl (có sẵn trong Windows 10+ / macOS); dùng file cookie (Cài đặt › Đăng nhập & cookies) và proxy nếu có.
  Không vượt đăng nhập / DRM: chỉ đọc luồng công khai mà trình duyệt chưa đăng nhập cũng xem được.
  Không phụ thuộc LCL. }
unit tva_tiktok;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, tva_model;

type
  TTikTokLive = record
    Ok: Boolean;           // gọi được API (False → Err)
    Live: Boolean;
    User: string;          // tên tài khoản (không có @)
    Nick: string;
    RoomId: string;
    Title: string;
    StartTime: Int64;      // giờ bắt đầu phiên live (Unix, giây) – 0 nếu không biết
    StreamUrl: string;     // link FLV / HLS trực tiếp (chỉ khi Live)
    AgeLimited: Boolean;   // live giới hạn độ tuổi (room/info status_code 4003110) – chỉ tài khoản đã đăng nhập lấy được luồng
    Hevc: Boolean;         // link lấy từ hevcStreamData (H.265 – kênh chỉ phát H.265, cần ffmpeg mới để đổi MP4)
    Cover: string;         // ảnh bìa phiên live (hoặc ảnh đại diện)
    NotFound: Boolean;     // tài khoản không tồn tại
    Limited: Boolean;      // TikTok đang giới hạn tần suất (HTTP 429 / captcha / xác minh) → nghỉ rồi thử lại
    Err: string;
  end;

{ "https://www.tiktok.com/@abc/live?enter_from…" / "@abc" → "abc"; '' nếu không phải link TikTok của một tài khoản }
function TikTokUserOf(const UrlOrHandle: string): string;
{ link live của một tài khoản TikTok (dán từ trình duyệt) }
function IsTikTokLiveUrl(const Url: string): Boolean;
{ link trang kênh TikTok (tiktok.com/@tên, không phải /video/, /photo/, /live) }
function IsTikTokProfileUrl(const Url: string): Boolean;
{ link rút gọn của nút Chia sẻ trong app TikTok: vt.tiktok.com/…, vm.tiktok.com/…, tiktok.com/t/… }
function IsTikTokShortUrl(const Url: string): Boolean;
{ mở link rút gọn (theo chuyển hướng, tối đa 6 lần, không tải nội dung) → link thật; lỗi / không chuyển hướng → trả lại Url }
function ExpandShortUrl(const Url: string): string;
function TikTokLiveUrl(const User: string): string;
function TikTokLiveInfo(const User: string; Q: TQuality): TTikTokLive;
{ JSON giống "--print before_dl" của yt-dlp – để đặt tên file / thư mục như khi yt-dlp tự ghi }
function TikTokMetaJson(const L: TTikTokLive): string;

{ file cookie TikTok (Cài đặt › Đăng nhập & cookies) – '' = không có; dùng cả khi tải thẳng file từ extension }
function TikCookieFile: string;

implementation

uses
  {$IFDEF UNIX}BaseUnix,{$ENDIF} StrUtils, fpjson, jsonparser, tva_sys, tva_i18n, tva_polite, tva_ytdlp;

const
  UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

function TikTokUserOf(const UrlOrHandle: string): string;
var
  u: string;
  p, i: Integer;
begin
  Result := '';
  u := Trim(UrlOrHandle);
  if (u <> '') and (u[1] = '@') and (Pos('/', u) = 0) then
    Exit(Copy(u, 2, MaxInt));
  if Pos('tiktok.com/', LowerCase(u)) = 0 then
    Exit;
  p := Pos('/@', u);
  if p = 0 then
    Exit;
  i := p + 2;
  while (i <= Length(u)) and not (u[i] in ['/', '?', '#', '&']) do
    Inc(i);
  Result := Copy(u, p + 2, i - p - 2);
end;

function IsTikTokLiveUrl(const Url: string): Boolean;
var
  low: string;
begin
  low := LowerCase(Url);
  Result := (Pos('tiktok.com/', low) > 0) and (TikTokUserOf(Url) <> '') and
    ((Pos('/live', low) > 0) and (Pos('/video/', low) = 0));
end;

function IsTikTokProfileUrl(const Url: string): Boolean;
var
  low, rest: string;
  p: Integer;
begin
  Result := False;
  low := LowerCase(Trim(Url));
  if (Pos('tiktok.com/@', low) = 0) or (TikTokUserOf(Url) = '') then
    Exit;
  p := Pos('/@', low);
  rest := Copy(low, p + 2 + Length(TikTokUserOf(Url)), MaxInt);   // phần sau @tên
  p := Pos('?', rest);
  if p > 0 then
    SetLength(rest, p - 1);
  Result := (rest = '') or (rest = '/');
end;

function IsTikTokShortUrl(const Url: string): Boolean;
var
  low: string;
begin
  low := LowerCase(Trim(Url));
  Result := StartsStr('https://vt.tiktok.com/', low) or StartsStr('https://vm.tiktok.com/', low) or
    StartsStr('http://vt.tiktok.com/', low) or StartsStr('http://vm.tiktok.com/', low) or
    (Pos('tiktok.com/t/', low) > 0);
end;

function ExpandShortUrl(const Url: string): string;
var
  hop: Integer;
  o, nxt: string;
  st: TSettings;
  a: array of string;
begin
  Result := Trim(Url);
  if CurlExe = '' then
    Exit;
  st := Store.Settings;
  for hop := 1 to 6 do
  begin
    // đã tới link có @tên (trang kênh / video / live) → đủ, không tải trang TikTok
    if (hop > 1) and (Pos('tiktok.com/@', LowerCase(Result)) > 0) then
      Exit;
    // chỉ đọc địa chỉ chuyển hướng của từng bước (không theo -L, không lưu nội dung)
    a := ['-sS', '-o', {$IFDEF WINDOWS}'NUL'{$ELSE}'/dev/null'{$ENDIF}, '-m', '15', '-A', UA, '-w', '%{redirect_url}'];
    a := Concat(a, CurlProxyArgs(st.Proxy));
    a := Concat(a, [Result]);
    if Pos('tiktok.com', LowerCase(Result)) > 0 then
      PoliteWait('tiktok');
    if RunCapture(CurlExe, a, o, 20000) <> 0 then
      Exit;
    nxt := Trim(o);
    if (nxt = '') or not (StartsText('http://', nxt) or StartsText('https://', nxt)) or (nxt = Result) then
      Exit;
    Result := nxt;
  end;
end;

function TikTokLiveUrl(const User: string): string;
begin
  Result := 'https://www.tiktok.com/@' + User + '/live';
end;

function UrlEnc(const S: string): string;
const
  Safe = ['A'..'Z', 'a'..'z', '0'..'9', '-', '_', '.', '~'];
var
  i: Integer;
begin
  Result := '';
  for i := 1 to Length(S) do
    if S[i] in Safe then
      Result := Result + S[i]
    else
      Result := Result + '%' + IntToHex(Ord(S[i]), 2);
end;

const
  HTTP_TAG = #10'__tva_http=';

{ GET → nội dung (JSON); '' nếu lỗi (Err). Limited = máy chủ báo gọi quá dày (429 / captcha). }
{ máy chủ TikTok – kiểm thử thay bằng máy chủ giả: TVA_TIKTOK_WEB / TVA_TIKTOK_WEBCAST }
function TikWeb: string;
begin
  Result := GetEnvironmentVariable('TVA_TIKTOK_WEB');
  if Result = '' then
    Result := 'https://www.tiktok.com';   {noi18n}
end;

function TikWebcast: string;
begin
  Result := GetEnvironmentVariable('TVA_TIKTOK_WEBCAST');
  if Result = '' then
    Result := 'https://webcast.tiktok.com';   {noi18n}
end;

var
  GJarLock: TRTLCriticalSection;
  GJarTried: TDateTime = 0;

{ file cookie cho các lần gọi API TikTok – cùng nguồn với yt-dlp (Cài đặt › Đăng nhập & cookies):
  cookies.txt → Trình duyệt trong app (AppCookiesFile) → trình duyệt đã chọn: yt-dlp đọc cookie của trình duyệt rồi ghi ra
  DataDir/cookies-<trình duyệt>.txt (làm mới mỗi 6 giờ). Cần cho live giới hạn độ tuổi (18+) – TikTok chỉ đưa luồng cho tài khoản đã đăng nhập. }
function TikCookieFile: string;
var
  st: TSettings;
  jar, o, y: string;
begin
  Result := '';
  st := Store.Settings;
  if st.CookiesFile <> '' then
    Exit(UsableCookiesFile(st.CookiesFile, o));   // JSON / thiếu dòng đầu → bản Netscape đã chuyển
  if st.CookiesBrowser = '' then
    Exit;
  if st.CookiesBrowser = 'app' then
  begin
    if FileExists(AppCookiesFile) then
      Result := AppCookiesFile;
    Exit;
  end;
  jar := DataDir + 'cookies-' + SafeFileName(st.CookiesBrowser, 20) + '.txt';
  EnterCriticalSection(GJarLock);
  try
    if FileExists(jar) and (Now - FileDateToDateTime(FileAge(jar)) < 6 / 24) then
      Exit(jar);
    y := FindTool('yt-dlp');
    if (y <> '') and (Now - GJarTried > 30 / 1440) then
    begin
      GJarTried := Now;
      // yt-dlp nạp cookie trình duyệt rồi ghi cả bộ ra file --cookies khi thoát (trang chính TikTok, không tải gì)
      RunCapture(y, ['--cookies-from-browser', st.CookiesBrowser, '--cookies', jar, '--skip-download', '--no-warnings', '--simulate',
        '--flat-playlist', '-I', '1', 'https://www.tiktok.com/@tiktok'], o, 90000);   {noi18n}
      {$IFDEF UNIX}
      if FileExists(jar) then
        FpChmod(jar, &600);
      {$ENDIF}
    end;
    if FileExists(jar) then
      Result := jar;
  finally
    LeaveCriticalSection(GJarLock);
  end;
end;

function HttpGet(const Url: string; out Err: string; out Limited: Boolean): string;
var
  pv: string;
  a: array of string;
  procedure Add(const V: string);
  begin
    SetLength(a, Length(a) + 1);
    a[High(a)] := V;
  end;
var
  code, p, http: Integer;
  st: TSettings;
  ck: string;
begin
  Err := '';
  Limited := False;
  a := nil;
  Add('-sS');
  Add('-L');
  Add('--compressed');
  Add('-m');
  Add('25');
  Add('-A');
  Add(UA);
  Add('-H');
  Add('Referer: https://www.tiktok.com/');
  Add('-H');
  Add('Accept-Language: en-US,en;q=0.9');
  st := Store.Settings;
  // cookie đăng nhập (Netscape) – cùng nguồn yt-dlp dùng; curl chỉ đọc (-b), không ghi lại
  ck := TikCookieFile;
  if ck <> '' then
  begin
    Add('-b');
    Add(ck);
  end;
  for pv in CurlProxyArgs(st.Proxy) do
    Add(pv);
  Add('-w');
  Add(HTTP_TAG + '%{http_code}');
  Add(Url);
  if CurlExe = '' then
  begin
    Err := 'curl?';
    Exit('');
  end;
  // đang nghỉ sau khi bị giới hạn (429 / captcha): không gọi thêm – hỏi tiếp chỉ kéo dài thời gian bị chặn
  if PoliteBlockedNow('tiktok') then
  begin
    Limited := True;
    Err := 'TikTok: ' + _('đang giới hạn tần suất (gọi quá dày) – tạm nghỉ rồi thử lại');
    Exit('');
  end;
  // giãn cách các lần gọi TikTok (cả app dùng chung) – tránh dồn nhiều yêu cầu cùng lúc
  PoliteWait('tiktok');
  code := RunCapture(CurlExe, a, Result, 40000);
  http := 0;
  p := RPos(HTTP_TAG, Result);
  if p > 0 then
  begin
    http := StrToIntDef(Trim(Copy(Result, p + Length(HTTP_TAG), 5)), 0);
    SetLength(Result, p - 1);
  end;
  if (http = 429) or (Pos('captcha', LowerCase(LeftStr(Result, 2000))) > 0) or
    (Pos('verify', LowerCase(LeftStr(Result, 300))) > 0) then
  begin
    Limited := True;
    PoliteBackoff('tiktok');
    Err := 'TikTok: ' + _('đang giới hạn tần suất (gọi quá dày) – tạm nghỉ rồi thử lại');
    Exit('');
  end;
  if code <> 0 then
  begin
    Err := Trim(RightStr(Result, 200));
    if Err = '' then
      Err := 'curl ' + IntToStr(code);
    Exit('');
  end;
  if http >= 400 then
  begin
    Err := Format('TikTok: HTTP %d', [http]);
    Exit('');
  end;
  PoliteOk('tiktok');
end;

function JStr(D: TJSONData; const Path: string): string;
var
  x: TJSONData;
begin
  Result := '';
  if D = nil then
    Exit;
  x := D.FindPath(Path);
  if (x <> nil) and not (x.JSONType in [jtNull, jtObject, jtArray]) then
    Result := x.AsString;
end;

function JInt(D: TJSONData; const Path: string): Int64;
begin
  Result := StrToInt64Def(JStr(D, Path), 0);
end;

{ thứ tự ưu tiên chất lượng luồng TikTok: origin (gốc) > uhd (~1080p) > hd (~720p) > sd (~480p) > ld (~360p) }
function QualityOrder(Q: TQuality): TStringArray;
begin
  case Q of
    q720: Result := ['hd', 'sd', 'ld', 'uhd', 'origin'];
    q480: Result := ['sd', 'ld', 'hd', 'uhd', 'origin'];
    q360: Result := ['ld', 'sd', 'hd', 'uhd', 'origin'];
    qAudio: Result := ['ao', 'ld', 'sd', 'hd', 'uhd', 'origin'];
  else
    Result := ['origin', 'uhd', 'hd', 'sd', 'ld'];
  end;
end;

{ <liveRoom>.<StreamData>.pull_data.stream_data (chuỗi JSON – hevcStreamData có khi là đối tượng): data.<q>.main.flv / hls.
  Không có chất lượng nào trong thứ tự ưu tiên → lấy bất kỳ bản có hình (bỏ "ao" – chỉ tiếng, trừ khi chọn âm thanh) }
function PickFromStreamData(Room: TJSONData; const Path: string; Q: TQuality; out Rank: Integer): string;
var
  node, d, data: TJSONData;
  k: string;
  i: Integer;
begin
  Result := '';
  Rank := MaxInt;   // vị trí trong thứ tự chất lượng (0 = tốt nhất theo lựa chọn) – để so 2 khối luồng
  if Room = nil then
    Exit;
  node := Room.FindPath(Path);
  if node = nil then
    Exit;
  d := nil;
  try
    if node.JSONType = jtString then
    begin
      if node.AsString = '' then
        Exit;
      try
        d := JsonParse(node.AsString);
      except
        Exit;
      end;
    end
    else if node.JSONType = jtObject then
      d := node.Clone
    else
      Exit;
    Rank := 0;
    for k in QualityOrder(Q) do
    begin
      Result := JStr(d, 'data.' + k + '.main.flv');
      if Result = '' then
        Result := JStr(d, 'data.' + k + '.main.hls');
      if Result <> '' then
        Exit;
      Inc(Rank);
    end;
    data := d.FindPath('data');
    if (data <> nil) and (data.JSONType = jtObject) then
      for i := 0 to data.Count - 1 do
        if TJSONObject(data).Names[i] <> 'ao' then
        begin
          Result := JStr(data.Items[i], 'main.flv');
          if Result = '' then
            Result := JStr(data.Items[i], 'main.hls');
          if Result <> '' then
            Exit;
        end;
    Rank := MaxInt;
  finally
    d.Free;
  end;
end;

{ webcast room/info: stream_url.flv_pull_url {FULL_HD1, HD1, SD1, SD2} / hls_pull_url }
procedure FromRoomInfo(var L: TTikTokLive; Q: TQuality);
var
  body, err, k: string;
  d: TJSONData;
  keys: TStringArray;
  lim: Boolean;
begin
  body := HttpGet(TikWebcast + '/webcast/room/info/?aid=1988&room_id=' + UrlEnc(L.RoomId), err, lim);
  if body = '' then
    Exit;
  try
    d := JsonParse(body);
  except
    Exit;
  end;
  try
    if JInt(d, 'status_code') = 4003110 then   // live giới hạn độ tuổi – chưa đăng nhập thì không có luồng
    begin
      L.AgeLimited := True;
      Exit;
    end;
    if JInt(d, 'data.status') = 4 then   // 4 = phiên đã kết thúc
    begin
      L.Live := False;
      Exit;
    end;
    if L.Title = '' then
      L.Title := JStr(d, 'data.title');
    if L.StartTime = 0 then
      L.StartTime := JInt(d, 'data.create_time');
    case Q of
      q720: keys := ['HD1', 'SD1', 'SD2', 'FULL_HD1'];
      q480, q360, qAudio: keys := ['SD1', 'SD2', 'HD1', 'FULL_HD1'];
    else
      keys := ['FULL_HD1', 'HD1', 'SD1', 'SD2'];
    end;
    for k in keys do
    begin
      L.StreamUrl := JStr(d, 'data.stream_url.flv_pull_url.' + k);
      if L.StreamUrl <> '' then
        Exit;
    end;
    L.StreamUrl := JStr(d, 'data.stream_url.hls_pull_url');
    if L.StreamUrl = '' then
      L.StreamUrl := JStr(d, 'data.stream_url.rtmp_pull_url');
  finally
    d.Free;
  end;
end;

var
  GHevcChecked: Boolean = False;
  GHevcOk: Boolean = False;

{ ffmpeg trên máy đọc được FLV H.265 của TikTok (mã codec 12)? Đã thử: bản master (yt-dlp/FFmpeg-Builds – app tự tải
  trên Windows) được, 6.1 của Ubuntu không. Nhận bản "N-…" (master) hoặc từ 8 trở lên; không chắc → dùng H.264 khi có.
  Kiểm thử: TVA_HEVC_FLV=1 / 0 }
function FfmpegReadsHevcFlv: Boolean;
var
  v, e: string;
  major: Integer;
begin
  e := GetEnvironmentVariable('TVA_HEVC_FLV');
  if e <> '' then
    Exit(e = '1');
  if not GHevcChecked then
  begin
    GHevcChecked := True;
    v := ToolInfo(True).FFmpegVer;
    major := StrToIntDef(Copy(v, 1, Pos('.', v + '.') - 1), 0);
    GHevcOk := StartsStr('N-', v) or (major >= 8);
  end;
  Result := GHevcOk;
end;

function TikTokLiveInfo(const User: string; Q: TQuality): TTikTokLive;
var
  body, err, msg, u264, u265: string;
  r264, r265: Integer;
  d: TJSONData;
  st: Int64;
begin
  Result := Default(TTikTokLive);
  Result.User := User;
  if User = '' then
  begin
    Result.Err := 'TikTok: @?';
    Exit;
  end;
  body := HttpGet(TikWeb + '/api-live/user/room/?aid=1988&app_name=tiktok_web&device_platform=web_pc' +
    '&uniqueId=' + UrlEnc(User) + '&sourceType=54', err, Result.Limited);
  if body = '' then
  begin
    Result.Err := err;
    Exit;
  end;
  try
    d := JsonParse(body);
  except
    Result.Err := 'TikTok: ' + LeftStr(Trim(body), 120);
    Exit;
  end;
  try
    msg := JStr(d, 'message');
    if (d.FindPath('data.user') = nil) then
    begin
      if msg = 'user_not_found' then
      begin
        Result.NotFound := True;
        Result.Err := Format(_('TikTok: không tìm thấy tài khoản @%s'), [User]);
      end
      else
        Result.Err := 'TikTok: ' + IfThen(msg <> '', msg, LeftStr(Trim(body), 120));
      Exit;
    end;
    Result.Ok := True;
    Result.Nick := JStr(d, 'data.user.nickname');
    Result.RoomId := JStr(d, 'data.user.roomId');
    st := JInt(d, 'data.liveRoom.status');
    if st = 0 then
      st := JInt(d, 'data.user.status');
    Result.Live := (st = 2) and (Result.RoomId <> '') and (Result.RoomId <> '0');
    if not Result.Live then
      Exit;
    Result.Title := JStr(d, 'data.liveRoom.title');
    Result.Cover := JStr(d, 'data.liveRoom.coverUrl');
    if Result.Cover = '' then
      Result.Cover := JStr(d, 'data.user.avatarMedium');
    Result.StartTime := JInt(d, 'data.liveRoom.startTime');
    // 2 khối luồng: streamData (H.264) · hevcStreamData (H.265 – thường có thêm bản gốc / độ phân giải cao hơn;
    // ffmpeg mới đọc được FLV H.265 của TikTok). Cài đặt TikCodec: 0 = lấy khối có chất lượng gần lựa chọn nhất
    // (bằng nhau thì H.264 – dễ phát hơn) · 1 = H.264 trước, không có mới lấy H.265.
    u264 := PickFromStreamData(d, 'data.liveRoom.streamData.pull_data.stream_data', Q, r264);
    u265 := PickFromStreamData(d, 'data.liveRoom.hevcStreamData.pull_data.stream_data', Q, r265);
    if (u265 <> '') and ((u264 = '') or ((Store.Settings.TikCodec = 0) and (r265 < r264) and FfmpegReadsHevcFlv)) then
    begin
      Result.StreamUrl := u265;
      Result.Hevc := True;
    end
    else
      Result.StreamUrl := u264;
  finally
    d.Free;
  end;
  if Result.StreamUrl = '' then
    FromRoomInfo(Result, Q);
end;

function TikTokMetaJson(const L: TTikTokLive): string;
var
  o: TJSONObject;
begin
  o := TJSONObject.Create;
  try
    o.Add('id', L.RoomId);
    o.Add('title', IfThen(L.Title <> '', L.Title, L.Nick));
    o.Add('uploader', L.User);
    o.Add('channel', IfThen(L.Nick <> '', L.Nick, L.User));
    o.Add('channel_url', 'https://www.tiktok.com/@' + L.User);
    if L.StartTime > 0 then
      o.Add('timestamp', L.StartTime);
    o.Add('webpage_url', TikTokLiveUrl(L.User));
    o.Add('extractor_key', 'TikTokLive');
    o.Add('ext', 'mp4');
    Result := o.AsJSON;
  finally
    o.Free;
  end;
end;

initialization
  InitCriticalSection(GJarLock);

finalization
  DoneCriticalSection(GJarLock);

end.
