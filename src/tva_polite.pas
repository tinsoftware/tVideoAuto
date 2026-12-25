{ tVideoAuto – "lịch sự" với máy chủ nền tảng (rate limiting phía app).
  Mục đích: không dồn nhiều yêu cầu cùng lúc tới cùng một nền tảng, và khi nền tảng báo gọi quá dày
  (HTTP 429, captcha, "verify") thì NGHỈ hẳn một lúc rồi mới hỏi lại (lùi lũy thừa: 1 → 2 → 4 … tối đa 30 phút).
  Đây là giãn cách tôn trọng giới hạn của nền tảng – KHÔNG giả danh / đổi dấu vết để né phát hiện.
  Khóa theo tên nền tảng ('tiktok', 'youtube' … = PlatformKeys). Dùng chung cho mọi luồng. Không phụ thuộc LCL. }
unit tva_polite;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

{ chờ tới lượt: giữa 2 lần hỏi cùng nền tảng cách nhau ≥ RequestGap giây (+ ngẫu nhiên tới 1 giây) }
procedure PoliteWait(const Key: string);
{ nền tảng báo gọi quá dày → tạm nghỉ (lùi lũy thừa) }
procedure PoliteBackoff(const Key: string);
{ gọi thành công → xóa bộ đếm lỗi }
procedure PoliteOk(const Key: string);
{ hệ số giãn chu kỳ kiểm tra của nền tảng: 1 bình thường, mỗi lần bị giới hạn ×1,5 (tối đa 4), 30 phút yên ổn thì giảm dần về 1 }
function PoliteStretch(const Key: string): Double;
{ đang trong thời gian nghỉ? (BlockEnd = lúc hết nghỉ) }
function PoliteBlocked(const Key: string; out BlockEnd: TDateTime): Boolean;
function PoliteBlockedNow(const Key: string): Boolean;
{ dòng nhật ký / lỗi của yt-dlp có phải dấu hiệu bị giới hạn tần suất không }
function IsRateLimitText(const S: string): Boolean;

implementation

uses
  DateUtils, Math, SyncObjs, tva_model;

type
  TPoliteState = class
    Next: TDateTime;        // lần hỏi kế tiếp sớm nhất
    BlockedUntil: TDateTime;
    Fails: Integer;
    LastBlock: TDateTime;   // lần bị giới hạn gần nhất
    Stretch: Double;        // 0 = 1
    DecayAt: TDateTime;     // mốc giảm hệ số giãn kế tiếp
  end;

var
  GLock: TCriticalSection;
  GStates: TStringList;

function St(const Key: string): TPoliteState;
var
  i: Integer;
begin
  i := GStates.IndexOf(LowerCase(Key));
  if i >= 0 then
    Exit(TPoliteState(GStates.Objects[i]));
  Result := TPoliteState.Create;
  GStates.AddObject(LowerCase(Key), Result);
end;

function GapSec: Double;
begin
  Result := Max(0, Store.Settings.RequestGap);
end;

procedure PoliteWait(const Key: string);
var
  s: TPoliteState;
  t, n: TDateTime;
  ms: Int64;
begin
  if GapSec <= 0 then
    Exit;
  GLock.Enter;
  try
    s := St(Key);
    n := Now;
    t := Max(n, s.Next);
    s.Next := IncMilliSecond(t, Round(GapSec * 1000) + Random(1000));
    ms := MilliSecondsBetween(t, n);
    if t <= n then
      ms := 0;
  finally
    GLock.Leave;
  end;
  // tối đa 60 giây (nhiều kênh cùng nền tảng xếp hàng)
  if ms > 0 then
    Sleep(Min(ms, 60000));
end;

procedure PoliteBackoff(const Key: string);
var
  s: TPoliteState;
  sec: Integer;
begin
  GLock.Enter;
  try
    s := St(Key);
    // trong lúc đang nghỉ mà vẫn có luồng báo lỗi → không cộng dồn
    if s.BlockedUntil > Now then
      Exit;
    Inc(s.Fails);
    sec := Min(1800, 60 * (1 shl Min(s.Fails - 1, 5)));
    s.BlockedUntil := IncSecond(Now, sec);
    s.LastBlock := Now;
    s.Stretch := Min(4, Max(1, s.Stretch) * 1.5);
    s.DecayAt := IncMinute(s.BlockedUntil, 30);
  finally
    GLock.Leave;
  end;
end;

procedure PoliteOk(const Key: string);
var
  s: TPoliteState;
begin
  GLock.Enter;
  try
    s := St(Key);
    // một lần hỏi được chưa có nghĩa là hết bị giới hạn: chỉ xoá bộ đếm lỗi sau 30 phút không bị chặn
    // (trước đây xoá ngay → nghỉ mãi chỉ 1 phút, hết nghỉ lại hỏi dồn, bị chặn lại)
    if (s.LastBlock = 0) or (MinutesBetween(Now, s.LastBlock) >= 30) then
      s.Fails := 0;
  finally
    GLock.Leave;
  end;
end;

function PoliteStretch(const Key: string): Double;
var
  s: TPoliteState;
begin
  GLock.Enter;
  try
    s := St(Key);
    if s.Stretch < 1 then
      s.Stretch := 1;
    if (s.Stretch > 1) and (Now >= s.DecayAt) then
    begin
      s.Stretch := Max(1, s.Stretch / 1.5);
      s.DecayAt := IncMinute(Now, 30);
    end;
    Result := s.Stretch;
  finally
    GLock.Leave;
  end;
end;

function PoliteBlocked(const Key: string; out BlockEnd: TDateTime): Boolean;
begin
  GLock.Enter;
  try
    BlockEnd := St(Key).BlockedUntil;
    Result := BlockEnd > Now;
  finally
    GLock.Leave;
  end;
end;

function PoliteBlockedNow(const Key: string): Boolean;
var
  u: TDateTime;
begin
  Result := PoliteBlocked(Key, u);
end;

function IsRateLimitText(const S: string): Boolean;
var
  low: string;
begin
  low := LowerCase(S);
  Result := (Pos('http error 429', low) > 0) or (Pos('too many requests', low) > 0) or
    (Pos('rate-limit', low) > 0) or (Pos('rate limit', low) > 0) or (Pos('captcha', low) > 0);
end;

var
  i: Integer;

initialization
  GLock := TCriticalSection.Create;
  GStates := TStringList.Create;
  GStates.Sorted := True;
  Randomize;

finalization
  for i := 0 to GStates.Count - 1 do
    GStates.Objects[i].Free;
  GStates.Free;
  GLock.Free;
end.
