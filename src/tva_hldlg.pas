{ tVideoAuto – hộp thoại Cắt clip nổi bật / Chia phần (Lịch sử › nút Clip nổi bật / chuột phải, Thư viện › chuột phải,
  nút nhỏ trên thẻ live đã ghi xong; TVA_DLG=highlights + TVA_HL_FILE, TVA_HL_MODE=1 mở chế độ Chia phần).
  Hai chế độ, chung một trình sửa:
  - Clip nổi bật (tự tìm): phân tích nền (tva_highlight.HlMeasure – độ ồn + chuyển cảnh) → các đoạn gợi ý có điểm & lý do;
    đổi số clip / độ dài chọn lại ngay (không đo lại).
  - Chia phần (tự chọn, kiểu MP4 Splitter): thêm điểm cắt tại vị trí đang xem / chia đều mỗi N giây → các đoạn liền nhau.
  Trình sửa: khung hình lớn tại vị trí đang xem (lấy ở luồng nền), thanh thời gian (đường độ "sôi động" của video, các đoạn,
  kéo mép đoạn để chỉnh điểm cắt, bấm / kéo để tua), nút lùi / tới, Phát từ đây / Phát đoạn (ffplay · mpv · VLC – tva_proc.PlayAt),
  danh sách đoạn có ô tích (Bắt đầu · Kết thúc · Dài), "Xử lý thêm" cho mỗi đoạn (Dọc 9:16 hoặc bộ xử lý đã lưu ở thẻ Xử lý video).
  Xuất → mỗi đoạn tích một việc Xử lý video "trim=a-b[;…]" ở Hàng đợi; Xuất & đăng → xong thì đăng theo quy tắc chọn (TJob.UpRule).
  Phím: ← → lùi / tới 1 giây (Shift: 5 giây, Ctrl: 1 khung) · Space phát · I / O đặt đầu / cuối đoạn · S thêm điểm cắt. }
unit tva_hldlg;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, StdCtrls, ExtCtrls, ComCtrls, LCLType, tva_field;

procedure ShowHighlights(AOwner: TComponent; const AFile, ATitle: string; AMode: Integer = 0);

{ ---- trình cắt nhúng trong thẻ Xử lý video (bước Cắt đoạn) ---- }
type
  { trạng thái cắt của một video: Mode 0 đoạn hay nhất · 1 tự chọn; Hl / Sp = đoạn của từng chế độ "a~b~1~điểm|…" }
  TCutState = record
    Mode, Count, Sec: Integer;
    Hl, Sp: string;
  end;
  TCutSeg = record
    A, B: Double;
  end;
  TCutSegs = array of TCutSeg;

function CutStateDefault: TCutState;
{ tạo trình cắt cho AFile, nằm trong AParent (căn đầy), khôi phục St; trả về form (giải phóng bằng Free) }
function CutEditorNew(AOwner: TComponent; AParent: TWinControl; const AFile: string; const St: TCutState): TForm;
procedure CutEditorSetMode(F: TForm; M: Integer);
{ khung hình xem trước + nút phát / đặt đầu cuối sang Host (cột phải cao hết trang – màn hình rộng); Host = nil → về chỗ cũ }
procedure CutEditorDock(F: TForm; Host: TWinControl);
function CutEditorGet(F: TForm): TCutState;
{ người dùng đã chỉnh tay (đổi số / độ dài, kéo mép, thêm / bỏ đoạn, bỏ tích…) }
function CutEditorEdited(F: TForm): Boolean;
{ khung xem trước theo định dạng đang chọn (VD crop=9:16) }
procedure CutEditorSetSpec(F: TForm; const Spec: string);
{ các đoạn đã tích của chế độ đang dùng }
function CutChosen(const St: TCutState): TCutSegs;
function CutStateText(const St: TCutState): string;

implementation

uses
  Math, StrUtils, LCLIntf, Dialogs, tva_ui, tva_i18n, tva_sys, tva_highlight, tva_proc, tva_jobs, tva_dialogs, tva_model, tva_combo;

const
  MIN_SEG = 1.0;   // đoạn ngắn nhất (giây)
  TICKS: array[0..13] of Integer = (1, 2, 5, 10, 15, 30, 60, 120, 300, 600, 900, 1800, 3600, 7200);   // bước vạch thời gian (giây)

type
  TSeg = record
    A, B: Double;        // giây trên video gốc
    Score: Integer;      // -1 = đoạn tự chọn (không có điểm)
    Why: string;
    On_: Boolean;        // tích = xuất
  end;
  TSegs = array of TSeg;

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

  { lấy một khung hình ở luồng nền }
  TFrameThread = class(TThread)
  public
    Src, VF, Dst: string;
    T: Double;
    W, H: Integer;
    Ok, Done: Boolean;
  protected
    procedure Execute; override;
  end;

  THlForm = class;

  { thanh thời gian: đường sôi động, các đoạn, đầu phát; kéo mép đoạn đang chọn để chỉnh điểm cắt }
  TSegBar = class(TCustomControl)
  private
    FForm: THlForm;
    FDrag: Integer;      // 0 không kéo · 1 đầu phát · 2 mép đầu · 3 mép cuối
    function TX(T: Double): Integer;
    function XT(X: Integer): Double;
    function Track: TRect;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  end;

  THlForm = class(TForm)
  private
    FFile, FTitle, FTmp: string;
    FMode: Integer;          // 0 Clip nổi bật · 1 Chia phần
    FDur, FFps: Double;
    FPos: Double;            // vị trí đang xem
    FShown: Double;          // vị trí của khung đang hiện (-1 = chưa có)
    FShownVF: string;
    FSegs, FSplit: TSegs;    // đoạn của chế độ đang xem; FSplit giữ đoạn của Chia phần khi đổi chế độ
    FHlSegs: TSegs;
    FSel: Integer;
    FFilling: Boolean;
    FTh: THlThread;
    FFr: TFrameThread;
    FTimer: TTimer;
    FPresets: TStringList;   // spec của từng mục "Xử lý thêm"
    FEmbedded, FEdited: Boolean;
    FSpecOverride: string;
    LInfo, LTime, LPrev: TLabel;
    BModeHl, BModeSp: TTvaButton;
    PHl, PSp: TPanel;
    SCount, SSec, SEvery: TTvaSpin;
    CExtra: TTvaCombo;
    LV: TListView;
    Img: TImage;
    Bar: TSegBar;
    BExport, BPost, BDel: TTvaButton;
    LCount: TLabel;
    procedure Tick(Sender: TObject);
    procedure Repick(Sender: TObject);
    procedure ModeClick(Sender: TObject);
    procedure SetMode(M: Integer);
    procedure FillList;
    procedure UpdateRow(I: Integer);
    procedure UpdateCount;
    procedure LVSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure LVCheck(Sender: TObject; Item: TListItem);
    procedure LVDbl(Sender: TObject);
    procedure SelectSeg(I: Integer; Seek: Boolean);
    procedure Seek(T: Double);
    procedure StepClick(Sender: TObject);
    procedure PlayClick(Sender: TObject);
    procedure PlaySegClick(Sender: TObject);
    procedure SetStartClick(Sender: TObject);
    procedure SetEndClick(Sender: TObject);
    procedure AddClick(Sender: TObject);
    procedure DelClick(Sender: TObject);
    procedure EvenClick(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure ExtraChange(Sender: TObject);
    procedure DoExport(Sender: TObject);
    procedure DoClose(Sender: TObject);
    procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure FormKey(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ImgResize(Sender: TObject);
    procedure Export(Post: Boolean);
    procedure Play(T, Len: Double);
    procedure SetEdge(I: Integer; IsEnd: Boolean; T: Double);
    procedure SplitAt(T: Double);
    function ExtraSpec: string;
    function PreviewVF: string;
    function ChosenCount: Integer;
  public
    constructor CreateHl(AOwner: TComponent; const AFile, ATitle: string; AMode: Integer);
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

procedure TFrameThread.Execute;
var
  e: string;
begin
  Ok := GrabFrame(Src, T, VF, W, H, Dst, e);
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

function MkB(F: TForm; P: TWinControl; const Cap, AIcon, AHint: string; K: TBtnKind; Ev: TNotifyEvent; X, Y, W: Integer): TTvaButton;
begin
  Result := TTvaButton.Create(F);
  Result.Parent := P;
  Result.Kind := K;
  Result.Icon := AIcon;
  Result.Caption := Cap;
  Result.IconOnly := Cap = '';
  if Result.IconOnly then
    Result.Caption := AHint;
  Result.Hint := AHint;
  Result.ShowHint := AHint <> '';
  Result.OnClick := Ev;
  Result.SetBounds(X, Y, W, S(34));
end;

function Tint(C: TColor; A: Double): TColor;
var
  v: LongInt;
begin
  v := ColorToRGB(C);
  Result := RGBToColor(Round(255 - (255 - Red(v)) * A), Round(255 - (255 - Green(v)) * A), Round(255 - (255 - Blue(v)) * A));
end;

{ ---------- TSegBar ---------- }

function TSegBar.Track: TRect;
begin
  Result := Rect(S(14), S(22), ClientWidth - S(14), ClientHeight - S(24));
end;

function TSegBar.TX(T: Double): Integer;
var
  r: TRect;
begin
  r := Track;
  if FForm.FDur <= 0 then
    Exit(r.Left);
  Result := r.Left + Round(EnsureRange(T / FForm.FDur, 0, 1) * (r.Width));
end;

function TSegBar.XT(X: Integer): Double;
var
  r: TRect;
begin
  r := Track;
  if r.Width <= 0 then
    Exit(0);
  Result := EnsureRange((X - r.Left) / r.Width, 0, 1) * FForm.FDur;
end;

procedure TSegBar.Paint;
var
  r, rs: TRect;
  i, x, x2, n, step, w: Integer;
  mx, v, t, tickSec: Double;
  sc: THlDoubles;
  c: TCanvas;
  lbl: string;
begin
  c := Canvas;
  c.Brush.Color := clWhite;
  c.FillRect(ClientRect);
  r := Track;
  c.Font.Size := FS(8);
  // nền đường thời gian
  c.Brush.Color := HexToColor('#F1F5F9');
  c.Pen.Color := HexToColor('#E2E8F0');
  c.RoundRect(r, S(8), S(8));
  // các đoạn: tích = xanh, bỏ tích = xám, đang chọn = đậm + tay nắm ở 2 mép
  for i := 0 to High(FForm.FSegs) do
  begin
    x := TX(FForm.FSegs[i].A);
    x2 := Max(x + 2, TX(FForm.FSegs[i].B));
    rs := Rect(x, r.Top + S(2), x2, r.Bottom - S(2));
    if FForm.FSegs[i].On_ then
      c.Brush.Color := Tint(ClrPrimary, IfThen(i = FForm.FSel, 0.45, 0.25))
    else
      c.Brush.Color := Tint(ClrMuted, IfThen(i = FForm.FSel, 0.35, 0.18));
    c.Pen.Color := IfThen(i = FForm.FSel, ClrPrimary, c.Brush.Color);
    c.Pen.Width := IfThen(i = FForm.FSel, 2, 1);
    c.Rectangle(rs);
    c.Pen.Width := 1;
    // số thứ tự đoạn
    c.Brush.Style := bsClear;
    c.Font.Color := IfThen(FForm.FSegs[i].On_, ClrPrimary, ClrMuted);
    c.Font.Style := [fsBold];
    lbl := IntToStr(i + 1);
    if c.TextWidth(lbl) + S(4) < rs.Width then
      c.TextOut((rs.Left + rs.Right - c.TextWidth(lbl)) div 2, r.Top - S(18), lbl);
    c.Font.Style := [];
    c.Brush.Style := bsSolid;
    if i = FForm.FSel then
    begin
      c.Brush.Color := ClrPrimary;
      c.Pen.Color := ClrPrimary;
      c.Rectangle(rs.Left - S(3), rs.Top - S(4), rs.Left + S(3), rs.Bottom + S(4));
      c.Rectangle(rs.Right - S(3), rs.Top - S(4), rs.Right + S(3), rs.Bottom + S(4));
    end;
  end;
  // đường "sôi động" (điểm từng giây) – có sau khi phân tích xong
  if (FForm.FTh <> nil) and FForm.FTh.Done and FForm.FTh.Ok and (Length(FForm.FTh.Score) > 1) then
  begin
    sc := FForm.FTh.Score;
    mx := 0;
    for v in sc do
      mx := Max(mx, v);
    if mx > 0 then
    begin
      c.Pen.Color := HexToColor('#94A3B8');
      for x := r.Left + 1 to r.Right - 1 do
      begin
        i := EnsureRange(Trunc(XT(x)), 0, High(sc));
        n := Round(EnsureRange(sc[i] / mx, 0, 1) * (r.Height - S(6)));
        if n > 0 then
        begin
          c.MoveTo(x, r.Bottom - S(3));
          c.LineTo(x, r.Bottom - S(3) - n);
        end;
      end;
    end;
  end;
  // vạch thời gian
  if FForm.FDur > 0 then
  begin
    tickSec := 7200;
    for i := 0 to High(TICKS) do
      if r.Width * TICKS[i] / FForm.FDur >= S(90) then
      begin
        tickSec := TICKS[i];
        Break;
      end;
    c.Font.Color := ClrMuted;
    c.Pen.Color := HexToColor('#CBD5E1');
    t := 0;
    while t <= FForm.FDur do
    begin
      x := TX(t);
      c.MoveTo(x, r.Bottom);
      c.LineTo(x, r.Bottom + S(4));
      lbl := ShortDur(t);
      w := c.TextWidth(lbl);
      c.Brush.Style := bsClear;
      c.TextOut(EnsureRange(x - w div 2, 0, ClientWidth - w), r.Bottom + S(5), lbl);
      c.Brush.Style := bsSolid;
      t := t + tickSec;
    end;
  end;
  // đầu phát
  x := TX(FForm.FPos);
  c.Pen.Color := ClrDanger;
  c.Pen.Width := 2;
  c.MoveTo(x, r.Top - S(4));
  c.LineTo(x, r.Bottom + S(2));
  c.Pen.Width := 1;
  c.Brush.Color := ClrDanger;
  step := S(5);
  c.Polygon([Point(x - step, r.Top - S(10)), Point(x + step, r.Top - S(10)), Point(x, r.Top - S(3))]);
end;

procedure TSegBar.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  i: Integer;
  t: Double;
begin
  inherited;
  if Button <> mbLeft then
    Exit;
  FDrag := 1;
  i := FForm.FSel;
  if (i >= 0) and (i <= High(FForm.FSegs)) then
  begin
    if Abs(X - TX(FForm.FSegs[i].A)) <= S(6) then
      FDrag := 2
    else if Abs(X - TX(FForm.FSegs[i].B)) <= S(6) then
      FDrag := 3;
  end;
  if FDrag = 1 then
  begin
    t := XT(X);
    // bấm vào một đoạn khác → chọn đoạn đó (vẫn tua tới chỗ bấm)
    for i := 0 to High(FForm.FSegs) do
      if (t >= FForm.FSegs[i].A) and (t < FForm.FSegs[i].B) and (i <> FForm.FSel) then
      begin
        FForm.SelectSeg(i, False);
        Break;
      end;
    FForm.Seek(t);
  end;
end;

procedure TSegBar.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  i: Integer;
begin
  inherited;
  i := FForm.FSel;
  case FDrag of
    1: FForm.Seek(XT(X));
    2: FForm.SetEdge(i, False, XT(X));
    3: FForm.SetEdge(i, True, XT(X));
  else
    if (i >= 0) and (i <= High(FForm.FSegs)) and
      ((Abs(X - TX(FForm.FSegs[i].A)) <= S(6)) or (Abs(X - TX(FForm.FSegs[i].B)) <= S(6))) then
      Cursor := crSizeWE
    else
      Cursor := crHandPoint;
  end;
end;

procedure TSegBar.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  FDrag := 0;
end;

{ ---------- THlForm ---------- }

constructor THlForm.CreateHl(AOwner: TComponent; const AFile, ATitle: string; AMode: Integer);
var
  pTop, pMode, foot, body, pLeft, pRight, ctl, pList, pBtns: TPanel;
  caps: array[0..4] of string;
  wids: array[0..4] of Integer = (44, 96, 96, 70, 200);
  c: TListColumn;
  x, i: Integer;
  info: TMediaInfo;
  spec: string;
begin
  inherited CreateNew(AOwner, 1);
  FFile := AFile;
  FTitle := ATitle;
  FSel := -1;
  FShown := -1;
  FTmp := IncludeTrailingPathDelimiter(GetTempDir) + Format('tva-hl-%d-', [GetProcessID]);
  info := ProbeMedia(AFile);
  FDur := info.Dur;
  FFps := IfThen(info.Fps > 0, info.Fps, 30);
  Caption := _('Cắt clip nổi bật');
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu, biMaximize];
  Font.Name := UIFontBody;
  Font.Size := FS(9);
  Color := clWhite;
  KeyPreview := True;
  OnKeyDown := @FormKey;
  SetBounds(0, 0, Min(S(1180), Screen.WorkAreaWidth - S(40)), Min(S(740), Screen.WorkAreaHeight - S(60)));
  Constraints.MinWidth := Min(S(900), Screen.WorkAreaWidth - S(40));
  Constraints.MinHeight := Min(S(560), Screen.WorkAreaHeight - S(60));
  Position := poOwnerFormCenter;
  OnClose := @FormClose;

  // ---- đầu: tên video + trạng thái
  pTop := TPanel.Create(Self);
  pTop.Name := 'PTop';
  pTop.Caption := '';
  pTop.Parent := Self;
  pTop.Align := alTop;
  pTop.Height := S(58);
  pTop.BevelOuter := bvNone;
  pTop.Color := clWhite;
  with TLabel.Create(Self) do
  begin
    Name := 'LTitle';
    Parent := pTop;
    ShowAccelChar := False;
    Caption := ATitle;
    Font.Name := UIFontHead;
    Font.Style := [fsBold];
    Font.Size := FS(11);
    Font.Color := ClrInk;
    SetBounds(S(16), S(8), S(1100), S(24));
  end;
  LInfo := TLabel.Create(Self);
  LInfo.Parent := pTop;
  LInfo.ShowAccelChar := False;
  LInfo.Font.Color := ClrMuted;
  LInfo.SetBounds(S(16), S(33), S(1100), S(20));

  // ---- hàng chế độ: [Clip nổi bật] [Chia phần] + tùy chọn của chế độ
  pMode := TPanel.Create(Self);
  pMode.Name := 'PMode';
  pMode.Caption := '';
  pMode.Parent := Self;
  pMode.Align := alTop;
  pMode.Top := pTop.Top + pTop.Height;
  pMode.Height := S(50);
  pMode.BevelOuter := bvNone;
  pMode.Color := clWhite;
  BModeHl := MkB(Self, pMode, _('Clip nổi bật (tự tìm)'), 'clapperboard',
    _('App tự tìm các đoạn sôi động nhất (tiếng to, chuyển cảnh nhiều) – chỉnh lại được'), bkPrimary, @ModeClick, S(16), S(8), S(200));
  BModeHl.Tag := 0;
  BModeHl.FitWidth;
  BModeSp := MkB(Self, pMode, _('Chia phần (tự chọn)'), 'split',
    _('Tự đặt điểm cắt: chia video thành nhiều đoạn, chọn đoạn cần giữ'), bkLight, @ModeClick,
    BModeHl.Left + BModeHl.Width + S(6), S(8), S(200));
  BModeSp.Tag := 1;
  BModeSp.FitWidth;
  x := BModeSp.Left + BModeSp.Width + S(24);
  // tùy chọn Clip nổi bật
  PHl := TPanel.Create(Self);
  PHl.Parent := pMode;
  PHl.BevelOuter := bvNone;
  PHl.Color := clWhite;
  PHl.SetBounds(x, 0, S(520), S(50));
  i := 0;
  Inc(i, MkLbl(Self, PHl, _('Số clip'), i, S(10)).Width + S(6));
  SCount := TTvaSpin.Create(Self);
  SCount.Parent := PHl;
  SCount.MinValue := 1;
  SCount.MaxValue := HL_MAX_COUNT;
  SCount.Value := 3;
  SCount.SetBounds(i, S(10), S(100), S(28));
  SCount.OnChange := @Repick;
  Inc(i, S(120));
  Inc(i, MkLbl(Self, PHl, _('Dài (giây)'), i, S(10)).Width + S(6));
  SSec := TTvaSpin.Create(Self);
  SSec.Parent := PHl;
  SSec.MinValue := HL_MIN_SEC;
  SSec.MaxValue := HL_MAX_SEC;
  SSec.Increment := 5;
  SSec.Value := 45;
  SSec.SetBounds(i, S(10), S(100), S(28));
  SSec.OnChange := @Repick;
  // tùy chọn Chia phần
  PSp := TPanel.Create(Self);
  PSp.Parent := pMode;
  PSp.BevelOuter := bvNone;
  PSp.Color := clWhite;
  PSp.SetBounds(x, 0, S(620), S(50));
  i := 0;
  Inc(i, MkLbl(Self, PSp, _('Chia đều mỗi (giây)'), i, S(10)).Width + S(6));
  SEvery := TTvaSpin.Create(Self);
  SEvery.Parent := PSp;
  SEvery.MinValue := 5;
  SEvery.MaxValue := 36000;
  SEvery.Increment := 15;
  SEvery.Value := 60;
  SEvery.SetBounds(i, S(10), S(110), S(28));
  Inc(i, S(128));
  with MkB(Self, PSp, _('Chia'), 'split', _('Xoá các điểm cắt hiện có rồi chia đều cả video'), bkLight, @EvenClick, i, S(8), S(90)) do
  begin
    FitWidth;
    Inc(i, Width + S(6));
  end;
  with MkB(Self, PSp, _('Bỏ hết điểm cắt'), 'list-x', '', bkLight, @ClearClick, i, S(8), S(150)) do
    FitWidth;

  // ---- chân: Xử lý thêm + Xuất / Xuất & đăng / Đóng
  foot := TPanel.Create(Self);
  foot.Name := 'PFoot';
  foot.Parent := Self;
  foot.Align := alBottom;
  foot.Height := S(58);
  foot.BevelOuter := bvNone;
  foot.Color := ClrSoft;
  i := S(16);
  Inc(i, MkLbl(Self, foot, _('Xử lý thêm mỗi đoạn'), i, S(14)).Width + S(8));
  CExtra := TTvaCombo.Create(Self);
  CExtra.Parent := foot;
  CExtra.SetBounds(i, S(14), S(300), S(30));
  FPresets := TStringList.Create;
  CExtra.Items.Add(_('Không – giữ nguyên khung hình'));
  FPresets.Add('');
  CExtra.Items.Add(_('Dọc 9:16 · 1080p (Shorts, Reels, TikTok)'));
  FPresets.Add('crop=9:16;scale=1080');
  // bộ xử lý đã lưu ở thẻ Xử lý video (bỏ bộ tự chia / tự cắt đoạn – trùng việc của hộp này)
  for i := 0 to Store.Presets.Count - 1 do
  begin
    spec := Store.Presets.ValueFromIndex[i];
    if (Pos('highlights=', spec) > 0) or (Pos('split=', spec) > 0) or (Pos('trim=', spec) > 0) or SpecHasJoin(spec) then
      Continue;
    CExtra.Items.Add(_(Store.Presets.Names[i]) + '  ·  ' + SpecSummary(spec));
    FPresets.Add(spec);
  end;
  CExtra.ItemIndex := IfThen(AMode = 0, 1, 0);
  CExtra.OnChange := @ExtraChange;
  LCount := TLabel.Create(Self);
  LCount.Parent := foot;
  LCount.ShowAccelChar := False;
  LCount.Font.Color := ClrMuted;
  LCount.SetBounds(CExtra.Left + CExtra.Width + S(16), S(20), S(200), S(20));
  with TTvaButton.Create(Self) do
  begin
    Parent := foot;
    Kind := bkLight;
    Caption := _('Đóng');
    SetBounds(0, S(11), S(100), S(36));
    Anchors := [akTop];
    OnClick := @DoClose;
    Name := 'BClose';
  end;
  BPost := TTvaButton.Create(Self);
  BPost.Parent := foot;
  BPost.Kind := bkLight;
  BPost.Icon := 'file-up';
  BPost.Caption := _('Xuất & đăng');
  BPost.Hint := _('Cắt xong tự đăng từng đoạn theo quy tắc chọn (YouTube Shorts, TikTok…)');
  BPost.ShowHint := True;
  BPost.SetBounds(0, S(11), S(150), S(36));
  BPost.OnClick := @DoExport;
  BPost.Tag := 1;
  BExport := TTvaButton.Create(Self);
  BExport.Parent := foot;
  BExport.Kind := bkPrimary;
  BExport.Upper := True;
  BExport.Icon := 'scissors';
  BExport.Caption := _('Xuất');
  BExport.Hint := _('Cắt các đoạn đã tích → việc Xử lý video ở Hàng đợi, lưu cạnh video gốc');
  BExport.ShowHint := True;
  BExport.SetBounds(0, S(11), S(120), S(36));
  BExport.OnClick := @DoExport;

  // ---- thân: trái = danh sách đoạn · phải = khung hình + nút; dưới = thanh thời gian
  body := TPanel.Create(Self);
  body.Name := 'PBody';
  body.Caption := '';
  body.Parent := Self;
  body.Align := alClient;
  body.BevelOuter := bvNone;
  body.Color := clWhite;
  Bar := TSegBar.Create(Self);
  Bar.FForm := Self;
  Bar.Parent := body;
  Bar.Align := alBottom;
  Bar.Height := S(96);
  Bar.BorderSpacing.Left := S(4);
  Bar.BorderSpacing.Right := S(4);
  pLeft := TPanel.Create(Self);
  pLeft.Name := 'PLeft';
  pLeft.Caption := '';
  pLeft.Parent := body;
  pLeft.Align := alLeft;
  pLeft.Width := S(470);
  pLeft.BevelOuter := bvNone;
  pLeft.Color := clWhite;
  pBtns := TPanel.Create(Self);
  pBtns.Parent := pLeft;
  pBtns.Align := alBottom;
  pBtns.Height := S(44);
  pBtns.BevelOuter := bvNone;
  pBtns.Color := clWhite;
  with MkB(Self, pBtns, _('Thêm'), 'plus', _('Chia phần: thêm điểm cắt tại vị trí đang xem (phím S). Clip nổi bật: thêm một clip bắt đầu từ đây.'),
    bkLight, @AddClick, S(16), S(4), S(90)) do
  begin
    FitWidth;
    x := Left + Width + S(6);
  end;
  BDel := MkB(Self, pBtns, _('Bỏ đoạn'), 'trash-2', _('Chia phần: gộp đoạn đang chọn vào đoạn trước (bỏ điểm cắt). Clip nổi bật: bỏ clip.'),
    bkLight, @DelClick, x, S(4), S(110));
  BDel.FitWidth;
  pList := TPanel.Create(Self);
  pList.Parent := pLeft;
  pList.Align := alClient;
  pList.BevelOuter := bvNone;
  pList.Color := clWhite;
  LV := TListView.Create(Self);
  LV.Parent := pList;
  LV.Align := alClient;
  LV.ViewStyle := vsReport;
  LV.ReadOnly := True;
  LV.RowSelect := True;
  LV.HideSelection := False;
  LV.Checkboxes := True;
  LV.BorderStyle := bsNone;
  LV.BorderSpacing.Left := S(16);
  LV.BorderSpacing.Top := S(4);
  LV.BorderSpacing.Right := S(8);
  caps[0] := '#';
  caps[1] := _('Bắt đầu');
  caps[2] := _('Kết thúc');
  caps[3] := _('Dài');
  caps[4] := _('Vì sao');
  for i := 0 to 4 do
  begin
    c := LV.Columns.Add;
    c.Caption := caps[i];
    c.Width := S(wids[i]);
  end;
  LV.OnSelectItem := @LVSelect;
  LV.OnItemChecked := @LVCheck;
  LV.OnDblClick := @LVDbl;
  WrapBox(LV);
  pRight := TPanel.Create(Self);
  pRight.Name := 'PRight';
  pRight.Caption := '';
  pRight.Parent := body;
  pRight.Align := alClient;
  pRight.BevelOuter := bvNone;
  pRight.Color := clWhite;
  ctl := TPanel.Create(Self);
  ctl.Parent := pRight;
  ctl.Align := alBottom;
  ctl.Height := S(76);
  ctl.BevelOuter := bvNone;
  ctl.Color := clWhite;
  x := 0;
  with MkB(Self, ctl, _('Phát từ đây'), 'play', _('Phát video từ vị trí đang xem (phím Space)'), bkPrimary, @PlayClick, x, S(4), S(130)) do
  begin
    FitWidth;
    x := Left + Width + S(10);
  end;
  with MkB(Self, ctl, '', 'skip-back', _('Lùi 5 giây (Shift + ←)'), bkLight, @StepClick, x, S(4), S(36)) do
    Tag := -50;
  Inc(x, S(40));
  with MkB(Self, ctl, '', 'chevron-left', _('Lùi 1 khung hình (Ctrl + ←); ← lùi 1 giây'), bkLight, @StepClick, x, S(4), S(36)) do
    Tag := -1;
  Inc(x, S(40));
  with MkB(Self, ctl, '', 'chevron-right', _('Tới 1 khung hình (Ctrl + →); → tới 1 giây'), bkLight, @StepClick, x, S(4), S(36)) do
    Tag := 1;
  Inc(x, S(40));
  with MkB(Self, ctl, '', 'skip-forward', _('Tới 5 giây (Shift + →)'), bkLight, @StepClick, x, S(4), S(36)) do
    Tag := 50;
  Inc(x, S(48));
  LTime := TLabel.Create(Self);
  LTime.Parent := ctl;
  LTime.ShowAccelChar := False;
  LTime.Font.Name := UIFontHead;
  LTime.Font.Size := FS(10);
  LTime.Font.Color := ClrInk;
  LTime.SetBounds(x, S(11), S(260), S(22));
  x := 0;
  with MkB(Self, ctl, _('Đặt đầu'), 'arrow-right-to-line', _('Đầu đoạn đang chọn = vị trí đang xem (phím I)'), bkLight,
    @SetStartClick, x, S(40), S(110)) do
  begin
    FitWidth;
    x := Left + Width + S(6);
  end;
  with MkB(Self, ctl, _('Đặt cuối'), 'arrow-left-to-line', _('Cuối đoạn đang chọn = vị trí đang xem (phím O)'), bkLight,
    @SetEndClick, x, S(40), S(110)) do
  begin
    FitWidth;
    x := Left + Width + S(6);
  end;
  with MkB(Self, ctl, _('Phát đoạn'), 'square-play', _('Phát đúng đoạn đang chọn từ đầu tới cuối'), bkLight, @PlaySegClick, x, S(40), S(120)) do
    FitWidth;
  Img := TImage.Create(Self);
  Img.Parent := pRight;
  Img.Align := alClient;
  Img.Center := True;
  Img.Proportional := True;
  Img.Stretch := True;
  Img.BorderSpacing.Around := S(8);
  Img.OnResize := @ImgResize;
  LPrev := TLabel.Create(Self);
  LPrev.Parent := pRight;
  LPrev.Align := alTop;
  LPrev.AutoSize := False;
  LPrev.Height := S(22);
  LPrev.ShowAccelChar := False;
  LPrev.Font.Color := ClrMuted;
  LPrev.BorderSpacing.Top := S(4);

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 120;
  FTimer.OnTimer := @Tick;
  FTh := THlThread.Create(True);
  FTh.FileName := AFile;
  FTh.FreeOnTerminate := False;
  FTh.Start;
  FMode := -1;
  SetMode(AMode);
  if FDur <= 0 then
  begin
    LInfo.Font.Color := ClrDanger;
    LInfo.Caption := IfThen(info.Err <> '', info.Err, _('Không đọc được thời lượng video.'));
  end;
end;

destructor THlForm.Destroy;
begin
  if FTh <> nil then
  begin
    FTh.Terminate;
    FTh.WaitFor;
    FreeAndNil(FTh);
  end;
  if FFr <> nil then
  begin
    FFr.WaitFor;
    FreeAndNil(FFr);
  end;
  DeleteFile(FTmp + 'a.png');
  DeleteFile(FTmp + 'b.png');
  FPresets.Free;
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

procedure THlForm.ImgResize(Sender: TObject);
var
  foot: TControl;
  x: Integer;
begin
  FShown := -1;   // cỡ khung đổi → lấy lại khung hình cho nét
  // xếp nút chân từ phải sang (không neo akRight lúc tạo – tGKIT)
  foot := BExport.Parent;
  x := foot.ClientWidth - S(16);
  with TControl(FindComponent('BClose')) do
  begin
    Left := x - Width;
    x := Left - S(8);
  end;
  BPost.Left := x - BPost.Width;
  x := BPost.Left - S(8);
  BExport.Left := x - BExport.Width;
end;

function THlForm.ExtraSpec: string;
begin
  if FEmbedded then
    Exit(FSpecOverride);
  Result := '';
  if (CExtra.ItemIndex >= 0) and (CExtra.ItemIndex < FPresets.Count) then
    Result := FPresets[CExtra.ItemIndex];
end;

{ xem trước theo khung của "Xử lý thêm" (chỉ phần cắt khung 9:16 / 1:1 / 4:5 – đủ để căn hình) }
function THlForm.PreviewVF: string;
var
  sp: string;
begin
  sp := ExtraSpec;
  if Pos('crop=9:16', sp) > 0 then
    Result := 'crop=ih*9/16:ih'
  else if Pos('crop=1:1', sp) > 0 then
    Result := 'crop=ih:ih'
  else if Pos('crop=4:5', sp) > 0 then
    Result := 'crop=ih*4/5:ih'
  else
    Result := '';
end;

procedure THlForm.ExtraChange(Sender: TObject);
begin
  FShown := -1;
end;

function THlForm.ChosenCount: Integer;
var
  sg: TSeg;
begin
  Result := 0;
  for sg in FSegs do
    if sg.On_ then
      Inc(Result);
end;

procedure THlForm.UpdateCount;
var
  sg: TSeg;
  tot: Double;
begin
  tot := 0;
  for sg in FSegs do
    if sg.On_ then
      tot := tot + (sg.B - sg.A);
  LCount.Caption := Format(_('%d đoạn · %s'), [ChosenCount, ShortDur(tot)]);
  BExport.Enabled := ChosenCount > 0;
  BPost.Enabled := ChosenCount > 0;
  BDel.Enabled := (FSel >= 0) and ((FMode = 0) or (FSel > 0));
end;

procedure THlForm.SetMode(M: Integer);
begin
  if M = FMode then
    Exit;
  // giữ đoạn của từng chế độ khi đổi qua lại
  if FMode = 0 then
    FHlSegs := Copy(FSegs)
  else if FMode = 1 then
    FSplit := Copy(FSegs);
  FMode := M;
  if M = 0 then
  begin
    BModeHl.Kind := bkPrimary;
    BModeSp.Kind := bkLight;
  end
  else
  begin
    BModeHl.Kind := bkLight;
    BModeSp.Kind := bkPrimary;
  end;
  PHl.Visible := M = 0;
  PSp.Visible := M = 1;
  Caption := IfThen(M = 0, _('Cắt clip nổi bật'), _('Chia phần video'));
  if M = 0 then
  begin
    FSegs := Copy(FHlSegs);
    if (Length(FSegs) = 0) and (FTh <> nil) and FTh.Done and FTh.Ok then
      Repick(nil);
  end
  else
  begin
    FSegs := Copy(FSplit);
    if (Length(FSegs) = 0) and (FDur > 0) then
    begin
      SetLength(FSegs, 1);
      FSegs[0].A := 0;
      FSegs[0].B := FDur;
      FSegs[0].Score := -1;
      FSegs[0].On_ := True;
    end;
  end;
  FSel := IfThen(Length(FSegs) > 0, 0, -1);
  FillList;
  Tick(nil);
end;

procedure THlForm.ModeClick(Sender: TObject);
begin
  SetMode(TComponent(Sender).Tag);
end;

procedure THlForm.UpdateRow(I: Integer);
var
  it: TListItem;
begin
  if (I < 0) or (I >= LV.Items.Count) or (I > High(FSegs)) then
    Exit;
  it := LV.Items[I];
  it.Caption := IntToStr(I + 1);
  it.SubItems[0] := TimeCode(FSegs[I].A);
  it.SubItems[1] := TimeCode(FSegs[I].B);
  it.SubItems[2] := ShortDur(FSegs[I].B - FSegs[I].A);
  if FSegs[I].Score >= 0 then
    it.SubItems[3] := Format('%d/100 · %s', [FSegs[I].Score, FSegs[I].Why])
  else
    it.SubItems[3] := FSegs[I].Why;
end;

procedure THlForm.FillList;
var
  i: Integer;
  it: TListItem;
begin
  FFilling := True;
  LV.Items.BeginUpdate;
  try
    LV.Items.Clear;
    for i := 0 to High(FSegs) do
    begin
      it := LV.Items.Add;
      it.SubItems.Add('');
      it.SubItems.Add('');
      it.SubItems.Add('');
      it.SubItems.Add('');
      it.Checked := FSegs[i].On_;
      UpdateRow(i);
    end;
  finally
    LV.Items.EndUpdate;
  end;
  if (FSel >= 0) and (FSel < LV.Items.Count) then
  begin
    LV.Items[FSel].Selected := True;
    LV.Items[FSel].MakeVisible(False);
  end;
  FFilling := False;
  UpdateCount;
  Bar.Invalidate;
end;

procedure THlForm.LVSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if FFilling or (Item = nil) or not Selected then
    Exit;
  SelectSeg(Item.Index, True);
end;

procedure THlForm.LVCheck(Sender: TObject; Item: TListItem);
begin
  if not FFilling then
    FEdited := True;
  if FFilling or (Item = nil) or (Item.Index > High(FSegs)) then
    Exit;
  FSegs[Item.Index].On_ := Item.Checked;
  UpdateCount;
  Bar.Invalidate;
end;

procedure THlForm.LVDbl(Sender: TObject);
begin
  PlaySegClick(nil);
end;

procedure THlForm.SelectSeg(I: Integer; Seek: Boolean);
begin
  if (I < 0) or (I > High(FSegs)) then
    Exit;
  FSel := I;
  if (I < LV.Items.Count) and not LV.Items[I].Selected then
  begin
    FFilling := True;
    LV.Items[I].Selected := True;
    LV.Items[I].MakeVisible(False);
    FFilling := False;
  end;
  if Seek then
    Self.Seek(FSegs[I].A);
  UpdateCount;
  Bar.Invalidate;
end;

procedure THlForm.Seek(T: Double);
begin
  FPos := EnsureRange(T, 0, Max(0, FDur - 0.04));
  LTime.Caption := TimeCode(FPos) + '  /  ' + TimeCode(FDur);
  Bar.Invalidate;
end;

procedure THlForm.StepClick(Sender: TObject);
var
  t: Integer;
begin
  t := TComponent(Sender).Tag;
  if Abs(t) = 1 then
    Seek(FPos + t / FFps)
  else
    Seek(FPos + t / 10);
end;

procedure THlForm.Play(T, Len: Double);
var
  e: string;
begin
  if not PlayAt(FFile, T, Len, e) then
  begin
    // không có trình phát tua được → mở bằng ứng dụng mặc định (phát từ đầu) + chỉ cách
    OpenDocument(FFile);
    MessageDlg(_('Phát video'), e + LineEnding + LineEnding +
      Format(_('Đã mở bằng ứng dụng mặc định – tua tới %s.'), [TimeCode(T)]), mtInformation, [mbOK], 0);
  end;
end;

procedure THlForm.PlayClick(Sender: TObject);
begin
  Play(FPos, 0);
end;

procedure THlForm.PlaySegClick(Sender: TObject);
begin
  if (FSel >= 0) and (FSel <= High(FSegs)) then
    Play(FSegs[FSel].A, FSegs[FSel].B - FSegs[FSel].A);
end;

{ đổi mép đoạn I; Chia phần: các đoạn liền nhau → kéo luôn mép của đoạn kề }
procedure THlForm.SetEdge(I: Integer; IsEnd: Boolean; T: Double);
var
  lo, hi: Double;
begin
  if not FFilling then
    FEdited := True;
  if (I < 0) or (I > High(FSegs)) then
    Exit;
  if FMode = 1 then
  begin
    // đầu đoạn đầu / cuối đoạn cuối cố định (= đầu / cuối video)
    if (not IsEnd and (I = 0)) or (IsEnd and (I = High(FSegs))) then
      Exit;
    if IsEnd then
    begin
      lo := FSegs[I].A + MIN_SEG;
      hi := FSegs[I + 1].B - MIN_SEG;
      if lo > hi then
        Exit;
      FSegs[I].B := EnsureRange(T, lo, hi);
      FSegs[I + 1].A := FSegs[I].B;
      UpdateRow(I + 1);
    end
    else
    begin
      lo := FSegs[I - 1].A + MIN_SEG;
      hi := FSegs[I].B - MIN_SEG;
      if lo > hi then
        Exit;
      FSegs[I].A := EnsureRange(T, lo, hi);
      FSegs[I - 1].B := FSegs[I].A;
      UpdateRow(I - 1);
    end;
  end
  else if IsEnd then
    FSegs[I].B := EnsureRange(T, FSegs[I].A + MIN_SEG, FDur)
  else
    FSegs[I].A := EnsureRange(T, 0, FSegs[I].B - MIN_SEG);
  UpdateRow(I);
  Seek(T);
  UpdateCount;
end;

procedure THlForm.SetStartClick(Sender: TObject);
begin
  if not FFilling then
    FEdited := True;
  SetEdge(FSel, False, FPos);
end;

procedure THlForm.SetEndClick(Sender: TObject);
begin
  if not FFilling then
    FEdited := True;
  SetEdge(FSel, True, FPos);
end;

procedure THlForm.SplitAt(T: Double);
var
  i: Integer;
  sg: TSeg;
begin
  if not FFilling then
    FEdited := True;
  for i := 0 to High(FSegs) do
    if (T > FSegs[i].A + MIN_SEG / 2) and (T < FSegs[i].B - MIN_SEG / 2) then
    begin
      sg := FSegs[i];
      sg.A := T;
      FSegs[i].B := T;
      Insert(sg, FSegs, i + 1);
      FSel := i + 1;
      FillList;
      Exit;
    end;
end;

procedure THlForm.AddClick(Sender: TObject);
var
  sg: TSeg;
  i: Integer;
begin
  if not FFilling then
    FEdited := True;
  if FDur <= 0 then
    Exit;
  if FMode = 1 then
  begin
    SplitAt(FPos);
    Exit;
  end;
  // Clip nổi bật: thêm một clip tự chọn từ vị trí đang xem, xếp theo thời gian
  sg := Default(TSeg);
  sg.A := Min(FPos, Max(0, FDur - MIN_SEG));
  sg.B := Min(FDur, sg.A + SSec.Value);
  sg.Score := -1;
  sg.Why := _('Tự chọn');
  sg.On_ := True;
  i := 0;
  while (i <= High(FSegs)) and (FSegs[i].A <= sg.A) do
    Inc(i);
  Insert(sg, FSegs, i);
  FSel := i;
  FillList;
end;

procedure THlForm.DelClick(Sender: TObject);
begin
  if not FFilling then
    FEdited := True;
  if (FSel < 0) or (FSel > High(FSegs)) then
    Exit;
  if FMode = 1 then
  begin
    if FSel = 0 then
      Exit;
    // bỏ điểm cắt ở đầu đoạn đang chọn = gộp vào đoạn trước
    FSegs[FSel - 1].B := FSegs[FSel].B;
    Delete(FSegs, FSel, 1);
    Dec(FSel);
  end
  else
  begin
    Delete(FSegs, FSel, 1);
    FSel := Min(FSel, High(FSegs));
  end;
  FillList;
end;

procedure THlForm.EvenClick(Sender: TObject);
var
  t, every: Double;
  sg: TSeg;
begin
  if not FFilling then
    FEdited := True;
  if FDur <= 0 then
    Exit;
  every := SEvery.Value;
  FSegs := nil;
  t := 0;
  while t < FDur - 0.01 do
  begin
    sg := Default(TSeg);
    sg.A := t;
    sg.B := Min(FDur, t + every);
    sg.Score := -1;
    sg.On_ := True;
    // phần cuối quá ngắn (< 1/4 nhịp) → gộp vào đoạn trước
    if (Length(FSegs) > 0) and (sg.B - sg.A < every / 4) then
      FSegs[High(FSegs)].B := sg.B
    else
      Insert(sg, FSegs, Length(FSegs));
    t := t + every;
  end;
  FSel := 0;
  FillList;
  Seek(0);
end;

procedure THlForm.ClearClick(Sender: TObject);
begin
  if not FFilling then
    FEdited := True;
  FSplit := nil;
  FSegs := nil;
  FMode := -1;
  SetMode(1);
end;

procedure THlForm.FormKey(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  // ô số đang gõ → để nguyên phím
  if (ActiveControl <> nil) and (ActiveControl is TCustomEdit) then
    Exit;
  case Key of
    VK_LEFT, VK_RIGHT:
      begin
        if ssCtrl in Shift then
          Seek(FPos + IfThen(Key = VK_LEFT, -1, 1) / FFps)
        else if ssShift in Shift then
          Seek(FPos + IfThen(Key = VK_LEFT, -5, 5))
        else
          Seek(FPos + IfThen(Key = VK_LEFT, -1, 1));
        Key := 0;
      end;
    VK_SPACE:
      begin
        PlayClick(nil);
        Key := 0;
      end;
    VK_I:
      begin
        SetStartClick(nil);
        Key := 0;
      end;
    VK_O:
      begin
        SetEndClick(nil);
        Key := 0;
      end;
    VK_S:
      if FMode = 1 then
      begin
        SplitAt(FPos);
        Key := 0;
      end;
  end;
end;

procedure THlForm.Tick(Sender: TObject);
var
  vf, dst: string;
  w, h: Integer;
begin
  // phân tích xong → gợi ý clip (chế độ Clip nổi bật) + vẽ đường sôi động
  if (FTh <> nil) and FTh.Done and (FTimer.Tag = 0) then
  begin
    FTimer.Tag := 1;
    if not FTh.Ok then
    begin
      LInfo.Font.Color := ClrDanger;
      LInfo.Caption := FTh.Err;
    end
    else if (FMode = 0) and (Length(FSegs) = 0) then
      Repick(nil);
    Bar.Invalidate;
  end;
  if (FTh <> nil) and not FTh.Done then
    LInfo.Caption := IfThen(FMode = 0, _('Đang phân tích độ ồn và chuyển cảnh… (video dài vài giờ mất 1–3 phút)'),
      _('Kéo thanh thời gian hoặc dùng ← → để tìm chỗ cắt, bấm Thêm (S) để đặt điểm cắt. Đang phân tích độ sôi động…'))
  else if FTh.Ok then
    LInfo.Caption := IfThen(FMode = 0,
      Format(_('Video dài %s · %d đoạn gợi ý (điểm so với phần còn lại của chính video). Kéo mép đoạn trên thanh thời gian để chỉnh.'),
        [TimeCode(FDur), Length(FSegs)]),
      Format(_('Video dài %s · %d đoạn. Kéo thanh thời gian / ← → để tìm chỗ cắt, Thêm (S) đặt điểm cắt, kéo mép đoạn để chỉnh.'),
        [TimeCode(FDur), Length(FSegs)]));
  // khung hình tại vị trí đang xem (một luồng một lúc; vị trí đổi trong lúc lấy → lấy tiếp)
  if (FFr <> nil) and FFr.Done then
  begin
    if FFr.Ok then
    try
      Img.Picture.LoadFromFile(FFr.Dst);
      FShown := FFr.T;
      FShownVF := FFr.VF;
      LPrev.Caption := Format(_('Khung hình tại %s (khung %d)'), [TimeCode(FFr.T), FrameAt(FFr.T, FFps)]);
    except
      Img.Picture.Clear;
    end
    else
      FShown := FFr.T;
    FreeAndNil(FFr);
  end;
  vf := PreviewVF;
  if (FFr = nil) and (FDur > 0) and ((Abs(FShown - FPos) > 0.001) or (vf <> FShownVF)) then
  begin
    // 2 file luân phiên: không ghi đè file đang hiện
    dst := FTmp + IfThen(FFr = nil, IfThen(Img.Tag = 0, 'a', 'b'), 'a') + '.png';
    Img.Tag := 1 - Img.Tag;
    w := Max(S(160), Img.Width);
    h := Max(S(120), Img.Height);
    FFr := TFrameThread.Create(True);
    FFr.Src := FFile;
    FFr.T := FPos;
    FFr.VF := vf;
    FFr.W := w;
    FFr.H := h;
    FFr.Dst := dst;
    FFr.FreeOnTerminate := False;
    FFr.Start;
  end;
end;

procedure THlForm.Repick(Sender: TObject);
var
  it: THighlights;
  i: Integer;
begin
  if Sender <> nil then
    FEdited := True;   // đổi số clip / độ dài
  if (FMode <> 0) or (FTh = nil) or not FTh.Done or not FTh.Ok then
    Exit;
  it := HlPick(FTh.Score, FTh.Loud, FTh.Scene, SCount.Value, SSec.Value);
  SetLength(FSegs, Length(it));
  for i := 0 to High(it) do
  begin
    FSegs[i] := Default(TSeg);
    FSegs[i].A := it[i].Start;
    FSegs[i].B := Min(FDur, it[i].Start + it[i].Len);
    if FDur <= 0 then
      FSegs[i].B := it[i].Start + it[i].Len;
    FSegs[i].Score := it[i].Score;
    FSegs[i].Why := HlReason(it[i]);
    FSegs[i].On_ := True;
  end;
  FSel := IfThen(Length(FSegs) > 0, 0, -1);
  FillList;
  if FSel >= 0 then
    Seek(FSegs[0].A + (FSegs[0].B - FSegs[0].A) / 2);
end;

procedure THlForm.DoExport(Sender: TObject);
begin
  Export(TComponent(Sender).Tag = 1);
end;

procedure THlForm.Export(Post: Boolean);
var
  k, n: Integer;
  spec, rule, nm, extra, base, title: string;
  del, dup: Boolean;
  one: TStringList;
begin
  n := ChosenCount;
  if n = 0 then
    Exit;
  rule := '';
  if Post and not PickUploadRule(Self, n, 0, rule, del, dup) then
    Exit;
  extra := ExtraSpec;
  base := ChangeFileExt(ExtractFileName(FFile), '');
  one := TStringList.Create;
  try
    one.Add(FFile);
    for k := 0 to High(FSegs) do
      if FSegs[k].On_ then
      begin
        spec := 'trim=' + FloatToStr(FSegs[k].A, DotFmt) + '-' + FloatToStr(FSegs[k].B, DotFmt);
        if extra <> '' then
          spec := spec + ';' + extra;
        if FMode = 0 then
        begin
          nm := base + Format(' - clip %d', [k + 1]);
          title := Format(_('%s – clip nổi bật %d'), [FTitle, k + 1]);
        end
        else
        begin
          nm := base + Format(' - %s %d', [_('phần'), k + 1]);
          title := Format(_('%s – phần %d'), [FTitle, k + 1]);
        end;
        JobMgr.AddProcess(one, spec, '', nm, IfThen(Post, rule, ''), title);
      end;
  finally
    one.Free;
  end;
  JobMgr.Tick;
  ModalResult := mrOk;
  Close;
end;

procedure ShowHighlights(AOwner: TComponent; const AFile, ATitle: string; AMode: Integer);
var
  f: THlForm;
begin
  if not FileExists(AFile) then
    Exit;
  f := THlForm.CreateHl(AOwner, AFile, IfThen(ATitle <> '', ATitle, ExtractFileName(AFile)), AMode);
  try
    f.ShowModal;
  finally
    f.Free;
  end;
end;

{ ---- trình cắt nhúng ---- }

function SegsText(const A: TSegs): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to High(A) do
    Result := Result + IfThen(Result <> '', '|', '') + FloatToStr(A[i].A, DotFmt) + '~' + FloatToStr(A[i].B, DotFmt) + '~' +
      IfThen(A[i].On_, '1', '0') + '~' + IntToStr(A[i].Score);
end;

function TextSegs(const T: string): TSegs;
var
  p, f: TStringArray;
  i: Integer;
begin
  Result := nil;
  if Trim(T) = '' then
    Exit;
  p := T.Split(['|']);
  for i := 0 to High(p) do
  begin
    f := p[i].Split(['~']);
    if Length(f) < 4 then
      Continue;
    SetLength(Result, Length(Result) + 1);
    with Result[High(Result)] do
    begin
      A := StrToFloatDef(f[0], 0, DotFmt);
      B := StrToFloatDef(f[1], 0, DotFmt);
      On_ := f[2] = '1';
      Score := StrToIntDef(f[3], -1);
      Why := '';
    end;
  end;
end;

function CutStateDefault: TCutState;
begin
  Result := Default(TCutState);
  Result.Mode := 0;
  Result.Count := 3;
  Result.Sec := 30;
end;

function CutStateText(const St: TCutState): string;
begin
  Result := Format('%d/%d/%d/%s/%s', [St.Mode, St.Count, St.Sec, St.Hl, St.Sp]);
end;

function CutEditorNew(AOwner: TComponent; AParent: TWinControl; const AFile: string; const St: TCutState): TForm;
var
  f: THlForm;
  c: TComponent;
begin
  f := THlForm.CreateHl(AOwner, AFile, ExtractFileName(AFile), St.Mode);
  f.FEmbedded := True;
  f.FFilling := True;
  try
    f.SCount.Value := EnsureRange(St.Count, 1, HL_MAX_COUNT);
    f.SSec.Value := EnsureRange(St.Sec, HL_MIN_SEC, HL_MAX_SEC);
  finally
    f.FFilling := False;
  end;
  f.FHlSegs := TextSegs(St.Hl);
  f.FSplit := TextSegs(St.Sp);
  f.FMode := -1;
  f.SetMode(St.Mode);
  f.FEdited := False;
  // nhúng: bỏ khung cửa sổ, nút chế độ (thẻ chọn ở trên lo), chân Xuất / Đóng (bước Xuất lo)
  c := f.FindComponent('PFoot');
  if c <> nil then
    TControl(c).Visible := False;
  f.BModeHl.Visible := False;
  f.BModeSp.Visible := False;
  f.PHl.Left := S(16);
  f.PSp.Left := S(16);
  f.BorderStyle := bsNone;
  // cỡ tối thiểu của hộp riêng (560 px cao) không áp khi nhúng – thẻ Xử lý video thấp hơn thì phần dưới (thanh thời gian,
  // Đặt đầu / Đặt cuối / Phát đoạn) bị đẩy khuất sau chân trang
  f.Constraints.MinWidth := 0;
  f.Constraints.MinHeight := 0;
  // gọn khi nhúng: tên video đã có ở "Đang chỉnh: …" phía trên → bỏ dòng tên, hàng tùy chọn và thanh thời gian thấp hơn
  c := f.FindComponent('LTitle');
  if c <> nil then
    TControl(c).Visible := False;
  c := f.FindComponent('PTop');
  if c <> nil then
    TControl(c).Height := S(28);
  f.LInfo.Top := S(4);
  c := f.FindComponent('PMode');
  if c <> nil then
    TControl(c).Height := S(42);
  f.Bar.Height := S(78);
  f.Parent := AParent;
  f.Align := alClient;
  f.Visible := True;
  Result := f;
end;

procedure CutEditorDock(F: TForm; Host: TWinControl);
var
  pr, pl, bd: TComponent;
begin
  if F = nil then
    Exit;
  pr := F.FindComponent('PRight');
  pl := F.FindComponent('PLeft');
  bd := F.FindComponent('PBody');
  if (pr = nil) or (pl = nil) or (bd = nil) then
    Exit;
  if Host <> nil then
  begin
    if TControl(pr).Parent <> Host then
    begin
      TControl(pr).Parent := Host;
      TControl(pr).Align := alClient;
    end;
    TControl(pl).Align := alClient;
  end
  else if TControl(pr).Parent <> TWinControl(bd) then
  begin
    TControl(pl).Align := alLeft;
    TControl(pl).Width := S(470);
    TControl(pr).Parent := TWinControl(bd);
    TControl(pr).Align := alClient;
  end;
end;

procedure CutEditorSetMode(F: TForm; M: Integer);
begin
  if F is THlForm then
    THlForm(F).SetMode(M);
end;

function CutEditorGet(F: TForm): TCutState;
var
  h: THlForm;
begin
  Result := CutStateDefault;
  if not (F is THlForm) then
    Exit;
  h := THlForm(F);
  Result.Mode := Max(0, h.FMode);
  Result.Count := h.SCount.Value;
  Result.Sec := h.SSec.Value;
  if h.FMode = 0 then
  begin
    Result.Hl := SegsText(h.FSegs);
    Result.Sp := SegsText(h.FSplit);
  end
  else
  begin
    Result.Hl := SegsText(h.FHlSegs);
    Result.Sp := SegsText(h.FSegs);
  end;
end;

function CutEditorEdited(F: TForm): Boolean;
begin
  Result := (F is THlForm) and THlForm(F).FEdited;
end;

procedure CutEditorSetSpec(F: TForm; const Spec: string);
begin
  if (F is THlForm) and (THlForm(F).FSpecOverride <> Spec) then
  begin
    THlForm(F).FSpecOverride := Spec;
    THlForm(F).FShown := -1;
  end;
end;

function CutChosen(const St: TCutState): TCutSegs;
var
  a: TSegs;
  i: Integer;
begin
  Result := nil;
  if St.Mode = 0 then
    a := TextSegs(St.Hl)
  else
    a := TextSegs(St.Sp);
  for i := 0 to High(a) do
    if a[i].On_ and (a[i].B > a[i].A) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)].A := a[i].A;
      Result[High(Result)].B := a[i].B;
    end;
end;

end.
