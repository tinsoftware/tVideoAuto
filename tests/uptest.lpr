{ Kiểm thử đăng video lên Vimeo / Dailymotion / PeerTube / Telegram / Facebook Page bằng máy chủ giả (tests/fake_upload.py)
  và chép lên Google Drive / FTP bằng rclone giả (tests/fake_rclone.py).
  Chạy trong tests/e2e.sh: TVA_DATA, TVA_VIMEO_API, TVA_DM_API, TVA_TG_API, TVA_FB_API, TVA_TIKTOK_API (+ TVA_TIKTOK_CODE), TVA_RCLONE trỏ tới bản giả.
  Tham số: <cổng> <file video ngang> <file video dọc>. }
program uptest;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cwstring,{$ENDIF} SysUtils, tva_model, tva_youtube, tva_uploaders;

var
  base, url, err: string;
  bad: Integer;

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

procedure Run(var A: TUpAccount; const User, Pass, Expect: string);
var
  b: TUpAccount;
begin
  Check(A.Kind + ' connect', UpConnect(A, User, Pass, err), A.Title + ' ' + err);
  UpSaveAccount(A);
  Check(A.Kind + ' saved', UpAccountById(A.Id, b) and (b.Secret = A.Secret), b.Title);
  // kèm ảnh bìa (ParamStr(4)) + mốc khung đẹp nhất 1,5 giây – nơi không nhận thì bỏ qua; ảnh bìa lỗi → UpCoverNote
  Check(A.Kind + ' upload', UpUpload(b, ParamStr(2), 'Video thử – tVideoAuto', 'Mô tả', 'a, bb, ccc', 'private', nil, nil, url, err,
    ParamStr(4), 1500) and (url = Expect), url + ' ' + err);
  Check(A.Kind + ' cover', UpCoverNote = '', UpCoverNote);
end;

var
  a, b: TUpAccount;
begin
  bad := 0;
  base := 'http://127.0.0.1:' + ParamStr(1);
  // lên lịch công khai YouTube (thuần tính toán, không gọi mạng)
  Check('yt schedule +3h', Abs(YtPublishAt('h:3', EncodeDate(2026, 12, 11) + EncodeTime(10, 0, 0, 0)) -
    (EncodeDate(2026, 12, 11) + EncodeTime(13, 0, 0, 0))) < 1 / 86400, '');
  Check('yt schedule 20:00 today', Abs(YtPublishAt('t:20:00', EncodeDate(2026, 12, 11) + EncodeTime(10, 0, 0, 0)) -
    (EncodeDate(2026, 12, 11) + EncodeTime(20, 0, 0, 0))) < 1 / 86400, '');
  Check('yt schedule 20:00 tomorrow', Abs(YtPublishAt('t:20:00', EncodeDate(2026, 12, 11) + EncodeTime(19, 50, 0, 0)) -
    (EncodeDate(2026, 12, 12) + EncodeTime(20, 0, 0, 0))) < 1 / 86400, '');
  Check('yt schedule parse', (YtScheduleOf(1, '3') = 'h:3') and (YtScheduleOf(2, '8h30') = 't:08:30') and
    (YtScheduleOf(2, '25:00') = '') and (YtScheduleOf(1, '0') = '') and (YtPublishAt('', Now) = 0), YtScheduleOf(2, '8h30'));
  a := Default(TUpAccount);
  a.Kind := 'vimeo';
  a.Secret := 'vtok';
  Run(a, '', '', 'https://vimeo.com/123');
  a := Default(TUpAccount);
  a.Kind := 'vimeo';
  a.Secret := 'sai';
  Check('vimeo bad token', not UpConnect(a, '', '', err) and (err <> ''), err);
  a := Default(TUpAccount);
  a.Kind := 'dailymotion';
  a.Secret := 'dkey:dsec';
  a.Server := 'x1chan';
  a.Extra := 'news';
  Run(a, '', '', 'https://www.dailymotion.com/video/x9abc');
  a := Default(TUpAccount);
  a.Kind := 'peertube';
  a.Server := base + '/';
  Run(a, 'nguoidung', 'matkhau', base + '/w/abc123');
  Check('peertube no password stored', Pos('matkhau', a.Secret) = 0, '');
  a := Default(TUpAccount);
  a.Kind := 'telegram';
  a.Server := '@kenhmau';
  a.Secret := '111:tok';
  Run(a, '', '', 'https://t.me/kenhmau/42');
  // Facebook Page: đổi mã dài hạn → chọn Page theo tên → video thường (tải theo phần) / Reels
  a := Default(TUpAccount);
  a.Kind := 'facebook';
  a.Secret := 'fb-short';
  a.Server := 'Page Mẫu';
  a.Extra := 'auto';
  Run(a, 'fbapp', 'fbsec', 'https://www.facebook.com/555/videos/v99');
  Check('facebook page token stored', a.Secret = 'fb-page', a.Secret);
  Check('facebook auto vertical → reels', UpUpload(a, ParamStr(3), 'Reel thử', '', '', 'public', nil, nil, url, err) and
    (url = 'https://www.facebook.com/reel/r77'), url + ' ' + err);
  a.Extra := 'reels';
  Check('facebook forced reels (landscape 4 s)', UpUpload(a, ParamStr(2), 'x', '', '', 'unlisted', nil, nil, url, err) and
    (url = 'https://www.facebook.com/reel/r77'), url + ' ' + err);
  b := Default(TUpAccount);
  b.Kind := 'facebook';
  b.Secret := 'fb-short';
  Check('facebook many pages needs name', not UpConnect(b, 'fbapp', 'fbsec', err) and (Pos('Page Khác', err) > 0), err);
  b := Default(TUpAccount);
  b.Kind := 'facebook';
  b.Secret := 'fb-short';
  Check('facebook bad secret', not UpConnect(b, 'fbapp', 'sai', err) and (err <> ''), err);
  // Instagram Reels: tài khoản Business nối Page Mẫu → vùng chứa resumable → chờ FINISHED → media_publish → permalink
  a := Default(TUpAccount);
  a.Kind := 'instagram';
  a.Secret := 'fb-short';
  a.Server := '@mau.ig';
  Check('instagram connect', UpConnect(a, 'fbapp', 'fbsec', err) and (a.Server = '1789') and (a.Title = '@mau.ig') and
    (a.Secret = 'fb-page') and (a.Extra = '555'), a.Title + ' ' + err);
  UpSaveAccount(a);
  Check('instagram private refused', not UpUpload(a, ParamStr(3), 'x', '', '', 'private', nil, nil, url, err) and (err <> ''), err);
  Check('instagram reels', UpUpload(a, ParamStr(3), 'Reel thử', 'Mô tả #abc', 'abc, hai tu', 'public', nil, nil, url, err, '', 1500) and
    (url = 'https://www.instagram.com/reel/ABC/'), url + ' ' + err);
  // TikTok: mã ủy quyền giả (TVA_TIKTOK_CODE) → Hộp thư (inbox) / đăng thẳng (direct – chưa duyệt chỉ SELF_ONLY); mã làm mới mới được lưu
  a := Default(TUpAccount);
  a.Kind := 'tiktok';
  a.Extra := 'inbox';
  Check('tiktok connect', UpConnect(a, 'tkkey', 'tksec', err) and (a.Title = 'TikTok Mẫu') and (a.Secret = 'tkkey|tksec|tk-rt1'),
    a.Title + ' ' + a.Secret + ' ' + err);
  UpSaveAccount(a);
  Check('tiktok inbox', UpUpload(a, ParamStr(3), 'Clip thử', '', 'abc', 'public', nil, nil, url, err) and
    (url = 'https://www.tiktok.com/tiktokstudio/upload'), url + ' ' + err);
  Check('tiktok refresh saved', UpAccountById(a.Id, b) and (b.Secret = 'tkkey|tksec|tk-rt2'), b.Secret);
  b.Extra := 'direct';
  Check('tiktok direct', UpUpload(b, ParamStr(3), 'Clip thử', '', '', 'public', nil, nil, url, err, '', 1500) and
    (url = 'https://www.tiktok.com/@/video/7123'), url + ' ' + err);
  b := Default(TUpAccount);
  b.Kind := 'tiktok';
  Check('tiktok bad key', not UpConnect(b, 'tkkey', 'sai', err) and (err <> ''), err);
  // rclone: Google Drive (đăng nhập giả, link chia sẻ, token làm mới được lưu lại) + FTP (mật khẩu che, không link)
  a := Default(TUpAccount);
  a.Kind := 'gdrive';
  a.Extra := 'tVideoAuto/2026|1';
  Run(a, '', '', 'https://drive.example/share/' + ExtractFileName(ParamStr(2)));
  Check('gdrive token refreshed saved', UpAccountById(a.Id, b) and (Pos('a2', b.Secret) > 0), b.Secret);
  a := Default(TUpAccount);
  a.Kind := 'ftp';
  a.Server := '127.0.0.1:2121';
  a.Extra := 'video';
  Run(a, 'nguoi', 'mk-ftp', 'FTP: video/' + ExtractFileName(ParamStr(2)));
  Check('ftp password not plain', (Pos('mk-ftp', a.Secret) = 0) and (Pos('pass = obsc-', a.Secret) > 0), a.Secret);
  Check('accounts listed', Length(UpAccounts) = 9, IntToStr(Length(UpAccounts)));
  if bad > 0 then
    Halt(1);
end.
