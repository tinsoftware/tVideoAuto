{ tVideoAuto – Phụ đề tự động (Auto subtitles) + Chương tự động (Auto chapters). Không phụ thuộc LCL.
  - Nhận dạng giọng nói NGOẠI TUYẾN bằng whisper.cpp (whisper-cli): ffmpeg tách tiếng 16 kHz mono → whisper → .srt.
    Không gửi âm thanh đi đâu. Windows: app tự tải bản chạy sẵn của whisper.cpp (GitHub Releases) vào tools/whisper/;
    macOS: brew install whisper-cpp; Linux: gói whisper-cpp / tự build – app tìm whisper-cli trên PATH.
  - Mô hình nhận dạng giọng nói (ggml) tải về DataDir/models/ ở Cài đặt › Công cụ.
  - Chương tự động ({chapters}) theo luật YouTube: mốc đầu 00:00, ít nhất 3 chương, mỗi chương ≥ 10 giây, tăng dần;
    không đạt → chuỗi trống. Ranh giới chương đặt ở chỗ ngắt lời dài nhất gần các mốc chia đều; tên chương = câu đầu của chương.
  - Thử: TVA_WHISPER (whisper giả – tests/fake_whisper.py), TVA_WHISPER_MODEL_URL (máy chủ mô hình giả). }
unit tva_subs;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

type
  TSubSeg = record
    T0, T1: Double;      // giây
    Text: string;
  end;
  TSubSegs = array of TSubSeg;

  TSubLog = procedure(const Msg: string) of object;

const
  // mô hình whisper.cpp (ggml): khoá · tên file · dung lượng gần đúng (MB)
  SUB_MODELS: array[0..2] of string = ('base', 'small', 'turbo');
  SUB_MODEL_FILES: array[0..2] of string = ('ggml-base.bin', 'ggml-small.bin', 'ggml-large-v3-turbo-q5_0.bin');
  SUB_MODEL_MB: array[0..2] of Integer = (142, 466, 547);
  SUB_MODEL_URL = 'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/';
  // ngôn ngữ nói (Cài đặt › Công cụ) – mã whisper / ISO 639-1
  SUB_LANG_KEYS: array[0..10] of string = ('auto', 'vi', 'en', 'ja', 'ko', 'zh', 'th', 'id', 'es', 'fr', 'de');

// tên dễ hiểu của mô hình i: "Nhanh – base (142 MB)"
function SubModelTitle(I: Integer): string;
function SubModelIndex(const Key: string): Integer;
function SubModelPath(const Key: string): string;
function SubModelReady(const Key: string): Boolean;
// tải mô hình về DataDir/models (tải vào .part – tải tiếp được – rồi đổi tên)
function DownloadSubModel(const Key: string; Log: TSubLog; out Err: string): Boolean;
// whisper-cli ('' = chưa có)
function WhisperExe: string;
// Windows: tải whisper.cpp về tools/whisper; hệ khác: Err = cách cài
function InstallWhisper(Log: TSubLog; out Err: string): Boolean;
// sẵn sàng nhận dạng: có whisper + mô hình đang chọn; không → Err nói rõ thiếu gì
function SubsReady(out Err: string): Boolean;
// nhận dạng giọng nói Video → OutSrt (ngôn ngữ Settings.SubLang: auto / vi / en…); ngôn ngữ tự nhận ra được
// → OutSrt đổi thành "<tên>.<mã>.srt" (VD video.vi.srt) để biết ngôn ngữ khi tải phụ đề lên YouTube
function Transcribe(const Video: string; var OutSrt: string; out Err: string; Translate: Boolean = False; Words: Boolean = False): Boolean;
{ Words = True: whisper tách từng chữ (-ml 1 -sow) – mỗi mục SRT là một chữ kèm mốc thời gian (cho phụ đề chạy theo từng chữ) }
// phụ đề tiếng Anh dịch từ tiếng nói (whisper -tr) → "<tên>.en.srt" cạnh video (đã có thì dùng lại)
function EnsureEnSrt(const Video: string; out Err: string): string;
// file phụ đề đi kèm video: "<tên>.srt" hoặc "<tên>.<ngôn ngữ>.srt" (yt-dlp) – '' nếu không có
function SidecarSrt(const Video: string): string;
// có sẵn phụ đề đi kèm thì dùng, không thì nhận dạng → đường dẫn .srt hoặc '' + Err
function EnsureSrt(const Video: string; out Err: string): string;
function ParseSrt(const FN: string): TSubSegs;
// chương tự động từ phụ đề: "00:00 Tên chương" mỗi dòng – không đủ luật YouTube → ''
function MakeChapters(const Segs: TSubSegs; Duration: Double): string;
// kiểm tra chuỗi chương theo luật YouTube (mốc đầu 0, ≥ 3 mốc, mỗi chương ≥ 10 giây, tăng dần)
function ChaptersValid(const Text: string; Duration: Double): Boolean;
// ngôn ngữ phụ đề (ISO 639-1) đọc từ tên file .vi.srt, không có → Settings.SubLang; 'auto' → ''
function SrtLang(const Srt: string): string;
// chỉ phần ngôn ngữ trong tên file ("video.vi.srt" → "vi", "video.srt" → '')
function SrtLangOf(const Srt: string): string;
// file .srt đi kèm Video (mọi ngôn ngữ) – chuyển cùng khi đổi tên / chuyển thư mục video
procedure MoveSrts(const OldVideo, NewVideo: string);
{ phụ đề chạy theo từng chữ (kiểu Shorts / TikTok): từ danh sách chữ (Transcribe Words) →
  gom dòng (≤ KARAOKE_WORDS chữ, ngắt khi ngừng nói > 0,7 giây) → .ass karaoke (\k: chữ đang nói đổi sang màu nhấn) cho khung W×H;
  FontName / cỡ theo khung (dọc: chữ to ở 2/3 dưới, tránh nút của TikTok / Shorts) }
function WordsToAss(const Words: TSubSegs; const AssFile: string; W, H: Integer; const FontName: string): Boolean;
{ gom chữ thành câu phụ đề thường (≤ 42 ký tự / dòng) – .srt giữ cạnh video (chương tự động, tải phụ đề lên YouTube) }
function WordsToSrt(const Words: TSubSegs; const SrtFile: string): Boolean;

const
  KARAOKE_WORDS = 4;

implementation

uses
  StrUtils, Math, tva_sys, tva_model, tva_i18n;

function AssTime(T: Double): string;   // h:mm:ss.cc
var
  cs: Int64;
begin
  cs := Round(Max(0, T) * 100);
  Result := Format('%d:%.2d:%.2d.%.2d', [cs div 360000, cs div 6000 mod 60, cs div 100 mod 60, cs mod 100]);
end;

function AssEsc(const S: string): string;
begin
  // ASS không có cách thoát dấu \ trong chữ (\N = xuống dòng…) → đổi thành /; { } (khối lệnh) → ( )
  Result := StringReplace(StringReplace(StringReplace(Trim(S), '\', '/', [rfReplaceAll]), '{', '(', [rfReplaceAll]), '}', ')', [rfReplaceAll]);
  Result := StringReplace(Result, LineEnding, ' ', [rfReplaceAll]);
end;

type
  TIdx = array of Integer;

procedure AddIdx(var A: TIdx; V: Integer);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := V;
end;

{ chia danh sách chữ thành dòng: [a, b) mỗi dòng }
function WordLines(const Words: TSubSegs; MaxWords, MaxChars: Integer): TIdx;   // vị trí bắt đầu mỗi dòng + Length(Words)
var
  i, st, chars: Integer;
begin
  Result := nil;
  if Length(Words) = 0 then
    Exit;
  st := 0;
  chars := 0;
  AddIdx(Result, 0);
  for i := 0 to High(Words) do
  begin
    if (i > st) and ((i - st >= MaxWords) or (chars + Length(Words[i].Text) > MaxChars) or
      (Words[i].T0 - Words[i - 1].T1 > 0.7) or (Words[i - 1].Text <> '') and (Words[i - 1].Text[Length(Words[i - 1].Text)] in ['.', '!', '?', ','])) then
    begin
      st := i;
      chars := 0;
      AddIdx(Result, i);
    end;
    Inc(chars, Length(Words[i].Text) + 1);
  end;
  AddIdx(Result, Length(Words));
end;

function WordsToAss(const Words: TSubSegs; const AssFile: string; W, H: Integer; const FontName: string): Boolean;
var
  sl: TStringList;
  ln: TIdx;
  i, k, fs, mv: Integer;
  txt: string;
  t0, t1: Double;
begin
  Result := False;
  if (Length(Words) = 0) or (W <= 0) or (H <= 0) then
    Exit;
  // cỡ chữ theo cạnh ngắn: dọc 1080×1920 → ~92 px; ngang 1920×1080 → ~70 px (to, dễ đọc trên điện thoại)
  fs := Round(Min(W, H) * IfThen(H > W, 0.085, 0.065));
  mv := Round(H * IfThen(H > W, 0.24, 0.09));   // dọc: trên vùng nút / chú thích của TikTok, Shorts
  ln := WordLines(Words, KARAOKE_WORDS, 22);
  sl := TStringList.Create;
  try
    sl.Add('[Script Info]');
    sl.Add('ScriptType: v4.00+');
    sl.Add(Format('PlayResX: %d', [W]));
    sl.Add(Format('PlayResY: %d', [H]));
    sl.Add('WrapStyle: 2');
    sl.Add('ScaledBorderAndShadow: yes');
    sl.Add('');
    sl.Add('[V4+ Styles]');
    sl.Add('Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding');
    // \k: chữ đã / đang nói = PrimaryColour (vàng thương hiệu #FDE047), chưa nói = SecondaryColour (trắng); viền đen dày, bóng nhẹ
    sl.Add(Format('Style: Karaoke,%s,%d,&H0047E0FD,&H00FFFFFF,&H00000000,&H64000000,-1,0,0,0,100,100,0,0,1,%d,%d,2,%d,%d,%d,1',
      [FontName, fs, Max(3, fs div 12), Max(1, fs div 30), W div 12, W div 12, mv]));
    sl.Add('');
    sl.Add('[Events]');
    sl.Add('Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text');
    for i := 0 to High(ln) - 1 do
    begin
      t0 := Words[ln[i]].T0;
      t1 := Words[ln[i + 1] - 1].T1;
      txt := '';
      for k := ln[i] to ln[i + 1] - 1 do
      begin
        // thời gian của chữ (tính cả khoảng nghỉ trước chữ sau) theo phần trăm giây
        if k + 1 < ln[i + 1] then
          txt := txt + Format('{\k%d}', [Max(1, Round((Words[k + 1].T0 - Words[k].T0) * 100))])
        else
          txt := txt + Format('{\k%d}', [Max(1, Round((Words[k].T1 - Words[k].T0) * 100))]);
        txt := txt + AssEsc(Words[k].Text) + IfThen(k + 1 < ln[i + 1], ' ', '');
      end;
      sl.Add(Format('Dialogue: 0,%s,%s,Karaoke,,0,0,0,,%s', [AssTime(t0), AssTime(Max(t1, t0 + 0.3)), txt]));
    end;
    sl.SaveToFile(AssFile);
    Result := True;
  finally
    sl.Free;
  end;
end;

function SrtTime(T: Double): string;
var
  ms: Int64;
begin
  ms := Round(Max(0, T) * 1000);
  Result := Format('%.2d:%.2d:%.2d,%.3d', [ms div 3600000, ms div 60000 mod 60, ms div 1000 mod 60, ms mod 1000]);
end;

function WordsToSrt(const Words: TSubSegs; const SrtFile: string): Boolean;
var
  sl: TStringList;
  ln: TIdx;
  i, k: Integer;
  txt: string;
begin
  Result := False;
  if Length(Words) = 0 then
    Exit;
  ln := WordLines(Words, 14, 42);
  sl := TStringList.Create;
  try
    for i := 0 to High(ln) - 1 do
    begin
      txt := '';
      for k := ln[i] to ln[i + 1] - 1 do
        txt := txt + IfThen(txt <> '', ' ', '') + Trim(Words[k].Text);
      sl.Add(IntToStr(i + 1));
      sl.Add(SrtTime(Words[ln[i]].T0) + ' --> ' + SrtTime(Words[ln[i + 1] - 1].T1));
      sl.Add(txt);
      sl.Add('');
    end;
    sl.SaveToFile(SrtFile);
    Result := True;
  finally
    sl.Free;
  end;
end;

function SubModelTitle(I: Integer): string;
begin
  case I of
    0: Result := _('Nhanh');
    1: Result := _('Cân bằng (khuyên dùng)');
  else
    Result := _('Chính xác nhất');
  end;
  Result := Result + Format(' – %s (%d MB)', [SUB_MODELS[I], SUB_MODEL_MB[I]]);   {noi18n}
end;

function SubModelIndex(const Key: string): Integer;
var
  i: Integer;
begin
  Result := 1;
  for i := 0 to High(SUB_MODELS) do
    if SameText(SUB_MODELS[i], Key) then
      Exit(i);
end;

function ModelDir: string;
begin
  Result := DataDir + 'models' + PathDelim;
end;

function SubModelPath(const Key: string): string;
begin
  Result := ModelDir + SUB_MODEL_FILES[SubModelIndex(Key)];
end;

function SubModelReady(const Key: string): Boolean;
begin
  Result := FileExists(SubModelPath(Key)) and (FileSizeOf(SubModelPath(Key)) > 1024 * 1024);
end;

function CurlExe: string;
begin
  Result := FindTool('curl');
  {$IFDEF WINDOWS}
  if Result = '' then
    Result := GetEnvironmentVariable('SystemRoot') + '\System32\curl.exe';
  {$ENDIF}
end;

function DownloadSubModel(const Key: string; Log: TSubLog; out Err: string): Boolean;
var
  url, dst, part, o: string;
  i: Integer;
begin
  Err := '';
  i := SubModelIndex(Key);
  url := GetEnvironmentVariable('TVA_WHISPER_MODEL_URL');
  if url = '' then
    url := SUB_MODEL_URL;
  url := url + SUB_MODEL_FILES[i];
  dst := SubModelPath(Key);
  part := dst + '.part';
  ForceDirectories(ModelDir);
  if Assigned(Log) then
    Log(Format(_('Đang tải mô hình nhận dạng giọng nói %s (%d MB)…'), [SUB_MODELS[i], SUB_MODEL_MB[i]]));
  // không giới hạn tổng thời gian (mô hình tới ~1,6 GB) nhưng kết nối đứng yên 2 phút thì dừng – không treo việc / hộp cài mãi
  Result := (RunCapture(CurlExe, ['-L', '--fail', '--retry', '3', '-sS', '--connect-timeout', '30',
    '--speed-limit', '1', '--speed-time', '120', '-C', '-', '-o', part, url], o, 0) = 0) and
    (FileSizeOf(part) > 1024 * 1024);
  if Result then
  begin
    DeleteFile(dst);
    Result := RenameFile(part, dst);
  end;
  if not Result then
    Err := _('Không tải được mô hình: ') + Trim(o);
end;

function WhisperExe: string;
begin
  Result := GetEnvironmentVariable('TVA_WHISPER');
  if Result <> '' then
    Exit;
  Result := ToolsDir + 'whisper' + PathDelim + ExeName('whisper-cli');
  if FileExists(Result) then
    Exit;
  Result := FindTool('whisper-cli');
  if Result = '' then
    Result := FindTool('whisper-cpp');
end;

function InstallWhisper(Log: TSubLog; out Err: string): Boolean;
{$IFDEF WINDOWS}
var
  o, zip, dir: string;
{$ENDIF}
begin
  Err := '';
  if WhisperExe <> '' then
    Exit(True);
  {$IFDEF WINDOWS}
  dir := ToolsDir + 'whisper' + PathDelim;
  ForceDirectories(dir);
  zip := dir + 'whisper.zip';
  if Assigned(Log) then
    Log(_('Đang tải whisper.cpp…'));
  Result := (RunCapture(CurlExe, ['-L', '--fail', '--retry', '3', '-sS', '--connect-timeout', '30', '--speed-limit', '1',
    '--speed-time', '120', '-o', zip,
    'https://github.com/ggml-org/whisper.cpp/releases/latest/download/whisper-bin-x64.zip'], o, 0) = 0) and (FileSizeOf(zip) > 0);
  if Result then
  begin
    // giải nén cả gói (whisper-cli.exe cần các DLL đi kèm) rồi dồn .exe / .dll về tools/whisper/
    RunCapture('tar', ['-xf', zip, '-C', dir], o, 120000);
    DeleteFile(zip);
    if not FileExists(dir + 'whisper-cli.exe') then
      RunCapture('cmd', ['/c', 'for /r "' + dir + '" %f in (*.exe *.dll) do move /y "%f" "' + dir + '" >nul'], o, 60000);   {noi18n}
    Result := FileExists(dir + 'whisper-cli.exe');
  end;
  if not Result then
    Err := _('Không tải được whisper.cpp – thử lại sau.') + ' ' + Trim(o);
  {$ELSE}
  Result := False;
  {$IFDEF DARWIN}
  Err := _('macOS: cài whisper.cpp bằng Homebrew: brew install whisper-cpp – rồi mở lại app.');
  {$ELSE}
  Err := _('Linux: cài whisper.cpp (gói whisper-cpp, hoặc build từ github.com/ggml-org/whisper.cpp) để có lệnh whisper-cli.');
  {$ENDIF}
  {$ENDIF}
end;

function SubsReady(out Err: string): Boolean;
begin
  Err := '';
  if WhisperExe = '' then
    Err := _('Chưa có whisper.cpp – vào Cài đặt › Công cụ › Mô hình nhận dạng giọng nói.')
  else if (GetEnvironmentVariable('TVA_WHISPER') = '') and not SubModelReady(Store.Settings.SubModel) then
    Err := _('Chưa tải mô hình nhận dạng giọng nói – vào Cài đặt › Công cụ.');
  Result := Err = '';
end;

function CopyFile(const Src, Dst: string): Boolean;
var
  a, b: TFileStream;
begin
  Result := False;
  try
    a := TFileStream.Create(Src, fmOpenRead or fmShareDenyNone);
    try
      b := TFileStream.Create(Dst, fmCreate);
      try
        b.CopyFrom(a, 0);
        Result := True;
      finally
        b.Free;
      end;
    finally
      a.Free;
    end;
  except
    Result := False;
  end;
end;

function Transcribe(const Video: string; var OutSrt: string; out Err: string; Translate: Boolean; Words: Boolean): Boolean;
var
  wav, base, o, lang, det: string;
  p: Integer;
  thr: Integer;
  args: TStringArray;
begin
  Result := False;
  if not SubsReady(Err) then
    Exit;
  base := DataDir + 'asr-' + IntToHex(GetProcessID, 4) + IntToHex(GetTickCount64 and $FFFFFF, 6) + IntToHex(Random($FFFF), 4);
  wav := base + '.wav';
  try
    if RunCapture(FindTool('ffmpeg'), ['-y', '-loglevel', 'error', '-i', Video, '-vn', '-ac', '1', '-ar', '16000',
      '-c:a', 'pcm_s16le', wav], o, 0) <> 0 then
    begin
      Err := _('Không tách được tiếng: ') + Trim(o);
      Exit;
    end;
    lang := Store.Settings.SubLang;
    if lang = '' then
      lang := 'auto';
    thr := Max(2, Min(8, TThread.ProcessorCount));
    args := ['-m', SubModelPath(Store.Settings.SubModel), '-f', wav, '-l', lang, '-t', IntToStr(thr), '-osrt', '-of', base];
    if Translate then
      args := Concat(args, ['-tr']);   // dịch sang tiếng Anh (mô hình turbo không dịch – dùng base / small)
    if Words then
      args := Concat(args, ['-ml', '1', '-sow']);   // mỗi mục một chữ (tách ở khoảng trắng) kèm mốc thời gian
    if RunCapture(WhisperExe, args, o, 0) <> 0 then
    begin
      Err := _('whisper.cpp lỗi: ') + RightStr(Trim(o), 300);
      Exit;
    end;
    if not FileExists(base + '.srt') then
    begin
      Err := _('whisper.cpp không tạo được phụ đề.');
      Exit;
    end;
    // whisper-cli in "auto-detected language: vi (p = 0.97)"
    det := lang;
    if Translate then
      det := 'en';   // -tr: whisper dịch sang tiếng Anh
    p := Pos('auto-detected language:', o);
    if Translate then
      p := 0;
    if p > 0 then
      det := Trim(ExtractWord(1, Copy(o, p + 23, 20), [' ', '(', #10, #13]));
    if (det <> '') and (det <> 'auto') and (Length(det) <= 5) and SameText(ExtractFileExt(OutSrt), '.srt') and
      (SrtLangOf(OutSrt) = '') then
      OutSrt := ChangeFileExt(OutSrt, '') + '.' + LowerCase(det) + '.srt';
    DeleteFile(OutSrt);
    Result := RenameFile(base + '.srt', OutSrt) or CopyFile(base + '.srt', OutSrt);
    if not Result then
      Err := _('Không ghi được file phụ đề: ') + OutSrt;
  finally
    DeleteFile(wav);
    DeleteFile(base + '.srt');
  end;
end;

function EnsureEnSrt(const Video: string; out Err: string): string;
begin
  Err := '';
  Result := ChangeFileExt(Video, '') + '.en.srt';
  if FileExists(Result) then
    Exit;
  // large-v3-turbo không được huấn luyện để dịch: -tr vẫn ra chữ gốc → không gắn nhãn English sai
  if SameText(Store.Settings.SubModel, 'turbo') then
  begin
    Err := _('Mô hình "Chính xác nhất" (turbo) không dịch được sang tiếng Anh – chọn Nhanh / Cân bằng ở Cài đặt › Công cụ.');
    Exit('');
  end;
  if not Transcribe(Video, Result, Err, True) then
    Result := '';
end;

function SidecarSrt(const Video: string): string;
var
  sr: TSearchRec;
begin
  Result := ChangeFileExt(Video, '.srt');
  if FileExists(Result) then
    Exit;
  Result := '';
  if FindFirst(ChangeFileExt(Video, '') + '.*.srt', faAnyFile, sr) = 0 then
  try
    Result := ExtractFilePath(Video) + sr.Name;
  finally
    FindClose(sr);
  end;
end;

function EnsureSrt(const Video: string; out Err: string): string;
begin
  Err := '';
  Result := SidecarSrt(Video);
  if Result <> '' then
    Exit;
  Result := ChangeFileExt(Video, '.srt');
  if not Transcribe(Video, Result, Err) then
    Result := '';
end;

function SrtLangOf(const Srt: string): string;
var
  stem: string;
  i: Integer;
begin
  Result := '';
  stem := ChangeFileExt(ExtractFileName(Srt), '');
  if Pos('.', stem) = 0 then
    Exit;
  Result := Copy(stem, LastDelimiter('.', stem) + 1, 8);
  if (Length(Result) < 2) or (Length(Result) > 5) then
    Exit('');
  for i := 1 to Length(Result) do
    if not (Result[i] in ['a'..'z', 'A'..'Z', '-']) then
      Exit('');
end;

// "00:01:02,500" → 62.5
function SrtTime(const S: string): Double;
var
  p: TStringArray;
  t, sec, ms: string;
begin
  t := StringReplace(Trim(S), ',', '.', []);
  p := t.Split([':']);
  if Length(p) <> 3 then
    Exit(-1);
  sec := p[2];
  ms := '0';
  if Pos('.', sec) > 0 then
  begin
    ms := Copy(Copy(sec, Pos('.', sec) + 1, 3) + '000', 1, 3);
    sec := Copy(sec, 1, Pos('.', sec) - 1);
  end;
  Result := StrToIntDef(p[0], 0) * 3600 + StrToIntDef(p[1], 0) * 60 + StrToIntDef(sec, 0) + StrToIntDef(ms, 0) / 1000;
end;

// bỏ thẻ <i>…</i>, lệnh định dạng trong ngoặc nhọn, chú thích kiểu [Âm nhạc]
function StripTags(const S: string): string;
var
  i, depth: Integer;
begin
  Result := '';
  depth := 0;
  for i := 1 to Length(S) do
    if S[i] in ['<', '{', '['] then
      Inc(depth)
    else if (S[i] in ['>', '}', ']']) and (depth > 0) then
      Dec(depth)
    else if depth = 0 then
      Result := Result + S[i];
  while Pos('  ', Result) > 0 do
    Result := StringReplace(Result, '  ', ' ', [rfReplaceAll]);
end;

function ParseSrt(const FN: string): TSubSegs;
var
  sl: TStringList;
  i, a: Integer;
  ln, txt: string;
  seg: TSubSeg;
begin
  Result := nil;
  if not FileExists(FN) then
    Exit;
  sl := TStringList.Create;
  try
    sl.LoadFromFile(FN);
    i := 0;
    while i < sl.Count do
    begin
      ln := sl[i];
      a := Pos('-->', ln);
      if a > 0 then
      begin
        seg.T0 := SrtTime(Copy(ln, 1, a - 1));
        seg.T1 := SrtTime(Copy(ln, a + 3, 13));
        txt := '';
        Inc(i);
        while (i < sl.Count) and (Trim(sl[i]) <> '') do
        begin
          txt := txt + IfThen(txt <> '', ' ', '') + Trim(sl[i]);
          Inc(i);
        end;
        seg.Text := Trim(StripTags(txt));
        if (seg.T0 >= 0) and (seg.Text <> '') then
          Insert(seg, Result, Length(Result));
      end
      else
        Inc(i);
    end;
  finally
    sl.Free;
  end;
end;

function TimeStamp(Sec: Double; Long: Boolean): string;
var
  s: Integer;
begin
  s := Trunc(Sec);
  if Long then
    Result := Format('%d:%.2d:%.2d', [s div 3600, (s mod 3600) div 60, s mod 60])
  else
    Result := Format('%.2d:%.2d', [s div 60, s mod 60]);
end;

// chữ hoa của một ký tự (đủ tiếng Việt, không phụ thuộc locale của hệ điều hành)
function UpChar(C: WideChar): WideChar;
var
  w: Word;
begin
  w := Ord(C);
  case w of
    Ord('a')..Ord('z'): Dec(w, 32);
    $E0..$FE: if w <> $F7 then Dec(w, 32);                     // à á â ã è é ê ì í ò ó ô õ ù ú ý
    $0100..$017F: if Odd(w) and (w <> $0131) then Dec(w);     // ă đ ĩ ũ …
    $01A1: w := $01A0;                                         // ơ
    $01B0: w := $01AF;                                         // ư
    $1EA0..$1EF9: if Odd(w) then Dec(w);                       // ạ ả ấ … ỹ
  end;
  Result := WideChar(w);
end;

// tên chương: câu đầu, ≤ 60 ký tự, cắt ở ranh giới từ, bỏ dấu câu cuối, viết hoa chữ đầu
function ChapterTitle(const S: string): string;
var
  p, i: Integer;
  u: UnicodeString;
begin
  Result := Trim(S);
  for p := 13 to Length(Result) do
    if Result[p] in ['.', '?', '!'] then
    begin
      Result := Copy(Result, 1, p - 1);
      Break;
    end;
  u := UTF8Decode(Result);
  if Length(u) > 60 then
  begin
    i := 60;
    while (i > 30) and (u[i] <> ' ') do
      Dec(i);
    u := Copy(u, 1, i - 1) + '…';
  end;
  if Length(u) > 0 then
    u[1] := UpChar(u[1]);
  Result := Trim(UTF8Encode(u));
  while (Result <> '') and (Result[Length(Result)] in [',', ';', ':', '-', '.']) do
    SetLength(Result, Length(Result) - 1);
end;

function MakeChapters(const Segs: TSubSegs; Duration: Double): string;
var
  n, k, i, best, last: Integer;
  target, win, gap, bestGap, minLen: Double;
  starts: array of Integer;   // chỉ số đoạn phụ đề mở đầu mỗi chương
  long: Boolean;
  title: string;
begin
  Result := '';
  if (Length(Segs) < 3) or (Duration < 30) then
    Exit;
  // khoảng 1 chương / 2–3 phút, tối thiểu 3, tối đa 15
  n := EnsureRange(Round(Duration / 150), 3, 15);
  minLen := Max(10, Duration / (n * 3));
  starts := nil;
  Insert(0, starts, 0);
  last := 0;
  for k := 1 to n - 1 do
  begin
    target := Duration * k / n;
    win := Duration / (n * 2);
    best := -1;
    bestGap := -1;
    for i := last + 1 to High(Segs) do
    begin
      if Segs[i].T0 < target - win then
        Continue;
      if Segs[i].T0 > target + win then
        Break;
      if (Segs[i].T0 - Segs[starts[High(starts)]].T0 < minLen) or (Duration - Segs[i].T0 < minLen) then
        Continue;
      gap := Segs[i].T0 - Segs[i - 1].T1;   // chỗ ngắt lời dài nhất ≈ chuyển ý
      if gap > bestGap then
      begin
        bestGap := gap;
        best := i;
      end;
    end;
    if best > 0 then
    begin
      Insert(best, starts, Length(starts));
      last := best;
    end;
  end;
  if Length(starts) < 3 then
    Exit;
  long := Duration >= 3600;
  for k := 0 to High(starts) do
  begin
    title := ChapterTitle(Segs[starts[k]].Text);
    if title = '' then
      title := Format(_('Phần %d'), [k + 1]);
    if k = 0 then
      Result := TimeStamp(0, long) + ' ' + title
    else
      Result := Result + LineEnding + TimeStamp(Segs[starts[k]].T0, long) + ' ' + title;
  end;
  if not ChaptersValid(Result, Duration) then
    Result := '';
end;

function ChaptersValid(const Text: string; Duration: Double): Boolean;
var
  ln, ts: string;
  p: TStringArray;
  t, prev: Double;
  n, i: Integer;
begin
  Result := False;
  n := 0;
  prev := -1;
  for ln in Text.Split([#10]) do
  begin
    ts := Trim(ln);
    ts := Copy(ts, 1, Pos(' ', ts + ' ') - 1);
    if ts = '' then
      Continue;
    p := ts.Split([':']);
    if (Length(p) < 2) or (Length(p) > 3) then
      Exit;
    t := 0;
    for i := 0 to High(p) do
    begin
      if StrToIntDef(p[i], -1) < 0 then
        Exit;
      t := t * 60 + StrToInt(p[i]);
    end;
    if (n = 0) and (t <> 0) then
      Exit;
    if (n > 0) and (t - prev < 10) then
      Exit;
    prev := t;
    Inc(n);
  end;
  Result := (n >= 3) and ((Duration <= 0) or (Duration - prev >= 10));
end;

function SrtLang(const Srt: string): string;
begin
  Result := SrtLangOf(Srt);
  if Result = '' then
    Result := Store.Settings.SubLang;
  if SameText(Result, 'auto') then
    Result := '';
end;

procedure MoveSrts(const OldVideo, NewVideo: string);
var
  sr: TSearchRec;
  dir, oldStem, newStem: string;
begin
  dir := ExtractFilePath(OldVideo);
  oldStem := ChangeFileExt(ExtractFileName(OldVideo), '');
  newStem := ChangeFileExt(NewVideo, '');
  if FindFirst(dir + oldStem + '*.srt', faAnyFile, sr) = 0 then
  try
    repeat
      // chỉ "<tên>.srt" và "<tên>.<mã>.srt"
      if SameText(sr.Name, oldStem + '.srt') or ((Copy(sr.Name, Length(oldStem) + 1, 1) = '.') and
        (SrtLangOf(sr.Name) <> '') and SameText(ChangeFileExt(ChangeFileExt(sr.Name, ''), ''), oldStem)) then
        if not RenameFile(dir + sr.Name, newStem + Copy(sr.Name, Length(oldStem) + 1, MaxInt)) then
          if CopyFile(dir + sr.Name, newStem + Copy(sr.Name, Length(oldStem) + 1, MaxInt)) then
            DeleteFile(dir + sr.Name);
    until FindNext(sr) <> 0;
  finally
    FindClose(sr);
  end;
end;

end.
