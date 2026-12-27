{ tVideoAuto – Lượt xem sau khi đăng (Post-upload views). Không phụ thuộc LCL.
  - Video đã tải lên YouTube (Lịch sử có "yt" (at, acc)) → sau 24 giờ và 7 ngày kể từ lúc công khai hỏi YouTube Data API
    videos.list?part=statistics (1 đơn vị hạn mức / 50 video) bằng chính tài khoản đã đăng, ghi d1 / d7 vào Lịch sử.
  - App tắt quá lâu (lỡ mốc > 2 ngày với 24 giờ, > 10 ngày với 7 ngày) → ghi -2, không đo số sai mốc.
  - Hiệu quả từng giá trị biến ngẫu nhiên: video có giá trị đó trong tiêu đề / mô tả đã đăng → trung bình lượt xem 24 giờ.
  - Thử: TVA_YT_API thay https://www.googleapis.com/youtube/v3 (tests/fake_gcloud.py, e2e mục 6b). }
unit tva_ytstats;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, StrUtils, DateUtils, fpjson, tva_history;

type
  TValueStat = record
    Value: string;
    Count: Integer;      // số video đã đo 24 giờ có giá trị này
    Avg: Double;         // lượt xem 24 giờ trung bình
  end;
  TValueStats = array of TValueStat;

const
  POOR_MIN_COUNT = 3;    // cần ít nhất 3 video mới đánh giá
  POOR_RATIO = 0.5;      // kém = trung bình < 50% trung bình chung của biến

{ đo các video tới mốc (gọi từ luồng nền: timer GUI / --watch / CLI --yt-views). Trả số video đã ghi; Log nhận từng dòng (có thể nil) }
type
  TStatsLog = procedure(const S: string) of object;
function YtViewsCheck(ANow: TDateTime; Log: TStatsLog): Integer;
{ YtViewsCheck + Tự đổi ảnh bìa khi video kém (Settings.ThumbSwap) và báo kết quả sau 7 ngày }
function YtViewsCheckAll(ANow: TDateTime; Log: TStatsLog): Integer;
{ GUI: chạy YtViewsCheck ở luồng nền (bỏ qua nếu đang chạy / tắt ở Cài đặt) }
procedure YtViewsCheckAsync;
{ hiệu quả từng giá trị của biến ngẫu nhiên (Values: mỗi dòng một giá trị) theo Lịch sử H }
function RandomValueStats(const Values: string; const H: THistItems): TValueStats;
{ giá trị "kém": đủ POOR_MIN_COUNT video và trung bình < POOR_RATIO × trung bình chung }
function IsPoorValue(const St: TValueStat; const All: TValueStats): Boolean;
{ 1234 → "1.234", 15300 → "15,3K" }
function ViewsText(N: Int64): string;

implementation

uses
  Math, tva_sys, tva_model, tva_youtube, tva_i18n, tva_thumb, tva_jobs;

const
  AB_POOR = 0.6;         // lượt xem 24 giờ < 60% trung vị kênh → đổi ảnh bìa
  AB_MIN_VIDEOS = 5;     // cần ≥ 5 video cùng kênh đã đo 24 giờ

function MedianOf(var A: array of Double): Double;
var
  i, j: Integer;
  t: Double;
begin
  Result := 0;
  if Length(A) = 0 then
    Exit;
  for i := 1 to High(A) do
  begin
    t := A[i];
    j := i - 1;
    while (j >= 0) and (A[j] > t) do
    begin
      A[j + 1] := A[j];
      Dec(j);
    end;
    A[j + 1] := t;
  end;
  if Odd(Length(A)) then
    Result := A[Length(A) div 2]
  else
    Result := (A[Length(A) div 2 - 1] + A[Length(A) div 2]) / 2;
end;

{ chữ ngắn cho ảnh bìa thay thế: ≤ 6 từ đầu của tiêu đề (bỏ #hashtag) }
function AbText(const Title: string): string;
var
  w: string;
  n: Integer;
begin
  Result := '';
  n := 0;
  for w in Title.Split([' '], TStringSplitOptions.ExcludeEmpty) do
  begin
    if StartsStr('#', w) then
      Continue;
    Result := Result + IfThen(Result <> '', ' ', '') + w;
    Inc(n);
    if n >= 6 then
      Break;
  end;
end;

function YtId(const Url: string): string; forward;

{ Tự đổi ảnh bìa (A/B): video có lượt xem 24 giờ kém → ảnh bìa khác; sau 7 ngày so tốc độ lượt xem ngày 2–7 với video khác của kênh }
procedure ThumbAbCheck(Log: TStatsLog);
var
  h: THistItems;
  i, j, k: Integer;
  med: array of Double;
  m, ratio, base: Double;
  times: TThumbTimes;
  o: TThumbOpts;
  jpg, err, vid, nm: string;
  at: Double;
  win: Integer;
begin
  h := HistLoad(5000, '"yt"');
  for i := 0 to High(h) do
  begin
    if (h[i].YtAcc = '') or (h[i].Views1 < 0) then
      Continue;
    vid := YtId(h[i].Upload);
    if vid = '' then
      Continue;
    nm := IfThen(h[i].PostTitle <> '', h[i].PostTitle, h[i].Title);
    // 1. kết quả sau 7 ngày
    if (h[i].AbAt <> '') and (h[i].AbAt <> 'fail') and (h[i].AbWin < 0) and (h[i].Views7 >= 0) then
    begin
      med := nil;
      for j := 0 to High(h) do
        if (j <> i) and (h[j].YtAcc = h[i].YtAcc) and (h[j].AbAt = '') and (h[j].Views1 > 0) and (h[j].Views7 >= h[j].Views1) then
          Insert((h[j].Views7 - h[j].Views1) / h[j].Views1, med, Length(med));
      if Length(med) < 3 then
        Continue;
      base := MedianOf(med);
      ratio := (h[i].Views7 - h[i].Views1) / Max(1, h[i].Views1);
      win := Ord(ratio > base);
      HistSetAb(h[i].Time, h[i].FilePath, '', win);
      if Assigned(Log) then
        Log(Format(_('Ảnh bìa mới của “%s”: lượt xem ngày 2–7 tăng %d%% (video khác của kênh: %d%%) – %s'),
          [nm, Round(ratio * 100), Round(base * 100), IfThen(win = 1, _('hiệu quả hơn'), _('chưa hơn'))]));
      Continue;
    end;
    // 2. đổi ảnh bìa: đã đo 24 giờ, chưa tới mốc 7 ngày, chưa đổi
    if not Store.Settings.ThumbSwap or (h[i].AbAt <> '') or (h[i].Views7 <> -1) or not FileExists(h[i].FilePath) or
      FileExists(ChangeFileExt(h[i].FilePath, '.abtest')) then   // đang thử ảnh bìa bằng Test & Compare của YouTube – không chen ngang
      Continue;
    med := nil;
    for j := 0 to High(h) do
      if (j <> i) and (h[j].YtAcc = h[i].YtAcc) and (h[j].Views1 >= 0) then
        Insert(Double(h[j].Views1), med, Length(med));
    if Length(med) < AB_MIN_VIDEOS then
      Continue;
    m := MedianOf(med);
    if (m <= 0) or (h[i].Views1 >= AB_POOR * m) then
      Continue;
    // khung hình khác (phương án 2–3 – ảnh đầu thường là khung đẹp nhất đã dùng), bố cục / chủ đề khác
    at := -1;
    if ThumbTopTimes(h[i].FilePath, 3, times, err) and (Length(times) > 0) then
      at := times[Min(High(times), 1 + Random(Max(1, High(times))))];
    jpg := DataDir + 'thumb-ab-' + RandomToken(6) + '.jpg';
    o := ThumbOptsDefault;
    o.Theme := Random(THUMB_THEMES);
    k := Random(THUMB_LAYOUTS);
    o.Layout := k;
    if (at >= 0) and ThumbRenderEx(h[i].FilePath, at, AbText(nm), o, jpg, err) and YtSetThumbnail(h[i].YtAcc, vid, jpg, err) then
    begin
      HistSetAb(h[i].Time, h[i].FilePath, FormatDateTime('yyyy-mm-dd"T"hh":"nn":"ss', Now), -1);
      if Assigned(Log) then
        Log(Format(_('Đã đổi ảnh bìa “%s” (24 giờ: %s lượt xem, kênh thường %s) – sau 7 ngày sẽ báo ảnh mới có hiệu quả hơn không.'),
          [nm, ViewsText(h[i].Views1), ViewsText(Round(m))]));
    end
    else
    begin
      HistSetAb(h[i].Time, h[i].FilePath, 'fail', -1);   // không thử lại mãi
      if Assigned(Log) then
        Log('⚠ ' + Format(_('Không đổi được ảnh bìa “%s”: '), [nm]) + err);
    end;
    DeleteFile(jpg);
  end;
end;

var
  GBusy: Boolean;

function ApiBase: string;
begin
  Result := GetEnvironmentVariable('TVA_YT_API');
  if Result = '' then
    Result := 'https://www.googleapis.com/youtube/v3';
end;

function TryScanDateTime(const Fmt, S: string; out T: TDateTime): Boolean;
begin
  try
    T := ScanDateTime(Fmt, S);
    Result := True;
  except
    Result := False;
  end;
end;

function IsoToTime(const S: string; out T: TDateTime): Boolean;
begin
  Result := TryScanDateTime('yyyy-mm-dd"T"hh":"nn":"ss', S, T);   {noi18n}
end;

function YtId(const Url: string): string;
var
  p, i: Integer;
begin
  Result := '';
  p := Pos('youtu.be/', Url);
  if p > 0 then
    p := p + 9
  else
  begin
    p := Pos('v=', Url);
    if p = 0 then
      Exit;
    p := p + 2;
  end;
  i := p;
  while (i <= Length(Url)) and (Url[i] in ['A'..'Z', 'a'..'z', '0'..'9', '-', '_']) do
    Inc(i);
  Result := Copy(Url, p, i - p);
end;

{ lượt xem của các id (≤ 50) – Views[id] = số; id không có trong kết quả (đã xoá / riêng tư của kênh khác) → không có khoá }
function FetchViews(const Acc: string; Ids: TStrings; Views: TStrings; out Err: string): Boolean;
var
  at, hdr, body, q: string;
  code, i: Integer;
  d, items: TJSONData;
  it: TJSONObject;
begin
  Result := False;
  at := AccessToken(Acc, Err);
  if at = '' then
    Exit;
  q := '';
  for i := 0 to Ids.Count - 1 do
    q := q + IfThen(q <> '', ',', '') + Ids[i];
  hdr := DataDir + 'yt-hdr-' + RandomToken(6) + '.txt';
  WriteSecretFile(hdr, 'Authorization: Bearer ' + at);
  try
    d := CurlJson(['-H', '@' + hdr, ApiBase + '/videos?part=statistics&id=' + q], code, body);
  finally
    DeleteFile(hdr);
  end;
  try
    if (code <> 200) or not (d is TJSONObject) then
    begin
      Err := GoogleApiError(d, code);
      Exit;
    end;
    items := TJSONObject(d).Find('items');
    if items is TJSONArray then
      for i := 0 to TJSONArray(items).Count - 1 do
        if TJSONArray(items).Items[i] is TJSONObject then
        begin
          it := TJSONObject(TJSONArray(items).Items[i]);
          if it.Find('statistics') is TJSONObject then
            Views.Values[it.Get('id', '')] := TJSONObject(it.Find('statistics')).Get('viewCount', '0');
        end;
    Result := True;
  finally
    d.Free;
  end;
end;

function YtViewsCheck(ANow: TDateTime; Log: TStatsLog): Integer;
type
  TDue = record
    Time, FileName, Id, Acc, Title: string;
    W1, W7: Boolean;   // cần đo mốc 24 giờ / 7 ngày
    Miss1, Miss7: Boolean;
  end;
var
  h: THistItems;
  due: array of TDue;
  i, j: Integer;
  t: TDateTime;
  x: TDue;
  accs, ids, views: TStringList;
  err, v: string;
  d1, d7: Int64;
begin
  Result := 0;
  h := HistLoad(5000);
  due := nil;
  for i := 0 to High(h) do
  begin
    if (h[i].YtAt = '') or (h[i].YtAcc = '') or not IsoToTime(h[i].YtAt, t) then
      Continue;
    x := Default(TDue);
    x.Time := h[i].Time;
    x.FileName := h[i].FilePath;
    x.Id := YtId(h[i].Upload);
    x.Acc := h[i].YtAcc;
    x.Title := IfThen(h[i].PostTitle <> '', h[i].PostTitle, h[i].Title);
    if x.Id = '' then
      Continue;
    if (h[i].Views1 = -1) and (ANow >= IncHour(t, 24)) then
      if ANow <= IncHour(t, 48) then x.W1 := True else x.Miss1 := True;
    if (h[i].Views7 = -1) and (ANow >= IncDay(t, 7)) then
      if ANow <= IncDay(t, 10) then x.W7 := True else x.Miss7 := True;
    if x.W1 or x.W7 or x.Miss1 or x.Miss7 then
      Insert(x, due, Length(due));
  end;
  if Length(due) = 0 then
    Exit;
  accs := TStringList.Create;
  ids := TStringList.Create;
  views := TStringList.Create;
  try
    accs.Sorted := True;
    accs.Duplicates := dupIgnore;
    for x in due do
      if x.W1 or x.W7 then
        accs.Add(x.Acc);
    for i := 0 to accs.Count - 1 do
    begin
      ids.Clear;
      for x in due do
        if (x.W1 or x.W7) and (x.Acc = accs[i]) and (ids.IndexOf(x.Id) < 0) then
        begin
          ids.Add(x.Id);
          if ids.Count = 50 then
          begin
            if not FetchViews(accs[i], ids, views, err) and Assigned(Log) then
              Log('YouTube: ' + err);
            ids.Clear;
          end;
        end;
      if (ids.Count > 0) and not FetchViews(accs[i], ids, views, err) and Assigned(Log) then
        Log('YouTube: ' + err);
    end;
    for j := 0 to High(due) do
    begin
      x := due[j];
      d1 := -3;
      d7 := -3;
      if x.Miss1 then d1 := -2;
      if x.Miss7 then d7 := -2;
      v := views.Values[x.Id];
      if v <> '' then
      begin
        if x.W1 then d1 := StrToInt64Def(v, 0);
        if x.W7 then d7 := StrToInt64Def(v, 0);
      end;
      if (d1 = -3) and (d7 = -3) then
        Continue;   // chưa hỏi được (lỗi mạng / video không còn) – lần sau thử lại trong mốc
      HistSetViews(x.Time, x.FileName, d1, d7);
      Inc(Result);
      if Assigned(Log) and (v <> '') then
        Log(Format(_('Lượt xem %s: “%s” – %s'), [IfThen(x.W7, _('7 ngày'), _('24 giờ')), x.Title, ViewsText(StrToInt64Def(v, 0))]));
    end;
  finally
    accs.Free;
    ids.Free;
    views.Free;
  end;
end;

function YtViewsCheckAll(ANow: TDateTime; Log: TStatsLog): Integer;
begin
  Result := YtViewsCheck(ANow, Log);
  try
    ThumbAbCheck(Log);   // Tự đổi ảnh bìa (Cài đặt) + kết quả sau 7 ngày
  except
  end;
end;

type
  TStatsEv = class
    procedure Log(const S: string);
  end;

procedure TStatsEv.Log(const S: string);
begin
  if Pos(_('Lượt xem'), S) <> 1 then   // dòng lượt xem từng video: không làm phiền
    JobMgr.Event(S);
end;

var
  GEv: TStatsEv;

type
  TStatsThread = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure TStatsThread.Execute;
begin
  try
    YtViewsCheckAll(Now, @GEv.Log);   // đổi ảnh bìa / kết quả → sự kiện (thông báo)
  except
  end;
  GBusy := False;
end;

procedure YtViewsCheckAsync;
var
  th: TStatsThread;
begin
  if GBusy or not Store.Settings.TrackViews then
    Exit;
  GBusy := True;
  th := TStatsThread.Create(True);
  th.FreeOnTerminate := True;
  th.Start;
end;

function RandomValueStats(const Values: string; const H: THistItems): TValueStats;
var
  vals: TStringArray;
  sums: array of Double;
  i, j, k: Integer;
  txt: string;
  hit: array of Boolean;
begin
  Result := nil;
  vals := RandomValues(Values);
  SetLength(Result, Length(vals));
  SetLength(sums, Length(vals));
  SetLength(hit, Length(vals));
  for i := 0 to High(vals) do
  begin
    Result[i].Value := vals[i];
    Result[i].Count := 0;
    Result[i].Avg := 0;
    sums[i] := 0;
  end;
  for k := 0 to High(H) do
  begin
    if (H[k].Views1 < 0) or (H[k].PostTitle = '') then
      Continue;
    txt := LowerCase(H[k].PostTitle + #10 + H[k].PostDesc);
    for i := 0 to High(vals) do
      hit[i] := (Trim(vals[i]) <> '') and (Pos(LowerCase(vals[i]), txt) > 0);
    // "nay" nằm trong "hôm nay" → chỉ tính giá trị dài hơn
    for i := 0 to High(vals) do
      if hit[i] then
        for j := 0 to High(vals) do
          if (j <> i) and hit[j] and (Length(vals[j]) > Length(vals[i])) and (Pos(LowerCase(vals[i]), LowerCase(vals[j])) > 0) then
          begin
            hit[i] := False;
            Break;
          end;
    for i := 0 to High(vals) do
      if hit[i] then
      begin
        Inc(Result[i].Count);
        sums[i] := sums[i] + H[k].Views1;
      end;
  end;
  for i := 0 to High(vals) do
    if Result[i].Count > 0 then
      Result[i].Avg := sums[i] / Result[i].Count;
end;

function IsPoorValue(const St: TValueStat; const All: TValueStats): Boolean;
var
  tot: Double;
  n, i: Integer;
begin
  Result := False;
  if St.Count < POOR_MIN_COUNT then
    Exit;
  tot := 0;
  n := 0;
  for i := 0 to High(All) do
  begin
    tot := tot + All[i].Avg * All[i].Count;
    n := n + All[i].Count;
  end;
  if n = 0 then
    Exit;
  Result := St.Avg < POOR_RATIO * (tot / n);
end;

function ViewsText(N: Int64): string;
var
  fs: TFormatSettings;
begin
  fs := DefaultFormatSettings;
  fs.ThousandSeparator := '.';
  fs.DecimalSeparator := ',';
  if N >= 1000000 then
    Result := FormatFloat('0.#', N / 1000000, fs) + 'M'
  else if N >= 10000 then
    Result := FormatFloat('0.#', N / 1000, fs) + 'K'
  else
    Result := FormatFloat('#,##0', N, fs);
end;

initialization
  GEv := TStatsEv.Create;

finalization
  GEv.Free;
end.
