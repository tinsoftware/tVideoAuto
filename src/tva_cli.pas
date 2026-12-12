{ tVideoAuto – chế độ dòng lệnh (không mở cửa sổ). Dùng cho máy chủ, Task Scheduler / launchd, hoặc thử nhanh. }
unit tva_cli;

{$mode objfpc}{$H+}

interface

function IsCliMode: Boolean;
function RunCli: Integer;

implementation

uses
  Classes, SysUtils, StrUtils, DateUtils, tva_brand, tva_sys, tva_model, tva_ytdlp, tva_jobs, tva_monitor, tva_proc, tva_startup, tva_i18n, tva_telegram, tva_pagesrc, tva_update, tva_license, tva_library;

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

function OptVal(const Name: string; const Def: string = ''): string;
var
  i: Integer;
begin
  for i := 1 to ArgCount - 1 do
    if SameText(Arg(i), Name) then
      Exit(Arg(i + 1));
  Result := Def;
end;

function IsCliMode: Boolean;
begin
  Result := HasOpt('--download') or HasOpt('--watch') or HasOpt('--check-live') or HasOpt('--channels') or
    HasOpt('--install-tools') or HasOpt('--version') or HasOpt('--help') or HasOpt('-h') or HasOpt('--add-channel') or
    HasOpt('--import') or HasOpt('--export') or HasOpt('--all') or HasOpt('--process') or HasOpt('--presets') or HasOpt('--startup') or
    HasOpt('--profiles') or HasOpt('--scan-html') or HasOpt('--check-update') or HasOpt('--find-videos');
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
  WriteLn('  tVideoAuto --profiles                      ' + _('liệt kê hồ sơ tải'));
  WriteLn(_('  tVideoAuto --all <URL kênh / playlist>     ') + _('tải toàn bộ (bỏ qua video đã tải)'));
  WriteLn(_('  tVideoAuto --check-live <URL | @kênh>      ') + _('kiểm tra kênh có đang live không'));
  WriteLn('  tVideoAuto --watch                         ' + _('theo dõi kênh & tự ghi live, chạy tới khi Ctrl+C'));
  WriteLn('  tVideoAuto --channels                      ' + _('liệt kê kênh theo dõi'));
  WriteLn(_('  tVideoAuto --add-channel <URL | @kênh> [--name <tên>] [--group <nhóm>] [--new] [--no-live]'));
  WriteLn('  tVideoAuto --import <file.csv> | --export <file.csv>   ' + _('nhập / xuất danh sách kênh theo dõi (CSV)'));
  WriteLn('  tVideoAuto --install-tools [--force]       ' + _('tải yt-dlp, ffmpeg, deno'));
  WriteLn('  tVideoAuto --check-update                 ' + _('kiểm tra bản mới (không tải)'));
  WriteLn(_('  tVideoAuto --process <chuỗi xử lý | tên mẫu xử lý> <file> [file…] [--out <thư mục>]'));
  WriteLn(_('      --dry-run: chỉ xem trước kết quả (kích thước, đoạn giữ lại, từng phần) – không xử lý'));
  WriteLn('  tVideoAuto --presets                       ' + _('liệt kê mẫu xử lý video đã lưu'));
  WriteLn(_('  tVideoAuto --scan-html <file.html> [--page-url <link trang>] [--best] [--download]'));
  WriteLn('      ' + _('tìm video trong mã nguồn trang đã lưu (Facebook bình luận, story…); --best: tải qua mã video (cần cookie)'));
  WriteLn(_('  tVideoAuto --find-videos [<thư mục>] [--csv <file.csv>]'));
  WriteLn('      ' + _('Thư viện: liệt kê file video trên máy (mặc định thư mục lưu, Video, Tải về, Màn hình nền) – chỉ đọc tên, dung lượng, ngày'));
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

{ kiểm thử (tests/e2e.sh): TVA_TEST_LIVE="cut@14,stop@28" – giả lập người dùng bấm Cắt / Dừng việc live đang ghi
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

function RunCli: Integer;
var
  lg: TCliLog;
  li: TLiveInfo;
  c: TChannel;
  i, a, u: Integer;
  url, err: string;
  ss: TStringStream;
  found: TFoundVideos;
  t: TToolInfo;
  upd: TUpdateInfo;
  files: TStringList;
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
      url := '';
      t0 := Now;
      tacts := EnvUtf8('TVA_TEST_LIVE').Split([',']);
      repeat
        CheckSynchronize(500);
        TestLiveActs(tacts, t0);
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
