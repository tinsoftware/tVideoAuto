{ tVideoAuto – hộp Thống kê (Lịch sử › Thống kê): số video đã tải / đã đăng, cột theo nền tảng, YouTube lượt xem
  (trung bình 24 giờ / 7 ngày, 5 video nhiều nhất), theo kênh, 8 tuần gần nhất; chọn khoảng 7 / 30 / 90 ngày / mọi thời gian;
  nút Xuất CSV… (tva_stats.StatsCsv). Dữ liệu tính từ Lịch sử đã nạp – không gọi mạng. Chụp ảnh: TVA_DLG=stats. }
unit tva_statsdlg;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, ExtCtrls, Dialogs, StdCtrls, tva_field, tva_history;

procedure StatsDialog(AOwner: TComponent; const Items: THistItems);

implementation

uses
  Math, StrUtils, LazUTF8, tva_i18n, tva_ui, tva_brand, tva_combo, tva_dialogs, tva_stats;

const
  PERIODS: array[0..3] of Integer = (7, 30, 90, 0);

type
  TStatsHost = class(TComponent)
  public
    Items: THistItems;
    St: TStats;
    Pb: TPaintBox;
    Cb: TTvaCombo;
    procedure PeriodChange(Sender: TObject);
    procedure Paint(Sender: TObject);
    function NeedHeight: Integer;
  end;

function Fmt(N: Int64): string;
begin
  Result := FormatFloat('#,##0', N);
end;

function AvgS(Sum: Int64; N: Integer): string;
begin
  if N = 0 then
    Result := '–'
  else
    Result := Fmt(Round(Sum / N));
end;

procedure TStatsHost.PeriodChange(Sender: TObject);
begin
  St := StatsBuild(Items, PERIODS[Max(0, Cb.ItemIndex)], Now);
  Pb.Height := NeedHeight;
  Pb.Invalidate;
end;

function TStatsHost.NeedHeight: Integer;
begin
  Result := S(96) + S(30) + Max(1, Length(St.Plats)) * S(26) + S(30) + S(56) + Max(1, Length(St.Top)) * S(22) +
    S(30) + Min(10, Max(1, Length(St.Chans))) * S(22) + S(30) + S(108) + S(10);
end;

procedure TStatsHost.Paint(Sender: TObject);
var
  cv: TCanvas;
  w, y, i, x, bw, mx, colW: Integer;
  r: TRect;
  t: string;

  procedure TX(X0, Y0: Integer; const T: string);
  begin
    cv.Brush.Style := bsClear;
    cv.TextOut(X0, Y0, T);
    cv.Brush.Style := bsSolid;
  end;

  procedure Head(const T: string);
  begin
    Inc(y, S(8));
    cv.Font.Name := UIFontHead;
    cv.Font.Size := FS(10);
    cv.Font.Style := [fsBold];
    cv.Font.Color := HexToColor(HexInk);
    TX(0, y, T);
    Inc(y, S(22));
    cv.Font.Name := UIFontBody;
    cv.Font.Style := [];
    cv.Font.Size := FS(9);
  end;

  procedure Card(X0, W0: Integer; const Big, Small: string; const Clr: string);
  begin
    cv.Brush.Color := HexToColor(HexSoft);
    cv.Pen.Color := HexToColor(HexLine);
    cv.RoundRect(X0, y, X0 + W0, y + S(80), S(10), S(10));
    cv.Brush.Style := bsClear;
    cv.Font.Name := UIFontHead;
    cv.Font.Size := FS(18);
    cv.Font.Style := [fsBold];
    cv.Font.Color := HexToColor(Clr);
    TX(X0 + S(14), y + S(8), Big);
    cv.Font.Name := UIFontBody;
    cv.Font.Size := FS(9);
    cv.Font.Style := [];
    cv.Font.Color := HexToColor(HexMuted);
    TX(X0 + S(14), y + S(52), Small);
    cv.Brush.Style := bsSolid;
  end;

  function Fit(const T: string; MaxW: Integer): string;
  begin
    Result := T;
    if cv.TextWidth(Result) <= MaxW then
      Exit;
    while (Length(Result) > 1) and (cv.TextWidth(Result + '…') > MaxW) do
      Result := UTF8Copy(Result, 1, UTF8Length(Result) - 1);
    Result := Result + '…';
  end;

begin
  cv := Pb.Canvas;
  w := Pb.Width;
  cv.Brush.Color := clWhite;
  cv.FillRect(0, 0, w, Pb.Height);
  y := 0;
  // 3 thẻ số
  colW := (w - S(24)) div 3;
  Card(0, colW, Fmt(St.Downloaded), _('video đã tải / ghi'), HexInk);
  Card(colW + S(12), colW, Fmt(St.Posted), _('video đã đăng (≥ 1 nơi)'), HexMy);
  Card(2 * (colW + S(12)), colW, AvgS(St.YtSum1, St.YtN1), _('lượt xem TB sau 24 giờ (YouTube)'), HexPrimary);
  Inc(y, S(88));

  Head(_('Theo nền tảng – số video đã đăng'));
  mx := 1;
  for i := 0 to High(St.Plats) do
    mx := Max(mx, St.Plats[i].Posted);
  if Length(St.Plats) = 0 then
  begin
    cv.Font.Color := HexToColor(HexMuted);
    TX(0, y + S(4), _('Chưa có video nào được đăng trong khoảng này.'));
    Inc(y, S(26));
  end;
  for i := 0 to High(St.Plats) do
  begin
    cv.Font.Color := HexToColor(HexText);
    TX(0, y + S(4), Fit(St.Plats[i].Name, S(130)));
    bw := Round((w - S(200)) * St.Plats[i].Posted / mx);
    cv.Brush.Color := HexToColor(HexMy);
    cv.Pen.Color := HexToColor(HexMy);
    cv.RoundRect(S(140), y + S(4), S(140) + Max(S(4), bw), y + S(20), S(6), S(6));
    cv.Brush.Style := bsClear;
    cv.Font.Color := HexToColor(HexInk);
    TX(S(148) + Max(S(4), bw), y + S(4), Fmt(St.Plats[i].Posted));
    cv.Brush.Style := bsSolid;
    Inc(y, S(26));
  end;

  Head(_('YouTube – lượt xem'));
  cv.Font.Color := HexToColor(HexText);
  TX(0, y, Format(_('Trung bình %s sau 24 giờ (%d video đã đo) · %s sau 7 ngày (%d video)'),
    [AvgS(St.YtSum1, St.YtN1), St.YtN1, AvgS(St.YtSum7, St.YtN7), St.YtN7]));
  Inc(y, S(24));
  cv.Font.Color := HexToColor(HexMuted);
  TX(0, y, _('Nền tảng khác chưa cho đọc lượt xem qua API – chỉ đếm số video đã đăng.'));
  Inc(y, S(28));
  if Length(St.Top) = 0 then
  begin
    TX(0, y, _('Chưa có số đo – bật Cài đặt › Tải lên & đăng › Theo dõi sau khi đăng.'));
    Inc(y, S(22));
  end;
  for i := 0 to High(St.Top) do
  begin
    cv.Font.Color := HexToColor(HexText);
    t := Fmt(St.Top[i].Views) + IfThen(St.Top[i].Is7, ' · 7d', ' · 24h');   {noi18n}
    TX(w - cv.TextWidth(t), y, t);
    TX(0, y, Fit(Format('%d. %s', [i + 1, St.Top[i].Title]), w - cv.TextWidth(t) - S(16)));   {noi18n}
    Inc(y, S(22));
  end;

  Head(_('Theo kênh – đã tải · đã đăng · TB 24 giờ'));
  for i := 0 to Min(9, High(St.Chans)) do
  begin
    cv.Font.Color := HexToColor(HexText);
    TX(0, y, Fit(St.Chans[i].Name, w - S(240)));
    t := Fmt(St.Chans[i].Downloaded);
    TX(w - S(170) - cv.TextWidth(t), y, t);
    t := Fmt(St.Chans[i].Posted);
    cv.Font.Color := HexToColor(HexMy);
    TX(w - S(90) - cv.TextWidth(t), y, t);
    t := AvgS(St.Chans[i].YtSum, St.Chans[i].YtN);
    cv.Font.Color := HexToColor(HexPrimary);
    TX(w - cv.TextWidth(t), y, t);
    Inc(y, S(22));
  end;

  Head(_('Video đã đăng 8 tuần gần nhất'));
  mx := 1;
  for i := 0 to 7 do
    mx := Max(mx, St.Weeks[i]);
  bw := (w - S(7) * 8) div 8;
  for i := 7 downto 0 do
  begin
    x := (7 - i) * (bw + S(8));
    r := Rect(x, y + S(78) - Round(S(56) * St.Weeks[i] / mx), x + bw, y + S(78));
    cv.Brush.Color := HexToColor(IfThen(i = 0, HexPrimary, HexLogoBlue));
    cv.Pen.Color := cv.Brush.Color;
    if St.Weeks[i] > 0 then
      cv.FillRect(r);
    cv.Brush.Style := bsClear;
    cv.Font.Color := HexToColor(HexMuted);
    t := IfThen(i = 0, _('tuần này'), Format(_('-%d tuần'), [i]));
    TX(x + (bw - cv.TextWidth(t)) div 2, y + S(82), t);
    t := IntToStr(St.Weeks[i]);
    cv.Font.Color := HexToColor(HexInk);
    TX(x + (bw - cv.TextWidth(t)) div 2, Max(y, r.Top - S(18)), t);
    cv.Brush.Style := bsSolid;
  end;
end;

procedure StatsDialog(AOwner: TComponent; const Items: THistItems);
var
  f: TFieldForm;
  h: TStatsHost;
  sd: TSaveDialog;
  n: Integer;
  err: string;
begin
  f := TFieldForm.CreateDlg(AOwner, _('Thống kê đăng video'), 720);
  h := TStatsHost.Create(f);
  try
    h.Items := Items;
    h.Cb := f.AddCombo(_('Khoảng thời gian'), [_('7 ngày'), _('30 ngày'), _('90 ngày'), _('Mọi thời gian')], 1);
    h.St := StatsBuild(Items, 30, Now);
    h.Pb := TPaintBox.Create(f);
    h.Pb.Parent := f.Box;
    h.Pb.SetBounds(S(20), f.CurY + S(6), f.Box.ClientWidth - S(40), h.NeedHeight);
    h.Pb.Anchors := [akLeft, akTop, akRight];
    h.Pb.OnPaint := @h.Paint;
    f.CurY := h.Pb.Top + h.Pb.Height + S(8);
    h.Cb.OnChange := @h.PeriodChange;
    f.AddNote(_('Tính từ Lịch sử trên máy này. Xuất CSV: mỗi video một dòng (nơi đã đăng, link, lượt xem) – mở bằng Excel / Google Sheets.'), ClrMuted);
    f.Finish;
    TTvaButton(f.OkButton).Caption := _('XUẤT CSV…');
    if f.CancelButton is TTvaButton then
      TTvaButton(f.CancelButton).Caption := _('Đóng');
    if f.ShowModal <> mrOk then
      Exit;
    sd := TSaveDialog.Create(nil);
    try
      sd.Title := _('Xuất CSV');
      sd.Filter := 'CSV (*.csv)|*.csv';   {noi18n}
      sd.DefaultExt := 'csv';   {noi18n}
      sd.FileName := 'tvideoauto-' + FormatDateTime('yyyymmdd', Now) + '.csv';   {noi18n}
      sd.Options := sd.Options + [ofOverwritePrompt];
      if not sd.Execute then
        Exit;
      n := StatsCsv(Items, PERIODS[Max(0, h.Cb.ItemIndex)], Now, sd.FileName, err);
      if n < 0 then
        MessageDlg(AppName, err, mtWarning, [mbOK], 0)
      else
        MessageDlg(AppName, Format(_('Đã xuất %d video vào %s'), [n, sd.FileName]), mtInformation, [mbOK], 0);
    finally
      sd.Free;
    end;
  finally
    f.Free;
  end;
end;

end.
