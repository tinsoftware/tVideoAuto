{ tVideoAuto – chương trình nhận của extension trình duyệt "tKit tinsoftware" (Native Messaging, tkit_browser) + hộp thư nhận việc.
  Trình duyệt chạy tVideoAuto-cli với tham số chrome-extension://… → NativeHostRun. Hợp đồng: PROTOCOL.md (repo tKit-extension).
  • tva.download: KHÔNG tự tải trong tiến trình này – ghi tệp <dữ liệu>/inbox/<thời gian>.json (url, rule); app giao diện (hoặc --watch)
    hỏi thư mục mỗi giây, thêm vào Hàng đợi rồi xoá tệp. App chưa chạy → mở app giao diện (KitFind + KitNativeLaunch của tkit_browser).
  • tva.queue / tkit.status: đọc <dữ liệu>/queue-status.json do app ghi khi Hàng đợi đổi (≤ 20 mục: tiêu đề, %, trạng thái).
  • Mở app lần 2 khi đang chạy (tva.lpr): ghi yêu cầu ("show": true, "page": …) vào inbox → app đang chạy hiện cửa sổ / chuyển thẻ.
  Không trả cookie / mật khẩu / token. Không LCL. }
unit tva_nativehost;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

const
  QUEUE_STATUS_MAX = 20;
  INBOX_MAX_AGE_H = 24;     // tệp quá 24 giờ (app không chạy suốt) → bỏ, không tự tải bất ngờ

type
  TInboxItem = record
    Url, Rule: string;      // tải link (Show = False)
    Media, UA: string;      // link file video trình phát của trang + UA trình duyệt (extension đọc khi bấm – TikTok Shop)
    Show: Boolean;          // hiện cửa sổ app (mở app lần 2)
    Page: string;           // thẻ cần mở (TVA_PAGES) – '' = giữ nguyên
  end;
  TInboxItems = array of TInboxItem;

{ chạy vòng phục vụ tới khi trình duyệt đóng cổng nối }
procedure NativeHostRun;

function InboxDir: string;
{ ghi một yêu cầu vào hộp thư (tạo .tmp rồi đổi tên – bên đọc không thấy tệp dở). Trả đường dẫn tệp, '' = lỗi }
function InboxPut(const Url, Rule: string; Show: Boolean; const Page: string; const Media: string = ''; const UA: string = ''): string;
{ lấy & xoá các yêu cầu đang chờ; UrlsOnly = chỉ lấy yêu cầu tải (--watch không có cửa sổ để hiện) }
function InboxTake(UrlsOnly: Boolean): TInboxItems;
{ thêm link của hộp thư vào Hàng đợi (bỏ link không phải http(s) / đã có). Rule rỗng hoặc không còn → DefRule. False = bỏ qua }
function InboxAddJob(const It: TInboxItem; Q: Integer; const DefRule: string): Boolean;
{ app giao diện / --watch đang giữ khoá một phiên (running.lock) của thư mục dữ liệu này }
function AppSessionRunning: Boolean;
{ ghi <dữ liệu>/queue-status.json (chỉ khi nội dung đổi) – gọi khi JobMgr.Version đổi }
procedure QueueStatusSave;
function QueueStatusFile: string;

implementation

uses
  StrUtils, DateUtils, Math, fpjson, jsonparser, tva_brand, tva_sys, tva_i18n, tva_model, tva_jobs, tva_license, tkit_link,
  tkit_browser, tva_kitlink;

function InboxDir: string;
begin
  Result := DataDir + 'inbox' + PathDelim;
end;

function QueueStatusFile: string;
begin
  Result := DataDir + 'queue-status.json';
end;

function IsHttpUrl(const U: string): Boolean;
begin
  Result := (StartsText('http://', U) or StartsText('https://', U)) and (Length(U) > 10) and (Length(U) <= 4096) and
    (Pos(' ', U) = 0) and (Pos(#10, U) = 0) and (Pos(#13, U) = 0) and (Pos(#9, U) = 0);
end;

function ReadText(const F: string; MaxLen: Int64): string;
var
  fs: TFileStream;
begin
  Result := '';
  try
    fs := TFileStream.Create(F, fmOpenRead or fmShareDenyNone);
    try
      if (fs.Size <= 0) or (fs.Size > MaxLen) then
        Exit;
      SetLength(Result, fs.Size);
      fs.ReadBuffer(Result[1], fs.Size);
    finally
      fs.Free;
    end;
  except
    Result := '';
  end;
end;

function InboxPut(const Url, Rule: string; Show: Boolean; const Page, Media, UA: string): string;
var
  o: TJSONObject;
  tmp, s: string;
  fs: TFileStream;
begin
  Result := '';
  if not ForceDirectories(InboxDir) then
    Exit;
  o := TJSONObject.Create;
  try
    if Show then
    begin
      o.Add('show', True);
      o.Add('page', Page);
    end
    else
    begin
      o.Add('url', Url);
      o.Add('rule', Rule);
      if Media <> '' then
      begin
        o.Add('media', Media);
        o.Add('ua', UA);
      end;
    end;
    o.Add('from', 'browser');   {noi18n}
    s := o.AsJSON;
  finally
    o.Free;
  end;
  Result := InboxDir + FormatDateTime('yyyymmdd-hhnnsszzz', Now) + '-' + IntToStr(Random(1000000)) + '.json';
  tmp := Result + '.tmp';
  try
    fs := TFileStream.Create(tmp, fmCreate);
    try
      fs.WriteBuffer(s[1], Length(s));
    finally
      fs.Free;
    end;
    if not RenameFile(tmp, Result) then
    begin
      DeleteFile(tmp);
      Result := '';
    end;
  except
    DeleteFile(tmp);
    Result := '';
  end;
end;

function InboxTake(UrlsOnly: Boolean): TInboxItems;
var
  sr: TSearchRec;
  names: TStringList;
  i: Integer;
  f, s: string;
  d: TJSONData;
  it: TInboxItem;
  keep: Boolean;
begin
  Result := nil;
  if not DirectoryExists(InboxDir) then
    Exit;
  names := TStringList.Create;
  try
    if FindFirst(InboxDir + '*.json', faAnyFile and not faDirectory, sr) = 0 then
    begin
      repeat
        // tệp quá cũ (app không chạy suốt từ lúc gửi) → bỏ
        if (Now - FileDateToDateTime(sr.Time)) * 24 > INBOX_MAX_AGE_H then
          DeleteFile(InboxDir + sr.Name)
        else
          names.Add(sr.Name);
      until FindNext(sr) <> 0;
      SysUtils.FindClose(sr);
    end;
    names.Sort;   // tên theo thời gian → đúng thứ tự gửi
    for i := 0 to names.Count - 1 do
    begin
      if Length(Result) >= 50 then
        Break;
      f := InboxDir + names[i];
      s := ReadText(f, 64 * 1024);
      it := Default(TInboxItem);
      keep := False;
      d := nil;
      try
        try
          d := JsonParse(s);
        except
          d := nil;
        end;
        if d is TJSONObject then
        begin
          it.Show := TJSONObject(d).Get('show', False);
          it.Page := TJSONObject(d).Get('page', '');
          it.Url := Trim(TJSONObject(d).Get('url', ''));
          it.Rule := TJSONObject(d).Get('rule', '');
          it.Media := Trim(TJSONObject(d).Get('media', ''));
          it.UA := Copy(TJSONObject(d).Get('ua', ''), 1, 400);
          if it.Show and UrlsOnly then
            keep := True;   // --watch: để lại cho bên mở app lần 2 tự hiểu là không có cửa sổ
        end;
      finally
        d.Free;
      end;
      if keep then
        Continue;
      DeleteFile(f);
      if it.Show or IsHttpUrl(it.Url) then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := it;
      end;
    end;
  finally
    names.Free;
  end;
end;

function InboxAddJob(const It: TInboxItem; Q: Integer; const DefRule: string): Boolean;
var
  rule: string;
  j: TJob;
begin
  Result := False;
  if It.Show or not IsHttpUrl(It.Url) or JobMgr.HasUrl(It.Url) then
    Exit;
  rule := DefRule;
  if It.Rule <> '' then
  begin
    Store.Lock;
    try
      if SameText(Store.RuleByName(It.Rule).Name, It.Rule) then
        rule := Store.RuleByName(It.Rule).Name;
    finally
      Store.Unlock;
    end;
  end;
  j := JobMgr.AddUrl(It.Url, jkVideo, TQuality(Q), rule);
  if (j <> nil) and (StartsText('https://', It.Media) or (GetEnvironmentVariable('TVA_TEST_MEDIA_HOST') <> '') and
    StartsText('http://', It.Media)) then
  begin
    JobMgr.Lock;
    j.MediaUrl := It.Media;
    j.MediaUA := It.UA;
    JobMgr.Unlock;
  end;
  JobMgr.Tick;
  Result := True;
end;

function AppSessionRunning: Boolean;
var
  f: string;
  fs: TFileStream;
begin
  f := DataDir + 'running.lock';
  if not FileExists(f) then
    Exit(False);
  // app giữ tệp ở chế độ độc quyền (Windows: chia sẻ; Unix: flock) – mở được độc quyền = không ai giữ
  try
    fs := TFileStream.Create(f, fmOpenReadWrite or fmShareExclusive);
    fs.Free;
    Result := False;
  except
    Result := True;
  end;
end;

{ ---------------------------------------------------------------- trạng thái Hàng đợi }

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

var
  GLastStatus: string = '';

procedure QueueStatusSave;
var
  arr: TJSONArray;
  o, it: TJSONObject;
  i, nRun, nWait, pass: Integer;
  j: TJob;
  s, tmp, ttl: string;
  fs: TFileStream;
begin
  arr := TJSONArray.Create;
  nRun := 0;
  nWait := 0;
  JobMgr.Lock;
  try
    for i := 0 to JobMgr.Jobs.Count - 1 do
    begin
      j := JobMgr.Job(i);
      if j.Active then
        Inc(nRun)
      else if j.State = jsQueued then
        Inc(nWait);
    end;
    // việc chưa xong trước (mới thêm trước), rồi việc đã xong gần đây
    for pass := 0 to 1 do
      for i := JobMgr.Jobs.Count - 1 downto 0 do
      begin
        if arr.Count >= QUEUE_STATUS_MAX then
          Break;
        j := JobMgr.Job(i);
        if j.Finished_ <> (pass = 1) then
          Continue;
        ttl := j.Title;
        if ttl = '' then
          ttl := j.Url;
        it := TJSONObject.Create;
        it.Add('title', ttl);
        it.Add('state', StateKey(j.State));
        it.Add('live', j.Kind = jkLive);
        if j.Pct >= 0 then
          it.Add('pct', Round(j.Pct))
        else
          it.Add('pct', -1);
        arr.Add(it);
      end;
  finally
    JobMgr.Unlock;
  end;
  o := TJSONObject.Create;
  try
    o.Add('running', nRun);
    o.Add('queued', nWait);
    o.Add('jobs', arr);
    s := o.AsJSON;
  finally
    o.Free;
  end;
  if s = GLastStatus then
    Exit;
  tmp := QueueStatusFile + '.tmp';
  try
    fs := TFileStream.Create(tmp, fmCreate);
    try
      fs.WriteBuffer(s[1], Length(s));
    finally
      fs.Free;
    end;
    if ReplaceFileSafe(tmp, QueueStatusFile) then
      GLastStatus := s;
  except
    DeleteFile(tmp);
  end;
end;

{ ---------------------------------------------------------------- chương trình nhận }

procedure UseLang;
begin
  if (KitNativeLang = 'vi') or (KitNativeLang = 'en') then
    I18nInit(KitNativeLang)
  else
    I18nInit(Store.Settings.Lang);
end;

function StateLabel(const K: string; Live: Boolean): string;
begin
  if K = 'queued' then Result := _('Đang chờ')
  else if K = 'running' then
  begin
    if Live then Result := _('Đang ghi live') else Result := _('Đang tải');
  end
  else if K = 'waiting' then Result := _('Chờ live nối lại')
  else if K = 'processing' then Result := _('Đang xử lý')
  else if K = 'uploading' then Result := _('Đang tải lên YouTube')
  else if K = 'done' then Result := _('Xong')
  else if K = 'failed' then Result := _('Lỗi')
  else if K = 'stopped' then Result := _('Đã dừng')
  else Result := _('Bỏ qua');
end;

{ đọc queue-status.json – nil nếu chưa có }
function LoadStatus: TJSONObject;
var
  d: TJSONData;
begin
  Result := nil;
  try
    d := JsonParse(ReadText(QueueStatusFile, 1024 * 1024));
  except
    d := nil;
  end;
  if d is TJSONObject then
    Result := TJSONObject(d)
  else
    d.Free;
end;

function OpenParams(const Page: string): TJSONObject;
begin
  Result := TJSONObject.Create(['page', Page]);
end;

function DoDownload(P: TJSONObject; out ErrCode, ErrMsg: string): TJSONData;
var
  u, rule, f, media: string;
  res: TJSONObject;
  running, launched: Boolean;
  kf: TKitFound;
begin
  Result := nil;
  u := Trim(P.Get('value', ''));
  if u = '' then
    u := Trim(P.Get('url', ''));
  if not IsHttpUrl(u) then
  begin
    ErrCode := 'bad_params';
    ErrMsg := _('Chỉ nhận link http(s).');
    Exit;
  end;
  rule := Trim(P.Get('rule', ''));
  if (rule <> '') and not SameText(Store.RuleByName(rule).Name, rule) then
  begin
    ErrCode := 'bad_params';
    ErrMsg := Format(_('Không có quy tắc "%s".'), [rule]);
    Exit;
  end;
  // extension (bấm trên trang TikTok): link file video trình phát đang dùng – chỉ https, app tự kiểm máy chủ TikTok khi dùng
  media := Trim(P.Get('media', ''));
  if not (StartsText('https://', media) or (GetEnvironmentVariable('TVA_TEST_MEDIA_HOST') <> '') and StartsText('http://', media)) or
    (Length(media) > 4000) then
    media := '';
  f := InboxPut(u, rule, False, '', media, Copy(P.Get('ua', ''), 1, 400));
  if f = '' then
  begin
    ErrCode := 'internal';
    ErrMsg := _('Không ghi được vào thư mục dữ liệu của tVideoAuto.');
    Exit;
  end;
  running := AppSessionRunning;
  launched := False;
  if not running then
  begin
    if GetEnvironmentVariable('TVA_TEST_NOLAUNCH') = '' then   // kiểm thử: không mở app giao diện thật
    begin
      kf := KitFind('tva');   {noi18n}
      launched := kf.Ok and KitNativeLaunch(kf, ['--page', 'queue']);   {noi18n}
    end;
  end;
  if running or launched then
    res := KitResult(_('Đã gửi sang tVideoAuto'), IfThen(running, _('tVideoAuto đang chạy – link vào Hàng đợi tải trong giây lát.'),
      _('Đang mở tVideoAuto – link sẽ vào Hàng đợi tải.')), 'ok')
  else
    res := KitResult(_('Đã gửi sang tVideoAuto'), _('Link đã lưu – mở tVideoAuto để bắt đầu tải.'), 'warn');
  KitResultRow(res, 'URL', u);
  if rule <> '' then
    KitResultRow(res, _('Quy tắc'), rule);
  KitResultText(res, _(RightsNote));
  KitResultButton(res, _('Mở tVideoAuto'), 'tkit.open', OpenParams('queue'));   {noi18n}
  Result := res;
end;

function DoQueue(P: TJSONObject; out ErrCode, ErrMsg: string): TJSONData;
var
  st, it: TJSONObject;
  jobs: TJSONArray;
  res: TJSONObject;
  i, nRun, nWait, pct: Integer;
  run: Boolean;
  v: string;
begin
  run := AppSessionRunning;
  st := LoadStatus;
  try
    nRun := 0;
    nWait := 0;
    jobs := nil;
    if st <> nil then
    begin
      nRun := st.Get('running', 0);
      nWait := st.Get('queued', 0);
      if st.Find('jobs') is TJSONArray then
        jobs := st.Arrays['jobs'];
    end;
    if not run then
      res := KitResult(_('Hàng đợi tVideoAuto'), _('tVideoAuto chưa chạy – danh sách lần mở trước.'), 'info')
    else if nRun + nWait > 0 then
      res := KitResult(_('Hàng đợi tVideoAuto'), Format(_('Đang tải %d · chờ %d'), [nRun, nWait]), 'ok')
    else
      res := KitResult(_('Hàng đợi tVideoAuto'), _('Không có tải nào'), 'ok');
    if (jobs = nil) or (jobs.Count = 0) then
      KitResultText(res, _('Hàng đợi trống.'))
    else
      for i := 0 to Min(jobs.Count, QUEUE_STATUS_MAX) - 1 do
        if jobs.Items[i] is TJSONObject then
        begin
          it := TJSONObject(jobs.Items[i]);
          v := StateLabel(it.Get('state', ''), it.Get('live', False));
          pct := it.Get('pct', -1);
          if (pct >= 0) and (it.Get('state', '') <> 'done') then
            v := Format('%d%% · %s', [pct, v]);
          KitResultRow(res, it.Get('title', ''), v);
        end;
  finally
    st.Free;
  end;
  KitResultButton(res, _('Mở Hàng đợi'), 'tkit.open', OpenParams('queue'));   {noi18n}
  Result := res;
end;

function DoStatus: TJSONData;
var
  lines: TJSONArray;
  st: TJSONObject;
  nRun, nWait: Integer;
  badge: string;
begin
  lines := TJSONArray.Create;
  badge := '';
  st := LoadStatus;
  try
    nRun := 0;
    nWait := 0;
    if st <> nil then
    begin
      nRun := st.Get('running', 0);
      nWait := st.Get('queued', 0);
    end;
    if not AppSessionRunning then
      lines.Add(TJSONObject.Create(['icon', 'power', 'level', 'info', 'text', _('tVideoAuto chưa chạy')]))
    else if nRun + nWait > 0 then
    begin
      lines.Add(TJSONObject.Create(['icon', 'download', 'level', 'ok', 'text', Format(_('Đang tải %d · chờ %d'), [nRun, nWait])]));
      if nRun > 0 then
        badge := IntToStr(Min(nRun, 99));
    end
    else
      lines.Add(TJSONObject.Create(['icon', 'check', 'level', 'ok', 'text', _('Không có tải nào')]));
  finally
    st.Free;
  end;
  Result := TJSONObject.Create(['lines', lines, 'badge', badge]);
end;

procedure Hello(H: TJSONObject);
var
  pg, ac: TJSONArray;
  i: Integer;
begin
  UseLang;
  pg := TJSONArray.Create;
  for i := 0 to High(TVA_PAGES) do
    pg.Add(TJSONObject.Create(['id', TVA_PAGES[i], 'label', TvaPageLabel(i)]));
  H.Add('pages', pg);
  ac := TJSONArray.Create;
  ac.Add(KitAction('tva.download', _('Tải bằng tVideoAuto'), 'download', 'link,video,page', 'url', 'action'));   {noi18n}
  ac.Add(KitAction('tva.queue', _('Hàng đợi tải'), 'list', 'popup', 'any', 'read'));   {noi18n}
  H.Add('actions', ac);
  H.Add('pro', ProActive);
  H.Add('update', IfThen(KitCompareVersions(Store.Settings.UpdLatest, AppVersion) > 0, Store.Settings.UpdLatest, ''));
  H.Add('page', AppUrl);
end;

function Handler(const Method: string; Params: TJSONObject; out ErrCode, ErrMsg: string): TJSONData;
begin
  UseLang;
  ErrCode := '';
  ErrMsg := '';
  if Method = 'tva.download' then
    Result := DoDownload(Params, ErrCode, ErrMsg)
  else if Method = 'tva.queue' then
    Result := DoQueue(Params, ErrCode, ErrMsg)
  else if Method = 'tkit.status' then
    Result := DoStatus
  else
  begin
    Result := nil;
    ErrCode := 'unknown_method';
  end;
end;

procedure NativeHostRun;
begin
  Store.Load;
  I18nInit(Store.Settings.Lang);
  KitLinkInit;
  KitNativeHostRun('tva', AppVersion, TVA_CAPS, TVA_PAGES, @Hello, @Handler);   {noi18n}
end;

end.
