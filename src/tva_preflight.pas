unit tva_preflight;

{ Kiểm tra trước khi đăng: so video với luật của từng nơi đăng (thời lượng, dung lượng, mã hoá hình / tiếng, khổ)
  TRƯỚC khi gửi – nơi đăng sẽ từ chối thì báo ngay, không mất công tải lên.
  Chuẩn âm lượng: đo độ to tích hợp (EBU R128 – ffmpeg loudnorm) và tạo bản chuẩn -14 LUFS (mức YouTube / TikTok /
  Spotify dùng) – hình giữ nguyên (-c:v copy), chỉ mã hoá lại tiếng AAC. Chỉ dùng ffmpeg, không AI. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, tva_proc, tva_sys;

const
  PF_OK = 0;
  PF_WARN = 1;    // vẫn đăng, chỉ nhắc
  PF_BLOCK = 2;   // nơi đăng sẽ từ chối → không gửi
  PF_TARGET_LUFS = -14.0;

type
  TPfRule = record
    MinSec, MaxSec: Double;   // 0 = không giới hạn
    MaxBytes: Int64;          // 0 = không giới hạn
    VCodecs: string;          // ",h264,hevc," – trống = mọi mã
    ACodecs: string;          // ",aac," – trống = mọi mã
    WarnSec: Double;          // > N giây → nhắc (VD YouTube chưa xác minh 15 phút)
    WantTall: Boolean;        // nơi đăng dạng dọc (Reels / TikTok) – video ngang chỉ nhắc
  end;

{ luật của nơi đăng: Kind = 'yt' (YouTube) hoặc loại tài khoản tva_uploaders (tiktok, instagram, facebook…); Extra = TUpAccount.Extra }
function PfRuleOf(const Kind, Extra: string; Dur: Double): TPfRule;
{ kiểm tra một nơi đăng; Msg = lý do (đã dịch), trống khi PF_OK }
function PfCheck(const Info: TMediaInfo; const Kind, Extra: string; out Msg: string): Integer;
{ đo độ to tích hợp (LUFS); False = không đo được (không có tiếng / lỗi ffmpeg) }
function PfMeasureLufs(const FN: string; out Lufs: Double; Stop: TStopCheck = nil): Boolean;
{ tạo bản chuẩn âm lượng OutFN (hình giữ nguyên) }
function PfNormalize(const FN, OutFN: string; out Err: string; Stop: TStopCheck = nil): Boolean;
{ cần chuẩn âm lượng: lệch mục tiêu > 1,5 LU }
function PfNeedsNormalize(Lufs: Double): Boolean;
function PfDestName(const Kind: string): string;

implementation

uses
  Math, StrUtils, tva_i18n, tva_uploaders;

function PfDestName(const Kind: string): string;
begin
  if Kind = 'yt' then
    Result := 'YouTube'
  else
    Result := UpKindName(Kind);
end;

function PfRuleOf(const Kind, Extra: string; Dur: Double): TPfRule;
begin
  Result := Default(TPfRule);
  case Kind of
    'yt':
      begin
        Result.MaxSec := 12 * 3600;
        Result.MaxBytes := Int64(256) * 1024 * 1024 * 1024;
        Result.WarnSec := 15 * 60;
      end;
    'tiktok':
      begin
        // Content Posting API: 3 giây – 10 phút (tài khoản có thể thấp hơn – creator_info), ≤ 4 GB, H.264 / H.265 / VP8 / VP9
        Result.MinSec := 3;
        Result.MaxSec := 600;
        Result.MaxBytes := Int64(4) * 1024 * 1024 * 1024;
        Result.VCodecs := ',h264,hevc,vp8,vp9,';
        Result.WantTall := True;
      end;
    'instagram':
      begin
        // Reels qua Graph API: 3 giây – 15 phút, ≤ 1 GB, H.264 / HEVC + AAC
        Result.MinSec := 3;
        Result.MaxSec := 900;
        Result.MaxBytes := Int64(1024) * 1024 * 1024;
        Result.VCodecs := ',h264,hevc,';
        Result.ACodecs := ',aac,';
        Result.WantTall := True;
      end;
    'facebook':
      if Extra = 'reels' then
      begin
        Result.MinSec := 3;
        Result.MaxSec := 90;
        Result.MaxBytes := Int64(1024) * 1024 * 1024;
        Result.WantTall := True;
      end
      else
      begin
        Result.MaxSec := 4 * 3600;
        Result.MaxBytes := Int64(10) * 1024 * 1024 * 1024;
      end;
    'telegram':
      Result.MaxBytes := 50 * 1024 * 1024;   // bot gửi file tối đa 50 MB
    'dailymotion':   // developers.dailymotion.com/reference/rate-limiting – Extra "danh mục|premium" = Premium Creators & Edge
      if EndsText('|premium', Extra) then
        Result.MaxBytes := Int64(64) * 1024 * 1024 * 1024
      else
      begin
        Result.MaxSec := 2 * 3600;
        Result.MaxBytes := Int64(4) * 1024 * 1024 * 1024;
      end;
  end;
end;

function Mmss(Sec: Double): string;
var
  s: Integer;
begin
  s := Round(Sec);
  if s >= 3600 then
    Result := Format('%d:%.2d:%.2d', [s div 3600, (s mod 3600) div 60, s mod 60])
  else
    Result := Format('%d:%.2d', [s div 60, s mod 60]);
end;

function CodecKey(const C: string): string;
begin
  Result := LowerCase(C);
  if Result = 'h265' then
    Result := 'hevc';
end;

function PfCheck(const Info: TMediaInfo; const Kind, Extra: string; out Msg: string): Integer;
var
  r: TPfRule;

  procedure Add(Level: Integer; const M: string);
  begin
    if Level > Result then
      Result := Level;
    Msg := Msg + IfThen(Msg <> '', ' · ', '') + M;
  end;

begin
  Result := PF_OK;
  Msg := '';
  if not Info.Ok then
    Exit;   // không đọc được thông tin → để nơi đăng tự xét (không chặn oan)
  if not Info.HasV then
  begin
    Add(PF_BLOCK, _('file không có hình'));
    Exit;
  end;
  r := PfRuleOf(Kind, Extra, Info.Dur);
  if (r.MinSec > 0) and (Info.Dur > 0) and (Info.Dur < r.MinSec) then
    Add(PF_BLOCK, Format(_('video %s – ngắn hơn mức tối thiểu %s'), [Mmss(Info.Dur), Mmss(r.MinSec)]));
  if (r.MaxSec > 0) and (Info.Dur > r.MaxSec + 0.5) then
    Add(PF_BLOCK, Format(_('video %s – dài hơn mức tối đa %s (chia phần ở quy tắc)'), [Mmss(Info.Dur), Mmss(r.MaxSec)]));
  if (r.MaxBytes > 0) and (Info.Size > r.MaxBytes) then
    Add(PF_BLOCK, Format(_('file %s – lớn hơn mức tối đa %s'), [HumanBytes(Info.Size), HumanBytes(r.MaxBytes)]));
  if (r.VCodecs <> '') and (Info.VCodec <> '') and (Pos(',' + CodecKey(Info.VCodec) + ',', r.VCodecs) = 0) then
    Add(PF_BLOCK, Format(_('mã hoá hình %s không được nhận (cần H.264 / H.265) – thêm bước Đổi MP4 / Nén ở Xử lý video'), [Info.VCodec]));
  if (r.ACodecs <> '') and Info.HasA and (Info.ACodec <> '') and (Pos(',' + CodecKey(Info.ACodec) + ',', r.ACodecs) = 0) then
    Add(PF_BLOCK, Format(_('mã hoá tiếng %s không được nhận (cần AAC)'), [Info.ACodec]));
  if (r.WarnSec > 0) and (Info.Dur > r.WarnSec) then
    Add(PF_WARN, Format(_('video dài hơn %s – kênh chưa xác minh số điện thoại sẽ bị YouTube từ chối'), [Mmss(r.WarnSec)]));
  if r.WantTall and (Info.W > 0) and (Info.W > Info.H) then
    Add(PF_WARN, _('video ngang – nơi này hiển thị dọc 9:16 (thêm bước Dọc 9:16 ở Xử lý video để kín màn hình)'));
  if not Info.HasA then
    Add(PF_WARN, _('video không có tiếng'));
end;

function PfMeasureLufs(const FN: string; out Lufs: Double; Stop: TStopCheck): Boolean;
var
  ff, outp, v: string;
  p, q: Integer;
begin
  Result := False;
  Lufs := 0;
  ff := FindTool('ffmpeg');
  if (ff = '') or not FileExists(FN) then
    Exit;
  // chỉ giải mã tiếng (-vn): nhanh cả với video dài
  RunCapture(ff, ['-hide_banner', '-nostats', '-i', FN, '-vn', '-af', 'loudnorm=I=-14:TP=-1.5:LRA=11:print_format=json',
    '-f', 'null', '-'], outp, 30 * 60 * 1000, Stop);   {noi18n}
  p := Pos('"input_i"', outp);
  if p = 0 then
    Exit;
  p := PosEx('"', outp, p + 9);
  q := PosEx('"', outp, p + 1);
  if (p = 0) or (q = 0) then
    Exit;
  v := Copy(outp, p + 1, q - p - 1);
  Result := TryStrToFloat(v, Lufs, DotFmt) and (Lufs > -70);   // -inf / im lặng → không đo được
end;

function PfNeedsNormalize(Lufs: Double): Boolean;
begin
  Result := Abs(Lufs - PF_TARGET_LUFS) > 1.5;
end;

function PfNormalize(const FN, OutFN: string; out Err: string; Stop: TStopCheck): Boolean;
var
  ff, outp: string;
begin
  Err := '';
  ff := FindTool('ffmpeg');
  if ff = '' then
  begin
    Err := _('Chưa có ffmpeg.');
    Exit(False);
  end;
  DeleteFile(OutFN);
  Result := (RunCapture(ff, ['-hide_banner', '-loglevel', 'error', '-i', FN, '-map', '0:v?', '-map', '0:a?',
    '-c:v', 'copy', '-af', 'loudnorm=I=-14:TP=-1.5:LRA=11', '-ar', '48000', '-c:a', 'aac', '-b:a', '192k',
    '-movflags', '+faststart', '-y', OutFN], outp, 60 * 60 * 1000, Stop) = 0) and FileExists(OutFN) and (FileSizeOf(OutFN) > 0);   {noi18n}
  if not Result then
  begin
    Err := Trim(Copy(outp, 1, 300));
    DeleteFile(OutFN);
  end;
end;

end.
