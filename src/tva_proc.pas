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
  TStepKind = (skTrim, skCrop, skScale, skRotate, skFlip, skSpeed, skMute, skAudio, skSplit, skJoin, skQuality, skSubs, skHighlight, skBrand);

  TProcStep = record
    Kind: TStepKind;
    Value: string;
  end;
  TProcSteps = array of TProcStep;

  TProcProgress = procedure(Pct: Double; const Msg: string) of object;
  TProcStopFn = function: Boolean of object;

const
  STEP_KEYS: array[TStepKind] of string = ('trim', 'crop', 'scale', 'rotate', 'flip', 'speed', 'mute', 'audio', 'split',
    'join', 'quality', 'subs', 'highlights', 'brand');

{ "crop=9:16; scale=1080" → các bước; sai cú pháp → False + Err (tiếng Việt / Anh theo ngôn ngữ) }
function ParseSpec(const Spec: string; out Steps: TProcSteps; out Err: string): Boolean;
function StepsToSpec(const Steps: TProcSteps): string;
function NormalizeSpec(const Spec: string): string;
function StepKindTitle(K: TStepKind): string;       // "Cắt khung hình (crop)"
function StepTitle(const S: TProcStep): string;     // "Khung 9:16", "Tua nhanh ×2"
function SpecSummary(const Spec: string): string;   // "Khung 9:16 › 1080p › Tua nhanh ×2"
{ crop=9:16@auto: khung dọc tự giữ người nói (tva_reframe) – phần tỉ lệ / có tự canh không }
function CropRatioOf(const V: string): string;
function CropIsAuto(const V: string): Boolean;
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

{ ───────── xem trước kết quả (thẻ Xử lý video) ───────── }
type
  TMediaInfo = record
    Ok: Boolean;
    Err: string;
    HasV, HasA: Boolean;
    W, H: Integer;          // kích thước hiển thị (đã tính xoay theo siêu dữ liệu)
    Fps: Double;
    Dur: Double;            // giây
    Size: Int64;
    VCodec, ACodec: string;
    SampleRate, Channels: Integer;
  end;

  TPlanPart = record
    OutFrom, OutTo: Double;   // vị trí trong file kết quả
    SrcFrom, SrcTo: Double;   // tương ứng trên video gốc
  end;

  TProcPlan = record
    Ok: Boolean;
    Err: string;
    SrcFrom, SrcTo: Double;   // đoạn được giữ trên video gốc
    Speed: Double;
    OutDur: Double;
    OutW, OutH: Integer;      // 0 = không có hình
    HasCrop: Boolean;         // vùng cắt khung vẽ được trên khung gốc
    CropX, CropY, CropW, CropH: Integer;   // toạ độ trên khung gốc
    AudioOnly: string;        // mp3 / m4a / wav – chỉ giữ tiếng
    Mute, OutAudio: Boolean;
    Ext: string;
    Reencode: Boolean;        // nén lại (False = giữ nguyên luồng, -c copy)
    ExactCuts: Boolean;       // chia phần đúng điểm (False = cắt ở khung hình khóa, lệch vài giây)
    Parts: array of TPlanPart;
    Notes: TStringArray;      // diễn giải từng bước
    VF: string;               // chuỗi bộ lọc hình (để lấy khung xem trước)
  end;

{ đọc thông tin file bằng ffprobe }
function ProbeMedia(const FN: string): TMediaInfo;
{ tính kết quả của chuỗi xử lý trên file có thông tin Info – không chạy ffmpeg }
function PlanProcess(const Info: TMediaInfo; const Steps: TProcSteps; const SrcExt: string): TProcPlan;
{ lấy 1 khung hình tại T giây (khung gốc nếu VF = ''), thu vừa MaxW × MaxH → file PNG }
function GrabFrame(const Src: string; T: Double; const VF: string; MaxW, MaxH: Integer; const Dst: string;
  out Err: string): Boolean;
{ phát video từ giây T (Len > 0: chỉ đoạn dài Len giây) bằng trình phát ngoài tua được: ffplay (đi kèm ffmpeg) → mpv → VLC;
  không có → False, Err = lời nhắn (giao diện mở bằng ứng dụng mặc định) }
function PlayAt(const FN: string; T, Len: Double; out Err: string): Boolean;
{ 75.5 → "1:15.500"; 3725 → "1:02:05.000" }
function TimeCode(Sec: Double): string;
{ thời lượng gọn: 75.4 → "1:15"; 3725 → "1:02:05"; dưới 10 giây giữ 1 số lẻ: 4.25 → "0:04.3" }
function ShortDur(Sec: Double): string;
{ số thứ tự khung hình (đếm từ 0) tại T giây }
function FrameAt(T, Fps: Double): Int64;

implementation

uses
  StrUtils, Math, Process, tva_sys, tva_ffmpeg, tva_i18n, tva_subs, tva_highlight, tva_assets, tva_model, tva_reframe;

function CropRatioOf(const V: string): string;
begin
  Result := V;
  if Pos('@', Result) > 0 then
    Result := Copy(Result, 1, Pos('@', Result) - 1);
end;

function CropIsAuto(const V: string): Boolean;
begin
  Result := EndsText('@auto', V);
end;

threadvar
  GRefCmd, GRefCrop: string;   // khung dọc tự canh: lệnh sendcmd (file) + crop@sc đã tính cho lần xử lý đang chạy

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
    skSubs: Result := 'srt';
    skHighlight: Result := '3x45';
    skBrand: Result := 'lino';
  else
    Result := '';
  end;
end;

function StepChoices(K: TStepKind): TStringArray;
begin
  case K of
    skTrim: Result := ['0:00-1:00', '0:30-', '-5:00'];
    skCrop: Result := ['9:16', '9:16@auto', '16:9', '1:1', '4:5', '4:3', '3:4', '21:9'];
    skScale: Result := ['480', '720', '1080', '1440', '2160'];
    skRotate: Result := ['90', '180', '270'];
    skFlip: Result := ['h', 'v', 'hv'];
    skSpeed: Result := ['0.25', '0.5', '0.75', '1.25', '1.5', '2', '3', '4'];
    skAudio: Result := ['mp3', 'm4a', 'wav'];
    skSplit: Result := ['5', '10', '15', '30', '60', '2x', '3x', '4x'];
    skQuality: Result := ['fast', 'normal', 'high'];
    skSubs: Result := ['srt', 'burn', 'karaoke'];
    skHighlight: Result := ['3x45', '1x60', '3x30', '5x60', '10x30'];
    skBrand: Result := ['lino', 'ln', 'l', 'io', 'n'];
  else
    Result := [];
  end;
end;

function BrandFlagsOk(const V: string): Boolean;
var
  c: Char;
begin
  Result := V <> '';
  for c in V do
    if not (c in ['l', 'i', 'n', 'o']) then
      Exit(False);
end;

{ kiểm tra & chuẩn hóa giá trị một bước; '' = sai }
function CheckValue(K: TStepKind; const V: string): string;
var
  v1: string;
  a, b: Double;
  p: TStringArray;
  n, hlSec: Integer;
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
        // tỉ lệ a:b (+ "@auto" = tự giữ người nói giữa khung) hoặc vùng tự chọn WxH+X+Y (điểm ảnh)
        p := CropRatioOf(v1).Split([':']);
        if (Length(p) = 2) and (StrToIntDef(p[0], 0) > 0) and (StrToIntDef(p[1], 0) > 0) then
          Exit(IntToStr(StrToInt(p[0])) + ':' + IntToStr(StrToInt(p[1])) + IfThen(CropIsAuto(v1), '@auto', ''));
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
    skSubs:
      if (v1 = 'srt') or (v1 = 'burn') or (v1 = 'karaoke') then
        Result := v1;
    skHighlight:
      if ParseHlSpec(v1, n, hlSec) then
        Result := IntToStr(n) + 'x' + IntToStr(hlSec);
    skBrand:
      // l = logo · i = mở đầu · n = thanh tên · o = kết thúc (chỉ phần đã thiết lập ở Nhận diện kênh mới được dùng)
      if (v1 <> '') and (Length(v1) <= 4) and BrandFlagsOk(v1) then
        Result := v1;
    skMute, skJoin:
      Result := '-';
  end;
end;

function SpecHasKind(const Steps: TProcSteps; K: TStepKind): Boolean;
var
  i: Integer;
begin
  for i := 0 to High(Steps) do
    if Steps[i].Kind = K then
      Exit(True);
  Result := False;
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
  // clip nổi bật tự chọn đoạn → không dùng chung với Cắt đoạn / Chia phần
  for n := 0 to High(Steps) do
    if Steps[n].Kind = skHighlight then
      for kind in [skTrim, skSplit, skAudio] do
        if SpecHasKind(Steps, kind) then
        begin
          Err := Format(_('Bước "%s" không dùng chung với "%s" (clip nổi bật tự chọn đoạn).'), [STEP_KEYS[kind], 'highlights']);
          Exit(False);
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
    skSubs: Result := _('Phụ đề tự động (nhận dạng giọng nói)');
    skHighlight: Result := _('Cắt clip nổi bật (tự tìm đoạn hay)');
    skBrand: Result := _('Nhận diện kênh (logo, mở đầu / kết thúc, thanh tên)');
  end;
end;

function StepTitle(const S: TProcStep): string;
var
  v: string;
begin
  v := S.Value;
  case S.Kind of
    skTrim: Result := Format(_('Cắt đoạn %s'), [StringReplace(v, '-', ' – ', [])]);
    skCrop: if CropIsAuto(v) then Result := Format(_('Khung %s · tự giữ người nói'), [CropRatioOf(v)])
      else Result := Format(_('Khung %s'), [v]);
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
    skSubs:
      if v = 'burn' then Result := _('Phụ đề in vào hình')
      else if v = 'karaoke' then Result := _('Phụ đề chạy theo từng chữ')
      else Result := _('Phụ đề .srt');
    skHighlight:
      Result := Format(_('%s clip nổi bật × %s giây'), [Copy(v, 1, Pos('x', v) - 1), Copy(v, Pos('x', v) + 1, 9)]);
    skBrand:
      begin
        Result := '';
        if Pos('l', v) > 0 then Result := Result + IfThen(Result <> '', ' + ', '') + _('logo');
        if Pos('i', v) > 0 then Result := Result + IfThen(Result <> '', ' + ', '') + _('mở đầu');
        if Pos('n', v) > 0 then Result := Result + IfThen(Result <> '', ' + ', '') + _('thanh tên');
        if Pos('o', v) > 0 then Result := Result + IfThen(Result <> '', ' + ', '') + _('kết thúc');
        Result := Format(_('Nhận diện kênh: %s'), [Result]);
      end;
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
      Result := Result + ' › ';   // › có trong phông Exo 2 (→ thì không – ô vuông khi tự vẽ)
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
      skCrop: t := StringReplace(StringReplace(CropRatioOf(Steps[i].Value), ':', 'x', []), '+', '_', [rfReplaceAll]);
      skScale: t := Steps[i].Value + 'p';
      skRotate: t := 'r' + Steps[i].Value;
      skFlip: t := 'flip' + UpperCase(Steps[i].Value);
      skSpeed: t := Steps[i].Value + 'x';
      skMute: t := 'mute';
      skJoin: t := 'join';
      skSubs: t := IfThen((Steps[i].Value = 'burn') or (Steps[i].Value = 'karaoke'), 'sub', '');
      skHighlight: t := '';   // tên clip đã có " - clip N"
      skBrand: t := '';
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
    Err := _('Chưa có ffmpeg – vào Cài đặt › Công cụ để cài.');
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

{ bộ lọc hình của một bước crop / scale / rotate / flip – dùng chung cho xử lý thật và khung xem trước.
  Ra, Rb: tỉ lệ khung đã cắt (crop a:b) để đổi độ phân giải ra đúng số chẵn; 0 = chưa cắt theo tỉ lệ }
function FilterPath(const FN: string): string; forward;

procedure AddVideoFilter(const St: TProcStep; VF: TStrings; var Ra, Rb: Integer);
var
  v: string;
  p: TStringArray;
  n: Integer;
begin
  v := St.Value;
  case St.Kind of
    skCrop:
      if Pos('+', v) > 0 then
      begin
        p := StringReplace(v, 'x', '+', []).Split(['+']);
        VF.Add(Format('crop=%s:%s:%s:%s', [p[0], p[1], p[2], p[3]]));
      end
      else
      begin
        p := CropRatioOf(v).Split([':']);
        Ra := StrToInt(p[0]);
        Rb := StrToInt(p[1]);
        if CropIsAuto(v) and (GRefCrop <> '') then
        begin
          // khung đi theo người nói: sendcmd đổi x của crop@sc theo thời gian (ProcessCore đã tính – tva_reframe)
          VF.Add('sendcmd=f=''' + FilterPath(GRefCmd) + '''');
          VF.Add(GRefCrop);
        end
        else
          // lấy vùng lớn nhất đúng tỉ lệ, ở giữa khung; số chẵn cho bộ mã hóa H.264
          VF.Add(Esc(Format('crop=trunc(min(iw,ih*%s/%s)/2)*2:trunc(min(ih,iw*%s/%s)/2)*2', [p[0], p[1], p[1], p[0]])));
      end;
    skScale:
      if Ra > 0 then
      begin
        // đã cắt khung theo tỉ lệ → biết chính xác kích thước (9:16 + 1080 → 1080×1920, không lệch do làm tròn)
        n := StrToInt(v);
        if Ra <= Rb then
          VF.Add(Format('scale=%d:%d:flags=lanczos', [n, Round(n * Rb / Ra / 2) * 2]))
        else
          VF.Add(Format('scale=%d:%d:flags=lanczos', [Round(n * Ra / Rb / 2) * 2, n]));
      end
      else
        // số đo cạnh ngắn: video ngang 1080 → 1920×1080, video dọc 1080 → 1080×1920
        VF.Add(Esc(Format('scale=if(gte(iw,ih),-2,%s):if(gte(iw,ih),%s,-2):flags=lanczos', [v, v])));
    skRotate:
      begin
        if v = '90' then VF.Add('transpose=1')
        else if v = '270' then VF.Add('transpose=2')
        else VF.Add('hflip,vflip');
        if v <> '180' then
        begin
          n := Ra;   // xoay 90° → tỉ lệ khung đảo chiều
          Ra := Rb;
          Rb := n;
        end;
      end;
    skFlip:
      if v = 'h' then VF.Add('hflip')
      else if v = 'v' then VF.Add('vflip')
      else VF.Add('hflip,vflip');
  end;
end;

function ProcessCore(const Src: string; const Steps: TProcSteps; const DstNoExt: string; Outs: TStrings;
  OnProg: TProcProgress; ShouldStop: TProcStopFn; out Err: string): Boolean;
var
  i, n, ra, rb, cw, ch, cx, cy: Integer;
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
  GRefCmd := '';
  GRefCrop := '';
  try
    // khung dọc tự giữ người nói: phân tích chuyển động trên đúng đoạn sẽ xuất (trim có thể đứng sau crop trong chuỗi)
    for i := 0 to High(Steps) do
      if Steps[i].Kind = skTrim then
      begin
        p := Steps[i].Value.Split(['-']);
        tS := Max(0, IfThen(Trim(p[0]) = '', 0, ParseTime(p[0])));
        tE := IfThen(Trim(p[1]) = '', 0, ParseTime(p[1]));
      end;
    for i := 0 to High(Steps) do
      if (Steps[i].Kind = skCrop) and CropIsAuto(Steps[i].Value) then
      begin
        if Assigned(OnProg) then
          OnProg(0, _('Tìm vị trí người nói (giữ giữa khung dọc)…'));
        p := CropRatioOf(Steps[i].Value).Split([':']);
        if ReframePlan(Src, tS, IfThen(tE > tS, tE - tS, 0), StrToInt(p[0]), StrToInt(p[1]), GRefCmd, cw, ch, cx, cy, Err) then
          GRefCrop := Format('crop@sc=%d:%d:%d:%d', [cw, ch, cx, cy])   {noi18n}
        else
          GRefCmd := '';   // không cần / không phân tích được → khung giữa như "9:16"
        Err := '';
        Break;
      end;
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
        skCrop, skScale, skRotate, skFlip:
          AddVideoFilter(Steps[i], vf, ra, rb);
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
    if GRefCmd <> '' then
      DeleteFile(GRefCmd);   // lệnh sendcmd của khung tự canh
    GRefCmd := '';
    GRefCrop := '';
    vf.Free;
    args.Free;
    parts.Free;
  end;
end;

{ đường dẫn file cho bộ lọc ffmpeg (subtitles=…): / thay \, thoát dấu : và nháy đơn }
function FilterPath(const FN: string): string;
begin
  Result := StringReplace(FN, '\', '/', [rfReplaceAll]);
  Result := StringReplace(Result, ':', '\:', [rfReplaceAll]);
  Result := StringReplace(Result, '''', '\''', [rfReplaceAll]);
end;

{ in phụ đề Srt vào hình Video → Dst (nén lại hình, giữ tiếng) }
function BurnSubs(const Video, Srt, Dst: string; OnProg: TProcProgress; ShouldStop: TProcStopFn; out Err: string): Boolean;
var
  args, sl: TStringList;
  tmp: string;
begin
  // chép phụ đề ra tên đơn giản (bộ lọc subtitles khó thoát đường dẫn có ký tự lạ)
  tmp := DataDir + 'burn-' + IntToHex(GetTickCount64 and $FFFFFF, 6) + '.srt';
  args := TStringList.Create;
  sl := TStringList.Create;
  try
    sl.LoadFromFile(Srt);
    sl.SaveToFile(tmp);
    args.AddStrings(['-y', '-i', Video, '-map', '0:v:0', '-map', '0:a:0?', '-vf',
      'subtitles=filename=''' + FilterPath(tmp) + ''':force_style=''Fontsize=16,Outline=2,MarginV=28''',   {noi18n}
      '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '20', '-pix_fmt', 'yuv420p', '-c:a', 'copy', '-movflags', '+faststart', Dst]);
    Result := RunFF(args, FFDuration(Video), _('In phụ đề vào hình…'), OnProg, ShouldStop, Err) and (FileSizeOf(Dst) > 0);
    if not Result then
      DeleteFile(Dst);
  finally
    args.Free;
    sl.Free;
    DeleteFile(tmp);
  end;
end;

{ phụ đề chạy theo từng chữ: nhận dạng từng chữ → .ass karaoke + .srt câu thường (Srt) → in .ass vào hình (libass, phông Chakra Petch) }
function BurnKaraoke(const Video: string; var Srt: string; const Dst: string; OnProg: TProcProgress; ShouldStop: TProcStopFn; out Err: string): Boolean;
var
  words, ass, font, fam, wsrt: string;
  segs: TSubSegs;
  mi: TMediaInfo;
  args: TStringList;
begin
  Result := False;
  wsrt := DataDir + 'kara-' + IntToHex(GetTickCount64 and $FFFFFF, 6) + IntToHex(Random($FFFF), 4) + '.srt';
  ass := ChangeFileExt(wsrt, '.ass');
  words := wsrt;
  args := TStringList.Create;
  try
    if not Transcribe(Video, words, Err, False, True) then
      Exit;
    // whisper tự nhận ra ngôn ngữ (Transcribe đổi tên thành ….vi.srt) → .srt câu thường cũng mang đuôi ngôn ngữ đó
    if (SrtLangOf(Srt) = '') and (SrtLangOf(words) <> '') then
      Srt := ChangeFileExt(Srt, '') + '.' + SrtLangOf(words) + '.srt';
    segs := ParseSrt(words);
    if Length(segs) = 0 then
    begin
      Err := _('Không nhận dạng được lời nói trong video.');
      Exit;
    end;
    WordsToSrt(segs, Srt);   // .srt câu thường cạnh video (chương tự động, tải phụ đề lên YouTube)
    mi := ProbeMedia(Video);
    font := AssetFile(ResFontHeadBold, 'ChakraPetch-Bold.ttf');
    fam := IfThen(font <> '', 'Chakra Petch', 'Sans');
    if not WordsToAss(segs, ass, Max(16, mi.W), Max(16, mi.H), fam) then
    begin
      Err := _('Không tạo được phụ đề.');
      Exit;
    end;
    args.AddStrings(['-y', '-i', Video, '-map', '0:v:0', '-map', '0:a:0?', '-vf',
      'ass=filename=''' + FilterPath(ass) + '''' + IfThen(font <> '', ':fontsdir=''' + FilterPath(ExtractFileDir(font)) + '''', ''),   {noi18n}
      '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '20', '-pix_fmt', 'yuv420p', '-c:a', 'copy', '-movflags', '+faststart', Dst]);
    Result := RunFF(args, FFDuration(Video), _('In phụ đề chạy theo từng chữ…'), OnProg, ShouldStop, Err) and (FileSizeOf(Dst) > 0);
    if not Result then
      DeleteFile(Dst);
  finally
    args.Free;
    DeleteFile(words);
    DeleteFile(wsrt);
    DeleteFile(ass);
  end;
end;

{ bước subs=srt|burn chạy SAU các bước khác (nhận dạng trên kết quả cuối – mốc thời gian khớp sau khi cắt / tua) }
function FFEscText(const T: string): string;   // chữ trong tuỳ chọn bộ lọc (textfile dùng file nên chỉ cần đường dẫn)
begin
  Result := FilterPath(T);
end;

{ Nhận diện kênh (Settings.Brand*): Flags l = logo góc, n = thanh tên vài giây đầu, i / o = ghép video mở đầu / kết thúc
  (đưa về đúng khung, khung hình / giây, tiếng 48 kHz stereo của video chính). Một lần ffmpeg, nén H.264 + AAC. }
function ApplyBrand(const Video, Flags, Dst: string; OnProg: TProcProgress; ShouldStop: TProcStopFn; out Err: string): Boolean;
var
  mi, ii, oi: TMediaInfo;
  args: TStringList;
  fc, logo, intro, outro, nm, font, tf, v, a, corner: string;
  n, li, w, h, mg, lw, k, fs: Integer;
  fps: string;
  total: Double;

  procedure Seg(Idx: Integer; const M: TMediaInfo; const Tag: string);
  begin
    // đoạn mở đầu / kết thúc: vừa khung video chính (giữ tỉ lệ, viền đen), cùng fps; không tiếng → tiếng câm đúng độ dài
    fc := fc + Format('[%d:v]scale=%d:%d:force_original_aspect_ratio=decrease,pad=%d:%d:(ow-iw)/2:(oh-ih)/2,setsar=1,fps=%s,format=yuv420p[%sv];',
      [Idx, w, h, w, h, fps, Tag]);   {noi18n}
    if M.HasA then
      fc := fc + Format('[%d:a]aresample=48000,aformat=sample_fmts=fltp:channel_layouts=stereo[%sa];', [Idx, Tag])   {noi18n}
    else
      fc := fc + Format('anullsrc=r=48000:cl=stereo,atrim=duration=%s,aformat=sample_fmts=fltp:channel_layouts=stereo[%sa];',
        [FloatToStrF(Max(0.1, M.Dur), ffFixed, 8, 3, DotFmt), Tag]);   {noi18n}
  end;

begin
  Result := False;
  mi := ProbeMedia(Video);
  if not (mi.Ok and mi.HasV) then
  begin
    Err := _('Không đọc được video: ') + mi.Err;
    Exit;
  end;
  w := mi.W - mi.W mod 2;
  h := mi.H - mi.H mod 2;
  fps := FloatToStrF(IfThen(mi.Fps > 1, mi.Fps, 30), ffFixed, 8, 3, DotFmt);
  logo := '';
  intro := '';
  outro := '';
  nm := '';
  Store.Lock;
  try
    if (Pos('l', Flags) > 0) and FileExists(Store.Settings.BrandLogo) then logo := Store.Settings.BrandLogo;
    if (Pos('i', Flags) > 0) and FileExists(Store.Settings.BrandIntro) then intro := Store.Settings.BrandIntro;
    if (Pos('o', Flags) > 0) and FileExists(Store.Settings.BrandOutro) then outro := Store.Settings.BrandOutro;
    if Pos('n', Flags) > 0 then nm := Trim(Store.Settings.BrandName);
    corner := IntToStr(Store.Settings.BrandPos);
    lw := Round(w * EnsureRange(Store.Settings.BrandSize, 4, 40) / 100);
    k := Store.Settings.BrandNameSec;
  finally
    Store.Unlock;
  end;
  if (logo = '') and (intro = '') and (outro = '') and (nm = '') then
  begin
    // chưa thiết lập gì (Cài đặt › Nhận diện kênh): giữ nguyên hình – chỉ chép sang vỏ MP4, không nén lại
    Result := RunCapture(FindTool('ffmpeg'), ['-y', '-loglevel', 'error', '-i', Video, '-map', '0', '-c', 'copy',
      '-movflags', '+faststart', Dst], tf, 0) = 0;
    if not Result then
      Err := _('ffmpeg lỗi: ') + Trim(tf);
    Exit;
  end;
  args := TStringList.Create;
  tf := '';
  try
    args.AddStrings(['-y']);
    n := 0;
    if intro <> '' then
    begin
      args.AddStrings(['-i', intro]);
      ii := ProbeMedia(intro);
      Inc(n);
    end;
    args.AddStrings(['-i', Video]);
    li := n;   // vị trí video chính
    Inc(n);
    if outro <> '' then
    begin
      args.AddStrings(['-i', outro]);
      oi := ProbeMedia(outro);
      Inc(n);
    end;
    if logo <> '' then
      args.AddStrings(['-loop', '1', '-i', logo]);
    fc := '';
    v := Format('[%d:v]', [li]);
    mg := Max(8, w * 3 div 100);
    if logo <> '' then
    begin
      // logo góc: bề rộng BrandSize% video, mờ 85%, cách mép 3%
      fc := fc + Format('[%d:v]scale=%d:-1,format=rgba,colorchannelmixer=aa=0.85[lg];', [n, lw]);   {noi18n}
      case corner of
        '1': a := Format('%d:%d', [mg, mg]);
        '2': a := Format('W-w-%d:H-h-%d', [mg, mg]);
        '3': a := Format('%d:H-h-%d', [mg, mg]);
      else
        a := Format('W-w-%d:%d', [mg, mg]);
      end;
      fc := fc + v + '[lg]overlay=' + a + ':shortest=1[ml];';   {noi18n}
      v := '[ml]';
    end;
    if nm <> '' then
    begin
      // thanh tên: chữ trên nền màu nhấn, hiện 0,5 → 0,5 + k giây (mờ dần vào / ra); dọc: góc trên trái, ngang: dưới trái
      tf := DataDir + 'brand-' + IntToHex(GetTickCount64 and $FFFFFF, 6) + IntToHex(Random($FFFF), 4) + '.txt';
      with TStringList.Create do
      try
        Text := nm;
        SaveToFile(tf);
      finally
        Free;
      end;
      font := AssetFile(ResFontHeadBold, 'ChakraPetch-Bold.ttf');
      fs := Max(18, Min(w, h) * 45 div 1000);
      fc := fc + v + 'drawtext=expansion=none:textfile=''' + FFEscText(tf) + '''' +
        IfThen(font <> '', ':fontfile=''' + FilterPath(font) + '''', '') +
        Format(':fontsize=%d:fontcolor=white:box=1:boxcolor=0x1F4E9B@0.88:boxborderw=%d:x=%d:y=%s', [fs, fs div 2, mg,
          IfThen(h > w, IntToStr(h * 9 div 100), 'h-th-' + IntToStr(h * 12 div 100))]) +
        Format(':alpha=''if(lt(t,0.5),0,if(lt(t,0.8),(t-0.5)/0.3,if(lt(t,%d.5),1,if(lt(t,%d.8),(%d.8-t)/0.3,0))))''', [k, k, k]) +   {noi18n}
        '[mn];';
      v := '[mn]';
    end;
    if (intro <> '') or (outro <> '') then
    begin
      fc := fc + v + 'setsar=1,fps=' + fps + ',format=yuv420p[mv];';   {noi18n}
      if mi.HasA then
        fc := fc + Format('[%d:a]aresample=48000,aformat=sample_fmts=fltp:channel_layouts=stereo[ma];', [li])   {noi18n}
      else
        fc := fc + Format('anullsrc=r=48000:cl=stereo,atrim=duration=%s,aformat=sample_fmts=fltp:channel_layouts=stereo[ma];',
          [FloatToStrF(Max(0.1, mi.Dur), ffFixed, 8, 3, DotFmt)]);   {noi18n}
      k := 0;
      a := '';
      if intro <> '' then
      begin
        Seg(0, ii, 'i');
        a := a + '[iv][ia]';
        Inc(k);
      end;
      a := a + '[mv][ma]';
      Inc(k);
      if outro <> '' then
      begin
        Seg(li + 1, oi, 'o');
        a := a + '[ov][oa]';
        Inc(k);
      end;
      fc := fc + a + Format('concat=n=%d:v=1:a=1[vout][aout]', [k]);   {noi18n}
      args.AddStrings(['-filter_complex', fc, '-map', '[vout]', '-map', '[aout]', '-c:a', 'aac', '-b:a', '160k']);
    end
    else
    begin
      SetLength(fc, Length(fc) - 1);   // bỏ ';' cuối
      fc := Copy(fc, 1, Length(fc) - Length(v)) ;   // nhãn ra cuối thành [vout]
      fc := fc + '[vout]';
      args.AddStrings(['-filter_complex', fc, '-map', '[vout]', '-map', Format('%d:a?', [li]), '-c:a', 'copy']);
    end;
    args.AddStrings(['-c:v', 'libx264', '-preset', 'veryfast', '-crf', '20', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', Dst]);
    total := mi.Dur;
    if intro <> '' then total := total + ii.Dur;
    if outro <> '' then total := total + oi.Dur;
    Result := RunFF(args, total, _('Gắn nhận diện kênh…'), OnProg, ShouldStop, Err) and (FileSizeOf(Dst) > 0);
    if not Result then
      DeleteFile(Dst);
  finally
    args.Free;
    if tf <> '' then
      DeleteFile(tf);
  end;
end;

function ProcessSubsCore(const Src: string; const Steps: TProcSteps; const DstNoExt: string; Outs: TStrings;
  OnProg: TProcProgress; ShouldStop: TProcStopFn; out Err: string): Boolean; forward;

{ bước brand=… chạy SAU CÙNG (sau cả phụ đề – mở đầu / kết thúc không làm lệch mốc phụ đề) trên từng file kết quả }
function ProcessSubs(const Src: string; const Steps: TProcSteps; const DstNoExt: string; Outs: TStrings;
  OnProg: TProcProgress; ShouldStop: TProcStopFn; out Err: string): Boolean;
var
  brand, tmp, dst: string;
  rest: TProcSteps;
  i, first: Integer;
begin
  brand := '';
  rest := nil;
  for i := 0 to High(Steps) do
    if Steps[i].Kind = skBrand then
      brand := Steps[i].Value
    else
      Insert(Steps[i], rest, Length(rest));
  if brand = '' then
    Exit(ProcessSubsCore(Src, Steps, DstNoExt, Outs, OnProg, ShouldStop, Err));
  first := Outs.Count;
  if Length(rest) > 0 then
  begin
    if not ProcessSubsCore(Src, rest, DstNoExt, Outs, OnProg, ShouldStop, Err) then
      Exit(False);
  end
  else
    Outs.Add(Src);
  Result := False;
  for i := first to Outs.Count - 1 do
  begin
    if Assigned(ShouldStop) and ShouldStop() then
    begin
      Err := _('Đã dừng.');
      Exit;
    end;
    if not SameText(ExtractFileExt(Outs[i]), '.mp4') and not SameText(ExtractFileExt(Outs[i]), '.mov') and
      not SameText(ExtractFileExt(Outs[i]), '.mkv') and (Outs[i] <> Src) then
      Continue;   // kết quả chỉ có tiếng (audio=mp3…) – không có hình để gắn
    if Outs[i] = Src then
      tmp := UniqueOut(DstNoExt + '.mp4')
    else
      tmp := ChangeFileExt(Outs[i], '') + '.tva-brand.mp4';
    if not ApplyBrand(Outs[i], brand, tmp, OnProg, ShouldStop, Err) then
      Exit;
    if Outs[i] <> Src then
    begin
      DeleteFile(Outs[i]);
      dst := ChangeFileExt(Outs[i], '.mp4');
      if not RenameFile(tmp, dst) then
        dst := tmp;
      Outs[i] := dst;
    end
    else
      Outs[i] := tmp;
  end;
  Result := True;
end;

function ProcessSubsCore(const Src: string; const Steps: TProcSteps; const DstNoExt: string; Outs: TStrings;
  OnProg: TProcProgress; ShouldStop: TProcStopFn; out Err: string): Boolean;
var
  subs, srt, tmp, o, dst: string;
  core: TProcSteps;
  i, first: Integer;
begin
  subs := '';
  core := nil;
  for i := 0 to High(Steps) do
    if Steps[i].Kind = skSubs then
      subs := Steps[i].Value
    else
      Insert(Steps[i], core, Length(core));
  if subs = '' then
    Exit(ProcessCore(Src, Steps, DstNoExt, Outs, OnProg, ShouldStop, Err));
  Result := False;
  if not SubsReady(Err) then
    Exit;
  first := Outs.Count;
  if Length(core) > 0 then
  begin
    if not ProcessCore(Src, core, DstNoExt, Outs, OnProg, ShouldStop, Err) then
      Exit;
  end
  else if subs = 'srt' then
  begin
    // chỉ có bước phụ đề .srt: kết quả là bản đổi vỏ MP4 (-c copy, nhanh) + file .srt cùng tên
    dst := UniqueOut(DstNoExt + '.mp4');
    if RunCapture(FindTool('ffmpeg'), ['-y', '-loglevel', 'error', '-i', Src, '-map', '0', '-c', 'copy', '-movflags',
      '+faststart', dst], o, 0) <> 0 then
    begin
      Err := _('ffmpeg lỗi: ') + Trim(o);
      DeleteFile(dst);
      Exit;
    end;
    Outs.Add(dst);
  end
  else
    Outs.Add(Src);   // chỉ in phụ đề: in thẳng từ file gốc ở bước dưới
  for i := first to Outs.Count - 1 do
  begin
    if Assigned(ShouldStop) and ShouldStop() then
    begin
      Err := _('Đã dừng.');
      Exit;
    end;
    if Assigned(OnProg) then
      OnProg(99.9, _('Nhận dạng giọng nói (whisper.cpp)…'));
    if Outs[i] = Src then
      srt := DstNoExt + '.srt'
    else
      srt := ChangeFileExt(Outs[i], '.srt');
    if subs = 'karaoke' then
    begin
      // tên .srt có đuôi ngôn ngữ như Transcribe (để {chapters} / tải phụ đề nhận đúng ngôn ngữ)
      if (SrtLangOf(srt) = '') and (Store.Settings.SubLang <> '') and (Store.Settings.SubLang <> 'auto') then
        srt := ChangeFileExt(srt, '') + '.' + LowerCase(Store.Settings.SubLang) + '.srt';
    end
    else if not Transcribe(Outs[i], srt, Err) then
      Exit;
    if (subs = 'burn') or (subs = 'karaoke') then
    begin
      if Outs[i] = Src then
        tmp := UniqueOut(DstNoExt + '.mp4')
      else
        tmp := ChangeFileExt(Outs[i], '') + '.tva-sub.mp4';
      if subs = 'karaoke' then
      begin
        if not BurnKaraoke(Outs[i], srt, tmp, OnProg, ShouldStop, Err) then
          Exit;
      end
      else if not BurnSubs(Outs[i], srt, tmp, OnProg, ShouldStop, Err) then
        Exit;
      if Outs[i] <> Src then
      begin
        DeleteFile(Outs[i]);
        dst := ChangeFileExt(Outs[i], '.mp4');
        if not RenameFile(tmp, dst) then
          dst := tmp;
        Outs[i] := dst;
      end
      else
        Outs[i] := tmp;
      // đã in vào hình → .srt vẫn giữ cạnh video (dùng cho {chapters}), đặt theo tên file cuối (giữ đuôi ngôn ngữ .vi.srt)
      tmp := ChangeFileExt(Outs[i], '') + IfThen(SrtLangOf(srt) <> '', '.' + SrtLangOf(srt), '') + '.srt';
      if tmp <> srt then
        RenameFile(srt, tmp);
    end;
  end;
  Result := True;
end;

{ có bước clip nổi bật: tìm đoạn trên file gốc → mỗi đoạn chạy các bước còn lại với "trim=a-b" đặt trước → "… - clip N" }
function ProcessOne(const Src: string; const Steps: TProcSteps; const DstNoExt: string; Outs: TStrings;
  OnProg: TProcProgress; ShouldStop: TProcStopFn; out Err: string): Boolean;
var
  rest, one: TProcSteps;
  hl: THighlights;
  hv: string;
  i, cnt, sec: Integer;
  st: TProcStep;
begin
  hv := '';
  rest := nil;
  for i := 0 to High(Steps) do
    if Steps[i].Kind = skHighlight then
      hv := Steps[i].Value
    else
      Insert(Steps[i], rest, Length(rest));
  if hv = '' then
    Exit(ProcessSubs(Src, Steps, DstNoExt, Outs, OnProg, ShouldStop, Err));
  Result := False;
  if not ParseHlSpec(hv, cnt, sec) then
  begin
    Err := Format(_('Giá trị không hợp lệ ở bước "%s": %s'), ['highlights', hv]);
    Exit;
  end;
  if Assigned(OnProg) then
    OnProg(1, _('Tìm đoạn nổi bật (độ ồn, chuyển cảnh)…'));
  if not FindHighlights(Src, cnt, sec, hl, Err, THlStopFn(ShouldStop)) then
    Exit;
  for i := 0 to High(hl) do
  begin
    st.Kind := skTrim;
    st.Value := FNum(hl[i].Start) + '-' + FNum(hl[i].Start + hl[i].Len);
    one := Copy(rest);
    Insert(st, one, 0);
    if Assigned(OnProg) then
      OnProg(5 + 90 * i / Length(hl), Format(_('Cắt clip nổi bật %d / %d'), [i + 1, Length(hl)]));
    if not ProcessSubs(Src, one, DstNoExt + Format(' - clip %d', [i + 1]), Outs, nil, ShouldStop, Err) then
      Exit;
  end;
  Result := True;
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
    Result := FFConcat(Inputs, Dst, Err, TStopCheck(ShouldStop));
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
      begin
        DeleteFile(norm);   // bản chuẩn hóa dở (dừng / lỗi) chưa vào tmpList – không để sót cạnh file kết quả
        Exit;
      end;
      tmpList.Add(norm);
    end;
    if Assigned(OnProg) then
      OnProg(99, _('Nối các file…'));
    Result := FFConcat(tmpList, Dst, Err, TStopCheck(ShouldStop));
  finally
    for s in tmpList do
      DeleteFile(s);
    tmpList.Free;
    args.Free;
  end;
end;


{ ───────── xem trước kết quả ───────── }

function ShortDur(Sec: Double): string;
var
  n: Int64;
begin
  Sec := Max(0, Sec);
  if Sec < 10 then
    Exit('0:' + FormatFloat('00.0', Sec, FS));
  n := Round(Sec);
  if n >= 3600 then
    Result := Format('%d:%.2d:%.2d', [n div 3600, (n div 60) mod 60, n mod 60])
  else
    Result := Format('%d:%.2d', [n div 60, n mod 60]);
end;

function TimeCode(Sec: Double): string;
var
  ms: Int64;
  h, m: Int64;
  ss: Double;
begin
  ms := Round(Max(0, Sec) * 1000);
  h := ms div 3600000;
  m := (ms div 60000) mod 60;
  ss := (ms mod 60000) / 1000;
  if h > 0 then
    Result := Format('%d:%.2d:%s', [h, m, FormatFloat('00.000', ss, FS)])
  else
    Result := Format('%d:%s', [m, FormatFloat('00.000', ss, FS)]);
end;

function FrameAt(T, Fps: Double): Int64;
begin
  if Fps <= 0 then
    Exit(0);
  Result := Trunc(T * Fps + 0.0001);
end;

function ParseRate(const R: string): Double;
var
  p: TStringArray;
  a, b: Double;
begin
  Result := 0;
  p := R.Split(['/']);
  if Length(p) = 2 then
  begin
    a := StrToFloatDef(p[0], 0, FS);
    b := StrToFloatDef(p[1], 0, FS);
    if b > 0 then
      Result := a / b;
  end
  else
    Result := StrToFloatDef(R, 0, FS);
end;

function ProbeMedia(const FN: string): TMediaInfo;
var
  probe, o, ln, k, v: string;
  rot, n: Integer;
begin
  Result := Default(TMediaInfo);
  probe := FindTool('ffprobe');
  if probe = '' then
  begin
    Result.Err := _('Chưa có ffmpeg – vào Cài đặt › Công cụ để cài.');
    Exit;
  end;
  if not FileExists(FN) then
  begin
    Result.Err := _('Không tìm thấy file: ') + FN;
    Exit;
  end;
  Result.Size := FileSizeOf(FN);
  if RunCapture(probe, ['-v', 'error', '-show_entries',
    'stream=codec_type,codec_name,width,height,r_frame_rate,avg_frame_rate,sample_rate,channels:stream_tags=rotate:' +
    'stream_side_data=rotation:format=duration', '-of', 'default=nw=0', FN], o, 30000) <> 0 then
  begin
    Result.Err := _('Không đọc được thông tin file (không phải video / âm thanh?).');
    Exit;
  end;
  rot := 0;
  // đọc theo từng khối [STREAM] … [/STREAM] (codec_name đứng trước codec_type)
  for ln in o.Split(['[/STREAM]']) do
  begin
    if Pos('codec_type=video', ln) > 0 then
    begin
      if Result.HasV then
        Continue;
      // bỏ ảnh bìa nhúng (mjpeg / png một khung)
      if (Pos('codec_name=mjpeg', ln) > 0) or (Pos('codec_name=png', ln) > 0) then
        Continue;
      Result.HasV := True;
      for v in ln.Split([#10]) do
      begin
        n := Pos('=', v);
        if n = 0 then
          Continue;
        k := Trim(Copy(v, 1, n - 1));
        case k of
          'codec_name': Result.VCodec := Trim(Copy(v, n + 1, MaxInt));
          'width': Result.W := StrToIntDef(Trim(Copy(v, n + 1, MaxInt)), 0);
          'height': Result.H := StrToIntDef(Trim(Copy(v, n + 1, MaxInt)), 0);
          'avg_frame_rate': if Result.Fps <= 0 then Result.Fps := ParseRate(Trim(Copy(v, n + 1, MaxInt)));
          'r_frame_rate': if Result.Fps <= 0 then Result.Fps := ParseRate(Trim(Copy(v, n + 1, MaxInt)));
          'rotation', 'TAG:rotate': rot := Abs(StrToIntDef(Trim(Copy(v, n + 1, MaxInt)), 0)) mod 360;
        end;
      end;
    end
    else if (Pos('codec_type=audio', ln) > 0) and not Result.HasA then
    begin
      Result.HasA := True;
      for v in ln.Split([#10]) do
      begin
        n := Pos('=', v);
        if n = 0 then
          Continue;
        k := Trim(Copy(v, 1, n - 1));
        case k of
          'codec_name': Result.ACodec := Trim(Copy(v, n + 1, MaxInt));
          'sample_rate': Result.SampleRate := StrToIntDef(Trim(Copy(v, n + 1, MaxInt)), 0);
          'channels': Result.Channels := StrToIntDef(Trim(Copy(v, n + 1, MaxInt)), 0);
        end;
      end;
    end;
    n := Pos('[FORMAT]', ln);
    if n > 0 then
      for v in Copy(ln, n, MaxInt).Split([#10]) do
        if Copy(Trim(v), 1, 9) = 'duration=' then
          Result.Dur := StrToFloatDef(Copy(Trim(v), 10, MaxInt), 0, FS);
  end;
  if (rot = 90) or (rot = 270) then
  begin
    n := Result.W;   // ffmpeg tự xoay theo siêu dữ liệu → kích thước hiển thị đảo chiều
    Result.W := Result.H;
    Result.H := n;
  end;
  if Result.Fps > 240 then
    Result.Fps := 0;   // số khung "1000/1" của file lạ – không tin
  Result.Ok := Result.HasV or Result.HasA;
  if not Result.Ok then
    Result.Err := _('File không có hình và tiếng.');
end;

function Even(V: Double): Integer;
begin
  Result := Trunc(V / 2) * 2;
end;

function PlanProcess(const Info: TMediaInfo; const Steps: TProcSteps; const SrcExt: string): TProcPlan;
var
  i, n, ra, rb, w, h, nw, nh, cx, cy, cw, ch: Integer;
  tS, tE, segSec, t, kept: Double;
  v, split, quality, crf, preset: string;
  p: TStringArray;
  vf: TStringList;
  geomOk, needV: Boolean;
  sx, sy, ox, oy: Double;   // đổi toạ độ khung hiện tại → khung gốc: gốc = o + hiện tại × s
  notes: TStringList;

  function FrameTxt(T: Double): string;
  begin
    if Info.Fps > 0 then
      Result := Format(_('%s (khung #%d)'), [TimeCode(T), FrameAt(T, Info.Fps)])
    else
      Result := TimeCode(T);
  end;

begin
  Result := Default(TProcPlan);
  Result.Speed := 1;
  if not Info.Ok then
  begin
    Result.Err := Info.Err;
    Exit;
  end;
  notes := TStringList.Create;
  vf := TStringList.Create;
  try
    tS := 0;
    tE := 0;
    ra := 0;
    rb := 0;
    w := Info.W;
    h := Info.H;
    sx := 1; sy := 1; ox := 0; oy := 0;
    geomOk := True;
    split := '';
    quality := 'normal';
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
          begin
            if Pos('+', v) > 0 then
            begin
              p := StringReplace(v, 'x', '+', []).Split(['+']);
              cw := Min(StrToInt(p[0]), w);
              ch := Min(StrToInt(p[1]), h);
              cx := Min(StrToInt(p[2]), w - cw);
              cy := Min(StrToInt(p[3]), h - ch);
              notes.Add(#1 + Format(_('Cắt khung hình: giữ vùng %d×%d tại x = %d, y = %d (trên khung %d×%d).'),
                [cw, ch, cx, cy, w, h]));
            end
            else
            begin
              p := CropRatioOf(v).Split([':']);
              cw := Even(Min(w, h * StrToInt(p[0]) / StrToInt(p[1])));
              ch := Even(Min(h, w * StrToInt(p[1]) / StrToInt(p[0])));
              cx := (w - cw) div 2;
              cy := (h - ch) div 2;
              if CropIsAuto(v) and (cx > 0) then
                notes.Add(#1 + Format(_('Cắt khung %s, tự giữ người nói: vùng %d×%d đi theo chỗ có chuyển động (lia mượt, gặp chuyển cảnh thì nhảy ngay) – xem trước hiện vùng giữa.'),
                  [CropRatioOf(v), cw, ch]))
              else if cx > 0 then
                notes.Add(#1 + Format(_('Cắt khung %s: giữ vùng giữa %d×%d (x = %d) – bỏ %d px bên trái, %d px bên phải.'),
                  [v, cw, ch, cx, cx, w - cw - cx]))
              else if cy > 0 then
                notes.Add(#1 + Format(_('Cắt khung %s: giữ vùng giữa %d×%d (y = %d) – bỏ %d px phía trên, %d px phía dưới.'),
                  [v, cw, ch, cy, cy, h - ch - cy]))
              else
                notes.Add(#1 + Format(_('Cắt khung %s: khung đã đúng tỉ lệ – không bỏ phần nào (%d×%d).'), [v, cw, ch]));
            end;
            if geomOk and not Result.HasCrop then
            begin
              Result.HasCrop := True;
              Result.CropX := Round(ox + cx * sx);
              Result.CropY := Round(oy + cy * sy);
              Result.CropW := Round(cw * sx);
              Result.CropH := Round(ch * sy);
            end;
            ox := ox + cx * sx;
            oy := oy + cy * sy;
            w := cw;
            h := ch;
          end;
        skScale:
          begin
            n := StrToInt(v);
            if ra > 0 then
            begin
              if ra <= rb then begin nw := n; nh := Round(n * rb / ra / 2) * 2; end
              else begin nw := Round(n * ra / rb / 2) * 2; nh := n; end;
            end
            else if w >= h then
            begin
              nh := n;
              nw := Even(Round(w * n / Max(1, h)));
            end
            else
            begin
              nw := n;
              nh := Even(Round(h * n / Max(1, w)));
            end;
            if (nw > w) or (nh > h) then
              notes.Add(#1 + Format(_('Đổi độ phân giải: %d×%d → %d×%d (phóng to ×%s – không nét hơn bản gốc).'),
                [w, h, nw, nh, FormatFloat('0.##', nh / Max(1, h))]))
            else if (nw = w) and (nh = h) then
              notes.Add(#1 + Format(_('Đổi độ phân giải: giữ %d×%d (đã đúng cỡ).'), [w, h]))
            else
              notes.Add(#1 + Format(_('Đổi độ phân giải: %d×%d → %d×%d (thu nhỏ).'), [w, h, nw, nh]));
            if w > 0 then sx := sx * w / Max(1, nw);
            if h > 0 then sy := sy * h / Max(1, nh);
            w := nw;
            h := nh;
          end;
        skRotate:
          begin
            if v <> '180' then
            begin
              notes.Add(#1 + Format(_('%s: %d×%d → %d×%d.'), [StepTitle(Steps[i]), w, h, h, w]));
              n := w; w := h; h := n;
            end
            else
              notes.Add(#1 + Format(_('%s: lộn ngược khung hình, giữ %d×%d.'), [StepTitle(Steps[i]), w, h]));
            geomOk := False;   // sau khi xoay, vùng cắt không còn vẽ thẳng lên khung gốc
          end;
        skFlip:
          begin
            if v = 'h' then notes.Add(#1 + _('Lật ngang: ảnh gương trái ↔ phải (chữ trong video sẽ bị ngược).'))
            else if v = 'v' then notes.Add(#1 + _('Lật dọc: trên ↔ dưới.'))
            else notes.Add(#1 + _('Lật ngang + dọc (giống xoay 180°).'));
            geomOk := False;
          end;
        skSpeed: Result.Speed := Result.Speed * StrToFloat(v, FS);
        skMute: Result.Mute := True;
        skAudio: Result.AudioOnly := v;
        skSplit: split := v;
        skQuality: quality := v;
        skJoin: notes.Add(_('Nối file: các file trong danh sách được nối thành một trước khi xử lý (xem trước theo file đang chọn).'));
        skSubs:
          if v = 'burn' then
            notes.Add(_('Phụ đề tự động: nhận dạng giọng nói (whisper.cpp, ngay trên máy) sau các bước khác rồi in chữ vào hình; giữ thêm file .srt.'))
          else if v = 'karaoke' then
            notes.Add(_('Phụ đề chạy theo từng chữ (kiểu Shorts / TikTok): mỗi dòng 3–4 chữ, chữ đang nói đổi màu vàng; giữ thêm file .srt.'))
          else
            notes.Add(_('Phụ đề tự động: nhận dạng giọng nói (whisper.cpp, ngay trên máy) sau các bước khác → file .srt cùng tên video.'));
      end;
      if Steps[i].Kind in [skCrop, skScale, skRotate, skFlip] then
        AddVideoFilter(Steps[i], vf, ra, rb);
    end;
    if Result.Mute and (Result.AudioOnly <> '') then
    begin
      Result.Err := _('Không thể vừa tắt tiếng vừa chuyển thành âm thanh.');
      Exit;
    end;
    if (Result.AudioOnly <> '') and not Info.HasA then
    begin
      Result.Err := _('Video không có tiếng – không chuyển thành âm thanh được.');
      Exit;
    end;
    // đoạn giữ lại
    Result.SrcFrom := tS;
    Result.SrcTo := Info.Dur;
    if (tE > 0) and ((Info.Dur <= 0) or (tE < Info.Dur)) then
      Result.SrcTo := tE;
    if (Info.Dur > 0) and (tS >= Info.Dur) then
    begin
      Result.Err := Format(_('Điểm bắt đầu cắt đoạn (%s) nằm sau cuối video (%s).'), [TimeCode(tS), TimeCode(Info.Dur)]);
      Exit;
    end;
    kept := Max(0, Result.SrcTo - Result.SrcFrom);
    if (tS > 0) or (tE > 0) then
      notes.Insert(0, Format(_('Cắt đoạn: giữ từ %s đến %s – dài %s; bỏ %s ở đầu, %s ở cuối.'),
        [FrameTxt(Result.SrcFrom), FrameTxt(Result.SrcTo), TimeCode(kept), TimeCode(Result.SrcFrom),
         TimeCode(Max(0, Info.Dur - Result.SrcTo))]));
    Result.OutDur := kept / Result.Speed;
    for i := 0 to High(Steps) do
      if (Steps[i].Kind = skHighlight) and ParseHlSpec(Steps[i].Value, n, cx) then
      begin
        Result.OutDur := Min(kept, cx) / Result.Speed;
        notes.Insert(0, Format(_('Clip nổi bật: tự tìm tối đa %d đoạn dài %d giây có tiếng to / reo hò, chuyển cảnh nhiều; mỗi đoạn ra một file "… - clip N".'),
          [n, cx]) + ' ' + _('Các bước sau áp cho từng clip. Xem trước theo cả video.'));
      end;
    if Abs(Result.Speed - 1) > 0.001 then
      notes.Add(Format(_('Tốc độ ×%s: %s → %s; tiếng đổi nhịp, giữ cao độ (atempo).'),
        [FNum(Result.Speed), TimeCode(kept), TimeCode(Result.OutDur)]));
    if Result.Mute then
      notes.Add(_('Tắt tiếng: bỏ hẳn luồng âm thanh.'));
    // kết quả
    Result.Ext := SpecOutExt(Steps, SrcExt);
    if Result.AudioOnly <> '' then
    begin
      Result.OutW := 0;
      Result.OutH := 0;
      case Result.AudioOnly of
        'mp3': notes.Add(_('Chuyển thành âm thanh: MP3 (VBR chất lượng cao ~190 kbps), bỏ hình.'));
        'm4a': notes.Add(_('Chuyển thành âm thanh: M4A (AAC 192 kbps), bỏ hình.'));
      else
        notes.Add(_('Chuyển thành âm thanh: WAV (PCM 16-bit, không nén – file lớn), bỏ hình.'));
      end;
    end
    else if Info.HasV then
    begin
      Result.OutW := w;
      Result.OutH := h;
    end;
    Result.OutAudio := Info.HasA and not Result.Mute;
    needV := (Result.AudioOnly = '') and (vf.Count > 0) and Info.HasV;
    Result.Reencode := needV or (Result.AudioOnly <> '') or (Abs(Result.Speed - 1) > 0.001) or (tS > 0) or (tE > 0) or
      Result.Mute or ((split <> '') and (split[Length(split)] = 'x') and Info.HasV);
    Result.VF := '';
    for i := 0 to vf.Count - 1 do
      Result.VF := Result.VF + IfThen(i > 0, ',', '') + vf[i];
    if Result.Reencode and (Result.AudioOnly = '') and Info.HasV then
    begin
      case quality of
        'fast': begin preset := 'veryfast'; crf := '23'; end;
        'high': begin preset := 'slow'; crf := '18'; end;
      else
        begin preset := 'faster'; crf := '20'; end;
      end;
      notes.Add(Format(_('Nén lại một lần: H.264 CRF %s, preset %s%s.'),
        [crf, preset, IfThen(Result.OutAudio, ' + AAC 192 kbps', '')]));
    end
    else if not Result.Reencode then
      notes.Add(_('Không nén lại: giữ nguyên luồng hình / tiếng (-c copy) – nhanh, không giảm chất lượng.'));
    // chia phần
    segSec := 0;
    Result.ExactCuts := Result.Reencode;
    if split <> '' then
    begin
      if split[Length(split)] = 'x' then
        segSec := Result.OutDur / StrToInt(Copy(split, 1, Length(split) - 1))
      else
        segSec := StrToInt(split) * 60;
      if segSec > 0 then
      begin
        t := 0;
        while t < Result.OutDur - 0.05 do
        begin
          SetLength(Result.Parts, Length(Result.Parts) + 1);
          with Result.Parts[High(Result.Parts)] do
          begin
            OutFrom := t;
            OutTo := Min(Result.OutDur, t + segSec);
            SrcFrom := Result.SrcFrom + OutFrom * Result.Speed;
            SrcTo := Result.SrcFrom + OutTo * Result.Speed;
          end;
          t := t + segSec;
          if Length(Result.Parts) >= 500 then
            Break;
        end;
        notes.Add(Format(_('Chia thành %d phần, mỗi phần ~%s%s.'), [Length(Result.Parts), TimeCode(segSec),
          IfThen(Result.ExactCuts, '', ' ' + _('(cắt ở khung hình khóa – mỗi phần có thể lệch vài giây)'))]));
      end;
    end;
    if Result.AudioOnly <> '' then
      Result.HasCrop := False;
    // bước hình (đánh dấu #1): chỉ giữ tiếng thì không áp dụng
    for i := notes.Count - 1 downto 0 do
      if Copy(notes[i], 1, 1) = #1 then
      begin
        if Result.AudioOnly <> '' then
          notes.Delete(i)
        else
          notes[i] := Copy(notes[i], 2, MaxInt);
      end;
    Result.Notes := notes.ToStringArray;
    Result.Ok := True;
  finally
    notes.Free;
    vf.Free;
  end;
end;

function GrabFrame(const Src: string; T: Double; const VF: string; MaxW, MaxH: Integer; const Dst: string;
  out Err: string): Boolean;
var
  ff, o, chain: string;
begin
  Err := '';
  ff := FindTool('ffmpeg');
  if ff = '' then
  begin
    Err := _('Chưa có ffmpeg – vào Cài đặt › Công cụ để cài.');
    Exit(False);
  end;
  DeleteFile(Dst);
  chain := Format('scale=w=%d:h=%d:force_original_aspect_ratio=decrease', [MaxW, MaxH]);
  if VF <> '' then
    chain := VF + ',' + chain;
  // -ss trước -i: nhảy nhanh nhưng vẫn giải mã tới đúng khung (ffmpeg ≥ 2.1)
  RunCapture(ff, ['-hide_banner', '-nostdin', '-loglevel', 'error', '-y', '-ss', FNum(Max(0, T)), '-i', Src,
    '-frames:v', '1', '-vf', chain, Dst], o, 30000);
  Result := FileExists(Dst) and (FileSizeOf(Dst) > 0);
  if not Result then
    Err := IfThen(Trim(o) <> '', Trim(o), _('Không lấy được khung hình.'));
end;

function PlayAt(const FN: string; T, Len: Double; out Err: string): Boolean;
var
  exe, kind, c: string;
  p: TProcess;
  cands: array of string;
begin
  Err := '';
  kind := 'ffplay';
  exe := FindTool('ffplay');
  if exe = '' then
  begin
    kind := 'mpv';
    exe := FindTool('mpv');
  end;
  if exe = '' then
  begin
    kind := 'vlc';
    exe := FindTool('vlc');
    if exe = '' then
    begin
      {$IF defined(WINDOWS)}
      cands := [GetEnvironmentVariable('ProgramFiles') + '\VideoLAN\VLC\vlc.exe',
        GetEnvironmentVariable('ProgramFiles(x86)') + '\VideoLAN\VLC\vlc.exe'];
      {$ELSEIF defined(DARWIN)}
      cands := ['/Applications/VLC.app/Contents/MacOS/VLC'];
      {$ELSE}
      cands := ['/usr/bin/vlc', '/snap/bin/vlc'];
      {$ENDIF}
      for c in cands do
        if FileExists(c) then
        begin
          exe := c;
          Break;
        end;
    end;
  end;
  if exe = '' then
  begin
    Err := _('Chưa có trình phát tua được (ffplay, mpv hoặc VLC) – cài VLC rồi thử lại.');
    Exit(False);
  end;
  p := TProcess.Create(nil);
  try
    p.Executable := exe;
    if kind = 'ffplay' then
    begin
      p.Parameters.AddStrings(['-hide_banner', '-loglevel', 'error', '-autoexit', '-window_title',
        ExtractFileName(FN) + '  @ ' + TimeCode(T), '-x', '960', '-y', '540', '-ss', FNum(Max(0, T))]);
      if Len > 0 then
        p.Parameters.AddStrings(['-t', FNum(Len)]);
    end
    else if kind = 'mpv' then
    begin
      p.Parameters.Add('--start=' + FNum(Max(0, T)));
      if Len > 0 then
        p.Parameters.Add('--length=' + FNum(Len));
      p.Parameters.Add('--keep-open=no');
    end
    else
    begin
      p.Parameters.Add('--start-time=' + FNum(Max(0, T)));
      if Len > 0 then
        p.Parameters.AddStrings(['--stop-time=' + FNum(T + Len), '--play-and-exit']);
    end;
    p.Parameters.Add(FN);
    p.Options := [poNoConsole];
    try
      p.Execute;
      Result := True;
    except
      on E: Exception do
      begin
        Err := E.Message;
        Result := False;
      end;
    end;
  finally
    p.Free;
  end;
end;

end.
