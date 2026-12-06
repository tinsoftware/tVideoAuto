{ tVideoAuto – bộ xử lý video (ffmpeg): chuyển thành âm thanh, cắt khung (crop), đổi độ phân giải (scale up / down),
  xoay, lật ngang / dọc, tua nhanh / chậm, cắt đoạn (trim), tắt tiếng, cắt thành nhiều phần (splitter), nối nhiều file (joiner).

  Các bước ghép thành một "chuỗi xử lý" dạng chữ ngắn gọn, dùng chung cho giao diện, quy tắc tự động và dòng lệnh:
      crop=9:16;scale=1080;speed=2;flip=h
  Các bước hình / tiếng (trim, crop, scale, rotate, flip, speed, mute, audio) gộp vào MỘT lần chạy ffmpeg (nén lại một lần,
  không giảm chất lượng nhiều lần); không có bước đổi hình thì giữ nguyên luồng (-c copy, rất nhanh).
  split chạy sau cùng (-c copy), join chạy trước tiên (nhiều file đầu vào → 1 file). Không phụ thuộc LCL. }
unit tva_proc;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

type
  TStepKind = (skTrim, skCrop, skScale, skRotate, skFlip, skSpeed, skMute, skAudio, skSplit, skJoin, skQuality);

  TProcStep = record
    Kind: TStepKind;
    Value: string;
  end;
  TProcSteps = array of TProcStep;

  TProcProgress = procedure(Pct: Double; const Msg: string) of object;
  TProcStopFn = function: Boolean of object;

const
  STEP_KEYS: array[TStepKind] of string = ('trim', 'crop', 'scale', 'rotate', 'flip', 'speed', 'mute', 'audio', 'split',
    'join', 'quality');

{ "crop=9:16; scale=1080" → các bước; sai cú pháp → False + Err (tiếng Việt / Anh theo ngôn ngữ) }
function ParseSpec(const Spec: string; out Steps: TProcSteps; out Err: string): Boolean;
function StepsToSpec(const Steps: TProcSteps): string;
function NormalizeSpec(const Spec: string): string;
function StepKindTitle(K: TStepKind): string;       // "Cắt khung hình (crop)"
function StepTitle(const S: TProcStep): string;     // "Khung 9:16", "Tua nhanh ×2"
function SpecSummary(const Spec: string): string;   // "Khung 9:16 → 1080p → Tua nhanh ×2"
function StepChoices(K: TStepKind): TStringArray;   // giá trị gợi ý cho ô chọn
function StepDefault(K: TStepKind): string;
function StepNeedsValue(K: TStepKind): Boolean;
function SpecHasJoin(const Spec: string): Boolean;
function SpecTag(const Steps: TProcSteps): string;  // đuôi tên file ngắn: "9x16 1080p 2x"
function SpecOutExt(const Steps: TProcSteps; const SrcExt: string): string;

{ xử lý một file: kết quả DstNoExt + đuôi (.mp4 / .mp3…); có bước split → nhiều file "… - phần N" }
function ProcessOne(const Src: string; const Steps: TProcSteps; const DstNoExt: string; Outs: TStrings;
  OnProg: TProcProgress; ShouldStop: TProcStopFn; out Err: string): Boolean;
{ nối nhiều file thành Dst: cùng định dạng → nối thẳng (-c copy); khác → chuẩn hóa từng file theo file đầu rồi nối }
function JoinFiles(Inputs: TStrings; const Dst: string; OnProg: TProcProgress; ShouldStop: TProcStopFn; out Err: string): Boolean;
{ "1:02:03.5" / "75" / "1:15" → giây; sai → -1 }
function ParseTime(const S: string): Double;

implementation

uses
  StrUtils, Math, tva_sys, tva_ffmpeg, tva_i18n;

const
  FS: TFormatSettings = (CurrencyFormat: 1; NegCurrFormat: 5; ThousandSeparator: ','; DecimalSeparator: '.';
    CurrencyDecimals: 2; DateSeparator: '-'; TimeSeparator: ':'; ListSeparator: ','; CurrencyString: '$';
    ShortDateFormat: 'yyyy-mm-dd'; LongDateFormat: 'yyyy-mm-dd'; TimeAMString: 'AM'; TimePMString: 'PM';
    ShortTimeFormat: 'hh:nn'; LongTimeFormat: 'hh:nn:ss';
    ShortMonthNames: ('1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11', '12');
    LongMonthNames: ('1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11', '12');
    ShortDayNames: ('1', '2', '3', '4', '5', '6', '7'); LongDayNames: ('1', '2', '3', '4', '5', '6', '7');
    TwoDigitYearCenturyWindow: 50);

function FNum(V: Double): string;
begin
  Result := FormatFloat('0.###', V, FS);
end;

function ParseTime(const S: string): Double;
var
  p: TStringArray;
  i: Integer;
  v: Double;
begin
  Result := -1;
  if Trim(S) = '' then
    Exit;
  p := Trim(S).Split([':']);
  if Length(p) > 3 then
    Exit;
  Result := 0;
  for i := 0 to High(p) do
  begin
    v := StrToFloatDef(Trim(StringReplace(p[i], ',', '.', [])), -1, FS);
    if v < 0 then
      Exit(-1);
    Result := Result * 60 + v;
  end;
end;

function KindByKey(const K: string; out Kind: TStepKind): Boolean;
var
  s: TStepKind;
begin
  for s := Low(TStepKind) to High(TStepKind) do
    if SameText(STEP_KEYS[s], K) then
    begin
      Kind := s;
      Exit(True);
    end;
  // tên khác người dùng hay gõ
  Result := True;
  case LowerCase(K) of
    'hflip': begin Kind := skFlip; end;
    'vflip': begin Kind := skFlip; end;
    'cut': Kind := skTrim;
    'resize': Kind := skScale;
    'tempo': Kind := skSpeed;
    'mp3', 'extract-audio': Kind := skAudio;
  else
    Result := False;
  end;
end;

function StepNeedsValue(K: TStepKind): Boolean;
begin
  Result := not (K in [skMute, skJoin]);
end;

function StepDefault(K: TStepKind): string;
begin
  case K of
    skTrim: Result := '0:00-1:00';
    skCrop: Result := '9:16';
    skScale: Result := '1080';
    skRotate: Result := '90';
    skFlip: Result := 'h';
    skSpeed: Result := '2';
    skAudio: Result := 'mp3';
    skSplit: Result := '10';
    skQuality: Result := 'normal';
  else
    Result := '';
  end;
end;

function StepChoices(K: TStepKind): TStringArray;
begin
  case K of
    skTrim: Result := ['0:00-1:00', '0:30-', '-5:00'];
    skCrop: Result := ['9:16', '16:9', '1:1', '4:5', '4:3', '3:4', '21:9'];
    skScale: Result := ['480', '720', '1080', '1440', '2160'];
    skRotate: Result := ['90', '180', '270'];
    skFlip: Result := ['h', 'v', 'hv'];
    skSpeed: Result := ['0.25', '0.5', '0.75', '1.25', '1.5', '2', '3', '4'];
    skAudio: Result := ['mp3', 'm4a', 'wav'];
    skSplit: Result := ['5', '10', '15', '30', '60', '2x', '3x', '4x'];
    skQuality: Result := ['fast', 'normal', 'high'];
  else
    Result := [];
  end;
end;

{ kiểm tra & chuẩn hóa giá trị một bước; '' = sai }
function CheckValue(K: TStepKind; const V: string): string;
var
  v1: string;
  a, b: Double;
  p: TStringArray;
  n: Integer;
begin
  Result := '';
  v1 := LowerCase(Trim(V));
  case K of
    skTrim:
      begin
        if Pos('-', v1) = 0 then
          Exit;
        p := v1.Split(['-']);
        if Length(p) <> 2 then
          Exit;
        a := IfThen(Trim(p[0]) = '', 0, ParseTime(p[0]));
        b := IfThen(Trim(p[1]) = '', 0, ParseTime(p[1]));
        if (a < 0) or (b < 0) or ((Trim(p[1]) <> '') and (b <= a)) or ((a = 0) and (Trim(p[1]) = '')) then
          Exit;
        Result := Trim(p[0]) + '-' + Trim(p[1]);
      end;
    skCrop:
      begin
        // tỉ lệ a:b hoặc vùng tự chọn WxH+X+Y (điểm ảnh)
        p := v1.Split([':']);
        if (Length(p) = 2) and (StrToIntDef(p[0], 0) > 0) and (StrToIntDef(p[1], 0) > 0) then
          Exit(IntToStr(StrToInt(p[0])) + ':' + IntToStr(StrToInt(p[1])));
        p := StringReplace(StringReplace(v1, 'x', '+', []), '*', '+', []).Split(['+']);
        if (Length(p) = 4) and (StrToIntDef(p[0], 0) > 0) and (StrToIntDef(p[1], 0) > 0) and (StrToIntDef(p[2], -1) >= 0) and
          (StrToIntDef(p[3], -1) >= 0) then
          Result := Format('%dx%d+%d+%d', [StrToInt(p[0]), StrToInt(p[1]), StrToInt(p[2]), StrToInt(p[3])]);
      end;
    skScale:
      begin
        v1 := StringReplace(v1, 'p', '', []);
        if v1 = '4k' then v1 := '2160';
        if v1 = '2k' then v1 := '1440';
        n := StrToIntDef(v1, 0);
        if (n >= 144) and (n <= 4320) then
          Result := IntToStr(n);
      end;
    skRotate:
      if (v1 = '90') or (v1 = '180') or (v1 = '270') then
        Result := v1
      else if (v1 = '-90') or (v1 = 'left') or (v1 = 'ccw') or (v1 = 'trai') then
        Result := '270'
      else if (v1 = 'right') or (v1 = 'cw') or (v1 = 'phai') then
        Result := '90';
    skFlip:
      if (v1 = 'h') or (v1 = 'v') or (v1 = 'hv') then
        Result := v1
      else if v1 = 'vh' then
        Result := 'hv';
    skSpeed:
      begin
        a := StrToFloatDef(StringReplace(StringReplace(v1, 'x', '', []), ',', '.', []), 0, FS);
        if (a >= 0.25) and (a <= 4) and (Abs(a - 1) > 0.001) then
          Result := FNum(a);
      end;
    skAudio:
      if (v1 = 'mp3') or (v1 = 'm4a') or (v1 = 'wav') then
        Result := v1
      else if v1 = '' then
        Result := 'mp3';
    skSplit:
      begin
        if (v1 <> '') and (v1[Length(v1)] = 'x') then
        begin
          n := StrToIntDef(Copy(v1, 1, Length(v1) - 1), 0);
          if (n >= 2) and (n <= 100) then
            Result := IntToStr(n) + 'x';
        end
        else
        begin
          n := StrToIntDef(StringReplace(v1, 'm', '', []), 0);
          if (n >= 1) and (n <= 600) then
            Result := IntToStr(n);
        end;
      end;
    skQuality:
      if (v1 = 'fast') or (v1 = 'normal') or (v1 = 'high') then
        Result := v1;
    skMute, skJoin:
      Result := '-';
  end;
end;

function ParseSpec(const Spec: string; out Steps: TProcSteps; out Err: string): Boolean;
var
  parts: TStringArray;
  p, k, v, c: string;
  kind: TStepKind;
  n: Integer;
begin
  Steps := nil;
  Err := '';
  parts := StringReplace(Spec, #10, ';', [rfReplaceAll]).Split([';', '|']);
  for p in parts do
  begin
    if Trim(p) = '' then
      Continue;
    n := Pos('=', p);
    if n > 0 then
    begin
      k := Trim(Copy(p, 1, n - 1));
      v := Trim(Copy(p, n + 1, MaxInt));
    end
    else
    begin
      k := Trim(p);
      v := '';
    end;
    if not KindByKey(k, kind) then
    begin
      Err := Format(_('Bước xử lý không hợp lệ: "%s"'), [Trim(p)]);
      Exit(False);
    end;
    if SameText(k, 'hflip') then v := 'h';
    if SameText(k, 'vflip') then v := 'v';
    if SameText(k, 'mp3') then v := 'mp3';
    if StepNeedsValue(kind) then
    begin
      if (v = '') and (kind <> skAudio) then
        v := StepDefault(kind);
      c := CheckValue(kind, v);
      if c = '' then
      begin
        Err := Format(_('Giá trị không hợp lệ ở bước "%s": %s'), [STEP_KEYS[kind], v]);
        Exit(False);
      end;
    end
    else
      c := '';
    SetLength(Steps, Length(Steps) + 1);
    Steps[High(Steps)].Kind := kind;
    Steps[High(Steps)].Value := c;
  end;
  Result := True;
end;

function StepsToSpec(const Steps: TProcSteps): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to High(Steps) do
  begin
    if Result <> '' then
      Result := Result + ';';
    Result := Result + STEP_KEYS[Steps[i].Kind];
    if StepNeedsValue(Steps[i].Kind) then
      Result := Result + '=' + Steps[i].Value;
  end;
end;

function NormalizeSpec(const Spec: string): string;
var
  st: TProcSteps;
  e: string;
begin
  if ParseSpec(Spec, st, e) then
    Result := StepsToSpec(st)
  else
    Result := Trim(Spec);
end;

function StepKindTitle(K: TStepKind): string;
begin
  case K of
    skTrim: Result := _('Cắt đoạn (từ – đến)');
    skCrop: Result := _('Cắt khung hình (crop)');
    skScale: Result := _('Đổi độ phân giải (scale)');
    skRotate: Result := _('Xoay hình');
    skFlip: Result := _('Lật hình (ngang / dọc)');
    skSpeed: Result := _('Tốc độ (tua nhanh / chậm)');
    skMute: Result := _('Tắt tiếng');
    skAudio: Result := _('Chuyển thành âm thanh');
    skSplit: Result := _('Chia thành nhiều phần (splitter)');
    skJoin: Result := _('Nối các file (joiner)');
    skQuality: Result := _('Chất lượng nén');
  end;
end;

function StepTitle(const S: TProcStep): string;
var
  v: string;
begin
  v := S.Value;
  case S.Kind of
    skTrim: Result := Format(_('Cắt đoạn %s'), [StringReplace(v, '-', ' – ', [])]);
    skCrop: Result := IfThen(Pos('+', v) > 0, Format(_('Khung %s'), [v]), Format(_('Khung %s'), [v]));
    skScale: Result := v + 'p';
    skRotate:
      if v = '90' then Result := _('Xoay phải 90°')
      else if v = '270' then Result := _('Xoay trái 90°')
      else Result := _('Xoay 180°');
    skFlip:
      if v = 'h' then Result := _('Lật ngang')
      else if v = 'v' then Result := _('Lật dọc')
      else Result := _('Lật ngang + dọc');
    skSpeed:
      if StrToFloatDef(v, 1, FS) > 1 then
        Result := Format(_('Tua nhanh ×%s'), [v])
      else
        Result := Format(_('Chậm ×%s'), [v]);
    skMute: Result := _('Tắt tiếng');
    skAudio: Result := UpperCase(v);
    skSplit:
      if (v <> '') and (v[Length(v)] = 'x') then
        Result := Format(_('Chia %s phần'), [Copy(v, 1, Length(v) - 1)])
      else
        Result := Format(_('Mỗi phần %s phút'), [v]);
    skJoin: Result := _('Nối file');
    skQuality:
      if v = 'fast' then Result := _('Nén nhanh')
      else if v = 'high' then Result := _('Nén đẹp')
      else Result := _('Nén cân bằng');
  end;
end;

function SpecSummary(const Spec: string): string;
var
  st: TProcSteps;
  e: string;
  i: Integer;
begin
  Result := '';
  if Trim(Spec) = '' then
    Exit;
  if not ParseSpec(Spec, st, e) then
    Exit(e);
  for i := 0 to High(st) do
  begin
    if Result <> '' then
      Result := Result + ' → ';
    Result := Result + StepTitle(st[i]);
  end;
end;

function SpecHasJoin(const Spec: string): Boolean;
var
  st: TProcSteps;
  e: string;
  i: Integer;
begin
  Result := False;
  if ParseSpec(Spec, st, e) then
    for i := 0 to High(st) do
      if st[i].Kind = skJoin then
        Exit(True);
end;

function SpecTag(const Steps: TProcSteps): string;
var
  i: Integer;
  t: string;
begin
  Result := '';
  for i := 0 to High(Steps) do
  begin
    case Steps[i].Kind of
      skTrim: t := 'trim';
      skCrop: t := StringReplace(StringReplace(Steps[i].Value, ':', 'x', []), '+', '_', [rfReplaceAll]);
      skScale: t := Steps[i].Value + 'p';
      skRotate: t := 'r' + Steps[i].Value;
      skFlip: t := 'flip' + UpperCase(Steps[i].Value);
      skSpeed: t := Steps[i].Value + 'x';
      skMute: t := 'mute';
      skJoin: t := 'join';
    else
      t := '';
    end;
    if t <> '' then
      Result := Trim(Result + ' ' + t);
  end;
end;

function SpecOutExt(const Steps: TProcSteps; const SrcExt: string): string;
var
  i: Integer;
begin
  for i := 0 to High(Steps) do
    if Steps[i].Kind = skAudio then
      Exit('.' + Steps[i].Value);
  Result := '.mp4';
  // file chỉ có tiếng (mp3 / m4a…) không có bước hình → giữ đuôi gốc
  if (LowerCase(SrcExt) = '.mp3') or (LowerCase(SrcExt) = '.m4a') or (LowerCase(SrcExt) = '.wav') or
    (LowerCase(SrcExt) = '.aac') or (LowerCase(SrcExt) = '.opus') then
    Result := LowerCase(SrcExt);
end;

{ ───────── chạy ffmpeg có tiến độ ───────── }

type
  TFFRun = class
    Expected: Double;      // thời lượng đầu ra dự kiến (giây)
    OnProg: TProcProgress;
    Msg: string;
    Tail: TStringList;
    constructor Create;
    destructor Destroy; override;
    procedure Line(const S: string);
  end;

constructor TFFRun.Create;
begin
  Tail := TStringList.Create;
end;

destructor TFFRun.Destroy;
begin
  Tail.Free;
  inherited Destroy;
end;

procedure TFFRun.Line(const S: string);
var
  v: Double;
begin
  // -progress pipe:1 → out_time_us=12345678 (bản cũ ghi out_time_ms nhưng vẫn là micro giây)
  if (Copy(S, 1, 12) = 'out_time_us=') or (Copy(S, 1, 12) = 'out_time_ms=') then
  begin
    v := StrToFloatDef(Copy(S, 13, 30), -1, FS);
    if (v >= 0) and (Expected > 0) and Assigned(OnProg) then
      OnProg(Min(99.9, v / 1e6 / Expected * 100), Msg);
  end
  else if (Pos('=', S) = 0) and (Trim(S) <> '') then
  begin
    Tail.Add(Trim(S));
    while Tail.Count > 4 do
      Tail.Delete(0);
  end;
end;

function RunFF(Args: TStrings; Expected: Double; const Msg: string; OnProg: TProcProgress; ShouldStop: TProcStopFn;
  out Err: string): Boolean;
var
  p: TLineProcess;
  r: TFFRun;
  ff: string;
begin
  Err := '';
  ff := FindTool('ffmpeg');
  if ff = '' then
  begin
    Err := _('Chưa có ffmpeg – vào Cài đặt › Công cụ tải để cài.');
    Exit(False);
  end;
  r := TFFRun.Create;
  r.Expected := Expected;
  r.OnProg := OnProg;
  r.Msg := Msg;
  Args.Insert(0, '-y');
  Args.Insert(1, '-hide_banner');
  Args.Insert(2, '-nostdin');
  Args.Insert(3, '-loglevel');
  Args.Insert(4, 'error');
  Args.Insert(5, '-nostats');
  Args.Insert(6, '-progress');
  Args.Insert(7, 'pipe:1');
  p := TLineProcess.Create(ff, Args);
  try
    p.OnLine := @r.Line;
    p.Start;
    while p.Pump do
    begin
      if Assigned(ShouldStop) and ShouldStop() then
      begin
        p.Stop(3000);
        Err := _('Đã dừng.');
        Exit(False);
      end;
      Sleep(150);
    end;
    Result := p.ExitCode = 0;
    if not Result then
    begin
      Err := Trim(StringReplace(r.Tail.Text, LineEnding, ' ', [rfReplaceAll]));
      if Err = '' then
        Err := 'ffmpeg ' + IntToStr(p.ExitCode);
    end;
  finally
    p.Free;
    r.Free;
  end;
end;

function Esc(const S: string): string;   // dấu phẩy trong biểu thức filter
begin
  Result := StringReplace(S, ',', '\,', [rfReplaceAll]);
end;

function JoinList(L: TStrings): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to L.Count - 1 do
    Result := Result + IfThen(i > 0, ',', '') + L[i];
end;

function AtempoChain(Speed: Double): string;
begin
  Result := '';
  while Speed > 2.0001 do
  begin
    Result := Result + 'atempo=2,';
    Speed := Speed / 2;
  end;
  while Speed < 0.4999 do
  begin
    Result := Result + 'atempo=0.5,';
    Speed := Speed / 0.5;
  end;
  Result := Result + 'atempo=' + FNum(Speed);
end;

function UniqueOut(const FN: string): string;
var
  i: Integer;
begin
  Result := FN;
  i := 2;
  while FileExists(Result) do
  begin
    Result := ChangeFileExt(FN, '') + Format(' (%d)', [i]) + ExtractFileExt(FN);
    Inc(i);
  end;
end;

function HasStream(const FN, Kind: string): Boolean;
var
  o, probe: string;
begin
  probe := FindTool('ffprobe');
  Result := Kind = 'v';     // không có ffprobe: coi như có hình, không có tiếng riêng
  if probe = '' then
    Exit;
  if RunCapture(probe, ['-v', 'error', '-select_streams', Kind, '-show_entries', 'stream=index', '-of', 'csv=p=0', FN], o,
    30000) = 0 then
    Result := Trim(o) <> '';
end;

{ chữ ký luồng để biết các file có nối thẳng được không: mã hóa, kích thước, tần số lấy mẫu… }
function StreamSig(const FN: string; out W, H: Integer): string;
var
  o, probe: string;
  l: TStringArray;
  s: string;
begin
  Result := '';
  W := 0;
  H := 0;
  probe := FindTool('ffprobe');
  if probe = '' then
    Exit;
  if RunCapture(probe, ['-v', 'error', '-show_entries', 'stream=codec_type,codec_name,width,height,sample_rate,channels',
    '-of', 'csv=p=0', FN], o, 30000) <> 0 then
    Exit;
  for s in Trim(o).Split([#10]) do
  begin
    Result := Result + Trim(s) + '|';
    l := Trim(s).Split([',']);
    if (W = 0) and (Length(l) >= 4) and (l[1] = 'video') then
    begin
      W := StrToIntDef(l[2], 0);
      H := StrToIntDef(l[3], 0);
    end;
  end;
end;

function ProcessOne(const Src: string; const Steps: TProcSteps; const DstNoExt: string; Outs: TStrings;
  OnProg: TProcProgress; ShouldStop: TProcStopFn; out Err: string): Boolean;
var
  i, n, ra, rb: Integer;
  dur, tS, tE, speed, expected, segSec: Double;
  vf: TStringList;
  args: TStringList;
  audio, split, quality, ext, tmp, dst, v, crf, preset: string;
  mute, needV, needEnc, hasA: Boolean;
  p: TStringArray;
  parts: TStringList;
begin
  Err := '';
  Result := False;
  if not FileExists(Src) then
  begin
    Err := _('Không tìm thấy file: ') + Src;
    Exit;
  end;
  tS := 0;
  tE := 0;
  ra := 0;
  rb := 0;
  speed := 1;
  audio := '';
  split := '';
  quality := 'normal';
  mute := False;
  vf := TStringList.Create;
  args := TStringList.Create;
  parts := TStringList.Create;
  try
    for i := 0 to High(Steps) do
    begin
      v := Steps[i].Value;
      case Steps[i].Kind of
        skTrim:
          begin
            p := v.Split(['-']);
            tS := Max(0, IfThen(Trim(p[0]) = '', 0, ParseTime(p[0])));
            tE := IfThen(Trim(p[1]) = '', 0, ParseTime(p[1]));
          end;
        skCrop:
          if Pos('+', v) > 0 then
          begin
            p := StringReplace(v, 'x', '+', []).Split(['+']);
            vf.Add(Format('crop=%s:%s:%s:%s', [p[0], p[1], p[2], p[3]]));
          end
          else
          begin
            p := v.Split([':']);
            ra := StrToInt(p[0]);
            rb := StrToInt(p[1]);
            // lấy vùng lớn nhất đúng tỉ lệ, ở giữa khung; số chẵn cho bộ mã hóa H.264
            vf.Add(Esc(Format('crop=trunc(min(iw,ih*%s/%s)/2)*2:trunc(min(ih,iw*%s/%s)/2)*2', [p[0], p[1], p[1], p[0]])));
          end;
        skScale:
          if ra > 0 then
          begin
            // đã cắt khung theo tỉ lệ → biết chính xác kích thước (9:16 + 1080 → 1080×1920, không lệch do làm tròn)
            n := StrToInt(v);
            if ra <= rb then
              vf.Add(Format('scale=%d:%d:flags=lanczos', [n, Round(n * rb / ra / 2) * 2]))
            else
              vf.Add(Format('scale=%d:%d:flags=lanczos', [Round(n * ra / rb / 2) * 2, n]));
          end
          else
          // số đo cạnh ngắn: video ngang 1080 → 1920×1080, video dọc 1080 → 1080×1920
          vf.Add(Esc(Format('scale=if(gte(iw,ih),-2,%s):if(gte(iw,ih),%s,-2):flags=lanczos', [v, v])));
        skRotate:
        begin
          if v = '90' then vf.Add('transpose=1')
          else if v = '270' then vf.Add('transpose=2')
          else vf.Add('hflip,vflip');
          if v <> '180' then
          begin
            n := ra;   // xoay 90° → tỉ lệ khung đảo chiều
            ra := rb;
            rb := n;
          end;
        end;
        skFlip:
          if v = 'h' then vf.Add('hflip')
          else if v = 'v' then vf.Add('vflip')
          else vf.Add('hflip,vflip');
        skSpeed: speed := speed * StrToFloat(v, FS);
        skMute: mute := True;
        skAudio: audio := v;
        skSplit: split := v;
        skQuality: quality := v;
        skJoin: ;
      end;
    end;
    if mute and (audio <> '') then
    begin
      Err := _('Không thể vừa tắt tiếng vừa chuyển thành âm thanh.');
      Exit;
    end;
    dur := FFDuration(Src);
    if (tE > 0) and (dur > 0) and (tS >= dur) then
    begin
      Err := _('Điểm bắt đầu cắt đoạn nằm sau cuối video.');
      Exit;
    end;
    expected := dur;
    if (tE > 0) and ((dur <= 0) or (tE < dur)) then
      expected := tE;
    if expected > 0 then
      expected := (expected - tS) / speed;
    hasA := HasStream(Src, 'a');
    if (audio <> '') and not hasA then
    begin
      Err := _('Video không có tiếng – không chuyển thành âm thanh được.');
      Exit;
    end;
    case quality of
      'fast': begin preset := 'veryfast'; crf := '23'; end;
      'high': begin preset := 'slow'; crf := '18'; end;
    else
      begin preset := 'faster'; crf := '20'; end;
    end;
    ext := SpecOutExt(Steps, ExtractFileExt(Src));
    if Abs(speed - 1) > 0.001 then
      vf.Add('setpts=PTS/' + FNum(speed));
    needV := (audio = '') and (vf.Count > 0) and HasStream(Src, 'v');
    // độ dài mỗi phần (giây) khi có bước chia phần – tính trên thời lượng đầu ra
    segSec := 0;
    if split <> '' then
      if split[Length(split)] = 'x' then
      begin
        if expected > 0 then
          segSec := expected / StrToInt(Copy(split, 1, Length(split) - 1)) + 0.05;
      end
      else
        segSec := StrToInt(split) * 60;
    // chia N phần đều nhau cần khung hình khóa đúng điểm cắt → nén lại (chia theo phút thì cắt thẳng, lệch vài giây)
    needEnc := needV or (audio <> '') or (Abs(speed - 1) > 0.001) or (tS > 0) or (tE > 0) or mute or
      ((split <> '') and (split[Length(split)] = 'x') and HasStream(Src, 'v'));
    if not needEnc then
      segSec := 0;
    tmp := DstNoExt + '.tva-part' + ext;
    if needEnc then
    begin
      if tS > 0 then
      begin
        args.Add('-ss');
        args.Add(FNum(tS));
      end;
      args.Add('-i');
      args.Add(Src);
      if tE > 0 then
      begin
        args.Add('-t');
        args.Add(FNum(tE - tS));
      end;
      if audio <> '' then
      begin
        args.AddStrings(['-vn', '-map', '0:a:0']);
        if Abs(speed - 1) > 0.001 then
          args.AddStrings(['-af', AtempoChain(speed)]);
        case audio of
          'mp3': args.AddStrings(['-c:a', 'libmp3lame', '-q:a', '2']);
          'm4a': args.AddStrings(['-c:a', 'aac', '-b:a', '192k']);
          'wav': args.AddStrings(['-c:a', 'pcm_s16le']);
        end;
      end
      else
      begin
        args.AddStrings(['-map', '0:v:0?', '-map', '0:a:0?']);
        if needV then
          // nối tay (TStringList.DelimitedText sẽ bọc biểu thức có dấu phẩy trong ngoặc kép → ffmpeg báo lỗi)
          args.AddStrings(['-vf', JoinList(vf), '-c:v', 'libx264', '-preset', preset, '-crf', crf, '-pix_fmt', 'yuv420p'])
        else if (tS > 0) or (tE > 0) or (segSec > 0) then
          // cắt đoạn / chia phần: nén lại để cắt đúng giây (-c copy chỉ cắt được ở khung hình khóa)
          args.AddStrings(['-c:v', 'libx264', '-preset', preset, '-crf', crf, '-pix_fmt', 'yuv420p'])
        else
          args.AddStrings(['-c:v', 'copy']);
        // sẽ chia phần → đặt khung hình khóa đúng điểm cắt để các phần đều nhau
        if (segSec > 0) and (needV or (tS > 0) or (tE > 0) or (segSec > 0)) then
          args.AddStrings(['-force_key_frames', 'expr:gte(t,n_forced*' + FNum(segSec) + ')']);
        if mute or not hasA then
          args.Add('-an')
        else if Abs(speed - 1) > 0.001 then
          args.AddStrings(['-af', AtempoChain(speed), '-c:a', 'aac', '-b:a', '192k'])
        else if needV or (tS > 0) or (tE > 0) then
          args.AddStrings(['-c:a', 'aac', '-b:a', '192k'])
        else
          args.AddStrings(['-c:a', 'copy']);
        if ext = '.mp4' then
          args.AddStrings(['-movflags', '+faststart']);
      end;
      args.Add(tmp);
      if not RunFF(args, expected, _('Đang xử lý…'), OnProg, ShouldStop, Err) then
      begin
        DeleteFile(tmp);
        Exit;
      end;
      if FileSizeOf(tmp) <= 0 then
      begin
        DeleteFile(tmp);
        Err := _('ffmpeg không tạo được file kết quả.');
        Exit;
      end;
    end
    else if split = '' then
    begin
      Err := _('Chuỗi xử lý không có bước nào thay đổi video.');
      Exit;
    end
    else
      tmp := Src;   // chỉ cắt thành nhiều phần: cắt thẳng từ file gốc
    // cắt thành nhiều phần (-c copy)
    if split <> '' then
    begin
      if Assigned(OnProg) then
        OnProg(99.9, _('Chia thành nhiều phần…'));
      dur := FFDuration(tmp);
      if split[Length(split)] = 'x' then
      begin
        n := StrToInt(Copy(split, 1, Length(split) - 1));
        if dur <= 0 then
        begin
          Err := _('Không đọc được thời lượng để chia phần.');
          Exit;
        end;
        Result := FFSplitSec(tmp, dur / n + 0.05, DstNoExt + '.tva-seg', Copy(ExtractFileExt(tmp), 2, 9), parts, Err);
      end
      else
        Result := FFSplitSec(tmp, StrToInt(split) * 60, DstNoExt + '.tva-seg', Copy(ExtractFileExt(tmp), 2, 9), parts, Err);
      if tmp <> Src then
        DeleteFile(tmp);
      if not Result then
        Exit;
      for i := 0 to parts.Count - 1 do
      begin
        dst := UniqueOut(DstNoExt + Format(_(' - phần %d'), [i + 1]) + ExtractFileExt(parts[i]));
        if RenameFile(parts[i], dst) then
          Outs.Add(dst)
        else
          Outs.Add(parts[i]);
      end;
      Exit(True);
    end;
    dst := UniqueOut(DstNoExt + ext);
    Result := RenameFile(tmp, dst);
    if Result then
      Outs.Add(dst)
    else
      Err := _('Không đổi tên được file kết quả: ') + dst;
  finally
    vf.Free;
    args.Free;
    parts.Free;
  end;
end;

function JoinFiles(Inputs: TStrings; const Dst: string; OnProg: TProcProgress; ShouldStop: TProcStopFn; out Err: string): Boolean;
var
  i, w0, h0, w, h: Integer;
  sig0, s, norm, ext: string;
  same, audioOnly: Boolean;
  tmpList: TStringList;
  args: TStringList;
  total, d: Double;
begin
  Err := '';
  Result := False;
  if Inputs.Count < 2 then
  begin
    Err := _('Cần ít nhất 2 file để nối.');
    Exit;
  end;
  sig0 := StreamSig(Inputs[0], w0, h0);
  same := sig0 <> '';
  for i := 1 to Inputs.Count - 1 do
  begin
    s := StreamSig(Inputs[i], w, h);
    if s <> sig0 then
      same := False;
  end;
  audioOnly := (w0 = 0) and (h0 = 0);
  if same then
  begin
    if Assigned(OnProg) then
      OnProg(50, _('Nối các file…'));
    Result := FFConcat(Inputs, Dst, Err);
    if Result then
      Exit;
  end;
  // khác định dạng / kích thước → chuẩn hóa từng file theo file đầu tiên rồi nối
  tmpList := TStringList.Create;
  args := TStringList.Create;
  try
    total := 0;
    for i := 0 to Inputs.Count - 1 do
    begin
      d := FFDuration(Inputs[i]);
      if d > 0 then
        total := total + d;
    end;
    if audioOnly then ext := '.m4a' else ext := '.mp4';
    if (w0 <= 0) or (h0 <= 0) then
    begin
      w0 := 1920;
      h0 := 1080;
    end;
    w0 := w0 div 2 * 2;
    h0 := h0 div 2 * 2;
    for i := 0 to Inputs.Count - 1 do
    begin
      norm := ChangeFileExt(Dst, '') + Format('.tva-join%.3d', [i]) + ext;
      args.Clear;
      args.AddStrings(['-i', Inputs[i]]);
      if audioOnly then
        args.AddStrings(['-vn', '-c:a', 'aac', '-ar', '48000', '-ac', '2', '-b:a', '192k'])
      else
      begin
        if not HasStream(Inputs[i], 'a') then
          // file không có tiếng: thêm tiếng im lặng để nối được với file có tiếng
          args.AddStrings(['-f', 'lavfi', '-i', 'anullsrc=r=48000:cl=stereo', '-shortest']);
        args.AddStrings(['-map', '0:v:0', '-map', IfThen(HasStream(Inputs[i], 'a'), '0:a:0', '1:a:0'),
          '-vf', Format('scale=%d:%d:force_original_aspect_ratio=decrease,pad=%d:%d:(ow-iw)/2:(oh-ih)/2,setsar=1,fps=30',
          [w0, h0, w0, h0]),
          '-c:v', 'libx264', '-preset', 'faster', '-crf', '20', '-pix_fmt', 'yuv420p',
          '-c:a', 'aac', '-ar', '48000', '-ac', '2', '-b:a', '192k', '-movflags', '+faststart']);
      end;
      args.Add(norm);
      d := FFDuration(Inputs[i]);
      if not RunFF(args, d, Format(_('Chuẩn hóa file %d/%d…'), [i + 1, Inputs.Count]), OnProg, ShouldStop, Err) then
        Exit;
      tmpList.Add(norm);
    end;
    if Assigned(OnProg) then
      OnProg(99, _('Nối các file…'));
    Result := FFConcat(tmpList, Dst, Err);
  finally
    for s in tmpList do
      DeleteFile(s);
    tmpList.Free;
    args.Free;
  end;
end;

end.
