{ tVideoAuto – hộp thoại "Kích hoạt Pro" (theo tFolderAudit tfa_proform, bố cục tGKIT: thanh đầu · nội dung cuộn · chân cố định):
  tình trạng (dùng thử / đã kích hoạt / hết hạn), mã máy, kích hoạt online bằng mã ngắn TVA-XXXX-… hoặc offline bằng
  mã dài TVA1-… / file .lic (cả mã trọn bộ tKit TKS-… / TKS1-…), kích hoạt máy không có Internet (trang tBox trên máy khác), gỡ mã khỏi máy, Mua / gia hạn Pro.
  Mở từ Giới thiệu › Kích hoạt Pro và từ thông báo "… là tính năng PRO". }
unit tva_proform;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, StdCtrls, ExtCtrls, tva_field;

procedure ShowProActivate(AOwner: TComponent);
{ thông báo tính năng PRO bị khóa + nút "Kích hoạt Pro…"; Feature = tên tính năng }
procedure ProLockedDlg(const Feature: string);
{ đặt lại giới hạn tính năng theo tình trạng Pro hiện tại (sau khi kích hoạt / gỡ mã) }
procedure ApplyProState;
{ danh sách tính năng PRO của tVideoAuto (cho hộp Kích hoạt / trang giới thiệu) }
function ProFeatureList: string;

implementation

uses
  Dialogs, Clipbrd, LCLIntf, Math, tva_ui, tva_i18n, tva_license, tva_brand, tva_model;

type
  TProForm = class(TForm)
  private
    LblState, LblInfo, LblMid, LblMsg: TLabel;
    Memo: TMemo;
    FBox: TScrollBox;
    FFoot: TPanel;
    FClose: TTvaButton;
    procedure Refresh;
    procedure Msg(const AText: string; C: TColor);
    procedure ActivateClick(Sender: TObject);
    procedure FileClick(Sender: TObject);
    procedure PasteClick(Sender: TObject);
    procedure CopyMidClick(Sender: TObject);
    procedure OfflineClick(Sender: TObject);
    procedure RemoveClick(Sender: TObject);
    procedure BuyClick(Sender: TObject);
    procedure CloseClick(Sender: TObject);
    procedure FootResize(Sender: TObject);
  public
    constructor CreateDlg(AOwner: TComponent);
  end;

function ProFeatureList: string;
begin
  Result := _('Từ 2 biến ngẫu nhiên trở lên ({random2}, {random3}…) trong tên file, thư mục, tiêu đề, mô tả, thẻ tải lên') + ' · ' +
    _('Trợ lý AI (MCP): Claude, VS Code Copilot, Cursor… điều khiển tVideoAuto – trên máy này hoặc từ xa');
end;

procedure ApplyProState;
begin
  ResetProState;
  if ProActive then
    SetRandomLimit(MaxInt)
  else
    SetRandomLimit(FREE_RANDOM_VARS);
end;

constructor TProForm.CreateDlg(AOwner: TComponent);
var
  hd: TTvaHeader;
  x0, w, y, bx: Integer;
  l: TLabel;
  ln: TPanel;

  function Lbl(const Cap: string; AY, H: Integer; Muted: Boolean = False): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent := FBox;
    Result.ShowAccelChar := False;
    Result.AutoSize := False;
    Result.WordWrap := True;
    Result.Caption := Cap;
    if Muted then
      Result.Font.Color := ClrMuted
    else
      Result.Font.Color := ClrText;
    Result.SetBounds(x0, AY, w, H);
  end;

  function Btn(const Cap, Ic: string; X, AY: Integer; Ev: TNotifyEvent; K: TBtnKind = bkLight): TTvaButton;
  begin
    Result := TTvaButton.Create(Self);
    Result.Parent := FBox;
    Result.Kind := K;
    Result.Icon := Ic;
    Result.Caption := Cap;
    Result.Height := S(32);
    Result.FitWidth;
    Result.SetBounds(X, AY, Result.Width, S(32));
    Result.OnClick := Ev;
  end;

begin
  inherited CreateNew(AOwner, 1);
  Caption := _('Kích hoạt Pro') + ' – ' + AppName;
  BorderStyle := bsDialog;
  Position := poOwnerFormCenter;
  Font.Name := UIFontBody;
  Font.Size := FS(9);
  Color := clWhite;
  x0 := S(24);
  w := S(620);
  ClientWidth := w + 2 * x0 + S(16);
  hd := TTvaHeader.Create(Self);
  hd.Parent := Self;
  hd.Align := alTop;
  hd.SubTitle := _('Kích hoạt Pro');

  // chân cố định
  FFoot := TPanel.Create(Self);
  FFoot.Parent := Self;
  FFoot.Align := alBottom;
  FFoot.Height := S(60);
  FFoot.BevelOuter := bvNone;
  FFoot.Color := ClrSoft;
  FFoot.ParentColor := False;
  ln := TPanel.Create(Self);
  ln.Parent := FFoot;
  ln.Align := alTop;
  ln.Height := 1;
  ln.BevelOuter := bvNone;
  ln.Color := ClrLine;
  ln.ParentColor := False;
  with TTvaButton.Create(Self) do
  begin
    Parent := FFoot;
    Kind := bkOk;
    Icon := 'external-link';
    Caption := _('Mua / gia hạn Pro');
    Height := S(36);
    FitWidth;
    SetBounds(S(24), S(12), Width, S(36));
    OnClick := @BuyClick;
  end;
  FClose := TTvaButton.Create(Self);
  FClose.Parent := FFoot;
  FClose.Kind := bkPrimary;
  FClose.Upper := True;
  FClose.Caption := _('Đóng');
  FClose.SetBounds(0, S(12), S(110), S(36));
  FClose.OnClick := @CloseClick;
  FFoot.OnResize := @FootResize;

  FBox := TScrollBox.Create(Self);
  FBox.Parent := Self;
  FBox.Align := alClient;
  FBox.BorderStyle := bsNone;
  FBox.Color := clWhite;
  FBox.HorzScrollBar.Visible := False;

  y := S(16);
  LblState := Lbl('', y, S(26));
  LblState.Font.Name := UIFontHead;
  LblState.Font.Style := [fsBold];
  LblState.Font.Size := FS(11);
  Inc(y, S(30));
  LblInfo := Lbl('', y, S(42), True);
  Inc(y, S(48));
  LblMid := Lbl('', y + S(6), S(22));
  LblMid.Font.Name := UIFontHead;
  with Btn(_('Chép mã máy'), 'copy', 0, y, @CopyMidClick) do
    Left := x0 + w - Width;
  Inc(y, S(42));
  l := Lbl(_('Nhập mã ngắn TVA-XXXX-XXXX-XXXX-XXXX để kích hoạt online (máy chủ đếm số máy), hoặc dán mã dài TVA1-… / mở file .lic để kích hoạt không cần mạng.'),
    y, S(42));
  l.Font.Color := ClrInk;
  Inc(y, S(46));
  // mã trọn bộ tKit (TKS) – một mã mở Pro mọi app tKit trên máy (skill TS-SKILL / tkit_license)
  l := Lbl(_('Có mã trọn bộ tKit (TKS-… / TKS1-…)? Nhập ở đây – mở Pro mọi app tKit trên máy này, app tKit khác tự nhận.'), y, S(42));
  Inc(y, S(46));
  Memo := TMemo.Create(Self);
  Memo.Parent := FBox;
  Memo.SetBounds(x0, y, w, S(70));
  Memo.ScrollBars := ssAutoVertical;
  Memo.WordWrap := True;
  Inc(y, S(84));
  bx := x0;
  bx := Btn(_('Kích hoạt'), 'key-round', bx, y, @ActivateClick, bkPrimary).BoundsRect.Right + S(8);
  bx := Btn(_('Mở file .lic…'), 'folder-open', bx, y, @FileClick).BoundsRect.Right + S(8);
  bx := Btn(_('Dán'), 'clipboard-paste', bx, y, @PasteClick).BoundsRect.Right + S(8);
  Btn(_('Gỡ mã khỏi máy này'), 'trash-2', bx, y, @RemoveClick);
  Inc(y, S(42));
  LblMsg := Lbl('', y, S(40));
  Inc(y, S(44));
  Lbl(_('Máy không có Internet: mở trang kích hoạt trên điện thoại / máy khác, nhập mã ngắn + mã máy này → nhận mã dài gắn máy này rồi dán vào ô trên.'),
    y, S(42), True);
  Inc(y, S(46));
  Btn(_('Chép link trang kích hoạt'), 'link', x0, y, @OfflineClick);
  Inc(y, S(46));
  l := Lbl(_('Tính năng PRO:') + ' ' + ProFeatureList + '.', y, S(62), True);   // 3 dòng
  Inc(y, S(66));
  l := Lbl(_('Phần miễn phí (tải video, ghi live, theo dõi kênh, quy tắc, xử lý video, Thư viện, tải lên…) vẫn dùng bình thường khi hết dùng thử.'),
    y, S(42), True);
  Inc(y, S(52));
  ClientHeight := Min(hd.Height + y + FFoot.Height, Screen.WorkAreaHeight * 85 div 100 - S(40));
  Refresh;
end;

procedure TProForm.FootResize(Sender: TObject);
begin
  FClose.SetBounds(FFoot.ClientWidth - S(24) - FClose.Width, S(12), FClose.Width, S(36));
end;

procedure TProForm.Msg(const AText: string; C: TColor);
begin
  LblMsg.Font.Color := C;
  LblMsg.Caption := AText;
end;

procedure TProForm.Refresh;
var
  L: TLicense;
  t: string;
begin
  ApplyProState;
  LblState.Caption := ProStatusText;
  case ProState of
    psLicensed: LblState.Font.Color := ClrOk;
    psTrial: LblState.Font.Color := ClrPrimary;
  else
    LblState.Font.Color := ClrDanger;
  end;
  if CurrentLicense(L) then
  begin
    t := Format(_('Số mã %s · cấp ngày %s · %s'), [L.Id, FormatDateTime('dd"/"mm"/"yyyy', L.Issued), PlanName(L.Plan)]);
    if L.Updates > 0 then
      t := t + ' · ' + Format(_('cập nhật tới %s'), [FormatDateTime('dd"/"mm"/"yyyy', L.Updates)]);
    if L.Mid <> '' then
      t := t + LineEnding + _('Đã kích hoạt online cho máy này.')
    else
      t := t + LineEnding + _('Mã offline – dùng theo số máy đã mua (không gắn máy cụ thể).');
    LblInfo.Caption := t;
  end
  else
    LblInfo.Caption := Format(_('Chưa có mã kích hoạt. Dùng thử Pro %d ngày tính từ lần chạy đầu; sau đó các tính năng PRO khóa lại, phần miễn phí vẫn dùng bình thường.'),
      [TRIAL_DAYS]);
  LblMid.Caption := _('Mã máy này:') + ' ' + MachineId + '   (' + MachineName + ')';
end;

procedure TProForm.ActivateClick(Sender: TObject);
var
  t, err: string;
  L: TLicense;
  ok: Boolean;
begin
  t := Trim(Memo.Text);
  if t = '' then
  begin
    Msg(_('Hãy nhập hoặc dán mã kích hoạt.'), ClrDanger);
    Exit;
  end;
  Msg(_('Đang kích hoạt…'), ClrMuted);
  Application.ProcessMessages;
  Screen.Cursor := crHourGlass;
  try
    if IsShortKey(t) then
      ok := ActivateOnline(t, L, err)
    else if IsLongLicense(t) then
      ok := InstallLicense(t, L, err)
    else
    begin
      ok := False;
      err := _('Mã không đúng dạng: mã ngắn TVA-XXXX-XXXX-XXXX-XXXX hoặc mã dài bắt đầu bằng TVA1-. Mã trọn bộ tKit: TKS-… / TKS1-….');
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  if ok then
  begin
    Memo.Clear;
    Refresh;
    Msg(Format(_('Đã kích hoạt Pro cho %s. Cảm ơn bạn đã ủng hộ tinsoftware!'), [L.Org]), ClrOk);
  end
  else
    Msg(err, ClrDanger);
end;

procedure TProForm.FileClick(Sender: TObject);
var
  od: TOpenDialog;
  L: TLicense;
  err: string;
begin
  od := TOpenDialog.Create(Self);
  try
    od.Filter := _('Mã kích hoạt') + ' (*.lic;*.txt)|*.lic;*.txt|' + _('Tất cả') + '|*';
    if not od.Execute then
      Exit;
    if InstallLicense(od.FileName, L, err) then
    begin
      Refresh;
      Msg(Format(_('Đã kích hoạt Pro cho %s. Cảm ơn bạn đã ủng hộ tinsoftware!'), [L.Org]), ClrOk);
    end
    else
      Msg(err, ClrDanger);
  finally
    od.Free;
  end;
end;

procedure TProForm.PasteClick(Sender: TObject);
begin
  Memo.Text := Trim(Clipboard.AsText);
end;

procedure TProForm.CopyMidClick(Sender: TObject);
begin
  Clipboard.AsText := MachineId;
  Msg(_('Đã chép mã máy.'), ClrOk);
end;

procedure TProForm.OfflineClick(Sender: TObject);
var
  k: string;
begin
  k := Trim(Memo.Text);
  if not IsShortKey(k) then
    k := '';
  Clipboard.AsText := OfflineActivateUrl(k, CurLang = 'en');
  Msg(_('Đã chép link trang kích hoạt (kèm mã máy này) – mở trên điện thoại / máy có Internet.'), ClrOk);
end;

procedure TProForm.RemoveClick(Sender: TObject);
var
  L: TLicense;
  m: string;
begin
  if not CurrentLicense(L) then
  begin
    Msg(_('Máy này chưa có mã kích hoạt.'), ClrMuted);
    Exit;
  end;
  if MessageDlg(AppName, _('Gỡ mã kích hoạt Pro khỏi máy này? Các tính năng PRO sẽ khóa lại.'), mtConfirmation,
    [mbYes, mbNo], 0) <> mrYes then
    Exit;
  Screen.Cursor := crHourGlass;
  try
    RemoveLicense(m);
  finally
    Screen.Cursor := crDefault;
  end;
  Refresh;
  if m = '' then
    m := _('Đã gỡ mã kích hoạt.');
  Msg(m, ClrMuted);
end;

procedure TProForm.BuyClick(Sender: TObject);
begin
  OpenURL(LICENSE_BUY_URL);
end;

procedure TProForm.CloseClick(Sender: TObject);
begin
  ModalResult := mrClose;
end;

procedure ShowProActivate(AOwner: TComponent);
var
  f: TProForm;
begin
  f := TProForm.CreateDlg(AOwner);
  try
    f.ShowModal;
  finally
    f.Free;
  end;
end;

procedure ProLockedDlg(const Feature: string);
begin
  if QuestionDlg(AppName, Format(_('%s là tính năng PRO.'), [Feature]) + ' ' + ProStatusText + '.', mtInformation,
    [mrYes, _('Kích hoạt Pro…'), mrCancel, _('Đóng')], 0) = mrYes then
    ShowProActivate(Application.MainForm);
end;

end.
