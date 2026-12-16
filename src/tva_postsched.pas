{ tVideoAuto – Lịch đăng (Posting schedule). Không phụ thuộc LCL.
  Quy tắc có "Đăng theo lịch: mỗi N giờ, từ HH:MM đến HH:MM" (TRule.PostEvery / PostFrom / PostTo):
  - Mỗi video được giao một khung giờ (slot) MỘT lần, lưu ở Lịch sử "sched" {at, rule}; slot kế tiếp = sau slot cuối của quy tắc
    N giờ, rơi vào lưới From, From + N, From + 2N… ≤ To (quá To → From hôm sau).
  - YouTube: tải lên ngay ở chế độ Riêng tư + "Lên lịch công khai" đúng slot (YouTube tự công khai, máy tắt cũng được);
    hết hạn mức thì QuotaHold hẹn lại như thường.
  - Nền tảng khác: tới slot mới đăng – dùng cơ chế hẹn của Lịch sử ("retry" {at = slot, dests}) → QueueDueUploads xếp việc.
  Giờ đăng tốt nhất (BestTimes): từ lượt xem 24 giờ đầu (Lịch sử "yt" d1 – tva_ytstats) của video YouTube đã đăng:
  lượt xem mỗi video so với trung vị của chính kênh đó (kênh lớn / nhỏ ngang nhau, chặn ngoại lệ ≤ 5×) →
  hiệu ứng giờ (làm mượt ±2 giờ) × hiệu ứng thứ, co về 1 khi ít dữ liệu. Cần ≥ BEST_MIN_VIDEOS video.
  Quy tắc bật "Chọn giờ theo dữ liệu" (TRule.PostBest): khung giờ trong ngày = các giờ điểm cao nhất trong khung Từ–Đến,
  cách nhau ≥ N giờ, số khung như lưới cố định; chưa đủ dữ liệu → lưới cố định như cũ. }
unit tva_postsched;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, tva_history;

type
  TSchedItem = record
    H: THistItem;
    At: TDateTime;        // giờ đăng (slot)
    YtAt: TDateTime;      // giờ YouTube tự công khai (0 = không có)
    Waiting: Boolean;     // còn nơi chờ tới giờ đăng (Lịch sử "retry")
  end;
  TSchedItems = array of TSchedItem;

  TBestGrid = record
    Videos: Integer;                       // số video YouTube có lượt xem 24 giờ
    Cell: array[0..6, 0..23] of Double;    // điểm tương đối (1 = trung bình); hàng 0 = Thứ Hai
    Cnt: array[0..6, 0..23] of Integer;    // số video đã đăng vào ô đó
    Hour: array[0..23] of Double;
    Day: array[0..6] of Double;
  end;
  TMinutes = array of Integer;

const
  BEST_MIN_VIDEOS = 20;

function SchedIso(T: TDateTime): string;
function SchedParse(const S: string; out T: TDateTime): Boolean;
{ "07:30" → 450 phút; sai → Def }
function HhMmMin(const S: string; Def: Integer): Integer;
{ slot đăng kế tiếp của quy tắc RuleName (mỗi EveryH giờ, trong khung From–To) tính từ ANow, theo các slot đã giao trong H }
function NextPostSlot(const RuleName: string; EveryH: Integer; const From, To_: string; ANow: TDateTime;
  const H: THistItems): TDateTime;
{ như trên; Best (phút trong ngày, tăng dần) ≠ rỗng → dùng các giờ này thay cho lưới From + k·N }
function NextPostSlotEx(const RuleName: string; EveryH: Integer; const From, To_: string; ANow: TDateTime;
  const H: THistItems; const Best: TMinutes): TDateTime;
{ Giờ đăng tốt nhất từ lượt xem 24 giờ; Acc = kênh YouTube (ID), '' = mọi kênh }
function BestTimes(const H: THistItems; const Acc: string): TBestGrid;
{ các giờ đăng trong ngày theo dữ liệu (phút, tăng dần); rỗng nếu chưa đủ dữ liệu }
function BestSlotMinutes(const G: TBestGrid; EveryH: Integer; const From, To_: string): TMinutes;
{ N giờ điểm cao nhất (0..23), cao trước }
function BestTopHours(const G: TBestGrid; N: Integer): TMinutes;
{ các video có slot từ ANow - 1 ngày trở đi (sắp đăng + vừa đăng), sớm trước }
function SchedList(const H: THistItems; ANow: TDateTime): TSchedItems;

implementation

uses
  DateUtils, Math;

var
  // khung giờ vừa giao nhưng chưa kịp ghi Lịch sử (nhiều video xong cùng lúc, đăng song song) – "quy tắc|giờ ISO"
  RLock: TRTLCriticalSection;
  Reserved: TStringList;

function SchedIso(T: TDateTime): string;
begin
  Result := FormatDateTime('yyyy-mm-dd"T"hh":"nn":"ss', T);
end;

function SchedParse(const S: string; out T: TDateTime): Boolean;
begin
  Result := (Length(S) >= 19) and TryEncodeDateTime(StrToIntDef(Copy(S, 1, 4), 0), StrToIntDef(Copy(S, 6, 2), 0),
    StrToIntDef(Copy(S, 9, 2), 0), StrToIntDef(Copy(S, 12, 2), 0), StrToIntDef(Copy(S, 15, 2), 0),
    StrToIntDef(Copy(S, 18, 2), 0), 0, T);
end;

function HhMmMin(const S: string; Def: Integer): Integer;
var
  p: Integer;
  h, m: Integer;
begin
  Result := Def;
  p := Pos(':', S);
  if p = 0 then
    Exit;
  h := StrToIntDef(Trim(Copy(S, 1, p - 1)), -1);
  m := StrToIntDef(Trim(Copy(S, p + 1, 2)), -1);
  if (h >= 0) and (h <= 23) and (m >= 0) and (m <= 59) then
    Result := h * 60 + m;
end;

function NextPostSlot(const RuleName: string; EveryH: Integer; const From, To_: string; ANow: TDateTime;
  const H: THistItems): TDateTime;
begin
  Result := NextPostSlotEx(RuleName, EveryH, From, To_, ANow, H, nil);
end;

function NextPostSlotEx(const RuleName: string; EveryH: Integer; const From, To_: string; ANow: TDateTime;
  const H: THistItems; const Best: TMinutes): TDateTime;
var
  i, d, k, fromM, toM: Integer;
  last, t, cand, slot: TDateTime;
begin
  EveryH := EnsureRange(EveryH, 1, 24);
  fromM := HhMmMin(From, 7 * 60);
  toM := HhMmMin(To_, 22 * 60);
  if toM < fromM then
    toM := 23 * 60 + 59;
  EnterCriticalSection(RLock);
  try
  last := 0;
  for i := 0 to High(H) do
    if SameText(H[i].SchedRule, RuleName) and SchedParse(H[i].SchedAt, t) and (t > last) then
      last := t;
  for i := Reserved.Count - 1 downto 0 do
    if SchedParse(Reserved.ValueFromIndex[i], t) then
    begin
      if t < ANow - 1 then
        Reserved.Delete(i)
      else if SameText(Reserved.Names[i], RuleName) and (t > last) then
        last := t;
    end;
  // ít nhất 10 phút nữa (kịp tải lên YouTube trước giờ công khai) và cách slot trước N giờ
  cand := IncMinute(ANow, 10);
  if (last > 0) and (IncHour(last, EveryH) > cand) then
    cand := IncHour(last, EveryH) - 1 / 86400;   // bù sai số giây khi so trên lưới
  for d := 0 to 400 do
    for k := 0 to 24 do
    begin
      if Length(Best) > 0 then
      begin
        if k > High(Best) then
          Break;
        slot := Trunc(cand) + d + Best[k] / 1440;
      end
      else
      begin
        if fromM + k * EveryH * 60 > toM then
          Break;
        slot := Trunc(cand) + d + (fromM + k * EveryH * 60) / 1440;
      end;
      if slot >= cand then
      begin
        Result := RecodeSecond(RecodeMilliSecond(slot, 0), 0);
        Reserved.Add(RuleName + #1 + SchedIso(Result));
        Exit;
      end;
    end;
  Result := cand;
  Reserved.Add(RuleName + #1 + SchedIso(Result));
  finally
    LeaveCriticalSection(RLock);
  end;
end;

function BestTimes(const H: THistItems; const Acc: string): TBestGrid;
type
  TV = record
    Hr, Dy: Integer;
    Rel: Double;
  end;
var
  vs: array of TV;
  accs: TStringList;
  vals: array of Int64;
  i, j, k, n, dh: Integer;
  t: TDateTime;
  med, sw, sv, w: Double;
  x: TV;
  tmp: Int64;
begin
  Result := Default(TBestGrid);
  vs := nil;
  accs := TStringList.Create;
  try
    accs.Sorted := True;
    accs.Duplicates := dupIgnore;
    for i := 0 to High(H) do
      if (H[i].YtAt <> '') and (H[i].Views1 >= 0) and ((Acc = '') or SameText(H[i].YtAcc, Acc)) then
        accs.Add(H[i].YtAcc);
    // trung vị lượt xem 24 giờ của từng kênh
    for k := 0 to accs.Count - 1 do
    begin
      vals := nil;
      for i := 0 to High(H) do
        if (H[i].YtAt <> '') and (H[i].Views1 >= 0) and SameText(H[i].YtAcc, accs[k]) then
          Insert(H[i].Views1, vals, Length(vals));
      for i := 1 to High(vals) do
      begin
        tmp := vals[i];
        j := i - 1;
        while (j >= 0) and (vals[j] > tmp) do
        begin
          vals[j + 1] := vals[j];
          Dec(j);
        end;
        vals[j + 1] := tmp;
      end;
      n := Length(vals);
      if n = 0 then
        Continue;
      if Odd(n) then
        med := vals[n div 2]
      else
        med := (vals[n div 2 - 1] + vals[n div 2]) / 2;
      for i := 0 to High(H) do
        if (H[i].YtAt <> '') and (H[i].Views1 >= 0) and SameText(H[i].YtAcc, accs[k]) and SchedParse(H[i].YtAt, t) then
        begin
          x.Hr := HourOf(t);
          x.Dy := DayOfTheWeek(t) - 1;
          x.Rel := Min(5, (H[i].Views1 + 1) / (med + 1));
          Insert(x, vs, Length(vs));
        end;
    end;
  finally
    accs.Free;
  end;
  Result.Videos := Length(vs);
  // giờ: trọng số theo khoảng cách giờ (vòng 24 giờ), co về 1 bằng "2 video ảo"
  for k := 0 to 23 do
  begin
    sw := 2;
    sv := 2;
    for x in vs do
    begin
      dh := Abs(x.Hr - k);
      dh := Min(dh, 24 - dh);
      if dh > 2 then
        Continue;
      w := Exp(-Sqr(dh) / (2 * Sqr(1.2)));
      sw := sw + w;
      sv := sv + w * x.Rel;
    end;
    Result.Hour[k] := sv / sw;
  end;
  for k := 0 to 6 do
  begin
    sw := 3;
    sv := 3;
    for x in vs do
      if x.Dy = k then
      begin
        sw := sw + 1;
        sv := sv + x.Rel;
      end;
    Result.Day[k] := sv / sw;
  end;
  for x in vs do
    Inc(Result.Cnt[x.Dy, x.Hr]);
  for i := 0 to 6 do
    for k := 0 to 23 do
      Result.Cell[i, k] := Result.Hour[k] * Result.Day[i];
end;

function BestSlotMinutes(const G: TBestGrid; EveryH: Integer; const From, To_: string): TMinutes;
var
  fromM, toM, want, h, k, best: Integer;
  ok: Boolean;
begin
  Result := nil;
  if G.Videos < BEST_MIN_VIDEOS then
    Exit;
  EveryH := EnsureRange(EveryH, 1, 24);
  fromM := HhMmMin(From, 7 * 60);
  toM := HhMmMin(To_, 22 * 60);
  if toM < fromM then
    toM := 23 * 60 + 59;
  want := (toM - fromM) div (EveryH * 60) + 1;   // bằng số khung của lưới cố định
  while Length(Result) < want do
  begin
    best := -1;
    for h := 0 to 23 do
    begin
      if (h * 60 < fromM) or (h * 60 > toM) then
        Continue;
      ok := True;
      for k in Result do
        if Abs(k - h * 60) < EveryH * 60 then
          ok := False;
      if ok and ((best < 0) or (G.Hour[h] > G.Hour[best])) then
        best := h;
    end;
    if best < 0 then
      Break;
    Insert(best * 60, Result, Length(Result));
  end;
  // tăng dần
  for h := 1 to High(Result) do
    for k := h downto 1 do
      if Result[k] < Result[k - 1] then
      begin
        best := Result[k];
        Result[k] := Result[k - 1];
        Result[k - 1] := best;
      end;
end;

function BestTopHours(const G: TBestGrid; N: Integer): TMinutes;
var
  h, k, best: Integer;
  used: Boolean;
begin
  Result := nil;
  while Length(Result) < Min(N, 24) do
  begin
    best := -1;
    for h := 0 to 23 do
    begin
      used := False;
      for k in Result do
        if k = h then
          used := True;
      if not used and ((best < 0) or (G.Hour[h] > G.Hour[best])) then
        best := h;
    end;
    Insert(best, Result, Length(Result));
  end;
end;

function SchedList(const H: THistItems; ANow: TDateTime): TSchedItems;
var
  i, j: Integer;
  x, tmp: TSchedItem;
  t: TDateTime;
begin
  Result := nil;
  for i := 0 to High(H) do
  begin
    if (H[i].SchedAt = '') or not SchedParse(H[i].SchedAt, t) or (t < ANow - 1) then
      Continue;
    x := Default(TSchedItem);
    x.H := H[i];
    x.At := t;
    if (H[i].YtAt <> '') and SchedParse(H[i].YtAt, t) then
      x.YtAt := t;
    x.Waiting := H[i].RetryAt <> '';
    Insert(x, Result, Length(Result));
  end;
  for i := 1 to High(Result) do
  begin
    tmp := Result[i];
    j := i - 1;
    while (j >= 0) and (Result[j].At > tmp.At) do
    begin
      Result[j + 1] := Result[j];
      Dec(j);
    end;
    Result[j + 1] := tmp;
  end;
end;

initialization
  InitCriticalSection(RLock);
  Reserved := TStringList.Create;
  Reserved.NameValueSeparator := #1;

finalization
  Reserved.Free;
  DoneCriticalSection(RLock);
end.
