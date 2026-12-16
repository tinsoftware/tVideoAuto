{ Kiểm thử phụ đề tự động + chương tự động (tva_subs) và tải phụ đề lên YouTube (captions.insert) bằng máy chủ giả.
  Chạy trong tests/e2e.sh mục 6c: TVA_DATA (có settings.json + youtube/UCtest.json), TVA_YT_UPLOAD_API, TVA_GOOGLE_TOKEN_URL.
  Tham số: <file .srt do whisper giả tạo> <thời lượng video (giây)> [ảnh bìa .jpg – thumbnails.set]. }
program subtest;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cwstring,{$ENDIF} SysUtils, tva_model, tva_youtube, tva_subs;

var
  bad: Integer;
  segs: TSubSegs;
  ch, err: string;
  dur: Double;

procedure Check(const Name: string; Ok: Boolean; const Info: string);
begin
  if Ok then
    WriteLn('ok   ', Name, ' ', Info)
  else
  begin
    WriteLn('FAIL ', Name, ' ', Info);
    Inc(bad);
  end;
end;

begin
  bad := 0;
  Store.Load;
  dur := StrToFloat(ParamStr(2));
  segs := ParseSrt(ParamStr(1));
  Check('ParseSrt', (Length(segs) > 10) and (Abs(segs[1].T0 - 6) < 0.01) and (Abs(segs[0].T1 - 5) < 0.01),
    IntToStr(Length(segs)) + ' câu');
  Check('SrtLang', SrtLang(ParamStr(1)) = 'vi', SrtLang(ParamStr(1)));
  ch := MakeChapters(segs, dur);
  WriteLn(ch);
  Check('MakeChapters bắt đầu 00:00', Copy(ch, 1, 6) = '00:00 ', '');
  Check('MakeChapters đúng luật YouTube', ChaptersValid(ch, dur), '');
  Check('MakeChapters đặt ở chỗ chuyển ý', (Pos('00:44 Đầu tiên là phần thiết kế', ch) > 0) and (Pos('01:22 Tiếp theo mình thử', ch) > 0), '');
  Check('Video ngắn → không có chương', MakeChapters(segs, 20) = '', '');
  Check('ChaptersValid: thiếu 00:00', not ChaptersValid('00:05 A' + LineEnding + '00:30 B' + LineEnding + '01:00 C', 120), '');
  Check('ChaptersValid: chương < 10 giây', not ChaptersValid('00:00 A' + LineEnding + '00:05 B' + LineEnding + '01:00 C', 120), '');
  Check('ChaptersValid: chỉ 2 chương', not ChaptersValid('00:00 A' + LineEnding + '01:00 B', 120), '');
  Check('ChaptersValid: giờ', ChaptersValid('0:00:00 A' + LineEnding + '0:30:00 B' + LineEnding + '1:00:00 C', 4000), '');
  Check('YtUploadCaption', YtUploadCaption('UCtest', 'vidAAAAAA01', ParamStr(1), SrtLang(ParamStr(1)), err), err);
  if ParamStr(3) <> '' then
    Check('YtSetThumbnail', YtSetThumbnail('UCtest', 'vidAAAAAA01', ParamStr(3), err), err);
  if bad > 0 then
    Halt(1);
end.
