{ tVideoAuto – Trợ lý AI (MCP): đường vào cho tva_mcp
  • Máy chủ cục bộ: HTTP chỉ nghe 127.0.0.1 (cổng 47863…47872), POST /mcp, cần "Authorization: Bearer <mã>" –
    mã + cổng ghi ở DataDir/mcp-local.json (chỉ người dùng máy này đọc được). tVideoAuto-cli --mcp đọc file đó
    rồi chuyển từng dòng JSON-RPC của trợ lý AI (stdio) tới đây. Chặn yêu cầu từ trang web (Host / Origin lạ).
  • MCP từ xa (GĐ2): luồng hỏi vòng tvideoauto.tinsoftware.net/api/v1/home/poll bằng mã kết nối (curl, mã trong file
    header tạm – không lộ trên dòng lệnh) → chạy McpHandle → gửi kết quả /api/v1/home/reply. Máy chủ web không lưu mã
    (chỉ băm SHA-256 để ghép cặp). Mã tạo bằng nguồn ngẫu nhiên của hệ điều hành.
  Không phụ thuộc LCL (dùng cả trong tVideoAuto-cli --watch). }
unit tva_mcpserver;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

const
  MCP_PORT_FIRST = 47863;
  MCP_PORT_LAST = 47872;
  MCP_WEB_BASE = 'https://tvideoauto.tinsoftware.net';

{ bật / tắt theo Store.Settings (McpOn, McpRemote) – gọi lúc mở app / --watch và sau khi đổi cài đặt }
procedure StartMcp;
procedure StopMcp;
procedure RestartMcp;
{ ép bật máy chủ cục bộ dù McpOn tắt (tVideoAuto --mcp-serve do cầu nối mở) }
procedure ForceMcpLocal;
{ dòng trạng thái cho Cài đặt }
function McpLocalStatus: string;
function McpRemoteStatus: string;
{ đọc mcp-local.json (cổng + mã) – cầu nối CLI dùng }
function McpLocalInfo(out Port: Integer; out Token: string): Boolean;
function McpLocalInfoFile: string;
{ máy chủ web (TVA_MCP_BASE thay khi kiểm thử) }
function McpWebBase: string;
{ link MCP từ xa của máy này ('' khi chưa có mã) }
function McpRemoteUrl: string;
{ tạo mã kết nối mới (40 ký tự, nguồn ngẫu nhiên của hệ điều hành) – ghi Settings.McpToken (đã mã hóa), lưu }
function McpNewToken: string;
{ đường dẫn tVideoAuto-cli cạnh app; cấu hình JSON cho Claude Desktop / Cursor… }
function McpCliPath: string;
function McpClientConfig: string;
{ ngẫu nhiên an toàn (URL-safe) }
function SecureToken(Len: Integer): string;

implementation

uses
  {$IFDEF WINDOWS}Windows,{$ENDIF}
  StrUtils, Math, fpjson, jsonparser, fphttpserver, httpdefs, tva_brand, tva_sys, tva_model, tva_mcp, tva_youtube, tva_i18n,
  tva_license;

type
  { chỉ nghe 127.0.0.1 (Address của FPC 3.2.2 là protected) }
  TMcpHttp = class(TFPHttpServer)
  public
    property Address;
  end;

  TMcpLocal = class(TThread)
  private
    FSrv: TMcpHttp;
    FToken: string;
    procedure DoRequest(Sender: TObject; var ARequest: TFPHTTPConnectionRequest; var AResponse: TFPHTTPConnectionResponse);
    procedure DoIdle(Sender: TObject);
  protected
    procedure Execute; override;
  public
    constructor Create;
  end;

  TMcpRemote = class(TThread)
  private
    FToken, FHdr: string;
  protected
    procedure Execute; override;
  public
    constructor Create(const AToken: string);
  end;

var
  GLock: TRTLCriticalSection;
  GLocal: TMcpLocal = nil;
  GRemote: TMcpRemote = nil;
  GLocalStatus: string = '';
  GRemoteStatus: string = '';
  GForce: Boolean = False;

procedure SetLocalStatus(const S: string);
begin
  EnterCriticalSection(GLock);
  GLocalStatus := S;
  LeaveCriticalSection(GLock);
end;

procedure SetRemoteStatus(const S: string);
begin
  EnterCriticalSection(GLock);
  GRemoteStatus := S;
  LeaveCriticalSection(GLock);
end;

function McpLocalStatus: string;
begin
  EnterCriticalSection(GLock);
  Result := GLocalStatus;
  LeaveCriticalSection(GLock);
end;

function McpRemoteStatus: string;
begin
  EnterCriticalSection(GLock);
  Result := GRemoteStatus;
  LeaveCriticalSection(GLock);
end;

{ ---------- ngẫu nhiên an toàn ---------- }

{$IFDEF WINDOWS}
function RtlGenRandom(RandomBuffer: Pointer; RandomBufferLength: ULONG): BOOLEAN; stdcall;
  external 'advapi32.dll' name 'SystemFunction036';
{$ENDIF}

function SecureToken(Len: Integer): string;
const
  Chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';   // 62 ký tự
var
  buf: array of Byte;
  i, k: Integer;
  ok: Boolean;
  {$IFNDEF WINDOWS}
  fs: TFileStream;
  {$ENDIF}
begin
  SetLength(buf, Len * 2);
  ok := False;
  {$IFDEF WINDOWS}
  ok := RtlGenRandom(@buf[0], Length(buf));
  {$ELSE}
  try
    fs := TFileStream.Create('/dev/urandom', fmOpenRead);
    try
      ok := fs.Read(buf[0], Length(buf)) = Length(buf);
    finally
      fs.Free;
    end;
  except
    ok := False;
  end;
  {$ENDIF}
  if not ok then
    raise Exception.Create('no secure random source');   {noi18n}
  Result := '';
  k := 0;
  // bỏ byte ≥ 248 (= 4 × 62) để mỗi ký tự đều xác suất như nhau
  while (Length(Result) < Len) and (k < Length(buf)) do
  begin
    if buf[k] < 248 then
      Result := Result + Chars[buf[k] mod 62 + 1];
    Inc(k);
  end;
  while Length(Result) < Len do
    Result := Result + SecureToken(Len - Length(Result));
  for i := 0 to High(buf) do
    buf[i] := 0;
end;

{ ---------- máy chủ cục bộ ---------- }

function McpLocalInfoFile: string;
begin
  Result := DataDir + 'mcp-local.json';
end;

function McpLocalInfo(out Port: Integer; out Token: string): Boolean;
var
  sl: TStringList;
  d: TJSONData;
begin
  Result := False;
  Port := 0;
  Token := '';
  if not FileExists(McpLocalInfoFile) then
    Exit;
  sl := TStringList.Create;
  try
    try
      sl.LoadFromFile(McpLocalInfoFile);
      d := JsonParse(sl.Text);
      try
        if d is TJSONObject then
        begin
          Port := TJSONObject(d).Get('port', 0);
          Token := TJSONObject(d).Get('token', '');
        end;
      finally
        d.Free;
      end;
    except
    end;
  finally
    sl.Free;
  end;
  Result := (Port > 0) and (Token <> '');
end;

{$IFDEF UNIX}
{ chỉ chủ tài khoản đọc được mã (0600) }
procedure FpChmodFile(const FN: string);
var
  o: string;
begin
  RunCapture('chmod', ['600', FN], o, 5000);
end;
{$ENDIF}

{ Origin đúng máy này: so cả tên máy (không theo tiền tố – "http://127.0.0.1.evil.com" không được) }
function OriginLocal(const Org: string): Boolean;
var
  h, host, port: string;
  p: Integer;
begin
  h := LowerCase(Org);
  if not StartsStr('http://', h) then
    Exit(False);
  Delete(h, 1, 7);
  p := Pos('/', h);
  if p > 0 then
    h := Copy(h, 1, p - 1);
  if StartsStr('[', h) then
  begin
    p := Pos(']', h);
    if p = 0 then
      Exit(False);
    host := Copy(h, 1, p);
    port := Copy(h, p + 1, MaxInt);
  end
  else
  begin
    p := Pos(':', h);
    if p > 0 then
    begin
      host := Copy(h, 1, p - 1);
      port := Copy(h, p, MaxInt);
    end
    else
    begin
      host := h;
      port := '';
    end;
  end;
  Result := ((host = '127.0.0.1') or (host = 'localhost') or (host = '[::1]')) and
    ((port = '') or ((port[1] = ':') and (StrToIntDef(Copy(port, 2, MaxInt), -1) > 0)));
end;

procedure WriteLocalInfo(Port: Integer; const Token: string);
var
  sl: TStringList;
  o: TJSONObject;
begin
  o := TJSONObject.Create(['port', Port, 'token', Token, 'pid', Integer(GetProcessID), 'version', AppVersion]);
  sl := TStringList.Create;
  try
    WriteSecretFile(McpLocalInfoFile, o.AsJSON);   // 0600 trước khi ghi mã (không có khoảng hở như chmod sau)
  finally
    sl.Free;
    o.Free;
  end;
end;

constructor TMcpLocal.Create;
var
  p: Integer;
begin
  // giữ mã cũ (cấu hình HTTP của trợ lý AI vẫn dùng được sau khi mở lại app)
  if not McpLocalInfo(p, FToken) then
    FToken := 'tva_' + SecureToken(40);
  FreeOnTerminate := False;
  inherited Create(False);
end;

procedure TMcpLocal.DoIdle(Sender: TObject);
begin
  if Terminated and (FSrv <> nil) then
    FSrv.Active := False;
end;

function LocalHostOk(const H: string): Boolean;
var
  x: string;
begin
  x := LowerCase(H);
  if Pos(':', x) > 0 then
    x := Copy(x, 1, Pos(':', x) - 1);
  Result := (x = '127.0.0.1') or (x = 'localhost') or (x = '');
end;

procedure TMcpLocal.DoRequest(Sender: TObject; var ARequest: TFPHTTPConnectionRequest;
  var AResponse: TFPHTTPConnectionResponse);
var
  body, org: string;
begin
  AResponse.ContentType := 'application/json';
  AResponse.SetCustomHeader('Cache-Control', 'no-store');
  // chặn trang web gọi vào máy (DNS rebinding, CSRF): Host phải là máy này, không nhận Origin của trang web
  org := ARequest.GetCustomHeader('Origin');
  if not LocalHostOk(ARequest.Host) or ((org <> '') and not OriginLocal(org)) then
  begin
    AResponse.Code := 403;
    AResponse.Content := '{"error":"forbidden"}';
    Exit;
  end;
  if ARequest.PathInfo <> '/mcp' then
  begin
    AResponse.Code := 404;
    AResponse.Content := '{"error":"not found"}';
    Exit;
  end;
  if ARequest.Authorization <> 'Bearer ' + FToken then
  begin
    Sleep(300);
    AResponse.Code := 401;
    AResponse.SetCustomHeader('WWW-Authenticate', 'Bearer realm="tVideoAuto MCP"');
    AResponse.Content := '{"error":"invalid or missing bearer token"}';
    Exit;
  end;
  if ARequest.Method <> 'POST' then
  begin
    AResponse.Code := 405;
    AResponse.SetCustomHeader('Allow', 'POST');
    AResponse.Content := '';
    Exit;
  end;
  body := McpHandle(ARequest.Content, 'http');
  if body = '' then
  begin
    AResponse.Code := 202;
    AResponse.Content := '';
  end
  else
  begin
    AResponse.Code := 200;
    AResponse.Content := body;
  end;
end;

procedure TMcpLocal.Execute;
var
  p: Integer;
begin
  for p := MCP_PORT_FIRST to MCP_PORT_LAST do
  begin
    if Terminated then
      Break;
    FSrv := TMcpHttp.Create(nil);
    try
      FSrv.Address := '127.0.0.1';
      FSrv.Port := p;
      FSrv.Threaded := True;
      FSrv.AcceptIdleTimeout := 500;
      FSrv.OnAcceptIdle := @DoIdle;
      FSrv.OnRequest := @DoRequest;
      try
        WriteLocalInfo(p, FToken);
        SetLocalStatus(Format(_('Đang bật – 127.0.0.1:%d'), [p]));
        FSrv.Active := True;   // chạy tới khi dừng
        Break;
      except
        on E: Exception do
          SetLocalStatus(Format(_('Không mở được cổng %d: %s'), [p, E.Message]));
      end;
    finally
      FreeAndNil(FSrv);
    end;
  end;
  if FileExists(McpLocalInfoFile) and Terminated then
    SysUtils.DeleteFile(McpLocalInfoFile);
  SetLocalStatus(_('Đã tắt'));
end;

{ ---------- MCP từ xa ---------- }

function McpWebBase: string;
begin
  Result := Trim(EnvUtf8('TVA_MCP_BASE'));
  if Result = '' then
    Result := MCP_WEB_BASE;
  while (Result <> '') and (Result[Length(Result)] = '/') do
    SetLength(Result, Length(Result) - 1);
end;

function CurrentToken: string;
begin
  Store.Lock;
  try
    Result := Store.Settings.McpToken;
  finally
    Store.Unlock;
  end;
  if Result <> '' then
    Result := Unprotect(Result);
end;

function McpRemoteUrl: string;
var
  t: string;
begin
  t := CurrentToken;
  if t = '' then
    Exit('');
  Result := McpWebBase + '/mcp/' + t;
end;

function McpNewToken: string;
begin
  Result := 'tva_' + SecureToken(40);
  Store.Lock;
  try
    Store.Settings.McpToken := Protect(Result);
  finally
    Store.Unlock;
  end;
  Store.Save;
end;

constructor TMcpRemote.Create(const AToken: string);
begin
  FToken := AToken;
  FreeOnTerminate := True;   // dừng không chờ (curl đang hỏi vòng tự hết sau ≤ 35 giây)
  inherited Create(False);
end;

{ POST JSON bằng curl; mã trong file header; trả mã HTTP (0 = lỗi mạng) }
function CurlPost(const Url, HdrFile, Body: string; TimeoutSec: Integer; out Resp: string): Integer;
var
  inF, outF, o: string;
  sl: TStringList;
begin
  Resp := '';
  inF := DataDir + 'mcp-req-' + SecureToken(8) + '.json';
  outF := DataDir + 'mcp-resp-' + SecureToken(8) + '.json';
  sl := TStringList.Create;
  try
    sl.Text := Body;
    sl.SaveToFile(inF);
    RunCapture(CurlExe, ['-sS', '-X', 'POST', '-m', IntToStr(TimeoutSec), '-H', '@' + HdrFile,
      '-H', 'Content-Type: application/json', '-A', 'tVideoAuto/' + AppVersion, '--data-binary', '@' + inF,
      '-o', outF, '-w', '%{http_code}', Url], o, (TimeoutSec + 10) * 1000);
    Result := StrToIntDef(RightStr(Trim(o), 3), 0);
    if FileExists(outF) then
    begin
      sl.LoadFromFile(outF);
      Resp := Trim(sl.Text);
    end;
  finally
    sl.Free;
    SysUtils.DeleteFile(inF);
    SysUtils.DeleteFile(outF);
  end;
end;

procedure TMcpRemote.Execute;
var
  code, i, wait: Integer;
  resp, rep, id, body, base: string;
  d: TJSONData;
  reqs: TJSONArray;
  hello, o: TJSONObject;
  sl: TStringList;
begin
  FHdr := DataDir + 'mcp-hdr-' + SecureToken(8) + '.txt';
  sl := TStringList.Create;
  try
    sl.Text := 'Authorization: Bearer ' + FToken;
    sl.SaveToFile(FHdr);
  finally
    sl.Free;
  end;
  {$IFDEF UNIX}
  FpChmodFile(FHdr);
  {$ENDIF}
  base := McpWebBase;
  wait := 0;
  SetRemoteStatus(_('Đang kết nối…'));
  try
    while not Terminated do
    begin
      // một lượt lỗi (ổ đầy khi ghi tệp yêu cầu…) không làm luồng chết im – trước đây GRemote còn trỏ vào luồng đã tự giải phóng
      try
        if wait > 0 then
        begin
          for i := 1 to wait * 2 do
          begin
            if Terminated then
              Exit;
            Sleep(500);
          end;
        end;
        if CurlExe = '' then
        begin
          SetRemoteStatus(_('Không có curl trên máy.'));
          wait := 60;
          Continue;
        end;
        hello := TJSONObject.Create(['v', AppVersion, 'pro', ProActive]);
        try
          code := CurlPost(base + '/api/v1/home/poll', FHdr, hello.AsJSON, 35, resp);
        finally
          hello.Free;
        end;
        if Terminated then
          Exit;
        if code = 401 then
        begin
          SetRemoteStatus(_('Mã kết nối không hợp lệ – tạo mã mới.'));
          wait := 120;
          Continue;
        end;
        if code <> 200 then
        begin
          if code = 0 then
            SetRemoteStatus(_('Mất kết nối tới máy chủ – thử lại sau.'))
          else
            SetRemoteStatus(Format(_('Máy chủ trả lỗi %d – thử lại sau.'), [code]));
          wait := Min(Max(5, wait * 2), 120);
          Continue;
        end;
        wait := 0;
        SetRemoteStatus(Format(_('Đã kết nối – %s'), [FormatDateTime('hh:nn:ss', Now)]));
        try
          d := JsonParse(resp);
        except
          Continue;
        end;
        try
          if not (d is TJSONObject) then
            Continue;
          reqs := TJSONObject(d).Find('reqs', jtArray) as TJSONArray;
          if reqs = nil then
            Continue;
          for i := 0 to reqs.Count - 1 do
          begin
            if Terminated then
              Exit;
            if not (reqs.Items[i] is TJSONObject) then
              Continue;
            id := TJSONObject(reqs.Items[i]).Get('id', '');
            body := TJSONObject(reqs.Items[i]).Get('body', '');
            rep := McpHandle(body, 'remote');
            o := TJSONObject.Create(['id', id, 'body', rep]);
            try
              CurlPost(base + '/api/v1/home/reply', FHdr, o.AsJSON, 20, resp);
            finally
              o.Free;
            end;
          end;
        finally
          d.Free;
        end;
      except
        on E: Exception do
        begin
          SetRemoteStatus(_('Lỗi: ') + E.Message);
          wait := 60;
        end;
      end;
    end;
  finally
    SysUtils.DeleteFile(FHdr);
    // luồng tự giải phóng (FreeOnTerminate): bỏ con trỏ toàn cục nếu còn trỏ vào chính nó – StopMcp / StartMcp không dùng vùng nhớ đã giải phóng
    EnterCriticalSection(GLock);
    try
      if GRemote = Self then
        GRemote := nil;
    finally
      LeaveCriticalSection(GLock);
    end;
  end;
end;

{ ---------- bật / tắt ---------- }

procedure StartMcp;
var
  lo, re: Boolean;
  tok: string;
begin
  Store.Lock;
  try
    lo := Store.Settings.McpOn or GForce;
    re := Store.Settings.McpRemote and (Store.Settings.McpToken <> '');
  finally
    Store.Unlock;
  end;
  if lo and (GLocal = nil) then
    GLocal := TMcpLocal.Create
  else if not lo then
    SetLocalStatus(_('Đã tắt'));
  if re and (GRemote = nil) then
  begin
    tok := CurrentToken;
    if tok = '' then
      tok := McpNewToken;   // bật MCP từ xa (cả --watch) mà chưa có mã: tạo mã
    if tok <> '' then
    begin
      EnterCriticalSection(GLock);   // luồng tự xoá GRemote khi kết thúc – gán trong khoá, trước khi luồng kịp chạy xong
      try
        GRemote := TMcpRemote.Create(tok);
      finally
        LeaveCriticalSection(GLock);
      end;
    end;
  end
  else if not re then
    SetRemoteStatus(_('Đã tắt'));
end;

procedure StopMcp;
begin
  if GLocal <> nil then
  begin
    GLocal.Terminate;
    GLocal.WaitFor;   // ≤ 0,5 giây (AcceptIdleTimeout)
    FreeAndNil(GLocal);
  end;
  EnterCriticalSection(GLock);   // luồng từ xa đang kết thúc cũng xoá GRemote trong khoá này
  try
    if GRemote <> nil then
    begin
      GRemote.Terminate;   // FreeOnTerminate
      GRemote := nil;
    end;
  finally
    LeaveCriticalSection(GLock);
  end;
end;

procedure RestartMcp;
begin
  StopMcp;
  StartMcp;
end;

procedure ForceMcpLocal;
begin
  GForce := True;
end;

{ ---------- cấu hình cho trợ lý AI ---------- }

function McpCliPath: string;
begin
  Result := ExeDir + ExeName('tVideoAuto-cli');
  if not FileExists(Result) and FileExists(ExeDir + ExeName('tvacli')) then
    Result := ExeDir + ExeName('tvacli');   // bản build thử (bin/tvacli)
end;

function McpClientConfig: string;
begin
  Result := McpConfigSnippet(McpCliPath);
end;

initialization
  InitCriticalSection(GLock);
finalization
  DoneCriticalSection(GLock);
end.
