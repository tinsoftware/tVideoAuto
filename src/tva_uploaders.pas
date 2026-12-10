{ tVideoAuto – đăng video lên nền tảng khác ngoài YouTube: Vimeo, Dailymotion, PeerTube, kênh / nhóm Telegram.
  - Mỗi tài khoản lưu ở DataDir/upload-accounts/<id>.json; mã bí mật (token, khóa API, refresh token) mã hóa bằng Protect
    (Windows: DPAPI). Mật khẩu PeerTube KHÔNG lưu – chỉ dùng một lần để lấy refresh token.
  - Gọi HTTP bằng curl như tva_youtube (không cần kèm OpenSSL). Không phụ thuộc LCL (dùng được ở bản dòng lệnh).
  - Vimeo: token cá nhân (quyền Upload) · tải lên kiểu tus (gửi tiếp được khi đứt mạng).
  - Dailymotion: khóa API riêng (private API key) của Dailymotion Studio + ID kênh – API đang chuyển sang v2 (thử nghiệm).
  - PeerTube: máy chủ + tài khoản; đăng bằng API chuẩn /api/v1/videos/upload.
  - Telegram: bot (mã ở Cài đặt › Telegram hoặc bot riêng) gửi video vào kênh / nhóm – Telegram giới hạn 50 MB / file. }
unit tva_uploaders;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpjson, jsonparser, tva_youtube;

type
  TUpAccount = record
    Id: string;
    Kind: string;        // vimeo | dailymotion | peertube | telegram
    Title: string;       // tên hiển thị (tên tài khoản / kênh)
    Server: string;      // PeerTube: https://máy-chủ · Dailymotion: ID kênh · Telegram: chat (@kenh hoặc -100…)
    Extra: string;       // PeerTube: ID kênh đăng · Dailymotion: danh mục · Telegram: @username kênh (để tạo link)
    Secret: string;      // đã giải mã: Vimeo token · Dailymotion "key:secret" · PeerTube "clientId:clientSecret:refresh" · Telegram mã bot ('' = bot ở Cài đặt)
  end;
  TUpAccounts = array of TUpAccount;
  TAbortFunc = function: Boolean of object;

const
  UP_KINDS: array[0..3] of string = ('vimeo', 'dailymotion', 'peertube', 'telegram');
  TG_MAX_BYTES = 50 * 1024 * 1024;

function UpKindName(const Kind: string): string;
function UpAccounts: TUpAccounts;
function UpAccountById(const Id: string; out A: TUpAccount): Boolean;
function UpAccountLabel(const A: TUpAccount): string;   // "Vimeo – Tên"
procedure UpSaveAccount(var A: TUpAccount);
procedure UpRemoveAccount(const Id: string);
{ kiểm tra thông tin đăng nhập, điền Title / Extra / Secret. PeerTube: User + Pass (không lưu mật khẩu). }
function UpConnect(var A: TUpAccount; const User, Pass: string; out Err: string): Boolean;
{ đăng một file; Url = link video trên nền tảng }
function UpUpload(const A: TUpAccount; const FileName, Title, Desc, Tags, Privacy: string; OnPct: TPctEvent;
  Abort: TAbortFunc; out Url, Err: string): Boolean;

implementation

uses
  StrUtils, tva_sys, tva_model, tva_i18n;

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
    Result := ['-x', Store.Settings.Proxy];
end;

function UpKindName(const Kind: string): string;
begin
  case Kind of
    'vimeo': Result := 'Vimeo';
    'dailymotion': Result := 'Dailymotion';
    'peertube': Result := 'PeerTube';
    'telegram': Result := 'Telegram';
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
        d := GetJSON(ReadFileText(AccDir + sr.Name));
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
    Result := GetJSON(Body);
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
  u := UnicodeString(S);
  if Length(u) > N then
    Result := string(Copy(u, 1, N - 1)) + '…'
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
    '--form-string', 'tags=' + string.Join(',', TagList(Tags, 30)), '--form-string', 'channel=' + IfThen(A.Extra <> '', A.Extra, 'news'),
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
  body, cap, mid, chat: string;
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
  d := TgCall(TgBotToken(A), 'sendVideo', ['--form-string', 'chat_id=' + A.Server, '--form-string', 'caption=' + cap,
    '--form-string', 'supports_streaming=true', '-F', 'video=@"' + FileName + '"'], body, OnPct, Abort);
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

{ ---------- chung ---------- }

function UpConnect(var A: TUpAccount; const User, Pass: string; out Err: string): Boolean;
begin
  Err := '';
  if Curl = '' then
  begin
    Err := _('Máy này không có curl.');
    Exit(False);
  end;
  case A.Kind of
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

function UpUpload(const A: TUpAccount; const FileName, Title, Desc, Tags, Privacy: string; OnPct: TPctEvent;
  Abort: TAbortFunc; out Url, Err: string): Boolean;
begin
  Url := '';
  Err := '';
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
  else
    begin
      Err := 'kind?';
      Result := False;
    end;
  end;
end;

end.
