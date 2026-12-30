{ tVideoAuto – Dọc 9:16 "tự giữ người nói giữa khung" (bước crop=9:16@auto), không cần AI:
  ffmpeg lấy khung xám thu nhỏ (4 khung / giây, rộng 96 px) → mỗi khung: năng lượng chuyển động theo cột (|khung − khung trước|)
  → tâm vùng chuyển động (có ưu tiên nhẹ về giữa) → làm mượt: vùng chết 6% bề rộng (đứng yên khi người chỉ lắc nhẹ),
  tốc độ lia tối đa 35% bề rộng / giây, gặp chuyển cảnh (cả khung đổi mạnh) thì nhảy ngay → lệnh sendcmd đổi x của crop mỗi 0,1 giây.
  Video đã đủ hẹp (≤ tỉ lệ đích) → không cần (trả False, dùng khung giữa). Không phụ thuộc LCL. }
unit tva_reframe;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

{ Src (đoạn T0 … T0+Dur, Dur ≤ 0 = tới hết) → file lệnh sendcmd + kích thước khung cắt (điểm ảnh của video gốc);
  bộ lọc dùng: sendcmd=f='CmdFile',crop@sc=CropW:CropH:X0:Y0 (thời gian t tính từ đầu đoạn đã cắt) }
function ReframePlan(const Src: string; T0, Dur: Double; RA, RB: Integer; out CmdFile: string;
  out CropW, CropH, X0, Y0: Integer; out Err: string): Boolean;

implementation

uses
  Math, tva_sys;

const
  AW = 96;          // bề rộng khung phân tích
  AFPS = 4;         // khung / giây phân tích
  DEAD = 0.06;      // vùng chết (phần bề rộng video)
  MAXV = 0.35;      // tốc độ lia tối đa (bề rộng / giây)
  CUT_DIFF = 38;    // chênh lệch trung bình mỗi điểm ảnh > 38/255 → chuyển cảnh

function ReframePlan(const Src: string; T0, Dur: Double; RA, RB: Integer; out CmdFile: string;
  out CropW, CropH, X0, Y0: Integer; out Err: string): Boolean;
var
  w, h, ah, n, i, x, y, c, fsz, nf: Integer;
  raw, o, ff, probe: string;
  args: TStringArray;
  fs: TFileStream;
  cur, prev: array of Byte;
  col: array of Double;
  want, pos_, tgt, sum, wsum, e, diff, maxX, step, t, ctr: Double;
  centers: array of Double;
  sl: TStringList;
  k: Integer;
begin
  Result := False;
  CmdFile := '';
  Err := '';
  ff := FindTool('ffmpeg');
  if ff = '' then
  begin
    Err := 'no ffmpeg';
    Exit;
  end;
  // kích thước hiển thị của video gốc
  if RunCapture(FindTool('ffprobe'), ['-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=width,height',
    '-of', 'csv=p=0:s=x', Src], probe, 30000) <> 0 then
  begin
    Err := Trim(probe);
    Exit;
  end;
  probe := Trim(probe);
  w := StrToIntDef(Copy(probe, 1, Pos('x', probe) - 1), 0);
  h := StrToIntDef(Copy(probe, Pos('x', probe) + 1, 10), 0);
  if (w <= 0) or (h <= 0) or (RA <= 0) or (RB <= 0) then
    Exit;
  CropW := Trunc(Min(w, h * RA / RB) / 2) * 2;
  CropH := Trunc(Min(h, w * RB / RA) / 2) * 2;
  X0 := (w - CropW) div 2;
  Y0 := (h - CropH) div 2;
  if w - CropW < w * 0.08 then
    Exit;   // gần như không phải cắt ngang – khung giữa là đủ
  ah := Max(2, Round(AW * h / w / 2) * 2);
  raw := DataDir + 'reframe-' + IntToHex(GetTickCount64 and $FFFFFF, 6) + IntToHex(Random($FFFF), 4) + '.gray';
  try
    args := ['-y', '-loglevel', 'error'];
    if T0 > 0 then
      args := Concat(args, ['-ss', FloatToStrF(T0, ffFixed, 10, 3, DotFmt)]);
    args := Concat(args, ['-i', Src]);
    if Dur > 0 then
      args := Concat(args, ['-t', FloatToStrF(Dur, ffFixed, 10, 3, DotFmt)]);
    args := Concat(args, ['-an', '-vf', Format('fps=%d,scale=%d:%d,format=gray', [AFPS, AW, ah]), '-f', 'rawvideo', raw]);
    if (RunCapture(ff, args, o, 0) <> 0) or not FileExists(raw) then
    begin
      Err := Trim(o);
      Exit;
    end;
    fsz := AW * ah;
    SetLength(cur, fsz);
    SetLength(prev, fsz);
    SetLength(col, AW);
    centers := nil;
    fs := TFileStream.Create(raw, fmOpenRead or fmShareDenyNone);
    try
      nf := fs.Size div fsz;
      if nf < 2 then
        Exit;
      SetLength(centers, nf);
      maxX := w - CropW;
      pos_ := maxX / 2;   // vị trí hiện tại (x trái của khung cắt, điểm ảnh gốc)
      want := pos_;
      step := MAXV * w / AFPS;   // bước lia tối đa mỗi khung phân tích
      // lượt đầu (≤ 3 giây): tìm vị trí người nói ngay từ đầu – khung bắt đầu đúng chỗ, không lia từ giữa sang
      fs.ReadBuffer(prev[0], fsz);
      for i := 1 to Min(nf - 1, 3 * AFPS) do
      begin
        fs.ReadBuffer(cur[0], fsz);
        sum := 0;
        wsum := 0;
        for x := 0 to AW - 1 do
        begin
          e := 0;
          for y := 0 to ah - 1 do
          begin
            c := Abs(Integer(cur[y * AW + x]) - Integer(prev[y * AW + x]));
            if c > 12 then
              e := e + c;
          end;
          e := Sqr(e);
          sum := sum + e * (x + 0.5);
          wsum := wsum + e;
        end;
        if wsum > fsz * 4 then
        begin
          pos_ := EnsureRange(sum / wsum / AW * w - CropW / 2, 0, maxX);
          want := pos_;
          Break;
        end;
        Move(cur[0], prev[0], fsz);
      end;
      fs.Position := 0;
      fs.ReadBuffer(prev[0], fsz);
      centers[0] := pos_;
      for i := 1 to nf - 1 do
      begin
        fs.ReadBuffer(cur[0], fsz);
        for x := 0 to AW - 1 do
          col[x] := 0;
        diff := 0;
        for y := 0 to ah - 1 do
          for x := 0 to AW - 1 do
          begin
            c := Abs(Integer(cur[y * AW + x]) - Integer(prev[y * AW + x]));
            diff := diff + c;
            if c > 12 then   // bỏ nhiễu nén
              col[x] := col[x] + c;
          end;
        diff := diff / fsz;
        // tâm vùng chuyển động: trọng số năng lượng², nhân ưu tiên nhẹ về giữa (người nói thường gần giữa)
        sum := 0;
        wsum := 0;
        for x := 0 to AW - 1 do
        begin
          e := Sqr(col[x]) * (1 - 0.35 * Abs((x + 0.5) / AW - 0.5) * 2);
          sum := sum + e * (x + 0.5);
          wsum := wsum + e;
        end;
        if wsum > fsz * 4 then
        begin
          ctr := sum / wsum / AW * w;                     // tâm trên video gốc
          tgt := EnsureRange(ctr - CropW / 2, 0, maxX);   // x trái để tâm khung = tâm chuyển động
          // làm mượt mục tiêu (≈ 1 giây) – không giật theo từng khung
          want := want + (tgt - want) * 0.35;
        end;
        if diff > CUT_DIFF then
        begin
          // chuyển cảnh: nhảy ngay tới mục tiêu mới (không lia qua giữa hai cảnh)
          if wsum > fsz * 4 then
            want := EnsureRange(sum / wsum / AW * w - CropW / 2, 0, maxX);
          pos_ := want;
        end
        else if Abs(want - pos_) > DEAD * w then
          pos_ := pos_ + EnsureRange(want - pos_, -step, step);
        centers[i] := pos_;
        Move(cur[0], prev[0], fsz);
      end;
    finally
      fs.Free;
    end;
    // lệnh sendcmd mỗi 0,1 giây (nội suy tuyến tính giữa các khung phân tích) – x chẵn
    CmdFile := ChangeFileExt(raw, '.cmd');
    sl := TStringList.Create;
    try
      k := 0;
      t := 0;
      while t < nf / AFPS do
      begin
        i := Min(nf - 1, Trunc(t * AFPS));
        e := centers[i];
        if i + 1 < nf then
          e := e + (centers[i + 1] - centers[i]) * (t * AFPS - i);
        x := EnsureRange(Round(e / 2) * 2, 0, w - CropW);
        sl.Add(Format('%s crop@sc x %d;', [FloatToStrF(t, ffFixed, 10, 2, DotFmt), x]));   {noi18n}
        Inc(k);
        t := k / 10;
      end;
      sl.SaveToFile(CmdFile);
    finally
      sl.Free;
    end;
    X0 := EnsureRange(Round(centers[0] / 2) * 2, 0, w - CropW);
    Result := True;
  finally
    DeleteFile(raw);
  end;
end;

end.
