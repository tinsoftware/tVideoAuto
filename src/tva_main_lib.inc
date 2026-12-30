{ tVideoAuto – thẻ Thư viện (phần của tva_main, {$I}): tìm video có trên máy theo thư mục.
  Tìm cơ bản: tên (không dấu), đuôi file video, ngày sửa, dung lượng; liên kết Lịch sử (video tải bằng tVideoAuto → kênh, link gốc).
  Quét bằng luồng nền TLibScan (tva_library) – chỉ đọc tên / dung lượng / ngày, không gửi gì ra ngoài.
  Kiểu xem thẻ (ảnh bìa: Lịch sử hoặc TLibThumbs tạo bằng ffmpeg) / bảng; nhóm theo thư mục / ngày sửa;
  Đổi tên theo mẫu, Chuyển vào thư mục (TLibMover – luồng nền, kèm file đi kèm, sửa đường dẫn trong Lịch sử).
  Tìm nâng cao (file trùng lặp, nhận diện loại thật – video đã đổi đuôi, file lớn nhất, theo loại / tuổi file, ổ mạng)
  → tFolderAudit (TfaUrl). }

procedure TMainForm.BuildLibrary;
var
  bar: TPanel;
  i: Integer;
begin
  if FLibHist = nil then   // trạng thái – giữ nguyên khi dựng lại giao diện (đổi ngôn ngữ / cỡ chữ)
  begin
    FLibHist := TStringList.Create;
    FLibHist.Sorted := True;
    FLibHist.Duplicates := dupIgnore;
    FLibGroups := TStringList.Create;
  end;
  bar := MkBar(TsLibrary);
  BtnLibScan := MkBtn(bar, _('Quét lại'), 'scan-search', bkPrimary, @LibScan);
  BtnLibScan.Hint := _('Tìm lại file video trong các thư mục quét (chạy nền, chỉ đọc tên, dung lượng, ngày)');
  BtnLibScan.ShowHint := True;
  BtnLibDirs := MkBtn(bar, _('Thư mục quét'), 'folder-input', bkLight, @LibDirsClick);
  BtnLibDirs.Tag := 1;
  MkBtn(bar, _('Mở file'), 'play', bkLight, @LibOpen);
  MkBtn(bar, _('Mở thư mục'), 'folder-open', bkLight, @LibOpenDir);
  with MkBtn(bar, _('Tải lên / đăng'), 'file-up', bkLight, @LibUpload) do
  begin
    Tag := 1;   // giữ chữ khi thanh hẹp
    Hint := _('Tải các video đang chọn lên YouTube và nền tảng khác theo một quy tắc');
    ShowHint := True;
  end;
  // thao tác ít dùng gom vào "Khác ▾" (đổi tên / chuyển kèm ảnh bìa, phụ đề cùng tên)
  BtnLibMore := MkBtn(bar, _('Thao tác khác'), 'ellipsis', bkLight, @MoreClick);
  BtnLibMore.Tag := 1;
  LibMoreMenu := MkMenu([_('Xử lý video'), _('Cắt và xử lý…'), _('Ảnh bìa…'), '-', _('Đổi tên theo mẫu…'), _('Chuyển vào thư mục…'), _('Chuyển vào Thùng rác'), '-', _('Xuất CSV')],
    [@LibProcess, @LibHighlights, @LibThumb, nil, @LibRename, @LibMove, @LibTrash, nil, @LibExport]);
  MenuIcons(LibMoreMenu, ['wand-sparkles', 'clapperboard', 'image', '', 'text-cursor-input', 'folder-output', 'trash-2', '', 'file-down']);
  BtnLibView := MkBtn(bar, _('Kiểu xem'), 'layout-list', bkLight, @LibViewClick);
  BtnLibGroup := MkBtn(bar, _('Nhóm theo'), 'layers', bkLight, @LibGroupClick);

  BtnLibSort := MkBtn(bar, _('Sắp xếp'), 'arrow-up-down', bkLight, @LibSortClick);
  with MkBtn(bar, _('Tìm nâng cao'), 'external-link', bkLight, @LibAdvanced) do
  begin
    Tag := 1;   // luôn hiện chữ – gợi ý tFolderAudit
    Hint := _('tFolderAudit (cùng nhà phát triển): tìm file trùng lặp, nhận diện video đã đổi đuôi file, file lớn nhất, thống kê theo loại / tuổi file, quét ổ mạng');
    ShowHint := True;
  end;

  // hàng lọc: ô tìm tên · thời gian · dung lượng · chip phạm vi · số video
  LibFilter := TPanel.Create(Self);
  LibFilter.Parent := TsLibrary;
  LibFilter.Align := alTop;
  LibFilter.Top := bar.Top + bar.Height;
  LibFilter.Height := S(84);
  LibFilter.BevelOuter := bvNone;
  LibFilter.Color := clWhite;
  ELibFind := TEdit.Create(Self);
  ELibFind.Parent := LibFilter;
  ELibFind.TextHint := _('Tìm theo tên file (không cần dấu)…');
  ELibFind.OnChange := @LibFilterChange;
  ELibFind.OnKeyDown := @LibKeyDown;
  CLibTime := TTvaCombo.Create(Self);
  CLibTime.Parent := LibFilter;
  CLibTime.Style := csDropDownList;
  CLibTime.Items.Add(_('Mọi thời gian'));
  CLibTime.Items.Add(_('Hôm nay'));
  CLibTime.Items.Add(_('7 ngày qua'));
  CLibTime.Items.Add(_('30 ngày qua'));
  CLibTime.Items.Add(_('1 năm qua'));
  CLibTime.ItemIndex := 0;
  CLibTime.OnChange := @LibFilterChange;
  CLibSize := TTvaCombo.Create(Self);
  CLibSize.Parent := LibFilter;
  CLibSize.Style := csDropDownList;
  CLibSize.Items.Add(_('Mọi dung lượng'));
  CLibSize.Items.Add(_('Dưới 100 MB'));
  CLibSize.Items.Add(_('100 MB – 1 GB'));
  CLibSize.Items.Add(_('Trên 1 GB'));
  CLibSize.ItemIndex := 0;
  CLibSize.OnChange := @LibFilterChange;
  for i := 0 to High(FLibChips) do
  begin
    FLibChips[i] := MkBtn(LibFilter, '', '', bkLight, @LibChipClick);
    FLibChips[i].Tag := i;
    FLibChips[i].Height := S(28);
  end;
  FLibChips[1].Hint := _('Video tải bằng tVideoAuto (có trong Lịch sử) – xem được kênh, link gốc');
  FLibChips[1].ShowHint := True;
  LblLib := TLabel.Create(Self);
  LblLib.Parent := LibFilter;
  LblLib.AutoSize := False;
  LblLib.ShowAccelChar := False;
  LblLib.Font.Color := ClrMuted;
  LibFilter.OnResize := @LibFilterResize;

  LvLib := MkList(TsLibrary, [_('Tên file'), _('Thư mục'), _('Dung lượng'), _('Ngày sửa'), _('Định dạng'), _('Nguồn')],
    [320, 300, 90, 130, 80, 220]);
  LvLib.MultiSelect := True;
  LvLib.OnCustomDrawSubItem := @HistCustomDraw;   // dòng tiêu đề nhóm (Data = nil) chữ đậm, nền xám
  LvLib.OnDblClick := @LibOpen;
  LvLib.OnKeyDown := @LibKeyDown;
  LvLib.OnMouseDown := @ListMouseDown;
  LibMenu := MkMenu([_('Mở file'), _('Mở thư mục'), _('Sao chép đường dẫn'), '-', _('Xử lý video'), _('Cắt và xử lý…'), _('Ảnh bìa…'), _('Tải lên / đăng'),
    _('Mở link gốc'), '-', _('Đổi tên theo mẫu…'), _('Chuyển vào thư mục…'), _('Chuyển vào Thùng rác')],
    [@LibOpen, @LibOpenDir, @LibCopyPath, nil, @LibProcess, @LibHighlights, @LibThumb, @LibUpload, @LibSourceLink, nil, @LibRename, @LibMove, @LibTrash]);
  MenuIcons(LibMenu, ['play', 'folder-open', 'copy', '', 'wand-sparkles', 'clapperboard', 'image', 'file-up', 'external-link', '', 'text-cursor-input',
    'folder-output', 'trash-2']);
  LibMenu.OnPopup := @LibPopup;
  LvLib.PopupMenu := LibMenu;
  FLibList := TJobList.Create(Self);
  FLibList.Parent := TsLibrary;
  FLibList.Align := alClient;
  FLibList.Thumbs := ThumbImages;
  FLibList.EmptyText := _('Chưa có video – bấm Quét lại hoặc bỏ bớt bộ lọc.');
  FLibList.OnAction := @LibRowAction;
  FLibList.OnDblClick := @LibOpen;
  FLibList.PopupMenu := LibMenu;
  LibViewMenu := MkMenu([_('Thẻ (ảnh bìa)'), _('Bảng')], [@LibViewPick, @LibViewPick]);
  MenuIcons(LibViewMenu, ['layout-grid', 'table-2']);
  LibGroupMenu := MkMenu([_('Không nhóm'), _('Thư mục'), _('Ngày sửa')], [@LibGroupPick, @LibGroupPick, @LibGroupPick]);
  MenuIcons(LibGroupMenu, ['', 'folder-tree', 'calendar-days']);
  for i := 0 to 1 do
  begin
    LibViewMenu.Items[i].Tag := i;
    LibViewMenu.Items[i].RadioItem := True;
  end;
  for i := 0 to 2 do
  begin
    LibGroupMenu.Items[i].Tag := i;
    LibGroupMenu.Items[i].RadioItem := True;
  end;
  LibSortMenu := MkMenu([_('Mới sửa gần đây'), _('Tên (A → Z)'), _('Dung lượng (lớn trước)'), _('Thư mục'), '-',
    _('Cũ nhất trước'), _('Tên (Z → A)'), _('Dung lượng (nhỏ trước)')],
    [@LibSortPick, @LibSortPick, @LibSortPick, @LibSortPick, nil, @LibSortPick, @LibSortPick, @LibSortPick]);
  for i := 0 to 3 do
    LibSortMenu.Items[i].Tag := i;
  LibSortMenu.Items[5].Tag := 10;
  LibSortMenu.Items[6].Tag := 11;
  LibSortMenu.Items[7].Tag := 12;
  for i := 0 to LibSortMenu.Items.Count - 1 do
    LibSortMenu.Items[i].RadioItem := LibSortMenu.Items[i].Caption <> '-';
  LibDirMenu := TTvaPopup.Create(Self);
  if not FBuilt then
    FLibScope := 0;
  ApplyLibView;
end;

function TMainForm.LibHistIdx(const Path: string): Integer;
var
  k: Integer;
begin
  Result := -1;
  {$IFDEF LINUX}
  k := FLibHist.IndexOf(Path);
  {$ELSE}
  k := FLibHist.IndexOf(LowerCase(Path));
  {$ENDIF}
  if k >= 0 then
    Result := PtrInt(FLibHist.Objects[k]);
end;

function TMainForm.LibInScope(const It: TLibItem; Scope: Integer): Boolean;
var
  od: string;
begin
  case Scope of
    1: Result := LibHistIdx(It.Path) >= 0;
    2, 3:
      begin
        od := IncludeTrailingPathDelimiter(Store.Settings.OutputDir);
        Result := (Length(It.Path) > Length(od)) and SamePath(Copy(It.Path, 1, Length(od)), od);
        if Scope = 3 then
          Result := not Result;
      end;
  else
    Result := True;
  end;
end;

{ bản đồ file → Lịch sử (video tải bằng tVideoAuto) }
procedure TMainForm.LibRemapHist;
var
  i: Integer;
  p: string;
begin
  FLibHist.Clear;
  for i := 0 to High(FHist) do
    if (FHist[i].FilePath <> '') and not FHist[i].Deleted then
    begin
      p := FHist[i].FilePath;
      {$IFNDEF LINUX}
      p := LowerCase(p);
      {$ENDIF}
      if FLibHist.IndexOf(p) < 0 then
        FLibHist.AddObject(p, TObject(PtrInt(i)));
    end;
end;

procedure TMainForm.LibScan(Sender: TObject);
begin
  if FLibScan <> nil then
  begin
    // đang quét → bấm lần nữa = dừng
    FLibScan.Cancel;
    Exit;
  end;
  FLibScanned := True;
  if Length(FHist) = 0 then
    FHist := HistLoad(2000);
  LibRemapHist;
  FLibDirs := LibDirsOf(Store.Settings.LibDirs, Store.Settings.OutputDir);
  FLibScan := TLibScan.Create(FLibDirs);
  BtnLibScan.Caption := _('Dừng quét');
  BtnLibScan.Icon := 'square';
  BtnLibScan.Parent.Realign;
  BarResize(BtnLibScan.Parent);
  LibPoll;
end;

{ nhịp đồng hồ: cập nhật số file đang quét; quét xong → lấy kết quả, dựng bảng }
procedure TMainForm.LibPoll;
var
  cur: string;
begin
  if FLibScan = nil then
    Exit;
  if not FLibScan.Done then
  begin
    cur := FLibScan.Current;
    LblLib.Caption := Format(_('Đang quét… %d video'), [FLibScan.Found]) + IfThen(cur <> '', ' – ' + cur, '');
    LblLib.Hint := cur;
    Exit;
  end;
  FLib := FLibScan.Items;
  FreeAndNil(FLibScan);
  BtnLibScan.Caption := _('Quét lại');
  BtnLibScan.Icon := 'scan-search';
  BarResize(BtnLibScan.Parent);
  LibFill;
end;

{ so sánh 2 file theo kiểu sắp xếp (Settings.LibSort) }
function LibCmp(const A, B: TLibItem; Mode: Integer): Integer;
var
  asc: Boolean;
  m: Integer;
begin
  asc := Mode >= 10;
  m := Mode mod 10;
  case m of
    1: Result := CompareText(A.Name, B.Name);
    2: Result := -CompareValue(A.Size, B.Size);
    3:
      begin
        Result := CompareText(A.Dir, B.Dir);
        if Result = 0 then
          Result := CompareText(A.Name, B.Name);
      end;
  else
    Result := -CompareValue(A.MTime, B.MTime);
  end;
  if asc and (m <> 3) then
    Result := -Result;
end;

procedure TMainForm.LibFill;
var
  i, j, k, n, mode: Integer;
  q, src: string;
  cut: TDateTime;
  counts: array[0..3] of Integer;
  total: Int64;
  ok: Boolean;
  it: TListItem;
  h: Integer;
  rows, gi: array of Integer;
  caps: array[0..3] of string;
begin
  q := FoldText(Trim(ELibFind.Text));
  case CLibTime.ItemIndex of
    1: cut := Date;
    2: cut := Now - 7;
    3: cut := Now - 30;
    4: cut := Now - 365;
  else
    cut := 0;
  end;
  for k := 0 to 3 do
    counts[k] := 0;
  rows := nil;
  for i := 0 to High(FLib) do
  begin
    ok := (q = '') or (Pos(q, FoldText(FLib[i].Name)) > 0);
    ok := ok and ((cut = 0) or (FLib[i].MTime >= cut));
    case CLibSize.ItemIndex of
      1: ok := ok and (FLib[i].Size < 100 * 1024 * 1024);
      2: ok := ok and (FLib[i].Size >= 100 * 1024 * 1024) and (FLib[i].Size <= 1024 * 1024 * 1024);
      3: ok := ok and (FLib[i].Size > 1024 * 1024 * 1024);
    end;
    if not ok then
      Continue;
    for k := 0 to 3 do
      if LibInScope(FLib[i], k) then
        Inc(counts[k]);
    if LibInScope(FLib[i], FLibScope) then
      Insert(i, rows, Length(rows));
  end;
  // sắp xếp (chèn – danh sách đã lọc, thường vài nghìn dòng)
  mode := Store.Settings.LibSort;
  for i := 1 to High(rows) do
  begin
    k := rows[i];
    j := i - 1;
    while (j >= 0) and (LibCmp(FLib[rows[j]], FLib[k], mode) > 0) do
    begin
      rows[j + 1] := rows[j];
      Dec(j);
    end;
    rows[j + 1] := k;
  end;
  FLibRows := rows;
  caps[0] := _('Tất cả');
  caps[1] := _('Đã tải bằng tVideoAuto');
  caps[2] := _('Thư mục lưu');
  caps[3] := _('Thư mục khác');
  for k := 0 to 3 do
  begin
    FLibChips[k].Caption := Format('%s (%d)', [caps[k], counts[k]]);
    FLibChips[k].Kind := TBtnKind(IfThen(k = FLibScope, Ord(bkPrimary), Ord(bkLight)));
  end;
  LibFilterResize(LibFilter);
  total := 0;
  for n := 0 to High(rows) do
    Inc(total, FLib[rows[n]].Size);
  // nhóm: thứ tự xuất hiện theo kiểu sắp xếp (ngày), thư mục xếp A → Z; -1-k = tiêu đề nhóm k
  FLibGroups.Clear;
  FLibOrder := nil;
  if Store.Settings.LibGroup = 0 then
    FLibOrder := Copy(rows)
  else
  begin
    if Store.Settings.LibGroup = 1 then
    begin
      FLibGroups.Sorted := True;
      FLibGroups.CaseSensitive := False;
    end
    else
      FLibGroups.Sorted := False;
    for n := 0 to High(rows) do
    begin
      q := LibGroupOf(FLib[rows[n]]);
      j := FLibGroups.IndexOf(q);
      if j < 0 then
        FLibGroups.AddObject(q, TObject(PtrInt(1)))
      else
        FLibGroups.Objects[j] := TObject(PtrInt(FLibGroups.Objects[j]) + 1);
    end;
    SetLength(gi, Length(rows));
    for n := 0 to High(rows) do
      gi[n] := FLibGroups.IndexOf(LibGroupOf(FLib[rows[n]]));
    for j := 0 to FLibGroups.Count - 1 do
    begin
      Insert(-1 - j, FLibOrder, Length(FLibOrder));
      for n := 0 to High(rows) do
        if gi[n] = j then
          Insert(rows[n], FLibOrder, Length(FLibOrder));
    end;
  end;
  if FLibList.Visible then
  begin
    LvLib.Items.Clear;
    LibCards;
  end
  else
  begin
    FLibList.SetRows(nil);
    LvLib.Items.BeginUpdate;
    try
      LvLib.Items.Clear;
      for n := 0 to High(FLibOrder) do
      begin
        i := FLibOrder[n];
        if i < 0 then
        begin
          it := LvLib.Items.Add;
          it.Caption := FLibGroups[-1 - i];
          it.Data := nil;
          it.SubItems.Add('—  ' + Format(_('%d video'), [PtrInt(FLibGroups.Objects[-1 - i])]));
          Continue;
        end;
        it := LvLib.Items.Add;
        it.Caption := FLib[i].Name;
        it.Data := Pointer(PtrInt(i + 1));
        it.SubItems.Add(FLib[i].Dir);
        it.SubItems.Add(HumanBytes(FLib[i].Size));
        it.SubItems.Add(FormatDateTime('yyyy-mm-dd hh:nn', FLib[i].MTime));
        it.SubItems.Add(UpperCase(FLib[i].Ext));
        h := LibHistIdx(FLib[i].Path);
        src := '';
        if h >= 0 then
          src := Trim(FHist[h].Channel + IfThen((FHist[h].Channel <> '') and (FHist[h].Platform <> ''), ' · ', '') +
            FHist[h].Platform);
        if (h >= 0) and (src = '') then
          src := AppName;
        it.SubItems.Add(src);
      end;
    finally
      LvLib.Items.EndUpdate;
    end;
  end;
  for k := 0 to LibSortMenu.Items.Count - 1 do
    LibSortMenu.Items[k].Checked := (LibSortMenu.Items[k].Caption <> '-') and (LibSortMenu.Items[k].Tag = mode);
  for k := 0 to LibSortMenu.Items.Count - 1 do
    if LibSortMenu.Items[k].Checked then
      BtnLibSort.Caption := _('Sắp xếp') + ': ' + StripHotkey(LibSortMenu.Items[k].Caption);
  BtnLibSort.Hint := '';
  BarResize(BtnLibSort.Parent);
  if not FLibScanned then
    LblLib.Caption := _('Bấm Quét lại để tìm video trong các thư mục quét.')
  else if (FLibScan = nil) then
    LblLib.Caption := Format(_('%d video · %s · %d thư mục quét'), [Length(rows), HumanBytes(total), Length(FLibDirs)]);
  LblLib.Hint := string.Join(LineEnding, FLibDirs);
  LblLib.ShowHint := True;
end;

procedure TMainForm.LibFilterChange(Sender: TObject);
begin
  // gõ tìm: chờ ngừng gõ 250 ms rồi mới lọc (thư viện hàng chục nghìn file – không lọc lại sau mỗi phím)
  if FLibFilterT = nil then
  begin
    FLibFilterT := TTimer.Create(Self);
    FLibFilterT.Interval := 250;
    FLibFilterT.OnTimer := @LibFilterTick;
  end;
  FLibFilterT.Enabled := False;
  FLibFilterT.Enabled := True;
end;

procedure TMainForm.LibFilterTick(Sender: TObject);
begin
  FLibFilterT.Enabled := False;
  LibFill;
end;

procedure TMainForm.LibFilterResize(Sender: TObject);
var
  k, x, w, y2: Integer;
begin
  w := LibFilter.ClientWidth;
  ELibFind.SetBounds(S(12), S(8), Max(S(160), w - S(12) - S(170) * 2 - S(40)), S(28));
  x := ELibFind.OuterRect.Right + S(10);
  CLibTime.SetBounds(x, ELibFind.Top, S(160), S(28));
  CLibSize.SetBounds(CLibTime.Left + CLibTime.Width + S(8), ELibFind.Top, S(160), S(28));
  y2 := S(48);
  x := S(10);
  for k := 0 to High(FLibChips) do
  begin
    FLibChips[k].FitWidth;
    FLibChips[k].SetBounds(x, y2, FLibChips[k].Width, S(28));
    Inc(x, FLibChips[k].Width + S(6));
  end;
  LblLib.SetBounds(x + S(8), y2 + S(5), Max(S(60), w - x - S(20)), S(20));
end;

procedure TMainForm.LibChipClick(Sender: TObject);
begin
  FLibScope := (Sender as TTvaButton).Tag;
  LibFill;
end;

procedure TMainForm.LibSortClick(Sender: TObject);
var
  p: TPoint;
begin
  p := BtnLibSort.ClientToScreen(Point(0, BtnLibSort.Height));
  LibSortMenu.PopUp(p.X, p.Y);
end;

procedure TMainForm.LibSortPick(Sender: TObject);
begin
  Store.Lock;
  Store.Settings.LibSort := (Sender as TMenuItem).Tag;
  Store.Unlock;
  Store.Save;
  LibFill;
end;

{ menu Thư mục quét: các thư mục đang quét (bấm = bỏ khỏi danh sách) · Thêm thư mục… · Về mặc định }
procedure TMainForm.LibDirsClick(Sender: TObject);
var
  dirs: TStringArray;
  i: Integer;
  mi: TMenuItem;
  p: TPoint;
  icons: array of string;
begin
  LibDirMenu.Items.Clear;
  dirs := LibDirsOf(Store.Settings.LibDirs, Store.Settings.OutputDir);
  icons := nil;
  for i := 0 to High(dirs) do
  begin
    mi := TMenuItem.Create(LibDirMenu);
    mi.Caption := dirs[i];
    mi.Checked := True;
    mi.Tag := i;
    mi.OnClick := @LibDirPick;
    LibDirMenu.Items.Add(mi);
    Insert('folder-open', icons, Length(icons));
  end;
  mi := TMenuItem.Create(LibDirMenu);
  mi.Caption := '-';
  LibDirMenu.Items.Add(mi);
  Insert('', icons, Length(icons));
  mi := TMenuItem.Create(LibDirMenu);
  mi.Caption := _('Thêm thư mục…');
  mi.OnClick := @LibDirAdd;
  LibDirMenu.Items.Add(mi);
  Insert('plus', icons, Length(icons));
  mi := TMenuItem.Create(LibDirMenu);
  mi.Caption := _('Về mặc định (thư mục lưu, Video, Tải về, Màn hình nền)');
  mi.OnClick := @LibDirReset;
  mi.Enabled := Trim(Store.Settings.LibDirs) <> '';
  LibDirMenu.Items.Add(mi);
  Insert('rotate-ccw', icons, Length(icons));
  MenuIcons(LibDirMenu, icons);
  p := BtnLibDirs.ClientToScreen(Point(0, BtnLibDirs.Height));
  LibDirMenu.PopUp(p.X, p.Y);
end;

procedure TMainForm.LibDirPick(Sender: TObject);
var
  dirs: TStringArray;
  k, i: Integer;
  t: string;
begin
  k := (Sender as TMenuItem).Tag;
  dirs := LibDirsOf(Store.Settings.LibDirs, Store.Settings.OutputDir);
  if (k < 0) or (k > High(dirs)) then
    Exit;
  if MessageDlg(AppName, Format(_('Bỏ thư mục "%s" khỏi danh sách quét của Thư viện? (Không xóa gì trên máy.)'), [dirs[k]]),
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  t := '';
  for i := 0 to High(dirs) do
    if i <> k then
      t := t + dirs[i] + LineEnding;
  if Trim(t) = '' then
  begin
    MessageDlg(AppName, _('Cần ít nhất một thư mục quét – thêm thư mục khác trước.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  Store.Lock;
  Store.Settings.LibDirs := TrimRight(t);
  Store.Unlock;
  Store.Save;
  LibScan(nil);
end;

procedure TMainForm.LibDirAdd(Sender: TObject);
var
  dlg: TSelectDirectoryDialog;
  dirs: TStringArray;
  d, t: string;
begin
  dlg := TSelectDirectoryDialog.Create(Self);
  try
    dlg.Title := _('Chọn thư mục có video');
    if not dlg.Execute then
      Exit;
    dirs := LibDirsOf(Store.Settings.LibDirs, Store.Settings.OutputDir);
    for d in dirs do
      if SamePath(d, dlg.FileName) then
        Exit;
    // ổ đĩa / thư mục gốc: nhiều file → nhắc trước (không tự quét cả ổ)
    if (Length(ExcludeTrailingPathDelimiter(dlg.FileName)) <= 3) or (ExcludeTrailingPathDelimiter(dlg.FileName) = '') then
      if MessageDlg(AppName, _('Quét cả ổ đĩa có thể lâu (vài phút). Vẫn thêm?'), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
        Exit;
    t := '';
    for d in dirs do
      t := t + d + LineEnding;
    Store.Lock;
    Store.Settings.LibDirs := t + dlg.FileName;
    Store.Unlock;
    Store.Save;
  finally
    dlg.Free;
  end;
  LibScan(nil);
end;

procedure TMainForm.LibDirReset(Sender: TObject);
begin
  Store.Lock;
  Store.Settings.LibDirs := '';
  Store.Unlock;
  Store.Save;
  LibScan(nil);
end;

function TMainForm.LibSel: TIntegerDynArray;
var
  i, k: Integer;
begin
  Result := nil;
  if FLibList.Visible then
  begin
    for k in FLibList.SelectedIds do
      if (k >= 1) and (k <= Length(FLib)) then
        Insert(k - 1, Result, Length(Result));
    Exit;
  end;
  for i := 0 to LvLib.Items.Count - 1 do
    if LvLib.Items[i].Selected and (LvLib.Items[i].Data <> nil) then
      Insert(PtrInt(LvLib.Items[i].Data) - 1, Result, Length(Result));
  if (Result = nil) and (LvLib.ItemFocused <> nil) and (LvLib.ItemFocused.Data <> nil) then
    Insert(PtrInt(LvLib.ItemFocused.Data) - 1, Result, 0);
end;

function LibPick(Sel: TIntegerDynArray): Boolean;
begin
  Result := Length(Sel) > 0;
  if not Result then
    MessageDlg(AppName, _('Chọn một hoặc nhiều video trong Thư viện (giữ Ctrl / Shift để chọn nhiều).'), mtInformation, [mbOK], 0);
end;

procedure TMainForm.LibOpen(Sender: TObject);
var
  sel: TIntegerDynArray;
begin
  sel := LibSel;
  if LibPick(sel) and FileExists(FLib[sel[0]].Path) then
    OpenDocument(FLib[sel[0]].Path);
end;

procedure TMainForm.LibOpenDir(Sender: TObject);
var
  sel: TIntegerDynArray;
begin
  sel := LibSel;
  if LibPick(sel) then
    OpenDocument(FLib[sel[0]].Dir);
end;

procedure TMainForm.LibCopyPath(Sender: TObject);
var
  sel: TIntegerDynArray;
  k: Integer;
  t: string;
begin
  sel := LibSel;
  if not LibPick(sel) then
    Exit;
  t := '';
  for k in sel do
    t := t + FLib[k].Path + LineEnding;
  Clipboard.AsText := TrimRight(t);
end;

procedure TMainForm.LibProcess(Sender: TObject);
var
  sel: TIntegerDynArray;
  files: array of string;
  k: Integer;
begin
  sel := LibSel;
  if not LibPick(sel) then
    Exit;
  files := nil;
  for k in sel do
    if FileExists(FLib[k].Path) then
      Insert(FLib[k].Path, files, Length(files));
  if Length(files) > 0 then
    ProcAddFiles(files);
  Pages.ActivePage := TsProc;
end;

{ Thư viện › Ảnh bìa…: chọn ảnh bìa cho video đang chọn (tva_thumbdlg) }
procedure TMainForm.LibThumb(Sender: TObject);
var
  sel: TIntegerDynArray;
  k, h: Integer;
begin
  sel := LibSel;
  for k in sel do
    if FileExists(FLib[k].Path) then
    begin
      h := LibHistIdx(FLib[k].Path);
      if h >= 0 then
        ThumbDialog(Self, FLib[k].Path, FHist[h].Title)
      else
        ThumbDialog(Self, FLib[k].Path, ChangeFileExt(ExtractFileName(FLib[k].Path), ''));
      Exit;
    end;
  MessageDlg(AppName, _('Chọn video có file còn trên máy.'), mtInformation, [mbOK], 0);
end;

{ Cắt clip nổi bật: file đầu tiên đang chọn (tiêu đề lấy từ Lịch sử nếu có) }
procedure TMainForm.LibHighlights(Sender: TObject);
var
  sel: TIntegerDynArray;
  k, h: Integer;
  title: string;
begin
  sel := LibSel;
  for k in sel do
    if FileExists(FLib[k].Path) then
    begin
      h := LibHistIdx(FLib[k].Path);
      if h >= 0 then
        title := FHist[h].Title
      else
        title := ChangeFileExt(ExtractFileName(FLib[k].Path), '');
      PvOpenCut(FLib[k].Path);
      RefreshQueue;
      Exit;
    end;
  MessageDlg(AppName, _('Chọn video có file còn trên máy.'), mtInformation, [mbOK], 0);
end;

{ Tải lên / đăng: file có trong Lịch sử dùng bản ghi đó (tiêu đề, kênh, link gốc); file khác → tiêu đề = tên file }
procedure TMainForm.LibUpload(Sender: TObject);
var
  sel: TIntegerDynArray;
  pick: array of THistItem;
  k, h, again, i: Integer;
  it: THistItem;
  del, dupOk: Boolean;
begin
  sel := LibSel;
  if not LibPick(sel) then
    Exit;
  pick := nil;
  again := 0;
  for k in sel do
  begin
    if not FileExists(FLib[k].Path) then
      Continue;
    h := LibHistIdx(FLib[k].Path);
    if h >= 0 then
    begin
      it := FHist[h];
      if (it.Upload <> '') or (it.Links <> '') then
        Inc(again);
    end
    else
    begin
      it := Default(THistItem);
      it.Kind := 'video';
      it.FilePath := FLib[k].Path;
      it.Title := ChangeFileExt(FLib[k].Name, '');
      it.Size := FLib[k].Size;
    end;
    Insert(it, pick, Length(pick));
  end;
  if Length(pick) = 0 then
    Exit;
  if not PickUploadRule(Self, Length(pick), again, FUpRule, del, dupOk) then
    Exit;
  for i := 0 to High(pick) do
    JobMgr.AddUpload(pick[i], FUpRule, del, '', dupOk);
  JobMgr.Tick;
  Pages.ActivePage := TsQueue;
  RefreshQueue;
end;

procedure TMainForm.LibSourceLink(Sender: TObject);
var
  sel: TIntegerDynArray;
  h: Integer;
begin
  sel := LibSel;
  if not LibPick(sel) then
    Exit;
  h := LibHistIdx(FLib[sel[0]].Path);
  if (h >= 0) and (Pos('://', FHist[h].Url) > 0) then
    OpenURL(FHist[h].Url);
end;

procedure TMainForm.LibTrash(Sender: TObject);
var
  sel: TIntegerDynArray;
  k, ok, bad: Integer;
  e, firstErr: string;
  sz: Int64;
begin
  sel := LibSel;
  if not LibPick(sel) then
    Exit;
  sz := 0;
  for k in sel do
    Inc(sz, FLib[k].Size);
  if MessageDlg(AppName, Format(_('Chuyển %d video (%s) vào Thùng rác? Lấy lại được từ Thùng rác của máy.'),
    [Length(sel), HumanBytes(sz)]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  ok := 0;
  bad := 0;
  firstErr := '';
  Screen.Cursor := crHourGlass;
  try
    for k in sel do
      if TrashFile(FLib[k].Path, e) then
      begin
        Inc(ok);
        FLib[k].Path := '';   // đánh dấu đã chuyển – bỏ khỏi danh sách bên dưới
      end
      else
      begin
        Inc(bad);
        if firstErr = '' then
          firstErr := FLib[k].Name + ': ' + e;
      end;
  finally
    Screen.Cursor := crDefault;
  end;
  for k := High(FLib) downto 0 do
    if FLib[k].Path = '' then
      Delete(FLib, k, 1);
  LibFill;
  if bad > 0 then
    MessageDlg(AppName, Format(_('Đã chuyển %d video vào Thùng rác; %d video không chuyển được (file đang mở / không có quyền / máy không có Thùng rác).'),
      [ok, bad]) + LineEnding + firstErr, mtWarning, [mbOK], 0);
end;

procedure TMainForm.LibExport(Sender: TObject);
var
  dlg: TSaveDialog;
  sl: TStringList;
  n, i, h: Integer;
  src: string;
begin
  if Length(FLibRows) = 0 then
  begin
    MessageDlg(AppName, _('Danh sách đang trống – quét hoặc bỏ bớt bộ lọc trước.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  dlg := TSaveDialog.Create(Self);
  sl := TStringList.Create;
  try
    dlg.Title := _('Xuất danh sách video (CSV)');
    dlg.Filter := 'CSV (*.csv)|*.csv';   {noi18n}
    dlg.DefaultExt := 'csv';
    dlg.FileName := 'tVideoAuto-library-' + FormatDateTime('yyyymmdd', Now) + '.csv';   {noi18n}
    dlg.Options := dlg.Options + [ofOverwritePrompt];
    if not dlg.Execute then
      Exit;
    sl.Add(LibCsvHeader);
    for n := 0 to High(FLibRows) do
    begin
      i := FLibRows[n];
      h := LibHistIdx(FLib[i].Path);
      src := '';
      if h >= 0 then
        src := Trim(FHist[h].Channel + ' ' + FHist[h].Url);
      sl.Add(LibCsvLine(FLib[i], src));
    end;
    sl.SaveToFile(dlg.FileName);
    Notify(AppName, Format(_('Đã xuất %d video ra %s'), [Length(FLibRows), ExtractFileName(dlg.FileName)]));
  finally
    sl.Free;
    dlg.Free;
  end;
end;

procedure TMainForm.LibAdvanced(Sender: TObject);
var
  f: TKitFound;
  dirs: TStringArray;
  csv, why: string;
  sl: TStringList;
  i: Integer;
begin
  // tKit Link: gửi các thư mục đang quét sang tFolderAudit (--source-file); chưa có tFA → hộp thoại cài (kèm tính năng)
  why := _('Tìm nâng cao dùng tFolderAudit – app máy tính cùng nhà phát triển tinsoftware:') + LineEnding +
    '• ' + _('tìm file trùng lặp (so nội dung), xử lý có cảnh báo: cách ly, Thùng rác') + LineEnding +
    '• ' + _('nhận diện loại thật theo nội dung: tìm cả video đã đổi đuôi file, file không đuôi, file giả dạng') + LineEnding +
    '• ' + _('cây thư mục theo dung lượng, file lớn nhất, thống kê theo loại file / tuổi file') + LineEnding +
    '• ' + _('quét cả ổ đĩa, ổ mạng nhiều luồng, xuất báo cáo HTML / PDF / CSV');
  f := KitFind('tfa');
  if not f.Ok and not KitInstallDialog('tfa', why, f) then
    Exit;
  dirs := FLibDirs;
  if Length(dirs) = 0 then
    dirs := LibDirsOf(Store.Settings.LibDirs, Store.Settings.OutputDir);
  if KitHasCap(f, 'source-file') and (Length(dirs) > 0) then
  begin
    csv := IncludeTrailingPathDelimiter(GetTempDir) + 'tvideoauto-library-dirs.csv';   {noi18n}
    sl := TStringList.Create;
    try
      for i := 0 to High(dirs) do
        sl.Add(dirs[i]);
      try
        sl.SaveToFile(csv);
      except
        csv := '';
      end;
    finally
      sl.Free;
    end;
    if csv <> '' then
    begin
      KitOpenApp('tfa', ['--source-file', KitQuote(csv), '--name', KitQuote('tVideoAuto')], why);
      Exit;
    end;
  end;
  if KitHasCap(f, 'page') and (Length(dirs) > 0) then
    KitOpenApp('tfa', [KitQuote(dirs[0]), '--page', 'types'], why)
  else
    KitOpenApp('tfa', [], why);
end;

procedure TMainForm.LibPopup(Sender: TObject);
var
  sel: TIntegerDynArray;
  h: Integer;
begin
  sel := LibSel;
  h := -1;
  if Length(sel) > 0 then
    h := LibHistIdx(FLib[sel[0]].Path);
  LibMenu.Items[8].Enabled := (h >= 0) and (Pos('://', FHist[h].Url) > 0);   // Mở link gốc
end;

procedure TMainForm.LibKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Sender = ELibFind then
  begin
    if (Key = VK_DOWN) and FLibList.Visible then
    begin
      Key := 0;
      FLibList.SetFocus;
      FLibList.SelectFirst;
    end
    else if (Key = VK_DOWN) and (LvLib.Items.Count > 0) then
    begin
      Key := 0;
      LvLib.SetFocus;
      LvLib.Items[0].Selected := True;
      LvLib.ItemFocused := LvLib.Items[0];
    end
    else if Key = VK_ESCAPE then
    begin
      Key := 0;
      ELibFind.Text := '';
    end;
    Exit;
  end;
  if Key = VK_RETURN then
  begin
    Key := 0;
    LibOpen(nil);
  end
  else if Key = VK_DELETE then
  begin
    Key := 0;
    LibTrash(nil);
  end
  else if (Key = VK_A) and (ssCtrl in Shift) then
  begin
    Key := 0;
    LvLib.SelectAll;
  end;
end;

{ ---------- kiểu xem / nhóm ---------- }

{ kiểu xem Thư viện: 0 thẻ (ảnh bìa, mặc định) · 1 bảng }
procedure TMainForm.ApplyLibView;
var
  v, g, i: Integer;
begin
  v := EnsureRange(Store.Settings.LibView, 0, 1);
  g := EnsureRange(Store.Settings.LibGroup, 0, 2);
  FLibList.Visible := v = 0;
  LvLib.Visible := v <> 0;
  LvLib.Parent.Visible := v <> 0;   // khung bọc bảng
  for i := 0 to 1 do
    LibViewMenu.Items[i].Checked := i = v;
  for i := 0 to 2 do
    LibGroupMenu.Items[i].Checked := i = g;
  BtnLibView.Caption := _('Kiểu xem') + ': ' + StripHotkey(LibViewMenu.Items[v].Caption);
  BtnLibGroup.Caption := _('Nhóm theo') + ': ' + StripHotkey(LibGroupMenu.Items[g].Caption);
  BtnLibView.Hint := '';    // chú thích khi chỉ còn biểu tượng = chữ mới
  BtnLibGroup.Hint := '';
  BarResize(BtnLibView.Parent);
  if (v = 0) and (FLibThumbs = nil) then
    FLibThumbs := TLibThumbs.Create
  else if (v <> 0) and (FLibThumbs <> nil) then
    FreeAndNil(FLibThumbs);
  LibFill;
end;

procedure TMainForm.LibViewClick(Sender: TObject);
var
  p: TPoint;
begin
  p := BtnLibView.ClientToScreen(Point(0, BtnLibView.Height));
  LibViewMenu.PopUp(p.X, p.Y);
end;

procedure TMainForm.LibViewPick(Sender: TObject);
begin
  Store.Lock;
  Store.Settings.LibView := (Sender as TMenuItem).Tag;
  Store.Unlock;
  Store.Save;
  ApplyLibView;
end;

procedure TMainForm.LibGroupClick(Sender: TObject);
var
  p: TPoint;
begin
  p := BtnLibGroup.ClientToScreen(Point(0, BtnLibGroup.Height));
  LibGroupMenu.PopUp(p.X, p.Y);
end;

procedure TMainForm.LibGroupPick(Sender: TObject);
begin
  Store.Lock;
  Store.Settings.LibGroup := (Sender as TMenuItem).Tag;
  Store.Unlock;
  Store.Save;
  ApplyLibView;
end;

function TMainForm.LibGroupOf(const It: TLibItem): string;
begin
  if Store.Settings.LibGroup = 1 then
    Result := ExcludeTrailingPathDelimiter(It.Dir)
  else if Trunc(It.MTime) = Date then
    Result := _('Hôm nay')
  else if Trunc(It.MTime) = Date - 1 then
    Result := _('Hôm qua')
  else
    Result := FormatDateTime('dd"/"mm"/"yyyy', It.MTime);
end;

{ kiểu xem thẻ: ảnh bìa (Lịch sử → ảnh đã tạo trong library-thumbs), tên, thư mục, ngày · dung lượng · nguồn }
procedure TMainForm.LibCards;
var
  rows: TJobRows;
  r: TJobRow;
  n, i, h: Integer;
  st, th: string;
  want: array of Integer;
begin
  rows := nil;
  want := nil;
  for n := 0 to High(FLibOrder) do
  begin
    i := FLibOrder[n];
    r := Default(TJobRow);
    if i < 0 then
    begin
      r.Id := -1000 - n;
      r.Header := True;
      r.Title := FLibGroups[-1 - i];
      r.Info := Format(_('%d video'), [PtrInt(FLibGroups.Objects[-1 - i])]);
      Insert(r, rows, Length(rows));
      Continue;
    end;
    r.Id := i + 1;
    r.Custom := True;
    r.NoBar := True;
    r.Kind := jkVideo;
    r.KindHint := _('Video');
    r.State := jsDone;
    r.Title := FLib[i].Name;
    if Store.Settings.LibGroup = 1 then
      r.Sub := FLib[i].Path
    else
      r.Sub := FLib[i].Dir;
    r.StateText := FormatDateTime('hh:nn dd"/"mm"/"yyyy', FLib[i].MTime);
    st := HumanBytes(FLib[i].Size);
    h := LibHistIdx(FLib[i].Path);
    th := '';
    if h >= 0 then
    begin
      if FHist[h].Channel <> '' then
        st := st + '  ·  ' + FHist[h].Channel;
      if FHist[h].Platform <> '' then
        r.Badges := _(PlatformNames[PlatformFromKey(FHist[h].Platform)])
      else if Pos('://', FHist[h].Url) > 0 then
        r.Badges := _(PlatformNames[DetectPlatform(FHist[h].Url)])
      else
        r.Badges := AppName;
      if (FHist[h].Title <> '') and (FHist[h].Title <> ChangeFileExt(FLib[i].Name, '')) then
        r.ErrHint := FHist[h].Title;
      th := FHist[h].Thumb;
    end;
    r.Badges := UpperCase(FLib[i].Ext) + IfThen(r.Badges <> '', '|' + r.Badges, '');
    r.Info := st;
    if (th = '') or not FileExists(th) then
    begin
      th := LibThumbFile(FLib[i]);
      if not FileExists(th) then
      begin
        th := '';
        Insert(i, want, Length(want));
      end
      else if FileSizeOf(th) = 0 then
        th := '';   // không tạo được ảnh (file hỏng / định dạng lạ)
    end;
    r.Thumb := ThumbIndex(th);
    r.Main := raOpen;
    r.Minis := nil;
    Insert(raUpload, r.Minis, Length(r.Minis));
    Insert(raDir, r.Minis, Length(r.Minis));
    if (h >= 0) and (Pos('://', FHist[h].Url) > 0) then
      Insert(raBrowser, r.Minis, Length(r.Minis));
    Insert(r, rows, Length(rows));
  end;
  FLibList.SetRows(rows);
  // ảnh bìa còn thiếu: tạo ở nền theo thứ tự đang hiển thị (tối đa 300 mỗi lượt)
  if (FLibThumbs <> nil) and (Length(want) > 0) then
    FLibThumbs.Want(FLib, want, 300);
end;

procedure TMainForm.LibRowAction(Sender: TObject; AId: Integer; Act: TRowAction);
begin
  case Act of
    raOpen: LibOpen(nil);
    raUpload: LibUpload(nil);
    raDir: LibOpenDir(nil);
    raBrowser: LibSourceLink(nil);
  end;
end;

{ ---------- đổi tên theo mẫu / chuyển thư mục ---------- }

{ biến lấy từ Lịch sử (video tải bằng tVideoAuto): channel, title, platform, id }
function TMainForm.LibExtraVars(const It: TLibItem): TStringList;
var
  h: Integer;
begin
  Result := TStringList.Create;
  h := LibHistIdx(It.Path);
  if h < 0 then
    Exit;
  Result.Values['channel'] := FHist[h].Channel;
  Result.Values['title'] := FHist[h].Title;
  if FHist[h].Platform <> '' then
    Result.Values['platform'] := PlatformNames[PlatformFromKey(FHist[h].Platform)]
  else if Pos('://', FHist[h].Url) > 0 then
    Result.Values['platform'] := PlatformNames[DetectPlatform(FHist[h].Url)];
end;

var
  GLibRenSel: TIntegerDynArray;   // video đang đổi tên (cho xem trước trong hộp thoại)
  GLibSeed: Cardinal;             // {random1}… cho cùng kết quả ở xem trước và lúc đổi thật

{ tên mới của từng video theo mẫu – trùng tên (file có sẵn hoặc trong cùng lượt) → thêm (2), (3)… }
function LibPlanNames(F: TMainForm; const Tpl: string; const Sel: TIntegerDynArray): TStringArray;
var
  taken: TStringList;
  k, n: Integer;
  base, dst, stem: string;
  ex: TStringList;
begin
  Result := nil;
  SetLength(Result, Length(Sel));
  RandSeed := GLibSeed;
  taken := TStringList.Create;
  try
    taken.Sorted := True;
    {$IFNDEF LINUX}
    taken.CaseSensitive := False;
    {$ELSE}
    taken.CaseSensitive := True;
    {$ENDIF}
    for k := 0 to High(Sel) do
    begin
      ex := F.LibExtraVars(F.FLib[Sel[k]]);
      try
        stem := LibTplName(Tpl, F.FLib[Sel[k]], k + 1, Length(Sel), ex);
      finally
        ex.Free;
      end;
      base := F.FLib[Sel[k]].Dir;
      base := IncludeTrailingPathDelimiter(base);
      dst := base + stem + ExtractFileExt(F.FLib[Sel[k]].Name);
      n := 1;
      while ((taken.IndexOf(dst) >= 0) or (FileExists(dst) and not SamePath(dst, F.FLib[Sel[k]].Path))) and (n < 1000) do
      begin
        Inc(n);
        dst := base + stem + ' (' + IntToStr(n) + ')' + ExtractFileExt(F.FLib[Sel[k]].Name);
      end;
      taken.Add(dst);
      Result[k] := dst;
    end;
  finally
    taken.Free;
    Randomize;
  end;
end;

type
  TLibPrev = class
    F: TMainForm;
    function Preview(const Tpl: string): string;
  end;

function TLibPrev.Preview(const Tpl: string): string;
var
  dst: TStringArray;
  k: Integer;
begin
  Result := '';
  if Trim(Tpl) = '' then
    Exit;
  dst := LibPlanNames(F, Tpl, Copy(GLibRenSel, 0, 50));
  for k := 0 to High(dst) do
    Result := Result + F.FLib[GLibRenSel[k]].Name + '  →  ' + ExtractFileName(dst[k]) + LineEnding;
  if Length(GLibRenSel) > 50 then
    Result := Result + Format(_('… và %d video khác'), [Length(GLibRenSel) - 50]);
end;

procedure TMainForm.LibRename(Sender: TObject);
var
  sel: TIntegerDynArray;
  tpl: string;
  pv: TLibPrev;
  dst, src, s2, d2: TStringArray;
  k: Integer;
begin
  if FLibMover <> nil then
    Exit;
  sel := LibSel;
  if not LibPick(sel) then
    Exit;
  GLibRenSel := sel;
  GLibSeed := Cardinal(Random(MaxInt));
  tpl := Store.Settings.LibRenameTpl;
  pv := TLibPrev.Create;
  try
    pv.F := Self;
    if not LibRenameDialog(Self, Length(sel), tpl, @pv.Preview) then
      Exit;
  finally
    pv.Free;
  end;
  Store.Lock;
  Store.Settings.LibRenameTpl := tpl;
  Store.Unlock;
  Store.Save;
  dst := LibPlanNames(Self, tpl, sel);
  src := nil;
  s2 := nil;
  d2 := nil;
  for k := 0 to High(sel) do
    if FLib[sel[k]].Path <> dst[k] then
    begin
      Insert(FLib[sel[k]].Path, s2, Length(s2));
      Insert(dst[k], d2, Length(d2));
    end;
  if Length(s2) = 0 then
  begin
    MessageDlg(AppName, _('Tên mới giống tên cũ – không có gì để đổi.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  LibMoveStart(s2, d2, _('Đổi tên'));
end;

procedure TMainForm.LibMove(Sender: TObject);
var
  sel: TIntegerDynArray;
  dlg: TSelectDirectoryDialog;
  dir, dst: string;
  src, d2: TStringArray;
  k, n: Integer;
  taken: TStringList;
  sz: Int64;
begin
  if FLibMover <> nil then
    Exit;
  sel := LibSel;
  if not LibPick(sel) then
    Exit;
  dlg := TSelectDirectoryDialog.Create(Self);
  try
    dlg.Title := Format(_('Chuyển %d video vào thư mục'), [Length(sel)]);
    if FLibDirs <> nil then
      dlg.InitialDir := FLibDirs[0];
    if not dlg.Execute then
      Exit;
    dir := IncludeTrailingPathDelimiter(dlg.FileName);
  finally
    dlg.Free;
  end;
  src := nil;
  d2 := nil;
  sz := 0;
  taken := TStringList.Create;
  try
    taken.Sorted := True;
    for k in sel do
    begin
      if SamePath(FLib[k].Dir, dir) then
        Continue;
      dst := dir + FLib[k].Name;
      n := 1;
      while ((taken.IndexOf(dst) >= 0) or FileExists(dst)) and (n < 1000) do
      begin
        Inc(n);
        dst := dir + ChangeFileExt(FLib[k].Name, '') + ' (' + IntToStr(n) + ')' + ExtractFileExt(FLib[k].Name);
      end;
      taken.Add(dst);
      Insert(FLib[k].Path, src, Length(src));
      Insert(dst, d2, Length(d2));
      Inc(sz, FLib[k].Size);
    end;
  finally
    taken.Free;
  end;
  if Length(src) = 0 then
  begin
    MessageDlg(AppName, _('Các video đã ở sẵn trong thư mục này.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  if MessageDlg(AppName, Format(_('Chuyển %d video (%s) vào %s?'), [Length(src), HumanBytes(sz), dir]) + LineEnding +
    _('Ảnh bìa, phụ đề cùng tên chuyển theo. Trùng tên → thêm (2), (3)… không ghi đè. Khác ổ đĩa thì chép xong mới xóa file cũ.'),
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  LibMoveStart(src, d2, _('Chuyển'));
end;

procedure TMainForm.LibMoveStart(const Srcs, Dsts: TStringArray; const What: string);
begin
  FLibMoveWhat := What;
  FLibMover := TLibMover.Create(Srcs, Dsts);
  LibMovePoll;
end;

{ nhịp đồng hồ: tiến độ đổi tên / chuyển; xong → cập nhật danh sách, Lịch sử, báo lỗi }
procedure TMainForm.LibMovePoll;
var
  k, i, ok, bad: Integer;
  firstErr, e: string;
  olds, news: array of string;
  it: TLibItem;
begin
  if FLibMover = nil then
    Exit;
  if not FLibMover.Done then
  begin
    LblLib.Caption := Format(_('%s… %d / %d video'), [FLibMoveWhat, FLibMover.Progress, Length(FLibMover.Srcs)]);
    Exit;
  end;
  ok := 0;
  bad := 0;
  firstErr := '';
  olds := nil;
  news := nil;
  for k := 0 to High(FLibMover.Srcs) do
  begin
    e := FLibMover.Errs[k];
    if e = '' then
    begin
      Inc(ok);
      Insert(FLibMover.Srcs[k], olds, Length(olds));
      Insert(FLibMover.Dsts[k], news, Length(news));
      for i := 0 to High(FLib) do
        if FLib[i].Path = FLibMover.Srcs[k] then
        begin
          it := FLib[i];
          it.Path := FLibMover.Dsts[k];
          it.Name := ExtractFileName(it.Path);
          it.Dir := ExtractFilePath(it.Path);
          FLib[i] := it;
          Break;
        end;
    end
    else if e <> 'cancel' then
    begin
      Inc(bad);
      if firstErr = '' then
      begin
        case e of
          'exists': e := _('đã có file trùng tên');
          'missing': e := _('file không còn');
          'locked': e := _('file đang mở ở chương trình khác');
          'size': e := _('chép không đủ dung lượng');
        end;
        firstErr := ExtractFileName(FLibMover.Srcs[k]) + ': ' + e;
      end;
    end;
  end;
  FreeAndNil(FLibMover);
  // Lịch sử: đường dẫn mới cho video tải bằng tVideoAuto
  if (Length(olds) > 0) and (HistRenameFiles(olds, news) > 0) then
  begin
    RefreshHistory;
    LibRemapHist;
  end;
  LibFill;
  if bad > 0 then
    MessageDlg(AppName, Format(_('%s xong %d video; %d video không được.'), [FLibMoveWhat, ok, bad]) + LineEnding + firstErr,
      mtWarning, [mbOK], 0)
  else
    Notify(AppName, Format(_('%s xong %d video.'), [FLibMoveWhat, ok]));
end;

{ Quy tắc › Biến ngẫu nhiên }
procedure TMainForm.RRandomVars(Sender: TObject);
begin
  EditRandomVars(Self);
end;
