{ tVideoAuto – Cắt clip nổi bật (highlight clips): tìm các đoạn "đáng xem" trong video dài (thường là live đã ghi)
  bằng ffmpeg, không cần mạng / AI:
    • độ ồn từng giây (astats RMS, âm thanh hạ 8 kHz – rất nhanh): đoạn to hơn mức thường của chính video
      (khán giả cười / reo, người nói hào hứng) + độ "bùng lên" so với 10 giây trước;
    • chuyển cảnh (scene score) chỉ trên khung chính (-skip_frame nokey) – nhanh cả với live nhiều giờ.
  Điểm từng giây → điểm trung bình mỗi cửa sổ dài ClipSec → chọn lần lượt cửa sổ cao nhất, không chồng nhau.
  Kết quả là gợi ý (Start, Len, Score 0–100); cắt bằng bước xử lý "highlights=3x45" (tva_proc) hoặc "trim=a-b".
  Không phụ thuộc LCL. }
unit tva_highlight;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

type
  THighlight = record
    Start, Len: Double;   // giây
    Score: Integer;       // 0–100 (so với các đoạn khác của chính video)
    Loud: Boolean;        // có đoạn tiếng to bất thường (để ghi chú lý do)
    Scenes: Integer;      // số lần chuyển cảnh trong đoạn
  end;
  THighlights = array of THighlight;

  THlStopFn = function: Boolean of object;
  THlDoubles = array of Double;
  THlBools = array of Boolean;

const
  HL_MIN_SEC = 10;
  HL_MAX_SEC = 180;
  HL_MAX_COUNT = 20;

{ "3x45" → 3 clip, 45 giây; sai → False }
function ParseHlSpec(const V: string; out Count: Integer; out Sec: Integer): Boolean;
{ tìm tối đa Count đoạn dài ClipSec, xếp theo thời gian; video ngắn hơn ClipSec → 1 đoạn cả video }
function FindHighlights(const Video: string; Count: Integer; ClipSec: Double; out Items: THighlights; out Err: string;
  ShouldStop: THlStopFn = nil): Boolean;
{ điểm số từng giây đã đo (dùng lại khi đổi số clip / độ dài trong hộp thoại, không phải đo lại) }
function HlMeasure(const Video: string; out Score: THlDoubles; out Loud: THlBools; out Scene: THlBools;
  out Err: string; ShouldStop: THlStopFn = nil): Boolean;
function HlPick(const Score: THlDoubles; const Loud, Scene: THlBools; Count: Integer; ClipSec: Double): THighlights;
function HlReason(const H: THighlight): string;
function HlTime(Sec: Double): string;   // 1:02:03 / 4:05

implementation

uses
  Math, tva_sys, tva_i18n;

function ParseHlSpec(const V: string; out Count: Integer; out Sec: Integer): Boolean;
var
  p: TStringArray;
begin
  p := LowerCase(Trim(V)).Split(['x', '*']);
  Count := 0;
  Sec := 0;
  if Length(p) <> 2 then
    Exit(False);
  Count := StrToIntDef(Trim(p[0]), 0);
  Sec := StrToIntDef(StringReplace(Trim(p[1]), 's', '', []), 0);
  Result := (Count >= 1) and (Count <= HL_MAX_COUNT) and (Sec >= HL_MIN_SEC) and (Sec <= HL_MAX_SEC);
end;

function NumAfter(const Line, Key: string; out V: Double): Boolean;
var
  i, j: Integer;
  t: string;
begin
  Result := False;
  i := Pos(Key, Line);
  if i = 0 then
    Exit;
  i := i + Length(Key);
  j := i;
  while (j <= Length(Line)) and (Line[j] in ['0'..'9', '.', '-', 'e', 'E', '+']) do
    Inc(j);
  t := Copy(Line, i, j - i);
  if (t = '') or (Pos('inf', LowerCase(Copy(Line, i, 4))) > 0) then
    Exit;
  V := StrToFloatDef(t, NaN, DefaultFormatSettings);
  if not IsNan(V) then
    Result := True;
end;

{ chạy ffmpeg đo (không giới hạn thời gian; dừng được qua ShouldStop) – đầu ra metadata=print ra stdout }
function RunMeasure(const Args: array of string; out Output: string; ShouldStop: THlStopFn): Integer;
var
  p: TLineProcess;
  a: TStringList;
  i: Integer;
  ff: string;
  buf: TStringList;
begin
  Output := '';
  Result := -1;
  ff := FindTool('ffmpeg');
  if ff = '' then
    Exit;
  a := TStringList.Create;
  buf := TStringList.Create;
  try
    for i := 0 to High(Args) do
      a.Add(Args[i]);
    p := TLineProcess.Create(ff, a);
    try
      p.OnLine := @buf.Append;
      p.Start;
      while p.Pump do
      begin
        if Assigned(ShouldStop) and ShouldStop() then
        begin
          p.Stop(3000);
          Exit(-2);
        end;
        Sleep(50);
      end;
      Result := p.ExitCode;
    finally
      p.Free;
    end;
    Output := buf.Text;
  finally
    a.Free;
    buf.Free;
  end;
end;

function HlMeasure(const Video: string; out Score: THlDoubles; out Loud: THlBools; out Scene: THlBools;
  out Err: string; ShouldStop: THlStopFn): Boolean;
var
  o, ln: string;
  sl: TStringList;
  rms, base: THlDoubles;
  sorted: array of Double;
  t, v, med, p90, spread, prev, rise: Double;
  i, j, n, sec, code: Integer;
  hasA: Boolean;
begin
  Result := False;
  Err := '';
  Score := nil;
  Loud := nil;
  Scene := nil;
  rms := nil;
  if not FileExists(Video) then
  begin
    Err := _('Không tìm thấy file: ') + Video;
    Exit;
  end;
  if FindTool('ffmpeg') = '' then
  begin
    Err := _('Chưa có ffmpeg – vào Cài đặt › Công cụ & cập nhật để cài.');
    Exit;
  end;
  sl := TStringList.Create;
  try
    // 1. độ ồn mỗi giây
    code := RunMeasure(['-hide_banner', '-nostdin', '-nostats', '-loglevel', 'error', '-i', Video, '-vn', '-af',
      'aresample=8000,asetnsamples=n=8000:p=0,astats=metadata=1:reset=1,' +
      'ametadata=mode=print:key=lavfi.astats.Overall.RMS_level:file=-', '-f', 'null', '-'], o, ShouldStop);
    if code = -2 then
    begin
      Err := _('Đã dừng.');
      Exit;
    end;
    hasA := (code = 0) and (Pos('RMS_level', o) > 0);
    sec := -1;
    if hasA then
    begin
      sl.Text := o;
      for ln in sl do
        if NumAfter(ln, 'pts_time:', t) then
          sec := Trunc(t + 0.001)
        else if (sec >= 0) and (Pos('RMS_level=', ln) > 0) then
        begin
          if not NumAfter(ln, 'RMS_level=', v) then
            v := -90;   // -inf = im lặng
          if sec >= Length(rms) then
          begin
            n := Length(rms);
            SetLength(rms, sec + 1);
            for j := n to sec do
              rms[j] := -90;
          end;
          rms[sec] := Max(-90, v);
        end;
    end;
    // 2. chuyển cảnh trên khung chính
    code := RunMeasure(['-hide_banner', '-nostdin', '-nostats', '-loglevel', 'error', '-skip_frame', 'nokey', '-i', Video,
      '-an', '-vf', 'scale=160:-2,select=''gt(scene,0.3)'',metadata=print:key=lavfi.scene_score:file=-', '-f', 'null', '-'],
      o, ShouldStop);
    if code = -2 then
    begin
      Err := _('Đã dừng.');
      Exit;
    end;
    n := Length(rms);
    sl.Text := o;
    for ln in sl do
      if NumAfter(ln, 'pts_time:', t) then
      begin
        sec := Trunc(t + 0.001);
        if sec >= n then
        begin
          if hasA then
            Continue;
          n := sec + 1;
        end;
        if sec >= Length(Scene) then
          SetLength(Scene, Max(n, sec + 1));
        Scene[sec] := True;
      end;
    if not hasA then
    begin
      // không có tiếng: chỉ dựa vào chuyển cảnh – cần biết thời lượng
      if RunCapture(FindTool('ffprobe'), ['-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', Video], o, 30000) = 0 then
        n := Max(n, Trunc(StrToFloatDef(Trim(o), 0, DefaultFormatSettings)));
      SetLength(rms, n);
      for i := 0 to n - 1 do
        rms[i] := -90;
    end;
    if n = 0 then
    begin
      Err := _('Không đọc được âm thanh / hình của video.');
      Exit;
    end;
    SetLength(Scene, n);
    // 3. điểm từng giây: to hơn mức thường (trung vị) của video + bùng lên so với 10 giây trước + chuyển cảnh
    SetLength(sorted, n);
    for i := 0 to n - 1 do
      sorted[i] := rms[i];
    // sắp xếp chèn đơn giản theo nhóm – n tối đa vài chục nghìn: dùng sắp xếp nhanh của Math? tự viết shell sort
    j := n div 2;
    while j > 0 do
    begin
      for i := j to n - 1 do
      begin
        v := sorted[i];
        sec := i;
        while (sec >= j) and (sorted[sec - j] > v) do
        begin
          sorted[sec] := sorted[sec - j];
          Dec(sec, j);
        end;
        sorted[sec] := v;
      end;
      j := j div 2;
    end;
    med := sorted[n div 2];
    p90 := sorted[Min(n - 1, Trunc(n * 0.9))];
    spread := Max(3, p90 - med);
    SetLength(Score, n);
    SetLength(Loud, n);
    SetLength(base, n);
    prev := med;
    for i := 0 to n - 1 do
    begin
      // mức nền: trung bình trượt 10 giây trước
      if i > 0 then
        prev := prev + (rms[i - 1] - prev) / 10;
      base[i] := prev;
      rise := Max(0, rms[i] - base[i]) / spread;
      v := (rms[i] - med) / spread;
      if rms[i] <= -60 then
        v := -2;   // im lặng hẳn – không chọn
      Score[i] := v + 0.7 * Min(rise, 3) + IfThen(Scene[i], 0.6, 0);
      Loud[i] := hasA and (rms[i] > med + Max(6, spread * 0.8));
    end;
    Result := True;
  finally
    sl.Free;
  end;
end;

function HlPick(const Score: THlDoubles; const Loud, Scene: THlBools; Count: Integer; ClipSec: Double): THighlights;
var
  n, L, i, k, best, j: Integer;
  pre: array of Double;
  used: array of Boolean;
  bestV, v, lo, hi, cw, cs: Double;
  h: THighlight;
  wins: array of Double;
begin
  Result := nil;
  n := Length(Score);
  if n = 0 then
    Exit;
  L := Max(1, Round(ClipSec));
  if n <= L then
  begin
    h := Default(THighlight);
    h.Start := 0;
    h.Len := n;
    h.Score := 100;
    for i := 0 to n - 1 do
    begin
      h.Loud := h.Loud or Loud[i];
      if Scene[i] then
        Inc(h.Scenes);
    end;
    Exit([h]);
  end;
  SetLength(pre, n + 1);
  pre[0] := 0;
  for i := 0 to n - 1 do
    pre[i + 1] := pre[i] + Score[i];
  SetLength(wins, n - L + 1);
  lo := MaxDouble;
  hi := -MaxDouble;
  for i := 0 to n - L do
  begin
    wins[i] := (pre[i + L] - pre[i]) / L;
    lo := Min(lo, wins[i]);
    hi := Max(hi, wins[i]);
  end;
  SetLength(used, n);
  for k := 1 to Min(Count, HL_MAX_COUNT) do
  begin
    best := -1;
    bestV := -MaxDouble;
    for i := 0 to n - L do
      if not used[i] and not used[i + L - 1] and (wins[i] > bestV) then
      begin
        bestV := wins[i];
        best := i;
      end;
    if best < 0 then
      Break;
    // đặt khoảnh khắc nổi bật (trọng tâm phần điểm cao trong cửa sổ) ở ~60% clip: có đoạn dẫn trước, kết thúc gọn
    cw := 0;
    cs := 0;
    for i := best to best + L - 1 do
      if Score[i] > 0 then
      begin
        cw := cw + Score[i];
        cs := cs + Score[i] * i;
      end;
    j := best;
    if cw > 0 then
      j := EnsureRange(Round(cs / cw - 0.6 * L), 0, n - L);
    if used[j] or used[j + L - 1] then
      j := best;
    h := Default(THighlight);
    h.Start := j;
    h.Len := L;
    if hi - lo > 1e-6 then
      h.Score := EnsureRange(Round((bestV - lo) / (hi - lo) * 100), 0, 100)
    else
      h.Score := 50;
    for i := j to Min(n, j + L) - 1 do
    begin
      h.Loud := h.Loud or Loud[i];
      if Scene[i] then
        Inc(h.Scenes);
    end;
    Insert(h, Result, Length(Result));
    for i := Max(0, j - L + 1) to Min(n - 1, j + L - 1) do
      used[i] := True;
    v := bestV;
    if v <= lo then
      Break;
  end;
  // xếp theo thời gian (clip 1 = sớm nhất)
  for i := 1 to High(Result) do
  begin
    h := Result[i];
    j := i - 1;
    while (j >= 0) and (Result[j].Start > h.Start) do
    begin
      Result[j + 1] := Result[j];
      Dec(j);
    end;
    Result[j + 1] := h;
  end;
end;

function FindHighlights(const Video: string; Count: Integer; ClipSec: Double; out Items: THighlights; out Err: string;
  ShouldStop: THlStopFn): Boolean;
var
  sc: THlDoubles;
  ld, sn: THlBools;
begin
  Items := nil;
  Result := HlMeasure(Video, sc, ld, sn, Err, ShouldStop);
  if Result then
  begin
    Items := HlPick(sc, ld, sn, Count, ClipSec);
    if Length(Items) = 0 then
    begin
      Err := _('Không tìm thấy đoạn nổi bật.');
      Result := False;
    end;
  end;
end;

function HlTime(Sec: Double): string;
var
  t: Integer;
begin
  t := Round(Sec);
  if t >= 3600 then
    Result := Format('%d:%.2d:%.2d', [t div 3600, t div 60 mod 60, t mod 60])
  else
    Result := Format('%d:%.2d', [t div 60, t mod 60]);
end;

function HlReason(const H: THighlight): string;
begin
  Result := '';
  if H.Loud then
    Result := _('tiếng to / reo hò');
  if H.Scenes > 0 then
  begin
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + Format(_('%d lần chuyển cảnh'), [H.Scenes]);
  end;
  if Result = '' then
    Result := _('tiếng đều, ít thay đổi');
end;

end.
