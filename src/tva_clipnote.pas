{ tVideoAuto – gợi ý tải từ bảng tạm (clipboard monitoring).
  Khi bật (Cài đặt › Tải xuống, mặc định tắt): người dùng sao chép link ở bất kỳ đâu → góc dưới bên phải cửa sổ app
  hiện thẻ gợi ý "Link mới trong bảng tạm" với nút TẢI / ×. Không cướp tiêu điểm, không đổi ô Dán link, không tự tải.
  Nhiều link → giữ tối đa Max thẻ mới nhất (mới ở dưới cùng, sát thanh trạng thái). }
unit tva_clipnote;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Controls, Graphics, ExtCtrls, Forms, tva_ui;

type
  TClipUrlEvent = procedure(const Url: string) of object;

  TClipNotes = class;

  { TClipCard – một thẻ gợi ý }
  TClipCard = class(TCustomControl)
  private
    FOwnerNotes: TClipNotes;
    FUrl, FSite: string;
    FBtnGo, FBtnX: TTvaButton;
    FDone: Boolean;
    procedure GoClick(Sender: TObject);
    procedure CloseClick(Sender: TObject);
  protected
    procedure Paint; override;
    procedure Resize; override;
  public
    constructor CreateCard(ANotes: TClipNotes; AParent: TWinControl; const AUrl, ASite: string);
    property Url: string read FUrl;
  end;

  { TClipNotes – quản lý chồng thẻ ở góc dưới phải của AHost }
  TClipNotes = class(TComponent)
  private
    FHost: TWinControl;
    FCards: TList;
    FMax: Integer;
    FBottomGap: Integer;
    FOnDownload: TClipUrlEvent;
    FTimer: TTimer;
    procedure Remove(C: TClipCard);
    procedure DoneTick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent; AHost: TWinControl); reintroduce;
    destructor Destroy; override;
    { thêm gợi ý (đã có thẻ cùng link thì bỏ qua) }
    procedure Add(const AUrl, ASite: string);
    function Has(const AUrl: string): Boolean;
    procedure Clear;
    { xếp lại các thẻ – gọi khi cửa sổ đổi cỡ }
    procedure Layout;
    procedure SetMax(AValue: Integer);
    property BottomGap: Integer read FBottomGap write FBottomGap;   // khoảng cách tới đáy vùng chứa (thanh trạng thái)
    property OnDownload: TClipUrlEvent read FOnDownload write FOnDownload;
  end;

{ các link http(s) trong đoạn chữ (bỏ dấu câu cuối, không trùng, tối đa 20) }
function LinksInText(const T: string): TStringArray;

implementation

uses
  Types, Math, StrUtils, LazUTF8, tva_i18n;

function LinksInText(const T: string): TStringArray;
var
  w, u: string;
  n: Integer;
  acc: TStringArray;

  function Known(const X: string): Boolean;
  var
    k: Integer;
  begin
    for k := 0 to n - 1 do
      if SameText(acc[k], X) then
        Exit(True);
    Result := False;
  end;

begin
  acc := nil;
  n := 0;
  for w in T.Split([' ', #9, #10, #13, '"', '''', '<', '>', '(', ')', '[', ']']) do
  begin
    u := Trim(w);
    if not (StartsText('http://', u) or StartsText('https://', u)) then
      Continue;
    while (u <> '') and (u[Length(u)] in ['.', ',', ';', ':', '!', '?']) do
      SetLength(u, Length(u) - 1);
    if (Length(u) < 12) or (Pos('.', Copy(u, 9, MaxInt)) = 0) or Known(u) then
      Continue;
    SetLength(acc, n + 1);
    acc[n] := u;
    Inc(n);
    if n >= 20 then
      Break;
  end;
  Result := acc;
end;

{ TClipCard }

constructor TClipCard.CreateCard(ANotes: TClipNotes; AParent: TWinControl; const AUrl, ASite: string);
begin
  inherited Create(ANotes);
  FOwnerNotes := ANotes;
  FUrl := AUrl;
  FSite := ASite;
  Parent := AParent;
  DoubleBuffered := True;
  Width := S(380);
  Height := S(64);
  Hint := AUrl;
  ShowHint := True;
  FBtnGo := TTvaButton.Create(Self);
  FBtnGo.Parent := Self;
  FBtnGo.Kind := bkPrimary;
  FBtnGo.Icon := 'download';
  FBtnGo.Upper := True;
  FBtnGo.Caption := _('Tải');
  FBtnGo.Height := S(28);
  FBtnGo.FitWidth;
  FBtnGo.Hint := _('Thêm vào Hàng đợi với tùy chọn tải đang chọn');
  FBtnGo.ShowHint := True;
  FBtnGo.OnClick := @GoClick;
  FBtnX := TTvaButton.Create(Self);
  FBtnX.Parent := Self;
  FBtnX.Kind := bkLight;
  FBtnX.Icon := 'x';
  FBtnX.IconOnly := True;
  FBtnX.Hint := _('Bỏ qua');
  FBtnX.ShowHint := True;
  FBtnX.OnClick := @CloseClick;
  Resize;
end;

procedure TClipCard.Resize;
begin
  inherited Resize;
  if FBtnX = nil then
    Exit;
  // nút TẢI · × cùng một hàng, canh giữa theo chiều dọc bên phải
  FBtnX.SetBounds(Width - S(10) - S(28), (Height - S(28)) div 2, S(28), S(28));
  FBtnGo.SetBounds(FBtnX.Left - S(6) - FBtnGo.Width, (Height - S(28)) div 2, FBtnGo.Width, S(28));
end;

procedure TClipCard.Paint;
var
  r: TRect;
  x, rx, y: Integer;
  t: string;
  u: UnicodeString;
begin
  r := ClientRect;
  Canvas.Brush.Color := Parent.Color;
  Canvas.FillRect(r);
  Canvas.Brush.Color := clWhite;
  Canvas.Pen.Color := ClrLine;
  Canvas.RoundRect(r.Left, r.Top, r.Right, r.Bottom, S(10), S(10));
  // vạch màu bên trái
  Canvas.Brush.Color := ClrPrimary;
  Canvas.Pen.Color := ClrPrimary;
  Canvas.Rectangle(r.Left + S(1), r.Top + S(8), r.Left + S(4), r.Bottom - S(8));
  Canvas.Brush.Style := bsClear;
  x := S(14);
  DrawIcon(Canvas, 'clipboard-paste', 'D', x, S(10), S(16));
  Canvas.Font.Name := UIFontHead;
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Size := FS(9);
  Canvas.Font.Color := ClrText;
  t := _('Link mới trong bảng tạm');
  if FDone then
    t := _('Đã thêm vào Hàng đợi');
  if FSite <> '' then
    t := t + ' · ' + FSite;
  rx := FBtnGo.Left - S(10);
  Canvas.TextRect(Types.Rect(x + S(22), S(8), rx, S(30)), x + S(22), S(9), t);
  // link (cắt "…" cho vừa, chừa chỗ nút TẢI)
  Canvas.Font.Name := UIFontBody;
  Canvas.Font.Style := [];
  Canvas.Font.Size := FS(8);
  Canvas.Font.Color := ClrMuted;
  t := FUrl;
  if Canvas.TextWidth(t) > rx - x then
  begin
    u := UTF8Decode(t);
    while (Length(u) > 8) and (Canvas.TextWidth(UTF8Encode(u) + '…') > rx - x) do
      SetLength(u, Length(u) - 1);
    t := UTF8Encode(u) + '…';
  end;
  y := Height - S(10) - Canvas.TextHeight('Ag');
  Canvas.TextOut(x, y, t);
  Canvas.Brush.Style := bsSolid;
end;

procedure TClipCard.GoClick(Sender: TObject);
begin
  if FDone then
    Exit;
  if Assigned(FOwnerNotes.FOnDownload) then
    FOwnerNotes.FOnDownload(FUrl);
  // báo ngắn "Đã thêm vào Hàng đợi" rồi tự ẩn
  FDone := True;
  FBtnGo.Enabled := False;
  Tag := 4;   // số nhịp (0,5 giây) trước khi ẩn
  FOwnerNotes.FTimer.Enabled := True;
  Invalidate;
end;

procedure TClipCard.CloseClick(Sender: TObject);
begin
  FOwnerNotes.Remove(Self);
end;

{ TClipNotes }

constructor TClipNotes.Create(AOwner: TComponent; AHost: TWinControl);
begin
  inherited Create(AOwner);
  FHost := AHost;
  FCards := TList.Create;
  FMax := 3;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 500;
  FTimer.Enabled := False;
  FTimer.OnTimer := @DoneTick;
end;

destructor TClipNotes.Destroy;
begin
  FCards.Free;
  inherited Destroy;
end;

function TClipNotes.Has(const AUrl: string): Boolean;
var
  i: Integer;
begin
  for i := 0 to FCards.Count - 1 do
    if SameText(TClipCard(FCards[i]).Url, AUrl) then
      Exit(True);
  Result := False;
end;

procedure TClipNotes.Add(const AUrl, ASite: string);
var
  c: TClipCard;
begin
  if Has(AUrl) then
    Exit;
  c := TClipCard.CreateCard(Self, FHost, AUrl, ASite);
  FCards.Add(c);
  while FCards.Count > FMax do
  begin
    TClipCard(FCards[0]).Free;   // bỏ gợi ý cũ nhất
    FCards.Delete(0);
  end;
  Layout;
end;

procedure TClipNotes.Remove(C: TClipCard);
var
  i: Integer;
begin
  i := FCards.IndexOf(C);
  if i < 0 then
    Exit;
  FCards.Delete(i);
  Application.ReleaseComponent(C);   // đang trong sự kiện bấm nút của chính thẻ – giải phóng sau
  C.Visible := False;
  Layout;
end;

procedure TClipNotes.Clear;
begin
  while FCards.Count > 0 do
  begin
    TClipCard(FCards[0]).Free;
    FCards.Delete(0);
  end;
end;

procedure TClipNotes.DoneTick(Sender: TObject);
var
  i: Integer;
  c: TClipCard;
  any: Boolean;
begin
  any := False;
  for i := FCards.Count - 1 downto 0 do
  begin
    c := TClipCard(FCards[i]);
    if not c.FDone then
      Continue;
    c.Tag := c.Tag - 1;
    if c.Tag <= 0 then
      Remove(c)
    else
      any := True;
  end;
  FTimer.Enabled := any;
end;

procedure TClipNotes.SetMax(AValue: Integer);
begin
  FMax := Max(1, Min(5, AValue));
  while FCards.Count > FMax do
  begin
    TClipCard(FCards[0]).Free;
    FCards.Delete(0);
  end;
  Layout;
end;

{ mới nhất ở dưới cùng (sát thanh trạng thái), cũ hơn xếp lên trên }
procedure TClipNotes.Layout;
var
  i, y, w: Integer;
  c: TClipCard;
begin
  if FHost = nil then
    Exit;
  w := Min(S(400), FHost.ClientWidth - S(24));
  y := FHost.ClientHeight - FBottomGap - S(12);
  for i := FCards.Count - 1 downto 0 do
  begin
    c := TClipCard(FCards[i]);
    c.SetBounds(FHost.ClientWidth - S(12) - w, y - c.Height, w, c.Height);
    c.BringToFront;
    y := c.Top - S(8);
  end;
end;

end.
