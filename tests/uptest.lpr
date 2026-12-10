{ Kiểm thử đăng video lên Vimeo / Dailymotion / PeerTube / Telegram bằng máy chủ giả (tests/fake_upload.py).
  Chạy trong tests/e2e.sh: TVA_DATA, TVA_VIMEO_API, TVA_DM_API, TVA_TG_API trỏ tới máy chủ giả. Tham số: <cổng> <file video>. }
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
  Check(A.Kind + ' upload', UpUpload(b, ParamStr(2), 'Video thử – tVideoAuto', 'Mô tả', 'a, bb, ccc', 'private', nil, nil, url, err)
    and (url = Expect), url + ' ' + err);
end;

var
  a: TUpAccount;
begin
  bad := 0;
  base := 'http://127.0.0.1:' + ParamStr(1);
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
  Check('accounts listed', Length(UpAccounts) = 4, IntToStr(Length(UpAccounts)));
  if bad > 0 then
    Halt(1);
end.
