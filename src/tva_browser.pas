{ tVideoAuto – Trình duyệt trong app (chỉ Windows: Microsoft Edge WebView2 qua WebView4Delphi, third_party/webview4delphi).
  - Người dùng đăng nhập Facebook / TikTok… ngay trong app; hồ sơ trình duyệt riêng ở DataDir\webview2 (giữ đăng nhập).
  - Tải xong mỗi trang: ghi cookie ra AppCookiesFile (Netscape) → yt-dlp dùng khi Cài đặt › Đăng nhập nền tảng là
    "Trình duyệt trong app" (tự chọn nếu chưa chọn gì). Tránh hẳn lỗi Chrome 127+ không cho đọc cookie. Cookie chỉ ở máy này.
  - "Tìm video trên trang": outerHTML trang đang xem + các phản hồi GraphQL / JSON trang đã nhận (video trong bình luận
    được nạp sau khi mở trang – không có trong HTML) → tva_pagesrc → hộp chọn video (tva_pagedlg).
  - Máy chưa có WebView2 Runtime (hiếm – Windows 11 / 10 cập nhật đều có): tự tải bộ cài của Microsoft, cài lặng cho
    người dùng hiện tại, xong mở lại app.
  macOS / Linux: BrowserSupported = False (dùng Tìm video trong mã nguồn trang). }
unit tva_browser;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

type
  TPageSourceEvent = procedure(const Html, PageUrl: string) of object;
  TUrlEvent = procedure(const Url: string) of object;

  TCookieRec = record
    Domain, Path, Name, Value: string;
    Expires: Int64;          // giây Unix; 0 = cookie phiên
    Secure, HttpOnly: Boolean;
  end;

function BrowserSupported: Boolean;
{ mở (hoặc đưa lên trước) cửa sổ trình duyệt. Url = '' → giữ trang đang xem / mở facebook.com.
  OnSource: đã lấy được mã nguồn trang → hộp chọn video. OnUrl: tải link trang đang xem.
  OnRestart: vừa cài WebView2 Runtime → mở lại app. }
procedure OpenAppBrowser(const Url: string; OnSource: TPageSourceEvent; OnUrl: TUrlEvent; OnRestart: TNotifyEvent);
{ cửa sổ Hướng dẫn sử dụng (trang HTML trên máy – tva_guide) bằng WebView2, không thanh địa chỉ; link ra ngoài mở ở
  trình duyệt mặc định. False = không mở được (không phải Windows / máy chưa có WebView2) → tự mở bằng trình duyệt. }
function OpenGuideWindow(const FileName: string): Boolean;
{ danh sách cookie → nội dung file cookies.txt (Netscape – yt-dlp / curl đọc được) }
function NetscapeCookies(const C: array of TCookieRec): string;

implementation

uses
  StrUtils, Math
  {$IFDEF MSWINDOWS}, Windows, ActiveX, Forms, Controls, Graphics, StdCtrls, ExtCtrls, ComCtrls, Dialogs, LMessages, LCLIntf, fpjson, jsonparser,
  uWVBrowser, uWVBrowserBase, uWVWindowParent, uWVLoader, uWVTypes, uWVTypeLibrary, uWVEvents, uWVCoreWebView2Args,
  uWVCoreWebView2CookieList, uWVCoreWebView2Cookie, uWVCoreWebView2Delegates, uWVCoreWebView2WebResourceRequest,
  uWVCoreWebView2WebResourceResponseView, uWVCoreWebView2HttpResponseHeaders, uWVInterfaces,
  tva_ui, tva_field, tva_i18n, tva_sys, tva_model, tva_brand
  {$ENDIF};

function NetscapeCookies(const C: array of TCookieRec): string;
var
  i: Integer;
  d: string;
  sb: TStringList;
begin
  sb := TStringList.Create;
  try
    sb.Add('# Netscape HTTP Cookie File');
    sb.Add('# tVideoAuto in-app browser - do not share this file (it holds your login session)');  {noi18n}
    for i := 0 to High(C) do
    begin
      if (C[i].Name = '') or (C[i].Domain = '') then
        Continue;
      d := C[i].Domain;
      if C[i].HttpOnly then
        d := '#HttpOnly_' + d;
      sb.Add(d + #9 + BoolToStr(C[i].Domain[1] = '.', 'TRUE', 'FALSE') + #9 + IfThen(C[i].Path = '', '/', C[i].Path) + #9 +
        BoolToStr(C[i].Secure, 'TRUE', 'FALSE') + #9 + IntToStr(Max(Int64(0), C[i].Expires)) + #9 +
        StringReplace(C[i].Name, #9, ' ', [rfReplaceAll]) + #9 +
        StringReplace(StringReplace(C[i].Value, #9, ' ', [rfReplaceAll]), #10, '', [rfReplaceAll]));
    end;
    sb.LineBreak := #10;
    Result := sb.Text;
  finally
    sb.Free;
  end;
end;

{$IFNDEF MSWINDOWS}

function BrowserSupported: Boolean;
begin
  Result := False;
end;

procedure OpenAppBrowser(const Url: string; OnSource: TPageSourceEvent; OnUrl: TUrlEvent; OnRestart: TNotifyEvent);
begin
end;

function OpenGuideWindow(const FileName: string): Boolean;
begin
  Result := False;
end;

{$ELSE}

const
  HomeUrl = 'https://www.facebook.com/';
  // bộ cài "Evergreen Bootstrapper" chính thức của Microsoft (~2 MB, tự tải phần còn lại)
  RuntimeSetupUrl = 'https://go.microsoft.com/fwlink/p/?LinkId=2124703';
  ScriptHtml = 7;
  MaxCapture = 48 * 1024 * 1024;     // tổng phản hồi giữ lại để tìm video
  MaxOneResponse = 8 * 1024 * 1024;

type
  TBrowserForm = class(TForm)
  private
    FBrowser: TWVBrowser;
    FView: TWVWindowParent;
    FTop, FBottom: TPanel;
    FBack, FFwd, FReload, FFind, FDl: TTvaButton;
    FAddr: TEdit;
    FStatus, FCookieLbl: TLabel;
    FTimer: TTimer;
    FStartUrl: string;
    FCreated, FClosing, FErrShown: Boolean;
    FCookieDue, FCloseAt: TDateTime;
    FCapture: string;
    FResId: Integer;
    FHtml, FHtmlUrl: string;
    procedure TopResize(Sender: TObject);
    procedure BottomResize(Sender: TObject);
    procedure Tick(Sender: TObject);
    procedure BackClick(Sender: TObject);
    procedure FwdClick(Sender: TObject);
    procedure ReloadClick(Sender: TObject);
    procedure FindClick(Sender: TObject);
    procedure DlClick(Sender: TObject);
    procedure AddrKey(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormCloseQ(Sender: TObject; var CanClose: Boolean);
    procedure FormClosed(Sender: TObject; var CloseAction: TCloseAction);
    procedure DoSource(Data: PtrInt);
    procedure AsyncClose(Data: PtrInt);
    procedure SetStatus(const T: string; Err: Boolean = False);
    procedure Go(const U: string);
    // sự kiện WebView2
    procedure BrAfterCreated(Sender: TObject);
    procedure BrInitError(Sender: TObject; aErrorCode: HRESULT; const aErrorMessage: wvstring);
    procedure BrNavStarting(Sender: TObject; const aWebView: ICoreWebView2;
      const aArgs: ICoreWebView2NavigationStartingEventArgs);
    procedure BrNavCompleted(Sender: TObject; const aWebView: ICoreWebView2;
      const aArgs: ICoreWebView2NavigationCompletedEventArgs);
    procedure BrSourceChanged(Sender: TObject; const aWebView: ICoreWebView2;
      const aArgs: ICoreWebView2SourceChangedEventArgs);
    procedure BrHistory(Sender: TObject);
    procedure BrTitle(Sender: TObject);
    procedure BrNewWindow(Sender: TObject; const aWebView: ICoreWebView2;
      const aArgs: ICoreWebView2NewWindowRequestedEventArgs);
    procedure BrScriptDone(Sender: TObject; aErrorCode: HRESULT; const aResultObjectAsJson: wvstring; aExecutionID: Integer);
    procedure BrCookies(Sender: TObject; aErrorCode: HRESULT; const aResult: ICoreWebView2CookieList);
    procedure BrResponse(Sender: TObject; const aWebView: ICoreWebView2;
      const aArgs: ICoreWebView2WebResourceResponseReceivedEventArgs);
    procedure BrContent(Sender: TObject; aErrorCode: HRESULT; const aResult: IStream; aResourceID: Integer);
  protected
    procedure WMMove(var Msg: TLMessage); message LM_MOVE;
    procedure WMMoving(var Msg: TLMessage); message WM_MOVING;
  public
    OnSource: TPageSourceEvent;
    OnUrl: TUrlEvent;
    constructor CreateBrowser(const AUrl: string);
    destructor Destroy; override;
    procedure Open(const AUrl: string);
  end;

  { tải + cài WebView2 Runtime trong luồng nền (không treo giao diện) }
  TRuntimeSetup = class(TThread)
  protected
    procedure Execute; override;
  public
    Ok: Boolean;
    Err: string;
  end;

  { cửa sổ Hướng dẫn sử dụng }
  TGuideForm = class(TForm)
  private
    FBrowser: TWVBrowser;
    FView: TWVWindowParent;
    FTimer: TTimer;
    FUrl: string;
    FCreated, FFallback: Boolean;
    procedure Tick(Sender: TObject);
    procedure FormClosed(Sender: TObject; var CloseAction: TCloseAction);
    procedure BrAfterCreated(Sender: TObject);
    procedure BrNavStarting(Sender: TObject; const aWebView: ICoreWebView2;
      const aArgs: ICoreWebView2NavigationStartingEventArgs);
    procedure BrNewWindow(Sender: TObject; const aWebView: ICoreWebView2;
      const aArgs: ICoreWebView2NewWindowRequestedEventArgs);
    procedure BrTitle(Sender: TObject);
    procedure Fallback;
  public
    constructor CreateGuide(const AUrl: string);
    destructor Destroy; override;
    procedure Open(const AUrl: string);
  end;

var
  Win: TBrowserForm = nil;
  GuideWin: TGuideForm = nil;

function BrowserSupported: Boolean;
begin
  Result := True;
end;

function W2U(const W: wvstring): string;
begin
  Result := UTF8Encode(UnicodeString(W));
end;

function U2W(const U: string): wvstring;
begin
  Result := wvstring(UTF8Decode(U));
end;

{ phiên bản WebView2 Runtime đã cài ('' = chưa có) – đọc registry, không cần nạp gì }
function RuntimeVersion: string;
var
  l: TWVLoader;
begin
  if GlobalWebView2Loader <> nil then
    Exit(W2U(GlobalWebView2Loader.InstalledRuntimeVersion));
  l := TWVLoader.Create(nil);
  try
    Result := W2U(l.InstalledRuntimeVersion);
  finally
    l.Free;
  end;
end;

procedure StartLoader;
begin
  if GlobalWebView2Loader <> nil then
    Exit;
  GlobalWebView2Loader := TWVLoader.Create(nil);
  GlobalWebView2Loader.UserDataFolder := U2W(DataDir + 'webview2');
  GlobalWebView2Loader.UseInternalLoader := True;   // không cần WebView2Loader.dll cạnh exe
  GlobalWebView2Loader.ShowMessageDlg := False;
  GlobalWebView2Loader.AllowOldRuntime := True;     // Runtime tự cập nhật; bản cũ hơn vẫn đủ dùng
  GlobalWebView2Loader.StartWebView2;
end;

{ ---------- cài WebView2 Runtime ---------- }

procedure TRuntimeSetup.Execute;
var
  fn, o: string;
  args: TStringArray;
  rc: Integer;
begin
  fn := DataDir + 'MicrosoftEdgeWebview2Setup.exe';
  SysUtils.DeleteFile(fn);
  args := ['-sS', '-L', '-f', '-m', '600', '-o', fn];
  if Store.Settings.Proxy <> '' then
    args := Concat(args, ['-x', Store.Settings.Proxy]);
  args := Concat(args, [RuntimeSetupUrl]);
  if (CurlExe = '') or (RunCapture(CurlExe, args, o, 620000) <> 0) or not FileExists(fn) then
  begin
    Err := _('không tải được bộ cài WebView2') + ' ' + Trim(RightStr(o, 200));
    Exit;
  end;
  // không quyền quản trị → bộ cài tự cài cho người dùng hiện tại, không hỏi UAC
  rc := RunCapture(fn, ['/silent', '/install'], o, 20 * 60000);
  SysUtils.DeleteFile(fn);
  Ok := RuntimeVersion <> '';
  if not Ok then
    Err := Format(_('bộ cài WebView2 kết thúc với mã %d'), [rc]);
end;

function InstallRuntime(out Err: string): Boolean;
var
  f: TForm;
  l: TLabel;
  pb: TProgressBar;
  th: TRuntimeSetup;
begin
  Err := '';
  th := TRuntimeSetup.Create(False);
  f := TForm.CreateNew(nil);
  try
    f.Caption := AppName;
    f.BorderStyle := bsDialog;
    f.BorderIcons := [];
    f.Position := poScreenCenter;
    f.Color := clWhite;
    f.Font.Name := UIFontBody;
    f.Font.Size := FS(9);
    f.ClientWidth := S(480);
    f.ClientHeight := S(120);
    l := TLabel.Create(f);
    l.Parent := f;
    l.AutoSize := False;
    l.WordWrap := True;
    l.SetBounds(S(20), S(18), S(440), S(44));
    l.Caption := _('Đang tải và cài Microsoft Edge WebView2 Runtime (bộ cài của Microsoft)…') + LineEnding +
      _('Xong sẽ tự mở lại tVideoAuto.');
    pb := TProgressBar.Create(f);
    pb.Parent := f;
    pb.Style := pbstMarquee;
    pb.SetBounds(S(20), S(76), S(440), S(18));
    f.Show;
    while not th.Finished do
    begin
      Application.ProcessMessages;
      Sleep(50);
    end;
    th.WaitFor;
    Result := th.Ok;
    Err := th.Err;
  finally
    f.Free;
    th.Free;
  end;
end;

{ ---------- cửa sổ trình duyệt ---------- }

function Btn(F: TBrowserForm; const Cap, Ic, Tip: string; K: TBtnKind; Ev: TNotifyEvent): TTvaButton;
begin
  Result := TTvaButton.Create(F);
  Result.Parent := F.FTop;
  Result.Kind := K;
  Result.Caption := Cap;
  Result.Icon := Ic;
  Result.OnClick := Ev;
  Result.Hint := Tip;
  Result.ShowHint := Tip <> '';
  Result.IconOnly := Cap = '';
  if Cap = '' then
    Result.Width := S(36)
  else
    Result.FitWidth;
  Result.Height := S(36);
end;

constructor TBrowserForm.CreateBrowser(const AUrl: string);
begin
  inherited CreateNew(nil, 1);
  FStartUrl := IfThen(AUrl <> '', AUrl, HomeUrl);
  Caption := _('Trình duyệt') + ' – ' + AppName;
  Position := poScreenCenter;
  Font.Name := UIFontBody;
  Font.Size := FS(9);
  Color := clWhite;
  Width := Min(S(1280), Screen.WorkAreaWidth - S(40));
  Height := Min(S(860), Screen.WorkAreaHeight - S(40));
  ShowInTaskBar := stAlways;
  OnCloseQuery := @FormCloseQ;
  OnClose := @FormClosed;
  // thanh trên: ← → ⟳ · ô địa chỉ · TÌM VIDEO TRÊN TRANG · Tải link này
  FTop := TPanel.Create(Self);
  FTop.Parent := Self;
  FTop.Align := alTop;
  FTop.Height := S(56);
  FTop.BevelOuter := bvNone;
  FTop.Color := clWhite;
  FTop.OnResize := @TopResize;
  FBack := Btn(Self, '', 'arrow-left', _('Quay lại'), bkLight, @BackClick);
  FFwd := Btn(Self, '', 'arrow-right', _('Đi tiếp'), bkLight, @FwdClick);
  FReload := Btn(Self, '', 'rotate-cw', _('Tải lại trang'), bkLight, @ReloadClick);
  FAddr := TEdit.Create(Self);
  FAddr.Parent := FTop;
  FAddr.OnKeyDown := @AddrKey;
  FFind := Btn(Self, _('Tìm video trên trang'), 'scan-search',
    _('Tìm video trong trang đang xem – kể cả video trong bình luận đã mở'), bkPrimary, @FindClick);
  FFind.Upper := True;
  FFind.FitWidth;
  FDl := Btn(Self, _('Tải link này'), 'download', _('Đưa link trang đang xem vào hàng đợi (dùng cookie của trình duyệt này)'),
    bkLight, @DlClick);
  FBack.Enabled := False;
  FFwd.Enabled := False;
  // thanh dưới: trạng thái + cookie
  FBottom := TPanel.Create(Self);
  FBottom.Parent := Self;
  FBottom.Align := alBottom;
  FBottom.Height := S(30);
  FBottom.BevelOuter := bvNone;
  FBottom.Color := ClrSoft;
  FBottom.OnResize := @BottomResize;
  FStatus := TLabel.Create(Self);
  FStatus.Parent := FBottom;
  FStatus.ShowAccelChar := False;
  FStatus.Font.Color := ClrMuted;
  FStatus.Caption := _('Đăng nhập ngay trong cửa sổ này – app dùng cookie ở đây để tải video cần đăng nhập. Cookie chỉ lưu trên máy bạn.');
  FCookieLbl := TLabel.Create(Self);
  FCookieLbl.Parent := FBottom;
  FCookieLbl.ShowAccelChar := False;
  FCookieLbl.Font.Color := ClrOk;
  // vùng trang web
  FView := TWVWindowParent.Create(Self);
  FView.Parent := Self;
  FView.Align := alClient;
  FView.Color := clWhite;
  FBrowser := TWVBrowser.Create(Self);
  FView.Browser := FBrowser;
  FBrowser.OnAfterCreated := @BrAfterCreated;
  FBrowser.OnInitializationError := @BrInitError;
  FBrowser.OnNavigationStarting := @BrNavStarting;
  FBrowser.OnNavigationCompleted := @BrNavCompleted;
  FBrowser.OnSourceChanged := @BrSourceChanged;
  FBrowser.OnHistoryChanged := @BrHistory;
  FBrowser.OnDocumentTitleChanged := @BrTitle;
  FBrowser.OnNewWindowRequested := @BrNewWindow;
  FBrowser.OnExecuteScriptCompleted := @BrScriptDone;
  FBrowser.OnGetCookiesCompleted := @BrCookies;
  FBrowser.OnWebResourceResponseReceived := @BrResponse;
  FBrowser.OnWebResourceResponseViewGetContentCompleted := @BrContent;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := @Tick;
  FTimer.Enabled := True;
  TopResize(nil);
  BottomResize(nil);
end;

destructor TBrowserForm.Destroy;
begin
  if Win = Self then
    Win := nil;
  inherited Destroy;
end;

procedure TBrowserForm.Open(const AUrl: string);
begin
  Show;
  if WindowState = wsMinimized then
    WindowState := wsNormal;
  BringToFront;
  if (AUrl <> '') and FCreated then
    Go(AUrl);
end;

procedure TBrowserForm.TopResize(Sender: TObject);
var
  x, r: Integer;
begin
  x := S(12);
  FBack.SetBounds(x, S(10), S(36), S(36));
  Inc(x, S(40));
  FFwd.SetBounds(x, S(10), S(36), S(36));
  Inc(x, S(40));
  FReload.SetBounds(x, S(10), S(36), S(36));
  Inc(x, S(46));
  r := FTop.ClientWidth - S(12);
  FDl.SetBounds(r - FDl.Width, S(10), FDl.Width, S(36));
  r := FDl.Left - S(8);
  FFind.SetBounds(r - FFind.Width, S(10), FFind.Width, S(36));
  r := FFind.Left - S(12);
  FAddr.SetBounds(x, S(12), Max(S(120), r - x), S(32));
end;

procedure TBrowserForm.BottomResize(Sender: TObject);
var
  w: Integer;
begin
  w := FCookieLbl.Canvas.TextWidth(FCookieLbl.Caption) + S(8);
  FCookieLbl.SetBounds(FBottom.ClientWidth - S(12) - w, S(7), w, S(18));
  FStatus.SetBounds(S(12), S(7), Max(S(50), FCookieLbl.Left - S(24)), S(18));
end;

procedure TBrowserForm.SetStatus(const T: string; Err: Boolean);
begin
  FStatus.Caption := T;
  if Err then
    FStatus.Font.Color := ClrDanger
  else
    FStatus.Font.Color := ClrMuted;
end;

procedure TBrowserForm.Go(const U: string);
var
  t: string;
begin
  t := Trim(U);
  if t = '' then
    Exit;
  if Pos('://', t) = 0 then
    if (Pos('.', t) > 0) and (Pos(' ', t) = 0) then
      t := 'https://' + t
    else
      t := 'https://www.google.com/search?q=' + StringReplace(t, ' ', '+', [rfReplaceAll]);
  FBrowser.Navigate(U2W(t));
end;

procedure TBrowserForm.Tick(Sender: TObject);
begin
  if not FCreated then
  begin
    if GlobalWebView2Loader.InitializationError then
    begin
      if not FErrShown then
      begin
        FErrShown := True;
        SetStatus(_('Không khởi động được WebView2: ') + Trim(W2U(GlobalWebView2Loader.ErrorMessage)), True);
      end;
    end
    else if GlobalWebView2Loader.Initialized and FView.HandleAllocated then
    begin
      FCreated := True;
      if not FBrowser.CreateBrowser(FView.Handle) then
        SetStatus(_('Không tạo được khung trình duyệt WebView2.'), True);
    end;
    Exit;
  end;
  // ghi cookie sau khi trang tải xong ~1,5 giây (gộp nhiều lần chuyển trang liên tiếp)
  if (FCookieDue <> 0) and (Now >= FCookieDue) then
  begin
    FCookieDue := 0;
    FBrowser.GetCookies('');
  end;
  if FClosing and (Now >= FCloseAt) then
    Close;
end;

procedure TBrowserForm.BackClick(Sender: TObject);
begin
  FBrowser.GoBack;
end;

procedure TBrowserForm.FwdClick(Sender: TObject);
begin
  FBrowser.GoForward;
end;

procedure TBrowserForm.ReloadClick(Sender: TObject);
begin
  FBrowser.Refresh;
end;

procedure TBrowserForm.AddrKey(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    Go(FAddr.Text);
  end;
end;

procedure TBrowserForm.FindClick(Sender: TObject);
begin
  if not FBrowser.Initialized then
    Exit;
  SetStatus(_('Đang đọc trang…'));
  FBrowser.ExecuteScript('document.documentElement.outerHTML', ScriptHtml);
end;

procedure TBrowserForm.DlClick(Sender: TObject);
var
  u: string;
begin
  if not FBrowser.Initialized then
    Exit;
  u := W2U(FBrowser.Source);
  if (Pos('://', u) = 0) or not Assigned(OnUrl) then
    Exit;
  // ghi cookie mới nhất trước khi yt-dlp chạy
  FBrowser.GetCookies('');
  OnUrl(u);
  SetStatus(Format(_('Đã thêm vào hàng đợi: %s'), [u]));
end;

procedure TBrowserForm.FormCloseQ(Sender: TObject; var CanClose: Boolean);
begin
  // trang vừa đổi mà chưa ghi cookie → ghi xong rồi mới đóng (tối đa 3 giây)
  if (FCookieDue <> 0) and FCreated and not FClosing then
  begin
    FClosing := True;
    FCookieDue := 0;
    FCloseAt := Now + 3 / SecsPerDay;
    FBrowser.GetCookies('');
    CanClose := False;
    Exit;
  end;
  CanClose := True;
end;

procedure TBrowserForm.FormClosed(Sender: TObject; var CloseAction: TCloseAction);
begin
  // giải phóng WebView (vài trăm MB RAM) – mở lại sẽ nạp lại, vẫn giữ đăng nhập
  CloseAction := caFree;
end;

procedure TBrowserForm.AsyncClose(Data: PtrInt);
begin
  Close;
end;

procedure TBrowserForm.DoSource(Data: PtrInt);
var
  h, u: string;
begin
  h := FHtml;
  u := FHtmlUrl;
  FHtml := '';
  if Assigned(OnSource) then
    OnSource(h, u);
end;

procedure TBrowserForm.WMMove(var Msg: TLMessage);
begin
  inherited;
  if FBrowser <> nil then
    FBrowser.NotifyParentWindowPositionChanged;
end;

procedure TBrowserForm.WMMoving(var Msg: TLMessage);
begin
  inherited;
  if FBrowser <> nil then
    FBrowser.NotifyParentWindowPositionChanged;
end;

{ ---------- sự kiện WebView2 ---------- }

procedure TBrowserForm.BrAfterCreated(Sender: TObject);
begin
  FView.UpdateSize;
  Go(FStartUrl);
end;

procedure TBrowserForm.BrInitError(Sender: TObject; aErrorCode: HRESULT; const aErrorMessage: wvstring);
begin
  SetStatus(_('Không khởi động được WebView2: ') + W2U(aErrorMessage), True);
end;

procedure TBrowserForm.BrNavStarting(Sender: TObject; const aWebView: ICoreWebView2;
  const aArgs: ICoreWebView2NavigationStartingEventArgs);
begin
  // trang mới hoàn toàn → bỏ phản hồi của trang cũ
  FCapture := '';
end;

procedure TBrowserForm.BrNavCompleted(Sender: TObject; const aWebView: ICoreWebView2;
  const aArgs: ICoreWebView2NavigationCompletedEventArgs);
begin
  FCookieDue := Now + 1.5 / SecsPerDay;
end;

procedure TBrowserForm.BrSourceChanged(Sender: TObject; const aWebView: ICoreWebView2;
  const aArgs: ICoreWebView2SourceChangedEventArgs);
begin
  if not FAddr.Focused then
    FAddr.Text := W2U(FBrowser.Source);
  // Facebook / TikTok đổi trang không tải lại (SPA) → vẫn ghi cookie mới
  FCookieDue := Now + 1.5 / SecsPerDay;
end;

procedure TBrowserForm.BrHistory(Sender: TObject);
begin
  FBack.Enabled := FBrowser.CanGoBack;
  FFwd.Enabled := FBrowser.CanGoForward;
end;

procedure TBrowserForm.BrTitle(Sender: TObject);
var
  t: string;
begin
  t := Trim(W2U(FBrowser.DocumentTitle));
  if t <> '' then
    Caption := t + ' – ' + _('Trình duyệt') + ' ' + AppName
  else
    Caption := _('Trình duyệt') + ' – ' + AppName;
end;

procedure TBrowserForm.BrNewWindow(Sender: TObject; const aWebView: ICoreWebView2;
  const aArgs: ICoreWebView2NewWindowRequestedEventArgs);
var
  a: TCoreWebView2NewWindowRequestedEventArgs;
begin
  // link mở cửa sổ mới (target=_blank) → mở ngay trong khung này (giữ cookie, không bật cửa sổ lạ)
  a := TCoreWebView2NewWindowRequestedEventArgs.Create(aArgs);
  try
    a.Handled := True;
    if a.URI <> '' then
      FBrowser.Navigate(a.URI);
  finally
    a.Free;
  end;
end;

procedure TBrowserForm.BrScriptDone(Sender: TObject; aErrorCode: HRESULT; const aResultObjectAsJson: wvstring;
  aExecutionID: Integer);
var
  d: TJSONData;
  h: string;
begin
  if aExecutionID <> ScriptHtml then
    Exit;
  h := '';
  // kết quả là chuỗi JSON ("<html>…") → giải mã
  try
    d := GetJSON(W2U(aResultObjectAsJson));
    try
      if d is TJSONString then
        h := d.AsString;
    finally
      d.Free;
    end;
  except
    h := '';
  end;
  if (h = '') and (FCapture = '') then
  begin
    SetStatus(_('Không đọc được trang – đợi trang tải xong rồi thử lại.'), True);
    Exit;
  end;
  SetStatus(Format(_('Đã đọc trang (%s) – đang tìm video…'), [HumanBytes(Length(h) + Length(FCapture))]));
  // phản hồi GraphQL nối sau HTML: video trong bình luận nạp thêm nằm ở đây
  FHtml := h + LineEnding + FCapture;
  FHtmlUrl := W2U(FBrowser.Source);
  Application.QueueAsyncCall(@DoSource, 0);
end;

procedure TBrowserForm.BrCookies(Sender: TObject; aErrorCode: HRESULT; const aResult: ICoreWebView2CookieList);
var
  lst: TCoreWebView2CookieList;
  ck: TCoreWebView2Cookie;
  arr: array of TCookieRec;
  i, n: Integer;
  fn: string;
  fs: TFileStream;
  txt: string;
begin
  if Succeeded(aErrorCode) and (aResult <> nil) then
  begin
    lst := TCoreWebView2CookieList.Create(aResult);
    ck := TCoreWebView2Cookie.Create(nil);
    try
      n := lst.Count;
      SetLength(arr, n);
      for i := 0 to n - 1 do
      begin
        ck.BaseIntf := lst.Items[i];
        arr[i].Domain := W2U(ck.Domain);
        arr[i].Path := W2U(ck.Path);
        arr[i].Name := W2U(ck.Name);
        arr[i].Value := W2U(ck.Value);
        if ck.IsSession or (ck.Expires <= 0) then
          arr[i].Expires := 0
        else
          arr[i].Expires := Trunc(ck.Expires);
        arr[i].Secure := ck.IsSecure;
        arr[i].HttpOnly := ck.IsHttpOnly;
      end;
    finally
      ck.Free;
      lst.Free;
    end;
    txt := NetscapeCookies(arr);
    fn := AppCookiesFile;
    try
      fs := TFileStream.Create(fn + '.tmp', fmCreate);
      try
        if txt <> '' then
          fs.WriteBuffer(txt[1], Length(txt));
      finally
        fs.Free;
      end;
      SysUtils.DeleteFile(fn);
      SysUtils.RenameFile(fn + '.tmp', fn);
      FCookieLbl.Caption := Format(_('Đã lưu %d cookie cho yt-dlp · %s'), [n, FormatDateTime('hh:nn', Now)]);
      BottomResize(nil);
    except
      on E: Exception do
        SetStatus(_('Không ghi được file cookie: ') + E.Message, True);
    end;
    // chưa chọn nguồn cookie nào → dùng trình duyệt này
    Store.Lock;
    try
      if (Store.Settings.CookiesBrowser = '') and (Store.Settings.CookiesFile = '') then
        Store.Settings.CookiesBrowser := 'app';
    finally
      Store.Unlock;
    end;
    Store.Save;
  end;
  if FClosing then
    Application.QueueAsyncCall(@AsyncClose, 0);
end;

function WantResponse(const Uri, Mime: string): Boolean;
var
  u, m: string;
begin
  u := LowerCase(Uri);
  m := LowerCase(Mime);
  if (Pos('video/', m) > 0) or (Pos('image/', m) > 0) or (Pos('audio/', m) > 0) or (Pos('font', m) > 0) or
    (Pos('css', m) > 0) or (Pos('javascript', m) > 0) then
    Exit(False);
  // Facebook / Instagram: dữ liệu bài, bình luận, story qua /api/graphql/ (đôi khi trả text/html); trang khác: JSON
  Result := (Pos('graphql', u) > 0) or (Pos('/ajax/', u) > 0) or (Pos('json', m) > 0);
end;

procedure TBrowserForm.BrResponse(Sender: TObject; const aWebView: ICoreWebView2;
  const aArgs: ICoreWebView2WebResourceResponseReceivedEventArgs);
var
  a: TCoreWebView2WebResourceResponseReceivedEventArgs;
  rq: TCoreWebView2WebResourceRequestRef;
  rs: TCoreWebView2WebResourceResponseView;
  hd: TCoreWebView2HttpResponseHeaders;
  uri, mime: string;
begin
  a := TCoreWebView2WebResourceResponseReceivedEventArgs.Create(aArgs);
  rq := nil;
  rs := nil;
  hd := nil;
  try
    rq := TCoreWebView2WebResourceRequestRef.Create(a.Request);
    rs := TCoreWebView2WebResourceResponseView.Create(a.Response);
    uri := W2U(rq.URI);
    if (rs.StatusCode < 200) or (rs.StatusCode >= 300) then
      Exit;
    hd := TCoreWebView2HttpResponseHeaders.Create(rs.Headers);
    mime := W2U(hd.GetHeader('content-type'));
    if not WantResponse(uri, mime) then
      Exit;
    Inc(FResId);
    rs.GetContent(TCoreWebView2WebResourceResponseViewGetContentCompletedHandler.Create(
      FBrowser as IWVBrowserEvents, FResId));
  finally
    hd.Free;
    rs.Free;
    rq.Free;
    a.Free;
  end;
end;

procedure TBrowserForm.BrContent(Sender: TObject; aErrorCode: HRESULT; const aResult: IStream; aResourceID: Integer);
var
  buf: array[0..65535] of Byte;
  n: LongWord;
  part: string;
  total: Integer;
begin
  if not Succeeded(aErrorCode) or (aResult = nil) then
    Exit;
  part := '';
  total := 0;
  repeat
    n := 0;
    if not Succeeded(aResult.Read(@buf[0], SizeOf(buf), @n)) then
      Break;
    if n > 0 then
    begin
      SetLength(part, total + Integer(n));
      Move(buf[0], part[total + 1], n);
      Inc(total, n);
    end;
  until (n = 0) or (total > MaxOneResponse);
  if total = 0 then
    Exit;
  FCapture := FCapture + LineEnding + part;
  if Length(FCapture) > MaxCapture then
    Delete(FCapture, 1, Length(FCapture) - MaxCapture div 2);
end;

{ ---------- mở ---------- }

procedure OpenAppBrowser(const Url: string; OnSource: TPageSourceEvent; OnUrl: TUrlEvent; OnRestart: TNotifyEvent);
var
  err: string;
begin
  if Win <> nil then
  begin
    Win.OnSource := OnSource;
    Win.OnUrl := OnUrl;
    Win.Open(Url);
    Exit;
  end;
  if RuntimeVersion = '' then
  begin
    if MessageDlg(AppName, _('Máy chưa có Microsoft Edge WebView2 Runtime – thành phần Windows mà Trình duyệt trong app cần.') +
      LineEnding + LineEnding + _('tVideoAuto sẽ tự tải bộ cài của Microsoft, cài (không cần quyền quản trị) rồi mở lại app.') +
      LineEnding + _('Tiếp tục?'), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
      Exit;
    if InstallRuntime(err) then
    begin
      if Assigned(OnRestart) then
        OnRestart(nil);
    end
    else
      MessageDlg(AppName, Format(_('Cài WebView2 Runtime không thành công: %s'), [err]) + LineEnding + LineEnding +
        _('Bạn có thể tải tay tại trang Microsoft Edge WebView2, hoặc dùng Tìm video trong mã nguồn trang.'),
        mtWarning, [mbOK], 0);
    Exit;
  end;
  StartLoader;
  Win := TBrowserForm.CreateBrowser(Url);
  Win.OnSource := OnSource;
  Win.OnUrl := OnUrl;
  Win.Show;
end;

{ ---------- cửa sổ Hướng dẫn sử dụng ---------- }

function FileUrl(const FileName: string): string;
var
  i: Integer;
  b: string;
begin
  // C:\a b\x.html → file:///C:/a%20b/x.html (UTF-8 giữ nguyên – WebView2 nhận được)
  b := StringReplace(FileName, '\', '/', [rfReplaceAll]);
  Result := '';
  for i := 1 to Length(b) do
    case b[i] of
      ' ': Result := Result + '%20';
      '#': Result := Result + '%23';
      '%': Result := Result + '%25';
    else
      Result := Result + b[i];
    end;
  Result := 'file:///' + Result;
end;

constructor TGuideForm.CreateGuide(const AUrl: string);
begin
  inherited CreateNew(nil, 1);
  FUrl := AUrl;
  Caption := _('Hướng dẫn sử dụng') + ' – ' + AppName;
  Position := poScreenCenter;
  Color := clWhite;
  Width := Min(S(1240), Screen.WorkAreaWidth - S(40));
  Height := Min(S(860), Screen.WorkAreaHeight - S(40));
  ShowInTaskBar := stAlways;
  OnClose := @FormClosed;
  FView := TWVWindowParent.Create(Self);
  FView.Parent := Self;
  FView.Align := alClient;
  FView.Color := clWhite;
  FBrowser := TWVBrowser.Create(Self);
  FView.Browser := FBrowser;
  FBrowser.OnAfterCreated := @BrAfterCreated;
  FBrowser.OnNavigationStarting := @BrNavStarting;
  FBrowser.OnNewWindowRequested := @BrNewWindow;
  FBrowser.OnDocumentTitleChanged := @BrTitle;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 100;
  FTimer.OnTimer := @Tick;
  FTimer.Enabled := True;
end;

destructor TGuideForm.Destroy;
begin
  if GuideWin = Self then
    GuideWin := nil;
  inherited Destroy;
end;

procedure TGuideForm.Open(const AUrl: string);
begin
  Show;
  if WindowState = wsMinimized then
    WindowState := wsNormal;
  BringToFront;
  if FCreated and (AUrl <> FUrl) then
  begin
    FUrl := AUrl;
    FBrowser.Navigate(U2W(FUrl));
  end;
end;

{ WebView2 không khởi động được → mở cùng trang bằng trình duyệt mặc định rồi đóng cửa sổ này }
procedure TGuideForm.Fallback;
begin
  if FFallback then
    Exit;
  FFallback := True;
  FTimer.Enabled := False;
  OpenURL(FUrl);
  Close;
end;

procedure TGuideForm.Tick(Sender: TObject);
begin
  if FCreated then
  begin
    FTimer.Enabled := False;
    Exit;
  end;
  if GlobalWebView2Loader.InitializationError then
    Fallback
  else if GlobalWebView2Loader.Initialized and FView.HandleAllocated then
  begin
    FCreated := True;
    if not FBrowser.CreateBrowser(FView.Handle) then
      Fallback;
  end;
end;

procedure TGuideForm.FormClosed(Sender: TObject; var CloseAction: TCloseAction);
begin
  CloseAction := caFree;
end;

procedure TGuideForm.BrAfterCreated(Sender: TObject);
begin
  FView.UpdateSize;
  FBrowser.Navigate(U2W(FUrl));
end;

procedure TGuideForm.BrNavStarting(Sender: TObject; const aWebView: ICoreWebView2;
  const aArgs: ICoreWebView2NavigationStartingEventArgs);
var
  a: TCoreWebView2NavigationStartingEventArgs;
  u: string;
begin
  // chỉ hiện trang hướng dẫn trên máy; link web (tinsoftware.net, Google Cloud…) mở ở trình duyệt mặc định
  a := TCoreWebView2NavigationStartingEventArgs.Create(aArgs);
  try
    u := W2U(a.URI);
    if not AnsiStartsText('file:', u) and not AnsiStartsText('about:', u) then
    begin
      a.Cancel := True;
      OpenURL(u);
    end;
  finally
    a.Free;
  end;
end;

procedure TGuideForm.BrNewWindow(Sender: TObject; const aWebView: ICoreWebView2;
  const aArgs: ICoreWebView2NewWindowRequestedEventArgs);
var
  a: TCoreWebView2NewWindowRequestedEventArgs;
begin
  a := TCoreWebView2NewWindowRequestedEventArgs.Create(aArgs);
  try
    a.Handled := True;
    if a.URI <> '' then
      OpenURL(W2U(a.URI));
  finally
    a.Free;
  end;
end;

procedure TGuideForm.BrTitle(Sender: TObject);
begin
  if FBrowser.DocumentTitle <> '' then
    Caption := W2U(FBrowser.DocumentTitle) + ' – ' + AppName;
end;

function OpenGuideWindow(const FileName: string): Boolean;
begin
  Result := False;
  if (FileName = '') or (RuntimeVersion = '') then
    Exit;   // máy chưa có WebView2: không hỏi cài – mở bằng trình duyệt mặc định là đủ
  if GuideWin <> nil then
  begin
    GuideWin.Open(FileUrl(FileName));
    Exit(True);
  end;
  StartLoader;
  GuideWin := TGuideForm.CreateGuide(FileUrl(FileName));
  GuideWin.Show;
  Result := True;
end;

{$ENDIF}

end.
