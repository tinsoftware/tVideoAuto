{ tVideoAuto – chế độ dòng lệnh (không mở cửa sổ). Dùng cho máy chủ, Task Scheduler / launchd, hoặc thử nhanh. }
unit tva_cli;

{$mode objfpc}{$H+}

interface

function IsCliMode: Boolean;
function RunCli: Integer;

implementation

uses
  Classes, SysUtils, StrUtils, DateUtils, tva_brand, tva_sys, tva_model, tva_ytdlp, tva_jobs, tva_monitor, tva_proc, tva_startup, tva_i18n, tva_telegram, tva_pagesrc, tva_update, tva_license, tva_library,
  process, fpjson, jsonparser, fphttpclient, tva_mcp, tva_mcpserver, tkit_link, tva_kitlink, tva_ytquota, tva_gcquota, tva_mcpclients, tva_history, tva_ytstats, tva_highlight, tva_thumb, tva_cleanup, tva_diag, tva_preflight, tva_hotdir, tkit_browser, tva_nativehost, tva_ai, tva_subs, tva_stats;

type
  TCliLog = class
    procedure Log(const S: string);
  end;

procedure TCliLog.Log(const S: string);
begin
  WriteLn(S);
end;

function HasOpt(const Name: string): Boolean;
var
  i: Integer;
begin
  for i := 1 to ArgCount do
    if SameText(Arg(i), Name) then
      Exit(True);
  Result := False;
end;

function OptVal(const Name: string; const Def: string = ''): string; forward;

{ --mcp-clients · --mcp-install <tên|all> · --mcp-uninstall <tên|all> – skill tkit-link mục 7a (giống tFolderAudit) }
function RunMcpClientsCli: Integer;
var
  v, msg, f: string;
  i: Integer;
  st: TMcpClientState;
  remove, ok, any: Boolean;
begin
  Result := 0;
  if HasOpt('--mcp-clients') then
  begin
    for i := 0 to High(MCP_CLIENTS) do
    begin
      st := McpClientState(i);
      WriteLn(Format('%-16s %-20s %s', [MCP_CLIENTS[i].Key, MCP_CLIENTS[i].Name,
        IfThen(st.Broken, _('cấu hình lỗi / đặt sai chỗ – chạy --mcp-install để sửa'), IfThen(st.Configured, _('đã thêm'),
        IfThen(st.Installed, _('có trên máy – chưa thêm'), _('không thấy trên máy'))))]));
      if st.Installed or st.Configured then
        for f in st.Files do
          WriteLn('                 ' + f);
    end;
    Exit(0);
  end;
  remove := HasOpt('--mcp-uninstall');
  v := OptVal(IfThen(remove, '--mcp-uninstall', '--mcp-install'));
  any := False;
  for i := 0 to High(MCP_CLIENTS) do
  begin
    if SameText(v, 'all') then   {noi18n}
    begin
      st := McpClientState(i);
      if not (st.Installed or (remove and st.Configured)) then
        Continue;
    end
    else if not SameText(v, MCP_CLIENTS[i].Key) then
      Continue;
    any := True;
    if remove then
      ok := McpClientUninstall(i, msg)
    else
      ok := McpClientInstall(i, McpCliPath, [], msg);
    WriteLn(MCP_CLIENTS[i].Name + ': ' + IfThen(ok, IfThen(remove, _('đã gỡ'), _('đã thêm')), _('lỗi')));
    if msg <> '' then
      WriteLn('  ' + StringReplace(msg, LineEnding, LineEnding + '  ', [rfReplaceAll]));
    if not ok then
      Result := 1;
  end;
  if not any then
  begin
    WriteLn(_('Lỗi: cần tên trợ lý AI hoặc all – xem --mcp-clients'));
    Exit(2);
  end;
  if not remove then
    WriteLn(_('Thoát hẳn trợ lý AI (Claude Desktop: chuột phải biểu tượng ở khay hệ thống › Quit) rồi mở lại để nhận máy chủ MCP.'));
  if not ProActive then
    WriteLn(McpLockedMsg);
end;

{ extension trình duyệt tKit tinsoftware (skill tkit-link mục 7d, giống tNetKit): --browser-status · --browser-install [chrome,edge,…] ·
  --browser-uninstall [ds] }
function CmdBrowser: Integer;
var
  b: TKitBrowser;
  st: TKitBrowserState;
  lst, m: string;
  ok: Boolean;
begin
  Result := 0;
  if HasOpt('--browser-install') then
    lst := LowerCase(OptVal('--browser-install'))
  else if HasOpt('--browser-uninstall') then
    lst := LowerCase(OptVal('--browser-uninstall'))
  else
    lst := '';
  if (lst <> '') and (lst[1] = '-') then
    lst := '';
  for b := Low(TKitBrowser) to High(TKitBrowser) do
  begin
    st := KitBrowserState('tva', b);   {noi18n}
    if HasOpt('--browser-status') then
    begin
      WriteLn(Format('%-15s %s', [KIT_BROWSER_NAMES[b], IfThen(not st.Present, _('không có'), IfThen(st.Registered, _('đã kết nối'), _('chưa kết nối')))]));   {noi18n}
      if st.Registered then
        WriteLn('                ' + st.Detail);   {noi18n}
      Continue;
    end;
    // không ghi danh sách → mọi trình duyệt có trên máy; có danh sách → đúng các trình duyệt đó (kể cả chưa thấy thư mục)
    if lst = '' then
    begin
      if not st.Present then
        Continue;
    end
    else if Pos(LowerCase(StringReplace(StringReplace(KIT_BROWSER_NAMES[b], 'Google ', '', []), 'Microsoft ', '', [])), lst) = 0 then   {noi18n}
      Continue;
    if HasOpt('--browser-install') then
      ok := KitBrowserInstall('tva', McpCliPath, b, m)   {noi18n}
    else
      ok := KitBrowserUninstall('tva', b, m);   {noi18n}
    WriteLn(m);
    if not ok then
      Result := 1;
  end;
end;

function OptVal(const Name: string; const Def: string = ''): string;
var
  i: Integer;
begin
  for i := 1 to ArgCount - 1 do
    if SameText(Arg(i), Name) then
      Exit(Arg(i + 1));
  Result := Def;
end;

function CliPreflight(const FN: string; Loud: Boolean): Integer;
const
  KINDS: array[0..6] of string = ('yt', 'tiktok', 'instagram', 'facebook', 'facebook', 'telegram', 'dailymotion');
  EXTRAS: array[0..6] of string = ('', '', '', 'video', 'reels', '', '');
var
  mi: TMediaInfo;
  i, lv: Integer;
  m, nm: string;
  lufs: Double;
begin
  Result := 0;
  if not FileExists(FN) then
  begin
    WriteLn(_('Không tìm thấy file: ') + FN);
    Exit(2);
  end;
  mi := ProbeMedia(FN);
  if not mi.Ok then
  begin
    WriteLn(_('Không đọc được thông tin video: ') + mi.Err);
    Exit(2);
  end;
  WriteLn(Format('%s · %dx%d · %s · %s · %s/%s', [ExtractFileName(FN), mi.W, mi.H, HumanDuration(Round(mi.Dur)),
    HumanBytes(mi.Size), mi.VCodec, mi.ACodec]));   {noi18n}
  for i := 0 to High(KINDS) do
  begin
    lv := PfCheck(mi, KINDS[i], EXTRAS[i], m);
    nm := PfDestName(KINDS[i]);
    if EXTRAS[i] = 'reels' then
      nm := nm + ' Reels';
    case lv of
      PF_OK: WriteLn('  ✅ ' + nm);
      PF_WARN: WriteLn('  ⚠ ' + nm + ': ' + m);
    else
      WriteLn('  ❌ ' + nm + ': ' + m);
      Result := 1;
    end;
  end;
  if Loud then
    if PfMeasureLufs(FN, lufs) then
      WriteLn(Format(_('Âm lượng: %.1f LUFS'), [lufs]) + IfThen(PfNeedsNormalize(lufs), ' → ' + _('nên chuẩn về -14 LUFS'), ' ✅'))
    else
      WriteLn(_('Âm lượng: không đo được (không có tiếng?)'));
end;

function IsCliMode: Boolean;
begin
  Result := HasOpt('--download') or HasOpt('--watch') or HasOpt('--check-live') or HasOpt('--channels') or HasOpt('--yt-quota') or
    HasOpt('--install-tools') or HasOpt('--version') or HasOpt('--help') or HasOpt('-h') or HasOpt('--add-channel') or
    HasOpt('--import') or HasOpt('--export') or HasOpt('--all') or HasOpt('--process') or HasOpt('--upload') or HasOpt('--highlights') or HasOpt('--thumb') or HasOpt('--preflight') or HasOpt('--cleanup') or HasOpt('--diag') or HasOpt('--yt-views') or HasOpt('--ai-suggest') or HasOpt('--stats') or HasOpt('--presets') or HasOpt('--startup') or
    HasOpt('--profiles') or HasOpt('--scan-html') or HasOpt('--check-update') or HasOpt('--find-videos') or HasOpt('--mcp') or HasOpt('--mcp-config') or HasOpt('--mcp-clients') or HasOpt('--mcp-install') or HasOpt('--mcp-uninstall') or HasOpt('--mcp-remote-url') or
    HasOpt('--capabilities') or HasOpt('--find-app') or HasOpt('--browser-status') or HasOpt('--browser-install') or HasOpt('--browser-uninstall');
end;

{ --process … --dry-run: in kết quả dự kiến của chuỗi xử lý }
procedure PrintPlan(const FN: string; const St: TProcSteps);
var
  mi: TMediaInfo;
  pl: TProcPlan;
  i: Integer;
begin
  WriteLn('== ' + ExtractFileName(FN));
  mi := ProbeMedia(FN);
  if not mi.Ok then
  begin
    WriteLn('  ' + mi.Err);
    Exit;
  end;
  WriteLn(Format('  %s: %d×%d · %s fps · %s · %s', [_('Gốc'), mi.W, mi.H, FormatFloat('0.##', mi.Fps), TimeCode(mi.Dur),
    mi.VCodec + IfThen(mi.HasA, ' + ' + mi.ACodec, '')]));
  pl := PlanProcess(mi, St, ExtractFileExt(FN));
  if not pl.Ok then
  begin
    WriteLn('  ' + pl.Err);
    Exit;
  end;
  for i := 0 to High(pl.Notes) do
    WriteLn('  • ' + pl.Notes[i]);
  if pl.HasCrop then
    WriteLn(Format('  crop %dx%d+%d+%d', [pl.CropW, pl.CropH, pl.CropX, pl.CropY])); {noi18n}
  WriteLn(Format('  %s: %s · %s · %s', [_('Kết quả'), UpperCase(Copy(pl.Ext, 2, 9)),
    IfThen(pl.OutW > 0, Format('%d×%d', [pl.OutW, pl.OutH]), _('chỉ tiếng')), TimeCode(pl.OutDur)]));
  for i := 0 to High(pl.Parts) do
    WriteLn(Format('  %s %d: %s – %s (%s %s – %s)', [_('Phần'), i + 1, TimeCode(pl.Parts[i].OutFrom),
      TimeCode(pl.Parts[i].OutTo), _('gốc'), TimeCode(pl.Parts[i].SrcFrom), TimeCode(pl.Parts[i].SrcTo)]));
end;

{ --find-videos [<thư mục>] [--csv <file>]: Thư viện bản dòng lệnh }
function FindVideosCli: Integer;
var
  dirs: TStringArray;
  items: TLibItems;
  d, csv: string;
  sl: TStringList;
  i: Integer;
  total: Int64;
begin
  Result := 0;
  d := OptVal('--find-videos');
  if (d <> '') and not StartsStr('--', d) then
  begin
    if not DirectoryExists(d) then
    begin
      WriteLn(_('Không thấy thư mục: ') + d);
      Exit(1);
    end;
    dirs := [d];
  end
  else
    dirs := LibDirsOf(Store.Settings.LibDirs, Store.Settings.OutputDir);
  for d in dirs do
    WriteLn('# ' + d);
  items := nil;
  ScanVideos(dirs, items);
  total := 0;
  csv := OptVal('--csv');
  sl := TStringList.Create;
  try
    if csv <> '' then
      sl.Add(LibCsvHeader);
    for i := 0 to High(items) do
    begin
      Inc(total, items[i].Size);
      if csv <> '' then
        sl.Add(LibCsvLine(items[i], ''))
      else
        WriteLn(Format('%10s  %s  %s', [HumanBytes(items[i].Size), FormatDateTime('yyyy-mm-dd hh:nn', items[i].MTime), items[i].Path]));
    end;
    if csv <> '' then
      sl.SaveToFile(csv);
  finally
    sl.Free;
  end;
  WriteLn(Format(_('%d video · %s'), [Length(items), HumanBytes(total)]));
  if csv <> '' then
    WriteLn(_('Đã xuất CSV: ') + csv);
end;

procedure Help;
begin
  WriteLn(_(AppTaglineFull) + ' ' + AppVersion);
  WriteLn('');
  WriteLn(_('Cách dùng:'));
  WriteLn(_('  tVideoAuto --download <URL> [--quality best|4320|2160|1440|1080|720|480|360|audio] [--rule <tên>] [--out <thư mục>]'));
  WriteLn(_('  tVideoAuto --download <URL> --profile <tên hồ sơ | khóa>   ') + _('tải theo hồ sơ (xem --profiles)'));
  WriteLn('  tVideoAuto --diag [file.zip] [--no-links]   ' + _('file chẩn đoán gửi hỗ trợ (không chứa token, cookie, mật khẩu)'));   {noi18n}
  WriteLn('  tVideoAuto --profiles                      ' + _('liệt kê hồ sơ tải'));
  WriteLn(_('  tVideoAuto --all <URL kênh / playlist>     ') + _('tải toàn bộ (bỏ qua video đã tải)'));
  WriteLn(_('  tVideoAuto --check-live <URL | @kênh>      ') + _('kiểm tra kênh có đang live không'));
  WriteLn('  tVideoAuto --watch                         ' + _('theo dõi kênh & tự ghi live, chạy tới khi Ctrl+C'));
  WriteLn('  tVideoAuto --channels                      ' + _('liệt kê kênh theo dõi'));
  WriteLn('  tVideoAuto --yt-quota                      ' + _('hạn mức YouTube hôm nay (đã kết nối Google Cloud: số thật của Google)'));
  WriteLn(_('  tVideoAuto --add-channel <URL | @kênh> [--name <tên>] [--group <nhóm>] [--new] [--no-live]'));
  WriteLn('  tVideoAuto --import <file.csv> | --export <file.csv>   ' + _('nhập / xuất danh sách kênh theo dõi (CSV)'));
  WriteLn('  tVideoAuto --install-tools [--force]       ' + _('tải yt-dlp, ffmpeg, deno'));
  WriteLn('  tVideoAuto --check-update                 ' + _('kiểm tra bản mới (không tải)'));
  WriteLn(_('  tVideoAuto --process <chuỗi xử lý | tên mẫu xử lý> <file> [file…] [--out <thư mục>]'));
  WriteLn(_('      --dry-run: chỉ xem trước kết quả (kích thước, đoạn giữ lại, từng phần) – không xử lý'));
  WriteLn('  tVideoAuto --yt-views                     ' + _('đo ngay lượt xem 24 giờ / 7 ngày của video đã đăng YouTube + hiệu quả biến ngẫu nhiên'));
  WriteLn(_('  tVideoAuto --stats [--days N] [--csv <file>]'));
  WriteLn('      ' + _('thống kê chung mọi nền tảng từ Lịch sử (0 = mọi thời gian, mặc định 30 ngày); --csv xuất mỗi video một dòng'));
  WriteLn(_('  tVideoAuto --ai-suggest <file> [--title <tiêu đề>] [--target <nơi đăng>]'));
  WriteLn('      ' + _('gợi ý 5 tiêu đề, mô tả, hashtag bằng AI (khoá API Anthropic ở Cài đặt; dùng phụ đề .srt cạnh video nếu có)'));
  WriteLn(_('  tVideoAuto --upload <file> --rule <tên quy tắc> [--title <tiêu đề>] [--allow-dup]'));
  WriteLn(_('      đăng file có sẵn theo phần Tải lên của quy tắc; --allow-dup: vẫn đăng dù trùng nội dung đã đăng'));
  WriteLn('  tVideoAuto --presets                       ' + _('liệt kê mẫu xử lý video đã lưu'));
  WriteLn(_('  tVideoAuto --scan-html <file.html> [--page-url <link trang>] [--best] [--download]'));
  WriteLn('      ' + _('tìm video trong mã nguồn trang đã lưu (Facebook bình luận, story…); --best: tải qua mã video (cần cookie)'));
  WriteLn(_('  tVideoAuto --find-videos [<thư mục>] [--csv <file.csv>]'));
  WriteLn('      ' + _('Thư viện: liệt kê file video trên máy (mặc định thư mục lưu, Video, Tải về, Màn hình nền) – chỉ đọc tên, dung lượng, ngày'));
  WriteLn('  tVideoAuto --mcp                           ' + _('chạy máy chủ MCP qua stdio (trợ lý AI tự gọi – không chạy tay); việc tải chuyển tới app (tự mở ở khay)'));
  WriteLn('  tVideoAuto --mcp-config                    ' + _('in đoạn cấu hình mcpServers để dán vào trợ lý AI'));
  WriteLn('  tVideoAuto --mcp-clients                   ' + _('liệt kê trợ lý AI trên máy (Claude Desktop, Claude Code, Cursor, Windsurf, Antigravity, Gemini CLI, VS Code, Cline, Codex, LM Studio)'));
  WriteLn('  tVideoAuto --mcp-install <key|all>         ' + _('tự thêm tvideoauto vào cấu hình trợ lý AI (sao lưu tệp cũ)'));
  WriteLn('  tVideoAuto --mcp-uninstall <key|all>       ' + _('gỡ tvideoauto khỏi cấu hình trợ lý AI'));
  WriteLn('  tVideoAuto --mcp-remote-url                ' + _('in link MCP từ xa của máy này (tạo mã nếu chưa có – giữ bí mật)'));
  WriteLn('');
  WriteLn(_('Liên kết app tinsoftware (tKit Link):'));
  WriteLn('  tVideoAuto --capabilities                  ' + _('in JSON: phiên bản & các tham số tVideoAuto nhận khi app khác gọi sang'));
  WriteLn('  tVideoAuto --find-app <tfa|tnk|tva>        ' + _('tìm app tinsoftware khác trên máy (đường dẫn, phiên bản, nguồn tìm thấy)'));
  WriteLn('  tVideoAuto --browser-status                ' + _('extension trình duyệt tKit tinsoftware: trình duyệt nào đã kết nối'));
  WriteLn('  tVideoAuto --browser-install [chrome,edge…] ' + _('kết nối trình duyệt (mặc định mọi trình duyệt có trên máy) – extension gửi link sang tVideoAuto'));
  WriteLn('  tVideoAuto --browser-uninstall [ds]        ' + _('gỡ kết nối trình duyệt'));
  WriteLn('  tVideoAuto --page <queue|history|library|channels|rules|process|schedule|settings>  ' + _('mở cửa sổ ở thẻ đó (đang chạy → hiện cửa sổ đang mở)'));
  WriteLn('  tVideoAuto --watch --mcp-serve             ' + _('máy chủ không giao diện: bật máy chủ MCP 127.0.0.1 dù cài đặt đang tắt'));
  WriteLn('  tVideoAuto --startup on|off|status         ' + _('khởi động cùng máy (chạy ẩn ở khay, tự theo dõi kênh)'));
  WriteLn(_('  Chuỗi xử lý: trim=0:10-1:30 · crop=9:16 · scale=1080 · rotate=90 · flip=h|v · speed=2 · mute · audio=mp3 · split=10 | 3x · join'));
  WriteLn('');
  WriteLn(_('Dữ liệu: ') + DataDir);
  WriteLn(_(RightsNote));
end;

procedure PrintJobs(var LastLine: string);
var
  i: Integer;
  j: TJob;
  s: string;
begin
  JobMgr.Lock;
  try
    for i := 0 to JobMgr.Jobs.Count - 1 do
    begin
      j := JobMgr.Job(i);
      if not j.Active then
        Continue;
      s := Format('#%d %s · %s · %s', [j.Id, j.StateText, Copy(j.Title, 1, 50), HumanBytes(j.Bytes)]);
      if j.Pct >= 0 then
        s := s + Format(' · %.1f%%', [j.Pct]);
      if j.Speed > 0 then
        s := s + ' · ' + HumanBytes(Round(j.Speed)) + '/s';
      if s <> LastLine then
      begin
        WriteLn(s);
        LastLine := s;
      end;
    end;
  finally
    JobMgr.Unlock;
  end;
end;

function WaitJobs: Integer;
var
  last, ev: string;
  i: Integer;
  j: TJob;
  busy, diskFull: Boolean;
  lastPrint: QWord;
begin
  last := '';
  diskFull := False;
  lastPrint := 0;
  repeat
    JobMgr.Tick;
    CheckSynchronize(200);
    for ev in JobMgr.PopEvents do
      WriteLn('» ' + ev);
    if GetTickCount64 - lastPrint > 2000 then
    begin
      PrintJobs(last);
      lastPrint := GetTickCount64;
    end;
    // ổ lưu sắp đầy: không việc nào chạy được nữa → dừng các việc đang chờ rồi thoát (không treo)
    diskFull := JobMgr.DiskLow and (JobMgr.CountState([jsRunning, jsWaiting, jsProcessing, jsUploading]) = 0);
    if diskFull then
      JobMgr.PauseAll;
    busy := not diskFull and (JobMgr.CountState([jsQueued, jsRunning, jsWaiting, jsProcessing, jsUploading]) > 0);
  until not busy;
  for ev in JobMgr.PopEvents do
    WriteLn('» ' + ev);
  Result := 0;
  if diskFull then
    Result := 1;
  JobMgr.Lock;
  try
    for i := 0 to JobMgr.Jobs.Count - 1 do
    begin
      j := JobMgr.Job(i);
      WriteLn(Format('#%d %s: %s', [j.Id, j.StateText, j.Title]));
      for ev in j.Files do
        WriteLn('   → ' + ev);
      if j.Msg <> '' then
        WriteLn('   ' + j.Msg);
      if j.Error <> '' then
        WriteLn('   ' + FriendlyErr(j.Error));
      if j.State = jsFailed then
        Result := 1;
    end;
  finally
    JobMgr.Unlock;
  end;
end;

{ kiểm thử (tests/e2e.sh): TVA_TEST_LIVE="cut@14,stop@28,rule@8" – giả lập người dùng bấm Cắt / Dừng việc live đang ghi, sửa quy tắc (đọc lại rules.json)
  sau N giây kể từ lúc bắt đầu --watch. Mục đã làm được xóa khỏi danh sách. }
procedure TestLiveActs(var Acts: TStringArray; T0: TDateTime);
var
  k, i, id: Integer;
  act: string;
  sec: Integer;
begin
  for k := 0 to High(Acts) do
  begin
    act := Trim(Acts[k]);
    if (act = '') or (Pos('@', act) = 0) then
      Continue;
    sec := StrToIntDef(Copy(act, Pos('@', act) + 1, 9), 0);
    if SecondsBetween(Now, T0) < sec then
      Continue;
    if StartsText('rule', act) then
    begin
      // giả lập người dùng sửa quy tắc trong lúc đang ghi live: đọc lại rules.json
      Store.ReloadRules;
      WriteLn(FormatDateTime('hh:nn:ss', Now) + ' » [test] rule');   {noi18n}
      Acts[k] := '';
      Continue;
    end;
    id := -1;
    JobMgr.Lock;
    try
      for i := JobMgr.Jobs.Count - 1 downto 0 do
        if (JobMgr.Job(i).Kind = jkLive) and (JobMgr.Job(i).State = jsRunning) and not JobMgr.Job(i).StopReq then
        begin
          id := JobMgr.Job(i).Id;
          Break;
        end;
    finally
      JobMgr.Unlock;
    end;
    if id < 0 then
      Continue;
    if StartsText('cut', act) then
      JobMgr.Cut(id)
    else
      JobMgr.Stop(id);
    WriteLn(FormatDateTime('hh:nn:ss', Now) + ' » [test] ' + act + ' #' + IntToStr(id));   {noi18n}
    Acts[k] := '';
  end;
end;

{ ---------- --mcp: cầu nối stdio ↔ máy chủ MCP 127.0.0.1 trong app đang chạy ---------- }

{ gửi một dòng JSON-RPC; Code = mã HTTP (0 = không kết nối được) }
function McpPost(Port: Integer; const Token, Body: string; out Code: Integer): string;
var
  cl: TFPHTTPClient;
begin
  Result := '';
  Code := 0;
  cl := TFPHTTPClient.Create(nil);
  try
    cl.ConnectTimeout := 3000;
    cl.IOTimeout := 120000;
    cl.AddHeader('Authorization', 'Bearer ' + Token);
    cl.AddHeader('Content-Type', 'application/json');
    cl.RequestBody := TStringStream.Create(Body);
    try
      try
        Result := cl.Post('http://127.0.0.1:' + IntToStr(Port) + '/mcp');
        Code := cl.ResponseStatusCode;
      except
        Code := 0;
      end;
    finally
      cl.RequestBody.Free;
      cl.RequestBody := nil;
    end;
  finally
    cl.Free;
  end;
end;

function McpAlive: Boolean;
var
  p, c: Integer;
  t: string;
begin
  Result := McpLocalInfo(p, t);
  if Result then
  begin
    McpPost(p, t, '{"jsonrpc":"2.0","id":0,"method":"ping"}', c);
    Result := c = 200;
  end;
end;

{ mở app ở khay hệ thống (hoặc --watch trên máy không có giao diện) kèm --mcp-serve, chờ máy chủ MCP lên (≤ 25 giây) }
function McpLaunch: Boolean;
var
  pr: TProcess;
  gui, bundle: string;
  i: Integer;
begin
  gui := ExeDir + ExeName('tVideoAuto');
  pr := TProcess.Create(nil);
  try
    pr.Options := [];
    {$IFDEF DARWIN}
    bundle := ExpandFileName(ExeDir + '../..');
    if FileExists(gui) and AnsiEndsText('.app', ExcludeTrailingPathDelimiter(bundle)) then
    begin
      pr.Executable := '/usr/bin/open';
      pr.Parameters.AddStrings(['-g', '-a', ExcludeTrailingPathDelimiter(bundle), '--args', '--tray', '--mcp-serve']);
    end
    else
    {$ELSE}
    bundle := '';
    {$ENDIF}
    {$IFDEF LINUX}
    if FileExists(gui) and ((GetEnvironmentVariable('DISPLAY') <> '') or (GetEnvironmentVariable('WAYLAND_DISPLAY') <> '')) then
    begin
      pr.Executable := 'setsid';
      pr.Parameters.AddStrings(['-f', gui, '--tray', '--mcp-serve']);
    end
    else
    begin
      // máy chủ không giao diện: chính bản dòng lệnh chạy nền --watch
      pr.Executable := 'setsid';
      pr.Parameters.AddStrings(['-f', ParamStr(0), '--watch', '--mcp-serve']);
    end;
    {$ELSE}
    if FileExists(gui) then
    begin
      pr.Executable := gui;
      pr.Parameters.AddStrings(['--tray', '--mcp-serve']);
      {$IFDEF WINDOWS}
      pr.Options := [poNewProcessGroup];
      {$ENDIF}
    end
    else
    begin
      pr.Executable := ParamStr(0);
      pr.Parameters.AddStrings(['--watch', '--mcp-serve']);
      {$IFDEF WINDOWS}
      pr.Options := [poNewProcessGroup, poNoConsole];
      {$ENDIF}
    end;
    {$ENDIF}
    if bundle = '' then;
    try
      pr.Execute;
    except
      Exit(False);
    end;
  finally
    pr.Free;
  end;
  for i := 1 to 50 do
  begin
    Sleep(500);
    if McpAlive then
      Exit(True);
  end;
  Result := False;
end;

function McpIdOf(const Line: string): string;
var
  d: TJSONData;
begin
  Result := '';
  try
    d := JsonParse(Line);
    try
      if (d is TJSONObject) and (TJSONObject(d).Find('id') <> nil) then
        Result := TJSONObject(d).Find('id').AsJSON;
    finally
      d.Free;
    end;
  except
  end;
end;

procedure McpOut(const S: string);
begin
  Write(Output, S + #10);   // JSON-RPC qua stdio: mỗi thông điệp một dòng, chỉ \n
  Flush(Output);
end;

{ tên công cụ của thông điệp tools/call ('' nếu không phải) + id (chuỗi JSON) }
function McpCallTool(const Line: string; out Id: string): string;
var
  d, p: TJSONData;
begin
  Result := '';
  Id := '';
  try
    d := JsonParse(Line);
    try
      if (d is TJSONObject) and (TJSONObject(d).Get('method', '') = 'tools/call') and (TJSONObject(d).Find('id') <> nil) then
      begin
        Id := TJSONObject(d).Find('id').AsJSON;
        p := TJSONObject(d).Find('params');
        if p is TJSONObject then
          Result := TJSONObject(p).Get('name', '');
      end;
    finally
      d.Free;
    end;
  except
  end;
end;

{ --mcp: máy chủ MCP qua stdio (như tNetKit / tFolderAudit). Khởi tạo, danh mục công cụ, công cụ chỉ đọc (Lịch sử, Thư viện,
  kênh, tùy chọn) chạy ngay trong tiến trình này; công cụ cần Hàng đợi chuyển tới app / --watch đang chạy (máy chủ 127.0.0.1),
  chưa chạy thì tự mở app ở khay (một lần). }
function McpStdio: Integer;
var
  ln, rep, id, tool: string;
  port, code: Integer;
  tok: string;
  tried, fwd: Boolean;
begin
  Result := 0;
  tried := False;
  while not EOF(Input) do
  begin
    ReadLn(Input, ln);
    ln := Trim(ln);
    if ln = '' then
      Continue;
    tool := McpCallTool(ln, id);
    Store.Lock;
    try
      fwd := (tool <> '') and McpNeedsApp(tool) and ProActive and Store.Settings.McpOn;
    finally
      Store.Unlock;
    end;
    if fwd then
      fwd := McpToolAllowed(tool);   // chưa được phép: trả lời ngay, không mở app
    if not fwd then
    begin
      rep := McpHandle(ln, 'stdio');
      if rep <> '' then
        McpOut(rep);
      Continue;
    end;
    code := 0;
    rep := '';
    if McpLocalInfo(port, tok) then
      rep := McpPost(port, tok, ln, code);
    if (code = 0) and not tried and (tool <> 'get_status') and (tool <> 'list_queue') and (tool <> 'get_job') then
    begin
      tried := True;
      if McpLaunch and McpLocalInfo(port, tok) then
        rep := McpPost(port, tok, ln, code);
    end;
    if code = 200 then
      McpOut(TrimRight(rep))
    else if code = 0 then
    begin
      if (tool = 'get_status') or (tool = 'list_queue') or (tool = 'get_job') then
      begin
        // app chưa chạy: trả trạng thái của máy này (hàng đợi trống)
        McpStandalone := True;
        McpOut(McpHandle(ln, 'stdio'));
        McpStandalone := False;
      end
      else
        McpOut(McpToolErrorReply(id, _('Không mở được tVideoAuto để chạy việc này – hãy mở tVideoAuto rồi thử lại.')));
    end
    else if code <> 202 then
      McpOut(McpToolErrorReply(id, IfThen(code = 401, _('Mã kết nối cục bộ đã đổi – mở lại trợ lý AI.'),
        Format(_('tVideoAuto trả lỗi HTTP %d.'), [code]))));
  end;
end;

function RunCli: Integer;
var
  lg: TCliLog;
  dfn, derr: string;
  ais: TAiSuggest;
  sthist: THistItems;
  stdays: Integer;
  li: TLiveInfo;
  c: TChannel;
  yq: TYtqState;
  i, a, u: Integer;
  url, err: string;
  hls: THighlights;
  tp: TThumbPick;
  thOpts: TThumbOpts;
  thFiles: TStringArray;
  outJpg: string;
  ss: TStringStream;
  found: TFoundVideos;
  t: TToolInfo;
  upd: TUpdateInfo;
  files: TStringList;
  v: string;
  qd, qv, qc: QWord;
  it: TInboxItem;
  ci: TCleanItems;
  cc: TCleanCfg;
  cfreed: Int64;
  kf: TKitFound;
  hi: THistItem;
  hh: THistItems;
  vs: TValueStats;
  st: TProcSteps;
  t0: TDateTime;
  tacts: TStringArray;
begin
  Result := 0;
  if not IsCliMode then
  begin
    Help;
    Exit;
  end;
  I18nInit(OptVal('--lang', GetEnvironmentVariable('TVA_LANG')));
  Store.Load;
  if ProActive then
    SetRandomLimit(MaxInt);
  // tKit Link: ghi danh (app khác tìm thấy tVA – cả máy chủ chỉ có bản dòng lệnh) + nối tải HTTP, SHA-256, dịch. Không in gì.
  KitLinkInit;
  if HasOpt('--capabilities') then
  begin
    WriteLn(KitCapabilitiesJson('tva', AppVersion, TVA_CAPS));
    Exit(0);
  end;
  if HasOpt('--find-app') then
  begin
    // chẩn đoán: tìm app tinsoftware khác trên máy (tfa · tnk · tva)
    v := OptVal('--find-app', '');
    if KitApp(v) < 0 then
    begin
      WriteLn(_('Lỗi: --find-app cần tfa, tnk hoặc tva'));
      Exit(2);
    end;
    kf := KitFind(v);
    if not kf.Ok then
    begin
      WriteLn(Format(_('Chưa có %s trên máy này. Cài tự động sẽ vào: %s'), [KIT_APPS[KitApp(v)].Name, KitInstallDir(v)]));
      Exit(1);
    end;
    WriteLn(KIT_APPS[KitApp(v)].Name + ': ' + kf.Path + IfThen(kf.Cli <> '', ' · ' + kf.Cli, ''));
    WriteLn('  version=' + kf.Version + ' · caps=' + kf.Caps + ' · source=' + kf.Source);   {noi18n}
    Exit(0);
  end;
  if HasOpt('--mcp') and not HasOpt('--help') then
    Exit(McpStdio);   // stdout chỉ dành cho JSON-RPC – không in gì khác
  if HasOpt('--mcp-remote-url') then
  begin
    // link MCP từ xa của máy này (máy chủ không giao diện: bật mcpRemote rồi chạy --watch); chưa có mã thì tạo
    if McpRemoteUrl = '' then
      McpNewToken;
    WriteLn(McpRemoteUrl);
    if not ProActive then
      WriteLn(McpLockedMsg);
    Exit;
  end;
  if HasOpt('--browser-status') or HasOpt('--browser-install') or HasOpt('--browser-uninstall') then
    Exit(CmdBrowser);
  if HasOpt('--mcp-clients') or HasOpt('--mcp-install') or HasOpt('--mcp-uninstall') then
    Exit(RunMcpClientsCli);
  if HasOpt('--mcp-config') then
  begin
    WriteLn(McpConfigSnippet(McpCliPath));
    WriteLn;
    WriteLn(_('Claude Code – lệnh:') + ' claude mcp add --scope user tvideoauto -- "' + McpCliPath + '" --mcp');
    WriteLn(_('VS Code – .vscode/mcp.json ("servers").'));
    if not ProActive then
      WriteLn(McpLockedMsg);
    Exit;
  end;
  if (OptVal('--out') <> '') and not HasOpt('--process') then
    Store.Settings.OutputDir := OptVal('--out');
  lg := TCliLog.Create;
  try
    if HasOpt('--help') or HasOpt('-h') then
      Help
    else if HasOpt('--version') then
    begin
      t := ToolInfo(True);
      WriteLn(AppName + ' ' + AppVersion);
      WriteLn('yt-dlp: ' + t.YtDlpVer + '  (' + t.YtDlp + ')');
      WriteLn('ffmpeg: ' + t.FFmpegVer + '  (' + t.FFmpeg + ')');
      WriteLn('deno:   ' + t.Deno);
    end
    else if HasOpt('--check-update') then
    begin
      upd := CheckForUpdate;
      if not upd.Ok then
      begin
        WriteLn(_('Lỗi: ') + upd.Err);
        Result := 1;
      end
      else
      begin
        WriteLn('source:  ' + upd.Source);                 {noi18n}
        WriteLn('latest:  ' + upd.Version + IfThen(upd.Newer, '  (> ' + AppVersion + ')', ''));   {noi18n}
        WriteLn('asset:   ' + upd.AssetName + '  ' + upd.AssetUrl);   {noi18n}
        WriteLn('sha256:  ' + upd.Sha256 + '  size: ' + IntToStr(upd.AssetSize));   {noi18n}
      end;
    end
    else if HasOpt('--install-tools') then
    begin
      if not InstallTools(HasOpt('--force'), @lg.Log) then
        Result := 1;
    end
    else if HasOpt('--check-live') then
    begin
      url := OptVal('--check-live');
      if (url <> '') and (url[1] = '@') then
      begin
        c := TChannel.Create;
        try
          c.Platform := DetectPlatform(url);
          c.Handle := url;
          url := c.LiveUrl;
        finally
          c.Free;
        end;
      end;
      li := CheckLiveUrl(url, DetectPlatform(url));
      case li.State of
        lsLive: WriteLn(_('ĐANG LIVE: ') + li.Title);
        lsOffline: WriteLn(_('Không live.'));
      else
        begin
          WriteLn(_('Lỗi: ') + li.Message);
          Result := 2;
        end;
      end;
      if li.State <> lsLive then
        Result := Result + 1;
    end
    else if HasOpt('--yt-quota') then
    begin
      yq := YtqState(True);
      WriteLn(YtqSummary(yq));
      if yq.G.Ok and (yq.G.Detail <> '') then
        WriteLn(yq.G.Detail)
      else if not yq.GConnected then
        WriteLn(_('Chưa kết nối Google Cloud – số trên là tVideoAuto tự đếm (kết nối ở Cài đặt › Tải lên & đăng).'));
      if yq.GConnected and not yq.G.Ok then
        Result := 1;
    end
    else if HasOpt('--channels') then
    begin
      for i := 0 to Store.Channels.Count - 1 do
      begin
        c := Store.Channel(i);
        WriteLn(Format('%s  %-9s  %-30s  %-15s  live:%s  new:%s  %s', [BoolToStr(c.Enabled, '●', '○'),
          _(PlatformNames[c.Platform]), c.DisplayName, c.Group, BoolToStr(c.WatchLive, 'x', '-'),
          BoolToStr(c.WatchNew, 'x', '-'), c.LiveUrl]));
      end;
      WriteLn(Format(_('%d kênh.'), [Store.Channels.Count]));
    end
    else if HasOpt('--add-channel') then
    begin
      url := OptVal('--add-channel');
      if Store.FindDuplicate(DetectPlatform(url), url) <> nil then
      begin
        WriteLn(Format(_('Kênh này đã có trong Kênh theo dõi: %s'), [Store.FindDuplicate(DetectPlatform(url), url).DisplayName]));
        Exit(1);
      end;
      c := TChannel.Create;
      c.Url := url;
      c.Platform := DetectPlatform(url);
      c.Handle := ExtractHandle(c.Platform, url);
      c.Name := OptVal('--name');
      c.Group := OptVal('--group');
      c.WatchNew := HasOpt('--new');
      c.WatchLive := not HasOpt('--no-live');
      Store.Channels.Add(c);
      Store.Save;
      WriteLn(_('Đã thêm: ') + c.DisplayName + ' – ' + c.LiveUrl);
    end
    else if HasOpt('--import') then
    begin
      err := Store.ImportCsv(OptVal('--import'), a, u);
      if err <> '' then
      begin
        WriteLn(err);
        Result := 1;
      end
      else
      begin
        Store.Save;
        WriteLn(Format(_('Thêm %d kênh, cập nhật %d kênh.'), [a, u]));
      end;
    end
    else if HasOpt('--find-videos') then
      Result := FindVideosCli
    else if HasOpt('--scan-html') then
    begin
      // mã nguồn trang người dùng tự lưu → danh sách video (--download: đưa hết vào hàng đợi và tải)
      if not FileExists(OptVal('--scan-html')) then
      begin
        WriteLn(_('Không thấy file: ') + OptVal('--scan-html'));
        Exit(2);
      end;
      ss := TStringStream.Create('');
      try
        ss.LoadFromFile(OptVal('--scan-html'));
        found := FindVideos(ss.DataString, OptVal('--page-url'));
      finally
        ss.Free;
      end;
      WriteLn(Format(_('Tìm thấy %d video.'), [Length(found)]));
      for i := 0 to High(found) do
        WriteLn(Format('%d. %s%s · %s · %s', [i + 1, IfThen(found[i].Story, '[story] ', ''),
          IfThen(found[i].Title <> '', found[i].Title, IfThen(found[i].Id <> '', 'id ' + found[i].Id, '?')),
          IfThen(found[i].DurSec > 0, HumanDuration(found[i].DurSec), '–'), FoundUrl(found[i], HasOpt('--best'))]));
      if HasOpt('--download') and (Length(found) > 0) then
      begin
        if not ToolsReady then
          InstallTools(False, @lg.Log);
        for i := 0 to High(found) do
          JobMgr.AddUrl(FoundUrl(found[i], HasOpt('--best')), jkVideo,
            QualityFromKey(OptVal('--quality', QualityKeys[Store.Settings.DefQuality])), OptVal('--rule'), nil, OptVal('--profile'));
        Result := WaitJobs;
      end;
    end
    else if HasOpt('--export') then
    begin
      Store.ExportCsv(OptVal('--export'));
      WriteLn(_('Đã xuất: ') + OptVal('--export'));
    end
    else if HasOpt('--download') or HasOpt('--all') then
    begin
      if (OptVal('--profile') <> '') and (Store.ProfileByName(OptVal('--profile')) = nil) then
      begin
        WriteLn(_('Không có hồ sơ: ') + OptVal('--profile') + ' (--profiles)');
        Exit(2);
      end;
      if not ToolsReady then
        InstallTools(False, @lg.Log);
      if HasOpt('--all') then
        JobMgr.AddUrl(OptVal('--all'), jkPlaylist, QualityFromKey(OptVal('--quality', QualityKeys[Store.Settings.DefQuality])),
          OptVal('--rule'), nil, OptVal('--profile'))
      else
        JobMgr.AddUrl(OptVal('--download'), jkVideo, QualityFromKey(OptVal('--quality', QualityKeys[Store.Settings.DefQuality])),
          OptVal('--rule'), nil, OptVal('--profile'));
      Result := WaitJobs;
    end
    else if HasOpt('--startup') then
    begin
      // --startup on|off|status: khởi động bản giao diện cùng máy (chạy ẩn ở khay, tự theo dõi kênh)
      url := LowerCase(OptVal('--startup', 'status'));
      if (url = 'on') or (url = 'off') then
      begin
        if not SetStartup(url = 'on', err) then
        begin
          WriteLn(err);
          Exit(1);
        end;
        Store.Settings.AutoStart := url = 'on';
        if Store.Settings.AutoStart then
          Store.Settings.MonitorOn := True;
        Store.Save;
      end;
      if StartupEnabled then
        WriteLn(_('Khởi động cùng máy: BẬT') + ' (' + StartupWhere + ')')
      else
        WriteLn(_('Khởi động cùng máy: TẮT'));
      if Store.Settings.MonitorWindow <> '' then
        WriteLn(_('Lịch theo dõi kênh: ') + Store.Settings.MonitorWindow);
    end
    else if HasOpt('--profiles') then
    begin
      for i := 0 to Store.Profiles.Count - 1 do
        WriteLn(Format('%-10s %-50s %s', [Store.Profile(i).Key, _(Store.Profile(i).Name),
          QualityKeys[Store.Profile(i).Opts.Quality]]));
    end
    else if HasOpt('--presets') then
    begin
      for i := 0 to Store.Presets.Count - 1 do
        WriteLn(Format('%-40s  %s', [Store.Presets.Names[i], Store.Presets.ValueFromIndex[i]]));
    end
    else if HasOpt('--stats') then
    begin
      // --stats [--days N] [--csv <file>]: thống kê chung mọi nền tảng từ Lịch sử; --csv xuất mỗi video một dòng
      sthist := HistLoad(100000);
      stdays := StrToIntDef(OptVal('--days', '30'), 30);
      Write(StatsText(StatsBuild(sthist, stdays, Now)));
      Result := 0;
      if OptVal('--csv', '') <> '' then
        if StatsCsv(sthist, stdays, Now, OptVal('--csv', ''), derr) < 0 then
        begin
          WriteLn(derr);
          Result := 1;
        end
        else
          WriteLn(Format(_('Đã xuất CSV: %s'), [OptVal('--csv', '')]));
    end
    else if HasOpt('--ai-suggest') then
    begin
      // --ai-suggest <file> [--title <tiêu đề>] [--target <nơi đăng>]: gợi ý tiêu đề / mô tả / hashtag (phụ đề .srt cạnh video nếu có)
      dfn := OptVal('--ai-suggest', '');
      if not AiSuggest(OptVal('--title', ChangeFileExt(ExtractFileName(dfn), '')), '', OptVal('--target', 'YouTube'),
        SrtPlainText(SidecarSrt(dfn)), IfThen(CurLang = 'en', 'en', 'vi'), ais, derr) then
      begin
        WriteLn(derr);
        Result := 1;
      end
      else
      begin
        for u := 0 to High(ais.Titles) do
          WriteLn(Format('%d. %s', [u + 1, ais.Titles[u]]));   {noi18n}
        WriteLn('');
        WriteLn(ais.Description);
        WriteLn('');
        WriteLn(string.Join(' ', ais.Hashtags));
        Result := 0;
      end;
    end
    else if HasOpt('--yt-views') then
    begin
      // đo các video tới mốc rồi in hiệu quả từng giá trị biến ngẫu nhiên (lượt xem 24 giờ trung bình)
      a := YtViewsCheckAll(Now, @lg.Log);
      WriteLn(Format(_('Đã ghi lượt xem cho %d video.'), [a]));
      hh := HistLoad(5000);
      for i := 0 to High(Store.Settings.RandomVars) do
      begin
        vs := RandomValueStats(Store.Settings.RandomVars[i], hh);
        WriteLn(Format('{random%d}', [i + 1]));   {noi18n}
        for u := 0 to High(vs) do
          WriteLn(Format('  %-30s %8s  (%d video)%s', [vs[u].Value, IfThen(vs[u].Count > 0, ViewsText(Round(vs[u].Avg)), '–'),   {noi18n}
            vs[u].Count, IfThen(IsPoorValue(vs[u], vs), '  ' + _('kém'), '')]));
      end;
    end
    else if HasOpt('--diag') then
    begin
      // --diag [file.zip] [--no-links]: file chẩn đoán gửi hỗ trợ (không chứa token / cookie / mật khẩu)
      dfn := OptVal('--diag', '');
      if (dfn = '') or (Pos('--', dfn) = 1) then
        dfn := DiagFileName;
      if MakeDiagZip(ExpandFileName(dfn), not HasOpt('--no-links'), derr) then
      begin
        WriteLn(ExpandFileName(dfn));
        Result := 0;
      end
      else
      begin
        WriteLn(StdErr, derr);
        Result := 1;
      end;
    end
    else if HasOpt('--cleanup') then
    begin
      // --cleanup [--dry-run]: Tự dọn ổ đĩa theo Cài đặt (video đã đăng xong, trong thư mục lưu)
      Store.Lock;
      try
        cc := CleanCfgOf(Store.Settings);
      finally
        Store.Unlock;
      end;
      if cc.Mode = CLEAN_OFF then
      begin
        WriteLn(_('Tự dọn ổ đĩa đang tắt (Cài đặt › Tải xuống › Lưu trữ).'));
        Exit(0);
      end;
      ci := CleanPlan(cc, HistLoad(5000), Now);
      for i := 0 to High(ci) do
        WriteLn(Format('%s  %s  %s%s', [FormatDateTime('yyyy-mm-dd', ci[i].Posted), HumanBytes(ci[i].Size), ci[i].FileName,
          IfThen(ci[i].LowSpace, '  (' + _('ổ sắp đầy') + ')', '')]));
      WriteLn(Format(_('%d video · %s'), [Length(ci), CleanModeName(cc.Mode)]));
      if HasOpt('--dry-run') or (Length(ci) = 0) then
        Exit(0);
      i := CleanRun(cc, ci, cfreed, err, @lg.Log);
      WriteLn(Format(_('Đã dọn %d video (%s).'), [i, HumanBytes(cfreed)]));
      if err <> '' then
      begin
        WriteLn(err);
        Exit(1);
      end;
      Exit(0);
    end
    else if HasOpt('--preflight') then
    begin
      // --preflight <file> [--loudness]: Kiểm tra trước khi đăng – luật từng nơi đăng (+ đo âm lượng)
      Result := CliPreflight(ExpandFileName(OptVal('--preflight')), HasOpt('--loudness'));
      Exit;
    end
    else if HasOpt('--thumb') then
    begin
      // --thumb <file> [--text "chữ"] [--out ảnh.jpg]: Ảnh bìa tự động (khung hình đẹp nhất, 1280×720)
      url := ExpandFileName(OptVal('--thumb'));
      outJpg := OptVal('--out');
      if outJpg = '' then
        outJpg := ChangeFileExt(url, '.thumb.jpg');
      // --theme 0..5 · --layout 0..3 · --shape auto|16x9|9x16|1x1 · --badge "LIVE" · --variants N (nhiều phương án vào thư mục --out)
      thOpts := ThumbOptsDefault;
      thOpts.Theme := StrToIntDef(OptVal('--theme'), 0);
      thOpts.Layout := StrToIntDef(OptVal('--layout'), -1);
      thOpts.Badge := OptVal('--badge');
      case LowerCase(OptVal('--shape')) of
        '16x9', '16:9', 'wide': thOpts.Shape := THUMB_SHAPE_WIDE;
        '9x16', '9:16', 'tall': thOpts.Shape := THUMB_SHAPE_TALL;
        '1x1', '1:1', 'square': thOpts.Shape := THUMB_SHAPE_SQUARE;
      end;
      if HasOpt('--variants') then
      begin
        if OptVal('--out') = '' then
          outJpg := ChangeFileExt(url, '') + '.thumbs';
        if not ThumbVariants(url, OptVal('--text'), thOpts, outJpg, StrToIntDef(OptVal('--variants'), 6), thFiles, err) then
        begin
          WriteLn(err);
          Exit(1);
        end;
        for err in thFiles do
          WriteLn(err);
        Exit(0);
      end;
      if not ThumbBestTime(url, tp, err) or not ThumbRenderEx(url, tp.At, OptVal('--text'), thOpts, outJpg, err) then
      begin
        WriteLn(err);
        Exit(1);
      end;
      WriteLn(Format('%s  %s %s%s', [outJpg, _('khung hình lúc'), HlTime(tp.At), IfThen(tp.Moment, ' · ' + _('khoảnh khắc sôi động'), '')]));
      Exit(0);
    end
    else if HasOpt('--highlights') then
    begin
      // --highlights <file> [--count 3] [--sec 45]: gợi ý đoạn nổi bật (không cắt) – cắt: --process "highlights=3x45;…"
      url := ExpandFileName(OptVal('--highlights'));
      if not FindHighlights(url, StrToIntDef(OptVal('--count'), 3), StrToIntDef(OptVal('--sec'), 45), hls, err) then
      begin
        WriteLn(err);
        Exit(1);
      end;
      for i := 0 to High(hls) do
        WriteLn(Format('%d. %s – %s  %s %d/100 · %s', [i + 1, HlTime(hls[i].Start), HlTime(hls[i].Start + hls[i].Len),
          _('điểm'), hls[i].Score, HlReason(hls[i])]));
      Exit(0);
    end
    else if HasOpt('--upload') then
    begin
      // --upload <file> --rule <tên>: đăng file có sẵn (giống Lịch sử › Tải lên / đăng)
      url := ExpandFileName(OptVal('--upload'));
      if (OptVal('--upload') = '') or not FileExists(url) then
      begin
        WriteLn(_('Không thấy file trên máy.'));
        Exit(1);
      end;
      // tên quy tắc phải đúng (trước đây tên sai vẫn chạy theo quy tắc đầu tiên – có thể đăng nhầm nơi)
      if OptVal('--rule') = '' then
      begin
        WriteLn(_('Chưa chọn quy tắc (--rule <tên>).'));
        Exit(1);
      end;
      if Store.FindRule(OptVal('--rule')) = nil then
      begin
        WriteLn(Format(_('Không có quy tắc "%s".'), [OptVal('--rule')]));
        Exit(1);
      end;
      hi := Default(THistItem);
      hi.Kind := 'video';
      hi.FilePath := url;
      hi.Title := IfThen(OptVal('--title') <> '', OptVal('--title'), ChangeFileExt(ExtractFileName(url), ''));
      hi.Size := FileSizeOf(url);
      JobMgr.AddUpload(hi, Store.FindRule(OptVal('--rule')).Name, False, '', HasOpt('--allow-dup'));
      Result := WaitJobs;
    end
    else if HasOpt('--process') then
    begin
      // --process <chuỗi | tên bộ xử lý> <file…>: lấy các tham số sau đó tới khi gặp tùy chọn --…
      files := TStringList.Create;
      try
        url := '';
        for i := 1 to ArgCount do
          if SameText(Arg(i), '--process') then
          begin
            url := Arg(i + 1);
            a := i + 2;
            while (a <= ArgCount) and (Copy(Arg(a), 1, 2) <> '--') do
            begin
              files.Add(ExpandFileName(Arg(a)));
              Inc(a);
            end;
            Break;
          end;
        for i := 0 to Store.Presets.Count - 1 do
          if SameText(Store.Presets.Names[i], url) then
            url := Store.Presets.ValueFromIndex[i];
        if not ParseSpec(url, st, err) then
        begin
          WriteLn(err);
          Exit(1);
        end;
        if files.Count = 0 then
        begin
          WriteLn(_('Chưa chọn file cần xử lý.'));
          Exit(1);
        end;
        WriteLn(SpecSummary(url));
        if HasOpt('--dry-run') then
        begin
          for a := 0 to files.Count - 1 do
            PrintPlan(files[a], st);
          Exit(0);
        end;
        if OptVal('--out') <> '' then
          JobMgr.AddProcess(files, url, ExpandFileName(OptVal('--out')))
        else
          JobMgr.AddProcess(files, url, '');
        Result := WaitJobs;
      finally
        files.Free;
      end;
    end
    else if HasOpt('--watch') then
    begin
      if not ToolsReady then
        InstallTools(False, @lg.Log);
      WriteLn(Format(_('Theo dõi %d kênh – nhấn Ctrl+C để dừng. Lưu vào: %s'),
        [Store.Channels.Count, Store.Settings.OutputDir]));
      if not AcquireInstanceLock then
      begin
        WriteLn(_('tVideoAuto đang chạy với cùng thư mục dữ liệu – không chạy thêm phiên theo dõi.'));
        Exit(3);
      end;
      JobMgr.RecoverOrphans;
      StartMonitor;
      ChanMonitor.Enabled := True;
      StartTelegram;   // bật trong settings.json (telegramOn) – nhận link từ điện thoại
      if HasOpt('--mcp-serve') then
        ForceMcpLocal;
      StartMcp;        // Trợ lý AI (MCP): máy chủ 127.0.0.1 + MCP từ xa (theo cài đặt)
      url := '';
      t0 := Now;
      tacts := EnvUtf8('TVA_TEST_LIVE').Split([',']);
      qd := 0;
      qv := 0;
      qc := GetTickCount64 + 120000;   // Tự dọn ổ đĩa: 2 phút sau khi chạy, rồi mỗi 6 giờ
      repeat
        CheckSynchronize(500);
        TestLiveActs(tacts, t0);
        // video chờ tự tải lên lại (hết hạn mức YouTube) – kiểm tra lúc mở rồi mỗi 5 phút
        // + tới giờ Lịch đăng: mỗi phút; lượt xem 24 giờ / 7 ngày sau khi đăng: mỗi 5 phút
        if GetTickCount64 >= qd then
        begin
          JobMgr.QueueDueUploads;
          HotScan;   // Thư mục nóng (Cài đặt › Tải lên & đăng)
          // việc lâu (gọi mạng, chép lên nơi lưu trữ, xoay Lịch sử) chạy ở luồng nền như bản giao diện –
          // vòng lặp vẫn xếp lịch đăng / in sự kiện đúng giờ
          if Store.Settings.TrackViews and (GetTickCount64 >= qv) then
          begin
            YtViewsCheckAsync;
            qv := GetTickCount64 + 300000;
          end;
          if ((GetTickCount64 >= qc) or JobMgr.CleanReq) and not CleanBusy then
          begin
            JobMgr.CleanReq := False;
            Store.Lock;
            try
              cc := CleanCfgOf(Store.Settings);
            finally
              Store.Unlock;
            end;
            if cc.Mode <> CLEAN_OFF then
              TCleanThread.Create(cc, nil, @JobMgr.Event);   // kết quả → sự kiện (in ở PopEvents)
            qc := GetTickCount64 + 6 * 3600000;
            HistRotateAsync;   // Lịch sử lớn → chuyển bản ghi cũ sang file lưu trữ (cùng nhịp 6 giờ)
          end;
          qd := GetTickCount64 + 60000;
        end;
        // link gửi từ extension trình duyệt (hộp thư inbox) – mỗi lượt ~0,5 giây; trạng thái cho popup extension
        for it in InboxTake(True) do
          if InboxAddJob(it, Ord(Store.Settings.DefQuality), '') then
            WriteLn(FormatDateTime('hh:nn:ss', Now) + ' » ' + _('Nhận link từ trình duyệt: ') + it.Url);
        QueueStatusSave;
        for err in JobMgr.PopEvents do
          WriteLn(FormatDateTime('hh:nn:ss', Now) + ' » ' + err);
        PrintJobs(url);
        Flush(Output);
      until False;
    end;
  finally
    lg.Free;
  end;
end;

end.
