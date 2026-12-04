{ tVideoAuto – tự cập nhật từ GitHub Releases.
  1. Hỏi https://api.github.com/repos/<UpdateRepo>/releases/latest (bản "latest", bỏ qua bản nháp / thử nghiệm).
  2. So số phiên bản (thẻ v1.2.3) với AppVersion; chọn file đúng hệ điều hành: *win64*.zip / *macos*.zip.
  3. Tải bằng curl vào thư mục cạnh app, kiểm tra dung lượng + SHA-256 (trường "digest" GitHub ghi sẵn cho mỗi file).
  4. Áp dụng – Windows: đổi tên exe đang chạy thành *.old (Windows cho phép), chép file mới vào, mở lại app;
     lần mở sau tự xoá *.old. macOS: thay cả gói .app (giải nén bằng ditto để giữ quyền chạy).
     Linux / thư mục không ghi được: mở trang phát hành để tải tay.
  Không phụ thuộc LCL. }
unit tva_update;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

type
  TUpdateInfo = record
    Ok: Boolean;            // hỏi được máy chủ (False → Err)
    Newer: Boolean;         // có bản mới hơn bản đang chạy
    Version: string;        // '1.2.3'
    Notes: string;          // ghi chú phát hành (rút gọn)
    PageUrl: string;        // trang phát hành
    AssetName: string;      // file cho hệ điều hành này ('' → chỉ mở trang)
    AssetUrl: string;
    AssetSize: Int64;
    Sha256: string;         // chữ thường hex, '' nếu GitHub không ghi
    Err: string;
  end;

{ so phiên bản: -1 nếu A < B, 0 bằng, 1 lớn hơn ('v1.2.10' > '1.2.9') }
function CompareVersion(const A, B: string): Integer;
function CheckForUpdate: TUpdateInfo;
{ tải file cập nhật → đường dẫn file zip; Progress đọc được từ luồng khác (byte đã tải) }
function DownloadUpdate(const U: TUpdateInfo; out ZipFile, Err: string): Boolean;
{ True nếu bản này cập nhật tại chỗ được (Windows / macOS, thư mục app ghi được) }
function CanSelfUpdate: Boolean;
{ thay file app bằng bản mới – gọi khi đã dừng các việc đang chạy; xong thì mở lại app }
function ApplyUpdate(const ZipFile: string; out Err: string): Boolean;
{ gọi khi khởi động: xoá file *.old / thư mục tạm của lần cập nhật trước }
procedure CleanupUpdate;
function UpdateStageDir: string;
function Sha256File(const FN: string): string;

implementation

uses
  StrUtils, fpjson, jsonparser, Zipper, tva_brand, tva_sys, tva_model, tva_i18n;

{ ---------- SHA-256 (FIPS 180-4) ---------- }

const
  K256: array[0..63] of LongWord = (
    $428a2f98, $71374491, $b5c0fbcf, $e9b5dba5, $3956c25b, $59f111f1, $923f82a4, $ab1c5ed5,
    $d807aa98, $12835b01, $243185be, $550c7dc3, $72be5d74, $80deb1fe, $9bdc06a7, $c19bf174,
    $e49b69c1, $efbe4786, $0fc19dc6, $240ca1cc, $2de92c6f, $4a7484aa, $5cb0a9dc, $76f988da,
    $983e5152, $a831c66d, $b00327c8, $bf597fc7, $c6e00bf3, $d5a79147, $06ca6351, $14292967,
    $27b70a85, $2e1b2138, $4d2c6dfc, $53380d13, $650a7354, $766a0abb, $81c2c92e, $92722c85,
    $a2bfe8a1, $a81a664b, $c24b8b70, $c76c51a3, $d192e819, $d6990624, $f40e3585, $106aa070,
    $19a4c116, $1e376c08, $2748774c, $34b0bcb5, $391c0cb3, $4ed8aa4a, $5b9cca4f, $682e6ff3,
    $748f82ee, $78a5636f, $84c87814, $8cc70208, $90befffa, $a4506ceb, $bef9a3f7, $c67178f2);

type
  TSha256 = record
    H: array[0..7] of LongWord;
    Buf: array[0..63] of Byte;
    BufLen: Integer;
    Total: QWord;
  end;

function Ror(X: LongWord; N: Integer): LongWord; inline;
begin
  Result := (X shr N) or (X shl (32 - N));
end;

procedure ShaBlock(var C: TSha256; const P: PByte);
var
  w: array[0..63] of LongWord;
  a, b, cc, d, e, f, g, h, t1, t2, s0, s1: LongWord;
  i: Integer;
begin
  for i := 0 to 15 do
    w[i] := (LongWord(P[i * 4]) shl 24) or (LongWord(P[i * 4 + 1]) shl 16) or (LongWord(P[i * 4 + 2]) shl 8) or P[i * 4 + 3];
  for i := 16 to 63 do
  begin
    s0 := Ror(w[i - 15], 7) xor Ror(w[i - 15], 18) xor (w[i - 15] shr 3);
    s1 := Ror(w[i - 2], 17) xor Ror(w[i - 2], 19) xor (w[i - 2] shr 10);
    w[i] := w[i - 16] + s0 + w[i - 7] + s1;
  end;
  a := C.H[0]; b := C.H[1]; cc := C.H[2]; d := C.H[3];
  e := C.H[4]; f := C.H[5]; g := C.H[6]; h := C.H[7];
  for i := 0 to 63 do
  begin
    s1 := Ror(e, 6) xor Ror(e, 11) xor Ror(e, 25);
    t1 := h + s1 + ((e and f) xor ((not e) and g)) + K256[i] + w[i];
    s0 := Ror(a, 2) xor Ror(a, 13) xor Ror(a, 22);
    t2 := s0 + ((a and b) xor (a and cc) xor (b and cc));
    h := g; g := f; f := e; e := d + t1;
    d := cc; cc := b; b := a; a := t1 + t2;
  end;
  Inc(C.H[0], a); Inc(C.H[1], b); Inc(C.H[2], cc); Inc(C.H[3], d);
  Inc(C.H[4], e); Inc(C.H[5], f); Inc(C.H[6], g); Inc(C.H[7], h);
end;

procedure ShaInit(out C: TSha256);
begin
  C.H[0] := $6a09e667; C.H[1] := $bb67ae85; C.H[2] := $3c6ef372; C.H[3] := $a54ff53a;
  C.H[4] := $510e527f; C.H[5] := $9b05688c; C.H[6] := $1f83d9ab; C.H[7] := $5be0cd19;
  C.BufLen := 0;
  C.Total := 0;
end;

procedure ShaUpdate(var C: TSha256; P: PByte; N: Integer);
var
  k: Integer;
begin
  Inc(C.Total, N);
  while N > 0 do
  begin
    k := 64 - C.BufLen;
    if k > N then
      k := N;
    Move(P^, C.Buf[C.BufLen], k);
    Inc(C.BufLen, k);
    Inc(P, k);
    Dec(N, k);
    if C.BufLen = 64 then
    begin
      ShaBlock(C, @C.Buf[0]);
      C.BufLen := 0;
    end;
  end;
end;

function ShaFinal(var C: TSha256): string;
var
  pad: array[0..71] of Byte;
  bits: QWord;
  n, i: Integer;
begin
  bits := C.Total * 8;
  FillChar(pad, SizeOf(pad), 0);
  pad[0] := $80;
  if C.BufLen < 56 then
    n := 56 - C.BufLen
  else
    n := 120 - C.BufLen;
  for i := 0 to 7 do
    pad[n + i] := Byte(bits shr (56 - i * 8));
  ShaUpdate(C, @pad[0], n + 8);
  Result := '';
  for i := 0 to 7 do
    Result := Result + LowerCase(IntToHex(C.H[i], 8));
end;

function Sha256File(const FN: string): string;
var
  fs: TFileStream;
  c: TSha256;
  buf: array[0..65535] of Byte;
  n: Integer;
begin
  Result := '';
  try
    fs := TFileStream.Create(FN, fmOpenRead or fmShareDenyNone);
  except
    Exit;
  end;
  try
    ShaInit(c);
    repeat
      n := fs.Read(buf, SizeOf(buf));
      if n > 0 then
        ShaUpdate(c, @buf[0], n);
    until n <= 0;
    Result := ShaFinal(c);
  finally
    fs.Free;
  end;
end;

{ ---------- phiên bản ---------- }

function CompareVersion(const A, B: string): Integer;
  function Parts(S: string): TStringArray;
  var
    p: Integer;
  begin
    S := Trim(S);
    if (S <> '') and (S[1] in ['v', 'V']) then
      Delete(S, 1, 1);
    p := Pos('-', S);   // 1.2.0-beta → 1.2.0
    if p > 0 then
      S := Copy(S, 1, p - 1);
    Result := S.Split(['.']);
  end;
var
  pa, pb: TStringArray;
  i, x, y: Integer;
begin
  pa := Parts(A);
  pb := Parts(B);
  for i := 0 to 3 do
  begin
    x := 0;
    y := 0;
    if i < Length(pa) then
      x := StrToIntDef(pa[i], 0);
    if i < Length(pb) then
      y := StrToIntDef(pb[i], 0);
    if x <> y then
      Exit(Ord(x > y) * 2 - 1);
  end;
  Result := 0;
end;

{ ---------- mạng ---------- }

function CurlArgs(const Extra: array of string): TStringArray;
var
  i: Integer;
begin
  Result := ['-sS', '-L', '-m', '600', '-A', AppName + '/' + AppVersion, '-H', 'Accept: application/vnd.github+json'];
  if Store.Settings.Proxy <> '' then
    Result := Concat(Result, ['-x', Store.Settings.Proxy]);
  for i := 0 to High(Extra) do
    Result := Concat(Result, [Extra[i]]);
end;

function AssetKey: string;
begin
  case OSName of
    'windows': Result := 'win64';
    'macos': Result := 'macos';
  else
    Result := '';
  end;
end;

function CheckForUpdate: TUpdateInfo;
var
  body, nm, dg: string;
  d: TJSONData;
  arr: TJSONArray;
  o: TJSONObject;
  i: Integer;
begin
  Result := Default(TUpdateInfo);
  if CurlExe = '' then
  begin
    Result.Err := 'curl?';
    Exit;
  end;
  if RunCapture(CurlExe, CurlArgs(['-m', '30', 'https://api.github.com/repos/' + UpdateRepo + '/releases/latest']),
    body, 40000) <> 0 then
  begin
    Result.Err := Trim(RightStr(body, 200));
    Exit;
  end;
  try
    d := GetJSON(body);
  except
    Result.Err := LeftStr(Trim(body), 120);
    Exit;
  end;
  try
    if not (d is TJSONObject) or (TJSONObject(d).Find('tag_name') = nil) then
    begin
      // 404 = chưa có bản phát hành nào (hoặc kho chưa công khai)
      if (d is TJSONObject) and (TJSONObject(d).Get('message', '') = 'Not Found') then
        Result.Err := _('chưa có bản phát hành công khai trên GitHub')
      else if d is TJSONObject then
        Result.Err := 'GitHub: ' + TJSONObject(d).Get('message', '?')
      else
        Result.Err := 'GitHub?';
      Exit;
    end;
    o := TJSONObject(d);
    Result.Ok := True;
    Result.Version := o.Get('tag_name', '');
    if (Result.Version <> '') and (Result.Version[1] in ['v', 'V']) then
      Delete(Result.Version, 1, 1);
    Result.PageUrl := o.Get('html_url', '');
    Result.Notes := LeftStr(o.Get('body', ''), 1500);
    Result.Newer := CompareVersion(Result.Version, AppVersion) > 0;
    if (AssetKey <> '') and (o.Find('assets') is TJSONArray) then
    begin
      arr := TJSONArray(o.Find('assets'));
      for i := 0 to arr.Count - 1 do
        if arr.Items[i] is TJSONObject then
        begin
          nm := TJSONObject(arr.Items[i]).Get('name', '');
          if (Pos(AssetKey, LowerCase(nm)) > 0) and AnsiEndsText('.zip', nm) then
          begin
            Result.AssetName := nm;
            Result.AssetUrl := TJSONObject(arr.Items[i]).Get('browser_download_url', '');
            Result.AssetSize := TJSONObject(arr.Items[i]).Get('size', Int64(0));
            dg := '';
            if TJSONObject(arr.Items[i]).Find('digest') is TJSONString then
              dg := TJSONObject(arr.Items[i]).Get('digest', '');
            if AnsiStartsText('sha256:', dg) then
              Result.Sha256 := LowerCase(Copy(dg, 8, MaxInt));
            Break;
          end;
        end;
    end;
  finally
    d.Free;
  end;
end;

{ ---------- vị trí cài đặt ---------- }

{ macOS: …/tVideoAuto.app (ParamStr(0) = …/tVideoAuto.app/Contents/MacOS/tVideoAuto) }
function MacBundle: string;
begin
  Result := ExtractFileDir(ExtractFileDir(ExtractFileDir(ParamStr(0))));
  if not AnsiEndsText('.app', Result) then
    Result := '';
end;

function InstallParent: string;
begin
  if OSName = 'macos' then
    Result := IncludeTrailingPathDelimiter(ExtractFileDir(MacBundle))
  else
    Result := ExeDir;
end;

function UpdateStageDir: string;
begin
  Result := InstallParent + '.tva-update' + PathDelim;
end;

function DirWritable(const Dir: string): Boolean;
var
  fn: string;
  h: THandle;
begin
  fn := IncludeTrailingPathDelimiter(Dir) + '.tva-write-test';
  h := FileCreate(fn);
  Result := h <> THandle(-1);
  if Result then
  begin
    FileClose(h);
    DeleteFile(fn);
  end;
end;

function CanSelfUpdate: Boolean;
begin
  case OSName of
    'windows': Result := DirWritable(ExeDir);
    'macos': Result := (MacBundle <> '') and DirWritable(InstallParent);
  else
    Result := False;
  end;
end;

function DownloadUpdate(const U: TUpdateInfo; out ZipFile, Err: string): Boolean;
var
  o, got: string;
begin
  Result := False;
  Err := '';
  ZipFile := '';
  if U.AssetUrl = '' then
  begin
    Err := 'no asset';
    Exit;
  end;
  ForceDirectories(UpdateStageDir);
  ZipFile := UpdateStageDir + SafeFileName(U.AssetName);
  DeleteFile(ZipFile);
  if RunCapture(CurlExe, CurlArgs(['-f', '-o', ZipFile, U.AssetUrl]), o, 900000) <> 0 then
  begin
    Err := Trim(RightStr(o, 200));
    Exit;
  end;
  if (U.AssetSize > 0) and (FileSizeOf(ZipFile) <> U.AssetSize) then
  begin
    Err := Format('size %d <> %d', [FileSizeOf(ZipFile), U.AssetSize]);
    Exit;
  end;
  if U.Sha256 <> '' then
  begin
    got := Sha256File(ZipFile);
    if got <> U.Sha256 then
    begin
      Err := 'SHA-256 ' + got + ' <> ' + U.Sha256;
      DeleteFile(ZipFile);
      Exit;
    end;
  end;
  Result := True;
end;

{ ---------- áp dụng ---------- }

procedure RemoveTree(const Dir: string);
var
  sr: TSearchRec;
  p: string;
begin
  p := IncludeTrailingPathDelimiter(Dir);
  if FindFirst(p + '*', faAnyFile, sr) = 0 then
  try
    repeat
      if (sr.Name = '.') or (sr.Name = '..') then
        Continue;
      if (sr.Attr and faDirectory) <> 0 then
        RemoveTree(p + sr.Name)
      else
        DeleteFile(p + sr.Name);
    until FindNext(sr) <> 0;
  finally
    FindClose(sr);
  end;
  RemoveDir(Dir);
end;

function ApplyWindows(const ZipFile: string; out Err: string): Boolean;
var
  uz: TUnZipper;
  stage, dst: string;
  sr: TSearchRec;
  done: TStringList;
  i: Integer;
begin
  Result := False;
  stage := UpdateStageDir + 'new' + PathDelim;
  RemoveTree(stage);
  ForceDirectories(stage);
  uz := TUnZipper.Create;
  try
    uz.FileName := ZipFile;
    uz.OutputPath := stage;
    try
      uz.UnZipAllFiles;
    except
      on E: Exception do
      begin
        Err := E.Message;
        Exit;
      end;
    end;
  finally
    uz.Free;
  end;
  if not FileExists(stage + ExtractFileName(ParamStr(0))) then
  begin
    Err := ExtractFileName(ParamStr(0)) + '?';
    Exit;
  end;
  done := TStringList.Create;
  try
    if FindFirst(stage + '*', faAnyFile, sr) = 0 then
    try
      repeat
        if (sr.Attr and faDirectory) <> 0 then
          Continue;
        dst := ExeDir + sr.Name;
        if FileExists(dst) then
        begin
          DeleteFile(dst + '.old');
          // file đang chạy không xoá / ghi đè được nhưng đổi tên được
          if not RenameFile(dst, dst + '.old') then
          begin
            Err := sr.Name;
            Break;
          end;
          done.Add(dst);
        end;
        if not RenameFile(stage + sr.Name, dst) then
        begin
          Err := sr.Name;
          Break;
        end;
      until FindNext(sr) <> 0;
    finally
      FindClose(sr);
    end;
    if Err <> '' then
    begin
      // trả lại bản cũ
      for i := 0 to done.Count - 1 do
        if FileExists(done[i] + '.old') then
        begin
          DeleteFile(done[i]);
          RenameFile(done[i] + '.old', done[i]);
        end;
      Exit;
    end;
  finally
    done.Free;
  end;
  Result := True;
end;

function ApplyMac(const ZipFile: string; out Err: string): Boolean;
var
  app, stage, nw, o: string;
begin
  Result := False;
  app := MacBundle;
  stage := UpdateStageDir + 'new';
  RemoveTree(stage);
  ForceDirectories(stage);
  // ditto giữ quyền chạy / liên kết trong gói .app (Zipper thì không)
  if RunCapture('/usr/bin/ditto', ['-x', '-k', ZipFile, stage], o, 300000) <> 0 then
  begin
    Err := Trim(o);
    Exit;
  end;
  nw := IncludeTrailingPathDelimiter(stage) + ExtractFileName(app);
  if not DirectoryExists(nw) then
  begin
    Err := ExtractFileName(app) + '?';
    Exit;
  end;
  RemoveTree(app + '.old');
  if not RenameFile(app, app + '.old') then
  begin
    Err := app;
    Exit;
  end;
  if not RenameFile(nw, app) then
  begin
    RenameFile(app + '.old', app);
    Err := app;
    Exit;
  end;
  Result := True;
end;

function ApplyUpdate(const ZipFile: string; out Err: string): Boolean;
begin
  Err := '';
  case OSName of
    'windows': Result := ApplyWindows(ZipFile, Err);
    'macos': Result := ApplyMac(ZipFile, Err);
  else
    Err := OSName;
    Result := False;
  end;
end;

procedure CleanupUpdate;
var
  sr: TSearchRec;
begin
  try
    if OSName = 'macos' then
    begin
      if MacBundle <> '' then
        RemoveTree(MacBundle + '.old');
    end
    else if FindFirst(ExeDir + '*.old', faAnyFile, sr) = 0 then
    try
      repeat
        DeleteFile(ExeDir + sr.Name);
      until FindNext(sr) <> 0;
    finally
      FindClose(sr);
    end;
    if DirectoryExists(UpdateStageDir) then
      RemoveTree(UpdateStageDir);
  except
  end;
end;

end.
