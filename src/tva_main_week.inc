{ tVideoAuto – thẻ Lịch đăng › kiểu xem LỊCH TUẦN (kéo thả đổi giờ đăng). {$I} trong tva_main.pas (sau TintColor).
  - Lưới 7 ngày (hôm nay → +6) × 24 giờ; nền ô tô màu theo Giờ đăng tốt nhất (đủ dữ liệu) – ô đậm = giờ video kênh hay được xem.
  - Mỗi video là một thẻ nhỏ ở ô giờ đăng: xanh = còn nơi chờ tới giờ, tím = YouTube đã hẹn giờ công khai, xám = đã đăng.
  - Kéo thẻ sang ô khác = đổi giờ đăng (giữ phút): nơi còn chờ → hẹn lại (Lịch sử retry + sched); YouTube đã hẹn → đổi publishAt
    trên YouTube (videos.update, 50 đơn vị). Giờ mới phải sau bây giờ ≥ 15 phút.
  - Bấm thẻ = chọn dòng tương ứng ở danh sách (nút Đăng ngay / Bỏ khỏi lịch / Mở file dùng chung). }

const
  WK_MIN_AHEAD = 15;   // phút

type
  { đổi giờ công khai trên YouTube ở luồng nền (mạng chậm / bị chặn không làm đơ app); xong thì ghi Lịch sử –
    thẻ Lịch đăng tự dựng lại khi history.jsonl đổi }
  TSchMoveThread = class(TThread)
  private
    FX: TSchedItem;
    FAt: TDateTime;
    FVid: string;
  protected
    procedure Execute; override;
  public
    constructor Create(const X: TSchedItem; const Vid: string; At: TDateTime);
  end;

constructor TSchMoveThread.Create(const X: TSchedItem; const Vid: string; At: TDateTime);
begin
  FX := X;
  FVid := Vid;
  FAt := At;
  FreeOnTerminate := True;
  inherited Create(False);
end;

procedure TSchMoveThread.Execute;
var
  err, iso, t: string;
begin
  try
    t := IfThen(FX.H.PostTitle <> '', FX.H.PostTitle, FX.H.Title);
    if not YtSetPublishAt(FX.H.YtAcc, FVid, FAt, err) then
    begin
      JobMgr.Event('⚠ ' + _('Không đổi được giờ công khai trên YouTube: ') + err + ' – ' + t);
      Exit;
    end;
    iso := SchedIso(FAt);
    HistSetYt(FX.H.Time, FX.H.FilePath, FormatDateTime('yyyy-mm-dd"T"hh":"nn":"ss', FAt), FX.H.YtAcc);
    if FX.Waiting then
      HistSetRetry(FX.H.Time, FX.H.FilePath, iso, FX.H.RetryRule, FX.H.RetryDests);
    HistSetSched(FX.H.Time, FX.H.FilePath, iso, FX.H.SchedRule);
    JobMgr.Event(Format(_('Đã dời lịch đăng “%s” sang %s'), [t, FormatDateTime('hh:nn dd/mm', FAt)]));
  except
    on E: Exception do
      JobMgr.Event('⚠ ' + _('Không đổi được giờ công khai trên YouTube: ') + E.Message);
  end;
end;

function TMainForm.WeekX0: Integer;
begin
  Result := S(56);
end;

function TMainForm.WeekY0: Integer;
begin
  Result := S(34);
end;

function TMainForm.WeekColW: Integer;
begin
  Result := Max(S(40), (WeekPb.Width - WeekX0 - S(8)) div 7);
end;

{ giờ đầu hiện trên lưới: 07:00, sớm hơn nếu có video đăng sớm hơn (đêm khuya ít ai đăng – đỡ chật) }
function TMainForm.WeekH0: Integer;
var
  k, d, hr: Integer;
begin
  Result := 7;
  for k := 0 to High(FSched) do
    if WeekSlotOf(k, d, hr) then
      Result := Min(Result, hr);
end;

function TMainForm.WeekRowH: Integer;
begin
  Result := Max(S(11), (WeekPb.Height - WeekY0 - S(6)) div (24 - WeekH0));
end;

function TMainForm.WeekCell(D, Hr: Integer): TRect;
var
  r: Integer;
begin
  r := Hr - WeekH0;
  Result := Rect(WeekX0 + D * WeekColW, WeekY0 + r * WeekRowH, WeekX0 + (D + 1) * WeekColW - S(2), WeekY0 + (r + 1) * WeekRowH - S(1));
end;

function TMainForm.WeekHit(X, Y: Integer; out D, Hr: Integer): Boolean;
begin
  D := -1;
  Hr := -1;
  Result := (X >= WeekX0) and (Y >= WeekY0);
  if not Result then
    Exit;
  D := (X - WeekX0) div WeekColW;
  Hr := (Y - WeekY0) div WeekRowH + WeekH0;
  Result := (D >= 0) and (D <= 6) and (Hr >= 0) and (Hr <= 23);
end;

function TMainForm.WeekCanMove(K: Integer): Boolean;
begin
  Result := (K >= 0) and (K <= High(FSched)) and
    (FSched[K].Waiting or ((FSched[K].YtAt > Now) and (FSched[K].H.Upload <> '') and (FSched[K].H.YtAcc <> '')));
end;

{ ô (ngày 0..6 tính từ hôm nay, giờ) của mục K; False = ngoài tuần đang xem }
function TMainForm.WeekSlotOf(K: Integer; out D, Hr: Integer): Boolean;
begin
  D := Trunc(FSched[K].At) - Trunc(Now);
  Hr := HourOf(FSched[K].At);
  Result := (D >= 0) and (D <= 6);
end;

{ khung thẻ của mục K (nhiều video cùng ô → chia ngang) }
function TMainForm.WeekChipRect(K: Integer): TRect;
var
  d, hr, d2, hr2, i, n, pos_: Integer;
  rc: TRect;
  w: Integer;
begin
  Result := Rect(0, 0, 0, 0);
  if not WeekSlotOf(K, d, hr) then
    Exit;
  n := 0;
  pos_ := 0;
  for i := 0 to High(FSched) do
    if WeekSlotOf(i, d2, hr2) and (d2 = d) and (hr2 = hr) then
    begin
      if i = K then
        pos_ := n;
      Inc(n);
    end;
  rc := WeekCell(d, hr);
  w := Max(S(6), (rc.Width - S(2)) div Max(1, n));
  Result := Rect(rc.Left + S(1) + pos_ * w, rc.Top + S(1), rc.Left + S(1) + (pos_ + 1) * w - S(1), rc.Bottom - S(1));
end;

function TMainForm.WeekChipAt(X, Y: Integer): Integer;
var
  i: Integer;
begin
  for i := 0 to High(FSched) do
    if PtInRect(WeekChipRect(i), Point(X, Y)) then
      Exit(i);
  Result := -1;
end;

procedure TMainForm.WeekPaint(Sender: TObject);
var
  c: TCanvas;
  d, hr, k, lo_, x, y: Integer;
  rc: TRect;
  lo, hi, v: Double;
  enough: Boolean;
  my, col: TColor;
  day: TDateTime;
  t: string;
  bd: Integer;
begin
  c := WeekPb.Canvas;
  c.Brush.Color := clWhite;
  c.FillRect(WeekPb.ClientRect);
  my := HexToColor(HexMy);
  enough := FBest.Videos >= BEST_MIN_VIDEOS;
  lo := 1E9;
  hi := -1E9;
  for d := 0 to 6 do
    for hr := 0 to 23 do
    begin
      lo := Min(lo, FBest.Cell[d, hr]);
      hi := Max(hi, FBest.Cell[d, hr]);
    end;
  c.Font.Name := Font.Name;
  c.Font.Size := FS(8);
  c.Font.Style := [];
  // tiêu đề ngày
  for d := 0 to 6 do
  begin
    day := Trunc(Now) + d;
    rc := WeekCell(d, WeekH0);
    bd := DayOfTheWeek(day) - 1;   // 0 = Thứ Hai (như bản đồ Giờ đăng tốt nhất)
    t := BestDayShort(bd) + ' ' + FormatDateTime('dd/mm', day);
    c.Brush.Style := bsClear;
    if d = 0 then
      c.Font.Style := [fsBold]
    else
      c.Font.Style := [];
    c.Font.Color := IfThen(d = 0, ClrPrimary, ClrMuted);
    c.TextOut(rc.Left + (rc.Width - c.TextWidth(t)) div 2, S(10), t);
  end;
  c.Font.Style := [];
  // ô giờ
  for hr := WeekH0 to 23 do
  begin
    rc := WeekCell(0, hr);
    if hr mod IfThen(WeekRowH < S(16), 2, 1) = 0 then
    begin
      c.Brush.Style := bsClear;
      c.Font.Color := ClrMuted;
      t := Format('%.2d:00', [hr]);
      c.TextOut(WeekX0 - c.TextWidth(t) - S(8), rc.Top + (rc.Height - c.TextHeight(t)) div 2, t);
    end;
    for d := 0 to 6 do
    begin
      rc := WeekCell(d, hr);
      bd := DayOfTheWeek(Trunc(Now) + d) - 1;
      if enough and (hi > lo) then
      begin
        v := (FBest.Cell[bd, hr] - lo) / (hi - lo);
        col := TintColor(my, 0.05 + 0.45 * v);   // nhạt hơn bản đồ: thẻ video phải nổi
      end
      else
        col := HexToColor('#F3F5F8');
      if (FWkDrag >= 0) and (d = FWkDropD) and (hr = FWkDropH) then
        col := TintColor(ClrPrimary, 0.25);
      c.Brush.Color := col;
      c.Brush.Style := bsSolid;
      c.Pen.Style := psClear;
      c.Rectangle(rc);
    end;
  end;
  // vạch "bây giờ"
  if HourOf(Now) >= WeekH0 then
  begin
    y := WeekY0 + Round((HourOf(Now) - WeekH0 + MinuteOf(Now) / 60) * WeekRowH);
    rc := WeekCell(0, WeekH0);
    c.Pen.Style := psSolid;
    c.Pen.Color := HexToColor('#E11D48');
    c.Pen.Width := Max(1, S(2));
    c.Line(rc.Left, y, rc.Right, y);
    c.Pen.Width := 1;
  end;
  // thẻ video
  c.Font.Size := FS(7);
  for k := 0 to High(FSched) do
  begin
    rc := WeekChipRect(k);
    if rc.Width <= 0 then
      Continue;
    if FSched[k].Waiting then
      col := ClrPrimary
    else if (FSched[k].YtAt > Now) and (FSched[k].H.Upload <> '') then
      col := HexToColor('#7C3AED')
    else
      col := HexToColor('#94A3B8');
    if k = FWkDrag then
      col := TintColor(col, 0.45);
    c.Brush.Color := col;
    c.Brush.Style := bsSolid;
    c.Pen.Style := psClear;
    c.RoundRect(rc, S(4), S(4));
    if (LvSched.Items.Count > 0) and (FSchedSel = k) then
    begin
      c.Brush.Style := bsClear;
      c.Pen.Style := psSolid;
      c.Pen.Color := ClrText;
      c.RoundRect(rc, S(4), S(4));
    end;
    if rc.Width > S(24) then
    begin
      t := IfThen(FSched[k].H.PostTitle <> '', FSched[k].H.PostTitle, FSched[k].H.Title);
      t := FormatDateTime('hh:nn', FSched[k].At) + ' ' + t;
      c.Brush.Style := bsClear;
      c.Font.Color := clWhite;
      lo_ := rc.Width - S(6);
      while (Length(t) > 4) and (c.TextWidth(t) > lo_) do
        t := UTF8Encode(Copy(UTF8Decode(t), 1, Length(UTF8Decode(t)) - 2));
      c.TextRect(rc, rc.Left + S(3), rc.Top + (rc.Height - c.TextHeight('Ag')) div 2, t);
    end;
  end;
  // bóng thẻ đang kéo
  if (FWkDrag >= 0) and (FWkDropD >= 0) then
  begin
    rc := WeekCell(FWkDropD, FWkDropH);
    c.Brush.Style := bsClear;
    c.Pen.Style := psDash;
    c.Pen.Color := ClrPrimary;
    c.RoundRect(rc, S(4), S(4));
    c.Pen.Style := psSolid;
  end;
  if Length(FSched) = 0 then
  begin
    c.Font.Size := FS(9);
    c.Font.Color := ClrMuted;
    c.Brush.Style := bsClear;
    t := _('Chưa có video nào trong lịch – bật Lịch đăng ở Quy tắc › Sửa.');
    x := (WeekPb.Width - c.TextWidth(t)) div 2;
    c.TextOut(Max(S(8), x), WeekY0 + S(40), t);
  end;
end;

procedure TMainForm.WeekSelect(K: Integer);
var
  it: TListItem;
begin
  FSchedSel := K;
  for it in LvSched.Items do
    it.Selected := PtrInt(it.Data) - 1 = K;
end;

procedure TMainForm.WeekDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  k: Integer;
begin
  if Button <> mbLeft then
    Exit;
  k := WeekChipAt(X, Y);
  WeekSelect(k);
  FWkDrag := -1;
  if WeekCanMove(k) then
  begin
    FWkDrag := k;
    FWkDown := Point(X, Y);
    FWkDropD := -1;
  end;
  WeekPb.Invalidate;
end;

procedure TMainForm.WeekMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  k, d, hr: Integer;
  h: string;
begin
  if FWkDrag >= 0 then
  begin
    if (Abs(X - FWkDown.X) + Abs(Y - FWkDown.Y) > S(4)) and WeekHit(X, Y, d, hr) then
    begin
      if (d <> FWkDropD) or (hr <> FWkDropH) then
      begin
        FWkDropD := d;
        FWkDropH := hr;
        WeekPb.Invalidate;
      end;
    end;
    Exit;
  end;
  k := WeekChipAt(X, Y);
  if k = FWkHover then
    Exit;
  FWkHover := k;
  if k >= 0 then
  begin
    h := IfThen(FSched[k].H.PostTitle <> '', FSched[k].H.PostTitle, FSched[k].H.Title) + LineEnding +
      FormatDateTime('hh:nn dd/mm/yyyy', FSched[k].At) + ' · ' + HistDestNames(FSched[k].H, True);
    if WeekCanMove(k) then
      h := h + LineEnding + _('Kéo sang ô khác để đổi giờ đăng.');
    WeekPb.Hint := h;
    WeekPb.Cursor := IfThen(WeekCanMove(k), crSizeAll, crHandPoint);
  end
  else
  begin
    WeekPb.Hint := '';
    WeekPb.Cursor := crDefault;
  end;
  Application.CancelHint;
end;

procedure TMainForm.WeekUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  k, d, hr, d0, h0: Integer;
  at: TDateTime;
begin
  k := FWkDrag;
  FWkDrag := -1;
  if (k >= 0) and (FWkDropD >= 0) and WeekHit(X, Y, d, hr) and WeekSlotOf(k, d0, h0) and ((d <> d0) or (hr <> h0)) then
  begin
    at := Trunc(Now) + d + hr / 24 + MinuteOf(FSched[k].At) / 1440;
    SchMoveTo(k, at);
  end;
  FWkDropD := -1;
  WeekPb.Invalidate;
end;

{ đổi giờ đăng của mục K sang At (nơi còn chờ + YouTube đã hẹn) }
procedure TMainForm.SchMoveTo(K: Integer; At: TDateTime);
var
  x: TSchedItem;
  iso, err, vid: string;
  p, i: Integer;
begin
  if (K < 0) or (K > High(FSched)) then
    Exit;
  x := FSched[K];
  if At < IncMinute(Now, WK_MIN_AHEAD) then
  begin
    MessageDlg(AppName, Format(_('Giờ đăng mới phải sau bây giờ ít nhất %d phút.'), [WK_MIN_AHEAD]), mtInformation, [mbOK], 0);
    Exit;
  end;
  iso := SchedIso(At);
  Screen.Cursor := crHourGlass;
  try
    if (x.YtAt > Now) and (x.H.Upload <> '') and (x.H.YtAcc <> '') then
    begin
      // YouTube đã nhận ở Riêng tư + giờ công khai → đổi giờ trên YouTube
      vid := '';
      p := Pos('youtu.be/', x.H.Upload);
      if p > 0 then
      begin
        i := p + 9;
        while (i <= Length(x.H.Upload)) and (x.H.Upload[i] in ['A'..'Z', 'a'..'z', '0'..'9', '-', '_']) do
          Inc(i);
        vid := Copy(x.H.Upload, p + 9, i - p - 9);
      end;
      if vid = '' then
      begin
        Screen.Cursor := crDefault;
        MessageDlg(AppName, _('Không đổi được giờ công khai trên YouTube: ') + x.H.Upload, mtWarning, [mbOK], 0);
        Exit;
      end;
      // gọi YouTube ở luồng nền rồi mới ghi Lịch sử (đổi được thì cả nơi còn chờ cũng dời theo)
      TSchMoveThread.Create(x, vid, At);
      JobMgr.Event(Format(_('Đang đổi giờ công khai trên YouTube: “%s” → %s'), [IfThen(x.H.PostTitle <> '', x.H.PostTitle, x.H.Title),
        FormatDateTime('hh:nn dd/mm', At)]));
      FSchedSel := -1;   // Lịch sử đổi khi YouTube trả lời → danh sách xếp lại
      Exit;
    end;
    if x.Waiting then
      HistSetRetry(x.H.Time, x.H.FilePath, iso, x.H.RetryRule, x.H.RetryDests);
    HistSetSched(x.H.Time, x.H.FilePath, iso, x.H.SchedRule);
  finally
    Screen.Cursor := crDefault;
  end;
  JobMgr.Event(Format(_('Đã dời lịch đăng “%s” sang %s'), [IfThen(x.H.PostTitle <> '', x.H.PostTitle, x.H.Title),
    FormatDateTime('hh:nn dd/mm', At)]));
  FSchedSel := -1;   // danh sách xếp lại theo giờ – chỉ số cũ không còn đúng
  FSchedStamp := '';
  RefreshSched;
end;

procedure TMainForm.SchViewClick(Sender: TObject);
begin
  FSchWeek := not FSchWeek;
  ApplySchView;
end;

procedure TMainForm.ApplySchView;
begin
  WeekPb.Visible := FSchWeek;
  LvSched.Parent.Visible := not FSchWeek;   // WrapBox: ẩn cả khung
  BestPb.Parent.Visible := not FSchWeek;    // lịch tuần đã tô nền theo Giờ đăng tốt nhất – nhường chỗ cho lưới
  if BtnSchView <> nil then
  begin
    BtnSchView.Caption := IfThen(FSchWeek, _('Danh sách'), _('Lịch tuần'));
    BtnSchView.Icon := IfThen(FSchWeek, 'layout-list', 'calendar-days');
  end;
  WeekPb.Invalidate;
end;
