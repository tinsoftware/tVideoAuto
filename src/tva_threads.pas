{ tVideoAuto – tải video Threads (yt-dlp chưa hỗ trợ): cùng cách bản web (web/src/meta.js) – đọc TRANG NHÚNG công khai
  /@tên/post/<mã>/embed (không đăng nhập, không cookie), lấy bản có độ phân giải cao nhất trong video_versions; link Chia sẻ
  threads.com/share/<mã> → đọc chuyển hướng (hoặc og:url) ra /@tên/post/<mã>. File chỉ lấy từ CDN của Meta (*.cdninstagram.com,
  *.fbcdn.net). Bài riêng tư / cần đăng nhập → báo lỗi, không vượt. Thử: TVA_THREADS_BASE=<máy chủ giả>. Không phụ thuộc LCL. }
unit tva_threads;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

type
  TThreadsPost = record
    Ok: Boolean;
    User, Code: string;     // @tên, mã bài
    Title, Cover: string;
    VideoUrl: string;       // bản cao nhất
    Height: Integer;        // cạnh ngắn (720 = 720p), 0 = không rõ
    PageUrl: string;        // https://www.threads.com/@tên/post/<mã>
    Err: string;
    Permanent: Boolean;     // lỗi do bài (riêng tư, chỉ ảnh…) – không tự thử lại
  end;

function IsThreadsUrl(const Url: string): Boolean;
function ThreadsPost(const Url: string): TThreadsPost;
{ JSON kiểu "--print after_move" của yt-dlp – để ProcessFile đặt tên / thư mục như video khác }
function ThreadsMetaJson(const P: TThreadsPost; const FilePath: string): string;
{ việc tải file (curl): tham số cho TLineProcess }
procedure ThreadsCurlArgs(const VideoUrl, OutFile: string; A: TStrings);
{ cạnh ngắn của video_versions / bỏ giờ đăng dính cuối chữ – dùng chung kiểm thử }
function ThreadsNoStamp(const T: string): string;
function ThreadsParse(const Html: string; out P: TThreadsPost): Boolean;

implementation

uses
  StrUtils, Math, RegExpr, fpjson, tva_sys, tva_model, tva_i18n, tva_polite;

const
  // UA thật của app (không giả trình duyệt): với UA Chrome Threads trả trang khung dựng bằng JavaScript – không có thẻ video
  UA = 'tVideoAuto/1.0 (+https://tinsoftware.net/app/tvideoauto)';

function Base: string;
begin
  Result := GetEnvironmentVariable('TVA_THREADS_BASE');
  if Result = '' then
    Result := 'https://www.threads.com';
end;

function HostOf(const Url: string): string;
var
  s: string;
  p: Integer;
begin
  s := LowerCase(Url);
  p := Pos('://', s);
  if p > 0 then
    Delete(s, 1, p + 2);
  p := Pos('/', s);
  if p > 0 then
    SetLength(s, p - 1);
  p := Pos(':', s);
  if p > 0 then
    SetLength(s, p - 1);
  Result := s;
end;

function IsThreadsUrl(const Url: string): Boolean;
var
  h: string;
begin
  h := HostOf(Url);
  Result := (h = 'threads.net') or (h = 'www.threads.net') or (h = 'threads.com') or (h = 'www.threads.com');
end;

function Match(const Re, S: string; out M1, M2: string): Boolean;
var
  r: TRegExpr;
begin
  M1 := '';
  M2 := '';
  r := TRegExpr.Create(Re);
  try
    Result := r.Exec(S);
    if Result then
    begin
      M1 := r.Match[1];
      if r.SubExprMatchCount >= 2 then
        M2 := r.Match[2];
    end;
  finally
    r.Free;
  end;
end;

{ gỡ các lớp thoát chuỗi JSON / HTML lồng nhau để dò bằng biểu thức thường }
function Flat(const S: string): string;
var
  i: Integer;
begin
  Result := S;
  for i := 1 to 3 do
  begin
    Result := StringReplace(Result, '\\/', '/', [rfReplaceAll]);
    Result := StringReplace(Result, '\/', '/', [rfReplaceAll]);
    Result := StringReplace(Result, '\\u0026', '&', [rfReplaceAll]);
    Result := StringReplace(Result, '\u0026', '&', [rfReplaceAll]);
    Result := StringReplace(Result, '\\"', '"', [rfReplaceAll]);
    Result := StringReplace(Result, '\"', '"', [rfReplaceAll]);
    Result := StringReplace(Result, '&amp;', '&', [rfReplaceAll]);
  end;
end;

function UnHtml(const S: string): string;
var
  r: TRegExpr;
begin
  r := TRegExpr.Create('<[^>]+>');
  try
    Result := r.Replace(S, ' ', False);
  finally
    r.Free;
  end;
  Result := StringReplace(Result, '&amp;', '&', [rfReplaceAll]);
  Result := StringReplace(Result, '&quot;', '"', [rfReplaceAll]);
  Result := StringReplace(Result, '&#39;', '''', [rfReplaceAll]);
  Result := StringReplace(Result, '&#039;', '''', [rfReplaceAll]);
  Result := StringReplace(Result, '&lt;', '<', [rfReplaceAll]);
  Result := StringReplace(Result, '&gt;', '>', [rfReplaceAll]);
  Result := StringReplace(Result, #10, ' ', [rfReplaceAll]);
  while Pos('  ', Result) > 0 do
    Result := StringReplace(Result, '  ', ' ', [rfReplaceAll]);
  Result := Trim(Result);
end;

function ThreadsNoStamp(const T: string): string;
var
  r: TRegExpr;
begin
  r := TRegExpr.Create('\s*\d{1,2}:\d{2}(\s*[AP]M)?\s*·\s*(\d{1,4}[-/.]\d{1,2}[-/.]\d{1,4}|[A-Za-z]{3,9}\.? \d{1,2}, \d{4})\s*$');
  try
    r.ModifierI := True;
    Result := Trim(r.Replace(T, '', False));
  finally
    r.Free;
  end;
end;

function MetaCdn(const Url: string): Boolean;
var
  h: string;
begin
  if GetEnvironmentVariable('TVA_THREADS_BASE') <> '' then
    Exit(StartsText('http', Url));
  h := HostOf(Url);
  Result := StartsText('https://', Url) and (AnsiEndsText('.cdninstagram.com', h) or (h = 'cdninstagram.com') or
    AnsiEndsText('.fbcdn.net', h) or (h = 'fbcdn.net'));
end;

{ link ảnh (thẻ <source> của ảnh trong bài nhiều ảnh) – không phải video }
function MatchesImage(const U: string): Boolean;
var
  q: string;
begin
  q := LowerCase(U);
  if Pos('?', q) > 0 then
    q := Copy(q, 1, Pos('?', q) - 1);
  Result := AnsiEndsText('.jpg', q) or AnsiEndsText('.jpeg', q) or AnsiEndsText('.png', q) or AnsiEndsText('.webp', q);
end;

function ThreadsParse(const Html: string; out P: TThreadsPost): Boolean;
var
  s, blk, one, u, w, h, a, b: string;
  r: TRegExpr;
  best, hh: Integer;
begin
  P := Default(TThreadsPost);
  s := Flat(Html);
  best := -1;
  // video_versions: các bản kích thước của cùng video → bản có cạnh ngắn lớn nhất
  if Match('"video_versions":\[(.*?)\]', s, blk, a) then
  begin
    r := TRegExpr.Create('\{[^{}]*\}');
    try
      if r.Exec(blk) then
        repeat
          one := r.Match[0];
          if Match('"url":"(https?:[^"]+)"', one, u, a) then
          begin
            Match('"width":(\d+)', one, w, a);
            Match('"height":(\d+)', one, h, a);
            hh := Min(StrToIntDef(w, 0), StrToIntDef(h, 0));
            if (hh > best) and MetaCdn(u) then
            begin
              best := hh;
              P.VideoUrl := u;
              P.Height := hh;
            end;
          end;
        until not r.ExecNext;
    finally
      r.Free;
    end;
  end;
  // không có video_versions: link trong thẻ <video src> hoặc <source src> bên trong <video> (trang nhúng kiểu mới) – &amp; → &
  if (P.VideoUrl = '') and Match('<(?:video|source)\b[^>]*?\ssrc="(https?:[^"]+)"', s, u, a) then
  begin
    u := UnHtml(u);
    if MetaCdn(u) and not MatchesImage(u) then
      P.VideoUrl := u;
  end;
  if Match('<video\b[^>]*?\sposter="(https?:[^"]+)"', s, u, a) then
    P.Cover := u
  else if Match('"image_versions2":\{"candidates":\[\{[^\]]*?"url":"(https?:[^"]+)"', s, u, a) then
    P.Cover := u;
  if Match('<span class="BodyTextContainer">([\s\S]*?)</span>\s*</div>', Html, a, b) then
    P.Title := ThreadsNoStamp(UnHtml(a))
  else if Match('"caption":\{[^{}]*?"text":"((?:[^"\\]|\\.)*)"', s, a, b) then
    P.Title := ThreadsNoStamp(UnHtml(StringReplace(a, '\n', ' ', [rfReplaceAll])));
  P.Title := LeftStr(P.Title, 300);
  Result := P.VideoUrl <> '';
end;

function Curl(const Url: string; Follow: Boolean; const WriteOut: string; out Body: string): Integer;
var
  a: array of string;
  st: TSettings;
begin
  Body := '';
  if CurlExe = '' then
    Exit(-1);
  a := ['-sS', '--compressed', '-m', '25', '-A', UA, '-H', 'Accept-Language: en-US,en;q=0.9'];
  if Follow then
    a := Concat(a, ['-L']);
  if WriteOut <> '' then
    a := Concat(a, ['-w', WriteOut]);
  st := Store.Settings;
  if st.Proxy <> '' then
    a := Concat(a, ['-x', st.Proxy]);
  a := Concat(a, [Url]);
  PoliteWait('threads');
  Result := RunCapture(CurlExe, a, Body, 40000);
end;

const
  TAG = '<<tvaurl>>';

{ /@tên/post/<mã> trong chữ → True }
function PostOf(const S: string; out User, Code: string): Boolean;
begin
  Result := Match('/@([\w.]{1,40})/post/([\w-]{5,40})', S, User, Code);
end;

function ThreadsPost(const Url: string): TThreadsPost;
var
  body, eff, u, a, path: string;
  p: Integer;
  ok: Boolean;
begin
  Result := Default(TThreadsPost);
  u := Trim(Url);
  if not PostOf(u, Result.User, Result.Code) then
  begin
    // link Chia sẻ /share/<mã>: theo chuyển hướng (chỉ trong threads) rồi đọc địa chỉ cuối; trang trả thẳng → og:url / canonical
    path := u;
    p := Pos('://', path);
    if p > 0 then
      Delete(path, 1, p + 2);
    p := Pos('/', path);
    if p > 0 then
      path := Copy(path, p, MaxInt)
    else
      path := '/';
    if Curl(Base + path, True, TAG + '%{url_effective}', body) <> 0 then
    begin
      Result.Err := 'Threads: ' + _('không mở được link chia sẻ') + ' ' + Trim(RightStr(body, 160));
      Exit;
    end;
    p := RPos(TAG, body);
    eff := '';
    if p > 0 then
    begin
      eff := Copy(body, p + Length(TAG), MaxInt);
      SetLength(body, p - 1);
    end;
    if not PostOf(eff, Result.User, Result.Code) then
    begin
      if Match('(?:property="og:url"|rel="canonical")[^>]*?(?:content|href)="([^"]+)"', body, a, path) and PostOf(a, Result.User, Result.Code) then
      else if not PostOf(Flat(body), Result.User, Result.Code) then
      begin
        Result.Err := 'Threads: ' + _('link chia sẻ không dẫn tới bài viết (bài riêng tư hoặc cần đăng nhập?)');
        Result.Permanent := True;
        Exit;
      end;
    end;
  end;
  Result.PageUrl := 'https://www.threads.com/@' + Result.User + '/post/' + Result.Code;
  if Curl(Base + '/@' + Result.User + '/post/' + Result.Code + '/embed', True, TAG + '%{http_code}', body) <> 0 then
  begin
    Result.Err := 'Threads: ' + _('không tải được trang bài viết') + ' ' + Trim(RightStr(body, 160));
    Exit;
  end;
  p := RPos(TAG, body);
  if p > 0 then
  begin
    if StrToIntDef(Trim(Copy(body, p + Length(TAG), 5)), 0) = 429 then
    begin
      PoliteBackoff('threads');
      Result.Err := 'Threads: HTTP Error 429: Too Many Requests';
      Exit;
    end;
    SetLength(body, p - 1);
  end;
  PoliteOk('threads');
  a := Result.User;
  path := Result.Code;
  eff := Result.PageUrl;
  ok := ThreadsParse(body, Result);   // ThreadsParse đặt lại cả bản ghi
  Result.User := a;
  Result.Code := path;
  Result.PageUrl := eff;
  if not ok then
  begin
    if (Pos('<img', body) > 0) or (Pos('image_versions2', body) > 0) then
      Result.Err := 'Threads: ' + _('bài viết không có video (chỉ có ảnh / chữ).')
    else
      Result.Err := 'Threads: ' + _('không thấy video công khai – bài riêng tư, đã xoá hoặc cần đăng nhập.');
    Result.Permanent := True;
    Exit;
  end;
  Result.Ok := True;
end;

function ThreadsMetaJson(const P: TThreadsPost; const FilePath: string): string;
var
  o: TJSONObject;
begin
  o := TJSONObject.Create;
  try
    o.Add('filepath', FilePath);
    o.Add('title', IfThen(P.Title <> '', P.Title, 'Threads @' + P.User));
    o.Add('uploader', P.User);
    o.Add('channel', P.User);
    o.Add('id', P.Code);
    o.Add('extractor', 'threads');
    o.Add('webpage_url', P.PageUrl);
    o.Add('thumbnail', P.Cover);
    if P.Height > 0 then
      o.Add('height', P.Height);
    Result := o.AsJSON;
  finally
    o.Free;
  end;
end;

procedure ThreadsCurlArgs(const VideoUrl, OutFile: string; A: TStrings);
var
  st: TSettings;
begin
  A.Clear;
  A.Add('-sS');
  A.Add('-L');
  A.Add('--fail');
  A.Add('-A');
  A.Add(UA);
  st := Store.Settings;
  if st.Proxy <> '' then
  begin
    A.Add('-x');
    A.Add(st.Proxy);
  end;
  if st.RateLimit <> '' then
  begin
    A.Add('--limit-rate');
    A.Add(st.RateLimit);
  end;
  A.Add('-o');
  A.Add(OutFile);
  A.Add(VideoUrl);
end;

end.
