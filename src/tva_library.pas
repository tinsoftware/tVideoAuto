{ tVideoAuto – Thư viện: tìm file video trên máy (tìm cơ bản theo đuôi file).
  Chỉ đọc tên / dung lượng / ngày sửa – không mở nội dung file, không gửi gì ra ngoài.
  Tìm nâng cao (file trùng lặp, file lớn nhất, theo loại / tuổi file, ổ mạng) → gợi ý dùng tFolderAudit (TfaUrl).
  Không phụ thuộc LCL (dùng chung giao diện + dòng lệnh --find-videos). }
unit tva_library;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

const
  { đuôi file video nhận ra (chữ thường, có dấu chấm) }
  LIB_EXTS: array[0..16] of string = ('.mp4', '.mkv', '.webm', '.mov', '.m4v', '.avi', '.flv', '.ts', '.wmv', '.3gp',
    '.mpg', '.mpeg', '.m2ts', '.mts', '.ogv', '.vob', '.f4v');
  LIB_MAX_ITEMS = 200000;   // giới hạn an toàn khi quét
  LIB_MAX_DEPTH = 24;

type
  TLibItem = record
    Path: string;       // đường dẫn đầy đủ
    Name: string;       // tên file (có đuôi)
    Dir: string;        // thư mục chứa
    Ext: string;        // đuôi chữ thường, không dấu chấm (mp4)
    Size: Int64;
    MTime: TDateTime;   // ngày sửa
    Root: Integer;      // vị trí thư mục quét chứa file (trong danh sách thư mục)
  end;
  TLibItems = array of TLibItem;

  { luồng quét nền – giao diện hỏi Done / Found mỗi nhịp đồng hồ (không gọi ngược vào giao diện) }
  TLibScan = class(TThread)
  private
    FDirs: TStringArray;
    FItems: TLibItems;
    FCount: Integer;
    FCur: string;
    FLock: TRTLCriticalSection;
    FDone: Boolean;
    FCancel: Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(const Dirs: TStringArray);
    destructor Destroy; override;
    procedure Cancel;
    function Found: Integer;        // số file đã thấy
    function Current: string;       // thư mục đang quét
    property Done: Boolean read FDone;
    property Items: TLibItems read FItems;   // chỉ đọc sau khi Done
  end;

function IsVideoExt(const FileName: string): Boolean;
{ thư mục quét mặc định: thư mục lưu của app + Video + Tải về + Màn hình nền (chỉ thư mục có thật, không trùng) }
function DefaultLibDirs(const OutputDir: string): TStringArray;
{ thư mục quét từ cài đặt (mỗi dòng một thư mục); trống → mặc định }
function LibDirsOf(const Setting, OutputDir: string): TStringArray;
{ quét đồng bộ (dòng lệnh); Cancel / Count có thể nil }
procedure ScanVideos(const Dirs: TStringArray; var Items: TLibItems; Cancel: PBoolean = nil; Count: PInteger = nil);
{ chữ thường, bỏ dấu tiếng Việt (cả dạng dấu tách rời NFD của macOS) – "hom nay" khớp "Hôm nay" }
function FoldText(const S: string): string;
{ CSV (UTF-8 có BOM để Excel đọc đúng): Tên, Thư mục, Dung lượng (byte), Ngày sửa, Đuôi, Nguồn }
function LibCsvHeader: string;
function LibCsvLine(const It: TLibItem; const Source: string): string;
{ chuyển file vào Thùng rác (Windows: Recycle Bin · macOS: Finder · Linux: gio trash) – không xóa hẳn; False + Err khi không được }
function TrashFile(const FN: string; out Err: string): Boolean;
{ so sánh đường dẫn (Windows / macOS không phân biệt hoa thường) }
function SamePath(const A, B: string): Boolean;

{ ---------- ảnh bìa (kiểu xem thẻ) ---------- }

type
  { luồng nền tạo ảnh bìa PNG 192×108 bằng ffmpeg (khung giây thứ 3) cho các file trong hàng chờ – giao diện hỏi Made
    mỗi nhịp đồng hồ; Want thay hàng chờ (thứ tự = thứ tự đang hiển thị). Ảnh lưu DataDir/library-thumbs/<mã>.png }
  TLibThumbs = class(TThread)
  private
    FLock: TRTLCriticalSection;
    FQueue: TStringArray;     // "đường dẫn|cỡ|ngày sửa" (khoá ảnh)
    FMade: Integer;
    FEvent: PRTLEvent;
  protected
    procedure Execute; override;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Want(const Items: TLibItems; const Rows: array of Integer; Limit: Integer);
    procedure Stop;
    function Made: Integer;   // số ảnh đã tạo (tăng dần) – đổi → giao diện vẽ lại
  end;

{ file ảnh bìa của video (có thể chưa tạo) }
function LibThumbFile(const It: TLibItem): string;
function LibThumbDir: string;

{ ---------- đổi tên theo mẫu / chuyển thư mục ---------- }

const
  { biến của Đổi tên theo mẫu (không kèm {random1}… và biến lấy từ Lịch sử) }
  LIB_RENAME_VARS: array[0..10] of string = ('name', 'folder', 'date', 'time', 'yyyy', 'mm', 'dd', 'hh', 'nn', 'n', 'ext');

{ tên mới (chưa có đuôi) theo mẫu: {name} tên cũ · {folder} thư mục chứa · {date} yyyy-mm-dd · {time} hh-nn ·
  {yyyy} {mm} {dd} {hh} {nn} ngày sửa · {n} số thứ tự (đủ chữ số theo Total) · {ext} đuôi; Extra: biến thêm (channel, title, platform…);
  {random1}… theo biến ngẫu nhiên. Đã lọc ký tự không hợp lệ trong tên file. }
function LibTplName(const Tpl: string; const It: TLibItem; N, Total: Integer; Extra: TStrings): string;
{ file đi kèm cùng tên (ảnh bìa .jpg / .webp, phụ đề .srt / .vi.vtt, .info.json, .nfo…) – đổi tên / chuyển cùng video }
function LibSidecars(const VideoPath: string): TStringArray;
{ đường dẫn mới cho file đi kèm khi video đổi từ OldVideo thành NewVideo (giữ phần đuôi sau tên: ".vi.srt") }
function LibSidecarTarget(const Side, OldVideo, NewVideo: string): string;
{ chuyển / đổi tên một file: RenameFile, khác ổ đĩa → chép (giữ ngày sửa) + so dung lượng + xoá file cũ.
  Không ghi đè file có sẵn. }
function LibMoveFile(const Src, Dst: string; out Err: string): Boolean;

type
  { luồng nền chuyển / đổi tên nhiều video (kèm file đi kèm) – giao diện hỏi Pos / Done }
  TLibMover = class(TThread)
  private
    FSrc, FDst, FErr: TStringArray;
    FPos: Integer;
    FDone: Boolean;
    FCancel: Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(const Srcs, Dsts: TStringArray);
    procedure Cancel;
    property Progress: Integer read FPos;     // số file đã xử lý
    property Done: Boolean read FDone;
    property Srcs: TStringArray read FSrc;
    property Dsts: TStringArray read FDst;
    property Errs: TStringArray read FErr;    // '' = thành công (chỉ đọc sau khi Done)
  end;

{ file còn trên máy? – trả kết quả đã biết (chưa biết → True), việc kiểm tra thật chạy ở luồng nền: ổ mạng / USB đã rút không làm
  đơ giao diện (FileExists trên đường dẫn mạng mất kết nối có thể chờ vài giây mỗi file). Kết quả cũ hơn 60 giây được kiểm lại. }
function FileExistsCached(const FN: string): Boolean;
{ tăng mỗi khi luồng nền biết thêm kết quả khác với điều đã trả – giao diện so số này để vẽ lại }
function FileCheckVersion: Integer;
{ dung lượng ổ của thư mục – số đo gần nhất (luồng nền đo lại mỗi 15 giây, đổi thư mục thì đo ngay); False = chưa đo xong.
  Không tạo thư mục, không chạm ổ trên luồng giao diện (ổ mạng / USB rớt → không đơ) }
function DiskSpaceCached(const Dir: string; out FreeB, Total: Int64): Boolean;

implementation

uses
  {$IFDEF WINDOWS}Windows, ShellApi, windirs,{$ENDIF}
  DateUtils, StrUtils, Math, tva_sys, tva_model;

function IsVideoExt(const FileName: string): Boolean;
var
  e, x: string;
begin
  e := LowerCase(ExtractFileExt(FileName));
  for x in LIB_EXTS do
    if e = x then
      Exit(True);
  Result := False;
end;

function SamePath(const A, B: string): Boolean;
begin
  {$IFDEF LINUX}
  Result := ExcludeTrailingPathDelimiter(A) = ExcludeTrailingPathDelimiter(B);
  {$ELSE}
  Result := SameText(ExcludeTrailingPathDelimiter(A), ExcludeTrailingPathDelimiter(B));
  {$ENDIF}
end;

{$IFDEF UNIX}
{ thư mục XDG (~/.config/user-dirs.dirs) – tên thư mục Video / Tải về đổi theo ngôn ngữ máy }
function XdgDir(const Key, Fallback: string): string;
var
  sl: TStringList;
  i, p: Integer;
  ln, v, home: string;
begin
  home := EnvUtf8('HOME');
  Result := home + '/' + Fallback;
  {$IFNDEF DARWIN}
  sl := TStringList.Create;
  try
    try
      sl.LoadFromFile(IncludeTrailingPathDelimiter(IfThen(EnvUtf8('XDG_CONFIG_HOME') <> '', EnvUtf8('XDG_CONFIG_HOME'),
        home + '/.config')) + 'user-dirs.dirs');
    except
      Exit;
    end;
    for i := 0 to sl.Count - 1 do
    begin
      ln := Trim(sl[i]);
      if StartsStr(Key + '=', ln) then
      begin
        v := Copy(ln, Length(Key) + 2, MaxInt);
        v := StringReplace(v, '"', '', [rfReplaceAll]);
        p := Pos('$HOME', v);
        if p > 0 then
          v := StringReplace(v, '$HOME', home, []);
        if (v <> '') and (ExcludeTrailingPathDelimiter(v) <> home) then
          Result := v;
      end;
    end;
  finally
    sl.Free;
  end;
  {$ENDIF}
end;
{$ENDIF}

function DefaultLibDirs(const OutputDir: string): TStringArray;
  procedure Add(const D: string);
  var
    x: string;
  begin
    if (Trim(D) = '') or not DirectoryExists(D) then
      Exit;
    for x in Result do
      if SamePath(x, D) then
        Exit;
    Insert(ExcludeTrailingPathDelimiter(D), Result, Length(Result));
  end;
var
  home: string;
begin
  Result := nil;
  Add(OutputDir);
  {$IFDEF WINDOWS}
  home := EnvUtf8('USERPROFILE');
  Add(GetWindowsSpecialDir(CSIDL_MYVIDEO, False));
  Add(IncludeTrailingPathDelimiter(home) + 'Downloads');
  Add(GetWindowsSpecialDir(CSIDL_DESKTOPDIRECTORY, False));
  {$ELSE}
  home := EnvUtf8('HOME');
  {$IFDEF DARWIN}
  Add(home + '/Movies');
  Add(home + '/Downloads');
  Add(home + '/Desktop');
  {$ELSE}
  Add(XdgDir('XDG_VIDEOS_DIR', 'Videos'));
  Add(XdgDir('XDG_DOWNLOAD_DIR', 'Downloads'));
  Add(XdgDir('XDG_DESKTOP_DIR', 'Desktop'));
  {$ENDIF}
  {$ENDIF}
end;

function LibDirsOf(const Setting, OutputDir: string): TStringArray;
var
  t: string;
begin
  Result := nil;
  for t in StringReplace(Setting, #13, '', [rfReplaceAll]).Split([#10]) do
    if Trim(t) <> '' then
      Insert(Trim(t), Result, Length(Result));
  if Length(Result) = 0 then
    Result := DefaultLibDirs(OutputDir);
end;

{ bỏ qua thư mục ẩn / hệ thống / thùng rác / thư mục làm việc của app }
function SkipDir(const Name: string): Boolean;
var
  n: string;
begin
  n := LowerCase(Name);
  Result := (n = '') or (n[1] = '.') or (n[1] = '$') or (n = 'system volume information') or (n = 'node_modules') or
    (n = 'appdata') or (n = '__macosx') or (n = '@eadir') or (n = '#recycle') or (n = 'lost+found');
end;

procedure ScanDir(const Dir: string; Root, Depth: Integer; var Items: TLibItems; var N: Integer; Cancel: PBoolean;
  Count: PInteger; Lock: PRTLCriticalSection; Cur: PString);
var
  sr: TSearchRec;
  d: string;
  it: TLibItem;
begin
  if (Depth > LIB_MAX_DEPTH) or (N >= LIB_MAX_ITEMS) then
    Exit;
  if (Cancel <> nil) and Cancel^ then
    Exit;
  d := IncludeTrailingPathDelimiter(Dir);
  if Cur <> nil then
  begin
    if Lock <> nil then EnterCriticalSection(Lock^);
    Cur^ := Dir;
    if Lock <> nil then LeaveCriticalSection(Lock^);
  end;
  if FindFirst(d + '*', faAnyFile or faDirectory, sr) = 0 then
  try
    repeat
      if (Cancel <> nil) and Cancel^ then
        Exit;
      if (sr.Name = '.') or (sr.Name = '..') then
        Continue;
      {$IFDEF UNIX}
      if (sr.Attr and faSymLink) <> 0 then   // không đi theo liên kết (tránh vòng lặp / ổ mạng)
        Continue;
      {$ENDIF}
      if (sr.Attr and faDirectory) <> 0 then
      begin
        if not SkipDir(sr.Name) and ((sr.Attr and faHidden) = 0) and ((sr.Attr and faSysFile) = 0) then
          ScanDir(d + sr.Name, Root, Depth + 1, Items, N, Cancel, Count, Lock, Cur);
      end
      else if IsVideoExt(sr.Name) and (sr.Name[1] <> '.') then
      begin
        it.Path := d + sr.Name;
        it.Name := sr.Name;
        it.Dir := ExcludeTrailingPathDelimiter(d);
        it.Ext := Copy(LowerCase(ExtractFileExt(sr.Name)), 2, 9);
        it.Size := sr.Size;
        it.MTime := FileDateToDateTime(sr.Time);
        it.Root := Root;
        if Lock <> nil then EnterCriticalSection(Lock^);
        try
          if N >= Length(Items) then
            SetLength(Items, Max(256, N * 2));
          Items[N] := it;
          Inc(N);
          if Count <> nil then
            Count^ := N;
        finally
          if Lock <> nil then LeaveCriticalSection(Lock^);
        end;
        if N >= LIB_MAX_ITEMS then
          Exit;
      end;
    until FindNext(sr) <> 0;
  finally
    SysUtils.FindClose(sr);
  end;
end;

procedure ScanAll(const Dirs: TStringArray; var Items: TLibItems; Cancel: PBoolean; Count: PInteger;
  Lock: PRTLCriticalSection; Cur: PString);
var
  i, j, n: Integer;
  dup: Boolean;
  a, b: string;
begin
  Items := nil;
  n := 0;
  for i := 0 to High(Dirs) do
  begin
    // thư mục con của một thư mục đã quét → bỏ (không đếm 2 lần)
    dup := False;
    a := IncludeTrailingPathDelimiter(Dirs[i]);
    for j := 0 to High(Dirs) do
      if j <> i then
      begin
        b := IncludeTrailingPathDelimiter(Dirs[j]);
        if ((Length(a) > Length(b)) and SamePath(Copy(a, 1, Length(b)), b)) or ((j < i) and SamePath(a, b)) then
          dup := True;
      end;
    if not dup and DirectoryExists(Dirs[i]) then
      ScanDir(ExcludeTrailingPathDelimiter(Dirs[i]), i, 0, Items, n, Cancel, Count, Lock, Cur);
  end;
  if Lock <> nil then EnterCriticalSection(Lock^);
  SetLength(Items, n);
  if Lock <> nil then LeaveCriticalSection(Lock^);
end;

procedure ScanVideos(const Dirs: TStringArray; var Items: TLibItems; Cancel: PBoolean; Count: PInteger);
begin
  ScanAll(Dirs, Items, Cancel, Count, nil, nil);
end;

{ TLibScan }

constructor TLibScan.Create(const Dirs: TStringArray);
begin
  FDirs := Copy(Dirs);
  InitCriticalSection(FLock);
  FreeOnTerminate := False;
  inherited Create(False);
end;

destructor TLibScan.Destroy;
begin
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

procedure TLibScan.Execute;
begin
  try
    ScanAll(FDirs, FItems, @FCancel, @FCount, @FLock, @FCur);
  except
    // thư mục không đọc được giữa chừng → giữ phần đã quét
  end;
  FDone := True;
end;

procedure TLibScan.Cancel;
begin
  FCancel := True;
end;

function TLibScan.Found: Integer;
begin
  Result := FCount;
end;

function TLibScan.Current: string;
begin
  EnterCriticalSection(FLock);
  try
    Result := FCur;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

{ ---------- tìm không dấu ---------- }

const
  VN_LO = 'àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ'; {noi18n}
  VN_UP = 'ÀÁẢÃẠĂẰẮẲẴẶÂẦẤẨẪẬÈÉẺẼẸÊỀẾỂỄỆÌÍỈĨỊÒÓỎÕỌÔỒỐỔỖỘƠỜỚỞỠỢÙÚỦŨỤƯỪỨỬỮỰỲÝỶỸỴĐ'; {noi18n}
  VN_BASE = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';

var
  GLo, GUp: UnicodeString;

function FoldText(const S: string): string;
var
  u, r: UnicodeString;
  i, k: Integer;
  c: WideChar;
begin
  u := UTF8Decode(S);
  r := '';
  for i := 1 to Length(u) do
  begin
    c := u[i];
    if (Ord(c) >= $300) and (Ord(c) <= $36F) then   // dấu tách rời (NFD)
      Continue;
    if Ord(c) < 128 then
      c := LowerCase(c)
    else
    begin
      k := Pos(c, GLo);
      if k = 0 then
        k := Pos(c, GUp);
      if k > 0 then
        c := WideChar(VN_BASE[k]);
    end;
    r := r + c;
  end;
  Result := UTF8Encode(r);
end;

{ ---------- Thùng rác ---------- }

function TrashFile(const FN: string; out Err: string): Boolean;
var
  {$IFDEF WINDOWS}
  op: TSHFileOpStructW;
  w: UnicodeString;
  r: Integer;
  {$ELSE}
  o: string;
  {$ENDIF}
begin
  Err := '';
  if not FileExists(FN) then
  begin
    Err := 'not found';   {noi18n}
    Exit(False);
  end;
  {$IFDEF WINDOWS}
  w := UTF8Decode(FN) + #0#0;   // danh sách kết thúc bằng 2 ký tự 0
  FillChar(op, SizeOf(op), 0);
  op.wFunc := FO_DELETE;
  op.pFrom := PWideChar(w);
  op.fFlags := FOF_ALLOWUNDO or FOF_NOCONFIRMATION or FOF_SILENT or FOF_NOERRORUI;
  r := SHFileOperationW(@op);
  Result := (r = 0) and not op.fAnyOperationsAborted and not FileExists(FN);
  if not Result then
    Err := 'SHFileOperation ' + IntToStr(r);   {noi18n}
  {$ELSE}
  {$IFDEF DARWIN}
  RunCapture('osascript', ['-e', 'tell application "Finder" to delete POSIX file "' +
    StringReplace(StringReplace(FN, '\', '\\', [rfReplaceAll]), '"', '\"', [rfReplaceAll]) + '"'], o, 15000);   {noi18n}
  {$ELSE}
  RunCapture('gio', ['trash', FN], o, 15000);   {noi18n}
  {$ENDIF}
  Result := not FileExists(FN);
  if not Result then
    Err := Trim(o);
  {$ENDIF}
end;

{ ---------- ảnh bìa ---------- }

function LibThumbDir: string;
begin
  Result := DataDir + 'library-thumbs' + PathDelim;
end;

{ mã ảnh: FNV-1a 64 bit của đường dẫn + cỡ + ngày sửa (đổi file → ảnh mới) }
function ThumbKey(const It: TLibItem): string;
var
  h: QWord;
  k: string;
  i: Integer;
begin
  k := It.Path + '|' + IntToStr(It.Size) + '|' + FormatDateTime('yyyymmddhhnnss', It.MTime);
  h := QWord($CBF29CE484222325);
  for i := 1 to Length(k) do
  begin
    h := h xor Ord(k[i]);
    {$PUSH}{$Q-}{$R-}
    h := h * QWord($100000001B3);
    {$POP}
  end;
  Result := IntToHex(h, 16);
end;

function LibThumbFile(const It: TLibItem): string;
begin
  Result := LibThumbDir + ThumbKey(It) + '.png';
end;

constructor TLibThumbs.Create;
begin
  InitCriticalSection(FLock);
  FEvent := RTLEventCreate;
  FreeOnTerminate := False;
  inherited Create(False);
end;

destructor TLibThumbs.Destroy;
begin
  Stop;
  WaitFor;
  RTLEventDestroy(FEvent);
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

procedure TLibThumbs.Stop;
begin
  Terminate;
  RTLEventSetEvent(FEvent);
end;

function TLibThumbs.Made: Integer;
begin
  EnterCriticalSection(FLock);
  Result := FMade;
  LeaveCriticalSection(FLock);
end;

procedure TLibThumbs.Want(const Items: TLibItems; const Rows: array of Integer; Limit: Integer);
var
  q: TStringArray;
  n, i: Integer;
begin
  q := nil;
  for n := 0 to High(Rows) do
  begin
    if Length(q) >= Limit then
      Break;
    i := Rows[n];
    if (i < 0) or (i > High(Items)) or (Items[i].Path = '') then
      Continue;
    if FileExists(LibThumbFile(Items[i])) then
      Continue;
    Insert(Items[i].Path + #9 + LibThumbFile(Items[i]), q, Length(q));
  end;
  EnterCriticalSection(FLock);
  FQueue := q;
  LeaveCriticalSection(FLock);
  RTLEventSetEvent(FEvent);
end;

procedure TLibThumbs.Execute;
const
  VF = 'scale=192:108:force_original_aspect_ratio=decrease,pad=192:108:(ow-iw)/2:(oh-ih)/2:color=0x1F2937';   {noi18n}
var
  job, src, dst, ff, o, tmp: string;
  p: Integer;
begin
  ff := '';
  while not Terminated do
  begin
    job := '';
    EnterCriticalSection(FLock);
    if Length(FQueue) > 0 then
    begin
      job := FQueue[0];
      Delete(FQueue, 0, 1);
    end;
    LeaveCriticalSection(FLock);
    if job = '' then
    begin
      RTLEventWaitFor(FEvent, 1000);
      Continue;
    end;
    p := System.Pos(#9, job);
    src := Copy(job, 1, p - 1);
    dst := Copy(job, p + 1, MaxInt);
    if FileExists(dst) or not FileExists(src) then
      Continue;
    if ff = '' then
      ff := FindTool('ffmpeg');
    if ff = '' then
    begin
      // chưa có ffmpeg (app tự tải ở lần tải video đầu) – chờ rồi thử lại
      RTLEventWaitFor(FEvent, 5000);
      Continue;
    end;
    try
      ForceDirectories(LibThumbDir);
      tmp := dst + '.tmp.png';
      RunCapture(ff, ['-y', '-hide_banner', '-loglevel', 'error', '-ss', '3', '-i', src, '-vf', VF, '-frames:v', '1', tmp], o, 30000);
      if not FileExists(tmp) then
        RunCapture(ff, ['-y', '-hide_banner', '-loglevel', 'error', '-i', src, '-vf', VF, '-frames:v', '1', tmp], o, 30000);
      if FileExists(tmp) then
        SysUtils.RenameFile(tmp, dst)
      else
      begin
        // không đọc được (file hỏng / định dạng lạ) → ảnh rỗng 0 byte để không thử lại mãi
        with TFileStream.Create(dst, fmCreate) do
          Free;
      end;
    except
    end;
    EnterCriticalSection(FLock);
    Inc(FMade);
    LeaveCriticalSection(FLock);
  end;
end;

{ ---------- đổi tên theo mẫu / chuyển thư mục ---------- }

function LibTplName(const Tpl: string; const It: TLibItem; N, Total: Integer; Extra: TStrings): string;
var
  v: TStringList;
  w: Integer;
begin
  v := TStringList.Create;
  try
    if Extra <> nil then
      v.AddStrings(Extra);
    w := Length(IntToStr(Max(Total, 1)));
    v.Values['name'] := ChangeFileExt(It.Name, '');
    v.Values['folder'] := ExtractFileName(ExcludeTrailingPathDelimiter(It.Dir));
    v.Values['date'] := FormatDateTime('yyyy-mm-dd', It.MTime);
    v.Values['time'] := FormatDateTime('hh"-"nn', It.MTime);
    v.Values['yyyy'] := FormatDateTime('yyyy', It.MTime);
    v.Values['mm'] := FormatDateTime('mm', It.MTime);
    v.Values['dd'] := FormatDateTime('dd', It.MTime);
    v.Values['hh'] := FormatDateTime('hh', It.MTime);
    v.Values['nn'] := FormatDateTime('nn', It.MTime);
    v.Values['n'] := Format('%.*d', [w, N]);
    v.Values['ext'] := It.Ext;
    Result := ExpandTpl(Tpl, v);
  finally
    v.Free;
  end;
  // bỏ biến không có giá trị còn sót ("{channel}" của file không có trong Lịch sử) và khoảng trắng / gạch thừa
  while (System.Pos('{', Result) > 0) and (PosEx('}', Result, System.Pos('{', Result)) > 0) do
    System.Delete(Result, System.Pos('{', Result), PosEx('}', Result, System.Pos('{', Result)) - System.Pos('{', Result) + 1);
  Result := SafeFileName(Result, 120);
  while System.Pos('  ', Result) > 0 do
    Result := StringReplace(Result, '  ', ' ', [rfReplaceAll]);
  Result := Trim(Result);
  while (Result <> '') and (Result[1] in ['-', '_', '.', ' ']) do
    System.Delete(Result, 1, 1);
  while (Result <> '') and (Result[Length(Result)] in ['-', '_', ' ']) do
    SetLength(Result, Length(Result) - 1);
  if Result = '' then
    Result := ChangeFileExt(It.Name, '');
end;

const
  SIDE_EXTS: array[0..14] of string = ('.jpg', '.jpeg', '.png', '.webp', '.srt', '.vtt', '.ass', '.ssa', '.lrc', '.nfo',
    '.json', '.description', '.txt', '.xml', '.abtest');   // .abtest = đang thử ảnh bìa bằng Test & Compare (tva_thumbdlg)

function LibSidecars(const VideoPath: string): TStringArray;
var
  sr: TSearchRec;
  dir, stem, rest, x: string;
  ok: Boolean;
begin
  Result := nil;
  dir := ExtractFilePath(VideoPath);
  stem := ChangeFileExt(ExtractFileName(VideoPath), '');
  if stem = '' then
    Exit;
  if FindFirst(dir + '*', faAnyFile, sr) = 0 then
  try
    repeat
      if (sr.Attr and faDirectory) <> 0 then
        Continue;
      if SamePath(sr.Name, ExtractFileName(VideoPath)) then
        Continue;
      if (Length(sr.Name) <= Length(stem) + 1) or not SamePath(Copy(sr.Name, 1, Length(stem) + 1), stem + '.') then
        Continue;
      rest := LowerCase(Copy(sr.Name, Length(stem) + 1, MaxInt));   // ".vi.srt"
      if IsVideoExt(sr.Name) then
        Continue;
      // phần giữa (ngôn ngữ phụ đề, "info") ngắn – tránh nhận nhầm "Tên.phần 2.jpg" của video khác
      if Length(rest) > 24 then
        Continue;
      ok := False;
      for x in SIDE_EXTS do
        if AnsiEndsStr(x, rest) then
          ok := True;
      if ok then
        Insert(dir + sr.Name, Result, Length(Result));
    until FindNext(sr) <> 0;
  finally
    SysUtils.FindClose(sr);
  end;
end;

function LibSidecarTarget(const Side, OldVideo, NewVideo: string): string;
var
  oldStem: string;
begin
  oldStem := ChangeFileExt(ExtractFileName(OldVideo), '');
  Result := ExtractFilePath(NewVideo) + ChangeFileExt(ExtractFileName(NewVideo), '') +
    Copy(ExtractFileName(Side), Length(oldStem) + 1, MaxInt);
end;

function LibMoveFile(const Src, Dst: string; out Err: string): Boolean;
var
  a, b: TFileStream;
  age: Int64;
  sz: Int64;
begin
  Err := '';
  Result := False;
  if Src = Dst then
    Exit(True);
  if FileExists(Dst) and not SamePath(Src, Dst) then
  begin
    Err := 'exists';   {noi18n}
    Exit;
  end;
  if not FileExists(Src) then
  begin
    Err := 'missing';   {noi18n}
    Exit;
  end;
  ForceDirectories(ExtractFilePath(Dst));
  if SysUtils.RenameFile(Src, Dst) then
    Exit(True);
  // khác ổ đĩa / thiết bị → chép rồi xoá
  age := FileAge(Src);
  try
    a := TFileStream.Create(Src, fmOpenRead or fmShareDenyWrite);
    try
      sz := a.Size;
      b := TFileStream.Create(Dst, fmCreate);
      try
        if sz > 0 then
          b.CopyFrom(a, sz);
      finally
        b.Free;
      end;
    finally
      a.Free;
    end;
  except
    on E: Exception do
    begin
      Err := E.Message;
      if FileExists(Dst) then
        SysUtils.DeleteFile(Dst);
      Exit;
    end;
  end;
  if FileSizeOf(Dst) <> sz then
  begin
    Err := 'size';   {noi18n}
    SysUtils.DeleteFile(Dst);
    Exit;
  end;
  if age <> -1 then
    FileSetDate(Dst, age);
  if not SysUtils.DeleteFile(Src) then
  begin
    // không xoá được file cũ (đang mở) → bỏ bản chép, giữ nguyên như trước
    SysUtils.DeleteFile(Dst);
    Err := 'locked';   {noi18n}
    Exit;
  end;
  Result := True;
end;

constructor TLibMover.Create(const Srcs, Dsts: TStringArray);
begin
  FSrc := Copy(Srcs);
  FDst := Copy(Dsts);
  SetLength(FErr, Length(FSrc));
  FreeOnTerminate := False;
  inherited Create(False);
end;

procedure TLibMover.Cancel;
begin
  FCancel := True;
end;

procedure TLibMover.Execute;
var
  i: Integer;
  e, e2, sd: string;
  sides: TStringArray;
begin
  try
    for i := 0 to High(FSrc) do
    begin
      if FCancel then
      begin
        FErr[i] := 'cancel';   {noi18n}
        FPos := i + 1;
        Continue;
      end;
      sides := LibSidecars(FSrc[i]);
      if LibMoveFile(FSrc[i], FDst[i], e) then
      begin
        for sd in sides do
          if not FileExists(LibSidecarTarget(sd, FSrc[i], FDst[i])) then
            LibMoveFile(sd, LibSidecarTarget(sd, FSrc[i], FDst[i]), e2);
        FErr[i] := '';
      end
      else
        FErr[i] := IfThen(e = '', '?', e);
      FPos := i + 1;
    end;
  finally
    FDone := True;
  end;
end;

{ ---------- CSV ---------- }

function LibCsvHeader: string;
begin
  Result := #$EF#$BB#$BF + 'name,folder,size,modified,ext,source';
end;

function LibCsvLine(const It: TLibItem; const Source: string): string;
begin
  Result := CsvField(It.Name) + ',' + CsvField(It.Dir) + ',' + IntToStr(It.Size) + ',' +
    FormatDateTime('yyyy-mm-dd hh:nn:ss', It.MTime) + ',' + It.Ext + ',' + CsvField(Source);
end;

type
  TFileCheckThread = class(TThread)
  protected
    procedure Execute; override;
  end;

var
  GFcLock: TRTLCriticalSection;
  GFcKnown: TStringList;      // đường dẫn (sắp xếp – tìm nhị phân) → Objects = giây lúc kiểm × 2 + 1 nếu file còn
  GFcQueue: TStringList;
  GFcThread: TFileCheckThread = nil;
  GFcVer: Integer = 0;
  GFcEvent: PRTLEvent = nil;

function FcNowSec: PtrInt;
begin
  Result := PtrInt(GetTickCount64 div 1000);
end;

function FileExistsCached(const FN: string): Boolean;
var
  k: Integer;
begin
  Result := True;
  if FN = '' then
    Exit(False);
  EnterCriticalSection(GFcLock);
  try
    k := GFcKnown.IndexOf(FN);
    if k >= 0 then
    begin
      Result := Odd(PtrInt(GFcKnown.Objects[k]));
      if FcNowSec - PtrInt(GFcKnown.Objects[k]) div 2 < 60 then
        Exit;
    end;
    if GFcQueue.IndexOf(FN) < 0 then
      GFcQueue.Add(FN);
    if GFcThread = nil then
    begin
      GFcEvent := RTLEventCreate;
      GFcThread := TFileCheckThread.Create(False);
    end;
  finally
    LeaveCriticalSection(GFcLock);
  end;
  RTLEventSetEvent(GFcEvent);
end;

function FileCheckVersion: Integer;
begin
  Result := InterLockedExchangeAdd(GFcVer, 0);
end;

procedure TFileCheckThread.Execute;
var
  fn: string;
  ex: Boolean;
  k: Integer;
begin
  while not Terminated do
  begin
    fn := '';
    EnterCriticalSection(GFcLock);
    try
      if GFcQueue.Count > 0 then
      begin
        fn := GFcQueue[0];
        GFcQueue.Delete(0);
      end;
    finally
      LeaveCriticalSection(GFcLock);
    end;
    if fn = '' then
    begin
      RTLEventWaitFor(GFcEvent, 1000);
      Continue;
    end;
    ex := FileExists(fn);   // có thể chậm (ổ mạng) – ngoài khoá, ngoài luồng giao diện
    EnterCriticalSection(GFcLock);
    try
      k := GFcKnown.IndexOf(fn);
      if k < 0 then
      begin
        if GFcKnown.Count > 20000 then
          GFcKnown.Clear;   // giữ gọn – lần sau kiểm lại
        k := GFcKnown.Add(fn);
        if not ex then
          InterLockedIncrement(GFcVer);   // mặc định đã coi là còn → chỉ báo khi khác
      end
      else if Odd(PtrInt(GFcKnown.Objects[k])) <> ex then
        InterLockedIncrement(GFcVer);
      GFcKnown.Objects[k] := TObject(FcNowSec * 2 + Ord(ex));
    finally
      LeaveCriticalSection(GFcLock);
    end;
  end;
end;

type
  TDiskThread = class(TThread)
  protected
    procedure Execute; override;
  end;

var
  GDsLock: TRTLCriticalSection;
  GDsDir: string;          // thư mục đang theo dõi
  GDsFor: string;          // thư mục của số đo hiện có
  GDsFree, GDsTotal: Int64;
  GDsEvent: PRTLEvent;
  GDsThread: TDiskThread;

procedure DiskMeasure(const Dir: string; out FreeB, Total: Int64);
var
  d: string;
  {$IFDEF WINDOWS}i: Integer;{$ENDIF}
begin
  d := Dir;
  FreeB := DiskFreeOf(d, Total);   // macOS / Linux: cả dung lượng ổ
  // thư mục chưa có: đo thư mục cha gần nhất còn tồn tại
  while (FreeB <= 0) and (d <> '') and (ExtractFileDir(ExcludeTrailingPathDelimiter(d)) <> d) do
  begin
    d := ExtractFileDir(ExcludeTrailingPathDelimiter(d));
    FreeB := DiskFreeOf(d, Total);
  end;
  if FreeB <= 0 then
  begin
    FreeB := DiskFree(0);
    Total := 0;
  end;
  {$IFDEF WINDOWS}
  if Dir <> '' then
  begin
    i := Ord(UpCase(Dir[1])) - Ord('A') + 1;
    if (i >= 1) and (i <= 26) then
    begin
      FreeB := DiskFree(i);
      Total := DiskSize(i);
    end;
  end;
  {$ENDIF}
end;

procedure TDiskThread.Execute;
var
  d: string;
  f, t: Int64;
begin
  while not Terminated do
  begin
    EnterCriticalSection(GDsLock);
    d := GDsDir;
    LeaveCriticalSection(GDsLock);
    if d <> '' then
    begin
      DiskMeasure(d, f, t);
      EnterCriticalSection(GDsLock);
      GDsFor := d;
      GDsFree := f;
      GDsTotal := t;
      LeaveCriticalSection(GDsLock);
    end;
    RTLEventWaitFor(GDsEvent, 15000);
    RTLEventResetEvent(GDsEvent);
  end;
end;

function DiskSpaceCached(const Dir: string; out FreeB, Total: Int64): Boolean;
var
  changed: Boolean;
begin
  EnterCriticalSection(GDsLock);
  try
    changed := Dir <> GDsDir;
    GDsDir := Dir;
    Result := GDsFor = Dir;
    FreeB := GDsFree;
    Total := GDsTotal;
    if GDsThread = nil then
    begin
      GDsEvent := RTLEventCreate;
      GDsThread := TDiskThread.Create(False);
      GDsThread.FreeOnTerminate := False;
    end;
  finally
    LeaveCriticalSection(GDsLock);
  end;
  if changed then
    RTLEventSetEvent(GDsEvent);
end;

initialization
  InitCriticalSection(GDsLock);
  InitCriticalSection(GFcLock);
  GFcKnown := TStringList.Create;
  GFcKnown.Sorted := True;
  GFcKnown.CaseSensitive := True;
  GFcQueue := TStringList.Create;
  GLo := UTF8Decode(VN_LO);
  GUp := UTF8Decode(VN_UP);
end.
