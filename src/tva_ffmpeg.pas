{ tVideoAuto – thao tác ffmpeg không nén lại (nhanh, giữ nguyên chất lượng): đổi vỏ MP4, nối các phần live,
  cắt thành từng đoạn, đo thời lượng. Không phụ thuộc LCL. }
unit tva_ffmpeg;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, tva_sys;

function FFDuration(const FN: string): Double;          // giây, -1 nếu không đọc được
function FFRemuxMp4(const Src, Dst: string; out Err: string; Stop: TStopCheck = nil): Boolean;
{ FLV ghi dở (live) → MPEG-TS, -c copy; đuôi file bị cắt ngang có thể báo lỗi – vẫn nhận nếu ra được file }
function FFRemuxTs(const Src, Dst: string; out Err: string; Stop: TStopCheck = nil): Boolean;
function FFConcat(Parts: TStrings; const Dst: string; out Err: string; Stop: TStopCheck = nil): Boolean;
{ cắt thành từng đoạn Minutes phút → trả về danh sách file (theo thứ tự) }
function FFSplit(const Src: string; Minutes: Integer; const DstPrefix, Ext: string; Files: TStrings; out Err: string): Boolean;
{ như FFSplit nhưng tính bằng giây (chia đều N phần) }
function FFSplitSec(const Src: string; Seconds: Double; const DstPrefix, Ext: string; Files: TStrings; out Err: string): Boolean;

implementation

uses
  StrUtils, Math;

function LastLines(const S: string): string;
var
  l: TStringArray;
  i: Integer;
begin
  Result := '';
  l := Trim(S).Split([#10]);
  for i := Max(0, High(l) - 2) to High(l) do
    Result := Result + Trim(l[i]) + ' ';
  Result := Trim(Result);
end;

function FFDuration(const FN: string): Double;
var
  o, probe: string;
begin
  Result := -1;
  probe := FindTool('ffprobe');
  if probe = '' then
    Exit;
  if RunCapture(probe, ['-v', 'error', '-show_entries', 'format=duration', '-of', 'default=nw=1:nk=1', FN], o, 60000) = 0 then
    Result := StrToFloatDef(Trim(o), -1, DefaultFormatSettings);
end;

function FFRemuxMp4(const Src, Dst: string; out Err: string; Stop: TStopCheck): Boolean;
var
  o: string;
begin
  Err := '';
  // -c copy: không nén lại; faststart: xem được ngay khi đang tải lên / phát trên web
  Result := (RunCapture(FindTool('ffmpeg'), ['-y', '-hide_banner', '-loglevel', 'error', '-i', Src, '-map', '0', '-c', 'copy',
    '-movflags', '+faststart', Dst], o, 0, Stop) = 0) and (FileSizeOf(Dst) > 0);
  if not Result then
  begin
    Err := LastLines(o);
    DeleteFile(Dst);   // bản đổi dở – file gốc vẫn còn
  end;
end;

function FFRemuxTs(const Src, Dst: string; out Err: string; Stop: TStopCheck): Boolean;
var
  o: string;
begin
  Err := '';
  RunCapture(FindTool('ffmpeg'), ['-y', '-hide_banner', '-loglevel', 'error', '-i', Src, '-map', '0', '-c', 'copy',
    '-f', 'mpegts', Dst], o, 0, Stop);
  Result := FFDuration(Dst) > 0;
  if not Result then
  begin
    Err := LastLines(o);
    DeleteFile(Dst);
  end;
end;

function FFConcat(Parts: TStrings; const Dst: string; out Err: string; Stop: TStopCheck): Boolean;
var
  lst: TStringList;
  fn, o: string;
  i: Integer;
begin
  Err := '';
  fn := Dst + '.concat.txt';
  lst := TStringList.Create;
  try
    for i := 0 to Parts.Count - 1 do
      lst.Add('file ''' + StringReplace(Parts[i], '''', '''\''''', [rfReplaceAll]) + '''');
    // ổ đầy / thư mục không ghi được: báo lỗi của việc, không văng lỗi
    try
      lst.SaveToFile(fn);
    except
      on E: Exception do
      begin
        Err := E.Message;
        DeleteFile(fn);
        Exit(False);
      end;
    end;
  finally
    lst.Free;
  end;
  try
    Result := (RunCapture(FindTool('ffmpeg'), ['-y', '-hide_banner', '-loglevel', 'error', '-f', 'concat', '-safe', '0',
      '-i', fn, '-c', 'copy', Dst], o, 0, Stop) = 0) and (FileSizeOf(Dst) > 0);
    if not Result then
    begin
      Err := LastLines(o);
      DeleteFile(Dst);   // không để lại file nối dở (các phần gốc vẫn giữ)
    end;
  finally
    DeleteFile(fn);
  end;
end;

function FFSplitSec(const Src: string; Seconds: Double; const DstPrefix, Ext: string; Files: TStrings; out Err: string): Boolean;
var
  o: string;
  i: Integer;
begin
  Err := '';
  Files.Clear;
  Result := RunCapture(FindTool('ffmpeg'), ['-y', '-hide_banner', '-loglevel', 'error', '-i', Src, '-map', '0', '-c', 'copy',
    '-f', 'segment', '-segment_time', FormatFloat('0.###', Seconds, DefaultFormatSettings).Replace(',', '.'),
    '-reset_timestamps', '1', DstPrefix + '%03d.' + Ext], o, 0) = 0;
  i := 0;
  while FileExists(DstPrefix + Format('%.3d', [i]) + '.' + Ext) do
  begin
    Files.Add(DstPrefix + Format('%.3d', [i]) + '.' + Ext);
    Inc(i);
  end;
  Result := Result and (Files.Count > 0);
  if not Result then
    Err := LastLines(o);
end;

function FFSplit(const Src: string; Minutes: Integer; const DstPrefix, Ext: string; Files: TStrings; out Err: string): Boolean;
begin
  Result := FFSplitSec(Src, Minutes * 60, DstPrefix, Ext, Files, Err);
end;

end.
