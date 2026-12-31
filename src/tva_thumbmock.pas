{ tVideoAuto – ô xem trước bố cục ảnh bìa (vẽ tay, tức thì – không cần video, không gọi ffmpeg): chủ đề màu, bố cục,
  khổ ảnh, chữ (dấu > xuống hàng, *chữ* màu nhấn, {title} → "Tiêu đề video"), nhãn góc. Khung hình video được vẽ minh hoạ
  (trời, đồi, người); ảnh thật dùng khung hình đẹp nhất của video. Dùng ở hộp sửa quy tắc (tva_dialogs.EditRule). }
unit tva_thumbmock;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Graphics, Controls, ExtCtrls;

type
  TThumbMock = class(TPaintBox)
  private
    FTheme, FLayout, FShape: Integer;
    FText, FBadge: string;
    FRandTheme: Integer;
    FFrame, FDark: TBitmap;   // khung hình thật (tuỳ chọn) + bản nhỏ mờ tối cho nền
    FNote: string;
    procedure DoPaint(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { dùng khung hình thật của video (ảnh JPG / PNG) thay hình minh hoạ; '' = bỏ }
    procedure SetFrameFile(const F: string);
    { chữ dưới ô – '' = chú thích mặc định }
    property Note: string read FNote write FNote;
    { Theme: 0…THUMB_THEMES (= Tự chọn); Layout: -1 tự chọn, 0…3; Shape: 0 tự động · 1 ngang · 2 dọc · 3 vuông }
    procedure SetOpts(ATheme, ALayout, AShape: Integer; const AText, ABadge: string);
  end;

implementation

uses
  Math, StrUtils, LazUTF8, tva_ui, tva_brand, tva_thumb, tva_i18n;

function HexC(const H: string): TColor;
var
  v: Integer;
begin
  v := StrToIntDef('$' + Copy(H, 3, 6), 0);
  Result := RGBToColor((v shr 16) and $FF, (v shr 8) and $FF, v and $FF);
end;

function Mix(A, B: TColor; T: Double): TColor;
var
  ra, ga, ba, rb, gb, bb: Byte;
begin
  RedGreenBlue(ColorToRGB(A), ra, ga, ba);
  RedGreenBlue(ColorToRGB(B), rb, gb, bb);
  Result := RGBToColor(Round(ra + (rb - ra) * T), Round(ga + (gb - ga) * T), Round(ba + (bb - ba) * T));
end;

constructor TThumbMock.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FLayout := -1;
  FRandTheme := Random(THUMB_THEMES);
  OnPaint := @DoPaint;
end;

destructor TThumbMock.Destroy;
begin
  FFrame.Free;
  FDark.Free;
  inherited Destroy;
end;

procedure TThumbMock.SetFrameFile(const F: string);
var
  pic: TPicture;
  x, y: Integer;
begin
  FreeAndNil(FFrame);
  FreeAndNil(FDark);
  if (F <> '') and FileExists(F) then
  begin
    pic := TPicture.Create;
    try
      try
        pic.LoadFromFile(F);
        FFrame := TBitmap.Create;
        FFrame.SetSize(pic.Width, pic.Height);
        FFrame.Canvas.Draw(0, 0, pic.Graphic);
        // nền "khung khác làm mờ tối": thu rất nhỏ (phóng lại thành mờ) + giảm màu + tối như ảnh thật (phủ đen 45%)
        FDark := TBitmap.Create;
        FDark.SetSize(24, 14);
        FDark.Canvas.StretchDraw(Rect(0, 0, 24, 14), FFrame);
        for y := 0 to 13 do
          for x := 0 to 23 do
            FDark.Canvas.Pixels[x, y] := Mix(Mix(FDark.Canvas.Pixels[x, y], RGBToColor(110, 110, 110), 0.25), clBlack, 0.55);
      except
        FreeAndNil(FFrame);
        FreeAndNil(FDark);
      end;
    finally
      pic.Free;
    end;
  end;
  Invalidate;
end;

procedure TThumbMock.SetOpts(ATheme, ALayout, AShape: Integer; const AText, ABadge: string);
begin
  if (ATheme = THUMB_THEME_RANDOM) and ((ATheme <> FTheme) or (ALayout <> FLayout) or (AShape <> FShape)) then
    FRandTheme := Random(THUMB_THEMES);   // Tự chọn: mỗi lần đổi lựa chọn bốc bộ màu khác – thấy được màu đổi theo video
  FTheme := ATheme;
  FLayout := ALayout;
  FShape := AShape;
  FText := AText;
  FBadge := ABadge;
  Invalidate;
end;

procedure TThumbMock.DoPaint(Sender: TObject);
var
  cv: TCanvas;
  W, H, ox, oy, iw, ih, lay, th, i, y, fs, lh, tw, k: Integer;
  cTxt, cAcc, cPanel: string;
  ct, ca, cp: TColor;
  r, img, txtR: TRect;
  lines: TStringList;
  acc: array of Boolean;
  t, cap, wd: string;
  center: Boolean;

  { vùng cắt giữa của ảnh nguồn SW×SH để phủ kín khung DW×DH (giữ tỉ lệ) }
  function CoverSrc(SW, SH, DW, DH: Integer): TRect;
  var
    cw, ch: Integer;
  begin
    if (DW <= 0) or (DH <= 0) then
      Exit(Rect(0, 0, SW, SH));
    if SW * DH > SH * DW then
    begin
      cw := SH * DW div DH;
      Result := Rect((SW - cw) div 2, 0, (SW - cw) div 2 + cw, SH);
    end
    else
    begin
      ch := SW * DH div DW;
      Result := Rect(0, (SH - ch) div 2, SW, (SH - ch) div 2 + ch);
    end;
  end;

  { khung hình minh hoạ trong R: trời → đồi → người; Dark = làm mờ tối (nền) }
  procedure Scene(const R: TRect; Dark: Boolean);
  var
    yy, hh, cx, cy, rad: Integer;
    c: TColor;
  begin
    hh := Max(1, R.Bottom - R.Top);
    if FFrame <> nil then
    begin
      if Dark then
        cv.StretchDraw(R, FDark)
      else
        cv.CopyRect(R, FFrame.Canvas, CoverSrc(FFrame.Width, FFrame.Height, R.Right - R.Left, hh));
      Exit;
    end;
    for yy := R.Top to R.Bottom - 1 do
    begin
      if yy < R.Top + hh * 62 div 100 then
        c := Mix(RGBToColor(96, 165, 250), RGBToColor(253, 186, 116), (yy - R.Top) / (hh * 0.62))
      else
        c := Mix(RGBToColor(74, 160, 96), RGBToColor(34, 90, 60), (yy - R.Top - hh * 0.62) / (hh * 0.38));
      if Dark then
        c := Mix(Mix(c, RGBToColor(120, 120, 120), 0.45), clBlack, 0.5);
      cv.Pen.Color := c;
      cv.Line(R.Left, yy, R.Right, yy);
    end;
    if Dark then
      Exit;
    // mặt trời + người (khối đầu / thân) cho dễ hình dung "khung hình"
    rad := Max(3, Min(R.Right - R.Left, hh) div 10);
    cv.Brush.Color := RGBToColor(254, 240, 138);
    cv.Pen.Color := cv.Brush.Color;
    cv.Ellipse(R.Right - rad * 3, R.Top + rad, R.Right - rad, R.Top + rad * 3);
    cx := R.Left + (R.Right - R.Left) * 55 div 100;
    cy := R.Top + hh * 50 div 100;
    cv.Brush.Color := RGBToColor(30, 41, 59);
    cv.Pen.Color := cv.Brush.Color;
    cv.Ellipse(cx - rad, cy - rad * 2, cx + rad, cy);
    cv.RoundRect(cx - rad * 2, cy + rad div 3, cx + rad * 2, R.Bottom, rad, rad);
  end;

  procedure TextOutStroke(X, Yy: Integer; const S: string; C: TColor);
  var
    dx, dy, b: Integer;
  begin
    cv.Brush.Style := bsClear;
    b := Max(1, fs div 9);
    cv.Font.Color := clBlack;
    for dx := -b to b do
      for dy := -b to b do
        if (dx <> 0) or (dy <> 0) then
          cv.TextOut(X + dx, Yy + dy, S);
    cv.Font.Color := C;
    cv.TextOut(X, Yy, S);
    cv.Brush.Style := bsSolid;
  end;

  procedure PrepLines(MaxW: Integer);
  var
    part, w0, cur: string;
    a, wa: Boolean;
  begin
    lines.Clear;
    acc := nil;
    if t = '' then
      Exit;
    if Pos('>', t) > 0 then
    begin
      for part in t.Split(['>']) do
        if Trim(StringReplace(part, '*', '', [rfReplaceAll])) <> '' then
        begin
          lines.Add(Trim(StringReplace(part, '*', '', [rfReplaceAll])));
          acc := Concat(acc, [Pos('*', part) > 0]);
        end;
      Exit;
    end;
    cur := '';
    a := False;
    for w0 in t.Split([' '], TStringSplitOptions.ExcludeEmpty) do
    begin
      wa := Pos('*', w0) > 0;
      if (cur <> '') and ((cv.TextWidth(cur + ' ' + StringReplace(w0, '*', '', [rfReplaceAll])) > MaxW) or (wa <> a)) then
      begin
        lines.Add(cur);
        acc := Concat(acc, [a]);
        cur := '';
      end;
      if cur = '' then
        a := wa;
      cur := Trim(cur + ' ' + StringReplace(w0, '*', '', [rfReplaceAll]));
    end;
    if cur <> '' then
    begin
      lines.Add(cur);
      acc := Concat(acc, [a]);
    end;
  end;

  { chữ trong TR: cỡ lớn nhất cho ≤ 4 dòng vừa khung; Center = canh giữa; Bottom = dồn đáy }
  procedure DrawText(const TR: TRect; Center, Bottom, OnPanel: Boolean);
  var
    j, x, maxW: Integer;
  begin
    if t = '' then
      Exit;
    maxW := TR.Right - TR.Left;
    cv.Font.Name := UIFontHead;
    cv.Font.Style := [fsBold];
    fs := Max(6, (TR.Bottom - TR.Top) div 4);
    repeat
      cv.Font.Height := -fs;
      PrepLines(maxW);
      lh := Round(fs * 1.15);
      tw := 0;
      for j := 0 to lines.Count - 1 do
        tw := Max(tw, cv.TextWidth(lines[j]));
      if (tw <= maxW) and (lines.Count * lh <= TR.Bottom - TR.Top) and (lines.Count <= 5) then
        Break;
      Dec(fs);
    until fs <= 6;
    if Bottom then
      y := TR.Bottom - lines.Count * lh
    else if Center then
      y := TR.Top + (TR.Bottom - TR.Top - lines.Count * lh) div 2
    else
      y := TR.Top + (TR.Bottom - TR.Top - lines.Count * lh) div 2;
    if OnPanel then
    begin
      cv.Brush.Color := cp;
      cv.Pen.Color := cp;
      cv.FillRect(Rect(TR.Left - fs div 3, y - fs div 5, TR.Left + tw + fs div 3, y + lines.Count * lh + fs div 6));
    end;
    for j := 0 to lines.Count - 1 do
    begin
      x := TR.Left;
      if Center then
        x := TR.Left + (maxW - cv.TextWidth(lines[j])) div 2;
      if OnPanel then
      begin
        cv.Brush.Style := bsClear;
        cv.Font.Color := IfThen(acc[j], ca, ct);
        cv.TextOut(x, y + j * lh, lines[j]);
        cv.Brush.Style := bsSolid;
      end
      else
        TextOutStroke(x, y + j * lh, lines[j], IfThen(acc[j], ca, ct));
    end;
  end;

begin
  cv := Canvas;
  cv.Brush.Color := clWhite;
  cv.FillRect(0, 0, Width, Height);
  // khổ ảnh (Tự động: vẽ ngang – video dọc ngắn sẽ ra dọc, ghi ở chú thích)
  case FShape of
    2: begin iw := 9; ih := 16; end;
    3: begin iw := 1; ih := 1; end;
  else
    begin iw := 16; ih := 9; end;
  end;
  H := Height - S(34);
  W := Round(H * iw / ih);
  if W > Width - S(8) then
  begin
    W := Width - S(8);
    H := Round(W * ih / iw);
  end;
  ox := (Width - W) div 2;
  oy := 0;
  img := Rect(ox, oy, ox + W, oy + H);
  if FTheme = THUMB_THEME_RANDOM then th := FRandTheme else th := FTheme;
  ThumbThemeColors(th, cTxt, cAcc, cPanel);
  ct := HexC(cTxt);
  ca := HexC(cAcc);
  cp := HexC(cPanel);
  t := Trim(FText);
  t := StringReplace(t, '{title}', _('Tiêu đề video'), [rfReplaceAll, rfIgnoreCase]);
  while (Pos('{', t) > 0) and (PosEx('}', t, Pos('{', t)) > 0) do
    t := Copy(t, 1, Pos('{', t) - 1) + '…' + Copy(t, PosEx('}', t, Pos('{', t)) + 1, MaxInt);   {noi18n}
  lay := FLayout;
  if (lay < 0) or (lay >= THUMB_LAYOUTS) then
    lay := IfThen(t <> '', 1, 0);
  lines := TStringList.Create;
  try
    k := Max(4, W div 32);   // lề
    center := False;
    case lay of
      1:
        if iw > ih then
        begin
          // nền chữ = khung khác làm mờ tối · khung hình 54% bên phải · vạch màu nhấn
          Scene(Rect(ox, oy, ox + W, oy + H), True);
          r := Rect(ox + W - W * 54 div 100, oy, ox + W, oy + H);
          Scene(r, False);
          cv.Brush.Color := ca;
          cv.FillRect(Rect(r.Left - Max(2, W div 120), oy, r.Left, oy + H));
          txtR := Rect(ox + k, oy + k, r.Left - k, oy + H - k);
        end
        else
        begin
          Scene(Rect(ox, oy, ox + W, oy + H), True);
          r := Rect(ox, oy + H - H * 64 div 100, ox + W, oy + H);
          Scene(r, False);
          cv.Brush.Color := ca;
          cv.FillRect(Rect(ox, r.Top - Max(2, H div 120), ox + W, r.Top));
          txtR := Rect(ox + k, oy + k, ox + W - k, r.Top - k);
          center := True;
        end;
      2, 3:
        begin
          Scene(img, False);
          if lay = 3 then
          begin
            cv.Brush.Color := ca;
            cv.FillRect(Rect(ox, oy, ox + W, oy + Max(2, W div 70)));
            cv.FillRect(Rect(ox, oy + H - Max(2, W div 70), ox + W, oy + H));
            cv.FillRect(Rect(ox, oy, ox + Max(2, W div 70), oy + H));
            cv.FillRect(Rect(ox + W - Max(2, W div 70), oy, ox + W, oy + H));
            txtR := Rect(ox + k * 2, oy + k * 2, ox + W - k * 2, oy + H * 45 div 100);
            center := True;
          end
          else
            txtR := Rect(ox + k * 2, oy + H * 50 div 100, ox + W - k * 2, oy + H - k * 2);
        end;
    else
      begin
        // toàn khung: nền chính nó làm mờ, khung hình vừa khít, chữ dưới
        Scene(img, True);
        r := Rect(ox + W div 10, oy + H div 10, ox + W - W div 10, oy + H - H div 10);
        Scene(r, False);
        txtR := Rect(ox + k, oy + H * 55 div 100, ox + W - k, oy + H - k);
      end;
    end;
    // chừa chỗ nhãn góc (trên phải) nếu vùng chữ chạm tới đó
    if (Trim(FBadge) <> '') and (txtR.Top < oy + k + Max(7, H div 14) + k) and (txtR.Right > ox + W div 2) then
      txtR.Top := oy + k + Max(7, H div 14) + k;
    DrawText(txtR, center, lay in [0, 2], lay = 2);
    // nhãn góc
    if Trim(FBadge) <> '' then
    begin
      cv.Font.Name := UIFontHead;
      cv.Font.Style := [fsBold];
      cv.Font.Height := -Max(7, H div 14);
      tw := cv.TextWidth(Trim(FBadge));
      r := Rect(ox + W - k - tw - k, oy + k, ox + W - k, oy + k + Max(7, H div 14) + k div 2);
      cv.Brush.Color := HexC('0xFDE047');
      cv.Pen.Color := cv.Brush.Color;
      cv.RoundRect(r.Left, r.Top, r.Right, r.Bottom, k, k);
      cv.Brush.Style := bsClear;
      cv.Font.Color := HexC('0x0B1220');
      cv.TextOut(r.Left + k div 2, r.Top + k div 4, Trim(FBadge));
      cv.Brush.Style := bsSolid;
    end;
    // khung viền + chú thích
    cv.Brush.Style := bsClear;
    cv.Pen.Color := HexToColor(HexLine);
    cv.Rectangle(img);
    cv.Brush.Style := bsSolid;
    if FNote <> '' then
      cap := FNote
    else
    begin
      cap := _('Xem trước minh hoạ – ảnh thật dùng khung hình đẹp nhất của video.');
      if FTheme = THUMB_THEME_RANDOM then
        cap := cap + ' ' + _('Màu đổi theo từng video.');
      if FShape = 0 then
        cap := cap + ' ' + _('Short dọc ra ảnh dọc.');
    end;
    cv.Font.Name := UIFontBody;
    cv.Font.Style := [];
    cv.Font.Height := -S(11);
    cv.Font.Color := HexToColor(HexMuted);
    cv.Brush.Style := bsClear;
    // tự xuống dòng theo bề rộng ô (≤ 2 dòng)
    lines.Clear;
    t := '';
    for wd in cap.Split([' ']) do
      if (t <> '') and (cv.TextWidth(t + ' ' + wd) > Width) then
      begin
        lines.Add(t);
        t := wd;
      end
      else
        t := Trim(t + ' ' + wd);
    if t <> '' then
      lines.Add(t);
    for i := 0 to Min(1, lines.Count - 1) do
      cv.TextOut(Max(0, (Width - cv.TextWidth(lines[i])) div 2), oy + H + S(3) + i * S(14), lines[i]);
    cv.Brush.Style := bsSolid;
  finally
    lines.Free;
  end;
end;

end.
