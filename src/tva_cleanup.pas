{ tVideoAuto – Tự dọn ổ đĩa (Cài đặt › Tải xuống › Lưu trữ). Không phụ thuộc LCL.
  Chỉ đụng tới video ĐÃ ĐĂNG XONG nằm trong thư mục lưu video:
    • đã đăng (Lịch sử có link YouTube / nền tảng khác), không còn nơi chờ đăng (retry) hay khung giờ Lịch đăng sắp tới;
    • video chưa đăng, file ngoài thư mục lưu (Thư viện, --upload) → không bao giờ dọn.
  Hai điều kiện (cái nào tới trước): đã đăng xong quá CleanDays ngày; ổ lưu còn trống dưới CleanFreeGB → dọn video
  đã đăng lâu nhất trước (đã đăng ≥ 1 ngày) cho tới khi đủ chỗ.
  Cách dọn: Thùng rác (khôi phục được) · Xóa hẳn · Chuyển lên nơi lưu trữ (tài khoản Drive / OneDrive / Dropbox / FTP / SFTP
  của tva_uploaders – chép xong mới xóa trên máy). File đi kèm cùng tên (ảnh bìa, phụ đề…) đi theo video.
  Nhật ký: DataDir/cleanup-log.csv (giờ; cách; file; dung lượng; lý do; nơi lưu trữ). }
unit tva_cleanup;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, tva_history, tva_model;

const
  CLEAN_OFF = 0;
  CLEAN_TRASH = 1;
  CLEAN_DELETE = 2;
  CLEAN_ARCHIVE = 3;

type
  TCleanCfg = record
    Mode: Integer;          // CLEAN_*
    Days: Integer;          // đã đăng xong quá N ngày (0 = không dọn theo ngày)
    FreeGB: Integer;        // ổ còn trống dưới N GB (0 = không dọn theo dung lượng)
    Archive: string;        // ID tài khoản lưu trữ (CLEAN_ARCHIVE)
    OutDir: string;         // thư mục lưu video – chỉ dọn file bên trong
  end;

  { file đang là đầu vào của việc chưa xong (Hàng đợi: chờ đăng, đang xử lý…) – tva_jobs gán; không bao giờ dọn }
  TCleanBusyFunc = function: TStringArray;

  TCleanItem = record
    FileName: string;
    Title: string;
    Size: Int64;            // cả file đi kèm
    Posted: TDateTime;      // lúc tải / đăng xong (Lịch sử)
    LowSpace: Boolean;      // vào danh sách vì ổ sắp đầy (không phải vì quá hạn ngày)
  end;
  TCleanItems = array of TCleanItem;

  TCleanLogFn = procedure(const Msg: string) of object;

  { dọn ở luồng nền (chép lên nơi lưu trữ có thể lâu): Items = nil → tự lập kế hoạch; OnLog gọi từ luồng nền (phải an toàn luồng) }
  TCleanThread = class(TThread)
  private
    FCfg: TCleanCfg;
    FItems: TCleanItems;
    FLog: TCleanLogFn;
  protected
    procedure Execute; override;
  public
    constructor Create(const Cfg: TCleanCfg; const Items: TCleanItems; OnLog: TCleanLogFn);
  end;

var
  CleanBusy: Boolean = False;   // đang dọn (một lượt mỗi lúc)

function CleanModeName(Mode: Integer): string;
{ danh sách sẽ dọn (cũ nhất trước) – không xóa gì }
function CleanPlan(const Cfg: TCleanCfg; const H: THistItems; ANow: TDateTime): TCleanItems;
{ dọn theo kế hoạch; trả số file đã dọn; Freed = byte; Errs = lỗi (mỗi dòng một file) }
function CleanRun(const Cfg: TCleanCfg; const Items: TCleanItems; out Freed: Int64; out Errs: string;
  OnLog: TCleanLogFn = nil): Integer;
function CleanLogFile: string;
{ cấu hình từ Cài đặt (chụp – không giữ khóa Store) }
function CleanCfgOf(S: TSettings): TCleanCfg;
{ lập kế hoạch + dọn; Summary = câu báo ('' nếu không có gì để dọn) }
function CleanNow(const Cfg: TCleanCfg; OnLog: TCleanLogFn; out Summary: string): Integer;

var
  CleanBusyFiles: TCleanBusyFunc = nil;

implementation

uses
  StrUtils, DateUtils, Math, tva_sys, tva_i18n, tva_library, tva_postsched, tva_uploaders;

function CleanLogFile: string;
begin
  Result := DataDir + 'cleanup-log.csv';
end;

function CleanCfgOf(S: TSettings): TCleanCfg;
begin
  Result.Mode := S.CleanMode;
  Result.Days := S.CleanDays;
  Result.FreeGB := S.CleanFreeGB;
  Result.Archive := S.CleanArchive;
  Result.OutDir := S.OutputDir;
end;

function CleanNow(const Cfg: TCleanCfg; OnLog: TCleanLogFn; out Summary: string): Integer;
var
  items: TCleanItems;
  freed: Int64;
  errs: string;
begin
  Summary := '';
  Result := 0;
  items := CleanPlan(Cfg, HistLoad(MaxInt), Now);
  if Length(items) = 0 then
    Exit;
  Result := CleanRun(Cfg, items, freed, errs, OnLog);
  if Result > 0 then
    Summary := Format(_('Tự dọn ổ đĩa: %s %d video đã đăng (%s).'), [CleanModeName(Cfg.Mode), Result, HumanBytes(freed)]);
  if errs <> '' then
    Summary := Trim(Summary + ' ' + _('Lỗi:') + ' ' + errs);
end;

constructor TCleanThread.Create(const Cfg: TCleanCfg; const Items: TCleanItems; OnLog: TCleanLogFn);
begin
  FCfg := Cfg;
  FItems := Items;
  FLog := OnLog;
  CleanBusy := True;
  FreeOnTerminate := True;
  inherited Create(False);
end;

procedure TCleanThread.Execute;
var
  freed: Int64;
  errs, msg: string;
  n: Integer;
begin
  try
    if FItems = nil then
      FItems := CleanPlan(FCfg, HistLoad(MaxInt), Now);
    if Length(FItems) = 0 then
      Exit;
    n := CleanRun(FCfg, FItems, freed, errs, nil);
    msg := '';
    if n > 0 then
      msg := Format(_('Tự dọn ổ đĩa: %s %d video đã đăng (%s).'), [CleanModeName(FCfg.Mode), n, HumanBytes(freed)]);
    if errs <> '' then
      msg := Trim(msg + ' ⚠ ' + _('Lỗi:') + ' ' + errs);
    if (msg <> '') and Assigned(FLog) then
      FLog(msg);
  finally
    CleanBusy := False;
  end;
end;

function CleanModeName(Mode: Integer): string;
begin
  case Mode of
    CLEAN_TRASH: Result := _('Chuyển vào Thùng rác');
    CLEAN_DELETE: Result := _('Xóa hẳn');
    CLEAN_ARCHIVE: Result := _('Chuyển lên nơi lưu trữ');
  else
    Result := _('Tắt');
  end;
end;

function InDir(const FN, Dir: string): Boolean;
var
  d: string;
begin
  d := IncludeTrailingPathDelimiter(ExpandFileName(Dir));
  Result := (Trim(Dir) <> '') and {$IFDEF UNIX}StartsStr(d, ExpandFileName(FN)){$ELSE}StartsText(d, ExpandFileName(FN)){$ENDIF};
end;

function FileSizeAll(const FN: string): Int64;
var
  x: string;
begin
  Result := Max(0, FileSizeOf(FN));
  for x in LibSidecars(FN) do
    Inc(Result, Max(0, FileSizeOf(x)));
end;

function CleanPlan(const Cfg: TCleanCfg; const H: THistItems; ANow: TDateTime): TCleanItems;
var
  files, blocked: TStringList;
  i, j, k: Integer;
  t, st: TDateTime;
  key: string;
  x, tmp: TCleanItem;
  all: TCleanItems;
  free_, total, need: Int64;
begin
  Result := nil;
  if (Cfg.Mode = CLEAN_OFF) or ((Cfg.Days <= 0) and (Cfg.FreeGB <= 0)) then
    Exit;
  files := TStringList.Create;
  blocked := TStringList.Create;
  try
    files.Sorted := True;
    blocked.Sorted := True;
    blocked.Duplicates := dupIgnore;
    // file còn nơi chờ đăng / khung giờ Lịch đăng sắp tới → giữ
    for i := 0 to High(H) do
      if (H[i].FilePath <> '') and ((H[i].RetryAt <> '') or (SchedParse(H[i].SchedAt, st) and (st > ANow))) then
        blocked.Add(H[i].FilePath);
    if Assigned(CleanBusyFiles) then
      for key in CleanBusyFiles() do
        blocked.Add(key);
    all := nil;
    for i := 0 to High(H) do
    begin
      if (H[i].FilePath = '') or ((H[i].Upload = '') and (H[i].Links = '')) then
        Continue;
      if (blocked.IndexOf(H[i].FilePath) >= 0) or not InDir(H[i].FilePath, Cfg.OutDir) or not FileExists(H[i].FilePath) then
        Continue;
      if not SchedParse(H[i].Time, t) then
        Continue;
      key := H[i].FilePath;
      k := files.IndexOf(key);
      if k >= 0 then
      begin
        // cùng file đăng nhiều lần → tính theo lần mới nhất
        j := PtrInt(files.Objects[k]);
        if t > all[j].Posted then
          all[j].Posted := t;
        Continue;
      end;
      x := Default(TCleanItem);
      x.FileName := key;
      x.Title := IfThen(H[i].PostTitle <> '', H[i].PostTitle, H[i].Title);
      x.Size := FileSizeAll(key);
      x.Posted := t;
      Insert(x, all, Length(all));
      files.AddObject(key, TObject(PtrInt(High(all))));
    end;
  finally
    files.Free;
    blocked.Free;
  end;
  // cũ nhất trước
  for i := 1 to High(all) do
  begin
    tmp := all[i];
    j := i - 1;
    while (j >= 0) and (all[j].Posted > tmp.Posted) do
    begin
      all[j + 1] := all[j];
      Dec(j);
    end;
    all[j + 1] := tmp;
  end;
  need := 0;
  if Cfg.FreeGB > 0 then
  begin
    free_ := DiskFreeOf(Cfg.OutDir, total);
    if free_ >= 0 then
      need := Max(Int64(0), Int64(Cfg.FreeGB) * 1024 * 1024 * 1024 - free_);
  end;
  for i := 0 to High(all) do
  begin
    if (Cfg.Days > 0) and (all[i].Posted <= IncDay(ANow, -Cfg.Days)) then
    begin
      Dec(need, all[i].Size);
      Insert(all[i], Result, Length(Result));
    end
    else if (need > 0) and (all[i].Posted <= IncDay(ANow, -1)) then
    begin
      all[i].LowSpace := True;
      Dec(need, all[i].Size);
      Insert(all[i], Result, Length(Result));
    end;
  end;
end;

procedure LogLine(const Action, FN: string; Size: Int64; const Reason, Dest: string);
var
  f: TextFile;
  q: string;
begin
  try
    AssignFile(f, CleanLogFile);
    if FileExists(CleanLogFile) then
      Append(f)
    else
    begin
      Rewrite(f);
      WriteLn(f, 'time;action;file;size;reason;archive');   {noi18n}
    end;
    q := '"' + StringReplace(FN, '"', '""', [rfReplaceAll]) + '"';
    WriteLn(f, FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ';' + Action + ';' + q + ';' + IntToStr(Size) + ';' + Reason + ';' + Dest);
    CloseFile(f);
  except
    // nhật ký hỏng không làm hỏng việc dọn
  end;
end;

function CleanRun(const Cfg: TCleanCfg; const Items: TCleanItems; out Freed: Int64; out Errs: string;
  OnLog: TCleanLogFn): Integer;
var
  it: TCleanItem;
  acc: TUpAccount;
  x, err, url, act, reason: string;
  ok: Boolean;
begin
  Result := 0;
  Freed := 0;
  Errs := '';
  if Cfg.Mode = CLEAN_ARCHIVE then
    if not UpAccountById(Cfg.Archive, acc) then
    begin
      Errs := _('Chưa chọn nơi lưu trữ (hoặc tài khoản đã bị gỡ) – chọn lại ở Cài đặt › Tải xuống › Tự dọn ổ đĩa.');
      Exit;
    end;
  for it in Items do
  begin
    if not FileExists(it.FileName) then
      Continue;
    err := '';
    url := '';
    ok := False;
    reason := IfThen(it.LowSpace, 'low-space', 'age');   {noi18n}
    case Cfg.Mode of
      CLEAN_TRASH:
        begin
          act := 'trash';   {noi18n}
          ok := TrashFile(it.FileName, err);
          if ok then
            for x in LibSidecars(it.FileName) do
              TrashFile(x, err);
        end;
      CLEAN_DELETE:
        begin
          act := 'delete';   {noi18n}
          for x in LibSidecars(it.FileName) do
            DeleteFile(x);
          ok := DeleteFile(it.FileName);
          if not ok then
            err := _('Không xóa được file (đang mở ở chương trình khác?).');
        end;
      CLEAN_ARCHIVE:
        begin
          act := 'archive';   {noi18n}
          if Assigned(OnLog) then
            OnLog(Format(_('Đang chép lên %s: %s'), [UpAccountLabel(acc), ExtractFileName(it.FileName)]));
          ok := UpUpload(acc, it.FileName, it.Title, '', '', 'private', nil, nil, url, err);
          if ok then
          begin
            for x in LibSidecars(it.FileName) do
              DeleteFile(x);
            ok := DeleteFile(it.FileName);
            if not ok then
              err := _('Đã chép lên nơi lưu trữ nhưng không xóa được file trên máy.');
          end;
        end;
    else
      Exit;
    end;
    if ok then
    begin
      Inc(Result);
      Inc(Freed, it.Size);
      LogLine(act, it.FileName, it.Size, reason, url);
      if Assigned(OnLog) then
        OnLog(Format(_('Đã dọn: %s (%s)'), [ExtractFileName(it.FileName), HumanBytes(it.Size)]));
    end
    else
      Errs := Errs + IfThen(Errs <> '', LineEnding, '') + ExtractFileName(it.FileName) + ': ' + err;
  end;
end;

end.
