{ kiểm thử lấy link luồng live TikTok (máy chủ giả tests/fake_tiktok.py qua TVA_TIKTOK_WEB / TVA_TIKTOK_WEBCAST):
  tiktest <tên tài khoản> [h264] [cookies.txt] (h264 = cài đặt Ưu tiên H.264) → in "live=<0|1> hevc=<0|1> url=<link>" }
program tiktest;
{$mode objfpc}{$H+}
uses
  {$IFDEF UNIX}cthreads,{$ENDIF} SysUtils, tva_model, tva_tiktok;
var
  L: TTikTokLive;
begin
  Store := TStore.Create;
  if ParamStr(2) = 'h264' then
    Store.Settings.TikCodec := 1;
  if ParamStr(3) <> '' then
    Store.Settings.CookiesFile := ParamStr(3);   // file cookie (đăng nhập)
  L := TikTokLiveInfo(ParamStr(1), qBest);
  WriteLn('live=', Ord(L.Live), ' hevc=', Ord(L.Hevc), ' age=', Ord(L.AgeLimited), ' url=', L.StreamUrl, ' err=', L.Err);
end.
