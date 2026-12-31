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
{ Lịch sử › Ảnh bìa đã đăng: xem ảnh cỡ lớn + Lưu ảnh… (chép ra nơi người dùng chọn) / Mở ảnh (ứng dụng xem ảnh mặc định) }
procedure CoverViewDialog(AOwner: TComponent; const Cover, Title: string);

implementation

uses
  LCLIntf, FileUtil, tva_ui, tva_i18n, tva_sys, tva_brand, tva_thumb, tva_thumbmock, tva_ffmpeg, tva_proc;

type
  TThumbJob = class(TThread)
  public
    Video, Text, Dir, Err: string;
    Opts: TThumbOpts;
    Files: TStringArray;
    Ok: Boolean;
    Abandoned: Boolean;   // hộp đã đóng khi đang chạy: luồng tự dọn ảnh + thư mục rồi tự giải phóng
  protected
    procedure Execute; override;
  end;

  { khung hình thật cho dải xem trước (ffmpeg ở nền – không đơ khi mở hộp) + khổ tự động của video }
  TMockFrameJob = class(TThread)
  public
    Video, Dst: string;
    Shape: Integer;
    Ok, Abandoned: Boolean;
  protected
    procedure Execute; override;
  end;

  TCoverForm = class(TFieldForm)
  public
    Cover, Title: string;
    procedure OpenClick(Sender: TObject);
    function Validate: Boolean; override;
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
    Marks: array of Integer;   // ảnh đánh dấu cho Test & Compare (Ctrl + bấm, tối đa 3)
    Job: TThumbJob;
    Timer: TTimer;
    Dir, CurDir: string;   // CurDir = thư mục của các ảnh đang hiện
    Saved: Boolean;
    { dải xem trước 4 bố cục (khung hình thật, đổi ngay theo chủ đề / khổ / chữ / nhãn) }
    Mocks: array[0..THUMB_LAYOUTS - 1] of TThumbMock;
    MockJob: TMockFrameJob;
    MockTimer: TTimer;
    AutoShape: Integer;
    procedure MockChange(Sender: TObject);
    procedure MockTick(Sender: TObject);
    procedure DropFiles;
    procedure MakeClick(Sender: TObject);
    procedure TileClick(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure AbClick(Sender: TObject);
    function Marked(I: Integer): Integer;
    procedure Restyle;
    procedure TimerTick(Sender: TObject);
    procedure ShowTiles;
    function Validate: Boolean; override;
    destructor Destroy; override;
  end;

{ xoá mọi file trong thư mục phương án (cả ảnh ffmpeg dựng dở) rồi xoá thư mục }
procedure WipeDir(const D: string);
var
  sr: TSearchRec;
begin
  if (D = '') or not DirectoryExists(D) then
    Exit;
  if FindFirst(IncludeTrailingPathDelimiter(D) + '*', faAnyFile, sr) = 0 then
  try
    repeat
      if (sr.Attr and faDirectory) = 0 then
        DeleteFile(IncludeTrailingPathDelimiter(D) + sr.Name);
    until FindNext(sr) <> 0;
  finally
    FindClose(sr);
  end;
  RemoveDir(D);
end;

procedure TThumbJob.Execute;
begin
  Ok := ThumbVariants(Video, Text, Opts, Dir, 8, Files, Err);
  if Abandoned then
    WipeDir(Dir);
end;

procedure TThumbForm.DropFiles;
begin
  WipeDir(CurDir);
  CurDir := '';
  Files := nil;
end;

procedure TMockFrameJob.Execute;
var
  d: Double;
  e: string;
begin
  try
    Shape := ThumbResolveShape(Video, 0);
    d := FFDuration(Video);
    Ok := GrabFrame(Video, IfThen(d > 0, d * 0.3, 0), '', 640, 640, Dst, e) and FileExists(Dst);
  except
    Ok := False;
  end;
  if Abandoned then
    DeleteFile(Dst);
end;

procedure TThumbForm.MockChange(Sender: TObject);
var
  i, sh: Integer;
begin
  sh := CShape.ItemIndex;
  if (sh = 0) and (AutoShape > 0) then
    sh := AutoShape;   // Tự động: khổ thật của video (Short dọc → dọc)
  for i := 0 to High(Mocks) do
    if Mocks[i] <> nil then
      Mocks[i].SetOpts(CTheme.ItemIndex, i, sh, EText.Text, EBadge.Text);
end;

procedure TThumbForm.MockTick(Sender: TObject);
var
  i: Integer;
begin
  if (MockJob = nil) or not MockJob.Finished then
    Exit;
  MockTimer.Enabled := False;
  if MockJob.Ok then
  begin
    AutoShape := MockJob.Shape;
    for i := 0 to High(Mocks) do
      Mocks[i].SetFrameFile(MockJob.Dst);
  end;
  DeleteFile(MockJob.Dst);
  FreeAndNil(MockJob);
  MockChange(nil);
end;

destructor TThumbForm.Destroy;
begin
  if MockJob <> nil then
  begin
    MockJob.Abandoned := True;
    if MockJob.Finished then
    begin
      DeleteFile(MockJob.Dst);
      FreeAndNil(MockJob);
    end
    else
    begin
      MockJob.FreeOnTerminate := True;
      MockJob := nil;
    end;
  end;
  if Job <> nil then
  begin
    if Job.Finished then
    begin
      WipeDir(Job.Dir);
      FreeAndNil(Job);
    end
    else
    begin
      // không chờ (phân tích video dài mất cả phút – không đơ cửa sổ): luồng tự dọn và tự giải phóng khi xong
      Job.Abandoned := True;
      Job.FreeOnTerminate := True;
      Job := nil;
    end;
  end;
  DropFiles;
  RemoveDir(Dir);
  inherited Destroy;
end;

procedure TThumbForm.MakeClick(Sender: TObject);
begin
  if Job <> nil then
    Exit;
  DropFiles;
  Sel := -1;
  Marks := nil;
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
  CurDir := Job.Dir;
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
  // khổ ô theo ảnh đã dựng (không theo ô Khổ ảnh – có thể đã đổi mà chưa bấm Tạo phương án)
  tall := False;
  cols := 3;
  tw := (Grid.Width - (cols - 1) * S(12)) div cols;
  th := tw * 9 div 16;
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
      if (i = 0) and (img.Picture.Height > img.Picture.Width) then
      begin
        tall := True;
        cols := 4;
        tw := (Grid.Width - (cols - 1) * S(12)) div cols;
        th := tw * 16 div 9;
      end
      else if (i = 0) and (img.Picture.Height = img.Picture.Width) then
        th := tw;
    except
    end;
    x := (i mod cols) * (tw + S(12));
    y := (i div cols) * (th + S(12));
    p.SetBounds(x, y, tw, th);
    Tiles[i] := p;
  end;
  Grid.Height := Max(S(60), ((Length(Files) + cols - 1) div cols) * (th + S(12)));
end;

function TThumbForm.Marked(I: Integer): Integer;
var
  k: Integer;
begin
  for k := 0 to High(Marks) do
    if Marks[k] = I then
      Exit(k);
  Result := -1;
end;

{ viền: xanh dương = ảnh bìa đang chọn · xanh lá dày = đánh dấu cho Test & Compare }
procedure TThumbForm.Restyle;
var
  i: Integer;
begin
  for i := 0 to High(Tiles) do
  begin
    if Marked(i) >= 0 then
      Tiles[i].Color := HexToColor(HexMy)
    else if i = Sel then
      Tiles[i].Color := ClrPrimary
    else
      Tiles[i].Color := ClrLine;
    if Tiles[i].ControlCount > 0 then
      Tiles[i].Controls[0].BorderSpacing.Around := IfThen((i = Sel) or (Marked(i) >= 0), S(4), S(1));
  end;
  if Length(Marks) > 0 then
  begin
    LblState.Caption := Format(_('Đã đánh dấu %d / 3 ảnh cho Test & Compare (Ctrl + bấm để đánh dấu / bỏ).'), [Length(Marks)]);
    LblState.Font.Color := HexToColor(HexMy);
  end;
end;

procedure TThumbForm.TileClick(Sender: TObject);
var
  i, k: Integer;
begin
  // chỉ đổi viền – KHÔNG dựng lại ô (ô đang xử lý cú bấm sẽ bị giải phóng giữa chừng)
  i := TComponent(Sender).Tag;
  if ssCtrl in GetKeyShiftState then
  begin
    k := Marked(i);
    if k >= 0 then
      Delete(Marks, k, 1)
    else if Length(Marks) < 3 then
      Insert(i, Marks, Length(Marks));
  end
  else
    Sel := i;
  Restyle;
end;

{ Test & Compare của YouTube Studio (thử tối đa 3 ảnh bìa, YouTube chọn ảnh có thời gian xem tốt nhất – chỉ làm tay trong Studio,
  API không có): lưu 3 ảnh vào thư mục cạnh video, mở thư mục để kéo vào Studio; ghi "<video>.abtest" → Tự đổi ảnh bìa bỏ qua video này }
procedure TThumbForm.AbClick(Sender: TObject);
const
  ORDER: array[0..8] of Integer = (0, 3, 6, 1, 4, 7, 2, 5, 8);
var
  pick: array of Integer;
  i, k: Integer;
  outDir, base: string;
  ms: TMemoryStream;
begin
  if Length(Files) < 3 then
  begin
    MessageDlg(AppName, _('Cần ít nhất 3 phương án – bấm Tạo phương án trước.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  // ảnh đã đánh dấu; thiếu thì thêm ảnh đang chọn rồi các ảnh khác khung hình / bố cục (rải đều)
  pick := Copy(Marks);
  if (Length(pick) < 3) and (Sel >= 0) and (Marked(Sel) < 0) then
    Insert(Sel, pick, Length(pick));
  for k in ORDER do
    if (Length(pick) < 3) and (k <= High(Files)) then
    begin
      i := 0;
      while (i <= High(pick)) and (pick[i] <> k) do
        Inc(i);
      if i > High(pick) then
        Insert(k, pick, Length(pick));
    end;
  base := ChangeFileExt(ExtractFileName(Video), '');
  outDir := ExtractFilePath(Video) + base + ' - Test & Compare' + PathDelim;
  ForceDirectories(outDir);
  ms := TMemoryStream.Create;
  try
    try
      for i := 0 to 2 do
      begin
        ms.LoadFromFile(Files[pick[i]]);
        ms.SaveToFile(outDir + Chr(Ord('A') + i) + '.jpg');
      end;
      // đánh dấu: video đang thử ảnh bìa ở YouTube – Tự đổi ảnh bìa (Cài đặt) không chen ngang
      with TStringList.Create do
      try
        Text := 'Test & Compare – ' + FormatDateTime('yyyy-mm-dd hh:nn', Now);   {noi18n}
        SaveToFile(ChangeFileExt(Video, '.abtest'));
      finally
        Free;
      end;
    except
      on E: Exception do
      begin
        MessageDlg(AppName, _('Không lưu được ảnh: ') + E.Message, mtError, [mbOK], 0);
        Exit;
      end;
    end;
  finally
    ms.Free;
  end;
  LblState.Caption := Format(_('Đã lưu 3 ảnh vào "%s". YouTube Studio › video › Ảnh bìa › Thử nghiệm và so sánh → chọn 3 ảnh này.'),
    [ExcludeTrailingPathDelimiter(outDir)]);
  LblState.Font.Color := HexToColor(HexMy);
  OpenDocument(ExcludeTrailingPathDelimiter(outDir));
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
  w, i, mw: Integer;
  th: array of string;
begin
  f := TThumbForm.CreateDlg(AOwner, _('Ảnh bìa') + ' – ' + ExtractFileName(Video), 900);
  try
    f.Video := Video;
    f.Sel := -1;
    f.Dir := IncludeTrailingPathDelimiter(DataDir + 'thumb-variants');
    w := f.ClientWidth - S(40);
    f.Section(_('Chữ, chủ đề, khổ'));
    f.EText := f.AddEdit(_('Chữ trên ảnh'), Title, _('Viết *chữ* để tô màu nhấn. Trống = không chữ. Cỡ chữ tự co cho vừa (≤ 3 dòng).') + ' ' +
      _('Dấu > là xuống hàng: Món ngon>Mỗi ngày>Tập 1 → 3 dòng đúng như viết.'));
    SetLength(th, THUMB_THEME_CHOICES);
    for i := 0 to THUMB_THEME_CHOICES - 1 do
      th[i] := ThumbThemeName(i);
    f.CTheme := f.AddCombo(_('Chủ đề'), th, 0);
    f.CShape := f.AddCombo(_('Khổ ảnh'), [ThumbShapeName(0), ThumbShapeName(1), ThumbShapeName(2), ThumbShapeName(3)], 0,
      _('Tự động: Short (video dọc / vuông ≤ 3 phút) → ảnh dọc 9:16, video dài → ảnh ngang 16:9.'));
    f.EBadge := f.AddEdit(_('Nhãn góc'), '', _('VD LIVE, MỚI, PHẦN 2 – trống = không nhãn.'));
    // dải xem trước 4 bố cục – đổi chữ / chủ đề / khổ / nhãn là thấy ngay (khung hình thật lấy ở nền)
    mw := (w - 3 * S(10)) div 4;
    for i := 0 to THUMB_LAYOUTS - 1 do
    begin
      f.Mocks[i] := TThumbMock.Create(f);
      f.Mocks[i].Parent := f.Box;
      f.Mocks[i].SetBounds(S(20) + i * (mw + S(10)), f.CurY, mw, mw * 9 div 16 + S(36));
      f.Mocks[i].Note := ThumbLayoutName(i);
    end;
    f.CurY := f.CurY + mw * 9 div 16 + S(40);
    f.AddNote(_('Xem nhanh 4 bố cục với khung hình của video – bấm Tạo phương án để có ảnh thật (khung hình đẹp nhất).'), ClrMuted);
    f.EText.OnChange := @f.MockChange;
    f.EBadge.OnChange := @f.MockChange;
    f.CTheme.OnChange := @f.MockChange;
    f.CShape.OnChange := @f.MockChange;
    f.MockChange(nil);
    f.MockJob := TMockFrameJob.Create(True);
    f.MockJob.Video := Video;
    f.MockJob.Dst := DataDir + 'thumbmock-' + IntToHex(Random($FFFFFF), 6) + '.jpg';
    f.MockJob.Start;
    f.MockTimer := TTimer.Create(f);
    f.MockTimer.Interval := 200;
    f.MockTimer.OnTimer := @f.MockTick;
    f.MockTimer.Enabled := True;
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
    with TTvaButton.Create(f) do
    begin
      Parent := f.Box;
      Kind := bkLight;
      Icon := 'layers';
      Caption := _('Lưu 3 ảnh cho Test & Compare');
      Hint := _('Thử nghiệm và so sánh của YouTube Studio: YouTube thử tối đa 3 ảnh bìa, chọn ảnh có thời gian xem tốt nhất.') + ' ' +
        _('Ctrl + bấm để đánh dấu 3 ảnh; không đánh dấu thì app chọn ảnh đang chọn + 2 ảnh khác hẳn.');
      ShowHint := True;
      Height := S(34);
      FitWidth;
      SetBounds(f.ClientWidth - S(20) - Width, f.CurY, Width, S(34));
      OnClick := @f.AbClick;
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
    // chỗ cho lưới: tối đa 2 hàng ảnh dọc (4 cột × 16:9) – ghi chú bên dưới không bị lưới che
    f.CurY := f.CurY + Max(S(560), 2 * (((w - 3 * S(12)) div 4) * 16 div 9 + S(12)));
    f.AddNote(_('Ảnh lưu thành “<tên video>.thumb.jpg” cạnh video (đi theo khi đổi tên / chuyển thư mục).') + ' ' +
      _('Khi đăng YouTube app dùng ảnh này thay ảnh bìa tự động; kênh phải đã xác minh số điện thoại.') + ' ' +
      _('Muốn YouTube tự thử 3 ảnh: Ctrl + bấm đánh dấu 3 ảnh rồi bấm Lưu 3 ảnh cho Test & Compare.'), ClrMuted);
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

procedure TCoverForm.OpenClick(Sender: TObject);
begin
  OpenDocument(Cover);
end;

{ LƯU ẢNH…: chọn nơi lưu (mặc định tên video .jpg) – hộp vẫn mở khi bấm Hủy ở hộp chọn file }
function TCoverForm.Validate: Boolean;
var
  sd: TSaveDialog;
begin
  Result := False;
  sd := TSaveDialog.Create(Self);
  try
    sd.Title := _('Lưu ảnh bìa');
    sd.Filter := _('Ảnh JPG') + '|*.jpg;*.jpeg';
    sd.DefaultExt := 'jpg';
    if Trim(Title) <> '' then
      sd.FileName := SafeFileName(Trim(Title)) + '.jpg'
    else
      sd.FileName := ExtractFileName(Cover);
    sd.Options := sd.Options + [ofOverwritePrompt];
    if not sd.Execute then
      Exit;
    if not CopyFile(Cover, sd.FileName) then
    begin
      MessageDlg(AppName, _('Không lưu được ảnh vào: ') + sd.FileName, mtError, [mbOK], 0);
      Exit;
    end;
    Result := True;
  finally
    sd.Free;
  end;
end;

procedure CoverViewDialog(AOwner: TComponent; const Cover, Title: string);
var
  f: TCoverForm;
  img: TImage;
  w, h, iw, ih: Integer;
begin
  if (Cover = '') or not FileExists(Cover) then
  begin
    MessageDlg(AppName, _('Không còn file ảnh bìa trên máy.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  f := TCoverForm.CreateDlg(AOwner, _('Ảnh bìa đã đăng'), 860);
  try
    f.Cover := Cover;
    f.Title := Title;
    img := TImage.Create(f);
    img.Parent := f.Box;
    img.Center := True;
    img.Proportional := True;
    img.Stretch := True;
    iw := 1280;
    ih := 720;
    try
      img.Picture.LoadFromFile(Cover);
      iw := Max(1, img.Picture.Width);
      ih := Max(1, img.Picture.Height);
    except
      // ảnh hỏng: vẫn cho Mở ảnh / Lưu ảnh
    end;
    // vừa khung: rộng tối đa bề ngang hộp, cao tối đa 560 (ảnh dọc 9:16 không làm hộp quá cao)
    w := f.ClientWidth - S(40);
    h := Min(S(560), w * ih div iw);
    w := Min(w, h * iw div ih);
    img.SetBounds((f.ClientWidth - w) div 2, f.CurY, w, h);
    f.CurY := f.CurY + h + S(12);
    f.AddNote(Format('%d × %d  ·  %s', [iw, ih, Title]), ClrMuted);
    with TTvaButton.Create(f) do
    begin
      Parent := f.Box;
      Kind := bkLight;
      Icon := 'external-link';
      Caption := _('Mở ảnh');
      Height := S(34);
      FitWidth;
      SetBounds(S(20), f.CurY, Width, S(34));
      OnClick := @f.OpenClick;
    end;
    f.CurY := f.CurY + S(44);
    f.Finish;
    f.ClientHeight := Min(f.CurY + S(70), Screen.WorkAreaHeight - S(80));
    (f.OkButton as TTvaButton).Caption := _('Lưu ảnh…');
    (f.OkButton as TTvaButton).Icon := 'download';
    (f.OkButton as TTvaButton).FitWidth;
    f.OkButton.Parent.Width := f.OkButton.Parent.Width + 1;
    f.ShowModal;
  finally
    f.Free;
  end;
end;

end.
