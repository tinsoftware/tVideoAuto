unit tva_ytquota;

{ Đếm lượt tải lên YouTube & hạn mức theo khoá Google (Client ID + Client Secret = một dự án Google Cloud).

  - Hạn mức YouTube Data API tính theo DỰ ÁN, đặt lại lúc 0h giờ Thái Bình Dương (America/Los_Angeles). Google không có API
    đọc hạn mức còn lại bằng quyền tải lên (chỉ xem được ở trang Quotas của Google Cloud) → tVideoAuto tự đếm: mỗi lần tải lên xong / bị từ chối ghi `DataDir/yt-uploads.csv` và báo về
    bộ đếm dùng chung `POST <TVA_YTQ_BASE>/api/v1/ytq` (web/src/ytq.js) – một khoá chạy trên nhiều máy vẫn ra một tổng.
    Máy chủ chỉ nhận mã băm SHA-256 của "client_id|client_secret" (không đoán ngược được khoá), kèm ID + tên kênh, tên máy.
  - Không gọi được máy chủ / tắt đồng bộ (`Settings.YtQuotaSync`) → đếm theo nhật ký trên máy này.
  - Số video tối đa / ngày = hạn mức "Video Uploads per day" của dự án (Google Cloud › YouTube Data API v3 › Quotas & System
    Limits; mặc định 100) do người dùng nhập (`Settings.YtDailyMax`) – Google cấp thêm thì tăng số này. Chỉ chặn tải lên khi Google THẬT SỰ báo hết (quotaExceeded – dự án; uploadLimitExceeded –
    kênh) cho tới giờ đặt lại; số ước tính chỉ dùng để cảnh báo. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, tva_gcquota;

type
  TYtqChannel = record
    Id, Name: string;
    N: Integer;          // số video tải lên hôm nay (mọi máy)
    Last: TDateTime;     // lần tải lên gần nhất (giờ máy), 0 = chưa
    Limited: Boolean;    // kênh đã hết lượt tải lên trong ngày (uploadLimitExceeded)
  end;

  TYtqState = record
    Synced: Boolean;     // số liệu từ bộ đếm dùng chung (False = chỉ máy này)
    Day: string;         // ngày theo giờ Thái Bình Dương (yyyy-mm-dd)
    ResetAt: TDateTime;  // giờ đặt lại hạn mức (giờ máy)
    Total: Integer;      // video đã tải lên hôm nay của cả dự án
    Max: Integer;        // ước tính tối đa / ngày
    QuotaHit: Boolean;   // Google đã báo hết hạn mức dự án hôm nay
    Channels: array of TYtqChannel;
    Machines: string;    // "máy-a: 3 · máy-b: 2"
    Days: string;        // "12-12: 6 · 13-12: 2" (8 ngày gần nhất)
    GConnected: Boolean; // đã kết nối Google Cloud (đọc hạn mức thật – tva_gcquota)
    G: TGcQuota;         // số Google báo (G.Ok) – khi có thì Max = Video Uploads per day, Total ≥ số Google
  end;

{ khoá bộ đếm: SHA-256 hex của "client_id|client_secret"; '' khi chưa nhập khoá Google }
function YtqKey: string;
{ ngày giờ Thái Bình Dương của thời điểm UTC + giờ đặt lại (UTC) }
function YtqPtDay(Utc: TDateTime; out ResetUtc: TDateTime): string;
{ tình trạng hôm nay (nhớ 60 s; Force = hỏi lại máy chủ) }
function YtqState(Force: Boolean = False): TYtqState;
{ giao diện: bản đã có trong bộ nhớ (không gọi mạng); False khi chưa có }
function YtqCached(out St: TYtqState): Boolean;
{ giao diện: hỏi lại bộ đếm trong luồng nền (xong thì YtqCached có số mới, YtqVersion tăng) }
procedure YtqRefreshAsync;
function YtqVersion: Integer;
{ ghi một sự kiện tải lên: ok | quota | limit }
procedure YtqReport(const Ev, ChannelId, ChannelName, VideoId: string);
{ trước khi tải lên: False + Err khi dự án / kênh đã bị Google chặn hôm nay }
function YtqCanUpload(const ChannelId: string; out Err: string): Boolean;
{ sau khi tải lên xong: câu cảnh báo khi gần hết / vượt số ước tính ('' = còn nhiều) }
function YtqWarning: string;
{ "Hôm nay: 9 / 100 video · còn 91 · đặt lại lúc 15:00" }
function YtqSummary(const St: TYtqState): string;
{ "Hạn mức tự mở lại lúc 15:00 (giờ máy); file vẫn giữ trên máy – tải lên lại từ Lịch sử." }
{ giờ máy để tự tải lên lại video bị từ chối vì hết hạn mức: giờ đặt lại + 10 phút (không biết → 1 giờ nữa) }
function YtqRetryTime: TDateTime;
function YtqResetNote: string;
function YtqLogFile: string;
{ đọc lại số Google Cloud ngay lần tới (sau khi kết nối / ngắt) }
procedure YtqGoogleReset;

implementation

uses
  DateUtils, StrUtils, Math, fpjson, jsonparser, {$IFDEF UNIX}Unix,{$ENDIF}
  tva_sys, tva_model, tva_i18n, tkit_sha256, tva_youtube;

var
  GLock: TRTLCriticalSection;
  GCache: TYtqState;
  GCacheAt: QWord = 0;
  GCacheKey: string = '';
  GVersion: Integer = 0;
  GBusy: Boolean = False;

function DailyMax: Integer; forward;

var
  GGc: TGcQuota;
  GGcAt: QWord = 0;

{ gắn số liệu Google Cloud (nếu đã kết nối) vào St: Fetch = đọc lại khi số cũ quá 5 phút (mạng) }
procedure ApplyG(var St: TYtqState; Fetch: Boolean);
var
  g: TGcQuota;
  need: Boolean;
begin
  St.GConnected := GcConnected;
  if not St.GConnected then
    Exit;
  EnterCriticalSection(GLock);
  try
    g := GGc;
    need := Fetch and ((GGcAt = 0) or (GetTickCount64 - GGcAt > 5 * 60000));
  finally
    LeaveCriticalSection(GLock);
  end;
  if need then
  begin
    g := GcFetch;
    EnterCriticalSection(GLock);
    try
      GGc := g;
      GGcAt := GetTickCount64;
      Inc(GVersion);   // giao diện vẽ lại với số Google mới
    finally
      LeaveCriticalSection(GLock);
    end;
  end;
  St.G := g;
  if g.Ok then
  begin
    if g.UploadsMax > 0 then
      St.Max := g.UploadsMax;
    if g.Uploads > St.Total then
      St.Total := g.Uploads;   // Google tính cả video tải lên bằng công cụ khác
  end;
end;

{ đọc lại số Google ngay lần tới (sau khi kết nối / bấm Làm mới) }
procedure YtqGoogleReset;
begin
  EnterCriticalSection(GLock);
  GGcAt := 0;
  LeaveCriticalSection(GLock);
end;

type
  TYtqThread = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure TYtqThread.Execute;
begin
  try
    YtqState(True);
  except
  end;
  EnterCriticalSection(GLock);
  GBusy := False;
  Inc(GVersion);
  LeaveCriticalSection(GLock);
end;

function YtqCached(out St: TYtqState): Boolean;
begin
  EnterCriticalSection(GLock);
  try
    Result := GCacheAt > 0;
    St := GCache;
  finally
    LeaveCriticalSection(GLock);
  end;
  if Result then
  begin
    St.Max := DailyMax;
    ApplyG(St, False);
  end;
end;

procedure YtqRefreshAsync;
var
  t: TYtqThread;
begin
  EnterCriticalSection(GLock);
  try
    if GBusy then
      Exit;
    GBusy := True;
  finally
    LeaveCriticalSection(GLock);
  end;
  t := TYtqThread.Create(True);
  t.FreeOnTerminate := True;
  t.Start;
end;

function YtqVersion: Integer;
begin
  EnterCriticalSection(GLock);
  Result := GVersion;
  LeaveCriticalSection(GLock);
end;

function YtqLogFile: string;
begin
  Result := DataDir + 'yt-uploads.csv';
end;

function YtqKey: string;
var
  id, sec: string;
begin
  Store.Lock;
  try
    id := Trim(Store.Settings.GoogleClientId);
    sec := Trim(Store.Settings.GoogleClientSecret);
  finally
    Store.Unlock;
  end;
  if (id = '') or (sec = '') then
    Exit('');
  Result := LowerCase(Sha256String(id + '|' + sec));
end;

function MachineName: string;
begin
  {$IFDEF WINDOWS}
  Result := GetEnvironmentVariable('COMPUTERNAME');
  {$ELSE}
  Result := GetHostName;
  {$ENDIF}
  if Result = '' then
    Result := '?';
end;

{ Chủ nhật thứ N của tháng (N = 1, 2) }
function NthSunday(Y, M, N: Word): TDateTime;
var
  d: TDateTime;
begin
  d := EncodeDate(Y, M, 1);
  while DayOfTheWeek(d) <> 7 do
    d := d + 1;
  Result := d + 7 * (N - 1);
end;

function PtOffsetHours(Utc: TDateTime): Integer;
var
  y: Word;
  dstStart, dstEnd: TDateTime;
begin
  // giờ mùa hè Mỹ: 2h sáng Chủ nhật thứ 2 tháng 3 (10:00 UTC) → 2h sáng Chủ nhật đầu tháng 11 (09:00 UTC)
  y := YearOf(Utc);
  dstStart := NthSunday(y, 3, 2) + EncodeTime(10, 0, 0, 0);
  dstEnd := NthSunday(y, 11, 1) + EncodeTime(9, 0, 0, 0);
  if (Utc >= dstStart) and (Utc < dstEnd) then
    Result := -7
  else
    Result := -8;
end;

function YtqPtDay(Utc: TDateTime; out ResetUtc: TDateTime): string;
var
  pt: TDateTime;
begin
  pt := IncHour(Utc, PtOffsetHours(Utc));
  Result := FormatDateTime('yyyy"-"mm"-"dd', pt);
  ResetUtc := IncHour(DateOf(pt) + 1, -PtOffsetHours(IncHour(DateOf(pt) + 1, 8)));
end;

function UtcNow: TDateTime;
begin
  Result := LocalTimeToUniversal(Now);
end;

function IsoToLocal(const S: string): TDateTime;
var
  d: TDateTime;
begin
  Result := 0;
  if Length(S) < 19 then
    Exit;
  try
    d := EncodeDate(StrToInt(Copy(S, 1, 4)), StrToInt(Copy(S, 6, 2)), StrToInt(Copy(S, 9, 2))) +
      EncodeTime(StrToInt(Copy(S, 12, 2)), StrToInt(Copy(S, 15, 2)), StrToInt(Copy(S, 18, 2)), 0);
    Result := UniversalTimeToLocal(d);
  except
    Result := 0;
  end;
end;

function YtqBase: string;
begin
  Result := GetEnvironmentVariable('TVA_YTQ_BASE');
  if Result = '' then
    Result := 'https://tvideoauto.tinsoftware.net';
  while EndsStr('/', Result) do
    SetLength(Result, Length(Result) - 1);
end;

function SyncOn: Boolean;
begin
  Store.Lock;
  try
    Result := Store.Settings.YtQuotaSync;
  finally
    Store.Unlock;
  end;
end;

function DailyMax: Integer;
begin
  Store.Lock;
  try
    Result := Max(1, Store.Settings.YtDailyMax);
  finally
    Store.Unlock;
  end;
end;

{ gọi bộ đếm dùng chung; nil khi lỗi. Khoá gửi qua tệp tiêu đề (không lộ trên dòng lệnh). }
function Remote(const Key: string; Body: TJSONObject): TJSONObject;
var
  hdr, bodyFn: string;
  d: TJSONData;
  code: Integer;
  resp: string;
begin
  Result := nil;
  hdr := DataDir + 'ytq-hdr-' + RandomToken(6) + '.txt';
  bodyFn := DataDir + 'ytq-body-' + RandomToken(6) + '.json';
  try
    WriteSecretFile(hdr, 'Authorization: Bearer ' + Key);
    WriteSecretFile(bodyFn, Body.AsJSON);
    d := CurlJson(['--max-time', '8', '-X', 'POST', '-H', '@' + hdr, '-H', 'Content-Type: application/json',
      '--data-binary', '@' + bodyFn, YtqBase + '/api/v1/ytq'], code, resp);
    if (code = 200) and (d is TJSONObject) then
      Result := TJSONObject(d)
    else
      d.Free;
  finally
    DeleteFile(hdr);
    DeleteFile(bodyFn);
  end;
end;

procedure AddChannel(var St: TYtqState; const Id, Name: string; N: Integer; Last: TDateTime; Limited: Boolean);
var
  i: Integer;
begin
  for i := 0 to High(St.Channels) do
    if St.Channels[i].Id = Id then
    begin
      Inc(St.Channels[i].N, N);
      if Last > St.Channels[i].Last then
        St.Channels[i].Last := Last;
      St.Channels[i].Limited := St.Channels[i].Limited or Limited;
      if (St.Channels[i].Name = '') and (Name <> '') then
        St.Channels[i].Name := Name;
      Exit;
    end;
  i := Length(St.Channels);
  SetLength(St.Channels, i + 1);
  St.Channels[i].Id := Id;
  St.Channels[i].Name := Name;
  St.Channels[i].N := N;
  St.Channels[i].Last := Last;
  St.Channels[i].Limited := Limited;
end;

function FromRemote(O: TJSONObject): TYtqState;
var
  ch, m, days: TJSONObject;
  c: TJSONObject;
  i: Integer;
begin
  Result := Default(TYtqState);
  Result.Synced := True;
  Result.Day := O.Get('day', '');
  Result.ResetAt := IsoToLocal(O.Get('resetAt', ''));
  Result.Total := O.Get('total', 0);
  Result.QuotaHit := O.Get('quota', '') <> '';
  ch := O.Find('ch', jtObject) as TJSONObject;
  if ch <> nil then
    for i := 0 to ch.Count - 1 do
      if ch.Items[i] is TJSONObject then
      begin
        c := TJSONObject(ch.Items[i]);
        AddChannel(Result, ch.Names[i], c.Get('name', ''), c.Get('n', 0), IsoToLocal(c.Get('last', '')),
          c.Get('limit', '') <> '');
      end;
  m := O.Find('m', jtObject) as TJSONObject;
  if m <> nil then
    for i := 0 to m.Count - 1 do
      Result.Machines := Result.Machines + IfThen(Result.Machines <> '', ' · ', '') + m.Names[i] + ': ' + m.Items[i].AsString;
  days := O.Find('days', jtObject) as TJSONObject;
  if days <> nil then
    for i := 0 to days.Count - 1 do
      Result.Days := Result.Days + IfThen(Result.Days <> '', ' · ', '') +
        Copy(days.Names[i], 9, 2) + '-' + Copy(days.Names[i], 6, 2) + ': ' + days.Items[i].AsString;
end;

{ nhật ký trên máy: time_utc;day_pt;key8;event;channel_id;channel;video_id }
function FromLocal(const Key: string): TYtqState;
var
  sl: TStringList;
  f: TStringArray;
  i: Integer;
  r: TDateTime;
begin
  Result := Default(TYtqState);
  Result.Day := YtqPtDay(UtcNow, r);
  Result.ResetAt := UniversalTimeToLocal(r);
  if not FileExists(YtqLogFile) then
    Exit;
  sl := TStringList.Create;
  try
    try
      sl.LoadFromFile(YtqLogFile);
    except
      Exit;
    end;
    for i := 1 to sl.Count - 1 do
    begin
      f := sl[i].Split([';']);
      if (Length(f) < 7) or (f[1] <> Result.Day) or (f[2] <> Copy(Key, 1, 8)) then
        Continue;
      if f[3] = 'ok' then
      begin
        Inc(Result.Total);
        AddChannel(Result, f[4], f[5], 1, IsoToLocal(f[0]), False);
      end
      else if f[3] = 'quota' then
        Result.QuotaHit := True
      else if f[3] = 'limit' then
        AddChannel(Result, f[4], f[5], 0, 0, True);
    end;
  finally
    sl.Free;
  end;
  Result.Machines := MachineName + ': ' + IntToStr(Result.Total);
end;

function YtqState(Force: Boolean): TYtqState;
var
  key: string;
  o, b: TJSONObject;
  hit: Boolean;
begin
  key := YtqKey;
  EnterCriticalSection(GLock);
  try
    hit := not Force and (GCacheKey = key) and (GCacheAt > 0) and (GetTickCount64 - GCacheAt < 60000);
    if hit then
    begin
      Result := GCache;
      Result.Max := DailyMax;
    end;
  finally
    LeaveCriticalSection(GLock);
  end;
  if hit then
  begin
    ApplyG(Result, True);   // số Google: đọc lại khi cũ quá 5 phút
    Exit;
  end;
  if Force then
    YtqGoogleReset;
  o := nil;
  if (key <> '') and SyncOn then
  begin
    b := TJSONObject.Create;
    try
      o := Remote(key, b);
    finally
      b.Free;
    end;
  end;
  if o <> nil then
    try
      Result := FromRemote(o);
    finally
      o.Free;
    end
  else
    Result := FromLocal(key);
  Result.Max := DailyMax;
  EnterCriticalSection(GLock);
  try
    GCache := Result;
    GCacheAt := GetTickCount64;
    GCacheKey := key;
    Inc(GVersion);
  finally
    LeaveCriticalSection(GLock);
  end;
  ApplyG(Result, True);   // bộ nhớ đệm giữ số tự đếm; số Google gắn lúc đọc (ApplyG)
end;

procedure YtqReport(const Ev, ChannelId, ChannelName, VideoId: string);
var
  key, day, line: string;
  r: TDateTime;
  b, o: TJSONObject;
  sl: TStringList;
begin
  key := YtqKey;
  day := YtqPtDay(UtcNow, r);
  line := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', UtcNow) + ';' + day + ';' + Copy(key, 1, 8) + ';' + Ev + ';' +
    ChannelId + ';' + StringReplace(ChannelName, ';', ',', [rfReplaceAll]) + ';' + VideoId;
  EnterCriticalSection(GLock);
  try
    sl := TStringList.Create;
    try
      if FileExists(YtqLogFile) then
        sl.LoadFromFile(YtqLogFile)
      else
        sl.Add('time_utc;day_pt;key;event;channel_id;channel;video_id');   {noi18n}
      sl.Add(line);
      // giữ 5.000 dòng gần nhất
      while sl.Count > 5001 do
        sl.Delete(1);
      sl.SaveToFile(YtqLogFile);
    finally
      sl.Free;
    end;
    GCacheAt := 0;   // hỏi lại lần sau
  finally
    LeaveCriticalSection(GLock);
  end;
  if (key = '') or not SyncOn then
    Exit;
  b := TJSONObject.Create;
  try
    b.Add('ev', Ev);
    b.Add('ch', ChannelId);
    b.Add('chn', ChannelName);
    b.Add('m', MachineName);
    b.Add('v', VideoId);
    o := Remote(key, b);
    if o <> nil then
      try
        EnterCriticalSection(GLock);
        try
          GCache := FromRemote(o);
          GCacheAt := GetTickCount64;
          GCacheKey := key;
          Inc(GVersion);
        finally
          LeaveCriticalSection(GLock);
        end;
      finally
        o.Free;
      end;
  finally
    b.Free;
  end;
end;

function ResetText(const St: TYtqState): string;
begin
  if St.ResetAt = 0 then
    Exit('');
  if DateOf(St.ResetAt) = Date then
    Result := FormatDateTime('hh":"nn', St.ResetAt)
  else
    Result := FormatDateTime('hh":"nn dd"/"mm', St.ResetAt);
end;

function YtqCanUpload(const ChannelId: string; out Err: string): Boolean;
var
  st: TYtqState;
  c: TYtqChannel;
begin
  Err := '';
  st := YtqState;
  if st.QuotaHit then
  begin
    Err := Format(_('Dự án Google đã hết hạn mức tải lên YouTube hôm nay – mở lại lúc %s (giờ máy). Video vẫn giữ trên máy, tự tải lên lại sau giờ đó.'),
      [ResetText(st)]);
    Exit(False);
  end;
  for c in st.Channels do
    if (c.Id = ChannelId) and c.Limited then
    begin
      Err := Format(_('Kênh %s đã hết lượt tải lên trong ngày của YouTube – mở lại lúc %s (giờ máy). Video vẫn giữ trên máy, tự tải lên lại sau giờ đó.'),
        [IfThen(c.Name <> '', c.Name, ChannelId), ResetText(st)]);
      Exit(False);
    end;
  Result := True;
end;

function YtqRetryTime: TDateTime;
var
  st: TYtqState;
begin
  // 10 phút sau giờ đặt lại (0h giờ Thái Bình Dương) – đồng hồ máy lệch vài phút vẫn qua ngày mới của Google
  st := YtqState;
  if st.ResetAt > Now then
    Result := st.ResetAt + EncodeTime(0, 10, 0, 0)
  else
    Result := Now + EncodeTime(1, 0, 0, 0);
end;

function YtqResetNote: string;
begin
  Result := Format(_('Mở lại lúc %s (giờ máy); video vẫn giữ trên máy, tự tải lên lại sau giờ đó.'), [ResetText(YtqState)]);
end;

function Num(V: Int64): string;
begin
  Result := FormatFloat('#,##0', V);
end;

function YtqWarning: string;
var
  st: TYtqState;
begin
  Result := '';
  st := YtqState;
  if st.Total >= st.Max then
    Result := Format(_('YouTube: hôm nay đã tải lên %d video – đạt hạn mức %d video / ngày của dự án Google. Các video sau có thể bị từ chối tới %s.'),
      [st.Total, st.Max, ResetText(st)])
  else if st.Max - st.Total <= Max(1, st.Max div 10) then   // còn ≤ 10%
    Result := Format(_('YouTube: hôm nay đã tải lên %d / %d video – sắp hết hạn mức của dự án Google (đặt lại lúc %s).'),
      [st.Total, st.Max, ResetText(st)])
  else if st.G.Ok and (st.G.QueriesMax > 0) and (st.G.Queries >= st.G.QueriesMax * 9 div 10) then
    Result := Format(_('YouTube: dự án Google đã dùng %s / %s truy vấn hôm nay – sắp hết (đặt lại lúc %s).'),
      [Num(st.G.Queries), Num(st.G.QueriesMax), ResetText(st)]);
end;

function YtqSummary(const St: TYtqState): string;
begin
  if St.G.Ok and (St.G.UploadsMax > 0) and not St.QuotaHit then
  begin
    // số thật Google báo (Quotas & System Limits) – trễ vài phút
    Result := Format(_('Theo Google (lúc %s): hôm nay đã tải lên %s / %s video · còn %s · đặt lại lúc %s (0h giờ Thái Bình Dương).'),
      [FormatDateTime('hh":"nn', St.G.At), Num(St.G.Uploads), Num(St.G.UploadsMax), Num(Max(0, St.G.UploadsMax - St.G.Uploads)),
      ResetText(St)]);
    if St.G.QueriesMax > 0 then
      Result := Result + ' ' + Format(_('Truy vấn: %s / %s.'), [Num(St.G.Queries), Num(St.G.QueriesMax)]);
    if St.Total > St.G.Uploads then
      Result := Result + ' ' + Format(_('tVideoAuto đã đếm %d (Google ghi số trễ vài phút).'), [St.Total]);
    Exit;
  end;
  if St.QuotaHit then
    Result := Format(_('Hôm nay: %d video – Google đã báo HẾT hạn mức, tự mở lại lúc %s.'), [St.Total, ResetText(St)])
  else
    Result := Format(_('Hôm nay: %d / %d video · còn %d · đặt lại lúc %s (0h giờ Thái Bình Dương).'),
      [St.Total, St.Max, Max(0, St.Max - St.Total), ResetText(St)]);
  if St.Synced then
    Result := Result + ' ' + _('Tính chung mọi máy dùng khoá này.')
  else
    Result := Result + ' ' + _('Chỉ tính máy này (chưa đồng bộ được).');
  if St.GConnected and not St.G.Ok and (St.G.Err <> '') then
    Result := Result + LineEnding + _('Google Cloud:') + ' ' + St.G.Err;
end;

initialization
  InitCriticalSection(GLock);

finalization
  DoneCriticalSection(GLock);

end.
