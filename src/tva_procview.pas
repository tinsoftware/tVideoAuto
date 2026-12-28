{ tVideoAuto – khung "Xem trước kết quả" của thẻ Xử lý video.
  Cho file đang chọn + chuỗi xử lý hiện tại:
  - Khung GỐC tại vị trí đang xem, vẽ vùng cắt khung (crop) – phần bị bỏ tô mờ.
  - Khung KẾT QUẢ: chính ffmpeg dựng một khung qua cùng chuỗi bộ lọc hình (đúng như khi xử lý thật).
  - Thanh thời gian: cả video gốc, đoạn giữ lại (trim), các phần (split), điểm đầu / cuối kèm mã thời gian + số khung;
    bấm / kéo để xem khung khác. Phím ← → lùi / tới 1 khung.
  - Diễn giải từng bước (kích thước trước → sau, bỏ bao nhiêu px, thời lượng, nén lại hay giữ nguyên luồng…).
  Đọc thông tin & lấy khung chạy ở luồng nền; giao diện hỏi kết quả bằng bộ đếm giờ riêng (không gọi ngược vào giao diện). }
unit tva_procview;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Controls, Graphics, ExtCtrls, StdCtrls, Forms, LCLType, tva_proc, tva_ui;

type
  { luồng nền: đọc thông tin (Probe) hoặc lấy 2 khung (gốc + kết quả) }
  TPreviewWorker = class(TThread)
  public
    Src, VF, SrcPng, OutPng: string;
    T: Double;
    Probe, WantOut: Boolean;
    Info: TMediaInfo;
    SrcOk, OutOk: Boolean;
    Err: string;
    procedure Execute; override;
  end;

  { TProcPreview }
  TProcPreview = class(TCustomControl)
  private
    FFile: string;
    FSteps: TProcSteps;
    FInfo: TMediaInfo;
    FPlan: TProcPlan;
    FTime: Double;           // vị trí đang xem trên video gốc (giây)
    FTimeSet: Boolean;
    FTestTime: Double;
    FImgSrc, FImgOut: TPicture;
    FImgT: Double;           // vị trí của 2 khung đang hiện
    FImgVF: string;
    FWorker: TPreviewWorker;
    FTimer: TTimer;
    FDue: QWord;             // thời điểm (ms) bắt đầu lấy khung – gom các thay đổi liên tiếp
    FNeedProbe, FNeedFrames: Boolean;
    FStatus: string;
    FMemo: TMemo;
    FBtnStart, FBtnEnd, FBtnPrev, FBtnNext: TTvaButton;
    FDragging: Boolean;
    FTmpDir: string;
    // vùng vẽ (tính trong Layout)
    FRSrc, FROut, FRTime: TRect;
    procedure Tick(Sender: TObject);
    procedure StartWorker;
    procedure Replan;
    procedure Request(ADelayMs: Integer);
    procedure SetTime(T: Double; ADelayMs: Integer = 250);
    procedure StartClick(Sender: TObject);
    procedure EndClick(Sender: TObject);
    procedure PrevClick(Sender: TObject);
    procedure NextClick(Sender: TObject);
    procedure LayoutParts;
    function TimeToX(T: Double): Integer;
    function XToTime(X: Integer): Double;
    function OutTimeOf(T: Double; out Part: Integer): Double;
    procedure DrawBox(const R: TRect; Pic: TPicture; const Title, Sub: string; Crop: Boolean; const Empty: string);
    procedure DrawTimeline;
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { file cần xem trước ('' = chưa có file) }
    procedure SetFile(const FN: string);
    procedure SetSteps(const St: TProcSteps);
    { chụp ảnh / kiểm thử: vị trí xem ban đầu (giây trên video gốc) }
    property TestTime: Double write FTestTime;
  end;

implementation

uses
  Types, Math, StrUtils, LazUTF8, tva_sys, tva_i18n;

const
  HEAD_H = 40;
  TL_H = 70;

{ TPreviewWorker }

procedure TPreviewWorker.Execute;
var
  e: string;
begin
  try
    if Probe then
    begin
      Info := ProbeMedia(Src);
      Exit;
    end;
    SrcOk := GrabFrame(Src, T, '', 640, 400, SrcPng, Err);
    if WantOut then
    begin
      if VF = '' then
        OutOk := False   // không đổi hình → dùng lại khung gốc
      else
      begin
        OutOk := GrabFrame(Src, T, VF, 480, 480, OutPng, e);
        if not OutOk then
          Err := e;
      end;
    end;
  except
    on ex: Exception do
      Err := ex.Message;
  end;
end;

{ TProcPreview }

constructor TProcPreview.Create(AOwner: TComponent);

  function Btn(const AIcon, AHint: string; Ev: TNotifyEvent; const Cap: string = ''): TTvaButton;
  begin
    Result := TTvaButton.Create(Self);
    Result.Parent := Self;
    Result.Kind := bkLight;
    Result.Icon := AIcon;
    Result.Caption := Cap;
    Result.IconOnly := Cap = '';
    Result.Height := S(28);
    Result.Width := IfThen(Cap = '', S(30), S(120));   // đo lại vừa chữ khi đã hiện (LayoutParts)
    Result.Hint := AHint;
    Result.ShowHint := True;
    Result.OnClick := Ev;
  end;

begin
  inherited Create(AOwner);
  DoubleBuffered := True;
  TabStop := True;
  Color := clWhite;
  FImgSrc := TPicture.Create;
  FImgOut := TPicture.Create;
  FImgT := -1;
  FTmpDir := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'tva-preview-' + IntToStr(GetProcessID) + PathDelim;
  ForceDirectories(FTmpDir);
  FMemo := TMemo.Create(Self);
  FMemo.Parent := Self;
  FMemo.ReadOnly := True;
  FMemo.BorderStyle := bsNone;
  FMemo.ScrollBars := ssAutoVertical;
  FMemo.WordWrap := True;
  FMemo.Color := ClrSoft;
  FMemo.Font.Size := FS(8);
  FMemo.Font.Color := ClrText;
  FMemo.TabStop := False;
  FBtnStart := Btn('arrow-left', _('Tới khung đầu của đoạn giữ lại'), @StartClick, _('Khung đầu'));
  FBtnPrev := Btn('arrow-left', _('Lùi 1 khung (phím ←)'), @PrevClick);
  FBtnNext := Btn('arrow-right', _('Tới 1 khung (phím →)'), @NextClick);
  FBtnEnd := Btn('arrow-right', _('Tới khung cuối của đoạn giữ lại'), @EndClick, _('Khung cuối'));
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 100;
  FTimer.OnTimer := @Tick;
  FTimer.Enabled := True;
  FStatus := _('Chọn một file trong danh sách để xem trước kết quả.');
end;

destructor TProcPreview.Destroy;
begin
  FTimer.Enabled := False;
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FWorker.Free;
  end;
  FImgSrc.Free;
  FImgOut.Free;
  try
    DeleteFile(FTmpDir + 'src.png');
    DeleteFile(FTmpDir + 'out.png');
    RemoveDir(FTmpDir);
  except
  end;
  inherited Destroy;
end;

procedure TProcPreview.SetFile(const FN: string);
begin
  if FN = FFile then
    Exit;
  FFile := FN;
  FInfo := Default(TMediaInfo);
  FPlan := Default(TProcPlan);
  FImgSrc.Clear;
  FImgOut.Clear;
  FImgT := -1;
  FTimeSet := False;
  FMemo.Clear;
  if FN = '' then
  begin
    FStatus := _('Chọn một file trong danh sách để xem trước kết quả.');
    FNeedProbe := False;
    FNeedFrames := False;
  end
  else
  begin
    FStatus := _('Đang đọc thông tin file…');
    FNeedProbe := True;
    FNeedFrames := False;
    FDue := 0;
  end;
  Invalidate;
end;

procedure TProcPreview.SetSteps(const St: TProcSteps);
begin
  FSteps := Copy(St);
  if FInfo.Ok then
  begin
    Replan;
    Request(300);
  end;
end;

procedure TProcPreview.Replan;
var
  i: Integer;
begin
  FPlan := PlanProcess(FInfo, FSteps, ExtractFileExt(FFile));
  FMemo.Lines.BeginUpdate;
  try
    FMemo.Lines.Clear;
    FMemo.Lines.Add(Format(_('GỐC: %s · %d×%d · %s khung/giây · %s%s'), [UpperCase(Copy(ExtractFileExt(FFile), 2, 9)),
      FInfo.W, FInfo.H, FormatFloat('0.##', FInfo.Fps), TimeCode(FInfo.Dur),
      IfThen(FInfo.HasA, ' · ' + Format(_('tiếng %s %d Hz'), [FInfo.ACodec, FInfo.SampleRate]), ' · ' + _('không có tiếng'))]));
    if not FPlan.Ok then
    begin
      FMemo.Lines.Add('');
      FMemo.Lines.Add(_('Lỗi: ') + FPlan.Err);
    end
    else
    begin
      if Length(FSteps) = 0 then
        FMemo.Lines.Add('• ' + _('Chưa có bước nào – chọn mẫu có sẵn hoặc thêm bước.'));
      for i := 0 to High(FPlan.Notes) do
        FMemo.Lines.Add('• ' + SafeSym(FPlan.Notes[i]));
      if FPlan.OutW > 0 then
        FMemo.Lines.Add(Format(_('KẾT QUẢ: %s · %d×%d · %s%s'), [UpperCase(Copy(FPlan.Ext, 2, 9)), FPlan.OutW, FPlan.OutH,
          TimeCode(FPlan.OutDur), IfThen(FPlan.OutAudio, ' · ' + _('có tiếng'), ' · ' + _('không có tiếng'))]))
      else
        FMemo.Lines.Add(Format(_('KẾT QUẢ: %s · chỉ có tiếng · %s'), [UpperCase(Copy(FPlan.Ext, 2, 9)), TimeCode(FPlan.OutDur)]));
      for i := 0 to High(FPlan.Parts) do
        FMemo.Lines.Add(Format(_('   Phần %d: %s – %s (gốc %s – %s)'), [i + 1, TimeCode(FPlan.Parts[i].OutFrom),
          TimeCode(FPlan.Parts[i].OutTo), TimeCode(FPlan.Parts[i].SrcFrom), TimeCode(FPlan.Parts[i].SrcTo)]));
    end;
  finally
    FMemo.Lines.EndUpdate;
  end;
  FMemo.SelStart := 0;
  if not FTimeSet then
  begin
    FTime := IfThen(FPlan.Ok, FPlan.SrcFrom, 0);
    if FTestTime > 0 then
      FTime := FTestTime;
    FTimeSet := True;
  end;
  if FInfo.Dur > 0 then
    FTime := EnsureRange(FTime, 0, Max(0, FInfo.Dur - 0.001));
  FStatus := '';
  Invalidate;
end;

procedure TProcPreview.Request(ADelayMs: Integer);
begin
  if (FFile = '') or not FInfo.Ok then
    Exit;
  FNeedFrames := True;
  FDue := GetTickCount64 + QWord(ADelayMs);
end;

procedure TProcPreview.SetTime(T: Double; ADelayMs: Integer);
begin
  if FInfo.Dur > 0 then
    T := EnsureRange(T, 0, Max(0, FInfo.Dur - 0.001))
  else
    T := Max(0, T);
  FTime := T;
  FTimeSet := True;
  Invalidate;
  Request(ADelayMs);
end;

procedure TProcPreview.StartWorker;
begin
  FWorker := TPreviewWorker.Create(True);
  FWorker.FreeOnTerminate := False;
  FWorker.Src := FFile;
  FWorker.SrcPng := FTmpDir + 'src.png';
  FWorker.OutPng := FTmpDir + 'out.png';
  if FNeedProbe then
  begin
    FWorker.Probe := True;
    FNeedProbe := False;
  end
  else
  begin
    FWorker.T := FTime;
    FWorker.VF := FPlan.VF;
    FWorker.WantOut := FPlan.Ok and (FPlan.AudioOnly = '') and FInfo.HasV;
    FNeedFrames := False;
    FStatus := _('Đang lấy khung hình…');
    Invalidate;
  end;
  FWorker.Start;
end;

procedure TProcPreview.Tick(Sender: TObject);
var
  w: TPreviewWorker;
begin
  if FWorker <> nil then
  begin
    if not FWorker.Finished then
      Exit;
    w := FWorker;
    FWorker := nil;
    try
      if w.Src <> FFile then
        Exit;   // đã đổi file trong lúc chờ – bỏ kết quả cũ
      if w.Probe then
      begin
        FInfo := w.Info;
        if not FInfo.Ok then
        begin
          FStatus := FInfo.Err;
          Invalidate;
          Exit;
        end;
        Replan;
        Request(0);
      end
      else
      begin
        FImgSrc.Clear;
        FImgOut.Clear;
        try
          if w.SrcOk then
            FImgSrc.LoadFromFile(w.SrcPng);
          if w.OutOk then
            FImgOut.LoadFromFile(w.OutPng);
        except
        end;
        FImgT := w.T;
        FImgVF := w.VF;
        FStatus := IfThen(w.SrcOk or not FInfo.HasV, '', w.Err);
        Invalidate;
      end;
    finally
      w.Free;
    end;
    Exit;
  end;
  if FNeedProbe or (FNeedFrames and (GetTickCount64 >= FDue) and not FDragging) then
    if FFile <> '' then
      StartWorker;
end;

{ ───────── bố cục & vẽ ───────── }

procedure TProcPreview.LayoutParts;
var
  tp, h, nw, boxW, boxH: Integer;
begin
  // cột dọc (khung cao hơn rộng – thẻ Xử lý video màn hình rộng): nút xuống hàng 2, GỐC → KẾT QUẢ cạnh nhau ở trên, diễn giải bên dưới
  if ClientHeight > ClientWidth * 9 div 10 then
  begin
    tp := S(HEAD_H) + S(36);
    h := ClientHeight - tp - S(TL_H) - S(8);
    boxH := Max(S(120), h * 58 div 100);
    boxW := (ClientWidth - S(12) * 2 - S(28)) div 2;
    FRSrc := Types.Rect(S(12), tp, S(12) + boxW, tp + boxH);
    FROut := Types.Rect(FRSrc.Right + S(28), tp, FRSrc.Right + S(28) + boxW, FRSrc.Bottom);
    FMemo.SetBounds(S(12), FRSrc.Bottom + S(12), ClientWidth - S(24), Max(S(60), h - boxH - S(12)));
    FRTime := Types.Rect(S(12), ClientHeight - S(TL_H), ClientWidth - S(12), ClientHeight - S(8));
    if HandleAllocated then
    begin
      FBtnStart.FitWidth;
      FBtnEnd.FitWidth;
    end;
    FBtnStart.SetBounds(S(12), S(HEAD_H), FBtnStart.Width, S(28));
    FBtnPrev.SetBounds(FBtnStart.Left + FBtnStart.Width + S(4), S(HEAD_H), FBtnPrev.Width, S(28));
    FBtnNext.SetBounds(FBtnPrev.Left + FBtnPrev.Width + S(4), S(HEAD_H), FBtnNext.Width, S(28));
    FBtnEnd.SetBounds(FBtnNext.Left + FBtnNext.Width + S(4), S(HEAD_H), FBtnEnd.Width, S(28));
    Exit;
  end;
  tp := S(HEAD_H);
  h := ClientHeight - tp - S(TL_H) - S(8);
  nw := Max(S(240), ClientWidth * 36 div 100);   // cột diễn giải bên phải
  boxW := (ClientWidth - nw - S(12) * 3 - S(28)) div 2;
  FRSrc := Types.Rect(S(12), tp, S(12) + boxW, tp + Max(S(60), h));
  FROut := Types.Rect(FRSrc.Right + S(28), tp, FRSrc.Right + S(28) + boxW, FRSrc.Bottom);
  FMemo.SetBounds(FROut.Right + S(12), tp, ClientWidth - FROut.Right - S(24), Max(S(60), h));
  FRTime := Types.Rect(S(12), ClientHeight - S(TL_H), ClientWidth - S(12), ClientHeight - S(8));
  // nút: bên phải hàng tiêu đề
  if HandleAllocated then
  begin
    FBtnStart.FitWidth;
    FBtnEnd.FitWidth;
  end;
  FBtnEnd.SetBounds(ClientWidth - S(12) - FBtnEnd.Width, S(6), FBtnEnd.Width, S(28));
  FBtnNext.SetBounds(FBtnEnd.Left - S(4) - FBtnNext.Width, S(6), FBtnNext.Width, S(28));
  FBtnPrev.SetBounds(FBtnNext.Left - S(4) - FBtnPrev.Width, S(6), FBtnPrev.Width, S(28));
  FBtnStart.SetBounds(FBtnPrev.Left - S(4) - FBtnStart.Width, S(6), FBtnStart.Width, S(28));
end;

procedure TProcPreview.Resize;
begin
  inherited Resize;
  if FBtnEnd <> nil then   // Resize có thể đến khi chưa tạo xong các ô con
    LayoutParts;
end;

function TProcPreview.TimeToX(T: Double): Integer;
begin
  if FInfo.Dur <= 0 then
    Exit(FRTime.Left);
  Result := FRTime.Left + Round((FRTime.Right - FRTime.Left) * EnsureRange(T / FInfo.Dur, 0, 1));
end;

function TProcPreview.XToTime(X: Integer): Double;
begin
  if (FInfo.Dur <= 0) or (FRTime.Right <= FRTime.Left) then
    Exit(0);
  Result := EnsureRange((X - FRTime.Left) / (FRTime.Right - FRTime.Left), 0, 1) * FInfo.Dur;
end;

{ vị trí T (trên gốc) nằm ở đâu trong file kết quả; -1 = bị cắt bỏ }
function TProcPreview.OutTimeOf(T: Double; out Part: Integer): Double;
var
  i: Integer;
begin
  Part := -1;
  if not FPlan.Ok or (T < FPlan.SrcFrom - 0.0005) or (T > FPlan.SrcTo + 0.0005) then
    Exit(-1);
  Result := (T - FPlan.SrcFrom) / FPlan.Speed;
  for i := 0 to High(FPlan.Parts) do
    if (Result >= FPlan.Parts[i].OutFrom - 0.0005) and (Result < FPlan.Parts[i].OutTo) then
    begin
      Part := i;
      Result := Result - FPlan.Parts[i].OutFrom;
      Break;
    end;
end;

procedure TProcPreview.DrawBox(const R: TRect; Pic: TPicture; const Title, Sub: string; Crop: Boolean; const Empty: string);
var
  img: TRect;
  iw, ih, bh: Integer;
  k: Double;
  cr: TRect;
  ts: TTextStyle;
  tt: string;
begin
  // tiêu đề nhỏ phía trên
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Name := UIFontHead;
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Size := FS(8);
  Canvas.Font.Color := ClrMuted;
  tt := Title;   // hẹp → bỏ bớt phần cuối (sau dấu " · ") để không đè sang khung bên cạnh
  while (Canvas.TextWidth(tt) > R.Right - R.Left) and (RPos(' · ', tt) > 0) do
    tt := TrimRight(Copy(tt, 1, RPos(' · ', tt) - 1));
  Canvas.TextOut(R.Left, R.Top, tt);
  // khung ảnh (nền tối như trình phát video)
  bh := R.Bottom - R.Top - S(18) - S(20);
  img := Types.Rect(R.Left, R.Top + S(18), R.Right, R.Top + S(18) + Max(S(20), bh));
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := HexToColor('#0F172A');
  Canvas.Pen.Color := HexToColor('#0F172A');
  Canvas.Rectangle(img);
  if (Pic.Graphic <> nil) and (Pic.Width > 0) then
  begin
    iw := Pic.Width;
    ih := Pic.Height;
    k := Min((img.Right - img.Left) / iw, (img.Bottom - img.Top) / ih);
    iw := Round(iw * k);
    ih := Round(ih * k);
    cr := Types.Rect(img.Left + (img.Right - img.Left - iw) div 2, img.Top + (img.Bottom - img.Top - ih) div 2, 0, 0);
    cr.Right := cr.Left + iw;
    cr.Bottom := cr.Top + ih;
    Canvas.StretchDraw(cr, Pic.Graphic);
    if Crop and FPlan.Ok and FPlan.HasCrop and (FInfo.W > 0) then
    begin
      // vùng giữ lại: viền xanh + tô mờ phần bị bỏ
      k := iw / FInfo.W;
      img := Types.Rect(cr.Left + Round(FPlan.CropX * k), cr.Top + Round(FPlan.CropY * k),
        cr.Left + Round((FPlan.CropX + FPlan.CropW) * k), cr.Top + Round((FPlan.CropY + FPlan.CropH) * k));
      Canvas.Brush.Style := bsFDiagonal;
      Canvas.Brush.Color := HexToColor('#F87171');
      Canvas.Pen.Style := psClear;
      if img.Left > cr.Left then Canvas.Rectangle(cr.Left, cr.Top, img.Left + 1, cr.Bottom + 1);
      if img.Right < cr.Right then Canvas.Rectangle(img.Right, cr.Top, cr.Right + 1, cr.Bottom + 1);
      if img.Top > cr.Top then Canvas.Rectangle(img.Left, cr.Top, img.Right + 1, img.Top + 1);
      if img.Bottom < cr.Bottom then Canvas.Rectangle(img.Left, img.Bottom, img.Right + 1, cr.Bottom + 1);
      Canvas.Pen.Style := psSolid;
      Canvas.Brush.Style := bsClear;
      Canvas.Pen.Color := HexToColor('#22C55E');
      Canvas.Pen.Width := Max(2, S(2));
      Canvas.Rectangle(img);
      Canvas.Pen.Width := 1;
    end;
  end
  else
  begin
    Canvas.Font.Name := UIFontBody;
    Canvas.Font.Style := [];
    Canvas.Font.Size := FS(8);
    Canvas.Font.Color := HexToColor('#CBD5E1');
    Canvas.Brush.Style := bsClear;
    // chữ giữa khung, tự xuống dòng
    ts := Canvas.TextStyle;
    ts.Alignment := taCenter;
    ts.Layout := tlCenter;
    ts.Wordbreak := True;
    ts.SingleLine := False;
    ts.Clipping := True;
    Canvas.TextRect(Types.Rect(img.Left + S(12), img.Top, img.Right - S(12), img.Bottom), 0, 0, Empty, ts);
  end;
  // dòng thông tin dưới ảnh
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Name := UIFontBody;
  Canvas.Font.Style := [];
  Canvas.Font.Size := FS(8);
  Canvas.Font.Color := ClrText;
  Canvas.TextRect(Types.Rect(R.Left, R.Bottom - S(18), R.Right, R.Bottom), R.Left, R.Bottom - S(18), Sub);
  Canvas.Brush.Style := bsSolid;
end;

procedure TProcPreview.DrawTimeline;
var
  bar: TRect;
  i, x1, x2, x, y, cy: Integer;
  t: string;
  col: TColor;

  { Tri: -1 = tam giác ▲ trước chữ, 1 = sau chữ (vẽ bằng Polygon – phông Exo 2 không có ▲), 0 = không }
  procedure Label1(AX: Integer; const AText: string; ATop: Integer; AColor: TColor; Bold: Boolean; Tri: Integer = 0);
  var
    w, tw, th, tx: Integer;
  begin
    if Bold then
      Canvas.Font.Style := [fsBold]
    else
      Canvas.Font.Style := [];
    Canvas.Font.Color := AColor;
    tw := Canvas.TextWidth(AText);
    th := Canvas.TextHeight('Ág');  {noi18n}
    w := tw + IfThen(Tri <> 0, S(12), 0);
    AX := EnsureRange(AX - w div 2, FRTime.Left, FRTime.Right - w);
    tx := AX + IfThen(Tri < 0, S(12), 0);
    Canvas.TextOut(tx, ATop, AText);
    if Tri <> 0 then
    begin
      if Tri < 0 then
        w := AX
      else
        w := AX + tw + S(4);
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := AColor;
      Canvas.Pen.Color := AColor;
      Canvas.Polygon([Point(w, ATop + th - S(3)), Point(w + S(8), ATop + th - S(3)), Point(w + S(4), ATop + S(3))]);
      Canvas.Brush.Style := bsClear;
    end;
  end;

begin
  if FInfo.Dur <= 0 then
    Exit;
  Canvas.Font.Name := UIFontBody;
  Canvas.Font.Size := FS(7);
  cy := FRTime.Top + S(26);
  bar := Types.Rect(FRTime.Left, cy - S(7), FRTime.Right, cy + S(7));
  // cả video gốc: phần bị cắt bỏ (gạch chéo xám)
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := HexToColor('#E2E8F0');
  Canvas.Pen.Color := HexToColor('#CBD5E1');
  Canvas.Rectangle(bar);
  Canvas.Brush.Style := bsBDiagonal;
  Canvas.Brush.Color := HexToColor('#94A3B8');
  Canvas.Pen.Style := psClear;
  Canvas.Rectangle(bar.Left + 1, bar.Top + 1, bar.Right, bar.Bottom);
  Canvas.Pen.Style := psSolid;
  Canvas.Brush.Style := bsSolid;
  if FPlan.Ok then
  begin
    // đoạn giữ lại / từng phần
    if Length(FPlan.Parts) = 0 then
    begin
      x1 := TimeToX(FPlan.SrcFrom);
      x2 := Max(x1 + 2, TimeToX(FPlan.SrcTo));
      Canvas.Brush.Color := HexToColor('#3B82F6');
      Canvas.Pen.Color := HexToColor('#1D4ED8');
      Canvas.Rectangle(x1, bar.Top, x2, bar.Bottom);
    end
    else
      for i := 0 to High(FPlan.Parts) do
      begin
        x1 := TimeToX(FPlan.Parts[i].SrcFrom);
        x2 := Max(x1 + 2, TimeToX(FPlan.Parts[i].SrcTo));
        if i mod 2 = 0 then col := HexToColor('#3B82F6') else col := HexToColor('#60A5FA');
        Canvas.Brush.Color := col;
        Canvas.Pen.Color := HexToColor('#1D4ED8');
        Canvas.Rectangle(x1, bar.Top, x2, bar.Bottom);
        if x2 - x1 > S(26) then
        begin
          Canvas.Brush.Style := bsClear;
          Canvas.Font.Style := [fsBold];
          Canvas.Font.Color := clWhite;
          t := Format(_('P%d'), [i + 1]);
          Canvas.TextOut((x1 + x2 - Canvas.TextWidth(t)) div 2, cy - Canvas.TextHeight(t) div 2, t);
          Canvas.Brush.Style := bsSolid;
        end;
      end;
    // nhãn điểm đầu / cuối của đoạn giữ lại (mã thời gian + số khung)
    Canvas.Brush.Style := bsClear;
    x1 := TimeToX(FPlan.SrcFrom);
    x2 := TimeToX(FPlan.SrcTo);
    if (FPlan.SrcFrom > 0.0005) or (FPlan.SrcTo < FInfo.Dur - 0.0005) then
    begin
      t := TimeCode(FPlan.SrcFrom) + IfThen(FInfo.Fps > 0, Format(' #%d', [FrameAt(FPlan.SrcFrom, FInfo.Fps)]), '');
      Label1(x1, t, bar.Bottom + S(3), HexToColor('#1D4ED8'), True, -1);
      t := TimeCode(FPlan.SrcTo) + IfThen(FInfo.Fps > 0, Format(' #%d', [FrameAt(FPlan.SrcTo, FInfo.Fps)]), '');
      if x2 - x1 > S(150) then
        Label1(x2, t, bar.Bottom + S(3), HexToColor('#1D4ED8'), True, 1)
      else
        Label1(x2, t, bar.Bottom + S(17), HexToColor('#1D4ED8'), True, 1);
    end;
  end;
  // đầu / cuối video gốc
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Style := [];
  Canvas.Font.Color := ClrMuted;
  Canvas.TextOut(FRTime.Left, FRTime.Top, '0:00.000');
  t := TimeCode(FInfo.Dur);
  Canvas.TextOut(FRTime.Right - Canvas.TextWidth(t), FRTime.Top, t);
  // vị trí đang xem (kéo được)
  x := TimeToX(FTime);
  Canvas.Pen.Color := HexToColor('#E11D48');
  Canvas.Pen.Width := Max(2, S(2));
  Canvas.Line(x, bar.Top - S(5), x, bar.Bottom + S(2));
  Canvas.Pen.Width := 1;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := HexToColor('#E11D48');
  Canvas.Pen.Color := HexToColor('#E11D48');
  y := bar.Top - S(5);
  Canvas.Polygon([Point(x - S(5), y - S(6)), Point(x + S(5), y - S(6)), Point(x, y)]);
  Canvas.Brush.Style := bsClear;
  t := TimeCode(FTime) + IfThen(FInfo.Fps > 0, Format(' #%d', [FrameAt(FTime, FInfo.Fps)]), '');
  Label1(x, t, FRTime.Top, HexToColor('#E11D48'), True);
  Canvas.Brush.Style := bsSolid;
end;

procedure TProcPreview.Paint;
var
  t, sub, outSub, empty, rt: string;
  part: Integer;
  ot: Double;
  keptHere: Boolean;
begin
  Canvas.Brush.Color := clWhite;
  Canvas.FillRect(ClientRect);
  Canvas.Pen.Color := ClrLine;
  Canvas.Line(0, 0, ClientWidth, 0);
  // tiêu đề
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Name := UIFontHead;
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Size := FS(10);
  Canvas.Font.Color := ClrText;
  DrawIcon(Canvas, 'scan-search', 'D', S(12), S(11), S(18));
  t := _('Xem trước kết quả');
  Canvas.TextOut(S(36), S(10), t);
  Canvas.Font.Name := UIFontBody;
  Canvas.Font.Style := [];
  Canvas.Font.Size := FS(8);
  Canvas.Font.Color := ClrMuted;
  sub := IfThen(FFile <> '', ExtractFileName(FFile), '');
  if FStatus <> '' then
    sub := Trim(sub + '   ' + FStatus);
  Canvas.TextRect(Types.Rect(S(40) + Canvas.TextWidth(t) + S(30), S(8), IfThen(FBtnStart.Top > S(20), ClientWidth - S(8), FBtnStart.Left - S(8)), S(34)),
    S(40) + Canvas.TextWidth(t) + S(30), S(13), sub);
  Canvas.Brush.Style := bsSolid;
  if not FInfo.Ok then
    Exit;
  // khung gốc
  if FImgT >= 0 then
    sub := Format('%d×%d · %s · #%d', [FInfo.W, FInfo.H, TimeCode(FImgT), FrameAt(FImgT, FInfo.Fps)])
  else
    sub := Format('%d×%d', [FInfo.W, FInfo.H]);
  DrawBox(FRSrc, FImgSrc, _('GỐC') + ' · ' + ShortDur(FInfo.Dur) + IfThen(FPlan.Ok and FPlan.HasCrop, '  ·  ' + _('khung xanh = vùng giữ lại'), ''),
    sub, True, IfThen(FInfo.HasV, _('Đang lấy khung hình…'), _('File chỉ có tiếng')));
  // mũi tên
  DrawIcon(Canvas, 'arrow-right', 'D', FRSrc.Right + S(5), (FRSrc.Top + FRSrc.Bottom) div 2 - S(9), S(18));
  // khung kết quả
  ot := OutTimeOf(FImgT, part);
  keptHere := ot >= 0;
  empty := '';
  outSub := '';
  if not FPlan.Ok then
    empty := FPlan.Err
  else if FPlan.AudioOnly <> '' then
    empty := Format(_('Chỉ giữ tiếng (%s) – không có hình'), [UpperCase(FPlan.AudioOnly)])
  else if not FInfo.HasV then
    empty := _('File chỉ có tiếng')
  else if (FImgT >= 0) and not keptHere then
    empty := _('Khung này nằm trong đoạn bị cắt bỏ')
  else if FImgT < 0 then
    empty := _('Đang lấy khung hình…');
  if FPlan.Ok and keptHere then
  begin
    if part >= 0 then
      outSub := Format(_('Phần %d · %s'), [part + 1, TimeCode(ot)])
    else
      outSub := TimeCode(ot);
    if FPlan.OutW > 0 then
      outSub := Format('%d×%d · ', [FPlan.OutW, FPlan.OutH]) + outSub;
  end;
  // tiêu đề kết quả kèm thời lượng sau khi cắt đoạn / đổi tốc độ / chia phần
  rt := _('KẾT QUẢ');
  if FPlan.Ok then
  begin
    rt := rt + ' · ' + ShortDur(FPlan.OutDur);
    if Length(FPlan.Parts) > 1 then
      rt := rt + ' · ' + Format(_('%d phần × ~%s'), [Length(FPlan.Parts), ShortDur(FPlan.OutDur / Length(FPlan.Parts))]);
    if Abs(FPlan.Speed - 1) > 0.001 then
      rt := rt + ' · ' + Format(_('tốc độ ×%s'), [FormatFloat('0.##', FPlan.Speed)]);
  end;
  if (FImgVF = '') and keptHere and (FPlan.AudioOnly = '') then
    DrawBox(FROut, FImgSrc, rt, outSub, False, empty)   // không đổi hình → giống khung gốc
  else if keptHere and (FPlan.AudioOnly = '') then
    DrawBox(FROut, FImgOut, rt, outSub, False, empty)
  else
  begin
    FImgOut.Clear;
    DrawBox(FROut, FImgOut, rt, outSub, False, empty);
  end;
  DrawTimeline;
end;

{ ───────── chuột / phím ───────── }

procedure TProcPreview.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  SetFocus;
  if (Button = mbLeft) and FInfo.Ok and (Y >= FRTime.Top - S(4)) and (Y <= FRTime.Bottom) then
  begin
    FDragging := True;
    SetTime(XToTime(X));
  end;
end;

procedure TProcPreview.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseMove(Shift, X, Y);
  if FDragging then
    SetTime(XToTime(X))
  else if FInfo.Ok and (Y >= FRTime.Top - S(4)) and (Y <= FRTime.Bottom) then
    Cursor := crHandPoint
  else
    Cursor := crDefault;
end;

procedure TProcPreview.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  if FDragging then
  begin
    FDragging := False;
    Request(0);
  end;
end;

procedure TProcPreview.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Key = VK_LEFT then
  begin
    PrevClick(nil);
    Key := 0;
  end
  else if Key = VK_RIGHT then
  begin
    NextClick(nil);
    Key := 0;
  end;
end;

procedure TProcPreview.StartClick(Sender: TObject);
begin
  if FPlan.Ok then
    SetTime(FPlan.SrcFrom, 0);
end;

{ khung cuối của đoạn giữ lại = khung ngay trước điểm kết thúc }
procedure TProcPreview.EndClick(Sender: TObject);
begin
  if FPlan.Ok then
    SetTime(Max(FPlan.SrcFrom, FPlan.SrcTo - IfThen(FInfo.Fps > 0, 1 / FInfo.Fps, 0.04)), 0);
end;

procedure TProcPreview.PrevClick(Sender: TObject);
begin
  if FInfo.Ok then
    SetTime(FTime - IfThen(FInfo.Fps > 0, 1 / FInfo.Fps, 0.04));
end;

procedure TProcPreview.NextClick(Sender: TObject);
begin
  if FInfo.Ok then
    SetTime(FTime + IfThen(FInfo.Fps > 0, 1 / FInfo.Fps, 0.04));
end;

end.
