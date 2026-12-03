{ tVideoAuto – hộp thoại dựng bằng code: sửa kênh (một dòng bảng mapping), sửa quy tắc xử lý, giới thiệu. }
unit tva_dialogs;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, StrUtils, Math, Forms, Dialogs, Controls, Graphics, StdCtrls, ExtCtrls, Spin, LCLIntf, tva_model;

type
  { TFieldForm – hộp thoại nhiều ô nhập xếp dọc: nhãn trái, ô nhập phải, ghi chú nhỏ bên dưới }

  TFieldForm = class(TForm)
  private
    FBox: TScrollBox;
    FY: Integer;
    FLabelW, FFieldW: Integer;
    FLastNote: TLabel;
    procedure OkClick(Sender: TObject);
    procedure CancelClick(Sender: TObject);
  protected
    function Validate: Boolean; virtual;
  public
    constructor CreateDlg(AOwner: TComponent; const ACaption: string; AWidth: Integer);
    procedure Section(const Title: string);
    function AddEdit(const Cap, Value: string; const ANote: string = ''): TEdit;
    function AddCombo(const Cap: string; const Items: array of string; Index: Integer; const ANote: string = ''): TComboBox;
    function AddCheck(const Cap: string; Value: Boolean; const ANote: string = ''): TCheckBox;
    function AddSpin(const Cap: string; Value, AMin, AMax: Integer; const ANote: string = ''): TSpinEdit;
    function AddMemo(const Cap, Value: string; Lines: Integer; const ANote: string = ''): TMemo;
    procedure AddNote(const AText: string; Clr: TColor);
    procedure Finish;
    property LastNote: TLabel read FLastNote;
  end;

function EditChannel(AOwner: TComponent; C: TChannel; IsNew: Boolean): Boolean;
function EditRule(AOwner: TComponent; R: TRule; IsNew: Boolean): Boolean;
procedure ShowAbout(AOwner: TComponent);

implementation

uses
  tva_brand, tva_ui, tva_sys, tva_i18n, tva_youtube, tva_proc;

{ TFieldForm }

constructor TFieldForm.CreateDlg(AOwner: TComponent; const ACaption: string; AWidth: Integer);
var
  bar: TPanel;
  b: TTvaButton;
begin
  inherited CreateNew(AOwner, 1);
  Caption := ACaption;
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu];
  Position := poOwnerFormCenter;
  Font.Name := UIFontBody;
  Font.Size := FS(9);
  Color := clWhite;
  ClientWidth := S(AWidth);
  FLabelW := S(170);
  FFieldW := ClientWidth - FLabelW - S(56);
  bar := TPanel.Create(Self);
  bar.Parent := Self;
  bar.Align := alBottom;
  bar.Height := S(56);
  bar.BevelOuter := bvNone;
  bar.Color := ClrSoft;
  b := TTvaButton.Create(Self);
  b.Parent := bar;
  b.Kind := bkPrimary;
  b.Upper := True;
  b.Icon := 'check';
  b.Caption := _('Lưu');
  b.SetBounds(ClientWidth - S(250), S(10), S(110), S(36));
  b.Anchors := [akTop, akRight];
  b.OnClick := @OkClick;
  b := TTvaButton.Create(Self);
  b.Parent := bar;
  b.Kind := bkLight;
  b.Caption := _('Huỷ');
  b.SetBounds(ClientWidth - S(130), S(10), S(110), S(36));
  b.Anchors := [akTop, akRight];
  b.OnClick := @CancelClick;
  FBox := TScrollBox.Create(Self);
  FBox.Parent := Self;
  FBox.Align := alClient;
  FBox.BorderStyle := bsNone;
  FBox.Color := clWhite;
  FBox.HorzScrollBar.Visible := False;
  FY := S(14);
end;

procedure TFieldForm.Section(const Title: string);
var
  l: TLabel;
begin
  if FY > S(20) then
    Inc(FY, S(8));
  l := TLabel.Create(Self);
  l.Parent := FBox;
  l.ShowAccelChar := False;
  l.Caption := Title;
  l.Font.Name := UIFontHead;
  l.Font.Style := [fsBold];
  l.Font.Size := FS(10);
  l.Font.Color := ClrInk;
  l.SetBounds(S(20), FY, FLabelW + FFieldW, S(22));
  Inc(FY, S(28));
end;

function MkLabel(F: TFieldForm; P: TWinControl; const Cap: string; X, Y, W: Integer): TLabel;
begin
  Result := TLabel.Create(F);
  Result.Parent := P;
  Result.ShowAccelChar := False;
  Result.Caption := Cap;
  Result.Font.Color := ClrText;
  Result.SetBounds(X, Y + S(4), W, S(20));
end;

procedure TFieldForm.AddNote(const AText: string; Clr: TColor);
var
  l: TLabel;
begin
  l := TLabel.Create(Self);
  l.Parent := FBox;
  l.AutoSize := False;
  l.WordWrap := True;
  l.ShowAccelChar := False;
  l.Caption := AText;
  l.Font.Size := FS(8);
  l.Font.Color := Clr;
  l.SetBounds(S(20) + FLabelW, FY - S(4), FFieldW, S(18) * (1 + Length(AText) div 80));
  Inc(FY, l.Height + S(4));
  FLastNote := l;
end;

function TFieldForm.AddEdit(const Cap, Value: string; const ANote: string): TEdit;
begin
  MkLabel(Self, FBox, Cap, S(20), FY, FLabelW - S(8));
  Result := TEdit.Create(Self);
  Result.Parent := FBox;
  Result.Text := Value;
  Result.SetBounds(S(20) + FLabelW, FY, FFieldW, S(28));
  Inc(FY, S(36));
  if ANote <> '' then
    AddNote(ANote, ClrMuted);
end;

function TFieldForm.AddCombo(const Cap: string; const Items: array of string; Index: Integer; const ANote: string): TComboBox;
var
  itm: string;
begin
  MkLabel(Self, FBox, Cap, S(20), FY, FLabelW - S(8));
  Result := TComboBox.Create(Self);
  Result.Parent := FBox;
  Result.Style := csDropDownList;
  for itm in Items do
    Result.Items.Add(itm);
  Result.ItemIndex := Index;
  Result.SetBounds(S(20) + FLabelW, FY, FFieldW, S(28));
  Inc(FY, S(36));
  if ANote <> '' then
    AddNote(ANote, ClrMuted);
end;

function TFieldForm.AddCheck(const Cap: string; Value: Boolean; const ANote: string): TCheckBox;
begin
  Result := TCheckBox.Create(Self);
  Result.Parent := FBox;
  Result.Caption := StringReplace(Cap, '&', '&&', [rfReplaceAll]);
  Result.Checked := Value;
  Result.SetBounds(S(20) + FLabelW, FY, FFieldW, S(24));
  Inc(FY, S(30));
  if ANote <> '' then
    AddNote(ANote, ClrMuted);
end;

function TFieldForm.AddSpin(const Cap: string; Value, AMin, AMax: Integer; const ANote: string): TSpinEdit;
begin
  MkLabel(Self, FBox, Cap, S(20), FY, FLabelW - S(8));
  Result := TSpinEdit.Create(Self);
  Result.Parent := FBox;
  Result.MinValue := AMin;
  Result.MaxValue := AMax;
  Result.Value := Value;
  Result.SetBounds(S(20) + FLabelW, FY, S(110), S(28));
  Inc(FY, S(36));
  if ANote <> '' then
    AddNote(ANote, ClrMuted);
end;

function TFieldForm.AddMemo(const Cap, Value: string; Lines: Integer; const ANote: string): TMemo;
begin
  MkLabel(Self, FBox, Cap, S(20), FY, FLabelW - S(8));
  Result := TMemo.Create(Self);
  Result.Parent := FBox;
  Result.Text := Value;
  Result.ScrollBars := ssAutoVertical;
  Result.SetBounds(S(20) + FLabelW, FY, FFieldW, S(20) * Lines + S(8));
  Inc(FY, Result.Height + S(8));
  if ANote <> '' then
    AddNote(ANote, ClrMuted);
end;

procedure TFieldForm.Finish;
begin
  ClientHeight := Min(FY + S(20) + S(56), Screen.WorkAreaHeight - S(80));
end;

function TFieldForm.Validate: Boolean;
begin
  Result := True;
end;

procedure TFieldForm.OkClick(Sender: TObject);
begin
  if Validate then
    ModalResult := mrOk;
end;

procedure TFieldForm.CancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

{ ---------- sửa kênh ---------- }

type
  TChannelForm = class(TFieldForm)
  public
    EUrl, EName, EGroup, EHours, ENote: TEdit;
    CPlat, CQual, CRule: TComboBox;
    XEnabled, XLive, XNew: TCheckBox;
    SLive, SNew: TSpinEdit;
    procedure UrlChange(Sender: TObject);
  protected
    function Validate: Boolean; override;
  end;

procedure TChannelForm.UrlChange(Sender: TObject);
var
  p: TPlatform;
begin
  p := DetectPlatform(EUrl.Text);
  if p <> plUnknown then
    CPlat.ItemIndex := Ord(p);
end;

function TChannelForm.Validate: Boolean;
begin
  Result := Trim(EUrl.Text) <> '';
  if not Result then
  begin
    MessageDlg(AppName, _('Nhập link kênh hoặc @tên kênh.'), mtWarning, [mbOK], 0);
    EUrl.SetFocus;
  end
  else if not WindowValid(EHours.Text) then
  begin
    Result := False;
    MessageDlg(AppName, _('Lịch / khung giờ chưa đúng. Ví dụ đúng: T2-T6 18:00-23:59; T7+CN · 01:00-06:00'), mtWarning, [mbOK], 0);
    EHours.SetFocus;
  end;
end;

function EditChannel(AOwner: TComponent; C: TChannel; IsNew: Boolean): Boolean;
var
  f: TChannelForm;
  plats, quals, rules: array of string;
  p: TPlatform;
  q: TQuality;
  i, ri: Integer;
begin
  SetLength(plats, Ord(High(TPlatform)) + 1);
  for p := Low(TPlatform) to High(TPlatform) do
    plats[Ord(p)] := _(PlatformNames[p]);
  SetLength(quals, Ord(High(TQuality)) + 1);
  for q := Low(TQuality) to High(TQuality) do
    quals[Ord(q)] := _(QualityNames[q]);
  SetLength(rules, Store.Rules.Count);
  ri := 0;
  for i := 0 to Store.Rules.Count - 1 do
  begin
    rules[i] := Store.Rule(i).Name;
    if SameText(Store.Rule(i).Name, C.Rule) then
      ri := i;
  end;
  f := TChannelForm.CreateDlg(AOwner, IfThen(IsNew, _('Thêm kênh theo dõi'), _('Sửa kênh')), 640);
  try
    f.Section(_('Kênh'));
    f.EUrl := f.AddEdit(_('Link / @tên kênh'), IfThen(C.Url <> '', C.Url, C.Handle),
      _('VD: https://www.tiktok.com/@tenkenh · @tenkenh (TikTok) · https://www.youtube.com/@kenh · https://www.twitch.tv/kenh'));
    f.EUrl.OnChange := @f.UrlChange;
    f.CPlat := f.AddCombo(_('Nền tảng'), plats, Ord(C.Platform));
    f.EName := f.AddEdit(_('Tên hiển thị'), C.Name, _('Dùng đặt tên thư mục / file. Để trống = @tên kênh.'));
    f.EGroup := f.AddEdit(_('Nhóm'), C.Group, _('VD: Bán hàng, Đối tác A – thư mục cấp 1 khi quy tắc có {group}.'));
    f.XEnabled := f.AddCheck(_('Đang dùng (bỏ chọn để tạm dừng kênh này)'), C.Enabled);
    f.Section(_('Tự động'));
    f.XLive := f.AddCheck(_('Tự phát hiện & ghi livestream'), C.WatchLive,
      _('Kênh lên live là ghi ngay từ phút đầu – hữu ích với live không xem lại được.'));
    f.SLive := f.AddSpin(_('Kiểm tra live mỗi (giây)'), C.LiveEverySec, 15, 3600,
      _('60 giây là hợp lý. Kiểm tra quá dày dễ bị nền tảng chặn tạm thời.'));
    f.XNew := f.AddCheck(_('Tự tải video mới đăng'), C.WatchNew,
      _('Lần kiểm tra đầu chỉ đánh dấu video đã có – không tải lại cả kênh. Muốn tải hết: nút "Tải toàn bộ kênh".'));
    f.SNew := f.AddSpin(_('Kiểm tra video mới mỗi (phút)'), C.NewEveryMin, 5, 1440);
    f.EHours := f.AddEdit(_('Khung giờ theo dõi'), C.Hours,
      _('VD 19:00-23:59;05:00-08:00 · qua nửa đêm: 22:00-02:00 · theo thứ: T2-T6 19:00-23:00; T7+CN · để trống = cả ngày.'));
    f.Section(_('Tải & xử lý'));
    f.CQual := f.AddCombo(_('Chất lượng'), quals, Ord(C.Quality),
      _('Tối đa theo nguồn – không nâng được chất lượng cao hơn bản gốc.'));
    f.CRule := f.AddCombo(_('Quy tắc xử lý'), rules, ri, _('Thư mục, tên file, nối / cắt live, tải lên YouTube – sửa ở thẻ Quy tắc.'));
    f.ENote := f.AddEdit(_('Ghi chú'), C.Note);
    f.Finish;
    Result := f.ShowModal = mrOk;
    if Result then
    begin
      C.Url := Trim(f.EUrl.Text);
      C.Platform := TPlatform(Max(0, f.CPlat.ItemIndex));
      C.Handle := ExtractHandle(C.Platform, C.Url);
      C.Name := Trim(f.EName.Text);
      C.Group := Trim(f.EGroup.Text);
      C.Enabled := f.XEnabled.Checked;
      C.WatchLive := f.XLive.Checked;
      C.LiveEverySec := f.SLive.Value;
      C.WatchNew := f.XNew.Checked;
      C.NewEveryMin := f.SNew.Value;
      C.Hours := Trim(f.EHours.Text);
      C.Quality := TQuality(Max(0, f.CQual.ItemIndex));
      if f.CRule.ItemIndex >= 0 then
        C.Rule := f.CRule.Items[f.CRule.ItemIndex];
      C.Note := Trim(f.ENote.Text);
    end;
  finally
    f.Free;
  end;
end;

const
  PrivKeys: array[0..2] of string = ('private', 'unlisted', 'public');

{ ---------- sửa quy tắc ---------- }

type
  { TRuleForm – thêm phần "Xử lý thêm sau khi tải": chọn mẫu → điền chuỗi xử lý, kiểm tra cú pháp khi lưu }
  TRuleForm = class(TFieldForm)
  public
    CProc: TComboBox;
    EProc: TEdit;
    LProc: TLabel;
    Specs: TStringList;
    destructor Destroy; override;
    procedure ProcPick(Sender: TObject);
    procedure ProcEdit(Sender: TObject);
  protected
    function Validate: Boolean; override;
  end;

destructor TRuleForm.Destroy;
begin
  Specs.Free;
  inherited Destroy;
end;

procedure TRuleForm.ProcPick(Sender: TObject);
begin
  if (CProc.ItemIndex >= 0) and (CProc.ItemIndex < Specs.Count) then
  begin
    EProc.Text := Specs[CProc.ItemIndex];
    ProcEdit(nil);
  end;
end;

procedure TRuleForm.ProcEdit(Sender: TObject);
var
  st: TProcSteps;
  e: string;
begin
  if Trim(EProc.Text) = '' then
  begin
    LProc.Font.Color := ClrMuted;
    LProc.Caption := _('Không xử lý thêm.');
  end
  else if ParseSpec(EProc.Text, st, e) then
  begin
    LProc.Font.Color := ClrOk;
    LProc.Caption := SpecSummary(EProc.Text);
  end
  else
  begin
    LProc.Font.Color := ClrDanger;
    LProc.Caption := e;
  end;
end;

function TRuleForm.Validate: Boolean;
var
  st: TProcSteps;
  e: string;
begin
  Result := True;
  if Trim(EProc.Text) = '' then
    Exit;
  Result := ParseSpec(EProc.Text, st, e);
  if Result and SpecHasJoin(EProc.Text) then
  begin
    e := _('Bước "Nối các file" chỉ dùng ở thẻ Xử lý video, không dùng trong quy tắc tự động.');
    Result := False;
  end;
  if not Result then
    MessageDlg(AppName, e, mtWarning, [mbOK], 0);
end;

function EditRule(AOwner: TComponent; R: TRule; IsNew: Boolean): Boolean;
var
  f: TRuleForm;
  xKeep: TCheckBox;
  pnames: array of string;
  k: Integer;
  eName, eFolder, eFile, eTitle, eTags, ePl: TEdit;
  mDesc: TMemo;
  xMp4, xUp, xDel: TCheckBox;
  sMin, sGap, sSplit: TSpinEdit;
  cAcc, cPriv: TComboBox;
  accs: TYtAccounts;
  names: array of string;
  i, ai, pi: Integer;
begin
  accs := YtAccounts;
  SetLength(names, Length(accs) + 1);
  names[0] := _('(chưa chọn)');
  ai := 0;
  for i := 0 to High(accs) do
  begin
    names[i + 1] := accs[i].Title;
    if accs[i].Id = R.UploadAccount then
      ai := i + 1;
  end;
  pi := 0;
  for i := 0 to High(PrivKeys) do
    if PrivKeys[i] = R.UploadPrivacy then
      pi := i;
  f := TRuleForm.CreateDlg(AOwner, IfThen(IsNew, _('Thêm quy tắc xử lý'), _('Sửa quy tắc xử lý')), 680);
  try
    f.Section(_('Lưu trữ & đặt tên'));
    eName := f.AddEdit(_('Tên quy tắc'), R.Name);
    eFolder := f.AddEdit(_('Thư mục con'), R.FolderTpl,
      _('Biến: {platform} {group} {channel} {yyyy} {mm} {dd} {kind} – dấu / tạo thư mục con. VD {group}/{channel}/{yyyy}-{mm}'));
    eFile := f.AddEdit(_('Tên file'), R.FileTpl,
      _('Biến: {channel} {title} {date} {time} {id} {yyyy} {mm} {dd} {hh} {nn}. VD {channel} {date} {time} - {title}'));
    xMp4 := f.AddCheck(_('Đổi sang MP4 (không nén lại, giữ nguyên chất lượng)'), R.ToMp4);
    f.Section(_('Livestream'));
    sMin := f.AddSpin(_('Bỏ bản ghi ngắn hơn (giây)'), R.MinLiveSec, 0, 3600,
      _('Live thử, rớt mạng vài giây… 0 = giữ tất cả.'));
    sGap := f.AddSpin(_('Nối lại nếu live ngắt dưới (phút)'), R.MergeGapMin, 0, 120,
      _('Live bị ngắt rồi lên lại trong khoảng này → ghi tiếp và nối thành một file. 0 = không chờ.'));
    sSplit := f.AddSpin(_('Cắt thành từng phần (phút)'), R.SplitMin, 0, 720,
      _('Live dài nhiều giờ → các phần dễ xem, dễ tải lên. 0 = không cắt.'));
    f.Section(_('Xử lý thêm sau khi tải'));
    f.Specs := TStringList.Create;
    SetLength(pnames, 1);
    pnames[0] := _('(không xử lý)');
    f.Specs.Add('');
    Store.Lock;
    try
      for k := 0 to Store.Presets.Count - 1 do
      begin
        SetLength(pnames, Length(pnames) + 1);
        pnames[High(pnames)] := Store.Presets.Names[k];
        f.Specs.Add(NormalizeSpec(Store.Presets.ValueFromIndex[k]));
      end;
    finally
      Store.Unlock;
    end;
    k := f.Specs.IndexOf(NormalizeSpec(R.ProcSpec));
    if (R.ProcSpec <> '') and (k < 0) then
      k := -1
    else
      k := Max(0, k);
    f.CProc := f.AddCombo(_('Mẫu xử lý'), pnames, k, _('Quản lý mẫu ở thẻ Xử lý video.'));
    f.CProc.OnChange := @f.ProcPick;
    f.EProc := f.AddEdit(_('Chuỗi xử lý'), R.ProcSpec,
      _('VD crop=9:16;scale=1080;speed=2 – các bước: trim crop scale rotate flip speed mute audio split quality.'));
    f.EProc.OnChange := @f.ProcEdit;
    f.AddNote(' ', ClrMuted);
    f.LProc := f.LastNote;
    f.ProcEdit(nil);
    xKeep := f.AddCheck(_('Giữ cả file gốc (chỉ tải lên YouTube bản đã xử lý)'), R.ProcKeep);
    f.Section(_('Tải lên YouTube'));
    xUp := f.AddCheck(_('Tự tải lên YouTube sau khi xử lý xong'), R.Upload);
    cAcc := f.AddCombo(_('Tài khoản'), names, ai, _('Kết nối tài khoản ở thẻ Cài đặt › YouTube.'));
    eTitle := f.AddEdit(_('Tiêu đề'), R.UploadTitle, _('Biến như tên file. Tối đa 100 ký tự.'));
    mDesc := f.AddMemo(_('Mô tả'), R.UploadDesc, 4);
    eTags := f.AddEdit(_('Thẻ (tags)'), R.UploadTags, _('Phân cách bằng dấu phẩy.'));
    cPriv := f.AddCombo(_('Chế độ hiển thị'), [_('Riêng tư'), _('Không công khai'), _('Công khai')], pi,
      _('Dự án Google Cloud chưa được YouTube duyệt (audit) thì video luôn bị khoá ở Riêng tư.'));
    ePl := f.AddEdit(_('Playlist ID'), R.UploadPlaylist, _('Tuỳ chọn – VD PLxxxx… (lấy từ link playlist).'));
    xDel := f.AddCheck(_('Xoá file trên máy sau khi tải lên thành công'), R.DeleteAfterUpload);
    f.AddNote(_(RightsNote), ClrWarn);
    f.Finish;
    Result := f.ShowModal = mrOk;
    if Result then
    begin
      if Trim(eName.Text) <> '' then
        R.Name := Trim(eName.Text);
      R.FolderTpl := Trim(eFolder.Text);
      R.FileTpl := Trim(eFile.Text);
      if R.FileTpl = '' then
        R.FileTpl := '{date} {time} - {title}';
      R.ToMp4 := xMp4.Checked;
      R.MinLiveSec := sMin.Value;
      R.MergeGapMin := sGap.Value;
      R.SplitMin := sSplit.Value;
      R.Upload := xUp.Checked;
      if cAcc.ItemIndex > 0 then
        R.UploadAccount := accs[cAcc.ItemIndex - 1].Id
      else
        R.UploadAccount := '';
      R.UploadTitle := Trim(eTitle.Text);
      R.UploadDesc := mDesc.Text;
      R.UploadTags := Trim(eTags.Text);
      R.UploadPrivacy := PrivKeys[Max(0, cPriv.ItemIndex)];
      R.UploadPlaylist := Trim(ePl.Text);
      R.DeleteAfterUpload := xDel.Checked;
      R.ProcSpec := NormalizeSpec(f.EProc.Text);
      R.ProcKeep := xKeep.Checked;
    end;
  finally
    f.Free;
  end;
end;

{ ---------- giới thiệu ---------- }

type
  TAboutForm = class(TForm)
  private
    procedure LinkClick(Sender: TObject);
    procedure MailClick(Sender: TObject);
    procedure CloseClick(Sender: TObject);
  public
    constructor CreateDlg(AOwner: TComponent);
  end;

constructor TAboutForm.CreateDlg(AOwner: TComponent);
var
  hd: TTvaHeader;
  y, w: Integer;
  btn: TTvaButton;
  lnk: TLabel;

  function L(const Cap: string; Bold: Boolean; Clr: TColor; H: Integer): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent := Self;
    Result.AutoSize := False;
    Result.WordWrap := True;
    Result.ShowAccelChar := False;
    Result.Caption := Cap;
    Result.Font.Color := Clr;
    if Bold then
    begin
      Result.Font.Name := UIFontHead;
      Result.Font.Style := [fsBold];
    end;
    Result.SetBounds(S(24), y, w - S(48), H);
    Inc(y, H + S(6));
  end;

begin
  inherited CreateNew(AOwner, 1);
  Caption := _('Giới thiệu ') + AppName;
  BorderStyle := bsDialog;
  Position := poOwnerFormCenter;
  Font.Name := UIFontBody;
  Font.Size := FS(9);
  Color := clWhite;
  w := S(540);
  ClientWidth := w;
  hd := TTvaHeader.Create(Self);
  hd.Parent := Self;
  hd.Align := alTop;
  hd.Height := S(60);
  y := S(76);
  L(_('Phiên bản ') + AppVersion + ' · ' + OSName, True, ClrInk, S(20));
  L(_('Tải video HD đa nền tảng, tự phát hiện & ghi livestream, theo dõi kênh tự tải video mới, xử lý và tải lên YouTube theo quy tắc.'),
    False, ClrText, S(36));
  L(_('Phát triển bởi ') + Developer, True, ClrInk, S(20));
  lnk := L(DeveloperUrl, False, ClrPrimary, S(18));
  lnk.Cursor := crHandPoint;
  lnk.Font.Style := [fsUnderline];
  lnk.OnClick := @LinkClick;
  lnk := L(DeveloperEmail, False, ClrPrimary, S(18));
  lnk.Cursor := crHandPoint;
  lnk.Font.Style := [fsUnderline];
  lnk.OnClick := @MailClick;
  Inc(y, S(6));
  L(_('Quyền riêng tư'), True, ClrInk, S(20));
  L(_(PrivacyNote), False, ClrText, S(36));
  L(_('Dữ liệu lưu tại: ') + DataDir + IfThen(IsPortable, _('  (portable – cạnh file exe)'), ''), False, ClrMuted, S(36));
  L(_('Bản quyền nội dung'), True, ClrInk, S(20));
  L(_(RightsNote), False, ClrWarn, S(36));
  L(_('Dòng lệnh: tVideoAuto-cli --help · Nhân tải: yt-dlp, ffmpeg (tự cài khi chạy lần đầu).'), False, ClrMuted, S(18));
  L(_('Phông Chakra Petch, Exo 2 (SIL OFL) · biểu tượng Lucide (ISC).'), False, ClrMuted, S(18));
  Inc(y, S(8));
  btn := TTvaButton.Create(Self);
  btn.Parent := Self;
  btn.Kind := bkPrimary;
  btn.Upper := True;
  btn.Caption := _('Đóng');
  btn.SetBounds(w - S(134), y, S(110), S(36));
  btn.OnClick := @CloseClick;
  ClientHeight := y + S(52);
end;

procedure TAboutForm.LinkClick(Sender: TObject);
begin
  OpenURL(DeveloperUrl);
end;

procedure TAboutForm.MailClick(Sender: TObject);
begin
  OpenURL('mailto:' + DeveloperEmail + '?subject=' + AppName + '%20' + AppVersion);
end;

procedure TAboutForm.CloseClick(Sender: TObject);
begin
  ModalResult := mrOk;
end;

procedure ShowAbout(AOwner: TComponent);
var
  f: TAboutForm;
begin
  f := TAboutForm.CreateDlg(AOwner);
  try
    f.ShowModal;
  finally
    f.Free;
  end;
end;

end.
