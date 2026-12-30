{ tVideoAuto – hộp "Tải nhiều link": dán nhiều link (hoặc cả đoạn văn – tự lọc link), mở file .txt / .csv, xem trước từng link
  (Mới · Đang trong Hàng đợi · Đã tải · Trang khác) trước khi xếp vào Hàng đợi; link trùng (cùng video – VideoKey) tự gộp.
  Chọn hồ sơ tải + quy tắc cho cả đợt. Mở khi dán từ 2 link trở lên, nút cạnh TẢI XUỐNG, kéo thả file .txt; TVA_DLG=bulk. }
unit tva_bulkdlg;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, StrUtils, Math, Forms, Controls, Graphics, StdCtrls, ExtCtrls, ComCtrls, Dialogs,
  tva_model, tva_combo, tva_field, tva_dialogs;

type
  { tình trạng một link: 0 chưa có · 1 đang trong Hàng đợi · 2 đã tải (Lịch sử) }
  TBulkStateFn = function(const Url: string): Integer of object;

{ True → Urls = các link được tích, Profile / Rule = tên hồ sơ / quy tắc đã chọn ('' = tuỳ chọn hiện tại / không quy tắc) }
function BulkDownloadDialog(AOwner: TComponent; const Text: string; StateFn: TBulkStateFn; RuleIndex: Integer;
  Urls: TStrings; out Profile, Rule: string): Boolean;

implementation

uses
  tva_ui, tva_i18n, tva_clipnote;

type
  TBulkForm = class(TFieldForm)
  public
    MLinks: TMemo;
    Lv: TListView;
    LblSum: TLabel;
    CProf, CRule: TTvaCombo;
    Timer: TTimer;
    StateFn: TBulkStateFn;
    FKeys: TStringList;      // VideoKey các link đang hiện (thứ tự dòng)
    FOff: TStringList;       // khoá người dùng bỏ tích / tích lại khác mặc định: key=1 tích, key=0 bỏ
    FBusy: Boolean;
    procedure LinksChange(Sender: TObject);
    procedure TimerTick(Sender: TObject);
    procedure Rebuild;
    procedure ItemChecked(Sender: TObject; Item: TListItem);
    procedure OpenFile(Sender: TObject);
    procedure UpdateSum;
    destructor Destroy; override;
  protected
    function Validate: Boolean; override;
  end;

destructor TBulkForm.Destroy;
begin
  FKeys.Free;
  FOff.Free;
  inherited Destroy;
end;

procedure TBulkForm.LinksChange(Sender: TObject);
begin
  Timer.Enabled := False;
  Timer.Enabled := True;
end;

procedure TBulkForm.TimerTick(Sender: TObject);
begin
  Timer.Enabled := False;
  Rebuild;
end;

procedure TBulkForm.Rebuild;
var
  links: TStringArray;
  u, k, st: string;
  seen: TStringList;
  it: TListItem;
  dup, n, i: Integer;
  on: Boolean;
begin
  links := LinksInText(MLinks.Text);
  seen := TStringList.Create;
  FBusy := True;
  Lv.Items.BeginUpdate;
  try
    seen.Sorted := True;
    Lv.Items.Clear;
    FKeys.Clear;
    dup := 0;
    for u in links do
    begin
      k := VideoKey(NormalizeVideoUrl(u));
      if seen.IndexOf(k) >= 0 then
      begin
        Inc(dup);
        Continue;
      end;
      seen.Add(k);
      n := 0;
      if Assigned(StateFn) then
        n := StateFn(u);
      case n of
        1: st := _('Đang trong Hàng đợi – bỏ qua');
        2: st := _('Đã tải (có trong Lịch sử) – tích để tải lại');
      else
        if (DetectPlatform(u) = plUnknown) and (ClipSite(u) = '') then
          st := _('Trang khác – thử bằng yt-dlp')
        else
          st := _('Mới');
      end;
      on := n = 0;
      i := FOff.IndexOfName(k);
      if i >= 0 then
        on := FOff.ValueFromIndex[i] = '1';
      it := Lv.Items.Add;
      it.Caption := '';
      it.SubItems.Add(IfThen(DetectPlatform(u) = plUnknown, ClipSite(u), PlatformNames[DetectPlatform(u)]));
      it.SubItems.Add(u);
      it.SubItems.Add(st);
      it.Checked := on;
      it.Data := Pointer(PtrInt(n + 1));   // nhớ tình trạng – bấm ô tích không phải dò lại Hàng đợi / Lịch sử
      FKeys.Add(k);
    end;
    LblSum.Tag := dup;
  finally
    Lv.Items.EndUpdate;
    FBusy := False;
    seen.Free;
  end;
  UpdateSum;
end;

procedure TBulkForm.ItemChecked(Sender: TObject; Item: TListItem);
var
  k: string;
begin
  if FBusy or (Item = nil) or (Item.Index >= FKeys.Count) then
    Exit;
  k := FKeys[Item.Index];
  FOff.Values[k] := IfThen(Item.Checked, '1', '0');
  UpdateSum;
end;

procedure TBulkForm.UpdateSum;
var
  i, n, q, h: Integer;
begin
  n := 0;
  q := 0;
  h := 0;
  for i := 0 to Lv.Items.Count - 1 do
  begin
    if Lv.Items[i].Checked then
      Inc(n);
    case PtrInt(Lv.Items[i].Data) - 1 of
      1: Inc(q);
      2: Inc(h);
    end;
  end;
  LblSum.Caption := Format(_('Sẵn sàng %d · trùng %d · đang trong Hàng đợi %d · đã tải %d'), [n, LblSum.Tag, q, h]);
  (OkButton as TTvaButton).Caption := Format(_('Tải %d video'), [n]);
  (OkButton as TTvaButton).Enabled := n > 0;
  OkButton.Parent.OnResize(OkButton.Parent);
end;

procedure TBulkForm.OpenFile(Sender: TObject);
var
  od: TOpenDialog;
  sl: TStringList;
begin
  od := TOpenDialog.Create(Self);
  sl := TStringList.Create;
  try
    od.Filter := _('Danh sách link') + ' (*.txt;*.csv)|*.txt;*.csv|' + _('Mọi file') + '|*';
    if not od.Execute then
      Exit;
    sl.LoadFromFile(od.FileName);
    if Trim(MLinks.Text) <> '' then
      MLinks.Text := MLinks.Text + LineEnding + sl.Text
    else
      MLinks.Text := sl.Text;
    Rebuild;
  finally
    sl.Free;
    od.Free;
  end;
end;

function TBulkForm.Validate: Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to Lv.Items.Count - 1 do
    if Lv.Items[i].Checked then
      Exit(True);
end;

function BulkDownloadDialog(AOwner: TComponent; const Text: string; StateFn: TBulkStateFn; RuleIndex: Integer;
  Urls: TStrings; out Profile, Rule: string): Boolean;
var
  f: TBulkForm;
  b: TTvaButton;
  i, w, sel: Integer;
  wrap: TWinControl;
  pn: array of string;
begin
  Profile := '';
  Rule := '';
  f := TBulkForm.CreateDlg(AOwner, _('Tải nhiều link'), 860);
  try
    f.FKeys := TStringList.Create;
    f.FOff := TStringList.Create;
    f.StateFn := StateFn;
    w := f.ClientWidth - S(40);
    f.Section(_('Danh sách link'));
    f.MLinks := TMemo.Create(f);
    f.MLinks.Parent := f.Box;
    f.MLinks.ScrollBars := ssAutoBoth;
    f.MLinks.WordWrap := False;
    f.MLinks.Text := Text;
    f.MLinks.SetBounds(S(20), f.CurY, w, S(116));
    f.CurY := f.CurY + S(126);
    b := TTvaButton.Create(f);
    b.Parent := f.Box;
    b.Kind := bkLight;
    b.Icon := 'folder-open';
    b.Caption := _('Mở file .txt / .csv…');
    b.Height := S(32);
    b.FitWidth;
    b.SetBounds(S(20), f.CurY, b.Width, S(32));
    b.OnClick := @f.OpenFile;
    f.LblSum := TLabel.Create(f);
    f.LblSum.Parent := f.Box;
    f.LblSum.ShowAccelChar := False;
    f.LblSum.Font.Name := UIFontHead;
    f.LblSum.Font.Style := [fsBold];
    f.LblSum.Font.Color := ClrInk;
    f.LblSum.SetBounds(b.Left + b.Width + S(16), f.CurY + S(7), w - b.Width - S(16), S(22));
    f.CurY := f.CurY + S(42);
    f.Lv := TListView.Create(f);
    f.Lv.Parent := f.Box;
    f.Lv.ViewStyle := vsReport;
    f.Lv.Checkboxes := True;
    f.Lv.ReadOnly := True;
    f.Lv.RowSelect := True;
    f.Lv.SetBounds(S(20), f.CurY, w, S(230));
    with f.Lv.Columns.Add do
    begin
      Caption := '';
      Width := S(34);
    end;
    with f.Lv.Columns.Add do
    begin
      Caption := _('Nền tảng');
      Width := S(110);
    end;
    with f.Lv.Columns.Add do
    begin
      Caption := _('Link');
      Width := w - S(34) - S(110) - S(250) - S(70);
    end;
    with f.Lv.Columns.Add do
    begin
      Caption := _('Tình trạng');
      Width := S(250);
    end;
    f.Lv.OnItemChecked := @f.ItemChecked;
    wrap := WrapBox(f.Lv);
    if wrap <> nil then
      wrap.SetBounds(S(20), f.CurY, w, S(230));
    f.CurY := f.CurY + S(240);
    f.AddNote(_('Link trùng (cùng video dù khác dạng link) tự gộp. Video đang trong Hàng đợi / đã tải mặc định bỏ qua – tích để tải lại.') + ' ' +
      _('Tải lần lượt theo Cài đặt › Tải xuống (số tải cùng lúc, mức thận trọng) để không bị nền tảng giới hạn.'), ClrMuted);
    f.Section(_('Tải về'));
    sel := 0;
    pn := nil;
    Insert(_('Tuỳ chọn tải hiện tại'), pn, 0);
    Store.Lock;
    try
      for i := 0 to Store.Profiles.Count - 1 do
      begin
        Insert(_(Store.Profile(i).Name), pn, Length(pn));
        if SameText(Store.Profile(i).Name, Store.Settings.Profile) then
          sel := i + 1;
      end;
    finally
      Store.Unlock;
    end;
    f.CProf := f.AddCombo(_('Hồ sơ tải'), pn, sel, _('Chất lượng, định dạng, ảnh bìa, phụ đề cho cả đợt.'));
    pn := nil;
    Store.Lock;
    try
      for i := 0 to Store.Rules.Count - 1 do
        Insert(_(Store.Rule(i).Name), pn, Length(pn));
    finally
      Store.Unlock;
    end;
    f.CRule := f.AddCombo(_('Quy tắc'), pn, EnsureRange(RuleIndex, -1, Length(pn) - 1),
      _('Thư mục, tên file, xử lý thêm và đăng sau khi tải.'));
    f.Finish;
    f.ClientHeight := Min(S(760), Screen.WorkAreaHeight - S(80));
    (f.OkButton as TTvaButton).Icon := 'download';
    f.Timer := TTimer.Create(f);
    f.Timer.Enabled := False;
    f.Timer.Interval := 400;
    f.Timer.OnTimer := @f.TimerTick;
    f.MLinks.OnChange := @f.LinksChange;
    f.Rebuild;
    Result := f.ShowModal = mrOk;
    if Result then
    begin
      for i := 0 to f.Lv.Items.Count - 1 do
        if f.Lv.Items[i].Checked then
          Urls.Add(f.Lv.Items[i].SubItems[1]);
      Store.Lock;
      try
        if (f.CProf.ItemIndex > 0) and (f.CProf.ItemIndex <= Store.Profiles.Count) then
          Profile := Store.Profile(f.CProf.ItemIndex - 1).Name;
        if (f.CRule.ItemIndex >= 0) and (f.CRule.ItemIndex < Store.Rules.Count) then
          Rule := Store.Rule(f.CRule.ItemIndex).Name;
      finally
        Store.Unlock;
      end;
    end;
  finally
    f.Free;
  end;
end;

end.
