{ tVideoAuto – nhận link qua bot Telegram (gửi từ điện thoại, máy tính đang chạy tVideoAuto tự tải).
  - Người dùng tự tạo bot riêng (@BotFather › /newbot) rồi dán mã bot (token) vào Cài đặt › Telegram.
  - App hỏi Telegram theo kiểu long polling (getUpdates) bằng curl: chỉ gọi ra ngoài, không mở cổng, không cần máy chủ.
  - Chỉ nhận lệnh từ tài khoản đã ghép: nhắn "/start <mã ghép>" (mã hiện trong Cài đặt) – chat khác bị từ chối.
  - Lệnh: gửi link → tải video · "mp3 <link>" → âm thanh · "/tlive <link>" · "/tvid <link>" · "/tvdls <link>" → theo dõi kênh (ghi live · tải video mới · cả hai) · "/tdlp <link>" → cả kênh /
    playlist · "/tjob" → việc đang chạy · "/thelp". Báo lại khi xong / lỗi; tùy chọn gửi kèm file ≤ 50 MB (giới hạn Bot API).
  - Báo khi kênh theo dõi bắt đầu live, khi video của kênh theo dõi tải xong (tùy chọn).
  - Mã bot lưu mã hóa (DPAPI trên Windows). Dùng proxy ở Cài đặt › Tải xuống (nơi Telegram bị chặn).
  - Kiểm thử: TVA_TG_API=<địa chỉ máy chủ giả> thay cho https://api.telegram.org.
  Không phụ thuộc LCL (bản dòng lệnh --watch trên máy chủ cũng dùng). }
unit tva_telegram;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

procedure StartTelegram;
procedure StopTelegram;
procedure RestartTelegram;
{ dòng trạng thái cho Cài đặt: "Đã kết nối @bot" / lỗi / tắt }
function TelegramStatus: string;
{ mã ghép 6 số (tạo nếu chưa có) }
function TelegramPairCode: string;
{ tách chat ID đã cho phép }
function TelegramChats: TStringArray;
{ nội dung hướng dẫn mặc định của /thelp (chưa gồm ghi chú bản quyền – luôn tự thêm cuối) }
function DefaultHelpText: string;
{ theo dõi kênh (link kênh / link video): ALive = tự ghi live, ANew = tự tải video mới – dùng chung với Trợ lý AI (MCP) }
function WatchUrl(const Url: string; ALive, ANew: Boolean): string;

implementation

uses
  StrUtils, Math, DateUtils, SyncObjs, fpjson, jsonparser, tva_model, tva_sys, tva_jobs, tva_i18n, tva_youtube, tva_ytdlp, tva_brand, tva_tiktok;

var
  GPairFails: Integer = 0;
  GPairFailAt: TDateTime = 0;

const
  FILE_LIMIT = 49 * 1024 * 1024;   // Bot API: gửi file tối đa 50 MB

type
  TOutMsg = record
    Chat, Text, FileName: string;
  end;

  TTgBot = class(TThread)
  private
    FToken, FApi: string;
    FOffset: Int64;
    FTrack: TStringList;      // id việc = chat đã gửi link
    FReported: TStringList;   // id việc đã báo xong
    FLive: TStringList;       // id kênh đang live (lần trước)
    FDenied: TStringList;     // chat bị từ chối (chỉ trả lời 1 lần)
    FInit: Boolean;
    function Call(const Method: string; const Params: array of string; out Body: string; TimeoutMs: Integer = 30000): Boolean;
    procedure Send(const Chat, Text: string);
    procedure SendFile(const Chat, FileName, Caption: string);
    procedure Handle(const Chat, Who, Txt: string);
    procedure CheckJobs;
    procedure CheckLive;
    procedure Nap(Sec: Integer);
  protected
    procedure Execute; override;
  public
    constructor Create(const AToken: string);
    destructor Destroy; override;
  end;

var
  GBot: TTgBot = nil;
  GLock: TCriticalSection;
  GStatus: string = '';

procedure SetStatus(const S: string);
begin
  GLock.Enter;
  try
    GStatus := S;
  finally
    GLock.Leave;
  end;
end;

function TelegramStatus: string;
begin
  GLock.Enter;
  try
    Result := GStatus;
  finally
    GLock.Leave;
  end;
  if (GBot = nil) and (Result = '') then
    Result := _('Đang tắt');
end;

function TelegramPairCode: string;
begin
  Store.Lock;
  try
    if Length(Store.Settings.TgPair) <> 6 then
    begin
      Randomize;
      Store.Settings.TgPair := Format('%.6d', [100000 + Random(900000)]);
    end;
    Result := Store.Settings.TgPair;
  finally
    Store.Unlock;
  end;
end;

function TelegramChats: TStringArray;
var
  a: TStringArray;
  x: string;
begin
  Result := nil;
  Store.Lock;
  try
    a := StringReplace(Store.Settings.TgChats, ' ', ',', [rfReplaceAll]).Split([',', ';']);
  finally
    Store.Unlock;
  end;
  for x in a do
    if Trim(x) <> '' then
      Result := Concat(Result, [Trim(x)]);
end;

function Allowed(const Chat: string): Boolean;
var
  x: string;
begin
  for x in TelegramChats do
    if x = Chat then
      Exit(True);
  Result := False;
end;

{ ---------- TTgBot ---------- }

constructor TTgBot.Create(const AToken: string);
begin
  FToken := AToken;
  FApi := GetEnvironmentVariable('TVA_TG_API');
  if FApi = '' then
    FApi := 'https://api.telegram.org';
  FTrack := TStringList.Create;
  FReported := TStringList.Create;
  FReported.Sorted := True;
  FLive := TStringList.Create;
  FDenied := TStringList.Create;
  FreeOnTerminate := False;
  inherited Create(False);
end;

destructor TTgBot.Destroy;
begin
  FTrack.Free;
  FReported.Free;
  FLive.Free;
  FDenied.Free;
  inherited Destroy;
end;

procedure TTgBot.Nap(Sec: Integer);
var
  i: Integer;
begin
  for i := 1 to Sec * 4 do
  begin
    if Terminated then
      Exit;
    Sleep(250);
  end;
end;

{ Params: cặp tên, giá trị; giá trị bắt đầu bằng "@file:" → gửi file }
function TTgBot.Call(const Method: string; const Params: array of string; out Body: string; TimeoutMs: Integer): Boolean;
var
  a: TStringArray;
  i, rc: Integer;
  cfg: string;
  d: TJSONData;
begin
  Result := False;
  if CurlExe = '' then
  begin
    Body := 'curl?';
    Exit;
  end;
  a := ['-sS', '-m', IntToStr(TimeoutMs div 1000)];
  if Store.Settings.Proxy <> '' then
    a := Concat(a, CurlProxyArgs(Store.Settings.Proxy));   // proxy có mật khẩu: qua file cấu hình, không lộ trên dòng lệnh
  i := 0;
  while i < High(Params) do
  begin
    if StartsStr('@file:', Params[i + 1]) then
      a := Concat(a, ['-F', Params[i] + '=@"' + Copy(Params[i + 1], 7, MaxInt) + '"'])
    else
      a := Concat(a, ['--form-string', Params[i] + '=' + Params[i + 1]]);
    Inc(i, 2);
  end;
  // mã bot nằm trong đường dẫn → ghi cấu hình curl ra file tạm 0600 (không lộ trên dòng lệnh / danh sách tiến trình) – như TgCall
  cfg := DataDir + 'tg-cfg-' + RandomToken(8) + '.txt';
  try
    WriteSecretFile(cfg, 'url = "' + FApi + '/bot' + FToken + '/' + Method + '"' + LineEnding);
  except
    on E: Exception do
    begin
      Body := E.Message;
      Exit;
    end;
  end;
  a := Concat(a, ['-K', cfg]);
  try
    rc := RunCapture(CurlExe, a, Body, TimeoutMs + 10000);
  finally
    DeleteFile(cfg);
  end;
  if rc <> 0 then
    Exit;
  try
    d := JsonParse(Body);
  except
    Exit;
  end;
  try
    Result := (d is TJSONObject) and TJSONObject(d).Get('ok', False);
    if not Result and (d is TJSONObject) then
      Body := TJSONObject(d).Get('description', Body);
  finally
    d.Free;
  end;
end;

procedure TTgBot.Send(const Chat, Text: string);
var
  b: string;
begin
  Call('sendMessage', ['chat_id', Chat, 'text', Text, 'disable_web_page_preview', 'true'], b);
end;

procedure TTgBot.SendFile(const Chat, FileName, Caption: string);
var
  ext, meth, field, b: string;
begin
  ext := LowerCase(ExtractFileExt(FileName));
  if ext = '.mp4' then
  begin
    meth := 'sendVideo';
    field := 'video';
  end
  else if (ext = '.mp3') or (ext = '.m4a') then
  begin
    meth := 'sendAudio';
    field := 'audio';
  end
  else
  begin
    meth := 'sendDocument';
    field := 'document';
  end;
  if not Call(meth, ['chat_id', Chat, 'caption', Caption, field, '@file:' + FileName], b, 600000) then
    Send(Chat, Caption);
end;

{ danh sách lệnh cho setMyCommands (mô tả theo ngôn ngữ giao diện) }
function BotCommandsJson: string;
var
  a: TJSONArray;

  procedure Add(const C, D: string);
  begin
    a.Add(TJSONObject.Create(['command', C, 'description', D]));
  end;

begin
  a := TJSONArray.Create;
  try
    // bộ lệnh chuẩn (tiền tố "t" – không trùng lệnh của bot khác trong nhóm)
    Add('tlive', _('theo dõi kênh (tự ghi live)'));
    Add('tvid', _('theo dõi kênh (tự tải video mới)'));
    Add('tvdls', _('theo dõi kênh (tự tải video mới, tự ghi live)'));
    Add('tdlp', _('tải cả kênh / playlist'));
    Add('tjob', _('xem video đang tải'));
    Add('thelp', _('hướng dẫn'));
    Result := a.AsJSON;
  finally
    a.Free;
  end;
end;

function DefaultHelpText: string;
begin
  Result := _('Gửi link video để tải về máy tính đang chạy tVideoAuto.') + LineEnding +
    _('• mp3 <link> – chỉ lấy âm thanh') + LineEnding +
    '• /tlive <link> – ' + _('theo dõi kênh (tự ghi live)') + LineEnding +
    '• /tvid <link> – ' + _('theo dõi kênh (tự tải video mới)') + LineEnding +
    '• /tvdls <link> – ' + _('theo dõi kênh (tự tải video mới, tự ghi live)') + LineEnding +
    '• /tdlp <link> – ' + _('tải cả kênh / playlist') + LineEnding +
    '• /tjob – ' + _('xem video đang tải') + LineEnding +
    '• /thelp – ' + _('hướng dẫn');
end;

{ /thelp: nội dung tự sửa ở Cài đặt › Telegram (nếu có), luôn kèm ghi chú bản quyền }
function HelpText: string;
var
  h: string;
begin
  Store.Lock;
  try
    h := Trim(Store.Settings.TgHelp);
  finally
    Store.Unlock;
  end;
  if h = '' then
    h := DefaultHelpText;
  Result := h + LineEnding + LineEnding + _(RightsNote);
end;

function StatusText: string;
var
  i, n: Integer;
  j: TJob;
begin
  Result := '';
  n := 0;
  JobMgr.Lock;
  try
    for i := 0 to JobMgr.Jobs.Count - 1 do
    begin
      j := JobMgr.Job(i);
      if j.Finished_ then   // kể cả việc đang xếp hàng
        Continue;
      Inc(n);
      if n > 15 then
        Continue;
      Result := Result + Format('#%d %s · %s', [j.Id, j.StateText, Copy(j.Title, 1, 60)]);
      if j.Pct >= 0 then
        Result := Result + Format(' · %.0f%%', [j.Pct]);
      Result := Result + LineEnding;
    end;
  finally
    JobMgr.Unlock;
  end;
  if n = 0 then
    Result := _('Không có việc nào đang chạy.')
  else
    Result := Format(_('%d việc đang chạy:'), [n]) + LineEnding + Result;
end;

function ExtractUrls(const Txt: string): TStringArray;
var
  w: string;
begin
  Result := nil;
  for w in StringReplace(StringReplace(Txt, #10, ' ', [rfReplaceAll]), #13, ' ', [rfReplaceAll]).Split([' ', #9]) do
    if StartsText('http://', w) or StartsText('https://', w) then
      Result := Concat(Result, [w]);
end;

{ thêm kênh theo dõi từ link kênh / link video; trả về câu trả lời }
{ theo dõi kênh qua bot: ALive = tự ghi live, ANew = tự tải video mới (/tlive · /tvid · /tvdls) }
function WatchUrl(const Url: string; ALive, ANew: Boolean): string;
var
  p: TPlatform;
  hd, u: string;
  c: TChannel;
begin
  u := Url;
  p := DetectPlatform(u);
  hd := ExtractHandle(p, u);
  if (p = plTikTok) and (hd <> '') and (hd[1] = '@') then
    u := 'https://www.tiktok.com/' + hd
  else if (Pos('/watch', u) > 0) or (Pos('/video', u) > 0) or (Pos('/reel', u) > 0) or (Pos('youtu.be/', u) > 0) then
  begin
    // link video → hỏi yt-dlp trang kênh
    u := ChannelUrlOf(Url);
    if u = '' then
      Exit(Format(_('Không tìm được kênh của link này: %s'), [Url]));
    p := DetectPlatform(u);
    hd := ExtractHandle(p, u);
  end;
  Store.Lock;
  try
    if Store.FindDuplicate(p, u) <> nil then
      Exit(Format(_('Kênh đã có trong danh sách theo dõi: %s'), [Store.FindDuplicate(p, u).DisplayName]));
    if ALive and not ANew and not (p in LivePlatforms) then
      Exit(Format(_('Chưa hỗ trợ tự ghi live cho %s – dùng /tvid để tự tải video mới.'), [_(PlatformNames[p])]));
    c := TChannel.Create;
    c.Url := u;
    c.Platform := p;
    c.Handle := hd;
    c.WatchNew := ANew;
    c.WatchLive := ALive and (p in LivePlatforms);
    c.Quality := Store.Settings.DefQuality;
    if Store.Rules.Count > 0 then
      c.Rule := Store.Rule(0).Name;
    Store.Channels.Add(c);
    if c.WatchNew and c.WatchLive then
      Result := Format(_('Đã theo dõi kênh: %s (tự tải video mới, tự ghi live).'), [c.DisplayName])
    else if c.WatchLive then
      Result := Format(_('Đã theo dõi kênh: %s (tự ghi live).'), [c.DisplayName])
    else
      Result := Format(_('Đã theo dõi kênh: %s (tự tải video mới).'), [c.DisplayName]);
  finally
    Store.Unlock;
  end;
  Store.Save;
end;

procedure TTgBot.Handle(const Chat, Who, Txt: string);
var
  cmd, w: string;
  words, urls: TStringArray;
  kind: TJobKind;
  q: TQuality;
  j: TJob;
  u, u0, reply: string;
  k: Integer;
  tt: TTikTokLive;
begin
  words := Trim(Txt).Split([' ', #10]);
  cmd := '';
  if Length(words) > 0 then
    cmd := LowerCase(words[0]);
  if Pos('@', cmd) > 0 then
    cmd := Copy(cmd, 1, Pos('@', cmd) - 1);   // /start@ten_bot trong nhóm
  // ghép tài khoản: /start <mã>
  if cmd = '/start' then
  begin
    w := '';
    if Length(words) > 1 then
      w := Trim(words[1]);
    // chống dò mã ghép (6 chữ số): sai quá 10 lần trong 1 giờ → tạm không nhận mã nào tới hết giờ
    if (w <> '') and not Allowed(Chat) then
    begin
      if (GPairFailAt = 0) or (MinutesBetween(Now, GPairFailAt) >= 60) then
      begin
        GPairFails := 0;
        GPairFailAt := Now;
      end;
      if GPairFails >= 10 then
        Exit;
      if w <> TelegramPairCode then
      begin
        Inc(GPairFails);
        w := '';
      end;
    end;
    if (w <> '') and (w = TelegramPairCode) then
    begin
      if not Allowed(Chat) then
      begin
        Store.Lock;
        try
          if Trim(Store.Settings.TgChats) = '' then
            Store.Settings.TgChats := Chat
          else
            Store.Settings.TgChats := Store.Settings.TgChats + ',' + Chat;
          Store.Settings.TgPair := '';   // mã đã dùng → đổi mã mới (lộ mã cũ cũng không ghép thêm được)
        finally
          Store.Unlock;
        end;
        Store.Save;
        JobMgr.Event(Format(_('Telegram: đã cho phép %s (chat %s)'), [Who, Chat]));
      end;
      Send(Chat, _('Đã kết nối với tVideoAuto.') + LineEnding + LineEnding + HelpText);
      Exit;
    end;
  end;
  if not Allowed(Chat) then
  begin
    if FDenied.IndexOf(Chat) < 0 then
    begin
      FDenied.Add(Chat);
      Send(Chat, _('Chưa được phép dùng bot này. Nhắn "/start <mã ghép>" – mã ở tVideoAuto › Cài đặt › Telegram.'));
    end;
    Exit;
  end;
  if (cmd = '/thelp') or (cmd = '/help') or (cmd = '/start') or (cmd = '/huongdan') then
  begin
    Send(Chat, HelpText);
    Exit;
  end;
  if (cmd = '/tjob') or (cmd = '/status') or (cmd = '/trangthai') then
  begin
    Send(Chat, StatusText);
    Exit;
  end;
  urls := ExtractUrls(Txt);
  if Length(urls) = 0 then
  begin
    Send(Chat, HelpText);
    Exit;
  end;
  // link rút gọn từ nút Chia sẻ của app TikTok (vt.tiktok.com/…) → link thật, để nhận ra live / kênh
  for k := 0 to High(urls) do
    if IsTikTokShortUrl(urls[k]) then
      urls[k] := ExpandShortUrl(urls[k]);
  kind := jkVideo;
  q := Store.Settings.DefQuality;
  if (cmd = 'mp3') or (cmd = '/mp3') or (cmd = 'audio') or (cmd = '/audio') then
    q := qAudio
  else if (cmd = '/tdlp') or (cmd = '/all') or (cmd = '/tatca') then
    kind := jkPlaylist
  else if (cmd = '/tlive') or (cmd = '/tvid') or (cmd = '/tvdls') or (cmd = '/live') or (cmd = '/video') or
    (cmd = '/vdlive') or (cmd = '/watch') or (cmd = '/theodoi') then
  begin
    // lệnh cũ vẫn nhận (không hiện trong menu): /live = /tlive · /video = /tvid · /vdlive, /theodoi, /watch = /tvdls
    for u in urls do
      Send(Chat, WatchUrl(u, (cmd <> '/tvid') and (cmd <> '/video'), (cmd <> '/tlive') and (cmd <> '/live')));
    Exit;
  end;
  reply := '';
  for u0 in urls do
  begin
    u := u0;
    // link trang kênh TikTok: đang live → ghi live; không live → không tải cả kênh, gợi ý /tlive
    if (kind = jkVideo) and (q <> qAudio) and IsTikTokProfileUrl(u) then
    begin
      tt := TikTokLiveInfo(TikTokUserOf(u), q);
      if tt.Ok and tt.Live then
        u := TikTokLiveUrl(TikTokUserOf(u))
      else
      begin
        if tt.Ok then
          reply := reply + Format(_('⚪ @%s hiện không live. Gửi "/tlive %s" để tự ghi mỗi khi kênh lên sóng.'), [TikTokUserOf(u), u]) + LineEnding
        else
          reply := reply + Format(_('⚠️ Không kiểm tra được @%s: %s'), [TikTokUserOf(u), tt.Err]) + LineEnding;
        Continue;
      end;
    end;
    if JobMgr.HasUrl(u) then
      reply := reply + Format(_('Đã có trong hàng đợi: %s'), [u]) + LineEnding
    else
    begin
      j := JobMgr.AddUrl(u, kind, q, '');
      FTrack.Values[IntToStr(j.Id)] := Chat;
      if j.Kind = jkLive then
        reply := reply + Format(_('🔴 Đã nhận live #%d: %s – ghi tới khi hết live (rớt mạng tự nối lại).'), [j.Id, j.ChannelName]) + LineEnding
      else
        reply := reply + Format(_('📥 Đã nhận #%d: %s'), [j.Id, u]) + LineEnding;
    end;
  end;
  Send(Chat, Trim(reply));
end;

procedure TTgBot.CheckJobs;
var
  outs: array of TOutMsg;
  i, k: Integer;
  j: TJob;
  id, chat, txt, fn: string;
  chats: TStringArray;
  st: TSettings;
  procedure Add(const C, T, F: string);
  begin
    SetLength(outs, Length(outs) + 1);
    outs[High(outs)].Chat := C;
    outs[High(outs)].Text := T;
    outs[High(outs)].FileName := F;
  end;
begin
  outs := nil;
  chats := TelegramChats;
  st := Store.Settings;
  JobMgr.Lock;
  try
    for i := 0 to JobMgr.Jobs.Count - 1 do
    begin
      j := JobMgr.Job(i);
      if not j.Finished_ then
        Continue;
      id := IntToStr(j.Id);
      if FReported.IndexOf(id) >= 0 then
        Continue;
      FReported.Add(id);
      if not FInit then
        Continue;   // việc đã xong từ trước khi bật bot
      chat := FTrack.Values[id];
      if (chat = '') and not (j.Auto and st.TgAuto) then
        Continue;
      fn := '';
      case j.State of
        jsDone:
          begin
            txt := Format(_('✅ #%d xong: %s'), [j.Id, j.Title]);
            if j.Files.Count > 0 then
            begin
              fn := j.Files[0];
              txt := txt + LineEnding + ExtractFileName(fn) + ' · ' + HumanBytes(FileSizeOf(fn));
              if j.Files.Count > 1 then
                txt := txt + Format(_(' (+%d file)'), [j.Files.Count - 1]);
            end;
            if j.Upload <> '' then
              txt := txt + LineEnding + j.Upload;
            // tải xong nhưng chưa đăng được (VD hết hạn mức YouTube – video giữ lại, tự tải lên lại sau)
            if j.Error <> '' then
              txt := txt + LineEnding + '⚠ ' + j.Error;
          end;
        jsSkipped:
          if j.Kind = jkLive then
          begin
            // live tự phát hiện mà bị bỏ qua (phiên đang ghi / đang xử lý ở việc khác, kênh hết live) – không báo, tránh tin lặp mỗi lần kiểm tra
            if chat = '' then
              Continue;
            txt := Format(_('⏭ #%d bỏ qua: %s'), [j.Id, IfThen(j.Msg <> '', j.Msg, IfThen(j.Error <> '', FriendlyErr(j.Error), j.Title))]);
          end
          else
            txt := Format(_('⏭ #%d đã tải trước đó: %s'), [j.Id, j.Title]);
        jsStopped: txt := Format(_('⏹ #%d đã dừng: %s'), [j.Id, j.Title]);
      else
        txt := Format(_('❌ #%d lỗi: %s'), [j.Id, IfThen(j.Error <> '', FriendlyErr(j.Error), j.Title)]);
      end;
      // gửi kèm file: chỉ cho người gửi link, file nhỏ hơn giới hạn Bot API
      if not ((chat <> '') and st.TgFile and (fn <> '') and (FileSizeOf(fn) > 0) and (FileSizeOf(fn) <= FILE_LIMIT)) then
        fn := '';
      if chat <> '' then
        Add(chat, txt, fn)
      else
        for k := 0 to High(chats) do
          Add(chats[k], txt, '');
    end;
  finally
    JobMgr.Unlock;
  end;
  FInit := True;
  for i := 0 to High(outs) do
    if outs[i].FileName <> '' then
      SendFile(outs[i].Chat, outs[i].FileName, outs[i].Text)
    else
      Send(outs[i].Chat, outs[i].Text);
end;

procedure TTgBot.CheckLive;
var
  now_, msgs: TStringList;
  i: Integer;
  c: TChannel;
  x: string;
begin
  now_ := TStringList.Create;
  msgs := TStringList.Create;
  try
    Store.Lock;
    try
      for i := 0 to Store.Channels.Count - 1 do
      begin
        c := Store.Channel(i);
        if c.Enabled and c.IsLive then
        begin
          now_.Add(c.Id);
          if FLive.IndexOf(c.Id) < 0 then
            msgs.Add(Format(_('🔴 %s đang live – tVideoAuto đang ghi.'), [c.DisplayName]) +
              IfThen(c.LiveTitle <> '', LineEnding + c.LiveTitle, '') + LineEnding + c.LiveUrl);
        end;
      end;
    finally
      Store.Unlock;
    end;
    FLive.Assign(now_);
    if Store.Settings.TgLive then
      for x in TelegramChats do
        for i := 0 to msgs.Count - 1 do
          Send(x, msgs[i]);
  finally
    now_.Free;
    msgs.Free;
  end;
end;

procedure TTgBot.Execute;
var
  body, nm, chat, who, txt: string;
  d, r, m: TJSONData;
  i: Integer;
  first: Boolean;
begin
  first := True;
  while not Terminated do
  begin
    // kết nối: getMe → tên bot
    if not Call('getMe', [], body, 20000) then
    begin
      SetStatus(_('Lỗi kết nối Telegram: ') + LeftStr(Trim(body), 150));
      Nap(30);
      Continue;
    end;
    nm := '';
    try
      d := JsonParse(body);
      try
        nm := d.FindPath('result.username').AsString;
      except
      end;
      d.Free;
    except
    end;
    SetStatus(Format(_('Đã kết nối @%s'), [nm]));
    if first then
    begin
      // menu lệnh khi gõ "/" trong Telegram – app tự cài, không cần vào @BotFather (tắt được ở Cài đặt)
      if Store.Settings.TgMenu then
        Call('setMyCommands', ['commands', BotCommandsJson], body, 20000);
      // lần đầu: ghi nhận việc / kênh live hiện có (không báo lại)
      CheckJobs;
      CheckLive;
      first := False;
    end;
    while not Terminated do
    begin
      if not Call('getUpdates', ['offset', IntToStr(FOffset), 'timeout', '8', 'allowed_updates', '["message"]'],
        body, 20000) then
      begin
        // 409: cùng mã bot đang được máy / chương trình khác hỏi tin (getUpdates) – mỗi bot chỉ dùng cho một máy
        if (Pos('"error_code":409', body) > 0) or (Pos('terminated by other getUpdates', body) > 0) then  {noi18n}
        begin
          SetStatus(_('Bot này đang chạy ở máy khác – mỗi bot chỉ dùng cho một máy. Tạo bot khác cho máy này.'));
          Nap(30);
        end
        else
        begin
          SetStatus(_('Lỗi kết nối Telegram: ') + LeftStr(Trim(body), 150));
          Nap(15);
        end;
        Break;
      end;
      SetStatus(Format(_('Đã kết nối @%s'), [nm]));
      try
        d := JsonParse(body);
      except
        d := nil;
      end;
      if d <> nil then
      try
        r := d.FindPath('result');
        if r is TJSONArray then
          for i := 0 to TJSONArray(r).Count - 1 do
          begin
            m := TJSONArray(r).Items[i];
            FOffset := Max(FOffset, StrToInt64Def(m.FindPath('update_id').AsString, 0) + 1);
            if m.FindPath('message.chat.id') = nil then
              Continue;
            chat := m.FindPath('message.chat.id').AsString;
            who := '';
            if m.FindPath('message.from.username') <> nil then
              who := '@' + m.FindPath('message.from.username').AsString
            else if m.FindPath('message.from.first_name') <> nil then
              who := m.FindPath('message.from.first_name').AsString;
            txt := '';
            if m.FindPath('message.text') <> nil then
              txt := m.FindPath('message.text').AsString
            else if m.FindPath('message.caption') <> nil then
              txt := m.FindPath('message.caption').AsString;
            if txt <> '' then
              Handle(chat, who, txt);
          end;
      finally
        d.Free;
      end;
      CheckJobs;
      CheckLive;
    end;
  end;
end;

{ ---------- bật / tắt ---------- }

procedure StartTelegram;
var
  tok: string;
begin
  if GBot <> nil then
    Exit;
  Store.Lock;
  try
    if not Store.Settings.TgOn then
      Exit;
    tok := Store.Settings.TgToken;
    if StartsStr('b64:', tok) or StartsStr('dpapi:', tok) then
      tok := Unprotect(tok);
    tok := Trim(tok);
  finally
    Store.Unlock;
  end;
  if tok = '' then
  begin
    SetStatus(_('Chưa có mã bot'));
    Exit;
  end;
  TelegramPairCode;
  SetStatus(_('Đang kết nối…'));
  GBot := TTgBot.Create(tok);
end;

procedure StopTelegram;
begin
  if GBot = nil then
    Exit;
  GBot.Terminate;
  GBot.WaitFor;   // tối đa ~20 giây (một lượt getUpdates)
  FreeAndNil(GBot);
  SetStatus('');
end;

procedure RestartTelegram;
begin
  StopTelegram;
  StartTelegram;
end;

initialization
  GLock := TCriticalSection.Create;

finalization
  GLock.Free;
end.
