{ tVideoAuto – tải video HD & tự ghi livestream đa nền tảng (tinsoftware). Bản giao diện.
  Có tham số --download / --watch … thì chạy chế độ dòng lệnh (không mở cửa sổ). }
program tva;

{$mode objfpc}{$H+}
{$R assets/tva_assets.res}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, Dialogs, SysUtils, tva_sys,
  tva_brand, tva_cli, tva_startup, tva_ui, tva_i18n, tva_model, tva_main;

{$R *.res}

begin
  if IsCliMode then
  begin
    ExitCode := RunCli;
    Halt(ExitCode);
  end;
  Store.Load;
  I18nInit(Store.Settings.Lang);
  if not AcquireInstanceLock then
  begin
    Application.Initialize;
    MessageDlg(AppName, _('tVideoAuto đang chạy (xem biểu tượng ở khay hệ thống).'), mtInformation, [mbOK], 0);
    Halt(0);
  end;
  UiZoom := Store.Settings.Zoom;
  RequireDerivedFormResource := False;
  Application.Scaled := True;
  Application.Title := AppName;
  Application.Initialize;
  RegisterBrandFonts;
  Application.CreateForm(TMainForm, MainForm);
  // mở bằng mục khởi động cùng máy (--tray) → chạy ẩn ở khay
  if StartedFromTray or (Store.Settings.StartMinimized and Store.Settings.MinimizeToTray) then
    Application.ShowMainForm := False;
  Application.Run;
end.
