{ tVideoAuto – Lịch đăng (Posting schedule). Không phụ thuộc LCL.
  Quy tắc có "Đăng theo lịch: mỗi N giờ, từ HH:MM đến HH:MM" (TRule.PostEvery / PostFrom / PostTo):
  - Mỗi video được giao một khung giờ (slot) MỘT lần, lưu ở Lịch sử "sched" {at, rule}; slot kế tiếp = sau slot cuối của quy tắc
    N giờ, rơi vào lưới From, From + N, From + 2N… ≤ To (quá To → From hôm sau).
  - YouTube: tải lên ngay ở chế độ Riêng tư + "Lên lịch công khai" đúng slot (YouTube tự công khai, máy tắt cũng được);
    hết hạn mức thì QuotaHold hẹn lại như thường.
  - Nền tảng khác: tới slot mới đăng – dùng cơ chế hẹn của Lịch sử ("retry" {at = slot, dests}) → QueueDueUploads xếp việc. }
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

function SchedIso(T: TDateTime): string;
function SchedParse(const S: string; out T: TDateTime): Boolean;
{ "07:30" → 450 phút; sai → Def }
function HhMmMin(const S: string; Def: Integer): Integer;
{ slot đăng kế tiếp của quy tắc RuleName (mỗi EveryH giờ, trong khung From–To) tính từ ANow, theo các slot đã giao trong H }
function NextPostSlot(const RuleName: string; EveryH: Integer; const From, To_: string; ANow: TDateTime;
  const H: THistItems): TDateTime;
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
      if fromM + k * EveryH * 60 > toM then
        Break;
      slot := Trunc(cand) + d + (fromM + k * EveryH * 60) / 1440;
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
