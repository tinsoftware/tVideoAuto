{ tVideoAuto – hộp thoại Cắt clip nổi bật (Lịch sử › chuột phải, nút nhỏ trên thẻ live đã ghi xong; TVA_DLG=highlights):
  phân tích nền (tva_highlight.HlMeasure – độ ồn + chuyển cảnh), danh sách gợi ý có điểm & lý do, ảnh xem trước giữa đoạn,
  đổi số clip / độ dài chọn lại ngay (không đo lại), Xuất → việc Xử lý video "trim=a-b[;crop=9:16;scale=1080]" ở Hàng đợi,
  Xuất & đăng → xong thì đăng theo quy tắc chọn (TJob.UpRule). }
unit tva_hldlg;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, StdCtrls, ExtCtrls, ComCtrls, tva_field;

procedure ShowHighlights(AOwner: TComponent; const AFile, ATitle: string);

implementation

uses
  Math, StrUtils, LCLIntf, tva_ui, tva_i18n, tva_sys, tva_highlight, tva_proc, tva_jobs, tva_dialogs;

type
  THlThread = class(TThread)
  public
    FileName: string;
    Score: THlDoubles;
    Loud, Scene: THlBools;
    Err: string;
    Ok, Done: Boolean;
    function Stopping: Boolean;
  protected
    procedure Execute; override;
  end;

  THlForm = class(TForm)
  private
    FFile, FTitle, FPrev: string;
    FTh: THlThread;
    FItems: THighlights;
    FTimer: TTimer;
    LInfo: TLabel;
    SCount, SSec: TTvaSpin;
    XVert: TCheckBox;
    LV: TListView;
    Img: TImage;
    LPrev: TLabel;
    BExport, BPost: TTvaButton;
    procedure Tick(Sender: TObject);
    procedure Repick(Sender: TObject);
    procedure SelChange(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure DoExport(Sender: TObject);
    procedure DoClose(Sender: TObject);
    procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure Export(Post: Boolean);
  public
    constructor CreateHl(AOwner: TComponent; const AFile, ATitle: string);
    destructor Destroy; override;
  end;

function THlThread.Stopping: Boolean;
begin
  Result := Terminated;
end;

procedure THlThread.Execute;
begin
  Ok := HlMeasure(FileName, Score, Loud, Scene, Err, @Stopping);
  Done := True;
end;

function MkLbl(F: TForm; P: TWinControl; const Cap: string; X, Y: Integer): TLabel;
begin
  Result := TLabel.Create(F);
  Result.Parent := P;
  Result.ShowAccelChar := False;
  Result.Caption := Cap;
  Result.Font.Color := ClrText;
  Result.SetBounds(X, Y + S(5), Result.Canvas.TextWidth(Cap) + S(4), S(20));
end;

constructor THlForm.CreateHl(AOwner: TComponent; const AFile, ATitle: string);
var
  pTop, bar, side: TPanel;
  caps: array[0..3] of string;
  wids: array[0..3] of Integer = (50, 150, 70, 300);
  c: TListColumn;
  x: Integer;
  i: Integer;
begin
  inherited CreateNew(AOwner, 1);
  FFile := AFile;
  FTitle := ATitle;
  Caption := _('Cắt clip nổi bật');
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu, biMaximize];
  Position := poOwnerFormCenter;
  Font.Name := UIFontBody;
  Font.Size := FS(9);
  Color := clWhite;
  SetBounds(0, 0, Min(S(980), Screen.WorkAreaWidth - S(40)), Min(S(600), Screen.WorkAreaHeight - S(60)));
  Position := poOwnerFormCenter;
  OnClose := @FormClose;
  // đầu: tên video + trạng thái + số clip / độ dài / dọc 9:16
  pTop := TPanel.Create(Self);
  pTop.Parent := Self;
  pTop.Align := alTop;
  pTop.Height := S(96);
  pTop.BevelOuter := bvNone;
  pTop.Color := clWhite;
  with TLabel.Create(Self) do
  begin
    Parent := pTop;
    ShowAccelChar := False;
    Caption := ATitle;
    Font.Name := UIFontHead;
    Font.Style := [fsBold];
    Font.Size := FS(11);
    Font.Color := ClrInk;
    SetBounds(S(16), S(10), S(900), S(24));
  end;
  LInfo := TLabel.Create(Self);
  LInfo.Parent := pTop;
  LInfo.ShowAccelChar := False;
  LInfo.Font.Color := ClrMuted;
  LInfo.Caption := _('Đang phân tích độ ồn và chuyển cảnh… (video dài vài giờ mất 1–3 phút)');
  LInfo.SetBounds(S(16), S(34), S(900), S(20));
  x := S(16);
  Inc(x, MkLbl(Self, pTop, _('Số clip'), x, S(58)).Width + S(6));
  SCount := TTvaSpin.Create(Self);
  SCount.Parent := pTop;
  SCount.MinValue := 1;
  SCount.MaxValue := HL_MAX_COUNT;
  SCount.Value := 3;
  SCount.SetBounds(x, S(58), S(100), S(28));
  SCount.OnChange := @Repick;
  Inc(x, S(120));
  Inc(x, MkLbl(Self, pTop, _('Dài (giây)'), x, S(58)).Width + S(6));
  SSec := TTvaSpin.Create(Self);
  SSec.Parent := pTop;
  SSec.MinValue := HL_MIN_SEC;
  SSec.MaxValue := HL_MAX_SEC;
  SSec.Increment := 5;
  SSec.Value := 45;
  SSec.SetBounds(x, S(58), S(100), S(28));
  SSec.OnChange := @Repick;
  Inc(x, S(124));
  XVert := TCheckBox.Create(Self);
  XVert.Parent := pTop;
  XVert.Caption := _('Cắt dọc 9:16 (Shorts, Reels, TikTok)');
  XVert.Checked := True;
  XVert.SetBounds(x, S(60), S(320), S(24));
  XVert.OnChange := @Repick;
  // chân: Xuất / Xuất & đăng / Đóng
  bar := TPanel.Create(Self);
  bar.Parent := Self;
  bar.Align := alBottom;
  bar.Height := S(56);
  bar.BevelOuter := bvNone;
  bar.Color := ClrSoft;
  BExport := TTvaButton.Create(Self);
  BExport.Parent := bar;
  BExport.Kind := bkPrimary;
  BExport.Upper := True;
  BExport.Icon := 'scissors';
  BExport.Caption := _('Xuất');
  BExport.Hint := _('Cắt các clip đang chọn → việc Xử lý video ở Hàng đợi, lưu cạnh video gốc');
  BExport.ShowHint := True;
  BExport.SetBounds(S(16), S(10), S(130), S(36));
  BExport.OnClick := @DoExport;
  BExport.Enabled := False;
  BPost := TTvaButton.Create(Self);
  BPost.Parent := bar;
  BPost.Kind := bkLight;
  BPost.Icon := 'file-up';
  BPost.Caption := _('Xuất & đăng');
  BPost.Hint := _('Cắt xong tự đăng từng clip theo quy tắc chọn (YouTube Shorts, TikTok…)');
  BPost.ShowHint := True;
  BPost.SetBounds(S(156), S(10), S(160), S(36));
  BPost.OnClick := @DoExport;
  BPost.Tag := 1;
  BPost.Enabled := False;
  with TTvaButton.Create(Self) do
  begin
    Parent := bar;
    Kind := bkLight;
    Caption := _('Đóng');
    SetBounds(S(326), S(10), S(110), S(36));
    OnClick := @DoClose;
  end;
  // phải: ảnh giữa đoạn đang chọn
  side := TPanel.Create(Self);
  side.Parent := Self;
  side.Align := alRight;
  side.Width := S(300);
  side.BevelOuter := bvNone;
  side.Color := ClrSoft;
  Img := TImage.Create(Self);
  Img.Parent := side;
  Img.Align := alClient;
  Img.Center := True;
  Img.Proportional := True;
  Img.Stretch := True;
  Img.BorderSpacing.Around := S(12);
  LPrev := TLabel.Create(Self);
  LPrev.Parent := side;
  LPrev.Align := alBottom;
  LPrev.AutoSize := False;
  LPrev.Height := S(44);
  LPrev.WordWrap := True;
  LPrev.ShowAccelChar := False;
  LPrev.Font.Color := ClrMuted;
  LPrev.BorderSpacing.Around := S(8);
  LPrev.Caption := _('Ảnh giữa đoạn đang chọn. Chọn nhiều đoạn: Ctrl / Shift + bấm.');
  // giữa: danh sách gợi ý
  LV := TListView.Create(Self);
  LV.Parent := Self;
  LV.Align := alClient;
  LV.ViewStyle := vsReport;
  LV.ReadOnly := True;
  LV.RowSelect := True;
  LV.HideSelection := False;
  LV.MultiSelect := True;
  LV.BorderStyle := bsNone;
  LV.BorderSpacing.Around := S(12);
  caps[0] := _('Clip');
  caps[1] := _('Đoạn');
  caps[2] := _('Điểm');
  caps[3] := _('Vì sao');
  for i := 0 to 3 do
  begin
    c := LV.Columns.Add;
    c.Caption := caps[i];
    c.Width := S(wids[i]);
  end;
  LV.OnSelectItem := @SelChange;
  WrapBox(LV);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 300;
  FTimer.OnTimer := @Tick;
  FTh := THlThread.Create(True);
  FTh.FileName := AFile;
  FTh.FreeOnTerminate := False;
  FTh.Start;
end;

destructor THlForm.Destroy;
begin
  if FTh <> nil then
  begin
    FTh.Terminate;
    FTh.WaitFor;
    FreeAndNil(FTh);
  end;
  if (FPrev <> '') and FileExists(FPrev) then
    DeleteFile(FPrev);
  inherited Destroy;
end;

procedure THlForm.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  FTimer.Enabled := False;
  if FTh <> nil then
    FTh.Terminate;
end;

procedure THlForm.DoClose(Sender: TObject);
begin
  Close;
end;

procedure THlForm.Tick(Sender: TObject);
begin
  if (FTh = nil) or not FTh.Done then
    Exit;
  FTimer.Enabled := False;
  if not FTh.Ok then
  begin
    LInfo.Font.Color := ClrDanger;
    LInfo.Caption := FTh.Err;
    Exit;
  end;
  Repick(nil);
end;

procedure THlForm.Repick(Sender: TObject);
var
  i: Integer;
  it: TListItem;
begin
  if (FTh = nil) or not FTh.Done or not FTh.Ok then
    Exit;
  FItems := HlPick(FTh.Score, FTh.Loud, FTh.Scene, SCount.Value, SSec.Value);
  LV.Items.BeginUpdate;
  try
    LV.Items.Clear;
    for i := 0 to High(FItems) do
    begin
      it := LV.Items.Add;
      it.Caption := IntToStr(i + 1);
      it.SubItems.Add(HlTime(FItems[i].Start) + ' – ' + HlTime(FItems[i].Start + FItems[i].Len));
      it.SubItems.Add(IntToStr(FItems[i].Score) + '/100');
      it.SubItems.Add(HlReason(FItems[i]));
      it.Data := Pointer(PtrInt(i + 1));
    end;
  finally
    LV.Items.EndUpdate;
  end;
  LInfo.Font.Color := ClrMuted;
  LInfo.Caption := Format(_('Video dài %s · %d đoạn gợi ý (điểm so với phần còn lại của chính video). Chọn đoạn muốn giữ rồi bấm Xuất.'),
    [HlTime(Length(FTh.Score)), Length(FItems)]);
  BExport.Enabled := Length(FItems) > 0;
  BPost.Enabled := Length(FItems) > 0;
  if LV.Items.Count > 0 then
  begin
    LV.Items[0].Selected := True;
    for it in LV.Items do
      it.Selected := True;
    SelChange(LV, LV.Items[0], True);
  end;
end;

procedure THlForm.SelChange(Sender: TObject; Item: TListItem; Selected: Boolean);
var
  k: Integer;
  e: string;
begin
  if (Item = nil) or not Selected then
    Exit;
  k := PtrInt(Item.Data) - 1;
  if (k < 0) or (k > High(FItems)) then
    Exit;
  if FPrev = '' then
    FPrev := IncludeTrailingPathDelimiter(GetTempDir) + Format('tva-hl-%d.png', [GetProcessID]);
  if GrabFrame(FFile, FItems[k].Start + FItems[k].Len / 2, IfThen(XVert.Checked, 'crop=ih*9/16:ih', ''), S(280), S(400),
    FPrev, e) then
  try
    Img.Picture.LoadFromFile(FPrev);
  except
    Img.Picture.Clear;
  end;
  LPrev.Caption := Format(_('Clip %d · %s – %s · điểm %d/100'), [k + 1, HlTime(FItems[k].Start),
    HlTime(FItems[k].Start + FItems[k].Len), FItems[k].Score]);
end;

procedure THlForm.DoExport(Sender: TObject);
begin
  Export(TComponent(Sender).Tag = 1);
end;

procedure THlForm.Export(Post: Boolean);
var
  it: TListItem;
  k, n: Integer;
  spec, rule, nm: string;
  del, dup: Boolean;
  one: TStringList;
begin
  n := 0;
  for it in LV.Items do
    if it.Selected then
      Inc(n);
  if n = 0 then
    Exit;
  rule := '';
  if Post and not PickUploadRule(Self, n, 0, rule, del, dup) then
    Exit;
  one := TStringList.Create;
  try
    one.Add(FFile);
    for it in LV.Items do
      if it.Selected then
      begin
        k := PtrInt(it.Data) - 1;
        spec := 'trim=' + FloatToStr(FItems[k].Start, DefaultFormatSettings) + '-' +
          FloatToStr(FItems[k].Start + FItems[k].Len, DefaultFormatSettings);
        if XVert.Checked then
          spec := spec + ';crop=9:16;scale=1080';
        nm := ChangeFileExt(ExtractFileName(FFile), '') + Format(' - clip %d', [k + 1]);
        JobMgr.AddProcess(one, spec, '', nm, IfThen(Post, rule, ''), Format(_('%s – clip nổi bật %d'), [FTitle, k + 1]));
      end;
  finally
    one.Free;
  end;
  JobMgr.Tick;
  ModalResult := mrOk;
  Close;
end;

procedure ShowHighlights(AOwner: TComponent; const AFile, ATitle: string);
var
  f: THlForm;
begin
  if not FileExists(AFile) then
    Exit;
  f := THlForm.CreateHl(AOwner, AFile, IfThen(ATitle <> '', ATitle, ExtractFileName(AFile)));
  try
    f.ShowModal;
  finally
    f.Free;
  end;
end;

end.
