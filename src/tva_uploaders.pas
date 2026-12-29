{ tVideoAuto – đăng video lên nền tảng khác ngoài YouTube: Vimeo, Dailymotion, PeerTube, kênh / nhóm Telegram, Facebook Page;
  chép file lên Google Drive / OneDrive / Dropbox / FTP / SFTP qua rclone.
  - Mỗi tài khoản lưu ở DataDir/upload-accounts/<id>.json; mã bí mật (token, khóa API, refresh token) mã hóa bằng Protect
    (Windows: DPAPI). Mật khẩu PeerTube KHÔNG lưu – chỉ dùng một lần để lấy refresh token.
  - Gọi HTTP bằng curl như tva_youtube (không cần kèm OpenSSL). Không phụ thuộc LCL (dùng được ở bản dòng lệnh).
  - Vimeo: token cá nhân (quyền Upload) · tải lên kiểu tus (gửi tiếp được khi đứt mạng).
  - Dailymotion: khóa API riêng (private API key) của Dailymotion Studio + ID kênh – API đang chuyển sang v2 (thử nghiệm).
  - PeerTube: máy chủ + tài khoản; đăng bằng API chuẩn /api/v1/videos/upload.
  - Telegram: bot (mã ở Cài đặt › Telegram hoặc bot riêng) gửi video vào kênh / nhóm – Telegram giới hạn 50 MB / file.
  - Facebook Page: Graph API bằng Meta app của người dùng (mã Page dài hạn); video thường (tải theo phần) hoặc Reels.
  - rclone (tự tải về tools/): cấu hình remote lưu mã hóa trong tài khoản, ghi ra file tạm mỗi lần chạy. }
unit tva_uploaders;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpjson, jsonparser, tva_youtube;

type
  TUpAccount = record
    Id: string;
    Kind: string;        // vimeo | dailymotion | peertube | telegram | facebook | instagram | tiktok | gdrive | onedrive | dropbox | ftp | sftp
    Title: string;       // tên hiển thị (tên tài khoản / kênh)
    Server: string;      // PeerTube: https://máy-chủ · Dailymotion: ID kênh · Telegram: chat (@kenh hoặc -100…) · Facebook: ID Page · FTP/SFTP: máy:cổng
    Extra: string;       // PeerTube: ID kênh đăng · Dailymotion: danh mục · Telegram: @username kênh · Facebook: auto|video|reels · Instagram: ID Page · TikTok: inbox|direct · rclone: "thư mục|1" (1 = link chia sẻ)
    Secret: string;      // đã giải mã: Vimeo token · Dailymotion "key:secret" · PeerTube "clientId:clientSecret:refresh" · Telegram mã bot ('' = bot ở Cài đặt) · Facebook / Instagram mã Page · TikTok "client_key|client_secret|refresh_token" · rclone: thân mục cấu hình [tva]
  end;
  TUpAccounts = array of TUpAccount;
  TAbortFunc = function: Boolean of object;

const
  UP_KINDS: array[0..11] of string = ('vimeo', 'dailymotion', 'peertube', 'telegram', 'facebook', 'instagram', 'tiktok',
    'gdrive', 'onedrive', 'dropbox', 'ftp', 'sftp');
  // TikTok: địa chỉ trả về đăng ký trong app TikTok for Developers (Login Kit › Desktop) – cổng cố định
  TIKTOK_PORT = 47890;
  TIKTOK_REDIRECT = 'http://localhost:47890/tiktok/';
  TG_MAX_BYTES = 50 * 1024 * 1024;

function UpKindName(const Kind: string): string;
function UpAccounts: TUpAccounts;
function UpAccountById(const Id: string; out A: TUpAccount): Boolean;
function UpAccountLabel(const A: TUpAccount): string;   // "Vimeo – Tên"
procedure UpSaveAccount(var A: TUpAccount);
procedure UpRemoveAccount(const Id: string);
{ kiểm tra thông tin đăng nhập, điền Title / Extra / Secret. PeerTube: User + Pass (không lưu mật khẩu). }
function UpConnect(var A: TUpAccount; const User, Pass: string; out Err: string; Abort: TAbortFunc = nil): Boolean;
{ loại chép file qua rclone (Drive / OneDrive / Dropbox / FTP / SFTP) – link đăng là chỗ lưu, chỉ là link web khi bật chia sẻ }
function IsRcloneKind(const Kind: string): Boolean;
function IsCloudKind(const Kind: string): Boolean;
{ đăng một file; Url = link video trên nền tảng }
{ tiêu đề thật sự gửi lên nền tảng (đã cắt theo giới hạn của nền tảng); '' = nơi chép file, không có tiêu đề (Drive / FTP…) }
function UpPostedTitle(const Kind, Title: string): string;
function UpUpload(const A: TUpAccount; const FileName, Title, Desc, Tags, Privacy: string; OnPct: TPctEvent;
  Abort: TAbortFunc; out Url, Err: string; const Cover: string = ''; CoverMs: Int64 = -1): Boolean;
{ ảnh bìa khi đăng (Cover = JPG, CoverMs = mốc giây khung đẹp nhất – ms): Vimeo / PeerTube / Facebook Page (video) / Telegram gửi ảnh;
  TikTok (đăng thẳng) / Instagram Reels chỉ nhận mốc thời gian (video_cover_timestamp_ms / thumb_offset).
  Ảnh bìa lỗi không làm hỏng việc đăng – lý do đọc ở UpCoverNote (luồng gọi UpUpload); '' = đã đặt / không cần }
function UpCoverNote: string;
{ "Vimeo, PeerTube…" – nền tảng nhận ảnh bìa riêng (file) / mốc thời gian }
function UpTakesCoverFile(const Kind: string): Boolean;
function UpTakesCoverTime(const Kind: string): Boolean;

implementation

uses
  StrUtils, Math, tva_sys, tva_model, tva_i18n, tva_ytdlp, tva_proc;

{ kiểm thử: TVA_VIMEO_API / TVA_DM_API = máy chủ giả (tests/fake_upload.py) }
function VIMEO_API: string;
begin
  Result := GetEnvironmentVariable('TVA_VIMEO_API');
  if Result = '' then
    Result := 'https://api.vimeo.com';
end;

function DM_API: string;
begin
  Result := GetEnvironmentVariable('TVA_DM_API');
  if Result = '' then
    Result := 'https://partner.api.dailymotion.com';
end;

function AccDir: string;
begin
  Result := DataDir + 'upload-accounts' + PathDelim;
  ForceDirectories(Result);
end;

threadvar
  TvCover: string;
  TvCoverMs: Int64;
  TvCoverNote: string;

function UpCoverNote: string;
begin
  Result := TvCoverNote;
end;

function UpTakesCoverFile(const Kind: string): Boolean;
begin
  Result := (Kind = 'vimeo') or (Kind = 'peertube') or (Kind = 'facebook') or (Kind = 'telegram');
end;

function UpTakesCoverTime(const Kind: string): Boolean;
begin
  Result := (Kind = 'tiktok') or (Kind = 'instagram');
end;

function NullDev: string;
begin
  {$IFDEF WINDOWS}Result := 'NUL';{$ELSE}Result := '/dev/null';{$ENDIF}
end;

function TmpName(const Tag, Ext: string): string;
begin
  Result := DataDir + 'up-' + Tag + '-' + RandomToken(6) + Ext;
end;

function ProxyArgs: TStringArray;
begin
  Result := nil;
  if Store.Settings.Proxy <> '' then
    Result := CurlProxyArgs(Store.Settings.Proxy);
end;

function UpKindName(const Kind: string): string;
begin
  case Kind of
    'vimeo': Result := 'Vimeo';
    'dailymotion': Result := 'Dailymotion';
    'peertube': Result := 'PeerTube';
    'telegram': Result := 'Telegram';
    'facebook': Result := 'Facebook';
    'instagram': Result := 'Instagram';
    'tiktok': Result := 'TikTok';
    'gdrive': Result := 'Google Drive';
    'onedrive': Result := 'OneDrive';
    'dropbox': Result := 'Dropbox';
    'ftp': Result := 'FTP';
    'sftp': Result := 'SFTP';
  else
    Result := Kind;
  end;
end;

function UpAccountLabel(const A: TUpAccount): string;
begin
  Result := UpKindName(A.Kind) + ' – ' + IfThen(A.Title <> '', A.Title, A.Server);
end;

{ ---------- lưu / đọc tài khoản ---------- }

function ReadFileText(const FN: string): string;
var
  sl: TStringList;
begin
  sl := TStringList.Create;
  try
    sl.LoadFromFile(FN);
    Result := sl.Text;
  finally
    sl.Free;
  end;
end;

function UpAccounts: TUpAccounts;
var
  sr: TSearchRec;
  d: TJSONData;
  a: TUpAccount;
begin
  Result := nil;
  if FindFirst(AccDir + '*.json', faAnyFile, sr) = 0 then
  try
    repeat
      try
        d := JsonParse(ReadFileText(AccDir + sr.Name));
      except
        d := nil;
      end;
      try
        if d is TJSONObject then
          with TJSONObject(d) do
          begin
            a.Id := Get('id', '');
            a.Kind := Get('kind', '');
            a.Title := Get('title', '');
            a.Server := Get('server', '');
            a.Extra := Get('extra', '');
            a.Secret := Unprotect(Get('secret', ''));
            if (a.Id <> '') and (a.Kind <> '') then
              Insert(a, Result, Length(Result));
          end;
      finally
        d.Free;
      end;
    until FindNext(sr) <> 0;
  finally
    FindClose(sr);
  end;
end;

function UpAccountById(const Id: string; out A: TUpAccount): Boolean;
var
  x: TUpAccount;
begin
  A := Default(TUpAccount);
  for x in UpAccounts do
    if x.Id = Id then
    begin
      A := x;
      Exit(True);
    end;
  Result := False;
end;

procedure UpSaveAccount(var A: TUpAccount);
var
  o: TJSONObject;
begin
  if A.Id = '' then
    A.Id := A.Kind + '-' + FormatDateTime('yymmddhhnnss', Now) + '-' + RandomToken(4);
  A.Id := SafeFileName(A.Id);
  o := TJSONObject.Create;
  try
    o.Add('id', A.Id);
    o.Add('kind', A.Kind);
    o.Add('title', A.Title);
    o.Add('server', A.Server);
    o.Add('extra', A.Extra);
    o.Add('secret', Protect(A.Secret));
    o.Add('saved', NowStamp);
    WriteSecretFile(AccDir + A.Id + '.json', o.FormatJSON);
  finally
    o.Free;
  end;
end;

procedure UpRemoveAccount(const Id: string);
begin
  DeleteFile(AccDir + SafeFileName(Id) + '.json');
end;

{ ---------- HTTP ---------- }

function JStrPath(D: TJSONData; const Path: string; const Def: string = ''): string;
var
  x: TJSONData;
begin
  Result := Def;
  if D = nil then
    Exit;
  x := D.FindPath(Path);
  if (x <> nil) and not (x.JSONType in [jtNull, jtObject, jtArray]) then
    Result := x.AsString;
end;

function ErrText(D: TJSONData; Code: Integer; const Body: string): string;
var
  m: string;
begin
  m := '';
  if D is TJSONObject then
  begin
    m := JStrPath(D, 'error_description');
    if m = '' then m := JStrPath(D, 'developer_message');
    if m = '' then m := JStrPath(D, 'error.message');
    if m = '' then m := JStrPath(D, 'detail');
    if m = '' then m := JStrPath(D, 'description');
    if m = '' then m := JStrPath(D, 'error');
  end;
  if m = '' then
    m := Copy(Trim(Body), 1, 300);
  Result := 'HTTP ' + IntToStr(Code) + IfThen(m <> '', ': ' + m, '');
end;

{ gọi curl với header bí mật trong file (không lộ trên dòng lệnh) }
function Api(const Method, Url, AuthHeader: string; const Extra: array of string; out Code: Integer; out Body: string): TJSONData;
var
  hdr: string;
  a: TStringArray;
  i: Integer;
begin
  hdr := '';
  a := Concat(ProxyArgs, ['-X', Method]);
  if AuthHeader <> '' then
  begin
    hdr := TmpName('hdr', '.txt');
    WriteSecretFile(hdr, AuthHeader);
    a := Concat(a, ['-H', '@' + hdr]);
  end;
  for i := 0 to High(Extra) do
    a := Concat(a, [Extra[i]]);
  a := Concat(a, [Url]);
  try
    Result := CurlJson(a, Code, Body);
  finally
    if hdr <> '' then
      DeleteFile(hdr);
  end;
end;

function PostFormSecret(const Url, Form: string; out Code: Integer; out Body: string): TJSONData;
var
  fn: string;
begin
  fn := TmpName('form', '.txt');
  WriteSecretFile(fn, Form);
  try
    Result := CurlJson(Concat(ProxyArgs, ['-X', 'POST', '-H', 'Content-Type: application/x-www-form-urlencoded',
      '--data-binary', '@' + fn, Url]), Code, Body);
  finally
    DeleteFile(fn);
  end;
end;

{ chạy curl có thanh tiến trình (-#) → OnPct; Abort = True → dừng }
type
  TProg = class
    OnPct: TPctEvent;
    procedure Line(const S: string);
  end;

procedure TProg.Line(const S: string);
var
  p, b: Integer;
  num: string;
begin
  p := RPos('%', S);
  if p = 0 then
    Exit;
  b := p - 1;
  while (b > 0) and (S[b] in ['0'..'9', '.', ',']) do
    Dec(b);
  num := StringReplace(Copy(S, b + 1, p - b - 1), ',', '.', []);
  if (num <> '') and Assigned(OnPct) then
    OnPct(StrToFloatDef(num, 0, DefaultFormatSettings));
end;

function CurlProgress(const Args: array of string; OnPct: TPctEvent; Abort: TAbortFunc): Boolean;
var
  sl: TStringList;
  lp: TLineProcess;
  pg: TProg;
  i: Integer;
begin
  Result := False;
  sl := TStringList.Create;
  pg := TProg.Create;
  try
    pg.OnPct := OnPct;
    sl.Add('-#');
    // kết nối đứng yên 5 phút (kể cả lúc chờ máy chủ trả lời sau byte cuối) → curl tự dừng:
    // không treo việc đăng không thời hạn khi mạng rớt giữa chừng
    sl.AddStrings(['--speed-limit', '1', '--speed-time', '300']);
    for i := 0 to High(Args) do
      sl.Add(Args[i]);
    lp := TLineProcess.Create(Curl, sl);
    try
      lp.OnLine := @pg.Line;
      lp.Start;
      while lp.Pump do
      begin
        if Assigned(Abort) and Abort() then
        begin
          lp.Stop(500);
          Exit(False);
        end;
        Sleep(200);
      end;
      Result := lp.ExitCode = 0;
    finally
      lp.Free;
    end;
  finally
    pg.Free;
    sl.Free;
  end;
end;

function LoadJsonFile(const FN: string; out Body: string): TJSONData;
begin
  Result := nil;
  Body := '';
  if not FileExists(FN) then
    Exit;
  Body := ReadFileText(FN);
  try
    Result := JsonParse(Body);
  except
    Result := nil;
  end;
end;

function HeaderValue(const FN, Name: string): string;
var
  sl: TStringList;
  i: Integer;
begin
  Result := '';
  if not FileExists(FN) then
    Exit;
  sl := TStringList.Create;
  try
    sl.LoadFromFile(FN);
    for i := 0 to sl.Count - 1 do
      if StartsText(Name + ':', sl[i]) then
        Result := Trim(Copy(sl[i], Length(Name) + 2, MaxInt));
  finally
    sl.Free;
  end;
end;

function TagList(const Tags: string; MaxN: Integer): TStringArray;
var
  t: string;
begin
  Result := nil;
  for t in Tags.Split([',']) do
    if (Trim(t) <> '') and (Length(Result) < MaxN) then
      Insert(Trim(t), Result, Length(Result));
end;

function Cut(const S: string; N: Integer): string;
var
  u: UnicodeString;
begin
  u := UTF8Decode(S);   // không phụ thuộc bảng mã mặc định
  if Length(u) > N then
  begin
    Dec(N);
    if (Ord(u[N]) >= $D800) and (Ord(u[N]) <= $DBFF) then
      Dec(N);   // không tách đôi emoji (cặp thay thế UTF-16)
    Result := UTF8Encode(Copy(u, 1, N)) + '…';
  end
  else
    Result := S;
end;

{ ---------- Vimeo ---------- }

const
  VIMEO_ACCEPT = 'Accept: application/vnd.vimeo.*+json;version=3.4';

function VimeoConnect(var A: TUpAccount; out Err: string): Boolean;
var
  d: TJSONData;
  code: Integer;
  body: string;
begin
  d := Api('GET', VIMEO_API + '/me', 'Authorization: bearer ' + A.Secret, ['-H', VIMEO_ACCEPT], code, body);
  try
    Result := (code = 200) and (d is TJSONObject);
    if Result then
      A.Title := JStrPath(d, 'name', 'Vimeo')
    else
      Err := _('Token Vimeo không dùng được – ') + ErrText(d, code, body);
  finally
    d.Free;
  end;
end;

function VimeoUpload(const A: TUpAccount; const FileName, Title, Desc, Tags, Privacy: string; OnPct: TPctEvent;
  Abort: TAbortFunc; out Url, Err: string): Boolean;
var
  o, up, pv: TJSONObject;
  meta, hdrs, link, body, uri, off, view: string;
  d: TJSONData;
  code, tries: Integer;
  size, got: Int64;
  arr: TJSONArray;
  t: string;
begin
  Result := False;
  Url := '';
  size := FileSizeOf(FileName);
  if Privacy = 'public' then view := 'anybody'
  else if Privacy = 'unlisted' then view := 'unlisted'
  else view := 'nobody';
  meta := TmpName('meta', '.json');
  hdrs := TmpName('hdrs', '.txt');
  o := TJSONObject.Create;
  try
    up := TJSONObject.Create;
    up.Add('approach', 'tus');
    up.Add('size', IntToStr(size));
    o.Add('upload', up);
    o.Add('name', Cut(Title, 128));
    o.Add('description', Desc);
    pv := TJSONObject.Create;
    pv.Add('view', view);
    o.Add('privacy', pv);
    WriteSecretFile(meta, o.AsJSON);
  finally
    o.Free;
  end;
  try
    // 1. tạo video + nhận địa chỉ tải lên (tus)
    d := Api('POST', VIMEO_API + '/me/videos', 'Authorization: bearer ' + A.Secret,
      ['-H', VIMEO_ACCEPT, '-H', 'Content-Type: application/json', '--data-binary', '@' + meta], code, body);
    try
      link := JStrPath(d, 'upload.upload_link');
      Url := JStrPath(d, 'link');
      uri := JStrPath(d, 'uri');
      if (code div 100 <> 2) or (link = '') then
      begin
        Err := _('Vimeo từ chối tạo video: ') + ErrText(d, code, body);
        Exit;
      end;
    finally
      d.Free;
    end;
    // 2. gửi file (đứt giữa chừng → hỏi vị trí đã nhận rồi gửi tiếp, tối đa 3 lần)
    got := 0;
    for tries := 1 to 4 do
    begin
      DeleteFile(hdrs);
      CurlProgress(Concat(ProxyArgs, ['-X', 'PATCH', '-H', 'Tus-Resumable: 1.0.0', '-H', 'Upload-Offset: ' + IntToStr(got),
        '-H', 'Content-Type: application/offset+octet-stream', '-C', IntToStr(got), '-T', FileName, '-D', hdrs,
        '-o', NullDev, link]), OnPct, Abort);
      if Assigned(Abort) and Abort() then
      begin
        Err := _('Đã dừng.');
        Exit;
      end;
      off := HeaderValue(hdrs, 'Upload-Offset');
      if off = '' then
      begin
        // hỏi máy chủ đã nhận tới đâu
        DeleteFile(hdrs);
        RunCapture(Curl, Concat(ProxyArgs, ['-sS', '-I', '-H', 'Tus-Resumable: 1.0.0', '-D', hdrs, '-o', NullDev, link]), body, 60000);
        off := HeaderValue(hdrs, 'Upload-Offset');
      end;
      got := StrToInt64Def(off, got);
      if got >= size then
        Break;
    end;
    if got < size then
    begin
      Err := Format(_('Vimeo chưa nhận đủ file (%s / %s).'), [HumanBytes(got), HumanBytes(size)]);
      Exit;
    end;
    // 3. thẻ (không bắt buộc)
    if (uri <> '') and (Length(TagList(Tags, 20)) > 0) then
    begin
      arr := TJSONArray.Create;
      try
        for t in TagList(Tags, 20) do
          arr.Add(TJSONObject.Create(['name', t]));
        WriteSecretFile(meta, arr.AsJSON);
      finally
        arr.Free;
      end;
      Api('PUT', VIMEO_API + uri + '/tags', 'Authorization: bearer ' + A.Secret,
        ['-H', VIMEO_ACCEPT, '-H', 'Content-Type: application/json', '--data-binary', '@' + meta], code, body).Free;
    end;
    if Url = '' then
      Url := 'https://vimeo.com' + StringReplace(uri, '/videos', '', []);
    // 4. ảnh bìa (không bắt buộc): tạo ảnh mới đang dùng (active) → PUT file vào link tải lên
    if (TvCover <> '') and FileExists(TvCover) and (uri <> '') then
    begin
      WriteSecretFile(meta, '{"active":true}');
      d := Api('POST', VIMEO_API + uri + '/pictures', 'Authorization: bearer ' + A.Secret,
        ['-H', VIMEO_ACCEPT, '-H', 'Content-Type: application/json', '--data-binary', '@' + meta], code, body);
      try
        link := JStrPath(d, 'link');
        if (code div 100 <> 2) or (link = '') then
          TvCoverNote := 'Vimeo: ' + ErrText(d, code, body)
        else if RunCapture(Curl, Concat(ProxyArgs, ['-sS', '-X', 'PUT', '-H', 'Content-Type: image/jpeg', '-T', TvCover, '-o', NullDev,
          '-w', '%{http_code}', link]), body, 120000) <> 0 then
          TvCoverNote := 'Vimeo: ' + Trim(body)
        else if not StartsStr('2', Trim(body)) then
          TvCoverNote := 'Vimeo: HTTP ' + Trim(body);
      finally
        d.Free;
      end;
    end;
    Result := True;
  finally
    DeleteFile(meta);
    DeleteFile(hdrs);
  end;
end;

{ ---------- Dailymotion (khóa API riêng, partner API) ---------- }

function DmToken(const A: TUpAccount; out Err: string): string;
var
  d: TJSONData;
  code, p: Integer;
  body, key, sec: string;
begin
  Result := '';
  p := Pos(':', A.Secret);
  key := Copy(A.Secret, 1, p - 1);
  sec := Copy(A.Secret, p + 1, MaxInt);
  d := PostFormSecret(DM_API + '/oauth/v1/token', 'grant_type=client_credentials&client_id=' + UrlEnc(key) +
    '&client_secret=' + UrlEnc(sec) + '&scope=manage_videos', code, body);
  try
    Result := JStrPath(d, 'access_token');
    if Result = '' then
      Err := _('Dailymotion không cấp phiên đăng nhập – kiểm tra khóa API riêng (quyền Manage videos): ') + ErrText(d, code, body);
  finally
    d.Free;
  end;
end;

function DmConnect(var A: TUpAccount; out Err: string): Boolean;
begin
  Result := DmToken(A, Err) <> '';
  if Result and (A.Title = '') then
    A.Title := A.Server;
end;

function DmUpload(const A: TUpAccount; const FileName, Title, Desc, Tags, Privacy: string; OnPct: TPctEvent;
  Abort: TAbortFunc; out Url, Err: string): Boolean;
var
  tok, upUrl, fileUrl, body, resp, id: string;
  d: TJSONData;
  code: Integer;
begin
  Result := False;
  Url := '';
  tok := DmToken(A, Err);
  if tok = '' then
    Exit;
  d := Api('GET', DM_API + '/rest/file/upload', 'Authorization: Bearer ' + tok, [], code, body);
  try
    upUrl := JStrPath(d, 'upload_url');
  finally
    d.Free;
  end;
  if upUrl = '' then
  begin
    Err := _('Dailymotion không cấp địa chỉ tải lên: ') + ErrText(nil, code, body);
    Exit;
  end;
  resp := TmpName('dm', '.json');
  try
    CurlProgress(Concat(ProxyArgs, ['-F', 'file=@"' + FileName + '"', '-o', resp, upUrl]), OnPct, Abort);
    if Assigned(Abort) and Abort() then
    begin
      Err := _('Đã dừng.');
      Exit;
    end;
    d := LoadJsonFile(resp, body);
    try
      fileUrl := JStrPath(d, 'url');
    finally
      d.Free;
    end;
  finally
    DeleteFile(resp);
  end;
  if fileUrl = '' then
  begin
    Err := _('Gửi file lên Dailymotion lỗi: ') + Copy(body, 1, 300);
    Exit;
  end;
  d := Api('POST', DM_API + '/rest/user/' + UrlEnc(A.Server) + '/videos', 'Authorization: Bearer ' + tok,
    ['--form-string', 'url=' + fileUrl, '--form-string', 'title=' + Cut(Title, 255), '--form-string', 'description=' + Desc,
    '--form-string', 'tags=' + string.Join(',', TagList(Tags, 30)), '--form-string', 'channel=' + IfThen(Copy(A.Extra, 1, Pos('|', A.Extra + '|') - 1) <> '', Copy(A.Extra, 1, Pos('|', A.Extra + '|') - 1), 'news'),   // Extra = "danh mục|premium"
    '--form-string', 'published=true', '--form-string', 'private=' + IfThen(Privacy = 'public', 'false', 'true'),
    '--form-string', 'is_created_for_kids=false'], code, body);
  try
    id := JStrPath(d, 'id');
    if id = '' then
    begin
      Err := _('Dailymotion từ chối tạo video: ') + ErrText(d, code, body);
      Exit;
    end;
  finally
    d.Free;
  end;
  Url := 'https://www.dailymotion.com/video/' + id;
  Result := True;
end;

{ ---------- PeerTube ---------- }

function PtSplit(const S: string; out Cid, Csec, Refresh: string): Boolean;
var
  p: TStringArray;
begin
  p := S.Split([#10]);
  Result := Length(p) = 3;
  if Result then
  begin
    Cid := p[0];
    Csec := p[1];
    Refresh := p[2];
  end;
end;

function PtServer(const S: string): string;
begin
  Result := Trim(S);
  while EndsStr('/', Result) do
    SetLength(Result, Length(Result) - 1);
  if (Result <> '') and (Pos('://', Result) = 0) then
    Result := 'https://' + Result;
end;

function PtConnect(var A: TUpAccount; const User, Pass: string; out Err: string): Boolean;
var
  d: TJSONData;
  code: Integer;
  body, cid, csec, at, rt: string;
begin
  Result := False;
  A.Server := PtServer(A.Server);
  d := Api('GET', A.Server + '/api/v1/oauth-clients/local', '', [], code, body);
  try
    cid := JStrPath(d, 'client_id');
    csec := JStrPath(d, 'client_secret');
  finally
    d.Free;
  end;
  if cid = '' then
  begin
    Err := _('Không đọc được máy chủ PeerTube – kiểm tra địa chỉ: ') + ErrText(nil, code, body);
    Exit;
  end;
  d := PostFormSecret(A.Server + '/api/v1/users/token', 'client_id=' + UrlEnc(cid) + '&client_secret=' + UrlEnc(csec) +
    '&grant_type=password&username=' + UrlEnc(User) + '&password=' + UrlEnc(Pass), code, body);
  try
    at := JStrPath(d, 'access_token');
    rt := JStrPath(d, 'refresh_token');
    if at = '' then
    begin
      Err := _('PeerTube từ chối đăng nhập: ') + ErrText(d, code, body);
      Exit;
    end;
  finally
    d.Free;
  end;
  d := Api('GET', A.Server + '/api/v1/users/me', 'Authorization: Bearer ' + at, [], code, body);
  try
    A.Title := JStrPath(d, 'username', User) + '@' + StringReplace(StringReplace(A.Server, 'https://', '', []), 'http://', '', []);
    A.Extra := JStrPath(d, 'videoChannels[0].id');
  finally
    d.Free;
  end;
  if A.Extra = '' then
  begin
    Err := _('Tài khoản PeerTube chưa có kênh nào để đăng video.');
    Exit;
  end;
  A.Secret := cid + #10 + csec + #10 + rt;
  Result := True;
end;

{ làm mới phiên; PeerTube cấp refresh token mới mỗi lần → lưu lại }
function PtAccess(const A: TUpAccount; out Err: string): string;
var
  d: TJSONData;
  code: Integer;
  body, cid, csec, rt: string;
  b: TUpAccount;
begin
  Result := '';
  if not PtSplit(A.Secret, cid, csec, rt) then
  begin
    Err := _('Tài khoản PeerTube thiếu thông tin – gỡ rồi thêm lại.');
    Exit;
  end;
  d := PostFormSecret(A.Server + '/api/v1/users/token', 'client_id=' + UrlEnc(cid) + '&client_secret=' + UrlEnc(csec) +
    '&grant_type=refresh_token&refresh_token=' + UrlEnc(rt), code, body);
  try
    Result := JStrPath(d, 'access_token');
    if Result = '' then
      Err := _('Phiên PeerTube hết hạn – gỡ tài khoản rồi thêm lại: ') + ErrText(d, code, body)
    else if JStrPath(d, 'refresh_token') <> '' then
    begin
      b := A;
      b.Secret := cid + #10 + csec + #10 + JStrPath(d, 'refresh_token');
      UpSaveAccount(b);
    end;
  finally
    d.Free;
  end;
end;

function PtUpload(const A: TUpAccount; const FileName, Title, Desc, Tags, Privacy: string; OnPct: TPctEvent;
  Abort: TAbortFunc; out Url, Err: string): Boolean;
var
  at, hdr, resp, body, nm, id: string;
  args: TStringArray;
  t: string;
  d: TJSONData;
begin
  Result := False;
  Url := '';
  at := PtAccess(A, Err);
  if at = '' then
    Exit;
  nm := Cut(Title, 120);
  while Length(UnicodeString(nm)) < 3 do
    nm := nm + '_';
  hdr := TmpName('hdr', '.txt');
  resp := TmpName('pt', '.json');
  WriteSecretFile(hdr, 'Authorization: Bearer ' + at);
  try
    args := Concat(ProxyArgs, ['-H', '@' + hdr, '-F', 'videofile=@"' + FileName + '"', '--form-string', 'channelId=' + A.Extra,
      '--form-string', 'name=' + nm, '--form-string', 'privacy=' + IfThen(Privacy = 'public', '1', IfThen(Privacy = 'unlisted', '2', '3'))]);
    if Desc <> '' then
      args := Concat(args, ['--form-string', 'description=' + Cut(Desc, 10000)]);
    for t in TagList(Tags, 5) do
      if Length(t) >= 2 then
        args := Concat(args, ['--form-string', 'tags[]=' + Cut(t, 30)]);
    if (TvCover <> '') and FileExists(TvCover) then   // ảnh bìa (thumbnail + ảnh xem trước)
      args := Concat(args, ['-F', 'thumbnailfile=@"' + TvCover + '";type=image/jpeg', '-F', 'previewfile=@"' + TvCover + '";type=image/jpeg']);
    args := Concat(args, ['-o', resp, A.Server + '/api/v1/videos/upload']);
    CurlProgress(args, OnPct, Abort);
    if Assigned(Abort) and Abort() then
    begin
      Err := _('Đã dừng.');
      Exit;
    end;
    d := LoadJsonFile(resp, body);
    try
      id := JStrPath(d, 'video.shortUUID', JStrPath(d, 'video.uuid'));
      if id = '' then
      begin
        Err := _('PeerTube từ chối video: ') + ErrText(d, 0, body);
        Exit;
      end;
    finally
      d.Free;
    end;
    Url := A.Server + '/w/' + id;
    Result := True;
  finally
    DeleteFile(hdr);
    DeleteFile(resp);
  end;
end;

{ ---------- Telegram ---------- }

function TgApi: string;
begin
  Result := GetEnvironmentVariable('TVA_TG_API');
  if Result = '' then
    Result := 'https://api.telegram.org';
end;

function TgBotToken(const A: TUpAccount): string;
begin
  Result := A.Secret;
  if Result = '' then
    Result := Store.Settings.TgToken;
end;

function TgCall(const Token, Method: string; const Form: array of string; out Body: string; OnPct: TPctEvent;
  Abort: TAbortFunc): TJSONData;
var
  url, resp: string;
  a: TStringArray;
  i: Integer;
  code: Integer;
begin
  // mã bot nằm trong đường dẫn → ghi cấu hình curl ra file tạm (không lộ trên dòng lệnh)
  url := TmpName('tgcfg', '.txt');
  WriteSecretFile(url, 'url = "' + TgApi + '/bot' + Token + '/' + Method + '"' + LineEnding);
  a := ProxyArgs;
  for i := 0 to High(Form) do
    a := Concat(a, [Form[i]]);
  try
    if Assigned(OnPct) then
    begin
      resp := TmpName('tg', '.json');
      try
        CurlProgress(Concat(a, ['-K', url, '-o', resp]), OnPct, Abort);
        Result := LoadJsonFile(resp, Body);
      finally
        DeleteFile(resp);
      end;
    end
    else
      Result := CurlJson(Concat(a, ['-K', url]), code, Body);
  finally
    DeleteFile(url);
  end;
end;

function TgConnect(var A: TUpAccount; out Err: string): Boolean;
var
  d: TJSONData;
  body, tok: string;
begin
  Result := False;
  tok := TgBotToken(A);
  if tok = '' then
  begin
    Err := _('Chưa có mã bot – điền mã bot riêng hoặc nhập ở Cài đặt › Telegram.');
    Exit;
  end;
  A.Server := Trim(A.Server);
  if (A.Server <> '') and not (A.Server[1] in ['@', '-', '0'..'9']) then
    A.Server := '@' + A.Server;
  d := TgCall(tok, 'getChat', ['--form-string', 'chat_id=' + A.Server], body, nil, nil);
  try
    if (d is TJSONObject) and TJSONObject(d).Get('ok', False) then
    begin
      A.Title := JStrPath(d, 'result.title', A.Server);
      A.Extra := JStrPath(d, 'result.username');
      A.Server := JStrPath(d, 'result.id', A.Server);
      Result := True;
    end
    else
      Err := _('Bot không thấy kênh / nhóm này – thêm bot vào kênh làm quản trị viên (quyền đăng bài) rồi thử lại: ') +
        JStrPath(d, 'description', Copy(body, 1, 200));
  finally
    d.Free;
  end;
end;

function TgUpload(const A: TUpAccount; const FileName, Title, Desc: string; OnPct: TPctEvent; Abort: TAbortFunc;
  out Url, Err: string): Boolean;
var
  d: TJSONData;
  body, cap, mid, chat, small: string;
begin
  Result := False;
  Url := '';
  if FileSizeOf(FileName) > TG_MAX_BYTES then
  begin
    Err := Format(_('Telegram chỉ cho bot gửi file tối đa 50 MB – file này %s. Chia phần nhỏ hơn (quy tắc › Chia thành từng phần) hoặc giảm chất lượng.'),
      [HumanBytes(FileSizeOf(FileName))]);
    Exit;
  end;
  cap := Cut(Trim(Title + IfThen(Desc <> '', LineEnding + LineEnding + Desc, '')), 1024);
  // ảnh bìa: Telegram nhận JPEG ≤ 320 px, ≤ 200 KB, gửi kèm (attach://)
  small := '';
  if (TvCover <> '') and FileExists(TvCover) and (FindTool('ffmpeg') <> '') then
  begin
    small := TmpName('tgthumb', '.jpg');
    if (RunCapture(FindTool('ffmpeg'), ['-hide_banner', '-loglevel', 'error', '-i', TvCover, '-vf',
      'scale=''if(gt(iw,ih),320,-2)'':''if(gt(iw,ih),-2,320)''', '-q:v', '5', '-y', small], body, 60000) <> 0) or not FileExists(small) then   {noi18n}
    begin
      TvCoverNote := 'Telegram: ffmpeg';
      DeleteFile(small);   // file dựng dở
      small := '';
    end;
  end;
  try
  if small <> '' then
    d := TgCall(TgBotToken(A), 'sendVideo', ['--form-string', 'chat_id=' + A.Server, '--form-string', 'caption=' + cap,
      '--form-string', 'supports_streaming=true', '-F', 'video=@"' + FileName + '"', '--form-string', 'thumbnail=attach://cover',
      '-F', 'cover=@"' + small + '";type=image/jpeg'], body, OnPct, Abort)
  else
    d := TgCall(TgBotToken(A), 'sendVideo', ['--form-string', 'chat_id=' + A.Server, '--form-string', 'caption=' + cap,
      '--form-string', 'supports_streaming=true', '-F', 'video=@"' + FileName + '"'], body, OnPct, Abort);
  finally
    if small <> '' then
      DeleteFile(small);
  end;
  try
    if Assigned(Abort) and Abort() then
    begin
      Err := _('Đã dừng.');
      Exit;
    end;
    if not ((d is TJSONObject) and TJSONObject(d).Get('ok', False)) then
    begin
      Err := _('Telegram từ chối: ') + JStrPath(d, 'description', Copy(body, 1, 200));
      Exit;
    end;
    mid := JStrPath(d, 'result.message_id');
    chat := JStrPath(d, 'result.chat.id', A.Server);
  finally
    d.Free;
  end;
  if A.Extra <> '' then
    Url := 'https://t.me/' + A.Extra + '/' + mid
  else if StartsStr('-100', chat) then
    Url := 'https://t.me/c/' + Copy(chat, 5, MaxInt) + '/' + mid
  else
    Url := 'https://t.me/';
  Result := True;
end;

{ ---------- rclone: Google Drive / OneDrive / Dropbox / FTP / SFTP ----------
  Cấu hình remote (token OAuth, mật khẩu đã che) KHÔNG để trong rclone.conf chung: lưu trong A.Secret (mã hóa Protect);
  mỗi lần chạy ghi ra file tạm, chạy xong đọc lại (rclone tự làm mới token) rồi xóa. Remote luôn tên "tva". }

const
  RC_REMOTE = 'tva';

function RcBackend(const Kind: string): string;
begin
  case Kind of
    'gdrive': Result := 'drive';
    'onedrive': Result := 'onedrive';
    'dropbox': Result := 'dropbox';
    'ftp': Result := 'ftp';
    'sftp': Result := 'sftp';
  else
    Result := '';
  end;
end;

function IsRcloneKind(const Kind: string): Boolean;
begin
  Result := RcBackend(Kind) <> '';
end;

function IsCloudKind(const Kind: string): Boolean;
begin
  Result := (Kind = 'gdrive') or (Kind = 'onedrive') or (Kind = 'dropbox');
end;

{ Extra = "thư mục|1" (1 = tạo link chia sẻ) }
function RcFolder(const A: TUpAccount): string;
begin
  Result := A.Extra;
  if Pos('|', Result) > 0 then
    Result := Copy(Result, 1, Pos('|', Result) - 1);
  Result := Trim(StringReplace(Result, '\', '/', [rfReplaceAll]));
  while (Result <> '') and (Result[1] = '/') do
    Delete(Result, 1, 1);
  while (Result <> '') and (Result[Length(Result)] = '/') do
    SetLength(Result, Length(Result) - 1);
end;

function RcShare(const A: TUpAccount): Boolean;
begin
  Result := EndsStr('|1', A.Extra);
end;

function RcWriteConf(const Body: string): string;
begin
  Result := TmpName('rclone', '.conf');
  WriteSecretFile(Result, '[' + RC_REMOTE + ']' + LineEnding + Body + LineEnding);
end;

{ phần thân mục [tva] trong file cấu hình (bỏ dòng tiêu đề, dòng trống) }
function RcReadConf(const FN: string): string;
var
  sl: TStringList;
  i: Integer;
  inSec: Boolean;
begin
  Result := '';
  if not FileExists(FN) then
    Exit;
  sl := TStringList.Create;
  try
    sl.LoadFromFile(FN);
    inSec := False;
    for i := 0 to sl.Count - 1 do
    begin
      if StartsStr('[', Trim(sl[i])) then
        inSec := Trim(sl[i]) = '[' + RC_REMOTE + ']'
      else if inSec and (Trim(sl[i]) <> '') then
        Result := Result + Trim(sl[i]) + LineEnding;
    end;
  finally
    sl.Free;
  end;
  Result := Trim(Result);
end;

type
  { gom đầu ra của rclone; dòng có "%" → OnPct (--stats-one-line) }
  TRcRun = class
    OnPct: TPctEvent;
    Output: string;
    procedure Line(const S: string);
  end;

procedure TRcRun.Line(const S: string);
var
  p, b: Integer;
  num: string;
begin
  Output := Output + S + LineEnding;
  if Length(Output) > 20000 then
    Delete(Output, 1, Length(Output) - 20000);
  p := Pos('%,', S);
  if p = 0 then
    Exit;
  b := p - 1;
  while (b > 0) and (S[b] in ['0'..'9', '.']) do
    Dec(b);
  num := Copy(S, b + 1, p - b - 1);
  if (num <> '') and Assigned(OnPct) then
    OnPct(StrToFloatDef(num, 0, DefaultFormatSettings));
end;

{ chạy rclone; Input = chữ gửi vào đầu vào chuẩn (VD Enter để nhận mặc định); TimeoutMs = 0 → không giới hạn }
function RcRun(const Args: array of string; const Input: string; OnPct: TPctEvent; Abort: TAbortFunc;
  TimeoutMs: Integer; out Output: string): Integer;
var
  sl: TStringList;
  lp: TLineProcess;
  rr: TRcRun;
  i: Integer;
  t0: QWord;
begin
  Result := -1;
  Output := '';
  sl := TStringList.Create;
  rr := TRcRun.Create;
  try
    rr.OnPct := OnPct;
    for i := 0 to High(Args) do
      sl.Add(Args[i]);
    // proxy: rclone đọc biến môi trường HTTPS_PROXY của hệ thống (không có tham số riêng)
    lp := TLineProcess.Create(RcloneExe, sl);
    try
      lp.OnLine := @rr.Line;
      try
        lp.Start;
      except
        on e: Exception do
        begin
          Output := e.Message;
          Exit(-1);
        end;
      end;
      if Input <> '' then
        lp.SendInput(Input);
      lp.CloseInput;
      t0 := GetTickCount64;
      while lp.Pump do
      begin
        if (Assigned(Abort) and Abort()) or ((TimeoutMs > 0) and (GetTickCount64 - t0 > QWord(TimeoutMs))) then
        begin
          lp.Stop(1500);
          Output := rr.Output;
          Exit(-2);
        end;
        Sleep(100);
      end;
      Result := lp.ExitCode;
    finally
      lp.Free;
    end;
    Output := rr.Output;
  finally
    rr.Free;
    sl.Free;
  end;
end;

{ dòng lỗi có ích nhất trong đầu ra của rclone }
function RcErr(const Output: string): string;
var
  l: string;
begin
  Result := '';
  for l in Output.Split([#10, #13]) do
    if (Pos('ERROR', l) > 0) or (Pos('Failed', l) > 0) or (Pos('CRITICAL', l) > 0) then
      Result := Trim(l);
  if Result = '' then
    Result := Trim(Copy(Trim(Output), Max(1, Length(Trim(Output)) - 300), 301));
end;

function RcConnect(var A: TUpAccount; const User, Pass: string; Abort: TAbortFunc; out Err: string): Boolean;
var
  conf, o, host, port, ob: string;
  args: TStringArray;
  rc: Integer;
begin
  Result := False;
  if RcloneExe = '' then
    InstallRclone(nil);
  if RcloneExe = '' then
  begin
    Err := _('Chưa có rclone và không tải được (downloads.rclone.org) – kiểm tra mạng / proxy rồi thử lại.');
    Exit;
  end;
  conf := TmpName('rclone', '.conf');
  try
    if IsCloudKind(A.Kind) then
    begin
      // mở trình duyệt đăng nhập Google / Microsoft / Dropbox (rclone tự chờ ở 127.0.0.1:53682)
      args := ['config', 'create', RC_REMOTE, RcBackend(A.Kind)];
      if A.Kind = 'gdrive' then
        args := Concat(args, ['scope=drive.file']);   // chỉ thấy file do app tạo – không đọc được file khác trong Drive
      args := Concat(args, ['--config', conf]);
      // OneDrive hỏi thêm loại ổ / ổ nào: Enter = mặc định (OneDrive cá nhân, ổ đầu tiên)
      rc := RcRun(args, LineEnding + LineEnding + LineEnding + LineEnding, nil, Abort, 10 * 60 * 1000, o);
      if rc = -2 then
      begin
        Err := _('Đã hủy kết nối.');
        Exit;
      end;
      if (rc <> 0) or (Pos('token', RcReadConf(conf)) = 0) then
      begin
        Err := _('Chưa đăng nhập được – ') + RcErr(o);
        Exit;
      end;
    end
    else
    begin
      host := Trim(A.Server);
      port := '';
      if (Pos(':', host) > 0) and (Pos(']', host) = 0) then
      begin
        port := Copy(host, Pos(':', host) + 1, 10);
        host := Copy(host, 1, Pos(':', host) - 1);
      end;
      if (host = '') or (User = '') then
      begin
        Err := _('Điền máy chủ và tên đăng nhập.');
        Exit;
      end;
      ob := '';
      if Pass <> '' then
      begin
        // che mật khẩu theo cách của rclone (đọc từ đầu vào chuẩn – không lộ trên dòng lệnh)
        if RcRun(['obscure', '-'], Pass + LineEnding, nil, Abort, 30000, o) <> 0 then
        begin
          Err := RcErr(o);
          Exit;
        end;
        ob := Trim(o);
        if Pos(LineEnding, ob) > 0 then
          ob := Trim(Copy(ob, ob.LastIndexOf(LineEnding) + 1 + Length(LineEnding), MaxInt));
      end;
      WriteSecretFile(conf, '[' + RC_REMOTE + ']' + LineEnding + 'type = ' + RcBackend(A.Kind) + LineEnding +
        'host = ' + host + LineEnding + 'user = ' + User + LineEnding + IfThen(port <> '', 'port = ' + port + LineEnding, '') +
        IfThen(ob <> '', 'pass = ' + ob + LineEnding, ''));
    end;
    // thử tạo thư mục đích = kiểm tra quyền ghi
    if RcRun(['mkdir', RC_REMOTE + ':' + RcFolder(A), '--config', conf, '--retries', '1'], '', nil, Abort, 120000, o) <> 0 then
    begin
      Err := _('Kết nối được nhưng không tạo được thư mục – ') + RcErr(o);
      Exit;
    end;
    A.Secret := RcReadConf(conf);
    if A.Title = '' then
      A.Title := IfThen(IsCloudKind(A.Kind), UpKindName(A.Kind), A.Server) + IfThen(RcFolder(A) <> '', ' › ' + RcFolder(A), '');
    Result := A.Secret <> '';
  finally
    DeleteFile(conf);
  end;
end;

function RcUpload(const A: TUpAccount; const FileName: string; OnPct: TPctEvent; Abort: TAbortFunc;
  out Url, Err: string): Boolean;
var
  conf, dst, o, body: string;
  rc: Integer;
  b: TUpAccount;
begin
  Result := False;
  if RcloneExe = '' then
    InstallRclone(nil);
  if RcloneExe = '' then
  begin
    Err := _('Chưa có rclone và không tải được (downloads.rclone.org) – kiểm tra mạng / proxy rồi thử lại.');
    Exit;
  end;
  dst := RcFolder(A);
  dst := RC_REMOTE + ':' + IfThen(dst <> '', dst + '/', '') + ExtractFileName(FileName);
  conf := RcWriteConf(A.Secret);
  try
    rc := RcRun(['copyto', FileName, dst, '--config', conf, '--stats', '1s', '--stats-one-line', '--stats-log-level',
      'NOTICE', '--retries', '3', '--low-level-retries', '10'], '', OnPct, Abort, 0, o);
    // token có thể đã được làm mới → lưu lại cho lần sau
    body := RcReadConf(conf);
    if (body <> '') and (body <> A.Secret) then
    begin
      b := A;
      b.Secret := body;
      UpSaveAccount(b);
    end;
    if rc = -2 then
    begin
      Err := _('Đã dừng.');
      Exit;
    end;
    if rc <> 0 then
    begin
      Err := RcErr(o);
      Exit;
    end;
    Url := UpKindName(A.Kind) + ': ' + Copy(dst, Length(RC_REMOTE) + 2, MaxInt);   // chỗ lưu (không phải link web)
    if RcShare(A) then
      if (RcRun(['link', dst, '--config', conf], '', nil, Abort, 120000, o) = 0) and (Pos('://', o) > 0) then
        Url := Trim(Copy(o, Pos('http', o), MaxInt).Split([#10, #13])[0]);
    Result := True;
  finally
    DeleteFile(conf);
  end;
end;

{ ---------- Facebook Page (video + Reels) qua Graph API ----------
  Dùng Meta app của chính người dùng: App ID + App Secret + mã người dùng ngắn hạn (Graph API Explorer) → đổi mã dài hạn →
  mã Page (không hết hạn). Chỉ lưu mã Page (Protect); App Secret không lưu. }

const
  FB_VER = 'v26.0';

function FbApi: string;
begin
  Result := GetEnvironmentVariable('TVA_FB_API');   // kiểm thử: tests/fake_upload.py
  if Result = '' then
    Result := 'https://graph.facebook.com/' + FB_VER;
end;

function FbErr(D: TJSONData; Code: Integer; const Body: string): string;
var
  m: string;
begin
  m := JStrPath(D, 'error.message');
  if m <> '' then
    Result := 'HTTP ' + IntToStr(Code) + ': ' + m + IfThen(JStrPath(D, 'error.code') <> '', ' (#' + JStrPath(D, 'error.code') + ')', '')
  else
    Result := ErrText(D, Code, Body);
end;

function FbLongToken(var Tok: string; const AppId, AppSecret: string; out Err: string): Boolean;
var
  d: TJSONData;
  code: Integer;
  body: string;
begin
  Err := '';
  Result := True;
  if (AppId = '') or (AppSecret = '') then
    Exit;
  d := PostFormSecret(FbApi + '/oauth/access_token', 'grant_type=fb_exchange_token&client_id=' + UrlEnc(AppId) +
    '&client_secret=' + UrlEnc(AppSecret) + '&fb_exchange_token=' + UrlEnc(Tok), code, body);
  try
    if (code <> 200) or (JStrPath(d, 'access_token') = '') then
    begin
      Err := _('Không đổi được mã dài hạn – kiểm tra App ID / App Secret: ') + FbErr(d, code, body);
      Exit(False);
    end;
    Tok := JStrPath(d, 'access_token');
  finally
    d.Free;
  end;
end;

function FbConnect(var A: TUpAccount; const AppId, AppSecret: string; out Err: string): Boolean;
var
  d: TJSONData;
  code, i, hit: Integer;
  body, tok, hint, names: string;
  arr: TJSONArray;
  o: TJSONObject;
begin
  Result := False;
  tok := Trim(A.Secret);
  if tok = '' then
  begin
    Err := _('Dán mã truy cập (access token) lấy từ Graph API Explorer.');
    Exit;
  end;
  // 1. đổi mã người dùng ngắn hạn (1–2 giờ) → dài hạn (~60 ngày) – mã Page lấy từ mã dài hạn thì không hết hạn
  if not FbLongToken(tok, AppId, AppSecret, Err) then
    Exit;
  // 2. các Page người này quản lý (kèm mã Page)
  hint := Trim(A.Server);
  d := Api('GET', FbApi + '/me/accounts?fields=id,name,access_token&limit=100', 'Authorization: OAuth ' + tok, [], code, body);
  try
    if code <> 200 then
    begin
      Err := FbErr(d, code, body);
      Exit;
    end;
    arr := nil;
    if (d is TJSONObject) and (TJSONObject(d).Find('data') is TJSONArray) then
      arr := TJSONArray(TJSONObject(d).Find('data'));
    hit := -1;
    names := '';
    if arr <> nil then
      for i := 0 to arr.Count - 1 do
        if arr[i] is TJSONObject then
        begin
          o := TJSONObject(arr[i]);
          names := names + IfThen(names <> '', ', ', '') + o.Get('name', '');
          if (hint = '') and (arr.Count = 1) then
            hit := i
          else if (hint <> '') and (SameText(o.Get('id', ''), hint) or SameText(o.Get('name', ''), hint)) then
            hit := i;
        end;
    if hit >= 0 then
    begin
      o := TJSONObject(arr[hit]);
      A.Server := o.Get('id', '');
      A.Title := o.Get('name', '');
      A.Secret := o.Get('access_token', '');
      Result := (A.Server <> '') and (A.Secret <> '');
      if not Result then
        Err := _('Không lấy được mã Page – cấp quyền pages_show_list, pages_manage_posts, pages_read_engagement.');
      Exit;
    end;
    if names <> '' then
    begin
      Err := Format(_('Tài khoản quản lý nhiều Page: %s – điền tên hoặc ID Page cần đăng.'), [names]);
      Exit;
    end;
  finally
    d.Free;
  end;
  // 3. không có Page nào trong danh sách: có thể mã dán vào đã là mã Page
  d := Api('GET', FbApi + '/me?fields=id,name', 'Authorization: OAuth ' + tok, [], code, body);
  try
    if (code = 200) and (JStrPath(d, 'id') <> '') and ((hint = '') or SameText(hint, JStrPath(d, 'id')) or
      SameText(hint, JStrPath(d, 'name'))) and (AppSecret = '') then
    begin
      A.Server := JStrPath(d, 'id');
      A.Title := JStrPath(d, 'name');
      A.Secret := tok;
      Result := True;
    end
    else
      Err := _('Không thấy Page nào – mã cần quyền pages_show_list, pages_manage_posts, pages_read_engagement và bạn phải là quản trị Page.');
  finally
    d.Free;
  end;
end;

{ Extra: auto | video | reels. auto = video dọc 9:16, 3–90 giây → Reels; còn lại → video thường }
function FbUseReels(const A: TUpAccount; const FileName: string; out Err: string): Boolean;
var
  mi: TMediaInfo;
begin
  Err := '';
  Result := A.Extra = 'reels';
  if A.Extra = 'video' then
    Exit;
  mi := ProbeMedia(FileName);
  if A.Extra = 'reels' then
  begin
    if mi.Ok and ((mi.Dur > 90.5) or (mi.Dur < 3)) then
      Err := Format(_('Reels chỉ nhận video 3–90 giây – file này %s. Đổi "Đăng dạng" sang Video hoặc Tự động.'),
        [HumanDuration(Round(mi.Dur))]);
    Exit;
  end;
  Result := mi.Ok and mi.HasV and (mi.H > mi.W) and (mi.Dur >= 3) and (mi.Dur <= 90.5);
end;

function FbVideoUpload(const A: TUpAccount; const FileName, Title, Desc, Privacy: string; OnPct: TPctEvent;
  Abort: TAbortFunc; out Url, Err: string): Boolean;
var
  d: TJSONData;
  code, tries: Integer;
  body, sess, vid, chunk, auth: string;
  size, st, en: Int64;
  src, dst: TFileStream;
begin
  Result := False;
  auth := 'Authorization: OAuth ' + A.Secret;
  size := FileSizeOf(FileName);
  // 1. mở phiên tải lên theo phần (mã Page)
  d := Api('POST', FbApi + '/' + A.Server + '/videos', auth, ['-F', 'upload_phase=start', '-F', 'file_size=' + IntToStr(size)],
    code, body);
  try
    sess := JStrPath(d, 'upload_session_id');
    vid := JStrPath(d, 'video_id');
    st := StrToInt64Def(JStrPath(d, 'start_offset'), 0);
    en := StrToInt64Def(JStrPath(d, 'end_offset'), 0);
    if (code <> 200) or (sess = '') then
    begin
      Err := FbErr(d, code, body);
      Exit;
    end;
  finally
    d.Free;
  end;
  // 2. gửi từng phần theo khoảng Facebook yêu cầu (start_offset … end_offset)
  chunk := TmpName('fbchunk', '.bin');
  try
    tries := 0;
    while st < en do
    begin
      if Assigned(Abort) and Abort() then
      begin
        Err := _('Đã dừng.');
        Exit;
      end;
      src := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
      try
        dst := TFileStream.Create(chunk, fmCreate);
        try
          src.Position := st;
          dst.CopyFrom(src, en - st);
        finally
          dst.Free;
        end;
      finally
        src.Free;
      end;
      d := Api('POST', FbApi + '/' + A.Server + '/videos', auth, ['-F', 'upload_phase=transfer', '-F',
        'upload_session_id=' + sess, '-F', 'start_offset=' + IntToStr(st), '-F', 'video_file_chunk=@"' + chunk + '"'], code, body);
      try
        if (code <> 200) or (JStrPath(d, 'start_offset') = '') then
        begin
          Inc(tries);
          if tries > 3 then
          begin
            Err := FbErr(d, code, body);
            Exit;
          end;
          Sleep(2000 * tries);
          Continue;
        end;
        tries := 0;
        st := StrToInt64Def(JStrPath(d, 'start_offset'), en);
        en := StrToInt64Def(JStrPath(d, 'end_offset'), st);
      finally
        d.Free;
      end;
      if Assigned(OnPct) and (size > 0) then
        OnPct(100 * st / size);
    end;
  finally
    DeleteFile(chunk);
  end;
  // 3. kết thúc: tiêu đề, mô tả; Riêng tư / Không công khai → chưa đăng (bản nháp trên Page)
  d := Api('POST', FbApi + '/' + A.Server + '/videos', auth, ['-F', 'upload_phase=finish', '-F', 'upload_session_id=' + sess,
    '--form-string', 'title=' + Cut(Title, 250), '--form-string', 'description=' + Desc,
    '-F', 'published=' + IfThen(Privacy = 'public', 'true', 'false')], code, body);
  try
    if (code <> 200) or not ((d is TJSONObject) and TJSONObject(d).Get('success', False)) then
    begin
      Err := FbErr(d, code, body);
      Exit;
    end;
  finally
    d.Free;
  end;
  Url := 'https://www.facebook.com/' + A.Server + '/videos/' + vid;
  // ảnh bìa (không bắt buộc): /{video-id}/thumbnails, ảnh ưu tiên
  if (TvCover <> '') and FileExists(TvCover) and (vid <> '') then
  begin
    d := Api('POST', FbApi + '/' + vid + '/thumbnails', auth, ['-F', 'source=@"' + TvCover + '";type=image/jpeg', '-F', 'is_preferred=true'],
      code, body);
    try
      if code div 100 <> 2 then
        TvCoverNote := 'Facebook: ' + FbErr(d, code, body);
    finally
      d.Free;
    end;
  end;
  Result := True;
end;

function FbReelsUpload(const A: TUpAccount; const FileName, Title, Desc, Privacy: string; OnPct: TPctEvent;
  Abort: TAbortFunc; out Url, Err: string): Boolean;
var
  d: TJSONData;
  code: Integer;
  body, vid, upUrl, hdr, resp, auth: string;
begin
  Result := False;
  auth := 'Authorization: OAuth ' + A.Secret;
  // 1. mở phiên → video_id + upload_url (rupload.facebook.com)
  d := Api('POST', FbApi + '/' + A.Server + '/video_reels', auth, ['-F', 'upload_phase=start'], code, body);
  try
    vid := JStrPath(d, 'video_id');
    upUrl := JStrPath(d, 'upload_url');
    if (code <> 200) or (vid = '') or (upUrl = '') then
    begin
      Err := FbErr(d, code, body);
      Exit;
    end;
  finally
    d.Free;
  end;
  // 2. gửi nguyên file (header offset / file_size; mã trong file header tạm)
  hdr := TmpName('fbhdr', '.txt');
  resp := TmpName('fbreel', '.json');
  WriteSecretFile(hdr, auth + LineEnding + 'offset: 0' + LineEnding + 'file_size: ' + IntToStr(FileSizeOf(FileName)) + LineEnding);
  try
    CurlProgress(Concat(ProxyArgs, ['-X', 'POST', '-H', '@' + hdr, '--data-binary', '@' + FileName, '-o', resp, upUrl]),
      OnPct, Abort);
    if Assigned(Abort) and Abort() then
    begin
      Err := _('Đã dừng.');
      Exit;
    end;
    d := LoadJsonFile(resp, body);
    try
      if not ((d is TJSONObject) and TJSONObject(d).Get('success', False)) then
      begin
        Err := FbErr(d, 0, body);
        Exit;
      end;
    finally
      d.Free;
    end;
  finally
    DeleteFile(hdr);
    DeleteFile(resp);
  end;
  // 3. đăng (Riêng tư / Không công khai → bản nháp)
  d := Api('POST', FbApi + '/' + A.Server + '/video_reels', auth, ['-F', 'upload_phase=finish', '-F', 'video_id=' + vid,
    '-F', 'video_state=' + IfThen(Privacy = 'public', 'PUBLISHED', 'DRAFT'),
    '--form-string', 'description=' + Trim(Title + IfThen(Desc <> '', LineEnding + LineEnding + Desc, ''))], code, body);
  try
    if (code <> 200) or not ((d is TJSONObject) and TJSONObject(d).Get('success', False)) then
    begin
      Err := FbErr(d, code, body);
      Exit;
    end;
  finally
    d.Free;
  end;
  Url := 'https://www.facebook.com/reel/' + vid;
  Result := True;
end;

function FbUpload(const A: TUpAccount; const FileName, Title, Desc, Privacy: string; OnPct: TPctEvent;
  Abort: TAbortFunc; out Url, Err: string): Boolean;
begin
  if FbUseReels(A, FileName, Err) then
    Result := (Err = '') and FbReelsUpload(A, FileName, Title, Desc, Privacy, OnPct, Abort, Url, Err)
  else
    Result := (Err = '') and FbVideoUpload(A, FileName, Title, Desc, Privacy, OnPct, Abort, Url, Err);
end;


{ ---------- Instagram (Graph API – tài khoản Business / Creator nối với Facebook Page) ---------- }

{ chú thích Instagram: tiêu đề + mô tả + #thẻ (tối đa 30 hashtag, 2200 ký tự) }
function SocialCaption(const Title, Desc, Tags: string; MaxTags, MaxLen: Integer): string;
var
  t, h: string;
  n: Integer;
begin
  Result := Trim(Title);
  if Trim(Desc) <> '' then
    Result := Result + LineEnding + LineEnding + Trim(Desc);
  h := '';
  n := 0;
  for t in TagList(Tags, 100) do
  begin
    if n >= MaxTags then
      Break;
    if Pos('#' + StringReplace(t, ' ', '', [rfReplaceAll]), Result) > 0 then
      Continue;   // mô tả đã có hashtag này
    h := h + IfThen(h <> '', ' ', '') + '#' + StringReplace(t, ' ', '', [rfReplaceAll]);
    Inc(n);
  end;
  if h <> '' then
    Result := Result + LineEnding + LineEnding + h;
  Result := Cut(Result, MaxLen);
end;

{ User = App ID, Pass = App Secret, A.Secret = mã người dùng, A.Server = gợi ý (@tên Instagram hoặc tên Page) →
  A.Server = ID tài khoản Instagram, A.Title = @tên, A.Secret = mã Page, A.Extra = ID Page }
function IgConnect(var A: TUpAccount; const AppId, AppSecret: string; out Err: string): Boolean;
var
  d: TJSONData;
  code, i, hit: Integer;
  body, tok, hint, names, ig, un: string;
  arr: TJSONArray;
  o: TJSONObject;
begin
  Result := False;
  tok := Trim(A.Secret);
  if tok = '' then
  begin
    Err := _('Dán mã truy cập (access token) lấy từ Graph API Explorer.');
    Exit;
  end;
  if not FbLongToken(tok, AppId, AppSecret, Err) then
    Exit;
  hint := Trim(A.Server);
  if StartsStr('@', hint) then
    Delete(hint, 1, 1);
  d := Api('GET', FbApi + '/me/accounts?fields=id,name,access_token,instagram_business_account%7Bid,username%7D&limit=100',
    'Authorization: OAuth ' + tok, [], code, body);
  try
    if code <> 200 then
    begin
      Err := FbErr(d, code, body);
      Exit;
    end;
    arr := nil;
    if (d is TJSONObject) and (TJSONObject(d).Find('data') is TJSONArray) then
      arr := TJSONArray(TJSONObject(d).Find('data'));
    hit := -1;
    names := '';
    if arr <> nil then
      for i := 0 to arr.Count - 1 do
        if arr[i] is TJSONObject then
        begin
          o := TJSONObject(arr[i]);
          ig := JStrPath(o, 'instagram_business_account.id');
          un := JStrPath(o, 'instagram_business_account.username');
          if ig = '' then
            Continue;   // Page chưa nối tài khoản Instagram chuyên nghiệp
          names := names + IfThen(names <> '', ', ', '') + '@' + un;
          if hint = '' then
          begin
            if hit = -1 then
              hit := i
            else
              hit := -2;   // nhiều tài khoản → phải chọn
          end
          else if SameText(un, hint) or SameText(ig, hint) or SameText(o.Get('name', ''), hint) then
            hit := i;
        end;
    if hit >= 0 then
    begin
      o := TJSONObject(arr[hit]);
      A.Server := JStrPath(o, 'instagram_business_account.id');
      A.Title := '@' + JStrPath(o, 'instagram_business_account.username');
      A.Secret := o.Get('access_token', '');
      A.Extra := o.Get('id', '');
      Result := A.Secret <> '';
      if not Result then
        Err := _('Không lấy được mã Page – cấp đủ quyền instagram_basic, instagram_content_publish, pages_show_list, pages_read_engagement.');
      Exit;
    end;
    if names <> '' then
      Err := Format(_('Có nhiều tài khoản Instagram: %s – điền @tên cần đăng.'), [names])
    else
      Err := _('Không thấy tài khoản Instagram nào – tài khoản phải là Business / Creator và nối với một Facebook Page bạn quản trị.') +
        ' ' + _('Mã cần quyền instagram_basic, instagram_content_publish, pages_show_list, pages_read_engagement.');
  finally
    d.Free;
  end;
end;

function IgUpload(const A: TUpAccount; const FileName, Title, Desc, Tags, Privacy: string; OnPct: TPctEvent;
  Abort: TAbortFunc; out Url, Err: string): Boolean;
var
  d: TJSONData;
  code, waited: Integer;
  body, cid, upUrl, hdr, resp, auth, st, mid: string;
  mi: TMediaInfo;
begin
  Result := False;
  if Privacy <> 'public' then
  begin
    Err := _('Instagram không có chế độ Riêng tư / Không công khai khi đăng qua API – đổi quy tắc sang Công khai hoặc bỏ Instagram khỏi quy tắc.');
    Exit;
  end;
  mi := ProbeMedia(FileName);
  if mi.Ok and ((mi.Dur < 3) or (mi.Dur > 15 * 60 + 0.5)) then
  begin
    Err := Format(_('Instagram Reels nhận video 3 giây – 15 phút – file này %s.'), [HumanDuration(Round(mi.Dur))]);
    Exit;
  end;
  auth := 'Authorization: OAuth ' + A.Secret;
  // 1. tạo vùng chứa Reels, tải theo kiểu resumable
  // ảnh bìa Reels = khung hình tại thumb_offset (ms) – khung đẹp nhất (cover_url cần link ảnh công khai – không dùng)
  if TvCoverMs >= 0 then
    d := Api('POST', FbApi + '/' + A.Server + '/media', auth, ['-F', 'media_type=REELS', '-F', 'upload_type=resumable',
      '-F', 'share_to_feed=true', '--form-string', 'caption=' + SocialCaption(Title, Desc, Tags, 30, 2200),
      '-F', 'thumb_offset=' + IntToStr(TvCoverMs)], code, body)
  else
    d := Api('POST', FbApi + '/' + A.Server + '/media', auth, ['-F', 'media_type=REELS', '-F', 'upload_type=resumable',
      '-F', 'share_to_feed=true', '--form-string', 'caption=' + SocialCaption(Title, Desc, Tags, 30, 2200)], code, body);
  try
    cid := JStrPath(d, 'id');
    upUrl := JStrPath(d, 'uri');
    if (code <> 200) or (cid = '') or (upUrl = '') then
    begin
      Err := FbErr(d, code, body);
      Exit;
    end;
  finally
    d.Free;
  end;
  // 2. gửi nguyên file lên rupload
  hdr := TmpName('ighdr', '.txt');
  resp := TmpName('igup', '.json');
  WriteSecretFile(hdr, auth + LineEnding + 'offset: 0' + LineEnding + 'file_size: ' + IntToStr(FileSizeOf(FileName)) + LineEnding);
  try
    CurlProgress(Concat(ProxyArgs, ['-X', 'POST', '-H', '@' + hdr, '--data-binary', '@' + FileName, '-o', resp, upUrl]),
      OnPct, Abort);
    if Assigned(Abort) and Abort() then
    begin
      Err := _('Đã dừng.');
      Exit;
    end;
    d := LoadJsonFile(resp, body);
    try
      if not ((d is TJSONObject) and TJSONObject(d).Get('success', False)) then
      begin
        Err := FbErr(d, 0, body);
        Exit;
      end;
    finally
      d.Free;
    end;
  finally
    DeleteFile(hdr);
    DeleteFile(resp);
  end;
  // 3. chờ Instagram xử lý xong (tối đa 10 phút)
  waited := 0;
  repeat
    d := Api('GET', FbApi + '/' + cid + '?fields=status_code,status', auth, [], code, body);
    try
      st := JStrPath(d, 'status_code');
      if (st = 'ERROR') or (st = 'EXPIRED') or (code <> 200) then
      begin
        Err := 'Instagram: ' + IfThen(JStrPath(d, 'status') <> '', JStrPath(d, 'status'), FbErr(d, code, body));
        Exit;
      end;
    finally
      d.Free;
    end;
    if st = 'FINISHED' then
      Break;
    if (Assigned(Abort) and Abort()) or (waited > 600) then
    begin
      Err := IfThen(waited > 600, _('Instagram xử lý video quá lâu – thử lại sau.'), _('Đã dừng.'));
      Exit;
    end;
    Sleep(IfThen(GetEnvironmentVariable('TVA_FB_API') <> '', 200, 5000));
    Inc(waited, 5);
  until False;
  // 4. đăng
  d := Api('POST', FbApi + '/' + A.Server + '/media_publish', auth, ['-F', 'creation_id=' + cid], code, body);
  try
    mid := JStrPath(d, 'id');
    if (code <> 200) or (mid = '') then
    begin
      Err := FbErr(d, code, body);
      Exit;
    end;
  finally
    d.Free;
  end;
  Url := 'https://www.instagram.com/' + Copy(A.Title, 2, MaxInt) + '/reels/';
  d := Api('GET', FbApi + '/' + mid + '?fields=permalink', auth, [], code, body);
  try
    if JStrPath(d, 'permalink') <> '' then
      Url := JStrPath(d, 'permalink');
  finally
    d.Free;
  end;
  Result := True;
end;

{ ---------- TikTok (Content Posting API – app TikTok for Developers của riêng người dùng) ---------- }

function TkApi: string;
begin
  Result := GetEnvironmentVariable('TVA_TIKTOK_API');   // kiểm thử: tests/fake_upload.py
  if Result = '' then
    Result := 'https://open.tiktokapis.com';
end;

function TkErr(D: TJSONData; Code: Integer; const Body: string): string;
var
  m, c: string;
begin
  c := JStrPath(D, 'error.code');
  m := JStrPath(D, 'error.message');
  if (c <> '') and (c <> 'ok') then
    Result := 'TikTok ' + c + IfThen(m <> '', ': ' + m, '')
  else
    Result := ErrText(D, Code, Body);
end;

{ gửi JSON (thân trong file tạm – chữ có dấu không qua dòng lệnh) }
function TkPostJson(const Path, Token: string; Obj: TJSONObject; out Code: Integer; out Body: string): TJSONData;
var
  fn: string;
begin
  fn := TmpName('tkjson', '.json');
  WriteSecretFile(fn, Obj.AsJSON);
  try
    Result := Api('POST', TkApi + Path, 'Authorization: Bearer ' + Token,
      ['-H', 'Content-Type: application/json; charset=UTF-8', '--data-binary', '@' + fn], Code, Body);
  finally
    DeleteFile(fn);
  end;
end;

{ mã trạng thái HTTP cuối cùng trong file header (curl -D) – '' nếu không có }
function HttpStatus(const HdrFile: string): string;
var
  sl: TStringList;
  i: Integer;
begin
  Result := '';
  if not FileExists(HdrFile) then
    Exit;
  sl := TStringList.Create;
  try
    sl.LoadFromFile(HdrFile);
    for i := 0 to sl.Count - 1 do
      if StartsText('HTTP/', sl[i]) then
        Result := Copy(Trim(sl[i]), Pos(' ', Trim(sl[i])) + 1, 3);
  finally
    sl.Free;
  end;
end;

procedure TkSplitSecret(const S: string; out Key, Sec, Refresh: string);
var
  p: TStringArray;
begin
  p := S.Split(['|']);
  Key := '';
  Sec := '';
  Refresh := '';
  if Length(p) > 0 then Key := p[0];
  if Length(p) > 1 then Sec := p[1];
  if Length(p) > 2 then Refresh := p[2];
end;

{ đổi mã ủy quyền / mã làm mới → mã truy cập (24 giờ); Refresh có thể được TikTok cấp mới }
function TkToken(const Key, Sec, Form: string; var Refresh: string; out OpenId, Err: string): string;
var
  d: TJSONData;
  code: Integer;
  body: string;
begin
  Result := '';
  d := PostFormSecret(TkApi + '/v2/oauth/token/', 'client_key=' + UrlEnc(Key) + '&client_secret=' + UrlEnc(Sec) + '&' + Form,
    code, body);
  try
    Result := JStrPath(d, 'access_token');
    OpenId := JStrPath(d, 'open_id');
    if (code <> 200) or (Result = '') then
    begin
      Result := '';
      Err := ErrText(d, code, body);
      Exit;
    end;
    if JStrPath(d, 'refresh_token') <> '' then
      Refresh := JStrPath(d, 'refresh_token');
  finally
    d.Free;
  end;
end;

{ User = Client key, Pass = Client secret; A.Extra = inbox (gửi vào Hộp thư TikTok) | direct (đăng thẳng – cần app đã được duyệt).
  Mở trình duyệt đăng nhập TikTok (PKCE kiểu app máy tính: code_challenge = SHA-256 hex). TVA_TIKTOK_CODE: bỏ qua trình duyệt khi kiểm thử. }
function TkConnect(var A: TUpAccount; const Key, Sec: string; out Err: string): Boolean;
var
  verifier, state, scope, url, code_, refresh, at, oid, oldKey, oldSec, body: string;
  d: TJSONData;
  code: Integer;
begin
  Result := False;
  TkSplitSecret(A.Secret, oldKey, oldSec, refresh);
  if (Trim(Key) = '') or (Trim(Sec) = '') then
  begin
    Err := _('Điền Client key và Client secret của app TikTok for Developers.');
    Exit;
  end;
  if A.Extra = '' then
    A.Extra := 'inbox';
  scope := 'user.info.basic,video.upload' + IfThen(A.Extra = 'direct', ',video.publish', '');
  verifier := RandomToken(64);
  state := RandomToken(16);
  code_ := GetEnvironmentVariable('TVA_TIKTOK_CODE');
  if code_ = '' then
  begin
    url := GetEnvironmentVariable('TVA_TIKTOK_AUTH');
    if url = '' then
      url := 'https://www.tiktok.com/v2/auth/authorize/';
    url := url + '?client_key=' + UrlEnc(Trim(Key)) + '&scope=' + UrlEnc(scope) + '&response_type=code&redirect_uri=' +
      UrlEnc(TIKTOK_REDIRECT) + '&state=' + state + '&code_challenge=' + Sha256Hex(verifier) + '&code_challenge_method=S256';
    if not OAuthLoopback(url, TIKTOK_PORT, state, 'TikTok', code_, Err) then
      Exit;
  end;
  refresh := '';
  at := TkToken(Trim(Key), Trim(Sec), 'code=' + UrlEnc(code_) + '&grant_type=authorization_code&redirect_uri=' +
    UrlEnc(TIKTOK_REDIRECT) + '&code_verifier=' + verifier, refresh, oid, Err);
  if at = '' then
    Exit;
  if refresh = '' then
  begin
    Err := _('TikTok không trả về mã làm mới – thử kết nối lại.');
    Exit;
  end;
  A.Server := oid;
  A.Title := 'TikTok';
  d := Api('GET', TkApi + '/v2/user/info/?fields=open_id,display_name', 'Authorization: Bearer ' + at, [], code, body);
  try
    if JStrPath(d, 'data.user.display_name') <> '' then
      A.Title := JStrPath(d, 'data.user.display_name');
  finally
    d.Free;
  end;
  A.Secret := Trim(Key) + '|' + Trim(Sec) + '|' + refresh;
  Result := True;
end;

function TkUpload(const A: TUpAccount; const FileName, Title, Desc, Tags, Privacy: string; OnPct: TPctEvent;
  Abort: TAbortFunc; out Url, Err: string): Boolean;
const
  MB = 1024 * 1024;
var
  key, sec, refresh, oldRefresh, at, oid, body, pubId, upUrl, chunk, st, lvl, resp: string;
  d: TJSONData;
  o, src, post: TJSONObject;
  opts: TJSONArray;
  code, i, n, tries: Integer;
  size, csize, a0, a1: Int64;
  fs, cs: TFileStream;
  saved: TUpAccount;
begin
  Result := False;
  TkSplitSecret(A.Secret, key, sec, refresh);
  oldRefresh := refresh;
  at := TkToken(key, sec, 'grant_type=refresh_token&refresh_token=' + UrlEnc(refresh), refresh, oid, Err);
  if at = '' then
  begin
    Err := _('Mã TikTok hết hạn hoặc bị thu hồi – Cài đặt › Tải lên & đăng › Sửa tài khoản TikTok để kết nối lại. ') + Err;
    Exit;
  end;
  if (refresh <> oldRefresh) and UpAccountById(A.Id, saved) then
  begin
    saved.Secret := key + '|' + sec + '|' + refresh;   // TikTok cấp mã làm mới mới → lưu lại
    UpSaveAccount(saved);
  end;
  size := FileSizeOf(FileName);
  // ≤ 64 MB: một lần; lớn hơn: phần 10 MB (TikTok: mỗi phần 5–64 MB, phần cuối gộp phần dư)
  if size <= 64 * MB then
    csize := size
  else
    csize := 10 * MB;
  n := Max(1, size div csize);
  src := TJSONObject.Create(['source', 'FILE_UPLOAD', 'video_size', size, 'chunk_size', csize, 'total_chunk_count', n]);
  o := TJSONObject.Create(['source_info', src]);
  try
    if A.Extra = 'direct' then
    begin
      // chế độ hiển thị: theo quy tắc nếu tài khoản cho phép; app chưa được TikTok duyệt chỉ có SELF_ONLY
      lvl := 'SELF_ONLY';
      post := TJSONObject.Create;
      d := TkPostJson('/v2/post/publish/creator_info/query/', at, post, code, body);
      post.Free;
      try
        if (d <> nil) and (d.FindPath('data.privacy_level_options') is TJSONArray) then
        begin
          opts := TJSONArray(d.FindPath('data.privacy_level_options'));
          for i := 0 to opts.Count - 1 do
            if (Privacy = 'public') and (opts[i].AsString = 'PUBLIC_TO_EVERYONE') then
              lvl := 'PUBLIC_TO_EVERYONE';
        end;
      finally
        d.Free;
      end;
      o.Add('post_info', TJSONObject.Create(['title', SocialCaption(Title, Desc, Tags, 30, 2200), 'privacy_level', lvl,
        'disable_comment', False, 'disable_duet', False, 'disable_stitch', False]));
      if TvCoverMs >= 0 then   // ảnh bìa = khung hình tại mốc này (khung đẹp nhất); Hộp thư (nháp) không có tham số này
        TJSONObject(o.Find('post_info')).Add('video_cover_timestamp_ms', TvCoverMs);
      d := TkPostJson('/v2/post/publish/video/init/', at, o, code, body);
    end
    else
      d := TkPostJson('/v2/post/publish/inbox/video/init/', at, o, code, body);
  finally
    o.Free;
  end;
  try
    pubId := JStrPath(d, 'data.publish_id');
    upUrl := JStrPath(d, 'data.upload_url');
    if (code <> 200) or (pubId = '') or (upUrl = '') then
    begin
      Err := TkErr(d, code, body);
      Exit;
    end;
  finally
    d.Free;
  end;
  // gửi từng phần (PUT + Content-Range)
  chunk := TmpName('tkchunk', '.bin');
  resp := TmpName('tkresp', '.txt');
  try
    for i := 0 to n - 1 do
    begin
      if Assigned(Abort) and Abort() then
      begin
        Err := _('Đã dừng.');
        Exit;
      end;
      a0 := Int64(i) * csize;
      if i = n - 1 then
        a1 := size - 1
      else
        a1 := a0 + csize - 1;
      if n > 1 then
      begin
        fs := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
        try
          cs := TFileStream.Create(chunk, fmCreate);
          try
            fs.Position := a0;
            cs.CopyFrom(fs, a1 - a0 + 1);
          finally
            cs.Free;
          end;
        finally
          fs.Free;
        end;
      end;
      tries := 0;
      repeat
        DeleteFile(resp);
        CurlProgress(Concat(ProxyArgs, ['-X', 'PUT', '-H', 'Content-Type: video/mp4', '-H', Format('Content-Range: bytes %d-%d/%d',
          [a0, a1, size]), '--data-binary', '@' + IfThen(n > 1, chunk, FileName), '-o', NullDev, '-D', resp, upUrl]), nil, Abort);
        st := HttpStatus(resp);
        Inc(tries);
      until (RightStr(st, 3) = '201') or (RightStr(st, 3) = '206') or (RightStr(st, 3) = '200') or (tries >= 3) or
        (Assigned(Abort) and Abort());
      if not ((RightStr(st, 3) = '201') or (RightStr(st, 3) = '206') or (RightStr(st, 3) = '200')) then
      begin
        Err := 'TikTok: ' + _('tải file lên lỗi') + ' (HTTP ' + RightStr(st, 3) + ')';
        Exit;
      end;
      if Assigned(OnPct) and (size > 0) then
        OnPct(100 * (a1 + 1) / size);
    end;
  finally
    DeleteFile(chunk);
    DeleteFile(resp);
  end;
  // chờ TikTok nhận xong (tối đa ~2 phút; quá thì coi như đã gửi – TikTok xử lý tiếp)
  st := '';
  for i := 1 to 40 do
  begin
    post := TJSONObject.Create(['publish_id', pubId]);
    d := TkPostJson('/v2/post/publish/status/fetch/', at, post, code, body);
    post.Free;
    try
      st := JStrPath(d, 'data.status');
      if st = 'FAILED' then
      begin
        Err := 'TikTok: ' + JStrPath(d, 'data.fail_reason', 'FAILED');
        Exit;
      end;
      if (st = 'SEND_TO_USER_INBOX') or (st = 'PUBLISH_COMPLETE') then
      begin
        if (d.FindPath('data.publicaly_available_post_id') is TJSONArray) and
          (TJSONArray(d.FindPath('data.publicaly_available_post_id')).Count > 0) then
          Url := 'https://www.tiktok.com/@/video/' + TJSONArray(d.FindPath('data.publicaly_available_post_id'))[0].AsString;
        Break;
      end;
    finally
      d.Free;
    end;
    if Assigned(Abort) and Abort() then
    begin
      Err := _('Đã dừng.');
      Exit;
    end;
    Sleep(IfThen(GetEnvironmentVariable('TVA_TIKTOK_API') <> '', 100, 3000));
  end;
  // Hộp thư: chưa có link bài – mở app TikTok › Hộp thư để chỉnh & đăng
  if Url = '' then
    Url := 'https://www.tiktok.com/tiktokstudio/upload';
  Result := True;
end;

{ ---------- chung ---------- }

function UpConnect(var A: TUpAccount; const User, Pass: string; out Err: string; Abort: TAbortFunc): Boolean;
begin
  Err := '';
  if IsRcloneKind(A.Kind) then
    Exit(RcConnect(A, User, Pass, Abort, Err));
  if Curl = '' then
  begin
    Err := _('Máy này không có curl.');
    Exit(False);
  end;
  case A.Kind of
    'facebook': Result := FbConnect(A, User, Pass, Err);
    'instagram': Result := IgConnect(A, User, Pass, Err);
    'tiktok': Result := TkConnect(A, User, Pass, Err);
    'vimeo': Result := VimeoConnect(A, Err);
    'dailymotion': Result := DmConnect(A, Err);
    'peertube': Result := PtConnect(A, User, Pass, Err);
    'telegram': Result := TgConnect(A, Err);
  else
    begin
      Err := 'kind?';
      Result := False;
    end;
  end;
end;

function UpPostedTitle(const Kind, Title: string): string;
begin
  case Kind of
    'vimeo': Result := Cut(Title, 128);
    'dailymotion': Result := Cut(Title, 255);
    'peertube': Result := Cut(Title, 120);
    'facebook': Result := Cut(Title, 250);
    'instagram', 'tiktok': Result := Cut(Trim(Title), 150);
    'telegram': Result := Cut(Trim(Title), 1024);
  else
    Result := '';
  end;
end;

function UpUpload(const A: TUpAccount; const FileName, Title, Desc, Tags, Privacy: string; OnPct: TPctEvent;
  Abort: TAbortFunc; out Url, Err: string; const Cover: string; CoverMs: Int64): Boolean;
begin
  Url := '';
  Err := '';
  TvCover := Cover;
  TvCoverMs := CoverMs;
  TvCoverNote := '';
  if not FileExists(FileName) then
  begin
    Err := _('Không tìm thấy file: ') + FileName;
    Exit(False);
  end;
  case A.Kind of
    'vimeo': Result := VimeoUpload(A, FileName, Title, Desc, Tags, Privacy, OnPct, Abort, Url, Err);
    'dailymotion': Result := DmUpload(A, FileName, Title, Desc, Tags, Privacy, OnPct, Abort, Url, Err);
    'peertube': Result := PtUpload(A, FileName, Title, Desc, Tags, Privacy, OnPct, Abort, Url, Err);
    'telegram': Result := TgUpload(A, FileName, Title, Desc, OnPct, Abort, Url, Err);
    'facebook': Result := FbUpload(A, FileName, Title, Desc, Privacy, OnPct, Abort, Url, Err);
    'instagram': Result := IgUpload(A, FileName, Title, Desc, Tags, Privacy, OnPct, Abort, Url, Err);
    'tiktok': Result := TkUpload(A, FileName, Title, Desc, Tags, Privacy, OnPct, Abort, Url, Err);
    'gdrive', 'onedrive', 'dropbox', 'ftp', 'sftp': Result := RcUpload(A, FileName, OnPct, Abort, Url, Err);
  else
    begin
      Err := 'kind?';
      Result := False;
    end;
  end;
end;

end.
