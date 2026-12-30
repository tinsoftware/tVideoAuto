{ tVideoAuto – gợi ý tải từ bảng tạm (clipboard monitoring).
  Khi bật (Cài đặt › Tải xuống, mặc định tắt): người dùng sao chép link ở bất kỳ đâu → góc dưới bên phải cửa sổ app
  hiện thẻ gợi ý "Link mới trong bảng tạm" với nút TẢI / ×. Không cướp tiêu điểm, không đổi ô Dán link, không tự tải.
  Nhiều link → giữ tối đa Max thẻ mới nhất (mới ở dưới cùng, sát thanh trạng thái).
  Chỉ nhận link của nền tảng video (`ClipSite`); thẻ tự biến mất khi link đã vào Hàng đợi / đã tải (`Prune`) hoặc sau `CLIP_TTL_MIN` phút. }
unit tva_clipnote;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Controls, Graphics, ExtCtrls, Forms, tva_ui;

type
  TClipUrlEvent = procedure(const Url: string) of object;
  TClipDoneFunc = function(const Url: string): Boolean of object;

const
  CLIP_TTL_MIN = 60;   // thẻ gợi ý tự ẩn sau 1 giờ

type

  TClipNotes = class;

  { TClipCard – một thẻ gợi ý }
  TClipCard = class(TCustomControl)
  private
    FOwnerNotes: TClipNotes;
    FUrl, FSite: string;
    FBtnGo, FBtnX: TTvaButton;
    FDone: Boolean;
    FAdded: TDateTime;
    FAlt: string;   // link thật sau khi mở link rút gọn / chia sẻ (để nhận ra video đã tải)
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
    { bỏ thẻ có link đã tải / đã vào Hàng đợi (IsDone) và thẻ quá CLIP_TTL_MIN phút }
    procedure Prune(IsDone: TClipDoneFunc);
    function Count: Integer;
    { ghi link thật của thẻ có link rút gọn / chia sẻ }
    procedure SetAlt(const AUrl, AAlt: string);
    { chụp / dựng lại các thẻ đang hiện (dựng lại cửa sổ chính khi đổi ngôn ngữ / cỡ chữ): mỗi dòng "link<TAB>nền tảng<TAB>link thật<TAB>lúc thêm" }
    procedure SaveTo(L: TStrings);
    procedure LoadFrom(L: TStrings);
    property BottomGap: Integer read FBottomGap write FBottomGap;   // khoảng cách tới đáy vùng chứa (thanh trạng thái)
    property OnDownload: TClipUrlEvent read FOnDownload write FOnDownload;
  end;

{ các link http(s) trong đoạn chữ (bỏ dấu câu cuối, không trùng, tối đa 20) }
function LinksInText(const T: string): TStringArray;
{ tên nền tảng video của link (TikTok, YouTube, X…) – '' = không phải nền tảng hỗ trợ (không gợi ý) }
function ClipSite(const Url: string): string;
{ link của dịch vụ rút gọn chung (bit.ly, t.co, tinyurl…) – chưa biết đích }
function IsShortLink(const Url: string): Boolean;
{ link rút gọn / chia sẻ nên mở ra link thật (rút gọn chung + vt.tiktok.com, fb.watch, …/share/…, pin.it, b23.tv…) }
function NeedsExpand(const Url: string): Boolean;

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

const
  // tên miền (khớp cả tên miền con) → tên hiển thị; nền tảng video yt-dlp tải được phổ biến
  CLIP_SITES: array[0..46] of array[0..1] of string = (
    ('tiktok.com', 'TikTok'), ('douyin.com', 'Douyin'), ('youtube.com', 'YouTube'), ('youtu.be', 'YouTube'),
    ('facebook.com', 'Facebook'), ('fb.watch', 'Facebook'), ('fb.com', 'Facebook'), ('instagram.com', 'Instagram'),
    ('threads.net', 'Threads'), ('threads.com', 'Threads'), ('x.com', 'X'), ('twitter.com', 'X'),
    ('twitch.tv', 'Twitch'), ('kick.com', 'Kick'), ('bilibili.com', 'Bilibili'), ('b23.tv', 'Bilibili'),
    ('vimeo.com', 'Vimeo'), ('dailymotion.com', 'Dailymotion'), ('dai.ly', 'Dailymotion'), ('reddit.com', 'Reddit'),
    ('redd.it', 'Reddit'), ('pinterest.com', 'Pinterest'), ('pin.it', 'Pinterest'), ('soundcloud.com', 'SoundCloud'),
    ('bsky.app', 'Bluesky'), ('t.me', 'Telegram'), ('streamable.com', 'Streamable'), ('imgur.com', 'Imgur'),
    ('rumble.com', 'Rumble'), ('ok.ru', 'OK'), ('vk.com', 'VK'), ('nicovideo.jp', 'Niconico'),
    ('weibo.com', 'Weibo'), ('snapchat.com', 'Snapchat'),
    // link chia sẻ / tên miền phụ / trang xem trước hay gặp
    ('instagr.am', 'Instagram'), ('fxtwitter.com', 'X'), ('vxtwitter.com', 'X'), ('fixupx.com', 'X'), ('fixvx.com', 'X'),
    ('iesdouyin.com', 'Douyin'), ('bilibili.tv', 'Bilibili'), ('bili2233.cn', 'Bilibili'), ('youtube-nocookie.com', 'YouTube'),
    ('telegram.me', 'Telegram'), ('xiaohongshu.com', 'Xiaohongshu'), ('xhslink.com', 'Xiaohongshu'), ('fb.me', 'Facebook'));   {noi18n}

  // dịch vụ rút gọn link chung – không biết đích → mở (đọc chuyển hướng) ở luồng nền rồi mới gợi ý
  SHORT_HOSTS: array[0..21] of string = ('bit.ly', 'bitly.com', 't.co', 'tinyurl.com', 'goo.gl', 'ow.ly', 'is.gd', 'buff.ly',
    'shorturl.at', 'rb.gy', 'cutt.ly', 's.id', 'tiny.cc', 't.ly', 'rebrand.ly', 'lnkd.in', 'shorturl.asia', 'v.gd', 'surl.li',
    'bom.so', 'urlz.fr', 'goo.su');   {noi18n}

function UrlHost(const Url: string): string;
var
  p: Integer;
begin
  Result := LowerCase(Url);
  p := Pos('://', Result);
  if p = 0 then
    Exit('');
  Delete(Result, 1, p + 2);
  p := Pos('/', Result);
  if p > 0 then
    SetLength(Result, p - 1);
  p := Pos('?', Result);
  if p > 0 then
    SetLength(Result, p - 1);
  p := Pos('@', Result);
  if p > 0 then
    Delete(Result, 1, p);
  p := Pos(':', Result);
  if p > 0 then
    SetLength(Result, p - 1);
  if Copy(Result, 1, 4) = 'www.' then
    Delete(Result, 1, 4);
end;

function IsShortLink(const Url: string): Boolean;
var
  h: string;
  i: Integer;
begin
  h := UrlHost(Url);
  for i := Low(SHORT_HOSTS) to High(SHORT_HOSTS) do
    if h = SHORT_HOSTS[i] then
      Exit(Length(Url) > Pos(h, LowerCase(Url)) + Length(h) + 1);
  Result := False;
end;

function NeedsExpand(const Url: string): Boolean;
var
  h, l: string;
begin
  if IsShortLink(Url) then
    Exit(True);
  h := UrlHost(Url);
  l := LowerCase(Url);
  Result := (h = 'vt.tiktok.com') or (h = 'vm.tiktok.com') or ((h = 'tiktok.com') and (Pos('/t/', l) > 0)) or
    (h = 'fb.watch') or (h = 'fb.me') or (Pos('facebook.com/share/', l) > 0) or (Pos('instagram.com/share/', l) > 0) or
    (h = 'pin.it') or (h = 'b23.tv') or (h = 'bili2233.cn') or (h = 'dai.ly') or (h = 'v.douyin.com') or (h = 'xhslink.com') or
    (h = 'on.soundcloud.com');
end;

function ClipSite(const Url: string): string;
var
  h: string;
  i: Integer;
begin
  Result := '';
  h := UrlHost(Url);
  if h = '' then
    Exit;
  for i := Low(CLIP_SITES) to High(CLIP_SITES) do
    if (h = CLIP_SITES[i][0]) or AnsiEndsText('.' + CLIP_SITES[i][0], h) then
      Exit(CLIP_SITES[i][1]);
end;

{ TClipCard }

constructor TClipCard.CreateCard(ANotes: TClipNotes; AParent: TWinControl; const AUrl, ASite: string);
begin
  inherited Create(ANotes);
  FOwnerNotes := ANotes;
  FUrl := AUrl;
  FSite := ASite;
  FAdded := Now;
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
    t := FSite + ' · ' + t;   // tên nền tảng trước – chữ dài bị cắt "…" ở cuối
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
  FMax := 5;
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

procedure TClipNotes.SetAlt(const AUrl, AAlt: string);
var
  i: Integer;
begin
  for i := 0 to FCards.Count - 1 do
    if SameText(TClipCard(FCards[i]).Url, AUrl) then
      TClipCard(FCards[i]).FAlt := AAlt;
end;

procedure TClipNotes.SaveTo(L: TStrings);
var
  i: Integer;
  c: TClipCard;
begin
  L.Clear;
  for i := 0 to FCards.Count - 1 do
  begin
    c := TClipCard(FCards[i]);
    if not c.FDone then
      L.Add(c.FUrl + #9 + c.FSite + #9 + c.FAlt + #9 + FloatToStr(c.FAdded));
  end;
end;

procedure TClipNotes.LoadFrom(L: TStrings);
var
  i: Integer;
  f: TStringArray;
  c: TClipCard;
begin
  for i := 0 to L.Count - 1 do
  begin
    f := L[i].Split([#9]);
    if (Length(f) < 4) or Has(f[0]) then
      Continue;
    c := TClipCard.CreateCard(Self, FHost, f[0], f[1]);
    c.FAlt := f[2];
    c.FAdded := StrToFloatDef(f[3], Now);
    FCards.Add(c);
  end;
  Layout;
end;

function TClipNotes.Count: Integer;
begin
  Result := FCards.Count;
end;

procedure TClipNotes.Prune(IsDone: TClipDoneFunc);
var
  i: Integer;
  c: TClipCard;
  gone: Boolean;
begin
  gone := False;
  for i := FCards.Count - 1 downto 0 do
  begin
    c := TClipCard(FCards[i]);
    if c.FDone then
      Continue;   // đang báo "Đã thêm vào Hàng đợi" – DoneTick tự ẩn
    if (Now - c.FAdded > CLIP_TTL_MIN / (24 * 60)) or
      (Assigned(IsDone) and (IsDone(c.Url) or ((c.FAlt <> '') and IsDone(c.FAlt)))) then
    begin
      FCards.Delete(i);
      c.Free;
      gone := True;
    end;
  end;
  if gone then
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
