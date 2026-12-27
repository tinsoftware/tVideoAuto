{ tVideoAuto – hệ thống: thư mục dữ liệu (cài đặt / portable), chạy tiến trình con đọc từng dòng,
  dừng cả cây tiến trình (yt-dlp → ffmpeg), tìm công cụ đi kèm (yt-dlp, ffmpeg, deno).
  Không phụ thuộc LCL – dùng chung cho bản giao diện và bản dòng lệnh. }
unit tva_sys;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Process, fpjson, jsonparser;

type
  TLineEvent = procedure(const Line: string) of object;

  { TLineProcess – chạy chương trình, trả về từng dòng đầu ra (stdout + stderr gộp) }

  TLineProcess = class
  private
    FProc: TProcess;
    FBuf: string;
    FOnLine: TLineEvent;
    FAborted: Boolean;
    procedure Emit(const S: string);
  public
    constructor Create(const Exe: string; Args: TStrings);
    destructor Destroy; override;
    procedure Start;
    { đọc hết dữ liệu đang có; trả về False khi tiến trình đã kết thúc và đọc xong }
    function Pump: Boolean;
    { dừng nhẹ (Ctrl+C / SIGINT) để yt-dlp/ffmpeg kịp đóng file, quá Grace ms thì dừng hẳn cả cây }
    procedure Stop(GraceMs: Integer = 4000);
    function ExitCode: Integer;
    function Pid: Integer;
    { gửi chữ vào đầu vào chuẩn (VD trả lời câu hỏi của rclone) / đóng đầu vào }
    procedure SendInput(const S: string);
    procedure CloseInput;
    property OnLine: TLineEvent read FOnLine write FOnLine;
    property Aborted: Boolean read FAborted;
  end;

{ chạy đồng bộ, gom toàn bộ đầu ra; TimeoutMs = 0 → không giới hạn }
type
  TStopCheck = function: Boolean of object;   // True = dừng tiến trình đang chạy (Hủy việc / tắt app)

function RunCapture(const Exe: string; const Args: array of string; out Output: string;
  TimeoutMs: Integer = 60000; Stop: TStopCheck = nil): Integer;

{ số kiểu ffmpeg / JSON (dấu chấm thập phân) – không theo ngôn ngữ máy (Windows tiếng Việt dùng dấu phẩy) }
function DotFmt: TFormatSettings;
function ExeDir: string;
{ biến môi trường dạng UTF-8 (Windows: đọc bản Unicode – đường dẫn có dấu không hỏng) }
function EnvUtf8(const Name: string): string;
{ tham số dòng lệnh dạng UTF-8 (Windows: ParamStr là bảng mã ANSI → "Kênh thử" thành "K?nh th?") }
function ArgCount: Integer;
function Arg(I: Integer): string;
function DataDir: string;          // cấu hình, lịch sử, danh sách đã tải
{ đọc JSON – thay GetJSON của fpjson: FPC 3.2.2 giải mã SAI hai "\uXXXX" đứng liền nhau (VD "đẹ" trong "đẹp" – yt-dlp luôn
  viết chữ có dấu kiểu \u…) → mất byte, vỡ chữ tiêu đề / tên file. Ở đây đổi \uXXXX (cả cặp surrogate) thành UTF-8 trước. }
function JsonParse(const S: string): TJSONData;
function JsonUnescapeU(const S: string): string;
{ tham số proxy cho curl / yt-dlp: proxy có tên + mật khẩu (user:pass@) → ghi vào file cấu hình 0600 trong DataDir và trỏ tới file
  (-K / --config-locations), KHÔNG để mật khẩu trên dòng lệnh (ai trên máy cũng xem được trong danh sách tiến trình) }
function CurlProxyArgs(const Proxy: string): TStringArray;
function YtdlpProxyArgs(const Proxy: string): TStringArray;
function ToolsDir: string;         // yt-dlp, ffmpeg, deno tải về tự động
{ cookie do Trình duyệt trong app (Windows, WebView2) ghi ra – định dạng Netscape cho yt-dlp --cookies }
function AppCookiesFile: string;
function IsPortable: boolean;
function DefaultOutputDir: string;
function ExeName(const Base: string): string;   // thêm .exe trên Windows
{ tìm công cụ: thư mục tools → cạnh exe → PATH; '' nếu không có }
function FindTool(const Base: string): string;
function OSName: string;           // 'windows' | 'macos' | 'linux'
function NowStamp: string;         // 2026-12-03 21:05:09
function SafeFileName(const S: string; MaxLen: Integer = 120): string;
function HumanBytes(B: Int64): string;
function HumanDuration(Sec: Int64): string;
function FileSizeOf(const FN: string): Int64;
{ thay FN bằng Tmp trong một bước (đổi tên đè – không xoá FN trước: mất điện giữa chừng vẫn còn bản cũ hoặc bản mới) }
function ReplaceFileSafe(const Tmp, FN: string): Boolean;
{ ghi danh sách dòng ra FN qua file tạm; lỗi (ổ đầy, file bị khoá) → False + Err, FN giữ nguyên }
function SaveLinesSafe(SL: TStrings; const FN: string; out Err: string): Boolean;
{ lần ghi trước dừng sau khi tạo FN.tmp mà chưa kịp đổi tên (không còn FN) → lấy lại bản tạm }
procedure RecoverTmpFile(const FN: string);
procedure OpenInShell(const PathOrUrl: string);
{ chỉ cho một phiên tVideoAuto dùng một thư mục dữ liệu (giao diện hoặc --watch) – False nếu đã có phiên khác }
function AcquireInstanceLock: Boolean;
{ nhả khóa 1 phiên (trước khi mở lại app) }
procedure ReleaseInstanceLock;
{ chạy lại chính app (đổi ngôn ngữ / cỡ chữ / sau khi cập nhật) – phiên mới chờ phiên này thoát }
procedure RelaunchSelf;
{ dung lượng trống / tổng của ổ chứa Dir (byte); -1 nếu không đọc được }
function DiskFreeOf(const Dir: string; out Total: Int64): Int64;
{ curl có sẵn (Windows 10+ / macOS / Linux) }
function CurlExe: string;

implementation

uses
  {$IFDEF WINDOWS}Windows, ShellApi,{$ENDIF}
  {$IFDEF UNIX}BaseUnix, Unix,{$ENDIF}
  tva_brand;

{ Tiến trình con (yt-dlp là Python) phải in UTF-8 để tên video có dấu không bị lỗi.
  Windows: đặt biến cho chính tiến trình này (khởi động) → con tự kế thừa; KHÔNG chép môi trường qua TProcess vì
  GetEnvironmentString trả bảng mã ANSI (đường dẫn có dấu như C:\Users\Hùng sẽ hỏng). Unix: chép môi trường (đánh số từ 1). }
procedure CopyEnvUtf8(Env: TStrings);
{$IFNDEF WINDOWS}
var
  i: Integer;
{$ENDIF}
begin
  {$IFNDEF WINDOWS}
  for i := 1 to GetEnvironmentVariableCount do
    Env.Add(GetEnvironmentString(i));
  Env.Add('PYTHONIOENCODING=utf-8');
  Env.Add('PYTHONUTF8=1');
  {$ENDIF}
end;

{ TLineProcess }

constructor TLineProcess.Create(const Exe: string; Args: TStrings);
begin
  inherited Create;
  FProc := TProcess.Create(nil);
  FProc.Executable := Exe;
  FProc.Parameters.Assign(Args);
  FProc.Options := [poUsePipes, poStderrToOutPut, poNoConsole];
  FProc.ShowWindow := swoHIDE;
  // yt-dlp in UTF-8 dù Windows đang dùng bảng mã khác
  FProc.Environment.Clear;
end;

destructor TLineProcess.Destroy;
begin
  if FProc.Running then
    Stop(1500);
  FProc.Free;
  inherited Destroy;
end;

procedure TLineProcess.Start;
begin
  CopyEnvUtf8(FProc.Environment);
  FProc.Execute;
end;

procedure TLineProcess.SendInput(const S: string);
begin
  if (S <> '') and FProc.Running then
  try
    FProc.Input.Write(S[1], Length(S));
  except
  end;
end;

procedure TLineProcess.CloseInput;
begin
  try
    FProc.CloseInput;
  except
  end;
end;

procedure TLineProcess.Emit(const S: string);
var
  L: string;
begin
  L := S;
  while (L <> '') and (L[Length(L)] in [#13, #10]) do
    SetLength(L, Length(L) - 1);
  if (L <> '') and Assigned(FOnLine) then
    FOnLine(L);
end;

function TLineProcess.Pump: Boolean;
var
  n, p: Integer;
  chunk: string;
  got: Boolean;
begin
  got := False;
  n := FProc.Output.NumBytesAvailable;
  while n > 0 do
  begin
    SetLength(chunk, n);
    n := FProc.Output.Read(chunk[1], n);
    if n <= 0 then
      Break;
    SetLength(chunk, n);
    FBuf := FBuf + chunk;
    got := True;
    n := FProc.Output.NumBytesAvailable;
  end;
  // tách dòng theo \n hoặc \r (thanh tiến trình của yt-dlp dùng \r khi không có --newline)
  repeat
    p := 1;
    while (p <= Length(FBuf)) and not (FBuf[p] in [#10, #13]) do
      Inc(p);
    if p > Length(FBuf) then
      Break;
    Emit(Copy(FBuf, 1, p - 1));
    Delete(FBuf, 1, p);
  until False;
  if FProc.Running then
    Exit(True);
  if (not got) and (FProc.Output.NumBytesAvailable = 0) then
  begin
    if FBuf <> '' then
      Emit(FBuf);
    FBuf := '';
    Exit(False);
  end;
  Result := True;
end;

{$IFDEF WINDOWS}
procedure KillTree(Pid: DWORD);
var
  o: string;
begin
  // taskkill /T dừng cả yt-dlp lẫn ffmpeg do nó gọi
  RunCapture('taskkill', ['/PID', IntToStr(Pid), '/T', '/F'], o, 10000);
end;
{$ENDIF}

procedure TLineProcess.Stop(GraceMs: Integer);
var
  t: QWord;
  o: string;
begin
  if not FProc.Running then
    Exit;
  FAborted := True;
  {$IFDEF UNIX}
  // SIGINT cho các tiến trình con trước (ffmpeg ghi nốt phần cuối file), rồi tới yt-dlp
  RunCapture('pkill', ['-INT', '-P', IntToStr(FProc.ProcessID)], o, 3000);
  FpKill(FProc.ProcessID, SIGINT);
  {$ENDIF}
  {$IFDEF WINDOWS}
  // không gửi được Ctrl+C cho tiến trình không có console → dừng nhẹ bằng taskkill (không /F) rồi mới /F
  RunCapture('taskkill', ['/PID', IntToStr(FProc.ProcessID), '/T'], o, 3000);
  {$ENDIF}
  t := GetTickCount64;
  while FProc.Running and (GetTickCount64 - t < QWord(GraceMs)) do
  begin
    Pump;
    Sleep(100);
  end;
  if FProc.Running then
  begin
    {$IFDEF WINDOWS}
    KillTree(FProc.ProcessID);
    {$ELSE}
    RunCapture('pkill', ['-KILL', '-P', IntToStr(FProc.ProcessID)], o, 3000);
    {$ENDIF}
    FProc.Terminate(1);
  end;
  while Pump do
    Sleep(20);
end;

function TLineProcess.ExitCode: Integer;
begin
  Result := FProc.ExitCode;
end;

function TLineProcess.Pid: Integer;
begin
  Result := FProc.ProcessID;
end;

function RunCapture(const Exe: string; const Args: array of string; out Output: string; TimeoutMs: Integer;
  Stop: TStopCheck): Integer;
var
  p: TProcess;
  buf: string;
  n: Integer;
  t: QWord;
  a: string;
begin
  Output := '';
  Result := -1;
  p := TProcess.Create(nil);
  try
    p.Executable := Exe;
    for a in Args do
      p.Parameters.Add(a);
    p.Options := [poUsePipes, poStderrToOutPut, poNoConsole];
    p.ShowWindow := swoHIDE;
    CopyEnvUtf8(p.Environment);
    try
      p.Execute;
    except
      on E: Exception do
      begin
        Output := E.Message;
        Exit(-1);
      end;
    end;
    t := GetTickCount64;
    repeat
      n := p.Output.NumBytesAvailable;
      if n > 0 then
      begin
        SetLength(buf, n);
        n := p.Output.Read(buf[1], n);
        if n > 0 then
          Output := Output + Copy(buf, 1, n);
      end
      else if p.Running then
        Sleep(15);
      if Assigned(Stop) and p.Running and Stop() then
      begin
        p.Terminate(125);
        Output := Output + LineEnding + 'stopped';   {noi18n}
        Break;
      end;
      if (TimeoutMs > 0) and p.Running and (GetTickCount64 - t > QWord(TimeoutMs)) then
      begin
        p.Terminate(124);
        Output := Output + LineEnding + 'timeout';
        Break;
      end;
    until (not p.Running) and (p.Output.NumBytesAvailable = 0);
    Result := p.ExitCode;
  finally
    p.Free;
  end;
end;

function DotFmt: TFormatSettings;
begin
  Result := DefaultFormatSettings;
  Result.DecimalSeparator := '.';
  Result.ThousandSeparator := ',';
end;

function ExeDir: string;
{$IFDEF WINDOWS}
var
  buf: array[0..MAX_PATH * 4] of WideChar;
  n: DWORD;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  // bản Unicode: thư mục portable có dấu (D:\Công cụ\tVideoAuto) không hỏng
  n := GetModuleFileNameW(0, @buf[0], Length(buf));
  if n > 0 then
    Exit(IncludeTrailingPathDelimiter(ExtractFilePath(UTF8Encode(WideString(PWideChar(@buf[0]))))));
  {$ENDIF}
  Result := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
end;

function IsPortable: boolean;
begin
  // bản portable: có file portable.txt (hoặc thư mục data) cạnh exe
  Result := FileExists(ExeDir + 'portable.txt') or DirectoryExists(ExeDir + 'data');
end;

{$IFDEF WINDOWS}
function CommandLineToArgvW(lpCmdLine: PWideChar; out pNumArgs: Integer): PPWideChar; stdcall; external 'shell32.dll';

var
  GArgs: array of string;
  GArgsOk: Boolean = False;

procedure LoadArgs;
var
  p: PPWideChar;
  n, i: Integer;
begin
  GArgsOk := True;
  p := CommandLineToArgvW(GetCommandLineW, n);
  if p = nil then
    Exit;
  SetLength(GArgs, n);
  for i := 0 to n - 1 do
    GArgs[i] := UTF8Encode(WideString(p[i]));
  LocalFree(HLOCAL(p));
end;
{$ENDIF}

function ArgCount: Integer;
begin
  {$IFDEF WINDOWS}
  if not GArgsOk then
    LoadArgs;
  if Length(GArgs) > 0 then
    Exit(Length(GArgs) - 1);
  {$ENDIF}
  Result := ParamCount;
end;

function Arg(I: Integer): string;
begin
  {$IFDEF WINDOWS}
  if not GArgsOk then
    LoadArgs;
  if Length(GArgs) > 0 then
  begin
    if (I >= 0) and (I < Length(GArgs)) then
      Exit(GArgs[I]);
    Exit('');
  end;
  {$ENDIF}
  Result := ParamStr(I);
end;

function EnvUtf8(const Name: string): string;
begin
  {$IFDEF WINDOWS}
  Result := UTF8Encode(SysUtils.GetEnvironmentVariable(UnicodeString(Name)));
  {$ELSE}
  Result := SysUtils.GetEnvironmentVariable(Name);
  {$ENDIF}
end;

{$IFDEF UNIX}
var
  GDataDirSecured: Boolean = False;
{$ENDIF}

function DataDir: string;
var
  env: string;
begin
  env := EnvUtf8('TVA_DATA');
  if env <> '' then
    Result := IncludeTrailingPathDelimiter(env)
  else if IsPortable then
    Result := ExeDir + 'data' + PathDelim
  else
  begin
    // cố định theo tên app (không theo tên exe) → tVideoAuto.exe và tVideoAuto-cli.exe dùng chung bảng kênh
    {$IF defined(WINDOWS)}
    Result := EnvUtf8('LOCALAPPDATA');
    if Result = '' then
      Result := EnvUtf8('APPDATA');
    Result := IncludeTrailingPathDelimiter(Result) + AppName + PathDelim;
    {$ELSEIF defined(DARWIN)}
    Result := EnvUtf8('HOME') + '/Library/Application Support/' + AppName + '/';
    {$ELSE}
    Result := EnvUtf8('XDG_CONFIG_HOME');
    if Result = '' then
      Result := EnvUtf8('HOME') + '/.config';
    Result := IncludeTrailingPathDelimiter(Result) + AppName + '/';
    {$ENDIF}
  end;
  ForceDirectories(Result);
  {$IFDEF UNIX}
  // thư mục dữ liệu có mã đăng nhập / phản hồi API tạm → chỉ chủ máy đọc được (một lần mỗi phiên)
  if not GDataDirSecured then
  begin
    GDataDirSecured := True;
    FpChmod(ExcludeTrailingPathDelimiter(Result), &700);
  end;
  {$ENDIF}
end;

function AppCookiesFile: string;
begin
  Result := DataDir + 'browser-cookies.txt';
end;

function ToolsDir: string;
begin
  Result := DataDir + 'tools' + PathDelim;
  ForceDirectories(Result);
end;

function DefaultOutputDir: string;
var
  home: string;
begin
  {$IFDEF WINDOWS}
  home := EnvUtf8('USERPROFILE');
  Result := IncludeTrailingPathDelimiter(home) + 'Videos' + PathDelim + AppName;
  {$ELSE}
  home := EnvUtf8('HOME');
  {$IFDEF DARWIN}
  Result := home + '/Movies/' + AppName;
  {$ELSE}
  Result := home + '/Videos/' + AppName;
  {$ENDIF}
  {$ENDIF}
end;

function ExeName(const Base: string): string;
begin
  {$IFDEF WINDOWS}
  Result := Base + '.exe';
  {$ELSE}
  Result := Base;
  {$ENDIF}
end;

function DiskFreeOf(const Dir: string; out Total: Int64): Int64;
var
  d: string;
  {$IFDEF WINDOWS}
  avail, tot, fr: QWord;
  w: UnicodeString;
  {$ELSE}
  st: TStatFs;
  {$ENDIF}
begin
  Result := -1;
  Total := 0;
  d := ExcludeTrailingPathDelimiter(ExpandFileName(Dir));
  // thư mục chưa tạo → đi ngược lên thư mục cha có thật
  while (d <> '') and not DirectoryExists(d) and (ExtractFileDir(d) <> d) do
    d := ExtractFileDir(d);
  {$IFDEF WINDOWS}
  w := UnicodeString(IncludeTrailingPathDelimiter(d));
  if GetDiskFreeSpaceExW(PWideChar(w), @avail, @tot, @fr) then
  begin
    Result := Int64(avail);
    Total := Int64(tot);
  end;
  {$ELSE}
  if fpStatFS(PChar(d), @st) = 0 then
  begin
    Result := Int64(st.bavail) * Int64(st.bsize);
    Total := Int64(st.blocks) * Int64(st.bsize);
  end;
  {$ENDIF}
end;

function CurlExe: string;
begin
  Result := FindTool('curl');
  {$IFDEF WINDOWS}
  if Result = '' then
    Result := SysUtils.GetEnvironmentVariable('SystemRoot') + '\System32\curl.exe';
  {$ENDIF}
end;

function FindTool(const Base: string): string;
var
  names: array of string;
  n: string;
begin
  // bản yt-dlp cho macOS tên là yt-dlp_macos
  {$IFDEF DARWIN}
  if Base = 'yt-dlp' then
    names := ['yt-dlp_macos', 'yt-dlp']
  else
  {$ENDIF}
    names := [Base];
  for n in names do
  begin
    Result := ToolsDir + ExeName(n);
    if FileExists(Result) then
      Exit;
    Result := ExeDir + ExeName(n);
    if FileExists(Result) then
      Exit;
    Result := ExeSearch(ExeName(n), SysUtils.GetEnvironmentVariable('PATH'));
    if Result <> '' then
      Exit;
    {$IFDEF DARWIN}
    for Result in ['/opt/homebrew/bin/' + n, '/usr/local/bin/' + n] do
      if FileExists(Result) then
        Exit;
    {$ENDIF}
  end;
  Result := '';
end;

function OSName: string;
begin
  {$IF defined(WINDOWS)}
  Result := 'windows';
  {$ELSEIF defined(DARWIN)}
  Result := 'macos';
  {$ELSE}
  Result := 'linux';
  {$ENDIF}
end;

function NowStamp: string;
begin
  Result := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
end;

function SafeFileName(const S: string; MaxLen: Integer): string;
var
  i: Integer;
  c: Char;
begin
  Result := '';
  for i := 1 to Length(S) do
  begin
    c := S[i];
    if c in ['<', '>', ':', '"', '/', '\', '|', '?', '*', #0..#31] then
      Result := Result + '_'
    else
      Result := Result + c;
  end;
  Result := Trim(Result);
  while (Result <> '') and (Result[Length(Result)] in ['.', ' ']) do
    SetLength(Result, Length(Result) - 1);
  // cắt theo ký tự UTF-8 (không cắt giữa một chữ có dấu)
  if Length(Result) > MaxLen * 2 then
  begin
    i := MaxLen * 2;
    while (i > 1) and ((Ord(Result[i + 1]) and $C0) = $80) do
      Dec(i);
    Result := Trim(Copy(Result, 1, i));
  end;
  if Result = '' then
    Result := '_';
end;

function HumanBytes(B: Int64): string;
const
  U: array[0..4] of string = ('B', 'KB', 'MB', 'GB', 'TB');
var
  v: Double;
  i: Integer;
begin
  v := B;
  i := 0;
  while (v >= 1024) and (i < High(U)) do
  begin
    v := v / 1024;
    Inc(i);
  end;
  if i = 0 then
    Result := IntToStr(B) + ' B'
  else if (i >= 3) and (v < 10) then
    Result := FormatFloat('0.00', v) + ' ' + U[i]   // 1.96 GB – không làm tròn thành "2.0 GB" sát ngưỡng
  else
    Result := FormatFloat('0.0', v) + ' ' + U[i];
end;

function HumanDuration(Sec: Int64): string;
begin
  if Sec < 0 then
    Sec := 0;
  if Sec >= 3600 then
    Result := Format('%d:%.2d:%.2d', [Sec div 3600, (Sec div 60) mod 60, Sec mod 60])
  else
    Result := Format('%.2d:%.2d', [Sec div 60, Sec mod 60]);
end;

function ReplaceFileSafe(const Tmp, FN: string): Boolean;
begin
  {$IFDEF WINDOWS}
  Result := MoveFileExW(PWideChar(UnicodeString(Tmp)), PWideChar(UnicodeString(FN)),
    MOVEFILE_REPLACE_EXISTING or $8 {MOVEFILE_WRITE_THROUGH});
  {$ELSE}
  Result := fpRename(Tmp, FN) = 0;   // rename(2) đè đích một bước
  {$ENDIF}
end;

function SaveLinesSafe(SL: TStrings; const FN: string; out Err: string): Boolean;
var
  tmp: string;
begin
  Err := '';
  tmp := FN + '.tmp';
  try
    SL.SaveToFile(tmp);
  except
    on E: Exception do
    begin
      SysUtils.DeleteFile(tmp);
      Err := E.Message;
      Exit(False);
    end;
  end;
  Result := ReplaceFileSafe(tmp, FN);
  if not Result then
  begin
    SysUtils.DeleteFile(tmp);
    Err := 'cannot replace ' + ExtractFileName(FN);   {noi18n}
  end;
end;

procedure RecoverTmpFile(const FN: string);
begin
  if not FileExists(FN) and FileExists(FN + '.tmp') then
    SysUtils.RenameFile(FN + '.tmp', FN);
end;

function FileSizeOf(const FN: string): Int64;
var
  sr: TSearchRec;
begin
  Result := 0;
  if FindFirst(FN, faAnyFile, sr) = 0 then
  begin
    Result := sr.Size;
    SysUtils.FindClose(sr);
  end;
end;

var
  GLock: TFileStream = nil;

function AcquireInstanceLock: Boolean;
begin
  Result := GLock <> nil;
  if Result then
    Exit;
  try
    GLock := TFileStream.Create(DataDir + 'running.lock', fmCreate or fmShareExclusive);
    Result := True;
  except
    GLock := nil;
    Result := False;
  end;
end;

procedure ReleaseInstanceLock;
begin
  FreeAndNil(GLock);
end;

procedure RelaunchSelf;
var
  p: TProcess;
begin
  ReleaseInstanceLock;
  p := TProcess.Create(nil);
  try
    p.Executable := ParamStr(0);
    p.Parameters.Add('--relaunch');
    p.InheritHandles := False;
    p.Options := [];
    try
      p.Execute;
    except
    end;
  finally
    p.Free;
  end;
end;

procedure OpenInShell(const PathOrUrl: string);
var
  o: string;
begin
  {$IFDEF WINDOWS}
  ShellExecuteW(0, 'open', PWideChar(UTF8Decode(PathOrUrl)), nil, nil, SW_SHOWNORMAL);
  {$ELSE}
  {$IFDEF DARWIN}
  RunCapture('open', [PathOrUrl], o, 5000);
  {$ELSE}
  RunCapture('xdg-open', [PathOrUrl], o, 5000);
  {$ENDIF}
  {$ENDIF}
end;

var
  GProxyLock: TRTLCriticalSection;
  GProxyCurl, GProxyYt: string;   // nội dung đã ghi (không ghi lại mỗi lần gọi)

procedure WriteProxyConf(const FN, Content: string; var Last: string);
var
  fs: TFileStream;
begin
  EnterCriticalSection(GProxyLock);
  try
    if (Last = Content) and FileExists(FN) then
      Exit;
    fs := TFileStream.Create(FN, fmCreate);
    try
      {$IFDEF UNIX}
      FpChmod(FN, &600);   // chỉ chủ máy đọc – trước khi ghi mật khẩu
      {$ENDIF}
      if Content <> '' then
        fs.WriteBuffer(Content[1], Length(Content));
    finally
      fs.Free;
    end;
    Last := Content;
  finally
    LeaveCriticalSection(GProxyLock);
  end;
end;

function ProxyHasSecret(const Proxy: string): Boolean;
var
  p: Integer;
begin
  p := Pos('://', Proxy);
  if p = 0 then
    p := 1
  else
    Inc(p, 3);
  Result := Pos('@', Copy(Proxy, p, MaxInt)) > 0;
end;

function CurlProxyArgs(const Proxy: string): TStringArray;
var
  fn: string;
begin
  Result := nil;
  if Proxy = '' then
    Exit;
  if not ProxyHasSecret(Proxy) then
    Exit(['-x', Proxy]);
  fn := DataDir + 'proxy-curl.conf';
  WriteProxyConf(fn, 'proxy = "' + StringReplace(StringReplace(Proxy, '\', '\\', [rfReplaceAll]), '"', '\"', [rfReplaceAll]) + '"' + LineEnding,
    GProxyCurl);   {noi18n}
  Result := ['-K', fn];
end;

function YtdlpProxyArgs(const Proxy: string): TStringArray;
var
  fn: string;
begin
  Result := nil;
  if Proxy = '' then
    Exit;
  if not ProxyHasSecret(Proxy) then
    Exit(['--proxy', Proxy]);
  fn := DataDir + 'proxy-ytdlp.conf';
  WriteProxyConf(fn, '--proxy "' + StringReplace(Proxy, '"', '\"', [rfReplaceAll]) + '"' + LineEnding, GProxyYt);   {noi18n}
  Result := ['--config-locations', fn];
end;

function JsonUnescapeU(const S: string): string;
var
  i, n, c, c2: Integer;
  sb: TStringBuilder;

  function Hex4(P: Integer; out V: Integer): Boolean;
  var
    k: Integer;
  begin
    V := 0;
    Result := P + 3 <= n;
    if not Result then
      Exit;
    for k := P to P + 3 do
      case S[k] of
        '0'..'9': V := V * 16 + Ord(S[k]) - 48;
        'a'..'f': V := V * 16 + Ord(S[k]) - 87;
        'A'..'F': V := V * 16 + Ord(S[k]) - 55;
      else
        Exit(False);
      end;
  end;

  procedure PutCp(Cp: Integer);
  begin
    if Cp < $80 then
      sb.Append(Chr(Cp))
    else if Cp < $800 then
      sb.Append(Chr($C0 or (Cp shr 6))).Append(Chr($80 or (Cp and $3F)))
    else if Cp < $10000 then
      sb.Append(Chr($E0 or (Cp shr 12))).Append(Chr($80 or ((Cp shr 6) and $3F))).Append(Chr($80 or (Cp and $3F)))
    else
      sb.Append(Chr($F0 or (Cp shr 18))).Append(Chr($80 or ((Cp shr 12) and $3F))).Append(Chr($80 or ((Cp shr 6) and $3F)))
        .Append(Chr($80 or (Cp and $3F)));
  end;

begin
  if Pos('\u', S) = 0 then
    Exit(S);
  n := Length(S);
  sb := TStringBuilder.Create(n);
  try
    i := 1;
    while i <= n do
    begin
      if (S[i] = '\') and (i < n) then
      begin
        if (S[i + 1] = 'u') and Hex4(i + 2, c) and (c >= $20) and (c <> $22) and (c <> $5C) then
        begin
          // cặp surrogate (emoji): \uD83D\uDE97
          if (c >= $D800) and (c <= $DBFF) and (i + 11 <= n) and (S[i + 6] = '\') and (S[i + 7] = 'u') and Hex4(i + 8, c2) and
            (c2 >= $DC00) and (c2 <= $DFFF) then
          begin
            PutCp($10000 + ((c - $D800) shl 10) + (c2 - $DC00));
            Inc(i, 12);
            Continue;
          end;
          if (c >= $D800) and (c <= $DFFF) then
          begin
            sb.Append(Copy(S, i, 6));   // nửa cặp lẻ – để nguyên cho fpjson
            Inc(i, 6);
            Continue;
          end;
          PutCp(c);
          Inc(i, 6);
          Continue;
        end;
        // \" \\ \n … (và \u điều khiển / dấu nháy) giữ nguyên – nhảy qua cả 2 ký tự để "\\u…" không bị hiểu nhầm
        sb.Append(S[i]).Append(S[i + 1]);
        Inc(i, 2);
        Continue;
      end;
      sb.Append(S[i]);
      Inc(i);
    end;
    Result := sb.ToString;
  finally
    sb.Free;
  end;
end;

function JsonParse(const S: string): TJSONData;
begin
  Result := GetJSON(JsonUnescapeU(S));
end;

initialization
  InitCriticalSection(GProxyLock);
  // số của ffmpeg / yt-dlp / JSON luôn dùng dấu chấm thập phân – Windows tiếng Việt (dấu phẩy) đọc sai thời lượng, tiến độ…
  DefaultFormatSettings.DecimalSeparator := '.';
  DefaultFormatSettings.ThousandSeparator := ',';
  {$IFDEF WINDOWS}
  SetEnvironmentVariableW('PYTHONIOENCODING', 'utf-8');
  SetEnvironmentVariableW('PYTHONUTF8', '1');
  {$ENDIF}

finalization
  DoneCriticalSection(GProxyLock);
  GLock.Free;
end.
