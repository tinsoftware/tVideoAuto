{ tVideoAuto – emoji trên ảnh bìa. ffmpeg drawtext không vẽ được emoji (phông chữ không có → ô vuông, không có màu) nên:
  • EmojiSplit: tách dòng chữ thành đoạn chữ / cụm emoji (cả ZWJ 👨‍👩‍👧, tông da, cờ, FE0F);
  • EmojiFile: hình emoji màu Noto Color Emoji (Google, Apache 2.0 – ảnh PNG 512 px) tải một lần về DataDir/emoji, lần sau dùng lại;
    không tải được → '' (người gọi bỏ emoji đó, không để ô vuông); thử: TVA_EMOJI_BASE = thư mục / địa chỉ thay kho Noto;
  • TtfTextWidth: bề rộng chữ (px) theo số đo trong chính file phông TTF (cmap + hmtx) – đặt emoji đúng chỗ giữa các đoạn chữ.
  Không phụ thuộc LCL. }
unit tva_emoji;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

type
  TEmojiSeg = record
    IsEmoji: Boolean;
    Text: string;   // UTF-8 (chữ, hoặc chính cụm emoji)
    Name: string;   // emoji: tên file Noto "1f438" / "1f468_200d_1f469"
  end;
  TEmojiSegs = array of TEmojiSeg;

function EmojiSplit(const S: string): TEmojiSegs;
function HasEmoji(const S: string): Boolean;
{ bỏ hết emoji (chỗ không vẽ được) }
function StripEmoji(const S: string): string;
{ file PNG của emoji (tải nếu chưa có); '' = không có / không tải được }
function EmojiFile(const Name: string): string;
{ tỉ lệ rộng / cao của ảnh PNG (đọc IHDR); đọc không được → 1 }
function PngAspect(const FN: string): Double;
{ cờ quốc gia (ảnh chữ nhật ~ 3:2 – chỗ trên dòng rộng hơn emoji thường) }
function IsFlagEmoji(const Name: string): Boolean;
{ bề rộng chữ theo phông TTF ở cỡ Size px; FontFile rỗng / đọc không được → ước lượng 0,56 × cỡ mỗi ký tự }
function TtfTextWidth(const FontFile, S: string; Size: Integer): Integer;
{ đọc được số đo phông (TTF / OTF đơn; .ttc, phông hệ thống chưa biết đường dẫn → False: không đặt emoji theo đo đạc được) }
function TtfUsable(const FontFile: string): Boolean;

implementation

uses
  StrUtils, Math, tva_sys, tva_model;

{ ───────── tách emoji ───────── }

function IsEmojiCp(c: Cardinal): Boolean;
begin
  Result := ((c >= $1F000) and (c <= $1FAFF)) or ((c >= $2600) and (c <= $27BF)) or ((c >= $2B00) and (c <= $2BFF)) or
    ((c >= $2300) and (c <= $23FF)) or (c = $3030) or (c = $303D) or (c = $3297) or (c = $3299) or (c = $2194) or (c = $2195) or
    ((c >= $2196) and (c <= $2199)) or (c = $21A9) or (c = $21AA) or (c = $2934) or (c = $2935) or (c = $25B6) or (c = $25C0) or
    ((c >= $25FB) and (c <= $25FE)) or (c = $2122) or (c = $2139) or (c = $203C) or (c = $2049);
end;

{ ký tự BMP mặc định hiện dạng emoji (không cần FE0F) – Unicode Emoji_Presentation; ký tự khác (™ © ↗ ✔…) chỉ là emoji khi có FE0F sau }
function IsEmojiDefault(c: Cardinal): Boolean;
begin
  case c of
    $231A, $231B, $23E9..$23EC, $23F0, $23F3, $25FD, $25FE, $2614, $2615, $2648..$2653, $267F, $2693, $26A1, $26AA, $26AB,
    $26BD, $26BE, $26C4, $26C5, $26CE, $26D4, $26EA, $26F2, $26F3, $26F5, $26FA, $26FD, $2705, $270A, $270B, $2728, $274C,
    $274E, $2753..$2755, $2757, $2795..$2797, $27B0, $27BF, $2B1B, $2B1C, $2B50, $2B55:
      Result := True;
  else
    Result := False;
  end;
end;

{ ký tự gắn vào emoji trước: FE0E/FE0F, tông da, chữ ⃣ }
function IsModCp(c: Cardinal): Boolean;
begin
  Result := (c = $FE0F) or (c = $FE0E) or ((c >= $1F3FB) and (c <= $1F3FF)) or (c = $20E3) or ((c >= $E0020) and (c <= $E007F));
end;

{ UTF-8 → mảng mã ký tự + vị trí byte }
procedure Decode(const S: string; out Cps: array of Cardinal; out Starts: array of Integer; out N: Integer);
var
  i, k, len: Integer;
  b: Byte;
  c: Cardinal;
begin
  N := 0;
  i := 1;
  while (i <= Length(S)) and (N <= High(Cps)) do
  begin
    b := Ord(S[i]);
    if b < $80 then begin c := b; len := 1; end
    else if b and $E0 = $C0 then begin c := b and $1F; len := 2; end
    else if b and $F0 = $E0 then begin c := b and $0F; len := 3; end
    else if b and $F8 = $F0 then begin c := b and $07; len := 4; end
    else begin c := b; len := 1; end;
    for k := 1 to len - 1 do
      if i + k <= Length(S) then
        c := (c shl 6) or (Ord(S[i + k]) and $3F);
    Cps[N] := c;
    Starts[N] := i;
    Inc(N);
    Inc(i, len);
  end;
end;

function EmojiSplit(const S: string): TEmojiSegs;
var
  cps: array of Cardinal;
  st: array of Integer;
  n, i, j, k: Integer;
  name, txt: string;
  isRi: Boolean;

  procedure Add(IsE: Boolean; const T, Nm: string);
  begin
    if T = '' then
      Exit;
    if (not IsE) and (Length(Result) > 0) and not Result[High(Result)].IsEmoji then
    begin
      Result[High(Result)].Text := Result[High(Result)].Text + T;
      Exit;
    end;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)].IsEmoji := IsE;
    Result[High(Result)].Text := T;
    Result[High(Result)].Name := Nm;
  end;

  { cụm emoji bắt đầu ở Idx? – ký tự ngoài BMP trong vùng emoji, ký tự BMP mặc định emoji / có FE0F theo sau, phím số 3️⃣ }
  function StartsEmoji(Idx: Integer): Boolean;
  var
    c: Cardinal;
  begin
    c := cps[Idx];
    if ((c >= Ord('0')) and (c <= Ord('9'))) or (c = Ord('#')) or (c = Ord('*')) then
      Exit((Idx + 1 < n) and ((cps[Idx + 1] = $20E3) or (cps[Idx + 1] = $FE0F) and (Idx + 2 < n) and (cps[Idx + 2] = $20E3)));
    if not IsEmojiCp(c) then
      Exit(False);
    Result := (c > $FFFF) or IsEmojiDefault(c) or ((Idx + 1 < n) and (cps[Idx + 1] = $FE0F));
  end;

  function ByteEnd(Idx: Integer): Integer;   // vị trí byte sau ký tự Idx
  begin
    if Idx + 1 < n then
      Result := st[Idx + 1]
    else
      Result := Length(S) + 1;
  end;

begin
  Result := nil;
  SetLength(cps, Length(S) + 1);
  SetLength(st, Length(S) + 1);
  Decode(S, cps, st, n);
  i := 0;
  while i < n do
  begin
    if not StartsEmoji(i) then
    begin
      j := i;
      while (j < n) and not StartsEmoji(j) do
        Inc(j);
      // ký tự gắn lẻ (FE0F sau chữ thường…) giữ nguyên trong đoạn chữ
      txt := Copy(S, st[i], ByteEnd(j - 1) - st[i]);
      Add(False, txt, '');
      i := j;
      Continue;
    end;
    // cụm emoji: emoji (+ gắn) (+ ZWJ emoji …); cờ = 2 chữ cái vùng
    j := i;
    isRi := (cps[i] >= $1F1E6) and (cps[i] <= $1F1FF);
    Inc(j);
    if isRi and (j < n) and (cps[j] >= $1F1E6) and (cps[j] <= $1F1FF) then
      Inc(j)
    else
      while j < n do
      begin
        if IsModCp(cps[j]) then
          Inc(j)
        else if (cps[j] = $200D) and (j + 1 < n) and (IsEmojiCp(cps[j + 1]) or (cps[j + 1] = $2640) or (cps[j + 1] = $2642)) then
          Inc(j, 2)
        else
          Break;
      end;
    name := '';
    for k := i to j - 1 do
      if (cps[k] <> $FE0F) and (cps[k] <> $FE0E) then
        name := name + IfThen(name <> '', '_', '') + LowerCase(IntToHex(cps[k], 4));   // tên file Noto: tối thiểu 4 chữ số (0033_20e3)
    Add(True, Copy(S, st[i], ByteEnd(j - 1) - st[i]), name);
    i := j;
  end;
end;

function HasEmoji(const S: string): Boolean;
var
  sg: TEmojiSeg;
begin
  Result := False;
  for sg in EmojiSplit(S) do
    if sg.IsEmoji then
      Exit(True);
end;

function StripEmoji(const S: string): string;
var
  sg: TEmojiSeg;
begin
  Result := '';
  for sg in EmojiSplit(S) do
    if not sg.IsEmoji then
      Result := Result + sg.Text;
  // khoảng trắng đôi do bỏ emoji
  while Pos('  ', Result) > 0 do
    Result := StringReplace(Result, '  ', ' ', [rfReplaceAll]);
  Result := Trim(Result);
end;

{ ───────── hình emoji (Noto Color Emoji, Apache 2.0) ───────── }

const
  NOTO_BASE = 'https://raw.githubusercontent.com/googlefonts/noto-emoji/main/2D/png/512/';
  // cờ quốc gia: ảnh chữ nhật theo mã nước (VN.png) – miền công cộng
  FLAG_BASE = 'https://raw.githubusercontent.com/googlefonts/noto-emoji/main/third_party/region-flags/png/';

{ "1f1fb_1f1f3" → "VN"; không phải cờ → '' }
function FlagCode(const Name: string): string;
var
  a, b: Integer;
begin
  Result := '';
  if (Length(Name) <> 11) or (Name[6] <> '_') then
    Exit;
  a := StrToIntDef('$' + Copy(Name, 1, 5), 0) - $1F1E6;
  b := StrToIntDef('$' + Copy(Name, 7, 5), 0) - $1F1E6;
  if (a >= 0) and (a < 26) and (b >= 0) and (b < 26) then
    Result := Chr(Ord('A') + a) + Chr(Ord('A') + b);
end;

var
  GEmojiLock: TRTLCriticalSection;

function CopyBytes(const A, B: string): Boolean;
var
  fa, fb: TFileStream;
begin
  Result := False;
  try
    fa := TFileStream.Create(A, fmOpenRead or fmShareDenyNone);
    try
      fb := TFileStream.Create(B, fmCreate);
      try
        fb.CopyFrom(fa, 0);
        Result := True;
      finally
        fb.Free;
      end;
    finally
      fa.Free;
    end;
  except
    Result := False;
  end;
end;

function PngAspect(const FN: string): Double;
var
  f: TFileStream;
  b: array[0..23] of Byte;
  pw, ph: Cardinal;
begin
  Result := 1;
  try
    f := TFileStream.Create(FN, fmOpenRead or fmShareDenyNone);
    try
      if f.Read(b, 24) <> 24 then
        Exit;
    finally
      f.Free;
    end;
  except
    Exit;
  end;
  if (b[1] <> Ord('P')) or (b[12] <> Ord('I')) then
    Exit;
  pw := (b[16] shl 24) or (b[17] shl 16) or (b[18] shl 8) or b[19];
  ph := (b[20] shl 24) or (b[21] shl 16) or (b[22] shl 8) or b[23];
  if (pw > 0) and (ph > 0) then
    Result := EnsureRange(pw / ph, 0.5, 2.5);
end;

function IsFlagEmoji(const Name: string): Boolean;
begin
  Result := FlagCode(Name) <> '';
end;

function EmojiFile(const Name: string): string;
var
  dir, f, tmp, base, o, cu: string;
  a: TStringArray;
  ok, notFound: Boolean;
  rc: Integer;
begin
  Result := '';
  notFound := True;
  if (Name = '') or (Length(Name) > 120) then
    Exit;
  dir := DataDir + 'emoji' + PathDelim;
  f := dir + 'emoji_u' + Name + '.png';
  if FileExists(f) then
    Exit(f);
  // đã thử: kho không có hình (404) → 7 ngày sau thử lại; lỗi mạng (file rỗng) → 1 giờ
  if FileExists(f + '.none') and (Now - FileDateToDateTime(FileAge(f + '.none')) < IfThen(FileSizeOf(f + '.none') > 0, 7, 1 / 24)) then
    Exit;
  base := GetEnvironmentVariable('TVA_EMOJI_BASE');
  if base = '' then
    base := NOTO_BASE;
  EnterCriticalSection(GEmojiLock);
  try
    if FileExists(f) then
      Exit(f);
    // luồng khác vừa thử và không tải được (đang chờ khoá) → không tải lại
    if FileExists(f + '.none') and (Now - FileDateToDateTime(FileAge(f + '.none')) < IfThen(FileSizeOf(f + '.none') > 0, 7, 1 / 24)) then
      Exit;
    ForceDirectories(dir);
    if DirectoryExists(base) then
    begin
      // thử nghiệm: thư mục có sẵn hình
      ok := FileExists(IncludeTrailingPathDelimiter(base) + ExtractFileName(f)) and
        CopyBytes(IncludeTrailingPathDelimiter(base) + ExtractFileName(f), f);
    end
    else
    begin
      cu := CurlExe;
      ok := False;
      notFound := False;   // không có curl / lỗi mạng: thử lại sau 1 giờ
      if cu <> '' then
      begin
        tmp := f + '.part';
        a := ['-sSL', '--fail', '-m', '20'];
        a := Concat(a, CurlProxyArgs(Store.Settings.Proxy));
        if (FlagCode(Name) <> '') and (GetEnvironmentVariable('TVA_EMOJI_BASE') = '') then
          a := Concat(a, ['-o', tmp, FLAG_BASE + FlagCode(Name) + '.png'])
        else
          a := Concat(a, ['-o', tmp, base + ExtractFileName(f)]);
        rc := RunCapture(cu, a, o, 30000);
        ok := (rc = 0) and FileExists(tmp) and (FileSizeOf(tmp) > 100);
        notFound := rc = 22;   // curl --fail: máy chủ trả lỗi HTTP (không có hình)
        if ok then
          ok := RenameFile(tmp, f)
        else
          DeleteFile(tmp);
      end;
    end;
    if ok then
    begin
      DeleteFile(f + '.none');
      Result := f;
    end
    else
      with TStringList.Create do
      try
        if notFound then
          Add('404');
        try
          SaveToFile(f + '.none');
        except
        end;
      finally
        Free;
      end;
  finally
    LeaveCriticalSection(GEmojiLock);
  end;
end;

{ ───────── đo chữ theo phông TTF (cmap 4 / 12 + hmtx) ───────── }

type
  TTtf = class
    Data: TBytes;
    Upem, NumH: Integer;
    HmtxOff, Cmap4, Cmap12: Integer;
    function U16(o: Integer): Cardinal;
    function U32(o: Integer): Cardinal;
    function Glyph(c: Cardinal): Integer;
    function Adv(g: Integer): Integer;
  end;

function TTtf.U16(o: Integer): Cardinal;
begin
  if (o < 0) or (o + 1 >= Length(Data)) then
    Exit(0);
  Result := (Cardinal(Data[o]) shl 8) or Data[o + 1];
end;

function TTtf.U32(o: Integer): Cardinal;
begin
  Result := (U16(o) shl 16) or U16(o + 2);
end;

function TTtf.Glyph(c: Cardinal): Integer;
var
  n, i, segX2, endO, startO, deltaO, rangeO: Integer;
  sc, ec, ro: Cardinal;
begin
  Result := 0;
  if Cmap12 > 0 then
  begin
    n := U32(Cmap12 + 12);
    for i := 0 to n - 1 do
    begin
      sc := U32(Cmap12 + 16 + i * 12);
      ec := U32(Cmap12 + 20 + i * 12);
      if (c >= sc) and (c <= ec) then
        Exit(U32(Cmap12 + 24 + i * 12) + (c - sc));
    end;
    Exit;
  end;
  if (Cmap4 <= 0) or (c > $FFFF) then
    Exit;
  segX2 := U16(Cmap4 + 6);
  endO := Cmap4 + 14;
  startO := endO + segX2 + 2;
  deltaO := startO + segX2;
  rangeO := deltaO + segX2;
  for i := 0 to segX2 div 2 - 1 do
    if c <= U16(endO + i * 2) then
    begin
      sc := U16(startO + i * 2);
      if c < sc then
        Exit(0);
      ro := U16(rangeO + i * 2);
      if ro = 0 then
        Exit((c + U16(deltaO + i * 2)) and $FFFF);
      Result := U16(rangeO + i * 2 + ro + (c - sc) * 2);
      if Result <> 0 then
        Result := (Result + U16(deltaO + i * 2)) and $FFFF;
      Exit;
    end;
end;

function TTtf.Adv(g: Integer): Integer;
begin
  if NumH <= 0 then
    Exit(Upem div 2);
  if g >= NumH then
    g := NumH - 1;
  Result := U16(HmtxOff + g * 4);
end;

var
  GTtfFile: string;
  GTtf: TTtf;
  GTtfLock: TRTLCriticalSection;   // riêng với khoá tải emoji: đo chữ không phải chờ lượt tải emoji (tới 30 giây)

function LoadTtf(const FN: string): TTtf;
var
  fs: TFileStream;
  t: TTtf;
  n, i, o, nt, sub, plat, enc, fmt: Integer;
  tag: string;
  head, hhea, cmap: Integer;
begin
  if (FN = GTtfFile) and (GTtf <> nil) then
    Exit(GTtf);
  Result := nil;
  if (FN = '') or not FileExists(FN) then
    Exit;
  t := TTtf.Create;
  try
    fs := TFileStream.Create(FN, fmOpenRead or fmShareDenyNone);
    try
      SetLength(t.Data, fs.Size);
      if fs.Size > 0 then
        fs.ReadBuffer(t.Data[0], fs.Size);
    finally
      fs.Free;
    end;
    n := t.U16(4);
    head := 0;
    hhea := 0;
    cmap := 0;
    t.HmtxOff := 0;
    for i := 0 to n - 1 do
    begin
      o := 12 + i * 16;
      if o + 16 > Length(t.Data) then
        Break;
      tag := Chr(t.Data[o]) + Chr(t.Data[o + 1]) + Chr(t.Data[o + 2]) + Chr(t.Data[o + 3]);
      if tag = 'head' then head := t.U32(o + 8)
      else if tag = 'hhea' then hhea := t.U32(o + 8)
      else if tag = 'hmtx' then t.HmtxOff := t.U32(o + 8)
      else if tag = 'cmap' then cmap := t.U32(o + 8);
    end;
    if (head = 0) or (hhea = 0) or (cmap = 0) or (t.HmtxOff = 0) then
    begin
      t.Free;
      Exit;
    end;
    t.Upem := Max(16, t.U16(head + 18));
    t.NumH := t.U16(hhea + 34);
    nt := t.U16(cmap + 2);
    for i := 0 to nt - 1 do
    begin
      plat := t.U16(cmap + 4 + i * 8);
      enc := t.U16(cmap + 6 + i * 8);
      sub := cmap + Integer(t.U32(cmap + 8 + i * 8));
      fmt := t.U16(sub);
      if (fmt = 12) and ((plat = 3) and (enc = 10) or (plat = 0)) then
        t.Cmap12 := sub
      else if (fmt = 4) and ((plat = 3) and (enc = 1) or (plat = 0)) and (t.Cmap4 = 0) then
        t.Cmap4 := sub;
    end;
  except
    t.Free;
    Exit;
  end;
  FreeAndNil(GTtf);
  GTtf := t;
  GTtfFile := FN;
  Result := t;
end;

function TtfUsable(const FontFile: string): Boolean;
begin
  EnterCriticalSection(GTtfLock);
  try
    Result := LoadTtf(FontFile) <> nil;
  finally
    LeaveCriticalSection(GTtfLock);
  end;
end;

function TtfTextWidth(const FontFile, S: string; Size: Integer): Integer;
var
  t: TTtf;
  cps: array of Cardinal;
  st: array of Integer;
  n, i: Integer;
  sum: Int64;
begin
  SetLength(cps, Length(S) + 1);
  SetLength(st, Length(S) + 1);
  Decode(S, cps, st, n);
  EnterCriticalSection(GTtfLock);
  try
    t := LoadTtf(FontFile);
    if t = nil then
      Exit(Round(n * Size * 0.56));
    sum := 0;
    for i := 0 to n - 1 do
      Inc(sum, t.Adv(t.Glyph(cps[i])));
    Result := Round(sum * Size / t.Upem);
  finally
    LeaveCriticalSection(GTtfLock);
  end;
end;

initialization
  InitCriticalSection(GEmojiLock);
  InitCriticalSection(GTtfLock);

finalization
  FreeAndNil(GTtf);
  DoneCriticalSection(GTtfLock);
  DoneCriticalSection(GEmojiLock);

end.
