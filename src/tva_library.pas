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

initialization
  GLo := UTF8Decode(VN_LO);
  GUp := UTF8Decode(VN_UP);
end.
