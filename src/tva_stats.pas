{ tVideoAuto – Thống kê chung mọi nền tảng (từ Lịch sử) + xuất CSV.
  Nơi đăng lấy từ Lịch sử: Upload (YouTube) + Links ("Tên|link" mỗi dòng – nền tảng nhận theo máy chủ của link: Vimeo,
  Dailymotion, Facebook, Instagram, TikTok, Telegram, PeerTube/khác → tên máy chủ; rclone / chép file → "Lưu trữ").
  Lượt xem chỉ có ở YouTube (Lịch sử yt.d1 / yt.d7 – tva_ytstats); nền tảng khác chỉ đếm số video đã đăng.
  CLI `--stats [--days N] [--csv <file>]`; giao diện: Lịch sử › Thống kê (tva_main). Không phụ thuộc LCL. }
unit tva_stats;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, tva_history;

type
  TStatPlat = record
    Name: string;
    Posted: Integer;
  end;
  TStatPlats = array of TStatPlat;

  TStatChan = record
    Name: string;
    Downloaded, Posted: Integer;
    YtN: Integer;          // số video YouTube đã đo 24 giờ
    YtSum: Int64;          // tổng lượt xem 24 giờ
  end;
  TStatChans = array of TStatChan;

  TStatTop = record
    Title, Channel, Link: string;
    Views: Int64;          // 7 ngày nếu có, không thì 24 giờ
    Is7: Boolean;
  end;
  TStatTops = array of TStatTop;

  TStats = record
    Days: Integer;         // 0 = mọi thời gian
    Downloaded: Integer;   // tải / ghi xong trong khoảng
    Posted: Integer;       // video đã lên ít nhất một nơi
    Failed: Integer;
    Plats: TStatPlats;     // nhiều video nhất trước
    Chans: TStatChans;     // nhiều video đã đăng nhất trước
    YtN1, YtN7: Integer;
    YtSum1, YtSum7: Int64;
    Top: TStatTops;        // ≤ 5 video YouTube nhiều lượt xem nhất
    Weeks: array[0..7] of Integer;   // số video đã đăng 8 tuần gần nhất (0 = tuần này)
  end;

{ nền tảng của một link đã đăng }
function StatPlatformOf(const Link: string): string;
{ Items = HistLoad (mới nhất trước); Days = 0 → mọi thời gian }
function StatsBuild(const Items: THistItems; Days: Integer; ANow: TDateTime): TStats;
{ báo cáo chữ (CLI) }
function StatsText(const St: TStats): string;
{ CSV mỗi video một dòng (UTF-8 có BOM – Excel mở đúng dấu) }
function StatsCsv(const Items: THistItems; Days: Integer; ANow: TDateTime; const FileName: string; out Err: string): Integer;

implementation

uses
  StrUtils, DateUtils, Math, tva_i18n;

function HostOf(const Link: string): string;
var
  p: Integer;
begin
  Result := LowerCase(Link);
  p := Pos('://', Result);
  if p > 0 then
    Delete(Result, 1, p + 2);
  p := Pos('/', Result);
  if p > 0 then
    SetLength(Result, p - 1);
  p := Pos('@', Result);
  if p > 0 then
    Delete(Result, 1, p);
  p := Pos(':', Result);
  if p > 0 then
    SetLength(Result, p - 1);
  if AnsiStartsStr('www.', Result) then
    Delete(Result, 1, 4);
end;

function StatPlatformOf(const Link: string): string;
var
  h: string;
begin
  h := HostOf(Link);
  if (Pos('youtube.', h) > 0) or (h = 'youtu.be') then Result := 'YouTube'
  else if Pos('vimeo.', h) > 0 then Result := 'Vimeo'
  else if Pos('dailymotion.', h) > 0 then Result := 'Dailymotion'
  else if (Pos('facebook.', h) > 0) or (h = 'fb.watch') then Result := 'Facebook'
  else if Pos('instagram.', h) > 0 then Result := 'Instagram'
  else if Pos('tiktok.', h) > 0 then Result := 'TikTok'
  else if (h = 't.me') or (Pos('telegram.', h) > 0) then Result := 'Telegram'
  else if (h = '') or not AnsiStartsText('http', Link) then Result := _('Lưu trữ')
  else Result := h;
end;

function ItemTime(const H: THistItem): TDateTime;
begin
  Result := 0;
  TryISO8601ToDate(H.Time, Result, False);
  if Result = 0 then
    TryStrToDateTime(H.Time, Result);
end;

{ các nơi đã đăng: "Nền tảng=link" (không trùng nền tảng – một video lên 2 tài khoản Vimeo vẫn tính 1 video cho Vimeo) }
function PostedTo(const H: THistItem): TStringList;
var
  sl: TStringList;
  ln, link, pl: string;
  p: Integer;
begin
  Result := TStringList.Create;
  Result.Sorted := False;
  if H.Upload <> '' then
    Result.Add('YouTube=' + H.Upload);
  sl := TStringList.Create;
  try
    sl.Text := H.Links;
    for ln in sl do
    begin
      p := Pos('|', ln);
      if p = 0 then
        Continue;
      link := Trim(Copy(ln, p + 1, MaxInt));
      if link = '' then
        Continue;
      pl := StatPlatformOf(link);
      if Result.IndexOfName(pl) < 0 then
        Result.Add(pl + '=' + link);
    end;
  finally
    sl.Free;
  end;
end;

function StatsBuild(const Items: THistItems; Days: Integer; ANow: TDateTime): TStats;
var
  i, k, w: Integer;
  t, from: TDateTime;
  pt: TStringList;
  nm: string;
  tp: TStatTop;
  R: TStats;

  procedure AddPlat(const N: string);
  var
    j: Integer;
  begin
    for j := 0 to High(R.Plats) do
      if R.Plats[j].Name = N then
      begin
        Inc(R.Plats[j].Posted);
        Exit;
      end;
    SetLength(R.Plats, Length(R.Plats) + 1);
    R.Plats[High(R.Plats)].Name := N;
    R.Plats[High(R.Plats)].Posted := 1;
  end;

  function ChanIdx(const N: string): Integer;
  begin
    for Result := 0 to High(R.Chans) do
      if R.Chans[Result].Name = N then
        Exit;
    SetLength(R.Chans, Length(R.Chans) + 1);
    Result := High(R.Chans);
    R.Chans[Result] := Default(TStatChan);
    R.Chans[Result].Name := N;
  end;

  procedure SortAll;
  var
    a, b: Integer;
    tmpP: TStatPlat;
    tmpC: TStatChan;
    tmpT: TStatTop;
  begin
    for a := 0 to High(R.Plats) - 1 do
      for b := a + 1 to High(R.Plats) do
        if R.Plats[b].Posted > R.Plats[a].Posted then
        begin
          tmpP := R.Plats[a]; R.Plats[a] := R.Plats[b]; R.Plats[b] := tmpP;
        end;
    for a := 0 to High(R.Chans) - 1 do
      for b := a + 1 to High(R.Chans) do
        if (R.Chans[b].Posted > R.Chans[a].Posted) or
          ((R.Chans[b].Posted = R.Chans[a].Posted) and (R.Chans[b].Downloaded > R.Chans[a].Downloaded)) then
        begin
          tmpC := R.Chans[a]; R.Chans[a] := R.Chans[b]; R.Chans[b] := tmpC;
        end;
    for a := 0 to High(R.Top) - 1 do
      for b := a + 1 to High(R.Top) do
        if R.Top[b].Views > R.Top[a].Views then
        begin
          tmpT := R.Top[a]; R.Top[a] := R.Top[b]; R.Top[b] := tmpT;
        end;
    if Length(R.Top) > 5 then
      SetLength(R.Top, 5);
  end;

begin
  R := Default(TStats);
  R.Days := Days;
  if Days > 0 then
    from := ANow - Days
  else
    from := 0;
  for i := 0 to High(Items) do
  begin
    t := ItemTime(Items[i]);
    if (Days > 0) and (t < from) then
      Continue;
    if Items[i].Status = 'failed' then
    begin
      Inc(R.Failed);
      Continue;
    end;
    if Items[i].Status <> 'done' then
      Continue;
    Inc(R.Downloaded);
    nm := Items[i].Channel;
    if nm = '' then
      nm := _('(không rõ kênh)');
    k := ChanIdx(nm);
    Inc(R.Chans[k].Downloaded);
    pt := PostedTo(Items[i]);
    try
      if pt.Count > 0 then
      begin
        Inc(R.Posted);
        Inc(R.Chans[k].Posted);
        for w := 0 to pt.Count - 1 do
          AddPlat(pt.Names[w]);
        if t > 0 then
        begin
          w := Trunc((ANow - t) / 7);
          if (w >= 0) and (w <= 7) then
            Inc(R.Weeks[w]);
        end;
      end;
    finally
      pt.Free;
    end;
    if Items[i].Views1 >= 0 then
    begin
      Inc(R.YtN1);
      Inc(R.YtSum1, Items[i].Views1);
      Inc(R.Chans[k].YtN);
      Inc(R.Chans[k].YtSum, Items[i].Views1);
    end;
    if Items[i].Views7 >= 0 then
    begin
      Inc(R.YtN7);
      Inc(R.YtSum7, Items[i].Views7);
    end;
    if (Items[i].Upload <> '') and ((Items[i].Views7 >= 0) or (Items[i].Views1 >= 0)) then
    begin
      tp.Title := IfThen(Items[i].PostTitle <> '', Items[i].PostTitle, Items[i].Title);
      tp.Channel := Items[i].Channel;
      tp.Link := Items[i].Upload;
      tp.Is7 := Items[i].Views7 >= 0;
      if tp.Is7 then tp.Views := Items[i].Views7 else tp.Views := Items[i].Views1;
      SetLength(R.Top, Length(R.Top) + 1);
      R.Top[High(R.Top)] := tp;
    end;
  end;
  SortAll;
  Result := R;
end;

function Avg(Sum: Int64; N: Integer): string;
begin
  if N = 0 then
    Result := '–'
  else
    Result := IntToStr(Round(Sum / N));
end;

function StatsText(const St: TStats): string;
var
  sl: TStringList;
  i: Integer;
  ln: string;
begin
  sl := TStringList.Create;
  try
    if St.Days > 0 then
      sl.Add(Format(_('Thống kê %d ngày gần nhất'), [St.Days]))
    else
      sl.Add(_('Thống kê mọi thời gian'));
    sl.Add(Format(_('Đã tải: %d · Đã đăng: %d · Lỗi: %d'), [St.Downloaded, St.Posted, St.Failed]));
    sl.Add('');
    sl.Add(_('Theo nền tảng (số video đã đăng):'));
    if Length(St.Plats) = 0 then
      sl.Add('  –');   {noi18n}
    for i := 0 to High(St.Plats) do
      sl.Add(Format('  %-16s %5d', [St.Plats[i].Name, St.Plats[i].Posted]));   {noi18n}
    sl.Add('');
    sl.Add(Format(_('YouTube: trung bình %s lượt xem sau 24 giờ (%d video) · %s sau 7 ngày (%d video)'),
      [Avg(St.YtSum1, St.YtN1), St.YtN1, Avg(St.YtSum7, St.YtN7), St.YtN7]));
    for i := 0 to High(St.Top) do
      sl.Add(Format('  %d. %s – %d', [i + 1, St.Top[i].Title, St.Top[i].Views]) + IfThen(St.Top[i].Is7, ' (7d)', ' (24h)'));   {noi18n}
    sl.Add('');
    sl.Add(_('Theo kênh (tải / đăng / TB 24 giờ):'));
    for i := 0 to Min(High(St.Chans), 14) do
      sl.Add(Format('  %-28s %4d %4d %7s', [Copy(St.Chans[i].Name, 1, 28), St.Chans[i].Downloaded, St.Chans[i].Posted,
        Avg(St.Chans[i].YtSum, St.Chans[i].YtN)]));   {noi18n}
    sl.Add('');
    ln := '';
    for i := 7 downto 0 do
      ln := ln + ' ' + IntToStr(St.Weeks[i]);
    sl.Add(_('Video đã đăng 8 tuần gần nhất (cũ → mới):') + ln);
    Result := sl.Text;
  finally
    sl.Free;
  end;
end;

function Q(const S: string): string;
begin
  Result := '"' + StringReplace(StringReplace(S, '"', '""', [rfReplaceAll]), #10, ' ', [rfReplaceAll]) + '"';
  Result := StringReplace(Result, #13, '', [rfReplaceAll]);
end;

function StatsCsv(const Items: THistItems; Days: Integer; ANow: TDateTime; const FileName: string; out Err: string): Integer;
var
  sl, pt: TStringList;
  i, w: Integer;
  t: TDateTime;
  plats, links: string;

  function V(N: Int64): string;
  begin
    if N >= 0 then Result := IntToStr(N) else Result := '';
  end;

begin
  Result := 0;
  Err := '';
  sl := TStringList.Create;
  try
    sl.Add(#$EF#$BB#$BF + 'time,channel,group,source,title,posted_title,platforms,youtube,views_24h,views_7d,youtube_status,other_links,file,size_mb,duration_s');   {noi18n}
    for i := 0 to High(Items) do
    begin
      t := ItemTime(Items[i]);
      if (Days > 0) and (t < ANow - Days) then
        Continue;
      if Items[i].Status <> 'done' then
        Continue;
      pt := PostedTo(Items[i]);
      try
        plats := '';
        links := '';
        for w := 0 to pt.Count - 1 do
        begin
          plats := plats + IfThen(plats <> '', ' ', '') + pt.Names[w];
          if pt.Names[w] <> 'YouTube' then
            links := links + IfThen(links <> '', ' ', '') + pt.ValueFromIndex[w];
        end;
      finally
        pt.Free;
      end;
      sl.Add(Q(Items[i].Time) + ',' + Q(Items[i].Channel) + ',' + Q(Items[i].Group) + ',' + Q(Items[i].Platform) + ',' +
        Q(Items[i].Title) + ',' + Q(Items[i].PostTitle) + ',' + Q(plats) + ',' + Q(Items[i].Upload) + ',' +
        V(Items[i].Views1) + ',' + V(Items[i].Views7) + ',' + Q(Items[i].YtSt) + ',' + Q(links) + ',' + Q(Items[i].FilePath) + ',' +
        IntToStr(Items[i].Size div (1024 * 1024)) + ',' + IntToStr(Items[i].Duration));
      Inc(Result);
    end;
    try
      sl.SaveToFile(FileName);
    except
      on E: Exception do
      begin
        Err := E.Message;
        Result := -1;
      end;
    end;
  finally
    sl.Free;
  end;
end;

end.
