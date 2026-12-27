{ tVideoAuto – file chẩn đoán (.zip) để gửi hỗ trợ: phiên bản app / hệ điều hành, dung lượng ổ dữ liệu & ổ lưu, công cụ (yt-dlp, ffmpeg),
  tóm tắt cài đặt / kênh / Hàng đợi, lỗi gần đây (+ nhật ký yt-dlp), sự kiện gần đây, settings.json đã bỏ mã bí mật.
  Không bao giờ chứa token, mật khẩu, cookie, mã Google / Telegram; tên người dùng máy trong đường dẫn → <user>;
  KeepLinks = False → bỏ cả link & tiêu đề video. Không phụ thuộc LCL (dùng được ở CLI). }
unit tva_diag;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

{ ghi file zip FN; False + Err nếu không ghi được }
function MakeDiagZip(const FN: string; KeepLinks: Boolean; out Err: string): Boolean;
{ tên file gợi ý: tVideoAuto-chan-doan-2026-12-23.zip }
function DiagFileName: string;

implementation

uses
  StrUtils, Math, fpjson, jsonparser, zipper, RegExpr,
  tva_brand, tva_sys, tva_model, tva_jobs, tva_ytdlp, tva_history, tva_polite;

const
  SECRET_KEYS: array[0..12] of string = ('token', 'secret', 'pass', 'cookie', 'key', 'client', 'chat', 'bot', 'mail',
    'auth', 'refresh', 'proxy', 'pair');   // pair = mã ghép bot Telegram

function DiagFileName: string;
begin
  Result := 'tVideoAuto-chan-doan-' + FormatDateTime('yyyy-mm-dd', Now) + '.zip';
end;

{ bỏ giá trị các khoá bí mật (đệ quy) }
procedure Scrub(D: TJSONData);
var
  i: Integer;
  k, l: string;
  o: TJSONObject;
  bad: Boolean;
begin
  if D is TJSONObject then
  begin
    o := TJSONObject(D);
    for i := 0 to o.Count - 1 do
    begin
      k := LowerCase(o.Names[i]);
      bad := False;
      for l in SECRET_KEYS do
        if Pos(l, k) > 0 then
          bad := True;
      if bad and (o.Items[i].JSONType in [jtString, jtNumber]) then
      begin
        if o.Items[i].AsString <> '' then
          o.Items[i].AsString := '***';
      end
      else
        Scrub(o.Items[i]);
    end;
  end
  else if D is TJSONArray then
    for i := 0 to TJSONArray(D).Count - 1 do
      Scrub(TJSONArray(D).Items[i]);
end;

function Drive(const Dir: string): string;
var
  fr, tot: Int64;
begin
  fr := DiskFreeOf(Dir, tot);
  if fr < 0 then
    Result := Dir + '  (không đọc được dung lượng)'   {noi18n}
  else
    Result := Format('%s  · trống %s / %s (%d%% đã dùng)', [Dir, HumanBytes(fr), HumanBytes(tot),   {noi18n}
      Round(100 - 100 * fr / Max(1, tot))]);
end;

const
  STATE_NAMES: array[TJobState] of string = ('queued', 'running', 'waiting', 'processing', 'uploading', 'done', 'failed', 'stopped', 'skipped');
  KIND_NAMES: array[TJobKind] of string = ('video', 'playlist', 'live', 'process', 'upload');

function BuildInfo(KeepLinks: Boolean): string;
var
  sl: TStringList;
  ti: TToolInfo;
  st: TSettings;
  i, nLive, nNew, nHours, nOn: Integer;
  c: TChannel;
  plat: array[TPlatform] of Integer;
  p: TPlatform;
  cnt: array[TJobState] of Integer;
  js: TJobState;
  j: TJob;
  h: THistItems;
  blk: TDateTime;
  k: Integer;

  procedure L(const S: string);
  begin
    sl.Add(S);
  end;

begin
  sl := TStringList.Create;
  try
    L('tVideoAuto ' + AppVersion + ' · ' + OSName + ' · ' + {$I %FPCTARGETCPU%} + ' · ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now));   {noi18n}
    L('Portable: ' + BoolToStr(IsPortable, True));   {noi18n}
    L('');
    L('== Ổ đĩa ==');   {noi18n}
    L('Dữ liệu: ' + Drive(DataDir));   {noi18n}
    Store.Lock;
    try
      st := Store.Settings;
      L('Ổ lưu:   ' + Drive(st.OutputDir));   {noi18n}
      L(Format('Giữ trống tối thiểu: %d MB · Tự dọn: chế độ %d, %d ngày, %d GB', [st.MinFreeMB, st.CleanMode, st.CleanDays, st.CleanFreeGB]));   {noi18n}
      L('');
      L('== Cài đặt chính ==');   {noi18n}
      L(Format('Ngôn ngữ %s · tải cùng lúc %d · tối đa / nền tảng %d · live cùng lúc %d', [st.Lang, st.MaxParallel, st.MaxPerSite, st.MaxLive]));   {noi18n}
      L(Format('Mức thận trọng %d · giãn cách %d giây · kiểm tra live tối đa %d / phút · chờ trước khi ghi live "%s" · tự thử lại %d lần',   {noi18n}
        [st.Caution, st.RequestGap, st.LiveBudget, st.LiveDelay, st.RetryMax]));
      L(Format('Luồng live TikTok %d · cookies trình duyệt "%s" · file cookies: %s · proxy: %s', [st.TikCodec, st.CookiesBrowser,   {noi18n}
        IfThen(st.CookiesFile <> '', 'có', 'không'), IfThen(st.Proxy <> '', 'có', 'không')]));   {noi18n}
      L(Format('Theo dõi kênh khi mở app %s · lịch theo dõi "%s" · lịch tải video mới "%s"', [BoolToStr(st.MonitorOn, True),   {noi18n}
        st.MonitorWindow, st.NewWindow]));
      L('');
      L('== Kênh theo dõi ==');   {noi18n}
      for p := Low(TPlatform) to High(TPlatform) do
        plat[p] := 0;
      nLive := 0;
      nNew := 0;
      nHours := 0;
      nOn := 0;
      for i := 0 to Store.Channels.Count - 1 do
      begin
        c := Store.Channel(i);
        Inc(plat[c.Platform]);
        if c.Enabled then
          Inc(nOn);
        if c.WatchLive then
          Inc(nLive);
        if c.WatchNew then
          Inc(nNew);
        if Trim(c.Hours) <> '' then
          Inc(nHours);
      end;
      L(Format('%d kênh (%d bật) · theo dõi live %d · video mới %d · có khung giờ riêng %d', [Store.Channels.Count, nOn, nLive, nNew, nHours]));   {noi18n}
      for p := Low(TPlatform) to High(TPlatform) do
        if plat[p] > 0 then
          L(Format('  %s: %d', [PlatformKeys[p], plat[p]]));
      for p := Low(TPlatform) to High(TPlatform) do
        if (plat[p] > 0) and PoliteBlocked(PlatformKeys[p], blk) then
          L(Format('  %s đang tạm nghỉ (giới hạn tần suất) tới %s', [PlatformKeys[p], FormatDateTime('hh:nn:ss', blk)]));   {noi18n}
      L(Format('Quy tắc: %d · hồ sơ tải: %d', [Store.Rules.Count, Store.Profiles.Count]));   {noi18n}
    finally
      Store.Unlock;
    end;
    L('');
    L('== Công cụ ==');   {noi18n}
    ti := ToolInfo(True);
    L('yt-dlp: ' + IfThen(ti.YtDlp <> '', ti.YtDlpVer + '  ' + ti.YtDlp, 'chưa có'));   {noi18n}
    L('ffmpeg: ' + IfThen(ti.FFmpeg <> '', ti.FFmpegVer + '  ' + ti.FFmpeg, 'chưa có'));   {noi18n}
    L('deno:   ' + IfThen(ti.Deno <> '', ti.Deno, 'chưa có'));   {noi18n}
    L('');
    L('== Hàng đợi ==');   {noi18n}
    for js := Low(TJobState) to High(TJobState) do
      cnt[js] := 0;
    JobMgr.Lock;
    try
      for i := 0 to JobMgr.Jobs.Count - 1 do
        Inc(cnt[JobMgr.Job(i).State]);
      for js := Low(TJobState) to High(TJobState) do
        if cnt[js] > 0 then
          L(Format('  %s: %d', [STATE_NAMES[js], cnt[js]]));
      k := 0;
      for i := JobMgr.Jobs.Count - 1 downto 0 do
      begin
        j := JobMgr.Job(i);
        if (j.State <> jsFailed) or (k >= 15) then
          Continue;
        Inc(k);
        L('');
        L(Format('-- Lỗi #%d · %s · %s · thêm %s · thử lại tự động %d lần', [j.Id, KIND_NAMES[j.Kind], PlatformKeys[j.Platform],   {noi18n}
          FormatDateTime('dd/mm hh:nn', j.Added), j.AutoTries]));
        if KeepLinks then
          L('   ' + j.Title + '  ' + j.Url);
        L('   ' + j.Error);
        if j.Log.Count > 0 then
          L('   ' + StringReplace(TrimRight(RightStr(j.Log.Text, 4000)), LineEnding, LineEnding + '   ', [rfReplaceAll]));
      end;
    finally
      JobMgr.Unlock;
    end;
    L('');
    L('== Lịch sử: lỗi gần đây ==');   {noi18n}
    h := HistLoad(500);
    k := 0;
    for i := 0 to High(h) do
      if (h[i].Error <> '') and (k < 30) then
      begin
        Inc(k);
        L(h[i].Time + '  ' + h[i].Platform + '  ' + IfThen(KeepLinks, h[i].Title + '  ', '') + h[i].Error);
      end;
    L('');
    L('== Sự kiện gần đây ==');   {noi18n}
    sl.Add(JobMgr.RecentEvents);
    Result := sl.Text;
  finally
    sl.Free;
  end;
end;

function SettingsText: string;
var
  d: TJSONData;
begin
  Result := '';
  if not FileExists(DataDir + 'settings.json') then
    Exit;
  try
    with TStringList.Create do
    try
      LoadFromFile(DataDir + 'settings.json');
      d := JsonParse(Text);
    finally
      Free;
    end;
    try
      Scrub(d);
      Result := d.FormatJSON([], 2);
    finally
      d.Free;
    end;
  except
    Result := '(settings.json không đọc được)';   {noi18n}
  end;
end;

{ ẩn tên người dùng máy trong đường dẫn; KeepLinks = False → thay mọi link bằng <link> }
function Clean(const S: string; KeepLinks: Boolean): string;
var
  home, user: string;
  re: TRegExpr;
begin
  Result := S;
  home := ExcludeTrailingPathDelimiter(GetUserDir);
  user := ExtractFileName(home);
  if Length(user) >= 2 then
  begin
    Result := StringReplace(Result, home, ExtractFilePath(home) + '<user>', [rfReplaceAll, rfIgnoreCase]);
    Result := StringReplace(Result, PathDelim + user + PathDelim, PathDelim + '<user>' + PathDelim, [rfReplaceAll, rfIgnoreCase]);
  end;
  if not KeepLinks then
  begin
    re := TRegExpr.Create('https?://[^\s"''<>]+');
    try
      Result := re.Replace(Result, '<link>', False);
    finally
      re.Free;
    end;
  end;
end;

function MakeDiagZip(const FN: string; KeepLinks: Boolean; out Err: string): Boolean;
var
  z: TZipper;
  parts: array[0..1] of TStringStream;
  i: Integer;
begin
  Result := False;
  Err := '';
  parts[0] := TStringStream.Create(Clean(BuildInfo(KeepLinks), KeepLinks));
  parts[1] := TStringStream.Create(Clean(SettingsText, KeepLinks));
  z := TZipper.Create;
  try
    try
      z.FileName := FN;
      z.Entries.AddFileEntry(parts[0], 'chan-doan.txt');
      z.Entries.AddFileEntry(parts[1], 'settings.json');
      z.ZipAllFiles;
      Result := FileExists(FN);
      if not Result then
        Err := '?';
    except
      on E: Exception do
        Err := E.Message;
    end;
  finally
    z.Free;
    for i := 0 to High(parts) do
      parts[i].Free;
  end;
end;

end.
