unit tva_gcquota;

{ Đọc hạn mức YouTube Data API THẬT của dự án Google Cloud – đúng số ở Google Cloud › YouTube Data API v3 › Quotas & System
  Limits ("Video Uploads per day", "Queries per day": Current usage / Value).

  - Quyền tải lên YouTube không đọc được hạn mức → người dùng kết nối thêm một tài khoản Google có quyền xem dự án (chủ dự án,
    hoặc vai trò Monitoring Viewer) với quyền chỉ đọc `monitoring.read`, cùng Client ID / Secret của tVideoAuto.
  - Số liệu lấy từ Cloud Monitoring API (dự án phải BẬT monitoring.googleapis.com – `GcEnableApiUrl`):
      serviceruntime.googleapis.com/quota/rate/net_usage – lượt dùng, cộng từ 0h giờ Thái Bình Dương tới giờ;
      serviceruntime.googleapis.com/quota/limit            – giới hạn (limit_name …PerDay…).
    Nhóm theo nhãn quota_metric: chứa "upload" = Video Uploads; ".../default" = Queries (đơn vị truy vấn).
    Google ghi số liệu trễ vài phút – số trong app có thể thấp hơn trang Quotas một chút.
  - Số dự án = phần đầu Client ID ("123456789-xxx.apps.googleusercontent.com").
  - Lưu: DataDir/gcloud-quota.json {email, refresh (mã hoá như tài khoản YouTube), connected}.
  - Thử nghiệm: TVA_GMON_BASE thay https://monitoring.googleapis.com, TVA_GOOGLE_TOKEN_URL thay máy chủ cấp mã (tests/e2e.sh). }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

type
  TGcQuota = record
    Ok: Boolean;            // đọc được từ Google
    At: TDateTime;          // lúc đọc (giờ máy)
    Uploads: Int64;         // Video Uploads hôm nay
    UploadsMax: Int64;      // Video Uploads per day (0 = Google chưa có số)
    Queries: Int64;         // Queries hôm nay (đơn vị)
    QueriesMax: Int64;      // Queries per day (0 = chưa có)
    Detail: string;         // mọi dòng hạn mức đọc được (mỗi dòng "quota_metric · tên giới hạn: dùng / giới hạn")
    Err: string;            // lỗi lần đọc gần nhất (Ok = False)
  end;

{ số dự án Google lấy từ Client ID; '' khi chưa nhập / không đúng dạng }
function GcProject: string;
function GcConnected: Boolean;
{ email tài khoản đã kết nối ('' nếu Google không trả về) }
function GcAccount: string;
{ đăng nhập (mở trình duyệt, chặn tới khi xong) – gọi từ luồng phụ }
function GcConnect(out Err: string): Boolean;
procedure GcDisconnect;
{ đọc hạn mức (mạng) – gọi từ luồng phụ }
function GcFetch: TGcQuota;
{ trang bật Cloud Monitoring API / trang Quotas của dự án }
function GcEnableApiUrl: string;
function GcQuotaPageUrl: string;

implementation

uses
  StrUtils, DateUtils, Math, fpjson, jsonparser, tva_sys, tva_model, tva_i18n, tva_youtube, tva_ytquota;

const
  GC_SCOPES = 'https://www.googleapis.com/auth/monitoring.read openid email';

function GcFile: string;
begin
  Result := DataDir + 'gcloud-quota.json';
end;

function MonBase: string;
begin
  Result := GetEnvironmentVariable('TVA_GMON_BASE');
  if Result = '' then
    Result := 'https://monitoring.googleapis.com';
end;

function GcProject: string;
var
  cid: string;
  p: Integer;
begin
  Result := '';
  Store.Lock;
  try
    cid := Trim(Store.Settings.GoogleClientId);
  finally
    Store.Unlock;
  end;
  p := Pos('-', cid);
  if (p > 1) and (StrToInt64Def(Copy(cid, 1, p - 1), -1) > 0) then
    Result := Copy(cid, 1, p - 1);
end;

function GcEnableApiUrl: string;
begin
  Result := 'https://console.cloud.google.com/apis/library/monitoring.googleapis.com' +   {noi18n}
    IfThen(GcProject <> '', '?project=' + GcProject, '');
end;

function GcQuotaPageUrl: string;
begin
  Result := 'https://console.cloud.google.com/apis/api/youtube.googleapis.com/quotas' +   {noi18n}
    IfThen(GcProject <> '', '?project=' + GcProject, '');
end;

function LoadObj: TJSONObject;
var
  sl: TStringList;
  d: TJSONData;
begin
  Result := nil;
  if not FileExists(GcFile) then
    Exit;
  sl := TStringList.Create;
  try
    try
      sl.LoadFromFile(GcFile);
      d := JsonParse(sl.Text);
    except
      d := nil;
    end;
    if d is TJSONObject then
      Result := TJSONObject(d)
    else
      d.Free;
  finally
    sl.Free;
  end;
end;

function GcConnected: Boolean;
var
  o: TJSONObject;
begin
  o := LoadObj;
  Result := (o <> nil) and (o.Get('refresh', '') <> '');
  o.Free;
end;

function GcAccount: string;
var
  o: TJSONObject;
begin
  Result := '';
  o := LoadObj;
  if o <> nil then
    Result := o.Get('email', '');
  o.Free;
end;

function GcConnect(out Err: string): Boolean;
var
  rt, at, email, hdr, resp: string;
  o: TJSONObject;
  d: TJSONData;
  code: Integer;
begin
  Result := False;
  if GcProject = '' then
  begin
    Err := _('Chưa nhập Google OAuth Client ID (Cài đặt › Tải lên & đăng).');
    Exit;
  end;
  if not GoogleSignIn(GC_SCOPES, rt, at, Err) then
    Exit;
  // email để hiện "đã kết nối …" (userinfo – quyền openid email)
  email := '';
  hdr := DataDir + 'gc-hdr-' + RandomToken(6) + '.txt';
  WriteSecretFile(hdr, 'Authorization: Bearer ' + at);
  try
    d := CurlJson(['--max-time', '10', '-H', '@' + hdr, 'https://openidconnect.googleapis.com/v1/userinfo'], code, resp);   {noi18n}
  finally
    DeleteFile(hdr);
  end;
  if (code = 200) and (d is TJSONObject) then
    email := TJSONObject(d).Get('email', '');
  d.Free;
  o := TJSONObject.Create;
  try
    o.Add('email', email);
    o.Add('refresh', Protect(rt));
    o.Add('connected', NowStamp);
    WriteSecretFile(GcFile, o.FormatJSON);
  finally
    o.Free;
  end;
  Result := True;
end;

procedure GcDisconnect;
begin
  DeleteFile(GcFile);
end;

function Rfc3339(Utc: TDateTime): string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', Utc);
end;

{ giá trị một điểm: int64Value (chuỗi) hoặc doubleValue }
function PointValue(P: TJSONObject): Int64;
var
  v: TJSONData;
begin
  Result := 0;
  v := P.Find('value');
  if not (v is TJSONObject) then
    Exit;
  if TJSONObject(v).Find('int64Value') <> nil then
    Result := StrToInt64Def(TJSONObject(v).Get('int64Value', '0'), 0)
  else if TJSONObject(v).Find('doubleValue') <> nil then
    Result := Round(TJSONObject(v).Get('doubleValue', 0.0));
end;

function Labels(Ts: TJSONObject; const Name: string): string;
var
  m, l: TJSONData;
begin
  Result := '';
  m := Ts.Find('metric');
  if m is TJSONObject then
  begin
    l := TJSONObject(m).Find('labels');
    if l is TJSONObject then
      Result := TJSONObject(l).Get(Name, '');
  end;
end;

{ timeSeries.list – các tham số đã sẵn dạng "tên=giá trị" (curl tự mã hoá URL) }
function MonList(const Token: string; const Params: array of string; out Err: string): TJSONArray;
var
  hdr, resp: string;
  args: array of string;
  i, code: Integer;
  d, ts: TJSONData;
begin
  Result := nil;
  Err := '';
  hdr := DataDir + 'gc-hdr-' + RandomToken(6) + '.txt';
  WriteSecretFile(hdr, 'Authorization: Bearer ' + Token);
  try
    args := nil;
    Insert(['--max-time', '15', '-G', '-H', '@' + hdr], args, 0);
    for i := 0 to High(Params) do
      Insert(['--data-urlencode', Params[i]], args, Length(args));
    Insert(MonBase + '/v3/projects/' + GcProject + '/timeSeries', args, Length(args));
    d := CurlJson(args, code, resp);
  finally
    DeleteFile(hdr);
  end;
  try
    if (code = 200) and (d is TJSONObject) then
    begin
      ts := TJSONObject(d).Find('timeSeries');
      if ts is TJSONArray then
        Result := TJSONArray(ts.Clone)
      else
        Result := TJSONArray.Create;   // không có số liệu (VD hôm nay chưa dùng)
    end
    else
    begin
      Err := GoogleApiError(d, code);
      if (code = 403) and ((Pos('has not been used', resp) > 0) or (Pos('is disabled', resp) > 0) or
        (Pos('SERVICE_DISABLED', resp) > 0)) then
        Err := _('Dự án chưa bật Cloud Monitoring API – bấm "Bật Cloud Monitoring API" rồi thử lại sau vài phút.')
      else if code = 403 then
        Err := _('Tài khoản đã kết nối không có quyền xem dự án này – dùng tài khoản chủ dự án hoặc cấp vai trò Monitoring Viewer.') +
          ' (' + Err + ')'
      else if code = 401 then
        Err := _('Phiên đăng nhập Google Cloud hết hạn – bấm Kết nối lại.');
    end;
  finally
    d.Free;
  end;
end;

function IsUploads(const Qm: string): Boolean;
begin
  Result := Pos('upload', LowerCase(Qm)) > 0;
end;

function IsQueries(const Qm: string): Boolean;
begin
  Result := EndsText('/default', Qm);
end;

function GcFetch: TGcQuota;
var
  o: TJSONObject;
  rt, tok, err, qm, ln, day: string;
  resetUtc, startUtc, nowUtc: TDateTime;
  secs: Int64;
  arr: TJSONArray;
  i: Integer;
  ts, pts: TJSONData;
  v: Int64;
  usage: TStringList;
begin
  Result := Default(TGcQuota);
  Result.At := Now;
  o := LoadObj;
  try
    if o = nil then
    begin
      Result.Err := _('Chưa kết nối Google Cloud.');
      Exit;
    end;
    rt := Unprotect(o.Get('refresh', ''));
  finally
    o.Free;
  end;
  if GcProject = '' then
  begin
    Result.Err := _('Chưa nhập Google OAuth Client ID (Cài đặt › Tải lên & đăng).');
    Exit;
  end;
  tok := GoogleAccessToken(rt, err);
  if tok = '' then
  begin
    Result.Err := _('Phiên đăng nhập Google Cloud hết hạn – bấm Kết nối lại.') + ' (' + err + ')';
    Exit;
  end;
  nowUtc := LocalTimeToUniversal(Now);
  day := YtqPtDay(nowUtc, resetUtc);
  startUtc := IncDay(resetUtc, -1);   // 0h giờ Thái Bình Dương hôm nay
  secs := Max(60, SecondsBetween(nowUtc, startUtc) + 60);
  usage := TStringList.Create;
  try
    // 1) lượt dùng từ 0h PT: cộng dồn net_usage theo quota_metric
    arr := MonList(tok, ['filter=metric.type="serviceruntime.googleapis.com/quota/rate/net_usage" AND ' +   {noi18n}
      'resource.type="consumer_quota" AND resource.label.service="youtube.googleapis.com"',   {noi18n}
      'interval.startTime=' + Rfc3339(startUtc), 'interval.endTime=' + Rfc3339(nowUtc),
      'aggregation.alignmentPeriod=' + IntToStr(secs) + 's', 'aggregation.perSeriesAligner=ALIGN_SUM',   {noi18n}
      'aggregation.crossSeriesReducer=REDUCE_SUM', 'aggregation.groupByFields=metric.label.quota_metric'], err);   {noi18n}
    if arr = nil then
    begin
      Result.Err := err;
      Exit;
    end;
    try
      for i := 0 to arr.Count - 1 do
      begin
        ts := arr.Items[i];
        if not (ts is TJSONObject) then
          Continue;
        qm := Labels(TJSONObject(ts), 'quota_metric');
        pts := TJSONObject(ts).Find('points');
        v := 0;
        if (pts is TJSONArray) and (TJSONArray(pts).Count > 0) and (TJSONArray(pts).Items[0] is TJSONObject) then
          v := PointValue(TJSONObject(TJSONArray(pts).Items[0]));   // điểm mới nhất = cả khoảng từ 0h PT
        usage.Values[qm] := IntToStr(v);
        if IsUploads(qm) then
          Result.Uploads := v
        else if IsQueries(qm) then
          Result.Queries := v;
      end;
    finally
      arr.Free;
    end;
    // 2) giới hạn / ngày (quota/limit, limit_name …PerDay…) – giá trị mới nhất trong 2 ngày
    arr := MonList(tok, ['filter=metric.type="serviceruntime.googleapis.com/quota/limit" AND ' +   {noi18n}
      'resource.type="consumer_quota" AND resource.label.service="youtube.googleapis.com"',   {noi18n}
      'interval.startTime=' + Rfc3339(IncDay(nowUtc, -2)), 'interval.endTime=' + Rfc3339(nowUtc),
      'aggregation.alignmentPeriod=172800s', 'aggregation.perSeriesAligner=ALIGN_MAX'], err);   {noi18n}
    if arr = nil then
    begin
      Result.Err := err;
      Exit;
    end;
    try
      for i := 0 to arr.Count - 1 do
      begin
        ts := arr.Items[i];
        if not (ts is TJSONObject) then
          Continue;
        qm := Labels(TJSONObject(ts), 'quota_metric');
        ln := Labels(TJSONObject(ts), 'limit_name');
        pts := TJSONObject(ts).Find('points');
        v := 0;
        if (pts is TJSONArray) and (TJSONArray(pts).Count > 0) and (TJSONArray(pts).Items[0] is TJSONObject) then
          v := PointValue(TJSONObject(TJSONArray(pts).Items[0]));
        if Pos('perday', LowerCase(ln)) = 0 then
          Continue;   // giới hạn / phút: số dùng là cả ngày – không so được
        Result.Detail := Result.Detail + IfThen(Result.Detail <> '', LineEnding, '') +
          Format('%s · %s: %s / %d', [qm, ln, IfThen(usage.Values[qm] <> '', usage.Values[qm], '0'), v]);
        if IsUploads(qm) then
          Result.UploadsMax := v
        else if IsQueries(qm) then
          Result.QueriesMax := v;
      end;
    finally
      arr.Free;
    end;
  finally
    usage.Free;
  end;
  Result.Ok := True;
end;

end.
