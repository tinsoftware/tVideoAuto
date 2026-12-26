{ tVideoAuto – hộp "Ảnh bìa…" (Lịch sử / Thư viện › chuột phải): tự tạo nhiều phương án ảnh bìa từ chính video
  (các khung hình đẹp nhất × bố cục, theo chủ đề / khổ / nhãn đã chọn – tva_thumb, chỉ ffmpeg, không AI) rồi bấm chọn một ảnh →
  lưu "<video>.thumb.jpg" cạnh video; khi đăng YouTube ảnh này được dùng thay ảnh bìa tự động. TVA_DLG=thumb + TVA_THUMB_FILE. }
unit tva_thumbdlg;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Forms, Controls, Graphics, StdCtrls, ExtCtrls, Dialogs,
  tva_combo, tva_field, tva_dialogs;

{ True khi đã lưu ảnh bìa cho video (hoặc bỏ ảnh đã chọn) }
function ThumbDialog(AOwner: TComponent; const Video, Title: string): Boolean;

implementation

uses
  tva_ui, tva_i18n, tva_sys, tva_brand, tva_thumb;

type
  TThumbJob = class(TThread)
  public
    Video, Text, Dir, Err: string;
    Opts: TThumbOpts;
    Files: TStringArray;
    Ok: Boolean;
  protected
    procedure Execute; override;
  end;

  TThumbForm = class(TFieldForm)
  public
    Video: string;
    EText, EBadge: TEdit;
    CTheme, CShape: TTvaCombo;
    LblState: TLabel;
    Grid: TPanel;
    Tiles: array of TPanel;
    Files: TStringArray;
    Sel: Integer;
    Job: TThumbJob;
    Timer: TTimer;
    Dir: string;
    Saved: Boolean;
    procedure MakeClick(Sender: TObject);
    procedure TileClick(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure TimerTick(Sender: TObject);
    procedure ShowTiles;
    function Validate: Boolean; override;
    destructor Destroy; override;
  end;

procedure TThumbJob.Execute;
begin
  Ok := ThumbVariants(Video, Text, Opts, Dir, 8, Files, Err);
end;

destructor TThumbForm.Destroy;
var
  f: string;
begin
  if Job <> nil then
  begin
    Job.WaitFor;
    FreeAndNil(Job);
  end;
  for f in Files do
    DeleteFile(f);
  RemoveDir(Dir);
  inherited Destroy;
end;

procedure TThumbForm.MakeClick(Sender: TObject);
var
  f: string;
begin
  if Job <> nil then
    Exit;
  for f in Files do
    DeleteFile(f);
  Files := nil;
  Sel := -1;
  ShowTiles;
  Job := TThumbJob.Create(True);
  Job.FreeOnTerminate := False;
  Job.Video := Video;
  Job.Text := Trim(EText.Text);
  Job.Opts := ThumbOptsDefault;
  Job.Opts.Theme := CTheme.ItemIndex;
  Job.Opts.Shape := CShape.ItemIndex;
  Job.Opts.Badge := Trim(EBadge.Text);
  Job.Dir := Dir + IntToStr(Random(MaxInt)) + PathDelim;   // thư mục mới mỗi lần – ảnh cũ đang hiện không bị ghi đè
  Job.Start;
  LblState.Caption := _('Đang chọn khung hình đẹp nhất và dựng các phương án… (video dài mất khoảng nửa phút)');
  LblState.Font.Color := ClrMuted;
  Timer.Enabled := True;
end;

procedure TThumbForm.TimerTick(Sender: TObject);
begin
  if (Job = nil) or not Job.Finished then
    Exit;
  Timer.Enabled := False;
  Files := Job.Files;
  if Job.Ok then
  begin
    LblState.Caption := Format(_('%d phương án – bấm chọn một ảnh rồi bấm Lưu ảnh bìa.'), [Length(Files)]);
    LblState.Font.Color := ClrText;
  end
  else
  begin
    LblState.Caption := _('Không tạo được ảnh bìa: ') + Job.Err;
    LblState.Font.Color := ClrDanger;
  end;
  FreeAndNil(Job);
  Sel := IfThen(Length(Files) > 0, 0, -1);
  ShowTiles;
end;

procedure TThumbForm.ShowTiles;
var
  i, cols, tw, th, x, y: Integer;
  img: TImage;
  p: TPanel;
  tall: Boolean;
begin
  for i := 0 to High(Tiles) do
    Tiles[i].Free;
  Tiles := nil;
  tall := CShape.ItemIndex = THUMB_SHAPE_TALL;
  cols := IfThen(tall, 4, 3);
  tw := (Grid.Width - (cols - 1) * S(12)) div cols;
  th := IfThen(tall, tw * 16 div 9, IfThen(CShape.ItemIndex = THUMB_SHAPE_SQUARE, tw, tw * 9 div 16));
  // khổ tự động: theo ảnh đầu tiên (dọc / ngang)
  SetLength(Tiles, Length(Files));
  for i := 0 to High(Files) do
  begin
    p := TPanel.Create(Self);
    p.Parent := Grid;
    p.BevelOuter := bvNone;
    p.Color := IfThen(i = Sel, ClrPrimary, ClrLine);
    p.Tag := i;
    p.Cursor := crHandPoint;
    p.OnClick := @TileClick;
    img := TImage.Create(p);
    img.Parent := p;
    img.Align := alClient;
    img.BorderSpacing.Around := IfThen(i = Sel, S(4), S(1));
    img.Stretch := True;
    img.Proportional := True;
    img.Center := True;
    img.Tag := i;
    img.Cursor := crHandPoint;
    img.OnClick := @TileClick;
    try
      img.Picture.LoadFromFile(Files[i]);
      if (i = 0) and (CShape.ItemIndex = THUMB_SHAPE_AUTO) and (img.Picture.Height > img.Picture.Width) then
      begin
        tall := True;
        cols := 4;
        tw := (Grid.Width - (cols - 1) * S(12)) div cols;
        th := tw * 16 div 9;
      end;
    except
    end;
    x := (i mod cols) * (tw + S(12));
    y := (i div cols) * (th + S(12));
    p.SetBounds(x, y, tw, th);
    Tiles[i] := p;
  end;
  Grid.Height := Max(S(60), ((Length(Files) + cols - 1) div cols) * (th + S(12)));
end;

procedure TThumbForm.TileClick(Sender: TObject);
begin
  Sel := TComponent(Sender).Tag;
  ShowTiles;
end;

procedure TThumbForm.ClearClick(Sender: TObject);
begin
  if FileExists(ThumbSidecar(Video)) and DeleteFile(ThumbSidecar(Video)) then
  begin
    Saved := True;
    LblState.Caption := _('Đã bỏ ảnh bìa đã chọn – khi đăng sẽ dùng ảnh bìa tự động của quy tắc (nếu bật).');
    LblState.Font.Color := ClrText;
  end;
end;

function TThumbForm.Validate: Boolean;
var
  ms: TMemoryStream;
begin
  Result := False;
  if (Sel < 0) or (Sel > High(Files)) then
  begin
    MessageDlg(AppName, _('Chưa có ảnh nào được chọn – bấm Tạo phương án rồi chọn một ảnh.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  ms := TMemoryStream.Create;
  try
    try
      ms.LoadFromFile(Files[Sel]);
      ms.SaveToFile(ThumbSidecar(Video));
    except
      on E: Exception do
      begin
        MessageDlg(AppName, _('Không lưu được ảnh bìa: ') + E.Message, mtError, [mbOK], 0);
        Exit;
      end;
    end;
  finally
    ms.Free;
  end;
  Saved := True;
  Result := True;
end;

function ThumbDialog(AOwner: TComponent; const Video, Title: string): Boolean;
var
  f: TThumbForm;
  b: TTvaButton;
  w, i: Integer;
  th: array of string;
begin
  f := TThumbForm.CreateDlg(AOwner, _('Ảnh bìa') + ' – ' + ExtractFileName(Video), 900);
  try
    f.Video := Video;
    f.Sel := -1;
    f.Dir := IncludeTrailingPathDelimiter(DataDir + 'thumb-variants');
    w := f.ClientWidth - S(40);
    f.Section(_('Chữ, chủ đề, khổ'));
    f.EText := f.AddEdit(_('Chữ trên ảnh'), Title, _('Viết *chữ* để tô màu nhấn. Trống = không chữ. Cỡ chữ tự co cho vừa (≤ 3 dòng).'));
    SetLength(th, THUMB_THEMES);
    for i := 0 to THUMB_THEMES - 1 do
      th[i] := ThumbThemeName(i);
    f.CTheme := f.AddCombo(_('Chủ đề'), th, 0);
    f.CShape := f.AddCombo(_('Khổ ảnh'), [ThumbShapeName(0), ThumbShapeName(1), ThumbShapeName(2), ThumbShapeName(3)], 0,
      _('Tự động: Short (video dọc / vuông ≤ 3 phút) → ảnh dọc 9:16, video dài → ảnh ngang 16:9.'));
    f.EBadge := f.AddEdit(_('Nhãn góc'), '', _('VD LIVE, MỚI, PHẦN 2 – trống = không nhãn.'));
    b := TTvaButton.Create(f);
    b.Parent := f.Box;
    b.Kind := bkPrimary;
    b.Icon := 'wand-sparkles';
    b.Caption := _('Tạo phương án');
    b.Height := S(34);
    b.FitWidth;
    b.SetBounds(S(20), f.CurY, b.Width, S(34));
    b.OnClick := @f.MakeClick;
    if FileExists(ThumbSidecar(Video)) then
      with TTvaButton.Create(f) do
      begin
        Parent := f.Box;
        Kind := bkLight;
        Icon := 'trash-2';
        Caption := _('Bỏ ảnh bìa đã chọn');
        Height := S(34);
        FitWidth;
        SetBounds(b.Left + b.Width + S(8), f.CurY, Width, S(34));
        OnClick := @f.ClearClick;
      end;
    f.CurY := f.CurY + S(44);
    f.LblState := TLabel.Create(f);
    f.LblState.Parent := f.Box;
    f.LblState.ShowAccelChar := False;
    f.LblState.WordWrap := True;
    f.LblState.AutoSize := False;
    f.LblState.SetBounds(S(20), f.CurY, w, S(40));
    f.CurY := f.CurY + S(44);
    f.Section(_('Phương án'));
    f.Grid := TPanel.Create(f);
    f.Grid.Parent := f.Box;
    f.Grid.BevelOuter := bvNone;
    f.Grid.Color := clWhite;
    f.Grid.SetBounds(S(20), f.CurY, w, S(60));
    f.CurY := f.CurY + S(560);
    f.AddNote(_('Ảnh lưu thành “<tên video>.thumb.jpg” cạnh video (đi theo khi đổi tên / chuyển thư mục).') + ' ' +
      _('Khi đăng YouTube app dùng ảnh này thay ảnh bìa tự động; kênh phải đã xác minh số điện thoại.'), ClrMuted);
    f.Finish;
    f.ClientHeight := Min(S(860), Screen.WorkAreaHeight - S(80));
    (f.OkButton as TTvaButton).Caption := _('Lưu ảnh bìa');
    (f.OkButton as TTvaButton).Icon := 'image';
    (f.OkButton as TTvaButton).FitWidth;
    f.OkButton.Parent.Width := f.OkButton.Parent.Width + 1;   // xếp lại chân hộp theo bề rộng nút mới (OnResize)
    f.Timer := TTimer.Create(f);
    f.Timer.Enabled := False;
    f.Timer.Interval := 300;
    f.Timer.OnTimer := @f.TimerTick;
    f.MakeClick(nil);   // tạo ngay khi mở
    Result := (f.ShowModal = mrOk) or f.Saved;
  finally
    f.Free;
  end;
end;

end.
