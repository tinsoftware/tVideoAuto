{ tVideoAuto – hộp thoại dựng bằng code: sửa kênh (một dòng bảng mapping), sửa quy tắc xử lý, giới thiệu. }
unit tva_dialogs;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, StrUtils, Math, Forms, Dialogs, Controls, Graphics, StdCtrls, ExtCtrls, Spin, CheckLst, Contnrs, LCLIntf,
  tva_model, tva_combo, tva_field;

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
    function AddCombo(const Cap: string; const Items: array of string; Index: Integer; const ANote: string = ''): TTvaCombo;
    function AddCheck(const Cap: string; Value: Boolean; const ANote: string = ''): TCheckBox;
    function AddSpin(const Cap: string; Value, AMin, AMax: Integer; const ANote: string = ''): TTvaSpin;
    function AddMemo(const Cap, Value: string; Lines: Integer; const ANote: string = ''): TMemo;
    procedure AddNote(const AText: string; Clr: TColor);
    { nút "Kích hoạt Pro…" (mở màn hình Kích hoạt Pro) dưới ghi chú tính năng PRO }
    procedure AddProButton;
    procedure ProBtnClick(Sender: TObject);
    procedure AiPickChange(Sender: TObject);   // Gợi ý AI: chọn tiêu đề → điền ô Tiêu đề đăng (Tag = TEdit)
    procedure Finish;
    property LastNote: TLabel read FLastNote;
    property OkButton: TControl read FBtnOk;
    property CancelButton: TControl read FBtnCancel;
    { cho hộp thoại ở unit khác dựng thêm điều khiển tự do (VD bảng xem trước – tva_bulkdlg) }
    property Box: TScrollBox read FBox;
    property CurY: Integer read FY write FY;
  end;

function EditChannel(AOwner: TComponent; C: TChannel; IsNew: Boolean): Boolean;
{ Nhân bản cấu hình kênh Src: hộp Thêm kênh điền sẵn cấu hình (trừ link / tên), ô link nhận nhiều dòng – mỗi link một kênh.
  True → C giữ cấu hình chung, Links = các link mới (đã bỏ link trùng kênh có sẵn / trùng nhau), Skipped = link bỏ qua kèm lý do }
function DuplicateChannel(AOwner: TComponent; C: TChannel; Links, Skipped: TStrings): Boolean;
{ "14:30 hôm nay – Tiêu đề" / "03/12 09:15 – Tiêu đề"; '' khi chưa tải được lần nào }
function LastOkText(C: TChannel): string;
function EditRule(AOwner: TComponent; R: TRule; IsNew: Boolean): Boolean;
{ Tùy chọn tải: loại (video / MP3 / M4A / WAV), chất lượng, định dạng, ảnh bìa, phụ đề, lưu tại, tự cập nhật – sửa Store.Settings }
function EditDownloadOptions(AOwner: TComponent): Boolean;
{ Nhận diện kênh (bước xử lý brand=…): logo góc, video mở đầu / kết thúc, thanh tên – sửa Store.Settings.Brand* (đã lưu) }
function EditBrand(AOwner: TComponent): Boolean;
{ kết quả Gợi ý AI: chọn một tiêu đề, sửa mô tả / hashtag → True = dùng cho lần đăng (Title / Desc / Tags) }
function AiSuggestDialog(AOwner: TComponent; const Titles: TStringArray; const ADesc, ATags: string;
  out Title, Desc, Tags: string): Boolean;
function DownloadOptionsSummary: string;
{ "Full HD (1080p) · MP4 · H.264 · ảnh bìa · phụ đề Tiếng Việt" }
function OptsSummary(const O: TDlOpts): string;
{ Hồ sơ tải: ẩn / hiện, sắp xếp, thêm / sửa / nhân bản / xóa, đặt lại mặc định – sửa Store.Profiles (đã lưu) }
function ManageProfiles(AOwner: TComponent): Boolean;
{ OnUpdate: nút Kiểm tra bản mới · OnGuide: link Hướng dẫn sử dụng (giống tFolderAudit) }
procedure ShowAbout(AOwner: TComponent; OnUpdate: TNotifyEvent = nil; OnGuide: TNotifyEvent = nil);
{ ghi chú phát hành (markdown đơn giản: tiêu đề #, gạch đầu dòng -, **đậm**, `mã`) → chữ thường để đọc trong khung }
function PlainNotes(const S: string): string;
{ khung "Có bản mới": Có gì mới (ghi chú thay đổi của bản phát hành, cuộn được) + Cập nhật ngay / Để sau, ô Bỏ qua bản này.
  CanSelf = False → nút "Mở trang tải về". Trả 1 = cập nhật / mở trang · 0 = để sau · 2 = bỏ qua bản này }
function UpdateDialog(AOwner: TComponent; const Ver, Notes: string; CanSelf: Boolean): Integer;
{ Cài đặt › Telegram › Tùy chỉnh bot: nội dung /thelp + tự cài menu lệnh (ghi thẳng vào Store.Settings) }
function EditTelegramHelp(AOwner: TComponent): Boolean;
{ Hướng dẫn tự tạo Google OAuth Client (từng bước, nút mở đúng trang) + nhập tệp client_secret.json.
  True khi người dùng đã nhập tệp → ClientId / ClientSecret có giá trị. }
function ShowYtGuide(AOwner: TComponent; out ClientId, ClientSecret: string): Boolean;
{ Lịch sử › Tải lên YouTube: chọn quy tắc (đã bật Tải lên YouTube + chọn tài khoản); False = hủy / chưa có quy tắc }
function PickUploadRule(AOwner: TComponent; Count, Again: Integer; var RuleName: string; out DelAfter, DupOk: Boolean): Boolean;
{ Cài đặt › Tải lên & đăng › Thêm: nhập thông tin rồi kiểm tra đăng nhập (Kind: vimeo | dailymotion | peertube | telegram) }
function AddUploadAccount(AOwner: TComponent; const Kind: string; const EditId: string = ''): Boolean;
{ tên các nơi đăng của quy tắc, VD "YouTube, Vimeo – Tên" }
function RuleDestText(R: TRule): string;
{ Quy tắc › Biến ngẫu nhiên: danh sách giá trị của {random1}, {random2}… (bản miễn phí 1 biến, từ biến thứ 2 cần Pro) –
  ghi Store.Settings.RandomVars, lưu và nạp lại cho ExpandTpl }
function EditRandomVars(AOwner: TComponent): Boolean;
{ "{random1} · {random2}" – các biến ngẫu nhiên đã có (cho dòng gợi ý); '' khi chưa có }
function RandomVarsText: string;

type
  TTplPreviewFn = function(const Tpl: string): string of object;

{ Thư viện › Đổi tên theo mẫu: ô mẫu + nút chèn biến + xem trước (Preview trả các dòng "tên cũ → tên mới");
  True → Tpl = mẫu đã chọn }
function LibRenameDialog(AOwner: TComponent; Count: Integer; var Tpl: string; Preview: TTplPreviewFn): Boolean;

implementation

uses
  tva_brand, tva_ui, tva_sys, tva_i18n, tva_update, tva_youtube, tva_uploaders, tva_proc, tva_telegram, tva_license, tva_proform, tva_history, tva_ytstats, tva_postsched, tva_highlight, tva_thumb, tva_thumbmock, tva_dmquota, LazUTF8;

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
  b.Caption := _('Hủy');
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

procedure TFieldForm.AddProButton;
var
  b: TTvaButton;
begin
  b := TTvaButton.Create(Self);
  b.Parent := FBox;
  b.Kind := bkLight;
  b.Icon := 'key-round';
  b.Caption := _('Kích hoạt Pro…');
  b.Height := S(30);
  b.FitWidth;
  b.SetBounds(S(20) + FLabelW, FY, b.Width, S(30));
  b.OnClick := @ProBtnClick;
  Inc(FY, S(40));
end;

procedure TFieldForm.AiPickChange(Sender: TObject);
begin
  if (TTvaCombo(Sender).Tag <> 0) and (TTvaCombo(Sender).ItemIndex >= 0) then
    TEdit(TTvaCombo(Sender).Tag).Text := TTvaCombo(Sender).Items[TTvaCombo(Sender).ItemIndex];
end;

procedure TFieldForm.ProBtnClick(Sender: TObject);
begin
  ShowProActivate(Self);
  if ProActive then
    MessageDlg(AppName, _('Đã mở khóa PRO – đóng rồi mở lại hộp thoại này để dùng.'), mtInformation, [mbOK], 0);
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

function TFieldForm.AddCombo(const Cap: string; const Items: array of string; Index: Integer; const ANote: string): TTvaCombo;
var
  itm: string;
begin
  MkLabel(Self, FBox, Cap, S(20), FY, FLabelW - S(8));
  Result := TTvaCombo.Create(Self);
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

function TFieldForm.AddSpin(const Cap: string; Value, AMin, AMax: Integer; const ANote: string): TTvaSpin;
begin
  MkLabel(Self, FBox, Cap, S(20), FY, FLabelW - S(8));
  Result := TTvaSpin.Create(Self);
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
  Inc(FY, S(20) * Lines + S(16));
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
  // TVA_DLG_SCROLL=<px>: cuộn hộp thoại khi chụp ảnh (VD xem phần Tải lên YouTube của quy tắc)
  if (FBox <> nil) and (GetEnvironmentVariable('TVA_DLG_SCROLL') <> '') then
    FBox.VertScrollBar.Position := StrToIntDef(GetEnvironmentVariable('TVA_DLG_SCROLL'), 0);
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
    EUrl, EName, ENote: TEdit;
    MUrls: TMemo;              // chế độ nhân bản: nhiều link, mỗi dòng một link
    ExceptId: string;          // đang sửa kênh này – không tính là trùng với chính nó
    Links, Skipped: TStrings;  // chế độ nhân bản: kết quả kiểm tra trùng
    CPlat, CQual, CRule, CFolder, CFile, CProf, EGroup, EHours: TTvaCombo;
    XEnabled, XLive, XNew: TCheckBox;
    SLive, SNew: TTvaSpin;
    procedure UrlChange(Sender: TObject);
    procedure ProfChange(Sender: TObject);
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

procedure TChannelForm.ProfChange(Sender: TObject);
begin
  CQual.Enabled := CProf.ItemIndex <= 0;
end;

{ tách link: mỗi dòng / khoảng trắng một link }
procedure SplitLinks(const Txt: string; L: TStrings);
var
  t: string;
  i, st: Integer;
begin
  L.Clear;
  t := Txt + ' ';
  st := 1;
  for i := 1 to Length(t) do
    if t[i] in [' ', #9, #10, #13, ','] then
    begin
      if i > st then
        L.Add(Copy(t, st, i - st));
      st := i + 1;
    end;
end;

function TChannelForm.Validate: Boolean;
var
  all, keys: TStringList;
  i: Integer;
  p: TPlatform;
  d: TChannel;
  hk, uk: string;
begin
  if MUrls <> nil then
  begin
    // nhân bản: bỏ link trùng kênh có sẵn hoặc trùng nhau trong danh sách
    all := TStringList.Create;
    keys := TStringList.Create;
    try
      SplitLinks(MUrls.Text, all);
      Links.Clear;
      Skipped.Clear;
      for i := 0 to all.Count - 1 do
      begin
        p := DetectPlatform(all[i]);
        if p = plUnknown then
          p := TPlatform(Max(0, CPlat.ItemIndex));
        d := Store.FindDuplicate(p, all[i]);
        ChannelKeysOf(p, all[i], '', hk, uk);
        if d <> nil then
          Skipped.Add(all[i] + ' – ' + Format(_('đã có: %s'), [d.DisplayName]))
        else if ((hk <> '') and (keys.IndexOf(hk) >= 0)) or ((uk <> '') and (keys.IndexOf(uk) >= 0)) then
          Skipped.Add(all[i] + ' – ' + _('trùng link ở trên'))
        else
        begin
          Links.Add(all[i]);
          if hk <> '' then
            keys.Add(hk);
          if uk <> '' then
            keys.Add(uk);
        end;
      end;
      Result := Links.Count > 0;
      if not Result then
      begin
        if Skipped.Count = 0 then
          MessageDlg(AppName, _('Nhập link kênh hoặc @tên kênh.'), mtWarning, [mbOK], 0)
        else
          MessageDlg(AppName, _('Các kênh này đều đã có trong Kênh theo dõi:') + LineEnding + Skipped.Text, mtWarning, [mbOK], 0);
        MUrls.SetFocus;
        Exit;
      end;
    finally
      all.Free;
      keys.Free;
    end;
  end
  else
  begin
    Result := Trim(EUrl.Text) <> '';
    if not Result then
    begin
      MessageDlg(AppName, _('Nhập link kênh hoặc @tên kênh.'), mtWarning, [mbOK], 0);
      EUrl.SetFocus;
      Exit;
    end;
    d := Store.FindDuplicate(TPlatform(Max(0, CPlat.ItemIndex)), Trim(EUrl.Text), ExceptId);
    if d <> nil then
    begin
      MessageDlg(AppName, Format(_('Kênh này đã có trong Kênh theo dõi: %s'), [d.DisplayName]) + LineEnding +
        _('Mỗi kênh chỉ có một dòng – bật cả ghi live và tải video mới trong cùng dòng đó.'), mtWarning, [mbOK], 0);
      EUrl.SetFocus;
      Exit(False);
    end;
  end;
  if not WindowValid(EHours.Text) then
  begin
    Result := False;
    MessageDlg(AppName, _('Lịch / khung giờ chưa đúng. Ví dụ đúng: T2-T6 18:00-23:59; T7+CN · 01:00-06:00'), mtWarning, [mbOK], 0);
    EHours.SetFocus;
  end;
end;

function LastOkText(C: TChannel): string;
begin
  Result := '';
  if C.LastOk <= 0 then
    Exit;
  if Trunc(C.LastOk) = Trunc(Now) then
    Result := FormatDateTime('hh:nn', C.LastOk) + ' ' + _('hôm nay')
  else
    Result := FormatDateTime('dd"/"mm"/"yyyy hh:nn', C.LastOk);
  if C.LastOkTitle <> '' then
    Result := Result + ' – ' + C.LastOkTitle;
end;

{ giá trị đã từng nhập: trong các kênh khác + đã nhớ (Settings.Recent), không trùng, bỏ các mục có sẵn }
function UsedValues(const Kind: string; const Skip: array of string): TStringArray;
var
  sl: TStringList;
  i: Integer;
  v: string;

  procedure Put(const X: string);
  var
    k: Integer;
  begin
    if (Trim(X) = '') or (X = '.') or (sl.IndexOf(Trim(X)) >= 0) then
      Exit;
    for k := 0 to High(Skip) do
      if SameText(Skip[k], Trim(X)) then
        Exit;
    sl.Add(Trim(X));
  end;

begin
  sl := TStringList.Create;
  try
    sl.CaseSensitive := False;
    Store.Lock;
    try
      for v in Store.Settings.RecentOf(Kind) do
        Put(v);
      for i := 0 to Store.Channels.Count - 1 do
        case Kind of
          'group': Put(Store.Channel(i).Group);
          'hours': Put(Store.Channel(i).Hours);
          'folder': Put(Store.Channel(i).FolderTpl);
          'file': Put(Store.Channel(i).FileTpl);
        end;
    finally
      Store.Unlock;
    end;
    Result := sl.ToStringArray;
  finally
    sl.Free;
  end;
end;

procedure AddUsed(Cb: TTvaCombo; const Kind: string);
var
  skip: array of string;
  v: string;
  i: Integer;
begin
  SetLength(skip, Cb.Items.Count);
  for i := 0 to Cb.Items.Count - 1 do
    skip[i] := Cb.Items[i];
  for v in UsedValues(Kind, skip) do
    Cb.Items.Add(v);
end;

function EditChannelEx(AOwner: TComponent; C: TChannel; IsNew: Boolean; Links, Skipped: TStrings): Boolean;
var
  f: TChannelForm;
  plats, quals, rules, profs: array of string;
  p: TPlatform;
  q: TQuality;
  i, ri, pi: Integer;
begin
  SetLength(profs, Store.Profiles.Count + 1);
  profs[0] := _('(không – theo ô Chất lượng bên dưới + tùy chọn tải chung)');
  pi := 0;
  for i := 0 to Store.Profiles.Count - 1 do
  begin
    profs[i + 1] := _(Store.Profile(i).Name);
    if (C.Profile <> '') and SameText(Store.Profile(i).Name, C.Profile) then
      pi := i + 1;
  end;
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
  if Links <> nil then
    f := TChannelForm.CreateDlg(AOwner, _('Nhân bản kênh'), 640)
  else
    f := TChannelForm.CreateDlg(AOwner, IfThen(IsNew, _('Thêm kênh theo dõi'), _('Sửa kênh')), 640);
  try
    f.ExceptId := IfThen(IsNew, '', C.Id);
    f.Links := Links;
    f.Skipped := Skipped;
    f.Section(_('Kênh'));
    if Links <> nil then
    begin
      f.MUrls := f.AddMemo(_('Link / @tên kênh'), '', 4,
        _('Mỗi dòng một link – mỗi link thành một kênh với cấu hình bên dưới. Kênh đã có trong Kênh theo dõi sẽ được bỏ qua.'));
      f.CPlat := f.AddCombo(_('Nền tảng'), plats, Ord(C.Platform), _('Dùng cho dòng chỉ ghi @tên kênh (không có link).'));
      f.EName := f.AddEdit(_('Tên hiển thị'), '', _('Để trống = @tên kênh. Nhiều link thì mỗi kênh lấy @tên kênh của mình.'));
    end
    else
    begin
      f.EUrl := f.AddEdit(_('Link / @tên kênh'), IfThen(C.Url <> '', C.Url, C.Handle),
        _('VD: https://www.tiktok.com/@tenkenh · @tenkenh (TikTok) · https://www.youtube.com/@kenh · https://www.twitch.tv/kenh'));
      f.EUrl.OnChange := @f.UrlChange;
      f.CPlat := f.AddCombo(_('Nền tảng'), plats, Ord(C.Platform));
      f.EName := f.AddEdit(_('Tên hiển thị'), C.Name, _('Dùng đặt tên thư mục / file. Để trống = @tên kênh.'));
    end;
    f.EGroup := f.AddCombo(_('Nhóm'), UsedValues('group', []), -1,
      _('VD: Bán hàng, Đối tác A – thư mục cấp 1 khi quy tắc có {group}.'));
    f.EGroup.Style := csDropDown;
    f.EGroup.Text := C.Group;
    f.XEnabled := f.AddCheck(_('Đang dùng (bỏ chọn để tạm dừng kênh này)'), C.Enabled);
    if not IsNew and (Links = nil) then
      if C.LastOk > 0 then
        f.AddNote(_('Tải thành công gần nhất:') + ' ' + LastOkText(C), ClrOk)
      else
        f.AddNote(_('Chưa có lần tải thành công nào.'), ClrMuted);
    f.Section(_('Tự động'));
    f.XLive := f.AddCheck(_('Tự phát hiện & ghi livestream'), C.WatchLive,
      _('Kênh lên live là ghi ngay từ phút đầu – hữu ích với live không xem lại được.'));
    f.SLive := f.AddSpin(_('Kiểm tra live mỗi (giây)'), C.LiveEverySec, 15, 3600,
      _('60 giây là hợp lý. Kiểm tra quá dày dễ bị nền tảng chặn tạm thời.'));
    f.XNew := f.AddCheck(_('Tự tải video mới đăng'), C.WatchNew,
      _('Lần kiểm tra đầu chỉ đánh dấu video đã có – không tải lại cả kênh. Muốn tải hết: nút "Tải toàn bộ kênh".'));
    f.SNew := f.AddSpin(_('Kiểm tra video mới mỗi (phút)'), C.NewEveryMin, 5, 1440);
    f.EHours := f.AddCombo(_('Khung giờ theo dõi'), UsedValues('hours', []), -1,
      _('VD 19:00-23:59;05:00-08:00 · qua nửa đêm: 22:00-02:00 · theo thứ: T2-T6 19:00-23:00; T7+CN · để trống = cả ngày.'));
    f.EHours.Style := csDropDown;
    f.EHours.Text := C.Hours;
    f.Section(_('Tải & xử lý'));
    f.CProf := f.AddCombo(_('Hồ sơ tải'), profs, pi,
      _('Loại, chất lượng, định dạng, ảnh bìa, phụ đề theo hồ sơ. Thêm / sửa hồ sơ: ô Hồ sơ › Quản lý hồ sơ… (dưới ô dán link).'));
    f.CQual := f.AddCombo(_('Chất lượng'), quals, Ord(C.Quality),
      _('Tối đa theo nguồn – không nâng được chất lượng cao hơn bản gốc.'));
    f.CProf.OnChange := @f.ProfChange;
    f.ProfChange(nil);
    f.CRule := f.AddCombo(_('Quy tắc xử lý'), rules, ri, _('Thư mục, tên file, nối / chia phần live, tải lên YouTube – sửa ở thẻ Quy tắc.'));
    // thư mục / tên file riêng của kênh (ghi đè quy tắc) – chọn mẫu hoặc gõ tự do
    f.CFolder := f.AddCombo(_('Thư mục lưu'), [_('(theo quy tắc)'), _('(thư mục chính – không tạo thư mục con)'),
      '{platform}/{channel}', '{group}/{channel}', '{channel}/{yyyy}-{mm}', '{platform}/{group}/{channel}',
      '{platform}/{group}/{channel}/{yyyy}-{mm}'], 0,
      _('Bên trong thư mục chính (Cài đặt › Tải xuống). Dùng / để tạo nhiều cấp.'));
    f.CFolder.Style := csDropDown;
    AddUsed(f.CFolder, 'folder');
    if C.FolderTpl = '.' then
      f.CFolder.ItemIndex := 1
    else if C.FolderTpl <> '' then
      f.CFolder.Text := C.FolderTpl;
    f.CFile := f.AddCombo(_('Tên file'), [_('(theo quy tắc)'), '{channel} {date} {time}', '{date} {time} - {title}',
      '{title}', '{channel} - {title}', '{yyyy}{mm}{dd}_{hh}{nn} {channel}', '{channel} {kind} {date} {time}'], 0,
      _('Tham số: {channel} {title} {id} {platform} {group} {kind} {date} {time} {yyyy} {mm} {dd} {hh} {nn} (giờ bắt đầu ghi / ngày đăng).'));
    f.AddNote(_('Biến ngẫu nhiên {random1}, {random2}… (lấy ngẫu nhiên một giá trị) – quản lý ở thẻ Quy tắc › Biến ngẫu nhiên.'), ClrMuted);
    f.CFile.Style := csDropDown;
    AddUsed(f.CFile, 'file');
    if C.FileTpl <> '' then
      f.CFile.Text := C.FileTpl;
    f.ENote := f.AddEdit(_('Ghi chú'), C.Note);
    f.Finish;
    Result := f.ShowModal = mrOk;
    if Result then
    begin
      C.Platform := TPlatform(Max(0, f.CPlat.ItemIndex));
      if Links = nil then
      begin
        C.Url := Trim(f.EUrl.Text);
        C.Handle := ExtractHandle(C.Platform, C.Url);
      end;
      C.Name := Trim(f.EName.Text);
      if (Links <> nil) and (Links.Count > 1) then
        C.Name := '';
      C.Group := Trim(f.EGroup.Text);
      C.Enabled := f.XEnabled.Checked;
      C.WatchLive := f.XLive.Checked;
      C.LiveEverySec := f.SLive.Value;
      C.WatchNew := f.XNew.Checked;
      C.NewEveryMin := f.SNew.Value;
      C.Hours := Trim(f.EHours.Text);
      C.Quality := TQuality(Max(0, f.CQual.ItemIndex));
      if f.CProf.ItemIndex > 0 then
        C.Profile := Store.Profile(f.CProf.ItemIndex - 1).Name
      else
        C.Profile := '';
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
      // nhớ các giá trị vừa nhập để lần sau chọn lại nhanh
      Store.Lock;
      try
        Store.Settings.Remember('group', C.Group);
        Store.Settings.Remember('hours', C.Hours);
        if C.FolderTpl <> '.' then
          Store.Settings.Remember('folder', C.FolderTpl);
        Store.Settings.Remember('file', C.FileTpl);
      finally
        Store.Unlock;
      end;
    end;
  finally
    f.Free;
  end;
end;

function EditChannel(AOwner: TComponent; C: TChannel; IsNew: Boolean): Boolean;
begin
  Result := EditChannelEx(AOwner, C, IsNew, nil, nil);
end;

function DuplicateChannel(AOwner: TComponent; C: TChannel; Links, Skipped: TStrings): Boolean;
begin
  Result := EditChannelEx(AOwner, C, True, Links, Skipped);
end;

const
  PrivKeys: array[0..2] of string = ('private', 'unlisted', 'public');

{ ---------- sửa quy tắc ---------- }

type
  { TRuleForm – thêm phần "Xử lý thêm sau khi tải": chọn mẫu → điền chuỗi xử lý, kiểm tra cú pháp khi lưu }
  TRuleForm = class(TFieldForm)
  public
    CProc: TTvaCombo;
    EProc: TEdit;
    LProc: TLabel;
    Specs: TStringList;
    EFolder, EFile, ETitle, FTarget: TEdit;
    LPrev: TLabel;
    { xem trước bố cục ảnh bìa: đổi chủ đề / bố cục / khổ / chữ / nhãn → vẽ lại ngay }
    Mock: TThumbMock;
    MkTheme, MkLay, MkShape: TTvaCombo;
    MkText, MkBadge: TEdit;
    destructor Destroy; override;
    procedure MockChange(Sender: TObject);
    procedure ProcPick(Sender: TObject);
    procedure ProcEdit(Sender: TObject);
    procedure TplChange(Sender: TObject);
    procedure TplEnter(Sender: TObject);
    procedure TokClick(Sender: TObject);
    procedure AddTokens(const Toks: array of string);
  protected
    function Validate: Boolean; override;
  end;

destructor TRuleForm.Destroy;
begin
  Specs.Free;
  inherited Destroy;
end;

procedure TRuleForm.MockChange(Sender: TObject);
begin
  if Mock <> nil then
    Mock.SetOpts(MkTheme.ItemIndex, MkLay.ItemIndex - 1, MkShape.ItemIndex, MkText.Text, MkBadge.Text);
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

const
  { biến mẫu tên file / thư mục – nút chèn nhanh trong hộp sửa quy tắc }
  TplTokens: array[0..12] of string = ('channel', 'title', 'date', 'time', 'id', 'platform', 'group', 'kind',
    'yyyy', 'mm', 'dd', 'hh', 'nn');

function TplTokenHint(const K: string): string;
var
  n: Integer;
  vals: TStringArray;
begin
  if StartsStr('random', K) then
  begin
    n := StrToIntDef(Copy(K, 7, 9), 0);
    vals := nil;
    Store.Lock;
    try
      if (n >= 1) and (n <= Length(Store.Settings.RandomVars)) then
        vals := RandomValues(Store.Settings.RandomVars[n - 1]);
    finally
      Store.Unlock;
    end;
    if Length(vals) = 0 then
      Result := _('Biến ngẫu nhiên – chưa có giá trị: thêm ở thẻ Quy tắc › Biến ngẫu nhiên')
    else
      Result := _('Biến ngẫu nhiên – lấy ngẫu nhiên một giá trị: ') + string.Join(' · ', vals);
    if n > RandomLimit then
      Result := Result + ' (PRO)';
    Exit;
  end;
  case K of
    'channel': Result := _('Tên kênh (tên hiển thị trong bảng kênh)');
    'title': Result := _('Tiêu đề video / live');
    'date': Result := _('Ngày đăng (video) hoặc ngày bắt đầu ghi (live): 2026-12-04');
    'time': Result := _('Giờ: 20h15');
    'id': Result := _('Mã video trên nền tảng');
    'platform': Result := _('Nền tảng: TikTok, YouTube…');
    'group': Result := _('Nhóm của kênh – trống thì bỏ cấp thư mục đó');
    'kind': Result := _('Video hoặc Live');
    'yyyy': Result := _('Năm');
    'mm': Result := _('Tháng');
    'dd': Result := _('Ngày');
    'hh': Result := _('Giờ (00–23)');
    'nn': Result := _('Phút');
  else
    Result := '';
  end;
end;

{ nút chèn các biến ngẫu nhiên đã có (ít nhất {random1}) }
function RandomTokens: TStringArray;
var
  i, n: Integer;
begin
  Store.Lock;
  try
    n := Max(1, Length(Store.Settings.RandomVars));
  finally
    Store.Unlock;
  end;
  SetLength(Result, n);
  for i := 0 to n - 1 do
    Result[i] := 'random' + IntToStr(i + 1);
end;

function RandomVarsText: string;
var
  i: Integer;
begin
  Result := '';
  Store.Lock;
  try
    for i := 0 to High(Store.Settings.RandomVars) do
      if Length(RandomValues(Store.Settings.RandomVars[i])) > 0 then
        Result := Result + IfThen(Result <> '', ' · ', '') + '{random' + IntToStr(i + 1) + '}';
  finally
    Store.Unlock;
  end;
end;

type
  TLibRenameForm = class(TFieldForm)
  public
    ETpl: TEdit;
    MPrev: TMemo;
    Prev: TTplPreviewFn;
    procedure TplChange(Sender: TObject);
    procedure TokClick(Sender: TObject);
    procedure AddTokens(const Toks: array of string);
  protected
    function Validate: Boolean; override;
  end;

const
  LibRenTokens: array[0..13] of string = ('name', 'folder', 'date', 'time', 'n', 'yyyy', 'mm', 'dd', 'hh', 'nn', 'ext',
    'channel', 'title', 'platform');

function LibTokHint(const K: string): string;
begin
  case K of
    'name': Result := _('Tên file hiện tại (không có đuôi)');
    'folder': Result := _('Tên thư mục chứa file');
    'date': Result := _('Ngày sửa file: 2026-12-04');
    'time': Result := _('Giờ sửa file: 20-15');
    'n': Result := _('Số thứ tự theo thứ tự đang hiển thị: 01, 02… (đủ chữ số)');
    'ext': Result := _('Đuôi file: mp4');
    'channel', 'title', 'platform': Result := TplTokenHint(K) + ' – ' + _('chỉ có ở video tải bằng tVideoAuto');
  else
    Result := TplTokenHint(K);
  end;
end;

procedure TLibRenameForm.TplChange(Sender: TObject);
begin
  if Assigned(Prev) then
    MPrev.Text := Prev(ETpl.Text);
end;

procedure TLibRenameForm.TokClick(Sender: TObject);
var
  tok: string;
  p: Integer;
begin
  tok := (Sender as TTvaButton).Caption;
  p := ETpl.SelStart;
  ETpl.SelText := tok;
  ETpl.SetFocus;
  ETpl.SelStart := p + Length(tok);
  ETpl.SelLength := 0;
  TplChange(nil);
end;

procedure TLibRenameForm.AddTokens(const Toks: array of string);
var
  b: TTvaButton;
  x: Integer;
  k: string;
begin
  x := S(20) + FLabelW;
  for k in Toks do
  begin
    b := TTvaButton.Create(Self);
    b.Parent := FBox;
    b.Kind := bkLight;
    b.Caption := '{' + k + '}';
    b.Height := S(24);
    b.FitWidth;
    b.Width := b.Width - S(10);
    if x + b.Width > S(20) + FLabelW + FFieldW then
    begin
      x := S(20) + FLabelW;
      Inc(FY, S(28));
    end;
    b.SetBounds(x, FY, b.Width, S(24));
    b.Hint := LibTokHint(k);
    b.ShowHint := True;
    b.OnClick := @TokClick;
    Inc(x, b.Width + S(4));
  end;
  Inc(FY, S(32));
end;

function TLibRenameForm.Validate: Boolean;
begin
  Result := Trim(ETpl.Text) <> '';
  if not Result then
    MessageDlg(AppName, _('Nhập mẫu tên mới, VD {date} {name}.'), mtWarning, [mbOK], 0);
end;

function LibRenameDialog(AOwner: TComponent; Count: Integer; var Tpl: string; Preview: TTplPreviewFn): Boolean;
var
  f: TLibRenameForm;
  rt: TStringArray;
  toks: array of string;
  k: string;
begin
  f := TLibRenameForm.CreateDlg(AOwner, Format(_('Đổi tên theo mẫu – %d video'), [Count]), 720);
  try
    f.Prev := Preview;
    f.Section(_('Mẫu tên mới'));
    f.ETpl := f.AddEdit(_('Mẫu tên'), IfThen(Tpl <> '', Tpl, '{date} {name}'),
      _('Không cần ghi đuôi file – giữ nguyên đuôi cũ. Ảnh bìa, phụ đề cùng tên (.jpg, .srt, .vi.vtt…) đổi theo.'));
    toks := nil;
    for k in LibRenTokens do
      Insert(k, toks, Length(toks));
    rt := RandomTokens;
    for k in rt do
      Insert(k, toks, Length(toks));
    f.AddTokens(toks);
    f.Section(_('Xem trước'));
    f.MPrev := f.AddMemo(_('Tên cũ → tên mới'), '', 10,
      _('Trùng tên với file có sẵn → tự thêm (2), (3)… Không ghi đè file nào. Video tải bằng tVideoAuto: Lịch sử cập nhật đường dẫn mới.'));
    f.MPrev.ReadOnly := True;
    f.MPrev.ScrollBars := ssAutoVertical;
    f.MPrev.WordWrap := False;
    f.ETpl.OnChange := @f.TplChange;
    f.TplChange(nil);
    f.Finish;
    (f.OkButton as TTvaButton).Caption := _('Đổi tên');
    Result := f.ShowModal = mrOk;
    if Result then
      Tpl := Trim(f.ETpl.Text);
  finally
    f.Free;
  end;
end;

function EditRandomVars(AOwner: TComponent): Boolean;
var
  f: TFieldForm;
  vars: TStringArray;
  memos: array of TMemo;
  drops: array of TCheckBox;
  poor: array of TStringArray;
  pro: Boolean;
  i, n, k: Integer;
  t, note, perf, pv: string;
  hist: THistItems;
  st: TValueStats;
  keep: TStringArray;
begin
  hist := HistLoad(5000);
  Store.Lock;
  try
    vars := Copy(Store.Settings.RandomVars);
  finally
    Store.Unlock;
  end;
  pro := RandomLimit > FREE_RANDOM_VARS;
  // ô trống ở cuối để thêm biến mới (bản miễn phí: ô thứ 2 hiện khóa – nhãn PRO)
  n := Max(Length(vars) + 1, FREE_RANDOM_VARS + 1);
  if pro then
    n := Length(vars) + 2;
  f := TFieldForm.CreateDlg(AOwner, _('Biến ngẫu nhiên'), 640);
  try
    f.Section(_('Biến ngẫu nhiên'));
    f.AddNote(_('Mỗi biến là một danh sách giá trị, mỗi dòng một giá trị. Khi đặt tên file / thư mục và tiêu đề, mô tả, thẻ lúc tải lên,') +
      ' ' + _('{random1} được thay bằng một giá trị chọn ngẫu nhiên. Dùng được trong quy tắc xử lý và hồ sơ kênh theo dõi.'), ClrMuted);
    f.AddNote(_('Ví dụ {random1}: hôm nay · sáng nay · bữa nay → tiêu đề "{channel} live {random1}". Xóa hết giá trị = bỏ biến.'), ClrMuted);
    if not pro then
    begin
      f.AddNote(_('Bản miễn phí dùng 1 biến ngẫu nhiên; từ {random2} trở đi là tính năng PRO.') + ' ' + ProStatusText, ClrWarn);
      f.AddProButton;
    end;
    SetLength(memos, n);
    SetLength(drops, n);
    SetLength(poor, n);
    for i := 0 to n - 1 do
    begin
      t := '';
      if i <= High(vars) then
        t := string.Join(LineEnding, RandomValues(vars[i]));
      note := '';
      if i > High(vars) then
        note := _('Ô trống – nhập giá trị để thêm biến mới.');
      if (not pro) and (i >= FREE_RANDOM_VARS) then
        note := _('Tính năng PRO – bản miễn phí chỉ dùng {random1}.') + IfThen(i <= High(vars),
          ' ' + _('Giá trị vẫn được giữ, chưa dùng khi đặt tên.'), '');
      // hiệu quả: lượt xem 24 giờ trung bình của video có giá trị này trong tiêu đề / mô tả đã đăng
      perf := '';
      pv := '';
      if i <= High(vars) then
      begin
        st := RandomValueStats(vars[i], hist);
        for k := 0 to High(st) do
          if st[k].Count > 0 then
          begin
            perf := perf + IfThen(perf <> '', ' · ', '') + Format('%s %s (%d)', [st[k].Value, ViewsText(Round(st[k].Avg)), st[k].Count]) +   {noi18n}
              IfThen(IsPoorValue(st[k], st), ' ' + _('– kém'), '');
            if IsPoorValue(st[k], st) then
            begin
              pv := pv + IfThen(pv <> '', ', ', '') + st[k].Value;
              Insert(st[k].Value, poor[i], Length(poor[i]));
            end;
          end;
        if perf <> '' then
          note := Trim(note + ' ' + _('Lượt xem 24 giờ trung bình (số video): ') + perf);
      end;
      memos[i] := f.AddMemo('{random' + IntToStr(i + 1) + '}', t, 4, note);
      if (not pro) and (i >= FREE_RANDOM_VARS) and (i > High(vars)) then
        memos[i].Enabled := False;
      if pv <> '' then
        drops[i] := f.AddCheck(Format(_('Bỏ giá trị kém: %s'), [pv]), False,
          Format(_('Kém = có từ %d video và lượt xem trung bình dưới một nửa mức chung của biến.'), [POOR_MIN_COUNT]));
    end;
    f.Finish;
    Result := f.ShowModal = mrOk;
    if Result then
    begin
      vars := nil;
      for i := 0 to n - 1 do
      begin
        keep := nil;
        for t in RandomValues(memos[i].Text) do
          if (drops[i] = nil) or not drops[i].Checked or not AnsiMatchText(t, poor[i]) then
            Insert(t, keep, Length(keep));
        Insert(string.Join(LineEnding, keep), vars, Length(vars));
      end;
      // bỏ các biến trống ở cuối (biến trống ở giữa giữ chỗ để {randomN} phía sau không đổi số)
      while (Length(vars) > 0) and (vars[High(vars)] = '') do
        SetLength(vars, Length(vars) - 1);
      Store.Lock;
      try
        Store.Settings.RandomVars := vars;
      finally
        Store.Unlock;
      end;
      Store.Save;
      SetRandomVars(vars);
    end;
  finally
    f.Free;
  end;
end;

{ ví dụ đường dẫn từ mẫu thư mục + tên file với dữ liệu mẫu (giống cách TJobThread.ProcessFile đặt tên) }
function TplExample(const FolderTpl, FileTpl: string; Live: Boolean): string;
var
  v: TStringList;
  dt: TDateTime;
  seg, base: string;
begin
  v := TStringList.Create;
  try
    dt := Trunc(Now) + EncodeTime(20, 15, 0, 0);
    v.Values['platform'] := 'TikTok';
    v.Values['channel'] := _('Kênh mẫu');
    v.Values['group'] := _('Bán hàng');
    v.Values['title'] := _('Tiêu đề video');
    v.Values['id'] := '7441234567890';
    v.Values['date'] := FormatDateTime('yyyy-mm-dd', dt);
    v.Values['time'] := FormatDateTime('hh"h"nn', dt);
    v.Values['yyyy'] := FormatDateTime('yyyy', dt);
    v.Values['mm'] := FormatDateTime('mm', dt);
    v.Values['dd'] := FormatDateTime('dd', dt);
    v.Values['hh'] := FormatDateTime('hh', dt);
    v.Values['nn'] := FormatDateTime('nn', dt);
    v.Values['kind'] := IfThen(Live, 'Live', 'Video');
    Result := '';
    for seg in ExpandTpl(FolderTpl, v).Split(['/', '\']) do
      if Trim(seg) <> '' then
        Result := Result + SafeFileName(seg, 80) + '/';
    base := SafeFileName(ExpandTpl(IfThen(Trim(FileTpl) = '', '{date} {time} - {title}', FileTpl), v), 150);
    Result := Result + base + '.mp4';
  finally
    v.Free;
  end;
end;

procedure TRuleForm.TplChange(Sender: TObject);
begin
  if LPrev = nil then
    Exit;
  LPrev.Caption := _('Ví dụ: ') + TplExample(EFolder.Text, EFile.Text, False);
end;

procedure TRuleForm.TplEnter(Sender: TObject);
begin
  FTarget := TEdit(Sender);
end;

procedure TRuleForm.TokClick(Sender: TObject);
var
  e: TEdit;
  tok: string;
  p: Integer;
begin
  e := FTarget;
  if e = nil then
    e := EFile;
  tok := TTvaButton(Sender).Caption;
  p := e.SelStart;
  e.SelText := tok;
  e.SetFocus;
  e.SelStart := p + Length(tok);
  e.SelLength := 0;
  TplChange(nil);
end;

{ hàng nút {biến} – bấm để chèn vào ô đang chọn (thư mục / tên file / tiêu đề) }
procedure TRuleForm.AddTokens(const Toks: array of string);
var
  b: TTvaButton;
  x: Integer;
  k: string;
begin
  x := S(20) + FLabelW;
  for k in Toks do
  begin
    b := TTvaButton.Create(Self);
    b.Parent := FBox;
    b.Kind := bkLight;
    b.Caption := '{' + k + '}';
    b.Height := S(24);
    b.FitWidth;
    b.Width := b.Width - S(10);
    if x + b.Width > S(20) + FLabelW + FFieldW then
    begin
      x := S(20) + FLabelW;
      Inc(FY, S(28));
    end;
    b.SetBounds(x, FY, b.Width, S(24));
    b.Hint := TplTokenHint(k);
    b.ShowHint := True;
    b.OnClick := @TokClick;
    Inc(x, b.Width + S(4));
  end;
  Inc(FY, S(32));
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
  xMp4, xUp, xDel, xNoDup, xDupTrash, xSubs, xHlV, xThumb, xBest, xPf, xLoud, xSubsEn: TCheckBox;
  eThumb, eThBadge: TEdit;
  sMin, sGap, sSplit, sEvery, spHlCnt, spHlSec, spHlLive: TTvaSpin;
  cHlRule: TTvaCombo;
  hlRules: array of string;
  cAcc, cPriv, cSch, cThTheme, cThLay, cThShape: TTvaCombo;
  thItems: array of string;
  eSch, eFrom, eTo: TEdit;
  schMode: Integer;
  schVal: string;
  accs: TYtAccounts;
  names: array of string;
  i, ai, pi: Integer;
  ups: TUpAccounts;
  xDest: array of TCheckBox;
  dl: string;
begin
  accs := YtAccounts;
  ups := UpAccounts;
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
      _('Dấu / tạo thư mục con, VD {group}/{channel}/{yyyy}-{mm}. Biến trống (kênh không có nhóm) → bỏ cấp đó.'));
    eFile := f.AddEdit(_('Tên file'), R.FileTpl, _('Không cần ghi đuôi file. Ký tự không hợp lệ tự được thay.'));
    f.EFolder := eFolder;
    f.EFile := eFile;
    MkLabel(f, f.FBox, _('Chèn biến'), S(20), f.FY - S(2), f.FLabelW - S(8)).Font.Color := ClrMuted;
    f.AddTokens(TplTokens);
    f.AddTokens(RandomTokens);
    f.AddNote(_('{random1}, {random2}… lấy ngẫu nhiên một giá trị trong danh sách – quản lý ở thẻ Quy tắc › Biến ngẫu nhiên.'), ClrMuted);
    f.AddNote(' ', ClrOk);
    f.LPrev := f.LastNote;
    f.LPrev.Font.Size := FS(9);
    f.LPrev.Height := S(38);
    Inc(f.FY, S(6));
    eFolder.OnChange := @f.TplChange;
    eFile.OnChange := @f.TplChange;
    eFolder.OnEnter := @f.TplEnter;
    eFile.OnEnter := @f.TplEnter;
    f.TplChange(nil);
    xMp4 := f.AddCheck(_('Đổi sang MP4 (không nén lại, giữ nguyên chất lượng)'), R.ToMp4);
    f.Section(_('Livestream'));
    sMin := f.AddSpin(_('Bỏ bản ghi ngắn hơn (giây)'), R.MinLiveSec, 0, 3600,
      _('Live thử, rớt mạng vài giây… 0 = giữ tất cả.'));
    sGap := f.AddSpin(_('Nối lại nếu live ngắt dưới (phút)'), R.MergeGapMin, 0, 120,
      _('Live bị ngắt rồi lên lại trong khoảng này → ghi tiếp và nối thành một file. 0 = không chờ.'));
    sSplit := f.AddSpin(_('Chia thành từng phần (phút)'), R.SplitMin, 0, 720,
      _('Live dài nhiều giờ → các phần dễ xem, dễ tải lên. 0 = không chia.'));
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
      _('VD crop=9:16;scale=1080;speed=2 – các bước: trim crop scale rotate flip speed mute audio split quality subs highlights.'));
    f.EProc.OnChange := @f.ProcEdit;
    f.AddNote(' ', ClrMuted);
    f.LProc := f.LastNote;
    f.ProcEdit(nil);
    xKeep := f.AddCheck(_('Giữ cả file gốc (chỉ tải lên YouTube bản đã xử lý)'), R.ProcKeep);
    spHlCnt := f.AddSpin(_('Clip nổi bật sau khi ghi live'), R.Highlights, 0, HL_MAX_COUNT,
      _('Số clip (0 = tắt). Tự tìm đoạn tiếng to / reo hò, chuyển cảnh nhiều → "<tên> - clip N.mp4" cạnh file live, xem ở Lịch sử.'));
    spHlSec := f.AddSpin(_('Độ dài mỗi clip (giây)'), R.HlSec, HL_MIN_SEC, HL_MAX_SEC,
      _('Shorts / Reels / TikTok: 15–60 giây.'));
    xHlV := f.AddCheck(_('Cắt clip dọc 9:16 (1080×1920)'), R.HlVertical);
    spHlLive := f.AddSpin(_('Clip trong lúc live, mỗi (phút)'), R.HlLiveEvery, 0, 120,
      _('0 = tắt. Mỗi N phút lấy đoạn vừa ghi, cắt 1 clip sôi động nhất (độ dài, khổ dọc như trên) – đăng khi kênh đang được chú ý.'));
    SetLength(hlRules, Store.Rules.Count + 1);
    hlRules[0] := _('Không đăng – chỉ lưu (xem ở Lịch sử)');
    k := 0;
    for i := 0 to Store.Rules.Count - 1 do
    begin
      hlRules[i + 1] := _(Store.Rule(i).Name);
      if SameText(Store.Rule(i).Name, R.HlLiveRule) and (R.HlLiveRule <> '') then
        k := i + 1;
    end;
    cHlRule := f.AddCombo(_('Đăng clip live theo quy tắc'), hlRules, k,
      _('Chọn quy tắc có nơi đăng Shorts / Reels / TikTok. Không chọn chính quy tắc này nếu nó ghi live (tránh lặp).'));
    f.Section(_('Tải lên YouTube'));
    xUp := f.AddCheck(_('Tự tải lên YouTube sau khi xử lý xong'), R.Upload);
    cAcc := f.AddCombo(_('Tài khoản'), names, ai, _('Kết nối tài khoản ở thẻ Cài đặt › Tải lên & đăng.'));
    eTitle := f.AddEdit(_('Tiêu đề'), R.UploadTitle, _('Biến như tên file (bấm nút biến ở trên khi đang ở ô này). Tối đa 100 ký tự.'));
    eTitle.OnEnter := @f.TplEnter;
    mDesc := f.AddMemo(_('Mô tả'), R.UploadDesc, 4,
      _('Gõ {chapters} để chèn mục lục chương tự động (00:00 Mở đầu…) lấy từ phụ đề – đặt cuối mô tả.') + ' ' +
      _('Không đủ 3 chương, mỗi chương ≥ 10 giây (luật YouTube) thì để trống. Cần mô hình nhận dạng giọng nói nếu video chưa có phụ đề.'));
    eTags := f.AddEdit(_('Thẻ (tags)'), R.UploadTags, _('Phân cách bằng dấu phẩy.'));
    cPriv := f.AddCombo(_('Chế độ hiển thị'), [_('Riêng tư'), _('Không công khai'), _('Công khai')], pi,
      _('Dự án Google Cloud chưa được YouTube duyệt (audit) thì video luôn bị khóa ở Riêng tư.'));
    schMode := 0;
    schVal := '';
    if StartsStr('h:', R.UploadSchedule) then
    begin
      schMode := 1;
      schVal := Copy(R.UploadSchedule, 3, MaxInt);
    end
    else if StartsStr('t:', R.UploadSchedule) then
    begin
      schMode := 2;
      schVal := Copy(R.UploadSchedule, 3, MaxInt);
    end;
    cSch := f.AddCombo(_('Lên lịch công khai'), [_('Không – theo chế độ hiển thị'), _('Công khai sau … giờ'),
      _('Công khai vào lúc … (lần tới)')], schMode,
      _('Video lên ở Riêng tư, đến giờ YouTube tự chuyển sang Công khai (chỉ áp dụng cho YouTube).'));
    eSch := f.AddEdit(_('Số giờ / giờ công khai'), schVal,
      _('Sau … giờ: số giờ 1–720, VD 3. Vào lúc: giờ:phút theo giờ máy, VD 20:00 – còn dưới 15 phút thì sang hôm sau.'));
    ePl := f.AddEdit(_('Playlist ID'), R.UploadPlaylist, _('Tùy chọn – VD PLxxxx… (lấy từ link playlist).'));
    xSubs := f.AddCheck(_('Tải phụ đề lên YouTube'), R.UploadSubs,
      _('Dùng phụ đề .srt cạnh video, chưa có thì tự nhận dạng giọng nói ngay trên máy (whisper.cpp). Tốn 400 đơn vị hạn mức / video.') + ' ' +
      _('Đã in phụ đề vào hình (subs=burn) thì không cần bật.'));
    xSubsEn := f.AddCheck(_('Thêm phụ đề tiếng Anh (song ngữ)'), R.SubsEn,
      _('whisper.cpp dịch tiếng nói sang tiếng Anh ngay trên máy → tải lên YouTube thêm một bản phụ đề English (400 đơn vị hạn mức).') + ' ' +
      _('Cần bật ô trên; mô hình "Chính xác nhất" (turbo) không dịch được – chọn Nhanh / Cân bằng ở Cài đặt › Công cụ.'));
    xThumb := f.AddCheck(_('Ảnh bìa tự động'), R.AutoThumb,
      _('Chọn khung hình đẹp nhất (nét, đủ sáng, ưu tiên khoảnh khắc sôi động), dựng ảnh bìa theo chủ đề / bố cục bên dưới. Tốn 50 đơn vị hạn mức / video.') + ' ' +
      _('Kênh phải đã xác minh số điện thoại mới đặt được ảnh bìa tùy chỉnh.'));
    eThumb := f.AddEdit(_('Chữ trên ảnh bìa'), R.ThumbText,
      _('Trống = không chữ. {title} = tiêu đề đăng; *chữ* = tô màu nhấn. Cỡ chữ tự co cho vừa.') + ' ' +
        _('Dùng được mọi biến như tiêu đề đăng: {channel}, {date}, {random1}… (cùng giá trị với tiêu đề lần đăng đó).') + ' ' +
        _('Dấu > là xuống hàng: Món ngon>Mỗi ngày>Tập 1 → 3 dòng đúng như viết.'));
    SetLength(thItems, THUMB_THEME_CHOICES);
    for i := 0 to THUMB_THEME_CHOICES - 1 do
      thItems[i] := ThumbThemeName(i);
    cThTheme := f.AddCombo(_('Chủ đề ảnh bìa'), thItems, EnsureRange(R.ThumbTheme, 0, THUMB_THEME_CHOICES - 1),
      _('Tự chọn: mỗi video bốc một bộ màu khác nhau.'));
    SetLength(thItems, THUMB_LAYOUTS + 1);
    for i := -1 to THUMB_LAYOUTS - 1 do
      thItems[i + 1] := ThumbLayoutName(i);
    cThLay := f.AddCombo(_('Bố cục ảnh bìa'), thItems, EnsureRange(R.ThumbLayout + 1, 0, THUMB_LAYOUTS));
    cThShape := f.AddCombo(_('Khổ ảnh bìa'), [ThumbShapeName(0), ThumbShapeName(1), ThumbShapeName(2), ThumbShapeName(3)],
      EnsureRange(R.ThumbShape, 0, 3), _('Tự động: Short (video dọc / vuông ≤ 3 phút) → ảnh dọc 9:16, video dài → ảnh ngang 16:9.'));
    eThBadge := f.AddEdit(_('Nhãn góc ảnh bìa'), R.ThumbBadge, _('VD LIVE, MỚI, PHẦN 2 – trống = không nhãn.'));
    // xem trước bố cục ảnh bìa (vẽ minh hoạ – đổi lựa chọn là thấy ngay)
    f.Mock := TThumbMock.Create(f);
    f.Mock.Parent := f.Box;
    f.Mock.SetBounds(eThBadge.OuterRect.Left, f.CurY + S(4), Max(S(300), Min(S(460), eThBadge.OuterRect.Right - eThBadge.OuterRect.Left)), S(250));
    f.CurY := f.Mock.Top + f.Mock.Height + S(10);
    f.MkTheme := cThTheme;
    f.MkLay := cThLay;
    f.MkShape := cThShape;
    f.MkText := eThumb;
    f.MkBadge := eThBadge;
    cThTheme.OnChange := @f.MockChange;
    cThLay.OnChange := @f.MockChange;
    cThShape.OnChange := @f.MockChange;
    eThumb.OnChange := @f.MockChange;
    eThBadge.OnChange := @f.MockChange;
    f.MockChange(nil);
    f.Section(_('Đăng lên nền tảng khác'));
    SetLength(xDest, Length(ups));
    for i := 0 to High(ups) do
      xDest[i] := f.AddCheck(UpAccountLabel(ups[i]), Pos(',' + ups[i].Id + ',', ',' + StringReplace(R.Dests, ' ', '', [rfReplaceAll]) + ',') > 0);
    if Length(ups) = 0 then
      f.AddNote(_('Chưa có tài khoản nền tảng khác (Vimeo, Facebook, Instagram, TikTok…) – thêm ở Cài đặt › Tải lên & đăng.'), ClrMuted)
    else
      f.AddNote(_('Dùng chung tiêu đề, mô tả, thẻ, chế độ hiển thị ở trên. Tích chọn là tự đăng sau khi xử lý xong (không cần bật YouTube).'), ClrMuted);
    f.Section(_('Lịch đăng'));
    sEvery := f.AddSpin(_('Đăng mỗi … giờ'), R.PostEvery, 0, 24,
      _('0 = đăng ngay khi xong. Có lịch: mỗi video một khung giờ, cách nhau N giờ trong khung từ – đến (xem ở thẻ Lịch đăng).'));
    eFrom := f.AddEdit(_('Từ (giờ:phút)'), R.PostFrom);
    eTo := f.AddEdit(_('Đến (giờ:phút)'), R.PostTo,
      _('YouTube: tải lên ngay ở Riêng tư + tự công khai đúng giờ (máy tắt cũng được). Nền tảng khác: app đăng khi tới giờ (cần app / --watch đang chạy).'));
    xBest := f.AddCheck(_('Chọn giờ theo dữ liệu (giờ đăng tốt nhất)'), R.PostBest,
      _('Trong khung từ – đến, đăng vào các giờ video của kênh có nhiều lượt xem 24 giờ đầu nhất (xem bản đồ ở thẻ Lịch đăng).') + ' ' +
      Format(_('Cần ≥ %d video YouTube đã có lượt xem; chưa đủ thì đăng theo lưới cách đều.'), [BEST_MIN_VIDEOS]));
    xDel := f.AddCheck(_('Xóa file trên máy sau khi tải lên thành công'), R.DeleteAfterUpload,
      _('Chỉ xóa khi đã đăng xong ở mọi nơi đã chọn.'));
    xPf := f.AddCheck(_('Kiểm tra trước khi đăng'), R.Preflight,
      _('So video với luật từng nơi đăng (thời lượng, dung lượng, mã hoá hình / tiếng, khổ dọc) trước khi gửi.') + ' ' +
      _('Nơi nào chắc chắn từ chối thì bỏ qua và báo lý do – không mất công tải lên.'));
    xLoud := f.AddCheck(_('Chuẩn âm lượng trước khi đăng (-14 LUFS)'), R.Loudnorm,
      _('Đo độ to; quá nhỏ / quá to thì đăng bản đã chỉnh (mức YouTube, TikTok dùng) – hình giữ nguyên, file gốc không đổi.'));
    xNoDup := f.AddCheck(_('Không đăng video trùng nội dung đã đăng lên cùng kênh'), R.NoDupPost,
      _('So dấu vân tay hình ảnh với video đã đăng qua tVideoAuto lên cùng tài khoản – nhận ra cả khi đã cắt bớt, đổi độ phân giải.') + ' ' +
      _('Trùng thì giữ file và báo, không đăng. Không áp dụng cho nơi chỉ chép file (Drive, FTP…).'));
    xDupTrash := f.AddCheck(_('Bản ghi live trùng nội dung: chuyển vào Thùng rác'), R.DupTrash,
      _('Kênh phát lại video quay sẵn thì mỗi lần ghi đều trùng – bản trùng (không đăng được ở nơi nào) được bỏ vào Thùng rác cho đỡ đầy ổ.') + ' ' +
      _('Chỉ áp dụng khi bật ô trên và với video ghi live.'));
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
      R.UploadSchedule := YtScheduleOf(cSch.ItemIndex, eSch.Text);
      if (cSch.ItemIndex > 0) and (R.UploadSchedule = '') then
        MessageDlg(AppName, _('Số giờ / giờ công khai chưa đúng (VD 3 hoặc 20:00) – quy tắc đã lưu không lên lịch.'), mtWarning, [mbOK], 0);
      R.DeleteAfterUpload := xDel.Checked;
      R.NoDupPost := xNoDup.Checked;
      R.Preflight := xPf.Checked;
      R.Loudnorm := xLoud.Checked;
      R.DupTrash := xDupTrash.Checked;
      R.UploadSubs := xSubs.Checked;
      R.SubsEn := xSubsEn.Checked;
      R.AutoThumb := xThumb.Checked;
      R.ThumbText := Trim(eThumb.Text);
      R.ThumbTheme := cThTheme.ItemIndex;
      R.ThumbLayout := cThLay.ItemIndex - 1;
      R.ThumbShape := cThShape.ItemIndex;
      R.ThumbBadge := Trim(eThBadge.Text);
      R.PostEvery := sEvery.Value;
      R.PostBest := xBest.Checked;
      if HhMmMin(eFrom.Text, -1) >= 0 then
        R.PostFrom := Format('%.2d:%.2d', [HhMmMin(eFrom.Text, 0) div 60, HhMmMin(eFrom.Text, 0) mod 60]);
      if HhMmMin(eTo.Text, -1) >= 0 then
        R.PostTo := Format('%.2d:%.2d', [HhMmMin(eTo.Text, 0) div 60, HhMmMin(eTo.Text, 0) mod 60]);
      dl := '';
      for i := 0 to High(ups) do
        if xDest[i].Checked then
          dl := dl + IfThen(dl <> '', ',', '') + ups[i].Id;
      R.Dests := dl;
      R.ProcSpec := NormalizeSpec(f.EProc.Text);
      R.ProcKeep := xKeep.Checked;
      R.Highlights := spHlCnt.Value;
      R.HlSec := spHlSec.Value;
      R.HlVertical := xHlV.Checked;
      R.HlLiveEvery := spHlLive.Value;
      if cHlRule.ItemIndex > 0 then
        R.HlLiveRule := Store.Rule(cHlRule.ItemIndex - 1).Name
      else
        R.HlLiveRule := '';
    end;
  finally
    f.Free;
  end;
end;

{ ---------- tùy chọn tải ---------- }

type
  TDlOptForm = class(TFieldForm)
  public
    CType, CQual, CFmt: TTvaCombo;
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

function OptsSummary(const O: TDlOpts): string;
var
  i: Integer;
begin
  if O.Quality = qAudio then
    Result := _('Âm thanh') + ' ' + UpperCase(O.AudioFormat)
  else
  begin
    Result := _(QualityNames[O.Quality]) + ' · ' + IfThen(O.VideoFormat = 'auto', _('định dạng tự động'),
      UpperCase(O.VideoFormat));
    if O.H264 then
      Result := Result + ' · H.264'
    else
      Result := Result + ' · AV1/VP9';
  end;
  if O.Thumbnail then
    Result := Result + ' · ' + _('ảnh bìa');
  for i := 1 to High(SubLangKeys) do
    if O.SubLangs = SubLangKeys[i] then
      Result := Result + ' · ' + _('phụ đề') + ' ' + _(SubLangNames[i]);
end;

function DownloadOptionsSummary: string;
begin
  Result := OptsSummary(Store.CurrentOpts);
end;

type
  TBrandForm = class(TFieldForm)
  public
    ELogo, EIntro, EOutro: TEdit;
    function FileRow(const Cap, Value, ANote: string; Img: Boolean): TEdit;
    procedure BrowseClick(Sender: TObject);
  end;

function TBrandForm.FileRow(const Cap, Value, ANote: string; Img: Boolean): TEdit;
var
  b: TTvaButton;
begin
  FFieldW := FFieldW - S(46);
  Result := AddEdit(Cap, Value, ANote);
  FFieldW := FFieldW + S(46);
  b := TTvaButton.Create(Self);
  b.Parent := Box;
  b.Kind := bkLight;
  b.Icon := 'folder-open';
  b.IconOnly := True;
  b.Hint := _('Chọn file');
  b.ShowHint := True;
  b.Tag := PtrInt(Result);
  b.HelpKeyword := IfThen(Img, 'img', 'vid');
  b.SetBounds(Result.OuterRect.Right + S(8), Result.OuterRect.Top - S(3), S(36), S(34));
  b.OnClick := @BrowseClick;
end;

procedure TBrandForm.BrowseClick(Sender: TObject);
var
  od: TOpenDialog;
  e: TEdit;
begin
  e := TEdit(TComponent(Sender).Tag);
  od := TOpenDialog.Create(Self);
  try
    if TControl(Sender).HelpKeyword = 'img' then
      od.Filter := _('Ảnh PNG (nền trong suốt)') + '|*.png|' + _('Ảnh') + '|*.png;*.jpg;*.jpeg;*.webp'   {noi18n}
    else
      od.Filter := _('Video') + '|*.mp4;*.mov;*.mkv;*.webm';   {noi18n}
    if e.Text <> '' then
      od.InitialDir := ExtractFileDir(e.Text);
    if od.Execute then
      e.Text := od.FileName;
  finally
    od.Free;
  end;
end;

function EditBrand(AOwner: TComponent): Boolean;
var
  f: TBrandForm;
  cPos: TTvaCombo;
  sSize, sSec: TTvaSpin;
  eName: TEdit;
begin
  f := TBrandForm.CreateDlg(AOwner, _('Nhận diện kênh'), 720);
  try
    f.AddNote(_('Gắn khi xuất video có bước Nhận diện kênh (Xử lý video › Định dạng, hoặc chuỗi xử lý của quy tắc). Ô để trống = không dùng phần đó.'), ClrMuted);
    f.Section(_('Logo góc'));
    f.ELogo := f.FileRow(_('File logo'), Store.Settings.BrandLogo, _('PNG nền trong suốt cho đẹp nhất; mờ nhẹ 85% để không che nội dung.'), True);
    cPos := f.AddCombo(_('Vị trí'), [_('Góc trên phải'), _('Góc trên trái'), _('Góc dưới phải'), _('Góc dưới trái')],
      EnsureRange(Store.Settings.BrandPos, 0, 3), _('Video dọc nên đặt góc trên – góc dưới hay bị nút của TikTok, Shorts che.'));
    sSize := f.AddSpin(_('Bề rộng (% khung hình)'), Store.Settings.BrandSize, 4, 40);
    f.Section(_('Mở đầu / kết thúc'));
    f.EIntro := f.FileRow(_('Video mở đầu'), Store.Settings.BrandIntro, _('Ngắn 1–3 giây là đủ – khán giả video ngắn lướt đi rất nhanh.'), False);
    f.EOutro := f.FileRow(_('Video kết thúc'), Store.Settings.BrandOutro, _('VD lời mời đăng ký kênh. Khác khung / kích thước vẫn được tự đưa về đúng khung video.'), False);
    f.Section(_('Thanh tên'));
    eName := f.AddEdit(_('Chữ hiện'), Store.Settings.BrandName, _('VD @kenhcuaban hoặc tên kênh – hiện ở góc trên (video dọc) / góc dưới (video ngang) vài giây đầu.'));
    sSec := f.AddSpin(_('Số giây hiện'), Store.Settings.BrandNameSec, 1, 60);
    f.Finish;
    Result := f.ShowModal = mrOk;
    if Result then
    begin
      Store.Lock;
      try
        Store.Settings.BrandLogo := Trim(f.ELogo.Text);
        Store.Settings.BrandPos := Max(0, cPos.ItemIndex);
        Store.Settings.BrandSize := sSize.Value;
        Store.Settings.BrandIntro := Trim(f.EIntro.Text);
        Store.Settings.BrandOutro := Trim(f.EOutro.Text);
        Store.Settings.BrandName := Trim(eName.Text);
        Store.Settings.BrandNameSec := sSec.Value;
      finally
        Store.Unlock;
      end;
      Store.Save;
    end;
  finally
    f.Free;
  end;
end;

function AiSuggestDialog(AOwner: TComponent; const Titles: TStringArray; const ADesc, ATags: string;
  out Title, Desc, Tags: string): Boolean;
var
  f: TFieldForm;
  cT: TTvaCombo;
  eT, eTags: TEdit;
  mD: TMemo;
begin
  Title := '';
  Desc := '';
  Tags := '';
  f := TFieldForm.CreateDlg(AOwner, _('Gợi ý tiêu đề & hashtag (AI)'), 760);
  try
    f.AddNote(_('AI có thể sai – đọc lại trước khi đăng. Chọn một tiêu đề rồi sửa thoải mái.'), ClrMuted);
    cT := f.AddCombo(_('Tiêu đề gợi ý'), Titles, 0);
    eT := f.AddEdit(_('Tiêu đề đăng'), IfThen(Length(Titles) > 0, Titles[0], ''), _('YouTube tối đa 100 ký tự.'));
    cT.Tag := PtrInt(eT);
    cT.OnChange := @f.AiPickChange;
    mD := f.AddMemo(_('Mô tả'), ADesc, 4);
    eTags := f.AddEdit(_('Hashtag'), ATags, _('Ghi vào thẻ khi đăng (YouTube, TikTok…).'));
    f.Finish;
    TTvaButton(f.OkButton).Caption := _('DÙNG CHO LẦN ĐĂNG');
    Result := f.ShowModal = mrOk;
    if Result then
    begin
      Title := Trim(eT.Text);
      Desc := Trim(mD.Text);
      Tags := Trim(eTags.Text);
    end;
  finally
    f.Free;
  end;
end;

function EditDownloadOptions(AOwner: TComponent): Boolean;
var
  f: TDlOptForm;
  st: TSettings;
  quals, subs: array of string;
  q: TQuality;
  i, ti, si, ui: Integer;
  cUpd, cSub: TTvaCombo;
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
  f := TDlOptForm.CreateDlg(AOwner, _('Tùy chọn tải'), 640);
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
    b.SetBounds(f.EOut.OuterRect.Right + S(8), f.EOut.OuterRect.Top - S(3), S(36), S(34));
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

{ ---------- hồ sơ tải ---------- }

type
  TProfForm = class(TFieldForm)
  public
    EName: TEdit;
    CType, CQual, CFmt, CSub: TTvaCombo;
    XH264, XThumb: TCheckBox;
    procedure TypeChange(Sender: TObject);
  protected
    function Validate: Boolean; override;
  end;

procedure TProfForm.TypeChange(Sender: TObject);
begin
  CQual.Enabled := CType.ItemIndex = 0;
  CFmt.Enabled := CType.ItemIndex = 0;
  XH264.Enabled := CType.ItemIndex = 0;
  CSub.Enabled := CType.ItemIndex = 0;
end;

function TProfForm.Validate: Boolean;
begin
  Result := Trim(EName.Text) <> '';
  if not Result then
    MessageDlg(AppName, _('Hãy đặt tên hồ sơ.'), mtWarning, [mbOK], 0);
end;

function EditProfile(AOwner: TComponent; P: TProfile; IsNew: Boolean): Boolean;
var
  f: TProfForm;
  quals, subs: array of string;
  q: TQuality;
  i, ti, si, fi: Integer;
begin
  SetLength(quals, Ord(qAudio));
  for q := Low(TQuality) to Pred(qAudio) do
    quals[Ord(q)] := _(QualityNames[q]);
  SetLength(subs, Length(SubLangKeys));
  si := 0;
  for i := 0 to High(SubLangKeys) do
  begin
    subs[i] := _(SubLangNames[i]);
    if SubLangKeys[i] = P.Opts.SubLangs then
      si := i;
  end;
  ti := 0;
  if P.Opts.Quality = qAudio then
    for i := 0 to High(AudioFormats) do
      if AudioFormats[i] = P.Opts.AudioFormat then
        ti := i + 1;
  fi := 0;
  for i := 0 to High(VideoFormats) do
    if VideoFormats[i] = P.Opts.VideoFormat then
      fi := i;
  f := TProfForm.CreateDlg(AOwner, IfThen(IsNew, _('Thêm hồ sơ tải'), _('Sửa hồ sơ tải')), 640);
  try
    f.Section(_('Hồ sơ tải'));
    f.EName := f.AddEdit(_('Tên hồ sơ'), IfThen(IsNew, P.Name, _(P.Name)), _('VD: Đăng lại Facebook, Lưu trữ 4K, Nhạc cho xe.'));
    f.CType := f.AddCombo(_('Loại'), [_('Video'), _('Âm thanh MP3'), _('Âm thanh M4A'), _('Âm thanh WAV')], ti);
    f.CType.OnChange := @f.TypeChange;
    f.CQual := f.AddCombo(_('Chất lượng'), quals, IfThen(P.Opts.Quality = qAudio, 0, Ord(P.Opts.Quality)),
      _('Video không có chất lượng đã chọn thì lấy mức cao nhất thấp hơn.'));
    f.CFmt := f.AddCombo(_('Định dạng video'), [_('Tự động (theo quy tắc – thường là MP4)'), 'MP4', 'MKV'], fi);
    f.XH264 := f.AddCheck(_('Ưu tiên H.264 + AAC khi cùng độ phân giải'), P.Opts.H264,
      _('Mở được trên mọi máy / TV, đăng lại không lỗi. Bỏ chọn để lấy bản AV1/VP9 nhẹ hơn.'));
    f.XThumb := f.AddCheck(_('Tải ảnh bìa (thumbnail)'), P.Opts.Thumbnail);
    f.CSub := f.AddCombo(_('Phụ đề'), subs, si);
    f.TypeChange(nil);
    f.Finish;
    Result := f.ShowModal = mrOk;
    if Result then
    begin
      // tên hồ sơ có sẵn không đổi → giữ msgid gốc (vẫn dịch theo ngôn ngữ giao diện)
      if IsNew or (Trim(f.EName.Text) <> _(P.Name)) then
        P.Name := Trim(f.EName.Text);
      if f.CType.ItemIndex > 0 then
      begin
        P.Opts.Quality := qAudio;
        P.Opts.AudioFormat := AudioFormats[f.CType.ItemIndex - 1];
      end
      else
        P.Opts.Quality := TQuality(Max(0, f.CQual.ItemIndex));
      P.Opts.VideoFormat := VideoFormats[Max(0, f.CFmt.ItemIndex)];
      P.Opts.H264 := f.XH264.Checked;
      P.Opts.Thumbnail := f.XThumb.Checked;
      P.Opts.SubLangs := SubLangKeys[Max(0, f.CSub.ItemIndex)];
    end;
  finally
    f.Free;
  end;
end;

type
  TProfMgrForm = class(TForm)
  private
    FList: TObjectList;        // bản sao hồ sơ (sửa xong mới ghi vào Store)
    FOrig: TStringList;        // tên gốc của từng hồ sơ ('' = mới thêm) – đổi tên thì cập nhật kênh đang dùng
    FLb: TCheckListBox;
    FInfo: TLabel;
    FSide, FBar: TPanel;
    FBtnOk, FBtnCancel: TTvaButton;
    procedure Fill(Sel: Integer);
    function Cur: Integer;
    procedure LbClick(Sender: TObject);
    procedure LbCheck(Sender: TObject; Index: Integer);
    procedure AddClick(Sender: TObject);
    procedure EditClick(Sender: TObject);
    procedure DupClick(Sender: TObject);
    procedure DelClick(Sender: TObject);
    procedure UpClick(Sender: TObject);
    procedure DownClick(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    procedure OkClick(Sender: TObject);
    procedure CancelClick(Sender: TObject);
    procedure BarResize(Sender: TObject);
    function SideBtn(const Cap, AIcon: string; Y: Integer; Ev: TNotifyEvent): TTvaButton;
  public
    constructor CreateDlg(AOwner: TComponent);
    destructor Destroy; override;
  end;

function TProfMgrForm.SideBtn(const Cap, AIcon: string; Y: Integer; Ev: TNotifyEvent): TTvaButton;
begin
  Result := TTvaButton.Create(Self);
  Result.Parent := FSide;
  Result.Kind := bkLight;
  Result.Icon := AIcon;
  Result.Caption := Cap;
  Result.SetBounds(S(8), Y, S(176), S(34));
  Result.OnClick := Ev;
end;

constructor TProfMgrForm.CreateDlg(AOwner: TComponent);
var
  i: Integer;
  p: TProfile;
  l: TLabel;
begin
  inherited CreateNew(AOwner, 1);
  Caption := _('Hồ sơ tải');
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu];
  Position := poOwnerFormCenter;
  Font.Name := UIFontBody;
  Font.Size := FS(9);
  Color := clWhite;
  ClientWidth := S(680);
  ClientHeight := S(500);
  FList := TObjectList.Create(True);
  FOrig := TStringList.Create;
  Store.Lock;
  try
    for i := 0 to Store.Profiles.Count - 1 do
    begin
      p := TProfile.Create;
      p.Assign(Store.Profile(i));
      FList.Add(p);
      FOrig.Add(p.Name);
    end;
  finally
    Store.Unlock;
  end;
  FBar := TPanel.Create(Self);
  FBar.Parent := Self;
  FBar.Align := alBottom;
  FBar.Height := S(56);
  FBar.BevelOuter := bvNone;
  FBar.Color := ClrSoft;
  FBtnOk := TTvaButton.Create(Self);
  FBtnOk.Parent := FBar;
  FBtnOk.Kind := bkPrimary;
  FBtnOk.Upper := True;
  FBtnOk.Icon := 'check';
  FBtnOk.Caption := _('Lưu');
  FBtnOk.SetBounds(S(10), S(10), S(110), S(36));
  FBtnOk.OnClick := @OkClick;
  FBtnCancel := TTvaButton.Create(Self);
  FBtnCancel.Parent := FBar;
  FBtnCancel.Kind := bkLight;
  FBtnCancel.Caption := _('Hủy');
  FBtnCancel.SetBounds(S(130), S(10), S(110), S(36));
  FBtnCancel.OnClick := @CancelClick;
  FBar.OnResize := @BarResize;
  l := TLabel.Create(Self);
  l.Parent := Self;
  l.Align := alTop;
  l.WordWrap := True;
  l.ShowAccelChar := False;
  l.BorderSpacing.Around := S(12);
  l.Font.Color := ClrMuted;
  l.Caption := _('Hồ sơ = bộ tùy chọn tải có tên. Chọn ở thanh tải nhanh hoặc gán cho từng kênh theo dõi. Bỏ dấu chọn để ẩn khỏi ô chọn nhanh.');
  FInfo := TLabel.Create(Self);
  FInfo.Parent := Self;
  FInfo.Align := alBottom;
  FInfo.ShowAccelChar := False;
  FInfo.BorderSpacing.Around := S(12);
  FInfo.Font.Color := ClrOk;
  FSide := TPanel.Create(Self);
  FSide.Parent := Self;
  FSide.Align := alRight;
  FSide.Width := S(196);
  FSide.BevelOuter := bvNone;
  FSide.Color := clWhite;
  SideBtn(_('Thêm'), 'plus', S(0), @AddClick).Kind := bkPrimary;
  SideBtn(_('Sửa'), 'pencil', S(42), @EditClick);
  SideBtn(_('Nhân bản'), 'copy', S(84), @DupClick);
  SideBtn(_('Xóa'), 'trash-2', S(126), @DelClick);
  SideBtn(_('Lên'), 'arrow-up', S(180), @UpClick);
  SideBtn(_('Xuống'), 'arrow-down', S(222), @DownClick);
  SideBtn(_('Đặt lại mặc định'), 'refresh-cw', S(276), @ResetClick);
  FLb := TCheckListBox.Create(Self);
  FLb.Parent := Self;
  FLb.Align := alClient;
  FLb.BorderSpacing.Left := S(12);
  FLb.ItemHeight := S(26);
  FLb.OnClick := @LbClick;
  FLb.OnDblClick := @EditClick;
  FLb.OnClickCheck := @LbClick;
  FLb.OnItemClick := @LbCheck;
  WrapBox(FLb);
  Fill(0);
end;

destructor TProfMgrForm.Destroy;
begin
  FList.Free;
  FOrig.Free;
  inherited Destroy;
end;

procedure TProfMgrForm.BarResize(Sender: TObject);
var
  w: Integer;
begin
  w := FBar.ClientWidth;
  FBtnCancel.SetBounds(w - FBtnCancel.Width - S(20), S(10), FBtnCancel.Width, S(36));
  FBtnOk.SetBounds(FBtnCancel.Left - FBtnOk.Width - S(10), S(10), FBtnOk.Width, S(36));
end;

procedure TProfMgrForm.Fill(Sel: Integer);
var
  i: Integer;
begin
  FLb.Items.BeginUpdate;
  try
    FLb.Items.Clear;
    for i := 0 to FList.Count - 1 do
    begin
      FLb.Items.Add(_(TProfile(FList[i]).Name));
      FLb.Checked[i] := not TProfile(FList[i]).Hidden;
    end;
  finally
    FLb.Items.EndUpdate;
  end;
  if FList.Count > 0 then
    FLb.ItemIndex := EnsureRange(Sel, 0, FList.Count - 1);
  LbClick(nil);
end;

function TProfMgrForm.Cur: Integer;
begin
  Result := FLb.ItemIndex;
  if (Result < 0) or (Result >= FList.Count) then
    Result := -1;
end;

procedure TProfMgrForm.LbClick(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to Min(FList.Count, FLb.Count) - 1 do
    TProfile(FList[i]).Hidden := not FLb.Checked[i];
  i := Cur;
  if i >= 0 then
    FInfo.Caption := OptsSummary(TProfile(FList[i]).Opts) + IfThen(TProfile(FList[i]).Hidden, '  · ' + _('đang ẩn'), '')
  else
    FInfo.Caption := '';
end;

procedure TProfMgrForm.LbCheck(Sender: TObject; Index: Integer);
begin
  LbClick(nil);
end;

procedure TProfMgrForm.AddClick(Sender: TObject);
var
  p: TProfile;
begin
  p := TProfile.Create;
  p.Opts := Store.CurrentOpts;     // bắt đầu từ tùy chọn đang dùng ở thanh tải nhanh
  p.Name := '';
  if EditProfile(Self, p, True) then
  begin
    FList.Add(p);
    FOrig.Add('');
    Fill(FList.Count - 1);
  end
  else
    p.Free;
end;

procedure TProfMgrForm.EditClick(Sender: TObject);
var
  i: Integer;
begin
  i := Cur;
  if (i >= 0) and EditProfile(Self, TProfile(FList[i]), False) then
    Fill(i);
end;

procedure TProfMgrForm.DupClick(Sender: TObject);
var
  i: Integer;
  p: TProfile;
begin
  i := Cur;
  if i < 0 then
    Exit;
  p := TProfile.Create;
  p.Assign(TProfile(FList[i]));
  p.Key := '';
  p.Hidden := False;
  p.Name := _(p.Name) + ' (2)';
  if EditProfile(Self, p, True) then
  begin
    FList.Insert(i + 1, p);
    FOrig.Insert(i + 1, '');
    Fill(i + 1);
  end
  else
    p.Free;
end;

procedure TProfMgrForm.DelClick(Sender: TObject);
var
  i: Integer;
begin
  i := Cur;
  if (i < 0) or (FList.Count <= 1) then
    Exit;
  if MessageDlg(AppName, Format(_('Xóa hồ sơ "%s"? Kênh đang dùng hồ sơ này sẽ quay về tùy chọn tải chung.'),
    [FLb.Items[i]]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  FList.Delete(i);
  FOrig.Delete(i);
  Fill(i);
end;

procedure TProfMgrForm.UpClick(Sender: TObject);
var
  i: Integer;
begin
  i := Cur;
  if i <= 0 then
    Exit;
  FList.Exchange(i, i - 1);
  FOrig.Exchange(i, i - 1);
  Fill(i - 1);
end;

procedure TProfMgrForm.DownClick(Sender: TObject);
var
  i: Integer;
begin
  i := Cur;
  if (i < 0) or (i >= FList.Count - 1) then
    Exit;
  FList.Exchange(i, i + 1);
  FOrig.Exchange(i, i + 1);
  Fill(i + 1);
end;

procedure TProfMgrForm.ResetClick(Sender: TObject);
var
  def: TObjectList;
  i: Integer;
begin
  if MessageDlg(AppName, _('Khôi phục các hồ sơ có sẵn (hiện lại, đúng thứ tự, đúng tùy chọn gốc)? Hồ sơ bạn tự tạo vẫn giữ.'),
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  // bỏ hồ sơ có sẵn hiện tại (giữ hồ sơ tự tạo), chèn lại bộ gốc lên đầu
  for i := FList.Count - 1 downto 0 do
    if TProfile(FList[i]).Key <> '' then
    begin
      FList.Delete(i);
      FOrig.Delete(i);
    end;
  def := TObjectList.Create(False);
  try
    DefaultProfiles(def);
    for i := def.Count - 1 downto 0 do
    begin
      FList.Insert(0, def[i]);
      FOrig.Insert(0, TProfile(def[i]).Name);
    end;
  finally
    def.Free;
  end;
  Fill(0);
end;

procedure TProfMgrForm.OkClick(Sender: TObject);
var
  i, k: Integer;
  p: TProfile;
begin
  LbClick(nil);
  Store.Lock;
  try
    // đổi tên → kênh / thanh tải nhanh đang dùng tên cũ theo tên mới
    for i := 0 to FList.Count - 1 do
      if (FOrig[i] <> '') and (FOrig[i] <> TProfile(FList[i]).Name) then
      begin
        for k := 0 to Store.Channels.Count - 1 do
          if SameText(Store.Channel(k).Profile, FOrig[i]) then
            Store.Channel(k).Profile := TProfile(FList[i]).Name;
        if SameText(Store.Settings.Profile, FOrig[i]) then
          Store.Settings.Profile := TProfile(FList[i]).Name;
      end;
    Store.Profiles.Clear;
    for i := 0 to FList.Count - 1 do
    begin
      p := TProfile.Create;
      p.Assign(TProfile(FList[i]));
      Store.Profiles.Add(p);
    end;
  finally
    Store.Unlock;
  end;
  Store.Save;
  ModalResult := mrOk;
end;

procedure TProfMgrForm.CancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

function ManageProfiles(AOwner: TComponent): Boolean;
var
  f: TProfMgrForm;
begin
  f := TProfMgrForm.CreateDlg(AOwner);
  try
    Result := f.ShowModal = mrOk;
  finally
    f.Free;
  end;
end;

{ ---------- giới thiệu ---------- }

type
  TAboutForm = class(TForm)
  private
    FOnUpdate, FOnGuide: TNotifyEvent;
    procedure UpdClick(Sender: TObject);
    procedure GuideClick(Sender: TObject);
    procedure LinkClick(Sender: TObject);
    procedure DonateClick(Sender: TObject);
    procedure CliClick(Sender: TObject);
    procedure MailClick(Sender: TObject);
    procedure CloseClick(Sender: TObject);
    procedure ProClick(Sender: TObject);
  public
    LblPro: TLabel;
    constructor CreateDlg(AOwner: TComponent);
  end;

{ độ rộng chữ theo phông của nhãn (nhãn chưa hiện thì AutoSize chưa tính được) }
function AboutTextW(const Txt: string; AFont: TFont): Integer;
var
  b: TBitmap;
begin
  b := TBitmap.Create;
  try
    b.Canvas.Font.Assign(AFont);
    if b.Canvas.Font.Size = 0 then
      b.Canvas.Font.Size := FS(9);
    Result := b.Canvas.TextWidth(Txt);
  finally
    b.Free;
  end;
end;

{ chiều cao thật của đoạn chữ khi ngắt dòng theo độ rộng W }
function AboutWrapH(const Txt: string; AFont: TFont; W: Integer): Integer;
var
  b: TBitmap;
  words: TStringArray;
  line, t: string;
  i, n, lh: Integer;
begin
  b := TBitmap.Create;
  try
    b.Canvas.Font.Assign(AFont);
    if b.Canvas.Font.Size = 0 then
      b.Canvas.Font.Size := FS(9);
    lh := b.Canvas.TextHeight('ÁgỹQ') + S(1);  {noi18n}
    words := Txt.Split([' ']);
    n := 1;
    line := '';
    for i := 0 to High(words) do
    begin
      if line = '' then
        t := words[i]
      else
        t := line + ' ' + words[i];
      if (line <> '') and (b.Canvas.TextWidth(t) > W - S(4)) then
      begin
        Inc(n);
        line := words[i];
      end
      else
        line := t;
    end;
    Result := n * lh + S(2);
  finally
    b.Free;
  end;
end;

constructor TAboutForm.CreateDlg(AOwner: TComponent);
{ bố cục chuẩn tGKIT (docs/tGKIT.md mục 7): thanh đầu · nội dung cuộn được · chân cố định (Kiểm tra bản mới · ĐÓNG) }
var
  hd: TTvaHeader;
  sb: TScrollBox;
  ft, ln: TPanel;
  x, y, w, tw, y0: Integer;
  box, bar: TShape;
  lb: TLabel;
  btn: TTvaButton;

  function L(const Cap: string; Bold: Boolean; Clr: TColor; H: Integer): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent := sb;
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
    H := Max(H, AboutWrapH(Cap, Result.Font, tw));
    Result.SetBounds(S(24), y, tw, H);
    Inc(y, H + S(4));
  end;

  { mục trên một dòng: đặt nối tiếp từ x }
  function R(const Cap: string; Bold: Boolean; Clr: TColor; Click: TNotifyEvent): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent := sb;
    Result.ShowAccelChar := False;
    Result.Caption := Cap;
    Result.Font.Color := Clr;
    if Bold then
    begin
      Result.Font.Name := UIFontHead;
      Result.Font.Style := [fsBold];
    end;
    if Assigned(Click) then
    begin
      Result.Cursor := crHandPoint;
      Result.Font.Style := Result.Font.Style + [fsUnderline];
      Result.OnClick := Click;
    end;
    Result.AutoSize := False;
    Result.SetBounds(x, y, AboutTextW(Cap, Result.Font) + S(10), S(22));
    Inc(x, Result.Width);
  end;

  procedure Sep;
  begin
    R(' · ', False, ClrMuted, nil);
  end;

  procedure Gap;
  begin
    Inc(y, S(10));
  end;

  { biểu tượng Lucide 16px đầu dòng, chữ bắt đầu sau đó }
  procedure Ico(const Name: string; C: Char);
  var
    im: TImage;
    pg: TPortableNetworkGraphic;
  begin
    im := TImage.Create(Self);
    im.Parent := sb;
    im.SetBounds(x, y + S(3), S(16), S(16));
    im.Stretch := True;
    pg := LoadIcon(Name, C, S(16));
    if pg <> nil then
      im.Picture.Assign(pg);
    Inc(x, S(24));
  end;

begin
  inherited CreateNew(AOwner, 1);
  Caption := _('Giới thiệu ') + AppName;
  BorderStyle := bsDialog;
  Position := poOwnerFormCenter;
  Font.Name := UIFontBody;
  Font.Size := FS(9);
  Color := clWhite;
  w := S(640);   // Giới thiệu 640px (tGKIT mục 7) – dòng tác giả / Ủng hộ vừa một dòng cả với phông Windows
  tw := w - S(48) - S(16);   // chừa chỗ thanh cuộn
  ClientWidth := w;
  hd := TTvaHeader.Create(Self);
  hd.Parent := Self;
  hd.Align := alTop;
  hd.Height := S(60);

  // chân cố định: luôn thấy nút, dù màn hình thấp
  ft := TPanel.Create(Self);
  ft.Parent := Self;
  ft.Align := alBottom;
  ft.SetBounds(0, 0, w, S(60));
  ft.BevelOuter := bvNone;
  ft.Color := ClrSoft;
  ft.ParentColor := False;
  ln := TPanel.Create(Self);
  ln.Parent := ft;
  ln.Align := alTop;
  ln.Height := 1;
  ln.BevelOuter := bvNone;
  ln.Color := ClrLine;
  ln.ParentColor := False;
  btn := TTvaButton.Create(Self);
  btn.Parent := ft;
  btn.Caption := _('Kiểm tra bản mới');
  btn.Icon := 'refresh-cw';
  btn.Height := S(36);
  btn.FitWidth;
  btn.SetBounds(S(24), S(12), btn.Width, S(36));
  btn.OnClick := @UpdClick;
  x := btn.Left + btn.Width + S(8);
  btn := TTvaButton.Create(Self);
  btn.Parent := ft;
  btn.Caption := _('Kích hoạt Pro');
  btn.Icon := 'key-round';
  btn.Height := S(36);
  btn.FitWidth;
  btn.SetBounds(x, S(12), btn.Width, S(36));
  btn.OnClick := @ProClick;
  btn := TTvaButton.Create(Self);
  btn.Parent := ft;
  btn.Kind := bkPrimary;
  btn.Upper := True;
  btn.Caption := _('Đóng');
  btn.SetBounds(w - S(24) - S(110), S(12), S(110), S(36));
  btn.Anchors := [akTop, akRight];
  btn.OnClick := @CloseClick;

  sb := TScrollBox.Create(Self);
  sb.Parent := Self;
  sb.Align := alClient;
  sb.BorderStyle := bsNone;
  sb.Color := clWhite;
  sb.HorzScrollBar.Visible := False;
  sb.VertScrollBar.Tracking := True;
  sb.VertScrollBar.Increment := S(24);

  y := S(14);
  L(_('Phiên bản ') + AppVersion + ' · ' + OSName, True, ClrInk, S(20));
  // tình trạng cập nhật (Chuẩn tKit 12/2026 – bấm nút phiên bản xanh mở hộp này)
  if (Store.Settings.LastUpdateCheck > 0) and ((Store.Settings.UpdLatest = '') or (CompareVersion(Store.Settings.UpdLatest, AppVersion) <= 0)) then
    L(Format(_('Đang dùng bản mới nhất · kiểm tra lúc %s'), [FormatDateTime('hh:nn dd/mm/yyyy', Store.Settings.LastUpdateCheck)]), False, ClrOk, S(20));
  LblPro := L(ProStatusText, False, ClrPrimary, S(20));
  L(_('Tải video HD đa nền tảng, tự phát hiện & ghi livestream, theo dõi kênh tự tải video mới, xử lý và tải lên YouTube theo quy tắc.'),
    False, ClrText, S(20));
  // khối tác giả + Ủng hộ (Chuẩn tKit 12/2026 – tGKIT mục 7): nền nhạt, vạch màu thương hiệu bên trái (TShape tạo trước để nằm dưới chữ)
  Inc(y, S(4));
  box := TShape.Create(Self);
  box.Parent := sb;
  box.Shape := stRoundRect;
  box.Brush.Color := ClrSoft;
  box.Pen.Color := ClrLine;
  bar := TShape.Create(Self);
  bar.Parent := sb;
  bar.Brush.Color := ClrPrimary;
  bar.Pen.Style := psClear;
  y0 := y;
  Inc(y, S(8));
  x := S(40);
  Ico('code-xml', 'B');
  R(_('Phát triển bởi ') + Developer, True, ClrInk, nil);
  Sep;
  R(StringReplace(DeveloperUrl, 'https://', '', []), False, ClrPrimary, @LinkClick);
  Sep;
  R(DeveloperEmail, False, ClrPrimary, @MailClick);
  Inc(y, S(26));
  // Ủng hộ: đúng một dòng – không số tài khoản trong app, không nút / hộp nhắc, không liên quan Pro
  x := S(40);
  Ico('heart', 'R');
  R(_('Thấy app hữu ích?'), False, ClrText, nil);
  R(_('Ủng hộ tinsoftware'), True, ClrPrimary, @DonateClick);
  lb := R(_('(cà phê giúp code chạy nhanh hơn)'), False, ClrMuted, nil);
  if lb.Left + lb.Width > S(24) + tw - S(8) then
  begin
    // không vừa dòng (chữ to, tiếng Anh…) → xuống dòng, thẳng hàng chữ sau biểu tượng
    Inc(y, S(22));
    lb.SetBounds(S(40) + S(24), y, lb.Width, lb.Height);
  end;
  Inc(y, S(22) + S(8));
  box.SetBounds(S(24), y0, tw, y - y0);
  bar.SetBounds(S(24), y0 + S(6), S(3), y - y0 - S(12));
  Inc(y, S(10));
  // Hướng dẫn: tiêu đề riêng, các link cùng một dòng (mỗi link có biểu tượng)
  L(_('Hướng dẫn'), True, ClrInk, S(20));
  x := S(24);
  Ico('book-open', 'D');
  R(_('Hướng dẫn sử dụng (F1)'), False, ClrPrimary, @GuideClick);
  Inc(x, S(20));
  Ico('square-terminal', 'D');
  R(_('Hướng dẫn dòng lệnh'), False, ClrPrimary, @CliClick).Tag := 18;
  Inc(y, S(24));
  Gap;
  L(_('Quyền riêng tư'), True, ClrInk, S(20));
  L(_(PrivacyNote), False, ClrText, S(20));
  L(_('Dữ liệu lưu tại: ') + DataDir + IfThen(IsPortable, _('  (portable – cạnh file exe)'), ''), False, ClrMuted, S(20));
  Gap;
  L(_('Bản quyền nội dung'), True, ClrInk, S(20));
  L(_(RightsNote), False, ClrWarn, S(20));
  Gap;
  L(_('Phím tắt'), True, ClrInk, S(20));
  L(_('F1 hướng dẫn (mở đúng mục của thẻ đang xem) · Ctrl+, cài đặt · Ctrl+Shift+F Thư viện (tìm video trên máy)'), False, ClrText, S(20));
  Gap;
  L(_('Dòng lệnh: tVideoAuto-cli --help · Nhân tải: yt-dlp, ffmpeg (tự cài khi chạy lần đầu).'), False, ClrMuted, S(18));
  L(_('Phông Chakra Petch, Exo 2 (SIL OFL) · biểu tượng Lucide (ISC) · emoji Noto (Apache 2.0).'), False, ClrMuted, S(18));
  Inc(y, S(6));
  // cao vừa nội dung, tối đa 85% vùng làm việc của màn hình – phần còn lại cuộn
  ClientHeight := Min(hd.Height + y + ft.Height, Screen.WorkAreaHeight * 85 div 100 - S(40));
end;

procedure TAboutForm.UpdClick(Sender: TObject);
begin
  // kiểm tra ở nền; kết quả (bản mới / đang dùng bản mới nhất / lỗi mạng) hiện bằng hộp thông báo của cửa sổ chính
  if Assigned(FOnUpdate) then
    FOnUpdate(Self);
end;

procedure TAboutForm.GuideClick(Sender: TObject);
begin
  if Assigned(FOnGuide) then
    FOnGuide(Self);
end;

{ trang Liên hệ & Ủng hộ chung của tinsoftware – tài khoản soạn ở Quản trị › Giới thiệu, đổi không cần phát hành lại app }
procedure TAboutForm.DonateClick(Sender: TObject);
begin
  OpenURL(IfThen(CurLang = 'en', 'https://tinsoftware.net/en/about#lien-he', 'https://tinsoftware.net/gioi-thieu#lien-he'));  {noi18n}
end;

{ hướng dẫn dòng lệnh: chép lệnh trợ giúp + mở mục Dòng lệnh trong Hướng dẫn sử dụng }
procedure TAboutForm.CliClick(Sender: TObject);
begin
  if Assigned(FOnGuide) then
    FOnGuide(TComponent(Sender));   // Tag = 18 → mục 18 Bản dòng lệnh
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

procedure TAboutForm.ProClick(Sender: TObject);
begin
  ShowProActivate(Self);
  if LblPro <> nil then
    LblPro.Caption := ProStatusText;
end;

{ Tùy chỉnh bot Telegram }

type
  TTgHelpForm = class(TFieldForm)
  public
    MHelp: TMemo;
    procedure DefClick(Sender: TObject);
  protected
    function Validate: Boolean; override;
  end;

procedure TTgHelpForm.DefClick(Sender: TObject);
begin
  MHelp.Text := DefaultHelpText;
end;

function TTgHelpForm.Validate: Boolean;
begin
  // Telegram giới hạn 4096 ký tự / tin nhắn – chừa chỗ cho ghi chú bản quyền
  Result := UTF8Length(MHelp.Text) <= 3500;
  if not Result then
    MessageDlg(Format(_('Nội dung quá dài (%d ký tự) – tối đa 3500.'), [UTF8Length(MHelp.Text)]), mtWarning, [mbOK], 0);
end;

function EditTelegramHelp(AOwner: TComponent): Boolean;
var
  f: TTgHelpForm;
  h: string;
  xMenu: TCheckBox;
  b: TTvaButton;
begin
  h := Store.Settings.TgHelp;
  if Trim(h) = '' then
    h := DefaultHelpText;
  f := TTgHelpForm.CreateDlg(AOwner, _('Tùy chỉnh bot Telegram'), 720);
  try
    f.Section(_('Nội dung hướng dẫn (/thelp)'));
    f.MHelp := f.AddMemo(_('Nội dung'), h, 11,
      _('Bot gửi nội dung này khi nhận /thelp, /start hoặc tin nhắn không có link. Ghi chú bản quyền luôn được thêm ở cuối.'));
    b := TTvaButton.Create(f);
    b.Parent := f.FBox;
    b.Kind := bkLight;
    b.Icon := 'rotate-ccw';
    b.Caption := _('Khôi phục mặc định');
    b.Height := S(32);
    b.FitWidth;
    b.Left := S(20) + f.FLabelW;
    b.Top := f.FY;
    b.OnClick := @f.DefClick;
    Inc(f.FY, S(44));
    f.Section(_('Menu lệnh'));
    xMenu := f.AddCheck(_('Tự cài menu lệnh "/" cho bot'), Store.Settings.TgMenu,
      _('Bỏ chọn nếu bạn tự cài danh sách lệnh ở @BotFather (/setcommands) – app sẽ không ghi đè mỗi lần kết nối.'));
    f.Finish;
    Result := f.ShowModal = mrOk;
    if not Result then
      Exit;
    h := Trim(f.MHelp.Text);
    if h = Trim(DefaultHelpText) then
      h := '';   // giữ mặc định → tự theo ngôn ngữ giao diện / bản cập nhật sau
    Store.Lock;
    try
      Store.Settings.TgHelp := h;
      Store.Settings.TgMenu := xMenu.Checked;
    finally
      Store.Unlock;
    end;
    Store.Save;
  finally
    f.Free;
  end;
end;

function PlainNotes(const S: string): string;
var
  sl: TStringList;
  i: Integer;
  ln: string;
begin
  sl := TStringList.Create;
  try
    sl.Text := StringReplace(S, #13, '', [rfReplaceAll]);
    for i := 0 to sl.Count - 1 do
    begin
      ln := TrimRight(sl[i]);
      while (ln <> '') and (ln[1] = '#') do
        Delete(ln, 1, 1);
      if (Copy(TrimLeft(ln), 1, 2) = '- ') or (Copy(TrimLeft(ln), 1, 2) = '* ') then
        ln := Copy(ln, 1, Length(ln) - Length(TrimLeft(ln))) + '• ' + Copy(TrimLeft(ln), 3, MaxInt);
      ln := StringReplace(StringReplace(ln, '**', '', [rfReplaceAll]), '`', '', [rfReplaceAll]);
      if Trim(ln) = '---' then
        ln := '';
      sl[i] := Trim(ln);
    end;
    // gộp nhiều dòng trống liền nhau
    for i := sl.Count - 1 downto 1 do
      if (sl[i] = '') and (sl[i - 1] = '') then
        sl.Delete(i);
    Result := Trim(sl.Text);
  finally
    sl.Free;
  end;
end;

function UpdateDialog(AOwner: TComponent; const Ver, Notes: string; CanSelf: Boolean): Integer;
var
  f: TFieldForm;
  m: TMemo;
  skip: TCheckBox;
  b: TTvaButton;
  txt: string;
begin
  f := TFieldForm.CreateDlg(AOwner, AppName, S(640));
  try
    f.Section(Format(_('Có bản mới tVideoAuto %s'), [Ver]));
    f.AddNote(Format(_('Đang dùng bản %s.'), [AppVersion]) + ' ' +
      IfThen(CanSelf, _('Cập nhật ngay: app tải bản mới, kiểm tra SHA-256 rồi tự mở lại.'),
        _('Máy này cập nhật bằng tay: mở trang tải về.')), ClrMuted);
    // ghi chú đầu khung chiếm cả bề ngang (không thụt theo cột nhãn)
    f.FLastNote.SetBounds(S(20), f.FLastNote.Top, f.ClientWidth - S(56), S(36));
    f.FY := f.FLastNote.Top + S(44);
    MkLabel(f, f.FBox, _('Có gì mới'), S(20), f.FY, S(400)).Font.Style := [fsBold];
    Inc(f.FY, S(26));
    txt := PlainNotes(Notes);
    if txt = '' then
      txt := _('(Bản phát hành này chưa có ghi chú thay đổi.)');
    m := TMemo.Create(f);
    m.Parent := f.FBox;
    m.ReadOnly := True;
    m.WordWrap := True;
    m.ScrollBars := ssAutoVertical;
    m.Text := txt;
    m.SetBounds(S(20), f.FY, f.ClientWidth - S(56), S(220));
    Inc(f.FY, S(232));
    skip := f.AddCheck(_('Bỏ qua bản này (không nhắc lại)'), False);
    skip.Left := S(20);
    f.Finish;
    b := f.OkButton as TTvaButton;
    b.Caption := IfThen(CanSelf, _('Cập nhật ngay'), _('Mở trang tải về'));
    b.Icon := IfThen(CanSelf, 'download', 'external-link');
    b.FitWidth;
    (f.FBtnCancel as TTvaButton).Caption := _('Để sau');
    (f.FBtnCancel as TTvaButton).FitWidth;
    if f.ShowModal = mrOk then
      Result := 1
    else if skip.Checked then
      Result := 2
    else
      Result := 0;
  finally
    f.Free;
  end;
end;

procedure ShowAbout(AOwner: TComponent; OnUpdate: TNotifyEvent; OnGuide: TNotifyEvent);
var
  f: TAboutForm;
begin
  f := TAboutForm.CreateDlg(AOwner);
  f.FOnUpdate := OnUpdate;
  f.FOnGuide := OnGuide;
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
  hd.SubTitle := _('Kết nối YouTube – mỗi người dùng tự tạo khóa Google riêng (miễn phí, làm 1 lần)');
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
  b.Caption := _('Nhập file JSON');
  b.SetBounds(S(16), S(10), S(190), S(36));
  b.OnClick := @ImportClick;
  FLblFile := TLabel.Create(Self);
  FLblFile.Parent := bar;
  FLblFile.ShowAccelChar := False;
  FLblFile.Font.Color := ClrMuted;
  FLblFile.Caption := _('Bước 5: chọn file client_secret_….json vừa tải về');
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
  Lbl(_('tVideoAuto tải video lên kênh YouTube của chính bạn qua YouTube Data API. Google yêu cầu mỗi ứng dụng có một khóa OAuth;') + ' ' +
    _('bạn tự tạo khóa trong tài khoản Google của mình – hạn mức tải lên là của riêng bạn, tinsoftware không nhận tài khoản hay mật khẩu nào.'),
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
  Step(5, _('Tạo khóa (OAuth client) loại Desktop app'),
    _('Clients › Create client › Application type: Desktop app › Create › bấm Download JSON. Rồi bấm "Nhập file JSON" ở dưới') + ' ' +
    _('(hoặc chép Client ID + Client secret vào Cài đặt).'), GC_CLIENTS);
  Step(6, _('Kết nối kênh YouTube'),
    _('Cài đặt › Tải lên & đăng › Kết nối tài khoản › trình duyệt mở › chọn tài khoản / kênh. Google báo "chưa xác minh" vì khóa là của chính bạn:') + ' ' +
    _('bấm Nâng cao › Đi tới tVideoAuto › chọn hết quyền › Tiếp tục.'), '');
  Step(7, _('Thêm nhiều kênh, nhiều tài khoản'),
    _('Bấm Kết nối tài khoản lần nữa cho mỗi kênh: tài khoản Google khác, hoặc kênh thương hiệu khác trong cùng tài khoản (chọn ở màn hình chọn kênh).') + ' ' +
    _('Không cần tạo khóa mới.'), '');
  Step(8, _('Chọn kênh đích cho từng video'),
    _('Mỗi kênh YouTube một quy tắc (thẻ Quy tắc › Tải lên YouTube › chọn tài khoản). Video thêm tay: chọn quy tắc cạnh ô dán link;') + ' ' +
    _('kênh theo dõi: gán quy tắc cho kênh.'), '');
  Inc(FY, S(4));
  Lbl(_('Lưu ý của YouTube'), S(20), FW - S(44), S(20), True, ClrInk);
  Inc(FY, S(24));
  Lbl(_('• Hạn mức tải lên tính theo dự án (dùng chung cho mọi kênh đã kết nối) – xem trang Quotas của YouTube Data API v3.') + LineEnding +
    _('• Dự án chưa được YouTube duyệt (audit): video tải lên bị đặt Riêng tư. Muốn đăng Công khai / tăng hạn mức: gửi đơn audit.'),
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
    od.Title := _('Chọn file client_secret_….json');
    od.Filter := _('File JSON') + ' (*.json)|*.json';
    if not od.Execute then
      Exit;
    try
      sl.LoadFromFile(od.FileName);
    except
      sl.Clear;
    end;
    if not ParseClientJson(sl.Text, id, sec) then
    begin
      MessageDlg(AppName, _('File này không có Client ID / Client secret. Hãy tải đúng file JSON của khóa loại Desktop app (bước 5).'),
        mtWarning, [mbOK], 0);
      Exit;
    end;
    FId := id;
    FSecret := sec;
    FLblFile.Font.Color := HexToColor(HexMy);
    FLblFile.Caption := _('Đã nhập khóa. Bấm Đóng rồi "Kết nối tài khoản".');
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


{ ---------- Lịch sử › Tải lên YouTube ---------- }

function PrivacyText(const P: string): string;
begin
  if P = 'public' then
    Result := _('Công khai')
  else if P = 'unlisted' then
    Result := _('Không công khai')
  else
    Result := _('Riêng tư');
end;

function RuleDestText(R: TRule): string;
var
  id: string;
  a: TUpAccount;
begin
  Result := '';
  if R.Upload and (R.UploadAccount <> '') then
    Result := 'YouTube – ' + IfThen(YtAccountTitle(R.UploadAccount) <> '', YtAccountTitle(R.UploadAccount), R.UploadAccount);
  for id in R.Dests.Split([',']) do
    if (Trim(id) <> '') and UpAccountById(Trim(id), a) then
      Result := Result + IfThen(Result <> '', ', ', '') + UpAccountLabel(a);
end;

const
  DM_CATS: array[0..16] of string = ('news', 'lifestyle', 'fun', 'music', 'shortfilms', 'sport', 'tech', 'travel', 'videogames',
    'people', 'creation', 'school', 'kids', 'animals', 'auto', 'tv', 'webcam');

type
  { kết nối tài khoản ở luồng nền: đăng nhập Drive / OneDrive / Dropbox phải chờ người dùng xong ở trình duyệt }
  TConnThread = class(TThread)
  public
    A: TUpAccount;
    User, Pass, Err: string;
    Ok, Cancel: Boolean;
    function IsCancel: Boolean;
  protected
    procedure Execute; override;
  end;

  TConnWait = class
    Th: TConnThread;
    procedure CancelClick(Sender: TObject);
  end;

function TConnThread.IsCancel: Boolean;
begin
  Result := Cancel;
end;

procedure TConnThread.Execute;
begin
  try
    Ok := UpConnect(A, User, Pass, Err, @IsCancel);
  except
    on e: Exception do
    begin
      Ok := False;
      Err := e.Message;
    end;
  end;
end;

procedure TConnWait.CancelClick(Sender: TObject);
begin
  Th.Cancel := True;
  (Sender as TControl).Enabled := False;
end;

{ chạy UpConnect ở nền, hiện cửa sổ chờ có nút Hủy; trả về kết quả + tài khoản đã điền }
function ConnectWithWait(AOwner: TComponent; var A: TUpAccount; const User, Pass: string; out Err: string): Boolean;
var
  th: TConnThread;
  cw: TConnWait;
  f: TForm;
  lb: TLabel;
  b: TTvaButton;
  msg: string;
  mf: TCustomForm;
begin
  th := TConnThread.Create(True);
  th.FreeOnTerminate := False;
  th.A := A;
  th.User := User;
  th.Pass := Pass;
  cw := TConnWait.Create;
  cw.Th := th;
  f := TForm.CreateNew(AOwner, 1);
  mf := Application.MainForm;
  try
    f.Caption := AppName;
    f.BorderStyle := bsDialog;
    f.Position := poMainFormCenter;
    f.FormStyle := fsStayOnTop;
    f.Color := clWhite;
    f.Font.Name := UIFontBody;
    f.Font.Size := FS(9);
    f.ClientWidth := S(480);
    f.ClientHeight := S(170);
    if IsCloudKind(A.Kind) then
      msg := Format(_('Trình duyệt sẽ mở trang đăng nhập %s – đăng nhập, bấm Cho phép (rclone) rồi quay lại đây.'), [UpKindName(A.Kind)]) +
        LineEnding + _('Lần đầu app tải rclone về (khoảng 25 MB).')
    else
      msg := Format(_('Đang kết nối %s…'), [UpKindName(A.Kind)]);
    lb := TLabel.Create(f);
    lb.Parent := f;
    lb.AutoSize := False;
    lb.WordWrap := True;
    lb.ShowAccelChar := False;
    lb.Caption := msg;
    lb.Font.Color := ClrText;
    lb.SetBounds(S(20), S(18), S(440), S(90));
    b := TTvaButton.Create(f);
    b.Parent := f;
    b.Kind := bkLight;
    b.Caption := _('Hủy');
    b.SetBounds(S(360), S(118), S(100), S(36));
    b.OnClick := @cw.CancelClick;
    f.Show;
    if mf <> nil then
      mf.Enabled := False;
    Screen.Cursor := crHourGlass;
    th.Start;
    while not th.Finished do
    begin
      Application.ProcessMessages;
      Sleep(30);
    end;
    th.WaitFor;
    Result := th.Ok;
    Err := th.Err;
    if Result then
      A := th.A;
  finally
    Screen.Cursor := crDefault;
    if mf <> nil then
      mf.Enabled := True;
    f.Free;
    cw.Free;
    th.Free;
  end;
end;

function AddUploadAccount(AOwner: TComponent; const Kind: string; const EditId: string): Boolean;
const
  FB_MODES: array[0..2] of string = ('auto', 'video', 'reels');
  TK_MODES: array[0..1] of string = ('inbox', 'direct');
var
  f: TFieldForm;
  e1, e2, e3, e4: TEdit;
  cCat, cMode: TTvaCombo;
  xShare: TCheckBox;
  a, old: TUpAccount;
  v1, v2, v3, v4, err, user, pass: string;
  cat, mode: Integer;
  share: Boolean;
begin
  Result := False;
  v1 := '';
  v2 := '';
  v3 := '';
  v4 := '';
  cat := 0;
  mode := 0;
  share := False;
  if IsCloudKind(Kind) then
    v1 := 'tVideoAuto'
  else if (Kind = 'ftp') or (Kind = 'sftp') then
    v4 := 'tVideoAuto';
  // Sửa: điền sẵn giá trị đã lưu (mật khẩu / mã một lần phải nhập lại), giữ ID → quy tắc đang dùng tài khoản này vẫn đúng
  if (EditId <> '') and UpAccountById(EditId, old) then
    case Kind of
      'vimeo': v1 := old.Secret;
      'dailymotion':
        begin
          v1 := Copy(old.Secret, 1, Pos(':', old.Secret) - 1);
          v2 := Copy(old.Secret, Pos(':', old.Secret) + 1, MaxInt);
          v3 := old.Server;
          cat := Max(0, IndexStr(DmCategory(old.Extra), DM_CATS));
          if DmPremium(old.Extra) then
            mode := 1;
        end;
      'peertube': v1 := old.Server;
      'telegram':
        begin
          v1 := old.Server;
          v2 := old.Secret;
        end;
      'facebook':
        begin
          v4 := old.Server;
          mode := Max(0, IndexStr(old.Extra, FB_MODES));
        end;
      'instagram': v4 := old.Title;
      'tiktok':
        begin
          v1 := Copy(old.Secret, 1, Pos('|', old.Secret + '|') - 1);
          mode := Max(0, IndexStr(old.Extra, TK_MODES));
        end;
      'gdrive', 'onedrive', 'dropbox':
        begin
          v1 := Copy(old.Extra + '|', 1, Pos('|', old.Extra + '|') - 1);
          share := EndsStr('|1', old.Extra);
        end;
      'ftp', 'sftp':
        begin
          v1 := old.Server;
          v4 := old.Extra;
        end;
    end;
  repeat
    a := Default(TUpAccount);
    a.Kind := Kind;
    a.Id := EditId;
    e1 := nil;
    e2 := nil;
    e3 := nil;
    e4 := nil;
    cCat := nil;
    cMode := nil;
    xShare := nil;
    if EditId <> '' then
      f := TFieldForm.CreateDlg(AOwner, Format(_('Sửa tài khoản %s'), [UpKindName(Kind)]), 720)
    else
      f := TFieldForm.CreateDlg(AOwner, Format(_('Thêm tài khoản %s'), [UpKindName(Kind)]), 720);
    try
      f.Section(UpKindName(Kind));
      case Kind of
        'vimeo':
          begin
            e1 := f.AddEdit(_('Token (mã truy cập)'), v1,
              _('developer.vimeo.com › Create an app › Generate an access token: chọn Authenticated (you), tích quyền Upload + Edit.'));
            e1.PasswordChar := '*';
            f.AddNote(_('Gói Vimeo miễn phí giới hạn dung lượng; chế độ Không công khai có thể cần gói trả phí.'), ClrMuted);
          end;
        'dailymotion':
          begin
            e1 := f.AddEdit(_('Khóa API (API key)'), v1,
              _('Dailymotion Studio › Organization settings › API keys › tạo Private API key, bật hết quyền Manage videos.'));
            e2 := f.AddEdit(_('Bí mật (API secret)'), v2);
            e2.PasswordChar := '*';
            e3 := f.AddEdit(_('ID kênh'), v3, _('Mã kênh Dailymotion (VD x2abcd) – thấy trong Studio hoặc link kênh.'));
            cCat := f.AddCombo(_('Danh mục'), DM_CATS, cat, _('Dailymotion bắt buộc chọn danh mục khi đăng.'));
            cMode := f.AddCombo(_('Gói tài khoản'), [_('Users & Standard Creators – 15 video / 10 giờ mỗi 24 giờ'),
              _('Premium Creators & Edge – 96 video mỗi 24 giờ')], mode,
              _('Theo giới hạn của Dailymotion: app tự đếm, đủ thì hẹn đăng lại đúng lúc được đăng tiếp (không gửi để bị từ chối).'));
            f.AddNote(_('Thử nghiệm: Dailymotion đang chuyển sang API mới – báo tinsoftware nếu đăng lỗi.'), ClrWarn);
          end;
        'peertube':
          begin
            e1 := f.AddEdit(_('Máy chủ PeerTube'), v1, _('VD https://peertube.example.org – máy chủ bạn có tài khoản.'));
            e2 := f.AddEdit(_('Tên đăng nhập'), v2);
            e3 := f.AddEdit(_('Mật khẩu'), '', _('Chỉ dùng một lần để kết nối – app không lưu mật khẩu.'));
            e3.PasswordChar := '*';
          end;
        'telegram':
          begin
            e1 := f.AddEdit(_('Kênh / nhóm'), v1, _('@tenkenh (kênh công khai) hoặc ID dạng -100… (kênh riêng tư).'));
            e2 := f.AddEdit(_('Mã bot riêng'), v2, _('Để trống = dùng bot ở Cài đặt › Telegram. Thêm bot vào kênh làm quản trị viên có quyền đăng bài.'));
            e2.PasswordChar := '*';
            f.AddNote(_('Telegram chỉ cho bot gửi file tối đa 50 MB – hợp với video ngắn hoặc chia phần.'), ClrMuted);
          end;
        'facebook':
          begin
            f.AddNote(_('Cần Meta app của riêng bạn – làm theo Hướng dẫn (F1) mục 14 › Facebook Page: tạo app, lấy mã ở Graph API Explorer.'), ClrMuted);
            e1 := f.AddEdit(_('App ID'), v1, _('developers.facebook.com › My Apps › app của bạn › App settings › Basic.'));
            e2 := f.AddEdit(_('App Secret'), '', _('Chỉ dùng một lần để đổi sang mã dài hạn – app không lưu.'));
            e2.PasswordChar := '*';
            e3 := f.AddEdit(_('Mã truy cập'), '',
              _('User access token: Graph API Explorer › chọn app › Get User Access Token với quyền pages_show_list, pages_read_engagement, pages_manage_posts.'));
            e3.PasswordChar := '*';
            e4 := f.AddEdit(_('Page'), v4, _('Tên hoặc ID Page cần đăng – để trống nếu bạn chỉ quản lý 1 Page.'));
            cMode := f.AddCombo(_('Đăng dạng'), [_('Tự động: video dọc 3–90 giây → Reels, còn lại → Video'), _('Video'), _('Reels')], mode,
              _('Reels: video dọc 9:16, 3–90 giây; Facebook giới hạn 30 Reels đăng qua API mỗi 24 giờ.'));
            f.AddNote(_('Riêng tư / Không công khai trong quy tắc → lưu bản nháp trên Page (chưa đăng).'), ClrMuted);
          end;
        'instagram':
          begin
            f.AddNote(_('Cần tài khoản Instagram Business / Creator đã nối với một Facebook Page, và Meta app của riêng bạn – Hướng dẫn (F1) mục 14 › Instagram Reels.'),
              ClrMuted);
            e1 := f.AddEdit(_('App ID'), v1, _('developers.facebook.com › My Apps › app của bạn › App settings › Basic.'));
            e2 := f.AddEdit(_('App Secret'), '', _('Chỉ dùng một lần để đổi sang mã dài hạn – app không lưu.'));
            e2.PasswordChar := '*';
            e3 := f.AddEdit(_('Mã truy cập'), '',
              _('User access token: Graph API Explorer › Get User Access Token với quyền instagram_basic, instagram_content_publish, pages_show_list, pages_read_engagement.'));
            e3.PasswordChar := '*';
            e4 := f.AddEdit(_('Tài khoản Instagram'), v4, _('@tên Instagram cần đăng – để trống nếu chỉ có 1 tài khoản nối với Page.'));
            f.AddNote(_('Đăng dạng Reels (video 3 giây – 15 phút), luôn Công khai: Instagram không có chế độ Riêng tư khi đăng qua API.'), ClrMuted);
          end;
        'tiktok':
          begin
            f.AddNote(_('Cần app TikTok for Developers của riêng bạn (sản phẩm Login Kit + Content Posting API) – Hướng dẫn (F1) mục 14 › TikTok.'),
              ClrMuted);
            e1 := f.AddEdit(_('Client key'), v1, _('developers.tiktok.com › Manage apps › app của bạn › Client key.'));
            e2 := f.AddEdit(_('Client secret'), '', _('Lưu mã hóa trên máy (dùng để làm mới phiên đăng nhập).'));
            e2.PasswordChar := '*';
            cMode := f.AddCombo(_('Cách đăng'), [_('Hộp thư TikTok (nháp) – bạn mở app TikTok để đăng'),
              _('Đăng thẳng – cần app đã được TikTok duyệt')], mode,
              _('App chưa được duyệt: Đăng thẳng chỉ đăng được ở chế độ Chỉ mình tôi.'));
            f.AddNote(Format(_('Đăng ký Redirect URI trong Login Kit: %s – bấm Kết nối → trình duyệt mở trang đăng nhập TikTok.'),
              [TIKTOK_REDIRECT]), ClrMuted);
          end;
        'gdrive', 'onedrive', 'dropbox':
          begin
            e1 := f.AddEdit(_('Thư mục lưu'), v1, Format(_('Thư mục trong %s (tự tạo). Dùng / cho nhiều cấp, VD tVideoAuto/2026.'),
              [UpKindName(Kind)]));
            xShare := f.AddCheck(_('Tạo link chia sẻ sau khi chép (ai có link đều xem được)'), share,
              _('Bỏ chọn = file chỉ mình bạn xem; Lịch sử ghi chỗ lưu thay cho link.'));
            if Kind = 'gdrive' then
              f.AddNote(_('Bấm Kết nối → trình duyệt mở trang đăng nhập Google. App chỉ được quyền với file do chính nó tạo (drive.file).'),
                ClrMuted)
            else
              f.AddNote(Format(_('Bấm Kết nối → trình duyệt mở trang đăng nhập %s, bấm Cho phép rồi quay lại app.'), [UpKindName(Kind)]),
                ClrMuted);
            f.AddNote(_('Chép bằng rclone (mã nguồn mở, tự tải về thư mục tools lần đầu). Khóa đăng nhập lưu mã hóa trên máy.'), ClrMuted);
          end;
        'ftp', 'sftp':
          begin
            e1 := f.AddEdit(_('Máy chủ'), v1, IfThen(Kind = 'ftp', _('VD ftp.example.com hoặc 192.168.1.10:21'),
              _('VD nas.local hoặc 192.168.1.10:22')));
            e2 := f.AddEdit(_('Tên đăng nhập'), v2);
            e3 := f.AddEdit(_('Mật khẩu'), '', _('Lưu mã hóa trên máy.'));
            e3.PasswordChar := '*';
            e4 := f.AddEdit(_('Thư mục lưu'), v4, _('Đường dẫn trên máy chủ (tự tạo), VD tVideoAuto hoặc /volume1/video.'));
            f.AddNote(_('Chép bằng rclone (mã nguồn mở, tự tải về thư mục tools lần đầu).'), ClrMuted);
          end;
      end;
      f.AddNote(_(RightsNote), ClrWarn);
      if f.OkButton is TTvaButton then
      begin
        TTvaButton(f.OkButton).Caption := _('Kết nối');
        TTvaButton(f.OkButton).Icon := 'link';
      end;
      f.Finish;
      if f.ShowModal <> mrOk then
        Exit;
      if e1 <> nil then v1 := Trim(e1.Text);
      if e2 <> nil then v2 := Trim(e2.Text);
      if (e3 <> nil) and (Kind = 'dailymotion') then v3 := Trim(e3.Text);
      if e4 <> nil then v4 := Trim(e4.Text);
      if cCat <> nil then cat := Max(0, cCat.ItemIndex);
      if cMode <> nil then mode := EnsureRange(cMode.ItemIndex, 0, IfThen(Kind = 'tiktok', 1, 2));
      if xShare <> nil then share := xShare.Checked;
      user := '';
      pass := '';
      case Kind of
        'vimeo': a.Secret := v1;
        'dailymotion':
          begin
            a.Secret := v1 + ':' + v2;
            a.Server := v3;
            a.Extra := DmExtra(DM_CATS[cat], mode = 1);
          end;
        'peertube':
          begin
            a.Server := v1;
            user := v2;
            pass := Trim(e3.Text);
          end;
        'telegram':
          begin
            a.Server := v1;
            a.Secret := v2;
          end;
        'facebook':
          begin
            user := v1;
            pass := Trim(e2.Text);
            a.Secret := Trim(e3.Text);
            a.Server := v4;
            a.Extra := FB_MODES[mode];
          end;
        'instagram':
          begin
            user := v1;
            pass := Trim(e2.Text);
            a.Secret := Trim(e3.Text);
            a.Server := v4;
          end;
        'tiktok':
          begin
            user := v1;
            pass := Trim(e2.Text);
            a.Extra := TK_MODES[mode];
          end;
        'gdrive', 'onedrive', 'dropbox':
          a.Extra := v1 + IfThen(share, '|1', '');
        'ftp', 'sftp':
          begin
            a.Server := v1;
            user := v2;
            pass := e3.Text;
            a.Extra := v4;
          end;
      end;
    finally
      f.Free;
    end;
    Result := ConnectWithWait(AOwner, a, user, pass, err);
    if Result then
    begin
      UpSaveAccount(a);
      MessageDlg(AppName, Format(_('Đã kết nối %s. Chọn tài khoản này trong quy tắc (Quy tắc › Sửa › Đăng lên nền tảng khác).'),
        [UpAccountLabel(a)]), mtInformation, [mbOK], 0);
    end
    else
    begin
      if err = _('Đã hủy kết nối.') then
        Exit;
      MessageDlg(AppName, err, mtWarning, [mbOK], 0);
    end;
  until Result;
end;

type
  { ô "Xóa file sau khi tải lên" đi theo quy tắc đang chọn (người dùng vẫn bỏ / chọn được) }
  TUpPick = class
    Cb: TTvaCombo;
    Chk: TCheckBox;
    Dels: array of Boolean;
    procedure RuleChange(Sender: TObject);
  end;

procedure TUpPick.RuleChange(Sender: TObject);
begin
  if (Cb.ItemIndex >= 0) and (Cb.ItemIndex <= High(Dels)) then
    Chk.Checked := Dels[Cb.ItemIndex];
end;

function PickUploadRule(AOwner: TComponent; Count, Again: Integer; var RuleName: string; out DelAfter, DupOk: Boolean): Boolean;
var
  pk: TUpPick;
  f: TFieldForm;
  names, info: TStringList;
  r: TRule;
  i, k: Integer;
  cb: TTvaCombo;
  arr: array of string;
  xDup: TCheckBox;
begin
  Result := False;
  DelAfter := False;
  DupOk := False;
  names := TStringList.Create;
  info := TStringList.Create;
  pk := TUpPick.Create;
  try
    Store.Lock;
    try
      for i := 0 to Store.Rules.Count - 1 do
      begin
        r := Store.Rule(i);
        if r.HasUpload then
        begin
          names.Add(r.Name);
          info.Add(RuleDestText(r) + ' · ' + PrivacyText(r.UploadPrivacy) +
            IfThen(YtScheduleText(r.UploadSchedule) <> '', ' → ' + YtScheduleText(r.UploadSchedule), ''));
          Insert(r.DeleteAfterUpload, pk.Dels, Length(pk.Dels));
        end;
      end;
    finally
      Store.Unlock;
    end;
    if names.Count = 0 then
    begin
      MessageDlg(AppName, _('Chưa có quy tắc nào có nơi đăng. Vào thẻ Quy tắc › Sửa › Tải lên YouTube / Đăng lên nền tảng khác.'),
        mtInformation, [mbOK], 0);
      Exit;
    end;
    k := Max(0, names.IndexOf(RuleName));
    SetLength(arr, names.Count);
    for i := 0 to names.Count - 1 do
      arr[i] := SafeSym(_(names[i])) + '  –  ' + info[i];
    f := TFieldForm.CreateDlg(AOwner, _('Tải lên / đăng video'), 760);
    try
      f.Section(Format(_('Tải lên %d video'), [Count]));
      cb := f.AddCombo(_('Theo quy tắc'), arr, k,
        _('Tiêu đề, mô tả, thẻ, chế độ hiển thị, playlist và tài khoản lấy theo quy tắc (sửa ở thẻ Quy tắc). Việc tải lên chạy ở Hàng đợi.'));
      pk.Cb := cb;
      pk.Chk := f.AddCheck(_('Xóa file trên máy sau khi tải lên thành công'), pk.Dels[k],
        _('Mặc định theo quy tắc đang chọn. Bỏ chọn để giữ file lần này. Lịch sử vẫn ghi đường dẫn cũ và link YouTube.'));
      cb.OnChange := @pk.RuleChange;
      xDup := f.AddCheck(_('Vẫn đăng dù trùng nội dung'), False,
        _('Bỏ qua kiểm tra trùng nội dung lần này (quy tắc bật "Không đăng video trùng nội dung").'));
      if Again > 0 then
        f.AddNote(Format(_('%d video đã đăng trước đó – sẽ đăng thêm lần nữa lên các nơi của quy tắc.'), [Again]), ClrWarn);
      if f.OkButton is TTvaButton then
      begin
        TTvaButton(f.OkButton).Caption := _('Tải lên');
        TTvaButton(f.OkButton).Icon := 'file-up';
      end;
      f.Finish;
      Result := f.ShowModal = mrOk;
      if Result then
      begin
        RuleName := names[Max(0, cb.ItemIndex)];
        DelAfter := pk.Chk.Checked;
        DupOk := xDup.Checked;
      end;
    finally
      f.Free;
    end;
  finally
    pk.Free;
    names.Free;
    info.Free;
  end;
end;

end.
