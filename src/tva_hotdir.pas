unit tva_hotdir;

{ Thư mục nóng: thả video vào một thư mục (VD thư mục đồng bộ Google Drive / OneDrive / iCloud của điện thoại) →
  app tự xử lý (chuỗi "Xử lý thêm sau khi tải" của quy tắc) rồi đăng theo quy tắc đã chọn.
  - Chỉ file video (LIB_EXTS) nằm ngay trong thư mục (không vào thư mục con), bỏ file ẩn / tạm (.part, ~…).
  - File phải "đứng yên": cỡ không đổi giữa 2 lần quét và sửa lần cuối > 15 giây (đang chép / đồng bộ dở thì chờ).
  - Mỗi file chỉ nhận một lần: DataDir/hotfolder-done.txt (đường dẫn|cỡ|ngày sửa) – sửa lại / thay file mới thì nhận lại.
  - Không di chuyển / xoá file nguồn (trừ khi quy tắc bật Xóa sau khi tải lên). Không phụ thuộc LCL. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

{ quét một lần (gọi định kỳ ~30 giây từ GUI / --watch); trả số file đã đưa vào Hàng đợi }
function HotScan: Integer;
{ file ghi nhớ các file đã nhận }
function HotDoneFile: string;

implementation

uses
  StrUtils, DateUtils, tva_sys, tva_model, tva_jobs, tva_history, tva_library, tva_i18n;

var
  Seen: TStringList;
  Warned: Boolean = False;   // đường dẫn → "cỡ|ngày sửa" lần quét trước (chờ đứng yên)

function HotDoneFile: string;
begin
  Result := DataDir + 'hotfolder-done.txt';
end;

function IsVideoExt(const Ext: string): Boolean;
var
  x: string;
begin
  for x in LIB_EXTS do
    if SameText(x, Ext) then
      Exit(True);
  Result := False;
end;

function HotScan: Integer;
var
  dir, rname, fn, key, prevKey: string;
  sr: TSearchRec;
  done: TStringList;
  r: TRule;
  it: THistItem;
  files: TStringList;
  k: Integer;
  del: Boolean;
  spec, outDir: string;
begin
  Result := 0;
  Store.Lock;
  try
    dir := Store.Settings.HotDir;
    rname := Store.Settings.HotRule;
  finally
    Store.Unlock;
  end;
  if (dir = '') or not DirectoryExists(dir) then
    Exit;
  dir := IncludeTrailingPathDelimiter(dir);
  Store.Lock;
  try
    outDir := IncludeTrailingPathDelimiter(Store.Settings.OutputDir) + 'hotfolder' + PathDelim;
  finally
    Store.Unlock;
  end;
  // thư mục lưu nằm trong thư mục nóng (hoặc trùng) → kết quả xử lý sẽ bị nhận lại: không chạy
  if StartsText(dir, outDir) then
  begin
    if not Warned then
      JobMgr.Event('⚠ ' + _('Thư mục nóng không được chứa thư mục lưu video – chọn thư mục khác (Cài đặt › Tải lên & đăng).'));
    Warned := True;
    Exit;
  end;
  Warned := False;
  done := TStringList.Create;
  try
    if FileExists(HotDoneFile) then
      try
        done.LoadFromFile(HotDoneFile);
      except
      end;
    done.Sorted := True;
    done.Duplicates := dupIgnore;
    if FindFirst(dir + '*', faAnyFile, sr) = 0 then
    try
      repeat
        if ((sr.Attr and faDirectory) <> 0) or StartsStr('.', sr.Name) or StartsStr('~', sr.Name) or
          not IsVideoExt(ExtractFileExt(sr.Name)) then
          Continue;
        fn := dir + sr.Name;
        key := fn + '|' + IntToStr(sr.Size) + '|' + IntToStr(sr.Time);
        if done.IndexOf(key) >= 0 then
          Continue;
        // đứng yên: cỡ + ngày sửa như lần quét trước và đã cũ hơn 15 giây
        prevKey := Seen.Values[fn];
        Seen.Values[fn] := IntToStr(sr.Size) + '|' + IntToStr(sr.Time);
        if (prevKey <> Seen.Values[fn]) or (SecondsBetween(Now, FileDateToDateTime(sr.Time)) < 15) or (sr.Size <= 0) then
          Continue;
        Store.Lock;
        try
          r := Store.FindRule(rname);
          if r = nil then
            r := Store.RuleByName('');
          rname := r.Name;
          spec := r.ProcSpec;
          del := r.DeleteAfterUpload;
        finally
          Store.Unlock;
        end;
        if Trim(spec) <> '' then
        begin
          // xử lý trước (Xử lý thêm sau khi tải), kết quả đăng theo quy tắc (Xuất & đăng)
          files := TStringList.Create;
          try
            files.Add(fn);
            // kết quả ra NGOÀI thư mục nóng (cạnh file gốc → lần quét sau nhận lại chính nó, lặp mãi)
            JobMgr.AddProcess(files, spec, outDir, '', rname, ChangeFileExt(sr.Name, ''));
          finally
            files.Free;
          end;
        end
        else
        begin
          it := Default(THistItem);
          it.Kind := 'video';
          it.FilePath := fn;
          it.Title := ChangeFileExt(sr.Name, '');
          it.Size := sr.Size;
          JobMgr.AddUpload(it, rname, del);
        end;
        done.Add(key);
        Seen.Values[fn] := '';
        Inc(Result);
        JobMgr.Event(Format(_('Thư mục nóng: nhận "%s" → quy tắc "%s"'), [sr.Name, _(rname)]));
      until FindNext(sr) <> 0;
    finally
      FindClose(sr);
    end;
    if Result > 0 then
    begin
      // giữ gọn: bỏ dòng của file không còn (đường dẫn trước dấu | đầu tiên) – không bỏ file còn đó (sẽ bị nhận lại)
      if done.Count > 5000 then
        for k := done.Count - 1 downto 0 do
          if not FileExists(Copy(done[k], 1, Pos('|', done[k]) - 1)) then
            done.Delete(k);
      try
        done.SaveToFile(HotDoneFile);
      except
      end;
      JobMgr.Tick;
    end;
  finally
    done.Free;
  end;
end;

initialization
  Seen := TStringList.Create;
  Seen.NameValueSeparator := #1;   // đường dẫn có dấu "=" vẫn đúng

finalization
  Seen.Free;
end.
