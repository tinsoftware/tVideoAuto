{ tVideoAuto – bản dòng lệnh (không cần thư viện giao diện) – chạy trên máy chủ, Task Scheduler, launchd. }
program tvacli;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads, cwstring,{$ENDIF}
  {$IFDEF WINDOWS}Windows,{$ENDIF}
  SysUtils, tva_cli, tkit_browser, tva_nativehost;

begin
  // mọi chuỗi trong chương trình là UTF-8 (tên kênh, tiêu đề, đường dẫn tiếng Việt)
  SetMultiByteConversionCodePage(CP_UTF8);
  SetMultiByteRTLFileSystemCodePage(CP_UTF8);
  {$IFDEF WINDOWS}
  SetConsoleOutputCP(CP_UTF8);
  {$ENDIF}
  // trình duyệt gọi (extension tKit tinsoftware – Native Messaging): tham số chrome-extension://… / tkit@tinsoftware.net
  // – trước mọi xử lý tham số khác (stdout chỉ dành cho khung tin)
  if KitIsNativeHostLaunch then
    NativeHostRun
  else
    ExitCode := RunCli;
end.
