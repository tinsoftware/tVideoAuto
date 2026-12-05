{ tVideoAuto – tìm video trong MÃ NGUỒN TRANG người dùng tự lấy (Facebook bình luận, story, bài trong nhóm…).
  Người dùng mở trang bằng trình duyệt của mình (đã đăng nhập, thấy được video), lưu trang / sao chép outerHTML rồi
  dán vào app – app chỉ đọc chữ đó, không tự truy cập trang, không né đăng nhập.
  Facebook nhúng dữ liệu video trong JSON (thẻ script type="application/json"):
    "videoId" · "browser_native_hd_url" / "browser_native_sd_url" · "playable_url_quality_hd" / "playable_url"
    (file MP4 có tiếng, ký sẵn – hết hạn sau vài giờ) · "playable_duration_in_ms" · "title" › "text"
  Trang khác: meta og:video, thẻ video / source (src .mp4 / .m3u8).
  Không phụ thuộc LCL (bản dòng lệnh: --scan-html). }
unit tva_pagesrc;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, StrUtils, Math;

type
  TFoundVideo = record
    Id: string;          // mã video Facebook ('' nếu không có)
    Hd, Sd: string;      // link file trực tiếp (đã giải mã \/ &…)
    Title: string;
    DurSec: Integer;     // 0 = không rõ
    Story: Boolean;      // video trong story (không mở được bằng link /watch → phải tải link trực tiếp)
    At: Integer;         // vị trí đầu tiên trong mã nguồn (sắp xếp theo thứ tự trên trang)
  end;
  TFoundVideos = array of TFoundVideo;

{ Html: mã nguồn trang; PageUrl: link trang (nếu biết, để nhận biết story) }
function FindVideos(const Html: string; const PageUrl: string = ''): TFoundVideos;
{ link để đưa vào hàng đợi: PreferId = tải qua yt-dlp bằng mã video (chất lượng cao nhất, cần cookie Facebook) }
function FoundUrl(const V: TFoundVideo; PreferId: Boolean): string;
{ chữ có vẻ là mã nguồn trang (để nút Dán link tự chuyển sang phân tích) }
function LooksLikeHtml(const T: string): Boolean;
function JsonUnescape(const S: string): string;

implementation

function LooksLikeHtml(const T: string): Boolean;
var
  h: string;
begin
  h := LowerCase(Copy(T, 1, 4000));
  Result := (Length(T) > 200) and ((Pos('<html', h) > 0) or (Pos('<!doctype', h) > 0) or (Pos('<head', h) > 0) or
    (Pos('<script', h) > 0) or (Pos('<div', h) > 0) or (Pos('"videoid":"', LowerCase(T)) > 0));
end;

function CodeToUtf8(C: LongWord): string;
begin
  if C < $80 then
    Result := Chr(C)
  else if C < $800 then
    Result := Chr($C0 or (C shr 6)) + Chr($80 or (C and $3F))
  else if C < $10000 then
    Result := Chr($E0 or (C shr 12)) + Chr($80 or ((C shr 6) and $3F)) + Chr($80 or (C and $3F))
  else
    Result := Chr($F0 or (C shr 18)) + Chr($80 or ((C shr 12) and $3F)) + Chr($80 or ((C shr 6) and $3F)) +
      Chr($80 or (C and $3F));
end;

function JsonUnescape(const S: string): string;
var
  i, n: Integer;
  c, lo: LongWord;
begin
  Result := '';
  i := 1;
  n := Length(S);
  while i <= n do
  begin
    if (S[i] = '\') and (i < n) then
    begin
      Inc(i);
      case S[i] of
        'n': Result := Result + #10;
        't': Result := Result + #9;
        'r', 'b', 'f': ;
        'u':
          if i + 4 <= n then
          begin
            c := StrToIntDef('$' + Copy(S, i + 1, 4), 63);
            Inc(i, 4);
            // cặp thay thế UTF-16 (emoji…)
            if (c >= $D800) and (c <= $DBFF) and (i + 6 <= n) and (S[i + 1] = '\') and (S[i + 2] = 'u') then
            begin
              lo := StrToIntDef('$' + Copy(S, i + 3, 4), 0);
              if (lo >= $DC00) and (lo <= $DFFF) then
              begin
                c := $10000 + ((c - $D800) shl 10) + (lo - $DC00);
                Inc(i, 6);
              end;
            end;
            Result := Result + CodeToUtf8(c);
          end;
      else
        Result := Result + S[i];   // \/ \" \\
      end;
    end
    else
      Result := Result + S[i];
    Inc(i);
  end;
end;

{ đọc chuỗi JSON bắt đầu ngay sau dấu " mở, tới dấu " đóng không bị \ }
function ReadJsonStr(const H: string; P: Integer): string;
var
  q: Integer;
begin
  q := P;
  while (q <= Length(H)) and (H[q] <> '"') do
  begin
    if H[q] = '\' then
      Inc(q);
    Inc(q);
  end;
  Result := Copy(H, P, q - P);
end;

function ReadDigits(const H: string; P: Integer): string;
var
  q: Integer;
begin
  q := P;
  while (q <= Length(H)) and (H[q] in ['0'..'9']) do
    Inc(q);
  Result := Copy(H, P, q - P);
end;

{ vị trí xuất hiện gần P nhất của Key trong khoảng Win ký tự (BeforeOnly: chỉ phía trước) – 0 nếu không có }
function NearPos(const H, Key: string; P, Win: Integer; BeforeOnly: Boolean = False): Integer;
var
  k, best, lim: Integer;
begin
  best := 0;
  lim := P + IfThen(BeforeOnly, 0, Win);
  k := PosEx(Key, H, Max(1, P - Win));
  while (k > 0) and (k < lim) do
  begin
    if (best = 0) or (Abs(k - P) < Abs(best - P)) then
      best := k;
    k := PosEx(Key, H, k + 1);
  end;
  Result := best;
end;

const
  UrlKeys: array[0..3] of string = ('"browser_native_hd_url":"', '"playable_url_quality_hd":"',
    '"browser_native_sd_url":"', '"playable_url":"');
  IdKeys: array[0..1] of string = ('"videoId":"', '"video_id":"');
  TypeVideoId = '"__typename":"Video","id":"';
  AllIdKeys: array[0..2] of string = ('"videoId":"', '"video_id":"', '"__typename":"Video","id":"');
  VideoPathKeys: array[0..1] of string = ('/videos/', '\/videos\/');

type
  TScanner = class
    H: string;
    StoryPage: Boolean;
    Found: TFoundVideos;
    function IndexOfId(const Id: string): Integer;
    function IsStoryAt(K, P: Integer; const Id: string): Boolean;
    function IndexOfFile(const U: string): Integer;
    function IdNear(P: Integer): string;
    function OtherVideoBetween(A, B: Integer; const Id: string): Boolean;
    function Near(const Key: string; P, MinPos: Integer; const Id: string): Integer;
    function ObjStart(P: Integer; const Id: string): Integer;
    procedure Extra(I, P: Integer);
    procedure AddFile(const Key: string; P: Integer);
    procedure AddId(const Id: string; P: Integer);
    procedure AddPlain(const U: string);
    procedure ScanAttr(const Marker, Attr: string);
  end;

function TScanner.IndexOfId(const Id: string): Integer;
var
  i: Integer;
begin
  for i := 0 to High(Found) do
    if (Id <> '') and (Found[i].Id = Id) then
      Exit(i);
  Result := -1;
end;

function TScanner.IndexOfFile(const U: string): Integer;
var
  i: Integer;
  base: string;
begin
  base := Copy(U, 1, Pos('?', U + '?') - 1);
  for i := 0 to High(Found) do
    if (Found[i].Id = '') and (StartsStr(base, Found[i].Hd) or StartsStr(base, Found[i].Sd)) then
      Exit(i);
  Result := -1;
end;

{ mã video gần vị trí P nhất (mọi kiểu khoá); khoá nằm SAU vị trí P bị tính xa gấp đôi – Facebook ghi id trước link }
function TScanner.IdNear(P: Integer): string;
var
  key, d: string;
  k, best, dist: Integer;
begin
  Result := '';
  best := MaxInt;
  for key in AllIdKeys do
  begin
    k := PosEx(key, H, Max(1, P - 2500));
    while (k > 0) and (k < P + 1500) do
    begin
      dist := Abs(k - P);
      if k > P then
        dist := dist * 2;
      if dist < best then
      begin
        d := ReadDigits(H, k + Length(key));
        if d <> '' then
        begin
          Result := d;
          best := dist;
        end;
      end;
      k := PosEx(key, H, k + 1);
    end;
  end;
end;

{ giữa A và B có khai báo một video KHÁC (mã khác Id) → thông tin ở A không thuộc video này }
function TScanner.IsStoryAt(K, P: Integer; const Id: string): Boolean;
begin
  Result := (K > 0) and not OtherVideoBetween(K, P, Id) and (Pos(LineEnding + '{', Copy(H, K, P - K)) = 0);
end;

function TScanner.OtherVideoBetween(A, B: Integer; const Id: string): Boolean;
var
  key, d: string;
  k, lo, hi: Integer;
begin
  Result := False;
  lo := Min(A, B);
  hi := Max(A, B);
  for key in AllIdKeys do
  begin
    k := PosEx(key, H, lo);
    while (k > 0) and (k < hi) do
    begin
      d := ReadDigits(H, k + Length(key));
      if (d <> '') and (d <> Id) then
        Exit(True);
      k := PosEx(key, H, k + 1);
    end;
  end;
end;

{ chỗ bắt đầu khai báo video Id gần nhất phía trước P (thông tin trước đó thuộc đối tượng khác) }
function TScanner.ObjStart(P: Integer; const Id: string): Integer;
var
  key: string;
  k, first: Integer;
begin
  first := 0;
  if Id <> '' then
    for key in AllIdKeys do
    begin
      k := PosEx(key + Id, H, Max(1, P - 2500));
      if (k > 0) and (k <= P) and ((first = 0) or (k < first)) then
        first := k;
    end;
  if first > 0 then
    Result := first
  else
    Result := Max(1, P - 2500);
end;

{ như NearPos nhưng chỉ từ MinPos trở đi và bỏ vị trí có video khác xen giữa }
function TScanner.Near(const Key: string; P, MinPos: Integer; const Id: string): Integer;
var
  k, lim: Integer;
begin
  Result := 0;
  lim := P + 2500;
  k := PosEx(Key, H, Max(MinPos, P - 2500));
  while (k > 0) and (k < lim) do
  begin
    if ((Result = 0) or (Abs(k - P) < Abs(Result - P))) and not OtherVideoBetween(k, P, Id) then
      Result := k;
    k := PosEx(Key, H, k + 1);
  end;
end;

procedure TScanner.Extra(I, P: Integer);
var
  k, st: Integer;
  t: string;
begin
  st := ObjStart(P, Found[I].Id);
  if Found[I].DurSec = 0 then
  begin
    k := Near('"playable_duration_in_ms":', P, st, Found[I].Id);
    if k > 0 then
      Found[I].DurSec := StrToIntDef(ReadDigits(H, k + Length('"playable_duration_in_ms":')), 0) div 1000;
    if Found[I].DurSec = 0 then
    begin
      k := Near('"length_in_second":', P, st, Found[I].Id);
      if k > 0 then
        Found[I].DurSec := StrToIntDef(ReadDigits(H, k + Length('"length_in_second":')), 0);
    end;
  end;
  if Found[I].Title = '' then
  begin
    k := Near('"title":{"text":"', P, st, Found[I].Id);
    if k > 0 then
    begin
      t := Trim(JsonUnescape(ReadJsonStr(H, k + Length('"title":{"text":"'))));
      if Length(t) <= 200 then
        Found[I].Title := t;
    end;
  end;
  // dấu hiệu story phải thuộc chính đối tượng này: không có video khác xen giữa (phản hồi GraphQL nối sau trang story)
  if StoryPage or IsStoryAt(NearPos(H, 'story_bucket', P, 6000, True), P, Found[I].Id) or
    IsStoryAt(NearPos(H, 'unified_stories', P, 6000, True), P, Found[I].Id) then
    Found[I].Story := True;
end;

procedure TScanner.AddFile(const Key: string; P: Integer);
var
  u, id: string;
  i: Integer;
  hd: Boolean;
begin
  u := JsonUnescape(ReadJsonStr(H, P + Length(Key)));
  if not StartsText('http', u) then
    Exit;
  hd := Pos('hd', Key) > 0;
  id := IdNear(P);
  if id <> '' then
    i := IndexOfId(id)
  else
    i := IndexOfFile(u);
  if i < 0 then
  begin
    i := Length(Found);
    SetLength(Found, i + 1);
    Found[i] := Default(TFoundVideo);
    Found[i].Id := id;
    Found[i].At := P;
  end;
  if hd and (Found[i].Hd = '') then
    Found[i].Hd := u
  else if not hd and (Found[i].Sd = '') then
    Found[i].Sd := u;
  Extra(i, P);
end;

procedure TScanner.AddId(const Id: string; P: Integer);
var
  i: Integer;
begin
  if (Length(Id) < 6) or (IndexOfId(Id) >= 0) then
    Exit;
  i := Length(Found);
  SetLength(Found, i + 1);
  Found[i] := Default(TFoundVideo);
  Found[i].Id := Id;
  Found[i].At := P;
  Extra(i, P);
end;

procedure TScanner.AddPlain(const U: string);
var
  i: Integer;
begin
  if not StartsText('http', U) then
    Exit;
  for i := 0 to High(Found) do
    if (Found[i].Hd = U) or (Found[i].Sd = U) then
      Exit;
  i := Length(Found);
  SetLength(Found, i + 1);
  Found[i] := Default(TFoundVideo);
  Found[i].Sd := U;
end;

{ trang thường: thuộc tính Attr của các thẻ bắt đầu bằng Marker }
procedure TScanner.ScanAttr(const Marker, Attr: string);
var
  k, a, b, e: Integer;
  lo: string;
begin
  lo := LowerCase(H);
  k := Pos(Marker, lo);
  while k > 0 do
  begin
    a := PosEx(Attr + '="', lo, k);
    b := PosEx('>', lo, k);
    if (a > 0) and ((b = 0) or (a < b)) then
    begin
      Inc(a, Length(Attr) + 2);
      e := PosEx('"', H, a);
      if e > a then
        AddPlain(StringReplace(Copy(H, a, e - a), '&amp;', '&', [rfReplaceAll]));
    end;
    k := PosEx(Marker, lo, k + 1);
  end;
end;

function FindVideos(const Html: string; const PageUrl: string): TFoundVideos;
var
  sc: TScanner;
  key: string;
  k, i, j: Integer;
  v: TFoundVideo;
begin
  sc := TScanner.Create;
  try
    sc.H := Html;
    // mã nguồn lấy từ thuộc tính HTML (&quot;) → trả về dấu "
    if (Pos('&quot;videoId&quot;', sc.H) > 0) or (Pos('&quot;playable_url', sc.H) > 0) then
      sc.H := StringReplace(StringReplace(sc.H, '&quot;', '"', [rfReplaceAll]), '&amp;', '&', [rfReplaceAll]);
    sc.StoryPage := Pos('/stories/', PageUrl) > 0;
    for key in UrlKeys do
    begin
      k := Pos(key, sc.H);
      while k > 0 do
      begin
        sc.AddFile(key, k);
        k := PosEx(key, sc.H, k + Length(key));
      end;
    end;
    // mã video không kèm link file (VD video trong bình luận chưa phát) → tải qua yt-dlp
    for key in IdKeys do
    begin
      k := Pos(key, sc.H);
      while k > 0 do
      begin
        sc.AddId(ReadDigits(sc.H, k + Length(key)), k);
        k := PosEx(key, sc.H, k + Length(key));
      end;
    end;
    for key in VideoPathKeys do
    begin
      k := Pos(key, sc.H);
      while k > 0 do
      begin
        sc.AddId(ReadDigits(sc.H, k + Length(key)), k);
        k := PosEx(key, sc.H, k + Length(key));
      end;
    end;
    if Length(sc.Found) = 0 then
    begin
      sc.ScanAttr('<meta property="og:video', 'content');
      sc.ScanAttr('<video', 'src');
      sc.ScanAttr('<source', 'src');
    end;
    // theo thứ tự xuất hiện trên trang (bài đăng → bình luận → story)
    for i := 1 to High(sc.Found) do
    begin
      v := sc.Found[i];
      j := i - 1;
      while (j >= 0) and (sc.Found[j].At > v.At) do
      begin
        sc.Found[j + 1] := sc.Found[j];
        Dec(j);
      end;
      sc.Found[j + 1] := v;
    end;
    Result := sc.Found;
  finally
    sc.Free;
  end;
end;

function FoundUrl(const V: TFoundVideo; PreferId: Boolean): string;
begin
  if (V.Id <> '') and not V.Story and (PreferId or ((V.Hd = '') and (V.Sd = ''))) then
    Result := 'https://www.facebook.com/watch/?v=' + V.Id
  else if V.Hd <> '' then
    Result := V.Hd
  else
    Result := V.Sd;
end;

end.
