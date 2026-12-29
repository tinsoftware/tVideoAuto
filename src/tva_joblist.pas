{ tVideoAuto – danh sách việc dạng thẻ (Hàng đợi, kiểu xem "Thẻ"):
  ảnh bìa · tiêu đề đậm + nhãn · thanh tiến độ · dòng trạng thái · dòng lỗi (chỉ khi có lỗi) · nút thao tác bên phải.
  Tự vẽ (TCustomControl) – không phụ thuộc bảng gốc của hệ điều hành nên mỗi thẻ cao khác nhau được.
  Không đọc JobMgr: giao diện chụp dữ liệu vào TJobRow rồi gọi SetRows. }
unit tva_joblist;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, StrUtils, Math, Controls, Graphics, StdCtrls, Forms, ImgList, LCLType, LCLIntf, Types, tva_jobs;

type
  TRowAction = (raNone, raStop, raRetry, raOpen, raPrio, raDir, raLog, raBrowser, raCopy, raDelete, raWatch, raCut, raResume, raYouTube,
    raUpload, raEdit, raCheck, raToggle, raHighlight, raCover);
  TRowActions = array of TRowAction;

  TJobRow = record
    Id: Integer;
    Kind: TJobKind;
    State: TJobState;
    Title: string;
    KindHint: string;      // chú thích biểu tượng loại (Video / Livestream…)
    StateText: string;
    Info: string;          // kênh · dung lượng · còn lại…
    Right: string;         // tốc độ
    Err: string;           // lỗi đã dịch – trống = thẻ 1 dòng thông tin
    ErrHint: string;       // lỗi gốc (chú thích khi rê chuột)
    Badges: string;        // nhãn cách nhau '|' (VD "MP4 · 1080p|23.4 MB|tự động")
    Pct: Double;           // -1 = chưa biết
    Thumb: Integer;        // vị trí trong Thumbs (0 = chưa có ảnh)
    Live: Boolean;         // đang ghi live (màu đỏ)
    CanWatch: Boolean;     // kênh của video chưa có trong Kênh theo dõi → hiện nút "Theo dõi kênh này"
    CanCut: Boolean;       // live đang ghi → nút nhỏ "Cắt" (ghi tiếp sang file mới)
    CanHl: Boolean;        // live đã ghi xong, file còn → nút nhỏ "Cắt clip nổi bật"
    Hold: Boolean;         // đăng bị hoãn (nơi đăng giới hạn) – dòng Err màu cam "Chờ đăng lại lúc …" thay vì lỗi đỏ
    Held: Boolean;         // live đã dừng, kênh đang tạm hoãn ghi live → nút chính "Tiếp tục theo dõi"
    YouTube: Boolean;      // đã tải lên / đăng → nút nhỏ "Mở link đã đăng"
    UpCap: string;         // chữ nút chính khi mở link đã đăng ('' = "YouTube")
    NoFile: Boolean;       // file trên máy không còn (VD đã xóa sau khi tải lên) → nút chính mở YouTube
    // dùng cho Lịch sử / Kênh theo dõi (không phải việc trong hàng đợi)
    Header: Boolean;       // dòng tiêu đề nhóm: Title = tên nhóm, Info = số mục (bấm = chọn cả nhóm)
    Custom: Boolean;       // nút do giao diện chọn (Main / Minis) thay vì theo trạng thái việc
    Main: TRowAction;
    Minis: TRowActions;
    Icon: string;          // biểu tượng loại riêng ('' = theo Kind)
    NoBar: Boolean;        // không có thanh tiến độ – thay bằng dòng Sub
    Sub: string;
    Tint: TColor;          // màu riêng thay cho màu trạng thái (0 = theo State) – Lịch sử: mỗi dạng một màu
  end;
  TJobRows = array of TJobRow;
  TRowActionEvent = procedure(Sender: TObject; AId: Integer; Act: TRowAction) of object;

  { TJobList }

  TJobList = class(TCustomControl)
  private
    FRows: TJobRows;
    FTops: array of Integer;     // tọa độ y (nội dung) của từng thẻ
    FTotal: Integer;             // chiều cao nội dung
    FScroll: TScrollBar;
    FTop: Integer;               // đang cuộn tới
    FSel: array of Integer;      // id đang chọn
    FAnchor: Integer;            // id mốc cho Shift+bấm
    FFocus: Integer;             // id dòng đang trỏ (bàn phím)
    FHoverBtn: Integer;          // id thẻ có nút đang rê chuột
    FHoverMini, FHoverMiniK: Integer;  // id thẻ + vị trí nút nhỏ đang rê chuột
    FHintKey: string;
    FThumbs: TCustomImageList;
    FEmpty: string;
    FOnAction: TRowActionEvent;
    FOnSelChange: TNotifyEvent;
    procedure Relayout;
    procedure ScrollChange(Sender: TObject);
    function RowH(const R: TJobRow): Integer;
    function IndexOfId(AId: Integer): Integer;
    function RowAt(Y: Integer): Integer;
    function CardRect(I: Integer): TRect;
    function BtnRect(I: Integer): TRect;
    function KindRect(I: Integer): TRect;
    function ErrRect(I: Integer): TRect;
    function ActOf(const R: TJobRow): TRowAction;
    function MiniActs(const R: TJobRow): TRowActions;
    function MiniRect(I, K: Integer): TRect;
    function MiniAt(I, X, Y: Integer): Integer;
    procedure SetTop(V: Integer);
    procedure SelOnly(AId: Integer);
    procedure SelRange(AFrom, ATo: Integer);
    procedure ToggleSel(AId: Integer);
    procedure SelChanged;
    procedure EnsureVisible(I: Integer);
    procedure DrawCard(I: Integer);
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseLeave; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure SetRows(const R: TJobRows);
    function IsSelected(AId: Integer): Boolean;
    function SelectedIds: TIntegerDynArray;   // theo thứ tự hiển thị
    function SelCount: Integer;
    function FirstSelected: Integer;          // id, -1 nếu chưa chọn
    procedure SelectFirst;
    procedure SelectIds(const Ids: array of Integer);
    procedure SelectAll;
    procedure ClearSel;
    property Thumbs: TCustomImageList read FThumbs write FThumbs;
    property EmptyText: string read FEmpty write FEmpty;
    property OnAction: TRowActionEvent read FOnAction write FOnAction;
    property OnSelChange: TNotifyEvent read FOnSelChange write FOnSelChange;
    property OnDblClick;
    property PopupMenu;
  end;

implementation

uses
  tva_ui, tva_i18n, tva_brand;

const
  GAP = 6;          // khoảng cách giữa 2 thẻ (trước S())
  PAD = 10;
  BASE_H = 88;      // thẻ không lỗi
  ERR_H = 20;       // thêm 1 dòng lỗi
  HEAD_H = 30;      // dòng tiêu đề nhóm

constructor TJobList.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque];
  DoubleBuffered := True;
  TabStop := True;
  Color := HexToColor('#F1F5F9');
  FAnchor := -1;
  FFocus := -1;
  FHoverBtn := -1;
  FHoverMini := -1;
  FScroll := TScrollBar.Create(Self);
  FScroll.Parent := Self;
  FScroll.Kind := sbVertical;
  FScroll.Align := alRight;
  FScroll.Visible := False;
  FScroll.OnChange := @ScrollChange;
  ShowHint := True;
end;

function TJobList.RowH(const R: TJobRow): Integer;
begin
  if R.Header then
    Exit(S(HEAD_H));
  Result := S(BASE_H) + IfThen(R.Err <> '', S(ERR_H), 0);
end;

procedure TJobList.Relayout;
var
  i, y: Integer;
  vis: Boolean;
begin
  SetLength(FTops, Length(FRows));
  y := S(GAP);
  for i := 0 to High(FRows) do
  begin
    FTops[i] := y;
    Inc(y, RowH(FRows[i]) + S(GAP));
  end;
  FTotal := y;
  vis := FTotal > ClientHeight;
  FScroll.Visible := vis;
  if vis then
  begin
    FScroll.Min := 0;
    FScroll.Max := FTotal;
    FScroll.PageSize := Max(1, ClientHeight);
    FScroll.LargeChange := Max(1, ClientHeight - S(40));
    FScroll.SmallChange := S(40);
  end;
  SetTop(FTop);
end;

procedure TJobList.SetTop(V: Integer);
begin
  V := EnsureRange(V, 0, Max(0, FTotal - ClientHeight));
  if V <> FTop then
  begin
    FTop := V;
    Invalidate;
  end;
  if FScroll.Visible and (FScroll.Position <> FTop) then
    FScroll.Position := FTop;
end;

procedure TJobList.ScrollChange(Sender: TObject);
begin
  SetTop(FScroll.Position);
end;

procedure TJobList.Resize;
begin
  inherited Resize;
  Relayout;
  Invalidate;
end;

procedure TJobList.SetRows(const R: TJobRows);
var
  i, k: Integer;
  keep: array of Integer;
begin
  FRows := Copy(R);
  // bỏ chọn các việc không còn trong danh sách
  keep := nil;
  for k in FSel do
    if IndexOfId(k) >= 0 then
      keep := Concat(keep, [k]);
  i := Length(FSel);
  FSel := keep;
  Relayout;
  Invalidate;
  if i <> Length(FSel) then
    SelChanged;
end;

function TJobList.IndexOfId(AId: Integer): Integer;
var
  i: Integer;
begin
  for i := 0 to High(FRows) do
    if FRows[i].Id = AId then
      Exit(i);
  Result := -1;
end;

function TJobList.RowAt(Y: Integer): Integer;
var
  i, cy: Integer;
begin
  cy := Y + FTop;
  for i := 0 to High(FRows) do
    if (cy >= FTops[i]) and (cy < FTops[i] + RowH(FRows[i])) then
      Exit(i);
  Result := -1;
end;

function TJobList.CardRect(I: Integer): TRect;
var
  w: Integer;
begin
  w := ClientWidth - IfThen(FScroll.Visible, FScroll.Width, 0);
  Result := Rect(S(8), FTops[I] - FTop, w - S(8), FTops[I] - FTop + RowH(FRows[I]));
end;

function TJobList.BtnRect(I: Integer): TRect;
var
  c: TRect;
begin
  c := CardRect(I);
  Result := Rect(c.Right - S(PAD) - S(IfThen(ActOf(FRows[I]) = raResume, IfThen(FRows[I].Custom, 128, 168), 108)), c.Top + (S(BASE_H) - S(34)) div 2, c.Right - S(PAD), c.Top + (S(BASE_H) + S(34)) div 2);
end;

function TJobList.KindRect(I: Integer): TRect;
var
  c: TRect;
  x: Integer;
begin
  c := CardRect(I);
  x := c.Left + S(PAD) + S(128) + S(12);
  Result := Rect(x, c.Top + S(10), x + S(18), c.Top + S(28));
end;

function TJobList.ErrRect(I: Integer): TRect;
var
  c: TRect;
begin
  c := CardRect(I);
  Result := Rect(KindRect(I).Left, c.Top + S(BASE_H) - S(12), BtnRect(I).Left - S(12), c.Bottom - S(4));
end;

function TJobList.ActOf(const R: TJobRow): TRowAction;
begin
  if R.Header then
    Exit(raNone);
  if R.Custom then
    Exit(R.Main);
  if R.Held and (R.State in [jsDone, jsFailed, jsStopped, jsSkipped]) then
    Exit(raResume);
  case R.State of
    jsQueued, jsRunning, jsWaiting, jsProcessing, jsUploading: Result := raStop;
    jsFailed, jsStopped, jsSkipped: Result := raRetry;
    jsDone: if R.YouTube and R.NoFile then Result := raYouTube else Result := raOpen;
  else
    Result := raNone;
  end;
end;

{ nút nhỏ dưới thanh tiến độ (thao tác phụ theo trạng thái; nút chính vẫn ở bên phải) }
function TJobList.MiniActs(const R: TJobRow): TRowActions;
begin
  if R.Header then
    Exit(nil);
  if R.Custom then
    Exit(R.Minis);
  case R.State of
    jsQueued: Result := [raPrio, raBrowser, raCopy, raDelete];
    jsDone: Result := [raDir, raLog, raBrowser, raCopy, raDelete];
  else
    Result := [raLog, raBrowser, raCopy, raDelete];
  end;
  if R.CanWatch then
    Insert(raWatch, Result, Length(Result) - 3);
  if R.CanCut then
    Insert(raCut, Result, 0);
  if R.CanHl then
    Insert(raHighlight, Result, 0);
  if R.YouTube and (ActOf(R) <> raYouTube) then
    Insert(raYouTube, Result, 0);
end;

function MiniIcon(A: TRowAction): string;
begin
  case A of
    raPrio: Result := 'zap';
    raDir: Result := 'folder-open';
    raLog: Result := 'file-text';
    raBrowser: Result := 'external-link';
    raCopy: Result := 'copy';
    raDelete: Result := 'trash-2';
    raWatch: Result := 'radio';
    raCut: Result := 'scissors';
    raYouTube: Result := 'square-play';
    raUpload: Result := 'file-up';
    raEdit: Result := 'pencil';
    raCheck: Result := 'scan-search';
    raToggle: Result := 'power';
    raOpen: Result := 'play';
    raResume: Result := 'radio';
    raHighlight: Result := 'clapperboard';
    raCover: Result := 'image';
  else
    Result := '';
  end;
end;

function MiniHint(A: TRowAction): string;
begin
  case A of
    raPrio: Result := _('Tải ngay (không chờ lượt)');
    raDir: Result := _('Mở thư mục');
    raLog: Result := _('Nhật ký');
    raBrowser: Result := _('Mở trong trình duyệt');
    raCopy: Result := _('Sao chép link');
    raDelete: Result := _('Xóa khỏi danh sách');
    raWatch: Result := _('Theo dõi kênh này');
    raCut: Result := _('Cắt: kết thúc file đang ghi và ghi tiếp ngay sang file mới');
    raYouTube: Result := _('Mở link đã đăng');
    raUpload: Result := _('Tải lên / đăng (YouTube, Vimeo, Telegram…)');
    raEdit: Result := _('Sửa');
    raCheck: Result := _('Kiểm tra ngay');
    raToggle: Result := _('Bật / tắt');
    raOpen: Result := _('Mở file');
    raResume: Result := _('Tiếp tục theo dõi live');
    raHighlight: Result := _('Cắt clip nổi bật (tự tìm đoạn hay)…');
    raCover: Result := _('Xem / lưu ảnh bìa đã đăng');
  else
    Result := '';
  end;
end;

{ xếp từ phải sang, nút Xóa cách xa hơn một chút }
function TJobList.MiniRect(I, K: Integer): TRect;
var
  a: TRowActions;
  x, j, bw: Integer;
  c: TRect;
begin
  c := CardRect(I);
  a := MiniActs(FRows[I]);
  bw := S(30);
  x := BtnRect(I).Left - S(14);
  for j := High(a) downto K do
  begin
    if (j < High(a)) and (a[j + 1] = raDelete) then
      Dec(x, S(8));
    Dec(x, bw);
    if j > K then
      Dec(x, S(2));
  end;
  Result := Rect(x, c.Top + S(48), x + bw, c.Top + S(74));
end;

function TJobList.MiniAt(I, X, Y: Integer): Integer;
var
  k: Integer;
begin
  for k := 0 to High(MiniActs(FRows[I])) do
    if PtInRect(MiniRect(I, k), Point(X, Y)) then
      Exit(k);
  Result := -1;
end;

function StateColor(const R: TJobRow): TColor;
begin
  if R.Tint <> 0 then
    Exit(R.Tint);
  case R.State of
    jsRunning: if R.Live then Result := HexToColor(HexLive) else Result := ClrPrimary;
    jsProcessing, jsUploading: Result := ClrPrimary;
    jsWaiting: Result := ClrWarn;
    jsDone: Result := ClrOk;
    jsFailed: Result := ClrDanger;
  else
    Result := ClrMuted;
  end;
end;

function KindIcon(K: TJobKind): string;
begin
  case K of
    jkLive: Result := 'radio';
    jkPlaylist: Result := 'list-video';
    jkProcess: Result := 'wand-sparkles';
    jkUpload: Result := 'file-up';
  else
    Result := 'play';
  end;
end;

{ cắt chuỗi cho vừa bề rộng (thêm "…") }
function Fit(Cv: TCanvas; const T: string; W: Integer): string;
var
  u: UnicodeString;
  n: Integer;
begin
  Result := SafeSym(T);   // mũi tên → thành › (phông Exo 2 không có – ô vuông)
  if (W <= 0) or (Cv.TextWidth(Result) <= W) then
    Exit;
  u := UnicodeString(Result);
  n := Length(u);
  while (n > 1) and (Cv.TextWidth(string(Copy(u, 1, n)) + '…') > W) do
    Dec(n, Max(1, n div 12));
  Result := string(Copy(u, 1, Max(1, n))) + '…';
end;

procedure TJobList.DrawCard(I: Integer);
var
  cv: TCanvas;
  r: TJobRow;
  c, b, tr: TRect;
  x, y, w, tx, bw, k: Integer;
  sel: Boolean;
  parts: TStringArray;
  t, cap, ic: string;
  bmp: TBitmap;
  act: TRowAction;
  minis: TRowActions;
  mr: TRect;
  mx: Integer;
begin
  cv := Canvas;
  r := FRows[I];
  c := CardRect(I);
  if (c.Bottom < 0) or (c.Top > ClientHeight) then
    Exit;
  if r.Header then
  begin
    cv.Brush.Style := bsClear;
    cv.Font.Name := UIFontHead;
    cv.Font.Size := FS(10);
    cv.Font.Style := [fsBold];
    cv.Font.Color := ClrInk;
    y := c.Bottom - S(6) - cv.TextHeight('Ág');  {noi18n}
    cv.TextOut(c.Left + S(4), y, r.Title);
    x := c.Left + S(4) + cv.TextWidth(r.Title) + S(10);
    cv.Font.Name := UIFontBody;
    cv.Font.Size := FS(9);
    cv.Font.Style := [];
    cv.Font.Color := ClrMuted;
    cv.TextOut(x, y + S(1), r.Info);
    cv.Pen.Color := ClrLine;
    x := x + cv.TextWidth(r.Info) + S(10);
    cv.Line(x, (y + c.Bottom) div 2 - S(1), c.Right, (y + c.Bottom) div 2 - S(1));
    cv.Brush.Style := bsSolid;
    Exit;
  end;
  ic := IfThen(r.Icon <> '', r.Icon, KindIcon(r.Kind));
  sel := IsSelected(r.Id);
  // khung thẻ
  cv.Pen.Width := 1;
  if sel then
  begin
    cv.Brush.Color := HexToColor('#EFF6FF');
    cv.Pen.Color := ClrPrimary;
  end
  else
  begin
    cv.Brush.Color := clWhite;
    cv.Pen.Color := ClrLine;
  end;
  cv.RoundRect(c.Left, c.Top, c.Right, c.Bottom, S(10), S(10));
  // vạch màu trạng thái bên trái
  cv.Brush.Color := StateColor(r);
  cv.Pen.Color := cv.Brush.Color;
  cv.FillRect(Rect(c.Left + 1, c.Top + S(8), c.Left + S(4), c.Bottom - S(8)));
  // ảnh bìa (16:9) hoặc ô có biểu tượng loại
  tr := Rect(c.Left + S(PAD), c.Top + (S(BASE_H) - S(72)) div 2, c.Left + S(PAD) + S(128), c.Top + (S(BASE_H) + S(72)) div 2);
  if (FThumbs <> nil) and (r.Thumb > 0) and (r.Thumb < FThumbs.Count) then
  begin
    bmp := TBitmap.Create;
    try
      FThumbs.GetBitmap(r.Thumb, bmp);
      cv.StretchDraw(tr, bmp);
    finally
      bmp.Free;
    end;
  end
  else
  begin
    cv.Brush.Color := HexToColor('#E2E8F0');
    cv.Pen.Color := cv.Brush.Color;
    cv.RoundRect(tr.Left, tr.Top, tr.Right, tr.Bottom, S(8), S(8));
    DrawIcon(cv, ic, 'D', (tr.Left + tr.Right - S(32)) div 2, (tr.Top + tr.Bottom - S(32)) div 2, S(32));
  end;
  b := BtnRect(I);
  x := KindRect(I).Left;
  w := b.Left - S(14) - x;
  // dòng 1: biểu tượng loại + tiêu đề đậm + nhãn
  DrawIcon(cv, ic, 'D', x, c.Top + S(10), S(16));
  cv.Brush.Style := bsClear;
  cv.Font.Name := UIFontBody;
  cv.Font.Size := FS(8);
  cv.Font.Style := [];
  parts := r.Badges.Split(['|']);
  // nhãn xếp từ phải sang
  tx := x + S(22) + w - S(22);
  for k := High(parts) downto 0 do
  begin
    t := Trim(parts[k]);
    if t = '' then
      Continue;
    bw := cv.TextWidth(t) + S(12);
    if tx - bw < x + S(22) + S(120) then
      Break;
    Dec(tx, bw);
    cv.Brush.Style := bsSolid;
    cv.Brush.Color := HexToColor('#F1F5F9');
    cv.Pen.Color := ClrLine;
    cv.RoundRect(tx, c.Top + S(9), tx + bw, c.Top + S(27), S(6), S(6));
    cv.Brush.Style := bsClear;
    cv.Font.Color := ClrMuted;
    cv.TextOut(tx + S(6), c.Top + S(10), t);
    Dec(tx, S(6));
  end;
  cv.Font.Size := FS(10);
  cv.Font.Style := [fsBold];
  cv.Font.Color := ClrInk;
  cv.TextOut(x + S(22), c.Top + S(8), Fit(cv, r.Title, tx - (x + S(22)) - S(8)));
  // dòng 2: thanh tiến độ (hoặc dòng phụ)
  y := c.Top + S(38);
  if r.NoBar then
  begin
    cv.Font.Size := FS(9);
    cv.Font.Style := [];
    cv.Font.Color := ClrMuted;
    cv.TextOut(x, c.Top + S(30), Fit(cv, r.Sub, w));
  end
  else
  begin
  cv.Brush.Style := bsSolid;
  cv.Brush.Color := HexToColor('#E2E8F0');
  cv.FillRect(Rect(x, y, x + w, y + S(5)));
  if r.State = jsDone then
    k := w
  else if r.Pct >= 0 then
    k := Round(w * Min(100, r.Pct) / 100)
  else if r.State in [jsRunning, jsProcessing, jsUploading] then
    k := w div 6 + Integer((GetTickCount64 div 40) mod QWord(Max(1, w - w div 6)))   // chưa biết tổng → vạch chạy
  else
    k := 0;
  if k > 0 then
  begin
    cv.Brush.Color := StateColor(r);
    if (r.Pct < 0) and (r.State in [jsRunning, jsProcessing, jsUploading]) then
      cv.FillRect(Rect(x + k - w div 6, y, x + k, y + S(5)))
    else
      cv.FillRect(Rect(x, y, x + k, y + S(5)));
  end;
  end;
  // dòng 3: trạng thái (màu) · thông tin … tốc độ bên phải
  cv.Brush.Style := bsClear;
  cv.Font.Size := FS(9);
  y := c.Top + S(52);
  cv.Font.Style := [fsBold];
  cv.Font.Color := StateColor(r);
  cv.TextOut(x, y, r.StateText);
  tx := x + cv.TextWidth(r.StateText);
  cv.Font.Style := [];
  cv.Font.Color := ClrMuted;
  minis := MiniActs(r);
  mx := MiniRect(I, 0).Left - S(12);   // chữ dừng trước hàng nút nhỏ
  bw := 0;
  if r.Right <> '' then
  begin
    bw := cv.TextWidth(r.Right);
    cv.TextOut(mx - bw, y, r.Right);
  end;
  if r.Info <> '' then
    cv.TextOut(tx, y, Fit(cv, '  ·  ' + r.Info, mx - bw - S(12) - tx));
  // hàng nút nhỏ
  for k := 0 to High(minis) do
  begin
    mr := MiniRect(I, k);
    if (FHoverMini = r.Id) and (FHoverMiniK = k) then
    begin
      cv.Brush.Style := bsSolid;
      if minis[k] = raDelete then
        cv.Brush.Color := HexToColor('#FEE2E2')
      else
        cv.Brush.Color := HexToColor('#E2E8F0');
      cv.Pen.Color := cv.Brush.Color;
      cv.RoundRect(mr.Left, mr.Top, mr.Right, mr.Bottom, S(8), S(8));
    end;
    if (minis[k] = raDelete) and (FHoverMini = r.Id) and (FHoverMiniK = k) then
      DrawIcon(cv, 'trash-2', 'R', (mr.Left + mr.Right - S(16)) div 2, (mr.Top + mr.Bottom - S(16)) div 2, S(16))
    else
      DrawIcon(cv, MiniIcon(minis[k]), 'D', (mr.Left + mr.Right - S(16)) div 2, (mr.Top + mr.Bottom - S(16)) div 2, S(16));
  end;
  cv.Brush.Style := bsClear;
  // dòng lỗi
  if r.Err <> '' then
  begin
    // biểu tượng Lucide thay ký tự ⚠ (phông Exo 2 không có – ô vuông trên Windows)
    if r.Hold then
    begin
      cv.Font.Color := ClrWarn;
      DrawIcon(cv, 'calendar-clock', 'G', x, c.Top + S(BASE_H) - S(12) + (cv.TextHeight('Ág') - S(16)) div 2, S(16));  {noi18n}
    end
    else
    begin
      cv.Font.Color := ClrDanger;
      DrawIcon(cv, 'triangle-alert', 'R', x, c.Top + S(BASE_H) - S(12) + (cv.TextHeight('Ág') - S(16)) div 2, S(16));  {noi18n}
    end;
    cv.TextOut(x + S(20), c.Top + S(BASE_H) - S(12), Fit(cv, r.Err, w - S(20)));
  end;
  // nút thao tác
  act := ActOf(r);
  if act <> raNone then
  begin
    case act of
      raStop: begin cap := _('Dừng'); ic := 'square'; end;
      raRetry: if r.Hold then begin cap := _('Đăng ngay'); ic := 'send'; end else begin cap := _('Tải lại'); ic := 'refresh-cw'; end;
      raResume: begin cap := _('Tiếp tục theo dõi'); ic := 'radio'; end;
      raYouTube: begin cap := IfThen(r.UpCap <> '', r.UpCap, 'YouTube'); ic := 'square-play'; end;
      raUpload: begin cap := _('Tải lên'); ic := 'file-up'; end;
      raEdit: begin cap := _('Sửa'); ic := 'pencil'; end;
      raCheck: begin cap := _('Kiểm tra'); ic := 'scan-search'; end;
      raToggle: begin cap := _('Bật lại'); ic := 'power'; end;
    else
      begin cap := _('Mở file'); ic := 'play'; end;
    end;
    cv.Brush.Style := bsSolid;
    if (((act = raRetry) and (r.State = jsFailed)) or (act = raResume)) then
    begin
      cv.Brush.Color := ClrPrimary;
      cv.Pen.Color := ClrPrimary;
    end
    else
    begin
      cv.Brush.Color := IfThen(FHoverBtn = r.Id, HexToColor('#E2E8F0'), clWhite);
      cv.Pen.Color := ClrLine;
    end;
    cv.RoundRect(b.Left, b.Top, b.Right, b.Bottom, S(17), S(17));
    cv.Font.Name := UIFontHead;
    cv.Font.Size := FS(9);
    cv.Font.Style := [];
    cv.Font.Color := IfThen((((act = raRetry) and (r.State = jsFailed)) or (act = raResume)), clWhite, ClrInk);
    bw := S(16) + S(6) + cv.TextWidth(cap);
    tx := (b.Left + b.Right - bw) div 2;
    DrawIcon(cv, ic, IfThen((((act = raRetry) and (r.State = jsFailed)) or (act = raResume)), 'W', 'D')[1], tx, (b.Top + b.Bottom - S(16)) div 2, S(16));
    cv.Brush.Style := bsClear;
    cv.TextOut(tx + S(22), (b.Top + b.Bottom - cv.TextHeight(cap)) div 2, cap);
  end;
  cv.Brush.Style := bsSolid;
end;

procedure TJobList.Paint;
var
  i: Integer;
begin
  Canvas.Brush.Color := Color;
  Canvas.FillRect(ClientRect);
  if Length(FRows) = 0 then
  begin
    Canvas.Font.Name := UIFontBody;
    Canvas.Font.Size := FS(10);
    Canvas.Font.Color := ClrMuted;
    Canvas.Brush.Style := bsClear;
    Canvas.TextOut((ClientWidth - Canvas.TextWidth(FEmpty)) div 2, S(40), FEmpty);
    Canvas.Brush.Style := bsSolid;
    Exit;
  end;
  for i := 0 to High(FRows) do
    DrawCard(i);
end;

{ ---------- chọn ---------- }

function TJobList.IsSelected(AId: Integer): Boolean;
var
  k: Integer;
begin
  for k in FSel do
    if k = AId then
      Exit(True);
  Result := False;
end;

function TJobList.SelectedIds: TIntegerDynArray;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to High(FRows) do
    if IsSelected(FRows[i].Id) then
      Result := Concat(Result, [FRows[i].Id]);
end;

function TJobList.SelCount: Integer;
begin
  Result := Length(FSel);
end;

function TJobList.FirstSelected: Integer;
var
  a: TIntegerDynArray;
begin
  a := SelectedIds;
  if Length(a) > 0 then
    Result := a[0]
  else
    Result := -1;
end;

procedure TJobList.SelChanged;
begin
  Invalidate;
  if Assigned(FOnSelChange) then
    FOnSelChange(Self);
end;

procedure TJobList.SelOnly(AId: Integer);
begin
  FSel := nil;
  if AId >= 0 then
    FSel := Concat(FSel, [AId]);
  FAnchor := AId;
  FFocus := AId;
  SelChanged;
end;

procedure TJobList.ClearSel;
begin
  SelOnly(-1);
end;

procedure TJobList.SelectFirst;
var
  i: Integer;
begin
  for i := 0 to High(FRows) do
    if not FRows[i].Header then
    begin
      SelOnly(FRows[i].Id);
      Exit;
    end;
end;

procedure TJobList.SelectIds(const Ids: array of Integer);
var
  k: Integer;
begin
  FSel := nil;
  for k in Ids do
    if IndexOfId(k) >= 0 then
      FSel := Concat(FSel, [k]);
  if Length(FSel) > 0 then
  begin
    FAnchor := FSel[0];
    FFocus := FSel[0];
    EnsureVisible(IndexOfId(FSel[0]));
  end;
  SelChanged;
end;

procedure TJobList.SelectAll;
var
  i: Integer;
begin
  FSel := nil;
  for i := 0 to High(FRows) do
    if not FRows[i].Header then
      FSel := Concat(FSel, [FRows[i].Id]);
  SelChanged;
end;

procedure TJobList.ToggleSel(AId: Integer);
var
  k: Integer;
  keep: array of Integer;
begin
  if IsSelected(AId) then
  begin
    keep := nil;
    for k in FSel do
      if k <> AId then
        keep := Concat(keep, [k]);
    FSel := keep;
  end
  else
    FSel := Concat(FSel, [AId]);
  FAnchor := AId;
  FFocus := AId;
  SelChanged;
end;

procedure TJobList.SelRange(AFrom, ATo: Integer);
var
  a, b, i: Integer;
begin
  a := IndexOfId(AFrom);
  b := IndexOfId(ATo);
  if a < 0 then
    a := b;
  if b < 0 then
    Exit;
  FSel := nil;
  for i := Min(a, b) to Max(a, b) do
    if not FRows[i].Header then
      FSel := Concat(FSel, [FRows[i].Id]);
  FFocus := ATo;
  SelChanged;
end;

procedure TJobList.EnsureVisible(I: Integer);
var
  c: TRect;
begin
  if (I < 0) or (I > High(FRows)) then
    Exit;
  c := CardRect(I);
  if c.Top < 0 then
    SetTop(FTops[I] - S(GAP))
  else if c.Bottom > ClientHeight then
    SetTop(FTops[I] + RowH(FRows[I]) + S(GAP) - ClientHeight);
end;

{ ---------- chuột & bàn phím ---------- }

procedure TJobList.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  i, k: Integer;
begin
  inherited MouseDown(Button, Shift, X, Y);
  if CanFocus then
    SetFocus;
  i := RowAt(Y);
  if i < 0 then
  begin
    if Button = mbLeft then
      ClearSel;
    Exit;
  end;
  if FRows[i].Header then
  begin
    // bấm tiêu đề nhóm → chọn mọi mục trong nhóm
    if Button = mbLeft then
    begin
      FSel := nil;
      k := i + 1;
      while (k <= High(FRows)) and not FRows[k].Header do
      begin
        FSel := Concat(FSel, [FRows[k].Id]);
        Inc(k);
      end;
      if Length(FSel) > 0 then
      begin
        FAnchor := FSel[0];
        FFocus := FSel[0];
      end;
      SelChanged;
    end;
    Exit;
  end;
  k := MiniAt(i, X, Y);
  if (Button = mbLeft) and (k >= 0) then
  begin
    SelOnly(FRows[i].Id);
    if Assigned(FOnAction) then
      FOnAction(Self, FRows[i].Id, MiniActs(FRows[i])[k]);
    Exit;
  end;
  if (Button = mbLeft) and PtInRect(BtnRect(i), Point(X, Y)) and (ActOf(FRows[i]) <> raNone) then
  begin
    if not IsSelected(FRows[i].Id) then
      SelOnly(FRows[i].Id);
    if Assigned(FOnAction) then
      FOnAction(Self, FRows[i].Id, ActOf(FRows[i]));
    Exit;
  end;
  if Button = mbRight then
  begin
    // chuột phải vào thẻ chưa chọn → chọn thẻ đó trước khi hiện menu
    if not IsSelected(FRows[i].Id) then
      SelOnly(FRows[i].Id);
    Exit;
  end;
  if ssShift in Shift then
    SelRange(FAnchor, FRows[i].Id)
  else if ssCtrl in Shift then
    ToggleSel(FRows[i].Id)
  else
    SelOnly(FRows[i].Id);
end;

procedure TJobList.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  i, hb, hm, mk: Integer;
  key, h: string;
begin
  inherited MouseMove(Shift, X, Y);
  i := RowAt(Y);
  if (i >= 0) and FRows[i].Header then
    i := -1;
  hb := -1;
  hm := -1;
  mk := -1;
  key := '';
  h := '';
  if i >= 0 then
  begin
    mk := MiniAt(i, X, Y);
    if mk >= 0 then
    begin
      hm := FRows[i].Id;
      key := 'm' + IntToStr(hm) + '.' + IntToStr(mk);
      h := MiniHint(MiniActs(FRows[i])[mk]);
    end
    else if PtInRect(BtnRect(i), Point(X, Y)) and (ActOf(FRows[i]) <> raNone) then
      hb := FRows[i].Id
    else if PtInRect(KindRect(i), Point(X, Y)) then
    begin
      key := 'k' + IntToStr(FRows[i].Id);
      h := FRows[i].KindHint;
    end
    else if (FRows[i].Err <> '') and PtInRect(ErrRect(i), Point(X, Y)) then
    begin
      key := 'e' + IntToStr(FRows[i].Id);
      h := FRows[i].ErrHint;
    end;
  end;
  if (hb <> FHoverBtn) or (hm <> FHoverMini) or (mk <> FHoverMiniK) then
  begin
    FHoverBtn := hb;
    FHoverMini := hm;
    FHoverMiniK := mk;
    Invalidate;
  end;
  Cursor := IfThen((hb >= 0) or (hm >= 0), crHandPoint, crDefault);
  if key <> FHintKey then
  begin
    FHintKey := key;
    Application.CancelHint;
    Hint := h;
  end;
end;

procedure TJobList.MouseLeave;
begin
  inherited MouseLeave;
  if (FHoverBtn >= 0) or (FHoverMini >= 0) then
  begin
    FHoverBtn := -1;
    FHoverMini := -1;
    Invalidate;
  end;
end;

function TJobList.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  SetTop(FTop - WheelDelta * S(60) div 120);
  Result := True;
end;

procedure TJobList.KeyDown(var Key: Word; Shift: TShiftState);
var
  i, n: Integer;
begin
  inherited KeyDown(Key, Shift);
  if Length(FRows) = 0 then
    Exit;
  i := IndexOfId(FFocus);
  n := i;
  case Key of
    VK_UP: n := Max(0, i - 1);
    VK_DOWN: n := Min(High(FRows), i + 1);
    VK_HOME: n := 0;
    VK_END: n := High(FRows);
    VK_PRIOR: n := Max(0, i - 4);
    VK_NEXT: n := Min(High(FRows), i + 4);
    VK_A:
      if ssCtrl in Shift then
      begin
        SelectAll;
        Key := 0;
        Exit;
      end
      else
        Exit;
  else
    Exit;
  end;
  if n < 0 then
    n := 0;
  // bỏ qua dòng tiêu đề nhóm
  while (n <= High(FRows)) and FRows[n].Header do
    if ((Key = VK_UP) or (Key = VK_PRIOR) or (Key = VK_END)) and (n > 0) then
      Dec(n)
    else
      Inc(n);
  if n > High(FRows) then
  begin
    n := High(FRows);
    while (n > 0) and FRows[n].Header do
      Dec(n);
  end;
  if FRows[n].Header then
    Exit;
  if ssShift in Shift then
    SelRange(FAnchor, FRows[n].Id)
  else
    SelOnly(FRows[n].Id);
  EnsureVisible(n);
  Key := 0;
end;

end.
