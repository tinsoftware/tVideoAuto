{ tVideoAuto – giới hạn đăng của Dailymotion (developers.dailymotion.com/reference/rate-limiting):
    Users & Standard Creators : mỗi video ≤ 2 giờ / 4 GB · mỗi 24 giờ ≤ 15 video, tổng ≤ 10 giờ
    Premium Creators & Edge   : mỗi video không giới hạn thời lượng / 64 GB · mỗi 24 giờ ≤ 96 video
  Cửa sổ 24 giờ tính lùi từ lúc này (trượt). App tự đếm những lần đăng thành công vào DataDir/dm-uploads.csv
  ("giờ ISO|ID tài khoản|giây|ok" hoặc "…|0|limit" khi Dailymotion báo đăng quá dày) → biết trước khi nào đăng được,
  không gửi file để rồi bị từ chối; Dailymotion vẫn báo chặn (đăng từ Studio / máy khác) → nhớ lại, chờ.
  Gói tài khoản lưu trong TUpAccount.Extra: "<danh mục>|premium". Không phụ thuộc LCL. }
unit tva_dmquota;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, tva_uploaders;

const
  DMQ_STD_COUNT = 15;
  DMQ_STD_SEC = 10 * 3600;
  DMQ_PRE_COUNT = 96;
  DMQ_STD_VIDEO_SEC = 2 * 3600;
  DMQ_HIT_WAIT_MIN = 180;   // Dailymotion báo chặn mà app không thấy đủ lượt (đăng nơi khác) → thử lại sau 3 giờ

type
  TDmqUse = record
    Count: Integer;        // video đã đăng trong 24 giờ qua
    Sec: Integer;          // tổng thời lượng (giây)
    MaxCount: Integer;
    MaxSec: Integer;       // 0 = không giới hạn
    Premium: Boolean;
    FreeAt: TDateTime;     // lúc đăng được video tiếp theo (0 = được ngay)
    HitAt: TDateTime;      // lần Dailymotion báo chặn gần nhất trong 24 giờ (0 = không có)
    ByDur: Boolean;        // hoãn vì tổng thời lượng (10 giờ / 24 giờ), không phải số video
  end;

{ danh mục trong Extra (bỏ phần "|premium") / tài khoản Premium Creators & Edge }
function DmCategory(const Extra: string): string;
function DmPremium(const Extra: string): Boolean;
function DmExtra(const Category: string; Premium: Boolean): string;
{ ghi lại: đăng xong (DurSec = thời lượng video) / Dailymotion báo đăng quá dày }
procedure DmqLog(const AccId: string; DurSec: Integer);
procedure DmqHit(const AccId: string);
{ tình trạng 24 giờ qua; AddSec = thời lượng video sắp đăng (FreeAt tính để video này vừa) }
function DmqUsage(const A: TUpAccount; AddSec: Integer = 0): TDmqUse;
{ giữ chỗ trong lúc đang gửi (nhiều việc đăng song song cùng tài khoản không cùng thấy "còn 1 lượt");
  DmqRelease khi xong (thành công thì DmqLog sau đó) }
procedure DmqReserve(const AccId: string; DurSec: Integer);
procedure DmqRelease(const AccId: string; DurSec: Integer);
{ lý do hoãn đã dịch: "Dailymotion đã đủ 15/15 video trong 24 giờ" / "… đủ 10 giờ video trong 24 giờ" }
function DmqWhy(const U: TDmqUse): string;
{ "7/15 video · 3 giờ 20 phút / 10 giờ trong 24 giờ qua" (+ "đăng tiếp được lúc …") }
function DmqText(const U: TDmqUse): string;
{ lỗi gốc khi app tự hoãn (chưa gửi): chứa "rate limit" để IsUpRateErr nhận }
function DmqLimitErr(const U: TDmqUse): string;
function IsDmqLimitErr(const E: string): Boolean;

implementation

uses
  StrUtils, DateUtils, Math, tva_sys, tva_i18n;

const
  DMQ_TAG = 'daily upload limit';

var
  GLock: TRTLCriticalSection;
  GPending: TStringList;   // "ID tài khoản|giây" của lần gửi đang chạy

function LogFile: string;
begin
  Result := DataDir + 'dm-uploads.csv';
end;

function DmCategory(const Extra: string): string;
var
  p: Integer;
begin
  p := Pos('|', Extra);
  if p > 0 then
    Result := Copy(Extra, 1, p - 1)
  else
    Result := Extra;
end;

function DmPremium(const Extra: string): Boolean;
begin
  Result := EndsText('|premium', Extra);
end;

function DmExtra(const Category: string; Premium: Boolean): string;
begin
  Result := Category;
  if Premium then
    Result := Result + '|premium';
end;

function Iso(T: TDateTime): string;
begin
  Result := FormatDateTime('yyyy-mm-dd"T"hh":"nn":"ss', T);
end;

function ParseIso(const S: string; out T: TDateTime): Boolean;
begin
  Result := (Length(S) >= 19) and TryEncodeDateTime(StrToIntDef(Copy(S, 1, 4), 0), StrToIntDef(Copy(S, 6, 2), 0),
    StrToIntDef(Copy(S, 9, 2), 0), StrToIntDef(Copy(S, 12, 2), 0), StrToIntDef(Copy(S, 15, 2), 0),
    StrToIntDef(Copy(S, 18, 2), 0), 0, T);
end;

{ thêm một dòng; bỏ dòng cũ hơn 2 ngày khi file lớn }
procedure Append(const Line: string);
var
  sl, keep: TStringList;
  ln: string;
  t: TDateTime;
begin
  EnterCriticalSection(GLock);
  sl := TStringList.Create;
  keep := TStringList.Create;
  try
    try
      if FileExists(LogFile) then
        sl.LoadFromFile(LogFile);
      if sl.Count > 400 then
      begin
        for ln in sl do
          if ParseIso(ln, t) and (t > IncDay(Now, -2)) then
            keep.Add(ln);
        sl.Assign(keep);
      end;
      sl.Add(Line);
      SaveLinesSafe(sl, LogFile, ln);
    except
    end;
  finally
    keep.Free;
    sl.Free;
    LeaveCriticalSection(GLock);
  end;
end;

procedure DmqLog(const AccId: string; DurSec: Integer);
begin
  Append(Iso(Now) + '|' + AccId + '|' + IntToStr(Max(0, DurSec)) + '|ok');
end;

procedure DmqHit(const AccId: string);
begin
  Append(Iso(Now) + '|' + AccId + '|0|limit');
end;

procedure DmqReserve(const AccId: string; DurSec: Integer);
begin
  EnterCriticalSection(GLock);
  try
    GPending.Add(AccId + '|' + IntToStr(Max(0, DurSec)));
  finally
    LeaveCriticalSection(GLock);
  end;
end;

procedure DmqRelease(const AccId: string; DurSec: Integer);
var
  i: Integer;
begin
  EnterCriticalSection(GLock);
  try
    i := GPending.IndexOf(AccId + '|' + IntToStr(Max(0, DurSec)));
    if i >= 0 then
      GPending.Delete(i);
  finally
    LeaveCriticalSection(GLock);
  end;
end;

function DmqUsage(const A: TUpAccount; AddSec: Integer): TDmqUse;
var
  sl: TStringList;
  ln: string;
  p: TStringArray;
  t, since, lastOk: TDateTime;
  ts: array of TDateTime;
  ds: array of Integer;
  i, j, n, sec: Integer;
  tt, hitFree, oldest: TDateTime;
  dd: Integer;
  olds: array of TDateTime;   // lần đăng 24 giờ trước lần báo chặn (cả khi đã rơi khỏi cửa sổ) – biết lúc chặn hết hiệu lực
  pend: TStringArray;
begin
  Result := Default(TDmqUse);
  Result.Premium := DmPremium(A.Extra);
  if Result.Premium then
  begin
    Result.MaxCount := DMQ_PRE_COUNT;
    Result.MaxSec := 0;
  end
  else
  begin
    Result.MaxCount := DMQ_STD_COUNT;
    Result.MaxSec := DMQ_STD_SEC;
  end;
  since := IncDay(Now, -1);
  lastOk := 0;
  ts := nil;
  ds := nil;
  olds := nil;
  pend := nil;
  sl := TStringList.Create;
  EnterCriticalSection(GLock);
  try
    try
      if FileExists(LogFile) then
        sl.LoadFromFile(LogFile);
    except
    end;
    pend := GPending.ToStringArray;
  finally
    LeaveCriticalSection(GLock);
  end;
  try
    for ln in sl do
    begin
      p := ln.Split(['|']);
      if (Length(p) < 4) or (p[1] <> A.Id) or not ParseIso(p[0], t) or (t <= IncDay(since, -1)) then
        Continue;
      if p[3] = 'limit' then
      begin
        if (t > since) and (t > Result.HitAt) then
          Result.HitAt := t;
        Continue;
      end;
      olds := Concat(olds, [t]);
      if t <= since then
        Continue;
      ts := Concat(ts, [t]);
      ds := Concat(ds, [StrToIntDef(p[2], 0)]);
      if t > lastOk then
        lastOk := t;
    end;
  finally
    sl.Free;
  end;
  // đang gửi (chưa ghi nhật ký) = đăng lúc này
  for ln in pend do
    if Copy(ln, 1, Length(A.Id) + 1) = A.Id + '|' then
    begin
      ts := Concat(ts, [Now]);
      ds := Concat(ds, [StrToIntDef(Copy(ln, Length(A.Id) + 2, 12), 0)]);
    end;
  // xếp theo giờ (file ghi theo thứ tự, nhưng nhiều luồng / máy đổi giờ)
  n := Length(ts);
  for i := 1 to n - 1 do
  begin
    tt := ts[i];
    dd := ds[i];
    j := i - 1;
    while (j >= 0) and (ts[j] > tt) do
    begin
      ts[j + 1] := ts[j];
      ds[j + 1] := ds[j];
      Dec(j);
    end;
    ts[j + 1] := tt;
    ds[j + 1] := dd;
  end;
  sec := 0;
  for i := 0 to n - 1 do
    Inc(sec, ds[i]);
  Result.Count := n;
  Result.Sec := sec;
  if (Result.MaxSec > 0) and (AddSec > Result.MaxSec) then
    AddSec := Result.MaxSec;   // một video dài hơn cả hạn mức ngày: chờ tới khi trống hẳn
  // bỏ dần lần đăng cũ nhất (rơi khỏi cửa sổ 24 giờ) tới khi video này vừa
  Result.ByDur := (n + 1 <= Result.MaxCount) and (Result.MaxSec > 0) and (sec + AddSec > Result.MaxSec);
  i := 0;
  while (i < n) and ((n - i + 1 > Result.MaxCount) or ((Result.MaxSec > 0) and (sec + AddSec > Result.MaxSec))) do
  begin
    Dec(sec, ds[i]);
    Inc(i);
  end;
  if i > 0 then
    Result.FreeAt := IncMinute(IncDay(ts[i - 1], 1), 2);
  // Dailymotion báo chặn sau lần đăng cuối app biết (đăng ở Studio / máy khác): chặn chỉ tới khi lần đăng cũ nhất
  // trong 24 giờ trước lúc chặn rơi khỏi cửa sổ (lúc đó chắc chắn có chỗ) – sau đó không tính nữa, thử gửi
  if (Result.HitAt > lastOk) and (Result.FreeAt = 0) then
  begin
    oldest := 0;
    for tt in olds do
      if (tt > IncDay(Result.HitAt, -1)) and (tt <= Result.HitAt) and ((oldest = 0) or (tt < oldest)) then
        oldest := tt;
    if oldest > 0 then
      hitFree := Max(IncMinute(IncDay(oldest, 1), 2), IncMinute(Result.HitAt, 30))
    else
      hitFree := IncMinute(Result.HitAt, DMQ_HIT_WAIT_MIN);
    if hitFree > Now then
      Result.FreeAt := hitFree;
  end;
  if Result.FreeAt <= Now then
    Result.FreeAt := 0;
end;

function HM(Sec: Integer): string;
begin
  if Sec >= 3600 then
  begin
    if (Sec mod 3600) div 60 > 0 then
      Result := Format(_('%d giờ %d phút'), [Sec div 3600, (Sec mod 3600) div 60])
    else
      Result := Format(_('%d giờ'), [Sec div 3600]);
  end
  else
    Result := Format(_('%d phút'), [Sec div 60]);
end;

function WhenText(T: TDateTime): string;
begin
  if DateOf(T) = Date then
    Result := FormatDateTime('hh":"nn', T)
  else
    Result := FormatDateTime('hh":"nn dd"/"mm', T);
end;

function DmqText(const U: TDmqUse): string;
begin
  Result := Format(_('%d/%d video'), [U.Count, U.MaxCount]);
  if U.MaxSec > 0 then
    Result := Result + ' · ' + HM(U.Sec) + ' / ' + HM(U.MaxSec);
  Result := Result + ' ' + _('trong 24 giờ qua');
  if U.FreeAt > 0 then
    Result := Result + ' · ' + Format(_('đăng tiếp được lúc %s'), [WhenText(U.FreeAt)]);
end;

function DmqWhy(const U: TDmqUse): string;
begin
  if U.ByDur then
    Result := Format(_('Dailymotion đã đủ %s video trong 24 giờ'), [HM(U.MaxSec)])
  else
    Result := Format(_('Dailymotion đã đủ %d/%d video trong 24 giờ'), [U.Count, U.MaxCount]);
end;

function DmqLimitErr(const U: TDmqUse): string;
begin
  // tiếng Anh như lỗi gốc của nơi đăng (FriendlyErr / UpErrText dịch khi hiển thị)
  Result := Format(DMQ_TAG + ' reached (%d/%d videos in 24h) – rate limit, next upload at %s',
    [U.Count, U.MaxCount, FormatDateTime('hh":"nn dd"/"mm', U.FreeAt)]);   {noi18n}
end;

function IsDmqLimitErr(const E: string): Boolean;
begin
  Result := Pos(DMQ_TAG, LowerCase(E)) > 0;
end;

initialization
  InitCriticalSection(GLock);
  GPending := TStringList.Create;

finalization
  FreeAndNil(GPending);
  DoneCriticalSection(GLock);

end.
