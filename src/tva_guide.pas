{ tVideoAuto – Hướng dẫn sử dụng nhúng trong app (không cần mạng, luôn khớp phiên bản đang dùng).
  scripts/build-guide.sh: docs/*.md → assets/guide/*.html → assets/tva_guide.res (GUIDE_VI, GUIDE_EN, GUIDE_YT).
  GuideFile giải nén các trang + phông thương hiệu ra thư mục tạm của phiên bản (AssetDir) và trả về đường dẫn trang cần mở;
  giao diện mở bằng cửa sổ Hướng dẫn trong app (WebView2 – tva_browser.OpenGuideWindow) hoặc trình duyệt mặc định. }
unit tva_guide;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

{ đường dẫn trang hướng dẫn (En = bản tiếng Anh); '' nếu exe không có tài nguyên hướng dẫn }
function GuideFile(En: Boolean): string;

implementation

uses
  tva_assets;

const
  Pages: array[0..2] of array[0..1] of string = (
    ('GUIDE_VI', 'huong-dan-su-dung.html'),
    ('GUIDE_EN', 'user-guide.html'),
    ('GUIDE_YT', 'huong-dan-youtube.html'));

{ ghi đè mỗi lần mở (vài chục KB) – bản dựng thử cùng số phiên bản vẫn luôn đúng nội dung mới }
function WritePage(const Res, FileName: string): Boolean;
var
  rs: TStream;
  fs: TFileStream;
begin
  Result := False;
  rs := ResStream(Res);
  if rs = nil then
    Exit;
  try
    try
      fs := TFileStream.Create(AssetDir + FileName, fmCreate);
      try
        fs.CopyFrom(rs, 0);
        Result := True;
      finally
        fs.Free;
      end;
    except
      Result := FileExists(AssetDir + FileName);   // đang mở ở cửa sổ khác (khóa file) → dùng bản đã có
    end;
  finally
    rs.Free;
  end;
end;

function GuideFile(En: Boolean): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to High(Pages) do
    if not WritePage(Pages[i][0], Pages[i][1]) then
      Exit;
  // phông thương hiệu cạnh trang (trang tham chiếu url('Exo2-Regular.ttf')…) – thiếu thì trang dùng phông hệ thống
  AssetFile(ResFontBody, 'Exo2-Regular.ttf');
  AssetFile(ResFontBodyBold, 'Exo2-Bold.ttf');
  AssetFile(ResFontHead, 'ChakraPetch-SemiBold.ttf');
  AssetFile(ResFontHeadBold, 'ChakraPetch-Bold.ttf');
  if En then
    Result := AssetDir + Pages[1][1]
  else
    Result := AssetDir + Pages[0][1];
end;

end.
