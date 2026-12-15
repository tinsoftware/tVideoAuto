{ tVideoAuto – Kiểm tra trùng nội dung trước khi đăng (Duplicate content check).
  Dấu vân tay video (video fingerprint): lấy đều tối đa FP_FRAMES khung hình (ffmpeg, thu về 9×8 xám) → mỗi khung một dHash 64 bit.
  Hai video giống nhau khi phần lớn khung của video ngắn hơn có khung gần giống (khoảng cách Hamming ≤ FP_BITS) trong video kia –
  không phụ thuộc vị trí nên vẫn nhận ra khi cắt bớt đầu / cuối, đổi độ phân giải, nén lại.
  Mục đích: KHÔNG tự đăng trùng lên cùng một kênh (YouTube đánh giá thấp kênh đăng lặp) – không dùng để lách hệ thống phát hiện trùng.
  Nhật ký: DataDir/posted-fingerprints.jsonl – mỗi dòng {time, dest, fp, title, url}. Không LCL. }
unit tva_dupcheck;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

const
  FP_FRAMES = 16;
  FP_BITS = 10;          // ≤ 10/64 bit khác → coi là cùng khung hình
  FP_MATCH = 0.8;        // ≥ 80% khung khớp → trùng nội dung

type
  TFpMatch = record
    Found: Boolean;
    Score: Double;       // 0..1
    Title, Url, Time: string;
  end;

{ dấu vân tay: chuỗi hex 16 ký tự mỗi khung; '' = không đọc được (không có ffmpeg / file hỏng) }
function VideoFingerprint(const FileName: string): string;
{ 0..1 – tỉ lệ khung của bản ngắn hơn có khung gần giống ở bản kia }
function FpSimilarity(const A, B: string): Double;
{ video có dấu vân tay Fp đã đăng lên Dest chưa (Dest: 'yt:<id tài khoản>' · 'up:<id tài khoản>') }
function FpFindPosted(const Fp, Dest: string): TFpMatch;
procedure FpRecordPosted(const Fp, Dest, Title, Url: string);
{ nơi chỉ chép file (Drive / OneDrive / Dropbox / FTP / SFTP) – không phải "đăng", không kiểm tra trùng }
function FpDestChecks(const Kind: string): Boolean;

implementation

uses
  StrUtils, fpjson, jsonparser, tva_sys, tva_ffmpeg;

var
  FpLock: TRTLCriticalSection;

function FpFile: string;
begin
  Result := DataDir + 'posted-fingerprints.jsonl';
end;

function FpDestChecks(const Kind: string): Boolean;
begin
  Result := not AnsiMatchText(Kind, ['gdrive', 'onedrive', 'dropbox', 'ftp', 'sftp']);
end;

function VideoFingerprint(const FileName: string): string;
var
  ff, tmp, o: string;
  dur: Double;
  ms: TMemoryStream;
  p: PByte;
  n, f, x, yy: Integer;
  h: QWord;
begin
  Result := '';
  ff := FindTool('ffmpeg');
  if (ff = '') or not FileExists(FileName) then
    Exit;
  dur := FFDuration(FileName);
  if dur <= 0 then
    Exit;
  tmp := DataDir + 'fp-' + IntToHex(GetProcessID, 4) + IntToHex(GetTickCount64 and $FFFFFF, 6) + IntToHex(Random($FFFF), 4) + '.raw';
  try
    // khung cách đều trên cả video, thu nhỏ 9×8 xám (dHash) – nhanh vì chỉ giải mã khung cần lấy
    if RunCapture(ff, ['-hide_banner', '-loglevel', 'error', '-y', '-i', FileName, '-an', '-sn', '-vf',
      Format('fps=%s,scale=9:8:flags=area,format=gray', [FormatFloat('0.######', FP_FRAMES / dur, DefaultFormatSettings)]),
      '-frames:v', IntToStr(FP_FRAMES), '-f', 'rawvideo', tmp], o, 600000) <> 0 then
      Exit;
    ms := TMemoryStream.Create;
    try
      ms.LoadFromFile(tmp);
      n := ms.Size div 72;
      p := ms.Memory;
      for f := 0 to n - 1 do
      begin
        h := 0;
        for yy := 0 to 7 do
          for x := 0 to 7 do
          begin
            h := h shl 1;
            if p[f * 72 + yy * 9 + x] < p[f * 72 + yy * 9 + x + 1] then
              h := h or 1;
          end;
        if (h <> 0) and (h <> High(QWord)) then   // khung đen / trắng trơn không mang thông tin
          Result := Result + IntToHex(h, 16);
      end;
    finally
      ms.Free;
    end;
  finally
    DeleteFile(tmp);
  end;
end;

function PopCnt(V: QWord): Integer;
begin
  Result := 0;
  while V <> 0 do
  begin
    V := V and (V - 1);
    Inc(Result);
  end;
end;

function Hashes(const S: string): specialize TArray<QWord>;
var
  i: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S) div 16);
  for i := 0 to High(Result) do
    Result[i] := QWord(StrToQWordDef('$' + Copy(S, i * 16 + 1, 16), 0));
end;

function FpSimilarity(const A, B: string): Double;
var
  ha, hb, sh, lg: specialize TArray<QWord>;
  i, j, m: Integer;
begin
  Result := 0;
  ha := Hashes(A);
  hb := Hashes(B);
  if (Length(ha) < 4) or (Length(hb) < 4) then
    Exit;   // quá ít khung có thông tin – không kết luận
  if Length(ha) <= Length(hb) then
  begin
    sh := ha;
    lg := hb;
  end
  else
  begin
    sh := hb;
    lg := ha;
  end;
  m := 0;
  for i := 0 to High(sh) do
    for j := 0 to High(lg) do
      if PopCnt(sh[i] xor lg[j]) <= FP_BITS then
      begin
        Inc(m);
        Break;
      end;
  Result := m / Length(sh);
end;

function FpFindPosted(const Fp, Dest: string): TFpMatch;
var
  sl: TStringList;
  i: Integer;
  d: TJSONData;
  sc: Double;
begin
  Result := Default(TFpMatch);
  if (Fp = '') or (Dest = '') then
    Exit;
  sl := TStringList.Create;
  EnterCriticalSection(FpLock);
  try
    if FileExists(FpFile) then
      sl.LoadFromFile(FpFile);
  finally
    LeaveCriticalSection(FpLock);
  end;
  try
    for i := sl.Count - 1 downto 0 do
    begin
      try
        d := GetJSON(sl[i]);
      except
        Continue;
      end;
      try
        if not (d is TJSONObject) or (TJSONObject(d).Get('dest', '') <> Dest) then
          Continue;
        sc := FpSimilarity(Fp, TJSONObject(d).Get('fp', ''));
        if (sc >= FP_MATCH) and (sc > Result.Score) then
        begin
          Result.Found := True;
          Result.Score := sc;
          Result.Title := TJSONObject(d).Get('title', '');
          Result.Url := TJSONObject(d).Get('url', '');
          Result.Time := TJSONObject(d).Get('time', '');
          if sc >= 0.999 then
            Break;
        end;
      finally
        d.Free;
      end;
    end;
  finally
    sl.Free;
  end;
end;

procedure FpRecordPosted(const Fp, Dest, Title, Url: string);
var
  o: TJSONObject;
  f: TextFile;
begin
  if (Fp = '') or (Dest = '') then
    Exit;
  o := TJSONObject.Create(['time', FormatDateTime('yyyy-mm-dd hh:nn', Now), 'dest', Dest, 'fp', Fp, 'title', Title, 'url', Url]);
  EnterCriticalSection(FpLock);
  try
    AssignFile(f, FpFile);
    if FileExists(FpFile) then
      Append(f)
    else
      Rewrite(f);
    try
      WriteLn(f, o.AsJSON);
    finally
      CloseFile(f);
    end;
  finally
    LeaveCriticalSection(FpLock);
    o.Free;
  end;
end;

initialization
  InitCriticalSection(FpLock);

finalization
  DoneCriticalSection(FpLock);

end.
