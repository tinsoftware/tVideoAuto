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
    FBtnOk, FBtnCancel: TControl;
    procedure BarResize(Sender: TObject);
    procedure FormShow(Sender: TObject);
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
{ Tuỳ chọn tải: loại (video / MP3 / M4A / WAV), chất lượng, định dạng, ảnh bìa, phụ đề, lưu tại, tự cập nhật – sửa Store.Settings }
function EditDownloadOptions(AOwner: TComponent): Boolean;
function DownloadOptionsSummary: string;
procedure ShowAbout(AOwner: TComponent);
{ Hướng dẫn tự tạo Google OAuth Client (từng bước, nút mở đúng trang) + nhập tệp client_secret.json.
  True khi người dùng đã nhập tệp → ClientId / ClientSecret có giá trị. }
function ShowYtGuide(AOwner: TComponent; out ClientId, ClientSecret: string): Boolean;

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
  FLabelW := S(200);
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
  b.SetBounds(S(10), S(10), S(110), S(36));
  b.OnClick := @OkClick;
  FBtnOk := b;
  b := TTvaButton.Create(Self);
  b.Parent := bar;
  b.Kind := bkLight;
  b.Caption := _('Huỷ');
  b.SetBounds(S(130), S(10), S(110), S(36));
  b.OnClick := @CancelClick;
  FBtnCancel := b;
  // xếp nút theo bề rộng thật của thanh (Windows co giãn DPI sau khi tạo → neo phải bị lệch ra ngoài)
  bar.OnResize := @BarResize;
  BarResize(bar);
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
  // ước số dòng theo số ký tự (không theo byte UTF-8) và bề rộng ô
  l.SetBounds(S(20) + FLabelW, FY - S(4), FFieldW,
    S(18) * (1 + (Length(UnicodeString(AText)) * S(7)) div Max(S(100), FFieldW)));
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
  OnShow := @FormShow;
end;

procedure TFieldForm.BarResize(Sender: TObject);
var
  w: Integer;
begin
  if (FBtnOk = nil) or (FBtnCancel = nil) then
    Exit;
  w := TControl(Sender).ClientWidth;
  if w < S(260) then
    w := ClientWidth;
  FBtnCancel.SetBounds(w - FBtnCancel.Width - S(20), S(10), FBtnCancel.Width, S(36));
  FBtnOk.SetBounds(FBtnCancel.Left - FBtnOk.Width - S(10), S(10), FBtnOk.Width, S(36));
end;

procedure TFieldForm.FormShow(Sender: TObject);
begin
  if FBtnOk <> nil then
    BarResize(FBtnOk.Parent);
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
    CPlat, CQual, CRule, CFolder, CFile: TComboBox;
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
    rules[i] := _(Store.Rule(i).Name);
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
    // thư mục / tên file riêng của kênh (ghi đè quy tắc) – chọn mẫu hoặc gõ tự do
    f.CFolder := f.AddCombo(_('Thư mục lưu'), [_('(theo quy tắc)'), _('(thư mục chính – không tạo thư mục con)'),
      '{platform}/{channel}', '{group}/{channel}', '{channel}/{yyyy}-{mm}', '{platform}/{group}/{channel}',
      '{platform}/{group}/{channel}/{yyyy}-{mm}'], 0,
      _('Bên trong thư mục chính (Cài đặt › Lưu trữ). Dùng / để tạo nhiều cấp.'));
    f.CFolder.Style := csDropDown;
    if C.FolderTpl = '.' then
      f.CFolder.ItemIndex := 1
    else if C.FolderTpl <> '' then
      f.CFolder.Text := C.FolderTpl;
    f.CFile := f.AddCombo(_('Tên file'), [_('(theo quy tắc)'), '{channel} {date} {time}', '{date} {time} - {title}',
      '{title}', '{channel} - {title}', '{yyyy}{mm}{dd}_{hh}{nn} {channel}', '{channel} {kind} {date} {time}'], 0,
      _('Tham số: {channel} {title} {id} {platform} {group} {kind} {date} {time} {yyyy} {mm} {dd} {hh} {nn} (giờ bắt đầu ghi / ngày đăng).'));
    f.CFile.Style := csDropDown;
    if C.FileTpl <> '' then
      f.CFile.Text := C.FileTpl;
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
        C.Rule := Store.Rule(f.CRule.ItemIndex).Name;
      C.Note := Trim(f.ENote.Text);
      if (f.CFolder.ItemIndex = 0) or (Trim(f.CFolder.Text) = f.CFolder.Items[0]) or (Trim(f.CFolder.Text) = '') then
        C.FolderTpl := ''
      else if (f.CFolder.ItemIndex = 1) or (Trim(f.CFolder.Text) = f.CFolder.Items[1]) then
        C.FolderTpl := '.'
      else
        C.FolderTpl := Trim(f.CFolder.Text);
      if (f.CFile.ItemIndex = 0) or (Trim(f.CFile.Text) = f.CFile.Items[0]) then
        C.FileTpl := ''
      else
        C.FileTpl := Trim(f.CFile.Text);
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
        pnames[High(pnames)] := _(Store.Presets.Names[k]);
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

{ ---------- tuỳ chọn tải ---------- }

type
  TDlOptForm = class(TFieldForm)
  public
    CType, CQual, CFmt: TComboBox;
    EOut: TEdit;
    procedure TypeChange(Sender: TObject);
    procedure BrowseClick(Sender: TObject);
  protected
    function Validate: Boolean; override;
  end;

procedure TDlOptForm.TypeChange(Sender: TObject);
begin
  CQual.Enabled := CType.ItemIndex = 0;
  CFmt.Enabled := CType.ItemIndex = 0;
end;

procedure TDlOptForm.BrowseClick(Sender: TObject);
var
  d: TSelectDirectoryDialog;
begin
  d := TSelectDirectoryDialog.Create(Self);
  try
    d.InitialDir := EOut.Text;
    if d.Execute then
      EOut.Text := d.FileName;
  finally
    d.Free;
  end;
end;

function TDlOptForm.Validate: Boolean;
begin
  Result := (Trim(EOut.Text) = '') or ForceDirectories(Trim(EOut.Text));
  if not Result then
    MessageDlg(AppName, _('Không tạo được thư mục: ') + EOut.Text, mtError, [mbOK], 0);
end;

function DownloadOptionsSummary: string;
var
  st: TSettings;
  i: Integer;
begin
  st := Store.Settings;
  if st.DefQuality = qAudio then
    Result := _('Âm thanh') + ' ' + UpperCase(st.AudioFormat)
  else
    Result := _(QualityNames[st.DefQuality]) + ' · ' + IfThen(st.VideoFormat = 'auto', _('định dạng tự động'),
      UpperCase(st.VideoFormat));
  if st.Thumbnail then
    Result := Result + ' · ' + _('ảnh bìa');
  for i := 1 to High(SubLangKeys) do
    if st.SubLangs = SubLangKeys[i] then
      Result := Result + ' · ' + _('phụ đề') + ' ' + _(SubLangNames[i]);
end;

function EditDownloadOptions(AOwner: TComponent): Boolean;
var
  f: TDlOptForm;
  st: TSettings;
  quals, subs: array of string;
  q: TQuality;
  i, ti, si, ui: Integer;
  cUpd, cSub: TComboBox;
  xThumb: TCheckBox;
  b: TTvaButton;
begin
  st := Store.Settings;
  SetLength(quals, Ord(qAudio));            // chỉ chất lượng video
  for q := Low(TQuality) to Pred(qAudio) do
    quals[Ord(q)] := _(QualityNames[q]);
  SetLength(subs, Length(SubLangKeys));
  si := 0;
  for i := 0 to High(SubLangKeys) do
  begin
    subs[i] := _(SubLangNames[i]);
    if SubLangKeys[i] = st.SubLangs then
      si := i;
  end;
  ti := 0;
  if st.DefQuality = qAudio then
    for i := 0 to High(AudioFormats) do
      if AudioFormats[i] = st.AudioFormat then
        ti := i + 1;
  if not st.AutoUpdateTools then
    ui := 2
  else if st.UpdateDays >= 7 then
    ui := 1
  else
    ui := 0;
  f := TDlOptForm.CreateDlg(AOwner, _('Tuỳ chọn tải'), 640);
  try
    f.Section(_('Tải xuống'));
    f.CType := f.AddCombo(_('Loại'), [_('Video'), _('Âm thanh MP3'), _('Âm thanh M4A'), _('Âm thanh WAV')], ti,
      _('MP3 hợp mọi máy; M4A giữ nguyên chất lượng gốc (không nén lại); WAV không nén – file lớn, để biên tập.'));
    f.CType.OnChange := @f.TypeChange;
    f.CQual := f.AddCombo(_('Chất lượng'), quals, IfThen(st.DefQuality = qAudio, 0, Ord(st.DefQuality)),
      _('Video không có chất lượng đã chọn thì lấy mức cao nhất thấp hơn. Hình và tiếng được ghép tự động.'));
    i := 0;
    if st.VideoFormat = 'mp4' then i := 1 else if st.VideoFormat = 'mkv' then i := 2;
    f.CFmt := f.AddCombo(_('Định dạng video'), [_('Tự động (theo quy tắc – thường là MP4)'), 'MP4', 'MKV'], i,
      _('Chỉ đổi vỏ, không nén lại – không giảm chất lượng. MP4 mở được mọi nơi; MKV chứa được mọi loại hình / tiếng (4K/8K AV1, VP9). Không dùng AVI: cũ, phải nén lại.'));
    xThumb := f.AddCheck(_('Tải ảnh bìa (thumbnail)'), st.Thumbnail,
      _('Lưu file .jpg cùng tên cạnh video. Âm thanh MP3 / M4A luôn được gắn ảnh bìa & tên bài vào file.'));
    cSub := f.AddCombo(_('Phụ đề'), subs, si,
      _('Lưu file .srt cùng tên cạnh video (VLC, TV tự nhận). Tiếng Việt / English lấy cả phụ đề tự tạo của YouTube.'));
    f.Section(_('Lưu trữ & cập nhật'));
    f.FFieldW := f.FFieldW - S(46);
    f.EOut := f.AddEdit(_('Lưu tại'), st.OutputDir, _('Quy tắc tạo thư mục con bên trong (theo nền tảng / nhóm / kênh / tháng).'));
    f.FFieldW := f.FFieldW + S(46);
    b := TTvaButton.Create(f);
    b.Parent := f.FBox;
    b.Kind := bkLight;
    b.Icon := 'folder-open';
    b.IconOnly := True;
    b.Hint := _('Chọn thư mục');
    b.ShowHint := True;
    b.SetBounds(f.EOut.Left + f.EOut.Width + S(8), f.EOut.Top - S(3), S(36), S(34));
    b.OnClick := @f.BrowseClick;
    cUpd := f.AddCombo(_('Tự cập nhật yt-dlp'), [_('Mỗi ngày'), _('Mỗi tuần'), _('Tắt')], ui,
      _('Nền tảng hay đổi cách phát video – yt-dlp mới nhất giúp tải ổn định.'));
    f.TypeChange(nil);
    f.Finish;
    Result := f.ShowModal = mrOk;
    if Result then
    begin
      Store.Lock;
      try
        if f.CType.ItemIndex > 0 then
        begin
          st.DefQuality := qAudio;
          st.AudioFormat := AudioFormats[f.CType.ItemIndex - 1];
        end
        else
          st.DefQuality := TQuality(Max(0, f.CQual.ItemIndex));
        st.VideoFormat := VideoFormats[Max(0, f.CFmt.ItemIndex)];
        st.Thumbnail := xThumb.Checked;
        st.SubLangs := SubLangKeys[Max(0, cSub.ItemIndex)];
        if Trim(f.EOut.Text) <> '' then
          st.OutputDir := Trim(f.EOut.Text);
        st.AutoUpdateTools := cUpd.ItemIndex <> 2;
        st.UpdateDays := IfThen(cUpd.ItemIndex = 1, 7, 1);
      finally
        Store.Unlock;
      end;
      Store.Save;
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

{ ---------- hướng dẫn kết nối YouTube ---------- }

const
  GC_PROJECT = 'https://console.cloud.google.com/projectcreate';
  GC_API = 'https://console.cloud.google.com/apis/library/youtube.googleapis.com';
  GC_BRAND = 'https://console.cloud.google.com/auth/overview';
  GC_AUDIENCE = 'https://console.cloud.google.com/auth/audience';
  GC_CLIENTS = 'https://console.cloud.google.com/auth/clients';
  GC_QUOTA = 'https://console.cloud.google.com/apis/api/youtube.googleapis.com/quotas';
  YT_AUDIT = 'https://support.google.com/youtube/contact/yt_api_form';

type
  TYtGuideForm = class(TForm)
  private
    FBox: TScrollBox;
    FY, FW: Integer;
    FId, FSecret: string;
    FLblFile: TLabel;
    FBtnClose: TTvaButton;
    procedure BarResize(Sender: TObject);
    procedure OpenClick(Sender: TObject);
    procedure ImportClick(Sender: TObject);
    procedure CloseClick(Sender: TObject);
    function Lbl(const Cap: string; X, W, H: Integer; Bold: Boolean; Clr: TColor): TLabel;
    procedure Step(N: Integer; const Title, Desc, Url: string);
  public
    constructor CreateDlg(AOwner: TComponent);
  end;

function TYtGuideForm.Lbl(const Cap: string; X, W, H: Integer; Bold: Boolean; Clr: TColor): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := FBox;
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
  Result.SetBounds(X, FY, W, H);
end;

procedure TYtGuideForm.Step(N: Integer; const Title, Desc, Url: string);
var
  b: TTvaButton;
  tw: Integer;
begin
  tw := FW - S(56) - S(24) - IfThen(Url <> '', S(150), 0);
  with Lbl(IntToStr(N), S(20), S(28), S(24), True, ClrPrimary) do
    Font.Size := FS(12);
  Lbl(Title, S(56), tw, S(20), True, ClrInk);
  if Url <> '' then
  begin
    b := TTvaButton.Create(Self);
    b.Parent := FBox;
    b.Kind := bkLight;
    b.Icon := 'external-link';
    b.Caption := _('Mở trang');
    b.Hint := Url;
    b.ShowHint := True;
    b.SetBounds(FW - S(24) - S(140), FY, S(140), S(32));
    b.OnClick := @OpenClick;
  end;
  Inc(FY, S(22));
  Lbl(Desc, S(56), tw, S(52), False, ClrText);
  Inc(FY, S(60));
end;

constructor TYtGuideForm.CreateDlg(AOwner: TComponent);
var
  hd: TTvaHeader;
  bar: TPanel;
  b: TTvaButton;
begin
  inherited CreateNew(AOwner, 1);
  Caption := _('Kết nối YouTube – hướng dẫn');
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu];
  Position := poOwnerFormCenter;
  Font.Name := UIFontBody;
  Font.Size := FS(9);
  Color := clWhite;
  FW := S(780);
  ClientWidth := FW;
  hd := TTvaHeader.Create(Self);
  hd.Parent := Self;
  hd.Align := alTop;
  hd.Height := S(60);
  hd.SubTitle := _('Kết nối YouTube – mỗi người dùng tự tạo khoá Google riêng (miễn phí, làm 1 lần)');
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
  b.Icon := 'file-up';
  b.Caption := _('Nhập tệp JSON');
  b.SetBounds(S(16), S(10), S(190), S(36));
  b.OnClick := @ImportClick;
  FLblFile := TLabel.Create(Self);
  FLblFile.Parent := bar;
  FLblFile.ShowAccelChar := False;
  FLblFile.Font.Color := ClrMuted;
  FLblFile.Caption := _('Bước 5: chọn tệp client_secret_….json vừa tải về');
  FLblFile.SetBounds(S(220), S(19), S(400), S(20));
  b := TTvaButton.Create(Self);
  b.Parent := bar;
  b.Kind := bkLight;
  b.Caption := _('Đóng');
  b.SetBounds(FW - S(126), S(10), S(110), S(36));
  b.OnClick := @CloseClick;
  FBtnClose := b;
  bar.OnResize := @BarResize;
  FBox := TScrollBox.Create(Self);
  FBox.Parent := Self;
  FBox.Align := alClient;
  FBox.BorderStyle := bsNone;
  FBox.Color := clWhite;
  FBox.HorzScrollBar.Visible := False;
  FY := S(14);
  Lbl(_('tVideoAuto tải video lên kênh YouTube của chính bạn qua YouTube Data API. Google yêu cầu mỗi ứng dụng có một khoá OAuth;') + ' ' +
    _('bạn tự tạo khoá trong tài khoản Google của mình – hạn mức tải lên là của riêng bạn, tinsoftware không nhận tài khoản hay mật khẩu nào.'),
    S(20), FW - S(44), S(58), False, ClrText);
  Inc(FY, S(66));
  Step(1, _('Tạo dự án Google Cloud'),
    _('Đăng nhập Google (tài khoản nào cũng được), đặt tên dự án, VD "tVideoAuto của tôi" › Create. Không cần thẻ thanh toán.'), GC_PROJECT);
  Step(2, _('Bật YouTube Data API v3'),
    _('Chọn đúng dự án vừa tạo ở thanh trên cùng › bấm Enable (Bật).'), GC_API);
  Step(3, _('Khai báo ứng dụng (Google Auth Platform)'),
    _('Bấm Get started: App name "tVideoAuto", email hỗ trợ = email của bạn › Audience: External › email liên hệ › đồng ý › Create.'), GC_BRAND);
  Step(4, _('Đối tượng sử dụng (Audience)'),
    _('Nên bấm Publish app (In production) – đăng nhập không hết hạn. Nếu giữ Testing: thêm vào Test users email mọi tài khoản Google có kênh,') + ' ' +
    _('và phải kết nối lại sau 7 ngày.'), GC_AUDIENCE);
  Step(5, _('Tạo khoá (OAuth client) loại Desktop app'),
    _('Clients › Create client › Application type: Desktop app › Create › bấm Download JSON. Rồi bấm "Nhập tệp JSON" ở dưới') + ' ' +
    _('(hoặc chép Client ID + Client secret vào Cài đặt).'), GC_CLIENTS);
  Step(6, _('Kết nối kênh YouTube'),
    _('Cài đặt › Kết nối tài khoản › trình duyệt mở › chọn tài khoản / kênh. Google báo "chưa xác minh" vì khoá là của chính bạn:') + ' ' +
    _('bấm Nâng cao › Đi tới tVideoAuto › chọn hết quyền › Tiếp tục.'), '');
  Step(7, _('Thêm nhiều kênh, nhiều tài khoản'),
    _('Bấm Kết nối tài khoản lần nữa cho mỗi kênh: tài khoản Google khác, hoặc kênh thương hiệu khác trong cùng tài khoản (chọn ở màn hình chọn kênh).') + ' ' +
    _('Không cần tạo khoá mới.'), '');
  Step(8, _('Chọn kênh đích cho từng video'),
    _('Mỗi kênh YouTube một quy tắc (thẻ Quy tắc › Tải lên YouTube › chọn tài khoản). Video thêm tay: chọn quy tắc cạnh ô dán link;') + ' ' +
    _('kênh theo dõi: gán quy tắc cho kênh.'), '');
  Inc(FY, S(4));
  Lbl(_('Lưu ý của YouTube'), S(20), FW - S(44), S(20), True, ClrInk);
  Inc(FY, S(24));
  Lbl(_('• Hạn mức tải lên tính theo dự án (dùng chung cho mọi kênh đã kết nối) – xem trang Quotas của YouTube Data API v3.') + LineEnding +
    _('• Dự án chưa qua kiểm duyệt của YouTube (audit): video tải lên bị đặt Riêng tư. Muốn đăng Công khai / tăng hạn mức: gửi đơn audit.'),
    S(20), FW - S(44) - S(190), S(60), False, ClrWarn);
  b := TTvaButton.Create(Self);
  b.Parent := FBox;
  b.Kind := bkLight;
  b.Icon := 'external-link';
  b.Caption := _('Hạn mức');
  b.Hint := GC_QUOTA;
  b.SetBounds(FW - S(24) - S(170), FY, S(170), S(30));
  b.OnClick := @OpenClick;
  b := TTvaButton.Create(Self);
  b.Parent := FBox;
  b.Kind := bkLight;
  b.Icon := 'external-link';
  b.Caption := _('Đơn audit');
  b.Hint := YT_AUDIT;
  b.SetBounds(FW - S(24) - S(170), FY + S(34), S(170), S(30));
  b.OnClick := @OpenClick;
  Inc(FY, S(76));
  ClientHeight := Min(FY + S(60) + S(56) + S(10), Screen.WorkAreaHeight - S(60));
end;

procedure TYtGuideForm.BarResize(Sender: TObject);
begin
  if FBtnClose <> nil then
    FBtnClose.Left := TControl(Sender).ClientWidth - FBtnClose.Width - S(16);
end;

procedure TYtGuideForm.OpenClick(Sender: TObject);
begin
  OpenURL(TTvaButton(Sender).Hint);
end;

procedure TYtGuideForm.ImportClick(Sender: TObject);
var
  od: TOpenDialog;
  sl: TStringList;
  id, sec: string;
begin
  od := TOpenDialog.Create(Self);
  sl := TStringList.Create;
  try
    od.Title := _('Chọn tệp client_secret_….json');
    od.Filter := _('Tệp JSON') + ' (*.json)|*.json';
    if not od.Execute then
      Exit;
    try
      sl.LoadFromFile(od.FileName);
    except
      sl.Clear;
    end;
    if not ParseClientJson(sl.Text, id, sec) then
    begin
      MessageDlg(AppName, _('Tệp này không có Client ID / Client secret. Hãy tải đúng tệp JSON của khoá loại Desktop app (bước 5).'),
        mtWarning, [mbOK], 0);
      Exit;
    end;
    FId := id;
    FSecret := sec;
    FLblFile.Font.Color := HexToColor(HexMy);
    FLblFile.Caption := _('Đã nhập khoá. Bấm Đóng rồi "Kết nối tài khoản".');
  finally
    sl.Free;
    od.Free;
  end;
end;

procedure TYtGuideForm.CloseClick(Sender: TObject);
begin
  ModalResult := mrOk;
end;

function ShowYtGuide(AOwner: TComponent; out ClientId, ClientSecret: string): Boolean;
var
  f: TYtGuideForm;
begin
  f := TYtGuideForm.CreateDlg(AOwner);
  try
    f.ShowModal;
    ClientId := f.FId;
    ClientSecret := f.FSecret;
    Result := ClientId <> '';
  finally
    f.Free;
  end;
end;

end.
