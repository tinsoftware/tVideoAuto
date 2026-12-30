{ tVideoAuto – Gợi ý tiêu đề / mô tả / hashtag bằng AI (tuỳ chọn): gọi Claude Messages API của Anthropic bằng curl
  (Free Pascal không có SDK chính thức) với khoá API của chính người dùng (Settings.AiKey, mã hoá bằng Protect).
  - POST https://api.anthropic.com/v1/messages · x-api-key (trong file header 0600, không lộ trên dòng lệnh) · anthropic-version 2026-10-21
  - mô hình Settings.AiModel (mặc định claude-opus-5-6), output_config.effort = low (việc viết ngắn), đầu ra có cấu trúc
    output_config.format = json_schema → JSON {titles[], description, hashtags[]}
  - bị từ chối (stop_reason refusal): fallbacks "default" + beta server-side-fallback-2026-07-01 để API tự chạy lại bằng mô hình dự phòng
  - kiểm stop_reason trước khi đọc: refusal / schema_enforcement_failed (thử lại 1 lần) / max_tokens → báo lỗi, không đoán
  - nội dung gửi đi: tiêu đề gốc, kênh, nền tảng đích, đoạn phụ đề (nếu có .srt cạnh video) – không gửi file video.
  Thử: TVA_AI_API = địa chỉ máy chủ giả (tests/fake_ai.py). Không phụ thuộc LCL. }
unit tva_ai;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

type
  TAiSuggest = record
    Titles: TStringArray;
    Description: string;
    Hashtags: TStringArray;
  end;

const
  AI_DEFAULT_MODEL = 'claude-opus-5-6';
  AI_TRANSCRIPT_MAX = 12000;   // ký tự phụ đề gửi kèm (phần đầu video – đủ để hiểu nội dung; có ghi rõ cho mô hình là trích đoạn)

{ đã có khoá API }
function AiReady: Boolean;
{ Title = tiêu đề gốc / tên file, Channel = kênh, Target = nơi đăng (VD "YouTube Shorts"), Transcript = phụ đề (có thể rỗng),
  Lang = ngôn ngữ viết ('vi' / 'en'…) → 5 tiêu đề, mô tả, hashtag; Err = lỗi đã dịch }
function AiSuggest(const Title, Channel, Target, Transcript, Lang: string; out S: TAiSuggest; out Err: string): Boolean;
{ chữ phụ đề từ file .srt (bỏ số thứ tự / mốc thời gian) }
function SrtPlainText(const Srt: string): string;

implementation

uses
  StrUtils, Math, fpjson, tva_sys, tva_model, tva_i18n, tva_youtube;

const
  AI_URL = 'https://api.anthropic.com/v1/messages';

function ApiUrl: string;
begin
  Result := GetEnvironmentVariable('TVA_AI_API');
  if Result = '' then
    Result := AI_URL;
end;

function AiReady: Boolean;
begin
  Store.Lock;
  try
    Result := Store.Settings.AiKey <> '';
  finally
    Store.Unlock;
  end;
end;

function SrtPlainText(const Srt: string): string;
var
  sl: TStringList;
  ln: string;
begin
  Result := '';
  if (Srt = '') or not FileExists(Srt) then
    Exit;
  sl := TStringList.Create;
  try
    try
      sl.LoadFromFile(Srt);
    except
      Exit;
    end;
    for ln in sl do
    begin
      if (Trim(ln) = '') or (StrToIntDef(Trim(ln), -1) >= 0) or (Pos('-->', ln) > 0) then
        Continue;
      Result := Result + Trim(ln) + ' ';
    end;
  finally
    sl.Free;
  end;
  Result := Trim(Result);
end;

function Schema: TJSONObject;
begin
  Result := TJSONObject.Create([
    'type', 'object',
    'properties', TJSONObject.Create([
      'titles', TJSONObject.Create(['type', 'array', 'items', TJSONObject.Create(['type', 'string']),
        'description', '5 different titles, each at most 90 characters']),
      'description', TJSONObject.Create(['type', 'string', 'description', 'video description, 2-4 sentences']),
      'hashtags', TJSONObject.Create(['type', 'array', 'items', TJSONObject.Create(['type', 'string']),
        'description', '5-10 hashtags, each starting with #'])]),
    'required', TJSONArray.Create(['titles', 'description', 'hashtags']),
    'additionalProperties', False]);
end;

function BuildBody(const Model, Title, Channel, Target, Transcript, Lang: string): string;
var
  o, oc, fmt: TJSONObject;
  msg, msgs: TJSONArray;
  u, tr, langName: string;
begin
  tr := Transcript;
  if Length(tr) > AI_TRANSCRIPT_MAX then
    tr := Copy(tr, 1, AI_TRANSCRIPT_MAX) + ' […]';
  if Lang = 'en' then langName := 'English' else langName := 'Vietnamese (with full diacritics)';
  u := 'Write publishing metadata for this video.' + LineEnding +
    'Language: ' + langName + LineEnding +
    'Destination: ' + IfThen(Target <> '', Target, 'YouTube') + LineEnding +
    'Original title / file name: ' + Title + LineEnding +
    IfThen(Channel <> '', 'Channel: ' + Channel + LineEnding, '') +
    IfThen(tr <> '', 'Transcript excerpt (speech recognition, may contain errors' +
      IfThen(Length(Transcript) > AI_TRANSCRIPT_MAX, '; only the beginning of the video', '') + '):' + LineEnding + tr + LineEnding,
      'No transcript is available – base the suggestions on the title only and do not invent details.' + LineEnding);
  o := TJSONObject.Create;
  try
    o.Add('model', Model);
    o.Add('max_tokens', 4000);
    o.Add('system', 'You write titles, descriptions and hashtags for short-form and long-form social videos. ' +
      'Titles are specific and honest about what the video shows (no clickbait that the video does not deliver, no ALL CAPS sentences), ' +
      'fit the destination platform, and vary in angle. Never add facts that are not in the title or transcript. ' +
      'Hashtags are relevant, mix broad and niche, and contain no spaces.');
    msgs := TJSONArray.Create;
    msg := TJSONArray.Create;
    msg.Add(TJSONObject.Create(['type', 'text', 'text', u]));
    msgs.Add(TJSONObject.Create(['role', 'user', 'content', msg]));
    o.Add('messages', msgs);
    fmt := TJSONObject.Create(['type', 'json_schema', 'schema', Schema]);
    oc := TJSONObject.Create(['effort', 'low', 'format', fmt]);
    o.Add('output_config', oc);
    o.Add('fallbacks', 'default');   // bị bộ lọc an toàn từ chối → API tự chạy lại bằng mô hình dự phòng
    Result := o.AsJSON;
  finally
    o.Free;
  end;
end;

function AiSuggest(const Title, Channel, Target, Transcript, Lang: string; out S: TAiSuggest; out Err: string): Boolean;
var
  key, model, hdr, bodyF, outF, o, body, stop, txt, t: string;
  code, i, k, tries: Integer;
  d, c, arr: TJSONData;
  j: TJSONData;
  args: TStringArray;
begin
  Result := False;
  S := Default(TAiSuggest);
  Err := '';
  Store.Lock;
  try
    key := Unprotect(Store.Settings.AiKey);
    model := Trim(Store.Settings.AiModel);
  finally
    Store.Unlock;
  end;
  if model = '' then
    model := AI_DEFAULT_MODEL;
  if key = '' then
  begin
    Err := _('Chưa có khoá API – Cài đặt › Tải lên & đăng › Gợi ý AI.');
    Exit;
  end;
  if CurlExe = '' then
  begin
    Err := _('Thiếu curl.');
    Exit;
  end;
  hdr := DataDir + 'ai-hdr-' + RandomToken(6) + '.txt';
  bodyF := DataDir + 'ai-body-' + RandomToken(6) + '.json';
  outF := DataDir + 'ai-out-' + RandomToken(6) + '.json';
  try
    // khoá API chỉ nằm trong file 0600 (curl -H @file) – không lộ trên dòng lệnh / danh sách tiến trình
    WriteSecretFile(hdr, 'x-api-key: ' + key + LineEnding + 'anthropic-version: 2026-10-21' + LineEnding +
      'anthropic-beta: server-side-fallback-2026-07-01' + LineEnding + 'content-type: application/json' + LineEnding);
    with TStringList.Create do
    try
      Text := BuildBody(model, Title, Channel, Target, Transcript, Lang);
      SaveToFile(bodyF);
    finally
      Free;
    end;
    for tries := 1 to 2 do
    begin
      args := ['-sS', '-m', '180', '-o', outF, '-w', '%{http_code}', '-H', '@' + hdr, '--data-binary', '@' + bodyF];
      args := Concat(args, CurlProxyArgs(Store.Settings.Proxy));
      args := Concat(args, [ApiUrl]);
      if RunCapture(CurlExe, args, o, 200000) <> 0 then
      begin
        Err := _('Không kết nối được máy chủ AI: ') + Trim(o);
        Exit;
      end;
      code := StrToIntDef(Trim(RightStr(Trim(o), 3)), 0);
      body := '';
      if FileExists(outF) then
        with TStringList.Create do
        try
          LoadFromFile(outF);
          body := Text;
        finally
          Free;
        end;
      d := nil;
      try
        d := JsonParse(body);
      except
        d := nil;
      end;
      try
        if code <> 200 then
        begin
          case code of
            401, 403: Err := _('Khoá API không hợp lệ hoặc không có quyền.');
            429: Err := _('Đang gửi quá nhiều yêu cầu tới AI – thử lại sau ít phút.');
            529, 503: Err := _('Máy chủ AI đang quá tải – thử lại sau.');
          else
            Err := 'HTTP ' + IntToStr(code);
          end;
          if (d is TJSONObject) and (TJSONObject(d).FindPath('error.message') <> nil) then
            Err := Err + ' (' + TJSONObject(d).FindPath('error.message').AsString + ')';
          Exit;
        end;
        if not (d is TJSONObject) then
        begin
          Err := _('Máy chủ AI trả về dữ liệu không đọc được.');
          Exit;
        end;
        stop := TJSONObject(d).Get('stop_reason', '');
        if stop = 'schema_enforcement_failed' then
        begin
          if tries = 1 then
            Continue;   // gửi lại một lần có thể thành công
          Err := _('AI không trả về đúng định dạng – thử lại.');
          Exit;
        end;
        if stop = 'refusal' then
        begin
          Err := _('AI từ chối nội dung này.');
          Exit;
        end;
        if stop = 'max_tokens' then
        begin
          Err := _('Câu trả lời của AI bị cắt ngắn – thử lại.');
          Exit;
        end;
        // JSON ở khối text CUỐI (đọc theo khoá, không theo thứ tự)
        txt := '';
        c := TJSONObject(d).Find('content');
        if c is TJSONArray then
          for i := 0 to TJSONArray(c).Count - 1 do
            if (TJSONArray(c).Items[i] is TJSONObject) and (TJSONObject(TJSONArray(c).Items[i]).Get('type', '') = 'text') then
              txt := TJSONObject(TJSONArray(c).Items[i]).Get('text', '');
        j := nil;
        try
          j := JsonParse(txt);
        except
          j := nil;
        end;
        try
          if not (j is TJSONObject) then
          begin
            Err := _('AI không trả về đúng định dạng – thử lại.');
            Exit;
          end;
          arr := TJSONObject(j).Find('titles');
          if arr is TJSONArray then
            for k := 0 to TJSONArray(arr).Count - 1 do
            begin
              t := Trim(TJSONArray(arr).Items[k].AsString);
              if t <> '' then
                S.Titles := Concat(S.Titles, [t]);
            end;
          S.Description := Trim(TJSONObject(j).Get('description', ''));
          arr := TJSONObject(j).Find('hashtags');
          if arr is TJSONArray then
            for k := 0 to TJSONArray(arr).Count - 1 do
            begin
              t := StringReplace(Trim(TJSONArray(arr).Items[k].AsString), ' ', '', [rfReplaceAll]);
              if (t <> '') and (t[1] <> '#') then
                t := '#' + t;
              if t <> '' then
                S.Hashtags := Concat(S.Hashtags, [t]);
            end;
          Result := Length(S.Titles) > 0;
          if not Result then
            Err := _('AI không trả về tiêu đề nào.');
          Exit;
        finally
          j.Free;
        end;
      finally
        d.Free;
      end;
    end;
  finally
    DeleteFile(hdr);
    DeleteFile(bodyF);
    DeleteFile(outF);
  end;
end;

end.
