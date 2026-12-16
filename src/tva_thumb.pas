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
{ tách chữ thành ≤ MaxLines dòng, mỗi dòng ≤ Width ký tự (dòng cuối thêm … nếu bị cắt) }
function WrapThumbText(const Text: string; Width, MaxLines: Integer): string;

implementation

uses
  Math, StrUtils, tva_sys, tva_i18n, tva_ffmpeg, tva_highlight, tva_assets;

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

function ThumbBestTime(const Video: string; out Pick: TThumbPick; out Err: string): Boolean;
var
  ff: string;
  dur, t, sc, best: Double;
  i, j, k, u: Integer;
  cand: array of Double;
  mom: array of Boolean;
  score: THlDoubles;
  loud, scene: THlBools;
  e: string;
  used: array of Integer;
  ok: Boolean;
begin
  Result := False;
  Err := '';
  Pick := Default(TThumbPick);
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
  for i := 0 to High(cand) do
  begin
    sc := FrameScore(ff, Video, cand[i]);
    if mom[i] then
      sc := sc * 1.25;
    if sc > best then
    begin
      best := sc;
      Pick.At := cand[i];
      Pick.Score := sc;
      Pick.Moment := mom[i];
    end;
  end;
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
  Result := StringReplace(Result, '''', '\''', [rfReplaceAll]);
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
      sl.Text := WrapThumbText(Text, 22, 3);
      sl.WriteBOM := False;
      sl.SaveToFile(txt, TEncoding.UTF8);
    finally
      sl.Free;
    end;
    font := AssetFile(ResFontBodyBold, 'Exo2-Bold.ttf');   // bản dòng lệnh không có tài nguyên → phông hệ thống (fontconfig)
    vf := vf + ',drawtext=textfile=''' + FilterEsc(txt) + '''' +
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

end.
