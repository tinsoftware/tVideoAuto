{ tVideoAuto – lịch sử tải / ghi (DataDir/history.jsonl, mỗi dòng một bản ghi JSON). Không phụ thuộc LCL. }
unit tva_history;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpjson, jsonparser;

type
  THistItem = record
    Time: string;
    Kind: string;        // video | live | playlist
    Platform: string;
    Channel: string;
    Title: string;
    Url: string;
    ChannelUrl: string;  // trang kênh (yt-dlp channel_url / uploader_url) – để "Theo dõi kênh" từ Lịch sử
    FilePath: string;
    Size: Int64;
    Duration: Integer;
    Status: string;      // done | failed | skipped | stopped
    Upload: string;      // link YouTube sau khi tải lên
    Deleted: Boolean;    // file đã xóa khỏi máy sau khi tải lên (quy tắc "Xóa file sau khi tải lên")
    Error: string;
  end;
  THistItems = array of THistItem;

procedure HistAdd(const H: THistItem);
function HistLoad(MaxItems: Integer = 2000): THistItems;   // mới nhất trước
procedure HistClear;
function HistFile: string;

implementation

uses
  tva_sys;

var
  HLock: TRTLCriticalSection;

function HistFile: string;
begin
  Result := DataDir + 'history.jsonl';
end;

procedure HistAdd(const H: THistItem);
var
  o: TJSONObject;
  f: TextFile;
begin
  o := TJSONObject.Create;
  try
    o.Add('time', H.Time);
    o.Add('kind', H.Kind);
    o.Add('platform', H.Platform);
    o.Add('channel', H.Channel);
    o.Add('title', H.Title);
    o.Add('url', H.Url);
    o.Add('file', H.FilePath);
    o.Add('size', H.Size);
    o.Add('duration', H.Duration);
    o.Add('status', H.Status);
    o.Add('upload', H.Upload);
    if H.Deleted then
      o.Add('deleted', True);
    if H.ChannelUrl <> '' then
      o.Add('channelUrl', H.ChannelUrl);
    o.Add('error', H.Error);
    EnterCriticalSection(HLock);
    try
      AssignFile(f, HistFile);
      if FileExists(HistFile) then
        Append(f)
      else
        Rewrite(f);
      WriteLn(f, o.AsJSON);
      CloseFile(f);
    finally
      LeaveCriticalSection(HLock);
    end;
  finally
    o.Free;
  end;
end;

function HistLoad(MaxItems: Integer): THistItems;
var
  sl: TStringList;
  i, n: Integer;
  d: TJSONData;
  o: TJSONObject;
begin
  Result := nil;
  if not FileExists(HistFile) then
    Exit;
  sl := TStringList.Create;
  try
    EnterCriticalSection(HLock);
    try
      sl.LoadFromFile(HistFile);
    finally
      LeaveCriticalSection(HLock);
    end;
    n := 0;
    for i := sl.Count - 1 downto 0 do
    begin
      if n >= MaxItems then
        Break;
      try
        d := GetJSON(sl[i]);
      except
        Continue;
      end;
      if d is TJSONObject then
      begin
        o := TJSONObject(d);
        SetLength(Result, n + 1);
        with Result[n] do
        begin
          Time := o.Get('time', '');
          Kind := o.Get('kind', '');
          Platform := o.Get('platform', '');
          Channel := o.Get('channel', '');
          Title := o.Get('title', '');
          Url := o.Get('url', '');
          FilePath := o.Get('file', '');
          Size := o.Get('size', Int64(0));
          Duration := o.Get('duration', 0);
          Status := o.Get('status', '');
          Upload := o.Get('upload', '');
          Deleted := o.Get('deleted', False);
          ChannelUrl := o.Get('channelUrl', '');
          Error := o.Get('error', '');
        end;
        Inc(n);
      end;
      d.Free;
    end;
  finally
    sl.Free;
  end;
end;

procedure HistClear;
begin
  EnterCriticalSection(HLock);
  try
    if FileExists(HistFile) then
      DeleteFile(HistFile);
  finally
    LeaveCriticalSection(HLock);
  end;
end;

initialization
  InitCriticalSection(HLock);

finalization
  DoneCriticalSection(HLock);
end.
