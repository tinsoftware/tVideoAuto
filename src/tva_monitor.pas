{ tVideoAuto – theo dõi kênh chạy nền:
  - Live: đến chu kỳ (mặc định 60 giây ± 20%) và trong khung giờ của kênh → hỏi trang live; đang live mà chưa ghi → thêm việc ghi.
  - Video mới: đến chu kỳ (mặc định 30 phút) và trong khung giờ lập lịch chung → lấy 15 video mới nhất; video chưa có
    trong danh sách đã tải → thêm việc tải. Lần đầu (Baseline) chỉ đánh dấu video cũ, không tải lại cả kênh.
  Kiểm tra chạy song song tối đa 4 kênh, không khóa dữ liệu trong lúc chờ mạng. Các lần hỏi cùng một nền tảng được giãn
  cách (tva_polite); nền tảng báo gọi quá dày (429 / captcha) → tạm nghỉ cả nền tảng, lùi dần. Không phụ thuộc LCL. }
unit tva_monitor;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

type
  TCheckKind = (ckLive, ckNew);

  { TMonitor }

  TMonitor = class(TThread)
  private
    FSpread: Boolean;      // đã rải lần kiểm tra đầu của kênh cả ngày
    FLastErr: string;      // lỗi vòng gần nhất (không báo lặp mỗi giây)
    procedure PlanLive;
  protected
    procedure Execute; override;
  public
    Enabled: Boolean;
    constructor Create;
    { kiểm tra ngay (bỏ qua chu kỳ) – ChannelId = '' → tất cả }
    procedure CheckNow(const ChannelId: string);
  end;

var
  ChanMonitor: TMonitor = nil;

const
  MAX_CHECKS = 4;

procedure StartMonitor;
procedure StopMonitor;
procedure ResumeLiveWatch(const ChannelId: string);

implementation

uses
  DateUtils, Math, tva_model, tva_ytdlp, tva_jobs, tva_i18n, tva_polite;

var
  { số luồng kiểm tra đang chạy – biến của unit (không phải trường của TMonitor): luồng kiểm tra tự giải phóng có thể
    chạy lâu hơn TMonitor (yt-dlp tới 2 phút) – trước đây giảm đếm trên TMonitor đã Free khi thoát app → hỏng bộ nhớ }
  GChecks: Integer = 0;

type
  TCheckThread = class(TThread)
  private
    FId: string;
    FKind: TCheckKind;
  protected
    procedure Execute; override;
  public
    constructor Create(const AId: string; AKind: TCheckKind);
  end;

function InWindowSpec(const Spec: string): Boolean;
begin
  Result := InWindow(Spec, Now);
end;

{ TCheckThread }

constructor TCheckThread.Create(const AId: string; AKind: TCheckKind);
begin
  FId := AId;
  FKind := AKind;
  FreeOnTerminate := True;
  InterLockedIncrement(GChecks);
  try
    inherited Create(False);
  except
    InterLockedDecrement(GChecks);   // không tạo được luồng → không giữ chỗ trong MAX_CHECKS mãi
    raise;
  end;
end;

procedure TCheckThread.Execute;
var
  nj: TJob;
  c: TChannel;
  url, err, name: string;
  plat: TPlatform;
  q: TQuality;
  li: TLiveInfo;
  items: TRecentItems;
  i, added: Integer;
  baseline: Boolean;
  jitter: Integer;
  saveHold: Boolean;
begin
  saveHold := False;
  try
    Store.Lock;
    try
      c := Store.ChannelById(FId);
      if c = nil then
        Exit;
      plat := c.Platform;
      q := c.Quality;
      name := c.DisplayName;
      baseline := c.Baseline;
      if FKind = ckLive then
        url := c.LiveUrl
      else
        url := c.VideosUrl;
    finally
      Store.Unlock;
    end;

    if FKind = ckLive then
    begin
      li := CheckLiveUrl(url, plat);
      Store.Lock;
      try
        c := Store.ChannelById(FId);
        if c = nil then
          Exit;
        c.LastLiveCheck := Now;
        if c.LiveEffSec > 0 then
          jitter := Max(15, c.LiveEffSec)   // chu kỳ đã giãn theo ngân sách nền tảng (TMonitor.PlanLive)
        else
          jitter := Max(15, c.LiveEverySec);
        jitter := jitter + Random(jitter div 5 + 1) - jitter div 10;
        c.NextLiveCheck := IncSecond(Now, jitter);
        c.IsLive := li.State = lsLive;
        case li.State of
          lsLive:
            begin
              c.LiveTitle := li.Title;
              if c.LiveHold then
                // người dùng đã dừng ghi phiên này → không tự ghi lại
                c.StatusText := _('ĐANG LIVE · tạm hoãn ghi (bạn đã dừng) – bấm Tiếp tục theo dõi để ghi')
              else
              begin
                c.StatusText := _('ĐANG LIVE');
                if JobMgr.DiskLow then
                begin
                  // ổ lưu dưới mức giữ trống tối thiểu: không thêm việc ghi (sẽ chỉ chờ / hỏng giữa chừng) – báo trên kênh,
                  // báo một lần mỗi phiên (thông báo / Telegram) và xin Tự dọn ổ đĩa chạy ngay
                  if not c.DiskMissed then
                  begin
                    c.DiskMissed := True;
                    JobMgr.Event(Format(_('⚠ %s đang live nhưng ổ lưu sắp đầy – chưa ghi. Giải phóng ổ, đổi thư mục lưu hoặc bật Tự dọn ổ đĩa.'),
                      [c.Name]));
                    JobMgr.RequestClean;
                  end;
                  c.StatusText := _('ĐANG LIVE · ổ lưu sắp đầy – chưa ghi (giải phóng ổ hoặc bật Tự dọn ổ đĩa)');
                end
                else
                begin
                  c.DiskMissed := False;
                // lần ghi trước của kênh không lấy được gì → thử lại chính thẻ đó (giãn dần), không thêm thẻ trùng
                if not JobMgr.HasActiveLive(c.Id, url, li.Started) and not JobMgr.ReuseFailedLive(c.Id, url, li.Started) then
                  JobMgr.AddUrl(url, jkLive, q, c.Rule, c);
                end;
              end;
            end;
          lsOffline:
            begin
              c.LiveTitle := '';
              c.StatusText := _('Không live');
              // phiên live đã dừng ghi kết thúc → lần live sau ghi bình thường
              if c.LiveHold then
              begin
                c.LiveHold := False;
                saveHold := True;
              end;
            end;
          lsError:
            begin
              c.StatusText := _('Lỗi: ') + FriendlyErr(li.Message);   // chữ dễ hiểu (lỗi gốc tiếng Anh của yt-dlp ở Nhật ký)
              // lỗi (mạng, chặn tạm) → giãn chu kỳ để không bị nền tảng chặn lâu hơn – không bao giờ hỏi sớm hơn chu kỳ thường
              c.NextLiveCheck := IncSecond(Now, Max(jitter, Min(1800, jitter * 3)));
            end;
        end;
      finally
        Store.Unlock;
      end;
      if saveHold then
        Store.Save;
    end
    else
    begin
      items := ListRecent(url, plat, 15, err);
      added := 0;
      if (Length(items) > 0) and not baseline then
      begin
        // lần đầu: đánh dấu video hiện có là "đã có" – chỉ tải video đăng sau thời điểm thêm kênh
        for i := 0 to High(items) do
          ArchiveAdd(items[i].Extractor, items[i].Id);
      end
      else
        for i := High(items) downto 0 do   // cũ trước, mới sau
          if not ArchiveHas(items[i].Extractor, items[i].Id) then
          begin
            if items[i].Url = '' then
              Continue;
            // video người dùng đã dừng / đã lỗi (còn thẻ ở Hàng đợi): không tự thêm lại – lỗi tạm thời đã có Tự thử lại,
            // lỗi hẳn (riêng tư, đã xoá…) thêm lại chỉ lỗi tiếp; bấm Tải lại nếu muốn
            if JobMgr.HasUrl(items[i].Url, True, True) or JobMgr.WasPruned(items[i].Url) then
              Continue;
            Store.Lock;
            try
              c := Store.ChannelById(FId);
              if c <> nil then
              begin
                nj := JobMgr.AddUrl(items[i].Url, jkVideo, q, c.Rule, c);
                JobMgr.Lock;   // việc đã hiện ở Hàng đợi / Tick – đổi chuỗi trong khoá
                nj.Title := items[i].Title;
                JobMgr.Unlock;
                Inc(added);
              end;
            finally
              Store.Unlock;
            end;
          end;
      Store.Lock;
      try
        c := Store.ChannelById(FId);
        if c = nil then
          Exit;
        c.LastNewCheck := Now;
        if err <> '' then
          c.StatusText := _('Lỗi: ') + FriendlyErr(err)
        else if not baseline then
        begin
          if Length(items) > 0 then
            c.Baseline := True;
          c.StatusText := Format(_('Đã đánh dấu %d video có sẵn – sẽ tải video mới'), [Length(items)]);
        end
        else if added > 0 then
          c.StatusText := Format(_('%d video mới'), [added])
        else if c.StatusText = '' then
          c.StatusText := _('Chưa có video mới');
      finally
        Store.Unlock;
      end;
      if (not baseline) and (Length(items) > 0) then
        Store.Save;
      if added > 0 then
        JobMgr.Event(Format(_('%s: %d video mới'), [name, added]));
    end;
  finally
    Store.Lock;
    try
      c := Store.ChannelById(FId);
      if c <> nil then
        c.Checking := False;
    finally
      Store.Unlock;
    end;
    InterLockedDecrement(GChecks);
    JobMgr.Changed;
  end;
end;

{ TMonitor }

constructor TMonitor.Create;
begin
  FreeOnTerminate := False;
  Enabled := True;
  inherited Create(False);
end;

procedure TMonitor.CheckNow(const ChannelId: string);
var
  i: Integer;
  c: TChannel;
begin
  Store.Lock;
  try
    for i := 0 to Store.Channels.Count - 1 do
    begin
      c := Store.Channel(i);
      if (ChannelId = '') or (c.Id = ChannelId) then
      begin
        c.NextLiveCheck := 0;
        c.LastNewCheck := 0;
      end;
    end;
  finally
    Store.Unlock;
  end;
end;

{ phần đầu cố định của dòng "Nền tảng đang giới hạn tần suất – tạm nghỉ tới %s" (theo ngôn ngữ đang dùng) }
function LimitPrefix: string;
var
  p: Integer;
begin
  Result := _('Nền tảng đang giới hạn tần suất – tạm nghỉ tới %s');
  p := Pos('%', Result);
  if p > 0 then
    SetLength(Result, p - 1);
end;

{ Lập nhịp kiểm tra live (gọi khi đang giữ Store.Lock):
  - kênh có khung giờ riêng và đang trong khung → ưu tiên, giữ đúng chu kỳ của kênh;
  - kênh cả ngày chia nhau phần ngân sách còn lại (Settings.LiveBudget lượt / phút mỗi nền tảng) → chu kỳ giãn ra,
    nhân thêm hệ số giãn khi nền tảng vừa báo giới hạn (PoliteStretch);
  - lần đầu (mở app) rải ngẫu nhiên giờ kiểm tra kênh cả ngày trong một chu kỳ – không hỏi dồn một lúc. }
procedure TMonitor.PlanLive;
const
  MIN_SHARE = 3;   // kênh cả ngày luôn còn ít nhất 3 lượt / phút mỗi nền tảng
var
  p: TPlatform;
  i, nAll: Integer;
  prio, budget, share, eff: Double;
  c: TChannel;
begin
  for p := Low(TPlatform) to High(TPlatform) do
  begin
    nAll := 0;
    prio := 0;
    for i := 0 to Store.Channels.Count - 1 do
    begin
      c := Store.Channel(i);
      if c.Platform <> p then
        Continue;
      c.LivePrio := (Trim(c.Hours) <> '') and c.InHours(Now);
      if not (c.Enabled and c.WatchLive and c.InHours(Now)) or JobMgr.HasActiveLive(c.Id) then
        Continue;
      if c.LivePrio then
        prio := prio + 60 / Max(15, c.LiveEverySec)
      else
        Inc(nAll);
    end;
    budget := Store.Settings.LiveBudget;
    for i := 0 to Store.Channels.Count - 1 do
    begin
      c := Store.Channel(i);
      if c.Platform <> p then
        Continue;
      if c.LivePrio or (budget <= 0) or (nAll = 0) then
        eff := c.LiveEverySec
      else
      begin
        share := Max(MIN_SHARE, budget - prio);   // lượt / phút còn lại cho kênh cả ngày
        eff := Max(c.LiveEverySec, nAll * 60 / share);
      end;
      if not c.LivePrio then
        eff := eff * PoliteStretch(PlatformKeys[p]);
      c.LiveEffSec := Round(eff);
      // mở app: kênh cả ngày rải đều theo lượt còn lại mỗi phút (1 kênh / ít kênh → hỏi ngay)
      if (not FSpread) and (not c.LivePrio) and (c.NextLiveCheck = 0) and (budget > 0) and (nAll > 1) then
        c.NextLiveCheck := IncSecond(Now, Random(Max(1, Round((nAll - 1) * 60 / Max(MIN_SHARE, budget - prio)))));
    end;
  end;
  FSpread := True;
end;

procedure TMonitor.Execute;
var
  i: Integer;
  c: TChannel;
  todo: TStringList;
  k: Integer;
  newOk: Boolean;
  blkEnd: TDateTime;
begin
  Randomize;
  todo := TStringList.Create;
  try
    while not Terminated do
    begin
      // một vòng lỗi (hết luồng hệ thống, ổ / mạng…) không được làm chết luồng theo dõi suốt phiên – ghi sự kiện, vòng sau thử lại
      try
        JobMgr.Tick;
        if Enabled and not JobMgr.Shutdown and InWindowSpec(Store.Settings.MonitorWindow) then
        begin
          todo.Clear;
          newOk := InWindowSpec(Store.Settings.NewWindow);
          Store.Lock;
          try
            PlanLive;
            for i := 0 to Store.Channels.Count - 1 do
            begin
              c := Store.Channel(i);
              if (not c.Enabled) or c.Checking then
                Continue;
              // nền tảng vừa báo gọi quá dày → không hỏi kênh nào của nền tảng đó cho tới hết thời gian nghỉ;
              // hết nghỉ: kênh có khung giờ hỏi trước (rải trong 30 giây), kênh cả ngày rải ngẫu nhiên trong một chu kỳ – không hỏi dồn
              if PoliteBlocked(PlatformKeys[c.Platform], blkEnd) then
              begin
                c.StatusText := Format(_('Nền tảng đang giới hạn tần suất – tạm nghỉ tới %s'), [FormatDateTime('hh:nn', blkEnd)]);
                if c.NextLiveCheck < blkEnd then
                  if c.LivePrio then
                    c.NextLiveCheck := IncSecond(blkEnd, Random(30))
                  else
                    c.NextLiveCheck := IncSecond(blkEnd, 30 + Random(Max(30, c.LiveEffSec)));
                Continue;
              end;
              // vừa hết nghỉ: bỏ dòng "tạm nghỉ tới …" cũ, báo giờ hỏi lại
              if (c.StatusText <> '') and (Pos(LimitPrefix, c.StatusText) = 1) then
                c.StatusText := Format(_('Chờ lượt kiểm tra (giãn cách) – lúc %s'), [FormatDateTime('hh:nn:ss', Max(Now, c.NextLiveCheck))]);
              if c.WatchLive and c.InHours(Now) and (Now >= c.NextLiveCheck) and
                not JobMgr.HasActiveLive(c.Id) then
              begin
                // L0 = kênh đang trong khung giờ riêng (ưu tiên), L1 = kênh cả ngày
                if c.LivePrio then
                  todo.Add('L0' + c.Id)
                else
                  todo.Add('L1' + c.Id);
              end
              else if c.WatchNew and newOk and c.InHours(Now) and
                ((c.LastNewCheck = 0) or (MinutesBetween(Now, c.LastNewCheck) >= Max(5, c.NewEveryMin))) then
                todo.Add('N' + c.Id);
            end;
            // ưu tiên live (không xem lại được), trong đó kênh có khung giờ trước; 'N' (video mới) sau cùng
            todo.Sort;
            for k := 0 to todo.Count - 1 do
            begin
              if GChecks >= MAX_CHECKS then
                Break;
              if todo[k][1] = 'L' then
                c := Store.ChannelById(Copy(todo[k], 3, MaxInt))
              else
                c := Store.ChannelById(Copy(todo[k], 2, MaxInt));
              if c = nil then
                Continue;
              c.Checking := True;
              try
                if todo[k][1] = 'L' then
                  TCheckThread.Create(c.Id, ckLive)
                else
                  TCheckThread.Create(c.Id, ckNew);
              except
                c.Checking := False;   // không kẹt "đang kiểm tra" – vòng sau thử lại
                raise;
              end;
            end;
          finally
            Store.Unlock;
          end;
        end;
      except
        on E: Exception do
          if not Terminated and (E.Message <> FLastErr) then
          begin
            FLastErr := E.Message;
            JobMgr.Event(_('Lỗi theo dõi kênh: ') + E.Message);
          end;
      end;
      for i := 1 to 10 do
      begin
        if Terminated then
          Break;
        Sleep(100);
      end;
    end;
    // chờ các luồng kiểm tra kết thúc
    i := 0;
    while (GChecks > 0) and (i < 100) do
    begin
      Sleep(100);
      Inc(i);
    end;
  finally
    todo.Free;
  end;
end;

{ bỏ tạm hoãn ghi live của kênh (sau khi người dùng dừng ghi) – kiểm tra live ngay }
procedure ResumeLiveWatch(const ChannelId: string);
var
  c: TChannel;
begin
  Store.Lock;
  try
    c := Store.ChannelById(ChannelId);
    if c = nil then
      Exit;
    c.LiveHold := False;
    c.NextLiveCheck := 0;
    c.StatusText := _('Đang kiểm tra live…');
  finally
    Store.Unlock;
  end;
  Store.Save;
  JobMgr.Changed;
end;

procedure StartMonitor;
begin
  if ChanMonitor = nil then
  begin
    ChanMonitor := TMonitor.Create;
    ChanMonitor.Enabled := Store.Settings.MonitorOn;
  end;
end;

procedure StopMonitor;
begin
  if ChanMonitor <> nil then
  begin
    ChanMonitor.Terminate;
    ChanMonitor.WaitFor;
    FreeAndNil(ChanMonitor);
  end;
end;

end.
