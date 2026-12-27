{ tVideoAuto – tải video lên YouTube (YouTube Data API v3).
  - Đăng nhập OAuth 2.0 kiểu "Desktop app": mở trình duyệt, nhận mã qua địa chỉ vòng lặp http://127.0.0.1:<cổng>.
  - Client ID / Secret là của chính người dùng (Google Cloud › Credentials › OAuth client ID › Desktop app) –
    tinsoftware không giữ tài khoản hay token của ai.
  - Refresh token lưu trong DataDir/youtube/<id>.json; Windows mã hóa bằng DPAPI (chỉ tài khoản Windows này mở được).
  - Gọi HTTP bằng curl (có sẵn trong Windows 10+ / macOS) – không cần kèm thư viện OpenSSL.
  Không phụ thuộc LCL. }
unit tva_youtube;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpjson, jsonparser, tva_sys;

type
  TYtAccount = record
    Id: string;          // ID kênh (UC…)
    Title: string;       // tên kênh
  end;
  TYtAccounts = array of TYtAccount;

  TPctEvent = procedure(Pct: Double) of object;

{ mã hóa bí mật lưu trên máy (Windows: DPAPI – chỉ tài khoản Windows này mở được; nơi khác: base64) }
function Protect(const S: string): string;
function Unprotect(const S: string): string;

{ đọc tệp client_secret_….json tải từ Google Cloud (Clients › Desktop app › Tải JSON): {"installed":{"client_id","client_secret"}} }
function ParseClientJson(const Text: string; out ClientId, ClientSecret: string): Boolean;

function YtAccounts: TYtAccounts;
function YtAccountTitle(const Id: string): string;
procedure YtRemoveAccount(const Id: string);
{ đăng nhập (chặn tới khi xong / quá 5 phút) – gọi từ luồng phụ; OpenUrl dùng để mở trình duyệt }
function YtAuthorize(out Acc: TYtAccount; out Err: string): Boolean;
{ đăng nhập Google qua trình duyệt (PKCE + địa chỉ vòng lặp 127.0.0.1) với khoá của người dùng và quyền Scopes – dùng chung
  cho YouTube và Google Cloud (tva_gcquota). Chặn tới khi xong / quá 5 phút – gọi từ luồng phụ. }
function GoogleSignIn(const Scopes: string; out RefreshTok, AccessTok, Err: string): Boolean;
{ đổi refresh token → access token ('' + Err khi lỗi) }
function GoogleAccessToken(const RefreshTok: string; out Err: string): string;
{ access token của tài khoản YouTube đã kết nối ('' + Err khi lỗi) }
function AccessToken(const AccountId: string; out Err: string): string;
{ câu lỗi dễ đọc từ phản hồi lỗi của Google API }
function GoogleApiError(D: TJSONData; Code: Integer): string;
{ PublishAt > 0 (giờ máy): lên lịch công khai – video lên ở Riêng tư, đến giờ YouTube tự chuyển Công khai }
{ lần YtUpload gần nhất (cùng luồng) thất bại vì hết hạn mức dự án Google / kênh hết lượt trong ngày → chờ giờ đặt lại rồi thử lại }
function YtUploadQuotaHit: Boolean;
{ tiêu đề YouTube: ≤ 100 ký tự (không byte), không cắt đôi emoji / chữ }
function CleanTitle(const S: string): string;
function YtUpload(const AccountId, FileName, Title, Desc, Tags, Privacy, Playlist: string; PublishAt: TDateTime;
  OnPct: TPctEvent; out VideoId, Err: string; Abort: TStopCheck = nil): Boolean;
{ giờ công khai theo lịch của quy tắc (TRule.UploadSchedule) tính từ ANow; 0 = không lên lịch / sai cú pháp }
function YtPublishAt(const Sched: string; ANow: TDateTime): TDateTime;
{ chuẩn hóa lịch người dùng nhập: Mode 1 = sau N giờ, 2 = lúc HH:MM; '' nếu sai }
function YtScheduleOf(Mode: Integer; const Value: string): string;
{ "công khai sau 3 giờ" / "công khai lúc 20:00" – '' nếu không lên lịch }
function YtScheduleText(const Sched: string): string;

{ tải phụ đề .srt lên video YouTube (captions.insert – 400 đơn vị hạn mức; cần quyền youtube.force-ssl) }
function YtUploadCaption(const AccountId, VideoId, SrtFile, Lang: string; out Err: string): Boolean;
{ đặt ảnh bìa tùy chỉnh (thumbnails.set, JPG/PNG < 2 MB) – kênh phải đã xác minh số điện thoại }
function YtSetThumbnail(const AccountId, VideoId, ImgFile: string; out Err: string): Boolean;
{ đổi giờ tự công khai của video đang Riêng tư (videos.update part=status, 50 đơn vị) – Lịch đăng kéo thả }
function YtSetPublishAt(const AccountId, VideoId: string; At: TDateTime; out Err: string): Boolean;

{ dùng chung cho các nền tảng khác (tva_uploaders) }
function Curl: string;
function UrlEnc(const S: string): string;
function RandomToken(Len: Integer): string;
procedure WriteSecretFile(const FN, Content: string);
function CurlJson(const Args: array of string; out Code: Integer; out Body: string): TJSONData;
{ SHA-256 dạng hex chữ thường (TikTok PKCE cho app máy tính) }
function Sha256Hex(const Msg: RawByteString): string;
{ đăng nhập OAuth qua địa chỉ vòng lặp ở cổng cố định Port (nền tảng bắt đăng ký sẵn địa chỉ trả về, VD TikTok):
  mở AuthUrl trong trình duyệt, chờ tối đa 5 phút; Code = mã ủy quyền nếu state khớp }
function OAuthLoopback(const AuthUrl: string; Port: Integer; const State, Who: string; out Code, Err: string): Boolean;

implementation

uses
  {$IFDEF UNIX}BaseUnix,{$ENDIF} base64, ssockets, StrUtils, DateUtils, tva_model, tva_i18n, tva_ytquota;

const
  AUTH_URL = 'https://accounts.google.com/o/oauth2/v2/auth';
  TOKEN_URL_DEF = 'https://oauth2.googleapis.com/token';

{ TVA_GOOGLE_TOKEN_URL: thay máy chủ cấp mã khi kiểm thử (tests/e2e.sh) }
function TOKEN_URL: string;
begin
  Result := GetEnvironmentVariable('TVA_GOOGLE_TOKEN_URL');
  if Result = '' then
    Result := TOKEN_URL_DEF;
end;

const
  // youtube.upload: tải video lên; youtube: thêm vào playlist (playlistItems.insert) + đọc tên kênh. readonly không đủ cho playlist.
  // youtube.force-ssl: tải phụ đề lên (captions.insert chỉ nhận quyền này) – tài khoản kết nối trước đó cần kết nối lại
  SCOPES = 'https://www.googleapis.com/auth/youtube.upload https://www.googleapis.com/auth/youtube https://www.googleapis.com/auth/youtube.force-ssl';

function AccDir: string;
begin
  Result := DataDir + 'youtube' + PathDelim;
  ForceDirectories(Result);
end;

function Curl: string;
begin
  Result := FindTool('curl');
  {$IFDEF WINDOWS}
  if Result = '' then
    Result := GetEnvironmentVariable('SystemRoot') + '\System32\curl.exe';
  {$ENDIF}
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

{ chuỗi ngẫu nhiên từ nguồn ngẫu nhiên của hệ điều hành (CreateGUID: CoCreateGuid / /dev/urandom) – tên file tạm chứa mã,
  PKCE verifier, state. KHÔNG dùng Randomize + Random: cùng giây (Linux) / cùng tick (Windows) ra cùng chuỗi → hai việc đăng
  song song ghi đè file mã của nhau, verifier đoán được. Chữ hex (0-9 a-f) – hợp lệ cho PKCE và tên file. }
function RandomToken(Len: Integer): string;
var
  g: TGUID;
  h: string;
begin
  Result := '';
  while Length(Result) < Len do
  begin
    if CreateGUID(g) <> 0 then
      raise Exception.Create('no random source');   {noi18n}
    h := LowerCase(StringReplace(StringReplace(StringReplace(GUIDToString(g), '{', '', []), '}', '', []), '-', '', [rfReplaceAll]));
    Delete(h, 13, 1);   // bỏ chữ số phiên bản (luôn "4") – còn 31 chữ ngẫu nhiên / GUID
    Result := Result + h;
  end;
  SetLength(Result, Len);
end;

{ SHA-256 (FIPS 180-4) – cho PKCE S256; FPC 3.2.2 chưa có sẵn }
function Sha256Raw(const Msg: RawByteString): RawByteString;
const
  K: array[0..63] of LongWord = (
    $428a2f98, $71374491, $b5c0fbcf, $e9b5dba5, $3956c25b, $59f111f1, $923f82a4, $ab1c5ed5,
    $d807aa98, $12835b01, $243185be, $550c7dc3, $72be5d74, $80deb1fe, $9bdc06a7, $c19bf174,
    $e49b69c1, $efbe4786, $0fc19dc6, $240ca1cc, $2de92c6f, $4a7484aa, $5cb0a9dc, $76f988da,
    $983e5152, $a831c66d, $b00327c8, $bf597fc7, $c6e00bf3, $d5a79147, $06ca6351, $14292967,
    $27b70a85, $2e1b2138, $4d2c6dfc, $53380d13, $650a7354, $766a0abb, $81c2c92e, $92722c85,
    $a2bfe8a1, $a81a664b, $c24b8b70, $c76c51a3, $d192e819, $d6990624, $f40e3585, $106aa070,
    $19a4c116, $1e376c08, $2748774c, $34b0bcb5, $391c0cb3, $4ed8aa4a, $5b9cca4f, $682e6ff3,
    $748f82ee, $78a5636f, $84c87814, $8cc70208, $90befffa, $a4506ceb, $bef9a3f7, $c67178f2);
var
  H: array[0..7] of LongWord;
  W: array[0..63] of LongWord;
  m: RawByteString;
  a, b, c, d, e, f, g, hh, t1, t2: LongWord;
  bits: QWord;
  i, j, blk: Integer;
begin
  H[0] := $6a09e667; H[1] := $bb67ae85; H[2] := $3c6ef372; H[3] := $a54ff53a;
  H[4] := $510e527f; H[5] := $9b05688c; H[6] := $1f83d9ab; H[7] := $5be0cd19;
  bits := QWord(Length(Msg)) * 8;
  m := Msg + #$80;
  while Length(m) mod 64 <> 56 do
    m := m + #0;
  for i := 7 downto 0 do
    m := m + Chr((bits shr (i * 8)) and $FF);
  for blk := 0 to Length(m) div 64 - 1 do
  begin
    for i := 0 to 15 do
    begin
      j := blk * 64 + i * 4 + 1;
      W[i] := (LongWord(Ord(m[j])) shl 24) or (LongWord(Ord(m[j + 1])) shl 16) or
        (LongWord(Ord(m[j + 2])) shl 8) or LongWord(Ord(m[j + 3]));
    end;
    for i := 16 to 63 do
      W[i] := W[i - 16] + (RorDWord(W[i - 15], 7) xor RorDWord(W[i - 15], 18) xor (W[i - 15] shr 3)) +
        W[i - 7] + (RorDWord(W[i - 2], 17) xor RorDWord(W[i - 2], 19) xor (W[i - 2] shr 10));
    a := H[0]; b := H[1]; c := H[2]; d := H[3]; e := H[4]; f := H[5]; g := H[6]; hh := H[7];
    for i := 0 to 63 do
    begin
      t1 := hh + (RorDWord(e, 6) xor RorDWord(e, 11) xor RorDWord(e, 25)) + ((e and f) xor ((not e) and g)) + K[i] + W[i];
      t2 := (RorDWord(a, 2) xor RorDWord(a, 13) xor RorDWord(a, 22)) + ((a and b) xor (a and c) xor (b and c));
      hh := g; g := f; f := e; e := d + t1; d := c; c := b; b := a; a := t1 + t2;
    end;
    H[0] += a; H[1] += b; H[2] += c; H[3] += d; H[4] += e; H[5] += f; H[6] += g; H[7] += hh;
  end;
  SetLength(Result, 32);
  for i := 0 to 7 do
    for j := 0 to 3 do
      Result[i * 4 + j + 1] := Chr((H[i] shr (24 - j * 8)) and $FF);
end;

{ code_challenge = BASE64URL(SHA256(verifier)) không có dấu = (RFC 7636 §4.2) }
function PkceS256(const Verifier: string): string;
begin
  Result := EncodeStringBase64(Sha256Raw(Verifier));
  Result := StringReplace(StringReplace(Result, '+', '-', [rfReplaceAll]), '/', '_', [rfReplaceAll]);
  Result := StringReplace(Result, '=', '', [rfReplaceAll]);
end;

{ ---------- lưu bí mật ---------- }

{$IFDEF WINDOWS}
type
  DATA_BLOB = record
    cbData: DWORD;
    pbData: PByte;
  end;
  PDATA_BLOB = ^DATA_BLOB;

function CryptProtectData(pDataIn: PDATA_BLOB; szDataDescr: PWideChar; pOptionalEntropy: PDATA_BLOB;
  pvReserved: Pointer; pPromptStruct: Pointer; dwFlags: DWORD; pDataOut: PDATA_BLOB): LongBool; stdcall;
  external 'crypt32.dll';
function CryptUnprotectData(pDataIn: PDATA_BLOB; ppszDataDescr: PPWideChar; pOptionalEntropy: PDATA_BLOB;
  pvReserved: Pointer; pPromptStruct: Pointer; dwFlags: DWORD; pDataOut: PDATA_BLOB): LongBool; stdcall;
  external 'crypt32.dll';
// khai báo riêng thay vì dùng unit Windows (unit đó che DeleteFile / FindClose… của SysUtils)
function LocalFree(hMem: Pointer): Pointer; stdcall; external 'kernel32.dll';
{$ENDIF}

function Protect(const S: string): string;
{$IFDEF WINDOWS}
var
  inb, outb: DATA_BLOB;
  r: string;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  inb.cbData := Length(S);
  inb.pbData := PByte(PChar(S));
  if CryptProtectData(@inb, nil, nil, nil, nil, 1 {UI_FORBIDDEN}, @outb) then
  begin
    SetLength(r, outb.cbData);
    Move(outb.pbData^, r[1], outb.cbData);
    LocalFree(outb.pbData);
    Exit('dpapi:' + EncodeStringBase64(r));
  end;
  {$ENDIF}
  Result := 'b64:' + EncodeStringBase64(S);
end;

function Unprotect(const S: string): string;
{$IFDEF WINDOWS}
var
  inb, outb: DATA_BLOB;
  raw: string;
{$ENDIF}
begin
  Result := '';
  if Copy(S, 1, 4) = 'b64:' then
    Exit(DecodeStringBase64(Copy(S, 5, MaxInt)));
  {$IFDEF WINDOWS}
  if Copy(S, 1, 6) = 'dpapi:' then
  begin
    raw := DecodeStringBase64(Copy(S, 7, MaxInt));
    inb.cbData := Length(raw);
    inb.pbData := PByte(PChar(raw));
    if CryptUnprotectData(@inb, nil, nil, nil, nil, 1, @outb) then
    begin
      SetLength(Result, outb.cbData);
      Move(outb.pbData^, Result[1], outb.cbData);
      LocalFree(outb.pbData);
    end;
  end;
  {$ENDIF}
end;

{ ghi đúng từng byte – KHÔNG dùng TStringList.SaveToFile: nó thêm xuống dòng cuối tệp, curl --data-binary gửi nguyên
  → redirect_uri bị dính CRLF và Google từ chối "invalid_request … doesn't comply with Google's OAuth 2.0 policy" }
procedure WriteSecretFile(const FN, Content: string);
var
  fs: TFileStream;
begin
  fs := TFileStream.Create(FN, fmCreate);
  try
    {$IFDEF UNIX}
    // 0600 TRƯỚC khi ghi mã (trước đây chmod sau khi ghi – có lúc người dùng khác trên máy đọc được), không chạy
    // tiến trình chmod mỗi lần gọi API
    FpChmod(FN, &600);
    {$ENDIF}
    if Content <> '' then
      fs.WriteBuffer(Content[1], Length(Content));
  finally
    fs.Free;
  end;
end;

{ ---------- gọi HTTP bằng curl ---------- }

function CurlJson(const Args: array of string; out Code: Integer; out Body: string): TJSONData;
var
  outp, tmp: string;
  a: array of string;
  i: Integer;
  sl: TStringList;
begin
  Result := nil;
  Body := '';
  tmp := DataDir + 'yt-resp-' + RandomToken(6) + '.json';
  SetLength(a, Length(Args) + 4);
  a[0] := '-sS';
  a[1] := '-o';
  a[2] := tmp;
  a[3] := '-w%{http_code}';
  for i := 0 to High(Args) do
    a[4 + i] := Args[i];
  RunCapture(Curl, a, outp, 120000);
  Code := StrToIntDef(RightStr(Trim(outp), 3), 0);
  if FileExists(tmp) then
  begin
    sl := TStringList.Create;
    try
      sl.LoadFromFile(tmp);
      Body := sl.Text;
    finally
      sl.Free;
    end;
    DeleteFile(tmp);
  end;
  try
    if Body <> '' then
      Result := JsonParse(Body);
  except
    Result := nil;
  end;
end;

function PostForm(const Url, Form: string; out Code: Integer): TJSONData;
var
  fn, body: string;
begin
  // dữ liệu bí mật ghi ra file tạm (không lộ trên dòng lệnh)
  fn := DataDir + 'yt-form-' + RandomToken(6) + '.txt';
  WriteSecretFile(fn, Form);
  try
    Result := CurlJson(['-X', 'POST', '-H', 'Content-Type: application/x-www-form-urlencoded', '--data-binary', '@' + fn, Url],
      Code, body);
  finally
    DeleteFile(fn);
  end;
end;

function HtmlUnesc(const S: string): string;
begin
  Result := StringReplace(S, '&#39;', '''', [rfReplaceAll]);
  Result := StringReplace(Result, '&quot;', '"', [rfReplaceAll]);
  Result := StringReplace(Result, '&lt;', '<', [rfReplaceAll]);
  Result := StringReplace(Result, '&gt;', '>', [rfReplaceAll]);
  Result := StringReplace(Result, '&amp;', '&', [rfReplaceAll]);
end;

function ApiError(D: TJSONData; Code: Integer): string;
var
  e: TJSONData;
begin
  Result := 'HTTP ' + IntToStr(Code);
  if D is TJSONObject then
  begin
    e := TJSONObject(D).Find('error');
    if e is TJSONObject then
      Result := Result + ': ' + TJSONObject(e).Get('message', '')
    else if e <> nil then
    begin
      Result := Result + ': ' + e.AsString + ' ' + HtmlUnesc(TJSONObject(D).Get('error_description', ''));
      if Pos('OAuth 2.0 policy', Result) > 0 then
        Result := Result + LineEnding + LineEnding +
          _('Gợi ý: dùng khóa loại "Desktop app" và thêm tài khoản Google vào Test users (Audience). Nếu vẫn lỗi, tạo khóa Desktop app mới rồi nhập lại file JSON.');
    end;
  end;
end;

{ ---------- tài khoản ---------- }

function ParseClientJson(const Text: string; out ClientId, ClientSecret: string): Boolean;
var
  d: TJSONData;
  o: TJSONObject;
begin
  ClientId := '';
  ClientSecret := '';
  try
    d := JsonParse(Text);
  except
    Exit(False);
  end;
  try
    o := nil;
    if d is TJSONObject then
    begin
      if TJSONObject(d).Find('installed') is TJSONObject then
        o := TJSONObject(TJSONObject(d).Find('installed'))
      else if TJSONObject(d).Find('web') is TJSONObject then
        Exit(False) // khóa "Web application" không dùng được địa chỉ vòng lặp – phải là "Desktop app"
      else
        o := TJSONObject(d);
      ClientId := Trim(o.Get('client_id', ''));
      ClientSecret := Trim(o.Get('client_secret', ''));
    end;
  finally
    d.Free;
  end;
  Result := (ClientId <> '') and (ClientSecret <> '');
end;

function YtAccounts: TYtAccounts;
var
  sr: TSearchRec;
  d: TJSONData;
  sl: TStringList;
  n: Integer;
begin
  Result := nil;
  n := 0;
  if FindFirst(AccDir + '*.json', faAnyFile, sr) = 0 then
  try
    repeat
      sl := TStringList.Create;
      try
        sl.LoadFromFile(AccDir + sr.Name);
        try
          d := JsonParse(sl.Text);
        except
          d := nil;
        end;
        if d is TJSONObject then
        begin
          SetLength(Result, n + 1);
          Result[n].Id := TJSONObject(d).Get('id', '');
          Result[n].Title := TJSONObject(d).Get('title', '');
          Inc(n);
        end;
        d.Free;
      finally
        sl.Free;
      end;
    until FindNext(sr) <> 0;
  finally
    FindClose(sr);
  end;
end;

function YtAccountTitle(const Id: string): string;
var
  a: TYtAccount;
begin
  Result := '';
  for a in YtAccounts do
    if a.Id = Id then
      Exit(a.Title);
end;

procedure YtRemoveAccount(const Id: string);
begin
  DeleteFile(AccDir + SafeFileName(Id) + '.json');
end;

function LoadRefresh(const Id: string): string;
var
  sl: TStringList;
  d: TJSONData;
begin
  Result := '';
  if not FileExists(AccDir + SafeFileName(Id) + '.json') then
    Exit;
  sl := TStringList.Create;
  try
    sl.LoadFromFile(AccDir + SafeFileName(Id) + '.json');
    d := JsonParse(sl.Text);
    try
      if d is TJSONObject then
        Result := Unprotect(TJSONObject(d).Get('refresh', ''));
    finally
      d.Free;
    end;
  finally
    sl.Free;
  end;
end;

function AccessToken(const AccountId: string; out Err: string): string;
var
  rt: string;
  d: TJSONData;
  code: Integer;
begin
  Result := '';
  Err := '';
  rt := LoadRefresh(AccountId);
  if rt = '' then
  begin
    Err := _('Chưa kết nối tài khoản YouTube này (Cài đặt › Tải lên & đăng).');
    Exit;
  end;
  d := PostForm(TOKEN_URL, 'client_id=' + UrlEnc(Store.Settings.GoogleClientId) + '&client_secret=' +
    UrlEnc(Store.Settings.GoogleClientSecret) + '&refresh_token=' + UrlEnc(rt) + '&grant_type=refresh_token', code);
  try
    if (code = 200) and (d is TJSONObject) then
      Result := TJSONObject(d).Get('access_token', '')
    else
      Err := _('Không làm mới được phiên đăng nhập YouTube – ') + ApiError(d, code);
  finally
    d.Free;
  end;
end;

{ ---------- đăng nhập qua địa chỉ vòng lặp ---------- }

type
  TLoopback = class
    Srv: TInetServer;
    Code, State, Err, Who: string;
    Done: Boolean;
    Deadline: QWord;
    procedure OnConn(Sender: TObject; Data: TSocketStream);
    procedure OnIdle(Sender: TObject);
  end;

function QueryParam(const Q, Name: string): string;
var
  parts: TStringArray;
  p: string;
  i: Integer;
begin
  Result := '';
  parts := Q.Split(['&', '?', ' ']);
  for p in parts do
    if StartsText(Name + '=', p) then
    begin
      Result := Copy(p, Length(Name) + 2, MaxInt);
      // giải mã %XX
      i := 1;
      while i <= Length(Result) - 2 do
      begin
        if Result[i] = '%' then
        begin
          Result := Copy(Result, 1, i - 1) + Chr(StrToIntDef('$' + Copy(Result, i + 1, 2), 32)) + Copy(Result, i + 3, MaxInt);
        end;
        Inc(i);
      end;
      Exit;
    end;
end;

procedure TLoopback.OnConn(Sender: TObject; Data: TSocketStream);
var
  buf: array[0..4095] of Char;
  n: Integer;
  req, line, html, resp: string;
begin
  try
    n := Data.Read(buf, SizeOf(buf));
    if n > 0 then
      SetString(req, PChar(@buf[0]), n);
    line := Copy(req, 1, Pos(#13, req + #13) - 1);    // GET /?code=…&state=… HTTP/1.1
    if Pos('/favicon', line) > 0 then
      Exit;
    Code := QueryParam(line, 'code');
    State := QueryParam(line, 'state');
    Err := QueryParam(line, 'error');
    if Code <> '' then
      if Who <> '' then
        html := '<h2 style="font-family:sans-serif">tVideoAuto: ' + Format(_('Đã kết nối %s. Bạn có thể đóng thẻ này.'), [Who]) + '</h2>'
      else
        html := '<h2 style="font-family:sans-serif">tVideoAuto: ' + _('Đã kết nối YouTube. Bạn có thể đóng thẻ này.') + '</h2>'
    else
      html := '<h2 style="font-family:sans-serif">tVideoAuto: ' + _('Chưa kết nối được') + ' (' + Err + ')</h2>';
    resp := 'HTTP/1.1 200 OK'#13#10'Content-Type: text/html; charset=utf-8'#13#10'Connection: close'#13#10 +
      'Content-Length: ' + IntToStr(Length(html)) + #13#10#13#10 + html;
    Data.Write(resp[1], Length(resp));
    Done := True;
    Srv.StopAccepting(False);
  finally
    Data.Free;
  end;
end;

procedure TLoopback.OnIdle(Sender: TObject);
begin
  if GetTickCount64 > Deadline then
  begin
    Err := 'timeout';
    Srv.StopAccepting(False);
  end;
end;

{ TVA_YT_UPLOAD_API: thay https://www.googleapis.com/upload/youtube/v3 khi kiểm thử (tests/subtest.lpr) }
function YtUploadBase: string;
begin
  Result := GetEnvironmentVariable('TVA_YT_UPLOAD_API');
  if Result = '' then
    Result := 'https://www.googleapis.com/upload/youtube/v3';
end;

function YtUploadCaption(const AccountId, VideoId, SrtFile, Lang: string; out Err: string): Boolean;
var
  at, hdr, body, outp, bnd, l: string;
  code: Integer;
  d: TJSONData;
  sl: TStringList;
  fs: TFileStream;
  part: RawByteString;
begin
  Result := False;
  Err := '';
  l := Lang;
  if (l = '') or SameText(l, 'auto') then
    l := 'vi';
  at := AccessToken(AccountId, Err);
  if at = '' then
    Exit;
  hdr := DataDir + 'yt-hdr-' + RandomToken(6) + '.txt';
  body := DataDir + 'yt-cap-' + RandomToken(6) + '.bin';
  bnd := 'tva' + RandomToken(16);
  WriteSecretFile(hdr, 'Authorization: Bearer ' + at);
  sl := TStringList.Create;
  try
    sl.LoadFromFile(SrtFile);
    // multipart/related: phần 1 JSON snippet, phần 2 nội dung phụ đề
    part := '--' + bnd + #13#10 + 'Content-Type: application/json; charset=UTF-8' + #13#10#13#10 +
      '{"snippet":{"videoId":"' + VideoId + '","language":"' + l + '","name":"","isDraft":false}}' + #13#10 +
      '--' + bnd + #13#10 + 'Content-Type: application/octet-stream' + #13#10#13#10 + sl.Text + #13#10 + '--' + bnd + '--' + #13#10;
    fs := TFileStream.Create(body, fmCreate);
    try
      if Length(part) > 0 then
        fs.WriteBuffer(part[1], Length(part));
    finally
      fs.Free;
    end;
    d := CurlJson(['-X', 'POST', '-H', '@' + hdr, '-H', 'Content-Type: multipart/related; boundary=' + bnd,
      '--data-binary', '@' + body, YtUploadBase + '/captions?part=snippet&uploadType=multipart'], code, outp);
    try
      Result := code = 200;
      if not Result then
      begin
        Err := ApiError(d, code);
        // tài khoản kết nối trước bản có phụ đề: thiếu quyền youtube.force-ssl
        if (code = 403) and ((Pos('insufficient', LowerCase(outp)) > 0) or (Pos('forbidden', LowerCase(outp)) > 0)) then
          Err := _('Tài khoản chưa cho phép tải phụ đề – vào Cài đặt › Tải lên & đăng, bấm "Kết nối tài khoản" lại cho kênh này.') + ' (' + Err + ')';
      end;
    finally
      d.Free;
    end;
  finally
    sl.Free;
    DeleteFile(hdr);
    DeleteFile(body);
  end;
end;

function YtSetThumbnail(const AccountId, VideoId, ImgFile: string; out Err: string): Boolean;
var
  at, hdr, outp: string;
  code: Integer;
  d: TJSONData;
begin
  Result := False;
  Err := '';
  at := AccessToken(AccountId, Err);
  if at = '' then
    Exit;
  hdr := DataDir + 'yt-hdr-' + RandomToken(6) + '.txt';
  WriteSecretFile(hdr, 'Authorization: Bearer ' + at);
  try
    d := CurlJson(['-X', 'POST', '-H', '@' + hdr, '-H', 'Content-Type: ' + IfThen(SameText(ExtractFileExt(ImgFile), '.png'), 'image/png', 'image/jpeg'),
      '--data-binary', '@' + ImgFile, YtUploadBase + '/thumbnails/set?videoId=' + UrlEnc(VideoId)], code, outp);
    try
      Result := code = 200;
      if not Result then
      begin
        Err := ApiError(d, code);
        if (code = 403) and (Pos('forbidden', LowerCase(outp)) > 0) then
          Err := _('Kênh chưa được đặt ảnh bìa tùy chỉnh – xác minh số điện thoại ở youtube.com/verify rồi thử lại.') + ' (' + Err + ')';
      end;
    finally
      d.Free;
    end;
  finally
    DeleteFile(hdr);
  end;
end;

function YtSetPublishAt(const AccountId, VideoId: string; At: TDateTime; out Err: string): Boolean;
var
  at_, hdr, outp, base, js: string;
  code: Integer;
  d: TJSONData;
begin
  Result := False;
  Err := '';
  at_ := AccessToken(AccountId, Err);
  if at_ = '' then
    Exit;
  base := GetEnvironmentVariable('TVA_YT_API');
  if base = '' then
    base := 'https://www.googleapis.com/youtube/v3';
  js := '{"id":"' + VideoId + '","status":{"privacyStatus":"private","publishAt":"' +
    FormatDateTime('yyyy-mm-dd"T"hh":"nn":"ss".000Z"', LocalTimeToUniversal(At)) + '"}}';   {noi18n}
  hdr := DataDir + 'yt-hdr-' + RandomToken(6) + '.txt';
  WriteSecretFile(hdr, 'Authorization: Bearer ' + at_);
  try
    d := CurlJson(['-X', 'PUT', '-H', '@' + hdr, '-H', 'Content-Type: application/json', '--data-binary', js,
      base + '/videos?part=status'], code, outp);
    try
      Result := code = 200;
      if not Result then
        Err := ApiError(d, code);
    finally
      d.Free;
    end;
  finally
    DeleteFile(hdr);
  end;
end;

function GoogleApiError(D: TJSONData; Code: Integer): string;
begin
  Result := ApiError(D, Code);
end;

function GoogleAccessToken(const RefreshTok: string; out Err: string): string;
var
  d: TJSONData;
  code: Integer;
begin
  Result := '';
  Err := '';
  d := PostForm(TOKEN_URL, 'client_id=' + UrlEnc(Store.Settings.GoogleClientId) + '&client_secret=' +
    UrlEnc(Store.Settings.GoogleClientSecret) + '&refresh_token=' + UrlEnc(RefreshTok) + '&grant_type=refresh_token', code);
  try
    if (code = 200) and (d is TJSONObject) then
      Result := TJSONObject(d).Get('access_token', '')
    else
      Err := ApiError(d, code);
  finally
    d.Free;
  end;
end;

function GoogleSignIn(const Scopes: string; out RefreshTok, AccessTok, Err: string): Boolean;
var
  lb: TLoopback;
  port, tries, code: Integer;
  verifier, state, redirect, url: string;
  d: TJSONData;
begin
  Result := False;
  RefreshTok := '';
  AccessTok := '';
  Err := '';
  if (Store.Settings.GoogleClientId = '') or (Store.Settings.GoogleClientSecret = '') then
  begin
    Err := _('Chưa nhập Google OAuth Client ID / Secret (Cài đặt › Tải lên & đăng).');
    Exit;
  end;
  lb := TLoopback.Create;
  try
    // chọn cổng ngẫu nhiên còn trống
    Randomize;
    tries := 0;
    repeat
      port := 49152 + Random(16000);
      try
        lb.Srv := TInetServer.Create('127.0.0.1', port);
      except
        lb.Srv := nil;
      end;
      Inc(tries);
    until (lb.Srv <> nil) or (tries > 20);
    if lb.Srv = nil then
    begin
      Err := _('Không mở được cổng nhận kết quả đăng nhập.');
      Exit;
    end;
    lb.Srv.OnConnect := @lb.OnConn;
    lb.Srv.OnIdle := @lb.OnIdle;
    lb.Srv.AcceptIdleTimeOut := 500;
    lb.Deadline := GetTickCount64 + 5 * 60 * 1000;
    verifier := RandomToken(64);
    state := RandomToken(16);
    redirect := 'http://127.0.0.1:' + IntToStr(port);
    url := AUTH_URL + '?client_id=' + UrlEnc(Store.Settings.GoogleClientId) + '&redirect_uri=' + UrlEnc(redirect) +
      '&response_type=code&scope=' + UrlEnc(Scopes) + '&access_type=offline&prompt=select_account%20consent' +
      '&code_challenge=' + PkceS256(verifier) + '&code_challenge_method=S256&state=' + state;
    OpenInShell(url);
    lb.Srv.StartAccepting;
    if (lb.Code = '') or (lb.State <> state) then
    begin
      Err := _('Đăng nhập bị hủy hoặc quá thời gian.') + IfThen(lb.Err <> '', ' (' + lb.Err + ')', '');
      Exit;
    end;
    d := PostForm(TOKEN_URL, 'client_id=' + UrlEnc(Store.Settings.GoogleClientId) + '&client_secret=' +
      UrlEnc(Store.Settings.GoogleClientSecret) + '&code=' + UrlEnc(lb.Code) + '&code_verifier=' + verifier +
      '&grant_type=authorization_code&redirect_uri=' + UrlEnc(redirect), code);
    try
      if (code <> 200) or not (d is TJSONObject) then
      begin
        Err := ApiError(d, code);
        Exit;
      end;
      RefreshTok := TJSONObject(d).Get('refresh_token', '');
      AccessTok := TJSONObject(d).Get('access_token', '');
    finally
      d.Free;
    end;
    if RefreshTok = '' then
    begin
      Err := _('Google không trả về refresh token – thử lại.');
      Exit;
    end;
    Result := True;
  finally
    lb.Srv.Free;
    lb.Free;
  end;
end;

function Sha256Hex(const Msg: RawByteString): string;
var
  raw: RawByteString;
  i: Integer;
begin
  raw := Sha256Raw(Msg);
  Result := '';
  for i := 1 to Length(raw) do
    Result := Result + LowerCase(IntToHex(Ord(raw[i]), 2));
end;

function OAuthLoopback(const AuthUrl: string; Port: Integer; const State, Who: string; out Code, Err: string): Boolean;
var
  lb: TLoopback;
begin
  Result := False;
  Code := '';
  Err := '';
  lb := TLoopback.Create;
  try
    lb.Who := Who;
    try
      lb.Srv := TInetServer.Create('127.0.0.1', Port);
    except
      lb.Srv := nil;
    end;
    if lb.Srv = nil then
    begin
      Err := Format(_('Cổng %d đang bận – đóng app đang dùng cổng này rồi thử lại.'), [Port]);
      Exit;
    end;
    lb.Srv.OnConnect := @lb.OnConn;
    lb.Srv.OnIdle := @lb.OnIdle;
    lb.Srv.AcceptIdleTimeOut := 500;
    lb.Deadline := GetTickCount64 + 5 * 60 * 1000;
    OpenInShell(AuthUrl);
    lb.Srv.StartAccepting;
    if (lb.Code = '') or (lb.State <> State) then
    begin
      Err := _('Đăng nhập bị hủy hoặc quá thời gian.') + IfThen(lb.Err <> '', ' (' + lb.Err + ')', '');
      Exit;
    end;
    Code := lb.Code;
    Result := True;
  finally
    lb.Srv.Free;
    lb.Free;
  end;
end;

function YtAuthorize(out Acc: TYtAccount; out Err: string): Boolean;
var
  code: Integer;
  url, body: string;
  d, items, sn: TJSONData;
  rt, at: string;
  o: TJSONObject;
begin
  Result := False;
  Acc.Id := '';
  Acc.Title := '';
  if not GoogleSignIn(SCOPES, rt, at, Err) then
    Exit;
  // lấy tên kênh để hiển thị
  body := DataDir + 'yt-hdr-' + RandomToken(6) + '.txt';
  WriteSecretFile(body, 'Authorization: Bearer ' + at);
  try
    d := CurlJson(['-H', '@' + body, 'https://www.googleapis.com/youtube/v3/channels?part=snippet&mine=true'], code, url);
  finally
    DeleteFile(body);
  end;
  try
    if (code = 200) and (d is TJSONObject) then
    begin
      items := TJSONObject(d).Find('items');
      if (items is TJSONArray) and (TJSONArray(items).Count > 0) then
      begin
        Acc.Id := TJSONObject(TJSONArray(items).Items[0]).Get('id', '');
        sn := TJSONObject(TJSONArray(items).Items[0]).Find('snippet');
        if sn is TJSONObject then
          Acc.Title := TJSONObject(sn).Get('title', '');
      end;
    end;
  finally
    d.Free;
  end;
  if Acc.Id = '' then
  begin
    Err := _('Tài khoản Google này chưa có kênh YouTube.');
    Exit;
  end;
  o := TJSONObject.Create;
  try
    o.Add('id', Acc.Id);
    o.Add('title', Acc.Title);
    o.Add('refresh', Protect(rt));
    o.Add('connected', NowStamp);
    WriteSecretFile(AccDir + SafeFileName(Acc.Id) + '.json', o.FormatJSON);
  finally
    o.Free;
  end;
  Result := True;
end;

{ ---------- tải lên ---------- }

type
  TUpProg = class
    OnPct: TPctEvent;
    procedure Line(const S: string);
  end;

procedure TUpProg.Line(const S: string);
var
  p, b: Integer;
  num: string;
begin
  // thanh tiến trình của curl -#: "#########            45.3%"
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

{ YouTube giới hạn tiêu đề 100 KÝ TỰ (không phải byte – tiếng Việt có dấu / emoji chiếm 2–4 byte mỗi chữ). Đếm theo UTF-16
  (emoji tính 2 – an toàn hơn), không cắt đôi emoji; dài quá thì cắt ở khoảng trắng gần nhất + "…". }
function CleanTitle(const S: string): string;
const
  MAXC = 100;
var
  u: UnicodeString;
  n, k: Integer;
begin
  Result := StringReplace(StringReplace(S, '<', '‹', [rfReplaceAll]), '>', '›', [rfReplaceAll]);
  Result := Trim(Result);
  u := UTF8Decode(Result);   // giải mã UTF-8 rõ ràng (không phụ thuộc bảng mã mặc định – bản dòng lệnh)
  if Length(u) > MAXC then
  begin
    n := MAXC - 1;   // chừa 1 cho "…"
    if (Ord(u[n]) >= $D800) and (Ord(u[n]) <= $DBFF) then
      Dec(n);        // không tách đôi cặp thay thế (emoji)
    k := n;
    while (k > MAXC - 25) and (u[k + 1] <> ' ') and (u[k] <> ' ') do
      Dec(k);        // lùi về khoảng trắng gần nhất (tối đa ~25 ký tự) để không cắt giữa chữ
    if k > MAXC - 25 then
      n := k;
    Result := TrimRight(UTF8Encode(Copy(u, 1, n))) + '…';
  end;
  if Result = '' then
    Result := 'Video';
end;

{ mô tả: YouTube giới hạn 5.000 byte – cắt theo byte nhưng không cắt giữa một chữ UTF-8 }
function CutBytes(const S: string; N: Integer): string;
begin
  if Length(S) <= N then
    Exit(S);
  while (N > 0) and ((Ord(S[N + 1]) and $C0) = $80) do
    Dec(N);
  Result := Copy(S, 1, N);
end;

function YtScheduleOf(Mode: Integer; const Value: string): string;
var
  h, m, n: Integer;
  v: string;
begin
  Result := '';
  v := Trim(Value);
  case Mode of
    1:
      begin
        n := StrToIntDef(StringReplace(LowerCase(v), 'h', '', [rfReplaceAll]), 0);
        if (n >= 1) and (n <= 720) then
          Result := 'h:' + IntToStr(n);
      end;
    2:
      begin
        v := StringReplace(StringReplace(v, 'h', ':', []), '.', ':', []);
        if Pos(':', v) = 0 then
          v := v + ':00';
        h := StrToIntDef(Copy(v, 1, Pos(':', v) - 1), -1);
        m := StrToIntDef(Copy(v, Pos(':', v) + 1, MaxInt), -1);
        if (h >= 0) and (h <= 23) and (m >= 0) and (m <= 59) then
          Result := Format('t:%.2d:%.2d', [h, m]);
      end;
  end;
end;

function YtPublishAt(const Sched: string; ANow: TDateTime): TDateTime;
var
  n: Integer;
  s2: string;
begin
  Result := 0;
  if StartsStr('h:', Sched) then
  begin
    n := StrToIntDef(Copy(Sched, 3, MaxInt), 0);
    if (n >= 1) and (n <= 720) then
      Result := IncHour(ANow, n);
  end
  else if StartsStr('t:', Sched) then
  begin
    s2 := YtScheduleOf(2, Copy(Sched, 3, MaxInt));
    if s2 = '' then
      Exit;
    Result := DateOf(ANow) + EncodeTime(StrToInt(Copy(s2, 3, 2)), StrToInt(Copy(s2, 6, 2)), 0, 0);
    // còn dưới 15 phút (YouTube cần thời gian xử lý video) → ngày mai
    if Result < IncMinute(ANow, 15) then
      Result := IncDay(Result, 1);
  end;
end;

function YtScheduleText(const Sched: string): string;
begin
  Result := '';
  if StartsStr('h:', Sched) then
    Result := Format(_('công khai sau %s giờ'), [Copy(Sched, 3, MaxInt)])
  else if StartsStr('t:', Sched) then
    Result := Format(_('công khai lúc %s'), [Copy(Sched, 3, MaxInt)]);
end;

{ lỗi hạn mức của Google → câu dễ hiểu + ghi bộ đếm (dự án hết hạn mức / kênh hết lượt tải lên trong ngày) }
threadvar
  GQuotaHit: Boolean;

function YtUploadQuotaHit: Boolean;
begin
  Result := GQuotaHit;
end;

procedure QuotaErr(const Resp, AccountId: string; var Err: string);
begin
  GQuotaHit := (Pos('quotaExceeded', Resp) > 0) or (Pos('uploadLimitExceeded', Resp) > 0);
  if Pos('quotaExceeded', Resp) > 0 then
  begin
    YtqReport('quota', AccountId, YtAccountTitle(AccountId), '');
    Err := _('Dự án Google đã hết hạn mức tải lên YouTube hôm nay (quotaExceeded).') + ' ' + YtqResetNote;
  end
  else if Pos('uploadLimitExceeded', Resp) > 0 then
  begin
    YtqReport('limit', AccountId, YtAccountTitle(AccountId), '');
    Err := _('Kênh này đã hết lượt tải lên trong ngày của YouTube (uploadLimitExceeded).') + ' ' + YtqResetNote;
  end;
end;

function YtUpload(const AccountId, FileName, Title, Desc, Tags, Privacy, Playlist: string; PublishAt: TDateTime;
  OnPct: TPctEvent; out VideoId, Err: string; Abort: TStopCheck): Boolean;
var
  at, hdr, meta, hdrsOut, loc, outp, body, t: string;
  o, sn, st: TJSONObject;
  tg: TJSONArray;
  sl: TStringList;
  i, code: Integer;
  lp: TLineProcess;
  args: TStringList;
  prog: TUpProg;
  d: TJSONData;
begin
  Result := False;
  VideoId := '';
  GQuotaHit := False;
  // Google đã báo hết hạn mức dự án / kênh hết lượt hôm nay (máy này hoặc máy khác cùng khoá) → không thử, chờ giờ đặt lại
  if not YtqCanUpload(AccountId, Err) then
  begin
    GQuotaHit := True;
    Exit;
  end;
  at := AccessToken(AccountId, Err);
  if at = '' then
    Exit;
  hdr := DataDir + 'yt-hdr-' + RandomToken(6) + '.txt';
  meta := DataDir + 'yt-meta-' + RandomToken(6) + '.json';
  hdrsOut := DataDir + 'yt-loc-' + RandomToken(6) + '.txt';
  WriteSecretFile(hdr, 'Authorization: Bearer ' + at);
  o := TJSONObject.Create;
  try
    sn := TJSONObject.Create;
    sn.Add('title', CleanTitle(Title));
    sn.Add('description', CutBytes(StringReplace(StringReplace(Desc, '<', '‹', [rfReplaceAll]), '>', '›', [rfReplaceAll]), 4900));
    tg := TJSONArray.Create;
    for t in Tags.Split([',']) do
      if Trim(t) <> '' then
        tg.Add(Trim(t));
    sn.Add('tags', tg);
    o.Add('snippet', sn);
    st := TJSONObject.Create;
    if PublishAt > 0 then
    begin
      // YouTube chỉ nhận publishAt khi video đang Riêng tư (giờ UTC, ISO 8601)
      st.Add('privacyStatus', 'private');
      st.Add('publishAt', FormatDateTime('yyyy-mm-dd"T"hh":"nn":"ss".000Z"', LocalTimeToUniversal(PublishAt)));
    end
    else
      st.Add('privacyStatus', IfThen(Privacy = '', 'private', Privacy));
    st.Add('selfDeclaredMadeForKids', False);
    o.Add('status', st);
    WriteSecretFile(meta, o.AsJSON);
  finally
    o.Free;
  end;
  try
    // 1. mở phiên tải lên (resumable) → nhận địa chỉ Location
    body := DataDir + 'yt-open-' + RandomToken(6) + '.json';
    RunCapture(Curl, ['-sS', '-D', hdrsOut, '-o', body, '-X', 'POST',
      '-H', '@' + hdr, '-H', 'Content-Type: application/json; charset=UTF-8', '-H', 'X-Upload-Content-Type: video/*',
      '-H', 'X-Upload-Content-Length: ' + IntToStr(FileSizeOf(FileName)), '--data-binary', '@' + meta,
      'https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status'], outp, 120000);
    loc := '';
    sl := TStringList.Create;
    try
      if FileExists(hdrsOut) then
        sl.LoadFromFile(hdrsOut);
      for i := 0 to sl.Count - 1 do
        if StartsText('location:', sl[i]) then
          loc := Trim(Copy(sl[i], 10, MaxInt));
      t := '';
      if FileExists(body) then
      begin
        sl.LoadFromFile(body);
        t := sl.Text;
      end;
      DeleteFile(body);
      if loc = '' then
      begin
        Err := _('YouTube từ chối mở phiên tải lên: ') + Trim(Copy(t, 1, 600) + ' ' + outp);
        QuotaErr(t + outp, AccountId, Err);
        Exit;
      end;
    finally
      sl.Free;
    end;
    // 2. gửi file
    body := DataDir + 'yt-up-' + RandomToken(6) + '.json';
    args := TStringList.Create;
    prog := TUpProg.Create;
    try
      prog.OnPct := OnPct;
      // kết nối đứng yên 5 phút (kể cả lúc chờ máy chủ trả lời sau byte cuối) → curl tự dừng:
      // trước đây treo "Đang tải lên" không thời hạn khi mạng rớt giữa chừng
      args.AddStrings(['-#', '--speed-limit', '1', '--speed-time', '300', '-X', 'PUT', '-H', '@' + hdr,
        '-H', 'Content-Type: video/*', '-T', FileName, '-o', body, loc]);
      lp := TLineProcess.Create(Curl, args);
      try
        lp.OnLine := @prog.Line;
        lp.Start;
        while lp.Pump do
        begin
          // bấm Dừng / thoát app trong lúc gửi file: dừng curl ngay (trước đây phải chờ gửi hết file)
          if Assigned(Abort) and Abort() then
          begin
            lp.Stop(500);
            DeleteFile(body);
            Err := _('Đã dừng.');
            Exit;
          end;
          Sleep(200);
        end;
      finally
        lp.Free;
      end;
    finally
      args.Free;
      prog.Free;
    end;
    sl := TStringList.Create;
    try
      if FileExists(body) then
        sl.LoadFromFile(body);
      DeleteFile(body);
      try
        d := JsonParse(sl.Text);
      except
        d := nil;
      end;
      try
        if d is TJSONObject then
          VideoId := TJSONObject(d).Get('id', '');
        if VideoId = '' then
        begin
          Err := _('Tải lên YouTube lỗi: ') + ApiError(d, 0);
          QuotaErr(sl.Text, AccountId, Err);
          Exit;
        end;
        YtqReport('ok', AccountId, YtAccountTitle(AccountId), VideoId);
      finally
        d.Free;
      end;
    finally
      sl.Free;
    end;
    // 3. thêm vào playlist (không bắt buộc)
    if Playlist <> '' then
    begin
      WriteSecretFile(meta, '{"snippet":{"playlistId":"' + Playlist + '","resourceId":{"kind":"youtube#video","videoId":"' +
        VideoId + '"}}}');
      d := CurlJson(['-X', 'POST', '-H', '@' + hdr, '-H', 'Content-Type: application/json', '--data-binary', '@' + meta,
        'https://www.googleapis.com/youtube/v3/playlistItems?part=snippet'], code, outp);
      d.Free;
    end;
    Result := True;
  finally
    DeleteFile(hdr);
    DeleteFile(meta);
    DeleteFile(hdrsOut);
  end;
end;

end.
