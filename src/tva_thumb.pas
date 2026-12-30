{ tVideoAuto – Ảnh bìa tự động: chọn khung hình đẹp nhất của video rồi xuất ảnh bìa 1280×720 (JPG < 2 MB – đúng chuẩn YouTube).
  Cách chọn (ffmpeg, không cần mạng / AI):
    • ứng viên: 16 mốc đều nhau (bỏ 6% đầu / cuối – thường là màn chào / kết, chuyển cảnh tối),
      video ≥ 60 giây thêm 4 khoảnh khắc sôi động nhất (tva_highlight – tiếng to, chuyển cảnh) có điểm cộng;
    • mỗi ứng viên lấy ảnh xám 160×90 → độ nét (trung bình độ dốc), độ tương phản (độ lệch chuẩn), độ sáng
      (gần giữa thì tốt) – khung tối đen / trắng xóa / một màu / nhòe chuyển động bị loại.
  Video dọc / vuông: khung hình đặt giữa trên nền chính nó làm mờ (không méo, không viền đen).
  Chữ trên ảnh (tùy chọn): phông Exo 2 Bold của app (có tiếng Việt), viền đen, góc dưới trái, tự xuống dòng (≤ 3 dòng).
  Không phụ thuộc LCL. }
unit tva_thumb;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

type
  TThumbPick = record
    At: Double;        // giây
    Score: Double;
    Moment: Boolean;   // là khoảnh khắc sôi động (tva_highlight)
  end;

{ chọn mốc thời gian có khung hình đẹp nhất; False nếu không đọc được video }
function ThumbBestTime(const Video: string; out Pick: TThumbPick; out Err: string): Boolean;
{ xuất ảnh bìa JPG 1280×720 tại giây At, kèm chữ Text (trống = không chữ) }
function ThumbRender(const Video: string; At: Double; const Text, OutJpg: string; out Err: string): Boolean;
{ ThumbBestTime + ThumbRender }
function MakeAutoThumb(const Video, Text, OutJpg: string; out Err: string): Boolean;

const
  THUMB_THEMES = 6;    // 0 Mặc định · 1 Bán hàng live · 2 Ẩm thực · 3 Game / giải trí · 4 Vlog / du lịch · 5 Tin tức
  THUMB_THEME_RANDOM = THUMB_THEMES;   // 6 = Tự chọn (ngẫu nhiên) – mỗi ảnh bìa bốc một chủ đề
  THUMB_THEME_CHOICES = THUMB_THEMES + 1;   // số mục ô chọn chủ đề (gồm Tự chọn)
  THUMB_LAYOUTS = 4;   // 0 Toàn khung, chữ dưới · 1 Chữ lớn + khung hình · 2 Khung đầy, chữ nền màu · 3 Viền màu, chữ trên
  THUMB_SHAPE_AUTO = 0; THUMB_SHAPE_WIDE = 1; THUMB_SHAPE_TALL = 2; THUMB_SHAPE_SQUARE = 3;

type
  { cách dựng ảnh bìa: chủ đề (màu), bố cục, khổ (0 tự động: video dọc ≤ 3 phút → dọc 9:16, còn lại ngang 16:9), nhãn góc }
  TThumbOpts = record
    Theme, Layout, Shape: Integer;   // Layout < 0 = tự chọn (có chữ → 1, không chữ → 0)
    Badge: string;                   // "LIVE", "MỚI"… – trống = không nhãn
  end;
  TThumbTimes = array of Double;

function ThumbOptsDefault: TThumbOpts;
function ThumbThemeName(I: Integer): string;
{ màu của chủ đề (dạng 0xRRGGBB) cho ô xem trước bố cục ở giao diện }
procedure ThumbThemeColors(I: Integer; out Txt, Acc, Panel: string);
function ThumbLayoutName(I: Integer): string;
function ThumbShapeName(I: Integer): string;
{ khổ thực tế của Opts.Shape cho video (tự động: video dọc ngắn → dọc, video dài / ngang → ngang) }
function ThumbResolveShape(const Video: string; Shape: Integer): Integer;
{ N mốc giây có khung hình đẹp nhất, cách nhau ≥ 1/12 video, tốt nhất trước }
function ThumbTopTimes(const Video: string; N: Integer; out Times: TThumbTimes; out Err: string): Boolean;
{ dựng ảnh bìa JPG theo bố cục / chủ đề / khổ; chữ: mỗi dòng có *…* tô màu nhấn của chủ đề }
function ThumbRenderEx(const Video: string; At: Double; const Text: string; const Opts: TThumbOpts; const OutJpg: string;
  out Err: string): Boolean;
{ khung đẹp nhất + ThumbRenderEx }
function MakeAutoThumbEx(const Video, Text: string; const Opts: TThumbOpts; const OutJpg: string; out Err: string): Boolean;
{ nhiều phương án (≤ N) vào thư mục Dir: các khung đẹp nhất × các bố cục – để chọn; Files[0] = phương án tự động }
function ThumbVariants(const Video, Text: string; const Opts: TThumbOpts; const Dir: string; N: Integer;
  out Files: TStringArray; out Err: string): Boolean;
{ ảnh bìa đã chọn cho video (Lịch sử / Thư viện › Ảnh bìa…) – "<video>.thumb.jpg" cạnh video; đăng YouTube dùng ảnh này nếu có }
function ThumbSidecar(const Video: string): string;
{ tách chữ thành ≤ MaxLines dòng, mỗi dòng ≤ Width ký tự (dòng cuối thêm … nếu bị cắt) }
function WrapThumbText(const Text: string; Width, MaxLines: Integer): string;

implementation

uses
  Math, StrUtils, tva_sys, tva_i18n, tva_ffmpeg, tva_highlight, tva_assets, tva_proc, tva_emoji;

type
  TThumbBools = array of Boolean;

const
  GW = 160;
  GH = 90;

{ ảnh xám GW×GH tại giây At → điểm (0 = không dùng được) }
function FrameScore(const Ff, Video: string; At: Double): Double;
var
  tmp, o: string;
  fs: TFileStream;
  buf: array of Byte;
  i, x, y, n: Integer;
  sum, sum2, mean, sd, grad, bright: Double;
begin
  Result := 0;
  tmp := DataDir + 'thumb-' + IntToHex(Random($FFFFFF), 6) + '.gray';
  try
    if RunCapture(Ff, ['-hide_banner', '-loglevel', 'error', '-ss', FormatFloat('0.###', At, DotFmt), '-i', Video, '-frames:v', '1',
      '-vf', Format('scale=%d:%d,format=gray', [GW, GH]), '-f', 'rawvideo', '-y', tmp], o, 60000) <> 0 then
      Exit;
    if not FileExists(tmp) then
      Exit;
    fs := TFileStream.Create(tmp, fmOpenRead or fmShareDenyNone);
    try
      if fs.Size < GW * GH then
        Exit;
      SetLength(buf, GW * GH);
      fs.ReadBuffer(buf[0], GW * GH);
    finally
      fs.Free;
    end;
  finally
    DeleteFile(tmp);
  end;
  n := GW * GH;
  sum := 0;
  sum2 := 0;
  for i := 0 to n - 1 do
  begin
    sum := sum + buf[i];
    sum2 := sum2 + Sqr(Double(buf[i]));
  end;
  mean := sum / n;
  sd := Sqrt(Max(0, sum2 / n - Sqr(mean)));
  grad := 0;
  for y := 0 to GH - 2 do
    for x := 0 to GW - 2 do
    begin
      i := y * GW + x;
      grad := grad + Abs(buf[i + 1] - buf[i]) + Abs(buf[i + GW] - buf[i]);
    end;
  grad := grad / ((GW - 1) * (GH - 1));
  // tối đen / trắng xóa / gần một màu (màn chờ, chuyển cảnh) → loại
  if (mean < 28) or (mean > 232) or (sd < 12) then
    Exit(0.01);
  bright := 1 - 0.8 * Abs(mean - 120) / 120;
  Result := grad * Min(1.25, sd / 55) * Max(0.2, bright);
end;

{ chấm điểm mọi ứng viên (16 mốc đều + ≤ 4 khoảnh khắc sôi động) }
function ThumbScoreAll(const Video: string; out ACand: TThumbTimes; out AScores: TThumbTimes; out AMoments: TThumbBools;
  out ADur: Double; out Err: string): Boolean; forward;

function ThumbBestTime(const Video: string; out Pick: TThumbPick; out Err: string): Boolean;
var
  cand, sc: TThumbTimes;
  mom: TThumbBools;
  dur: Double;
  i, b: Integer;
begin
  Pick := Default(TThumbPick);
  Result := ThumbScoreAll(Video, cand, sc, mom, dur, Err);
  if not Result then
    Exit;
  b := 0;
  for i := 1 to High(sc) do
    if sc[i] > sc[b] then
      b := i;
  Pick.At := cand[b];
  Pick.Score := sc[b];
  Pick.Moment := mom[b];
end;

function ThumbScoreAll(const Video: string; out ACand: TThumbTimes; out AScores: TThumbTimes; out AMoments: TThumbBools;
  out ADur: Double; out Err: string): Boolean;
var
  ff: string;
  dur, sc, best: Double;
  i, j, k, u: Integer;
  cand: TThumbTimes;
  mom: TThumbBools;
  score: THlDoubles;
  loud, scene: THlBools;
  e: string;
  used: array of Integer;
  ok: Boolean;
begin
  Result := False;
  Err := '';
  ACand := nil;
  AScores := nil;
  ADur := 0;
  ff := FindTool('ffmpeg');
  if ff = '' then
  begin
    Err := _('Chưa có ffmpeg.');
    Exit;
  end;
  dur := FFDuration(Video);
  if dur <= 0 then
  begin
    Err := _('Không đọc được thời lượng video.');
    Exit;
  end;
  SetLength(cand, 0);
  SetLength(mom, 0);
  for i := 0 to 15 do
  begin
    SetLength(cand, Length(cand) + 1);
    SetLength(mom, Length(mom) + 1);
    cand[High(cand)] := dur * (0.06 + 0.88 * i / 15);
    mom[High(mom)] := False;
  end;
  // khoảnh khắc sôi động: 4 giây điểm cao nhất, cách nhau ≥ 1/20 video
  if (dur >= 60) and HlMeasure(Video, score, loud, scene, e) and (Length(score) > 0) then
  begin
    SetLength(used, 0);
    for k := 1 to 4 do
    begin
      j := -1;
      for i := Trunc(Length(score) * 0.04) to Trunc(Length(score) * 0.96) - 1 do
      begin
        ok := True;
        for u in used do
          if Abs(i - u) < Max(5, Length(score) div 20) then
            ok := False;
        if ok and ((j < 0) or (score[i] > score[j])) then
          j := i;
      end;
      if j < 0 then
        Break;
      SetLength(used, Length(used) + 1);
      used[High(used)] := j;
      SetLength(cand, Length(cand) + 1);
      SetLength(mom, Length(mom) + 1);
      cand[High(cand)] := Min(dur - 0.5, j + 0.5);
      mom[High(mom)] := True;
    end;
  end;
  best := -1;
  SetLength(AScores, Length(cand));
  for i := 0 to High(cand) do
  begin
    sc := FrameScore(ff, Video, cand[i]);
    if mom[i] then
      sc := sc * 1.25;
    AScores[i] := sc;
    best := Max(best, sc);
  end;
  ACand := cand;
  AMoments := mom;
  ADur := dur;
  Result := best > 0;
  if not Result then
    Err := _('Không lấy được khung hình từ video.');
end;

function WrapThumbText(const Text: string; Width, MaxLines: Integer): string;
var
  words: TStringArray;
  w, line: string;
  lines: TStringList;
  cut: Boolean;
begin
  if Pos('>', Text) > 0 then
  begin
    // xuống hàng tay bằng dấu > (giống ThumbRenderEx)
    lines := TStringList.Create;
    try
      for w in Text.Split(['>']) do
        if (Trim(w) <> '') and (lines.Count < MaxLines) then
          lines.Add(Trim(StringReplace(w, '*', '', [rfReplaceAll])));
      lines.LineBreak := #10;
      Result := TrimRight(lines.Text);
    finally
      lines.Free;
    end;
    Exit;
  end;
  words := Trim(StringReplace(Text, LineEnding, ' ', [rfReplaceAll])).Split([' '], TStringSplitOptions.ExcludeEmpty);
  lines := TStringList.Create;
  try
    line := '';
    cut := False;
    for w in words do
    begin
      if (line <> '') and (Length(UTF8Decode(line + ' ' + w)) > Width) then
      begin
        if lines.Count = MaxLines - 1 then
        begin
          cut := True;
          Break;
        end;
        lines.Add(line);
        line := w;
      end
      else
        line := Trim(line + ' ' + w);
    end;
    if line <> '' then
      lines.Add(IfThen(cut, line + '…', line));
    lines.LineBreak := #10;
    Result := TrimRight(lines.Text);
  finally
    lines.Free;
  end;
end;

function FilterEsc(const FN: string): string;
begin
  Result := StringReplace(FN, '\', '/', [rfReplaceAll]);
  Result := StringReplace(Result, ':', '\:', [rfReplaceAll]);
  // trong '…' của filtergraph dấu \ không có tác dụng: đóng nháy, dấu ' thoát 2 lớp, mở lại (VD C:/Users/O'Neil/…)
  Result := StringReplace(Result, '''', '''\\\''''', [rfReplaceAll]);
end;

function ThumbRender(const Video: string; At: Double; const Text, OutJpg: string; out Err: string): Boolean;
var
  ff, o, vf, txt, font: string;
  sl: TStringList;
begin
  Result := False;
  Err := '';
  ff := FindTool('ffmpeg');
  if ff = '' then
  begin
    Err := _('Chưa có ffmpeg.');
    Exit;
  end;
  // nền: chính khung hình phủ kín 16:9 rồi làm mờ; trên: khung hình vừa khít, giữa
  vf := '[0:v]split[a][b];[a]scale=1280:720:force_original_aspect_ratio=increase,crop=1280:720,boxblur=24:2,eq=brightness=-0.08[bg];' +
    '[b]scale=1280:720:force_original_aspect_ratio=decrease[fg];[bg][fg]overlay=(W-w)/2:(H-h)/2,setsar=1';   {noi18n}
  txt := '';
  if Trim(Text) <> '' then
  begin
    txt := DataDir + 'thumb-' + IntToHex(Random($FFFFFF), 6) + '.txt';
    sl := TStringList.Create;
    try
      sl.LineBreak := #10;
      sl.Text := WrapThumbText(StripEmoji(Text), 22, 3);   // bản cũ một lớp drawtext – không vẽ được emoji màu, bỏ đi (không để ô vuông)
      sl.WriteBOM := False;
      sl.SaveToFile(txt, TEncoding.UTF8);
    finally
      sl.Free;
    end;
    font := AssetFile(ResFontBodyBold, 'Exo2-Bold.ttf');   // bản dòng lệnh không có tài nguyên → phông hệ thống (fontconfig)
    vf := vf + ',drawtext=expansion=none:textfile=''' + FilterEsc(txt) + '''' +
      IfThen(font <> '', ':fontfile=''' + FilterEsc(font) + '''', '') +
      ':fontsize=76:fontcolor=white:borderw=6:bordercolor=black@0.85:line_spacing=12:x=56:y=h-th-56';   {noi18n}
  end;
  try
    if RunCapture(ff, ['-hide_banner', '-loglevel', 'error', '-ss', FormatFloat('0.###', At, DotFmt), '-i', Video, '-frames:v', '1',
      '-filter_complex', vf, '-q:v', '3', '-y', OutJpg], o, 120000) <> 0 then
    begin
      Err := Trim(o);
      if Err = '' then
        Err := _('ffmpeg không tạo được ảnh bìa.');
      Exit;
    end;
  finally
    if txt <> '' then
      DeleteFile(txt);
  end;
  Result := FileExists(OutJpg);
  if not Result then
    Err := _('ffmpeg không tạo được ảnh bìa.');
end;

function MakeAutoThumb(const Video, Text, OutJpg: string; out Err: string): Boolean;
var
  p: TThumbPick;
begin
  Result := ThumbBestTime(Video, p, Err) and ThumbRender(Video, p.At, Text, OutJpg, Err);
end;


{ ---------- Ảnh bìa nhiều bố cục / chủ đề / khổ (đợt 1 – không dùng AI, chỉ ffmpeg) ---------- }

type
  TThumbTheme = record
    Txt, Stroke, Acc, Panel, AccTxt: string;   // màu ffmpeg 0xRRGGBB; AccTxt = chữ trên nền màu nhấn (nhãn)
  end;

const
  THEMES: array[0..THUMB_THEMES - 1] of TThumbTheme = (
    (Txt: '0xFFFFFF'; Stroke: '0x000000'; Acc: '0xFDE047'; Panel: '0x0B1220'; AccTxt: '0x0B1220'),   // Mặc định (tinsoftware)
    (Txt: '0xFFFFFF'; Stroke: '0x000000'; Acc: '0xFDE047'; Panel: '0xB91C1C'; AccTxt: '0x7F1D1D'),   // Bán hàng live
    (Txt: '0xFFFBEB'; Stroke: '0x431407'; Acc: '0xFBBF24'; Panel: '0x7C2D12'; AccTxt: '0x431407'),   // Ẩm thực
    (Txt: '0xFFFFFF'; Stroke: '0x1E1B4B'; Acc: '0x22D3EE'; Panel: '0x312E81'; AccTxt: '0x1E1B4B'),   // Game / giải trí
    (Txt: '0xFFFFFF'; Stroke: '0x042F2E'; Acc: '0x5EEAD4'; Panel: '0x134E4A'; AccTxt: '0x042F2E'),   // Vlog / du lịch
    (Txt: '0xFFFFFF'; Stroke: '0x000000'; Acc: '0xDC2626'; Panel: '0x0F172A'; AccTxt: '0xFFFFFF')    // Tin tức
  );

function ThumbOptsDefault: TThumbOpts;
begin
  Result := Default(TThumbOpts);
  Result.Layout := -1;
end;

function ThumbThemeName(I: Integer): string;
begin
  case I of
    1: Result := _('Bán hàng live');
    2: Result := _('Ẩm thực');
    3: Result := _('Game / giải trí');
    4: Result := _('Vlog / du lịch');
    5: Result := _('Tin tức');
    THUMB_THEME_RANDOM:
      // hiển thị "Tự chọn" (mỗi ảnh bìa bốc một chủ đề); chữ "Tự chọn" chung đã dịch "Manual" (trình cắt) → ngôn ngữ khác dùng chuỗi riêng ("Random")
      if CurLang = 'vi' then
        Result := 'Tự chọn'   {noi18n}
      else
        Result := _('Tự chọn (ngẫu nhiên)');
  else
    Result := _('Mặc định');
  end;
end;

procedure ThumbThemeColors(I: Integer; out Txt, Acc, Panel: string);
begin
  I := EnsureRange(I, 0, THUMB_THEMES - 1);
  Txt := THEMES[I].Txt;
  Acc := THEMES[I].Acc;
  Panel := THEMES[I].Panel;
end;

function ThumbLayoutName(I: Integer): string;
begin
  case I of
    0: Result := _('Toàn khung, chữ dưới');
    1: Result := _('Chữ lớn + khung hình');
    2: Result := _('Khung đầy, chữ nền màu');
    3: Result := _('Viền màu, chữ trên');
  else
    Result := _('Tự chọn');
  end;
end;

function ThumbShapeName(I: Integer): string;
begin
  case I of
    THUMB_SHAPE_WIDE: Result := _('Ngang 16:9');
    THUMB_SHAPE_TALL: Result := _('Dọc 9:16');
    THUMB_SHAPE_SQUARE: Result := _('Vuông 1:1');
  else
    Result := _('Tự động theo video');
  end;
end;

function ThumbSidecar(const Video: string): string;
begin
  Result := ChangeFileExt(Video, '.thumb.jpg');
end;

{ rộng × cao của luồng hình đầu tiên (ffprobe) }
function VideoWH(const Video: string; out W, H: Integer): Boolean;
var
  probe, o: string;
  p: Integer;
begin
  W := 0;
  H := 0;
  probe := FindTool('ffprobe');
  if (probe = '') or (RunCapture(probe, ['-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=width,height',
    '-of', 'csv=p=0:s=x', Video], o, 60000) <> 0) then
    Exit(False);
  o := Trim(o);
  p := Pos(#10, o);
  if p > 0 then
    o := Trim(Copy(o, 1, p - 1));
  p := Pos('x', o);
  W := StrToIntDef(Copy(o, 1, p - 1), 0);
  H := StrToIntDef(Copy(o, p + 1, 10), 0);
  Result := (W > 0) and (H > 0);
end;

function ThumbResolveShape(const Video: string; Shape: Integer): Integer;
var
  w, h: Integer;
  mi: TMediaInfo;
begin
  Result := Shape;
  if Result <> THUMB_SHAPE_AUTO then
    Exit;
  // video dài → ảnh ngang (YouTube / Facebook); Short = video DỌC hoặc VUÔNG và NGẮN (≤ 3 phút – như YouTube Shorts / Reels / TikTok) → ảnh dọc
  Result := THUMB_SHAPE_WIDE;
  mi := ProbeMedia(Video);   // kích thước hiển thị – đã tính xoay (video quay dọc bằng điện thoại lưu 1920×1080 + rotate 90)
  if mi.Ok and mi.HasV then
  begin
    w := mi.W;
    h := mi.H;
  end
  else if not VideoWH(Video, w, h) then
    Exit;
  if (h >= w) and (FFDuration(Video) <= 180) then
    Result := THUMB_SHAPE_TALL;
end;

function ThumbTopTimes(const Video: string; N: Integer; out Times: TThumbTimes; out Err: string): Boolean;
var
  cand, sc: TThumbTimes;
  mom: TThumbBools;
  dur: Double;
  i, k, b: Integer;
  used: array of Boolean;
  ok: Boolean;
  gap, t: Double;
begin
  Times := nil;
  Result := ThumbScoreAll(Video, cand, sc, mom, dur, Err);
  gap := dur / 12;   // một lần – không gọi ffprobe trong vòng lặp
  if not Result then
    Exit;
  SetLength(used, Length(cand));
  for k := 1 to N do
  begin
    b := -1;
    for i := 0 to High(cand) do
    begin
      if used[i] or (sc[i] <= 0) then
        Continue;
      ok := True;
      for t in Times do
        if Abs(t - cand[i]) < gap then
          ok := False;
      if ok and ((b < 0) or (sc[i] > sc[b])) then
        b := i;
    end;
    if b < 0 then
      Break;
    used[b] := True;
    Times := Concat(Times, [cand[b]]);
  end;
  Result := Length(Times) > 0;
end;

{ ghi một dòng chữ ra file tạm UTF-8 (drawtext textfile – tránh lỗi thoát ký tự) }
function TextTmp(const T: string; Files: TStrings): string;
var
  sl: TStringList;
begin
  Result := DataDir + 'thumb-' + IntToHex(Random($FFFFFF), 6) + '.txt';
  sl := TStringList.Create;
  try
    sl.LineBreak := '';
    sl.Text := T;
    sl.WriteBOM := False;
    sl.SaveToFile(Result, TEncoding.UTF8);
  finally
    sl.Free;
  end;
  Files.Add(Result);
end;

{ màu vạch ngăn cách lấy từ khung hình: ảnh 48×27 RGB → gom theo sắc độ (12 nhóm × 30°), mỗi điểm nặng theo độ bão hoà × độ sáng;
  chọn NGẪU NHIÊN một trong ≤ 3 sắc độ nổi bật (≥ 35% nhóm mạnh nhất) rồi đẩy thành màu tươi (bão hoà 0,8, sáng 0,96) cho nổi trên nền.
  Khung gần như xám / đen trắng → '' (giữ màu nhấn của chủ đề). }
function FrameAccent(const Ff, Video: string; At: Double): string;
const
  AW = 48; AH = 27;
var
  tmp, o: string;
  fs: TFileStream;
  buf: array of Byte;
  wsum, hsum: array[0..11] of Double;
  i, b, n, best, pick: Integer;
  r, g, bl, mx, mn, d, hh, wt, top: Double;
  cand: array of Integer;
  rr, gg, bb: Integer;

  procedure HsvToRgb(Hd, S0, V0: Double);
  var
    c, x, m, r1, g1, b1: Double;
  begin
    c := V0 * S0;
    x := c * (1 - Abs(Frac(Hd / 120) * 2 - 1));
    m := V0 - c;
    case Trunc(Hd / 60) mod 6 of
      0: begin r1 := c; g1 := x; b1 := 0; end;
      1: begin r1 := x; g1 := c; b1 := 0; end;
      2: begin r1 := 0; g1 := c; b1 := x; end;
      3: begin r1 := 0; g1 := x; b1 := c; end;
      4: begin r1 := x; g1 := 0; b1 := c; end;
    else
      begin r1 := c; g1 := 0; b1 := x; end;
    end;
    rr := EnsureRange(Round((r1 + m) * 255), 0, 255);
    gg := EnsureRange(Round((g1 + m) * 255), 0, 255);
    bb := EnsureRange(Round((b1 + m) * 255), 0, 255);
  end;

begin
  Result := '';
  buf := nil;
  tmp := DataDir + 'thumb-acc-' + IntToHex(Random($FFFFFF), 6) + '.rgb';
  try
    if RunCapture(Ff, ['-hide_banner', '-loglevel', 'error', '-ss', FormatFloat('0.###', At, DotFmt), '-i', Video, '-frames:v', '1',
      '-vf', Format('scale=%d:%d,format=rgb24', [AW, AH]), '-f', 'rawvideo', '-y', tmp], o, 60000) <> 0 then   {noi18n}
      Exit;
    if not FileExists(tmp) then
      Exit;
    fs := TFileStream.Create(tmp, fmOpenRead or fmShareDenyNone);
    try
      SetLength(buf, fs.Size);
      if Length(buf) > 0 then
        fs.ReadBuffer(buf[0], Length(buf));
    finally
      fs.Free;
    end;
  finally
    DeleteFile(tmp);
  end;
  n := Length(buf) div 3;
  if n < AW * AH div 2 then
    Exit;
  FillChar(wsum, SizeOf(wsum), 0);
  FillChar(hsum, SizeOf(hsum), 0);
  for i := 0 to n - 1 do
  begin
    r := buf[i * 3] / 255; g := buf[i * 3 + 1] / 255; bl := buf[i * 3 + 2] / 255;
    mx := Max(r, Max(g, bl)); mn := Min(r, Min(g, bl)); d := mx - mn;
    if (mx < 0.15) or (d < 0.12) then
      Continue;   // tối quá / gần xám – không có sắc độ rõ
    if mx = r then hh := 60 * (g - bl) / d
    else if mx = g then hh := 60 * ((bl - r) / d + 2)
    else hh := 60 * ((r - g) / d + 4);
    if hh < 0 then hh := hh + 360;
    wt := (d / mx) * mx;   // bão hoà × độ sáng
    b := Trunc(hh / 30) mod 12;
    wsum[b] := wsum[b] + wt;
    hsum[b] := hsum[b] + wt * hh;
  end;
  best := 0;
  for b := 1 to 11 do
    if wsum[b] > wsum[best] then
      best := b;
  top := wsum[best];
  if top < n * 0.04 then
    Exit;   // khung gần như không màu
  cand := nil;
  for b := 0 to 11 do
    if wsum[b] >= top * 0.35 then
      cand := Concat(cand, [b]);
  while Length(cand) > 3 do   // giữ 3 nhóm mạnh nhất
  begin
    pick := 0;
    for i := 1 to High(cand) do
      if wsum[cand[i]] < wsum[cand[pick]] then
        pick := i;
    Delete(cand, pick, 1);
  end;
  pick := cand[Random(Length(cand))];
  HsvToRgb(hsum[pick] / wsum[pick], 0.8, 0.96);
  Result := Format('0x%.2X%.2X%.2X', [rr, gg, bb]);   {noi18n}
end;

{ nền bố cục 1: một khung hình KHÁC khung chính (cách ≥ 10% thời lượng / 2 giây), lấy 4 mốc ngẫu nhiên trong 8–92% video,
  chọn mốc có FrameScore cao nhất (nét, không tối đen / trắng xoá) → làm mờ + phủ tối. Video quá ngắn / không đọc được → -1 }
function BgFrameTime(const Ff, Video: string; At: Double): Double;
var
  dur, t, sc, best: Double;
  i, tries: Integer;
begin
  Result := -1;
  dur := FFDuration(Video);
  if dur < 4 then
    Exit;
  best := 0.05;
  tries := 0;
  for i := 1 to 12 do
  begin
    t := dur * (0.08 + Random * 0.84);
    if Abs(t - At) < Max(2, dur * 0.1) then
      Continue;
    Inc(tries);
    sc := FrameScore(Ff, Video, t);
    if sc > best then
    begin
      best := sc;
      Result := t;
    end;
    if tries >= 4 then
      Break;
  end;
end;

{ bản dòng lệnh không có phông của app (chưa từng mở bản giao diện) → phông đậm của hệ thống, để đo chữ cho emoji và vẽ đúng.
  Linux / BSD: fc-match; Windows: Arial Bold / Segoe UI Bold; macOS: Arial Bold. Không có → '' (drawtext tự chọn, emoji bỏ). }
function SysBoldFont: string;
const
  CANDS: array[0..5] of string = ('C:\Windows\Fonts\arialbd.ttf', 'C:\Windows\Fonts\segoeuib.ttf',
    '/System/Library/Fonts/Supplemental/Arial Bold.ttf', '/Library/Fonts/Arial Bold.ttf',
    '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', '/usr/share/fonts/TTF/DejaVuSans-Bold.ttf');   {noi18n}
var
  o, fc: string;
  c: string;
begin
  Result := '';
  fc := ExeSearch('fc-match', GetEnvironmentVariable('PATH'));   {noi18n}
  if fc <> '' then
    if RunCapture(fc, ['-f', '%{file}', 'sans-serif:bold'], o, 10000) = 0 then   {noi18n}
    begin
      o := Trim(o);
      if FileExists(o) and (AnsiEndsText('.ttf', o) or AnsiEndsText('.otf', o)) then
        Exit(o);
    end;
  for c in CANDS do
    if FileExists(c) then
      Exit(c);
end;

function ThumbRenderEx(const Video: string; At: Double; const Text: string; const Opts: TThumbOpts; const OutJpg: string;
  out Err: string): Boolean;
const
  FSIZES: array[0..9] of Integer = (124, 112, 100, 92, 84, 76, 68, 60, 54, 48);
var
  ff, o, vf, font, fontB, t, ln, tx, lineClr, BgChain: string;
  bgAt: Double;
  bgIn: Boolean;
  th: TThumbTheme;
  w, h, lay, shape, rx, rw, fs, maxc, maxl, i, n, lh, y0, mg, bandH: Integer;
  lines, tmps: TStringList;
  acc, accL: array of Boolean;
  center: Boolean;
  k: Integer;
  anyEmoji: Boolean;
  eBox, eTxt, badge: string;
  ovl: array of record F: string; X, Y, W, H: Integer; end;
  args: array of string;

  { một dòng có emoji: đo từng đoạn theo phông → x mỗi đoạn; chữ = drawtext (căn theo phông – y_align=font, các đoạn thẳng hàng),
    emoji = ghi chỗ dán hình (ovl); emoji không tải được → bỏ, không để ô vuông }
  procedure EmojiLine(const L: string; Accent: Boolean; Y: Integer);
  var
    sg: TEmojiSegs;
    fl: array of string;
    wd: array of Integer;
    j, tot, ew, gap, x, pad: Integer;
    fn: string;

    function EmojiH(const Nm: string): Integer;   // cờ thấp hơn emoji thường (như trên điện thoại)
    begin
      if IsFlagEmoji(Nm) then
        Result := Round(ew * 0.72)
      else
        Result := ew;
    end;

  begin
    sg := EmojiSplit(L);
    // emoji không có hình (mất mạng / kho không có) → bỏ hẳn cùng khoảng trắng thừa rồi tách lại
    fn := '';
    pad := 0;
    for j := 0 to High(sg) do
      if sg[j].IsEmoji and (EmojiFile(sg[j].Name) = '') then
        Inc(pad)
      else
        fn := fn + sg[j].Text;
    if pad > 0 then
    begin
      while Pos('  ', fn) > 0 do
        fn := StringReplace(fn, '  ', ' ', [rfReplaceAll]);
      sg := EmojiSplit(Trim(fn));
    end;
    SetLength(fl, Length(sg));
    SetLength(wd, Length(sg));
    ew := Round(fs * 0.92);
    gap := Max(2, fs div 14);
    tot := 0;
    for j := 0 to High(sg) do
    begin
      if sg[j].IsEmoji then
      begin
        fl[j] := EmojiFile(sg[j].Name);
        if fl[j] = '' then
          wd[j] := 0
        else
          wd[j] := Round(EmojiH(sg[j].Name) * PngAspect(fl[j])) + 2 * gap;
      end
      else
        wd[j] := TtfTextWidth(font, sg[j].Text, fs);
      Inc(tot, wd[j]);
    end;
    if center then
      x := (w - tot) div 2
    else
      x := rx;
    if lay = 2 then   // bố cục "chữ nền màu": một khối nền cho cả dòng (chữ + emoji)
    begin
      pad := fs div 6;
      eBox := eBox + Format(',drawbox=x=%d:y=%d:w=%d:h=%d:color=%s@0.88:t=fill', [x - pad, Y - pad, tot + 2 * pad, lh + pad, th.Panel]);   {noi18n}
    end;
    for j := 0 to High(sg) do
    begin
      if sg[j].IsEmoji then
      begin
        if fl[j] <> '' then
        begin
          SetLength(ovl, Length(ovl) + 1);
          ovl[High(ovl)].F := fl[j];
          ovl[High(ovl)].X := x + gap;
          ovl[High(ovl)].W := wd[j] - 2 * gap;
          ovl[High(ovl)].H := EmojiH(sg[j].Name);
          ovl[High(ovl)].Y := Y + Round(fs * 0.10) + (ew - ovl[High(ovl)].H) div 2;
        end;
      end
      else if Trim(sg[j].Text) <> '' then
      begin
        fn := TextTmp(sg[j].Text, tmps);
        eTxt := eTxt + ',drawtext=expansion=none:textfile=''' + FilterEsc(fn) + '''' + IfThen(font <> '', ':fontfile=''' + FilterEsc(font) + '''', '') +
          Format(':fontsize=%d:fontcolor=%s:x=%d:y=%d:y_align=font', [fs, IfThen(Accent, th.Acc, th.Txt), x, Y]);   {noi18n}
        if lay <> 2 then
          eTxt := eTxt + Format(':borderw=%d:bordercolor=%s@0.9:shadowx=3:shadowy=4:shadowcolor=black@0.45', [Max(3, fs div 14), th.Stroke]);   {noi18n}
      end;
      Inc(x, wd[j]);
    end;
  end;

  { xuống dòng ≤ 3 dòng, mỗi dòng ≤ Chars ký tự (không tính *); cụm *nhấn* bắt đầu dòng mới; từ dài hơn dòng → không vừa }
  { Force: từ dài hơn dòng (link, hashtag dài) bẻ thành nhiều đoạn thay vì báo không vừa }
  function Fit(Chars: Integer; Force: Boolean = False): Boolean;
  var
    ws: TStringArray;
    w0, wd, cur: string;
    st, wa, ca: Boolean;
    u: UnicodeString;
  begin
    lines.Clear;
    accL := nil;
    cur := '';
    ca := False;
    st := False;
    // xuống hàng tay: "Món ngon>Mỗi ngày>Tập 1" → mỗi đoạn giữa dấu > là một dòng, giữ nguyên (chỉ co cỡ chữ cho vừa)
    if Pos('>', t) > 0 then
    begin
      for w0 in t.Split(['>']) do
      begin
        wd := Trim(StringReplace(w0, LineEnding, ' ', [rfReplaceAll]));
        wa := Pos('*', wd) > 0;   // dòng có *…* tô màu nhấn cả dòng
        wd := Trim(StringReplace(wd, '*', '', [rfReplaceAll]));
        if wd = '' then
          Continue;
        if Length(UTF8Decode(wd)) > Chars then
        begin
          if not Force then
            Exit(False);
          wd := UTF8Encode(Copy(UTF8Decode(wd), 1, Chars));   // cỡ nhỏ nhất vẫn quá dài: cắt bớt cuối dòng
        end;
        lines.Add(wd);
        accL := Concat(accL, [wa]);
      end;
      Exit(lines.Count <= maxl);
    end;
    ws := StringReplace(t, LineEnding, ' ', [rfReplaceAll]).Split([' '], TStringSplitOptions.ExcludeEmpty);
    for w0 in ws do
    begin
      wa := st or StartsStr('*', w0);
      if Odd(Length(w0) - Length(StringReplace(w0, '*', '', [rfReplaceAll]))) then
        st := not st;
      wd := StringReplace(w0, '*', '', [rfReplaceAll]);
      if wd = '' then
        Continue;
      if Length(UTF8Decode(wd)) > Chars then
      begin
        if not Force then
          Exit(False);
        u := UTF8Decode(wd);
        while Length(u) > Chars do
        begin
          if cur <> '' then
          begin
            lines.Add(cur);
            accL := Concat(accL, [ca]);
          end;
          cur := UTF8Encode(Copy(u, 1, Chars));
          ca := wa;
          Delete(u, 1, Chars);
        end;
        lines.Add(cur);
        accL := Concat(accL, [ca]);
        cur := '';
        wd := UTF8Encode(u);
        if wd = '' then
          Continue;
      end;
      if (cur <> '') and ((wa <> ca) or (Length(UTF8Decode(cur + ' ' + wd)) > Chars)) then
      begin
        lines.Add(cur);
        accL := Concat(accL, [ca]);
        cur := '';
      end;
      if cur = '' then
      begin
        cur := wd;
        ca := wa;
      end
      else
        cur := cur + ' ' + wd;
    end;
    if cur <> '' then
    begin
      lines.Add(cur);
      accL := Concat(accL, [ca]);
    end;
    Result := lines.Count <= maxl;
  end;

begin
  Result := False;
  Err := '';
  ff := FindTool('ffmpeg');
  if ff = '' then
  begin
    Err := _('Chưa có ffmpeg.');
    Exit;
  end;
  // Tự chọn (ngẫu nhiên): mỗi lần tạo ảnh bìa bốc một chủ đề màu
  if Opts.Theme = THUMB_THEME_RANDOM then
    th := THEMES[Random(THUMB_THEMES)]
  else
    th := THEMES[EnsureRange(Opts.Theme, 0, THUMB_THEMES - 1)];
  shape := ThumbResolveShape(Video, Opts.Shape);
  case shape of
    THUMB_SHAPE_TALL: begin w := 1080; h := 1920; end;
    THUMB_SHAPE_SQUARE: begin w := 1080; h := 1080; end;
  else
    begin w := 1280; h := 720; end;
  end;
  t := Trim(Text);
  lay := Opts.Layout;
  if (lay < 0) or (lay >= THUMB_LAYOUTS) then
    lay := IfThen(t <> '', 1, 0);
  bgIn := False;
  bgAt := -1;
  // vạch ngăn cách (bố cục 1): màu chủ đạo của chính khung hình, chọn ngẫu nhiên trong vài màu nổi bật – khung không màu thì màu nhấn của chủ đề
  lineClr := th.Acc;
  if lay = 1 then
  begin
    lineClr := FrameAccent(ff, Video, At);
    if lineClr = '' then
      lineClr := th.Acc;
    // nền: khung hình khác của video, làm mờ + phủ tối (không còn nền một màu); không có khung khác → chính khung này
    bgAt := BgFrameTime(ff, Video, At);
    if bgAt < 0 then
      bgAt := At;
    bgIn := True;
  end;
  mg := IfThen(shape = THUMB_SHAPE_WIDE, 48, 64);
  // nền mờ tối từ khung hình thứ 2 (input 1): mờ mạnh, giảm bão hoà, phủ đen 45% – chữ trắng viền đen vẫn rõ
  BgChain := Format('[1:v]setpts=PTS-STARTPTS,scale=%d:%d:force_original_aspect_ratio=increase,crop=%d:%d,boxblur=28:3,' +
    'eq=brightness=-0.12:saturation=0.75,drawbox=x=0:y=0:w=iw:h=ih:color=black@0.45:t=fill,setsar=1[bg];', [w, h, w, h]);   {noi18n}
  // ---- nền + khung hình theo bố cục; vùng chữ (rx, rw) – chữ đặt dưới (y0 < 0) hoặc trên
  center := False;
  case lay of
    1:
      if shape = THUMB_SHAPE_WIDE then
      begin
        // chữ lớn bên trái trên nền màu, khung hình chiếm 54% bên phải, vạch màu nhấn ngăn cách
        // setpts=PTS-STARTPTS: nền màu bắt đầu ở 0, khung hình (bản ghi live TS / FLV) có mốc lệch → không đưa về 0 thì
        // khung xuất ra là nền trống, chưa có hình
        vf := Format(BgChain + '[0:v]setpts=PTS-STARTPTS,scale=%d:%d:force_original_aspect_ratio=increase,crop=%d:%d[fg];' +
          '[bg][fg]overlay=%d:0,drawbox=x=%d:y=0:w=10:h=%d:color=%s:t=fill',
          [ w * 54 div 100, h, w * 54 div 100, h, w - w * 54 div 100, w - w * 54 div 100 - 10, h, lineClr]);   {noi18n}
        rx := mg;
        rw := w - w * 54 div 100 - 10 - 2 * mg;
      end
      else
      begin
        // dọc / vuông: chữ trên nền màu, khung hình phía dưới
        vf := Format(BgChain + '[0:v]setpts=PTS-STARTPTS,scale=%d:%d:force_original_aspect_ratio=increase,crop=%d:%d[fg];' +
          '[bg][fg]overlay=0:%d,drawbox=x=0:y=%d:w=%d:h=10:color=%s:t=fill',
          [ w, h * 64 div 100, w, h * 64 div 100, h - h * 64 div 100, h - h * 64 div 100 - 10, w, lineClr]);   {noi18n}
        rx := mg;
        rw := w - 2 * mg;
        center := True;
      end;
    2, 3:
      begin
        // khung hình phủ kín cả ảnh (cắt giữa)
        vf := Format('[0:v]scale=%d:%d:force_original_aspect_ratio=increase,crop=%d:%d,setsar=1', [w, h, w, h]);   {noi18n}
        if lay = 3 then
          vf := vf + Format(',drawbox=x=0:y=0:w=%d:h=%d:color=%s:t=18', [w, h, th.Acc]);   {noi18n}
        rx := mg;
        rw := w - 2 * mg;
        center := lay = 3;
      end;
  else
    begin
      // toàn khung: nền chính nó làm mờ, khung hình vừa khít ở giữa, dải tối phía dưới cho chữ
      vf := Format('[0:v]split[a][b];[a]scale=%d:%d:force_original_aspect_ratio=increase,crop=%d:%d,boxblur=24:2,eq=brightness=-0.08[bg];' +
        '[b]scale=%d:%d:force_original_aspect_ratio=decrease[fg];[bg][fg]overlay=(W-w)/2:(H-h)/2,setsar=1',
        [w, h, w, h, w, h]);   {noi18n}
      rx := mg;
      rw := w - 2 * mg;
    end;
  end;
  if (lay = 0) and (Opts.Layout >= 0) then ;   // (giữ cho rõ: bố cục 0 có chữ dưới)
  font := AssetFile(ResFontHeadBold, 'ChakraPetch-Bold.ttf');   // dòng lệnh không có tài nguyên → phông hệ thống
  fontB := AssetFile(ResFontBodyBold, 'Exo2-Bold.ttf');
  if font = '' then
    font := fontB;
  if font = '' then
    font := SysBoldFont;
  lines := TStringList.Create;
  tmps := TStringList.Create;
  try
    // ---- chữ: cỡ lớn nhất mà ≤ 3 dòng vừa vùng chữ; dòng có *…* tô màu nhấn
    if t <> '' then
    begin
      // cột chữ bên trái (bố cục 1 khổ ngang) cao – cho 4 dòng chữ to; còn lại ≤ 3 dòng
      maxl := IfThen((lay = 1) and (shape = THUMB_SHAPE_WIDE), 4, 3);
      if Pos('>', t) > 0 then   // xuống hàng tay: giữ đủ số dòng người dùng viết (tối đa 5), chữ tự co nhỏ cho vừa
        maxl := Min(5, Max(maxl, Length(t.Split(['>'], TStringSplitOptions.ExcludeEmpty))));
      // bề cao vùng chữ: bố cục 1 dọc / vuông = dải màu phía trên khung hình; còn lại ~ 60% ảnh
      if (lay = 1) and (shape <> THUMB_SHAPE_WIDE) then
        bandH := h - h * 64 div 100 - 10 - 2 * mg div 2
      else
        bandH := h * 60 div 100;
      fs := FSIZES[High(FSIZES)];
      for i := 0 to High(FSIZES) do
      begin
        k := FSIZES[i] * IfThen(shape = THUMB_SHAPE_WIDE, 1, 3) div IfThen(shape = THUMB_SHAPE_WIDE, 1, 2);   // dọc / vuông: chữ to hơn
        maxc := Max(6, Trunc(rw / (k * 0.53)));
        // vừa bề ngang VÀ bề cao vùng chữ (ảnh vuông bố cục 1: dải chữ chỉ ~1/3 ảnh)
        if Fit(maxc) and (lines.Count * Round(k * 1.14) <= bandH) then
        begin
          fs := k;
          Break;
        end;
      end;
      if (lines.Count = 0) or (fs = FSIZES[High(FSIZES)]) and not Fit(Max(6, Trunc(rw / (fs * 0.53)))) then
        Fit(Max(6, Trunc(rw / (fs * 0.53))), True);   // cỡ nhỏ nhất vẫn không vừa: bẻ từ dài, cắt dòng thừa
      while lines.Count > maxl do
      begin
        lines.Delete(lines.Count - 1);
        SetLength(accL, lines.Count);
      end;
      n := lines.Count;
      lh := Round(fs * 1.14);
      anyEmoji := False;
      eBox := '';
      eTxt := '';
      for i := 0 to n - 1 do
        if HasEmoji(lines[i]) then
          anyEmoji := True;
      // phông không đo được (CLI dùng phông hệ thống, .ttc…) → không đặt được emoji đúng chỗ: bỏ emoji, vẽ chữ như thường
      if anyEmoji and not TtfUsable(font) then
      begin
        anyEmoji := False;
        for i := 0 to n - 1 do
          lines[i] := StripEmoji(lines[i]);
      end;
      acc := accL;
      // vị trí khối chữ
      case lay of
        1:
          if shape = THUMB_SHAPE_WIDE then
            y0 := (h - n * lh) div 2
          else
            y0 := (h - h * 64 div 100 - n * lh) div 2;
        3: y0 := mg + 24;
      else
        y0 := h - mg - n * lh;
      end;
      if lay = 0 then   // dải tối sau khối chữ (bố cục toàn khung)
        vf := vf + Format(',drawbox=x=0:y=%d:w=%d:h=%d:color=black@0.5:t=fill', [Max(0, y0 - mg div 2), w, h - Max(0, y0 - mg div 2)]);   {noi18n}
      for i := 0 to n - 1 do
      begin
        // dòng có emoji: chữ vẽ từng đoạn (drawtext), emoji dán hình màu Noto đúng chỗ (tva_emoji) – phông chữ không có emoji → ô vuông
        if anyEmoji then
        begin
          EmojiLine(lines[i], acc[i], y0 + i * lh);
          Continue;
        end;
        ln := TextTmp(lines[i], tmps);
        if center then
          tx := '(w-text_w)/2'
        else
          tx := IntToStr(rx);
        vf := vf + ',drawtext=expansion=none:textfile=''' + FilterEsc(ln) + '''' + IfThen(font <> '', ':fontfile=''' + FilterEsc(font) + '''', '') +
          Format(':fontsize=%d:fontcolor=%s:x=%s:y=%d', [fs, IfThen(acc[i], th.Acc, th.Txt), tx, y0 + i * lh]);   {noi18n}
        if lay = 2 then
          vf := vf + Format(':box=1:boxcolor=%s@0.88:boxborderw=%d', [th.Panel, fs div 6])   {noi18n}
        else
          vf := vf + Format(':borderw=%d:bordercolor=%s@0.9:shadowx=3:shadowy=4:shadowcolor=black@0.45', [Max(3, fs div 14), th.Stroke]);   {noi18n}
      end;
      // dòng có emoji: mọi khối nền trước rồi mới tới chữ (khối dòng dưới không che đuôi chữ g / p dòng trên)
      vf := vf + eBox + eTxt;
    end;
    // ---- nhãn góc (LIVE, MỚI…) – góc trên phải, nền màu nhấn
    badge := '';
    if Trim(Opts.Badge) <> '' then
    begin
      ln := TextTmp(UpperCase(Trim(Opts.Badge)), tmps);
      k := IfThen(shape = THUMB_SHAPE_WIDE, 44, 60);
      badge := ',drawtext=expansion=none:textfile=''' + FilterEsc(ln) + '''' + IfThen(font <> '', ':fontfile=''' + FilterEsc(font) + '''', '') +
        Format(':fontsize=%d:fontcolor=%s:box=1:boxcolor=%s:boxborderw=%d:x=w-text_w-%d:y=%d',
        [k, th.AccTxt, th.Acc, k div 3, mg + k div 3, mg div 2 + k div 3]);   {noi18n}
    end;
    // hình emoji: thêm đầu vào ảnh + overlay đúng chỗ
    args := ['-hide_banner', '-loglevel', 'error', '-ss', FormatFloat('0.###', At, DotFmt), '-i', Video];
    if bgIn then   // input 1 = khung hình nền (bố cục 1)
      args := Concat(args, ['-ss', FormatFloat('0.###', bgAt, DotFmt), '-i', Video]);
    for k := 0 to High(ovl) do
      args := Concat(args, ['-i', ovl[k].F]);
    if Length(ovl) > 0 then
    begin
      vf := vf + '[e0]';
      for k := 0 to High(ovl) do
        vf := vf + Format(';[%d:v]scale=%d:%d[ei%d];[e%d][ei%d]overlay=%d:%d', [k + 1 + Ord(bgIn), ovl[k].W, ovl[k].H, k, k, k, ovl[k].X, ovl[k].Y]) +
          IfThen(k < High(ovl), Format('[e%d]', [k + 1]), '');   {noi18n}
    end;
    vf := vf + badge;   // nhãn góc vẽ sau cùng – emoji dòng trên không che nhãn LIVE / MỚI
    k := RunCapture(ff, Concat(args, ['-frames:v', '1', '-filter_complex', vf, '-q:v', '3', '-y', OutJpg]), o, 120000);
    if (k <> 0) and (Pos('y_align', vf) > 0) then   // ffmpeg < 6.1 chưa có y_align – vẽ lại không có (chữ có thể lệch nhẹ)
      k := RunCapture(ff, Concat(args, ['-frames:v', '1', '-filter_complex', StringReplace(vf, ':y_align=font', '', [rfReplaceAll]),
        '-q:v', '3', '-y', OutJpg]), o, 120000);
    if k <> 0 then
    begin
      Err := Trim(o);
      if Err = '' then
        Err := _('ffmpeg không tạo được ảnh bìa.');
      Exit;
    end;
  finally
    for ln in tmps do
      DeleteFile(ln);
    tmps.Free;
    lines.Free;
  end;
  Result := FileExists(OutJpg);
  if not Result then
    Err := _('ffmpeg không tạo được ảnh bìa.');
end;

function MakeAutoThumbEx(const Video, Text: string; const Opts: TThumbOpts; const OutJpg: string; out Err: string): Boolean;
var
  p: TThumbPick;
begin
  Result := ThumbBestTime(Video, p, Err) and ThumbRenderEx(Video, p.At, Text, Opts, OutJpg, Err);
end;

function ThumbVariants(const Video, Text: string; const Opts: TThumbOpts; const Dir: string; N: Integer;
  out Files: TStringArray; out Err: string): Boolean;
var
  times: TThumbTimes;
  o: TThumbOpts;
  lays: array of Integer;
  i, k, l0: Integer;
  f, e: string;
begin
  Files := nil;
  Result := ThumbTopTimes(Video, 3, times, Err);
  if not Result then
    Exit;
  ForceDirectories(Dir);
  // bố cục ưu tiên: đã chọn (hoặc tự chọn) trước, rồi các bố cục còn lại
  l0 := Opts.Layout;
  if (l0 < 0) or (l0 >= THUMB_LAYOUTS) then
    l0 := IfThen(Trim(Text) <> '', 1, 0);
  lays := [l0];
  for i := 0 to THUMB_LAYOUTS - 1 do
    if i <> l0 then
      lays := Concat(lays, [i]);
  // khung đẹp nhất × mọi bố cục, rồi khung thứ 2, 3 với 2 bố cục đầu
  k := 0;
  for i := 0 to High(times) do
    for l0 in lays do
    begin
      if (i > 0) and (l0 <> lays[0]) and (l0 <> lays[1]) then
        Continue;
      if Length(Files) >= N then
        Break;
      o := Opts;
      o.Layout := l0;
      f := IncludeTrailingPathDelimiter(Dir) + Format('thumb-%d.jpg', [k]);
      Inc(k);
      if ThumbRenderEx(Video, times[i], Text, o, f, e) then
        Files := Concat(Files, [f])
      else
        Err := e;
    end;
  Result := Length(Files) > 0;
end;

end.
