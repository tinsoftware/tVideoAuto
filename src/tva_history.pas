{ tVideoAuto – lịch sử tải / ghi (DataDir/history.jsonl, mỗi dòng một bản ghi JSON). Không phụ thuộc LCL. }
unit tva_history;

{$mode objfpc}{$H+}{$modeswitch nestedprocvars}

interface

uses
  Classes, SysUtils, fpjson, jsonparser;

type
  THistItem = record
    Time: string;
    Kind: string;        // video | live | playlist
    Platform: string;
    Channel: string;
    Title: string;
    Url: string;
    ChannelUrl: string;  // trang kênh (yt-dlp channel_url / uploader_url) – để "Theo dõi kênh" từ Lịch sử
    FilePath: string;
    Size: Int64;
    Duration: Integer;
    Status: string;      // done | failed | skipped | stopped
    Upload: string;      // link YouTube sau khi tải lên
    Links: string;       // link trên nền tảng khác: mỗi dòng "Tên|link" (VD "Vimeo|https://vimeo.com/…")
    Deleted: Boolean;    // file đã xóa khỏi máy sau khi tải lên (quy tắc "Xóa file sau khi tải lên")
    Group: string;       // nhóm kênh (Kênh theo dõi) lúc tải
    Thumb: string;       // ảnh bìa lưu lâu dài (PNG 192×108 trong DataDir/history-thumbs) – kiểu xem thẻ
    Cover: string;       // ảnh bìa đã tạo / đã đăng (JPG cỡ thật trong DataDir/history-covers) – xem & lưu từ Lịch sử
    Error: string;
    { chưa tải lên được vì hết hạn mức YouTube → tự tải lên lại (JSON "retry"): giờ máy ISO, quy tắc, đích cần thử lại ",yt,<id>," }
    RetryAt, RetryRule, RetryDests: string;
    { nội dung đăng đã chốt (JSON "post"): mẫu đã điền biến (cả {random…}) lúc bắt đầu đăng – mọi nơi + mọi lần thử lại dùng đúng bản này }
    PostTitle, PostDesc, PostTags: string;
    PostPinned: Boolean;    // post.pin – người dùng tự chốt (VD chọn từ Gợi ý AI): lần đăng đầu cũng dùng, không điền lại theo quy tắc
    { YouTube (JSON "yt"): giờ video công khai (giờ máy ISO – lên lịch thì là giờ tự công khai), tài khoản đăng,
      lượt xem sau 24 giờ / 7 ngày (-1 = chưa đo, -2 = lỡ mốc – app tắt quá lâu) }
    YtAt, YtAcc: string;
    Views1, Views7: Int64;
    AbAt: string;           // Tự đổi ảnh bìa: lúc đã đổi ('' = chưa) – yt.ab
    AbWin: Integer;         // -1 chưa biết · 0 không hơn · 1 ảnh mới hiệu quả hơn – yt.abw
    YtSt: string;           // tình trạng video trên YouTube lần kiểm tra gần nhất – yt.st (tva_ytstats.YtHealthCheck):
                            // ok · proc (đang xử lý) · gone (không còn) · rej:<lý do> · fail:<lý do> · block:<mã nước,…> · priv (bị đặt riêng tư)
    { Lịch đăng (JSON "sched"): khung giờ đăng đã giao (giờ máy ISO) + quy tắc – giao một lần, đăng lại dùng đúng giờ này }
    SchedAt, SchedRule: string;
  end;
  THistItems = array of THistItem;

procedure HistAdd(const H: THistItem);
function HistLoad(MaxItems: Integer = 2000; const Need: string = ''): THistItems;   // mới nhất trước
{ Need <> '': chỉ đọc dòng có chuỗi này (lọc trước khi phân tích JSON – VD '"retry"' cho việc hẹn đăng lại) }
procedure HistClear;
function HistFile: string;
{ chuyển bản ghi cũ (file đã không còn) sang history-archive-<năm>.jsonl khi Lịch sử quá lớn }
function HistRotate: Integer;
{ chạy HistRotate ở luồng nền (tự giải phóng) }
procedure HistRotateAsync;
{ ảnh bìa lâu dài cho Lịch sử / Kênh theo dõi: chép ảnh bìa của việc tải (Src) hoặc cắt một khung từ file video }
function HistMakeThumb(const Src, VideoFile: string): string;
{ ghi link YouTube (+ đã xóa file) vào bản ghi có sẵn – khớp theo thời gian + đường dẫn file }
function HistSetUpload(const ATime, AFile, AUpload, ALinks, AErr: string; ADeleted: Boolean): Boolean;
{ file đã đổi tên / chuyển thư mục (Thư viện): sửa "file" của mọi bản ghi có đường dẫn Olds[i] thành News[i]; trả số bản ghi đã sửa }
{ đặt / xoá hẹn tự tải lên lại (RetryAt = '' → xoá) cho bản ghi khớp thời gian + đường dẫn file }
function HistSetRetry(const ATime, AFile, ARetryAt, ARule, ADests: string): Boolean;
{ ghi nội dung đăng đã chốt (tiêu đề / mô tả / thẻ) vào bản ghi khớp thời gian + đường dẫn file }
function HistSetPost(const ATime, AFile, ATitle, ADesc, ATags: string): Boolean;
{ đánh dấu nội dung đăng do người dùng tự chốt (post.pin) – lần đăng đầu cũng dùng đúng bản này }
function HistPinPost(const ATime, AFile: string): Boolean;
{ ghi giờ công khai + tài khoản YouTube (đo lượt xem sau này) }
function HistSetYt(const ATime, AFile, AAt, AAcc: string): Boolean;
{ ghi / xoá (AAt = '') khung giờ đăng theo lịch }
function HistSetSched(const ATime, AFile, AAt, ARule: string): Boolean;
{ ghi lượt xem 24 giờ / 7 ngày (giá trị < -2 = giữ nguyên) }
function HistSetViews(const ATime, AFile: string; D1, D7: Int64): Boolean;
function HistRenameFiles(const Olds, News: array of string): Integer;
function HistSetYtSt(const ATime, AFile, ASt: string): Boolean;   // yt.st – tình trạng trên YouTube
{ Tự đổi ảnh bìa: ghi lúc đã đổi (AAt <> '') và / hoặc kết quả AWin (≥ 0) vào "yt" }
function HistSetAb(const ATime, AFile, AAt: string; AWin: Integer): Boolean;
{ ảnh bìa đã tạo / đã đăng: chép ảnh vào DataDir/history-covers (ảnh tạm có thể bị xoá) → đường dẫn bản giữ lại ('' = lỗi) }
function HistKeepCover(const Src: string): string;
{ gắn ảnh bìa (bản giữ lại) vào bản ghi + thay ảnh nhỏ của thẻ bằng chính ảnh bìa }
function HistSetCover(const ATime, AFile, ACover: string): Boolean;
function HistCoverDir: string;
{ gộp danh sách link "Tên|link" (cùng tên → thay link mới) }
function HistMergeLinks(const Old, New_: string): string;

implementation

uses
  StrUtils, Math, tva_sys, tva_model;

var
  HLock: TRTLCriticalSection;

function HistFile: string;
begin
  Result := DataDir + 'history.jsonl';
end;

{ lỗi ghi Lịch sử (ổ đầy, file bị khoá…) → giao diện báo (StoreSaveError) – không văng lỗi giữa việc tải / ghi live }
procedure HistWriteFailed(const Msg: string);
begin
  StoreSaveError := 'history.jsonl: ' + Msg;   {noi18n}
  StoreSaveErrorAt := Now;
end;

{ ghi lại cả file Lịch sử qua file tạm (bản cũ còn nguyên nếu lỗi) }
procedure HistSaveAll(SL: TStrings);
var
  e: string;
begin
  if not SaveLinesSafe(SL, HistFile, e) then
    HistWriteFailed(e);
end;

procedure HistAdd(const H: THistItem);
var
  o: TJSONObject;
  f: TextFile;
  k: Integer;
begin
  o := TJSONObject.Create;
  try
    o.Add('time', H.Time);
    o.Add('kind', H.Kind);
    o.Add('platform', H.Platform);
    o.Add('channel', H.Channel);
    o.Add('title', H.Title);
    o.Add('url', H.Url);
    o.Add('file', H.FilePath);
    o.Add('size', H.Size);
    o.Add('duration', H.Duration);
    o.Add('status', H.Status);
    o.Add('upload', H.Upload);
    if H.Links <> '' then
      o.Add('links', H.Links);
    if H.Deleted then
      o.Add('deleted', True);
    if H.Group <> '' then
      o.Add('group', H.Group);
    if H.Thumb <> '' then
      o.Add('thumb', H.Thumb);
    if H.Cover <> '' then
      o.Add('cover', H.Cover);
    if H.ChannelUrl <> '' then
      o.Add('channelUrl', H.ChannelUrl);
    o.Add('error', H.Error);
    if H.RetryAt <> '' then
      o.Add('retry', TJSONObject.Create(['at', H.RetryAt, 'rule', H.RetryRule, 'dests', H.RetryDests]));
    if H.PostTitle <> '' then
      o.Add('post', TJSONObject.Create(['title', H.PostTitle, 'desc', H.PostDesc, 'tags', H.PostTags]));
    if H.YtAt <> '' then
      o.Add('yt', TJSONObject.Create(['at', H.YtAt, 'acc', H.YtAcc, 'd1', H.Views1, 'd7', H.Views7]));
    if H.SchedAt <> '' then
      o.Add('sched', TJSONObject.Create(['at', H.SchedAt, 'rule', H.SchedRule]));
    EnterCriticalSection(HLock);
    try
      RecoverTmpFile(HistFile);
      AssignFile(f, HistFile);
      {$I-}
      if FileExists(HistFile) then
        Append(f)
      else
        Rewrite(f);
      if IOResult = 0 then
      begin
        WriteLn(f, o.AsJSON);
        k := IOResult;
        CloseFile(f);
        if (IOResult <> 0) or (k <> 0) then
          HistWriteFailed(Format('write error %d', [k]));   {noi18n}
      end
      else
        HistWriteFailed('cannot open');   {noi18n}
      {$I+}
    finally
      LeaveCriticalSection(HLock);
    end;
  finally
    o.Free;
  end;
end;

function HistLoad(MaxItems: Integer; const Need: string): THistItems;
var
  sl: TStringList;
  i, n: Integer;
  d: TJSONData;
  o: TJSONObject;
begin
  Result := nil;
  RecoverTmpFile(HistFile);
  if not FileExists(HistFile) then
    Exit;
  sl := TStringList.Create;
  try
    EnterCriticalSection(HLock);
    try
      sl.LoadFromFile(HistFile);
    finally
      LeaveCriticalSection(HLock);
    end;
    n := 0;
    SetLength(Result, Min(MaxItems, sl.Count));   // cấp một lần (đọc cả Lịch sử lớn không chậm dần)
    for i := sl.Count - 1 downto 0 do
    begin
      if n >= MaxItems then
        Break;
      if (Need <> '') and (Pos(Need, sl[i]) = 0) then
        Continue;
      try
        d := JsonParse(sl[i]);
      except
        Continue;
      end;
      if d is TJSONObject then
      begin
        o := TJSONObject(d);
        with Result[n] do
        begin
          Time := o.Get('time', '');
          Kind := o.Get('kind', '');
          Platform := o.Get('platform', '');
          Channel := o.Get('channel', '');
          Title := o.Get('title', '');
          Url := o.Get('url', '');
          FilePath := o.Get('file', '');
          Size := o.Get('size', Int64(0));
          Duration := o.Get('duration', 0);
          Status := o.Get('status', '');
          Upload := o.Get('upload', '');
          Links := o.Get('links', '');
          Deleted := o.Get('deleted', False);
          Group := o.Get('group', '');
          Thumb := o.Get('thumb', '');
          Cover := o.Get('cover', '');
          ChannelUrl := o.Get('channelUrl', '');
          Error := o.Get('error', '');
          RetryAt := '';
          RetryRule := '';
          RetryDests := '';
          if o.Find('retry') is TJSONObject then
          begin
            RetryAt := TJSONObject(o.Find('retry')).Get('at', '');
            RetryRule := TJSONObject(o.Find('retry')).Get('rule', '');
            RetryDests := TJSONObject(o.Find('retry')).Get('dests', '');
          end;
          if o.Find('post') is TJSONObject then
          begin
            PostTitle := TJSONObject(o.Find('post')).Get('title', '');
            PostPinned := TJSONObject(o.Find('post')).Get('pin', False);
            PostDesc := TJSONObject(o.Find('post')).Get('desc', '');
            PostTags := TJSONObject(o.Find('post')).Get('tags', '');
          end;
          YtAt := '';
          YtAcc := '';
          Views1 := -1;
          Views7 := -1;
          AbAt := '';
          AbWin := -1;
          YtSt := '';
          if o.Find('yt') is TJSONObject then
          begin
            YtAt := TJSONObject(o.Find('yt')).Get('at', '');
            YtAcc := TJSONObject(o.Find('yt')).Get('acc', '');
            Views1 := TJSONObject(o.Find('yt')).Get('d1', Int64(-1));
            Views7 := TJSONObject(o.Find('yt')).Get('d7', Int64(-1));
            AbAt := TJSONObject(o.Find('yt')).Get('ab', '');
            AbWin := TJSONObject(o.Find('yt')).Get('abw', -1);
            YtSt := TJSONObject(o.Find('yt')).Get('st', '');
          end;
          SchedAt := '';
          SchedRule := '';
          if o.Find('sched') is TJSONObject then
          begin
            SchedAt := TJSONObject(o.Find('sched')).Get('at', '');
            SchedRule := TJSONObject(o.Find('sched')).Get('rule', '');
          end;
        end;
        Inc(n);
      end;
      d.Free;
    end;
    SetLength(Result, n);
  finally
    sl.Free;
  end;
end;

{ Lịch sử lớn (> HIST_ROTATE_MB): chuyển bản ghi cũ hơn HIST_KEEP_DAYS ngày mà file không còn trên máy (không còn gì để dọn /
  đăng lại) và không có hẹn đăng (retry / sched) sang history-archive-<năm>.jsonl – file chính gọn, mọi lần sửa ghi lại nhanh.
  Lịch sử chỉ hiện file chính; bản lưu trữ vẫn đọc được bằng tay (JSON mỗi dòng). Trả số bản ghi đã chuyển. }
function HistRotate: Integer;
const
  HIST_ROTATE_MB = 8;
  HIST_KEEP_DAYS = 365;
var
  sl, keep: TStringList;
  arch: array of TStringList;
  years: TStringList;
  i, k: Integer;
  d: TJSONData;
  o: TJSONObject;
  cut, t, fp, yr, e: string;
  move: Boolean;
  f: TextFile;
begin
  Result := 0;
  if FileSizeOf(HistFile) < Int64(HIST_ROTATE_MB) * 1024 * 1024 then
    Exit;
  cut := FormatDateTime('yyyy-mm-dd', Now - HIST_KEEP_DAYS);
  sl := TStringList.Create;
  keep := TStringList.Create;
  years := TStringList.Create;
  arch := nil;
  EnterCriticalSection(HLock);
  try
    sl.LoadFromFile(HistFile);
    for i := 0 to sl.Count - 1 do
    begin
      move := False;
      yr := '';
      try
        d := JsonParse(sl[i]);
      except
        d := nil;
      end;
      if d is TJSONObject then
      begin
        o := TJSONObject(d);
        t := o.Get('time', '');
        fp := o.Get('file', '');
        move := (t <> '') and (Copy(t, 1, 10) < cut) and ((fp = '') or not FileExists(fp)) and
          (o.Find('retry') = nil) and (o.Find('sched') = nil);
        yr := Copy(t, 1, 4);
      end;
      d.Free;
      if not move then
      begin
        keep.Add(sl[i]);
        Continue;
      end;
      k := years.IndexOf(yr);
      if k < 0 then
      begin
        k := years.Add(yr);
        SetLength(arch, k + 1);
        arch[k] := TStringList.Create;
      end;
      arch[k].Add(sl[i]);
      Inc(Result);
    end;
    if Result = 0 then
      Exit;
    // ghi bản lưu trữ trước (nối thêm), rồi mới thay file chính – lỗi giữa chừng không mất bản ghi
    for k := 0 to years.Count - 1 do
    begin
      AssignFile(f, DataDir + 'history-archive-' + years[k] + '.jsonl');
      {$I-}
      if FileExists(DataDir + 'history-archive-' + years[k] + '.jsonl') then
        Append(f)
      else
        Rewrite(f);
      if IOResult <> 0 then
      begin
        HistWriteFailed('archive');   {noi18n}
        Exit(0);
      end;
      for i := 0 to arch[k].Count - 1 do
        WriteLn(f, arch[k][i]);
      CloseFile(f);
      if IOResult <> 0 then
      begin
        HistWriteFailed('archive');   {noi18n}
        Exit(0);
      end;
      {$I+}
    end;
    if not SaveLinesSafe(keep, HistFile, e) then
    begin
      HistWriteFailed(e);
      Exit(0);
    end;
  finally
    LeaveCriticalSection(HLock);
    for k := 0 to High(arch) do
      arch[k].Free;
    years.Free;
    keep.Free;
    sl.Free;
  end;
end;

type
  THistRotateThread = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure THistRotateThread.Execute;
begin
  try
    HistRotate;
  except
  end;
end;

procedure HistRotateAsync;
begin
  with THistRotateThread.Create(True) do
  begin
    FreeOnTerminate := True;
    Start;
  end;
end;

function HistThumbDir: string;
begin
  Result := DataDir + 'history-thumbs' + PathDelim;
end;

function HistCoverDir: string;
begin
  Result := DataDir + 'history-covers' + PathDelim;
end;

procedure HistClear;
var
  sr: TSearchRec;
begin
  EnterCriticalSection(HLock);
  try
    if FileExists(HistFile) then
      DeleteFile(HistFile);
    DeleteFile(HistFile + '.tmp');   // bản ghi dở còn sót – không để RecoverTmpFile khôi phục Lịch sử vừa xoá
    if FindFirst(HistThumbDir + '*.png', faAnyFile, sr) = 0 then
    try
      repeat
        DeleteFile(HistThumbDir + sr.Name);
      until FindNext(sr) <> 0;
    finally
      FindClose(sr);
    end;
    if FindFirst(HistCoverDir + '*.jpg', faAnyFile, sr) = 0 then
    try
      repeat
        DeleteFile(HistCoverDir + sr.Name);
      until FindNext(sr) <> 0;
    finally
      FindClose(sr);
    end;
  finally
    LeaveCriticalSection(HLock);
  end;
end;

function CopyBin(const A, B: string): Boolean;
var
  fa, fb: TFileStream;
begin
  Result := False;
  try
    fa := TFileStream.Create(A, fmOpenRead or fmShareDenyNone);
    try
      fb := TFileStream.Create(B, fmCreate);
      try
        fb.CopyFrom(fa, 0);
        Result := True;
      finally
        fb.Free;
      end;
    finally
      fa.Free;
    end;
  except
    Result := False;
  end;
end;

function HistMakeThumb(const Src, VideoFile: string): string;
var
  dst, o, ff: string;
begin
  Result := '';
  try
    ForceDirectories(HistThumbDir);
    dst := HistThumbDir + FormatDateTime('yyyymmdd-hhnnss', Now) + '-' + IntToStr(Random(1000000)) + '.png';
    if (Src <> '') and FileExists(Src) then
    begin
      if CopyBin(Src, dst) then
        Result := dst;
      Exit;
    end;
    ff := FindTool('ffmpeg');
    if (ff = '') or (VideoFile = '') or not FileExists(VideoFile) then
      Exit;
    // khung ở giây thứ 3 (đầu video thường đen); video ngắn hơn → ffmpeg lấy khung cuối có được
    RunCapture(ff, ['-y', '-hide_banner', '-loglevel', 'error', '-ss', '3', '-i', VideoFile, '-vf',
      'scale=192:108:force_original_aspect_ratio=decrease,pad=192:108:(ow-iw)/2:(oh-ih)/2:color=0x1F2937',
      '-frames:v', '1', dst], o, 30000);
    if not FileExists(dst) then
      RunCapture(ff, ['-y', '-hide_banner', '-loglevel', 'error', '-i', VideoFile, '-vf',
        'scale=192:108:force_original_aspect_ratio=decrease,pad=192:108:(ow-iw)/2:(oh-ih)/2:color=0x1F2937',
        '-frames:v', '1', dst], o, 30000);
    if FileExists(dst) then
      Result := dst;
  except
    Result := '';   // ảnh bìa chỉ để xem
  end;
end;

function HistMergeLinks(const Old, New_: string): string;
var
  l, x: string;
  sl: TStringList;
  i: Integer;
  found: Boolean;
begin
  sl := TStringList.Create;
  try
    for l in Old.Split([#10]) do
      if Trim(l) <> '' then
        sl.Add(Trim(l));
    for l in New_.Split([#10]) do
    begin
      x := Trim(l);
      if x = '' then
        Continue;
      found := False;
      for i := 0 to sl.Count - 1 do
        if SameText(Copy(sl[i], 1, Pos('|', sl[i])), Copy(x, 1, Pos('|', x))) then
        begin
          sl[i] := x;
          found := True;
        end;
      if not found then
        sl.Add(x);
    end;
    Result := '';
    for i := 0 to sl.Count - 1 do
      Result := Result + IfThen(i > 0, #10, '') + sl[i];
  finally
    sl.Free;
  end;
end;

function HistRenameFiles(const Olds, News: array of string): Integer;
var
  sl, map: TStringList;
  i, k: Integer;
  d: TJSONData;
  o: TJSONObject;
  fn: string;
begin
  Result := 0;
  if Length(Olds) = 0 then
    Exit;
  EnterCriticalSection(HLock);
  sl := TStringList.Create;
  map := TStringList.Create;
  try
    if not FileExists(HistFile) then
      Exit;
    map.Sorted := True;
    map.Duplicates := dupIgnore;
    {$IFNDEF LINUX}
    map.CaseSensitive := False;
    {$ELSE}
    map.CaseSensitive := True;
    {$ENDIF}
    for i := 0 to Min(High(Olds), High(News)) do
      map.AddObject(Olds[i], TObject(PtrInt(i)));
    sl.LoadFromFile(HistFile);
    for i := 0 to sl.Count - 1 do
    begin
      if sl[i] = '' then
        Continue;
      try
        d := JsonParse(sl[i]);
      except
        Continue;
      end;
      try
        if not (d is TJSONObject) then
          Continue;
        o := TJSONObject(d);
        fn := o.Get('file', '');
        if fn = '' then
          Continue;
        k := map.IndexOf(fn);
        if k < 0 then
          Continue;
        o.Delete('file');
        o.Add('file', News[PtrInt(map.Objects[k])]);
        sl[i] := o.AsJSON;
        Inc(Result);
      finally
        d.Free;
      end;
    end;
    if Result > 0 then
      HistSaveAll(sl);
  finally
    map.Free;
    sl.Free;
    LeaveCriticalSection(HLock);
  end;
end;

function HistSetUpload(const ATime, AFile, AUpload, ALinks, AErr: string; ADeleted: Boolean): Boolean;
var
  sl: TStringList;
  i: Integer;
  d: TJSONData;
  o: TJSONObject;
  lk: string;
begin
  Result := False;
  EnterCriticalSection(HLock);
  sl := TStringList.Create;
  try
    if not FileExists(HistFile) then
      Exit;
    sl.LoadFromFile(HistFile);
    for i := sl.Count - 1 downto 0 do
    begin
      // lọc nhanh trước khi phân tích JSON: dòng phải chứa đúng giờ ghi (Lịch sử lớn – không parse cả nghìn dòng mỗi lần sửa)
      if (ATime <> '') and (Pos(ATime, sl[i]) = 0) then
        Continue;
      try
        d := JsonParse(sl[i]);
      except
        Continue;
      end;
      try
        if not (d is TJSONObject) then
          Continue;
        o := TJSONObject(d);
        if (o.Get('time', '') <> ATime) or (o.Get('file', '') <> AFile) then
          Continue;
        if AUpload <> '' then
        begin
          if o.Find('upload') <> nil then
            o.Delete('upload');
          o.Add('upload', AUpload);
        end;
        if ALinks <> '' then
        begin
          lk := HistMergeLinks(o.Get('links', ''), ALinks);
          if o.Find('links') <> nil then
            o.Delete('links');
          o.Add('links', lk);
        end;
        if o.Find('error') <> nil then
          o.Delete('error');
        o.Add('error', AErr);
        if ADeleted then
        begin
          if o.Find('deleted') <> nil then
            o.Delete('deleted');
          o.Add('deleted', True);
        end;
        sl[i] := o.AsJSON;
        Result := True;
        Break;
      finally
        d.Free;
      end;
    end;
    if Result then
      HistSaveAll(sl);
  finally
    sl.Free;
    LeaveCriticalSection(HLock);
  end;
end;

type
  THistEdit = procedure(O: TJSONObject) is nested;

{ sửa bản ghi mới nhất khớp thời gian + đường dẫn file }
function HistEdit(const ATime, AFile: string; Edit: THistEdit): Boolean;
var
  sl: TStringList;
  i: Integer;
  d: TJSONData;
begin
  Result := False;
  EnterCriticalSection(HLock);
  sl := TStringList.Create;
  try
    if not FileExists(HistFile) then
      Exit;
    sl.LoadFromFile(HistFile);
    for i := sl.Count - 1 downto 0 do
    begin
      // lọc nhanh trước khi phân tích JSON: dòng phải chứa đúng giờ ghi (Lịch sử lớn – không parse cả nghìn dòng mỗi lần sửa)
      if (ATime <> '') and (Pos(ATime, sl[i]) = 0) then
        Continue;
      try
        d := JsonParse(sl[i]);
      except
        Continue;
      end;
      try
        if not (d is TJSONObject) or (TJSONObject(d).Get('time', '') <> ATime) or (TJSONObject(d).Get('file', '') <> AFile) then
          Continue;
        Edit(TJSONObject(d));
        sl[i] := d.AsJSON;
        Result := True;
        Break;
      finally
        d.Free;
      end;
    end;
    if Result then
      HistSaveAll(sl);
  finally
    sl.Free;
    LeaveCriticalSection(HLock);
  end;
end;

function HistSetYt(const ATime, AFile, AAt, AAcc: string): Boolean;
  procedure Ed(O: TJSONObject);
  begin
    if O.Find('yt') <> nil then
      O.Delete('yt');
    O.Add('yt', TJSONObject.Create(['at', AAt, 'acc', AAcc, 'd1', -1, 'd7', -1]));
  end;
begin
  Result := HistEdit(ATime, AFile, @Ed);
end;

function HistSetSched(const ATime, AFile, AAt, ARule: string): Boolean;
  procedure Ed(O: TJSONObject);
  begin
    if O.Find('sched') <> nil then
      O.Delete('sched');
    if AAt <> '' then
      O.Add('sched', TJSONObject.Create(['at', AAt, 'rule', ARule]));
  end;
begin
  Result := HistEdit(ATime, AFile, @Ed);
end;

function HistSetViews(const ATime, AFile: string; D1, D7: Int64): Boolean;
  procedure Ed(O: TJSONObject);
  var
    y: TJSONObject;
  begin
    if not (O.Find('yt') is TJSONObject) then
      Exit;
    y := TJSONObject(O.Find('yt'));
    if D1 >= -2 then
    begin
      if y.Find('d1') <> nil then
        y.Delete('d1');
      y.Add('d1', D1);
    end;
    if D7 >= -2 then
    begin
      if y.Find('d7') <> nil then
        y.Delete('d7');
      y.Add('d7', D7);
    end;
  end;
begin
  Result := HistEdit(ATime, AFile, @Ed);
end;

function HistSetYtSt(const ATime, AFile, ASt: string): Boolean;
  procedure Ed(O: TJSONObject);
  var
    y: TJSONObject;
  begin
    if not (O.Find('yt') is TJSONObject) then
      Exit;
    y := TJSONObject(O.Find('yt'));
    if y.Find('st') <> nil then
      y.Delete('st');
    y.Add('st', ASt);
  end;
begin
  Result := HistEdit(ATime, AFile, @Ed);
end;

function HistSetAb(const ATime, AFile, AAt: string; AWin: Integer): Boolean;
  procedure Ed(O: TJSONObject);
  var
    y: TJSONObject;
  begin
    if not (O.Find('yt') is TJSONObject) then
      Exit;
    y := TJSONObject(O.Find('yt'));
    if AAt <> '' then
    begin
      if y.Find('ab') <> nil then
        y.Delete('ab');
      y.Add('ab', AAt);
    end;
    if AWin >= 0 then
    begin
      if y.Find('abw') <> nil then
        y.Delete('abw');
      y.Add('abw', AWin);
    end;
  end;
begin
  Result := HistEdit(ATime, AFile, @Ed);
end;

function HistKeepCover(const Src: string): string;
var
  dst: string;
begin
  Result := '';
  if (Src = '') or not FileExists(Src) then
    Exit;
  try
    ForceDirectories(HistCoverDir);
    dst := HistCoverDir + FormatDateTime('yyyymmdd-hhnnss', Now) + '-' + IntToStr(Random(1000000)) + '.jpg';
    if CopyBin(Src, dst) then
      Result := dst;
  except
    Result := '';
  end;
end;

function HistSetCover(const ATime, AFile, ACover: string): Boolean;
var
  th, oldTh, oldCv: string;
  procedure Ed(O: TJSONObject);
  begin
    oldTh := O.Get('thumb', '');
    oldCv := O.Get('cover', '');
    if O.Find('cover') <> nil then
      O.Delete('cover');
    O.Add('cover', ACover);
    if th <> '' then
    begin
      if O.Find('thumb') <> nil then
        O.Delete('thumb');
      O.Add('thumb', th);
    end;
  end;
begin
  oldTh := '';
  oldCv := '';
  th := HistMakeThumb('', ACover);   // ảnh nhỏ 192×108 từ ảnh bìa (ffmpeg đọc JPG như một khung hình)
  Result := HistEdit(ATime, AFile, @Ed);
  if not Result then
  begin
    if th <> '' then
      DeleteFile(th);
    Exit;
  end;
  // dọn bản cũ chỉ khi nằm trong thư mục của Lịch sử (không đụng ảnh người dùng)
  if (th <> '') and (oldTh <> '') and (oldTh <> th) and SameText(ExtractFilePath(oldTh), HistThumbDir) then
    DeleteFile(oldTh);
  if (oldCv <> '') and (oldCv <> ACover) and SameText(ExtractFilePath(oldCv), HistCoverDir) then
    DeleteFile(oldCv);
end;

function HistPinPost(const ATime, AFile: string): Boolean;
  procedure Ed(O: TJSONObject);
  begin
    if O.Find('post') is TJSONObject then
    begin
      if TJSONObject(O.Find('post')).Find('pin') <> nil then
        TJSONObject(O.Find('post')).Delete('pin');
      TJSONObject(O.Find('post')).Add('pin', True);
    end;
  end;
begin
  Result := HistEdit(ATime, AFile, @Ed);
end;

function HistSetPost(const ATime, AFile, ATitle, ADesc, ATags: string): Boolean;
var
  sl: TStringList;
  i: Integer;
  d: TJSONData;
  o: TJSONObject;
begin
  Result := False;
  EnterCriticalSection(HLock);
  sl := TStringList.Create;
  try
    if not FileExists(HistFile) then
      Exit;
    sl.LoadFromFile(HistFile);
    for i := sl.Count - 1 downto 0 do
    begin
      // lọc nhanh trước khi phân tích JSON: dòng phải chứa đúng giờ ghi (Lịch sử lớn – không parse cả nghìn dòng mỗi lần sửa)
      if (ATime <> '') and (Pos(ATime, sl[i]) = 0) then
        Continue;
      try
        d := JsonParse(sl[i]);
      except
        Continue;
      end;
      try
        if not (d is TJSONObject) then
          Continue;
        o := TJSONObject(d);
        if (o.Get('time', '') <> ATime) or (o.Get('file', '') <> AFile) then
          Continue;
        if o.Find('post') <> nil then
          o.Delete('post');
        if ATitle <> '' then
          o.Add('post', TJSONObject.Create(['title', ATitle, 'desc', ADesc, 'tags', ATags]));
        sl[i] := o.AsJSON;
        Result := True;
        Break;
      finally
        d.Free;
      end;
    end;
    if Result then
      HistSaveAll(sl);
  finally
    sl.Free;
    LeaveCriticalSection(HLock);
  end;
end;

function HistSetRetry(const ATime, AFile, ARetryAt, ARule, ADests: string): Boolean;
var
  sl: TStringList;
  i: Integer;
  d: TJSONData;
  o: TJSONObject;
begin
  Result := False;
  EnterCriticalSection(HLock);
  sl := TStringList.Create;
  try
    if not FileExists(HistFile) then
      Exit;
    sl.LoadFromFile(HistFile);
    for i := sl.Count - 1 downto 0 do
    begin
      // lọc nhanh trước khi phân tích JSON: dòng phải chứa đúng giờ ghi (Lịch sử lớn – không parse cả nghìn dòng mỗi lần sửa)
      if (ATime <> '') and (Pos(ATime, sl[i]) = 0) then
        Continue;
      try
        d := JsonParse(sl[i]);
      except
        Continue;
      end;
      try
        if not (d is TJSONObject) then
          Continue;
        o := TJSONObject(d);
        if (o.Get('time', '') <> ATime) or (o.Get('file', '') <> AFile) then
          Continue;
        if o.Find('retry') <> nil then
          o.Delete('retry');
        if ARetryAt <> '' then
          o.Add('retry', TJSONObject.Create(['at', ARetryAt, 'rule', ARule, 'dests', ADests]));
        sl[i] := o.AsJSON;
        Result := True;
        Break;
      finally
        d.Free;
      end;
    end;
    if Result then
      HistSaveAll(sl);
  finally
    sl.Free;
    LeaveCriticalSection(HLock);
  end;
end;

initialization
  InitCriticalSection(HLock);

finalization
  DoneCriticalSection(HLock);

end.
