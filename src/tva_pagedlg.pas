{ tVideoAuto – hộp "Tìm video trong mã nguồn trang": người dùng dán mã nguồn / outerHTML hoặc mở file .html đã lưu
  (kéo thả được) → danh sách video (tva_pagesrc) có ô tích → đưa các video đã chọn vào hàng đợi.
  Không giữ mã nguồn trong ô chữ (trang Facebook vài MB – ô chữ rất chậm), chỉ báo dung lượng đã nhận. }
unit tva_pagedlg;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, StrUtils, Math, Forms, Controls, Graphics, StdCtrls, ExtCtrls, ComCtrls, Dialogs, Clipbrd,
  tva_field, tva_pagesrc;

type
  TPickedVideo = record
    Url, Title: string;
  end;
  TPickedVideos = array of TPickedVideo;

{ Initial: mã nguồn có sẵn (VD vừa dán) – '' = hộp trống chờ dán / mở file }
{ FromBrowser: mã nguồn lấy từ Trình duyệt trong app (đã có cookie) → hướng dẫn ngắn, bật sẵn chất lượng cao nhất }
function ShowPageSource(AOwner: TComponent; const Initial: string; out Picked: TPickedVideos;
  FromBrowser: Boolean = False): Boolean;
function ReadTextFile(const FN: string): string;

implementation

uses
  tva_ui, tva_i18n, tva_brand, tva_sys;

type
  TPageSrcForm = class(TForm)
  private
    FSrc: string;
    FFound: TFoundVideos;
    FInfo: TLabel;
    FList: TListView;
    FBest: TCheckBox;
    FBtnGo, FBtnCancel, FBtnPaste, FBtnOpen, FBtnAll: TTvaButton;
    FBar, FTop: TPanel;
    procedure SetSource(const T: string);
    procedure Fill;
    procedure PasteClick(Sender: TObject);
    procedure OpenClick(Sender: TObject);
    procedure AllClick(Sender: TObject);
    procedure BestChange(Sender: TObject);
    procedure GoClick(Sender: TObject);
    procedure CancelClick(Sender: TObject);
    procedure BarResize(Sender: TObject);
    procedure TopResize(Sender: TObject);
    procedure DropFiles(Sender: TObject; const FileNames: array of string);
    procedure ItemChecked(Sender: TObject; Item: TListItem);
  public
    constructor CreateDlg(AOwner: TComponent);
    function Picked: TPickedVideos;
  end;

function ReadTextFile(const FN: string): string;
var
  ss: TStringStream;
begin
  ss := TStringStream.Create('');
  try
    ss.LoadFromFile(FN);
    Result := ss.DataString;
  finally
    ss.Free;
  end;
end;

function Btn(F: TPageSrcForm; P: TWinControl; const Cap, Ic: string; K: TBtnKind; Ev: TNotifyEvent): TTvaButton;
begin
  Result := TTvaButton.Create(F);
  Result.Parent := P;
  Result.Kind := K;
  Result.Caption := Cap;
  Result.Icon := Ic;
  Result.OnClick := Ev;
  Result.FitWidth;
  Result.Height := S(36);
end;

constructor TPageSrcForm.CreateDlg(AOwner: TComponent);
var
  l: TLabel;
  c: TListColumn;
  i: Integer;
  cols: array of string;
const
  Ws: array[0..3] of Integer = (150, 330, 90, 200);
begin
  cols := [_('Loại'), _('Video'), _('Thời lượng'), _('Tải bằng')];
  inherited CreateNew(AOwner, 1);
  Caption := _('Tìm video trong mã nguồn trang');
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu, biMaximize];
  Position := poOwnerFormCenter;
  Font.Name := UIFontBody;
  Font.Size := FS(9);
  Color := clWhite;
  ClientWidth := S(860);
  ClientHeight := S(600);
  AllowDropFiles := True;
  OnDropFiles := @DropFiles;
  // hướng dẫn + nút lấy mã nguồn
  FTop := TPanel.Create(Self);
  FTop.Parent := Self;
  FTop.Align := alTop;
  FTop.Height := S(150);
  FTop.BevelOuter := bvNone;
  FTop.Color := clWhite;
  FTop.OnResize := @TopResize;
  l := TLabel.Create(Self);
  l.Parent := FTop;
  l.Name := 'LHelp';
  l.AutoSize := False;
  l.WordWrap := True;
  l.ShowAccelChar := False;
  l.Font.Color := ClrText;
  l.Caption := _('Dùng cho video app không tự tải được bằng link: video trong bình luận Facebook, story, bài trong nhóm…') +
    LineEnding + _('1. Mở trang bằng trình duyệt đã đăng nhập, bấm mở hết bình luận cần lấy.') + LineEnding +
    _('2. Bấm Ctrl+S › lưu "Trang web, hoàn chỉnh" rồi kéo file .html vào đây – hoặc F12 › chuột phải thẻ <html> › Copy › Copy outerHTML rồi bấm Dán.') +
    LineEnding + _('Link file trong story / bình luận hết hạn sau vài giờ – tải ngay sau khi lấy mã nguồn.');
  FBtnPaste := Btn(Self, FTop, _('Dán mã nguồn'), 'clipboard-paste', bkPrimary, @PasteClick);
  FBtnOpen := Btn(Self, FTop, _('Mở file .html…'), 'folder-open', bkLight, @OpenClick);
  FInfo := TLabel.Create(Self);
  FInfo.Parent := FTop;
  FInfo.ShowAccelChar := False;
  FInfo.Font.Color := ClrMuted;
  FInfo.Caption := _('Chưa có mã nguồn.');
  // thanh dưới
  FBar := TPanel.Create(Self);
  FBar.Parent := Self;
  FBar.Align := alBottom;
  FBar.Height := S(96);
  FBar.BevelOuter := bvNone;
  FBar.Color := ClrSoft;
  FBar.OnResize := @BarResize;
  FBest := TCheckBox.Create(Self);
  FBest.Parent := FBar;
  FBest.Caption := _('Chất lượng cao nhất: tải qua mã video bằng yt-dlp (cần cookie Facebook – Cài đặt › Đăng nhập & cookies)');
  FBest.OnChange := @BestChange;
  FBtnAll := Btn(Self, FBar, _('Chọn / bỏ chọn hết'), 'check', bkLight, @AllClick);
  FBtnGo := Btn(Self, FBar, _('Tải video đã chọn'), 'download', bkPrimary, @GoClick);
  FBtnGo.Upper := True;
  FBtnGo.FitWidth;
  FBtnCancel := Btn(Self, FBar, _('Hủy'), '', bkLight, @CancelClick);
  // danh sách
  FList := TListView.Create(Self);
  FList.Parent := Self;
  FList.Align := alClient;
  FList.BorderSpacing.Around := S(12);
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.Checkboxes := True;
  FList.BorderStyle := bsNone;
  FList.OnItemChecked := @ItemChecked;
  for i := 0 to High(Cols) do
  begin
    c := FList.Columns.Add;
    c.Caption := cols[i];
    c.Width := S(Ws[i]);
  end;
  WrapBox(FList);
  TopResize(FTop);
  BarResize(FBar);
end;

procedure TPageSrcForm.TopResize(Sender: TObject);
var
  l: TLabel;
begin
  l := TLabel(FindComponent('LHelp'));
  l.SetBounds(S(16), S(10), FTop.ClientWidth - S(32), S(90));
  FBtnPaste.SetBounds(S(16), S(104), FBtnPaste.Width, S(36));
  FBtnOpen.SetBounds(FBtnPaste.Left + FBtnPaste.Width + S(8), S(104), FBtnOpen.Width, S(36));
  FInfo.SetBounds(FBtnOpen.Left + FBtnOpen.Width + S(14), S(113), Max(S(100), FTop.ClientWidth - FBtnOpen.Left -
    FBtnOpen.Width - S(30)), S(20));
end;

procedure TPageSrcForm.BarResize(Sender: TObject);
begin
  FBest.SetBounds(S(16), S(10), FBar.ClientWidth - S(32), S(24));
  FBtnAll.SetBounds(S(16), S(46), FBtnAll.Width, S(36));
  FBtnCancel.SetBounds(FBar.ClientWidth - S(16) - Max(S(90), FBtnCancel.Width), S(46), Max(S(90), FBtnCancel.Width), S(36));
  FBtnGo.SetBounds(FBtnCancel.Left - S(8) - FBtnGo.Width, S(46), FBtnGo.Width, S(36));
end;

procedure TPageSrcForm.SetSource(const T: string);
begin
  FSrc := T;
  Screen.Cursor := crHourGlass;
  try
    FFound := FindVideos(FSrc);
  finally
    Screen.Cursor := crDefault;
  end;
  if FSrc = '' then
    FInfo.Caption := _('Chưa có mã nguồn.')
  else if Length(FFound) = 0 then
    FInfo.Caption := Format(_('Đã nhận %s mã nguồn – không thấy video. Hãy mở hết bình luận / phát video rồi lấy lại.'),
      [HumanBytes(Length(FSrc))])
  else
    FInfo.Caption := Format(_('Đã nhận %s mã nguồn – tìm thấy %d video.'), [HumanBytes(Length(FSrc)), Length(FFound)]);
  FInfo.Font.Color := IfThen(Length(FFound) > 0, ClrOk, ClrMuted);
  Fill;
end;

procedure TPageSrcForm.Fill;
var
  i: Integer;
  it: TListItem;
  v: TFoundVideo;
  u: string;
begin
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for i := 0 to High(FFound) do
    begin
      v := FFound[i];
      it := FList.Items.Add;
      if v.Story then
        it.Caption := _('Story')
      else if v.Id <> '' then
        it.Caption := _('Video Facebook')
      else
        it.Caption := _('Link file');
      it.SubItems.Add(IfThen(v.Title <> '', v.Title, IfThen(v.Id <> '', _('Mã video ') + v.Id, ExtractFileName(
        Copy(v.Sd, 1, Pos('?', v.Sd + '?') - 1)))));
      it.SubItems.Add(IfThen(v.DurSec > 0, HumanDuration(v.DurSec), '–'));
      u := FoundUrl(v, FBest.Checked);
      if StartsText('https://www.facebook.com/watch', u) then
        it.SubItems.Add(_('yt-dlp (mã video)'))
      else if (v.Hd <> '') and (u = v.Hd) then
        it.SubItems.Add(_('Link file HD'))
      else
        it.SubItems.Add(_('Link file'));
      it.Checked := True;
    end;
  finally
    FList.Items.EndUpdate;
  end;
  ItemChecked(nil, nil);
end;

procedure TPageSrcForm.ItemChecked(Sender: TObject; Item: TListItem);
var
  i, n: Integer;
begin
  n := 0;
  for i := 0 to FList.Items.Count - 1 do
    if FList.Items[i].Checked then
      Inc(n);
  FBtnGo.Caption := Format(_('Tải %d video'), [n]);
  FBtnGo.FitWidth;
  FBtnGo.Enabled := n > 0;
  BarResize(FBar);
end;

procedure TPageSrcForm.PasteClick(Sender: TObject);
var
  t: string;
begin
  t := Clipboard.AsText;
  if Trim(t) = '' then
  begin
    MessageDlg(AppName, _('Bộ nhớ tạm trống – hãy sao chép mã nguồn trang (outerHTML) trước.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  SetSource(t);
end;

procedure TPageSrcForm.OpenClick(Sender: TObject);
var
  od: TOpenDialog;
begin
  od := TOpenDialog.Create(Self);
  try
    od.Filter := _('Trang web') + ' (*.html;*.htm;*.txt)|*.html;*.htm;*.txt|' + _('Tất cả') + '|*.*';
    if od.Execute then
      SetSource(ReadTextFile(od.FileName));
  finally
    od.Free;
  end;
end;

procedure TPageSrcForm.DropFiles(Sender: TObject; const FileNames: array of string);
begin
  if Length(FileNames) > 0 then
    SetSource(ReadTextFile(FileNames[0]));
end;

procedure TPageSrcForm.AllClick(Sender: TObject);
var
  i: Integer;
  anyOff: Boolean;
begin
  anyOff := False;
  for i := 0 to FList.Items.Count - 1 do
    if not FList.Items[i].Checked then
      anyOff := True;
  for i := 0 to FList.Items.Count - 1 do
    FList.Items[i].Checked := anyOff;
  ItemChecked(nil, nil);
end;

procedure TPageSrcForm.BestChange(Sender: TObject);
var
  keep: array of Boolean;
  i: Integer;
begin
  SetLength(keep, FList.Items.Count);
  for i := 0 to FList.Items.Count - 1 do
    keep[i] := FList.Items[i].Checked;
  Fill;
  for i := 0 to Min(High(keep), FList.Items.Count - 1) do
    FList.Items[i].Checked := keep[i];
  ItemChecked(nil, nil);
end;

procedure TPageSrcForm.GoClick(Sender: TObject);
begin
  ModalResult := mrOk;
end;

procedure TPageSrcForm.CancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

function TPageSrcForm.Picked: TPickedVideos;
var
  i, n: Integer;
begin
  Result := nil;
  for i := 0 to Min(High(FFound), FList.Items.Count - 1) do
    if FList.Items[i].Checked then
    begin
      n := Length(Result);
      SetLength(Result, n + 1);
      Result[n].Url := FoundUrl(FFound[i], FBest.Checked);
      Result[n].Title := FFound[i].Title;
    end;
end;

function ShowPageSource(AOwner: TComponent; const Initial: string; out Picked: TPickedVideos;
  FromBrowser: Boolean): Boolean;
var
  f: TPageSrcForm;
begin
  Picked := nil;
  f := TPageSrcForm.CreateDlg(AOwner);
  try
    if FromBrowser then
    begin
      TLabel(f.FindComponent('LHelp')).Caption := _('Video tìm thấy trên trang đang mở trong Trình duyệt của app (gồm cả video trong bình luận đã mở).') +
        LineEnding + _('Chưa thấy video cần lấy? Mở thêm bình luận / bấm phát video trong trình duyệt rồi bấm Tìm video trên trang lần nữa.') +
        LineEnding + _('Tải qua mã video dùng cookie của Trình duyệt trong app.');
      f.FBest.Checked := True;
    end;
    if Initial <> '' then
      f.SetSource(Initial);
    Result := (f.ShowModal = mrOk);
    if Result then
      Picked := f.Picked;
    Result := Result and (Length(Picked) > 0);
  finally
    f.Free;
  end;
end;

end.
