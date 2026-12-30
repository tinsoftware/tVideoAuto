{ tVideoAuto – tải video HD & tự ghi livestream đa nền tảng (tinsoftware). Bản giao diện.
  Có tham số --download / --watch … thì chạy chế độ dòng lệnh (không mở cửa sổ). }
program tva;

{$mode objfpc}{$H+}
{$R assets/tva_assets.res}
{$R assets/tva_guide.res}   // Hướng dẫn sử dụng (scripts/build-guide.sh)

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  {$IFDEF WINDOWS}Windows,{$ENDIF}
  Interfaces, Forms, Dialogs, SysUtils, tva_sys,
  tva_brand, tva_cli, tva_startup, tva_ui, tva_i18n, tva_model, tva_update, tva_license, tva_kitlink, tva_nativehost, tva_main;

{$R *.res}

function RelaunchLock: Boolean;
var
  i: Integer;
  again: Boolean;
begin
  again := False;
  for i := 1 to ParamCount do
    if (ParamStr(i) = '--relaunch') or (ParamStr(i) = '--moved-from') then   // Di chuyển…: phiên ở chỗ cũ đang thoát
      again := True;
  // --relaunch: phiên cũ đang thoát (dừng việc, lưu dữ liệu) → chờ tối đa ~20 giây
  Result := AcquireInstanceLock;
  i := 0;
  while (not Result) and (i < 80) and again do
  begin
    Sleep(250);
    Inc(i);
    Result := AcquireInstanceLock;
  end;
end;

{$IFDEF WINDOWS}
function AllowSetForegroundWindow(dwProcessId: DWORD): BOOL; stdcall; external 'user32.dll';   {noi18n}
{$ENDIF}

{ ghi yêu cầu "hiện cửa sổ" vào hộp thư rồi chờ phiên đang chạy nhận (xoá tệp) }
function ForwardToRunning: Boolean;
var
  f, pg: string;
  i: Integer;
begin
  Result := False;
  if StartedFromTray then
    Exit;   // khởi động cùng máy (--tray) khi đã có phiên: không bật cửa sổ lên
  pg := TvaPageArg;
  f := InboxPut('', '', True, pg);
  if f = '' then
    Exit;
  {$IFDEF WINDOWS}
  // ASFW_ANY: phiên này (vừa được mở, đang ở trước) cho phiên đang chạy đưa cửa sổ lên trước – không có thì Windows chỉ nháy
  // nút trên thanh tác vụ, cửa sổ vẫn nằm dưới trình duyệt khi bấm "Mở trong app"
  AllowSetForegroundWindow(DWORD(-1));
  {$ENDIF}
  for i := 1 to 40 do
  begin
    Sleep(100);
    if not FileExists(f) then
      Exit(True);
  end;
  DeleteFile(f);
end;

begin
  if IsCliMode then
  begin
    ExitCode := RunCli;
    Halt(ExitCode);
  end;
  Store.Load;
  if ProActive then
    SetRandomLimit(MaxInt);   // biến ngẫu nhiên thứ 2 trở đi: Pro / dùng thử
  I18nInit(Store.Settings.Lang);
  TranslateLclStrings;
  KitLinkInit;   // tKit Link: ghi danh tVideoAuto để app tinsoftware khác tìm thấy
  if not RelaunchLock then
  begin
    // đã có phiên giao diện: nhờ phiên đó hiện cửa sổ (+ thẻ --page) qua hộp thư inbox; phiên đang chạy là --watch (không cửa sổ)
    // hoặc không trả lời trong 4 giây → báo như cũ
    if ForwardToRunning then
      Halt(0);
    Application.Initialize;
    MessageDlg(AppName, _('tVideoAuto đang chạy (xem biểu tượng ở khay hệ thống).'), mtInformation, [mbOK], 0);
    Halt(0);
  end;
  CleanupUpdate;
  UiZoom := Store.Settings.Zoom;
  RequireDerivedFormResource := False;
  // giao diện dựng bằng code đã nhân DPI qua S() – tắt tự phóng của LCL (nếu bật: màn hình 125–150% bị phóng 2 lần, tràn màn hình)
  Application.Scaled := False;
  Application.UpdateFormatSettings := False;   // giữ dấu chấm thập phân (tva_sys) khi Windows đổi cài đặt vùng
  Application.Title := AppName;
  Application.Initialize;
  RegisterBrandFonts;
  Application.CreateForm(TMainForm, MainForm);
  // mở bằng mục khởi động cùng máy (--tray) → chạy ẩn ở khay
  if StartedFromTray or (Store.Settings.StartMinimized and Store.Settings.MinimizeToTray) then
    Application.ShowMainForm := False;
  Application.Run;
end.
