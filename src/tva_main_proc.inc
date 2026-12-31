{ tVideoAuto – thẻ Xử lý video (gộp Cắt clip nổi bật), {$I} trong tva_main.pas.
  Bố cục danh sách – chi tiết:
  - trái: "Cài đặt chung" + từng video (nhãn Theo chung / Riêng, tóm tắt cách xử lý) – PvList (vẽ tay), dữ liệu vẫn ở LvProc (ẩn);
  - phải: đang chỉnh gì + công tắc Theo cài đặt chung | Cài đặt riêng; 4 bước Nguồn → Cắt đoạn → Định dạng → Xuất.
  Cắt đoạn: Cả video · Đoạn hay nhất (tva_hldlg nhúng – tự tìm, chỉnh được) · Tự chọn đoạn; Cài đặt chung chỉ có số / độ dài
  (video theo chung được tìm đoạn lúc xử lý – bước "highlights=NxS"). Định dạng = chuỗi bước tva_proc (thẻ khung / 1080p / tốc độ /
  phụ đề chỉ là cách sửa nhanh chuỗi; Nâng cao hiện chuỗi đầy đủ). Xuất: thành phẩm từng video (khung hình + phát thử 6 giây đã xử lý),
  BẮT ĐẦU → việc Xử lý video ở Hàng đợi, video rời danh sách. Sửa gì khi video đang "Theo chung" → tự chuyển sang Riêng (chép cài đặt chung). }

procedure TPvFrameJob.Execute;
var
  st: TProcSteps;
  e: string;
  outs: TStringList;
  sp: string;
begin
  if not Trial then
  begin
    Ok := GrabFrame(Src, T, VF, 240, 240, Dst, Err);
    Exit;
  end;
  sp := 'trim=' + FloatToStr(T, DotFmt) + '-' + FloatToStr(T + Len, DotFmt);
  if Spec <> '' then
    sp := sp + ';' + Spec;
  // bước tách nhiều phần / tìm đoạn hay không dùng cho bản thử
  if not ParseSpec(sp, st, e) then
  begin
    Err := e;
    Exit;
  end;
  outs := TStringList.Create;
  try
    Ok := ProcessOne(Src, st, Dst, outs, nil, nil, Err) and (outs.Count > 0);
    if Ok then
      OutFile := outs[0];
  finally
    outs.Free;
  end;
end;

const
  PV_FMT_SPEC: array[0..2] of string = ('9:16', '16:9', '1:1');

function PvSteps(const Spec: string): TProcSteps;
var
  e: string;
begin
  if not ParseSpec(Spec, Result, e) then
    Result := nil;
end;

{ khung: 0 dọc 9:16 · 1 ngang 16:9 · 2 vuông 1:1 · 3 giữ nguyên }
function PvShapeOf(const Spec: string): Integer;
var
  st: TProcSteps;
  i, k: Integer;
begin
  Result := 3;
  st := PvSteps(Spec);
  for i := 0 to High(st) do
    if st[i].Kind = skCrop then
      for k := 0 to 2 do
        if CropRatioOf(st[i].Value) = PV_FMT_SPEC[k] then   // "9:16@auto" (tự giữ người nói) vẫn là khung dọc
          Exit(k);
end;

function PvHas(const Spec: string; K: TStepKind; const V: string): Boolean;
var
  st: TProcSteps;
  i: Integer;
begin
  Result := False;
  st := PvSteps(Spec);
  for i := 0 to High(st) do
    if (st[i].Kind = K) and ((V = '') or (st[i].Value = V)) then
      Exit(True);
end;

{ bỏ mọi bước loại K rồi (nếu V <> '') thêm bước K=V – khung đặt đầu chuỗi, còn lại cuối chuỗi }
function PvSetStep(const Spec: string; K: TStepKind; const V: string): string;
var
  st, nst: TProcSteps;
  i: Integer;
  s1: TProcStep;
begin
  st := PvSteps(Spec);
  nst := nil;
  for i := 0 to High(st) do
    if st[i].Kind <> K then
      nst := Concat(nst, [st[i]]);
  if V <> '' then
  begin
    s1.Kind := K;
    s1.Value := V;
    if K = skCrop then
      nst := Concat([s1], nst)
    else
      nst := Concat(nst, [s1]);
  end;
  Result := StepsToSpec(nst);
end;

{ xem trước khung hình theo chuỗi (phần cắt khung đủ để căn hình) }
function PvVF(const Spec: string): string;
begin
  case PvShapeOf(Spec) of
    0: Result := 'crop=ih*9/16:ih';
    1: Result := 'crop=iw:iw*9/16';
    2: Result := 'crop=min(iw\,ih):min(iw\,ih)';
  else
    Result := '';
  end;
end;

function PvShapeName(I: Integer): string;
begin
  case I of
    0: Result := _('Dọc 9:16');
    1: Result := _('Ngang 16:9');
    2: Result := _('Vuông 1:1');
  else
    Result := _('Giữ nguyên khung');
  end;
end;

{ ---------- dữ liệu: cài đặt chung / riêng ---------- }

function TMainForm.PvItem(I: Integer): TProcItem;
begin
  Result := nil;
  if (I >= 0) and (I < LvProc.Items.Count) then
    Result := TProcItem(LvProc.Items[I].Data);
end;

{ video đang chọn (nil = Cài đặt chung) }
function TMainForm.PvCur: TProcItem;
begin
  Result := nil;
  if FPvSel > 0 then
    Result := PvItem(FPvSel - 1);
end;

{ đoạn của video – đang mở trong trình cắt thì đọc thẳng từ trình cắt }
function TMainForm.PvCutOf(P: TProcItem): TCutState;
begin
  if (FPvEd <> nil) and (P <> nil) and (PvItem(FPvEdIdx) = P) then
    Result := CutEditorGet(FPvEd)
  else if P <> nil then
    Result := P.Cut
  else
    Result := CutStateDefault;
end;

{ cài đặt có hiệu lực của một video }
function TMainForm.PvEff(P: TProcItem): TProcItem;
begin
  if (P = nil) or not P.Own then
    Result := FPvCommon
  else
    Result := P;
end;

{ sắp sửa video đang "Theo chung" → chuyển sang Riêng, chép cài đặt chung (giữ đoạn đã chọn của chính video) }
procedure TMainForm.PvTouch;
var
  p: TProcItem;
begin
  p := PvCur;
  if (p = nil) or p.Own then
    Exit;
  p.Own := True;
  p.CutMode := FPvCommon.CutMode;
  p.Cut.Count := FPvCommon.Cut.Count;
  p.Cut.Sec := FPvCommon.Cut.Sec;
  p.Cut.Mode := Max(0, FPvCommon.CutMode - 1);
  p.Spec := FPvCommon.Spec;
  p.PostRule := FPvCommon.PostRule;
end;

procedure TMainForm.PvLoadCommon;
var
  f: TStringArray;
begin
  FPvCommon := TProcItem.Create;
  FPvCommon.Cut := CutStateDefault;
  FPvCommon.Spec := 'crop=9:16;scale=1080';   {noi18n}
  f := Store.Settings.ProcCommon.Split(['|']);
  if Length(f) >= 5 then
  begin
    FPvCommon.CutMode := EnsureRange(StrToIntDef(f[0], 0), 0, 1);
    FPvCommon.Cut.Count := StrToIntDef(f[1], 3);
    FPvCommon.Cut.Sec := StrToIntDef(f[2], 30);
    FPvCommon.Spec := f[3];
    FPvCommon.PostRule := f[4];
  end;
end;

procedure TMainForm.PvSaveCommon;
var
  v: string;
begin
  v := Format('%d|%d|%d|%s|%s', [FPvCommon.CutMode, FPvCommon.Cut.Count, FPvCommon.Cut.Sec, FPvCommon.Spec, FPvCommon.PostRule]);
  if v = Store.Settings.ProcCommon then
    Exit;
  Store.Lock;
  Store.Settings.ProcCommon := v;
  Store.Unlock;
  Store.Save;
end;

{ tóm tắt cách xử lý (dòng 3 của mỗi video trong danh sách, dòng tóm tắt dưới các bước) }
function TMainForm.PvCutText(P: TProcItem): string;
var
  e: TProcItem;
  n: Integer;
begin
  e := PvEff(P);
  case e.CutMode of
    1:
      begin
        n := 0;
        if (P <> nil) and P.Own then
          n := Length(CutChosen(PvCutOf(P)));
        if n > 0 then
          Result := Format(_('%d đoạn hay nhất'), [n])
        else
          Result := Format(_('%d đoạn hay nhất × %d giây'), [e.Cut.Count, e.Cut.Sec]);
      end;
    2: Result := Format(_('%d đoạn tự chọn'), [Length(CutChosen(e.Cut))]);
  else
    Result := _('Cả video');
  end;
end;

function TMainForm.PvFmtText(P: TProcItem): string;
var
  e: TProcItem;
begin
  e := PvEff(P);
  Result := PvShapeName(PvShapeOf(e.Spec));
  if PvHas(e.Spec, skScale, '1080') then
    Result := Result + ' · 1080p';
  if PvHas(e.Spec, skSpeed, '') then
    Result := Result + ' · ' + _('đổi tốc độ');
  if PvHas(e.Spec, skSubs, '') then
    Result := Result + ' · ' + _('phụ đề');
end;

function TMainForm.PvPostText(P: TProcItem): string;
var
  e: TProcItem;
begin
  e := PvEff(P);
  if e.PostRule <> '' then
    Result := Format(_('Lưu + đăng %s'), [_(e.PostRule)])
  else
    Result := _('Lưu');
end;

{ số video sẽ tạo của một video nguồn }
function TMainForm.PvOutCount(P: TProcItem): Integer;
var
  e: TProcItem;
begin
  e := PvEff(P);
  case e.CutMode of
    1:
      if P.Own and (Length(CutChosen(PvCutOf(P))) > 0) then
        Result := Length(CutChosen(PvCutOf(P)))
      else
        Result := e.Cut.Count;
    2: Result := Length(CutChosen(PvCutOf(P)));
  else
    if e.Spec = '' then
      Result := 0
    else
      Result := 1;
  end;
end;

{ ---------- giao diện ---------- }

procedure TMainForm.BuildProc;
var
  lft, pnl, foot, hd, nav, adv: TPanel;
  side, sb3: TScrollBox;
  lbl: TLabel;
  b: TTvaButton;
  k: TStepKind;
  i, y, w, x2, y2: Integer;
  names: array[1..4] of string;

  function Q(P: TWinControl; const T: string; Big: Boolean; X, AY, AW: Integer): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent := P;
    Result.ShowAccelChar := False;
    Result.AutoSize := False;
    Result.WordWrap := True;
    Result.Caption := T;
    if Big then
    begin
      Result.Font.Name := UIFontHead;
      Result.Font.Style := [fsBold];
      Result.Font.Size := FS(11);
      Result.Font.Color := ClrInk;
    end
    else
      Result.Font.Color := ClrMuted;
    Result.SetBounds(X, AY, AW, IfThen(Big, S(26), S(20)));
  end;

  function Card(P: TWinControl; const T, D, Ic: string; Shape, ATag: Integer; Ev: TNotifyEvent): TChoiceCard;
  begin
    Result := TChoiceCard.Create(Self);
    Result.Parent := P;
    Result.Setup(T, D, Ic, Shape);
    Result.Tag := ATag;
    Result.OnClick := Ev;
  end;

  function IconBtn(P: TWinControl; const AIcon, AHint: string; X, Y0: Integer; Ev: TNotifyEvent): TTvaButton;
  begin
    Result := MkBtn(P, '', AIcon, bkLight, Ev);
    Result.IconOnly := True;
    Result.Hint := AHint;
    Result.ShowHint := True;
    Result.SetBounds(X, Y0, S(34), S(32));
  end;

begin
  if FPvCommon = nil then   // dựng lại giao diện (đổi ngôn ngữ / cỡ chữ): giữ cài đặt chung đang chỉnh, thẻ thành phẩm dựng lại
  begin
    PvLoadCommon;
    FPvOuts := TStringList.Create;
    FPvImgs := TList.Create;
  end;
  FPvOuts.Clear;
  FPvImgs.Clear;
  FPvEdIdx := -1;
  // ---- trái: Cài đặt chung + từng video
  lft := TPanel.Create(Self);
  lft.Parent := TsProc;
  lft.Align := alLeft;
  lft.Width := S(330);
  lft.BevelOuter := bvNone;
  lft.Color := ClrSoft;
  hd := TPanel.Create(Self);
  hd.Parent := lft;
  hd.Align := alTop;
  hd.Height := S(50);
  hd.BevelOuter := bvNone;
  hd.Color := ClrSoft;
  LblPvCount := Q(hd, _('Video'), True, S(14), S(12), S(150));
  b := MkBtn(hd, _('Thêm video'), 'file-plus', bkPrimary, @PAddFiles);
  b.FitWidth;
  b.SetBounds(S(330) - b.Width - S(12), S(9), b.Width, S(32));
  foot := TPanel.Create(Self);
  foot.Parent := lft;
  foot.Align := alBottom;
  foot.Height := S(96);
  foot.BevelOuter := bvNone;
  foot.Color := ClrSoft;
  b := MkBtn(foot, _('Bỏ video'), 'x', bkLight, @PRemove);
  b.FitWidth;
  b.SetBounds(S(12), S(4), b.Width, S(30));
  with MkBtn(foot, _('Xóa danh sách'), 'list-x', bkLight, @PClearList) do
  begin
    FitWidth;
    SetBounds(b.Left + b.Width + S(6), S(4), Width, S(30));
  end;
  lbl := Q(foot, _('Kéo thả video vào cửa sổ để thêm. Video mới “Theo chung”; chọn video rồi bật “Cài đặt riêng” để xử lý khác.'),
    False, S(12), S(40), S(306));
  lbl.Height := S(52);
  lbl.Font.Size := FS(8);
  PvList := TListBox.Create(Self);
  PvList.Parent := lft;
  PvList.Align := alClient;
  PvList.BorderSpacing.Around := S(8);
  PvList.Style := lbOwnerDrawFixed;
  PvList.ItemHeight := S(70);
  PvList.Color := ClrSoft;
  PvList.BorderStyle := bsNone;
  PvList.OnDrawItem := @PvDrawItem;
  PvList.OnClick := @PvListClick;

  // ---- dữ liệu: bảng cũ giữ làm nơi lưu (ẩn) – các hàm Thêm / Bỏ / chuỗi riêng dùng tiếp
  pnl := TPanel.Create(Self);
  pnl.Parent := TsProc;
  pnl.Visible := False;
  LvProc := MkList(pnl, [_('Tên file'), _('Thư mục'), _('Dung lượng'), _('Thời lượng'), _('Chuỗi xử lý riêng')],
    [190, 120, 76, 150, 260]);
  LvProc.MultiSelect := True;
  LvProc.OnDeletion := @ProcDeletion;

  // ---- phải: đang chỉnh gì + công tắc · các bước · nội dung bước · nút
  pnl := TPanel.Create(Self);
  pnl.Parent := TsProc;
  pnl.Align := alClient;
  pnl.BevelOuter := bvNone;
  pnl.Color := clWhite;
  hd := TPanel.Create(Self);
  hd.Parent := pnl;
  hd.Align := alTop;
  hd.Height := S(48);
  hd.BevelOuter := bvNone;
  hd.Color := clWhite;
  LblPvScope := Q(hd, '', True, S(18), S(12), S(700));
  LblPvScope.Font.Size := FS(10);
  BtnPvOwn := MkBtn(hd, _('Cài đặt riêng'), '', bkLight, @PvScopeClick);
  BtnPvOwn.Tag := 1;
  BtnPvCommon := MkBtn(hd, _('Theo cài đặt chung'), '', bkLight, @PvScopeClick);
  BtnPvCommon.Tag := 0;
  hd.OnResize := @PvHeadResize;
  PnlPvBar := TPanel.Create(Self);
  PnlPvBar.Parent := pnl;
  PnlPvBar.Align := alTop;
  PnlPvBar.Top := hd.Height;
  PnlPvBar.Height := S(52);
  PnlPvBar.BevelOuter := bvNone;
  PnlPvBar.Color := ClrSoft;
  names[1] := _('Nguồn');
  names[2] := _('Cắt đoạn');
  names[3] := _('Định dạng');
  names[4] := _('Xuất');
  for i := 1 to 4 do
  begin
    BtnPvStep[i] := MkBtn(PnlPvBar, Format('%d  %s', [i, names[i]]), '', bkLight, @PvStepClick);
    BtnPvStep[i].Tag := i;
  end;
  PnlPvBar.OnResize := @PvBarResize;
  nav := TPanel.Create(Self);
  nav.Parent := pnl;
  nav.Align := alBottom;
  nav.Height := S(62);
  nav.BevelOuter := bvNone;
  nav.Color := ClrSoft;
  BtnPvBack := MkBtn(nav, _('Quay lại'), 'arrow-left', bkLight, @PvNavClick);
  BtnPvBack.Tag := -1;
  BtnPvNext := MkBtn(nav, _('Tiếp'), 'arrow-right', bkPrimary, @PvNavClick);
  BtnPvNext.Tag := 1;
  BtnPvNext.Upper := True;
  LblPvSum := Q(nav, '', False, S(16), S(22), S(600));
  LblPvSum.Font.Color := ClrText;
  nav.OnResize := @PvNavResize;

  for i := 1 to 4 do
  begin
    PnlPvPage[i] := TPanel.Create(Self);
    PnlPvPage[i].Parent := pnl;
    PnlPvPage[i].Align := alClient;
    PnlPvPage[i].BevelOuter := bvNone;
    PnlPvPage[i].Color := clWhite;
    PnlPvPage[i].Visible := False;
  end;

  // ---- bước 1: Nguồn
  Q(PnlPvPage[1], _('Video nguồn'), True, S(20), S(16), S(700));
  LblPvSrc := Q(PnlPvPage[1], '', False, S(20), S(48), S(900));
  LblPvSrc.Height := S(120);
  LblPvSrc.Font.Color := ClrText;
  b := MkBtn(PnlPvPage[1], _('Thêm video…'), 'file-plus', bkLight, @PAddFiles);
  b.FitWidth;
  b.SetBounds(S(20), S(176), b.Width, S(34));
  BtnPvAll := MkBtn(PnlPvPage[1], _('Áp cài đặt này cho tất cả video'), 'copy', bkLight, @PvApplyAll);
  BtnPvAll.FitWidth;
  BtnPvAll.SetBounds(b.Left + b.Width + S(8), S(176), BtnPvAll.Width, S(34));
  lbl := Q(PnlPvPage[1], _('Cài đặt chung áp cho mọi video “Theo chung” – chỉnh một lần cho cả danh sách.') + ' ' +
    _('Video cần xử lý khác (đoạn cắt riêng, khung khác…) thì chọn video đó rồi bật “Cài đặt riêng”.'), False, S(20), S(226), S(900));
  lbl.Height := S(44);

  // ---- bước 2: Cắt đoạn – màn hình rộng: khung hình xem trước của trình cắt thành cột phải cao hết trang (PnlPvCutSide)
  PnlPvCutSide := TPanel.Create(Self);
  PnlPvCutSide.Parent := PnlPvPage[2];
  PnlPvCutSide.Align := alRight;
  PnlPvCutSide.BevelOuter := bvNone;
  PnlPvCutSide.Color := clWhite;
  PnlPvCutSide.Visible := False;
  PnlPvCutMain := TPanel.Create(Self);
  PnlPvCutMain.Parent := PnlPvPage[2];
  PnlPvCutMain.Align := alClient;
  PnlPvCutMain.BevelOuter := bvNone;
  PnlPvCutMain.Color := clWhite;
  PnlPvPage[2].OnResize := @PvPage2Resize;
  hd := TPanel.Create(Self);
  hd.Parent := PnlPvCutMain;
  hd.Align := alTop;
  hd.Height := S(148);
  hd.BevelOuter := bvNone;
  hd.Color := clWhite;
  PnlPvCutTop := hd;
  Q(hd, _('Lấy phần nào của video?'), True, S(20), S(12), S(700));
  CardPvCut[0] := Card(hd, _('Cả video'), _('Giữ nguyên độ dài'), 'film', 0, 0, @PvCutClick);
  CardPvCut[1] := Card(hd, _('Đoạn hay nhất'), _('App tự tìm đoạn sôi động – hợp với live dài'), 'sparkles', 0, 1, @PvCutClick);
  CardPvCut[2] := Card(hd, _('Tự chọn đoạn'), _('Kéo chọn trên thanh thời gian'), 'scissors', 0, 2, @PvCutClick);
  PnlPvCutOpt := TPanel.Create(Self);   // Cài đặt chung: số đoạn / độ dài
  PnlPvCutOpt.Parent := hd;
  PnlPvCutOpt.BevelOuter := bvNone;
  PnlPvCutOpt.Color := clWhite;
  PnlPvCutOpt.SetBounds(S(20), S(116), S(900), S(26));
  lbl := Q(PnlPvCutOpt, _('Lấy'), False, 0, S(4), S(40));
  lbl.Font.Color := ClrText;
  SpPvCount := TTvaSpin.Create(Self);
  SpPvCount.Parent := PnlPvCutOpt;
  SpPvCount.MinValue := 1;
  SpPvCount.MaxValue := 20;
  SpPvCount.SetBounds(S(44), 0, S(90), S(26));
  SpPvCount.OnChange := @PvCountChange;
  lbl := Q(PnlPvCutOpt, _('đoạn, mỗi đoạn (giây)'), False, S(146), S(4), S(170));
  lbl.Font.Color := ClrText;
  SpPvSec := TTvaSpin.Create(Self);
  SpPvSec.Parent := PnlPvCutOpt;
  SpPvSec.MinValue := 5;
  SpPvSec.MaxValue := 600;
  SpPvSec.Increment := 5;
  SpPvSec.SetBounds(S(320), 0, S(100), S(26));
  SpPvSec.OnChange := @PvCountChange;
  LblPvCutNote := Q(PnlPvCutOpt, '', False, S(436), S(4), S(500));
  hd.OnResize := @PvCutResize;
  PnlPvCutHost := TPanel.Create(Self);   // trình cắt nhúng (tva_hldlg)
  PnlPvCutHost.Parent := PnlPvCutMain;
  PnlPvCutHost.Align := alClient;
  PnlPvCutHost.BevelOuter := bvNone;
  PnlPvCutHost.Color := clWhite;
  LblPvCutEmpty := Q(PnlPvCutMain, '', False, S(20), S(128), S(800));
  LblPvCutEmpty.Height := S(60);

  // ---- bước 3: Định dạng (thẻ nhanh + Nâng cao = chuỗi bước đầy đủ) · xem trước gốc → kết quả
  ProcPreview := TProcPreview.Create(Self);
  ProcPreview.Parent := PnlPvPage[3];
  ProcPreview.Align := alBottom;
  ProcPreview.Height := S(236);
  PnlPvPage[3].OnResize := @PvPage3Resize;
  sb3 := TScrollBox.Create(Self);
  sb3.Parent := PnlPvPage[3];
  sb3.Align := alClient;
  sb3.BorderStyle := bsNone;
  sb3.Color := clWhite;
  sb3.HorzScrollBar.Visible := False;
  sb3.VertScrollBar.Tracking := True;
  sb3.OnResize := @PvFmtBoxResize;
  PnlPvFmt := TPanel.Create(Self);
  PnlPvFmt.Parent := sb3;
  PnlPvFmt.BevelOuter := bvNone;
  PnlPvFmt.Color := clWhite;
  PnlPvFmt.SetBounds(0, 0, S(1000), S(180));
  // gọn (12/2026): bỏ dòng phụ, thẻ thấp, ô tích + Nâng cao một hàng → chỗ cho các bước xử lý / xem trước
  lbl := Q(PnlPvFmt, _('Bạn sẽ đăng ở đâu?'), True, S(20), S(10), S(700));
  lbl.Hint := _('App tự cắt khung và đổi kích thước cho đúng.');
  lbl.ShowHint := True;
  CardPvFmt[0] := Card(PnlPvFmt, _('Dọc 9:16'), _('TikTok, Shorts, Reels'), '', 1, 0, @PvFmtClick);
  CardPvFmt[1] := Card(PnlPvFmt, _('Ngang 16:9'), _('YouTube, Facebook'), '', 2, 1, @PvFmtClick);
  CardPvFmt[2] := Card(PnlPvFmt, _('Vuông 1:1'), _('Bài đăng Facebook'), '', 3, 2, @PvFmtClick);
  CardPvFmt[3] := Card(PnlPvFmt, _('Giữ nguyên'), _('Không đổi khung'), '', 4, 3, @PvFmtClick);
  XPv1080 := TCheckBox.Create(Self);
  XPv1080.Parent := PnlPvFmt;
  XPv1080.Caption := _('Nét 1080p');
  XPv1080.OnChange := @PvOptChange;
  XPvSpeed := TCheckBox.Create(Self);
  XPvSpeed.Parent := PnlPvFmt;
  XPvSpeed.Caption := _('Tăng tốc ×1.5');
  XPvSpeed.OnChange := @PvOptChange;
  XPvReframe := TCheckBox.Create(Self);
  XPvReframe.Parent := PnlPvFmt;
  XPvReframe.Caption := _('Tự giữ người nói giữa khung');
  XPvReframe.Hint := _('Khung dọc / vuông đi theo chỗ có chuyển động (người nói, vật được giới thiệu) thay vì luôn cắt giữa.');
  XPvReframe.ShowHint := True;
  XPvReframe.OnChange := @PvOptChange;
  XPvBrand := TCheckBox.Create(Self);
  XPvBrand.Parent := PnlPvFmt;
  XPvBrand.Caption := _('Nhận diện kênh');
  XPvBrand.Hint := _('Logo góc, video mở đầu / kết thúc, thanh tên – thiết lập bằng nút bên cạnh.');
  XPvBrand.ShowHint := True;
  XPvBrand.OnChange := @PvOptChange;
  BtnPvBrand := MkBtn(PnlPvFmt, '', 'settings-2', bkLight, @PvBrandClick);
  BtnPvBrand.IconOnly := True;
  BtnPvBrand.Hint := _('Thiết lập nhận diện kênh…');
  BtnPvBrand.ShowHint := True;
  LblPvSubs := Q(PnlPvFmt, _('Phụ đề'), False, S(20), S(150), S(80));
  CPvSubs := TTvaCombo.Create(Self);
  CPvSubs.Parent := PnlPvFmt;
  CPvSubs.Style := csDropDownList;
  CPvSubs.Items.Add(_('Không'));
  CPvSubs.Items.Add(_('File .srt (không in vào hình)'));
  CPvSubs.Items.Add(_('In vào hình'));
  CPvSubs.Items.Add(_('Chạy theo từng chữ (kiểu Shorts)'));
  CPvSubs.ItemIndex := 0;
  CPvSubs.Hint := _('Nhận dạng giọng nói ngay trên máy (whisper.cpp). Chạy theo từng chữ: mỗi dòng 3–4 chữ, chữ đang nói đổi màu.');
  CPvSubs.ShowHint := True;
  CPvSubs.OnChange := @PvOptChange;
  BtnPvAdv := MkBtn(PnlPvFmt, _('Nâng cao: các bước xử lý, mẫu…'), 'settings-2', bkLight, @PvAdvClick);
  BtnPvAdv.FitWidth;
  PnlPvFmt.OnResize := @PvFmtResize;
  adv := TPanel.Create(Self);
  PnlPvAdv := adv;
  adv.Parent := sb3;
  adv.BevelOuter := bvNone;
  adv.Color := ClrSoft;
  adv.Visible := False;
  w := S(380);   // mỗi cột khung Nâng cao (2 cột vừa phần bên trái khi Xem trước là cột phải)
  y := S(10);
  lbl := Q(adv, _('Mẫu có sẵn'), False, S(16), y, w);
  lbl.Font.Color := ClrInk;
  Inc(y, S(22));
  CPreset := TTvaCombo.Create(Self);
  CPreset.Parent := adv;
  CPreset.Style := csDropDownList;
  CPreset.SetBounds(S(16), y, w - S(80), S(28));
  CPreset.OnChange := @PPresetChange;
  IconBtn(adv, 'save', _('Lưu chuỗi hiện tại thành mẫu'), S(16) + w - S(74), y - S(2), @PSavePreset);
  IconBtn(adv, 'trash-2', _('Xóa mẫu đang chọn'), S(16) + w - S(36), y - S(2), @PDelPreset);
  Inc(y, S(38));
  lbl := Q(adv, _('Các bước (chạy lần lượt, gộp một lần nén)'), False, S(16), y + S(4), w - S(116));
  lbl.Hint := lbl.Caption;
  lbl.ShowHint := True;
  lbl.Font.Color := ClrInk;
  // Lên / Xuống / Xóa bước cùng hàng tiêu đề (danh sách bước thấp hơn – khung Nâng cao gọn)
  IconBtn(adv, 'arrow-up', _('Lên'), S(16) + w - S(112), y, @PStepUp);
  IconBtn(adv, 'arrow-down', _('Xuống'), S(16) + w - S(74), y, @PStepDown);
  IconBtn(adv, 'trash-2', _('Xóa bước'), S(16) + w - S(36), y, @PStepDel);
  Inc(y, S(36));
  LbSteps := TListBox.Create(Self);
  LbSteps.Parent := adv;
  LbSteps.SetBounds(S(16), y, w, S(84));
  WrapBox(LbSteps);
  Inc(y, S(94));
  // cột phải: thêm bước + chuỗi bước (2 cột – khung Nâng cao thấp hơn một nửa)
  x2 := S(16) + w + S(28);
  y2 := y;
  y := S(10);
  lbl := Q(adv, _('Thêm bước'), False, x2, y, w);
  lbl.Font.Color := ClrInk;
  Inc(y, S(22));
  CStepKind := TTvaCombo.Create(Self);
  CStepKind.Parent := adv;
  CStepKind.Style := csDropDownList;
  for k := Low(TStepKind) to High(TStepKind) do
    CStepKind.Items.Add(StepKindTitle(k));
  CStepKind.SetBounds(x2, y, w - S(168), S(28));
  CStepKind.DropDownCount := 13;
  CStepKind.OnChange := @PKindChange;
  CStepVal := TTvaCombo.Create(Self);
  CStepVal.Parent := adv;
  CStepVal.Style := csDropDown;
  CStepVal.SetBounds(x2 + w - S(162), y, S(122), S(28));
  CStepVal.Hint := _('Chọn hoặc gõ giá trị: 9:16 · 1080 · 2 · 0:30-1:45 · 10 (phút) / 3x (phần)…');
  CStepVal.ShowHint := True;
  b := IconBtn(adv, 'plus', _('Thêm bước'), x2 + w - S(36), y - S(2), @PAddStep);
  b.Kind := bkPrimary;
  CStepKind.ItemIndex := Ord(skCrop);
  PKindChange(nil);
  Inc(y, S(38));
  lbl := Q(adv, _('Chuỗi bước (sửa trực tiếp)'), False, x2, y, w);
  lbl.Font.Color := ClrInk;
  Inc(y, S(22));
  ESpec := TEdit.Create(Self);
  ESpec.Parent := adv;
  ESpec.SetBounds(x2, y, w, S(28));
  ESpec.TextHint := 'crop=9:16;scale=1080;speed=2';
  ESpec.OnExit := @PSpecDone;
  ESpec.OnKeyDown := @PSpecKey;
  Inc(y, S(32));
  LblSpec := TLabel.Create(Self);
  LblSpec.Parent := adv;
  LblSpec.AutoSize := False;
  LblSpec.WordWrap := True;
  LblSpec.ShowAccelChar := False;
  LblSpec.Font.Size := FS(8);
  LblSpec.Font.Color := ClrMuted;
  LblSpec.SetBounds(x2, y, w, S(34));
  Inc(y, S(40));
  adv.SetBounds(S(20), PnlPvFmt.Height, x2 + w + S(16), Max(y, y2));

  // ---- bước 4: Xuất – lưu / đăng + thành phẩm
  SbPvOuts := TScrollBox.Create(Self);
  SbPvOuts.Parent := PnlPvPage[4];
  SbPvOuts.Align := alClient;
  SbPvOuts.BorderStyle := bsNone;
  SbPvOuts.Color := clWhite;
  SbPvOuts.HorzScrollBar.Visible := False;
  SbPvOuts.VertScrollBar.Tracking := True;
  SbPvOuts.VertScrollBar.Increment := S(40);
  SbPvOuts.OnResize := @PvOutsResize;
  hd := TPanel.Create(Self);   // phần trên cùng khung cuộn – không bị xoá khi dựng lại thẻ
  PnlPvOutHead := hd;
  hd.Parent := SbPvOuts;
  hd.SetBounds(0, 0, S(1000), S(176));
  hd.BevelOuter := bvNone;
  hd.Color := clWhite;
  Q(hd, _('Lưu ở đâu, có đăng luôn không?'), True, S(20), S(12), S(700));
  lbl := Q(hd, _('Lưu tại'), False, S(20), S(48), S(120));
  lbl.Font.Color := ClrText;
  EProcOut := TEdit.Create(Self);
  EProcOut.Parent := hd;
  EProcOut.SetBounds(S(140), S(44), S(420), S(28));
  EProcOut.TextHint := _('Để trống = lưu cạnh video gốc');
  EProcOut.Text := Store.Settings.ProcOutDir;
  IconBtn(hd, 'folder-open', _('Chọn thư mục'), S(140) + S(430), S(42), @PBrowseOut);
  XPvPost := TCheckBox.Create(Self);
  XPvPost.Parent := hd;
  XPvPost.Caption := _('Đăng luôn theo quy tắc');
  XPvPost.SetBounds(S(20), S(86), S(220), S(24));
  XPvPost.OnChange := @PvPostChange;
  CPvRule := TTvaCombo.Create(Self);
  CPvRule.Parent := hd;
  CPvRule.Style := csDropDownList;
  CPvRule.SetBounds(S(250), S(84), S(260), S(28));
  CPvRule.OnChange := @PvPostChange;
  LblPvPostNote := Q(hd, '', False, S(524), S(88), S(500));
  Q(hd, _('Thành phẩm sẽ như thế này'), True, S(20), S(124), S(700));
  Q(hd, _('Bấm vào ảnh để phát thử – app xử lý thật vài giây đầu cho bạn xem.'), False, S(20), S(150), S(800));

  FPvTimer := TTimer.Create(Self);
  FPvTimer.Interval := 250;
  FPvTimer.OnTimer := @PvTick;
  FillPresets;
  FPvSel := 0;
  FPvStep := 1;
  PvRefreshList;
  PvShow;
end;

procedure TMainForm.PvHeadResize(Sender: TObject);
var
  p: TControl;
begin
  p := TControl(Sender);
  BtnPvOwn.FitWidth;
  BtnPvCommon.FitWidth;
  BtnPvOwn.SetBounds(p.Width - BtnPvOwn.Width - S(16), S(8), BtnPvOwn.Width, S(32));
  BtnPvCommon.SetBounds(BtnPvOwn.Left - BtnPvCommon.Width - S(4), S(8), BtnPvCommon.Width, S(32));
  LblPvScope.Width := Max(S(100), BtnPvCommon.Left - S(30));
end;

procedure TMainForm.PvBarResize(Sender: TObject);
var
  i, w, x: Integer;
begin
  w := (PnlPvBar.ClientWidth - S(32) - 3 * S(8)) div 4;
  x := S(16);
  for i := 1 to 4 do
  begin
    BtnPvStep[i].SetBounds(x, S(10), w, S(32));
    Inc(x, w + S(8));
  end;
end;

procedure TMainForm.PvNavResize(Sender: TObject);
var
  p: TControl;
begin
  p := TControl(Sender);
  BtnPvNext.FitWidth;
  BtnPvNext.SetBounds(p.Width - BtnPvNext.Width - S(16), S(12), BtnPvNext.Width, S(38));
  BtnPvBack.FitWidth;
  BtnPvBack.SetBounds(S(16), S(14), BtnPvBack.Width, S(34));
  LblPvSum.SetBounds(BtnPvBack.Left + BtnPvBack.Width + S(16), S(12), Max(S(100), BtnPvNext.Left - S(16) -
    (BtnPvBack.Left + BtnPvBack.Width + S(16))), S(40));
end;

procedure TMainForm.PvCutResize(Sender: TObject);
var
  i, w: Integer;
begin
  w := (TControl(Sender).ClientWidth - S(40) - 2 * S(12)) div 3;
  for i := 0 to 2 do
    CardPvCut[i].SetBounds(S(20) + i * (w + S(12)), S(40), w, S(66));
end;

procedure TMainForm.PvFmtBoxResize(Sender: TObject);
begin
  PnlPvFmt.Width := TScrollBox(Sender).ClientWidth;
end;

procedure TMainForm.PvOutsResize(Sender: TObject);
begin
  if (FPvStep = 4) and (SbPvOuts.ClientWidth <> SbPvOuts.Tag) then
  begin
    SbPvOuts.Tag := SbPvOuts.ClientWidth;
    PvBuildOuts;
  end;
end;

procedure TMainForm.PvFmtResize(Sender: TObject);
var
  i, w, x, y, cw: Integer;

  { xếp lần lượt từ trái sang, hết chỗ thì xuống hàng (cửa sổ hẹp vẫn thấy đủ tuỳ chọn) }
  procedure Flow(C: TControl; AW, AH, DY: Integer; Gap: Integer = 12);
  begin
    if (x > S(20)) and (x + AW > cw - S(20)) then
    begin
      x := S(20);
      Inc(y, S(34));
    end;
    C.SetBounds(x, y + DY, AW, AH);
    Inc(x, AW + S(Gap));
  end;

  function CbW(C: TCheckBox): Integer;
  begin
    PnlPvFmt.Canvas.Font := C.Font;
    Result := PnlPvFmt.Canvas.TextWidth(C.Caption) + S(34);
  end;

begin
  cw := TControl(Sender).ClientWidth;
  w := (cw - S(40) - 3 * S(12)) div 4;
  for i := 0 to 3 do
    CardPvFmt[i].SetBounds(S(20) + i * (w + S(12)), S(36), w, S(62));
  // hàng tuỳ chọn hình: 1080p · tăng tốc · tự giữ người nói · nhận diện kênh (+ nút thiết lập)
  x := S(20);
  y := S(108);
  Flow(XPv1080, CbW(XPv1080), S(24), S(2));
  Flow(XPvSpeed, CbW(XPvSpeed), S(24), S(2));
  Flow(XPvReframe, CbW(XPvReframe), S(24), S(2));
  Flow(XPvBrand, CbW(XPvBrand), S(24), S(2), 2);
  Flow(BtnPvBrand, S(30), S(28), 0);
  // hàng phụ đề + Nâng cao
  x := S(20);
  Inc(y, S(36));
  Flow(LblPvSubs, S(64), S(22), S(5), 4);
  Flow(CPvSubs, S(280), S(28), 0, 16);
  Flow(BtnPvAdv, BtnPvAdv.Width, S(30), -S(1));
  i := y + S(42);
  if PnlPvFmt.Height <> i then
  begin
    PnlPvFmt.Height := i;
    if PnlPvAdv <> nil then
      PnlPvAdv.Top := i;
  end;
end;

procedure TMainForm.PvBrandClick(Sender: TObject);
begin
  if EditBrand(Self) and not XPvBrand.Checked then
    XPvBrand.Checked := True;   // vừa thiết lập → bật luôn cho video đang chọn
end;

{ danh sách trái: mục 0 = Cài đặt chung, sau đó từng video }
procedure TMainForm.PvRefreshList;
var
  i, keep: Integer;
begin
  keep := FPvSel;
  PvList.Items.BeginUpdate;
  try
    PvList.Items.Clear;
    PvList.Items.Add('*');
    for i := 0 to LvProc.Items.Count - 1 do
      PvList.Items.Add(IntToStr(i));
  finally
    PvList.Items.EndUpdate;
  end;
  FPvSel := EnsureRange(keep, 0, PvList.Items.Count - 1);
  PvList.ItemIndex := FPvSel;
  LblPvCount.Caption := Format(_('Video (%d)'), [LvProc.Items.Count]);
end;

procedure TMainForm.PvDrawItem(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
var
  cv: TCanvas;
  p: TProcItem;
  r: TRect;
  t1, t2, t3, bd: string;
  own, sel: Boolean;
  pg: TPortableNetworkGraphic;
  x: Integer;
begin
  cv := PvList.Canvas;
  cv.Brush.Color := ClrSoft;
  cv.FillRect(ARect);
  sel := Index = FPvSel;
  r := Rect(ARect.Left + 1, ARect.Top + S(3), ARect.Right - 1, ARect.Bottom - S(3));
  cv.Pen.Width := IfThen(sel, S(2), 1);
  cv.Pen.Color := IfThen(sel, ClrPrimary, HexToColor('#E2E8F0'));
  if (Index = 0) and not sel then
    cv.Pen.Style := psDash;
  cv.Brush.Color := IfThen(sel, HexToColor('#EFF6FF'), clWhite);
  cv.RoundRect(r.Left, r.Top, r.Right, r.Bottom, S(12), S(12));
  cv.Pen.Style := psSolid;
  cv.Pen.Width := 1;
  x := r.Left + S(10);
  if Index = 0 then
  begin
    pg := LoadIcon('layers', 'B', S(24));
    t1 := _('Cài đặt chung');
    t2 := _('Áp cho mọi video “Theo chung”');
    t3 := PvCutText(nil) + ' · ' + PvFmtText(nil) + ' · ' + PvPostText(nil);
    bd := '';
  end
  else
  begin
    p := PvItem(Index - 1);
    if p = nil then
      Exit;
    pg := LoadIcon('file-video', 'D', S(24));
    own := p.Own;
    t1 := ExtractFileName(p.Path);
    if p.Probed and p.Info.Ok then
      t2 := ShortDur(p.Info.Dur) + ' · ' + HumanBytes(p.Size)
    else
      t2 := HumanBytes(p.Size);
    if own then
      t3 := PvCutText(p) + ' · ' + PvFmtText(p) + ' · ' + PvPostText(p)
    else
      t3 := _('theo cài đặt chung');
    bd := IfThen(own, _('Riêng'), _('Theo chung'));
  end;
  if pg <> nil then
    cv.Draw(x, r.Top + S(10), pg);
  Inc(x, S(34));
  cv.Brush.Style := bsClear;
  cv.Font.Name := UIFontHead;
  cv.Font.Style := [fsBold];
  cv.Font.Size := FS(9);
  cv.Font.Color := ClrInk;
  cv.TextRect(Rect(x, r.Top + S(4), r.Right - S(70), r.Top + S(24)), x, r.Top + S(4), t1);
  cv.Font.Name := UIFontBody;
  cv.Font.Style := [];
  cv.Font.Size := FS(8);
  cv.Font.Color := ClrMuted;
  cv.TextRect(Rect(x, r.Top + S(24), r.Right - S(8), r.Top + S(42)), x, r.Top + S(24), t2);
  cv.Font.Color := IfThen((Index > 0) and not own, HexToColor('#166534'), HexToColor('#1D4ED8'));
  cv.TextRect(Rect(x, r.Top + S(42), r.Right - S(8), r.Bottom - S(2)), x, r.Top + S(42), t3);
  if bd <> '' then
  begin
    cv.Font.Size := FS(7);
    cv.Font.Style := [fsBold];
    cv.Font.Color := IfThen(own, HexToColor('#5B21B6'), HexToColor('#475569'));
    cv.Brush.Style := bsSolid;
    cv.Brush.Color := IfThen(own, HexToColor('#EDE9FE'), HexToColor('#F1F5F9'));
    cv.Pen.Color := cv.Brush.Color;
    cv.RoundRect(r.Right - cv.TextWidth(bd) - S(20), r.Top + S(6), r.Right - S(8), r.Top + S(22), S(6), S(6));
    cv.TextOut(r.Right - cv.TextWidth(bd) - S(14), r.Top + S(7), bd);
  end;
  cv.Brush.Style := bsSolid;
end;

{ lưu trạng thái trình cắt của video đang mở (đổi video / bước / bấm Xử lý) }
procedure TMainForm.PvSaveEditor;
var
  st: TCutState;
  p: TProcItem;
begin
  if FPvEd = nil then
    Exit;
  p := PvItem(FPvEdIdx);
  if p = nil then
    Exit;
  st := CutEditorGet(FPvEd);
  if CutEditorEdited(FPvEd) and not p.Own then
  begin
    // đang theo chung mà chỉnh đoạn → chuyển sang Riêng, giữ đúng đoạn vừa chỉnh
    p.Own := True;
    p.Spec := FPvCommon.Spec;
    p.PostRule := FPvCommon.PostRule;
    p.CutMode := st.Mode + 1;
  end;
  if p.Own then
    p.Cut := st;
end;

procedure TMainForm.PvCloseEditor;
begin
  PvSaveEditor;
  FreeAndNil(FPvEd);
  FPvEdIdx := -1;
end;

procedure TMainForm.PvListClick(Sender: TObject);
begin
  if (PvList.ItemIndex < 0) or (PvList.ItemIndex = FPvSel) then
    Exit;
  PvCloseEditor;
  FPvSel := PvList.ItemIndex;
  if (FPvSel = 0) and (FPvStep = 1) then
    FPvStep := 2;
  PvShow;
end;

procedure TMainForm.PvStepClick(Sender: TObject);
begin
  PvSaveEditor;
  FPvStep := TComponent(Sender).Tag;
  PvShow;
end;

procedure TMainForm.PvNavClick(Sender: TObject);
begin
  if (TComponent(Sender).Tag > 0) and (FPvStep = 4) then
  begin
    PRun(Sender);
    Exit;
  end;
  PvSaveEditor;
  FPvStep := EnsureRange(FPvStep + TComponent(Sender).Tag, 1, 4);
  PvShow;
end;

procedure TMainForm.PvScopeClick(Sender: TObject);
var
  p: TProcItem;
begin
  p := PvCur;
  if p = nil then
    Exit;
  PvSaveEditor;
  if TComponent(Sender).Tag = 1 then
    PvTouch
  else
    p.Own := False;
  PvCloseEditor;
  PvShow;
end;

procedure TMainForm.PvApplyAll(Sender: TObject);
var
  p: TProcItem;
  i: Integer;
begin
  p := PvCur;
  PvSaveEditor;
  if (p <> nil) and p.Own then
  begin
    // cài đặt của video này thành cài đặt chung (đoạn tự chọn là của riêng video – không chép)
    FPvCommon.CutMode := IfThen(p.CutMode = 2, 0, p.CutMode);
    FPvCommon.Cut.Count := p.Cut.Count;
    FPvCommon.Cut.Sec := p.Cut.Sec;
    FPvCommon.Spec := p.Spec;
    FPvCommon.PostRule := p.PostRule;
    PvSaveCommon;
  end;
  for i := 0 to LvProc.Items.Count - 1 do
    if PvItem(i) <> p then
      PvItem(i).Own := False;
  PvShow;
end;

procedure TMainForm.PvCutClick(Sender: TObject);
var
  m: Integer;
  p: TProcItem;
begin
  m := TComponent(Sender).Tag;
  p := PvCur;
  if (p = nil) and (m = 2) then
    Exit;   // Cài đặt chung: tự chọn đoạn chỉ có ở từng video
  if p <> nil then
  begin
    PvSaveEditor;
    PvTouch;
    p.CutMode := m;
    if m > 0 then
    begin
      p.Cut.Mode := m - 1;
      if FPvEd <> nil then
        CutEditorSetMode(FPvEd, m - 1);
    end;
  end
  else
  begin
    FPvCommon.CutMode := m;
    PvSaveCommon;
  end;
  PvShow;
end;

procedure TMainForm.PvCountChange(Sender: TObject);
begin
  if FPvLoading then
    Exit;
  FPvCommon.Cut.Count := SpPvCount.Value;
  FPvCommon.Cut.Sec := SpPvSec.Value;
  PvSaveCommon;
  PvList.Invalidate;
  PvSummary;
end;

{ sửa chuỗi của đích đang chỉnh (Cài đặt chung / video) rồi nạp lại khung Nâng cao + xem trước }
procedure TMainForm.PvSetSpec(const Spec: string);
var
  p: TProcItem;
begin
  p := PvCur;
  if p <> nil then
  begin
    PvTouch;
    p.Spec := Spec;
  end
  else
  begin
    FPvCommon.Spec := Spec;
    PvSaveCommon;
  end;
  PvShow;
end;

function TMainForm.PvTargetSpec: string;
begin
  Result := PvEff(PvCur).Spec;
end;

procedure TMainForm.PvFmtClick(Sender: TObject);
var
  k: Integer;
begin
  k := TComponent(Sender).Tag;
  if k = 3 then
    PvSetSpec(PvSetStep(PvTargetSpec, skCrop, ''))
  else
    PvSetSpec(PvSetStep(PvTargetSpec, skCrop, PV_FMT_SPEC[k] + IfThen(XPvReframe.Checked and (k in [0, 2]), '@auto', '')));
end;

procedure TMainForm.PvOptChange(Sender: TObject);
var
  sp: string;
begin
  if FPvLoading then
    Exit;
  sp := PvTargetSpec;
  if Sender = XPv1080 then
    sp := PvSetStep(sp, skScale, IfThen(XPv1080.Checked, '1080', ''))
  else if Sender = XPvSpeed then
    sp := PvSetStep(sp, skSpeed, IfThen(XPvSpeed.Checked, '1.5', ''))
  else if Sender = XPvReframe then
  begin
    // chỉ khung dọc / vuông (khung ngang hay giữ nguyên thì không có gì để lia)
    case PvShapeOf(sp) of
      0: sp := PvSetStep(sp, skCrop, PV_FMT_SPEC[0] + IfThen(XPvReframe.Checked, '@auto', ''));
      2: sp := PvSetStep(sp, skCrop, PV_FMT_SPEC[2] + IfThen(XPvReframe.Checked, '@auto', ''));
    end;
  end
  else if Sender = XPvBrand then
    sp := PvSetStep(sp, skBrand, IfThen(XPvBrand.Checked, 'lino', ''))
  else if Sender = CPvSubs then
    case CPvSubs.ItemIndex of
      1: sp := PvSetStep(sp, skSubs, 'srt');
      2: sp := PvSetStep(sp, skSubs, 'burn');
      3: sp := PvSetStep(sp, skSubs, 'karaoke');
    else
      sp := PvSetStep(sp, skSubs, '');
    end;
  PvSetSpec(sp);
end;

procedure TMainForm.PvAdvClick(Sender: TObject);
begin
  PnlPvAdv.Visible := not PnlPvAdv.Visible;
  PvAdvLayout;
end;

{ Xem trước: màn hình rộng → cột bên phải cao hết trang (ảnh GỐC / KẾT QUẢ lớn, các tùy chọn bên trái);
  hẹp → nằm dưới như cũ (mở Nâng cao thì thấp lại, nhường chỗ cho các bước xử lý) }
procedure TMainForm.PvAdvLayout;
var
  pw: Integer;
begin
  pw := PnlPvPage[3].ClientWidth;
  if pw >= S(1250) then
  begin
    if ProcPreview.Align <> alRight then
      ProcPreview.Align := alRight;
    ProcPreview.Visible := True;
    ProcPreview.Width := Max(S(420), pw * 34 div 100);
  end
  else
  begin
    if ProcPreview.Align <> alBottom then
      ProcPreview.Align := alBottom;
    // cửa sổ thấp (VD 1280×620): trang < 360 px → ẩn xem trước, nhường chỗ cho tuỳ chọn định dạng (phóng to cửa sổ là hiện lại)
    ProcPreview.Visible := PnlPvPage[3].ClientHeight >= S(360);
    ProcPreview.Height := Min(IfThen(PnlPvAdv.Visible, S(214), S(236)), PnlPvPage[3].ClientHeight * 55 div 100);
  end;
end;

{ bước 2: có trình cắt + trang đủ rộng → khung hình sang cột phải cao hết trang; không thì về chỗ cũ trong trình cắt }
procedure TMainForm.PvCutDock;
var
  pw: Integer;
  wide: Boolean;
begin
  pw := PnlPvPage[2].ClientWidth;
  wide := (FPvEd <> nil) and PnlPvCutHost.Visible and (pw >= S(1250));
  if wide then
  begin
    PnlPvCutSide.Width := Max(S(480), pw * 36 div 100);
    PnlPvCutSide.Visible := True;
    CutEditorDock(FPvEd, PnlPvCutSide);
  end
  else
  begin
    CutEditorDock(FPvEd, nil);
    PnlPvCutSide.Visible := False;
  end;
end;

procedure TMainForm.PvPage2Resize(Sender: TObject);
begin
  PvCutDock;
end;

procedure TMainForm.PvPage3Resize(Sender: TObject);
begin
  PvAdvLayout;
end;

procedure TMainForm.PvPostChange(Sender: TObject);
var
  r: string;
  p: TProcItem;
begin
  if FPvLoading then
    Exit;
  r := '';
  if XPvPost.Checked and (CPvRule.ItemIndex >= 0) then
  begin
    Store.Lock;
    try
      if CPvRule.ItemIndex < Store.Rules.Count then
        r := Store.Rule(CPvRule.ItemIndex).Name;
    finally
      Store.Unlock;
    end;
  end;
  p := PvCur;
  if p <> nil then
  begin
    PvTouch;
    p.PostRule := r;
  end
  else
  begin
    FPvCommon.PostRule := r;
    PvSaveCommon;
  end;
  PvShow;
end;

{ hiện bước đang chọn cho đích đang chỉnh }
procedure TMainForm.PvShow;
var
  i, n, own, com: Integer;
  p, e: TProcItem;
  st: TProcSteps;
  t: string;
begin
  if PvList = nil then
    Exit;
  if FPvSel > LvProc.Items.Count then
    FPvSel := 0;
  p := PvCur;
  e := PvEff(p);
  FPvLoading := True;
  try
    // bảng dữ liệu ẩn: chỉ chọn đúng video đang chỉnh (chuỗi riêng / xem trước dùng lựa chọn này)
    FProcLoading := True;
    try
      LvProc.ClearSelection;
      if p <> nil then
      begin
        LvProc.Items[FPvSel - 1].Selected := True;
        LvProc.ItemFocused := LvProc.Items[FPvSel - 1];
      end;
      st := PvSteps(e.Spec);
      ProcSetSteps(st);
    finally
      FProcLoading := False;
    end;
    // đầu: đang chỉnh gì
    if p = nil then
    begin
      own := 0;
      com := 0;
      for i := 0 to LvProc.Items.Count - 1 do
        if PvItem(i).Own then
          Inc(own)
        else
          Inc(com);
      LblPvScope.Caption := Format(_('Đang chỉnh: Cài đặt chung – áp cho %d video “Theo chung”'), [com]);
      BtnPvOwn.Visible := False;
      BtnPvCommon.Visible := False;
    end
    else
    begin
      LblPvScope.Caption := Format(_('Đang chỉnh: %s'), [ExtractFileName(p.Path)]);
      BtnPvOwn.Visible := True;
      BtnPvCommon.Visible := True;
      BtnPvOwn.Kind := TBtnKind(IfThen(p.Own, Ord(bkPrimary), Ord(bkLight)));
      BtnPvCommon.Kind := TBtnKind(IfThen(p.Own, Ord(bkLight), Ord(bkPrimary)));
      BtnPvOwn.Invalidate;
      BtnPvCommon.Invalidate;
    end;
    // các bước
    for i := 1 to 4 do
    begin
      if i = FPvStep then
        BtnPvStep[i].Kind := bkPrimary
      else if i < FPvStep then
        BtnPvStep[i].Kind := bkOk
      else
        BtnPvStep[i].Kind := bkLight;
      BtnPvStep[i].Invalidate;
      PnlPvPage[i].Visible := i = FPvStep;
    end;
    BtnPvBack.Visible := FPvStep > 1;
    n := 0;
    for i := 0 to LvProc.Items.Count - 1 do
      Inc(n, PvOutCount(PvItem(i)));
    if FPvStep = 4 then
      BtnPvNext.Caption := Format(_('Bắt đầu tạo %d video'), [n])
    else
      BtnPvNext.Caption := _('Tiếp') + ': ' + Copy(BtnPvStep[FPvStep + 1].Caption, 4, MaxInt);
    BtnPvNext.Icon := IfThen(FPvStep = 4, 'wand-sparkles', 'arrow-right');
    BtnPvNext.Enabled := (FPvStep < 4) or (n > 0);
    PvNavResize(BtnPvNext.Parent);
    // bước 1
    if p = nil then
    begin
      t := Format(_('%d video trong danh sách · %d theo Cài đặt chung · %d cài đặt riêng.'), [LvProc.Items.Count, com, own]);
      if LvProc.Items.Count = 0 then
        t := _('Chưa có video nào – bấm Thêm video, kéo thả video vào cửa sổ, hoặc từ Lịch sử / Thư viện chọn “Cắt và xử lý…”.');
      LblPvSrc.Caption := t;
      BtnPvAll.Visible := False;
    end
    else
    begin
      t := ExtractFileName(p.Path) + LineEnding + ExtractFileDir(p.Path) + LineEnding + HumanBytes(p.Size);
      if p.Probed and p.Info.Ok then
        t := t + ' · ' + ShortDur(p.Info.Dur) + IfThen(p.Info.W > 0, Format(' · %d×%d', [p.Info.W, p.Info.H]), '');
      LblPvSrc.Caption := t;
      BtnPvAll.Visible := p.Own;
    end;
    // bước 2
    for i := 0 to 2 do
      CardPvCut[i].Checked := e.CutMode = i;
    CardPvCut[2].Enabled := p <> nil;
    if p = nil then
      CardPvCut[2].Desc := _('Chỉ dùng cho từng video (chọn video bên trái)')
    else
      CardPvCut[2].Desc := _('Kéo chọn trên thanh thời gian');
    CardPvCut[2].Invalidate;
    PnlPvCutOpt.Visible := (p = nil) and (e.CutMode = 1);
    PnlPvCutTop.Height := IfThen(PnlPvCutOpt.Visible, S(150), S(114));
    SpPvCount.Value := FPvCommon.Cut.Count;
    SpPvSec.Value := FPvCommon.Cut.Sec;
    LblPvCutNote.Caption := _('Mỗi video theo chung được tự tìm đoạn hay lúc xử lý.');
    LblPvCutEmpty.Visible := False;
    if FPvStep = 2 then
    begin
      if (p <> nil) and (e.CutMode > 0) then
      begin
        if (FPvEd = nil) or (FPvEdIdx <> FPvSel - 1) then
        begin
          FreeAndNil(FPvEd);
          if p.Own then
            FPvEd := CutEditorNew(Self, PnlPvCutHost, p.Path, p.Cut)
          else
          begin
            p.Cut.Count := FPvCommon.Cut.Count;
            p.Cut.Sec := FPvCommon.Cut.Sec;
            p.Cut.Mode := 0;
            FPvEd := CutEditorNew(Self, PnlPvCutHost, p.Path, p.Cut);
          end;
          FPvEdIdx := FPvSel - 1;
        end;
        CutEditorSetMode(FPvEd, e.CutMode - 1);
        CutEditorSetSpec(FPvEd, e.Spec);
        PnlPvCutHost.Visible := True;
        PvCutDock;
      end
      else
      begin
        PnlPvCutHost.Visible := False;
        PvCutDock;
        LblPvCutEmpty.Visible := True;
        if e.CutMode = 0 then
          LblPvCutEmpty.Caption := _('Giữ nguyên độ dài – mỗi video ra một video.')
        else
          LblPvCutEmpty.Caption := _('Chọn một video bên trái để xem / chỉnh từng đoạn trên thanh thời gian.');
      end;
    end;
    // bước 3
    i := PvShapeOf(e.Spec);
    for n := 0 to 3 do
      CardPvFmt[n].Checked := n = i;
    XPv1080.Checked := PvHas(e.Spec, skScale, '1080');
    XPvSpeed.Checked := PvHas(e.Spec, skSpeed, '');
    XPvReframe.Checked := PvHas(e.Spec, skCrop, '9:16@auto') or PvHas(e.Spec, skCrop, '1:1@auto');
    XPvReframe.Enabled := i in [0, 2];
    XPvBrand.Checked := PvHas(e.Spec, skBrand, '');
    if PvHas(e.Spec, skSubs, 'karaoke') then CPvSubs.ItemIndex := 3
    else if PvHas(e.Spec, skSubs, 'burn') then CPvSubs.ItemIndex := 2
    else if PvHas(e.Spec, skSubs, 'srt') then CPvSubs.ItemIndex := 1
    else CPvSubs.ItemIndex := 0;
    if FPvStep = 3 then
    begin
      if p <> nil then
        ProcPreview.SetFile(p.Path)
      else if LvProc.Items.Count > 0 then
        ProcPreview.SetFile(PvItem(0).Path)
      else
        ProcPreview.SetFile('');
      ProcPreview.SetSteps(st);
    end;
    // bước 4
    Store.Lock;
    try
      CPvRule.Items.Clear;
      for i := 0 to Store.Rules.Count - 1 do
        CPvRule.Items.Add(_(Store.Rule(i).Name));
      n := -1;
      for i := 0 to Store.Rules.Count - 1 do
        if Store.Rule(i).Name = e.PostRule then
          n := i;
    finally
      Store.Unlock;
    end;
    XPvPost.Checked := e.PostRule <> '';
    CPvRule.ItemIndex := IfThen(n >= 0, n, IfThen(CPvRule.Items.Count > 0, 0, -1));
    CPvRule.Enabled := XPvPost.Checked;
    LblPvPostNote.Caption := IfThen(p = nil, _('(cài đặt chung – cho mọi video “Theo chung”)'), _('(chỉ video này)'));
    if FPvStep = 4 then
      PvBuildOuts;
  finally
    FPvLoading := False;
  end;
  PvList.Invalidate;
  PvSummary;
end;

procedure TMainForm.PvSummary;
var
  p: TProcItem;
begin
  p := PvCur;
  if LvProc.Items.Count = 0 then
    LblPvSum.Caption := _('Thêm video để bắt đầu.')
  else
    LblPvSum.Caption := Format(_('Cắt: %s · Định dạng: %s · %s'), [PvCutText(p), PvFmtText(p), PvPostText(p)]);
end;

{ ---------- bước Xuất: thẻ thành phẩm ---------- }

procedure TMainForm.PvBuildOuts;
var
  i, k, x, y, cw, ch, cols, col: Integer;
  p, e: TProcItem;
  segs: TCutSegs;
  pnl: TPanel;
  img: TImage;
  lbl: TLabel;
  b: TTvaButton;
  vertical: Boolean;
  shape: Integer;

  procedure AddCard(const Src: string; T, Len: Double; const Ttl, Spec: string);
  begin
    pnl := TPanel.Create(SbPvOuts);
    pnl.Parent := SbPvOuts;
    pnl.BevelOuter := bvNone;
    pnl.Color := ClrSoft;
    pnl.SetBounds(S(20) + col * (cw + S(12)), y, cw, ch);
    img := TImage.Create(pnl);
    img.Parent := pnl;
    img.SetBounds(S(8), S(8), cw - S(16), ch - S(90));
    img.Center := True;
    img.Proportional := True;
    img.Stretch := True;
    img.Cursor := crHandPoint;
    img.Hint := _('Phát thử (xử lý thật vài giây đầu)');
    img.ShowHint := True;
    img.OnClick := @PvTrialClick;
    img.Tag := FPvOuts.Count;
    FPvOuts.Add(Format('%s'#9'%s'#9'%s'#9'%s', [Src, FloatToStr(T, DotFmt), FloatToStr(Len, DotFmt), Spec]));
    FPvImgs.Add(img);
    lbl := TLabel.Create(pnl);
    lbl.Parent := pnl;
    lbl.ShowAccelChar := False;
    lbl.AutoSize := False;
    lbl.Alignment := taCenter;
    lbl.Font.Name := UIFontHead;
    lbl.Font.Style := [fsBold];
    lbl.Font.Color := ClrInk;
    lbl.Caption := Ttl;
    lbl.SetBounds(S(4), ch - S(80), cw - S(8), S(20));
    lbl := TLabel.Create(pnl);
    lbl.Parent := pnl;
    lbl.ShowAccelChar := False;
    lbl.AutoSize := False;
    lbl.Alignment := taCenter;
    lbl.Font.Size := FS(8);
    lbl.Font.Color := ClrMuted;
    lbl.Caption := PvShapeName(PvShapeOf(Spec)) + IfThen(Len > 0, ' · ' + ShortDur(Len), '') + LineEnding + PvPostText(p);
    lbl.SetBounds(S(4), ch - S(60), cw - S(8), S(34));
    b := MkBtn(pnl, _('Phát thử'), 'play', bkLight, @PvTrialClick);
    b.Tag := FPvOuts.Count - 1;
    b.FitWidth;
    b.SetBounds((cw - b.Width) div 2, ch - S(30), b.Width, S(26));
    Inc(col);
    if col >= cols then
    begin
      col := 0;
      Inc(y, ch + S(12));
    end;
  end;

begin
  // xoá thẻ cũ
  SbPvOuts.VertScrollBar.Position := 0;
  PnlPvOutHead.Width := SbPvOuts.ClientWidth;
  for i := SbPvOuts.ControlCount - 1 downto 0 do
    if SbPvOuts.Controls[i] <> PnlPvOutHead then
      SbPvOuts.Controls[i].Free;
  FPvOuts.Clear;
  FPvImgs.Clear;
  FPvThumbNext := 0;
  cw := S(170);
  ch := S(250);
  cols := Max(1, (SbPvOuts.ClientWidth - S(40)) div (cw + S(12)));
  y := PnlPvOutHead.Height + S(4);
  for i := 0 to LvProc.Items.Count - 1 do
  begin
    p := PvItem(i);
    e := PvEff(p);
    lbl := TLabel.Create(SbPvOuts);
    lbl.Parent := SbPvOuts;
    lbl.ShowAccelChar := False;
    lbl.Font.Name := UIFontHead;
    lbl.Font.Style := [fsBold];
    lbl.Font.Color := ClrInk;
    lbl.Caption := ExtractFileName(p.Path) + '   ·   ' + IfThen(p.Own, _('Riêng'), _('Theo chung')) + '   ·   ' +
      Format(_('%d video'), [PvOutCount(p)]);
    lbl.SetBounds(S(20), y, S(900), S(22));
    Inc(y, S(28));
    col := 0;
    segs := nil;
    if e.CutMode = 2 then
      segs := CutChosen(PvCutOf(p))
    else if (e.CutMode = 1) and p.Own then
      segs := CutChosen(PvCutOf(p));
    if Length(segs) > 0 then
      for k := 0 to High(segs) do
        AddCard(p.Path, segs[k].A, segs[k].B - segs[k].A, Format(_('Đoạn %d'), [k + 1]), e.Spec)
    else if e.CutMode = 1 then
    begin
      for k := 1 to e.Cut.Count do
        AddCard(p.Path, -1, e.Cut.Sec, Format(_('Đoạn hay %d (tìm lúc xử lý)'), [k]), e.Spec);
    end
    else if e.Spec <> '' then
      AddCard(p.Path, 0, IfThen(p.Probed and p.Info.Ok, p.Info.Dur, 0), _('Cả video'), e.Spec)
    else
    begin
      lbl := TLabel.Create(SbPvOuts);
      lbl.Parent := SbPvOuts;
      lbl.ShowAccelChar := False;
      lbl.Font.Color := ClrWarn;
      lbl.Caption := _('Không có gì để làm – chọn cắt đoạn hoặc đổi định dạng cho video này.');
      lbl.SetBounds(S(20), y, S(900), S(22));
      Inc(y, S(30));
    end;
    if col > 0 then
      Inc(y, ch + S(12));
    Inc(y, S(6));
  end;
end;

procedure TMainForm.PvTrialClick(Sender: TObject);
var
  f: TStringArray;
  k: Integer;
begin
  k := TComponent(Sender).Tag;
  if (k < 0) or (k >= FPvOuts.Count) or (FPvTrial <> nil) then
    Exit;
  f := FPvOuts[k].Split([#9]);
  FPvTrial := TPvFrameJob.Create(True);
  FPvTrial.FreeOnTerminate := False;
  FPvTrial.Trial := True;
  FPvTrial.Src := f[0];
  FPvTrial.T := Max(0, StrToFloatDef(f[1], 0, DotFmt));
  FPvTrial.Len := 6;
  FPvTrial.Spec := f[3];
  FPvTrial.Dst := IncludeTrailingPathDelimiter(GetTempDir) + Format('tva-trial-%d-%d', [GetProcessID, k]);
  FPvTrial.Start;
  LblPvSum.Caption := _('Đang xử lý thử 6 giây…');
end;

{ luồng khung hình thành phẩm (lần lượt) + bản phát thử xong thì mở }
procedure TMainForm.PvTick(Sender: TObject);
var
  f: TStringArray;
  t: Double;
  e: string;
begin
  if (FPvTrial <> nil) and FPvTrial.Finished then
  begin
    if FPvTrial.Ok then
    begin
      PvSummary;
      if not PlayAt(FPvTrial.OutFile, 0, 0, e) then
        OpenDocument(FPvTrial.OutFile);
    end
    else
      LblPvSum.Caption := _('Không xử lý thử được: ') + FPvTrial.Err;
    FreeAndNil(FPvTrial);
  end;
  // đang chỉnh đoạn trong trình cắt → cập nhật tóm tắt / danh sách
  if (FPvEd <> nil) and (FPvStep = 2) and TsProc.Visible and (LblPvSum.Tag <> Length(CutChosen(CutEditorGet(FPvEd)))) then
  begin
    LblPvSum.Tag := Length(CutChosen(CutEditorGet(FPvEd)));
    PvSummary;
    PvList.Invalidate;
  end;
  if FPvThumb <> nil then
  begin
    if not FPvThumb.Finished then
      Exit;
    if FPvThumb.Ok and (FPvThumb.Tag < FPvImgs.Count) then
    try
      TImage(FPvImgs[FPvThumb.Tag]).Picture.LoadFromFile(FPvThumb.Dst);
    except
    end;
    DeleteFile(FPvThumb.Dst);
    FreeAndNil(FPvThumb);
  end;
  if (FPvStep <> 4) or (FPvThumbNext >= FPvOuts.Count) or not TsProc.Visible then
    Exit;
  f := FPvOuts[FPvThumbNext].Split([#9]);
  t := StrToFloatDef(f[1], 0, DotFmt);
  if t < 0 then
    t := 0
  else
    t := t + Min(2, StrToFloatDef(f[2], 0, DotFmt) / 3);
  FPvThumb := TPvFrameJob.Create(True);
  FPvThumb.FreeOnTerminate := False;
  FPvThumb.Src := f[0];
  FPvThumb.T := t;
  FPvThumb.VF := PvVF(f[3]);
  FPvThumb.Tag := FPvThumbNext;
  FPvThumb.Dst := IncludeTrailingPathDelimiter(GetTempDir) + Format('tva-out-%d-%d.png', [GetProcessID, FPvThumbNext]);
  Inc(FPvThumbNext);
  FPvThumb.Start;
end;

{ ---------- Lịch sử / Thư viện / thẻ live › Cắt và xử lý… ---------- }
procedure TMainForm.PvOpenCut(const AFile: string);
var
  i: Integer;
  p: TProcItem;
begin
  if not FileExists(AFile) then
    Exit;
  ProcAddFiles([AFile]);
  for i := 0 to LvProc.Items.Count - 1 do
    if SameFileName(PvItem(i).Path, AFile) then
    begin
      PvCloseEditor;
      p := PvItem(i);
      if not p.Own then
      begin
        FPvSel := i + 1;
        PvTouch;
      end;
      p.CutMode := 1;
      p.Cut.Mode := 0;
      FPvSel := i + 1;
      Break;
    end;
  FPvStep := 2;
  Pages.ActivePage := TsProc;
  PvRefreshList;
  PvShow;
end;
