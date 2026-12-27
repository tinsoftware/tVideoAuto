{ tVideoAuto – máy chủ MCP (Model Context Protocol) cho trợ lý AI (Claude Desktop / Claude Code, VS Code, Cursor…). PRO.
  Theo quy ước chung hệ sinh thái tinsoftware (tNetKit, tFolderAudit): một bộ xử lý JSON-RPC 2.0 cho các đường truyền
    • stdio: tVideoAuto-cli --mcp (mỗi dòng một thông điệp JSON, stdout CHỈ JSON). Công cụ cần Hàng đợi được chuyển tới
      app / --watch đang chạy qua máy chủ 127.0.0.1 (tva_mcpserver – tự mở app nếu chưa chạy);
    • HTTP:  POST /mcp của máy chủ 127.0.0.1 trong app (Bearer token trong mcp-local.json);
    • từ xa: tvideoauto.tinsoftware.net/mcp (Bearer token) chuyển về máy nhà (tva_mcpserver, luồng hỏi vòng).
  Công cụ chỉ đọc luôn có; thao tác (tải, xử lý, thử lại, dừng, theo dõi kênh) khi Settings.McpWrite; tải lên / đăng khi
  Settings.McpUpload. Thao tác dừng / đổi cấu hình / đăng ra ngoài luôn 2 bước: lần 1 trả kế hoạch + confirm_code, lần 2 kèm mã.
  Không bao giờ trả cookie, token, mật khẩu. Nhật ký mcp-log.csv. Mô tả công cụ tiếng Anh (cho mô hình AI).
  Không phụ thuộc LCL; gọi được từ luồng nền (khóa Store → JobMgr như bot Telegram). }
unit tva_mcp;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

const
  MCP_PROTOCOL = '2025-06-18';

var
  { tVideoAuto-cli --mcp khi app chưa chạy: công cụ Hàng đợi trả trạng thái rỗng + ghi chú }
  McpStandalone: Boolean = False;

{ một thông điệp JSON-RPC (hoặc lô) → câu trả lời JSON; '' khi chỉ là thông báo (notification) không cần trả lời.
  Transport: stdio · http · remote (ghi nhật ký) }
function McpHandle(const Request, Transport: string): string;
{ danh sách tên công cụ (cho Worker / Cài đặt) }
function McpToolNames: TStringArray;
{ công cụ cần app đang chạy (Hàng đợi / sửa cấu hình) – stdio chuyển tiếp tới app }
function McpNeedsApp(const Tool: string): Boolean;
{ công cụ đang được phép theo Cài đặt (không có công cụ → False) }
function McpToolAllowed(const Tool: string): Boolean;
{ nhật ký lệnh AI: DataDir/mcp-log.csv }
function McpLogFile: string;
{ câu trả lời lỗi JSON-RPC cho Id (chuỗi JSON của id, VD "1" / "\"a\"") }
function McpErrorReply(const IdJson: string; Code: Integer; const Msg: string): string;
{ kết quả tools/call dạng lỗi (isError) cho Id – dùng khi không chuyển tiếp được tới app }
function McpToolErrorReply(const IdJson, Msg: string): string;
{ đoạn cấu hình mcpServers (Claude Desktop) cho đường dẫn bản dòng lệnh }
function McpConfigSnippet(const Exe: string): string;
{ thông báo khi chưa có Pro }
function McpLockedMsg: string;

implementation

uses
  StrUtils, Math, fpjson, jsonparser, tva_brand, tva_sys, tva_model, tva_jobs, tva_history, tva_i18n, tva_license,
  tva_library, tva_proc, tva_telegram, tva_ytdlp, tva_uploaders;

var
  GLock: TRTLCriticalSection;
  GPending: TStringList;     // mã xác nhận đang chờ: MÃ=công cụ|khóa

function McpLogFile: string;
begin
  Result := DataDir + 'mcp-log.csv';
end;

procedure McpLog(const Transport, Tool, Args, Status: string);
var
  f: TextFile;
  fn: string;

  function Clean(const T: string; N: Integer): string;
  begin
    Result := StringReplace(StringReplace(StringReplace(Copy(T, 1, N), ';', ',', [rfReplaceAll]), #10, ' ', [rfReplaceAll]),
      #13, ' ', [rfReplaceAll]);
  end;

begin
  fn := McpLogFile;
  EnterCriticalSection(GLock);
  try
    try
      // giữ nhật ký gọn: quá 1 MB → bắt đầu lại
      if FileExists(fn) and (FileSizeOf(fn) > 1024 * 1024) then
        SysUtils.DeleteFile(fn);
      AssignFile(f, fn);
      if FileExists(fn) then
        Append(f)
      else
      begin
        Rewrite(f);
        WriteLn(f, 'time;transport;tool;arguments;result');   {noi18n}
      end;
      WriteLn(f, FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ';' + Transport + ';' + Tool + ';' + Clean(Args, 300) + ';' +
        Clean(Status, 200));
      CloseFile(f);
    except
      // nhật ký lỗi không chặn công cụ
    end;
  finally
    LeaveCriticalSection(GLock);
  end;
end;

{ ---------- danh mục công cụ (mô tả tiếng Anh – trợ lý AI đọc, không hiện trên giao diện) ---------- }

type
  TToolKind = (tkRead, tkAct, tkUpload);
  TToolDef = record
    Name, Title, Desc, Schema: string;
    Kind: TToolKind;
    TwoStep, NeedsApp: Boolean;
  end;

const
  CONFIRM_P = '"confirm":{"type":"string","description":"Confirmation code from the first call (only after the user agreed)"}';   {noi18n}
  TOOLS: array[0..12] of TToolDef = (
    (Name: 'get_status'; Title: 'tVideoAuto status';   {noi18n}
      Desc: 'tVideoAuto status: version, PRO state, whether the app is running, queue counts, watched channels, save folder, free disk space, what the AI may do.';   {noi18n}
      Schema: '{"type":"object","properties":{}}'; Kind: tkRead; TwoStep: False; NeedsApp: True),   {noi18n}
    (Name: 'list_queue'; Title: 'Download queue';   {noi18n}
      Desc: 'List jobs in the queue (downloads, live recordings, video processing, uploads) with state and progress.';   {noi18n}
      Schema: '{"type":"object","properties":{"active_only":{"type":"boolean","description":"Only jobs not finished yet (default true)"},"limit":{"type":"integer","description":"Max jobs (default 30, max 200)"}}}';   {noi18n}
      Kind: tkRead; TwoStep: False; NeedsApp: True),
    (Name: 'get_job'; Title: 'Job details';   {noi18n}
      Desc: 'Details of one job: state, progress, files, posted links, last log lines, error.';   {noi18n}
      Schema: '{"type":"object","properties":{"id":{"type":"integer"}},"required":["id"]}'; Kind: tkRead; TwoStep: False; NeedsApp: True),   {noi18n}
    (Name: 'get_history'; Title: 'Download history';   {noi18n}
      Desc: 'Finished downloads (newest first): title, channel, platform, file path, size, posted links.';   {noi18n}
      Schema: '{"type":"object","properties":{"query":{"type":"string","description":"Filter by title / channel / file name"},"limit":{"type":"integer","description":"Default 20, max 500"}}}';   {noi18n}
      Kind: tkRead; TwoStep: False; NeedsApp: False),
    (Name: 'list_channels'; Title: 'Watched channels';   {noi18n}
      Desc: 'Watched channels: auto-download new videos and / or auto-record lives, schedule, last result.';   {noi18n}
      Schema: '{"type":"object","properties":{}}'; Kind: tkRead; TwoStep: False; NeedsApp: False),   {noi18n}
    (Name: 'find_videos'; Title: 'Find videos on this computer';   {noi18n}
      Desc: 'Library: find video / audio files on this computer in the library folders, newest first (reads names, sizes, dates only).';   {noi18n}
      Schema: '{"type":"object","properties":{"query":{"type":"string","description":"Part of the file name (accents optional)"},' +   {noi18n}
        '"folder":{"type":"string","description":"Scan only this folder"},"limit":{"type":"integer","description":"Default 50, max 500"}}}';   {noi18n}
      Kind: tkRead; TwoStep: False; NeedsApp: False),
    (Name: 'list_options'; Title: 'Profiles, rules & presets';   {noi18n}
      Desc: 'Download profiles, processing rules (folder, file name, post-processing, upload destinations), video processing presets and quality keys.';   {noi18n}
      Schema: '{"type":"object","properties":{}}'; Kind: tkRead; TwoStep: False; NeedsApp: False),   {noi18n}
    (Name: 'download'; Title: 'Download videos';   {noi18n}
      Desc: 'Add video / livestream / playlist links to the download queue (new files only, nothing is overwritten). ' +   {noi18n}
        'Only for content the user owns or is allowed to download. Then follow progress with list_queue / get_job.';   {noi18n}
      Schema: '{"type":"object","properties":{"urls":{"type":"array","items":{"type":"string"},"description":"Links (video, live, channel, playlist)"},' +   {noi18n}
        '"mode":{"type":"string","enum":["video","audio","all"],"description":"video (default), audio = MP3/M4A, all = whole channel / playlist"},' +   {noi18n}
        '"quality":{"type":"string","enum":["best","2160","1440","1080","720","480","360"]},"profile":{"type":"string","description":"Download profile name (see list_options)"},' +   {noi18n}
        '"rule":{"type":"string","description":"Processing rule name (folder, file name, post-processing, upload) – see list_options"}},"required":["urls"]}';   {noi18n}
      Kind: tkAct; TwoStep: False; NeedsApp: True),
    (Name: 'process_video'; Title: 'Process local videos';   {noi18n}
      Desc: 'Queue video processing of local files with a processing chain, e.g. "crop=9:16;scale=1080" (presets: list_options). ' +   {noi18n}
        'Writes new files, the source files are kept.';   {noi18n}
      Schema: '{"type":"object","properties":{"files":{"type":"array","items":{"type":"string"}},"spec":{"type":"string","description":"Processing chain or preset name"},' +   {noi18n}
        '"out_dir":{"type":"string","description":"Output folder (default: next to the source file)"}},"required":["files","spec"]}';   {noi18n}
      Kind: tkAct; TwoStep: False; NeedsApp: True),
    (Name: 'retry_job'; Title: 'Retry a job';   {noi18n}
      Desc: 'Retry a failed / stopped job.';   {noi18n}
      Schema: '{"type":"object","properties":{"id":{"type":"integer"}},"required":["id"]}'; Kind: tkAct; TwoStep: False; NeedsApp: True),   {noi18n}
    (Name: 'stop_job'; Title: 'Stop a job';   {noi18n}
      Desc: 'Stop a queued / running job (a live recording stops and keeps the recorded part). Two steps: call without "confirm" ' +   {noi18n}
        'to get the plan and a confirmation code, show it to the user, and only after the user agrees call again with confirm=<code>.';   {noi18n}
      Schema: '{"type":"object","properties":{"id":{"type":"integer"},' + CONFIRM_P + '},"required":["id"]}'; Kind: tkAct; TwoStep: True; NeedsApp: True),   {noi18n}
    (Name: 'watch_channel'; Title: 'Watch a channel';   {noi18n}
      Desc: 'Add a channel (channel link or one of its video links) to watched channels: tVideoAuto then downloads new videos / records lives automatically. ' +   {noi18n}
        'Two steps with confirm like stop_job.';   {noi18n}
      Schema: '{"type":"object","properties":{"url":{"type":"string"},"record_live":{"type":"boolean","description":"Auto-record lives (default true)"},' +   {noi18n}
        '"new_videos":{"type":"boolean","description":"Auto-download new videos (default true)"},' + CONFIRM_P + '},"required":["url"]}';   {noi18n}
      Kind: tkAct; TwoStep: True; NeedsApp: True),
    (Name: 'upload_video'; Title: 'Upload / post a video';   {noi18n}
      Desc: 'Upload a local video to YouTube / other platforms with a rule that has upload destinations (publishes outside this computer). ' +   {noi18n}
        'Only when the user allowed AI uploads in Settings. Two steps with confirm like stop_job.';   {noi18n}
      Schema: '{"type":"object","properties":{"file":{"type":"string"},"rule":{"type":"string"},"title":{"type":"string","description":"Title for files not in History (default: file name)"},' +   {noi18n}
        CONFIRM_P + '},"required":["file","rule"]}';   {noi18n}
      Kind: tkUpload; TwoStep: True; NeedsApp: True)
  );

function McpToolNames: TStringArray;
var
  i: Integer;
begin
  SetLength(Result, Length(TOOLS));
  for i := 0 to High(TOOLS) do
    Result[i] := TOOLS[i].Name;
end;

function ToolIndex(const Name: string): Integer;
begin
  for Result := 0 to High(TOOLS) do
    if TOOLS[Result].Name = Name then
      Exit;
  Result := -1;
end;

function McpNeedsApp(const Tool: string): Boolean;
var
  i: Integer;
begin
  i := ToolIndex(Tool);
  Result := (i >= 0) and TOOLS[i].NeedsApp;
end;

{ công cụ được phép theo Cài đặt › Trợ lý AI (MCP) }
function KindAllowed(K: TToolKind): Boolean;
begin
  Store.Lock;
  try
    case K of
      tkAct: Result := Store.Settings.McpWrite;
      tkUpload: Result := Store.Settings.McpUpload;
    else
      Result := True;
    end;
  finally
    Store.Unlock;
  end;
end;

function McpToolAllowed(const Tool: string): Boolean;
var
  i: Integer;
begin
  i := ToolIndex(Tool);
  Result := (i >= 0) and KindAllowed(TOOLS[i].Kind);
end;

function McpLockedMsg: string;
begin
  Result := Format(_('%s là tính năng PRO.'), [_('Trợ lý AI (MCP)')]) + ' ' + ProStatusText + '. ' +
    _('Kích hoạt: tVideoAuto › Cài đặt › Bản quyền & cập nhật › Kích hoạt Pro.');
end;

function McpConfigSnippet(const Exe: string): string;
var
  o, s, srv: TJSONObject;
  a: TJSONArray;
begin
  a := TJSONArray.Create;
  a.Add('--mcp');
  srv := TJSONObject.Create(['command', Exe]);
  srv.Add('args', a);
  s := TJSONObject.Create;
  s.Add('tvideoauto', srv);
  o := TJSONObject.Create;
  o.Add('mcpServers', s);
  try
    Result := o.FormatJSON;
  finally
    o.Free;
  end;
end;

{ ---------- tiện ích JSON ---------- }

function JStrA(A: TJSONObject; const K: string; const Def: string = ''): string;
var
  d: TJSONData;
begin
  Result := Def;
  if A = nil then
    Exit;
  d := A.Find(K);
  if (d <> nil) and not (d.JSONType in [jtNull, jtObject, jtArray]) then
    Result := d.AsString;
end;

function JIntA(A: TJSONObject; const K: string; Def: Integer): Integer;
var
  d: TJSONData;
begin
  Result := Def;
  if A = nil then
    Exit;
  d := A.Find(K);
  if (d <> nil) and (d.JSONType = jtNumber) then
    Result := d.AsInteger
  else if (d <> nil) and (d.JSONType = jtString) then
    Result := StrToIntDef(d.AsString, Def);
end;

function JBoolA(A: TJSONObject; const K: string; Def: Boolean): Boolean;
var
  d: TJSONData;
begin
  Result := Def;
  if A = nil then
    Exit;
  d := A.Find(K);
  if (d <> nil) and (d.JSONType = jtBoolean) then
    Result := d.AsBoolean;
end;

function JListA(A: TJSONObject; const K: string): TStringArray;
var
  d: TJSONData;
  i: Integer;
  w, raw: string;
begin
  Result := nil;
  if A = nil then
    Exit;
  d := A.Find(K);
  if d = nil then
    Exit;
  if d.JSONType = jtArray then
  begin
    for i := 0 to d.Count - 1 do
      if d.Items[i].JSONType = jtString then
        Insert(Trim(d.Items[i].AsString), Result, Length(Result));
  end
  else if d.JSONType = jtString then
  begin
    raw := d.AsString;
    for w in raw.Split([#10, ' ', ',']) do
      if Trim(w) <> '' then
        Insert(Trim(w), Result, Length(Result));
  end;
end;

function StateKey(S: TJobState): string;
begin
  case S of
    jsQueued: Result := 'queued';
    jsRunning: Result := 'running';
    jsWaiting: Result := 'waiting';
    jsProcessing: Result := 'processing';
    jsUploading: Result := 'uploading';
    jsDone: Result := 'done';
    jsFailed: Result := 'failed';
    jsStopped: Result := 'stopped';
  else
    Result := 'skipped';
  end;
end;

function KindKey(K: TJobKind): string;
begin
  case K of
    jkPlaylist: Result := 'playlist';
    jkLive: Result := 'live';
    jkProcess: Result := 'process';
    jkUpload: Result := 'upload';
  else
    Result := 'video';
  end;
end;

function JobJson(J: TJob; Detail: Boolean): TJSONObject;
var
  a: TJSONArray;
  i: Integer;
begin
  Result := TJSONObject.Create;
  Result.Add('id', J.Id);
  Result.Add('kind', KindKey(J.Kind));
  Result.Add('state', StateKey(J.State));
  Result.Add('state_text', J.StateText);
  Result.Add('title', J.Title);
  Result.Add('url', J.Url);
  if J.ChannelName <> '' then
    Result.Add('channel', J.ChannelName);
  if J.Pct >= 0 then
    Result.Add('percent', RoundTo(J.Pct, -1));
  if J.Msg <> '' then
    Result.Add('message', J.Msg);
  if J.Error <> '' then
    Result.Add('error', FriendlyErr(J.Error));
  if J.Upload <> '' then
    Result.Add('posted', J.Upload);
  if J.Files.Count > 0 then
  begin
    a := TJSONArray.Create;
    for i := 0 to J.Files.Count - 1 do
      a.Add(J.Files[i]);
    Result.Add('files', a);
  end;
  if Detail then
  begin
    if J.Links <> '' then
      Result.Add('links', J.Links);
    if J.PostTitle <> '' then
      Result.Add('post_title', J.PostTitle);
    if J.RuleName <> '' then
      Result.Add('rule', J.RuleName);
    if J.ProfileName <> '' then
      Result.Add('profile', J.ProfileName);
    a := TJSONArray.Create;
    for i := Max(0, J.Log.Count - 8) to J.Log.Count - 1 do
      a.Add(J.Log[i]);
    Result.Add('log_tail', a);
  end;
end;

{ ---------- công cụ ---------- }

type
  EToolError = class(Exception);

procedure Fail(const Msg: string);
begin
  raise EToolError.Create(Msg);
end;

{ ---------- thao tác 2 bước (như tFolderAudit): lần 1 trả kế hoạch + mã, lần 2 kèm mã mới làm ---------- }

function NewCode: string;
const
  A = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';   {noi18n}
var
  i: Integer;
begin
  Result := '';
  for i := 1 to 6 do
    Result := Result + A[1 + Random(Length(A))];
end;

{ không có "confirm": tạo mã mới (Code) → False; có: mã phải khớp đúng công cụ + khóa (đối tượng thao tác) }
function Confirmed(A: TJSONObject; const Tool, Key: string; out Code: string): Boolean;
var
  c: string;
  i: Integer;
begin
  c := UpperCase(Trim(JStrA(A, 'confirm')));
  Code := '';
  EnterCriticalSection(GLock);
  try
    if c = '' then
    begin
      Code := NewCode;
      while GPending.Count >= 100 do
        GPending.Delete(0);
      GPending.Values[Code] := Tool + '|' + LowerCase(Key);
      Exit(False);
    end;
    i := GPending.IndexOfName(c);
    if (i < 0) or (GPending.ValueFromIndex[i] <> Tool + '|' + LowerCase(Key)) then
      Fail('confirmation code is invalid or expired – call ' + Tool + ' again without "confirm" to get a new plan');   {noi18n}
    GPending.Delete(i);
    Result := True;
  finally
    LeaveCriticalSection(GLock);
  end;
end;

procedure AddPlan(R: TJSONObject; const Tool, Plan, Code: string);
begin
  R.Add('plan', Plan);
  R.Add('confirm_code', Code);
  R.Add('next_step', 'Show this plan to the user. Only if the user agrees, call ' + Tool +   {noi18n}
    ' again with the same arguments and confirm="' + Code + '".');   {noi18n}
end;

function ToolStatus: TJSONObject;
var
  tot, fr: Int64;
  od: string;
begin
  Result := TJSONObject.Create;
  Result.Add('app', AppName);
  Result.Add('version', AppVersion);
  Result.Add('os', OSName);
  Result.Add('pro', ProActive);
  Result.Add('license', ProStatusText);
  Result.Add('app_running', not McpStandalone);
  if McpStandalone then
    Result.Add('note', 'tVideoAuto is not running: queue tools start it automatically.');   {noi18n}
  Result.Add('running', JobMgr.CountState([jsRunning, jsProcessing, jsUploading, jsWaiting]));
  Result.Add('queued', JobMgr.CountState([jsQueued]));
  Result.Add('failed', JobMgr.CountState([jsFailed]));
  Result.Add('done', JobMgr.CountState([jsDone]));
  Result.Add('recording_live', JobMgr.CountLive);
  Store.Lock;
  try
    Result.Add('watched_channels', Store.Channels.Count);
    od := Store.Settings.OutputDir;
    Result.Add('ai_actions_allowed', Store.Settings.McpWrite);
    Result.Add('ai_upload_allowed', Store.Settings.McpUpload);
  finally
    Store.Unlock;
  end;
  Result.Add('save_folder', od);
  fr := DiskFreeOf(od, tot);
  if fr >= 0 then
    Result.Add('free_space', HumanBytes(fr));
end;

function ToolListQueue(A: TJSONObject): TJSONObject;
var
  arr: TJSONArray;
  i, lim: Integer;
  act: Boolean;
  j: TJob;
begin
  act := JBoolA(A, 'active_only', True);
  lim := EnsureRange(JIntA(A, 'limit', 30), 1, 200);
  arr := TJSONArray.Create;
  JobMgr.Lock;
  try
    for i := JobMgr.Jobs.Count - 1 downto 0 do
    begin
      j := JobMgr.Job(i);
      if act and j.Finished_ then
        Continue;
      if arr.Count >= lim then
        Break;
      arr.Add(JobJson(j, False));
    end;
  finally
    JobMgr.Unlock;
  end;
  Result := TJSONObject.Create;
  Result.Add('jobs', arr);
end;

function ToolGetJob(A: TJSONObject): TJSONObject;
var
  j: TJob;
begin
  JobMgr.Lock;
  try
    j := JobMgr.ById(JIntA(A, 'id', -1));
    if j = nil then
      Fail(_('Không có việc này trong hàng đợi.'));
    Result := JobJson(j, True);
  finally
    JobMgr.Unlock;
  end;
end;

{ link nhận từ trợ lý AI: http(s), không khoảng trắng / ký tự điều khiển, ≤ 4096 ký tự (như inbox của extension) }
function IsHttpLink(const U: string): Boolean;
var
  ch: Char;
begin
  Result := (StartsText('http://', U) or StartsText('https://', U)) and (Length(U) > 10) and (Length(U) <= 4096);
  if Result then
    for ch in U do
      if ch <= ' ' then
        Exit(False);
end;

function ToolDownload(A: TJSONObject): TJSONObject;
var
  urls: TStringArray;
  u, mode, rule, prof, qk: string;
  kind: TJobKind;
  q: TQuality;
  j: TJob;
  added, dup: TJSONArray;
  o: TJSONObject;
begin
  urls := JListA(A, 'urls');
  if Length(urls) = 0 then
    urls := JListA(A, 'url');
  if Length(urls) = 0 then
    Fail(_('Thiếu link.'));
  if Length(urls) > 50 then
    Fail(_('Tối đa 50 link mỗi lần.'));
  mode := LowerCase(JStrA(A, 'mode', 'video'));
  rule := JStrA(A, 'rule');
  prof := JStrA(A, 'profile');
  qk := JStrA(A, 'quality');
  Store.Lock;
  try
    q := Store.Settings.DefQuality;
    if (rule <> '') and not SameText(Store.RuleByName(rule).Name, rule) then
      Fail(Format(_('Không có quy tắc "%s" – xem list_options.'), [rule]));
    if (prof <> '') and (Store.ProfileByName(prof) = nil) then
      Fail(Format(_('Không có hồ sơ tải "%s" – xem list_options.'), [prof]));
  finally
    Store.Unlock;
  end;
  if qk <> '' then
    q := QualityFromKey(qk);
  kind := jkVideo;
  if mode = 'audio' then
    q := qAudio
  else if mode = 'all' then
    kind := jkPlaylist;
  added := TJSONArray.Create;
  dup := TJSONArray.Create;
  for u in urls do
  begin
    if not IsHttpLink(u) then
    begin
      dup.Add(Copy(u, 1, 200) + ' – ' + _('không phải link http(s)'));
      Continue;
    end;
    if JobMgr.HasUrl(u) then
    begin
      dup.Add(u + ' – ' + _('đã có trong hàng đợi'));
      Continue;
    end;
    j := JobMgr.AddUrl(u, kind, q, rule, nil, prof);
    o := TJSONObject.Create;
    o.Add('id', j.Id);
    o.Add('kind', KindKey(j.Kind));
    o.Add('url', u);
    added.Add(o);
  end;
  Result := TJSONObject.Create;
  Result.Add('added', added);
  Result.Add('skipped', dup);
  Result.Add('note', _(RightsNote));
end;

function JobBrief(Id: Integer; out Title, State: string; out Live: Boolean): Boolean;
var
  j: TJob;
begin
  JobMgr.Lock;
  try
    j := JobMgr.ById(Id);
    Result := j <> nil;
    if Result then
    begin
      Title := j.Title;
      if Title = '' then
        Title := j.Url;
      State := StateKey(j.State);
      Live := j.Kind = jkLive;
    end;
  finally
    JobMgr.Unlock;
  end;
end;

function ToolRetry(A: TJSONObject): TJSONObject;
var
  id: Integer;
  t, st: string;
  lv: Boolean;
begin
  id := JIntA(A, 'id', -1);
  if not JobBrief(id, t, st, lv) then
    Fail(_('Không có việc này trong hàng đợi.'));
  JobMgr.Retry(id);
  Result := TJSONObject.Create;
  Result.Add('id', id);
  Result.Add('ok', True);
end;

function ToolStop(A: TJSONObject): TJSONObject;
var
  id: Integer;
  t, st, code: string;
  lv, conf: Boolean;
begin
  id := JIntA(A, 'id', -1);
  if not JobBrief(id, t, st, lv) then
    Fail(_('Không có việc này trong hàng đợi.'));
  conf := Confirmed(A, 'stop_job', IntToStr(id), code);   // mã sai → Fail trước khi tạo Result (không rò bộ nhớ)
  Result := TJSONObject.Create;
  Result.Add('id', id);
  Result.Add('title', t);
  Result.Add('state', st);
  if not conf then
  begin
    AddPlan(Result, 'stop_job', Format('Stop job #%d "%s" (%s). ', [id, t, st]) +   {noi18n}
      IfThen(lv, 'The live recording stops and the recorded part is kept; tVideoAuto will not re-record this live by itself.',   {noi18n}
        'The unfinished download is cancelled; it can be started again with retry_job.'), code);   {noi18n}
    Exit;
  end;
  JobMgr.Stop(id);
  Result.Add('ok', True);
end;

function ToolHistory(A: TJSONObject): TJSONObject;
var
  h: THistItems;
  i, lim: Integer;
  q: string;
  arr: TJSONArray;
  o: TJSONObject;
begin
  lim := EnsureRange(JIntA(A, 'limit', 20), 1, 200);
  q := FoldText(Trim(JStrA(A, 'query')));
  h := HistLoad(2000);
  arr := TJSONArray.Create;
  for i := 0 to High(h) do
  begin
    if arr.Count >= lim then
      Break;
    if (q <> '') and (Pos(q, FoldText(h[i].Title + ' ' + h[i].Channel + ' ' + ExtractFileName(h[i].FilePath))) = 0) then
      Continue;
    o := TJSONObject.Create;
    o.Add('time', h[i].Time);
    o.Add('kind', h[i].Kind);
    o.Add('status', h[i].Status);
    o.Add('title', h[i].Title);
    o.Add('channel', h[i].Channel);
    o.Add('platform', h[i].Platform);
    o.Add('url', h[i].Url);
    o.Add('file', h[i].FilePath);
    o.Add('file_exists', (h[i].FilePath <> '') and not h[i].Deleted and FileExists(h[i].FilePath));
    if h[i].Size > 0 then
      o.Add('size', HumanBytes(h[i].Size));
    if h[i].Duration > 0 then
      o.Add('duration', HumanDuration(h[i].Duration));
    if h[i].Upload <> '' then
      o.Add('posted', h[i].Upload);
    if h[i].Links <> '' then
      o.Add('links', h[i].Links);
    if h[i].PostTitle <> '' then
      o.Add('post_title', h[i].PostTitle);
    if h[i].YtAt <> '' then
    begin
      if h[i].Views1 >= 0 then
        o.Add('views_24h', h[i].Views1);
      if h[i].Views7 >= 0 then
        o.Add('views_7d', h[i].Views7);
    end;
    if h[i].Error <> '' then
      o.Add('error', FriendlyErr(h[i].Error));
    arr.Add(o);
  end;
  Result := TJSONObject.Create;
  Result.Add('items', arr);
end;

function ToolChannels: TJSONObject;
var
  arr: TJSONArray;
  o: TJSONObject;
  i: Integer;
  c: TChannel;
begin
  arr := TJSONArray.Create;
  Store.Lock;
  try
    for i := 0 to Store.Channels.Count - 1 do
    begin
      c := Store.Channel(i);
      o := TJSONObject.Create;
      o.Add('id', c.Id);
      o.Add('name', c.DisplayName);
      o.Add('platform', PlatformNames[c.Platform]);
      o.Add('url', c.Url);
      o.Add('enabled', c.Enabled);
      o.Add('record_live', c.WatchLive);
      o.Add('new_videos', c.WatchNew);
      o.Add('is_live', c.IsLive);
      if c.Group <> '' then
        o.Add('group', c.Group);
      if c.Rule <> '' then
        o.Add('rule', c.Rule);
      if c.LastOk > 0 then
        o.Add('last_download', FormatDateTime('yyyy-mm-dd hh:nn', c.LastOk) + ' ' + c.LastOkTitle);
      if c.StatusText <> '' then
        o.Add('status', c.StatusText);
      arr.Add(o);
    end;
  finally
    Store.Unlock;
  end;
  Result := TJSONObject.Create;
  Result.Add('channels', arr);
end;

function ToolWatch(A: TJSONObject): TJSONObject;
var
  u, code: string;
  lv, nv, conf: Boolean;
begin
  u := Trim(JStrA(A, 'url'));
  if not IsHttpLink(u) then
    Fail(_('Thiếu link kênh.'));
  lv := JBoolA(A, 'record_live', True);
  nv := JBoolA(A, 'new_videos', True);
  if not (lv or nv) then
    Fail('record_live and new_videos are both false – nothing to watch');   {noi18n}
  conf := Confirmed(A, 'watch_channel', u + '|' + BoolToStr(lv, True) + '|' + BoolToStr(nv, True), code);
  Result := TJSONObject.Create;
  Result.Add('url', u);
  if not conf then
  begin
    AddPlan(Result, 'watch_channel', 'Add ' + u + ' to watched channels: ' +   {noi18n}
      IfThen(lv, 'record lives automatically', '') + IfThen(lv and nv, ' and ', '') + IfThen(nv, 'download new videos automatically', '') +   {noi18n}
      ', with the default rule and schedule (the user can change them in tVideoAuto › Watched channels).', code);   {noi18n}
    Exit;
  end;
  Result.Add('result', WatchUrl(u, lv, nv));
end;

function ToolFindVideos(A: TJSONObject): TJSONObject;
var
  dirs: TStringArray;
  items: TLibItems;
  q, fd: string;
  i, k, lim, n: Integer;
  arr, da: TJSONArray;
  o: TJSONObject;
  ord_: TStringList;
begin
  q := FoldText(Trim(JStrA(A, 'query')));
  lim := EnsureRange(JIntA(A, 'limit', 50), 1, 500);
  fd := Trim(JStrA(A, 'folder'));
  if fd <> '' then
  begin
    if not DirectoryExists(fd) then
      Fail(Format(_('Không thấy thư mục: %s'), [fd]));
    dirs := [ExpandFileName(fd)];
  end
  else
  begin
    Store.Lock;
    try
      dirs := LibDirsOf(Store.Settings.LibDirs, Store.Settings.OutputDir);
    finally
      Store.Unlock;
    end;
  end;
  items := nil;
  ScanVideos(dirs, items);
  arr := TJSONArray.Create;
  n := 0;
  // mới sửa trước
  ord_ := TStringList.Create;
  try
    for i := 0 to High(items) do
      if (q = '') or (Pos(q, FoldText(items[i].Name)) > 0) then
        ord_.Add(FormatDateTime('yyyymmddhhnnss', items[i].MTime) + Format('%.8d', [i]));
    ord_.Sort;
    n := ord_.Count;
    for k := ord_.Count - 1 downto Max(0, ord_.Count - lim) do
    begin
      i := StrToInt(Copy(ord_[k], 15, 8));
      o := TJSONObject.Create;
      o.Add('file', items[i].Path);
      o.Add('size', HumanBytes(items[i].Size));
      o.Add('modified', FormatDateTime('yyyy-mm-dd hh:nn', items[i].MTime));
      arr.Add(o);
    end;
  finally
    ord_.Free;
  end;
  Result := TJSONObject.Create;
  Result.Add('total_matches', n);
  Result.Add('videos', arr);
  da := TJSONArray.Create;
  for fd in dirs do
    da.Add(fd);
  Result.Add('scanned_folders', da);
end;

function ToolOptions: TJSONObject;
var
  a: TJSONArray;
  o: TJSONObject;
  i: Integer;
  q: TQuality;
  r: TRule;
begin
  Result := TJSONObject.Create;
  Store.Lock;
  try
    a := TJSONArray.Create;
    for i := 0 to Store.Profiles.Count - 1 do
      a.Add(Store.Profile(i).Name);
    Result.Add('profiles', a);
    a := TJSONArray.Create;
    for i := 0 to Store.Rules.Count - 1 do
    begin
      r := Store.Rule(i);
      o := TJSONObject.Create;
      o.Add('name', r.Name);
      o.Add('folder', r.FolderTpl);
      o.Add('file_name', r.FileTpl);
      if r.ProcSpec <> '' then
        o.Add('processing', r.ProcSpec);
      o.Add('has_upload', r.HasUpload);
      a.Add(o);
    end;
    Result.Add('rules', a);
    o := TJSONObject.Create;
    for i := 0 to Store.Presets.Count - 1 do
      o.Add(Store.Presets.Names[i], Store.Presets.ValueFromIndex[i]);
    Result.Add('processing_presets', o);
  finally
    Store.Unlock;
  end;
  a := TJSONArray.Create;
  for q := Low(TQuality) to High(TQuality) do
    if q <> qAudio then
      a.Add(QualityKeys[q]);
  Result.Add('quality_keys', a);
end;

function ToolProcess(A: TJSONObject): TJSONObject;
var
  files: TStringArray;
  sl: TStringList;
  spec, od, e, f: string;
  st: TProcSteps;
  k, n: Integer;
begin
  files := JListA(A, 'files');
  spec := Trim(JStrA(A, 'spec'));
  od := Trim(JStrA(A, 'out_dir'));
  Store.Lock;
  try
    k := Store.Presets.IndexOfName(spec);
    if k >= 0 then
      spec := Store.Presets.ValueFromIndex[k];
  finally
    Store.Unlock;
  end;
  if not ParseSpec(spec, st, e) then
    Fail(e);
  sl := TStringList.Create;
  try
    for f in files do
      if FileExists(f) then
        sl.Add(f);
    if sl.Count = 0 then
      Fail(_('Không thấy file nào trên máy.'));
    if (od <> '') and not ForceDirectories(od) then
      Fail(Format(_('Không tạo được thư mục: %s'), [od]));
    n := JobMgr.AddProcess(sl, spec, od);
  finally
    sl.Free;
  end;
  Result := TJSONObject.Create;
  Result.Add('jobs_added', n);
  Result.Add('steps', SpecSummary(spec));
end;

{ nơi đăng của quy tắc: "YouTube, Vimeo – Tên…" }
function RuleDests(R: TRule): string;
var
  id: string;
  acc: TUpAccount;
begin
  Result := '';
  if R.Upload and (R.UploadAccount <> '') then
    Result := 'YouTube';   {noi18n}
  for id in R.Dests.Split([',']) do
    if (Trim(id) <> '') and UpAccountById(Trim(id), acc) then
      Result := Result + IfThen(Result <> '', ', ', '') + UpAccountLabel(acc);
end;

function ToolUpload(A: TJSONObject): TJSONObject;
var
  fn, rn, code, dests: string;
  h: THistItems;
  it: THistItem;
  i: Integer;
  found, conf: Boolean;
  j: TJob;
begin
  Store.Lock;
  try
    if not Store.Settings.McpUpload then
      Fail(_('Người dùng chưa cho phép trợ lý AI tải lên / đăng: tVideoAuto › Cài đặt › Trợ lý AI (MCP).'));
    rn := JStrA(A, 'rule');
    if not SameText(Store.RuleByName(rn).Name, rn) then
      Fail(Format(_('Không có quy tắc "%s" – xem list_options.'), [rn]));
    if not Store.RuleByName(rn).HasUpload then
      Fail(Format(_('Quy tắc "%s" chưa chọn nơi đăng (YouTube / nền tảng khác).'), [rn]));
    dests := RuleDests(Store.RuleByName(rn));
  finally
    Store.Unlock;
  end;
  fn := Trim(JStrA(A, 'file'));
  if (fn = '') or not FileExists(fn) then
    Fail(_('Không thấy file trên máy.'));
  h := HistLoad(2000);
  found := False;
  for i := 0 to High(h) do
    if SamePath(h[i].FilePath, fn) and not h[i].Deleted then
    begin
      it := h[i];
      found := True;
      Break;
    end;
  if not found then
  begin
    it := Default(THistItem);
    it.Kind := 'video';
    it.FilePath := fn;
    it.Title := JStrA(A, 'title', ChangeFileExt(ExtractFileName(fn), ''));
    it.Size := FileSizeOf(fn);
  end;
  conf := Confirmed(A, 'upload_video', fn + '|' + rn, code);
  Result := TJSONObject.Create;
  Result.Add('file', fn);
  Result.Add('rule', rn);
  if not conf then
  begin
    AddPlan(Result, 'upload_video', Format('Upload "%s" (%s, title "%s") with rule "%s" to: %s. ',   {noi18n}
      [ExtractFileName(fn), HumanBytes(it.Size), it.Title, rn, dests]) +
      'This publishes the video outside this computer with the privacy set in the rule; only for content the user owns or may repost.', code);   {noi18n}
    Exit;
  end;
  j := JobMgr.AddUpload(it, rn, False);
  if j <> nil then
    Result.Add('id', j.Id);
  Result.Add('note', _(RightsNote));
end;

function CallTool(const Name: string; A: TJSONObject): TJSONObject;
begin
  case Name of
    'get_status': Result := ToolStatus;
    'list_queue': Result := ToolListQueue(A);
    'get_job': Result := ToolGetJob(A);
    'get_history': Result := ToolHistory(A);
    'list_channels': Result := ToolChannels;
    'find_videos': Result := ToolFindVideos(A);
    'list_options': Result := ToolOptions;
    'download': Result := ToolDownload(A);
    'process_video': Result := ToolProcess(A);
    'retry_job': Result := ToolRetry(A);
    'stop_job': Result := ToolStop(A);
    'watch_channel': Result := ToolWatch(A);
    'upload_video': Result := ToolUpload(A);
  else
    Result := nil;
  end;
end;

function ToolsList: TJSONArray;
var
  i: Integer;
  t, ann: TJSONObject;
begin
  Result := TJSONArray.Create;
  for i := 0 to High(TOOLS) do
  begin
    if not KindAllowed(TOOLS[i].Kind) then
      Continue;   // công cụ chưa được phép thì không đưa cho trợ lý AI
    t := TJSONObject.Create(['name', TOOLS[i].Name, 'title', TOOLS[i].Title, 'description', TOOLS[i].Desc]);
    t.Add('inputSchema', JsonParse(TOOLS[i].Schema));
    ann := TJSONObject.Create(['title', TOOLS[i].Title]);
    ann.Add('readOnlyHint', TOOLS[i].Kind = tkRead);
    ann.Add('destructiveHint', TOOLS[i].TwoStep);
    ann.Add('idempotentHint', TOOLS[i].Kind = tkRead);
    ann.Add('openWorldHint', TOOLS[i].Name <> 'find_videos');
    t.Add('annotations', ann);
    Result.Add(t);
  end;
end;

{ ---------- mẫu lệnh (prompts) ---------- }

function PromptsList: TJSONArray;

  procedure P(const Name, Title, Desc, ArgName, ArgDesc: string; Req: Boolean);
  var
    o: TJSONObject;
    a: TJSONArray;
  begin
    o := TJSONObject.Create(['name', Name, 'title', Title, 'description', Desc]);
    a := TJSONArray.Create;
    if ArgName <> '' then
      a.Add(TJSONObject.Create(['name', ArgName, 'description', ArgDesc, 'required', Req]));
    o.Add('arguments', a);
    Result.Add(o);
  end;

begin
  Result := TJSONArray.Create;
  P('download_videos', 'Download videos', 'Download the given links with a suitable profile / rule and report the result.',   {noi18n}
    'links', 'Video links, one per line', True);   {noi18n}
  P('channel_report', 'Channel report', 'Summary of watched channels, lives and recent downloads.', '', '', False);   {noi18n}
  P('queue_check', 'Queue check', 'Find failed / stuck jobs in the queue and suggest what to do.', '', '', False);   {noi18n}
end;

function GetPrompt(const Name: string; Args: TJSONObject): TJSONObject;
var
  txt: string;
  msgs: TJSONArray;
  m: TJSONObject;
begin
  case Name of
    'download_videos':
      txt := 'Use tVideoAuto to download these links: ' + JStrA(Args, 'links') + LineEnding +   {noi18n}
        'First call list_options and pick a fitting profile / rule if the user mentioned one, then call download, ' +   {noi18n}
        'then follow the jobs with list_queue / get_job until they finish and report the saved files.';   {noi18n}
    'channel_report':
      txt := 'Use tVideoAuto: call list_channels, list_queue and get_history (limit 20). Summarise per channel: watching lives / new videos, ' +   {noi18n}
        'whether it is live now, the last download and any errors. Keep it short.';   {noi18n}
    'queue_check':
      txt := 'Use tVideoAuto: call list_queue with active_only=false, then get_job for failed or stuck jobs. Explain each problem in plain words ' +   {noi18n}
        'and suggest a fix (retry_job, another quality / profile, cookies, updating yt-dlp). Do not stop jobs unless the user asks.';   {noi18n}
  else
    raise EToolError.Create('unknown prompt: ' + Name);   {noi18n}
  end;
  Result := TJSONObject.Create;
  msgs := TJSONArray.Create;
  m := TJSONObject.Create(['role', 'user']);
  m.Add('content', TJSONObject.Create(['type', 'text', 'text', txt]));
  msgs.Add(m);
  Result.Add('messages', msgs);
end;

{ ---------- JSON-RPC ---------- }

function McpErrorReply(const IdJson: string; Code: Integer; const Msg: string): string;
var
  m: TJSONString;
begin
  m := TJSONString.Create(Msg);
  try
    Result := '{"jsonrpc":"2.0","id":' + IfThen(IdJson = '', 'null', IdJson) + ',"error":{"code":' + IntToStr(Code) +
      ',"message":' + m.AsJSON + '}}';
  finally
    m.Free;
  end;
end;

function ToolText(const Text: string; IsErr: Boolean): TJSONObject;
var
  c: TJSONArray;
begin
  Result := TJSONObject.Create;
  c := TJSONArray.Create;
  c.Add(TJSONObject.Create(['type', 'text', 'text', Text]));
  Result.Add('content', c);
  Result.Add('isError', IsErr);
end;

function McpToolErrorReply(const IdJson, Msg: string): string;
var
  r: TJSONObject;
begin
  r := ToolText(Msg, True);
  try
    Result := '{"jsonrpc":"2.0","id":' + IfThen(IdJson = '', 'null', IdJson) + ',"result":' + r.AsJSON + '}';
  finally
    r.Free;
  end;
end;

function McpEnabled: Boolean;
begin
  Store.Lock;
  try
    Result := Store.Settings.McpOn;
  finally
    Store.Unlock;
  end;
end;

function DoToolCall(Prm: TJSONData; const Transport: string): TJSONObject;
var
  name, argsTxt: string;
  args: TJSONData;
  a, r: TJSONObject;
  k: Integer;
begin
  name := '';
  args := nil;
  if Prm is TJSONObject then
  begin
    name := TJSONObject(Prm).Get('name', '');
    args := TJSONObject(Prm).Find('arguments');
  end;
  if not (args is TJSONObject) then
    args := nil;
  argsTxt := '';
  if args <> nil then
    argsTxt := args.AsJSON;
  k := ToolIndex(name);
  if k < 0 then
    raise EToolError.Create('unknown tool: ' + name);   {noi18n}
  if not ProActive then
  begin
    McpLog(Transport, name, argsTxt, 'locked');
    Exit(ToolText(McpLockedMsg, True));
  end;
  if not McpEnabled then
  begin
    McpLog(Transport, name, argsTxt, 'disabled');
    Exit(ToolText(_('Người dùng đã tắt Trợ lý AI (MCP): tVideoAuto › Cài đặt › Trợ lý AI (MCP).'), True));
  end;
  if not KindAllowed(TOOLS[k].Kind) then
  begin
    McpLog(Transport, name, argsTxt, 'not allowed');
    if TOOLS[k].Kind = tkUpload then
      Exit(ToolText(_('Người dùng chưa cho phép trợ lý AI tải lên / đăng: tVideoAuto › Cài đặt › Trợ lý AI (MCP).'), True));
    Exit(ToolText(_('Người dùng chưa cho phép trợ lý AI thao tác (tải, xử lý, dừng, theo dõi kênh): tVideoAuto › Cài đặt › Trợ lý AI (MCP).'), True));
  end;
  if args <> nil then
    a := TJSONObject(args.Clone)
  else
    a := TJSONObject.Create;
  try
    try
      r := CallTool(name, a);
      Result := ToolText(r.AsJSON, False);
      Result.Add('structuredContent', r);
      McpLog(Transport, name, argsTxt, IfThen(r.Find('confirm_code') <> nil, 'plan', 'ok'));
    except
      on E: EToolError do
      begin
        // lỗi đầu vào: trả như kết quả lỗi để trợ lý AI tự sửa tham số
        Result := ToolText(E.Message, True);
        McpLog(Transport, name, argsTxt, 'error: ' + E.Message);
      end;
      on E: Exception do
      begin
        Result := ToolText('tVideoAuto error: ' + E.Message, True);   {noi18n}
        McpLog(Transport, name, argsTxt, 'error: ' + E.Message);
      end;
    end;
  finally
    a.Free;
  end;
end;

function HandleOne(M: TJSONObject; const Transport: string): string;
var
  idd, prm: TJSONData;
  idj, meth, pv: string;
  res, r, args: TJSONObject;
begin
  Result := '';
  idd := M.Find('id');
  meth := M.Get('method', '');
  if idd = nil then
    Exit;   // thông báo (notifications/initialized, cancelled…) – không trả lời
  idj := idd.AsJSON;
  prm := M.Find('params');
  res := nil;
  try
    try
      case meth of
        'initialize':
          begin
            pv := MCP_PROTOCOL;
            if prm is TJSONObject then
              pv := TJSONObject(prm).Get('protocolVersion', MCP_PROTOCOL);
            if (pv <> '2025-06-18') and (pv <> '2025-03-26') and (pv <> '2024-11-05') then
              pv := MCP_PROTOCOL;
            res := TJSONObject.Create(['protocolVersion', pv]);
            res.Add('capabilities', TJSONObject.Create(['tools', TJSONObject.Create(['listChanged', False]),
              'resources', TJSONObject.Create(['listChanged', False, 'subscribe', False]),
              'prompts', TJSONObject.Create(['listChanged', False])]));
            res.Add('serverInfo', TJSONObject.Create(['name', 'tvideoauto', 'title', AppName, 'version', AppVersion]));
            res.Add('instructions', 'tVideoAuto downloads videos / records livestreams on the user''s own computer, watches channels, ' +   {noi18n}
              'processes videos and uploads them by rules. Only download or repost content the user owns or is allowed to use. ' +   {noi18n}
              'Start with get_status or list_options; jobs run in the background – add them, then check list_queue / get_job. ' +   {noi18n}
              'Tools that stop jobs, watch channels or post videos always need a confirmation code that the user must approve.' +   {noi18n}
              IfThen(ProActive, '', ' NOTE: MCP is a tVideoAuto PRO feature and is currently locked – tools will return an activation message.'));   {noi18n}
          end;
        'ping':
          res := TJSONObject.Create;
        'tools/list':
          begin
            res := TJSONObject.Create;
            res.Add('tools', ToolsList);
          end;
        'tools/call':
          res := DoToolCall(prm, Transport);
        'resources/list':
          res := TJSONObject.Create(['resources', TJSONArray.Create]);
        'resources/templates/list':
          res := TJSONObject.Create(['resourceTemplates', TJSONArray.Create]);
        'prompts/list':
          begin
            res := TJSONObject.Create;
            res.Add('prompts', PromptsList);
          end;
        'prompts/get':
          begin
            args := nil;
            if (prm is TJSONObject) and (TJSONObject(prm).Find('arguments') is TJSONObject) then
              args := TJSONObject(TJSONObject(prm).Find('arguments'));
            if prm is TJSONObject then
              res := GetPrompt(TJSONObject(prm).Get('name', ''), args)
            else
              res := GetPrompt('', nil);
          end;
        'logging/setLevel', 'completion/complete':
          res := TJSONObject.Create;
      else
        Exit(McpErrorReply(idj, -32601, 'Method not found: ' + meth));   {noi18n}
      end;
    except
      on E: Exception do
        Exit(McpErrorReply(idj, -32602, E.Message));
    end;
    r := TJSONObject.Create(['jsonrpc', '2.0']);
    try
      r.Add('id', idd.Clone);
      r.Add('result', res);
      res := nil;
      Result := r.AsJSON;
    finally
      r.Free;
    end;
  finally
    res.Free;
  end;
end;

function McpHandle(const Request, Transport: string): string;
var
  d: TJSONData;
  i: Integer;
  one, all: string;
begin
  Result := '';
  if Trim(Request) = '' then
    Exit;
  try
    d := JsonParse(Request);
  except
    Exit(McpErrorReply('', -32700, 'Parse error'));   {noi18n}
  end;
  try
    if d is TJSONObject then
      Result := HandleOne(TJSONObject(d), Transport)
    else if d is TJSONArray then
    begin
      all := '';
      for i := 0 to d.Count - 1 do
        if d.Items[i] is TJSONObject then
        begin
          one := HandleOne(TJSONObject(d.Items[i]), Transport);
          if one <> '' then
            all := all + IfThen(all <> '', ',', '') + one;
        end;
      if all <> '' then
        Result := '[' + all + ']';
    end
    else
      Result := McpErrorReply('', -32600, 'Invalid Request');   {noi18n}
  finally
    d.Free;
  end;
end;

initialization
  InitCriticalSection(GLock);
  GPending := TStringList.Create;
  Randomize;
finalization
  GPending.Free;
  DoneCriticalSection(GLock);
end.
