{ tVideoAuto – cửa sổ chính.
  Thanh tải nhanh (dán link → TẢI XUỐNG) luôn ở trên; các thẻ: Hàng đợi · Lịch sử · Thư viện · Kênh theo dõi · Quy tắc · Xử lý video · Cài đặt.
  Chạy nền ở khay hệ thống: đóng cửa sổ vẫn theo dõi kênh & ghi live. Giao diện dựng bằng code (không .lfm). }
unit tva_main;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, StrUtils, Math, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls, ComCtrls, Menus, Spin,
  LCLType, LCLIntf, Clipbrd, tva_ui, tva_model, tva_jobs, tva_proc, tva_history, tva_update, tva_joblist, tva_combo, tva_field, tva_menu, tva_pagesrc, tva_pagedlg, tva_browser, tva_clipnote, tva_procview, tva_guideform, tva_subnav, tva_library, tva_postsched, tva_hldlg, tva_youtube, tva_cleanup, tva_hotdir;

const
  { cột thêm của hàng đợi (ẩn / hiện ở menu Kiểu xem) – khóa lưu trong Settings.QueueCols, cột thứ 9.. }
  QExtraCols: array[0..3] of string = ('fmt', 'dir', 'added', 'done');
  QFIRST_EXTRA = 9;

type
  TIntArr = array of Integer;

  { nguồn để đưa vào Kênh theo dõi (từ Lịch sử / Hàng đợi) }
  TWatchSrc = record
    Url, ChannelUrl, Channel, Title: string;
  end;
  TWatchSrcs = array of TWatchSrc;

  { TBgTask – việc chạy nền ngắn (cài công cụ, đăng nhập YouTube) để cửa sổ không bị đơ }

  { TUpdTask – kiểm tra / tải bản mới từ GitHub Releases }
  TUpdTask = class(TThread)
  public
    Download: Boolean;
    Manual: Boolean;
    Info: TUpdateInfo;
    Zip, Err: string;
    Ok: Boolean;
    constructor Create(ADownload, AManual: Boolean; const AInfo: TUpdateInfo);
  protected
    procedure Execute; override;
  end;

  TBgTask = class(TThread)
  public
    Kind: Integer;       // 1 = cài công cụ, 2 = cập nhật yt-dlp, 3 = đăng nhập YouTube, 4 = đọc phiên bản
    Log: TStringList;
    Ok: Boolean;
    Text: string;
    constructor Create(AKind: Integer);
    destructor Destroy; override;
    procedure AddLog(const S: string);
  protected
    procedure Execute; override;
  end;

  { một file trong thẻ Xử lý video – mỗi file giữ chuỗi xử lý riêng (LvProc.Items[i].Data) }
  TProcItem = class
    Path, Spec: string;
    Info: TMediaInfo;
    Probed: Boolean;
    Own: Boolean;           // Cài đặt riêng (False = theo Cài đặt chung)
    CutMode: Integer;       // 0 cả video · 1 đoạn hay nhất · 2 tự chọn đoạn
    Cut: TCutState;         // số / độ dài đoạn hay nhất + các đoạn đã chọn (tva_hldlg)
    PostRule: string;       // xong thì đăng theo quy tắc ('' = chỉ lưu)
    SizeB: Int64;           // cỡ file đã đọc (-1 = chưa) – không hỏi ổ đĩa mỗi lần vẽ danh sách
    function Size: Int64;
  end;

  { Xử lý video › Xuất: khung hình thẻ thành phẩm / bản chạy thử vài giây (tva_main_proc.inc) }
  TPvFrameJob = class(TThread)
  public
    Src, VF, Dst, Err, Spec: string;
    T, Len: Double;
    Ok, Trial: Boolean;
    OutFile: string;
    Tag: Integer;
  protected
    procedure Execute; override;
  end;

  { đọc thông tin file (thời lượng…) ở luồng nền để tính thời lượng kết quả trong danh sách }
  TProbeThread = class(TThread)
  public
    Src: string;
    Info: TMediaInfo;
  protected
    procedure Execute; override;
  end;

  { mở link rút gọn / chia sẻ (đọc chuyển hướng bằng curl) cho gợi ý từ bảng tạm }
  TExpandThread = class(TThread)
  public
    Url, Final: string;
  protected
    procedure Execute; override;
  end;

  { TMainForm }

  TMainForm = class(TForm)
  private
    { ===== TRƯỜNG GIAO DIỆN: mọi trường trỏ tới component do BuildUI tạo – CHỈ khai báo giữa FUiFirst và FUiLast,
      và CHỈ kiểu lớp TComponent (hoặc mảng tĩnh của chúng). Không string / mảng động / số / record / đối tượng không
      phải component ở đây. DestroyUi (đổi ngôn ngữ / cỡ chữ) chỉ quét từ @FUiFirst tới @FUiLast và gán nil ô nào trỏ vào
      component vừa huỷ; CheckUiFields (chạy thử TVA_RELIVE_LOG) kiểm tra mọi ô là nil hoặc component còn sống. ===== }
    FUiFirst: Pointer;
    Header: TTvaHeader;
    QuickBar: TPanel;
    EUrl: TEdit;
    CQuality, CRule: TTvaCombo;
    // thanh tùy chọn nhanh (dưới ô dán link) – như EaseUS / 4K Video Downloader
    OptBar: TPanel;
    CType, CFmtQ, CSubQ: TTvaCombo;
    XThumbQ: TCheckBox;
    BtnSaveTo: TTvaButton;
    LblType, LblQual, LblFmt, LblSub, LblProf: TLabel;
    CProf: TTvaCombo;                // hồ sơ tải (chọn → điền các ô bên cạnh)
    BtnGo, BtnAll, BtnPaste, BtnOpts, BtnSrc, BtnWeb, BtnBulk, BtnSort: TTvaButton;
    SortMenu: TPopupMenu;
    SelBar: TPanel;            // Hàng đợi: thanh thao tác khi chọn từ 2 mục
    LblSel: TLabel;
    FSelBtns: array[0..6] of TTvaButton;
    LblDlOpts: TLabel;
    Pages: TPageControl;
    TabBar: TTabBar;
    TsQueue, TsChannels, TsHistory, TsRules, TsProc, TsSettings: TTabSheet;
    // ---- Lịch đăng (tva_postsched)
    TsSched: TTabSheet;
    LvSched: TListView;
    LblSched: TLabel;
    BestPb: TPaintBox;
    WeekPb: TPaintBox;                     // Lịch đăng › Lịch tuần (tva_main_week.inc)
    BtnSchView: TTvaButton;
    BestCombo: TTvaCombo;
    // ---- Thư viện (tva_main_lib.inc)
    TsLibrary: TTabSheet;
    LvLib: TListView;
    LibFilter: TPanel;
    ELibFind: TEdit;
    CLibTime, CLibSize: TTvaCombo;
    FLibChips: array[0..3] of TTvaButton;
    LblLib: TLabel;
    BtnLibScan, BtnLibSort, BtnLibDirs: TTvaButton;
    LibMenu, LibSortMenu, LibDirMenu: TPopupMenu;
    FLibList: TJobList;            // kiểu xem thẻ (ảnh bìa)
    BtnLibView, BtnLibGroup, BtnLibMore, BtnHMore: TTvaButton;
    LibMoreMenu, HMoreMenu: TPopupMenu;   // nút "Khác ▾" – thao tác ít dùng
    LibViewMenu, LibGroupMenu: TPopupMenu;
    LvQueue, LvChannels, LvHistory, LvRules: TListView;
    FLibFilterT: TTimer;             // Thư viện: lọc sau khi ngừng gõ
    FLinkMenu: TTvaPopup;          // menu chọn link đã đăng (YouTube + nền tảng khác)
    StatusBar: TPanel;
    LblStatus: TLabel;
    BtnMonitor, BtnOut: TTvaButton;
    Usage: TTvaUsageBar;
    Promo: TTvaPromo;                 // giới thiệu app tinsoftware khác – tFolderAudit, tNetKit xoay vòng (cạnh dung lượng ổ)
    QueueMenu, HistMenu, ChanMenu: TPopupMenu;
    QueueImages, QueueImagesSm, ThumbImages: TImageList;
    ViewMenu: TPopupMenu;
    BtnView: TTvaButton;
    // hàng đợi: lọc theo trạng thái (chip có số đếm) + dải báo lỗi của dòng đang chọn
    FilterBar: TPanel;
    FChips: array[0..5] of TTvaButton;
    ErrBar: TPanel;
    LblErr: TLabel;
    FJobList: TJobList;              // kiểu xem "Thẻ": ảnh bìa, tiêu đề đậm, thanh tiến độ, dòng lỗi, nút thao tác
    // Lịch sử / Kênh theo dõi: kiểu xem thẻ (mặc định) hoặc bảng; Lịch sử nhóm theo ngày / kênh…
    FHistList, FChanList: TJobList;
    HViewMenu, HGroupMenu, CViewMenu: TPopupMenu;
    BtnHView, BtnHGroup, BtnCView, BtnHStats: TTvaButton;
    FErrBtns: array[0..2] of TTvaButton;
    // Lịch sử: lọc theo dạng (bấm chú giải màu – rỗng = tất cả), số bản ghi mỗi dạng, vùng từng nút lọc
    FHistLegend: TPaintBox;
    // thanh đầu: ngôn ngữ, cỡ chữ, cập nhật
    HdrBar: TPanel;
    BtnLang, BtnZoom, BtnUpd, BtnHelp, BtnSettings, BtnAbout: TTvaButton;
    LangMenu, ZoomMenu: TPopupMenu;
    XUpdCheck: TCheckBox;
    XClip: TCheckBox;
    SClipMax: TTvaSpin;
    ClipNotes: TClipNotes;
    LblUpd, LblClean, LblPro: TLabel;
    // Telegram
    XTg, XTgLive, XTgAuto, XTgFile: TCheckBox;
    // Cài đặt › Trợ lý AI (MCP): đoạn cấu hình Claude Desktop / Claude Code / VS Code, trạng thái, MCP từ xa
    XMcpOn, XMcpWrite, XMcpUpload, XMcpRemote: TCheckBox;
    MemoMcp: array[0..3] of TMemo;
    LblMcp, LblMcpRemote, LblMcpUrl: TLabel;
    LblExtBrowser: TLabel;                 // Ứng dụng liên kết › Trình duyệt (extension tKit tinsoftware – tkit_browser)
    LblInstDir: TLabel;
    ETgToken, ETgChats: TEdit;
    EAiKey: TEdit;
    CAiModel: TTvaCombo;
    LblTg, LblTgPair: TLabel;
    // cài đặt
    SetBox: TScrollBox;          // trang Cài đặt đang dựng / đang xem
    SetNav: TTvaSubNav;
    EOut, ERate, EProxy, EWindow, ECookieFile, EClientId, EClientSecret: TEdit;
    SPar, SLive, SPerSite, SReqGap, SLiveBudget, SRetry: TTvaSpin;
    BtnCaution: array[0..3] of TTvaButton;   // Mức thận trọng: Tắt · Cân bằng · Cẩn thận · Tuỳ chỉnh
    LblCaution: TLabel;
    XH264, XMonitor, XTray, XStartMin, XNotify, XAutoStart, XArchive: TCheckBox;
    EMonWin, ELiveDelay: TEdit;
    CTikCodec: TTvaCombo;
    SMinFree: TTvaSpin;
    CClean, CCleanArc: TTvaCombo;
    SCleanDays, SCleanGB: TTvaSpin;
    CCookie, CLang, CZoom: TTvaCombo;
    LblTools, LblYtq: TLabel;
    LvYt, LvUp: TListView;           // Cài đặt › Tải lên & đăng: tài khoản YouTube / nền tảng khác
    SpYtMax: TTvaSpin;
    LblGc: TLabel;                  // trạng thái kết nối Google Cloud (đọc hạn mức thật)
    BtnGcConn: TTvaButton;
    XYtSync: TCheckBox;
    XTrackViews, XThumbSwap: TCheckBox;
    EHotDir: TEdit;                        // Cài đặt › Tải lên & đăng › Thư mục nóng (tva_hotdir)
    CHotRule: TTvaCombo;
    CSubModel, CSubLang: TTvaCombo;
    LblSubs: TLabel;
    BtnUpAdd: TTvaButton;
    UpKindMenu: TPopupMenu;
    MemoLog: TMemo;
    // xử lý video
    LvProc: TListView;
    ProcPreview: TProcPreview;
    LbSteps: TListBox;
    CPreset, CStepKind, CStepVal: TTvaCombo;
    ESpec, EProcOut: TEdit;
    LblSpec: TLabel;
    // Xử lý video kiểu mới (tva_main_proc.inc)
    PvList: TListBox;
    LblPvCount, LblPvScope, LblPvSum, LblPvSrc, LblPvCutNote, LblPvCutEmpty, LblPvPostNote: TLabel;
    BtnPvOwn, BtnPvCommon, BtnPvBack, BtnPvNext, BtnPvAll, BtnPvAdv: TTvaButton;
    BtnPvStep: array[1..4] of TTvaButton;
    PnlPvBar, PnlPvCutOpt, PnlPvCutHost, PnlPvCutSide, PnlPvCutMain, PnlPvFmt, PnlPvAdv, PnlPvCutTop, PnlPvOutHead: TPanel;
    PnlPvPage: array[1..4] of TPanel;
    CardPvCut: array[0..2] of TChoiceCard;
    CardPvFmt: array[0..3] of TChoiceCard;
    SpPvCount, SpPvSec: TTvaSpin;
    XPv1080, XPvSpeed, XPvReframe, XPvBrand, XPvPost: TCheckBox;
    CPvSubs: TTvaCombo;
    LblPvSubs: TLabel;
    BtnPvBrand: TTvaButton;
    CPvRule: TTvaCombo;
    SbPvOuts: TScrollBox;
    FPvTimer: TTimer;
    FPvEd: TForm;
    FUiLast: Pointer;
    // ===== hết khối trường giao diện – dưới đây là trạng thái (giữ nguyên khi dựng lại giao diện) =====
    FProfMap: array of Integer;      // dòng của CProf → vị trí trong Store.Profiles (-1 tùy chỉnh · -2 quản lý hồ sơ)
    FSyncing: Boolean;
    FSelN: Integer;
    FSched: TSchedItems;
    FSchWeek: Boolean;
    FSchedSel, FWkDrag, FWkHover, FWkDropD, FWkDropH: Integer;
    FWkDown: TPoint;
    FBest: TBestGrid;
    FBestAccs: TYtAccounts;
    FSchedStamp: string;
    FLibScan: TLibScan;
    FLib: TLibItems;
    FLibRows: array of Integer;    // vị trí trong FLib của từng dòng đang hiện
    FLibDirs: TStringArray;        // thư mục đã quét
    FLibHist: TStringList;         // đường dẫn file (chữ thường trên Windows / macOS) → vị trí trong FHist
    FLibScope: Integer;            // 0 tất cả · 1 đã tải bằng tVideoAuto · 2 thư mục lưu · 3 thư mục khác
    FLibScanned: Boolean;
    FLibThumbs: TLibThumbs;        // luồng tạo ảnh bìa (chỉ chạy khi xem thẻ)
    FLibThumbMade: Integer;
    FLibMover: TLibMover;          // đang đổi tên / chuyển thư mục
    FLibMoveWhat: string;
    FLibGroups: TStringList;       // tên nhóm (Objects = số video)
    FLibOrder: array of Integer;   // thứ tự hiển thị: vị trí trong FLib, -1-k = tiêu đề nhóm k
    FHist: THistItems;
    FStatsItems: THistItems;
    FHistKeyIds: TStringList;        // "thời gian|file" → mã thẻ Lịch sử ổn định (chọn không nhảy sang video khác khi Lịch sử thêm dòng)
    FHistRowId: array of Integer;    // FHist[i] → mã thẻ
    FHistNextId: Integer;
    FHistFcVer: Integer;             // FileCheckVersion lúc dựng Lịch sử
    FLinkUrls, FLinkNames: array of string;
    FUpRule: string;          // quy tắc chọn lần trước ở Lịch sử › Tải lên YouTube
    FHistStamp: string;
    Timer: TTimer;
    Tray: TTrayIcon;
    TrayMenu: TPopupMenu;
    FThumbIdx: TStringList;          // ảnh bìa đã nạp: file → vị trí trong ThumbImages
    FQColW: array of Integer;        // bề rộng cột gốc của hàng đợi
    FQFilter: Integer;
    FChanKeys: TStringList;          // id thẻ kênh − 1 → TChannel.Id (ổn định khi thêm / xóa kênh)
    MiMonitor: TMenuItem;
    FLastVer, FTick: Integer;
    FHistFilter: set of 0..7;
    FHistCnt: array[0..7] of Integer;
    FHistChipR: array of TRect;
    FQuitting: Boolean;
    FBg: TBgTask;
    FRelaunch: Boolean;
    FSaveErrSeen: TDateTime;
    FUpd: TUpdTask;
    FUpdInfo: TUpdateInfo;
    FUpdZip, FApplyZip: string;
    FClipLast: string;
    FClipInit: Boolean;
    FClipSeq: LongWord;
    FClipSeen: TStringList;   // link đã gợi ý (bỏ qua rồi thì không gợi ý lại)
    FClipExp: TList;          // TExpandThread đang mở link rút gọn
    FHistKeys: TStringList;   // VideoKey của Lịch sử (nhận ra video đã tải dù khác dạng link)
    FHistKeysOf: string;
    LblMcpCli: array of TLabel;   // Thêm nhanh vào trợ lý AI: một dòng mỗi trợ lý (tva_mcpclients)
    LblLink: array of TLabel;
    LnkMove, LnkAbout: array of TTvaButton;   // Ứng dụng liên kết: nút Di chuyển… (chỉ hiện khi app đã có) · Giới thiệu
    FMoveExe, FMoveOld: string;   // Di chuyển… chính app: mở exe ở chỗ mới (--moved-from) sau khi đóng hẳn
    MovedTimer: TTimer;   // Cài đặt › Ứng dụng liên kết – theo chỉ số KIT_APPS (tva = nil)
    SetPages: array of TScrollBox;   // 0 Chung · 1 Tải xuống · 2 Theo dõi & live · 3 Đăng nhập · 4 Tải lên · 5 Telegram · 6 Trợ lý AI (MCP) · 7 Ứng dụng liên kết · 8 Công cụ · 9 Bản quyền & cập nhật
    FCaution: Integer;
    FCleanAccIds: array of string;
    FCleanTop: Integer;   // vị trí mục Tự dọn ổ đĩa trên trang Tải xuống (bấm thanh Ổ lưu → cuộn tới)
    FYtqVer: Integer;
    FSteps: TProcSteps;
    FProcLoading: Boolean;
    FPvCommon: TProcItem;
    FPvSel, FPvStep, FPvEdIdx, FPvThumbNext: Integer;
    FPvLoading: Boolean;
    FPvOuts: TStringList;
    FPvImgs: TList;
    FPvThumb, FPvTrial: TPvFrameJob;     // đang nạp chuỗi của file vừa chọn – không ghi ngược
    FProbe: TProbeThread;
    // đổi ngôn ngữ / cỡ chữ áp dụng ngay: dựng lại giao diện trong cùng cửa sổ (RebuildUI), việc nền chạy tiếp
    FBuilt: Boolean;              // đã dựng giao diện lần đầu (BuildUI lần sau không đặt lại vị trí / kích thước, không tạo lại khay / đồng hồ)
    FRebuilding, FReliveQueued: Boolean;
    FRelivePending: Boolean;      // đổi ngôn ngữ / cỡ chữ hoãn vì đang mở hộp thoại – tự áp dụng khi hộp thoại đóng (TimerTick)
    FReliveSteps: TStringList;    // chạy thử: TVA_RELANG / TVA_REZOOM – mỗi dòng "ngôn ngữ|cỡ chữ"
    FReliveAt: QWord;
    FReliveLog: string;
    procedure QueueRelive;
    procedure ReliveAsync(Data: PtrInt);
    function CanRebuild: Boolean;
    function RebuildUI: Integer;
    procedure DestroyUi;
    function CheckUiFields: string;
    procedure SetTrayCaptions;
    procedure LoadLangZoomUI;
    procedure ReliveTestTick;
    procedure ReliveRepaint(Data: PtrInt);
    procedure BuildUI;
    procedure BuildProc;
    procedure FillPresets;
    procedure ProcSetSteps(const St: TProcSteps);
    procedure ProcAddFiles(const Files: array of string);
    function ProcTrySpec(const Spec: string): Boolean;
    function PresetSpec(I: Integer): string;
    function MkBar(AParent: TWinControl): TPanel;
    procedure BarResize(Sender: TObject);
    function MkBtn(AParent: TWinControl; const Cap, AIcon: string; K: TBtnKind; Ev: TNotifyEvent): TTvaButton;
    function MkList(AParent: TWinControl; const Cols: array of string; const Widths: array of Integer): TListView;
    procedure BuildSettings;
    procedure LoadSettingsUI;
    procedure FillRuleCombo;
    procedure RefreshQueue;
    procedure RefreshChannels;
    procedure PagesChange(Sender: TObject);
    procedure PromoClick(Sender: TObject);
    procedure PromoHide(Sender: TObject);
    procedure PromoShowClick(Sender: TObject);
    procedure RefreshHistory;
    procedure RefreshHistoryIfChanged;
    procedure RefreshRules;
    procedure RefreshStatus;
    procedure RefreshTools;
    procedure RefreshAccounts;
    procedure SUpAdd(Sender: TObject);
    procedure SUpKind(Sender: TObject);
    procedure SUpRemove(Sender: TObject);
    procedure SUpEdit(Sender: TObject);
    procedure SYtStudio(Sender: TObject);
    procedure SYtQuotaPage(Sender: TObject);
    procedure SSubsGet(Sender: TObject);
    procedure ShowSubs;
    procedure SGcConnect(Sender: TObject);
    procedure SGcDisconnect(Sender: TObject);
    procedure SGcEnableApi(Sender: TObject);
    procedure ShowGc;
    procedure SYtReconnect(Sender: TObject);
    procedure SYtRefresh(Sender: TObject);
    procedure ShowYtq;
    procedure StartBg(Kind: Integer);
    function SelJob: TJob;
    function SelChannel: TChannel;
    function SelChannels: TList;
    procedure Notify(const Title, Msg: string);
    procedure AppException(Sender: TObject; E: Exception);
    procedure ShowWriteError(const What: string);
    // sự kiện
    procedure QuickResize(Sender: TObject);
    procedure StatusResize(Sender: TObject);
    procedure TimerTick(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormDestroy(Sender: TObject);
    procedure GoClick(Sender: TObject);
    procedure AllClick(Sender: TObject);
    procedure PasteClick(Sender: TObject);
    // menu chuột phải
    function MkMenu(const Items: array of string; const Icons: array of TNotifyEvent): TPopupMenu;
    procedure MenuIcons(M: TPopupMenu; const Names: array of string);
    procedure ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure QCopyLink(Sender: TObject);
    procedure QBrowser(Sender: TObject);
    procedure QYouTube(Sender: TObject);
    procedure QPauseAll(Sender: TObject);
    procedure QResumeAll(Sender: TObject);
    procedure QDelete(Sender: TObject);
    procedure HCopyLink(Sender: TObject);
    procedure HCopyPost(Sender: TObject);
    procedure HBrowser(Sender: TObject);
    procedure HRedownload(Sender: TObject);
    procedure CBrowser(Sender: TObject);
    procedure BuildQueueImages;
    procedure ApplyQueueView;
    function ThumbIndex(const FN: string): Integer;
    procedure ViewClick(Sender: TObject);
    procedure ViewPick(Sender: TObject);
    procedure ApplyHistView;
    procedure ApplyChanView;
    procedure HViewClick(Sender: TObject);
    procedure HViewPick(Sender: TObject);
    procedure HGroupClick(Sender: TObject);
    procedure MoreClick(Sender: TObject);
    procedure HGroupPick(Sender: TObject);
    procedure CViewClick(Sender: TObject);
    procedure CViewPick(Sender: TObject);
    procedure HistRowAction(Sender: TObject; AId: Integer; Act: TRowAction);
    procedure HCover(Sender: TObject);
    procedure HAiSuggest(Sender: TObject);
    procedure HStatsClick(Sender: TObject);
    procedure PvAdvLayout;
    procedure PvPage3Resize(Sender: TObject);
    procedure PvPage2Resize(Sender: TObject);
    procedure PvCutDock;
    procedure ChanRowAction(Sender: TObject; AId: Integer; Act: TRowAction);
    procedure FillChanCards;
    function HistSelIdx: TIntegerDynArray;
    // ---- Thư viện
    procedure BuildLibrary;
    procedure LibScan(Sender: TObject);
    procedure LibPoll;
    procedure LibFill;
    procedure LibFilterChange(Sender: TObject);
    procedure LibFilterTick(Sender: TObject);
    procedure LibFilterResize(Sender: TObject);
    procedure LibChipClick(Sender: TObject);
    procedure LibSortClick(Sender: TObject);
    procedure LibSortPick(Sender: TObject);
    procedure LibDirsClick(Sender: TObject);
    procedure LibDirPick(Sender: TObject);
    procedure LibDirAdd(Sender: TObject);
    procedure LibDirReset(Sender: TObject);
    function LibSel: TIntegerDynArray;
    function LibHistIdx(const Path: string): Integer;
    function LibInScope(const It: TLibItem; Scope: Integer): Boolean;
    procedure LibOpen(Sender: TObject);
    procedure LibOpenDir(Sender: TObject);
    procedure LibCopyPath(Sender: TObject);
    procedure LibProcess(Sender: TObject);
    procedure LibHighlights(Sender: TObject);
    procedure LibThumb(Sender: TObject);
    procedure LibUpload(Sender: TObject);
    procedure LibSourceLink(Sender: TObject);
    procedure LibTrash(Sender: TObject);
    procedure LibExport(Sender: TObject);
    procedure LibAdvanced(Sender: TObject);
    procedure LibPopup(Sender: TObject);
    procedure LibKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure LibViewClick(Sender: TObject);
    procedure LibViewPick(Sender: TObject);
    procedure LibGroupClick(Sender: TObject);
    procedure LibGroupPick(Sender: TObject);
    procedure ApplyLibView;
    function LibGroupOf(const It: TLibItem): string;
    procedure LibCards;
    procedure LibRowAction(Sender: TObject; AId: Integer; Act: TRowAction);
    procedure LibRename(Sender: TObject);
    procedure LibMove(Sender: TObject);
    procedure LibMoveStart(const Srcs, Dsts: TStringArray; const What: string);
    procedure LibMovePoll;
    function LibExtraVars(const It: TLibItem): TStringList;
    procedure LibRemapHist;
    procedure RRandomVars(Sender: TObject);
    function HistIdOf(I: Integer): Integer;
    function HistCur: Integer;
    function HistSelItem(out Item: THistItem): Boolean;
    function HistGroupOf(const H: THistItem): string;
    procedure ShotQueue;
    function CurQuality: TQuality;
    function CurRuleName: string;
    procedure LayoutHeader;
    procedure LangClick(Sender: TObject);
    procedure LangPick(Sender: TObject);
    procedure ZoomClick(Sender: TObject);
    procedure ZoomPick(Sender: TObject);
    procedure StartUpdCheck(Manual: Boolean);
    procedure PollUpdate;
    procedure ShowUpdate;
    procedure UpdClick(Sender: TObject);
    procedure SCheckUpdate(Sender: TObject);
    procedure SCleanUpdates(Sender: TObject);
    procedure STgCustom(Sender: TObject);
    procedure SMcpCopy(Sender: TObject);
    procedure SMcpCli(Sender: TObject);
    procedure McpCliRefresh;
    procedure SMcpLog(Sender: TObject);
    procedure SLinkClick(Sender: TObject);
    procedure SetNavChange(Sender: TObject);
    procedure SyncOptBar;
    procedure SProClick(Sender: TObject);
    procedure SBuyClick(Sender: TObject);
    procedure SCleanKitClick(Sender: TObject);
    function PvItem(I: Integer): TProcItem;
    function PvCur: TProcItem;
    function PvEff(P: TProcItem): TProcItem;
    function PvCutOf(P: TProcItem): TCutState;
    procedure PvTouch;
    procedure PvLoadCommon;
    procedure PvSaveCommon;
    function PvCutText(P: TProcItem): string;
    function PvFmtText(P: TProcItem): string;
    function PvPostText(P: TProcItem): string;
    function PvOutCount(P: TProcItem): Integer;
    procedure PvHeadResize(Sender: TObject);
    procedure PvBarResize(Sender: TObject);
    procedure PvNavResize(Sender: TObject);
    procedure PvCutResize(Sender: TObject);
    procedure PvFmtResize(Sender: TObject);
    procedure PvFmtBoxResize(Sender: TObject);
    procedure PvOutsResize(Sender: TObject);
    procedure PvRefreshList;
    procedure PvDrawItem(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
    procedure PvSaveEditor;
    procedure PvCloseEditor;
    procedure PvListClick(Sender: TObject);
    procedure PvStepClick(Sender: TObject);
    procedure PvNavClick(Sender: TObject);
    procedure PvScopeClick(Sender: TObject);
    procedure PvApplyAll(Sender: TObject);
    procedure PvCutClick(Sender: TObject);
    procedure PvCountChange(Sender: TObject);
    procedure PvSetSpec(const Spec: string);
    function PvTargetSpec: string;
    procedure PvFmtClick(Sender: TObject);
    procedure PvOptChange(Sender: TObject);
    procedure PvBrandClick(Sender: TObject);
    procedure PvAdvClick(Sender: TObject);
    procedure PvPostChange(Sender: TObject);
    procedure PvShow;
    procedure PvSummary;
    procedure PvBuildOuts;
    procedure PvTrialClick(Sender: TObject);
    procedure PvTick(Sender: TObject);
    procedure PvOpenCut(const AFile: string);
    procedure SDiagClick(Sender: TObject);
    procedure SortClick(Sender: TObject);
    procedure SortPick(Sender: TObject);
    procedure QColClick(Sender: TObject; Column: TListColumn);
    procedure ApplySort(Mode: Integer);
    function QueueOrdered: TJobArray;
    procedure SelResize(Sender: TObject);
    procedure UpdateSelBar;
    procedure QUnselect(Sender: TObject);
    procedure BulkClick(Sender: TObject);
    procedure OpenBulk(const Txt: string);
    function BulkState(const Url: string): Integer;
    procedure SCautionClick(Sender: TObject);
    procedure ShowCaution;
    procedure RefreshVerBtn;
    procedure HeaderResize(Sender: TObject);
    procedure SInstOpenClick(Sender: TObject);
    procedure SMoveSelfClick(Sender: TObject);
    procedure MovedTick(Sender: TObject);
    procedure ShowKitLinks;
    procedure SMcpToken(Sender: TObject);
    procedure SMcpCopyUrl(Sender: TObject);
    procedure ShowMcpUrl;
    procedure CheckClipboard;
    function ClipIsDone(const Url: string): Boolean;
    procedure ClipExpand(const Url: string);
    procedure ClipExpandPoll;
    procedure ClipDownload(const Url: string);
    procedure ClipLayout(Sender: TObject);
    procedure UpdateProcPreview;
    procedure ProcRowUpdate(It: TListItem);
    procedure ProcLoadSelected;
    procedure ProcProbeTick;
    procedure ProcDeletion(Sender: TObject; Item: TListItem);
    procedure ProcTestSetup(const V: string);
    procedure ProcSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure ShowLeftovers;
    procedure SyncQuickOpts;
    procedure QuickOptChange(Sender: TObject);
    procedure ProfPick(Sender: TObject);
    procedure SaveToClick(Sender: TObject);
    procedure OptResize(Sender: TObject);
    procedure WatchFrom(const Src: TWatchSrcs);
    procedure EditChannelObj(c: TChannel);
    procedure QWatch(Sender: TObject);
    procedure OptsClick(Sender: TObject);
    procedure FillQualityCombo;
    procedure ShotDialog(Data: PtrInt);
    procedure UrlKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure QStop(Sender: TObject);
    procedure QCut(Sender: TObject);
    procedure QResume(Sender: TObject);
    procedure QRetry(Sender: TObject);
    procedure QPrio(Sender: TObject);
    procedure QCopyErr(Sender: TObject);
    procedure QSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure ChipClick(Sender: TObject);
    procedure FilterResize(Sender: TObject);
    procedure ErrResize(Sender: TObject);
    procedure ColToggle(Sender: TObject);
    procedure UpdateErrBar;
    function SelJobIds: TIntArr;
    procedure BuildCards(var Cnt: array of Integer);
    procedure QueuePopup(Sender: TObject);
    procedure OpenPageSource(const Src: string; FromBrowser: Boolean = False);
    procedure SrcClick(Sender: TObject);
    procedure WebClick(Sender: TObject);
    procedure BrowserSource(const Html, PageUrl: string);
    procedure BrowserUrl(const Url: string);
    procedure BrowserRestart(Sender: TObject);
    procedure RowAction(Sender: TObject; AId: Integer; Act: TRowAction);
    procedure OpenJobFile(j: TJob);
    procedure QOpenFile(Sender: TObject);
    procedure QOpenDir(Sender: TObject);
    procedure QLog(Sender: TObject);
    procedure QClear(Sender: TObject);
    procedure CAdd(Sender: TObject);
    procedure CEdit(Sender: TObject);
    procedure CDelete(Sender: TObject);
    procedure CDeleteAll(Sender: TObject);
    procedure DeleteChannels(L: TList);
    procedure ChanKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure CToggle(Sender: TObject);
    procedure CCheck(Sender: TObject);
    procedure CResume(Sender: TObject);
    procedure ChanPopup(Sender: TObject);
    procedure CDuplicate(Sender: TObject);
    procedure CDownloadAll(Sender: TObject);
    procedure CImport(Sender: TObject);
    procedure CExport(Sender: TObject);
    procedure HOpenFile(Sender: TObject);
    procedure HOpenDir(Sender: TObject);
    procedure HOpenYt(Sender: TObject);
    procedure ShowPostedLinks(const Yt, Links: string);
    procedure PostedLinkPick(Sender: TObject);
    procedure HUpload(Sender: TObject);
    procedure HHighlights(Sender: TObject);
    procedure HThumb(Sender: TObject);
    procedure RefreshSched;
    procedure SchPostNow(Sender: TObject);
    procedure SchRemove(Sender: TObject);
    procedure SchOpenFile(Sender: TObject);
    function HistPath: string;
    procedure HRefresh(Sender: TObject);
    procedure HClear(Sender: TObject);
    procedure HProcess(Sender: TObject);
    procedure HWatch(Sender: TObject);
    procedure PAddFiles(Sender: TObject);
    procedure PRemove(Sender: TObject);
    procedure PClearList(Sender: TObject);
    procedure PRun(Sender: TObject);
    procedure PPresetChange(Sender: TObject);
    procedure PSavePreset(Sender: TObject);
    procedure PDelPreset(Sender: TObject);
    procedure PKindChange(Sender: TObject);
    procedure PAddStep(Sender: TObject);
    procedure PStepUp(Sender: TObject);
    procedure PStepDown(Sender: TObject);
    procedure PStepDel(Sender: TObject);
    procedure PSpecDone(Sender: TObject);
    procedure PSpecKey(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure PBrowseOut(Sender: TObject);
    procedure FormDropFiles(Sender: TObject; const FileNames: array of string);
    procedure RAdd(Sender: TObject);
    procedure REdit(Sender: TObject);
    procedure RCopy(Sender: TObject);
    procedure RDelete(Sender: TObject);
    procedure SSave(Sender: TObject);
    procedure SBrowseOut(Sender: TObject);
    procedure SBrowseHot(Sender: TObject);
    procedure FillCleanArc(const SelId: string);
    function CleanCfgUI: TCleanCfg;
    procedure SCleanNow(Sender: TObject);
    procedure CleanLog(const Msg: string);
    procedure UsageClick(Sender: TObject);
    procedure SBrowseCookie(Sender: TObject);
    procedure SInstall(Sender: TObject);
    procedure SUpdate(Sender: TObject);
    procedure SConnect(Sender: TObject);
    procedure SDisconnect(Sender: TObject);
    procedure SGuide(Sender: TObject);
    procedure MonitorClick(Sender: TObject);
    procedure AboutClick(Sender: TObject);
    procedure HelpClick(Sender: TObject);
    procedure SettingsClick(Sender: TObject);
    procedure FormKey(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure OpenOutClick(Sender: TObject);
    procedure TrayShow(Sender: TObject);
    procedure ExtBrowserConnectClick(Sender: TObject);
    procedure ExtBrowserRemoveClick(Sender: TObject);
    procedure RefreshExtBrowser;
    procedure ShowPage(const Id: string);
    procedure InboxPoll;
    procedure TrayQuit(Sender: TObject);
    procedure QueueCustomDraw(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
      State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure HistLegendPaint(Sender: TObject);
    procedure BestRefresh(const H: THistItems);
    procedure BestAccChange(Sender: TObject);
    function BestCellRect(D, Hr: Integer): TRect;
    procedure BestPaint(Sender: TObject);
    function WeekX0: Integer;
    function WeekY0: Integer;
    function WeekColW: Integer;
    function WeekRowH: Integer;
    function WeekH0: Integer;
    function WeekCell(D, Hr: Integer): TRect;
    function WeekHit(X, Y: Integer; out D, Hr: Integer): Boolean;
    function WeekCanMove(K: Integer): Boolean;
    function WeekSlotOf(K: Integer; out D, Hr: Integer): Boolean;
    function WeekChipRect(K: Integer): TRect;
    function WeekChipAt(X, Y: Integer): Integer;
    procedure WeekPaint(Sender: TObject);
    procedure WeekSelect(K: Integer);
    procedure WeekDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure WeekMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure WeekUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure SchMoveTo(K: Integer; At: TDateTime);
    procedure SchViewClick(Sender: TObject);
    procedure ApplySchView;
    procedure BestMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure HistLegendUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure HistLegendMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure HistFilterEnv(const V: string);
    procedure HistCustomDraw(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
      State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure ChanCustomDraw(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
      State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure RulesCustomDraw(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
      State: TCustomDrawState; var DefaultDraw: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
  end;

var
  MainForm: TMainForm;

implementation

uses
  {$IFDEF UNIX}BaseUnix,{$ENDIF} DateUtils, Process, tva_bulkdlg, tva_diag, tva_startup, tva_brand, tva_sys, tva_i18n, tva_ytdlp, tva_monitor, tva_ytquota, tva_ytstats, tva_subs, tva_uploaders, tva_dmquota, tva_ai, tva_statsdlg, tva_dialogs, tva_assets,
  tva_telegram, tva_proform, tva_mcp, tva_mcpserver, tva_license, tkit_link, tva_kitlink, tva_gcquota, tva_mcpclients, tva_thumbdlg, tva_thumb, tkit_browser, tva_nativehost,
  tva_uistate;

{$IFDEF WINDOWS}
function GetClipboardSequenceNumber: LongWord; stdcall; external 'user32.dll';
{$ENDIF}

{ TUpdTask }

constructor TUpdTask.Create(ADownload, AManual: Boolean; const AInfo: TUpdateInfo);
begin
  Download := ADownload;
  Manual := AManual;
  Info := AInfo;
  FreeOnTerminate := False;
  inherited Create(False);
end;

procedure TUpdTask.Execute;
begin
  try
    if Download then
      Ok := DownloadUpdate(Info, Zip, Err)
    else
    begin
      Info := CheckForUpdate;
      Ok := Info.Ok;
      Err := Info.Err;
    end;
  except
    on E: Exception do
    begin
      Ok := False;
      Err := E.Message;
    end;
  end;
end;

{ TBgTask }

constructor TBgTask.Create(AKind: Integer);
begin
  Kind := AKind;
  Log := TStringList.Create;
  FreeOnTerminate := False;
  inherited Create(False);
end;

destructor TBgTask.Destroy;
begin
  Log.Free;
  inherited Destroy;
end;

procedure TBgTask.AddLog(const S: string);
begin
  JobMgr.Lock;
  try
    Log.Add(S);
  finally
    JobMgr.Unlock;
  end;
end;

procedure TBgTask.Execute;
var
  acc: TYtAccount;
  err: string;
  t: TToolInfo;
begin
  case Kind of
    1: Ok := InstallTools(False, @AddLog);
    2: begin Text := UpdateYtDlp(@AddLog); Ok := True; end;
    3:
      begin
        Ok := YtAuthorize(acc, err);
        if Ok then
          Text := Format(_('Đã kết nối kênh YouTube: %s'), [acc.Title])
        else
          Text := err;
        AddLog(Text);
      end;
    5:
      begin
        Ok := GcConnect(err);
        if Ok then
          Text := _('Đã kết nối Google Cloud – app đọc hạn mức thật của dự án.')
        else
          Text := err;
        AddLog(Text);
      end;
    6:
      begin
        // whisper.cpp (Windows tự tải; macOS / Linux báo cách cài) + mô hình đang chọn
        Ok := InstallWhisper(@AddLog, err);
        if not Ok then
          AddLog(err);
        if not SubModelReady(Store.Settings.SubModel) then
        begin
          if DownloadSubModel(Store.Settings.SubModel, @AddLog, err) then
            AddLog(_('Đã tải xong mô hình nhận dạng giọng nói.'))
          else
          begin
            AddLog(err);
            Ok := False;
          end;
        end;
        Text := err;
      end;
    4:
      begin
        t := ToolInfo(True);
        Text := Format('yt-dlp %s · ffmpeg %s · deno %s', [IfThen(t.YtDlpVer <> '', t.YtDlpVer, _('chưa có')),
          IfThen(t.FFmpegVer <> '', t.FFmpegVer, _('chưa có')), IfThen(t.Deno <> '', _('có'), _('chưa có'))]);
        Ok := (t.YtDlp <> '') and (t.FFmpeg <> '');
      end;
  end;
end;

{ TMainForm }

procedure TvaAfterMove(const OldDir, NewDir: string); forward;

constructor TMainForm.Create(AOwner: TComponent);
var
  err: string;
begin
  inherited CreateNew(AOwner, 1);
  Application.OnException := @AppException;   // lỗi ghi file (ổ đầy…) → báo dễ hiểu, không hiện hộp "Abort to kill the program"
  KitOnMoved := @TvaAfterMove;   // thư mục cài vừa đổi chỗ (Di chuyển…): sửa khởi động cùng máy, trợ lý AI
  BuildUI;
  RefreshVerBtn;
  // vừa được Di chuyển… tới đây: xoá thư mục cũ & sửa đường dẫn sau khi cửa sổ đã hiện (bản cũ đã thoát)
  MovedTimer := TTimer.Create(Self);
  MovedTimer.Interval := 1500;
  MovedTimer.OnTimer := @MovedTick;
  MovedTimer.Enabled := True;
  LoadSettingsUI;
  RefreshChannels;
  RefreshRules;
  RefreshHistory;
  RefreshAccounts;
  JobMgr.RecoverOrphans;
  StartMonitor;
  StartTelegram;
  if Application.HasOption('mcp-serve') then
    ForceMcpLocal;   // tVideoAuto-cli --mcp mở app: bật máy chủ 127.0.0.1 dù cài đặt đang tắt
  StartMcp;          // Trợ lý AI (MCP): máy chủ 127.0.0.1 + MCP từ xa (theo cài đặt)
  if StartedFromTray then
    ChanMonitor.Enabled := True    // khởi động cùng máy = để theo dõi kênh & ghi live
  else if Store.Settings.AutoStart and StartupEnabled then
    SetStartup(True, err);         // cập nhật đường dẫn (bản portable có thể đã chuyển thư mục)
  BtnMonitor.Caption := IfThen(ChanMonitor.Enabled, _('Theo dõi: BẬT'), _('Theo dõi: TẮT'));
  if ChanMonitor.Enabled then BtnMonitor.Kind := bkOk else BtnMonitor.Kind := bkLight;
  // lần đầu: tự cài yt-dlp + ffmpeg
  if not ToolsReady then
  begin
    Pages.ActivePage := TsSettings;
    SetNav.ActivePage := TPanel(SetPages[8].Parent);   // Công cụ – đang cài yt-dlp + ffmpeg
    StartBg(1);
  end
  else
  begin
    StartBg(4);
    if Store.Settings.AutoUpdateTools then
      ; // cập nhật yt-dlp khi rảnh: làm ở TimerTick sau 30 giây
  end;
  FBuilt := True;
end;

function TMainForm.MkBar(AParent: TWinControl): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.Parent := AParent;
  Result.Align := alTop;
  Result.Height := S(50);
  Result.BevelOuter := bvNone;
  Result.Color := clWhite;
  Result.Tag := S(10);     // vị trí x của nút kế tiếp (xếp nút từ trái sang)
  Result.OnResize := @BarResize;
end;

{ thanh nút: thiếu chỗ → nút (không phải nút chính, không phải nút hiện trạng thái như Kiểu xem) thu về chỉ còn
  biểu tượng, từ phải sang; chữ đầy đủ chuyển thành chú thích. }
procedure TMainForm.BarResize(Sender: TObject);
var
  bar: TWinControl;
  btns: array of TTvaButton;
  i, x, total: Integer;
  b: TTvaButton;
begin
  bar := Sender as TWinControl;
  btns := nil;
  for i := 0 to bar.ControlCount - 1 do
    if bar.Controls[i] is TTvaButton then
      Insert(TTvaButton(bar.Controls[i]), btns, Length(btns))
    else
      Exit;   // thanh có ô nhập / hộp chọn – giữ bố cục riêng
  if Length(btns) = 0 then
    Exit;
  total := 0;
  for b in btns do
  begin
    if b.IconOnly and (b.Hint = b.Caption) then
      b.Hint := '';
    b.IconOnly := False;
    b.FitWidth;
    Inc(total, b.Width + S(6));
  end;
  for i := High(btns) downto 0 do
  begin
    if total <= bar.ClientWidth - S(16) then
      Break;
    b := btns[i];
    if (b.Kind = bkPrimary) or (b.Tag = 1) or (b.Icon = '') then
      Continue;
    Dec(total, b.Width);
    b.IconOnly := True;
    if b.Hint = '' then
      b.Hint := b.Caption;
    b.ShowHint := True;
    b.FitWidth;
    Inc(total, b.Width);
  end;
  x := S(10);
  for b in btns do
  begin
    b.SetBounds(x, b.Top, b.Width, b.Height);
    b.Invalidate;
    Inc(x, b.Width + S(6));
  end;
end;

function TMainForm.MkBtn(AParent: TWinControl; const Cap, AIcon: string; K: TBtnKind; Ev: TNotifyEvent): TTvaButton;
begin
  Result := TTvaButton.Create(Self);
  Result.Parent := AParent;
  Result.Kind := K;
  Result.Icon := AIcon;
  Result.Caption := Cap;
  Result.Height := S(34);
  Result.FitWidth;
  Result.OnClick := Ev;
  if (AParent is TPanel) and (AParent.Tag > 0) then
  begin
    Result.SetBounds(AParent.Tag, S(8), Result.Width, S(34));
    AParent.Tag := Result.Left + Result.Width + S(6);
  end;
end;

function TMainForm.MkList(AParent: TWinControl; const Cols: array of string; const Widths: array of Integer): TListView;
var
  i: Integer;
  c: TListColumn;
begin
  Result := TListView.Create(Self);
  Result.Parent := AParent;
  Result.Align := alClient;
  Result.ViewStyle := vsReport;
  Result.ReadOnly := True;
  Result.RowSelect := True;
  Result.HideSelection := False;
  Result.MultiSelect := False;
  Result.BorderStyle := bsNone;
  Result.GridLines := False;
  Result.DoubleBuffered := True;   // vẽ đệm – không nháy khi cập nhật tiến độ
  for i := 0 to High(Cols) do
  begin
    c := Result.Columns.Add;
    c.Caption := Cols[i];
    c.Width := S(Widths[i]);
  end;
  WrapBox(Result);   // khung bo tròn + tiêu đề cột tự vẽ
end;

procedure TMainForm.BuildUI;

  function MkOptLabel(const Cap: string): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent := OptBar;
    Result.ShowAccelChar := False;
    Result.Caption := Cap;
    Result.Font.Color := ClrMuted;
  end;

  function MkOptCombo(const Items: array of string): TTvaCombo;
  var
    itm: string;
  begin
    Result := TTvaCombo.Create(Self);
    Result.Parent := OptBar;
    Result.Style := csDropDownList;
    Result.DropDownCount := 12;
    for itm in Items do
      Result.Items.Add(itm);
    Result.OnChange := @QuickOptChange;
  end;

var
  i: Integer;
  bar, pnl: TPanel;
  q: TQuality;
  lbl: TLabel;
  mi: TMenuItem;
  png: TPortableNetworkGraphic;
  rs: TStream;
begin
  Caption := AppName + ' – ' + _(AppTagline);
  if not FBuilt then   // dựng lại (đổi ngôn ngữ / cỡ chữ): giữ vị trí, kích thước, trạng thái cửa sổ
  begin
    Width := Min(S(1180), Screen.WorkAreaWidth - 40);
    Height := Min(S(760), Screen.WorkAreaHeight - 60);
    Position := poScreenCenter;
  end;
  Font.Name := UIFontBody;
  Font.Size := FS(9);
  Color := ClrBg;
  KeyPreview := True;
  OnKeyDown := @FormKey;
  OnCloseQuery := @FormCloseQuery;
  OnDestroy := @FormDestroy;
  AllowDropFiles := True;
  OnDropFiles := @FormDropFiles;

  Header := TTvaHeader.Create(Self);
  Header.Parent := Self;
  Header.Align := alTop;
  HdrBar := TPanel.Create(Self);
  HdrBar.Parent := Header;
  HdrBar.Align := alRight;
  HdrBar.BevelOuter := bvNone;
  HdrBar.Color := ClrNavy;
  // thanh đầu đồng bộ tFolderAudit: nút nền tối chỉ có biểu tượng (rê chuột xem tên) – Ngôn ngữ (VI / EN) · Cỡ chữ ·
  // Hướng dẫn · Giới thiệu (trong đó có Kiểm tra bản mới) · Cài đặt (ngoài cùng bên phải). Nút cập nhật chỉ hiện khi có bản mới.
  // nút phiên bản (Chuẩn tKit 12/2026 – tGKIT mục 5): luôn hiện, đầu dãy; màu = tình trạng cập nhật (RefreshVerBtn)
  BtnUpd := MkBtn(HdrBar, AppVersion, '', bkGhost, @UpdClick);
  BtnUpd.ShowHint := True;
  // bấm logo / tên app (góc trái) = Giới thiệu
  Header.Cursor := crHandPoint;
  Header.Hint := Format(_('Giới thiệu %s'), [AppName]);
  Header.ShowHint := True;
  Header.OnClick := @AboutClick;
  Header.OnResize := @HeaderResize;   // thiếu chỗ → nút phiên bản thu còn số phiên bản
  HdrBar.Cursor := crDefault;
  BtnLang := MkBtn(HdrBar, IfThen(IsVi, 'VI', 'EN'), 'languages', bkGhost, @LangClick);  {noi18n}
  BtnLang.Hint := 'Ngôn ngữ / Language';  {noi18n}
  BtnLang.ShowHint := True;
  BtnZoom := MkBtn(HdrBar, '', 'a-large-small', bkGhost, @ZoomClick);
  BtnZoom.IconOnly := True;
  BtnZoom.Hint := _('Cỡ chữ & giao diện') + ' (' + IntToStr(UiZoom) + '%)';
  BtnZoom.ShowHint := True;
  BtnHelp := MkBtn(HdrBar, '', 'book-open', bkGhost, @HelpClick);
  BtnHelp.IconOnly := True;
  BtnHelp.Hint := _('Hướng dẫn sử dụng tVideoAuto (F1 – mở đúng mục của thẻ đang xem)');
  BtnHelp.ShowHint := True;
  BtnSettings := MkBtn(HdrBar, '', 'settings-2', bkGhost, @SettingsClick);
  BtnSettings.IconOnly := True;
  BtnSettings.Hint := _('Cài đặt (Ctrl+,)');
  BtnSettings.ShowHint := True;
  BtnAbout := MkBtn(HdrBar, '', 'info', bkGhost, @AboutClick);
  BtnAbout.IconOnly := True;
  BtnAbout.Hint := _('Giới thiệu, kiểm tra bản mới, phím tắt');
  BtnAbout.ShowHint := True;
  LangMenu := TTvaPopup.Create(Self);
  for i := 0 to 2 do
  begin
    mi := TMenuItem.Create(LangMenu);
    case i of
      0: mi.Caption := 'Tiếng Việt';  {noi18n}
      1: mi.Caption := 'English';  {noi18n}
      2: mi.Caption := _('Theo hệ thống');
    end;
    mi.Tag := i;
    mi.RadioItem := True;
    mi.OnClick := @LangPick;
    LangMenu.Items.Add(mi);
  end;
  ZoomMenu := TTvaPopup.Create(Self);
  for i := 0 to High(UI_ZOOMS) do
  begin
    mi := TMenuItem.Create(ZoomMenu);
    mi.Caption := IntToStr(UI_ZOOMS[i]) + '%' + IfThen(UI_ZOOMS[i] = UI_ZOOM_DEFAULT, ' · ' + _('mặc định'), '');
    mi.Tag := UI_ZOOMS[i];
    mi.RadioItem := True;
    mi.Checked := UI_ZOOMS[i] = UiZoom;
    mi.OnClick := @ZoomPick;
    ZoomMenu.Items.Add(mi);
  end;
  LayoutHeader;

  // thanh tải nhanh
  QuickBar := TPanel.Create(Self);
  QuickBar.Parent := Self;
  QuickBar.Align := alTop;
  QuickBar.Height := S(64);
  QuickBar.BevelOuter := bvNone;
  QuickBar.Color := clWhite;
  // nút chính bên trái (như EaseUS / 4K Video Downloader): dán link từ bộ nhớ tạm và tải ngay
  BtnPaste := MkBtn(QuickBar, _('Dán link'), 'clipboard-paste', bkPrimary, @PasteClick);
  BtnPaste.Upper := True;
  BtnPaste.FitWidth;
  BtnPaste.Hint := _('Dán link từ bộ nhớ tạm và tải ngay (link live TikTok: ghi live)');
  BtnPaste.ShowHint := True;
  BtnPaste.SetBounds(S(14), S(14), Max(S(130), BtnPaste.Width), S(36));
  EUrl := TEdit.Create(Self);
  EUrl.Parent := QuickBar;
  EUrl.TextHint := _('Dán link video, kênh hoặc playlist (YouTube, TikTok, Facebook, Instagram…) – mỗi dòng một link');
  EUrl.Font.Size := FS(10);
  EUrl.SetBounds(S(56), S(16), S(560), S(32));
  EUrl.OnKeyDown := @UrlKeyDown;
  CQuality := TTvaCombo.Create(Self);
  CQuality.Parent := QuickBar;   // chuyển xuống thanh tùy chọn nhanh bên dưới
  CQuality.Style := csDropDownList;
  CQuality.SetBounds(S(626), S(18), S(170), S(28));
  CQuality.DropDownCount := 12;
  FillQualityCombo;
  BtnOpts := MkBtn(QuickBar, '', 'sliders-horizontal', bkLight, @OptsClick);
  BtnOpts.IconOnly := True;
  BtnOpts.Hint := _('Tùy chọn tải: loại (video / MP3 / WAV), chất lượng, định dạng, ảnh bìa, phụ đề, thư mục lưu');
  BtnOpts.ShowHint := True;
  CRule := TTvaCombo.Create(Self);
  CRule.Parent := QuickBar;
  CRule.Style := csDropDownList;
  CRule.SetBounds(S(802), S(18), S(140), S(28));
  CRule.Hint := _('Quy tắc xử lý (thư mục, tên file, tải lên YouTube)');
  CRule.ShowHint := True;
  BtnGo := MkBtn(QuickBar, _('Tải xuống'), 'download', bkPrimary, @GoClick);
  BtnGo.Upper := True;
  BtnGo.FitWidth;
  BtnGo.SetBounds(S(950), S(14), S(120), S(36));
  BtnAll := MkBtn(QuickBar, '', 'list-video', bkLight, @AllClick);
  BtnAll.IconOnly := True;
  BtnAll.Hint := _('Tải toàn bộ kênh / playlist (bỏ qua video đã tải)');
  BtnAll.ShowHint := True;
  BtnAll.SetBounds(S(1076), S(14), S(36), S(36));
  BtnBulk := MkBtn(QuickBar, '', 'list-plus', bkLight, @BulkClick);
  BtnBulk.IconOnly := True;
  BtnBulk.Hint := _('Tải nhiều link – dán danh sách / mở file .txt, xem trước rồi tải');
  BtnBulk.ShowHint := True;
  BtnSrc := MkBtn(QuickBar, '', 'file-code', bkLight, @SrcClick);
  BtnSrc.IconOnly := True;
  BtnSrc.Hint := _('Tìm video trong mã nguồn trang (video trong bình luận Facebook, story…)');
  BtnSrc.ShowHint := True;
  BtnSrc.SetBounds(S(1116), S(14), S(36), S(36));
  // Trình duyệt trong app (Windows – WebView2): đăng nhập + dùng cookie, tìm video trên trang đang xem
  BtnWeb := MkBtn(QuickBar, '', 'globe', bkLight, @WebClick);
  BtnWeb.IconOnly := True;
  BtnWeb.Hint := _('Trình duyệt trong app – đăng nhập Facebook… rồi tải video cần đăng nhập, tìm video trên trang');
  BtnWeb.ShowHint := True;
  BtnWeb.Visible := BrowserSupported;
  BtnWeb.SetBounds(S(1156), S(14), S(36), S(36));
  QuickBar.OnResize := @QuickResize;
  QuickBar.Top := Header.Top + Header.Height;
  QuickBar.Height := S(56);

  // thanh tùy chọn nhanh: loại · chất lượng · định dạng · ảnh bìa · phụ đề · lưu tại
  OptBar := TPanel.Create(Self);
  OptBar.Parent := Self;
  OptBar.Align := alTop;
  OptBar.Height := S(42);
  OptBar.BevelOuter := bvNone;
  OptBar.Color := clWhite;
  OptBar.Top := QuickBar.Top + QuickBar.Height;
  LblProf := MkOptLabel(_('Hồ sơ'));
  CProf := MkOptCombo([]);
  CProf.OnChange := @ProfPick;
  CProf.Hint := _('Hồ sơ tải: bộ tùy chọn có tên (TV / MP4 H.264, 720p nhẹ, MP3…). Chọn "Quản lý hồ sơ…" để thêm, sửa, ẩn, sắp xếp.');
  CProf.ShowHint := True;
  LblType := MkOptLabel(_('Loại'));
  CType := MkOptCombo([_('Video'), _('Âm thanh MP3'), _('Âm thanh M4A'), _('Âm thanh WAV')]);
  LblQual := MkOptLabel(_('Chất lượng'));
  CQuality.Parent := OptBar;
  CQuality.OnChange := @QuickOptChange;
  LblFmt := MkOptLabel(_('Định dạng'));
  CFmtQ := MkOptCombo([_('Tự động (MP4)'), 'MP4', 'MKV']);
  XThumbQ := TCheckBox.Create(Self);
  XThumbQ.Parent := OptBar;
  XThumbQ.Caption := _('Ảnh bìa');
  XThumbQ.Hint := _('Lưu file .jpg cùng tên cạnh video');
  XThumbQ.ShowHint := True;
  XThumbQ.OnChange := @QuickOptChange;
  LblSub := MkOptLabel(_('Phụ đề'));
  CSubQ := MkOptCombo([]);
  for i := 0 to High(SubLangNames) do
    CSubQ.Items.Add(_(SubLangNames[i]));
  BtnSaveTo := MkBtn(OptBar, '', 'folder-input', bkLight, @SaveToClick);
  BtnSaveTo.Hint := _('Thư mục lưu – bấm để đổi');
  BtnSaveTo.ShowHint := True;
  BtnOut := MkBtn(OptBar, '', 'folder-open', bkLight, @OpenOutClick);
  BtnOut.IconOnly := True;
  BtnOut.Hint := _('Mở thư mục lưu video');
  BtnOut.ShowHint := True;
  BtnOpts.Parent := OptBar;
  OptBar.OnResize := @OptResize;
  SyncQuickOpts;

  // thanh trạng thái
  StatusBar := TPanel.Create(Self);
  StatusBar.Parent := Self;
  StatusBar.Align := alBottom;
  StatusBar.Height := S(32);   // một dòng (như tFolderAudit)
  StatusBar.BevelOuter := bvNone;
  StatusBar.Color := HexToColor('#E2E8F0');
  BtnMonitor := MkBtn(StatusBar, _('Theo dõi: BẬT'), 'radio', bkOk, @MonitorClick);
  BtnMonitor.SetBounds(S(6), S(3), S(140), S(26));
  BtnMonitor.Hint := _('Bật / tắt theo dõi kênh (kiểm tra live & video mới)');
  BtnMonitor.ShowHint := True;
  LblStatus := TLabel.Create(Self);
  LblStatus.Parent := StatusBar;
  LblStatus.ShowAccelChar := False;
  LblStatus.Font.Color := ClrText;
  LblStatus.SetBounds(S(170), S(12), S(600), S(20));
  Usage := TTvaUsageBar.Create(Self);
  Usage.Parent := StatusBar;
  Usage.Color := StatusBar.Color;
  Usage.SetBounds(StatusBar.Width - S(330), S(2), S(250), S(36));
  Usage.Cursor := crHandPoint;
  Usage.OnClick := @UsageClick;
  Usage.Hint := _('Tự dọn ổ đĩa – Cài đặt › Tải xuống');
  Usage.ShowHint := True;
  // ô giới thiệu app khác của tinsoftware ở góc phải (quy ước TS-SKILL, kiểu 2 dòng) – chuột phải để ẩn;
  // chuột phải thanh trạng thái để hiện lại. tFolderAudit, tNetKit chỉ chạy trên Windows / Linux → không giới thiệu
  // trên macOS. Nhiều app → xoay vòng 30 giây; tFolderAudit đứng đầu (câu cảnh báo ổ đầy gắn với nó – SetWarn)
  Promo := TTvaPromo.Create(Self);
  Promo.Parent := StatusBar;
  Promo.AddApp('TFA_LOGO_64', 'tFolderAudit', _('Dung lượng & phân quyền thư mục'), TfaUrl);
  Promo.AddApp('TNK_LOGO_64', 'tNetKit', _('Quét mạng & kiểm kê thiết bị cho IT'), TnkUrl);
  Promo.AddApp('TCK_LOGO_64', 'tCleanKit', _('Dọn rác máy tính, rác AI & ứng dụng an toàn'), TckUrl);
  Promo.AddApp('TMK_LOGO_64', 'tMediaKit', _('Dựng video, karaoke, audio & ảnh'), TmkUrl);
  Promo.OnClick := @PromoClick;
  Promo.OnHideRequest := @PromoHide;
  Promo.OnChange := @StatusResize;   // đổi app → bề rộng câu giới thiệu đổi, xếp lại thanh trạng thái
  Promo.Visible := (OSName <> 'macos') and Store.Settings.ShowPromo;
  if OSName <> 'macos' then
  begin
    StatusBar.PopupMenu := MkMenu([_('Hiện ô giới thiệu app tinsoftware')], [@PromoShowClick]);   // menu tự vẽ như mọi menu khác
  end;
  StatusBar.OnResize := @StatusResize;
  // gợi ý tải từ bảng tạm – thẻ nổi góc dưới phải, ngay trên thanh trạng thái
  ClipNotes := TClipNotes.Create(Self, Self);
  ClipNotes.BottomGap := StatusBar.Height;
  ClipNotes.SetMax(Store.Settings.ClipMax);
  ClipNotes.OnDownload := @ClipDownload;
  if not FBuilt then   // trạng thái – giữ nguyên khi dựng lại giao diện
  begin
    FClipSeen := TStringList.Create;
    FClipExp := TList.Create;
    FHistKeys := TStringList.Create;
    FHistKeys.Sorted := True;
    FHistKeys.Duplicates := dupIgnore;
    AddHandlerOnResize(@ClipLayout);
  end;

  Pages := TPageControl.Create(Self);
  Pages.Parent := Self;
  Pages.Align := alClient;
  Pages.Font.Size := FS(9);
  Pages.OnChange := @PagesChange;
  Pages.ShowTabs := False;   // hàng thẻ tự vẽ (TTabBar) ở trên
  TabBar := TTabBar.Create(Self, Pages);
  TabBar.Icons := ['list-video', 'history', 'library', 'radio', 'workflow', 'wand-sparkles', 'calendar-clock', 'settings'];
  TabBar.Parent := Self;
  TabBar.Align := alTop;
  TabBar.Top := 10000;       // dưới các thanh trên cùng
  TabBar.Font.Name := UIFontBody;
  TabBar.Font.Size := FS(10);

  // ---- Hàng đợi
  TsQueue := Pages.AddTabSheet;
  TsQueue.Caption := _('Hàng đợi');
  bar := MkBar(TsQueue);
  with MkBtn(bar, _('Tải ngay'), 'zap', bkLight, @QPrio) do
  begin
    Hint := _('Bắt đầu ngay các mục đang chọn, không chờ lượt (vượt giới hạn tải cùng lúc). Mục đã dừng / lỗi được chạy lại.');
    ShowHint := True;
  end;
  MkBtn(bar, _('Dừng'), 'square', bkLight, @QStop);
  MkBtn(bar, _('Tải lại'), 'refresh-cw', bkLight, @QRetry);
  MkBtn(bar, _('Mở file'), 'play', bkLight, @QOpenFile);
  MkBtn(bar, _('Mở thư mục'), 'folder-open', bkLight, @QOpenDir);
  MkBtn(bar, _('Nhật ký'), 'file-text', bkLight, @QLog);
  MkBtn(bar, _('Xóa mục đã xong'), 'list-x', bkLight, @QClear);
  BtnView := MkBtn(bar, _('Kiểu xem'), 'layout-list', bkLight, @ViewClick);
  BtnView.Tag := 1;
  BtnSort := MkBtn(bar, _('Sắp xếp'), 'arrow-down-up', bkLight, @SortClick);
  SortMenu := MkMenu([_('Mới thêm trước'), _('Cũ trước'), _('Tiêu đề A–Z'), _('Dung lượng lớn trước'), _('Trạng thái (đang chạy → lỗi → xong)'),
    _('Tiến độ cao trước')], [@SortPick, @SortPick, @SortPick, @SortPick, @SortPick, @SortPick]);
  for i := 0 to 5 do
  begin
    SortMenu.Items[i].Tag := i;
    SortMenu.Items[i].RadioItem := True;
    SortMenu.Items[i].GroupIndex := 2;
  end;
  ViewMenu := MkMenu([_('Thẻ (ảnh bìa + tiến độ)'), _('Bảng rút gọn'), _('Bảng chi tiết'), '-', _('Cột: Định dạng'), _('Cột: Lưu tại'),
    _('Cột: Thêm lúc'), _('Cột: Xong lúc')], [@ViewPick, @ViewPick, @ViewPick, nil, @ColToggle, @ColToggle, @ColToggle,
    @ColToggle]);
  for i := 0 to 2 do
  begin
    ViewMenu.Items[i].Tag := i;
    ViewMenu.Items[i].RadioItem := True;
    ViewMenu.Items[i].GroupIndex := 1;
  end;
  for i := 0 to High(QExtraCols) do
    ViewMenu.Items[4 + i].Tag := i;
  // chip lọc theo trạng thái
  FilterBar := TPanel.Create(Self);
  FilterBar.Parent := TsQueue;
  FilterBar.Align := alTop;
  FilterBar.Top := bar.Top + bar.Height;
  FilterBar.Height := S(36);
  FilterBar.BevelOuter := bvNone;
  FilterBar.Color := clWhite;
  for i := 0 to High(FChips) do
  begin
    FChips[i] := MkBtn(FilterBar, '', '', bkLight, @ChipClick);
    FChips[i].Tag := i;
    FChips[i].Height := S(28);
  end;
  FilterBar.OnResize := @FilterResize;
  // thanh thao tác khi chọn từ 2 mục: làm một lần cho cả nhóm
  SelBar := TPanel.Create(Self);
  SelBar.Parent := TsQueue;
  SelBar.Align := alTop;
  SelBar.Top := FilterBar.Top + FilterBar.Height;
  SelBar.Height := S(44);
  SelBar.BevelOuter := bvNone;
  SelBar.Color := HexToColor('#EFF6FF');
  SelBar.Visible := False;
  LblSel := TLabel.Create(Self);
  LblSel.Parent := SelBar;
  LblSel.ShowAccelChar := False;
  LblSel.Font.Name := UIFontHead;
  LblSel.Font.Style := [fsBold];
  LblSel.Font.Color := HexToColor('#1D4ED8');
  FSelBtns[0] := MkBtn(SelBar, _('Tải ngay'), 'zap', bkLight, @QPrio);
  FSelBtns[1] := MkBtn(SelBar, _('Dừng'), 'square', bkLight, @QStop);
  FSelBtns[2] := MkBtn(SelBar, _('Tải lại'), 'refresh-cw', bkLight, @QRetry);
  FSelBtns[3] := MkBtn(SelBar, _('Mở thư mục'), 'folder-open', bkLight, @QOpenDir);
  FSelBtns[4] := MkBtn(SelBar, _('Sao chép link'), 'copy', bkLight, @QCopyLink);
  FSelBtns[5] := MkBtn(SelBar, _('Xóa khỏi danh sách'), 'trash-2', bkLight, @QDelete);
  FSelBtns[6] := MkBtn(SelBar, _('Bỏ chọn'), 'x', bkLight, @QUnselect);
  SelBar.OnResize := @SelResize;
  // dải báo lỗi: hiện khi chọn một mục lỗi – đọc đủ lý do, chạy lại ngay
  ErrBar := TPanel.Create(Self);
  ErrBar.Parent := TsQueue;
  ErrBar.Align := alBottom;
  ErrBar.Height := S(66);
  ErrBar.BevelOuter := bvNone;
  ErrBar.Color := HexToColor('#FEF2F2');
  ErrBar.Visible := False;
  LblErr := TLabel.Create(Self);
  LblErr.Parent := ErrBar;
  LblErr.AutoSize := False;
  LblErr.WordWrap := True;
  LblErr.ShowAccelChar := False;
  LblErr.Font.Color := ClrDanger;
  FErrBtns[0] := MkBtn(ErrBar, _('Tải lại'), 'refresh-cw', bkPrimary, @QRetry);
  FErrBtns[1] := MkBtn(ErrBar, _('Nhật ký'), 'file-text', bkLight, @QLog);
  FErrBtns[2] := MkBtn(ErrBar, _('Sao chép lỗi'), 'copy', bkLight, @QCopyErr);
  ErrBar.OnResize := @ErrResize;
  LvQueue := MkList(TsQueue, [_('Trạng thái'), _('Loại'), _('Tiêu đề'), _('Kênh'), _('Tiến độ'), _('Dung lượng'),
    _('Tốc độ'), _('Thời gian'), _('Ghi chú'), _('Định dạng'), _('Lưu tại'), _('Thêm lúc'), _('Xong lúc')],
    [130, 100, 300, 140, 70, 90, 90, 80, 300, 110, 260, 100, 100]);
  LvQueue.MultiSelect := True;
  LvQueue.OnColumnClick := @QColClick;   // bấm tiêu đề cột → sắp xếp (tva_field.TTableHead)
  FJobList := TJobList.Create(Self);
  FJobList.Parent := TsQueue;
  FJobList.Align := alClient;
  FJobList.EmptyText := _('Hàng đợi trống – dán link ở trên rồi bấm TẢI XUỐNG.');
  FJobList.OnAction := @RowAction;
  FJobList.OnDblClick := @QOpenFile;
  LvQueue.OnSelectItem := @QSelect;
  LvQueue.OnCustomDrawSubItem := @QueueCustomDraw;
  LvQueue.OnDblClick := @QOpenFile;
  BuildQueueImages;
  FJobList.Thumbs := ThumbImages;
  SetLength(FQColW, LvQueue.Columns.Count);
  for i := 0 to LvQueue.Columns.Count - 1 do
    FQColW[i] := LvQueue.Columns[i].Width;
  QueueMenu := MkMenu([_('Mở file'), _('Mở thư mục'), '-', _('Sao chép link'), _('Mở trong trình duyệt'), _('Mở link đã đăng'), '-',
    _('Tải ngay (không chờ lượt)'), _('Tải lại'), _('Dừng'), _('Cắt – ghi tiếp sang file mới'), _('Tiếp tục theo dõi live kênh này'),
    _('Theo dõi kênh này'), '-', _('Dừng tất cả'), _('Chạy lại tất cả (đã dừng / lỗi)'), '-', _('Nhật ký'), _('Xóa khỏi danh sách'),
    _('Xóa mục đã xong')],
    [@QOpenFile, @QOpenDir, nil, @QCopyLink, @QBrowser, @QYouTube, nil, @QPrio, @QRetry, @QStop, @QCut, @QResume, @QWatch, nil, @QPauseAll, @QResumeAll, nil, @QLog,
    @QDelete, @QClear]);
  MenuIcons(QueueMenu, ['play', 'folder-open', '', 'copy', 'external-link', 'square-play', '', 'zap', 'refresh-cw', 'square', 'scissors', 'radio', 'radio', '',
    'pause', 'rotate-ccw', '', 'file-text', 'trash-2', 'list-x']);
  QueueMenu.OnPopup := @QueuePopup;
  LvQueue.PopupMenu := QueueMenu;
  FJobList.PopupMenu := QueueMenu;
  LvQueue.OnMouseDown := @ListMouseDown;
  ApplyQueueView;
  ApplySort(Store.Settings.QueueSort);

  // ---- Kênh theo dõi
  TsChannels := Pages.AddTabSheet;
  TsChannels.Caption := _('Kênh theo dõi');
  bar := MkBar(TsChannels);
  MkBtn(bar, _('Thêm kênh'), 'plus', bkPrimary, @CAdd);
  MkBtn(bar, _('Sửa'), 'pencil', bkLight, @CEdit);
  MkBtn(bar, _('Nhân bản'), 'copy', bkLight, @CDuplicate).Hint :=
    _('Thêm kênh khác với cùng cấu hình kênh đang chọn – dán được nhiều link một lần');
  MkBtn(bar, _('Xóa'), 'trash-2', bkLight, @CDelete);
  MkBtn(bar, _('Bật / tắt'), 'power', bkLight, @CToggle).Hint :=
    _('Tắt = tạm dừng theo dõi kênh đang chọn (giữ nguyên cấu hình); dòng kênh đã tắt nền xám, ghi ⏸ ĐÃ TẮT');
  MkBtn(bar, _('Kiểm tra ngay'), 'scan-search', bkLight, @CCheck);
  MkBtn(bar, _('Tải toàn bộ kênh'), 'list-video', bkLight, @CDownloadAll);
  MkBtn(bar, _('Nhập CSV'), 'file-up', bkLight, @CImport);
  MkBtn(bar, _('Xuất CSV'), 'file-down', bkLight, @CExport);
  LvChannels := MkList(TsChannels, [_('Kênh'), _('Nền tảng'), _('Nhóm'), _('Live'), _('Video mới'), _('Khung giờ'),
    _('Quy tắc'), _('Trạng thái'), _('Kiểm tra lúc'), _('Tải xong gần nhất')], [180, 90, 110, 55, 80, 100, 130, 220, 85, 140]);
  LvChannels.OnDblClick := @CEdit;
  LvChannels.OnCustomDrawSubItem := @ChanCustomDraw;
  ChanMenu := MkMenu([_('Sửa'), _('Kiểm tra ngay'), _('Bật / tắt'), _('Tiếp tục theo dõi live'), _('Nhân bản'), '-',
    _('Mở trong trình duyệt'), _('Tải toàn bộ kênh'), '-', _('Xóa'), _('Xóa tất cả kênh…')],
    [@CEdit, @CCheck, @CToggle, @CResume, @CDuplicate, nil, @CBrowser, @CDownloadAll, nil, @CDelete, @CDeleteAll]);
  MenuIcons(ChanMenu, ['pencil', 'scan-search', 'toggle-right', 'radio', 'copy', '', 'external-link', 'cloud-download', '', 'trash-2', 'list-x']);
  ChanMenu.OnPopup := @ChanPopup;
  LvChannels.PopupMenu := ChanMenu;
  LvChannels.OnMouseDown := @ListMouseDown;
  LvChannels.MultiSelect := True;   // chọn nhiều (Ctrl / Shift, Ctrl+A) → Xóa / Bật / tắt cùng lúc
  LvChannels.OnKeyDown := @ChanKeyDown;
  BtnCView := MkBtn(bar, _('Kiểu xem'), 'layout-list', bkLight, @CViewClick);
  BtnCView.Tag := 1;   // nút hiện trạng thái – không thu gọn
  CViewMenu := MkMenu([_('Thẻ (ảnh bìa)'), _('Bảng')], [@CViewPick, @CViewPick]);
  FChanList := TJobList.Create(Self);
  FChanList.Parent := TsChannels;
  FChanList.Align := alClient;
  FChanList.Thumbs := ThumbImages;
  FChanList.EmptyText := _('Chưa có kênh nào – bấm Thêm kênh.');
  FChanList.OnAction := @ChanRowAction;
  FChanList.OnDblClick := @CEdit;
  FChanList.OnKeyDown := @ChanKeyDown;
  FChanList.PopupMenu := ChanMenu;
  FreeAndNil(FChanKeys);   // dựng lại giao diện: RefreshChannels điền lại
  FChanKeys := TStringList.Create;
  ApplyChanView;

  // ---- Lịch sử
  TsHistory := Pages.AddTabSheet;
  TsHistory.Caption := _('Lịch sử');
  bar := MkBar(TsHistory);
  MkBtn(bar, _('Mở file'), 'play', bkPrimary, @HOpenFile);
  MkBtn(bar, _('Mở thư mục'), 'folder-open', bkLight, @HOpenDir);
  with MkBtn(bar, _('Tải lên / đăng'), 'file-up', bkLight, @HUpload) do
  begin
    Tag := 1;   // giữ chữ khi thanh hẹp
    Hint := _('Tải các video đang chọn (file còn trên máy) lên YouTube và nền tảng khác theo một quy tắc');
    ShowHint := True;
  end;
  with MkBtn(bar, _('Cắt và xử lý'), 'clapperboard', bkLight, @HHighlights) do
  begin
    Tag := 1;
    Hint := _('Tìm và cắt các đoạn hay nhất của video đang chọn thành clip ngắn (Shorts / Reels / TikTok)');
    ShowHint := True;
  end;
  // thao tác ít dùng gom vào "Khác ▾" – thanh gọn, không còn hàng nút chỉ có biểu tượng
  BtnHMore := MkBtn(bar, _('Thao tác khác'), 'ellipsis', bkLight, @MoreClick);
  BtnHMore.Tag := 1;
  HMoreMenu := MkMenu([_('Mở link đã đăng'), _('Theo dõi kênh'), _('Xử lý video'), _('Ảnh bìa…'), '-', _('Làm mới'), _('Xóa lịch sử')],
    [@HOpenYt, @HWatch, @HProcess, @HThumb, nil, @HRefresh, @HClear]);
  MenuIcons(HMoreMenu, ['square-play', 'radio', 'wand-sparkles', 'image', '', 'refresh-cw', 'trash-2']);
  FHistLegend := TPaintBox.Create(Self);
  with FHistLegend do
  begin
    Parent := TsHistory;
    Align := alTop;
    Top := bar.Top + bar.Height + 1;
    Height := S(32);
    OnPaint := @HistLegendPaint;
    OnMouseUp := @HistLegendUp;
    OnMouseMove := @HistLegendMove;
    Hint := _('Bấm để lọc theo dạng (chọn được nhiều dạng) – bấm Tất cả để bỏ lọc');
    ShowHint := True;
  end;
  LvHistory := MkList(TsHistory, [_('Thời gian'), _('Trạng thái'), _('Loại'), _('Kênh'), _('Tiêu đề'), _('Tiêu đề đã đăng'),
    _('Dung lượng'), _('Thời lượng'), _('Đã đăng'), _('Lượt xem 24h'), _('File')], [140, 170, 70, 140, 300, 300, 90, 80, 180, 100, 400]);
  LvHistory.MultiSelect := True;
  LvHistory.OnDblClick := @HOpenFile;
  LvHistory.OnCustomDrawSubItem := @HistCustomDraw;
  HistMenu := MkMenu([_('Mở file'), _('Mở thư mục'), '-', _('Sao chép link'), _('Sao chép tiêu đề đã đăng'), _('Mở trong trình duyệt'),
    _('Mở link đã đăng'), _('Tải lên / đăng'), _('Tải lại'), '-', _('Theo dõi kênh'), _('Xử lý video'), _('Cắt và xử lý…'), _('Ảnh bìa…'),
    _('Ảnh bìa đã đăng…'), _('Gợi ý tiêu đề & hashtag (AI)…')],
    [@HOpenFile, @HOpenDir, nil, @HCopyLink, @HCopyPost, @HBrowser, @HOpenYt, @HUpload, @HRedownload, nil, @HWatch, @HProcess, @HHighlights, @HThumb,
    @HCover, @HAiSuggest]);
  MenuIcons(HistMenu, ['play', 'folder-open', '', 'copy', 'copy', 'external-link', 'square-play', 'file-up', 'refresh-cw', '', 'radio',
    'wand-sparkles', 'clapperboard', 'image', 'image', 'sparkles']);
  LvHistory.PopupMenu := HistMenu;
  LvHistory.OnMouseDown := @ListMouseDown;
  BtnHGroup := MkBtn(bar, _('Nhóm theo'), 'layers', bkLight, @HGroupClick);
  HGroupMenu := MkMenu([_('Không nhóm'), _('Ngày'), _('Kênh'), _('Nhóm kênh'), _('Nền tảng'), _('Loại')],
    [@HGroupPick, @HGroupPick, @HGroupPick, @HGroupPick, @HGroupPick, @HGroupPick]);
  BtnHView := MkBtn(bar, _('Kiểu xem'), 'layout-list', bkLight, @HViewClick);
  BtnHGroup.Tag := 1;
  BtnHView.Tag := 1;
  BtnHStats := MkBtn(bar, _('Thống kê'), 'chart-column', bkLight, @HStatsClick);
  HViewMenu := MkMenu([_('Thẻ (ảnh bìa)'), _('Bảng')], [@HViewPick, @HViewPick]);
  FHistList := TJobList.Create(Self);
  FHistList.Parent := TsHistory;
  FHistList.Align := alClient;
  FHistList.Thumbs := ThumbImages;
  FHistList.EmptyText := _('Chưa có video nào tải xong.');
  FHistList.OnAction := @HistRowAction;
  FHistList.OnDblClick := @HOpenFile;
  FHistList.PopupMenu := HistMenu;
  for i := 0 to 1 do
  begin
    HViewMenu.Items[i].Tag := i;
    HViewMenu.Items[i].RadioItem := True;
    CViewMenu.Items[i].Tag := i;
    CViewMenu.Items[i].RadioItem := True;
  end;
  for i := 0 to 5 do
  begin
    HGroupMenu.Items[i].Tag := i;
    HGroupMenu.Items[i].RadioItem := True;
  end;
  ApplyHistView;

  // ---- Lịch đăng: video đã giao khung giờ theo quy tắc "Đăng theo lịch" (bước cuối – sau Xử lý video)
  TsSched := Pages.AddTabSheet;
  TsSched.Caption := _('Lịch đăng');
  bar := MkBar(TsSched);
  with MkBtn(bar, _('Đăng ngay'), 'send', bkPrimary, @SchPostNow) do
  begin
    Tag := 1;
    Hint := _('Đăng ngay lên các nền tảng còn chờ giờ (YouTube đã nhận ở Riêng tư, tự công khai đúng giờ đã hẹn)');
    ShowHint := True;
  end;
  MkBtn(bar, _('Bỏ khỏi lịch'), 'calendar-x', bkLight, @SchRemove);
  MkBtn(bar, _('Mở file'), 'play', bkLight, @SchOpenFile);
  BtnSchView := MkBtn(bar, _('Danh sách'), 'layout-list', bkLight, @SchViewClick);
  LblSched := TLabel.Create(Self);
  LblSched.Parent := TsSched;
  LblSched.Align := alTop;
  LblSched.AutoSize := False;
  LblSched.WordWrap := True;
  LblSched.Height := S(40);
  LblSched.BorderSpacing.Around := S(10);
  LblSched.Font.Color := ClrMuted;
  LblSched.ShowAccelChar := False;
  LblSched.Caption := _('Bật ở Quy tắc › Sửa › Lịch đăng: "Đăng mỗi N giờ, từ … đến …". Mỗi video xong được giao một khung giờ.') + ' ' +
    _('YouTube tải lên ngay ở Riêng tư và tự công khai đúng giờ; nền tảng khác app đăng khi tới giờ (app hoặc --watch phải đang chạy).');
  // Giờ đăng tốt nhất: bản đồ nhiệt + chọn kênh
  pnl := TPanel.Create(Self);
  pnl.Parent := TsSched;
  pnl.Align := alBottom;
  pnl.Height := S(212);
  pnl.BevelOuter := bvNone;
  pnl.Color := clWhite;
  pnl.BorderSpacing.Left := S(10);
  pnl.BorderSpacing.Right := S(10);
  pnl.BorderSpacing.Top := S(8);
  pnl.BorderSpacing.Bottom := S(6);
  BestPb := TPaintBox.Create(Self);
  BestPb.Parent := pnl;
  BestPb.Align := alClient;
  BestPb.OnPaint := @BestPaint;
  BestPb.OnMouseMove := @BestMove;
  BestPb.ShowHint := True;
  BestCombo := TTvaCombo.Create(Self);
  BestCombo.Parent := pnl;
  BestCombo.Style := csDropDownList;
  BestCombo.Anchors := [akTop, akRight];
  BestCombo.Items.Add(_('Mọi kênh YouTube'));
  FBestAccs := YtAccounts;
  for i := 0 to High(FBestAccs) do
    BestCombo.Items.Add(FBestAccs[i].Title);
  BestCombo.ItemIndex := 0;
  BestCombo.SetBounds(pnl.Width - S(230), S(6), S(220), S(28));
  BestCombo.Hint := _('Xem giờ đăng tốt nhất của một kênh');
  BestCombo.ShowHint := True;
  BestCombo.OnChange := @BestAccChange;
  LvSched := MkList(TsSched, [_('Giờ đăng'), _('Trạng thái'), _('Tiêu đề'), _('Nơi đăng'), _('Quy tắc'), _('File')],
    [130, 260, 320, 200, 140, 400]);
  LvSched.MultiSelect := True;
  LvSched.OnDblClick := @SchOpenFile;
  // lịch tuần (mặc định) – cùng chỗ với danh sách, bật / tắt bằng nút Lịch tuần / Danh sách
  WeekPb := TPaintBox.Create(Self);
  WeekPb.Parent := TsSched;
  WeekPb.Align := alClient;
  WeekPb.BorderSpacing.Left := S(10);
  WeekPb.BorderSpacing.Right := S(10);
  WeekPb.OnPaint := @WeekPaint;
  WeekPb.OnMouseDown := @WeekDown;
  WeekPb.OnMouseMove := @WeekMove;
  WeekPb.OnMouseUp := @WeekUp;
  WeekPb.ShowHint := True;
  FSchedSel := -1;
  FWkDrag := -1;
  FWkHover := -1;
  FWkDropD := -1;
  if not FBuilt then   // dựng lại: giữ kiểu xem người dùng đã chọn
    FSchWeek := GetEnvironmentVariable('TVA_SCHED_LIST') <> '1';
  ApplySchView;

  // ---- Thư viện: video có trên máy (sau Lịch sử)
  TsLibrary := Pages.AddTabSheet;
  TsLibrary.Caption := _('Thư viện');
  BuildLibrary;

  // ---- Quy tắc
  // Lịch sử nằm ngay sau Hàng đợi (video tải xong chuyển sang đây), rồi Thư viện
  TsHistory.PageIndex := 1;
  TsLibrary.PageIndex := 2;
  TsRules := Pages.AddTabSheet;
  TsRules.Caption := _('Quy tắc');
  bar := MkBar(TsRules);
  MkBtn(bar, _('Thêm quy tắc'), 'plus', bkPrimary, @RAdd);
  MkBtn(bar, _('Sửa'), 'pencil', bkLight, @REdit);
  MkBtn(bar, _('Nhân bản'), 'copy', bkLight, @RCopy);
  MkBtn(bar, _('Xóa'), 'trash-2', bkLight, @RDelete);
  with MkBtn(bar, _('Biến ngẫu nhiên'), 'shuffle', bkLight, @RRandomVars) do
  begin
    Tag := 1;
    Hint := _('{random1}, {random2}… trong tên file / thư mục, tiêu đề, mô tả, thẻ tải lên – mỗi lần lấy ngẫu nhiên một giá trị trong danh sách');
    ShowHint := True;
  end;
  LvRules := MkList(TsRules, [_('Tên'), _('Thư mục con'), _('Tên file'), _('MP4'), _('Nối live'), _('Chia phần'),
    _('Xử lý thêm'), _('Nơi đăng')], [180, 220, 240, 50, 95, 115, 200, 260]);
  LvRules.OnDblClick := @REdit;
  LvRules.OnCustomDrawSubItem := @RulesCustomDraw;

  // ---- Xử lý video
  TsProc := Pages.AddTabSheet;
  TsProc.Caption := _('Xử lý video');
  BuildProc;

  // ---- Cài đặt
  TsSettings := Pages.AddTabSheet;
  TsSettings.Caption := _('Cài đặt');
  BuildSettings;
  // thứ tự thẻ theo quy trình: tải → lưu → theo dõi → quy tắc → xử lý → đăng (Lịch đăng) · Cài đặt
  TsSched.PageIndex := Pages.PageCount - 1;   // cuối …
  TsSettings.PageIndex := Pages.PageCount - 1;   // … rồi Cài đặt ra sau cùng
  RefreshSched;

  Pages.ActivePage := TsQueue;
  if not FBuilt then   // biến chụp ảnh / thử & tham số --page chỉ áp dụng lần dựng đầu (không mở lại hộp thoại khi đổi ngôn ngữ)
  begin
  // chụp ảnh / kiểm thử thẻ Xử lý video: TVA_PROC="<chuỗi xử lý>|<file>[|giây đang xem]"
  // TVA_PROC_FILES="a.mp4;b.mp4" (+ TVA_PROC_SEL=n, TVA_PROC_STEP=1..4, TVA_PROC_OWN=1): nạp sẵn thẻ Xử lý video khi chụp ảnh / thử
  if GetEnvironmentVariable('TVA_PROC_FILES') <> '' then
  begin
    ProcAddFiles(string(GetEnvironmentVariable('TVA_PROC_FILES')).Split([';']));
    FPvSel := StrToIntDef(GetEnvironmentVariable('TVA_PROC_SEL'), 0);
    if (GetEnvironmentVariable('TVA_PROC_OWN') = '1') and (PvCur <> nil) then
    begin
      PvTouch;
      PvCur.CutMode := 1;
    end;
    FPvStep := EnsureRange(StrToIntDef(GetEnvironmentVariable('TVA_PROC_STEP'), 1), 1, 4);
    PnlPvAdv.Visible := GetEnvironmentVariable('TVA_PROC_ADV') = '1';   // chụp ảnh: mở sẵn Nâng cao
    PvAdvLayout;
    PvRefreshList;
    PvShow;
    Pages.ActivePage := TsProc;
  end;
  if GetEnvironmentVariable('TVA_PROC') <> '' then
  begin
    ProcTestSetup(GetEnvironmentVariable('TVA_PROC'));
    if GetEnvironmentVariable('TVA_PROC2') <> '' then   // file thứ 2 với chuỗi riêng (thử mỗi file một chuỗi)
      ProcTestSetup(GetEnvironmentVariable('TVA_PROC2'));
  end;
  // TVA_HFILTER=5,6: Lịch sử lọc sẵn theo dạng (chụp ảnh / thử nút lọc)
  if GetEnvironmentVariable('TVA_HFILTER') <> '' then
    HistFilterEnv(GetEnvironmentVariable('TVA_HFILTER'));
  // chụp ảnh giao diện tự động (CI / tài liệu): TVA_TAB=0..7
  // TVA_WIN=1920x1010 (chụp ảnh / thử): cỡ cửa sổ như màn hình người dùng
  if Pos('x', GetEnvironmentVariable('TVA_WIN')) > 1 then
    SetBounds(0, 0, StrToIntDef(Copy(GetEnvironmentVariable('TVA_WIN'), 1, Pos('x', GetEnvironmentVariable('TVA_WIN')) - 1), Width),
      StrToIntDef(Copy(GetEnvironmentVariable('TVA_WIN'), Pos('x', GetEnvironmentVariable('TVA_WIN')) + 1, 9), Height));
  if GetEnvironmentVariable('TVA_TAB') <> '' then
  begin
    Pages.ActivePageIndex := EnsureRange(StrToIntDef(GetEnvironmentVariable('TVA_TAB'), 0), 0, Pages.PageCount - 1);
    if Pages.ActivePage = TsLibrary then
      LibScan(nil);
  end;
  // tVideoAuto --page <trang> (app khác / extension tKit tinsoftware mở thẳng thẻ – TVA_PAGES)
  if TvaPageArg <> '' then
    ShowPage(TvaPageArg);
  // TVA_SETPAGE=0..8: trang trong thẻ Cài đặt (0 Chung · 1 Tải xuống · 2 Theo dõi & live · 3 Đăng nhập · 4 Tải lên · 5 Telegram · 6 Trợ lý AI · 7 Ứng dụng liên kết · 8 Công cụ)
  if GetEnvironmentVariable('TVA_SETPAGE') <> '' then
    SetNav.ActivePage := TPanel(SetPages[EnsureRange(StrToIntDef(GetEnvironmentVariable('TVA_SETPAGE'), 0), 0, High(SetPages))].Parent);
  // TVA_DLG=opts: mở hộp Tùy chọn tải ngay khi hiện cửa sổ (chụp ảnh)
  if GetEnvironmentVariable('TVA_DLG') = 'opts' then
    Application.QueueAsyncCall(@ShotDialog, 0)
  else if GetEnvironmentVariable('TVA_DLG') = 'bulk' then
    Application.QueueAsyncCall(@ShotDialog, 41)
  else if GetEnvironmentVariable('TVA_DLG') = 'update' then
    Application.QueueAsyncCall(@ShotDialog, 34)
  else if GetEnvironmentVariable('TVA_DLG') = 'watch' then
    Application.QueueAsyncCall(@ShotDialog, 1)
  else if GetEnvironmentVariable('TVA_DLG') = 'hupload' then
    Application.QueueAsyncCall(@ShotDialog, 21)
  else if GetEnvironmentVariable('TVA_DLG') = 'upacc' then
    Application.QueueAsyncCall(@ShotDialog, 22)
  else if GetEnvironmentVariable('TVA_DLG') = 'links' then
    Application.QueueAsyncCall(@ShotDialog, 23)
  else if GetEnvironmentVariable('TVA_DLG') = 'channel' then
    Application.QueueAsyncCall(@ShotDialog, 2)
  else if GetEnvironmentVariable('TVA_DLG') = 'queue' then
    Application.QueueAsyncCall(@ShotDialog, 3)
  else if GetEnvironmentVariable('TVA_DLG') = 'ytguide' then
    Application.QueueAsyncCall(@ShotDialog, 4)
  else if GetEnvironmentVariable('TVA_DLG') = 'rule' then
    Application.QueueAsyncCall(@ShotDialog, 5)
  else if GetEnvironmentVariable('TVA_DLG') = 'random' then
    Application.QueueAsyncCall(@ShotDialog, 31)
  else if GetEnvironmentVariable('TVA_DLG') = 'pro' then
    Application.QueueAsyncCall(@ShotDialog, 32)
  else if GetEnvironmentVariable('TVA_DLG') = 'rename' then
    Application.QueueAsyncCall(@ShotDialog, 33)
  else if GetEnvironmentVariable('TVA_DLG') = 'profiles' then
    Application.QueueAsyncCall(@ShotDialog, 6)
  else if GetEnvironmentVariable('TVA_DLG') = 'combo' then
    Application.QueueAsyncCall(@ShotDialog, 7)
  else if GetEnvironmentVariable('TVA_DLG') = 'highlights' then
    Application.QueueAsyncCall(@ShotDialog, 40)
  else if GetEnvironmentVariable('TVA_DLG') = 'stats' then
    Application.QueueAsyncCall(@ShotDialog, 44)
  else if GetEnvironmentVariable('TVA_DLG') = 'thumb' then
    Application.QueueAsyncCall(@ShotDialog, 42)
  else if GetEnvironmentVariable('TVA_DLG') = 'cover' then
    Application.QueueAsyncCall(@ShotDialog, 43)
  else if GetEnvironmentVariable('TVA_DLG') = 'pagesrc' then
    Application.QueueAsyncCall(@ShotDialog, 8)
  else if GetEnvironmentVariable('TVA_DLG') = 'tghelp' then
    Application.QueueAsyncCall(@ShotDialog, 9)
  else if GetEnvironmentVariable('TVA_DLG') = 'guide' then
    Application.QueueAsyncCall(@ShotDialog, 10)
  else if GetEnvironmentVariable('TVA_DLG') = 'about' then
    Application.QueueAsyncCall(@ShotDialog, 11);
  end;   // if not FBuilt
  FillRuleCombo;
  if FBuilt then   // dựng lại: khay hệ thống & đồng hồ giữ nguyên (không chớp biểu tượng), chỉ đổi chữ menu khay
  begin
    SetTrayCaptions;
    Exit;
  end;

  // khay hệ thống
  TrayMenu := TPopupMenu.Create(Self);
  mi := TMenuItem.Create(TrayMenu);
  mi.OnClick := @TrayShow;
  TrayMenu.Items.Add(mi);
  MiMonitor := TMenuItem.Create(TrayMenu);
  MiMonitor.OnClick := @MonitorClick;
  TrayMenu.Items.Add(MiMonitor);
  mi := TMenuItem.Create(TrayMenu);
  mi.Caption := '-';
  TrayMenu.Items.Add(mi);
  mi := TMenuItem.Create(TrayMenu);
  mi.OnClick := @TrayQuit;
  TrayMenu.Items.Add(mi);
  SetTrayCaptions;
  MenuIcons(TrayMenu, ['app-window', 'radio', '', 'power']);
  Tray := TTrayIcon.Create(Self);
  Tray.Hint := AppName;
  Tray.PopUpMenu := TrayMenu;
  Tray.OnClick := @TrayShow;
  rs := ResStream(ResLogo64);
  if rs <> nil then
  try
    png := TPortableNetworkGraphic.Create;
    try
      png.LoadFromStream(rs);
      Tray.Icon.Assign(png);
      Icon.Assign(png);
    finally
      png.Free;
    end;
  finally
    rs.Free;
  end;
  Tray.Visible := True;

  Timer := TTimer.Create(Self);
  Timer.Interval := 500;
  Timer.OnTimer := @TimerTick;
  Timer.Enabled := True;
  lbl := nil;
  if lbl <> nil then;
end;

procedure TMainForm.BuildSettings;
var
  y, lx, fx, fw: Integer;
  b: TTvaButton;

  procedure Sec(const T: string);
  var
    l: TLabel;
  begin
    Inc(y, S(10));
    l := TLabel.Create(Self);
    l.Parent := SetBox;
    l.ShowAccelChar := False;
    l.Caption := T;
    l.Font.Name := UIFontHead;
    l.Font.Style := [fsBold];
    l.Font.Size := FS(10);
    l.Font.Color := ClrInk;
    l.SetBounds(lx, y, S(600), S(22));
    Inc(y, S(30));
  end;

  procedure Lb(const T: string);
  var
    l: TLabel;
  begin
    l := TLabel.Create(Self);
    l.Parent := SetBox;
    l.Caption := T;
    l.ShowAccelChar := False;
    l.Font.Color := ClrText;
    l.AutoSize := False;
    l.WordWrap := True;   // nhãn dài / chữ to: xuống dòng thay vì đè lên ô
    l.SetBounds(lx, y + S(4), fx - lx - S(12), S(40));
  end;

  procedure Note(const T: string);
  var
    l: TLabel;
  begin
    l := TLabel.Create(Self);
    l.Parent := SetBox;
    l.AutoSize := False;
    l.WordWrap := True;
    l.ShowAccelChar := False;
    l.Caption := T;
    l.Font.Size := FS(8);
    l.Font.Color := ClrMuted;
    l.SetBounds(fx, y - S(4), fw, S(18) * (1 + Length(T) div 90));
    Inc(y, l.Height + S(4));
  end;

  function Ed(const T: string; const N: string = ''): TEdit;
  begin
    Lb(T);
    Result := TEdit.Create(Self);
    Result.Parent := SetBox;
    Result.SetBounds(fx, y, fw, S(28));
    Inc(y, S(36));
    if N <> '' then
      Note(N);
  end;

  function Sp(const T: string; AMin, AMax: Integer; const N: string = ''): TTvaSpin;
  begin
    Lb(T);
    Result := TTvaSpin.Create(Self);
    Result.Parent := SetBox;
    Result.MinValue := AMin;
    Result.MaxValue := AMax;
    Result.SetBounds(fx, y, S(100), S(28));
    Inc(y, S(36));
    if N <> '' then
      Note(N);
  end;

  function Cb(const T: string; const N: string = ''): TCheckBox;
  begin
    Result := TCheckBox.Create(Self);
    Result.Parent := SetBox;
    Result.Caption := StringReplace(T, '&', '&&', [rfReplaceAll]);   // '&' không thành phím tắt
    Result.SetBounds(fx, y, fw, S(24));
    Inc(y, S(30));
    if N <> '' then
      Note(N);
  end;

  function Co(const T: string; const Items: array of string; const N: string = ''): TTvaCombo;
  var
    itm: string;
  begin
    Lb(T);
    Result := TTvaCombo.Create(Self);
    Result.Parent := SetBox;
    Result.Style := csDropDownList;
    for itm in Items do
      Result.Items.Add(itm);
    Result.SetBounds(fx, y, S(260), S(28));
    Inc(y, S(36));
    if N <> '' then
      Note(N);
  end;

  function Bt(const T, Ic: string; K: TBtnKind; Ev: TNotifyEvent; X: Integer): TTvaButton;
  begin
    Result := MkBtn(SetBox, T, Ic, K, Ev);
    Result.Left := X;
    Result.Top := y;
  end;

  { bảng trong trang cài đặt (khung bo tròn + tiêu đề cột tự vẽ) }
  function SetList(X, AY, W, H: Integer; const Cols: array of string; const Widths: array of Integer): TListView;
  var
    i, rest: Integer;
  begin
    Result := TListView.Create(Self);
    Result.Parent := SetBox;
    Result.ViewStyle := vsReport;
    Result.ReadOnly := True;
    Result.RowSelect := True;
    Result.HideSelection := False;
    Result.MultiSelect := False;
    Result.SetBounds(X, AY, W, H);
    rest := W - S(52);   // cột cuối lấp phần còn lại – không có thanh cuộn ngang
    for i := 0 to High(Cols) do
      with Result.Columns.Add do
      begin
        Caption := Cols[i];
        if i < High(Cols) then
        begin
          Width := S(Widths[i]);
          Dec(rest, Width);
        end
        else
          Width := Max(S(80), rest);
      end;
    WrapBox(Result);
  end;

  { kết thúc trang đang dựng (chừa lề dưới khi cuộn) rồi mở trang mới; ACap = '' chỉ kết thúc }
  procedure Page(const ACap, AIcon: string);
  var
    pg: TPanel;
  begin
    if SetBox <> nil then
      with TLabel.Create(Self) do
      begin
        Parent := SetBox;
        Caption := ' ';
        SetBounds(lx, y + S(16), S(10), S(10));
      end;
    if ACap = '' then
      Exit;
    pg := SetNav.AddPage(ACap, AIcon);
    SetBox := TScrollBox.Create(Self);
    SetBox.Parent := pg;
    SetBox.Align := alClient;
    SetBox.BorderStyle := bsNone;
    SetBox.Color := clWhite;
    SetBox.HorzScrollBar.Visible := False;
    SetBox.VertScrollBar.Tracking := True;
    SetLength(SetPages, Length(SetPages) + 1);
    SetPages[High(SetPages)] := SetBox;
    y := S(6);
  end;

  { dòng chữ mờ toàn chiều rộng (trang Ứng dụng liên kết – như Note của tFolderAudit) }
  function LinkNote(const T: string; H: Integer): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent := SetBox;
    Result.AutoSize := False;
    Result.WordWrap := True;
    Result.ShowAccelChar := False;
    Result.Font.Color := ClrMuted;
    Result.Caption := T;
    Result.SetBounds(lx, y, fx + fw - lx, S(H));
    Inc(y, S(H) + S(6));
  end;

  procedure RightsLbl;
  begin
    Inc(y, S(10));
    with TLabel.Create(Self) do
    begin
      Parent := SetBox;
      AutoSize := False;
      WordWrap := True;
      ShowAccelChar := False;
      Caption := _(RightsNote);
      Font.Color := ClrWarn;
      SetBounds(lx, y, fx + fw - lx, S(40));
    end;
    Inc(y, S(44));
  end;

var
  bar: TPanel;
  i: Integer;
  ka: TKitAction;
begin
  bar := MkBar(TsSettings);
  b := MkBtn(bar, _('Lưu cài đặt'), 'check', bkPrimary, @SSave);
  b.Upper := True;
  // cột trái chọn nhóm, mỗi nhóm một trang cuộn riêng (bố cục Cài đặt chung tGKIT – như tFolderAudit)
  SetNav := TTvaSubNav.CreateNav(Self, TsSettings, True);
  SetBox := nil;
  lx := S(24);
  fx := S(260);
  fw := S(500);
  y := S(6);

  Page(_('Chung'), 'settings-2');
  Sec(_('Giao diện'));
  CLang := Co(_('Ngôn ngữ'), [_('Theo hệ thống'), 'Tiếng Việt', 'English'], _('Đổi nhanh bằng nút trên thanh đầu. Áp dụng ngay, không cần mở lại app.')); {noi18n}
  CZoom := Co(_('Cỡ chữ & giao diện'), []);
  for i := 0 to High(UI_ZOOMS) do
    CZoom.Items.Add(IntToStr(UI_ZOOMS[i]) + '%');

  Sec(_('Khởi động'));
  XAutoStart := Cb(_('Khởi động cùng máy tính'),
    _('Bật máy là tVideoAuto tự chạy ẩn ở khay hệ thống và theo dõi các kênh trong bảng Kênh theo dõi – kênh lên live là ghi ngay.'));
  XTray := Cb(_('Đóng cửa sổ = thu xuống khay hệ thống (vẫn theo dõi & ghi live)'));
  XStartMin := Cb(_('Mở app ở dạng thu nhỏ'));
  XNotify := Cb(_('Thông báo khi kênh bắt đầu live, có video mới, đã tải lên YouTube'));

  Page(_('Tải xuống'), 'download');
  Sec(_('Lưu trữ'));
  EOut := Ed(_('Thư mục lưu video'), _('Quy tắc tạo thư mục con bên trong (theo nền tảng / nhóm / kênh / tháng).'));
  b := Bt(_('Chọn…'), 'folder-open', bkLight, @SBrowseOut, fx + fw + S(8));
  b.Top := EOut.OuterRect.Top;
  SMinFree := Sp(_('Giữ trống tối thiểu (MB)'), 0, 1000000,
    _('Ổ lưu còn trống ít hơn → không bắt đầu việc mới và dừng an toàn việc đang tải / ghi (ghi tới hết ổ làm hỏng file).'));
  SMinFree.Increment := 100;
  Note(_('Mặc định 2048 MB (2 GB) · thấp nhất 200 MB · 0 = tắt. Ghi live dài nên để từ 2 GB.'));

  Sec(_('Tự dọn ổ đĩa'));
  FCleanTop := y - S(40);
  CClean := Co(_('Video đã đăng xong'), [CleanModeName(CLEAN_OFF), CleanModeName(CLEAN_TRASH), CleanModeName(CLEAN_DELETE),
    CleanModeName(CLEAN_ARCHIVE)], _('Thùng rác: khôi phục được, nhưng chưa giải phóng dung lượng cho tới khi dọn Thùng rác.'));
  SCleanDays := Sp(_('Khi đã đăng xong quá … ngày'), 0, 3650, _('0 = không dọn theo ngày.'));
  SCleanGB := Sp(_('Hoặc khi ổ lưu còn trống dưới … GB'), 0, 100000,
    _('Dọn video đã đăng lâu nhất trước cho tới khi đủ chỗ (chỉ video đã đăng từ 1 ngày trước). 0 = không.'));
  CCleanArc := Co(_('Nơi lưu trữ'), [], _('Chỉ dùng khi chọn "Chuyển lên nơi lưu trữ": chép xong mới xóa trên máy.') + ' ' +
    _('Thêm tài khoản Google Drive / OneDrive / Dropbox / FTP / SFTP ở Cài đặt › Tải lên & đăng.'));
  b := Bt(_('Xem trước & dọn ngay'), 'trash-2', bkLight, @SCleanNow, fx);
  b := Bt(_('Dọn rác khác…'), 'eraser', bkLight, @SCleanKitClick, b.Left + b.Width + S(10));
  b.Hint := _('Mở tCleanKit: dọn file tạm, cache trình duyệt, Windows Update, Zalo, cache AI & lập trình – xem trước, cách ly, hoàn tác');
  b.ShowHint := True;
  Inc(y, S(44));
  Note(_('Chỉ dọn video đã đăng xong (YouTube hoặc nền tảng khác) nằm trong thư mục lưu video.') + ' ' +
    _('Video chưa đăng, còn chờ đăng / có khung giờ Lịch đăng, hoặc ở thư mục khác không bao giờ bị dọn.') + ' ' +
    _('Tự chạy 2 phút sau khi mở app rồi mỗi 6 giờ (cả --watch); nhật ký cleanup-log.csv trong thư mục dữ liệu.'));

  Sec(_('Tải xuống'));
  Lb(_('Tùy chọn tải'));
  LblDlOpts := TLabel.Create(Self);
  LblDlOpts.Parent := SetBox;
  LblDlOpts.ShowAccelChar := False;
  LblDlOpts.Font.Color := ClrText;
  LblDlOpts.SetBounds(fx, y + S(4), fw - S(150), S(20));
  b := Bt(_('Thay đổi…'), 'sliders-horizontal', bkLight, @OptsClick, fx + fw - S(140));
  b.Top := y - S(3);
  Inc(y, S(36));
  Note(_('Loại (video / MP3 / M4A / WAV), chất lượng tới 8K, định dạng MP4 / MKV, ảnh bìa, phụ đề, tự cập nhật yt-dlp.'));
  XArchive := Cb(_('Video tải xong tự chuyển sang thẻ Lịch sử'),
    _('Sau 30 giây (kịp thấy dấu xong) việc đã xong rời Hàng đợi, chỉ còn ở Lịch sử. Việc lỗi / dừng vẫn ở lại để thử lại.'));
  SPar := Sp(_('Số video tải cùng lúc'), 1, 10);
  // Mức thận trọng: một lựa chọn đặt sẵn các giá trị giãn cách bên dưới + Kiểm tra live tối đa, Chờ trước khi ghi live (trang Theo dõi kênh & live)
  Sec(_('Mức thận trọng với nền tảng'));
  b := nil;
  for i := 0 to 3 do
  begin
    case i of
      0: BtnCaution[i] := Bt(_('Tắt'), '', bkLight, @SCautionClick, fx);
      1: BtnCaution[i] := Bt(_('Cân bằng'), '', bkLight, @SCautionClick, b.Left + b.Width + S(8));
      2: BtnCaution[i] := Bt(_('Cẩn thận'), '', bkLight, @SCautionClick, b.Left + b.Width + S(8));
    else
      BtnCaution[i] := Bt(_('Tuỳ chỉnh'), '', bkLight, @SCautionClick, b.Left + b.Width + S(8));
    end;
    BtnCaution[i].Tag := i;
    b := BtnCaution[i];
  end;
  Inc(y, S(44));
  LblCaution := TLabel.Create(Self);
  LblCaution.Parent := SetBox;
  LblCaution.AutoSize := False;
  LblCaution.WordWrap := True;
  LblCaution.ShowAccelChar := False;
  LblCaution.Font.Size := FS(8);
  LblCaution.Font.Color := ClrMuted;
  LblCaution.SetBounds(fx, y - S(4), fw, S(40));
  Inc(y, S(44));
  SPerSite := Sp(_('Tối đa tải cùng lúc trên một nền tảng'), 0, 10,
    _('Tránh dồn nhiều yêu cầu vào cùng một nền tảng (VD TikTok) dễ bị giới hạn tạm thời. 0 = không giới hạn riêng.'));
  SReqGap := Sp(_('Giãn cách giữa các lần hỏi cùng nền tảng (giây)'), 0, 30,
    _('Áp dụng khi kiểm tra kênh và tải cả kênh. Nền tảng báo gọi quá dày (HTTP 429 / captcha) → app tự nghỉ 1 → 2 → 4… phút.'));
  SRetry := Sp(_('Tự thử lại khi lỗi tạm thời (lần)'), 0, 10,
    _('Lỗi mạng / máy chủ chập chờn: chờ 1 → 2 → 4… phút rồi tự tải lại. Lỗi do nền tảng chặn, video riêng tư / đã xoá, cần đăng nhập thì không tự thử lại. 0 = tắt.'));
  XH264 := Cb(_('Ưu tiên H.264 + AAC khi cùng độ phân giải'), _('Mở được trên mọi máy / TV, đăng lại không lỗi. Bỏ chọn để lấy bản AV1/VP9 nhẹ hơn.'));
  ERate := Ed(_('Giới hạn tốc độ'), _('VD 5M = 5 MB/giây · để trống = không giới hạn.'));
  EProxy := Ed(_('Proxy'), _('VD http://127.0.0.1:8080 hoặc socks5://… · để trống = không dùng.'));
  Sec(_('Gợi ý tải từ bảng tạm'));
  XClip := Cb(_('Theo dõi bảng tạm (clipboard) – sao chép link là có gợi ý tải'),
    _('Mặc định tắt. Gợi ý hiện ở góc dưới bên phải cửa sổ app, không tự tải, không đổi ô Dán link; bấm TẢI để thêm vào Hàng đợi.') + ' ' +
    _('Chỉ link của nền tảng video; gợi ý tự ẩn khi link đã tải / đã vào Hàng đợi hoặc sau 1 giờ.'));
  SClipMax := Sp(_('Số gợi ý hiện cùng lúc'), 1, 5, _('Sao chép nhiều link: giữ các gợi ý mới nhất (1–5).'));

  RightsLbl;

  Page(_('Theo dõi kênh & live'), 'radio');
  Sec(_('Theo dõi kênh'));
  XMonitor := Cb(_('Bật theo dõi kênh khi mở app'));
  EMonWin := Ed(_('Lịch theo dõi kênh'),
    _('Chỉ kiểm tra live & video mới trong lịch này, VD T2-T6 18:00-23:59; T7+CN (cả ngày) · Mon-Fri 19:00-23:00. Trống = luôn theo dõi. Từng kênh còn có khung giờ riêng.'));
  EWindow := Ed(_('Lập lịch tải video mới'), _('Chỉ tải video mới trong khung giờ, VD 01:00-06:00 (đêm, mạng rảnh). Live luôn ghi ngay. Trống = mọi lúc.'));
  SLiveBudget := Sp(_('Kiểm tra live tối đa (lượt / phút mỗi nền tảng)'), 0, 60,
    _('Kênh có khung giờ riêng được ưu tiên (đúng chu kỳ của kênh) trong khung giờ đó. Kênh cả ngày chia phần còn lại, rải ngẫu nhiên.') + ' ' +
    _('Nhiều kênh thì chu kỳ tự giãn ra; nền tảng báo giới hạn thì giãn thêm, 30 phút yên ổn mới rút lại. 0 = không giới hạn.'));

  Sec(_('Ghi livestream'));
  SLive := Sp(_('Số livestream ghi cùng lúc'), 1, 50, _('Live luôn được ưu tiên, không phải chờ video thường.'));
  ELiveDelay := Ed(_('Chờ ngẫu nhiên trước khi ghi live (giây)'),
    _('Khi tự phát hiện live: chờ ngẫu nhiên trong khoảng này rồi mới ghi (giống người thật, ít bị chặn). VD 3-9 · 0 = ghi ngay.'));
  // H.264 / H.265: TikTok phát 2 luồng, H.265 thường có thêm bản gốc (nét hơn, file nhỏ hơn); bằng nhau → H.264;
  // ffmpeg cũ không đọc được FLV H.265 → tự lấy H.264 (tva_tiktok.FfmpegReadsHevcFlv) – không hiện cho người dùng
  CTikCodec := Co(_('Luồng live TikTok'), [_('Nét nhất'), _('Ưu tiên H.264')]);
  CTikCodec.Width := S(200);


  Page(_('Đăng nhập & cookies'), 'key-round');
  Sec(_('Đăng nhập nền tảng (cookies)'));
  CCookie := Co(_('Lấy cookies từ trình duyệt'), [_('Không dùng'), 'Chrome', 'Edge', 'Firefox', 'Brave', 'Safari'
    {$IFDEF WINDOWS}, _('Trình duyệt trong app'){$ENDIF}],
    _('Cần cho video riêng tư / giới hạn tuổi, Instagram, một số live. Nên dùng trình duyệt ĐÃ ĐÓNG (Chrome đang mở có thể khóa file).'));
  ECookieFile := Ed(_('Hoặc file cookies.txt'), _('Định dạng Netscape (xuất bằng tiện ích trình duyệt). Ưu tiên hơn lựa chọn trên.'));
  b := Bt(_('Chọn…'), 'folder-open', bkLight, @SBrowseCookie, fx + fw + S(8));
  b.Top := ECookieFile.OuterRect.Top;


  Page(_('Tải lên & đăng'), 'cloud-upload');
  Sec(_('YouTube (tải lên tự động)'));
  EClientId := Ed(_('Google OAuth Client ID'), _('Khóa Google của riêng bạn (loại Desktop app) – bấm "Hướng dẫn" để tạo từng bước và nhập file JSON.'));
  EClientSecret := Ed(_('Client Secret'));
  EClientSecret.PasswordChar := '*';
  // bảng tài khoản YouTube: lượt tải lên hôm nay (mọi máy dùng chung khoá Google – tva_ytquota), lần cuối, tình trạng
  LblYtq := TLabel.Create(Self);
  LblYtq.Parent := SetBox;
  LblYtq.ShowAccelChar := False;
  LblYtq.AutoSize := False;
  LblYtq.WordWrap := True;
  LblYtq.Font.Color := HexToColor(HexMy);
  LblYtq.SetBounds(fx, y, fw, S(62));
  Inc(y, S(66));
  LvYt := SetList(fx, y, fw, S(150), [_('Kênh YouTube'), _('Hôm nay'), _('Lần cuối'), _('Tình trạng')], [200, 80, 90, 0]);
  LvYt.OnDblClick := @SYtStudio;
  Inc(y, S(158));
  b := Bt(_('Kết nối tài khoản'), 'link', bkPrimary, @SConnect, fx);
  b := Bt(_('Kết nối lại'), 'refresh-cw', bkLight, @SYtReconnect, b.Left + b.Width + S(8));
  b := Bt(_('YouTube Studio'), 'external-link', bkLight, @SYtStudio, b.Left + b.Width + S(8));
  b := Bt(_('Gỡ'), 'x', bkLight, @SDisconnect, b.Left + b.Width + S(8));
  b := Bt(_('Hướng dẫn'), 'info', bkLight, @SGuide, b.Left + b.Width + S(8));
  Inc(y, S(44));
  Note(_('Bấm đúp một kênh để mở YouTube Studio (xem lại, sửa, xóa video). Kết nối lại khi phiên đăng nhập hết hạn hoặc bị thu hồi.'));
  SpYtMax := Sp(_('Video tải lên / ngày (hạn mức Google)'), 1, 100000);
  // trang Quotas & System Limits của dự án (số dự án = phần đầu Client ID) – xem số chính xác Google đang tính
  b := Bt(_('Xem hạn mức trên Google Cloud'), 'external-link', bkLight, @SYtQuotaPage, SpYtMax.Left + SpYtMax.Width + S(10));
  b.Top := SpYtMax.Top;
  Note(_('Theo Google Cloud › YouTube Data API v3 › Quotas & System Limits, dòng "Video Uploads per day" (mặc định 100 video / ngày cho mỗi dự án).') + ' ' +
    _('Google cấp thêm thì nhập số mới. Chỉ dùng để cảnh báo – app chỉ dừng tải lên khi Google báo hết thật, tới 0h giờ Thái Bình Dương.'));
  // hạn mức THẬT từ Google Cloud (Cloud Monitoring API, quyền chỉ đọc) – tva_gcquota
  Lb(_('Hạn mức thật từ Google Cloud'));
  BtnGcConn := Bt(_('Kết nối Google Cloud'), 'link', bkLight, @SGcConnect, fx);
  b := Bt(_('Ngắt'), 'x', bkLight, @SGcDisconnect, BtnGcConn.Left + BtnGcConn.Width + S(8));
  Bt(_('Bật Cloud Monitoring API'), 'external-link', bkLight, @SGcEnableApi, b.Left + b.Width + S(8));
  Inc(y, S(44));
  LblGc := TLabel.Create(Self);
  LblGc.Parent := SetBox;
  LblGc.ShowAccelChar := False;
  LblGc.AutoSize := False;
  LblGc.WordWrap := True;
  LblGc.Font.Color := HexToColor(HexMy);
  LblGc.SetBounds(fx, y, fw, S(40));
  Inc(y, S(44));
  Note(_('Đăng nhập bằng tài khoản Google quản lý dự án (chủ dự án hoặc vai trò Monitoring Viewer) – chỉ xin quyền ĐỌC số liệu giám sát.') + ' ' +
    _('App đọc đúng số ở trang Quotas (Video Uploads per day, Queries per day) mỗi 5 phút, tính cả video tải lên bằng công cụ khác; Google ghi số trễ vài phút.') + ' ' +
    _('Dự án cần bật Cloud Monitoring API (miễn phí).'));
  XYtSync := Cb(_('Đếm chung mọi máy dùng khoá Google này'),
    _('Mỗi lượt tải lên báo về tvideoauto.tinsoftware.net theo mã băm của Client ID + Secret (không gửi khoá), kèm tên kênh và tên máy.') + ' ' +
    _('Tắt = chỉ đếm trên máy này.'));
  XTrackViews := Cb(_('Theo dõi sau khi đăng: lượt xem (24 giờ, 7 ngày) + tình trạng video'),
    _('Hỏi YouTube lượt xem của video đã đăng sau 24 giờ và 7 ngày (1 đơn vị hạn mức / 50 video), hiện ở Lịch sử.') + ' ' +
    _('Quy tắc › Biến ngẫu nhiên cho biết giá trị nào kéo nhiều lượt xem để bỏ giá trị kém.') + ' ' +
    _('Trong 14 ngày, báo ngay khi video bị YouTube từ chối (bản quyền…), xử lý lỗi, bị gỡ hoặc bị chặn ở một số nước.'));
  XThumbSwap := Cb(_('Tự đổi ảnh bìa khi video kém sau 24 giờ'),
    _('Lượt xem 24 giờ dưới 60% mức thường của kênh → dựng ảnh bìa khác (khung hình khác, bố cục khác) và thay trên YouTube (50 đơn vị hạn mức).') + ' ' +
    _('Sau 7 ngày so tốc độ lượt xem với các video khác để biết ảnh mới có hiệu quả hơn không. Cần file video còn trên máy và ≥ 5 video đã đo.'));
  Note(_('Một khóa kết nối được nhiều kênh / tài khoản – bấm "Kết nối tài khoản" cho từng kênh. Hạn mức tải lên tính chung theo dự án Google;') + ' ' +
    _('dự án chưa được YouTube duyệt (audit) chỉ đăng được ở chế độ Riêng tư.'));

  Sec(_('Đăng lên nền tảng khác'));
  LvUp := SetList(fx, y, fw, S(130), [_('Tài khoản'), _('Nền tảng'), _('Nơi đăng')], [220, 140, 0]);
  LvUp.OnDblClick := @SUpEdit;
  Inc(y, S(138));
  BtnUpAdd := Bt(_('Thêm tài khoản'), 'plus', bkPrimary, @SUpAdd, fx);
  b := Bt(_('Sửa'), 'pencil', bkLight, @SUpEdit, BtnUpAdd.Left + BtnUpAdd.Width + S(8));
  Bt(_('Gỡ'), 'x', bkLight, @SUpRemove, b.Left + b.Width + S(8));
  Inc(y, S(44));
  Note(_('Vimeo, Dailymotion, PeerTube, kênh / nhóm Telegram, Facebook Page, Instagram Reels, TikTok; chép file lên Google Drive, OneDrive, Dropbox, FTP / SFTP.') + ' ' +
    _('Chọn nơi đăng trong quy tắc (Quy tắc › Sửa › Đăng lên nền tảng khác); dùng chung tiêu đề, mô tả, thẻ, chế độ hiển thị với YouTube.') + ' ' +
    _('Mã bí mật lưu mã hóa trên máy.'));
  // menu chọn loại: nền tảng video · (vạch) · lưu file (rclone); Tag = vị trí trong UP_KINDS
  UpKindMenu := MkMenu(['Vimeo', 'Dailymotion', 'PeerTube', _('Kênh / nhóm Telegram'), 'Facebook Page', 'Instagram Reels', 'TikTok', '-', {noi18n}
    'Google Drive', 'OneDrive', 'Dropbox', 'FTP', 'SFTP'], {noi18n}
    [@SUpKind, @SUpKind, @SUpKind, @SUpKind, @SUpKind, @SUpKind, @SUpKind, nil, @SUpKind, @SUpKind, @SUpKind, @SUpKind, @SUpKind]);
  for i := 0 to UpKindMenu.Items.Count - 1 do
    UpKindMenu.Items[i].Tag := IfThen(i < 7, i, i - 1);

  Sec(_('Thư mục nóng'));
  EHotDir := Ed(_('Thư mục nóng'), _('Thả video vào thư mục này (VD thư mục đồng bộ Google Drive / OneDrive của điện thoại) – app tự xử lý rồi đăng. Trống = tắt.'));
  b := Bt(_('Chọn…'), 'folder-open', bkLight, @SBrowseHot, fx + fw + S(8));
  b.Top := EHotDir.OuterRect.Top;
  CHotRule := Co(_('Quy tắc cho thư mục nóng'), [],
    _('Video mới được xử lý theo "Xử lý thêm sau khi tải" của quy tắc rồi đăng lên các nơi đã chọn trong quy tắc.'));
  Note(_('Chỉ nhận file video nằm ngay trong thư mục, khi đã chép xong (cỡ không đổi). Mỗi file nhận một lần – file gốc giữ nguyên.'));

  Sec(_('Gợi ý tiêu đề & hashtag (AI)'));
  EAiKey := Ed(_('Khoá API Anthropic'), _('Tạo ở console.anthropic.com › API Keys (trả phí theo lượt dùng). Khoá lưu mã hoá trên máy, chỉ gửi tới api.anthropic.com. Trống = tắt.'));
  EAiKey.PasswordChar := '*';
  CAiModel := Co(_('Mô hình'), [_('Claude Opus 5.6 – viết hay nhất'), _('Claude Sonnet 5.6 – rẻ hơn'), _('Claude Haiku 5.5 – rẻ nhất, nhanh')], '');
  Note(_('Lịch sử › chuột phải › Gợi ý tiêu đề & hashtag (AI)…: gửi tiêu đề gốc và phụ đề (nếu đã tạo) – không gửi file video.') + ' ' +
    _('Chọn một tiêu đề → thành nội dung đăng của video đó.'));

  Page(_('Telegram'), 'send');
  Sec(_('Telegram – gửi link từ điện thoại'));
  XTg := Cb(_('Nhận link qua bot Telegram'),
    _('Gửi link cho bot → máy tính này tự tải. Máy chỉ gọi ra Telegram (không mở cổng). Dùng được cả với bản dòng lệnh --watch.'));
  ETgToken := Ed(_('Mã bot (token)'), _('Tạo bot riêng: nhắn @BotFather › /newbot › chép mã vào đây. Mã được lưu mã hóa trên máy.'));
  ETgToken.PasswordChar := '*';
  LblTgPair := TLabel.Create(Self);
  LblTgPair.Parent := SetBox;
  LblTgPair.ShowAccelChar := False;
  LblTgPair.AutoSize := False;
  LblTgPair.WordWrap := True;
  LblTgPair.Font.Color := HexToColor(HexMy);
  LblTgPair.SetBounds(fx, y, fw, S(40));
  Inc(y, S(44));
  ETgChats := Ed(_('Tài khoản được phép (chat ID)'), _('Tự điền khi ghép. Xóa một số để thu hồi quyền. Cách nhau bằng dấu phẩy.'));
  XTgLive := Cb(_('Báo khi kênh theo dõi bắt đầu live'));
  XTgAuto := Cb(_('Báo khi tải xong video của kênh theo dõi'));
  XTgFile := Cb(_('Gửi kèm file về Telegram (tối đa 50 MB – giới hạn của Telegram)'));
  LblTg := TLabel.Create(Self);
  LblTg.Parent := SetBox;
  LblTg.ShowAccelChar := False;
  LblTg.AutoSize := False;
  LblTg.SetBounds(fx, y, fw, S(22));
  Inc(y, S(26));
  Note(_('Nơi Telegram bị chặn: điền Proxy ở mục Tải xuống.'));
  // nâng cao (ít dùng): nội dung /thelp, tự cài menu lệnh – mở hộp thoại riêng
  Bt(_('Tùy chỉnh bot…'), 'sliders-horizontal', bkLight, @STgCustom, fx);
  Inc(y, S(48));


  Page(_('Trợ lý AI (MCP)'), 'bot');
  Sec(_('Kết nối trợ lý AI (PRO)'));
  Note(_('Cho Claude, VS Code Copilot, Cursor… điều khiển tVideoAuto bằng lời: "tải mấy link này bản 1080p", "kênh nào đang live?", "việc nào bị lỗi?".'));
  Note(_('Trợ lý AI tự chạy tVideoAuto-cli --mcp – không cần gõ lệnh; việc tải chạy trong app (tự mở ở khay nếu chưa chạy).'));
  XMcpOn := Cb(_('Cho phép trợ lý AI kết nối với tVideoAuto'));
  XMcpWrite := Cb(_('Cho trợ lý AI thao tác: tải, xử lý video, thử lại / dừng việc, theo dõi kênh'),
    _('Tắt = chỉ đọc (trạng thái, hàng đợi, Lịch sử, Thư viện). Dừng việc, theo dõi kênh luôn 2 bước: trợ lý AI phải hỏi bạn trước.'));
  XMcpUpload := Cb(_('Cho trợ lý AI tải lên / đăng video theo quy tắc'),
    _('Luôn 2 bước có mã xác nhận – trợ lý AI đưa kế hoạch, bạn đồng ý thì mới đăng.'));
  LblMcp := TLabel.Create(Self);
  LblMcp.Parent := SetBox;
  LblMcp.ShowAccelChar := False;
  LblMcp.AutoSize := False;
  LblMcp.SetBounds(fx, y, fw, S(22));
  Inc(y, S(28));
  // thêm nhanh: tự ghi đúng tệp cấu hình của từng trợ lý AI (tva_mcpclients) – skill tkit-link mục 7a, giống tFolderAudit
  Sec(_('Thêm nhanh vào trợ lý AI trên máy này'));
  Note(_('tVideoAuto tự ghi đúng tệp cấu hình (cả bản Claude Desktop cài từ Microsoft Store): sao lưu tệp cũ, giữ nguyên các mục khác.') + ' ' +
    _('Tự sửa tệp lỗi do dán thêm khối { } hoặc dán nhầm vào "preferences". Xong thì thoát hẳn trợ lý AI rồi mở lại.'));
  b := Bt(_('Thêm vào mọi trợ lý AI có trên máy'), 'plug', bkPrimary, @SMcpCli, fx);
  b.Tag := 9999;
  Inc(y, S(48));
  SetLength(LblMcpCli, Length(MCP_CLIENTS));
  for i := 0 to High(MCP_CLIENTS) do
  begin
    LblMcpCli[i] := TLabel.Create(Self);
    LblMcpCli[i].Parent := SetBox;
    LblMcpCli[i].ShowAccelChar := False;
    LblMcpCli[i].AutoSize := False;
    LblMcpCli[i].Layout := tlCenter;
    LblMcpCli[i].WordWrap := True;   // cửa sổ hẹp: "VS Code (Copilot) – không thấy trên máy" xuống dòng thay vì bị cắt
    LblMcpCli[i].SetBounds(fx, y - S(2), fw - S(250), S(36));
    b := Bt(_('Thêm / sửa'), 'plus', bkLight, @SMcpCli, fx + fw - S(240));
    b.Height := S(30);
    b.Tag := i * 10;
    b := Bt(_('Gỡ'), 'trash-2', bkLight, @SMcpCli, b.Left + b.Width + S(8));
    b.Height := S(30);
    b.Tag := i * 10 + 1;
    Inc(y, S(36));
  end;
  McpCliRefresh;
  Inc(y, S(8));
  Sec(_('Hoặc tự sửa tay – Claude Desktop từng bước'));
  Note(_('1. Mở Claude Desktop › Settings › Developer › Edit Config (mở đúng tệp claude_desktop_config.json đang dùng – đừng tự tìm trong AppData).'));
  Note(_('2. Tệp trống hoặc chỉ có {} → thay toàn bộ bằng đoạn dưới. Tệp ĐÃ có nội dung (VD "preferences": {…}) → KHÔNG dán thêm khối { } thứ hai ở cuối:') + ' ' +
    _('chỉ chép phần "mcpServers": {…} vào BÊN TRONG cặp { } ngoài cùng, trước dấu } cuối tệp, và thêm dấu phẩy sau mục đứng trước.'));
  Note(_('3. Lưu, thoát hẳn Claude (chuột phải biểu tượng ở khay hệ thống › Quit) rồi mở lại. Settings › Developer thấy tvideoauto · running là xong.') + ' ' +
    _('Báo "Unexpected non-whitespace character after JSON" = tệp có hai khối { } → làm lại bước 2.'));
  for i := 0 to 3 do
  begin
    case i of
      0: Note(_('Đoạn cấu hình (đường dẫn đúng máy này):'));
      1:
        begin
          Sec(_('Claude Code · VS Code · Cursor'));
          Note(_('Claude Code (dòng lệnh – cấu hình riêng, không dùng chung với Claude Desktop) – chạy trong cửa sổ lệnh, rồi kiểm tra bằng: claude mcp list (thấy ✓ Connected là được):'));
        end;
      2: Note(_('VS Code (Copilot – chế độ Agent) – tạo .vscode/mcp.json:'));
    else
      begin
        Sec(_('Kết nối xong – dùng thế nào?'));
        Note(_('Cứ hỏi bằng lời trong khung chat – trợ lý AI tự gọi tVideoAuto. Lần đầu Claude hỏi quyền chạy công cụ: chọn Allow / Always allow. Việc tải chạy trong app (tự mở ở khay nếu chưa chạy).'));
        Note(_('Câu hỏi mẫu:'));
      end;
    end;
    MemoMcp[i] := TMemo.Create(Self);
    MemoMcp[i].Parent := SetBox;
    MemoMcp[i].ReadOnly := True;
    MemoMcp[i].WordWrap := i = 3;
    MemoMcp[i].ScrollBars := ssAutoBoth;
    MemoMcp[i].Font.Size := FS(8);
    case i of
      0: MemoMcp[i].Text := McpConfigSnippet(McpCliPath);
      1: MemoMcp[i].Text := 'claude mcp add --scope user tvideoauto -- "' + McpCliPath + '" --mcp';   {noi18n}
      2: MemoMcp[i].Text := '{' + LineEnding + '  "servers": {' + LineEnding + '    "tvideoauto": { "type": "stdio", "command": ' +   {noi18n}
        StringReplace('"' + McpCliPath + '"', '\', '\\', [rfReplaceAll]) + ', "args": ["--mcp"] }' + LineEnding + '  }' + LineEnding + '}';   {noi18n}
    else
      MemoMcp[i].Text := _('Dùng tvideoauto tải mấy link này bản 1080p: …') + LineEnding +
        _('Kênh nào đang live? Việc nào trong hàng đợi bị lỗi, vì sao?') + LineEnding +
        _('Hôm nay đã tải những video nào, video nào đã đăng lên YouTube?') + LineEnding +
        _('Tìm video "hội nghị" trong máy và cắt 30 giây đầu.') + LineEnding +
        _('Theo dõi kênh này, tự tải video mới: …');
    end;
    MemoMcp[i].SetBounds(fx, y, fw - S(110), S(IfThen(i = 0, 120, IfThen(i = 1, 34, IfThen(i = 2, 84, 110)))));
    with Bt(_('Sao chép'), 'copy', bkLight, @SMcpCopy, fx + fw - S(100)) do
      Tag := i;
    Inc(y, S(IfThen(i = 0, 130, IfThen(i = 1, 44, IfThen(i = 2, 94, 120)))));
  end;

  Sec(_('Trợ lý AI trên web / điện thoại (MCP từ xa)'));
  XMcpRemote := Cb(_('Nhận lệnh từ xa qua tvideoauto.tinsoftware.net'),
    _('Dùng khi trợ lý AI không chạy trên máy này (Claude trên web / điện thoại…). Máy này chỉ gọi ra máy chủ web (không mở cổng); máy chủ chỉ chuyển lệnh, không lưu.'));
  LblMcpUrl := TLabel.Create(Self);
  LblMcpUrl.Parent := SetBox;
  LblMcpUrl.ShowAccelChar := False;
  LblMcpUrl.AutoSize := False;
  LblMcpUrl.Font.Color := HexToColor(HexMy);
  LblMcpUrl.SetBounds(fx, y, fw, S(22));
  Inc(y, S(28));
  Bt(_('Sao chép link kết nối'), 'copy', bkLight, @SMcpCopyUrl, fx);
  Bt(_('Tạo mã mới'), 'refresh-cw', bkLight, @SMcpToken, fx + S(210));
  Inc(y, S(44));
  Note(_('Link chứa mã kết nối riêng – ai có link là điều khiển được tVideoAuto trên máy này. Lộ link: bấm Tạo mã mới (link cũ hết hiệu lực).'));
  LblMcpRemote := TLabel.Create(Self);
  LblMcpRemote.Parent := SetBox;
  LblMcpRemote.ShowAccelChar := False;
  LblMcpRemote.AutoSize := False;
  LblMcpRemote.SetBounds(fx, y, fw, S(22));
  Inc(y, S(28));
  Note(_('Dữ liệu trả cho trợ lý AI (tên video, kênh, đường dẫn file) được gửi tới nhà cung cấp AI đó. Mỗi lần gọi ghi vào mcp-log.csv.'));
  Bt(_('Mở nhật ký MCP'), 'file-text', bkLight, @SMcpLog, fx);
  Inc(y, S(48));


  // tKit Link – bố cục & chữ giống hệt tFolderAudit / tNetKit: skill tkit-link mục 6a (mọi chữ & biểu tượng lấy từ tkit_link)
  Page(KitLinkTitle, KIT_LINK_ICON);
  Sec(KitLinkTitle);
  LinkNote(KitLinkIntro, 62);
  SetLength(LblLink, Length(KIT_APPS));
  SetLength(LnkMove, Length(KIT_APPS));
  SetLength(LnkAbout, Length(KIT_APPS));
  for i := 0 to High(KIT_APPS) do
  begin
    LblLink[i] := nil;
    LnkMove[i] := nil;
    LnkAbout[i] := nil;
    if KIT_APPS[i].Key = 'tva' then   {noi18n}
      Continue;
    Sec(KIT_APPS[i].Name);
    LinkNote(KitAppDesc(KIT_APPS[i].Key), 40);
    LblLink[i] := LinkNote('', 22);
    b := nil;
    for ka := Low(TKitAction) to High(TKitAction) do
    begin
      if b = nil then
        b := Bt(KitActionCaption(ka), KIT_ACTION_ICON[ka], bkPrimary, @SLinkClick, lx)
      else
        b := Bt(KitActionCaption(ka), KIT_ACTION_ICON[ka], bkLight, @SLinkClick, b.Left + b.Width + S(10));
      b.Tag := i * 10 + Ord(ka);
      if ka = kaMove then
        LnkMove[i] := b
      else if ka = kaAbout then
        LnkAbout[i] := b;
    end;
    Inc(y, S(48));
  end;
  { extension trình duyệt tKit tinsoftware (Native Messaging – tkit_browser, giống hệt mọi app tKit – skill tkit-link mục 7d) }
  Sec(_('Trình duyệt – extension tKit tinsoftware'));
  LinkNote(_('Kết nối để extension tKit tinsoftware (Chrome, Edge, Brave, Cốc Cốc, Firefox) gọi được tVideoAuto trên máy này.') + ' ' +
    _('Chuột phải lên link / video / trang › Tải bằng tVideoAuto (vào Hàng đợi), xem hàng đợi ngay trong extension. Không mở cổng mạng; extension không đọc lịch sử duyệt web.'), 60);
  LblExtBrowser := LinkNote('', 22);
  b := Bt(_('Kết nối trình duyệt'), 'link', bkPrimary, @ExtBrowserConnectClick, lx);
  b.Upper := True;
  b.FitWidth;
  Bt(_('Gỡ kết nối'), 'unlink', bkLight, @ExtBrowserRemoveClick, b.Left + b.Width + S(10));
  Inc(y, S(48));
  RefreshExtBrowser;


  Page(_('Công cụ'), 'wrench');
  Sec(_('Công cụ tải (yt-dlp, ffmpeg)'));
  LblTools := TLabel.Create(Self);
  LblTools.Parent := SetBox;
  LblTools.ShowAccelChar := False;
  LblTools.Font.Color := ClrText;
  LblTools.SetBounds(fx, y, fw, S(20));
  Inc(y, S(28));
  Bt(_('Cài / cài lại'), 'download', bkLight, @SInstall, fx);
  Bt(_('Cập nhật yt-dlp'), 'refresh-cw', bkLight, @SUpdate, fx + S(150));
  Inc(y, S(44));
  Note(_('Tự cập nhật yt-dlp: chỉnh trong Tùy chọn tải (mục Lưu trữ & cập nhật).'));
  MemoLog := TMemo.Create(Self);
  MemoLog.Parent := SetBox;
  MemoLog.ReadOnly := True;
  MemoLog.ScrollBars := ssAutoVertical;
  MemoLog.Font.Size := FS(8);
  MemoLog.SetBounds(fx, y, fw, S(90));
  Inc(y, S(100));

  Sec(_('Mô hình nhận dạng giọng nói'));
  Note(_('Dùng cho Phụ đề tự động (bước subs ở Xử lý video, "Tải phụ đề lên YouTube" và biến {chapters} trong quy tắc).') + ' ' +
    _('Chạy ngay trên máy bằng whisper.cpp – âm thanh không gửi đi đâu. Mô hình tải một lần, lưu trong thư mục dữ liệu.'));
  CSubModel := Co(_('Mô hình'), [SubModelTitle(0), SubModelTitle(1), SubModelTitle(2)],
    _('Lớn hơn = đúng hơn nhưng chậm hơn. Tiếng Việt nên dùng Cân bằng hoặc Chính xác nhất.'));
  CSubModel.Width := S(340);
  CSubModel.OnChange := @SSubsGet;
  CSubLang := Co(_('Ngôn ngữ nói'), [_('Tự nhận ra'), _('Tiếng Việt'), 'English', '日本語', '한국어', '中文', 'ไทย', 'Bahasa Indonesia',
    'Español', 'Français', 'Deutsch']);
  LblSubs := TLabel.Create(Self);
  LblSubs.Parent := SetBox;
  LblSubs.ShowAccelChar := False;
  LblSubs.AutoSize := False;
  LblSubs.WordWrap := True;
  LblSubs.SetBounds(fx, y, fw, S(40));
  Inc(y, S(44));
  Bt(_('Tải mô hình / cài whisper.cpp'), 'download', bkLight, @SSubsGet, fx);
  Inc(y, S(48));

  // ---- Bản quyền & cập nhật (như tFolderAudit) ----
  Page(_('Bản quyền & cập nhật'), 'badge-check');
  Sec(_('Bản quyền Pro'));
  LblPro := TLabel.Create(Self);
  LblPro.Parent := SetBox;
  LblPro.ShowAccelChar := False;
  LblPro.Font.Color := ClrText;
  LblPro.AutoSize := False;
  LblPro.WordWrap := True;
  LblPro.SetBounds(fx, y, fw, S(44));   // 2 dòng: tình trạng + "Áp dụng cho: …" (mã trọn bộ tKit)
  LblPro.Caption := ProSettingsText;
  Inc(y, S(52));
  b := Bt(_('Kích hoạt Pro…'), 'key-round', bkPrimary, @SProClick, fx);
  Bt(_('Mua bản quyền'), 'shopping-cart', bkLight, @SBuyClick, b.Left + b.Width + S(10));
  Inc(y, S(48));
  Note(_('Tính năng PRO:') + ' ' + ProFeatureList + '. ' +   // danh sách chung ở tva_proform – thêm tính năng PRO chỉ sửa một chỗ
    _('Máy không có Internet: Kích hoạt Pro hiện "Mã máy này" – lấy mã cho máy đó ở tbox.tinsoftware.net/activate bằng điện thoại hoặc máy khác.'));
  Sec(_('Cập nhật tVideoAuto'));
  XUpdCheck := Cb(_('Tự kiểm tra bản mới khi mở app (tối đa 1 lần / ngày)'),
    Format(_('Đang dùng bản %s. Bản mới lấy từ trang phát hành chính thức (GitHub Releases), có kiểm tra mã SHA-256 trước khi cài.'), [AppVersion]));
  Bt(_('Kiểm tra bản mới'), 'cloud-download', bkLight, @SCheckUpdate, fx);
  LblUpd := TLabel.Create(Self);
  LblUpd.Parent := SetBox;
  LblUpd.ShowAccelChar := False;
  LblUpd.AutoSize := False;
  LblUpd.SetBounds(fx + S(200), y + S(8), fw - S(200), S(22));
  Inc(y, S(48));
  // bản cũ / file tạm của các lần cập nhật trước – app tự dọn khi mở, nút này dọn ngay
  Bt(_('Dọn dẹp bản cũ'), 'trash-2', bkLight, @SCleanUpdates, fx);
  LblClean := TLabel.Create(Self);
  LblClean.Parent := SetBox;
  LblClean.ShowAccelChar := False;
  LblClean.AutoSize := False;
  LblClean.Font.Color := ClrMuted;
  LblClean.WordWrap := True;
  LblClean.SetBounds(fx + S(200), y, fw - S(200), S(40));
  ShowLeftovers;
  Inc(y, S(48));
  Sec(_('Hỗ trợ'));
  Bt(_('Lưu file chẩn đoán…'), 'file-archive', bkLight, @SDiagClick, fx);
  Inc(y, S(48));
  Note(_('Gom phiên bản app, dung lượng ổ, công cụ tải, cài đặt, lỗi & nhật ký gần đây vào một file .zip để gửi hỗ trợ (tinsoftware89@gmail.com).') + ' ' +
    _('Không chứa token, mật khẩu, cookie; tên người dùng máy trong đường dẫn được thay bằng <user>.'));
  // Chuẩn tKit 12/2026 (skill tkit-link mục 6c): thư mục cài + Di chuyển… chính app
  Sec(_('Thư mục cài'));
  LblInstDir := TLabel.Create(Self);
  LblInstDir.Parent := SetBox;
  LblInstDir.ShowAccelChar := False;
  LblInstDir.AutoSize := False;
  LblInstDir.WordWrap := True;
  LblInstDir.Font.Color := ClrText;
  LblInstDir.SetBounds(fx, y, fw, S(64));
  Inc(y, S(70));
  b := Bt(_('Mở thư mục'), 'folder-open', bkLight, @SInstOpenClick, fx);
  Bt(_('Di chuyển…'), 'folder-input', bkLight, @SMoveSelfClick, b.Left + b.Width + S(10));
  Inc(y, S(48));
  Note(_('Di chuyển… chép cả thư mục cài sang chỗ mới (giữ cấu hình, giấy phép, công cụ tải, dữ liệu portable), mở lại app ở đó rồi xoá chỗ cũ.') + ' ' +
    _('Tự sửa lối tắt, khởi động cùng máy, trợ lý AI (MCP). Việc đang tải / ghi live sẽ dừng.'));
  Page('', '');   // chốt chiều cao trang cuối
  SetNav.OnChange := @SetNavChange;
  SetNav.SetBadge(TPanel(SetPages[6].Parent), 'PRO', False);

end;

{ ---------- thẻ Xử lý video: file bên trái, chuỗi xử lý bên phải ---------- }

procedure TMainForm.FillPresets;
var
  i: Integer;
begin
  CPreset.Items.Clear;
  CPreset.Items.Add(_('(chọn mẫu…)'));
  Store.Lock;
  try
    for i := 0 to Store.Presets.Count - 1 do
      CPreset.Items.Add(_(Store.Presets.Names[i]));
  finally
    Store.Unlock;
  end;
  CPreset.ItemIndex := 0;
end;

procedure TMainForm.ProcSetSteps(const St: TProcSteps);
var
  i: Integer;
begin
  FSteps := Copy(St);
  LbSteps.Items.BeginUpdate;
  try
    LbSteps.Items.Clear;
    for i := 0 to High(FSteps) do
      LbSteps.Items.Add(Format('%d. %s', [i + 1, StepTitle(FSteps[i])]));
  finally
    LbSteps.Items.EndUpdate;
  end;
  ESpec.Text := StepsToSpec(FSteps);
  if ProcPreview <> nil then
    ProcPreview.SetSteps(FSteps);
  LblSpec.Font.Color := ClrMuted;
  if Length(FSteps) = 0 then
    LblSpec.Caption := _('Chưa có bước nào – chọn mẫu có sẵn hoặc thêm bước.')
  else
    LblSpec.Caption := SpecSummary(ESpec.Text);
  // sửa chuỗi (Nâng cao) → ghi vào đích đang chỉnh: Cài đặt chung hoặc video đang chọn (đang theo chung → chuyển Riêng)
  if (FPvCommon <> nil) and not FProcLoading and not FPvLoading then
  begin
    if FPvSel = 0 then
    begin
      FPvCommon.Spec := ESpec.Text;
      PvSaveCommon;
    end
    else if PvCur <> nil then
    begin
      PvTouch;
      PvCur.Spec := ESpec.Text;
      for i := 0 to LvProc.Items.Count - 1 do
        if LvProc.Items[i].Data = Pointer(PvCur) then
          ProcRowUpdate(LvProc.Items[i]);
    end;
    PvShow;
  end;
  // chuỗi đã khác mẫu đang hiện → bỏ chọn mẫu (tránh tưởng đang dùng mẫu, lưu đè nhầm)
  if (CPreset <> nil) and (CPreset.ItemIndex > 0) and (PresetSpec(CPreset.ItemIndex - 1) <> ESpec.Text) then
    CPreset.ItemIndex := 0;
end;

function TMainForm.PresetSpec(I: Integer): string;
var
  st: TProcSteps;
  e: string;
begin
  Result := '';
  Store.Lock;
  try
    if (I >= 0) and (I < Store.Presets.Count) then
      Result := Store.Presets.ValueFromIndex[I];
  finally
    Store.Unlock;
  end;
  if (Result <> '') and ParseSpec(Result, st, e) then
    Result := StepsToSpec(st);   // cùng cách viết với ESpec để so sánh
end;

function TMainForm.ProcTrySpec(const Spec: string): Boolean;
var
  st: TProcSteps;
  e: string;
begin
  Result := ParseSpec(Spec, st, e);
  if Result then
    ProcSetSteps(st)
  else
  begin
    LblSpec.Font.Color := ClrDanger;
    LblSpec.Caption := e;
  end;
end;

{ file mới bắt đầu với chuỗi trống (không lấy chuỗi của file khác) – trừ khi danh sách đang trống:
  khi đó giữ chuỗi đã soạn sẵn. Các file vừa thêm được chọn để chọn mẫu / thêm bước cho cả nhóm. }
procedure TMainForm.ProcAddFiles(const Files: array of string);
var
  f, spec: string;
  i: Integer;
  dup: Boolean;
  it: TListItem;
  added: TList;
  pi: TProcItem;
begin
  spec := '';
  added := TList.Create;
  try
    for f in Files do
    begin
      if not FileExists(f) then
        Continue;
      dup := False;
      for i := 0 to LvProc.Items.Count - 1 do
        if TProcItem(LvProc.Items[i].Data).Path = f then
          dup := True;
      if dup then
        Continue;
      pi := TProcItem.Create;
      pi.Path := f;
      pi.Spec := spec;
      pi.Cut := CutStateDefault;
      it := LvProc.Items.Add;
      it.Data := pi;
      it.Caption := ExtractFileName(f);
      it.SubItems.Add(ExtractFilePath(f));
      it.SubItems.Add(HumanBytes(FileSizeOf(f)));
      it.SubItems.Add('');
      it.SubItems.Add('');
      ProcRowUpdate(it);
      added.Add(it);
    end;
    // thêm 1 video khi đang ở Cài đặt chung / danh sách trống → chọn luôn video đó
    if (added.Count = 1) and (FPvSel = 0) and (LvProc.Items.Count = 1) then
      FPvSel := 1;
  finally
    added.Free;
  end;
  if PvList <> nil then
  begin
    PvRefreshList;
    PvShow;
  end;
end;

procedure TExpandThread.Execute;
var
  o, cur, nx: string;
  hop: Integer;
begin
  Final := '';
  if CurlExe = '' then
    Exit;
  // đọc từng bước chuyển hướng (không theo -L, không lưu nội dung), dừng khi đã ra khỏi link rút gọn / chia sẻ – không mở trang đích
  cur := Url;
  for hop := 1 to 5 do
  begin
    if Terminated or (RunCapture(CurlExe, ['-s', '-m', '8', '-o', {$IFDEF WINDOWS}'NUL'{$ELSE}'/dev/null'{$ENDIF},
      '-w', '%{redirect_url}', '-A', 'tVideoAuto/' + AppVersion, cur], o, 10000) <> 0) then
      Break;
    nx := Trim(o);
    if not (StartsText('http://', nx) or StartsText('https://', nx)) then
      Break;
    cur := nx;
    if not NeedsExpand(cur) then
      Break;
  end;
  if cur <> Url then
    Final := cur;
end;

procedure TProbeThread.Execute;
begin
  try
    Info := ProbeMedia(Src);
  except
    on e: Exception do
    begin
      Info := Default(TMediaInfo);
      Info.Err := e.Message;
    end;
  end;
end;

procedure TMainForm.ProcDeletion(Sender: TObject; Item: TListItem);
begin
  TObject(Item.Data).Free;
  Item.Data := nil;
end;

{ cột "Thời lượng" (gốc → kết quả, tính cả cắt đoạn / đổi tốc độ / chia phần) + "Chuỗi xử lý riêng" }
procedure TMainForm.ProcRowUpdate(It: TListItem);
var
  pi: TProcItem;
  st: TProcSteps;
  e, d: string;
  plan: TProcPlan;
begin
  pi := TProcItem(It.Data);
  if pi = nil then
    Exit;
  if pi.Spec = '' then
    It.SubItems[3] := _('(chưa có bước)')
  else
    It.SubItems[3] := SpecSummary(pi.Spec);
  if not pi.Probed then
    d := '…'
  else if not pi.Info.Ok then
    d := '?'
  else
  begin
    d := ShortDur(pi.Info.Dur);
    if (pi.Spec <> '') and ParseSpec(pi.Spec, st, e) then
    begin
      plan := PlanProcess(pi.Info, st, ExtractFileExt(pi.Path));
      if not plan.Ok then
        d := d + ' → ' + _('lỗi')
      else if Length(plan.Parts) > 1 then
        d := d + ' → ' + Format(_('%d phần × ~%s'), [Length(plan.Parts), ShortDur(plan.OutDur / Length(plan.Parts))])
      else if Abs(plan.OutDur - pi.Info.Dur) >= 0.05 then
        d := d + ' → ' + ShortDur(plan.OutDur);
    end;
  end;
  It.SubItems[2] := d;
end;

{ nạp chuỗi của file đang chọn vào khung bên phải (không ghi ngược vào các file khác) }
procedure TMainForm.ProcLoadSelected;
var
  it: TListItem;
  st: TProcSteps;
  e: string;
begin
  it := LvProc.ItemFocused;
  if (it = nil) or not it.Selected then
    it := LvProc.Selected;
  if (it = nil) or (it.Data = nil) then
    Exit;
  st := nil;
  if not ParseSpec(TProcItem(it.Data).Spec, st, e) then
    st := nil;
  FProcLoading := True;
  try
    ProcSetSteps(st);
  finally
    FProcLoading := False;
  end;
end;

{ đọc thời lượng từng file ở nền (mỗi lần một file) → cập nhật cột Thời lượng }
procedure TMainForm.ProcProbeTick;
var
  i: Integer;
  pi: TProcItem;
begin
  if LvProc = nil then
    Exit;
  if FProbe <> nil then
  begin
    if not FProbe.Finished then
      Exit;
    for i := 0 to LvProc.Items.Count - 1 do
    begin
      pi := TProcItem(LvProc.Items[i].Data);
      if (pi <> nil) and (pi.Path = FProbe.Src) and not pi.Probed then
      begin
        pi.Info := FProbe.Info;
        pi.Probed := True;
        ProcRowUpdate(LvProc.Items[i]);
        if PvList <> nil then
          PvList.Invalidate;
      end;
    end;
    FreeAndNil(FProbe);
  end;
  for i := 0 to LvProc.Items.Count - 1 do
  begin
    pi := TProcItem(LvProc.Items[i].Data);
    if (pi <> nil) and not pi.Probed then
    begin
      FProbe := TProbeThread.Create(True);
      FProbe.FreeOnTerminate := False;
      FProbe.Src := pi.Path;
      FProbe.Start;
      Exit;
    end;
  end;
end;

procedure TMainForm.LoadSettingsUI;
var
  s: TSettings;
  i: Integer;
begin
  s := Store.Settings;
  EOut.Text := s.OutputDir;
  SPar.Value := s.MaxParallel;
  SLive.Value := s.MaxLive;
  SPerSite.Value := s.MaxPerSite;
  SReqGap.Value := s.RequestGap;
  SLiveBudget.Value := s.LiveBudget;
  XH264.Checked := s.PreferH264;
  ERate.Text := s.RateLimit;
  EProxy.Text := s.Proxy;
  EWindow.Text := s.NewWindow;
  if s.CookiesBrowser = 'app' then
    CCookie.ItemIndex := CCookie.Items.Count - 1
  else
    CCookie.ItemIndex := Max(0, CCookie.Items.IndexOf(IfThen(s.CookiesBrowser = '', '-',
      UpperCase(Copy(s.CookiesBrowser, 1, 1)) + Copy(s.CookiesBrowser, 2, 99))));
  ECookieFile.Text := s.CookiesFile;
  LblDlOpts.Caption := DownloadOptionsSummary;
  EClientId.Text := s.GoogleClientId;
  EClientSecret.Text := s.GoogleClientSecret;
  SpYtMax.Value := s.YtDailyMax;
  XYtSync.Checked := s.YtQuotaSync;
  XTrackViews.Checked := s.TrackViews;
  XThumbSwap.Checked := s.ThumbSwap;
  EHotDir.Text := s.HotDir;
  EAiKey.Text := IfThen(s.AiKey <> '', Unprotect(s.AiKey), '');
  if s.AiModel = 'claude-sonnet-5-6' then CAiModel.ItemIndex := 1
  else if s.AiModel = 'claude-haiku-5-5' then CAiModel.ItemIndex := 2
  else CAiModel.ItemIndex := 0;
  CHotRule.Items.Clear;
  CHotRule.ItemIndex := -1;
  for i := 0 to Store.Rules.Count - 1 do
  begin
    CHotRule.Items.Add(_(Store.Rule(i).Name));
    if SameText(Store.Rule(i).Name, s.HotRule) then
      CHotRule.ItemIndex := i;
  end;
  if (CHotRule.ItemIndex < 0) and (CHotRule.Items.Count > 0) then
    CHotRule.ItemIndex := 0;
  CSubModel.ItemIndex := SubModelIndex(s.SubModel);
  CSubLang.ItemIndex := Max(0, AnsiIndexText(s.SubLang, SUB_LANG_KEYS));
  ShowSubs;
  XMonitor.Checked := s.MonitorOn;
  XAutoStart.Checked := StartupEnabled;
  EMonWin.Text := s.MonitorWindow;
  ELiveDelay.Text := s.LiveDelay;
  SRetry.Value := s.RetryMax;
  FCaution := s.Caution;
  ShowCaution;
  CTikCodec.ItemIndex := EnsureRange(s.TikCodec, 0, 1);
  SMinFree.Value := s.MinFreeMB;
  CClean.ItemIndex := EnsureRange(s.CleanMode, 0, 3);
  SCleanDays.Value := s.CleanDays;
  SCleanGB.Value := s.CleanFreeGB;
  FillCleanArc(s.CleanArchive);
  XTray.Checked := s.MinimizeToTray;
  XArchive.Checked := s.AutoArchive;
  XUpdCheck.Checked := s.UpdateCheck;
  XTg.Checked := s.TgOn;
  XMcpOn.Checked := s.McpOn;
  XMcpWrite.Checked := s.McpWrite;
  XMcpUpload.Checked := s.McpUpload;
  XMcpRemote.Checked := s.McpRemote;
  ShowMcpUrl;
  if StartsStr('b64:', s.TgToken) or StartsStr('dpapi:', s.TgToken) then
    ETgToken.Text := Unprotect(s.TgToken)
  else
    ETgToken.Text := s.TgToken;
  ETgChats.Text := s.TgChats;
  XTgLive.Checked := s.TgLive;
  XTgAuto.Checked := s.TgAuto;
  XTgFile.Checked := s.TgFile;
  LblTgPair.Caption := Format(_('Mã ghép: %s – nhắn "/start %s" cho bot để cho phép tài khoản Telegram của bạn.'),
    [TelegramPairCode, TelegramPairCode]);
  XStartMin.Checked := s.StartMinimized;
  XNotify.Checked := s.NotifyLive;
  LoadLangZoomUI;
  XClip.Checked := s.ClipWatch;
  SClipMax.Value := s.ClipMax;
end;

{ ô Ngôn ngữ / Cỡ chữ ở Cài đặt › Chung theo cài đặt đã lưu (cũng gọi sau khi dựng lại giao diện – không theo ô cũ) }
procedure TMainForm.LoadLangZoomUI;
var
  i: Integer;
begin
  case Store.Settings.Lang of
    'vi': CLang.ItemIndex := 1;
    'en': CLang.ItemIndex := 2;
  else
    CLang.ItemIndex := 0;
  end;
  CZoom.ItemIndex := 1;
  for i := 0 to High(UI_ZOOMS) do
    if UI_ZOOMS[i] = Store.Settings.Zoom then
      CZoom.ItemIndex := i;
end;

procedure TMainForm.FillRuleCombo;
var
  i, keep: Integer;
begin
  keep := CRule.ItemIndex;
  CRule.Items.Clear;
  for i := 0 to Store.Rules.Count - 1 do
    CRule.Items.Add(_(Store.Rule(i).Name));   // tên mặc định lưu bằng tiếng Việt → hiển thị theo ngôn ngữ
  CRule.ItemIndex := EnsureRange(keep, 0, CRule.Items.Count - 1);
  if QuickBar <> nil then
    QuickResize(QuickBar);   // độ rộng ô quy tắc theo tên dài nhất
end;

{ ---------- làm mới danh sách ---------- }

function FmtSpeed(B: Double): string;
begin
  if B <= 0 then
    Result := ''
  else
    Result := HumanBytes(Round(B)) + '/s';
end;

{ mục j có thuộc chip lọc F không: 0 tất cả · 1 đang chạy · 2 chờ · 3 lỗi · 4 đã dừng / bỏ qua · 5 xong }
{ lỗi của việc để hiển thị: việc đăng ("Nơi: lỗi" mỗi dòng) giữ tên nơi đăng (UpErrText), việc tải dịch qua FriendlyErr }
function JobErrText(j: TJob): string;
begin
  if (j.Kind = jkUpload) or IsUpErr(j.Error) then   // thẻ tải / ghi live cũng có thể lỗi ở bước đăng
    Result := UpErrText(j.Error)
  else
    Result := FriendlyErr(j.Error);
end;

function InFilter(j: TJob; F: Integer): Boolean;
begin
  case F of
    1: Result := j.State in [jsRunning, jsWaiting, jsProcessing, jsUploading];
    2: Result := (j.State = jsQueued) or ((j.State = jsFailed) and (j.HoldAt > 0));   // chờ đăng lại (nơi đăng giới hạn) = đang chờ, không tính lỗi
    3: Result := (j.State = jsFailed) and (j.HoldAt = 0);
    4: Result := j.State in [jsStopped, jsSkipped];
    5: Result := j.State = jsDone;
  else
    Result := True;
  end;
end;

function ShortTime(T: TDateTime): string;
begin
  if T <= 0 then
    Result := ''
  else if Trunc(T) = Date then
    Result := FormatDateTime('hh:nn', T)
  else
    Result := FormatDateTime('dd/mm hh:nn', T);
end;

{ "MP4 · 1080p" – đuôi file kết quả (nếu đã có) + chất lượng đã chọn }
function JobFormat(j: TJob): string;
var
  e: string;
begin
  e := '';
  if j.Files.Count > 0 then
    e := UpperCase(Copy(ExtractFileExt(j.Files[j.Files.Count - 1]), 2, 8));
  if j.Kind in [jkProcess, jkUpload] then
    Result := e
  else
  begin
    case j.Quality of
      qAudio: Result := _('Âm thanh');
      qBest: Result := _('Tốt nhất');
    else
      Result := QualityKeys[j.Quality] + 'p';
    end;
    if e <> '' then
      Result := e + ' · ' + Result;
  end;
end;

{ kênh đang tạm hoãn ghi live (người dùng đã dừng phiên) – chỉ khi đang bật Theo dõi và kênh bật theo dõi live.
  Chụp trước khi khóa JobMgr (thứ tự khóa Store → JobMgr) }
function HeldChannels: TStringList;
var
  i: Integer;
  c: TChannel;
begin
  Result := TStringList.Create;
  Result.Sorted := True;
  if (ChanMonitor = nil) or not ChanMonitor.Enabled then
    Exit;
  Store.Lock;
  try
    for i := 0 to Store.Channels.Count - 1 do
    begin
      c := Store.Channel(i);
      if c.LiveHold and c.Enabled and c.WatchLive then
        Result.Add(c.Id);
    end;
  finally
    Store.Unlock;
  end;
end;

function IsHeldJob(J: TJob; Held: TStringList): Boolean;
begin
  Result := (J.Kind = jkLive) and (J.ChannelId <> '') and J.Finished_ and (Held.IndexOf(J.ChannelId) >= 0);
end;

function QRankCompare(Item1, Item2: TListItem; AOptionalParam: PtrInt): Integer stdcall; forward;

procedure TMainForm.RefreshQueue;
var
  i, k: Integer;
  j: TJob;
  it: TListItem;
  found, structural: Boolean;
  elapsed: Int64;
  cnt: array[0..5] of Integer;
  s0: string;
  held: TStringList;

  procedure SetSub(Idx: Integer; const V: string);
  begin
    while it.SubItems.Count <= Idx do
      it.SubItems.Add('');
    if it.SubItems[Idx] <> V then
      it.SubItems[Idx] := V;
  end;

begin
  // chỉ khóa vẽ cả danh sách khi thêm / bớt dòng; đổi chữ trong ô thì chỉ ô đó vẽ lại (không nháy cả bảng)
  structural := False;
  if FJobList.Visible then
  begin
    for k := 0 to High(cnt) do
      cnt[k] := 0;
    BuildCards(cnt);
  end
  else
  begin
  held := HeldChannels;
  JobMgr.Lock;
  try
    // xóa dòng của việc đã bị dọn
    for k := LvQueue.Items.Count - 1 downto 0 do
    begin
      found := False;
      for i := 0 to JobMgr.Jobs.Count - 1 do
        if (Pointer(JobMgr.Job(i)) = LvQueue.Items[k].Data) and InFilter(JobMgr.Job(i), FQFilter) then
          found := True;
      if not found then
      begin
        if not structural then
          LvQueue.Items.BeginUpdate;
        structural := True;
        LvQueue.Items.Delete(k);
      end;
    end;
    for k := 0 to High(cnt) do
      cnt[k] := 0;
    for i := 0 to JobMgr.Jobs.Count - 1 do
    begin
      j := JobMgr.Job(i);
      for k := 0 to High(cnt) do
        if InFilter(j, k) then
          Inc(cnt[k]);
      if not InFilter(j, FQFilter) then
        Continue;
      it := nil;
      for k := 0 to LvQueue.Items.Count - 1 do
        if LvQueue.Items[k].Data = Pointer(j) then
        begin
          it := LvQueue.Items[k];
          Break;
        end;
      if it = nil then
      begin
        if not structural then
          LvQueue.Items.BeginUpdate;
        structural := True;
        it := LvQueue.Items.Insert(0);   // mới nhất ở trên
        it.Data := j;
      end;
      if it.Caption <> j.StateText then
        it.Caption := j.StateText;
      case j.State of
        jsRunning: if j.Kind = jkLive then k := 1 else k := 0;
        jsUploading, jsProcessing: k := 0;
        jsWaiting, jsQueued: k := 2;
        jsDone: k := 3;
        jsFailed: if j.HoldAt > 0 then k := 2 else k := 4;   // chờ đăng lại (nơi đăng giới hạn) – chấm cam, không đỏ
      else
        k := 5;
      end;
      if it.ImageIndex <> k then
        it.ImageIndex := k;
      SetSub(0, j.KindText + IfThen(j.Auto, ' · ' + _('tự động'), ''));
      SetSub(1, j.Title);
      SetSub(2, j.ChannelName);
      if j.State in [jsDone] then
        SetSub(3, '100%')
      else if j.Pct >= 0 then
        SetSub(3, FormatFloat('0.0', j.Pct) + '%')
      else
        SetSub(3, '');
      SetSub(4, IfThen(j.Bytes > 0, HumanBytes(j.Bytes), ''));
      SetSub(5, IfThen(j.State in [jsRunning, jsUploading], FmtSpeed(j.Speed), ''));
      if j.Started > 0 then
      begin
        if j.Finished > 0 then
          elapsed := SecondsBetween(j.Finished, j.Started)
        else
          elapsed := SecondsBetween(Now, j.Started);
        SetSub(6, HumanDuration(elapsed));
      end
      else
        SetSub(6, '');
      if IsHeldJob(j, held) then
        SetSub(7, _('Đã tạm hoãn ghi live kênh này – tự theo dõi lại khi phiên live kết thúc'))
      else if (j.HoldAt > 0) and not j.Active then
        SetSub(7, Format(_('Tự đăng lại lúc %s'), [IfThen(DateOf(j.HoldAt) = Date, FormatDateTime('hh":"nn', j.HoldAt),
          FormatDateTime('hh":"nn dd"/"mm', j.HoldAt))]) + IfThen(j.Error <> '', ' · ' + JobErrText(j), ''))
      else if j.Error <> '' then
        SetSub(7, JobErrText(j) + RetryNote(j))
      else if j.Msg <> '' then
        SetSub(7, j.Msg)
      else if j.Upload <> '' then
        SetSub(7, j.Upload)
      else if j.Kind = jkLive then
        SetSub(7, IfThen(j.Parts > 1, Format(_('%d phần sẽ được nối'), [j.Parts]), ''))
      else if j.Files.Count > 0 then
        SetSub(7, j.Files[j.Files.Count - 1])
      else
        SetSub(7, '');
      SetSub(8, JobFormat(j));
      if j.Files.Count > 0 then
        SetSub(9, ExtractFileDir(j.Files[j.Files.Count - 1]))
      else
        SetSub(9, j.OutDir);
      SetSub(10, ShortTime(j.Added));
      SetSub(11, IfThen(j.State in [jsDone, jsFailed, jsStopped, jsSkipped], ShortTime(j.Finished), ''));
    end;
    // giữ đúng thứ tự sắp xếp đang chọn (chỉ sắp lại khi lệch – không nháy bảng)
    QueueOrdered;
    for k := 1 to LvQueue.Items.Count - 1 do
      if TJob(LvQueue.Items[k - 1].Data).SortRank > TJob(LvQueue.Items[k].Data).SortRank then
      begin
        LvQueue.CustomSort(@QRankCompare, 0);
        Break;
      end;
  finally
    JobMgr.Unlock;
    held.Free;
    if structural then
      LvQueue.Items.EndUpdate;
  end;
  end;
  // số đếm trên chip lọc – chỉ đổi chữ khi số thay đổi
  for k := 0 to High(FChips) do
  begin
    case k of
      0: s0 := _('Tất cả');
      1: s0 := _('Đang chạy');
      2: s0 := _('Chờ');
      3: s0 := _('Lỗi');
      4: s0 := _('Đã dừng');
    else
      s0 := _('Xong');
    end;
    s0 := s0 + '  ' + IntToStr(cnt[k]);
    if FChips[k].Caption <> s0 then
    begin
      FChips[k].Caption := s0;
      structural := True;
    end;
    if k = FQFilter then
      i := Ord(bkPrimary)
    else if (k = 3) and (cnt[k] > 0) then
      i := Ord(bkWarn)
    else
      i := Ord(bkLight);
    if FChips[k].Kind <> TBtnKind(i) then
      FChips[k].Kind := TBtnKind(i);
  end;
  if structural then
    FilterResize(FilterBar);
  UpdateErrBar;
end;

{ đổi thẻ → làm mới ngay danh sách vừa hiện (khi ẩn không vẽ lại cho nhẹ) }
{ hàng tùy chọn tải (Hồ sơ · Loại · Chất lượng…) chỉ ở thẻ Hàng đợi – như 4K Video Downloader; ô dán link + TẢI XUỐNG vẫn ở mọi thẻ }
procedure TMainForm.SyncOptBar;
var
  want: Boolean;
begin
  if OptBar = nil then
    Exit;
  want := Pages.ActivePage = TsQueue;
  if OptBar.Visible = want then
    Exit;
  DisableAlign;
  try
    if want then
      OptBar.Top := QuickBar.Top + QuickBar.Height;   // giữ ngay dưới ô dán link (alTop xếp theo Top)
    OptBar.Visible := want;
  finally
    EnableAlign;
  end;
end;

procedure TMainForm.PagesChange(Sender: TObject);
begin
  SyncOptBar;
  if Pages.ActivePage = TsQueue then
    RefreshQueue
  else if Pages.ActivePage = TsChannels then
    RefreshChannels
  else if Pages.ActivePage = TsHistory then
    RefreshHistory
  else if Pages.ActivePage = TsSched then
  begin
    FSchedStamp := '';
    RefreshSched;
  end
  else if Pages.ActivePage = TsSettings then
    SetNavChange(nil)
  else if (Pages.ActivePage = TsLibrary) and not FLibScanned then
    LibScan(nil);   // lần đầu mở thẻ → quét thư mục mặc định
end;

procedure TMainForm.RefreshChannels;
var
  i: Integer;
  c: TChannel;
  it: TListItem;
  structural: Boolean;
  st: string;

  procedure SetSub(Idx: Integer; const V: string);
  begin
    while it.SubItems.Count <= Idx do
      it.SubItems.Add('');
    if it.SubItems[Idx] <> V then   // chỉ ô đổi mới vẽ lại – không nháy, không nhảy dòng đang chọn
      it.SubItems[Idx] := V;
  end;

begin
  if FChanList.Visible then
  begin
    FillChanCards;
    Exit;
  end;
  structural := (LvChannels.Items.Count <> Store.Channels.Count);
  if structural then
    LvChannels.Items.BeginUpdate;
  Store.Lock;
  try
    while LvChannels.Items.Count > Store.Channels.Count do
      LvChannels.Items.Delete(LvChannels.Items.Count - 1);
    for i := 0 to Store.Channels.Count - 1 do
    begin
      c := Store.Channel(i);
      if i < LvChannels.Items.Count then
        it := LvChannels.Items[i]
      else
        it := LvChannels.Items.Add;
      if it.Data <> Pointer(c) then
        it.Data := c;
      st := c.DisplayName;   // đang live: chữ đỏ đậm · đã tắt: nền xám (ChanCustomDraw) – không dùng ● ⏸ (ô vuông)
      if it.Caption <> st then
        it.Caption := st;
      SetSub(0, _(PlatformNames[c.Platform]));
      SetSub(1, c.Group);
      SetSub(2, IfThen(c.WatchLive, '✓', ''));
      SetSub(3, IfThen(c.WatchNew, '✓', ''));
      SetSub(4, IfThen(c.Hours = '', _('cả ngày'), c.Hours));
      SetSub(5, SafeSym(_(Store.RuleByName(c.Rule).Name)));   // → thành › (tGKIT: không ô vuông)
      if not c.Enabled then
        st := _('ĐÃ TẮT – không theo dõi')
      else if c.Checking then
        st := _('Đang kiểm tra…')
      else if c.IsLive and (c.LiveTitle <> '') then
        st := _('ĐANG LIVE') + ' · ' + c.LiveTitle
      else
        st := c.StatusText;
      SetSub(6, st);
      if c.LastLiveCheck > c.LastNewCheck then
        st := FormatDateTime('hh:nn:ss', c.LastLiveCheck)
      else if c.LastNewCheck > 0 then
        st := FormatDateTime('hh:nn:ss', c.LastNewCheck)
      else
        st := '';
      SetSub(7, st);
      if c.LastOk <= 0 then
        st := ''
      else if Trunc(c.LastOk) = Trunc(Now) then
        st := FormatDateTime('hh:nn', c.LastOk) + ' ' + _('hôm nay')
      else
        st := FormatDateTime('dd"/"mm hh:nn', c.LastOk);
      SetSub(8, st);
    end;
  finally
    Store.Unlock;
    if structural then
      LvChannels.Items.EndUpdate;
  end;
end;

procedure TMainForm.RefreshHistoryIfChanged;
var
  stamp: string;
begin
  if FileExists(HistFile) then
    stamp := IntToStr(FileAge(HistFile)) + ':' + IntToStr(FileSizeOf(HistFile))
  else
    stamp := '';
  if (stamp <> FHistStamp) or (FileCheckVersion <> FHistFcVer) then
  begin
    FHistFcVer := FileCheckVersion;
    RefreshHistory;
  end;
end;

{ lượt xem YouTube sau khi đăng: bảng – số 24 giờ (hoặc "đang chờ"); thẻ – "Lượt xem: 1.234 (24 giờ) · 5.000 (7 ngày)" }
function HistViewsText(const H: THistItem; Long: Boolean): string;
begin
  Result := '';
  if H.YtAt = '' then
    Exit;
  if not Long then
  begin
    if H.Views1 >= 0 then
      Result := ViewsText(H.Views1)
    else if H.Views1 = -1 then
      Result := _('đang chờ');
    Exit;
  end;
  if H.Views1 >= 0 then
    Result := Format(_('%s (24 giờ)'), [ViewsText(H.Views1)]);
  if H.Views7 >= 0 then
    Result := Result + IfThen(Result <> '', ' · ', '') + Format(_('%s (7 ngày)'), [ViewsText(H.Views7)]);
  if Result <> '' then
    Result := _('Lượt xem: ') + Result;
end;

{ link đầu tiên trong danh sách "Tên|link" }
{ link web đầu tiên (bỏ qua chỗ lưu kiểu "Google Drive: thư mục/file" khi không bật link chia sẻ) }
function FirstLink(const Links: string): string;
var
  l, u: string;
begin
  Result := '';
  for l in Links.Split([#10]) do
    if Pos('|', l) > 0 then
    begin
      u := Trim(Copy(l, Pos('|', l) + 1, MaxInt));
      if Pos('://', u) > 0 then
        Exit(u);
    end;
end;

{ chữ trên nút mở link đã đăng của thẻ: một nơi → tên nơi đó, nhiều nơi → "Link đã đăng" }
function PostedCap(const Yt, Links: string): string; forward;

{ tên các nơi đã đăng: "YouTube, Dailymotion" }
function PostedNames(const Yt, Links: string): string;
var
  l: string;
begin
  Result := IfThen(Yt <> '', 'YouTube', '');
  for l in Links.Split([#10]) do
    if Pos('|', l) > 1 then
      Result := Result + IfThen(Result <> '', ', ', '') + Copy(l, 1, Pos('|', l) - 1);
end;

function PostedCap(const Yt, Links: string): string;
begin
  Result := PostedNames(Yt, Links);
  if Pos(', ', Result) > 0 then
    Result := _('Link đã đăng');
end;

{ tên các nơi đã đăng: "YouTube, Vimeo" (WithYt = False: bỏ YouTube) }
function HistDestNames(const H: THistItem; WithYt: Boolean): string;
var
  l: string;
begin
  Result := IfThen(WithYt and (H.Upload <> ''), 'YouTube', '');
  for l in H.Links.Split([#10]) do
    if Pos('|', l) > 1 then
      Result := Result + IfThen(Result <> '', ', ', '') + Copy(l, 1, Pos('|', l) - 1);
end;

{ dạng của một bản ghi Lịch sử – mỗi dạng một màu (thẻ: vạch trái + chữ trạng thái; bảng: chữ cả dòng; chú giải trên danh sách) }
const
  HIST_CATS = 7;
  HistCatHex: array[0..HIST_CATS - 1] of string =
    ('#16A34A', '#7C3AED', '#0891B2', '#DC2626', '#2563EB', '#CA8A04', '#EA580C');

function HistCat(const H: THistItem): Integer;
begin
  if H.Status = 'failed' then
    Result := 6                      // lỗi
  else if H.RetryAt <> '' then
    Result := 5                      // hết hạn mức – chờ tự tải lên lại
  else if H.Upload <> '' then
    Result := 3                      // đã lên YouTube
  else if H.Links <> '' then
    Result := 4                      // đã đăng nền tảng khác
  else if H.Kind = 'live' then
    Result := 1                      // đã ghi livestream
  else if H.Kind = 'process' then
    Result := 2                      // đã xử lý
  else
    Result := 0;                     // đã tải
end;

function HistCatName(C: Integer): string;
begin
  case C of
    1: Result := _('Đã ghi live');
    2: Result := _('Đã xử lý');
    3: Result := _('Đã lên YouTube');
    4: Result := _('Đã đăng nơi khác');
    5: Result := _('Chờ đăng');
    6: Result := _('Lỗi');
  else
    Result := _('Đã tải');
  end;
end;

{ khóa + tên nhóm của một bản ghi Lịch sử theo "Nhóm theo" đang chọn (khóa = tên hiển thị) }
function TMainForm.HistGroupOf(const H: THistItem): string;
var
  d: TDateTime;
  i: Integer;
  c: TChannel;
begin
  Result := '';
  case Store.Settings.HistGroup of
    1:
      begin
        if not TryStrToDate(Copy(H.Time, 1, 10), d, 'yyyy-mm-dd', '-') then
          Exit(_('Không rõ ngày'));
        if Trunc(d) = Date then
          Result := _('Hôm nay')
        else if Trunc(d) = Date - 1 then
          Result := _('Hôm qua')
        else
          Result := FormatDateTime('dd"/"mm"/"yyyy', d);
      end;
    2: Result := IfThen(Trim(H.Channel) <> '', Trim(H.Channel), _('(Không rõ kênh)'));
    3:
      begin
        Result := Trim(H.Group);
        if Result = '' then
        begin
          // bản ghi cũ chưa lưu nhóm → tra theo tên kênh đang theo dõi
          Store.Lock;
          try
            for i := 0 to Store.Channels.Count - 1 do
            begin
              c := Store.Channel(i);
              if (H.Channel <> '') and SameText(c.DisplayName, H.Channel) then
              begin
                Result := Trim(c.Group);
                Break;
              end;
            end;
          finally
            Store.Unlock;
          end;
        end;
        if Result = '' then
          Result := _('(Chưa có nhóm)');
      end;
    4:
      if H.Platform <> '' then
        Result := _(PlatformNames[PlatformFromKey(H.Platform)])
      else
        Result := _(PlatformNames[DetectPlatform(H.Url)]);
    5:
      if H.Kind = 'live' then
        Result := _('Livestream')
      else if H.Kind = 'playlist' then
        Result := _('Kênh / playlist')
      else if H.Kind = 'process' then
        Result := _('Xử lý video')
      else
        Result := _('Video');
  end;
end;

procedure TMainForm.RefreshHistory;
var
  h: THistItems;
  i, j, n: Integer;
  it: TListItem;
  order, vis: array of Integer;
  keys: TStringList;
  grp: array of string;
  rows: TJobRows;
  r: TJobRow;
  fileOk, cards: Boolean;
  st, topKey: string;
  selKeys: TStringList;

  function KeyOf(Data: Pointer): string;   // dòng bảng → "thời gian|file" (theo FHist cũ, trước khi nạp lại)
  var
    k: PtrInt;
  begin
    Result := '';
    k := PtrInt(Data) - 1;
    if (Data <> nil) and (k >= 0) and (k <= High(FHist)) then
      Result := FHist[k].Time + '|' + FHist[k].FilePath;
  end;

begin
  // kiểu bảng: giữ các dòng đang chọn + vị trí cuộn qua lần dựng lại (theo thời gian + file, không theo vị trí)
  selKeys := TStringList.Create;
  topKey := '';
  if LvHistory.Visible then
  begin
    for it in LvHistory.Items do
      if it.Selected and (KeyOf(it.Data) <> '') then
        selKeys.Add(KeyOf(it.Data));
    if LvHistory.TopItem <> nil then
      topKey := KeyOf(LvHistory.TopItem.Data);
  end;
  h := HistLoad(2000);
  FHist := h;
  SetLength(FHistRowId, Length(h));
  for i := 0 to High(h) do
    FHistRowId[i] := HistIdOf(i);
  if FLibHist <> nil then
    LibRemapHist;   // vị trí trong FHist đổi → bản đồ Thư viện dựng lại
  if FileExists(HistFile) then
    FHistStamp := IntToStr(FileAge(HistFile)) + ':' + IntToStr(FileSizeOf(HistFile))
  else
    FHistStamp := '';
  // lọc theo dạng (nút lọc trên danh sách): đếm mỗi dạng trên toàn bộ, chỉ giữ dạng đang chọn
  FillChar(FHistCnt, SizeOf(FHistCnt), 0);
  vis := nil;
  for i := 0 to High(h) do
  begin
    j := HistCat(h[i]);
    Inc(FHistCnt[j]);
    if (FHistFilter = []) or (j in FHistFilter) then
      Insert(i, vis, Length(vis));
  end;
  if FHistLegend <> nil then
    FHistLegend.Invalidate;
  // thứ tự hiển thị: mới nhất trước; có nhóm → gom theo nhóm (nhóm có video mới nhất lên đầu), -1-k = tiêu đề nhóm k
  keys := TStringList.Create;
  try
    SetLength(grp, Length(h));
    order := nil;
    if Store.Settings.HistGroup = 0 then
      order := Copy(vis)
    else
    begin
      for i in vis do
      begin
        grp[i] := HistGroupOf(h[i]);
        if keys.IndexOf(grp[i]) < 0 then
          keys.AddObject(grp[i], TObject(PtrInt(0)));
        j := keys.IndexOf(grp[i]);
        keys.Objects[j] := TObject(PtrInt(keys.Objects[j]) + 1);
      end;
      for j := 0 to keys.Count - 1 do
      begin
        Insert(-1 - j, order, Length(order));
        for i in vis do
          if grp[i] = keys[j] then
            Insert(i, order, Length(order));
      end;
    end;
    cards := Store.Settings.HistView = 0;
    rows := nil;
    if not cards then
      LvHistory.Items.BeginUpdate;
    try
      if not cards then
        LvHistory.Items.Clear;
      for n := 0 to High(order) do
      begin
        i := order[n];
        if i < 0 then
        begin
          // tiêu đề nhóm
          st := Format(_('%d video'), [PtrInt(keys.Objects[-1 - i])]);
          if cards then
          begin
            r := Default(TJobRow);
            r.Id := -1000 - n;   // không trùng id của video (≥ 1) và giá trị -1 (= chưa chọn)
            r.Header := True;
            r.Title := keys[-1 - i];
            r.Info := st;
            Insert(r, rows, Length(rows));
          end
          else
          begin
            it := LvHistory.Items.Add;
            it.Caption := keys[-1 - i];
            it.Data := nil;
            it.SubItems.Add('');
            it.SubItems.Add('');
            it.SubItems.Add('');
            it.SubItems.Add('');
            it.SubItems.Add('—  ' + st);
          end;
          Continue;
        end;
        // kiểm tra file ở luồng nền (ổ mạng mất kết nối không làm đơ) – kết quả mới → FileCheckVersion đổi → vẽ lại
        fileOk := (h[i].FilePath <> '') and not h[i].Deleted and FileExistsCached(h[i].FilePath);
        // file đã xóa sau khi tải lên / không còn trên máy → ghi rõ, kèm đường dẫn cũ
        if h[i].Deleted then
          st := Format(_('Đã xóa sau khi tải lên YouTube – %s'), [h[i].FilePath])
        else if (h[i].FilePath <> '') and not fileOk then
          st := Format(_('Không còn trên máy – %s'), [h[i].FilePath])
        else
          st := h[i].FilePath;
        if not cards then
        begin
          it := LvHistory.Items.Add;
          it.Caption := h[i].Time;
          it.Data := Pointer(PtrInt(i + 1));   // vị trí trong FHist (+1 để khác nil)
          it.SubItems.Add('●  ' + HistCatName(HistCat(h[i])));
          it.SubItems.Add(h[i].Kind);
          it.SubItems.Add(h[i].Channel);
          it.SubItems.Add(h[i].Title);
          it.SubItems.Add(h[i].PostTitle);
          it.SubItems.Add(HumanBytes(h[i].Size));
          it.SubItems.Add(IfThen(h[i].Duration > 0, HumanDuration(h[i].Duration), ''));
          if (h[i].Upload <> '') or (h[i].Links <> '') then
            it.SubItems.Add(IfThen(h[i].Upload <> '', h[i].Upload, FirstLink(h[i].Links)) +
              IfThen(HistDestNames(h[i], False) <> '', '  (+ ' + HistDestNames(h[i], False) + ')', ''))
          else
            it.SubItems.Add(FriendlyErr(h[i].Error));
          it.SubItems.Add(HistViewsText(h[i], False));
          it.SubItems.Add(st);
          Continue;
        end;
        r := Default(TJobRow);
        r.Id := FHistRowId[i];   // mã ổn định – vị trí i đổi khi Lịch sử thêm dòng
        r.Custom := True;
        r.NoBar := True;
        r.Sub := st;
        // đã đăng / chờ đăng lại: hiện đúng tiêu đề đã chốt lúc đăng (mẫu + biến ngẫu nhiên), đường dẫn file xem ở bảng / chú thích
        if h[i].PostTitle <> '' then
          if (h[i].Upload <> '') or (h[i].Links <> '') then
            r.Sub := Format(_('Đã đăng: “%s”'), [h[i].PostTitle])
          else
            r.Sub := Format(_('Tiêu đề đăng: “%s”'), [h[i].PostTitle]);
        if HistViewsText(h[i], True) <> '' then
          r.Sub := r.Sub + '   ·   ' + HistViewsText(h[i], True);
        if h[i].Kind = 'live' then
          r.Kind := jkLive
        else if h[i].Kind = 'playlist' then
          r.Kind := jkPlaylist
        else if h[i].Kind = 'process' then
          r.Kind := jkProcess
        else
          r.Kind := jkVideo;
        case r.Kind of
          jkLive: r.KindHint := _('Livestream');
          jkPlaylist: r.KindHint := _('Kênh / playlist');
          jkProcess: r.KindHint := _('Xử lý video');
        else
          r.KindHint := _('Video');
        end;
        r.Title := IfThen(h[i].Title <> '', h[i].Title, ExtractFileName(h[i].FilePath));
        if h[i].Status = 'failed' then
        begin
          r.State := jsFailed;
          r.StateText := _('Lỗi');
          r.Err := FriendlyErr(h[i].Error);
          r.ErrHint := h[i].Error;
        end
        else if h[i].RetryAt <> '' then
        begin
          r.State := jsWaiting;
          r.StateText := Format(_('Chờ tải lên lại lúc %s'),
            [Copy(h[i].RetryAt, 12, 5) + ' ' + Copy(h[i].RetryAt, 9, 2) + '/' + Copy(h[i].RetryAt, 6, 2)]);
          r.Err := UpErrText(h[i].Error);
          r.ErrHint := h[i].Error;
        end
        else if (h[i].Upload <> '') or (h[i].Links <> '') then
        begin
          r.State := jsDone;
          r.StateText := Format(_('Đã lên %s'), [HistDestNames(h[i], True)]);
          if h[i].Error <> '' then
          begin
            r.Err := UpErrText(h[i].Error);   // đăng được một phần
            r.ErrHint := h[i].Error;
          end;
        end
        else
        begin
          r.State := jsDone;
          r.StateText := IfThen(r.Kind = jkProcess, _('Đã xử lý'), _('Đã tải'));
          if (h[i].Error <> '') and (r.Err = '') then
          begin
            r.Err := UpErrText(h[i].Error);   // VD tải lên YouTube lỗi
            r.ErrHint := h[i].Error;
          end;
        end;
        // Theo dõi sau khi đăng: YouTube từ chối / gỡ / chặn theo nước… → dòng đỏ trên thẻ (ưu tiên hơn lỗi cũ)
        if YtStBad(h[i].YtSt) then
        begin
          r.Err := YtStText(h[i].YtSt);
          r.ErrHint := h[i].Upload;
        end;
        st := Copy(h[i].Time, 12, 5) + ' ' + Copy(h[i].Time, 9, 2) + '/' + Copy(h[i].Time, 6, 2);
        if h[i].Channel <> '' then
          st := st + '  ·  ' + h[i].Channel;
        if h[i].Size > 0 then
          st := st + '  ·  ' + HumanBytes(h[i].Size);
        if h[i].Duration > 0 then
          st := st + '  ·  ' + HumanDuration(h[i].Duration);
        r.Info := st;
        r.Tint := HexToColor(HistCatHex[HistCat(h[i])]);
        if h[i].Platform <> '' then
          r.Badges := _(PlatformNames[PlatformFromKey(h[i].Platform)])
        else if Pos('://', h[i].Url) > 0 then
          r.Badges := _(PlatformNames[DetectPlatform(h[i].Url)]);
        if (Store.Settings.HistGroup <> 3) and (h[i].Group <> '') then
          r.Badges := h[i].Group + '|' + r.Badges;
        r.Thumb := ThumbIndex(h[i].Thumb);
        r.YouTube := (h[i].Upload <> '') or (h[i].Links <> '');
        r.UpCap := PostedCap(h[i].Upload, h[i].Links);
        r.NoFile := not fileOk;
        if fileOk then
          r.Main := raOpen
        else if r.YouTube then
          r.Main := raYouTube
        else if Pos('://', h[i].Url) > 0 then
          r.Main := raRetry
        else
          r.Main := raNone;
        r.Minis := nil;
        if fileOk and not r.YouTube then
          Insert(raUpload, r.Minis, Length(r.Minis));
        if r.YouTube and (r.Main <> raYouTube) then
          Insert(raYouTube, r.Minis, Length(r.Minis));
        if fileOk then
          Insert(raDir, r.Minis, Length(r.Minis));
        if h[i].Cover <> '' then   // ảnh bìa đã tạo / đã đăng (bản giữ trong DataDir) – xem & lưu
          Insert(raCover, r.Minis, Length(r.Minis));
        if Pos('://', h[i].Url) > 0 then
        begin
          Insert(raBrowser, r.Minis, Length(r.Minis));
          Insert(raCopy, r.Minis, Length(r.Minis));
        end;
        Insert(r, rows, Length(rows));
      end;
    finally
      if not cards then
        LvHistory.Items.EndUpdate;
    end;
    if cards then
      FHistList.SetRows(rows)
    else if (selKeys.Count > 0) or (topKey <> '') then
    begin
      for it in LvHistory.Items do
        if it.Data <> nil then
        begin
          st := FHist[PtrInt(it.Data) - 1].Time + '|' + FHist[PtrInt(it.Data) - 1].FilePath;
          if selKeys.IndexOf(st) >= 0 then
            it.Selected := True;
          if (topKey <> '') and (st = topKey) then
          begin
            // cuộn về dòng trên cùng cũ: đưa dòng cuối trang rồi dòng đó vào tầm nhìn
            LvHistory.Items[Min(LvHistory.Items.Count - 1, it.Index + LvHistory.VisibleRowCount - 1)].MakeVisible(False);
            it.MakeVisible(False);
          end;
        end;
    end;
  finally
    keys.Free;
    selKeys.Free;
  end;
end;

{ kiểu xem Lịch sử: 0 thẻ (ảnh bìa, mặc định) · 1 bảng }
procedure TMainForm.ApplyHistView;
var
  v, i: Integer;
begin
  v := EnsureRange(Store.Settings.HistView, 0, 1);
  FHistList.Visible := v = 0;
  LvHistory.Visible := v <> 0;
  LvHistory.Parent.Visible := v <> 0;   // khung bọc bảng
  for i := 0 to 1 do
    HViewMenu.Items[i].Checked := i = v;
  for i := 0 to 5 do
    HGroupMenu.Items[i].Checked := i = Store.Settings.HistGroup;
  BtnHView.Caption := _('Kiểu xem') + ': ' + StripHotkey(HViewMenu.Items[v].Caption);
  BtnHGroup.Caption := _('Nhóm theo') + ': ' + StripHotkey(HGroupMenu.Items[EnsureRange(Store.Settings.HistGroup, 0, 5)].Caption);
  BarResize(BtnHView.Parent);
  if v = 0 then
    LvHistory.Items.Clear
  else
    FHistList.SetRows(nil);
  RefreshHistory;
end;

procedure TMainForm.HViewClick(Sender: TObject);
var
  p: TPoint;
begin
  p := BtnHView.ClientToScreen(Point(0, BtnHView.Height));
  HViewMenu.PopUp(p.X, p.Y);
end;

procedure TMainForm.HViewPick(Sender: TObject);
begin
  Store.Lock;
  Store.Settings.HistView := (Sender as TMenuItem).Tag;
  Store.Unlock;
  Store.Save;
  ApplyHistView;
end;

procedure TMainForm.MoreClick(Sender: TObject);
var
  p: TPoint;
  m: TPopupMenu;
begin
  if Sender = BtnLibMore then
    m := LibMoreMenu
  else
    m := HMoreMenu;
  p := TControl(Sender).ClientToScreen(Point(0, TControl(Sender).Height));
  m.PopUp(p.X, p.Y);
end;

procedure TMainForm.HGroupClick(Sender: TObject);
var
  p: TPoint;
begin
  p := BtnHGroup.ClientToScreen(Point(0, BtnHGroup.Height));
  HGroupMenu.PopUp(p.X, p.Y);
end;

procedure TMainForm.HGroupPick(Sender: TObject);
begin
  Store.Lock;
  Store.Settings.HistGroup := (Sender as TMenuItem).Tag;
  Store.Unlock;
  Store.Save;
  ApplyHistView;
end;

{ kiểu xem Kênh theo dõi: 0 thẻ (ảnh bìa video tải xong gần nhất, mặc định) · 1 bảng }
procedure TMainForm.ApplyChanView;
var
  v, i: Integer;
begin
  v := EnsureRange(Store.Settings.ChanView, 0, 1);
  FChanList.Visible := v = 0;
  LvChannels.Visible := v <> 0;
  LvChannels.Parent.Visible := v <> 0;
  for i := 0 to 1 do
    CViewMenu.Items[i].Checked := i = v;
  BtnCView.Caption := _('Kiểu xem') + ': ' + StripHotkey(CViewMenu.Items[v].Caption);
  BarResize(BtnCView.Parent);
  RefreshChannels;
end;

procedure TMainForm.CViewClick(Sender: TObject);
var
  p: TPoint;
begin
  p := BtnCView.ClientToScreen(Point(0, BtnCView.Height));
  CViewMenu.PopUp(p.X, p.Y);
end;

procedure TMainForm.CViewPick(Sender: TObject);
begin
  Store.Lock;
  Store.Settings.ChanView := (Sender as TMenuItem).Tag;
  Store.Unlock;
  Store.Save;
  ApplyChanView;
end;

procedure TMainForm.HistRowAction(Sender: TObject; AId: Integer; Act: TRowAction);
begin
  case Act of
    raOpen: HOpenFile(nil);
    raYouTube: HOpenYt(nil);
    raRetry: HRedownload(nil);
    raUpload: HUpload(nil);
    raHighlight: HHighlights(nil);
    raCover: HCover(nil);
    raDir: HOpenDir(nil);
    raBrowser: HBrowser(nil);
    raCopy: HCopyLink(nil);
  end;
end;

procedure TMainForm.ChanRowAction(Sender: TObject; AId: Integer; Act: TRowAction);
begin
  case Act of
    raCheck: CCheck(nil);
    raToggle: CToggle(nil);
    raResume: CResume(nil);
    raEdit: CEdit(nil);
    raBrowser: CBrowser(nil);
    raDelete: CDelete(nil);
  end;
end;

{ thẻ Kênh theo dõi: ảnh bìa video tải xong gần nhất · tên kênh + nhãn · dòng tải gần nhất · trạng thái theo dõi }
procedure TMainForm.FillChanCards;
var
  i, k: Integer;
  c: TChannel;
  r: TJobRow;
  rows: TJobRows;
  st: string;
begin
  rows := nil;
  Store.Lock;
  try
    for i := 0 to Store.Channels.Count - 1 do
    begin
      c := Store.Channel(i);
      k := FChanKeys.IndexOf(c.Id);
      if k < 0 then
        k := FChanKeys.Add(c.Id);
      r := Default(TJobRow);
      r.Id := k + 1;
      r.Custom := True;
      r.NoBar := True;
      r.Kind := jkVideo;
      r.Icon := IfThen(c.WatchLive, 'radio', 'list-video');
      r.KindHint := _(PlatformNames[c.Platform]);
      r.Title := c.DisplayName;
      r.Badges := _(PlatformNames[c.Platform]);
      if c.Group <> '' then
        r.Badges := c.Group + '|' + r.Badges;
      if c.WatchLive then
        r.Badges := r.Badges + '|Live';
      if c.WatchNew then
        r.Badges := r.Badges + '|' + _('Video mới');
      if not c.Enabled then
      begin
        r.State := jsStopped;
        r.StateText := _('ĐÃ TẮT – không theo dõi');
      end
      else if c.Checking then
      begin
        r.State := jsProcessing;
        r.StateText := _('Đang kiểm tra…');
      end
      else if c.IsLive then
      begin
        r.State := jsRunning;
        r.Live := True;
        r.StateText := _('ĐANG LIVE');
      end
      else
      begin
        r.State := jsQueued;
        r.StateText := _('Đang theo dõi');
      end;
      if c.IsLive and (c.LiveTitle <> '') then
        st := c.LiveTitle
      else
        st := c.StatusText;
      if c.Hours <> '' then
        st := st + IfThen(st <> '', '  ·  ', '') + c.Hours;
      r.Info := st;
      if c.LastOk <= 0 then
        r.Sub := _('Chưa tải video nào')
      else if Trunc(c.LastOk) = Trunc(Now) then
        r.Sub := FormatDateTime('hh:nn', c.LastOk) + ' ' + _('hôm nay') + IfThen(c.LastOkTitle <> '', '  ·  ' + c.LastOkTitle, '')
      else
        r.Sub := FormatDateTime('dd"/"mm hh:nn', c.LastOk) + IfThen(c.LastOkTitle <> '', '  ·  ' + c.LastOkTitle, '');
      r.Thumb := ThumbIndex(c.LastThumb);
      if not c.Enabled then
        r.Main := raToggle
      else if c.LiveHold then
        r.Main := raResume
      else
        r.Main := raCheck;
      r.Minis := [raEdit, raBrowser];
      if c.Enabled then
        Insert(raToggle, r.Minis, Length(r.Minis));
      Insert(raDelete, r.Minis, Length(r.Minis));
      Insert(r, rows, Length(rows));
    end;
  finally
    Store.Unlock;
  end;
  FChanList.SetRows(rows);
end;

procedure TMainForm.RefreshRules;
var
  i: Integer;
  r: TRule;
  it: TListItem;
begin
  LvRules.Items.BeginUpdate;
  try
    LvRules.Items.Clear;
    for i := 0 to Store.Rules.Count - 1 do
    begin
      r := Store.Rule(i);
      it := LvRules.Items.Add;
      it.Caption := SafeSym(_(r.Name));
      it.Data := r;
      it.SubItems.Add(r.FolderTpl);
      it.SubItems.Add(r.FileTpl);
      it.SubItems.Add(IfThen(r.ToMp4, '✓', ''));
      it.SubItems.Add(IfThen(r.MergeGapMin > 0, Format(_('%d phút'), [r.MergeGapMin]), ''));
      it.SubItems.Add(IfThen(r.SplitMin > 0, Format(_('%d phút'), [r.SplitMin]), ''));
      it.SubItems.Add(SpecSummary(r.ProcSpec));
      if r.Upload and (r.UploadAccount = '') then
        it.SubItems.Add(_('(chưa chọn tài khoản)'))
      else if r.HasUpload then
        it.SubItems.Add(RuleDestText(r) + ' · ' + r.UploadPrivacy)
      else
        it.SubItems.Add('');
    end;
  finally
    LvRules.Items.EndUpdate;
  end;
  FillRuleCombo;
end;

procedure TMainForm.RefreshStatus;
var
  live, vod, wait, nch, freeB, total: Int64;
  s: string;
  i: Integer;
begin
  live := JobMgr.CountLive;
  vod := JobMgr.CountState([jsRunning, jsProcessing, jsUploading]) - live;
  wait := JobMgr.CountState([jsQueued]);
  nch := 0;
  Store.Lock;
  try
    for i := 0 to Store.Channels.Count - 1 do
      if Store.Channel(i).Enabled then
        Inc(nch);
  finally
    Store.Unlock;
  end;
  s := Format(_('%d kênh đang theo dõi'), [nch]);
  if (ChanMonitor <> nil) and not ChanMonitor.Enabled then
    s := _('Đã tắt theo dõi kênh')
  else if not InWindow(Store.Settings.MonitorWindow, Now) then
    s := Format(_('Ngoài lịch theo dõi (%s) – tạm nghỉ'), [Store.Settings.MonitorWindow]);
  if live > 0 then
    s := s + ' · ' + Format(_('đang ghi %d live'), [live]);
  if vod > 0 then
    s := s + ' · ' + Format(_('đang tải %d'), [Max(0, vod)]);
  if wait > 0 then
    s := s + ' · ' + Format(_('%d đang chờ'), [wait]);
  if JobMgr.DiskLow then
  begin
    s := Format(_('Ổ lưu sắp đầy (giữ trống tối thiểu %s) – không bắt đầu việc mới'),
      [HumanBytes(Int64(Store.Settings.MinFreeMB) * 1024 * 1024)]) + ' · ' + s;
    LblStatus.Font.Color := ClrDanger;
  end
  else
    LblStatus.Font.Color := ClrText;
  if FRelivePending then
    s := _('Ngôn ngữ / cỡ chữ mới sẽ áp dụng ngay khi đóng hộp thoại đang mở.') + ' · ' + s;
  LblStatus.Caption := s;
  TsQueue.Caption := _('Hàng đợi') + IfThen(live + vod + wait > 0, Format(' (%d)', [live + Max(0, vod) + wait]), '');
  // số đo của luồng nền (tva_library) – không chạm ổ lưu trên luồng giao diện; chưa đo xong thì bỏ qua lần này
  if not DiskSpaceCached(Store.Settings.OutputDir, freeB, total) then
    Exit;
  // ổ còn dưới 10% (hoặc dưới 2 lần ngưỡng giữ trống) → ô tFolderAudit nổi bật, gợi ý dọn ổ
  if (total > 0) and ((freeB * 10 < total) or (freeB < Int64(Max(1024, Store.Settings.MinFreeMB)) * 2 * 1024 * 1024)) then
    Promo.SetWarn(True, _('Ổ sắp đầy – tìm thư mục chiếm chỗ'))
  else
    Promo.SetWarn(False, '');
  if total > 0 then
    Usage.SetData(100 - freeB * 100 / total, Format(_('Ổ lưu: trống %s / %s'), [HumanBytes(freeB), HumanBytes(total)]), 90)
  else if freeB > 0 then
    Usage.ClearData(Format(_('Ổ lưu: trống %s'), [HumanBytes(freeB)]))
  else
    Usage.ClearData('');
  StatusResize(nil);   // chữ dung lượng / câu giới thiệu đổi độ dài → xếp lại thanh trạng thái
end;

procedure TMainForm.RefreshTools;
begin
  StartBg(4);
end;

procedure TMainForm.RefreshAccounts;
var
  ua: TUpAccount;
  it: TListItem;
  sel: string;
  ps: PString;
begin
  ShowYtq;
  YtqRefreshAsync;   // số mới từ bộ đếm dùng chung – xong thì TimerTick gọi lại ShowYtq
  sel := '';
  if LvUp.Selected <> nil then
    sel := PString(LvUp.Selected.Data)^;
  LvUp.Items.BeginUpdate;
  try
    for it in LvUp.Items do
      Dispose(PString(it.Data));
    LvUp.Items.Clear;
    for ua in UpAccounts do
    begin
      it := LvUp.Items.Add;
      it.Caption := ua.Title;
      it.SubItems.Add(UpKindName(ua.Kind));
      if IsCloudKind(ua.Kind) then
        it.SubItems.Add(Copy(ua.Extra + '|', 1, Pos('|', ua.Extra + '|') - 1))
      else if ua.Kind = 'ftp' then
        it.SubItems.Add(ua.Server + ' › ' + ua.Extra)   {noi18n}
      else if ua.Kind = 'sftp' then
        it.SubItems.Add(ua.Server + ' › ' + ua.Extra)   {noi18n}
      else if ua.Kind = 'dailymotion' then   // lượt đăng trong 24 giờ qua theo giới hạn Dailymotion (gói Standard / Premium)
        it.SubItems.Add(ua.Server + ' · ' + DmqText(DmqUsage(ua)))
      else
        it.SubItems.Add(ua.Server);
      New(ps);
      ps^ := ua.Id;
      it.Data := ps;
      if ua.Id = sel then
        it.Selected := True;
    end;
  finally
    LvUp.Items.EndUpdate;
  end;
  // nơi lưu trữ của Tự dọn ổ đĩa dùng cùng danh sách tài khoản
  if CCleanArc <> nil then
  begin
    if (CCleanArc.ItemIndex >= 0) and (CCleanArc.ItemIndex <= High(FCleanAccIds)) then
      FillCleanArc(FCleanAccIds[CCleanArc.ItemIndex])
    else
      FillCleanArc(Store.Settings.CleanArchive);
  end;
end;

{ bảng tài khoản YouTube + dòng tổng: tài khoản đã kết nối (máy này) + lượt tải lên hôm nay từ bộ đếm (đã có trong bộ nhớ) }
procedure TMainForm.ShowYtq;
var
  a: TYtAccounts;
  st: TYtqState;
  have: Boolean;
  i, k, n: Integer;
  it: TListItem;
  sel, stat: string;
  last: TDateTime;
  lim: Boolean;
  ps: PString;
  tmp: TYtAccount;
begin
  a := YtAccounts;
  // theo tên kênh
  for i := 1 to High(a) do
    for k := i downto 1 do
      if AnsiCompareText(a[k].Title, a[k - 1].Title) < 0 then
      begin
        tmp := a[k];
        a[k] := a[k - 1];
        a[k - 1] := tmp;
      end;
  have := YtqCached(st);
  ShowGc;
  if Length(a) = 0 then
    LblYtq.Caption := _('Chưa kết nối tài khoản YouTube nào.')
  else if not have then
    LblYtq.Caption := _('Đang đọc số video đã tải lên hôm nay…')
  else
    LblYtq.Caption := YtqSummary(st) + IfThen(st.Synced and (Pos(' · ', st.Machines) > 0),
      LineEnding + _('Theo máy: ') + st.Machines, '');
  sel := '';
  if LvYt.Selected <> nil then
    sel := PString(LvYt.Selected.Data)^;
  LvYt.Items.BeginUpdate;
  try
    for it in LvYt.Items do
      Dispose(PString(it.Data));
    LvYt.Items.Clear;
    for i := 0 to High(a) do
    begin
      n := 0;
      last := 0;
      lim := False;
      if have then
        for k := 0 to High(st.Channels) do
          if st.Channels[k].Id = a[i].Id then
          begin
            n := st.Channels[k].N;
            last := st.Channels[k].Last;
            lim := st.Channels[k].Limited;
          end;
      it := LvYt.Items.Add;
      it.Caption := a[i].Title;
      it.SubItems.Add(IfThen(have, IntToStr(n), '…'));
      it.SubItems.Add(IfThen(last > 0, FormatDateTime('hh":"nn', last), '–'));
      if have and st.QuotaHit then
        stat := _('Dự án hết hạn mức – chờ đặt lại')
      else if lim then
        stat := _('Kênh hết lượt tải lên hôm nay')
      else
        stat := _('Sẵn sàng');
      it.SubItems.Add(stat);
      New(ps);
      ps^ := a[i].Id;
      it.Data := ps;
      if a[i].Id = sel then
        it.Selected := True;
    end;
  finally
    LvYt.Items.EndUpdate;
  end;
  FYtqVer := YtqVersion;
end;

procedure TMainForm.SYtRefresh(Sender: TObject);
begin
  YtqRefreshAsync;
end;

procedure TMainForm.SYtStudio(Sender: TObject);
begin
  if LvYt.Selected = nil then
  begin
    MessageDlg(AppName, _('Chọn một kênh trong bảng trước.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  // YouTube Studio của kênh: danh sách video (xem lại, sửa tiêu đề / chế độ hiển thị, xóa) – trình duyệt dùng tài khoản đang đăng nhập
  OpenURL('https://studio.youtube.com/channel/' + PString(LvYt.Selected.Data)^ + '/videos/upload');   {noi18n}
end;

procedure TMainForm.SYtQuotaPage(Sender: TObject);
begin
  // số dự án = phần đầu Client ID → mở đúng dự án; chưa có khoá → trang chung (chọn dự án ở đó)
  Store.Settings.GoogleClientId := Trim(EClientId.Text);
  OpenURL(GcQuotaPageUrl);
end;

procedure TMainForm.SGcConnect(Sender: TObject);
begin
  Store.Settings.GoogleClientId := Trim(EClientId.Text);
  Store.Settings.GoogleClientSecret := Trim(EClientSecret.Text);
  Store.Save;
  if GcProject = '' then
  begin
    MessageDlg(AppName, _('Nhập Google OAuth Client ID / Secret trước (bấm "Hướng dẫn").'), mtInformation, [mbOK], 0);
    Exit;
  end;
  StartBg(5);
end;

procedure TMainForm.SGcDisconnect(Sender: TObject);
begin
  if not GcConnected then
    Exit;
  if MessageDlg(AppName, _('Ngắt kết nối Google Cloud? App quay về tự đếm lượt tải lên (ô Video tải lên / ngày).'),
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  GcDisconnect;
  YtqGoogleReset;
  ShowYtq;
  YtqRefreshAsync;
end;

procedure TMainForm.SGcEnableApi(Sender: TObject);
begin
  Store.Settings.GoogleClientId := Trim(EClientId.Text);
  OpenURL(GcEnableApiUrl);
end;

procedure TMainForm.ShowGc;
var
  St: TYtqState;
  Have: Boolean;
begin
  if LblGc = nil then
    Exit;
  Have := YtqCached(St);
  if not GcConnected then
  begin
    LblGc.Caption := _('Chưa kết nối – app tự đếm lượt tải lên.');
    BtnGcConn.Caption := _('Kết nối Google Cloud');
    Exit;
  end;
  BtnGcConn.Caption := _('Kết nối lại');
  LblGc.Caption := Format(_('Đã kết nối: %s.'), [IfThen(GcAccount <> '', GcAccount, _('tài khoản Google'))]) + ' ';
  if not Have or ((St.G.Err = '') and not St.G.Ok) then
    LblGc.Caption := LblGc.Caption + _('Đang đọc hạn mức…')
  else if St.G.Ok then
    LblGc.Caption := LblGc.Caption + Format(_('Video Uploads per day: %s / %s · Queries per day: %s / %s (lúc %s).'),
      [FormatFloat('#,##0', St.G.Uploads), FormatFloat('#,##0', St.G.UploadsMax), FormatFloat('#,##0', St.G.Queries),
      FormatFloat('#,##0', St.G.QueriesMax), FormatDateTime('hh":"nn', St.G.At)])
  else
    LblGc.Caption := LblGc.Caption + St.G.Err;
  LblGc.Hint := St.G.Detail;
  LblGc.ShowHint := St.G.Detail <> '';
end;

procedure TMainForm.SYtReconnect(Sender: TObject);
begin
  if LvYt.Selected = nil then
  begin
    MessageDlg(AppName, _('Chọn một kênh trong bảng trước.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  if MessageDlg(AppName, Format(_('Trình duyệt sẽ mở trang đăng nhập Google – chọn đúng tài khoản / kênh "%s" rồi bấm Cho phép.'),
    [LvYt.Selected.Caption]), mtInformation, [mbOK, mbCancel], 0) <> mrOK then
    Exit;
  SConnect(Sender);
end;

procedure TMainForm.SUpAdd(Sender: TObject);
var
  p: TPoint;
begin
  p := BtnUpAdd.ClientToScreen(Point(0, BtnUpAdd.Height));
  UpKindMenu.PopUp(p.X, p.Y);
end;

procedure TMainForm.SUpKind(Sender: TObject);
begin
  if AddUploadAccount(Self, UP_KINDS[EnsureRange((Sender as TMenuItem).Tag, 0, High(UP_KINDS))]) then
  begin
    RefreshAccounts;
    RefreshRules;
  end;
end;

procedure TMainForm.SUpRemove(Sender: TObject);
begin
  if LvUp.Selected = nil then
  begin
    MessageDlg(AppName, _('Chọn một tài khoản trong bảng trước.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  if MessageDlg(AppName, Format(_('Gỡ tài khoản "%s" (%s)? Bài đã đăng vẫn giữ nguyên; quy tắc đang chọn tài khoản này sẽ bỏ qua nơi đăng đó.'),
    [LvUp.Selected.Caption, LvUp.Selected.SubItems[0]]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  UpRemoveAccount(PString(LvUp.Selected.Data)^);
  RefreshAccounts;
  RefreshRules;
end;

procedure TMainForm.SUpEdit(Sender: TObject);
var
  a: TUpAccount;
begin
  if (LvUp.Selected = nil) or not UpAccountById(PString(LvUp.Selected.Data)^, a) then
  begin
    MessageDlg(AppName, _('Chọn một tài khoản trong bảng trước.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  if AddUploadAccount(Self, a.Kind, a.Id) then
  begin
    RefreshAccounts;
    RefreshRules;
  end;
end;

procedure TMainForm.StartBg(Kind: Integer);
begin
  if (FBg <> nil) and not FBg.Finished then
  begin
    if Kind <> 4 then
      MessageDlg(AppName, _('Đang có một việc chạy nền, chờ xong rồi thử lại.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  FreeAndNil(FBg);
  case Kind of
    1: LblTools.Caption := _('Đang tải yt-dlp, ffmpeg, deno… (lần đầu mất 1–3 phút)');
    2: LblTools.Caption := _('Đang cập nhật yt-dlp…');
    3: LblYtq.Caption := _('Đã mở trình duyệt – đăng nhập Google và cho phép tVideoAuto tải video lên…');
    4: LblTools.Caption := _('Đang kiểm tra công cụ…');
    6: LblSubs.Caption := _('Đang tải… (mô hình vài trăm MB – có thể mất vài phút, xem nhật ký ở trên)');
    5: LblGc.Caption := _('Đã mở trình duyệt – đăng nhập tài khoản Google quản lý dự án và cho phép tVideoAuto xem số liệu giám sát…');
  end;
  FBg := TBgTask.Create(Kind);
end;

function TMainForm.SelJob: TJob;
var
  id: Integer;
begin
  Result := nil;
  if FJobList.Visible then
  begin
    id := FJobList.FirstSelected;
    if id < 0 then
      Exit;
    JobMgr.Lock;
    try
      Result := JobMgr.ById(id);
    finally
      JobMgr.Unlock;
    end;
  end
  else if LvQueue.Selected <> nil then
  begin
    // dòng bảng có thể còn trỏ tới việc vừa bị gỡ (tự rời Hàng đợi / thẻ live trùng) – chỉ trả việc còn trong danh sách
    JobMgr.Lock;
    try
      Result := TJob(LvQueue.Selected.Data);
      if (Result <> nil) and (JobMgr.Jobs.IndexOf(Result) < 0) then
        Result := nil;
    finally
      JobMgr.Unlock;
    end;
  end;
end;

{ kênh theo id thẻ (FChanKeys) – nil nếu kênh đã bị xóa }
function ChanById(Keys: TStringList; AId: Integer): TChannel;
var
  i: Integer;
begin
  Result := nil;
  if (AId < 1) or (AId > Keys.Count) then
    Exit;
  for i := 0 to Store.Channels.Count - 1 do
    if Store.Channel(i).Id = Keys[AId - 1] then
      Exit(Store.Channel(i));
end;

function TMainForm.SelChannel: TChannel;
begin
  Result := nil;
  if FChanList.Visible then
    Result := ChanById(FChanKeys, FChanList.FirstSelected)
  else if LvChannels.Selected <> nil then
    Result := TChannel(LvChannels.Selected.Data);
end;

{ các kênh đang chọn (người gọi giải phóng danh sách) }
function TMainForm.SelChannels: TList;
var
  i: Integer;
  c: TChannel;
begin
  Result := TList.Create;
  if FChanList.Visible then
  begin
    for i in FChanList.SelectedIds do
    begin
      c := ChanById(FChanKeys, i);
      if c <> nil then
        Result.Add(c);
    end;
    Exit;
  end;
  for i := 0 to LvChannels.Items.Count - 1 do
    if LvChannels.Items[i].Selected and (LvChannels.Items[i].Data <> nil) then
      Result.Add(LvChannels.Items[i].Data);
end;

var
  GWriteErrShown: TDateTime = 0;

{ không ghi được file dữ liệu (thường là ổ chứa thư mục dữ liệu đã đầy): báo một lần mỗi 15 phút, kèm dung lượng trống }
procedure TMainForm.ShowWriteError(const What: string);
var
  fr, tot: Int64;
  msg: string;
begin
  if (GWriteErrShown > 0) and (MinutesBetween(Now, GWriteErrShown) < 15) then
    Exit;
  GWriteErrShown := Now;
  fr := DiskFreeOf(DataDir, tot);
  msg := Format(_('Không ghi được dữ liệu của tVideoAuto (%s).'), [What]) + LineEnding + LineEnding +
    Format(_('Thư mục dữ liệu: %s'), [ExcludeTrailingPathDelimiter(DataDir)]);
  if fr >= 0 then
    msg := msg + LineEnding + Format(_('Ổ này còn trống %s / %s.'), [HumanBytes(fr), HumanBytes(tot)]);
  msg := msg + LineEnding + LineEnding +
    _('Thường do ổ đĩa đã đầy hoặc file đang bị chương trình khác khoá. Dữ liệu cũ vẫn giữ nguyên; giải phóng ổ rồi app sẽ tự lưu lại.');
  Notify(AppName, Format(_('Không ghi được dữ liệu (%s) – ổ đĩa đầy?'), [What]));
  MessageDlg(AppName, msg, mtWarning, [mbOK], 0);
end;

procedure TMainForm.AppException(Sender: TObject; E: Exception);
begin
  if (E is EStreamError) or (E is EInOutError) then
    ShowWriteError(E.Message)
  else
    Application.ShowException(E);
end;

procedure TMainForm.Notify(const Title, Msg: string);
begin
  if not Store.Settings.NotifyLive then
    Exit;
  Tray.BalloonTitle := Title;
  Tray.BalloonHint := Msg;
  Tray.ShowBalloonHint;
end;

{ ---------- sự kiện ---------- }

procedure TMainForm.QuickResize(Sender: TObject);
var
  x, w: Integer;
begin
  // xếp từ phải sang trái, ô link chiếm phần còn lại
  // ô link · TẢI XUỐNG · tải cả kênh · quy tắc xử lý (sau cùng bên phải)
  x := QuickBar.ClientWidth - S(14);
  w := CRule.IdealWidth(S(200));
  CRule.SetBounds(x - w, S(16), w, S(32));
  x := CRule.Left - S(10);
  BtnAll.SetBounds(x - S(36), S(14), S(36), S(36));
  x := BtnAll.Left - S(6);
  BtnSrc.SetBounds(x - S(36), S(14), S(36), S(36));
  x := BtnSrc.Left - S(6);
  BtnBulk.SetBounds(x - S(36), S(14), S(36), S(36));
  x := BtnBulk.Left - S(6);
  if BtnWeb.Visible then
  begin
    BtnWeb.SetBounds(x - S(36), S(14), S(36), S(36));
    x := BtnWeb.Left - S(6);
  end;
  BtnGo.SetBounds(x - BtnGo.Width, S(14), BtnGo.Width, S(36));
  x := BtnGo.Left - S(8);
  EUrl.SetBounds(BtnPaste.Left + BtnPaste.Width + S(8), S(16),
    Max(S(120), x - (BtnPaste.Left + BtnPaste.Width + S(8))), S(32));
end;

procedure TMainForm.PromoClick(Sender: TObject);
begin
  // tKit Link mục 6b: đã có trên máy → mở app; chưa có → trang giới thiệu
  if not KitLaunchIfInstalled(Promo.AppName) then
    OpenInShell(Promo.Url);
end;

procedure TMainForm.PromoHide(Sender: TObject);
begin
  Promo.Visible := False;
  Store.Settings.ShowPromo := False;
  Store.Save;
  StatusResize(nil);
end;

procedure TMainForm.PromoShowClick(Sender: TObject);
begin
  Promo.Visible := True;
  Store.Settings.ShowPromo := True;
  Store.Save;
  StatusResize(nil);
end;

{ thanh trạng thái một dòng: Theo dõi · trạng thái … dung lượng ổ (chữ · thanh · %) | ô giới thiệu app (góc phải) }
procedure TMainForm.StatusResize(Sender: TObject);
var
  r, w, h: Integer;
begin
  r := StatusBar.ClientWidth;
  h := StatusBar.ClientHeight;
  BtnMonitor.SetBounds(S(6), (h - S(26)) div 2, BtnMonitor.Width, S(26));
  if Promo.Visible then
  begin
    Promo.Width := Promo.PreferredWidth(S(380));
    Promo.SetBounds(r - Promo.Width, 0, Promo.Width, h);
    r := Promo.Left - S(10);
  end
  else
    Dec(r, S(12));
  w := Min(Usage.PreferredWidth, Max(S(160), r - S(420)));
  Usage.SetBounds(r - w, 0, w, h);
  LblStatus.SetBounds(BtnMonitor.Left + BtnMonitor.Width + S(12), (h - LblStatus.Canvas.TextHeight('Ag')) div 2,
    Max(S(100), Usage.Left - S(16) - (BtnMonitor.Left + BtnMonitor.Width + S(12))), LblStatus.Canvas.TextHeight('Ag') + S(2));
end;

procedure TMainForm.TimerTick(Sender: TObject);
var
  v: Integer;
  ev: string;
  bgDone: Boolean;
  bt: TBgTask;
begin
  Inc(FTick);
  UpdateSelBar;
  // lần lưu dữ liệu vừa rồi không ghi được (ổ đầy…) → báo (tối đa 15 phút / lần)
  if (StoreSaveErrorAt > FSaveErrSeen) and (StoreSaveError <> '') then
  begin
    FSaveErrSeen := StoreSaveErrorAt;
    ShowWriteError(StoreSaveError);
  end;
  TabBar.Sync;
  SyncOptBar;   // đổi thẻ bằng mã (Pages.ActivePage := …) không gọi OnChange
  if YtqVersion <> FYtqVer then
    ShowYtq;   // bộ đếm tải lên YouTube vừa có số mới (luồng nền / sau khi tải lên)
  // video chờ tự tải lên lại (hết hạn mức YouTube) / tới giờ Lịch đăng – 10 giây sau khi mở rồi mỗi phút (đọc Lịch sử)
  if (FTick mod 120 = 20) and (JobMgr.QueueDueUploads > 0) then
    RefreshQueue;
  if (FTick mod 600 = 0) and (Length(YtAccounts) > 0) then
    YtqRefreshAsync;
  if FTick mod 3600 = 60 then
    YtViewsCheckAsync;
  // Thư mục nóng: mỗi 30 giây (file phải đứng yên qua 2 lần quét mới nhận)
  if (FTick mod 60 = 30) and (Store.Settings.HotDir <> '') and (HotScan > 0) then
    RefreshQueue;
  // Lịch sử lớn: chuyển bản ghi cũ (file đã không còn) sang file lưu trữ – 10 phút sau khi mở rồi mỗi ngày
  if FTick mod 172800 = 1200 then
    HistRotateAsync;
  // Tự dọn ổ đĩa: 2 phút sau khi mở rồi mỗi 6 giờ (luồng nền)
  // … hoặc ngay khi ổ đầy làm lỡ live / chặn việc (JobMgr.RequestClean)
  if ((FTick mod 43200 = 240) or JobMgr.CleanReq) and not CleanBusy and (Store.Settings.CleanMode <> CLEAN_OFF) then
  begin
    JobMgr.CleanReq := False;
    TCleanThread.Create(CleanCfgOf(Store.Settings), nil, @CleanLog);
  end;   // lượt xem 24 giờ / 7 ngày sau khi đăng – 30 giây sau khi mở rồi mỗi 30 phút   // 5 phút hỏi lại – máy khác cùng khoá có thể vừa tải lên
  ProcProbeTick;
  if FLibScan <> nil then
    LibPoll;
  if FLibMover <> nil then
    LibMovePoll;
  // ảnh bìa Thư viện mới tạo xong → vẽ lại thẻ (mỗi 2 giây)
  if (FLibThumbs <> nil) and (FTick mod 4 = 0) and (FLibThumbs.Made <> FLibThumbMade) then
  begin
    FLibThumbMade := FLibThumbs.Made;
    if FLibList.Visible and (Pages.ActivePage = TsLibrary) then
      LibCards;
  end;
  if Store.Settings.ClipWatch and (FTick mod 2 = 0) then
  begin
    CheckClipboard;
    ClipExpandPoll;
    if ClipNotes.Count > 0 then
      ClipNotes.Prune(@ClipIsDone);   // link đã vào Hàng đợi / đã tải, hoặc quá 1 giờ → ẩn thẻ
  end;
  // hộp thư inbox (link từ extension trình duyệt, mở app lần 2) – mỗi giây; trạng thái Hàng đợi cho popup extension – mỗi 2 giây
  if FTick mod 2 = 1 then
    InboxPoll;
  if FTick mod 4 = 3 then
    QueueStatusSave;
  v := JobMgr.Version;
  if v <> FLastVer then
  begin
    FLastVer := v;
    if Pages.ActivePage = TsQueue then
      RefreshQueue;
    for ev in JobMgr.PopEvents do
    begin
      // hết hạn mức YouTube (video giữ lại, chờ tự tải lên) – luôn báo, kể cả khi tắt thông báo live
      if Copy(ev, 1, Length('⏸')) = '⏸' then
      begin
        Tray.BalloonTitle := AppName;
        Tray.BalloonHint := ev;
        Tray.ShowBalloonHint;
        RefreshHistory;
      end
      else
        Notify(AppName, ev);
      if Pos('YouTube', ev) > 0 then
        RefreshHistory;
    end;
  end
  else if (FTick mod 2 = 0) and (Pages.ActivePage = TsQueue) then
    RefreshQueue;   // cập nhật thời gian chạy
  // danh sách đang ẩn thì không vẽ lại (đổi thẻ sẽ làm mới ngay – PagesChange)
  if FTick mod 4 = 0 then
  begin
    if Pages.ActivePage = TsChannels then
      RefreshChannels;
    RefreshStatus;
  end;
  PollUpdate;
  // TVA_SCROLL=<px>: cuộn trang Cài đặt khi chụp ảnh (VD xem mục Telegram) – sau khi cửa sổ đã hiện
  if (FTick = 3) and (GetEnvironmentVariable('TVA_SCROLL') <> '') and (SetNav.ActivePage <> nil) then
    TScrollBox(SetNav.ActivePage.Controls[0]).VertScrollBar.Position := StrToIntDef(GetEnvironmentVariable('TVA_SCROLL'), 0);
  if (LblMcp <> nil) and (Pages.ActivePage = TsSettings) then
  begin
    LblMcp.Caption := _('Trên máy này: ') + McpLocalStatus + IfThen(ProActive, '', ' · ' + _('cần PRO'));
    LblMcpRemote.Caption := _('Từ xa: ') + McpRemoteStatus;
    if (FTick mod 10 = 0) and (SetNav.ActivePage = TPanel(SetPages[6].Parent)) then
      McpCliRefresh;   // chỉ khi đang xem trang Trợ lý AI (đọc ~10 file cấu hình, có file vài MB)
  end;
  if (LblTg <> nil) and (Pages.ActivePage = TsSettings) then
  begin
    LblTg.Caption := _('Trạng thái: ') + TelegramStatus;
    if ETgChats.Focused then
      ; // đang sửa – không ghi đè
  end;
  // kiểm tra bản mới của app: 15 giây sau khi mở, tối đa 1 lần / ngày (TVA_DATA = dữ liệu thử → bỏ qua)
  if (FTick = 30) and Store.Settings.UpdateCheck and (Now - Store.Settings.LastUpdateCheck >= 1) and
    (GetEnvironmentVariable('TVA_DATA') = '') then
    StartUpdCheck(False);
  // cập nhật yt-dlp tự động theo lịch (mỗi ngày / mỗi tuần): kiểm tra mỗi phút, bắt đầu từ 60 giây sau khi mở
  if (FTick >= 120) and (FTick mod 120 = 0) and Store.Settings.AutoUpdateTools and (FBg = nil) and
    (Now - Store.Settings.LastToolUpdate >= Store.Settings.UpdateDays - 0.02) and ToolsReady then
  begin
    Store.Lock;
    Store.Settings.LastToolUpdate := Now;
    Store.Unlock;
    Store.Save;
    StartBg(2);
  end;
  // việc nền xong
  if (FBg <> nil) then
  begin
    JobMgr.Lock;
    try
      if FBg.Log.Count > 0 then
      begin
        MemoLog.Lines.AddStrings(FBg.Log);
        FBg.Log.Clear;
      end;
    finally
      JobMgr.Unlock;
    end;
    bgDone := FBg.Finished;
    if bgDone then
    begin
      // nhả FBg trước khi mở hộp thoại: Timer vẫn chạy trong lúc hộp thoại mở – không thì mỗi nhịp lại mở thêm một hộp
      bt := FBg;
      FBg := nil;
      try
        case bt.Kind of
          1, 2: StartBg(4);
          3: begin
               RefreshAccounts;
               if not bt.Ok then
                 MessageDlg(AppName, bt.Text, mtWarning, [mbOK], 0)
               else
                 Notify(AppName, bt.Text);
             end;
          5: begin
               YtqGoogleReset;
               YtqRefreshAsync;
               if not bt.Ok then
                 MessageDlg(AppName, bt.Text, mtWarning, [mbOK], 0)
               else
                 Notify(AppName, bt.Text);
               ShowYtq;
             end;
          6: ShowSubs;
          4: begin
               LblTools.Caption := bt.Text;
               LblTools.Font.Color := IfThen(bt.Ok, ClrOk, ClrDanger);
             end;
        end;
      finally
        bt.Free;
      end;
      if FBg <> nil then
        Exit;
    end;
  end;
  // thẻ Lịch sử: chỉ vẽ lại khi history.jsonl đổi (không nháy danh sách mỗi 5 giây)
  if (Pages.ActivePage = TsHistory) and (FTick mod 4 = 0) then
    RefreshHistoryIfChanged;
  // Lịch đăng: cả khi thẻ không mở – giữ số chờ đăng trên thẻ (chỉ đọc lại khi history.jsonl đổi / mỗi phút)
  if FTick mod 4 = 0 then
    RefreshSched;
  if FRelivePending and not FReliveQueued and CanRebuild then
    QueueRelive;   // hộp thoại đã đóng → áp dụng ngôn ngữ / cỡ chữ đã hoãn
  if (FReliveSteps = nil) or (FReliveSteps.Count > 0) or (FReliveAt > 0) then
    ReliveTestTick;
end;

procedure TMainForm.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
var
  live: Integer;
  err: string;
begin
  if (not FQuitting) and Store.Settings.MinimizeToTray then
  begin
    CanClose := False;
    Hide;
    Notify(AppName, _('tVideoAuto vẫn chạy nền ở khay hệ thống – theo dõi kênh & ghi live. Chuột phải biểu tượng để thoát.'));
    Exit;
  end;
  live := JobMgr.CountLive;
  if (live > 0) and (FMoveExe = '') then   // Di chuyển… đã hỏi trước
    CanClose := MessageDlg(AppName, Format(_('Đang ghi %d livestream. Thoát sẽ dừng ghi (phần đã ghi vẫn được lưu). Thoát?'),
      [live]), mtConfirmation, [mbYes, mbNo], 0) = mrYes
  else
    CanClose := True;
  if not CanClose then
  begin
    FQuitting := False;
    FRelaunch := False;
    FApplyZip := '';
  end
  else
  begin
    Timer.Enabled := False;
    Screen.Cursor := crHourGlass;
    StopTelegram;
    StopMcp;
    StopMonitor;
    JobMgr.StopAll(20000);
    Screen.Cursor := crDefault;
    Store.Save;
    // đang kiểm tra / tải bản mới: không chờ (tải dở bị bỏ, lần cập nhật sau dọn file tạm)
    if (FUpd <> nil) and FUpd.Finished then
      FreeAndNil(FUpd);
    if FApplyZip <> '' then
      if not ApplyUpdate(FApplyZip, err) then
      begin
        MessageDlg(AppName, Format(_('Cài bản mới không thành công: %s'), [err]) + LineEnding + LineEnding +
          _('tVideoAuto sẽ mở lại bản đang dùng. Bạn có thể tải bản mới từ trang phát hành.'), mtWarning, [mbOK], 0);
        OpenInShell(ReleasesUrl);
      end;
    if FRelaunch then
      RelaunchSelf;
    // Di chuyển… chính app: mở bản ở chỗ mới (chờ phiên này thoát hẳn rồi mới nhận khoá 1 phiên)
    if FMoveExe <> '' then
      try
        with TProcess.Create(nil) do
        try
          Executable := FMoveExe;
          Parameters.Add('--moved-from');
          Parameters.Add(FMoveOld);
          Options := [];
          Execute;
        finally
          Free;
        end;
      except
        on E: Exception do
          MessageDlg(AppName, Format(_('Đã chép sang %s nhưng không mở được app ở đó: %s'), [ExtractFilePath(FMoveExe), E.Message]),
            mtWarning, [mbOK], 0);
      end;
  end;
end;

procedure TMainForm.FormDestroy(Sender: TObject);
var
  i: Integer;
  sr: TSearchRec;
begin
  FreeAndNil(FReliveSteps);
  if FPvThumb <> nil then
  begin
    FPvThumb.WaitFor;
    FreeAndNil(FPvThumb);
  end;
  if FPvTrial <> nil then
  begin
    FPvTrial.WaitFor;
    FreeAndNil(FPvTrial);
  end;
  // kết quả Phát thử 6 giây (thư mục tạm, tên có PID) – xoá khi đóng app
  if FindFirst(IncludeTrailingPathDelimiter(GetTempDir) + Format('tva-trial-%d-*', [GetProcessID]), faAnyFile, sr) = 0 then
  try
    repeat
      DeleteFile(IncludeTrailingPathDelimiter(GetTempDir) + sr.Name);
    until FindNext(sr) <> 0;
  finally
    FindClose(sr);
  end;
  FreeAndNil(FPvEd);
  FreeAndNil(FPvOuts);
  FreeAndNil(FHistKeyIds);
  FreeAndNil(FPvImgs);
  FreeAndNil(FPvCommon);
  if FClipExp <> nil then
  begin
    for i := 0 to FClipExp.Count - 1 do
    begin
      TExpandThread(FClipExp[i]).WaitFor;   // curl tự dừng sau tối đa 10 giây
      TExpandThread(FClipExp[i]).Free;
    end;
    FreeAndNil(FClipExp);
  end;
  FreeAndNil(FHistKeys);
  FreeAndNil(FLibThumbs);
  FreeAndNil(FLibGroups);
  if FLibMover <> nil then
  begin
    FLibMover.Cancel;
    FLibMover.WaitFor;
    FreeAndNil(FLibMover);
  end;
  if FLibScan <> nil then
  begin
    FLibScan.Cancel;
    FLibScan.WaitFor;
    FreeAndNil(FLibScan);
  end;
  FreeAndNil(FLibHist);
  if FProbe <> nil then
  begin
    FProbe.WaitFor;
    FreeAndNil(FProbe);
  end;
  if FBg <> nil then
  begin
    // việc nền còn chạy (chờ đăng nhập Google tới 5 phút, tải công cụ / mô hình lớn): không chờ khi thoát –
    // tiến trình kết thúc sẽ dừng luồng; không giải phóng đối tượng luồng vẫn đang dùng
    if FBg.Finished then
      FreeAndNil(FBg)
    else
      FBg := nil;
  end;
end;

procedure TMainForm.GoClick(Sender: TObject);
var
  ln: string;
  n: Integer;
begin
  n := 0;
  for ln in string(EUrl.Text).Split([#10, #13, ' ']) do
    if Pos('://', ln) > 0 then
      Inc(n);
  // từ 2 link trở lên → hộp Tải nhiều link (xem trước, bỏ trùng / đã tải)
  if n >= 2 then
  begin
    OpenBulk(EUrl.Text);
    Exit;
  end;
  for ln in string(EUrl.Text).Split([#10, #13, ' ']) do
    if Pos('://', ln) > 0 then
      JobMgr.AddUrl(Trim(ln), jkVideo, CurQuality, CurRuleName);
  if n = 0 then
  begin
    MessageDlg(AppName, _('Dán link video (bắt đầu bằng https://).'), mtInformation, [mbOK], 0);
    Exit;
  end;
  EUrl.Text := '';
  Pages.ActivePage := TsQueue;
  JobMgr.Tick;
end;

procedure TMainForm.AllClick(Sender: TObject);
var
  ln: string;
begin
  ln := Trim(EUrl.Text);
  if Pos('://', ln) = 0 then
  begin
    MessageDlg(AppName, _('Dán link kênh hoặc playlist rồi bấm nút này để tải toàn bộ.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  JobMgr.AddUrl(ln, jkPlaylist, CurQuality, CurRuleName);
  EUrl.Text := '';
  Pages.ActivePage := TsQueue;
  JobMgr.Tick;
end;

procedure TMainForm.BuildQueueImages;

  function Dots(w, h, d: Integer): TImageList;
  var
    bmp: TBitmap;
    i: Integer;
    c: TColor;
  begin
    Result := TImageList.Create(Self);
    Result.Width := w;
    Result.Height := h;
    for i := 0 to 5 do
    begin
      case i of
        0: c := ClrPrimary;
        1: c := HexToColor(HexLive);
        2: c := ClrWarn;
        3: c := ClrOk;
        4: c := ClrDanger;
      else
        c := ClrMuted;
      end;
      bmp := TBitmap.Create;
      try
        bmp.SetSize(w, h);
        bmp.Canvas.Brush.Color := clFuchsia;
        bmp.Canvas.FillRect(0, 0, w, h);
        bmp.Canvas.Brush.Color := c;
        bmp.Canvas.Pen.Color := c;
        bmp.Canvas.Ellipse((w - d) div 2, (h - d) div 2, (w - d) div 2 + d, (h - d) div 2 + d);
        Result.AddMasked(bmp, clFuchsia);
      finally
        bmp.Free;
      end;
    end;
  end;

var
  bmp: TBitmap;
  w, h: Integer;
begin
  // chấm trạng thái: 0 đang tải · 1 đang ghi live · 2 chờ · 3 xong · 4 lỗi · 5 dừng / bỏ qua
  QueueImages := Dots(S(22), S(34), S(10));      // chi tiết: dòng cao, dễ bấm
  QueueImagesSm := Dots(S(16), S(20), S(8));     // rút gọn
  // ảnh bìa 16:9; ô 0 = chưa có ảnh
  w := S(128);
  h := S(72);
  ThumbImages := TImageList.Create(Self);
  ThumbImages.Width := w;
  ThumbImages.Height := h;
  bmp := TBitmap.Create;
  try
    bmp.SetSize(w, h);
    bmp.Canvas.Brush.Color := ClrSoft;
    bmp.Canvas.FillRect(0, 0, w, h);
    bmp.Canvas.Brush.Color := ClrLine;
    bmp.Canvas.Pen.Color := ClrLine;
    bmp.Canvas.Polygon([Point(w div 2 - S(10), h div 2 - S(13)), Point(w div 2 + S(14), h div 2),
      Point(w div 2 - S(10), h div 2 + S(13))]);
    ThumbImages.Add(bmp, nil);
  finally
    bmp.Free;
  end;
  FreeAndNil(FThumbIdx);   // dựng lại giao diện: danh sách ảnh mới → vị trí cũ không còn đúng
  FThumbIdx := TStringList.Create;
  FThumbIdx.Sorted := True;
end;

function TMainForm.ThumbIndex(const FN: string): Integer;
var
  png: TPortableNetworkGraphic;
  bmp: TBitmap;
  k: Integer;
begin
  Result := 0;
  if FN = '' then
    Exit;
  k := FThumbIdx.IndexOf(FN);   // đã nạp → không hỏi ổ đĩa nữa
  if k >= 0 then
    Exit(PtrInt(FThumbIdx.Objects[k]));
  // không hỏi ổ mỗi lần làm mới: kết quả đã biết của luồng kiểm tra nền (chưa biết → thử nạp, lỗi thì lần sau thử lại)
  if not FileExistsCached(FN) then
    Exit;
  png := TPortableNetworkGraphic.Create;
  bmp := TBitmap.Create;
  try
    try
      png.LoadFromFile(FN);
      bmp.SetSize(ThumbImages.Width, ThumbImages.Height);
      bmp.Canvas.StretchDraw(Rect(0, 0, bmp.Width, bmp.Height), png);
      Result := ThumbImages.Add(bmp, nil);
    except
      Exit(0);   // chưa có / đang ghi dở (ảnh bìa vừa tải) – không nhớ lỗi, lần sau nạp lại
    end;
  finally
    bmp.Free;
    png.Free;
  end;
  FThumbIdx.AddObject(FN, TObject(PtrInt(Result)));
end;

function TProcItem.Size: Int64;
begin
  if SizeB = 0 then   // 0 = chưa đọc (đối tượng mới); file rỗng thật thì đọc lại – không đáng kể
    SizeB := FileSizeOf(Path);
  Result := SizeB;
end;

{ kiểu xem hàng đợi: 0 chi tiết (dòng cao + chấm trạng thái) · 1 rút gọn (ít cột, dòng thấp) · 2 ảnh bìa }
procedure TMainForm.ApplyQueueView;
const
  CompactHide = [1, 6, 7];    // Loại · Tốc độ · Thời gian
var
  v, i: Integer;
begin
  // 0 thẻ (mặc định) · 1 bảng rút gọn · 2 bảng chi tiết
  v := EnsureRange(Store.Settings.QueueView, 0, 2);
  FJobList.Visible := v = 0;
  LvQueue.Visible := v <> 0;
  LvQueue.Parent.Visible := v <> 0;   // khung bọc bảng (WrapBox)
  LvQueue.Items.BeginUpdate;
  try
    LvQueue.Items.Clear;
    case v of
      1: LvQueue.SmallImages := QueueImagesSm;
    else
      LvQueue.SmallImages := QueueImages;
    end;
    for i := 0 to LvQueue.Columns.Count - 1 do
      if (i >= QFIRST_EXTRA) and (Pos(',' + QExtraCols[i - QFIRST_EXTRA] + ',', ',' + Store.Settings.QueueCols + ',') = 0) then
        LvQueue.Columns[i].Width := 0
      else if (v = 1) and (i in CompactHide) then
        LvQueue.Columns[i].Width := 0
      else
        LvQueue.Columns[i].Width := FQColW[i];
    if v = 1 then
      LvQueue.Font.Size := FS(9)
    else
      LvQueue.Font.Size := FS(10);
  finally
    LvQueue.Items.EndUpdate;
  end;
  for i := 0 to 2 do
    ViewMenu.Items[i].Checked := i = v;
  for i := 0 to High(QExtraCols) do
    ViewMenu.Items[4 + i].Checked := Pos(',' + QExtraCols[i] + ',', ',' + Store.Settings.QueueCols + ',') > 0;
  BtnView.Caption := _('Kiểu xem') + ': ' + StripHotkey(ViewMenu.Items[v].Caption);
  BarResize(BtnView.Parent);
  RefreshQueue;
end;

procedure TMainForm.ViewClick(Sender: TObject);
var
  p: TPoint;
begin
  p := BtnView.ClientToScreen(Point(0, BtnView.Height));
  ViewMenu.PopUp(p.X, p.Y);
end;

procedure TMainForm.ViewPick(Sender: TObject);
begin
  Store.Lock;
  Store.Settings.QueueView := (Sender as TMenuItem).Tag;
  Store.Unlock;
  Store.Save;
  ApplyQueueView;
end;

procedure TMainForm.ColToggle(Sender: TObject);
var
  k, i: Integer;
  cols: string;
  on_: Boolean;
begin
  k := (Sender as TMenuItem).Tag;
  cols := '';
  for i := 0 to High(QExtraCols) do
  begin
    on_ := Pos(',' + QExtraCols[i] + ',', ',' + Store.Settings.QueueCols + ',') > 0;
    if i = k then
      on_ := not on_;
    if on_ then
      cols := cols + IfThen(cols <> '', ',', '') + QExtraCols[i];
  end;
  Store.Lock;
  Store.Settings.QueueCols := cols;
  Store.Unlock;
  Store.Save;
  ApplyQueueView;
end;

procedure TMainForm.ChipClick(Sender: TObject);
begin
  FQFilter := (Sender as TTvaButton).Tag;
  // đổi bộ lọc → dựng lại cả danh sách (giữ thứ tự mới nhất ở trên)
  LvQueue.Items.BeginUpdate;
  try
    LvQueue.Items.Clear;
  finally
    LvQueue.Items.EndUpdate;
  end;
  RefreshQueue;
end;

procedure TMainForm.FilterResize(Sender: TObject);
var
  k, x: Integer;
begin
  x := S(10);
  for k := 0 to High(FChips) do
  begin
    FChips[k].FitWidth;
    FChips[k].SetBounds(x, S(2), FChips[k].Width, S(28));
    Inc(x, FChips[k].Width + S(6));
  end;
end;

procedure TMainForm.ErrResize(Sender: TObject);
var
  x, k: Integer;
begin
  x := ErrBar.ClientWidth - S(10);
  for k := High(FErrBtns) downto 0 do
  begin
    Dec(x, FErrBtns[k].Width);
    FErrBtns[k].SetBounds(x, (ErrBar.Height - S(34)) div 2, FErrBtns[k].Width, S(34));
    Dec(x, S(6));
  end;
  LblErr.SetBounds(S(14), S(6), Max(S(100), x - S(24)), ErrBar.Height - S(12));
end;

{ dải lỗi: đúng một mục lỗi đang chọn → hiện lý do + Thử lại / Nhật ký / Sao chép lỗi }
procedure TMainForm.UpdateErrBar;
var
  j: TJob;
  e: string;
  vis: Boolean;
begin
  if ErrBar = nil then
    Exit;
  j := nil;
  if LvQueue.Visible and (LvQueue.SelCount = 1) then
    j := SelJob;
  e := '';
  if j <> nil then
  begin
    JobMgr.Lock;
    try
      if (JobMgr.Jobs.IndexOf(j) >= 0) and (j.State = jsFailed) and (j.HoldAt = 0) then   // thẻ chờ đăng lại: không bật thanh lỗi đỏ
      begin
        e := IfThen(j.Error <> '', JobErrText(j), _('Lỗi không rõ – xem Nhật ký.'));
        // đã dịch → kèm dòng gốc (để tra cứu / gửi hỗ trợ)
        if (j.Error <> '') and (e <> j.Error) then
          e := e + LineEnding + _('Chi tiết: ') + j.Error;
      end;
    finally
      JobMgr.Unlock;
    end;
  end;
  vis := e <> '';
  if vis and (LblErr.Caption <> e) then
    LblErr.Caption := e;
  if ErrBar.Visible <> vis then
  begin
    ErrBar.Visible := vis;
    if vis then
      ErrResize(ErrBar);
  end;
end;

procedure TMainForm.QSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  UpdateErrBar;
end;

procedure TMainForm.RowAction(Sender: TObject; AId: Integer; Act: TRowAction);
var
  j: TJob;
  f, t: string;
begin
  case Act of
    raStop: JobMgr.Stop(AId);
    raRetry:
      begin
        JobMgr.Retry(AId);
        JobMgr.Tick;
      end;
    raOpen:
      begin
        JobMgr.Lock;
        try
          j := JobMgr.ById(AId);
        finally
          JobMgr.Unlock;
        end;
        OpenJobFile(j);
      end;
    // nút nhỏ trên thẻ: thẻ đó đã được chọn riêng → dùng chung thao tác của menu
    raPrio: QPrio(nil);
    raDir: QOpenDir(nil);
    raLog: QLog(nil);
    raBrowser: QBrowser(nil);
    raCopy: QCopyLink(nil);
    raDelete: QDelete(nil);
    raWatch: QWatch(nil);
    raCut: QCut(nil);
    raHighlight:
      begin
        JobMgr.Lock;
        try
          j := JobMgr.ById(AId);
          if (j <> nil) and (j.Files.Count > 0) then
          begin
            f := j.Files[0];
            t := j.Title;
          end
          else
            f := '';
        finally
          JobMgr.Unlock;
        end;
        if f <> '' then
          PvOpenCut(f);
      end;
    raResume: QResume(nil);
    raYouTube: QYouTube(nil);
  end;
  RefreshQueue;
end;

{ khóa nhận biết kênh đã theo dõi: id / link / nền tảng + @tên – chụp trước khi khóa JobMgr (thứ tự khóa Store → JobMgr) }
function WatchKeys: TStringList;
var
  i: Integer;
  c: TChannel;
  hk, uk: string;
begin
  Result := TStringList.Create;
  Result.Sorted := True;
  Result.Duplicates := dupIgnore;
  Store.Lock;
  try
    for i := 0 to Store.Channels.Count - 1 do
    begin
      c := Store.Channel(i);
      Result.Add('id:' + c.Id);
      ChannelKeysOf(c.Platform, c.Url, c.Handle, hk, uk);
      if uk <> '' then
        Result.Add('u:' + uk);
      if hk <> '' then
        Result.Add('h:' + hk);
    end;
  finally
    Store.Unlock;
  end;
end;

{ video này có nên hiện "Theo dõi kênh này"? – không khi kênh đã có trong Kênh theo dõi }
function CanWatchJob(j: TJob; K: TStringList): Boolean;
var
  u, hk, uk: string;
begin
  Result := False;
  if (j.Kind in [jkProcess, jkUpload]) or (Pos('://', j.Url) = 0) then
    Exit;
  if (j.ChannelId <> '') and (K.IndexOf('id:' + j.ChannelId) >= 0) then
    Exit;
  u := j.ChannelUrl;
  if u = '' then
    u := j.Url;
  ChannelKeysOf(DetectPlatform(u), u, '', hk, uk);
  if ((uk <> '') and (K.IndexOf('u:' + uk) >= 0)) or ((hk <> '') and (K.IndexOf('h:' + hk) >= 0)) then
    Exit;
  Result := True;
end;

{ menu hàng đợi: ẩn "Theo dõi kênh này" khi kênh đã được theo dõi }
procedure TMainForm.QueuePopup(Sender: TObject);
var
  j: TJob;
  k, h: TStringList;
begin
  k := WatchKeys;
  h := HeldChannels;
  try
    j := SelJob;
    JobMgr.Lock;
    try
      // 5 Mở video trên YouTube (đã tải lên) · 10 Cắt (live đang ghi) · 11 Tiếp tục theo dõi (kênh đang tạm hoãn) · 12 Theo dõi kênh này
      QueueMenu.Items[5].Visible := (j <> nil) and ((j.Upload <> '') or (j.Links <> ''));
      QueueMenu.Items[10].Visible := (j <> nil) and (j.Kind = jkLive) and (j.State in [jsRunning, jsWaiting]) and not j.StopReq;
      QueueMenu.Items[11].Visible := (j <> nil) and IsHeldJob(j, h);
      QueueMenu.Items[12].Visible := (j = nil) or CanWatchJob(j, k);
    finally
      JobMgr.Unlock;
    end;
  finally
    k.Free;
    h.Free;
  end;
end;

{ chụp các việc (lọc theo chip) thành thẻ – mới nhất ở trên }
procedure TMainForm.BuildCards(var Cnt: array of Integer);
var
  ord: TJobArray;
  rows: TJobRows;
  r: TJobRow;
  j: TJob;
  i, k: Integer;
  info, b: string;
  el: Int64;
  wk, held: TStringList;

  procedure Add(const T: string);
  begin
    if T <> '' then
      info := info + IfThen(info <> '', '  ·  ', '') + T;
  end;

begin
  rows := nil;
  wk := WatchKeys;
  held := HeldChannels;
  JobMgr.Lock;
  try
    ord := QueueOrdered;
    for i := 0 to High(ord) do
    begin
      j := ord[i];
      for k := 0 to High(Cnt) do
        if InFilter(j, k) then
          Inc(Cnt[k]);
      if not InFilter(j, FQFilter) then
        Continue;
      r := Default(TJobRow);
      r.Id := j.Id;
      r.Kind := j.Kind;
      r.State := j.State;
      r.Live := j.Kind = jkLive;
      r.Title := j.Title;
      r.KindHint := j.KindText + IfThen(j.Auto, ' · ' + _('tự động (theo dõi kênh)'), '');
      r.StateText := j.StateText;
      r.Pct := IfThen(j.State = jsDone, 100.0, j.Pct);
      r.Thumb := ThumbIndex(j.ThumbFile);
      r.CanWatch := CanWatchJob(j, wk);
      r.CanCut := (j.Kind = jkLive) and (j.State in [jsRunning, jsWaiting]) and not j.StopReq;
      r.CanHl := (j.Kind = jkLive) and (j.State = jsDone) and (j.Files.Count > 0) and FileExistsCached(j.Files[0]);   // không chạm ổ đĩa trong lúc giữ khoá (ổ mạng rớt → đơ)
      r.Held := IsHeldJob(j, held);
      r.YouTube := (j.Upload <> '') or (j.Links <> '');
      r.UpCap := PostedCap(j.UploadYt, j.Links);
      r.NoFile := (j.Files.Count = 0) or not FileExistsCached(j.Files[j.Files.Count - 1]);
      // nhãn: định dạng · dung lượng · tự động
      b := JobFormat(j);
      // live đang ghi: dung lượng hiện ở dòng thông tin, cạnh thời lượng
      if j.Active and ((j.Kind = jkLive) or (j.Total <= 0)) and (j.Bytes > 0) then
      else if j.Bytes > 0 then
        b := b + '|' + HumanBytes(j.Bytes)
      else if j.Total > 0 then
        b := b + '|' + HumanBytes(j.Total);
      if j.Auto then
        b := b + '|' + _('tự động');
      if (j.UploadYt <> '') or (j.Links <> '') then
        b := b + '|' + Format(_('Đã lên %s'), [PostedNames(j.UploadYt, j.Links)])
      else if j.Upload <> '' then
        b := b + '|' + _('Đã lên YouTube');
      r.Badges := b;
      // dòng thông tin
      info := '';
      Add(j.ChannelName);
      if (j.Kind = jkPlaylist) and (j.Count > 0) then
        Add(Format(_('%d/%d video'), [j.Done, j.Count]));
      if j.State in [jsRunning, jsUploading] then
      begin
        if (j.Total > 0) and (j.Kind <> jkLive) then
          Add(HumanBytes(j.Bytes) + ' / ' + HumanBytes(j.Total));
        if (j.Eta > 0) and (j.Kind <> jkLive) then
          Add(Format(_('còn %s'), [HumanDuration(j.Eta)]));
        r.Right := FmtSpeed(j.Speed);
      end;
      if j.Started > 0 then
      begin
        if j.Finished > 0 then
          el := SecondsBetween(j.Finished, j.Started)
        else
          el := SecondsBetween(Now, j.Started);
        // thời lượng đã tải / ghi + dung lượng file hiện tại
        if (j.Kind = jkLive) or (j.Finished > 0) then
          Add(HumanDuration(el) + IfThen((j.Bytes > 0) and (j.Kind = jkLive), '  ·  ' + HumanBytes(j.Bytes), ''))
        else if (j.State in [jsRunning, jsUploading]) and (j.Total <= 0) and (j.Bytes > 0) then
          Add(HumanDuration(el) + '  ·  ' + HumanBytes(j.Bytes));
      end;
      if r.Held then
        Add(_('Đã tạm hoãn ghi live kênh này – tự theo dõi lại khi phiên live kết thúc'));
      if (j.Error = '') and (j.Msg <> '') then
        Add(j.Msg)
      else if (j.Error = '') and (j.State = jsDone) then
      begin
        if (j.Upload <> '') and (j.PostTitle <> '') then
          Add(Format(_('Đã đăng: “%s”'), [j.PostTitle]))
        else if j.Upload <> '' then
          Add(j.Upload)
        else if j.Files.Count > 0 then
          Add(ExtractFileName(j.Files[j.Files.Count - 1]));
      end;
      if (j.PostTitle <> '') and (j.State in [jsFailed, jsStopped]) then
        Add(Format(_('Tiêu đề đăng: “%s”'), [j.PostTitle]));
      r.Info := info;
      if (j.HoldAt > 0) and not j.Active then
      begin
        // nơi đăng giới hạn / hết hạn mức: app tự đăng lại – cam, không phải lỗi
        r.Hold := True;
        if j.State = jsFailed then
          r.Tint := ClrWarn;
        r.Err := Format(_('Tự đăng lại lúc %s'), [IfThen(DateOf(j.HoldAt) = Date, FormatDateTime('hh":"nn', j.HoldAt),
          FormatDateTime('hh":"nn dd"/"mm', j.HoldAt))]) + IfThen(j.Error <> '', ' · ' + JobErrText(j), '');
        r.ErrHint := j.Error;
      end
      else if (j.Error <> '') and not j.Active then
      begin
        r.Err := JobErrText(j) + RetryNote(j);
        r.ErrHint := j.Error;
      end;
      rows := Concat(rows, [r]);
    end;
  finally
    JobMgr.Unlock;
    wk.Free;
    held.Free;
  end;
  FJobList.SetRows(rows);
end;

function TMainForm.SelJobIds: TIntArr;
var
  k: Integer;
  j: TJob;
begin
  Result := nil;
  if FJobList.Visible then
  begin
    for k in FJobList.SelectedIds do
      Result := Concat(Result, [k]);
    Exit;
  end;
  JobMgr.Lock;
  try
    for k := 0 to LvQueue.Items.Count - 1 do
      if LvQueue.Items[k].Selected then
      begin
        j := TJob(LvQueue.Items[k].Data);
        if (j <> nil) and (JobMgr.Jobs.IndexOf(j) >= 0) then
          Result := Concat(Result, [j.Id]);
      end;
  finally
    JobMgr.Unlock;
  end;
end;

procedure TMainForm.QPrio(Sender: TObject);
var
  id, n: Integer;
begin
  n := 0;
  for id in SelJobIds do
    if JobMgr.Prioritize(id) then
      Inc(n);
  if n = 0 then
    LblStatus.Caption := _('Chọn mục đang chờ / đã dừng / lỗi để tải ngay.');
  RefreshQueue;
end;

procedure TMainForm.QCopyErr(Sender: TObject);
begin
  if LblErr.Caption <> '' then
    Clipboard.AsText := LblErr.Caption;
end;

function TMainForm.MkMenu(const Items: array of string; const Icons: array of TNotifyEvent): TPopupMenu;
var
  i: Integer;
  mi: TMenuItem;
begin
  Result := TTvaPopup.Create(Self);
  for i := 0 to High(Items) do
  begin
    mi := TMenuItem.Create(Result);
    mi.Caption := Items[i];
    if i <= High(Icons) then
      mi.OnClick := Icons[i];
    Result.Items.Add(mi);
  end;
end;

{ gắn biểu tượng Lucide cho từng mục theo vị trí ('' = không có, bỏ qua dòng '-') }
procedure TMainForm.MenuIcons(M: TPopupMenu; const Names: array of string);
var
  i: Integer;
begin
  if M is TTvaPopup then
  begin
    TTvaPopup(M).SetIcons(Names);
    Exit;
  end;
  if M.Images = nil then
    M.Images := MakeImageList(M, 16);
  for i := 0 to Min(High(Names), M.Items.Count - 1) do
    if Names[i] <> '' then
      M.Items[i].ImageIndex := AddIconToList(M.Images, Names[i], 'D');
end;

{ chuột phải vào một dòng chưa chọn → chọn dòng đó trước khi hiện menu }
procedure TMainForm.ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  lv: TListView;
  it: TListItem;
begin
  if Button <> mbRight then
    Exit;
  lv := Sender as TListView;
  it := lv.GetItemAt(X, Y);
  if (it <> nil) and not it.Selected then
  begin
    if lv.MultiSelect then
      lv.ClearSelection;
    it.Selected := True;
    it.Focused := True;
  end;
end;

procedure TMainForm.QCopyLink(Sender: TObject);
var
  id: Integer;
  j: TJob;
  t: string;
begin
  // chọn nhiều mục → mỗi link một dòng
  t := '';
  JobMgr.Lock;
  try
    for id in SelJobIds do
    begin
      j := JobMgr.ById(id);
      if (j <> nil) and (Pos('://', j.Url) > 0) then
        t := t + IfThen(t <> '', LineEnding, '') + j.Url;
    end;
  finally
    JobMgr.Unlock;
  end;
  if t <> '' then
    Clipboard.AsText := t;
end;

procedure TMainForm.QBrowser(Sender: TObject);
var
  j: TJob;
begin
  j := SelJob;
  if (j <> nil) and (Pos('://', j.Url) > 0) then
    OpenURL(j.Url);
end;

procedure TMainForm.QYouTube(Sender: TObject);
var
  j: TJob;
  u, lk: string;
begin
  j := SelJob;
  u := '';
  lk := '';
  if j <> nil then
  begin
    JobMgr.Lock;
    try
      u := j.UploadYt;
      lk := j.Links;
      if (u = '') and (lk = '') then
        u := j.Upload;
    finally
      JobMgr.Unlock;
    end;
  end;
  ShowPostedLinks(u, lk);
end;

procedure TMainForm.QPauseAll(Sender: TObject);
begin
  JobMgr.PauseAll;
end;

procedure TMainForm.QResumeAll(Sender: TObject);
begin
  JobMgr.ResumeAll;
end;

procedure TMainForm.QDelete(Sender: TObject);
var
  id: Integer;
  busy: TIntArr;
begin
  busy := nil;
  for id in SelJobIds do
    if not JobMgr.Remove(id) then
      busy := Concat(busy, [id]);
  if (Length(busy) > 0) and (MessageDlg(AppName, IfThen(Length(busy) = 1,
    _('Việc này đang chạy. Dừng lại? (Phần đã ghi / tải vẫn được giữ.)'),
    Format(_('%d việc đang chạy. Dừng lại? (Phần đã ghi / tải vẫn được giữ.)'), [Length(busy)])), mtConfirmation,
    [mbYes, mbNo], 0) = mrYes) then
    for id in busy do
      JobMgr.Stop(id);
  RefreshQueue;
end;

{ các bản ghi Lịch sử đang chọn (vị trí trong FHist) – từ kiểu xem thẻ hoặc bảng }
function TMainForm.HistSelIdx: TIntegerDynArray;
var
  i, k: Integer;
begin
  Result := nil;
  if FHistList.Visible then
  begin
    for k in FHistList.SelectedIds do
      for i := 0 to High(FHistRowId) do
        if FHistRowId[i] = k then
        begin
          Result := Concat(Result, [i]);
          Break;
        end;
    Exit;
  end;
  for i := 0 to LvHistory.Items.Count - 1 do
    if LvHistory.Items[i].Selected and (LvHistory.Items[i].Data <> nil) then
    begin
      k := PtrInt(LvHistory.Items[i].Data) - 1;
      if (k >= 0) and (k <= High(FHist)) then
        Result := Concat(Result, [k]);
    end;
end;

function TMainForm.HistIdOf(I: Integer): Integer;
var
  key: string;
  k: Integer;
begin
  if FHistKeyIds = nil then
  begin
    FHistKeyIds := TStringList.Create;
    FHistKeyIds.Sorted := True;
    FHistKeyIds.Duplicates := dupIgnore;
    FHistKeyIds.OwnsObjects := False;
  end;
  key := FHist[I].Time + '|' + FHist[I].FilePath;
  k := FHistKeyIds.IndexOf(key);
  if k < 0 then
  begin
    Inc(FHistNextId);
    k := FHistKeyIds.AddObject(key, TObject(PtrInt(FHistNextId)));
  end;
  Result := PtrInt(FHistKeyIds.Objects[k]);
end;

function TMainForm.HistCur: Integer;
var
  a: TIntegerDynArray;
begin
  Result := -1;
  if FHistList.Visible then
  begin
    a := HistSelIdx;
    if Length(a) > 0 then
      Result := a[0];
  end
  else if (LvHistory.Selected <> nil) and (LvHistory.Selected.Data <> nil) then
  begin
    Result := PtrInt(LvHistory.Selected.Data) - 1;
    if Result > High(FHist) then
      Result := -1;
  end;
end;

{ đường dẫn file của dòng Lịch sử đang chọn (cột hiển thị có thể kèm "Đã xóa…") }
function TMainForm.HistPath: string;
var
  k: Integer;
begin
  Result := '';
  k := HistCur;
  if k >= 0 then
    Result := FHist[k].FilePath;
end;

function TMainForm.HistSelItem(out Item: THistItem): Boolean;
var
  k: Integer;
begin
  Result := False;
  k := HistCur;
  if k < 0 then
    Exit;
  Item := FHist[k];
  Result := Pos('://', Item.Url) > 0;
end;

procedure TMainForm.HCopyLink(Sender: TObject);
var
  h: THistItem;
begin
  if HistSelItem(h) then
    Clipboard.AsText := h.Url;
end;

{ chép nội dung đăng đã chốt: tiêu đề (+ mô tả, thẻ nếu có) }
procedure TMainForm.HCopyPost(Sender: TObject);
var
  h: THistItem;
begin
  if not HistSelItem(h) then
    Exit;
  if h.PostTitle = '' then
  begin
    MessageDlg(AppName, _('Video này chưa đăng lên nền tảng nào.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  Clipboard.AsText := h.PostTitle + IfThen(h.PostDesc <> '', LineEnding + LineEnding + h.PostDesc, '') +
    IfThen(h.PostTags <> '', LineEnding + LineEnding + h.PostTags, '');
end;

procedure TMainForm.HBrowser(Sender: TObject);
var
  h: THistItem;
begin
  if HistSelItem(h) then
    OpenURL(h.Url);
end;

procedure TMainForm.HRedownload(Sender: TObject);
var
  h: THistItem;
begin
  if not HistSelItem(h) then
    Exit;
  if h.Kind = 'playlist' then
    JobMgr.AddUrl(h.Url, jkPlaylist, CurQuality, CurRuleName)
  else
    JobMgr.AddUrl(h.Url, jkVideo, CurQuality, CurRuleName);
  Pages.ActivePage := TsQueue;
  JobMgr.Tick;
end;

procedure TMainForm.CBrowser(Sender: TObject);
var
  c: TChannel;
  u: string;
begin
  c := SelChannel;
  if c = nil then
    Exit;
  Store.Lock;
  try
    if c.Platform = plTikTok then
      u := c.LiveUrl
    else
      u := c.VideosUrl;
  finally
    Store.Unlock;
  end;
  if Pos('://', u) > 0 then
    OpenURL(u);
end;

{ TVA_DLG=queue: hàng đợi mẫu (kênh demo, không tải thật) + menu chuột phải – để chụp ảnh / kiểm thử giao diện }
procedure TMainForm.ShotQueue;
const
  St: array[0..5] of TJobState = (jsRunning, jsRunning, jsWaiting, jsDone, jsFailed, jsFailed);
  Kd: array[0..5] of TJobKind = (jkLive, jkVideo, jkVideo, jkVideo, jkLive, jkVideo);
var
  i: Integer;
  j: TJob;
  dummy: string;
begin
  Pages.ActivePage := TsQueue;
  for i := 0 to High(St) do
  begin
    j := JobMgr.AddUrl('https://example.com/demo/' + IntToStr(i), Kd[i], qBest, '');
    JobMgr.Lock;
    j.State := St[i];
    j.ChannelName := '@kenhmau' + IntToStr(i mod 2 + 1);
    if i mod 2 = 0 then
    begin
      // việc của kênh mẫu đang theo dõi (tests/demo) → không hiện nút "Theo dõi kênh này"
      j.ChannelId := 'd1';
      j.ChannelName := '@kenhmau.banhang';
    end;
    j.Title := Format(_('Video mẫu %d'), [i + 1]);
    j.Bytes := Int64(i + 1) * 23456789;
    j.Started := Now - (i + 1) * 7 / MinsPerDay;
    if St[i] in [jsDone, jsFailed] then
      j.Finished := Now;     // vừa xong – không bị tự dọn khỏi danh sách
    if St[i] = jsDone then
    begin
      j.Upload := 'https://youtu.be/demo';   // đã tải lên YouTube, file đã xóa → nút chính "YouTube"   {noi18n}
      j.UploadYt := j.Upload;
      j.Links := 'Dailymotion|https://www.dailymotion.com/video/x9demo';   {noi18n}
    end;
    if i = 5 then
    begin
      // đăng bị hoãn: Dailymotion đủ 15 video / 24 giờ → thẻ cam "Chờ đăng lại"
      j.Kind := jkUpload;
      j.HoldAt := IncMinute(Now, 4 * 60 + 12);
      j.Error := 'Dailymotion: ' + DmqLimitErr(Default(TDmqUse));   {noi18n}
    end
    else if St[i] = jsFailed then
      j.Error := 'ERROR: [youtube] demo: Video unavailable. This video has been removed by the uploader';   {noi18n}
    j.ThumbFile := DataDir + 'demo-thumbs' + PathDelim + IntToStr(i) + '.png';
    JobMgr.Unlock;
    // ảnh bìa mẫu (khung màu của ffmpeg) cho kiểu xem "Ảnh bìa"
    if not FileExists(j.ThumbFile) and (FindTool('ffmpeg') <> '') then
    begin
      ForceDirectories(ExtractFilePath(j.ThumbFile));
      RunCapture(FindTool('ffmpeg'), ['-y', '-loglevel', 'error', '-f', 'lavfi', '-i',
        'testsrc2=size=192x108:rate=1', '-vf', 'hue=h=' + IntToStr(i * 70), '-frames:v', '1', j.ThumbFile], dummy, 20000);
    end;
  end;
  JobMgr.Changed;
  RefreshQueue;
  if FJobList.Visible then
    FJobList.SelectFirst
  else if LvQueue.Items.Count > 0 then
    LvQueue.Items[0].Selected := True;
  // TVA_QMENU=0: chụp hàng đợi không mở menu chuột phải
  if GetEnvironmentVariable('TVA_QMENU') <> '0' then
    QueueMenu.PopUp(Left + S(420), Top + S(260));
end;

{ mã nguồn trang → hộp chọn video → hàng đợi (tên video lấy từ trang khi có) }
procedure TMainForm.OpenPageSource(const Src: string; FromBrowser: Boolean);
var
  pk: TPickedVideos;
  i: Integer;
  j: TJob;
begin
  if not ShowPageSource(Screen.ActiveCustomForm, Src, pk, FromBrowser) then
    Exit;
  for i := 0 to High(pk) do
  begin
    j := JobMgr.AddUrl(pk[i].Url, jkVideo, CurQuality, CurRuleName);
    if (j <> nil) and (pk[i].Title <> '') then
    begin
      JobMgr.Lock;
      j.Title := pk[i].Title;
      JobMgr.Unlock;
    end;
  end;
  Pages.ActivePage := TsQueue;
  JobMgr.Tick;
end;

procedure TMainForm.SrcClick(Sender: TObject);
begin
  OpenPageSource('');
end;

procedure TMainForm.WebClick(Sender: TObject);
var
  u: string;
begin
  // ô link đang có link → mở luôn trang đó
  u := Trim(EUrl.Text);
  if (Pos(' ', u) > 0) or (Pos(#10, u) > 0) or (Pos('://', u) = 0) then
    u := '';
  OpenAppBrowser(u, @BrowserSource, @BrowserUrl, @BrowserRestart);
end;

procedure TMainForm.BrowserSource(const Html, PageUrl: string);
begin
  OpenPageSource(Html, True);
end;

procedure TMainForm.BrowserUrl(const Url: string);
begin
  JobMgr.AddUrl(Url, jkVideo, CurQuality, CurRuleName);
  JobMgr.Tick;
end;

{ vừa cài WebView2 Runtime → mở lại app (đang tải thì hỏi trước) }
procedure TMainForm.BrowserRestart(Sender: TObject);
begin
  if (JobMgr.CountState([jsRunning, jsProcessing, jsUploading]) > 0) and (QuestionDlg(AppName,
    _('Đã cài xong WebView2. Cần mở lại tVideoAuto để dùng Trình duyệt trong app – các video đang tải sẽ dừng.'),
    mtConfirmation, [mrYes, _('Mở lại ngay'), mrNo, _('Để sau')], 0) <> mrYes) then
    Exit;
  FRelaunch := True;
  FQuitting := True;
  Close;
end;

procedure TMainForm.PasteClick(Sender: TObject);
var
  t: string;
begin
  t := Trim(Clipboard.AsText);
  // bộ nhớ tạm là mã nguồn trang (outerHTML) → tìm video trong đó
  if LooksLikeHtml(t) then
  begin
    OpenPageSource(t);
    Exit;
  end;
  if Pos('://', t) = 0 then
  begin
    // bộ nhớ tạm không có link: dùng link đang gõ trong ô (nếu có)
    if Pos('://', EUrl.Text) > 0 then
      GoClick(Sender)
    else
    begin
      MessageDlg(AppName, _('Bộ nhớ tạm chưa có link – hãy sao chép link video / live (bắt đầu bằng https://) rồi bấm lại.'),
        mtInformation, [mbOK], 0);
      EUrl.SetFocus;
    end;
    Exit;
  end;
  EUrl.Text := t;
  GoClick(Sender);
end;

procedure TMainForm.ShotDialog(Data: PtrInt);
var
  i: Integer;
begin
  if Data = 9 then
  begin
    STgCustom(nil);
    Exit;
  end;
  if Data = 44 then
  begin
    // TVA_DLG=stats: Lịch sử › Thống kê (đọc cả Lịch sử – kể cả bản ghi cũ hơn số dòng hiện ở thẻ)
    HStatsClick(nil);
    Exit;
  end;
  if Data = 41 then
  begin
    // TVA_DLG=bulk: hộp Tải nhiều link với danh sách mẫu (kênh mẫu @kenhmau)
    OpenBulk('Danh sách tối nay:' + LineEnding + 'https://www.tiktok.com/@kenhmau/video/7300000000000000001' + LineEnding + {noi18n}
      'https://www.youtube.com/watch?v=aaaaaaaaaaa https://youtu.be/aaaaaaaaaaa' + LineEnding + {noi18n}
      'https://www.facebook.com/watch/?v=1000000000000001' + LineEnding + 'https://www.tiktok.com/@kenhmau/video/7000' + LineEnding + 'https://vimeo.com/100000001' + LineEnding + {noi18n}
      'https://www.instagram.com/reel/AbCdEf12345/'); {noi18n}
    Exit;
  end;
  if Data = 43 then
  begin
    // TVA_DLG=cover (+ TVA_THUMB_FILE=<ảnh JPG>, TVA_THUMB_TEXT=<tiêu đề>): hộp Ảnh bìa đã đăng (Lịch sử)
    CoverViewDialog(Self, GetEnvironmentVariable('TVA_THUMB_FILE'), GetEnvironmentVariable('TVA_THUMB_TEXT'));
    Exit;
  end;
  if Data = 42 then
  begin
    // TVA_DLG=thumb (+ TVA_THUMB_FILE=<video>, TVA_THUMB_TEXT=<chữ>): hộp Ảnh bìa…
    ThumbDialog(Self, GetEnvironmentVariable('TVA_THUMB_FILE'), GetEnvironmentVariable('TVA_THUMB_TEXT'));
    Exit;
  end;
  if Data = 40 then
  begin
    // TVA_DLG=highlights (+ TVA_HL_FILE=<video>): hộp Cắt clip nổi bật
    ShowHighlights(Self, GetEnvironmentVariable('TVA_HL_FILE'), _('Live mẫu'), StrToIntDef(GetEnvironmentVariable('TVA_HL_MODE'), 0));
    Exit;
  end;
  if Data = 31 then
  begin
    // TVA_DLG=random: Quy tắc › Biến ngẫu nhiên
    Pages.ActivePage := TsRules;
    RRandomVars(nil);
    Exit;
  end;
  if Data = 34 then
  begin
    // TVA_DLG=update: khung "Có bản mới" với ghi chú mẫu (dạng scripts/release-notes.sh)
    UpdateDialog(Self, '9.9.9', '## Có gì mới trong tVideoAuto v9.9.9' + LineEnding + LineEnding + {noi18n}
      '- Trợ lý AI – máy chủ MCP (PRO): stdio --mcp, HTTP 127.0.0.1, MCP từ xa' + LineEnding + {noi18n}
      '- Thư viện đợt 2 (thẻ ảnh bìa, nhóm, đổi tên theo mẫu, chuyển thư mục)' + LineEnding + {noi18n}
      '- Gợi ý từ bảng tạm: chỉ link nền tảng video, tối đa 5' + LineEnding + LineEnding + '---' + LineEnding + {noi18n}
      'Bản Windows 64-bit portable: giải nén, chạy **tVideoAuto.exe**.', True); {noi18n}
    Exit;
  end;
  if Data = 32 then
  begin
    // TVA_DLG=pro: màn hình Kích hoạt Pro
    ShowProActivate(Self);
    Exit;
  end;
  if Data = 33 then
  begin
    // TVA_DLG=rename: Thư viện › chọn hết › Đổi tên theo mẫu (chờ quét xong)
    if Pages.ActivePage <> TsLibrary then
      Pages.ActivePage := TsLibrary;
    if not FLibScanned then
      LibScan(nil);
    if FLibScan <> nil then
    begin
      Sleep(100);
      LibPoll;
      Application.QueueAsyncCall(@ShotDialog, 33);
      Exit;
    end;
    if FLibList.Visible then
      FLibList.SelectAll
    else
      LvLib.SelectAll;
    LibRename(nil);
    Exit;
  end;
  if Data = 23 then
  begin
    // TVA_DLG=links: menu chọn link đã đăng (YouTube + nền tảng khác) – dữ liệu mẫu
    ShowPostedLinks('https://youtu.be/demo123', 'Dailymotion|https://www.dailymotion.com/video/x9demo' + #10 +   {noi18n}
      'Google Drive|Google Drive: tVideoAuto/clip.mp4');   {noi18n}
    Exit;
  end;
  if Data = 22 then
  begin
    // TVA_DLG=upacc: hộp Thêm tài khoản đăng; TVA_UPKIND=facebook | gdrive | ftp…
    AddUploadAccount(Self, GetEnvironmentVariable('TVA_UPKIND'));
    Exit;
  end;
  if Data = 11 then
  begin
    AboutClick(nil);
    Exit;
  end;
  if Data = 10 then
  begin
    // TVA_DLG=guide: cửa sổ Hướng dẫn; TVA_GUIDE=<số / id mục> mở đúng mục, TVA_GUIDE=yt trang Kết nối YouTube
    if GetEnvironmentVariable('TVA_GUIDE') = 'yt' then
      ShowGuide(gkYouTube)
    else
      ShowGuide(gkUser, GetEnvironmentVariable('TVA_GUIDE'));
    Exit;
  end;
  if Data = 8 then
  begin
    // TVA_SRC=<file .html> – VD tests/fb-sample.html
    OpenPageSource(IfThen(FileExists(GetEnvironmentVariable('TVA_SRC')), ReadTextFile(GetEnvironmentVariable('TVA_SRC')), ''));
    Exit;
  end;
  if Data = 1 then
  begin
    // TVA_DLG=watch: chọn hết Lịch sử rồi bấm "Theo dõi kênh" (kiểm thử / ảnh chụp)
    Pages.ActivePage := TsHistory;
    if FHistList.Visible then
      FHistList.SelectAll
    else
      for i := 0 to LvHistory.Items.Count - 1 do
        LvHistory.Items[i].Selected := True;
    HWatch(nil);
  end
  else if Data = 21 then
  begin
    // TVA_DLG=hupload: chọn hết Lịch sử (kiểu thẻ) rồi bấm "Tải lên YouTube"
    Pages.ActivePage := TsHistory;
    FHistList.SelectAll;
    HUpload(nil);
  end
  else if Data = 2 then
  begin
    Pages.ActivePage := TsChannels;
    CAdd(nil);
  end
  else if Data = 4 then
    SGuide(nil)
  else if Data = 6 then
  begin
    ManageProfiles(Self);
    SyncQuickOpts;
  end
  else if Data = 5 then
  begin
    // TVA_DLG=rule: mở quy tắc đầu tiên (nút chèn biến + ví dụ tên file)
    Pages.ActivePage := TsRules;
    if LvRules.Items.Count > 0 then
    begin
      LvRules.Items[0].Selected := True;
      REdit(nil);
    end;
  end
  else if Data = 3 then
    ShotQueue
  else if Data = 7 then
    CQuality.DropDown   // TVA_DLG=combo: mở danh sách ô Chất lượng (ảnh chụp ô chọn tự vẽ)
  else
    OptsClick(nil);
end;

procedure TMainForm.FillQualityCombo;
var
  q: TQuality;
begin
  // chỉ chất lượng hình; tải âm thanh chọn ở ô "Loại"
  CQuality.Items.BeginUpdate;
  try
    CQuality.Items.Clear;
    for q := Low(TQuality) to Pred(qAudio) do
      CQuality.Items.Add(_(QualityNames[q]));
  finally
    CQuality.Items.EndUpdate;
  end;
  if Store.Settings.DefQuality <> qAudio then
    CQuality.ItemIndex := Ord(Store.Settings.DefQuality)
  else if CQuality.ItemIndex < 0 then
    CQuality.ItemIndex := 0;
end;

{ "C:\Users\a\Videos\tVideoAuto" → "…\Videos\tVideoAuto" khi dài }
function ShortPath(const P: string; MaxLen: Integer): string;
var
  u: UnicodeString;
begin
  u := UnicodeString(ExcludeTrailingPathDelimiter(P));
  if Length(u) <= MaxLen then
    Exit(string(u));
  Result := '…' + string(Copy(u, Length(u) - MaxLen + 2, MaxLen));
end;

{ tên thật của quy tắc đang chọn (ô chọn hiển thị tên đã dịch) }
function TMainForm.CurRuleName: string;
begin
  Result := '';
  Store.Lock;
  try
    if (CRule.ItemIndex >= 0) and (CRule.ItemIndex < Store.Rules.Count) then
      Result := Store.Rule(CRule.ItemIndex).Name;
  finally
    Store.Unlock;
  end;
end;

function TMainForm.CurQuality: TQuality;
begin
  if (CType <> nil) and (CType.ItemIndex > 0) then
    Result := qAudio
  else
    Result := TQuality(EnsureRange(CQuality.ItemIndex, 0, Ord(Pred(qAudio))));
end;

{ cài đặt → thanh tùy chọn nhanh }
procedure TMainForm.SyncQuickOpts;
var
  st: TSettings;
  i, sel: Integer;
  cur: TDlOpts;
  match: Boolean;
begin
  FSyncing := True;
  try
    st := Store.Settings;
    FillQualityCombo;
    CType.ItemIndex := 0;
    if st.DefQuality = qAudio then
      for i := 0 to High(AudioFormats) do
        if AudioFormats[i] = st.AudioFormat then
          CType.ItemIndex := i + 1;
    CFmtQ.ItemIndex := 0;
    for i := 0 to High(VideoFormats) do
      if VideoFormats[i] = st.VideoFormat then
        CFmtQ.ItemIndex := i;
    XThumbQ.Checked := st.Thumbnail;
    CSubQ.ItemIndex := 0;
    for i := 0 to High(SubLangKeys) do
      if SubLangKeys[i] = st.SubLangs then
        CSubQ.ItemIndex := i;
    CQuality.Enabled := CType.ItemIndex = 0;
    CFmtQ.Enabled := CType.ItemIndex = 0;
    CSubQ.Enabled := CType.ItemIndex = 0;
    // hồ sơ: hiện các hồ sơ không ẩn; tùy chọn hiện tại khác hồ sơ đã chọn → "(Tùy chỉnh)"
    CProf.Items.BeginUpdate;
    try
      CProf.Items.Clear;
      SetLength(FProfMap, 0);
      sel := -1;
      Store.Lock;
      try
        cur := Store.CurrentOpts;
        for i := 0 to Store.Profiles.Count - 1 do
        begin
          // chưa chọn hồ sơ nào (bản cũ) → nhận hồ sơ đầu tiên trùng tùy chọn hiện tại
          match := (sel < 0) and (SameText(Store.Profile(i).Name, st.Profile) or (st.Profile = '')) and
            OptsEqual(Store.Profile(i).Opts, cur);
          if Store.Profile(i).Hidden and not match then
            Continue;
          CProf.Items.Add(_(Store.Profile(i).Name));
          FProfMap := Concat(FProfMap, [i]);
          if match then
            sel := CProf.Items.Count - 1;
        end;
      finally
        Store.Unlock;
      end;
      if sel < 0 then
      begin
        CProf.Items.Add(_('(Tùy chỉnh)'));
        FProfMap := Concat(FProfMap, [-1]);
        sel := CProf.Items.Count - 1;
      end;
      CProf.Items.Add(_('Quản lý hồ sơ…'));
      FProfMap := Concat(FProfMap, [-2]);
      CProf.ItemIndex := sel;
    finally
      CProf.Items.EndUpdate;
    end;
    BtnSaveTo.Caption := ShortPath(st.OutputDir, 34);
    if LblDlOpts <> nil then
      LblDlOpts.Caption := DownloadOptionsSummary;
  finally
    FSyncing := False;
  end;
  OptResize(OptBar);
end;

{ thanh tùy chọn nhanh → cài đặt (lưu ngay, lần sau mở app vẫn giữ) }
procedure TMainForm.QuickOptChange(Sender: TObject);
var
  st: TSettings;
begin
  if FSyncing then
    Exit;
  st := Store.Settings;
  Store.Lock;
  try
    if CType.ItemIndex > 0 then
    begin
      st.DefQuality := qAudio;
      st.AudioFormat := AudioFormats[CType.ItemIndex - 1];
    end
    else
      st.DefQuality := TQuality(EnsureRange(CQuality.ItemIndex, 0, Ord(Pred(qAudio))));
    st.VideoFormat := VideoFormats[Max(0, CFmtQ.ItemIndex)];
    st.Thumbnail := XThumbQ.Checked;
    st.SubLangs := SubLangKeys[Max(0, CSubQ.ItemIndex)];
  finally
    Store.Unlock;
  end;
  Store.Save;
  SyncQuickOpts;
end;

procedure TMainForm.ProfPick(Sender: TObject);
var
  k: Integer;
begin
  if FSyncing or (CProf.ItemIndex < 0) or (CProf.ItemIndex > High(FProfMap)) then
    Exit;
  k := FProfMap[CProf.ItemIndex];
  if k = -2 then
  begin
    ManageProfiles(Self);
    SyncQuickOpts;
    Exit;
  end;
  if k < 0 then
    Exit;
  Store.Lock;
  try
    if k < Store.Profiles.Count then
    begin
      Store.ApplyOpts(Store.Profile(k).Opts);
      Store.Settings.Profile := Store.Profile(k).Name;
    end;
  finally
    Store.Unlock;
  end;
  Store.Save;
  if XH264 <> nil then
    XH264.Checked := Store.Settings.PreferH264;
  SyncQuickOpts;
end;

procedure TMainForm.SaveToClick(Sender: TObject);
var
  d: string;
begin
  d := Store.Settings.OutputDir;
  if SelectDirectory(_('Chọn thư mục lưu video'), d, d) then
  begin
    Store.Lock;
    Store.Settings.OutputDir := d;
    Store.Unlock;
    Store.Save;
    if EOut <> nil then
      EOut.Text := d;
    SyncQuickOpts;
    RefreshStatus;
  end;
end;

procedure TMainForm.OptResize(Sender: TObject);
const
  NC = 5;
var
  x, y, avail, over, room, i, k: Integer;
  w, mn: array[0..NC - 1] of Integer;
  cb: array[0..NC - 1] of TTvaCombo;
  pass: Integer;

  procedure Put(C: TControl; W: Integer; Gap: Integer = 6);
  begin
    if C is TLabel then
    begin
      TLabel(C).AutoSize := True;
      C.Left := x;
      C.Top := y + S(5);
      x := x + C.Width + S(Gap);
    end
    else
    begin
      C.SetBounds(x, IfThen(C is TTvaButton, y - S(3), y), W, IfThen(C is TTvaButton, S(32), S(28)));
      x := x + W + S(Gap) + S(8);
    end;
  end;

  procedure Layout;
  begin
    x := S(14);
    Put(LblProf, 0);
    Put(CProf, w[0]);
    Put(LblType, 0);
    Put(CType, w[1]);
    Put(LblQual, 0);
    Put(CQuality, w[2]);
    Put(LblFmt, 0);
    Put(CFmtQ, w[3]);
    Put(XThumbQ, S(90));
    Put(LblSub, 0);
    Put(CSubQ, w[4]);
  end;

begin
  if (OptBar = nil) or (BtnOpts = nil) then
    Exit;
  y := S(6);
  // mỗi ô rộng vừa chữ dài nhất; thiếu chỗ thì thu đều các ô (không dưới mức tối thiểu), rồi nút "Lưu vào" chỉ còn biểu tượng
  w[0] := CProf.IdealWidth(S(230)); w[1] := CType.IdealWidth(S(130)); w[2] := CQuality.IdealWidth(S(220));
  w[3] := CFmtQ.IdealWidth(S(170)); w[4] := CSubQ.IdealWidth(S(190));
  cb[0] := CProf; cb[1] := CType; cb[2] := CQuality; cb[3] := CFmtQ; cb[4] := CSubQ;
  for i := 0 to NC - 1 do
    mn[i] := Min(w[i], Max(S(84), cb[i].IdealWidth(w[i], True)));   // lượt 1: giữ đủ chữ đang chọn
  BtnOpts.SetBounds(OptBar.ClientWidth - S(14) - S(36), y - S(3), S(36), S(32));
  // nút Mở thư mục lưu – ngay bên phải nút chọn thư mục lưu
  BtnOut.SetBounds(BtnOpts.Left - S(8) - S(36), y - S(3), S(36), S(32));
  BtnSaveTo.IconOnly := False;
  BtnSaveTo.FitWidth;
  Layout;
  for pass := 1 to 3 do
  begin
    over := x - (BtnOut.Left - S(8) - S(36));   // giữ tối thiểu chỗ cho nút "Lưu vào" dạng biểu tượng
    if over <= 0 then
      Break;
    if pass = 2 then
    begin
      // lượt 2: thu ô Hồ sơ trước (tên hồ sơ dài, các ô bên cạnh đã cho biết chi tiết)
      for i := 0 to NC - 1 do
        mn[i] := w[i];
      mn[0] := Min(w[0], S(110));
    end
    else if pass = 3 then
      for i := 0 to NC - 1 do
        mn[i] := Min(w[i], S(84));   // lượt 3: cửa sổ quá hẹp – cắt chữ
    room := 0;
    for i := 0 to NC - 1 do
      Inc(room, w[i] - mn[i]);
    for i := 0 to NC - 1 do
      if room > 0 then
      begin
        k := Min(w[i] - mn[i], Ceil(over * (w[i] - mn[i]) / room));
        Dec(w[i], k);
      end;
    Layout;
  end;
  avail := BtnOut.Left - S(8) - x;
  BtnSaveTo.IconOnly := avail < BtnSaveTo.Width;
  BtnSaveTo.Hint := Format(_('Đổi thư mục lưu – đang lưu vào: %s'), [Store.Settings.OutputDir]);
  BtnSaveTo.ShowHint := True;
  BtnSaveTo.FitWidth;
  BtnSaveTo.Visible := avail >= S(36);
  BtnSaveTo.SetBounds(x, y - S(3), Min(BtnSaveTo.Width, Max(S(36), avail)), S(32));
end;

procedure TMainForm.OptsClick(Sender: TObject);
begin
  if EditDownloadOptions(Self) then
  begin
    SyncQuickOpts;
    EOut.Text := Store.Settings.OutputDir;
    RefreshStatus;
  end;
end;

procedure TMainForm.UrlKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    GoClick(nil);
  end;
end;

procedure TMainForm.QStop(Sender: TObject);
var
  id: Integer;
begin
  for id in SelJobIds do
    JobMgr.Stop(id);
end;

{ live đang ghi: kết thúc file hiện tại, ghi tiếp ngay sang file mới }
procedure TMainForm.QCut(Sender: TObject);
var
  id: Integer;
begin
  for id in SelJobIds do
    JobMgr.Cut(id);
  RefreshQueue;
end;

{ bỏ tạm hoãn ghi live của kênh (các việc đang chọn) }
procedure TMainForm.QResume(Sender: TObject);
var
  id: Integer;
  j: TJob;
  ch: TStringList;
  c: string;
begin
  ch := TStringList.Create;
  try
    ch.Sorted := True;
    ch.Duplicates := dupIgnore;
    JobMgr.Lock;
    try
      for id in SelJobIds do
      begin
        j := JobMgr.ById(id);
        if (j <> nil) and (j.Kind = jkLive) and (j.ChannelId <> '') then
          ch.Add(j.ChannelId);
      end;
    finally
      JobMgr.Unlock;
    end;
    for c in ch do
      ResumeLiveWatch(c);
  finally
    ch.Free;
  end;
  RefreshQueue;
  RefreshChannels;
end;

procedure TMainForm.QRetry(Sender: TObject);
var
  id: Integer;
begin
  for id in SelJobIds do
    JobMgr.Retry(id);
  JobMgr.Tick;
  RefreshQueue;
end;

procedure TMainForm.QOpenFile(Sender: TObject);
begin
  OpenJobFile(SelJob);
end;

procedure TMainForm.OpenJobFile(j: TJob);
var
  f: string;
begin
  if j = nil then
    Exit;
  f := '';
  JobMgr.Lock;
  try
    if j.Files.Count > 0 then
      f := j.Files[j.Files.Count - 1];
  finally
    JobMgr.Unlock;
  end;
  if (f <> '') and FileExists(f) then
    OpenDocument(f)
  else if j.Upload <> '' then
    OpenURL(j.Upload);
end;

procedure TMainForm.QOpenDir(Sender: TObject);
var
  j: TJob;
  f: string;
begin
  j := SelJob;
  f := '';
  if j <> nil then
  begin
    JobMgr.Lock;
    try
      if j.Files.Count > 0 then
        f := ExtractFilePath(j.Files[j.Files.Count - 1]);
    finally
      JobMgr.Unlock;
    end;
  end;
  if f = '' then
    f := Store.Settings.OutputDir;
  OpenDocument(f);
end;

procedure TMainForm.QLog(Sender: TObject);
var
  j: TJob;
  t: string;
begin
  j := SelJob;
  if j = nil then
    Exit;
  JobMgr.Lock;
  try
    t := j.Url + LineEnding + LineEnding + j.Log.Text;
  finally
    JobMgr.Unlock;
  end;
  Clipboard.AsText := t;
  MessageDlg(_('Nhật ký (đã chép vào bộ nhớ tạm)'), RightStr(t, 3000), mtInformation, [mbOK], 0);
end;

procedure TMainForm.QClear(Sender: TObject);
begin
  JobMgr.ClearFinished;
  RefreshQueue;
end;

procedure TMainForm.CAdd(Sender: TObject);
var
  c: TChannel;
begin
  c := TChannel.Create;
  // dán sẵn link đang có ở ô tải nhanh
  if Pos('://', EUrl.Text) > 0 then
  begin
    c.Url := Trim(EUrl.Text);
    c.Platform := DetectPlatform(c.Url);
  end;
  if EditChannel(Self, c, True) then
  begin
    Store.Lock;
    try
      Store.Channels.Add(c);
    finally
      Store.Unlock;
    end;
    Store.Save;
    RefreshChannels;
    if ChanMonitor <> nil then
      ChanMonitor.CheckNow(c.Id);
  end
  else
    c.Free;
end;

{ Nhân bản: kênh mới cùng cấu hình kênh đang chọn (trừ link / tên / trạng thái riêng); nhiều link → nhiều kênh, bỏ kênh đã có }
procedure TMainForm.CDuplicate(Sender: TObject);
var
  src, tpl, c: TChannel;
  links, skipped: TStringList;
  i: Integer;
  p: TPlatform;
  added: TStringList;
  msg: string;
begin
  src := SelChannel;
  if src = nil then
    Exit;
  tpl := TChannel.Create;
  links := TStringList.Create;
  skipped := TStringList.Create;
  added := TStringList.Create;
  try
    Store.Lock;
    try
      tpl.Assign(src);
    finally
      Store.Unlock;
    end;
    // chỉ chép cấu hình – không chép kênh / trạng thái riêng của kênh cũ
    tpl.Url := '';
    tpl.Handle := '';
    tpl.Name := '';
    tpl.LastOk := 0;
    tpl.LastOkTitle := '';
    tpl.LiveHold := False;
    tpl.Baseline := False;
    if not DuplicateChannel(Self, tpl, links, skipped) then
      Exit;
    Store.Lock;
    try
      for i := 0 to links.Count - 1 do
      begin
        p := DetectPlatform(links[i]);
        if p = plUnknown then
          p := tpl.Platform;
        if Store.FindDuplicate(p, links[i]) <> nil then   // vừa có ai thêm trong lúc mở hộp thoại
          Continue;
        c := TChannel.Create;
        c.Assign(tpl);
        c.Url := links[i];
        c.Platform := p;
        c.Handle := ExtractHandle(p, links[i]);
        Store.Channels.Add(c);
        added.Add(c.Id);
      end;
    finally
      Store.Unlock;
    end;
    Store.Save;
    RefreshChannels;
    if ChanMonitor <> nil then
      for i := 0 to added.Count - 1 do
        ChanMonitor.CheckNow(added[i]);
    if (skipped.Count > 0) or (added.Count > 1) then
    begin
      msg := Format(_('Đã thêm %d kênh.'), [added.Count]);
      if skipped.Count > 0 then
        msg := msg + LineEnding + Format(_('Bỏ qua %d:'), [skipped.Count]) + LineEnding + skipped.Text;
      MessageDlg(AppName, msg, mtInformation, [mbOK], 0);
    end;
  finally
    tpl.Free;
    links.Free;
    skipped.Free;
    added.Free;
  end;
end;

procedure TMainForm.CEdit(Sender: TObject);
begin
  if SelChannel <> nil then
    EditChannelObj(SelChannel);
end;

procedure TMainForm.EditChannelObj(c: TChannel);
var
  tmp: TChannel;
begin
  tmp := TChannel.Create;
  try
    tmp.Assign(c);
    tmp.Id := c.Id;   // kiểm tra trùng bỏ qua chính kênh đang sửa
    if EditChannel(Self, tmp, False) then
    begin
      Store.Lock;
      try
        if Store.Channels.IndexOf(c) >= 0 then
        begin
          if (tmp.Url <> c.Url) or (tmp.Platform <> c.Platform) then
            c.Baseline := False;   // đổi kênh → đánh dấu lại video cũ
          c.Assign(tmp);
          c.NextLiveCheck := 0;
        end;
      finally
        Store.Unlock;
      end;
      Store.Save;
      RefreshChannels;
    end;
  finally
    tmp.Free;
  end;
end;

procedure TMainForm.DeleteChannels(L: TList);
var
  i, busy: Integer;
  c: TChannel;
begin
  busy := 0;
  Store.Lock;
  try
    for i := 0 to L.Count - 1 do
    begin
      c := TChannel(L[i]);
      if Store.Channels.IndexOf(c) < 0 then
        Continue;
      if c.Checking then
      begin
        // đang kiểm tra – tạm dừng, xóa ở lần sau để luồng kiểm tra không dùng đối tượng đã giải phóng
        c.Enabled := False;
        Inc(busy);
      end
      else
        Store.Channels.Remove(c);
    end;
  finally
    Store.Unlock;
  end;
  Store.Save;
  RefreshChannels;
  if busy > 0 then
    MessageDlg(AppName, Format(_('%d kênh đang được kiểm tra – đã tạm dừng, thử xóa lại sau vài giây.'), [busy]),
      mtInformation, [mbOK], 0);
end;

procedure TMainForm.CDelete(Sender: TObject);
var
  L: TList;
  msg: string;
begin
  L := SelChannels;
  try
    if L.Count = 0 then
      Exit;
    if L.Count = 1 then
      msg := Format(_('Xóa kênh "%s" khỏi danh sách theo dõi? (Video đã tải vẫn giữ.)'), [TChannel(L[0]).DisplayName])
    else
      msg := Format(_('Xóa %d kênh đã chọn khỏi danh sách theo dõi? (Video đã tải vẫn giữ.)'), [L.Count]);
    if MessageDlg(AppName, msg, mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
      Exit;
    DeleteChannels(L);
  finally
    L.Free;
  end;
end;

procedure TMainForm.CDeleteAll(Sender: TObject);
var
  L: TList;
  i: Integer;
begin
  L := TList.Create;
  try
    Store.Lock;
    try
      for i := 0 to Store.Channels.Count - 1 do
        L.Add(Store.Channel(i));
    finally
      Store.Unlock;
    end;
    if L.Count = 0 then
      Exit;
    if MessageDlg(AppName, Format(_('Xóa TẤT CẢ %d kênh khỏi danh sách theo dõi?'), [L.Count]) + LineEnding +
      _('Video đã tải vẫn giữ. Nên Xuất CSV trước để có thể nhập lại khi cần.'), mtWarning, [mbYes, mbNo], 0) <> mrYes then
      Exit;
    DeleteChannels(L);
  finally
    L.Free;
  end;
end;

procedure TMainForm.ChanKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_DELETE then
  begin
    Key := 0;
    CDelete(Sender);
  end
  else if (Key = VK_A) and (ssCtrl in Shift) then
  begin
    Key := 0;
    if FChanList.Visible then
      FChanList.SelectAll
    else
      LvChannels.SelectAll;
  end;
end;

procedure TMainForm.CToggle(Sender: TObject);
var
  L: TList;
  i: Integer;
  on: Boolean;
begin
  L := SelChannels;
  try
    if L.Count = 0 then
      Exit;
    on := not TChannel(L[0]).Enabled;   // chọn nhiều: theo kênh đầu – cùng bật hoặc cùng tắt
    Store.Lock;
    try
      for i := 0 to L.Count - 1 do
        if Store.Channels.IndexOf(TChannel(L[i])) >= 0 then
        begin
          TChannel(L[i]).Enabled := on;
          TChannel(L[i]).NextLiveCheck := 0;
        end;
    finally
      Store.Unlock;
    end;
  finally
    L.Free;
  end;
  Store.Save;
  RefreshChannels;
end;

procedure TMainForm.CCheck(Sender: TObject);
var
  c: TChannel;
begin
  c := SelChannel;
  if ChanMonitor = nil then
    Exit;
  if not ChanMonitor.Enabled then
    MonitorClick(nil);
  if c = nil then
    ChanMonitor.CheckNow('')
  else
    ChanMonitor.CheckNow(c.Id);
end;

procedure TMainForm.CResume(Sender: TObject);
var
  c: TChannel;
begin
  c := SelChannel;
  if c = nil then
    Exit;
  ResumeLiveWatch(c.Id);
  RefreshChannels;
  RefreshQueue;
end;

procedure TMainForm.ChanPopup(Sender: TObject);
var
  c: TChannel;
begin
  c := SelChannel;
  ChanMenu.Items[3].Visible := (c <> nil) and c.LiveHold;
  if (c <> nil) and not c.Enabled then
    ChanMenu.Items[2].Caption := _('Bật theo dõi kênh')
  else
    ChanMenu.Items[2].Caption := _('Tắt theo dõi kênh (tạm dừng)');
end;

procedure TMainForm.CDownloadAll(Sender: TObject);
var
  c: TChannel;
begin
  c := SelChannel;
  if c = nil then
    Exit;
  if MessageDlg(AppName, Format(_('Tải toàn bộ video của "%s"? Video đã tải trước đó sẽ được bỏ qua.'), [c.DisplayName]),
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  Store.Lock;
  try
    JobMgr.AddUrl(c.VideosUrl, jkPlaylist, c.Quality, c.Rule, c).Title := c.DisplayName + ' – ' + _('toàn bộ kênh');
  finally
    Store.Unlock;
  end;
  Pages.ActivePage := TsQueue;
  JobMgr.Tick;
end;

procedure TMainForm.CImport(Sender: TObject);
var
  od: TOpenDialog;
  err: string;
  a, u: Integer;
begin
  od := TOpenDialog.Create(Self);
  try
    od.Filter := 'CSV (*.csv)|*.csv|*.*|*.*';
    if not od.Execute then
      Exit;
    err := Store.ImportCsv(od.FileName, a, u);
    if err <> '' then
      MessageDlg(AppName, err, mtWarning, [mbOK], 0)
    else
    begin
      Store.Save;
      RefreshChannels;
      MessageDlg(AppName, Format(_('Thêm %d kênh, cập nhật %d kênh.'), [a, u]), mtInformation, [mbOK], 0);
    end;
  finally
    od.Free;
  end;
end;

procedure TMainForm.CExport(Sender: TObject);
var
  sd: TSaveDialog;
begin
  sd := TSaveDialog.Create(Self);
  try
    sd.Filter := 'CSV (*.csv)|*.csv';
    sd.DefaultExt := 'csv';
    sd.FileName := 'tVideoAuto-kenh.csv';
    if sd.Execute then
    begin
      Store.ExportCsv(sd.FileName);
      OpenDocument(ExtractFilePath(sd.FileName));
    end;
  finally
    sd.Free;
  end;
end;

procedure TMainForm.HOpenFile(Sender: TObject);
begin
  if FileExists(HistPath) then
    OpenDocument(HistPath);
end;

procedure TMainForm.HOpenDir(Sender: TObject);
begin
  if HistCur >= 0 then
    OpenDocument(ExtractFilePath(HistPath))
  else
    OpenDocument(Store.Settings.OutputDir);
end;

procedure TMainForm.HOpenYt(Sender: TObject);
var
  k: Integer;
begin
  k := HistCur;
  if k >= 0 then
    ShowPostedLinks(FHist[k].Upload, FHist[k].Links);
end;

{ mở link đã đăng: một nơi → mở luôn; nhiều nơi (VD YouTube + Dailymotion) → menu chọn từng link.
  Chỗ lưu không mở bằng trình duyệt được (Drive / FTP không bật link chia sẻ) → bấm = sao chép. }
procedure TMainForm.ShowPostedLinks(const Yt, Links: string);
var
  l, u: string;
  i: Integer;
  it: TMenuItem;
  ics: array of string;
  p: TPoint;

  procedure AddOne(const AName, AUrl: string);
  begin
    if AUrl = '' then
      Exit;
    Insert(AName, FLinkNames, Length(FLinkNames));
    Insert(AUrl, FLinkUrls, Length(FLinkUrls));
  end;

begin
  FLinkUrls := nil;
  FLinkNames := nil;
  if Yt <> '' then
    AddOne('YouTube', Yt);
  for l in Links.Split([#10]) do
    if Pos('|', l) > 1 then
      AddOne(Copy(l, 1, Pos('|', l) - 1), Trim(Copy(l, Pos('|', l) + 1, MaxInt)));
  if Length(FLinkUrls) = 0 then
    Exit;
  if (Length(FLinkUrls) = 1) and (Pos('://', FLinkUrls[0]) > 0) then
  begin
    OpenURL(FLinkUrls[0]);
    Exit;
  end;
  if FLinkMenu = nil then
    FLinkMenu := TTvaPopup.Create(Self);
  FLinkMenu.Items.Clear;
  ics := nil;
  for i := 0 to High(FLinkUrls) do
  begin
    it := TMenuItem.Create(FLinkMenu);
    u := FLinkUrls[i];
    if Pos('://', u) > 0 then
    begin
      u := StringReplace(StringReplace(u, 'https://', '', []), 'www.', '', []);
      if Length(u) > 48 then
        u := Copy(u, 1, 46) + '…';
      it.Caption := FLinkNames[i] + ':  ' + u;
      Insert('square-play', ics, Length(ics));
    end
    else
    begin
      it.Caption := u + '  (' + _('sao chép') + ')';
      Insert('copy', ics, Length(ics));
    end;
    it.Tag := i;
    it.OnClick := @PostedLinkPick;
    FLinkMenu.Items.Add(it);
  end;
  it := TMenuItem.Create(FLinkMenu);
  it.Caption := '-';
  FLinkMenu.Items.Add(it);
  Insert('', ics, Length(ics));
  it := TMenuItem.Create(FLinkMenu);
  it.Caption := _('Sao chép tất cả link');
  it.Tag := -1;
  it.OnClick := @PostedLinkPick;
  FLinkMenu.Items.Add(it);
  Insert('copy', ics, Length(ics));
  FLinkMenu.SetIcons(ics);
  p := Mouse.CursorPos;
  FLinkMenu.PopUp(p.X, p.Y);
end;

procedure TMainForm.PostedLinkPick(Sender: TObject);
var
  k, i: Integer;
  all: string;
begin
  k := TMenuItem(Sender).Tag;
  if k < 0 then
  begin
    all := '';
    for i := 0 to High(FLinkUrls) do
      if Pos('://', FLinkUrls[i]) > 0 then
        all := all + FLinkNames[i] + ': ' + FLinkUrls[i] + LineEnding
      else
        all := all + FLinkUrls[i] + LineEnding;
    Clipboard.AsText := TrimRight(all);
  end
  else if k <= High(FLinkUrls) then
    if Pos('://', FLinkUrls[k]) > 0 then
      OpenURL(FLinkUrls[k])
    else
      Clipboard.AsText := FLinkUrls[k];
end;

{ ---------- thẻ Lịch đăng ---------- }

procedure TMainForm.RefreshSched;
var
  stamp, st, dests: string;
  i, n: Integer;
  it: TListItem;
  x: TSchedItem;
  hh: THistItems;
  selKeys: TStringList;
begin
  if FileExists(HistFile) then
    // thẻ đang mở: dựng lại mỗi phút (vạch "bây giờ", mục vừa qua giờ); thẻ ẩn: chỉ khi Lịch sử đổi / mỗi giờ (số chờ đăng trên thẻ)
    stamp := IntToStr(FileAge(HistFile)) + ':' + IntToStr(FileSizeOf(HistFile)) + ':' +
      IfThen(Pages.ActivePage = TsSched, FormatDateTime('hhnn', Now), FormatDateTime('hh', Now))
  else
    stamp := '-';
  if (stamp = FSchedStamp) or (FWkDrag >= 0) then   // đang kéo thẻ ở lịch tuần: không dựng lại (chỉ số thẻ phải giữ nguyên)
    Exit;
  FSchedStamp := stamp;
  // giữ dòng đang chọn qua lần dựng lại (theo thời gian + file, không theo vị trí)
  selKeys := TStringList.Create;
  for it in LvSched.Items do
    if it.Selected and (PtrInt(it.Data) - 1 <= High(FSched)) and (PtrInt(it.Data) >= 1) then
      selKeys.Add(FSched[PtrInt(it.Data) - 1].H.Time + '|' + FSched[PtrInt(it.Data) - 1].H.FilePath);
  hh := HistLoad(3000);
  FSched := SchedList(hh, Now);
  BestRefresh(hh);
  // số video còn chờ đăng hiện trên thẻ: "Lịch đăng (3)"
  n := 0;
  for i := 0 to High(FSched) do
    if FSched[i].Waiting or (FSched[i].YtAt > Now) then
      Inc(n);
  if n > 0 then
    TsSched.Caption := Format('%s (%d)', [_('Lịch đăng'), n])
  else
    TsSched.Caption := _('Lịch đăng');
  LvSched.Items.BeginUpdate;
  try
    LvSched.Items.Clear;
    for i := 0 to High(FSched) do
    begin
      x := FSched[i];
      if x.Waiting then
        st := IfThen(x.H.Upload <> '', _('Chờ tới giờ · YouTube đã hẹn'), _('Chờ tới giờ đăng'))
      else if (x.YtAt > Now) and (x.H.Upload <> '') then
        st := Format(_('YouTube tự công khai lúc %s'), [FormatDateTime('hh:nn dd/mm', x.YtAt)])
      else if (x.H.Upload <> '') or (x.H.Links <> '') then
        st := _('Đã đăng')
      else if x.H.Error <> '' then
        st := UpErrText(x.H.Error)
      else
        st := _('Chưa đăng');
      dests := HistDestNames(x.H, True);
      if x.Waiting and (x.H.RetryDests <> '') then
        dests := Trim(dests + IfThen(dests <> '', ' · ', '') + Format(_('chờ: %d nơi'),
          [Length(StringReplace(StringReplace(x.H.RetryDests, ',yt,', ',', []), ',,', ',', [rfReplaceAll]).Split([','], TStringSplitOptions.ExcludeEmpty))]));
      it := LvSched.Items.Add;
      it.Caption := FormatDateTime('hh:nn  dd/mm/yyyy', x.At);
      it.Data := Pointer(PtrInt(i + 1));
      it.SubItems.Add(st);
      it.SubItems.Add(IfThen(x.H.PostTitle <> '', x.H.PostTitle, x.H.Title));
      it.SubItems.Add(dests);
      it.SubItems.Add(x.H.SchedRule);
      it.SubItems.Add(x.H.FilePath);
      it.Selected := selKeys.IndexOf(x.H.Time + '|' + x.H.FilePath) >= 0;
    end;
  finally
    LvSched.Items.EndUpdate;
    selKeys.Free;
    if WeekPb <> nil then
      WeekPb.Invalidate;
  end;
end;

{ đăng ngay các nơi còn chờ giờ: đặt giờ hẹn = bây giờ rồi xếp việc (YouTube giữ giờ công khai đã hẹn trên YouTube) }
procedure TMainForm.SchPostNow(Sender: TObject);
var
  it: TListItem;
  k, n: Integer;
  now_: string;
begin
  n := 0;
  now_ := SchedIso(Now);
  for it in LvSched.Items do
    if it.Selected then
    begin
      k := PtrInt(it.Data) - 1;
      if (k < 0) or (k > High(FSched)) or not FSched[k].Waiting then
        Continue;
      HistSetRetry(FSched[k].H.Time, FSched[k].H.FilePath, now_, FSched[k].H.RetryRule, FSched[k].H.RetryDests);
      HistSetSched(FSched[k].H.Time, FSched[k].H.FilePath, now_, FSched[k].H.SchedRule);
      Inc(n);
    end;
  if n = 0 then
  begin
    MessageDlg(AppName, _('Chọn video đang "Chờ tới giờ đăng" (YouTube đã hẹn giờ công khai trên YouTube – đổi ở YouTube Studio nếu cần).'),
      mtInformation, [mbOK], 0);
    Exit;
  end;
  if JobMgr.QueueDueUploads > 0 then
    RefreshQueue;
  FSchedStamp := '';
  RefreshSched;
end;

procedure TMainForm.SchRemove(Sender: TObject);
var
  it: TListItem;
  k, n: Integer;
begin
  n := 0;
  for it in LvSched.Items do
    if it.Selected then
      Inc(n);
  if n = 0 then
    Exit;
  if MessageDlg(AppName, Format(_('Bỏ %d video khỏi lịch? Nền tảng còn chờ sẽ không tự đăng (file vẫn giữ, đăng lại từ Lịch sử).') + ' ' +
    _('Video YouTube đã hẹn giờ công khai thì đổi ở YouTube Studio.'), [n]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  for it in LvSched.Items do
    if it.Selected then
    begin
      k := PtrInt(it.Data) - 1;
      if (k < 0) or (k > High(FSched)) then
        Continue;
      HistSetRetry(FSched[k].H.Time, FSched[k].H.FilePath, '', '', '');
      HistSetSched(FSched[k].H.Time, FSched[k].H.FilePath, '', '');
    end;
  FSchedStamp := '';
  RefreshSched;
end;

procedure TMainForm.SchOpenFile(Sender: TObject);
var
  k: Integer;
begin
  if LvSched.Selected = nil then
    Exit;
  k := PtrInt(LvSched.Selected.Data) - 1;
  if (k >= 0) and (k <= High(FSched)) and FileExists(FSched[k].H.FilePath) then
    OpenDocument(FSched[k].H.FilePath);
end;

{ Lịch sử › Tải lên YouTube: các video đang chọn chưa tải lên + file còn trên máy → việc "Tải lên YouTube" ở Hàng đợi }
procedure TMainForm.HUpload(Sender: TObject);
var
  i: Integer;
  k: PtrInt;
  pick: array of THistItem;
  skipped, again: Integer;
  del, dupOk: Boolean;
begin
  pick := nil;
  skipped := 0;
  again := 0;
  for k in HistSelIdx do
    if (FHist[k].FilePath <> '') and not FHist[k].Deleted and FileExists(FHist[k].FilePath) then
    begin
      Insert(FHist[k], pick, Length(pick));
      if (FHist[k].Upload <> '') or (FHist[k].Links <> '') then
        Inc(again);
    end
    else
      Inc(skipped);
  if Length(pick) = 0 then
  begin
    MessageDlg(AppName, _('Chọn video có file còn trên máy (Ctrl / Shift + bấm để chọn nhiều).'), mtInformation, [mbOK], 0);
    Exit;
  end;
  if not PickUploadRule(Self, Length(pick), again, FUpRule, del, dupOk) then
    Exit;
  for i := 0 to High(pick) do
    JobMgr.AddUpload(pick[i], FUpRule, del, '', dupOk);
  if skipped > 0 then
    JobMgr.Event(Format(_('Bỏ qua %d video không còn file trên máy.'), [skipped]));
  JobMgr.Tick;
  Pages.ActivePage := TsQueue;
  RefreshQueue;
end;

{$I tva_main_lib.inc}
{$I tva_main_proc.inc}

procedure TMainForm.HRefresh(Sender: TObject);
begin
  RefreshHistory;
end;

procedure TMainForm.HClear(Sender: TObject);
begin
  if MessageDlg(AppName, _('Xóa toàn bộ lịch sử? (File video và danh sách chống tải trùng vẫn giữ.)'), mtConfirmation,
    [mbYes, mbNo], 0) = mrYes then
  begin
    HistClear;
    RefreshHistory;
  end;
end;

{ Lịch sử › Cắt clip nổi bật… (video / live đã tải, file còn trên máy) }
procedure TMainForm.HHighlights(Sender: TObject);
var
  k: PtrInt;
begin
  for k in HistSelIdx do
    if (FHist[k].FilePath <> '') and FileExists(FHist[k].FilePath) then
    begin
      PvOpenCut(FHist[k].FilePath);
      RefreshQueue;
      Exit;
    end;
  MessageDlg(AppName, _('Chọn video có file còn trên máy.'), mtInformation, [mbOK], 0);
end;

{ Lịch sử › Ảnh bìa…: chọn ảnh bìa cho video (phương án tự tạo từ chính video – lưu "<video>.thumb.jpg") }
procedure TMainForm.HThumb(Sender: TObject);
var
  k: PtrInt;
  cv: string;
begin
  for k in HistSelIdx do
    if (FHist[k].FilePath <> '') and FileExists(FHist[k].FilePath) then
    begin
      // đã chọn ảnh bìa → gắn vào thẻ Lịch sử ngay (xem / lưu được, cả khi chưa đăng)
      if ThumbDialog(Self, FHist[k].FilePath, FHist[k].Title) and FileExists(ThumbSidecar(FHist[k].FilePath)) then
      begin
        cv := HistKeepCover(ThumbSidecar(FHist[k].FilePath));
        if (cv <> '') and HistSetCover(FHist[k].Time, FHist[k].FilePath, cv) then
          RefreshHistory
        else if cv <> '' then
          DeleteFile(cv);
      end;
      Exit;
    end;
  MessageDlg(AppName, _('Chọn video có file còn trên máy.'), mtInformation, [mbOK], 0);
end;

{ Lịch sử › Ảnh bìa đã đăng…: xem cỡ lớn + Lưu ảnh… (bản giữ trong DataDir/history-covers – còn khi đã xoá video) }
procedure TMainForm.HCover(Sender: TObject);
var
  k: PtrInt;
begin
  for k in HistSelIdx do
    if FHist[k].Cover <> '' then
    begin
      CoverViewDialog(Self, FHist[k].Cover, IfThen(FHist[k].PostTitle <> '', FHist[k].PostTitle, FHist[k].Title));
      Exit;
    end;
  MessageDlg(AppName, _('Video này chưa có ảnh bìa đã tạo khi đăng.') + ' ' +
    _('Ảnh bìa được giữ lại từ lần đăng có Ảnh bìa tự động hoặc ảnh chọn ở Ảnh bìa….'), mtInformation, [mbOK], 0);
end;

type
  { Gợi ý AI chạy ở luồng nền (gọi mạng vài giây – không làm đơ giao diện) }
  TAiThread = class(TThread)
  public
    Title, Channel, Target, Transcript, Lang: string;
    Res: TAiSuggest;
    Ok: Boolean;
    Err: string;
  protected
    procedure Execute; override;
  end;

procedure TAiThread.Execute;
begin
  try
    Ok := AiSuggest(Title, Channel, Target, Transcript, Lang, Res, Err);
  except
    on E: Exception do
      Err := E.Message;
  end;
end;

{ Lịch sử › Gợi ý tiêu đề & hashtag (AI)…: tiêu đề gốc + phụ đề .srt cạnh video (nếu có) → 5 tiêu đề, mô tả, hashtag;
  chọn xong → nội dung đăng đã chốt (HistSetPost) cho lần Tải lên / đăng tiếp theo }
procedure TMainForm.HAiSuggest(Sender: TObject);
var
  k: PtrInt;
  h: THistItem;
  th: TAiThread;
  t, d, g: string;
begin
  if not AiReady then
  begin
    if MessageDlg(AppName, _('Gợi ý AI dùng khoá API Anthropic của bạn (trả phí theo lượt dùng, vài đồng mỗi lần gợi ý).') + LineEnding +
      _('Mở Cài đặt › Tải lên & đăng để dán khoá?'), mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    begin
      Pages.ActivePage := TsSettings;
      SetNav.ActivePage := TPanel(SetPages[4].Parent);
    end;
    Exit;
  end;
  h := Default(THistItem);
  for k in HistSelIdx do
  begin
    h := FHist[k];
    Break;
  end;
  if h.Time = '' then
    Exit;
  th := TAiThread.Create(True);
  th.FreeOnTerminate := False;
  th.Title := IfThen(h.Title <> '', h.Title, ChangeFileExt(ExtractFileName(h.FilePath), ''));
  th.Channel := h.Channel;
  th.Target := 'YouTube, TikTok, Facebook';
  th.Transcript := SrtPlainText(SidecarSrt(h.FilePath));
  th.Lang := IfThen(CurLang = 'en', 'en', 'vi');
  Screen.Cursor := crHourGlass;
  try
    th.Start;
    while not th.Finished do
    begin
      Application.ProcessMessages;
      Sleep(30);
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  try
    if not th.Ok then
    begin
      MessageDlg(AppName, th.Err, mtWarning, [mbOK], 0);
      Exit;
    end;
    if AiSuggestDialog(Self, th.Res.Titles, th.Res.Description, string.Join(' ', th.Res.Hashtags), t, d, g) and (t <> '') then
    begin
      HistSetPost(h.Time, h.FilePath, t, d, g);
      HistPinPost(h.Time, h.FilePath);   // lần đăng đầu cũng dùng đúng nội dung này (không điền lại theo mẫu quy tắc)
      JobMgr.Event(Format(_('Đã chốt nội dung đăng từ gợi ý AI: “%s”'), [t]));
      RefreshHistory;
    end;
  finally
    th.Free;
  end;
end;

{ Lịch sử › Thống kê: tính từ toàn bộ Lịch sử (không chỉ số dòng đang hiện) – đọc file ở đây một lần khi bấm }
procedure TMainForm.HStatsClick(Sender: TObject);
begin
  Screen.Cursor := crHourGlass;
  try
    FStatsItems := HistLoad(100000);
  finally
    Screen.Cursor := crDefault;
  end;
  StatsDialog(Self, FStatsItems);
  FStatsItems := nil;
end;

procedure TMainForm.HProcess(Sender: TObject);
begin
  if FileExists(HistPath) then
    ProcAddFiles([HistPath]);
  Pages.ActivePage := TsProc;
end;

{ Lịch sử → Kênh theo dõi: lấy trang kênh của video đã tải (lưu sẵn trong lịch sử; bản ghi cũ thì hỏi yt-dlp) }
procedure TMainForm.HWatch(Sender: TObject);
var
  src: TWatchSrcs;
  i, k: Integer;
begin
  src := nil;
  for k in HistSelIdx do
    begin
      SetLength(src, Length(src) + 1);
      src[High(src)].Url := FHist[k].Url;
      src[High(src)].ChannelUrl := FHist[k].ChannelUrl;
      src[High(src)].Channel := FHist[k].Channel;
      src[High(src)].Title := FHist[k].Title;
    end;
  if Length(src) = 0 then
  begin
    MessageDlg(AppName, _('Chọn một hoặc nhiều video trong Lịch sử (giữ Ctrl / Shift để chọn nhiều).'), mtInformation, [mbOK], 0);
    Exit;
  end;
  WatchFrom(src);
end;

{ Hàng đợi › chuột phải › Theo dõi kênh này }
procedure TMainForm.QWatch(Sender: TObject);
var
  j: TJob;
  src: TWatchSrcs;
  c: TChannel;
begin
  j := SelJob;
  if (j = nil) or (Pos('://', j.Url) = 0) then
    Exit;
  // việc do theo dõi kênh tạo ra → mở luôn hồ sơ kênh đó
  c := nil;
  if j.ChannelId <> '' then
  begin
    Store.Lock;
    try
      c := Store.ChannelById(j.ChannelId);
    finally
      Store.Unlock;
    end;
  end;
  if c <> nil then
  begin
    Pages.ActivePage := TsChannels;
    EditChannelObj(c);
    Exit;
  end;
  src := nil;
  SetLength(src, 1);
  JobMgr.Lock;
  try
    src[0].Url := j.Url;
    src[0].ChannelUrl := j.ChannelUrl;
    src[0].Channel := j.ChannelName;
    src[0].Title := j.Title;
  finally
    JobMgr.Unlock;
  end;
  WatchFrom(src);
end;

{ đưa kênh của các video vào Kênh theo dõi; kênh đã có → một kênh thì mở hồ sơ kênh, nhiều kênh thì báo bỏ qua }
procedure TMainForm.WatchFrom(const Src: TWatchSrcs);
var
  urls, names, skipped: TStringList;
  i, k, added: Integer;
  u, hd: string;
  p: TPlatform;
  c, exist: TChannel;
begin
  urls := TStringList.Create;
  names := TStringList.Create;
  skipped := TStringList.Create;
  try
    Screen.Cursor := crHourGlass;
    try
      for i := 0 to High(Src) do
      begin
        u := Src[i].ChannelUrl;
        if u = '' then
        begin
          // TikTok /@kenh/video/… hoặc /@kenh/live → @kenh ; còn lại hỏi yt-dlp
          p := DetectPlatform(Src[i].Url);
          hd := ExtractHandle(p, Src[i].Url);
          if (hd <> '') and (hd[1] = '@') and (p = plTikTok) then
            u := 'https://www.tiktok.com/' + hd
          else if Pos('://', Src[i].Url) > 0 then
          begin
            LblStatus.Caption := _('Đang tìm kênh của video…') + ' ' + Src[i].Title;
            Application.ProcessMessages;
            u := ChannelUrlOf(Src[i].Url);
          end;
        end;
        if u = '' then
          skipped.Add(Src[i].Title)
        else if urls.IndexOf(u) < 0 then
        begin
          urls.Add(u);
          names.Add(Src[i].Channel);
        end;
      end;
    finally
      Screen.Cursor := crDefault;
      RefreshStatus;
    end;
    added := 0;
    for i := 0 to urls.Count - 1 do
    begin
      p := DetectPlatform(urls[i]);
      hd := ExtractHandle(p, urls[i]);
      exist := Store.FindDuplicate(p, urls[i]);
      if exist <> nil then
      begin
        if urls.Count = 1 then
        begin
          // kênh đã có hồ sơ riêng → mở hồ sơ để xem / chỉnh
          Pages.ActivePage := TsChannels;
          EditChannelObj(exist);
          Exit;
        end;
        skipped.Add(names[i] + ' – ' + _('đã có trong Kênh theo dõi'));
        Continue;
      end;
      c := TChannel.Create;
      c.Url := urls[i];
      c.Platform := p;
      c.Handle := hd;
      c.Name := names[i];
      c.WatchNew := True;                       // tự tải video mới đăng (lần đầu chỉ đánh dấu video cũ)
      c.WatchLive := p in LivePlatforms;        // tự ghi live nếu nền tảng có live
      c.Rule := CurRuleName;
      c.Quality := Store.Settings.DefQuality;
      // một kênh → mở hộp thoại để xem lại / chỉnh; nhiều kênh → thêm luôn
      if (urls.Count = 1) and not EditChannel(Self, c, True) then
      begin
        c.Free;
        Continue;
      end;
      Store.Lock;
      try
        Store.Channels.Add(c);
      finally
        Store.Unlock;
      end;
      Inc(added);
      if ChanMonitor <> nil then
        ChanMonitor.CheckNow(c.Id);
    end;
    if added > 0 then
    begin
      Store.Save;
      RefreshChannels;
      Pages.ActivePage := TsChannels;
    end;
    if (urls.Count > 1) or (skipped.Count > 0) then
      MessageDlg(AppName, Format(_('Đã thêm %d kênh vào Kênh theo dõi (tự tải video mới, tự ghi live).'), [added]) +
        IfThen(skipped.Count > 0, LineEnding + LineEnding + _('Bỏ qua:') + LineEnding + skipped.Text, ''),
        mtInformation, [mbOK], 0);
  finally
    urls.Free;
    names.Free;
    skipped.Free;
  end;
end;

procedure TMainForm.FormDropFiles(Sender: TObject; const FileNames: array of string);
var
  ext: string;
begin
  // trang web đã lưu (.html) → tìm video trong mã nguồn; còn lại → bộ xử lý video
  if Length(FileNames) > 0 then
  begin
    ext := LowerCase(ExtractFileExt(FileNames[0]));
    if (ext = '.html') or (ext = '.htm') then
    begin
      OpenPageSource(ReadTextFile(FileNames[0]));
      Exit;
    end;
    // danh sách link (.txt / .csv) → Tải nhiều link
    if (ext = '.txt') or (ext = '.csv') then
    begin
      OpenBulk(ReadTextFile(FileNames[0]));
      Exit;
    end;
  end;
  ProcAddFiles(FileNames);
  Pages.ActivePage := TsProc;
end;

procedure TMainForm.PAddFiles(Sender: TObject);
var
  od: TOpenDialog;
  i: Integer;
begin
  od := TOpenDialog.Create(Self);
  try
    od.Options := od.Options + [ofAllowMultiSelect, ofFileMustExist];
    od.Filter := _('Video & âm thanh') + '|*.mp4;*.mkv;*.webm;*.mov;*.avi;*.flv;*.ts;*.m4v;*.mp3;*.m4a;*.wav;*.aac;*.opus|'
      + _('Tất cả file') + '|*';
    if (LvProc.Items.Count = 0) and DirectoryExists(Store.Settings.OutputDir) then
      od.InitialDir := Store.Settings.OutputDir;
    if od.Execute then
      ProcAddFiles(od.Files.ToStringArray);
  finally
    od.Free;
  end;
end;

procedure TMainForm.PRemove(Sender: TObject);
begin
  if (FPvSel <= 0) or (FPvSel > LvProc.Items.Count) then
    Exit;
  FreeAndNil(FPvEd);   // không lưu đoạn của video sắp bỏ
  FPvEdIdx := -1;
  LvProc.Items.Delete(FPvSel - 1);
  FPvSel := Min(FPvSel, LvProc.Items.Count);
  PvRefreshList;
  PvShow;
end;

procedure TMainForm.PClearList(Sender: TObject);
begin
  FreeAndNil(FPvEd);
  FPvEdIdx := -1;
  LvProc.Items.Clear;
  FPvSel := 0;
  PvRefreshList;
  PvShow;
end;

{ BẮT ĐẦU TẠO: mỗi video theo cài đặt có hiệu lực (chung / riêng) → việc Xử lý video ở Hàng đợi; video đã xếp rời danh sách }
procedure TMainForm.PRun(Sender: TObject);
var
  one: TStringList;
  i, k, n, skipped: Integer;
  outDir, spec, base, ttl: string;
  p, e: TProcItem;
  segs: TCutSegs;
  done: array of Boolean;
begin
  PvSaveEditor;
  if LvProc.Items.Count = 0 then
  begin
    MessageDlg(AppName, _('Thêm video cần xử lý trước (nút Thêm video hoặc kéo thả vào cửa sổ).'), mtInformation, [mbOK], 0);
    Exit;
  end;
  outDir := Trim(EProcOut.Text);
  if (outDir <> '') and not ForceDirectories(outDir) then
  begin
    MessageDlg(AppName, Format(_('Không tạo được thư mục: %s'), [outDir]), mtError, [mbOK], 0);
    Exit;
  end;
  if outDir <> Store.Settings.ProcOutDir then
  begin
    Store.Lock;
    try
      Store.Settings.ProcOutDir := outDir;
    finally
      Store.Unlock;
    end;
    Store.Save;
  end;
  n := 0;
  skipped := 0;
  SetLength(done, LvProc.Items.Count);
  one := TStringList.Create;
  try
    for i := 0 to LvProc.Items.Count - 1 do
    begin
      p := PvItem(i);
      e := PvEff(p);
      done[i] := False;
      one.Clear;
      one.Add(p.Path);
      base := ChangeFileExt(ExtractFileName(p.Path), '');
      segs := nil;
      if (e.CutMode = 2) or ((e.CutMode = 1) and p.Own) then
        segs := CutChosen(p.Cut);
      if Length(segs) > 0 then
      begin
        // đoạn đã chọn / đã chỉnh → mỗi đoạn một việc "trim=a-b;<định dạng>"
        for k := 0 to High(segs) do
        begin
          spec := 'trim=' + FloatToStr(segs[k].A, DotFmt) + '-' + FloatToStr(segs[k].B, DotFmt);
          if e.Spec <> '' then
            spec := spec + ';' + e.Spec;
          ttl := Format(_('%s – đoạn %d'), [base, k + 1]);
          Inc(n, JobMgr.AddProcess(one, spec, outDir, base + Format(' - clip %d', [k + 1]), e.PostRule, ttl));   {noi18n}
        end;
        done[i] := True;
      end
      else if e.CutMode = 1 then
      begin
        // theo chung: tìm đoạn hay lúc xử lý (bước highlights), mỗi đoạn chạy tiếp chuỗi định dạng
        spec := Format('highlights=%dx%d', [e.Cut.Count, e.Cut.Sec]);   {noi18n}
        if e.Spec <> '' then
          spec := spec + ';' + e.Spec;
        Inc(n, JobMgr.AddProcess(one, spec, outDir, '', e.PostRule, ''));
        done[i] := True;
      end
      else if e.Spec <> '' then
      begin
        Inc(n, JobMgr.AddProcess(one, e.Spec, outDir, '', e.PostRule, ''));
        done[i] := True;
      end
      else
        Inc(skipped);
    end;
  finally
    one.Free;
  end;
  FreeAndNil(FPvEd);
  FPvEdIdx := -1;
  for i := LvProc.Items.Count - 1 downto 0 do
    if done[i] then
      LvProc.Items.Delete(i);
  FPvSel := 0;
  FPvStep := 1;
  PvRefreshList;
  PvShow;
  JobMgr.Tick;
  JobMgr.Event(Format(_('Đã thêm %d việc xử lý vào Hàng đợi – video đã rời danh sách Xử lý video; xong sẽ có trong Lịch sử.'), [n]));
  if skipped > 0 then
    MessageDlg(AppName, Format(_('%d video chưa có gì để làm (cả video, giữ nguyên khung) – vẫn ở lại danh sách.'), [skipped]),
      mtInformation, [mbOK], 0);
  Pages.ActivePage := TsQueue;
end;

procedure TMainForm.PPresetChange(Sender: TObject);
var
  spec: string;
begin
  if CPreset.ItemIndex <= 0 then
    Exit;
  Store.Lock;
  try
    if CPreset.ItemIndex - 1 < Store.Presets.Count then
      spec := Store.Presets.ValueFromIndex[CPreset.ItemIndex - 1];
  finally
    Store.Unlock;
  end;
  ProcTrySpec(spec);
end;

procedure TMainForm.PSavePreset(Sender: TObject);
var
  nm: string;
  i: Integer;
begin
  if Length(FSteps) = 0 then
    Exit;
  nm := SpecSummary(StepsToSpec(FSteps));
  if CPreset.ItemIndex > 0 then
    nm := CPreset.Text;
  if not InputQuery(AppName, _('Tên mẫu xử lý:'), nm) then
    Exit;
  nm := Trim(StringReplace(nm, '=', '-', [rfReplaceAll]));
  if nm = '' then
    Exit;
  Store.Lock;
  try
    i := Store.Presets.IndexOfName(nm);
  finally
    Store.Unlock;
  end;
  if (i >= 0) and (MessageDlg(AppName, Format(_('Đã có mẫu "%s" – lưu đè bằng chuỗi hiện tại?'), [nm]), mtConfirmation,
    [mbYes, mbNo], 0) <> mrYes) then
    Exit;
  Store.Lock;
  try
    Store.Presets.Values[nm] := StepsToSpec(FSteps);
  finally
    Store.Unlock;
  end;
  Store.Save;
  FillPresets;
  CPreset.ItemIndex := CPreset.Items.IndexOf(nm);
end;

procedure TMainForm.PDelPreset(Sender: TObject);
var
  i: Integer;
begin
  if CPreset.ItemIndex <= 0 then
    Exit;
  if MessageDlg(AppName, Format(_('Xóa mẫu "%s"?'), [CPreset.Text]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  Store.Lock;
  try
    i := CPreset.ItemIndex - 1;   // ô chọn hiển thị tên đã dịch → xóa theo vị trí
    if (i >= 0) and (i < Store.Presets.Count) then
      Store.Presets.Delete(i);
  finally
    Store.Unlock;
  end;
  Store.Save;
  FillPresets;
end;

procedure TMainForm.PKindChange(Sender: TObject);
var
  k: TStepKind;
  v: string;
begin
  if CStepKind.ItemIndex < 0 then
    Exit;
  k := TStepKind(CStepKind.ItemIndex);
  CStepVal.Items.Clear;
  for v in StepChoices(k) do
    CStepVal.Items.Add(v);
  CStepVal.Text := StepDefault(k);
  CStepVal.Enabled := StepNeedsValue(k);
end;

procedure TMainForm.PAddStep(Sender: TObject);
var
  k: TStepKind;
  spec: string;
begin
  if CStepKind.ItemIndex < 0 then
    Exit;
  k := TStepKind(CStepKind.ItemIndex);
  spec := StepsToSpec(FSteps);
  if spec <> '' then
    spec := spec + ';';
  spec := spec + STEP_KEYS[k];
  if StepNeedsValue(k) then
    spec := spec + '=' + Trim(CStepVal.Text);
  if ProcTrySpec(spec) then
    CPreset.ItemIndex := 0;
end;

procedure TMainForm.PStepUp(Sender: TObject);
var
  i: Integer;
  t: TProcStep;
begin
  i := LbSteps.ItemIndex;
  if i < 1 then
    Exit;
  t := FSteps[i - 1];
  FSteps[i - 1] := FSteps[i];
  FSteps[i] := t;
  ProcSetSteps(FSteps);
  LbSteps.ItemIndex := i - 1;
end;

procedure TMainForm.PStepDown(Sender: TObject);
var
  i: Integer;
  t: TProcStep;
begin
  i := LbSteps.ItemIndex;
  if (i < 0) or (i >= High(FSteps)) then
    Exit;
  t := FSteps[i + 1];
  FSteps[i + 1] := FSteps[i];
  FSteps[i] := t;
  ProcSetSteps(FSteps);
  LbSteps.ItemIndex := i + 1;
end;

procedure TMainForm.PStepDel(Sender: TObject);
var
  i: Integer;
  st: TProcSteps;
begin
  i := LbSteps.ItemIndex;
  if i < 0 then
    Exit;
  st := Copy(FSteps);
  Delete(st, i, 1);
  ProcSetSteps(st);
  LbSteps.ItemIndex := Min(i, LbSteps.Items.Count - 1);
end;

procedure TMainForm.PSpecDone(Sender: TObject);
begin
  if Trim(ESpec.Text) <> StepsToSpec(FSteps) then
    ProcTrySpec(ESpec.Text);
end;

procedure TMainForm.PSpecKey(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    ProcTrySpec(ESpec.Text);
    Key := 0;
  end;
end;

procedure TMainForm.PBrowseOut(Sender: TObject);
var
  d: TSelectDirectoryDialog;
begin
  d := TSelectDirectoryDialog.Create(Self);
  try
    d.InitialDir := EProcOut.Text;
    if d.Execute then
      EProcOut.Text := d.FileName;
  finally
    d.Free;
  end;
end;

procedure TMainForm.RAdd(Sender: TObject);
var
  r: TRule;
begin
  r := TRule.Create;
  r.Name := _('Quy tắc mới');
  if EditRule(Self, r, True) then
  begin
    Store.Lock;
    try
      Store.Rules.Add(r);
    finally
      Store.Unlock;
    end;
    Store.Save;
    RefreshRules;
  end
  else
    r.Free;
end;

procedure TMainForm.REdit(Sender: TObject);
var
  r, tmp: TRule;
  old: string;
  i: Integer;
begin
  if LvRules.Selected = nil then
    Exit;
  r := TRule(LvRules.Selected.Data);
  tmp := TRule.Create;
  try
    tmp.Assign(r);
    old := r.Name;
    if EditRule(Self, tmp, False) then
    begin
      Store.Lock;
      try
        r.Assign(tmp);
        // đổi tên quy tắc → cập nhật các kênh đang dùng
        if not SameText(old, r.Name) then
          for i := 0 to Store.Channels.Count - 1 do
            if SameText(Store.Channel(i).Rule, old) then
              Store.Channel(i).Rule := r.Name;
      finally
        Store.Unlock;
      end;
      Store.Save;
      RefreshRules;
      RefreshChannels;
    end;
  finally
    tmp.Free;
  end;
end;

procedure TMainForm.RCopy(Sender: TObject);
var
  r: TRule;
begin
  if LvRules.Selected = nil then
    Exit;
  r := TRule.Create;
  r.Assign(TRule(LvRules.Selected.Data));
  r.Name := r.Name + _(' (bản sao)');
  Store.Lock;
  try
    Store.Rules.Add(r);
  finally
    Store.Unlock;
  end;
  Store.Save;
  RefreshRules;
end;

procedure TMainForm.RDelete(Sender: TObject);
var
  r: TRule;
begin
  if LvRules.Selected = nil then
    Exit;
  if Store.Rules.Count <= 1 then
  begin
    MessageDlg(AppName, _('Cần giữ ít nhất một quy tắc.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  r := TRule(LvRules.Selected.Data);
  if MessageDlg(AppName, Format(_('Xóa quy tắc "%s"? Kênh đang dùng sẽ chuyển sang quy tắc đầu tiên.'), [r.Name]),
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  Store.Lock;
  try
    Store.Rules.Remove(r);
  finally
    Store.Unlock;
  end;
  Store.Save;
  RefreshRules;
  RefreshChannels;
end;

procedure TMainForm.SSave(Sender: TObject);
const
  Browsers: array[0..6] of string = ('', 'chrome', 'edge', 'firefox', 'brave', 'safari', 'app');
var
  s: TSettings;
  err, oldLang: string;
  i, k, oldZoom: Integer;
begin
  s := Store.Settings;
  oldLang := s.Lang;
  oldZoom := s.Zoom;
  if not WindowValid(EMonWin.Text) or not WindowValid(EWindow.Text) then
  begin
    MessageDlg(AppName, _('Lịch / khung giờ chưa đúng. Ví dụ đúng: T2-T6 18:00-23:59; T7+CN · 01:00-06:00'), mtWarning, [mbOK], 0);
    Exit;
  end;
  if (Trim(ELiveDelay.Text) <> '') and not LiveDelayRange(ELiveDelay.Text, i, k) then
  begin
    MessageDlg(AppName, _('Thời gian chờ trước khi ghi live chưa đúng. Ví dụ: 3-9 (giây) hoặc 0.'), mtWarning, [mbOK], 0);
    Exit;
  end;
  // file cookies: JSON / thiếu dòng đầu thì app tự chuyển; không đọc được thì báo (app bỏ qua cookie thay vì làm hỏng mọi lần tải)
  if (Trim(ECookieFile.Text) <> '') and (UsableCookiesFile(Trim(ECookieFile.Text), err) = '') then
    MessageDlg(AppName, err + LineEnding + _('Mọi lần tải sẽ chạy không có cookie cho tới khi chọn lại file.'), mtWarning, [mbOK], 0);
  if (XAutoStart.Checked <> StartupEnabled) or XAutoStart.Checked then
    if not SetStartup(XAutoStart.Checked, err) then
    begin
      MessageDlg(AppName, err, mtError, [mbOK], 0);
      XAutoStart.Checked := StartupEnabled;
    end;
  if XAutoStart.Checked and not XMonitor.Checked then
    XMonitor.Checked := True;   // khởi động cùng máy để theo dõi kênh
  Store.Lock;
  try
    s.OutputDir := Trim(EOut.Text);
    if s.OutputDir = '' then
      s.OutputDir := DefaultOutputDir;
    s.MaxParallel := SPar.Value;
    s.MaxLive := SLive.Value;
    s.MaxPerSite := SPerSite.Value;
    s.RequestGap := SReqGap.Value;
    s.LiveBudget := SLiveBudget.Value;
    s.PreferH264 := XH264.Checked;
    s.RateLimit := Trim(ERate.Text);
    s.Proxy := Trim(EProxy.Text);
    s.NewWindow := Trim(EWindow.Text);
    s.CookiesBrowser := Browsers[Max(0, CCookie.ItemIndex)];
    s.CookiesFile := Trim(ECookieFile.Text);
    s.GoogleClientId := Trim(EClientId.Text);
    s.GoogleClientSecret := Trim(EClientSecret.Text);
    s.YtDailyMax := SpYtMax.Value;
    s.YtQuotaSync := XYtSync.Checked;
    s.TrackViews := XTrackViews.Checked;
    s.ThumbSwap := XThumbSwap.Checked;
    s.HotDir := Trim(EHotDir.Text);
    s.AiKey := IfThen(Trim(EAiKey.Text) <> '', Protect(Trim(EAiKey.Text)), '');
    case CAiModel.ItemIndex of
      1: s.AiModel := 'claude-sonnet-5-6';
      2: s.AiModel := 'claude-haiku-5-5';
    else
      s.AiModel := 'claude-opus-5-6';
    end;
    if (CHotRule.ItemIndex >= 0) and (CHotRule.ItemIndex < Store.Rules.Count) then
      s.HotRule := Store.Rule(CHotRule.ItemIndex).Name;
    s.SubModel := SUB_MODELS[Max(0, CSubModel.ItemIndex)];
    s.SubLang := SUB_LANG_KEYS[Max(0, CSubLang.ItemIndex)];
    s.MonitorOn := XMonitor.Checked;
    s.AutoStart := XAutoStart.Checked;
    s.MonitorWindow := Trim(EMonWin.Text);
    s.LiveDelay := Trim(ELiveDelay.Text);
    s.RetryMax := SRetry.Value;
    s.ApplyCaution(FCaution);   // mức đặt sẵn ghi đè 4 giá trị giãn cách; Tuỳ chỉnh giữ giá trị trong ô
    s.TikCodec := Max(0, CTikCodec.ItemIndex);
    s.MinFreeMB := SMinFree.Value;
    s.CleanMode := Max(0, CClean.ItemIndex);
    s.CleanDays := SCleanDays.Value;
    s.CleanFreeGB := SCleanGB.Value;
    if (CCleanArc.ItemIndex >= 0) and (CCleanArc.ItemIndex <= High(FCleanAccIds)) then
      s.CleanArchive := FCleanAccIds[CCleanArc.ItemIndex];
    if (s.MinFreeMB > 0) and (s.MinFreeMB < MIN_FREE_MB) then
      s.MinFreeMB := MIN_FREE_MB;
    s.MinimizeToTray := XTray.Checked;
    s.AutoArchive := XArchive.Checked;
    s.UpdateCheck := XUpdCheck.Checked;
    if XClip.Checked and not s.ClipWatch then
      FClipInit := False;   // vừa bật: không gợi ý link đang có sẵn trong bảng tạm
    s.ClipWatch := XClip.Checked;
    s.ClipMax := EnsureRange(SClipMax.Value, 1, 5);
    ClipNotes.SetMax(s.ClipMax);
    if not s.ClipWatch then
      ClipNotes.Clear;
    s.TgOn := XTg.Checked;
    s.McpOn := XMcpOn.Checked;
    s.McpWrite := XMcpWrite.Checked;
    s.McpUpload := XMcpUpload.Checked;
    s.McpRemote := XMcpRemote.Checked;
    s.TgToken := IfThen(Trim(ETgToken.Text) <> '', Protect(Trim(ETgToken.Text)), '');
    s.TgChats := Trim(ETgChats.Text);
    s.TgLive := XTgLive.Checked;
    s.TgAuto := XTgAuto.Checked;
    s.TgFile := XTgFile.Checked;
    s.StartMinimized := XStartMin.Checked;
    s.NotifyLive := XNotify.Checked;
    case CLang.ItemIndex of
      1: s.Lang := 'vi';
      2: s.Lang := 'en';
    else
      s.Lang := 'auto';
    end;
    if CZoom.ItemIndex >= 0 then
      s.Zoom := UI_ZOOMS[CZoom.ItemIndex];
  finally
    Store.Unlock;
  end;
  ForceDirectories(s.OutputDir);
  Store.Save;
  SyncQuickOpts;     // H.264 đổi → ô Hồ sơ có thể thành "(Tùy chỉnh)"
  RestartTelegram;
  if XMcpRemote.Checked and (McpRemoteUrl = '') then
    McpNewToken;     // bật MCP từ xa lần đầu: tạo mã kết nối
  RestartMcp;
  ShowMcpUrl;
  RefreshStatus;
  if (s.Lang <> oldLang) or (s.Zoom <> oldZoom) then
    QueueRelive   // áp dụng ngay, không mở lại app
  else
    MessageDlg(AppName, _('Đã lưu cài đặt.'), mtInformation, [mbOK], 0);
end;

procedure TMainForm.SBrowseOut(Sender: TObject);
var
  d: TSelectDirectoryDialog;
begin
  d := TSelectDirectoryDialog.Create(Self);
  try
    d.InitialDir := EOut.Text;
    if d.Execute then
      EOut.Text := d.FileName;
  finally
    d.Free;
  end;
end;

procedure TMainForm.SBrowseHot(Sender: TObject);
var
  d: TSelectDirectoryDialog;
begin
  d := TSelectDirectoryDialog.Create(Self);
  try
    d.InitialDir := EHotDir.Text;
    if d.Execute then
      EHotDir.Text := d.FileName;
  finally
    d.Free;
  end;
end;

procedure TMainForm.SBrowseCookie(Sender: TObject);
var
  od: TOpenDialog;
begin
  od := TOpenDialog.Create(Self);
  try
    od.Filter := 'cookies.txt|*.txt|*.*|*.*';
    if od.Execute then
      ECookieFile.Text := od.FileName;
  finally
    od.Free;
  end;
end;

procedure TMainForm.SInstall(Sender: TObject);
begin
  if FBg = nil then
  begin
    // cài lại: xóa bản cũ trong thư mục tools để tải bản mới
    DeleteFile(ToolsDir + ExeName({$IFDEF DARWIN}'yt-dlp_macos'{$ELSE}'yt-dlp'{$ENDIF}));
    DeleteFile(ToolsDir + ExeName('ffmpeg'));
    DeleteFile(ToolsDir + ExeName('ffprobe'));
    DeleteFile(ToolsDir + ExeName('deno'));
  end;
  StartBg(1);
end;

{ trạng thái Phụ đề tự động: whisper.cpp + mô hình đang chọn }
procedure TMainForm.ShowSubs;
var
  m: string;
  ok: Boolean;
begin
  m := SUB_MODELS[Max(0, CSubModel.ItemIndex)];
  ok := (WhisperExe <> '') and SubModelReady(m);
  if ok then
    LblSubs.Caption := _('Sẵn sàng – whisper.cpp: ') + WhisperExe
  else
    LblSubs.Caption := IfThen(WhisperExe = '', _('Chưa có whisper.cpp.') + ' ', '') +
      IfThen(not SubModelReady(m), Format(_('Chưa tải mô hình %s.'), [m]), '');
  LblSubs.Font.Color := IfThen(ok, ClrOk, ClrMuted);
end;

{ đổi mô hình → chỉ cập nhật trạng thái; bấm nút → lưu lựa chọn rồi tải }
procedure TMainForm.SSubsGet(Sender: TObject);
begin
  if Sender = CSubModel then
  begin
    ShowSubs;
    Exit;
  end;
  Store.Settings.SubModel := SUB_MODELS[Max(0, CSubModel.ItemIndex)];
  Store.Settings.SubLang := SUB_LANG_KEYS[Max(0, CSubLang.ItemIndex)];
  Store.Save;
  StartBg(6);
end;

procedure TMainForm.SUpdate(Sender: TObject);
begin
  StartBg(2);
end;

procedure TMainForm.SConnect(Sender: TObject);
begin
  // lưu Client ID / Secret trước khi đăng nhập
  Store.Settings.GoogleClientId := Trim(EClientId.Text);
  Store.Settings.GoogleClientSecret := Trim(EClientSecret.Text);
  Store.Save;
  StartBg(3);
end;

procedure TMainForm.SDisconnect(Sender: TObject);
begin
  if LvYt.Selected = nil then
  begin
    MessageDlg(AppName, _('Chọn một kênh trong bảng trước.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  if MessageDlg(AppName, Format(_('Gỡ kênh YouTube "%s" khỏi tVideoAuto? Video đã đăng vẫn giữ nguyên trên YouTube; quy tắc dùng kênh này sẽ không tải lên được tới khi kết nối lại.'),
    [LvYt.Selected.Caption]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  YtRemoveAccount(PString(LvYt.Selected.Data)^);
  RefreshAccounts;
end;

procedure TMainForm.SGuide(Sender: TObject);
var
  id, sec: string;
begin
  if not ShowYtGuide(Self, id, sec) then
    Exit;
  EClientId.Text := id;
  EClientSecret.Text := sec;
  Store.Settings.GoogleClientId := id;
  Store.Settings.GoogleClientSecret := sec;
  Store.Save;
  MessageDlg(AppName, _('Đã nhập khóa Google. Bấm "Kết nối tài khoản" cho từng kênh YouTube muốn thêm.'), mtInformation, [mbOK], 0);
end;

procedure TMainForm.MonitorClick(Sender: TObject);
begin
  if ChanMonitor = nil then
    Exit;
  ChanMonitor.Enabled := not ChanMonitor.Enabled;
  if ChanMonitor.Enabled then
    ChanMonitor.CheckNow('');
  BtnMonitor.Caption := IfThen(ChanMonitor.Enabled, _('Theo dõi: BẬT'), _('Theo dõi: TẮT'));
  if ChanMonitor.Enabled then BtnMonitor.Kind := bkOk else BtnMonitor.Kind := bkLight;
  MiMonitor.Checked := ChanMonitor.Enabled;
end;

procedure TMainForm.AboutClick(Sender: TObject);
begin
  ShowAbout(Self, @SCheckUpdate, @HelpClick);
end;

procedure TMainForm.SettingsClick(Sender: TObject);
begin
  Pages.ActivePage := TsSettings;
end;

{ Hướng dẫn sử dụng nhúng trong app (không cần mạng): cửa sổ WebView2 (Windows) hoặc trình duyệt mặc định }
procedure TMainForm.HelpClick(Sender: TObject);
begin
  // Giới thiệu › Hướng dẫn dòng lệnh (Tag 18) → mở thẳng mục 18
  if (Sender is TComponent) and (TComponent(Sender).Tag = 18) then
    ShowGuide(gkUser, '18')
  else
    ShowGuide(gkUser);
end;

{ F1: mở Hướng dẫn đúng mục của thẻ đang xem (số mục giống nhau ở bản Việt / Anh) }
procedure TMainForm.FormKey(Sender: TObject; var Key: Word; Shift: TShiftState);
const
  TabSec: array[0..7] of string = ('4', '5', '6', '7', '9', '10', '14', '15');
begin
  if (Key = VK_OEM_COMMA) and (Shift = [ssCtrl]) then
  begin
    Key := 0;
    SettingsClick(nil);
  end
  else if ((Key = VK_F) and (Shift = [ssCtrl, ssShift])) or ((Key = VK_F) and (Shift = [ssCtrl]) and (Pages.ActivePage = TsLibrary)) then
  begin
    // Ctrl+Shift+F: Thư viện – tìm video trên máy
    Key := 0;
    Pages.ActivePage := TsLibrary;
    PagesChange(nil);
    if ELibFind.CanFocus then
      ELibFind.SetFocus;
  end
  else if (Key = VK_F1) and (Shift = []) then
  begin
    Key := 0;
    if Pages.ActivePageIndex in [0..7] then
      ShowGuide(gkUser, TabSec[Pages.ActivePageIndex])
    else
      ShowGuide(gkUser);
  end;
end;

{ ---------- thanh đầu: ngôn ngữ, cỡ chữ, cập nhật ---------- }

procedure TMainForm.LayoutHeader;
var
  x: Integer;
  procedure Put(B: TTvaButton);
  begin
    if not B.Visible then
      Exit;
    B.Height := S(34);
    B.FitWidth;
    B.SetBounds(x, S(13), B.Width, S(34));
    Inc(x, B.Width + IfThen(B = BtnUpd, S(10), S(4)));
  end;
begin
  x := S(10);
  Put(BtnUpd);
  Put(BtnLang);
  Put(BtnZoom);
  Put(BtnHelp);
  Put(BtnAbout);
  Put(BtnSettings);   // Cài đặt ở góc phải ngoài cùng (sau Giới thiệu)
  HdrBar.Width := x + S(2);
end;

procedure TMainForm.LangClick(Sender: TObject);
var
  p: TPoint;
begin
  case Store.Settings.Lang of
    'vi': LangMenu.Items[0].Checked := True;
    'en': LangMenu.Items[1].Checked := True;
  else
    LangMenu.Items[2].Checked := True;
  end;
  p := BtnLang.ClientToScreen(Point(0, BtnLang.Height));
  LangMenu.PopUp(p.X, p.Y);
end;

procedure TMainForm.LangPick(Sender: TObject);
var
  v: string;
begin
  case (Sender as TMenuItem).Tag of
    0: v := 'vi';
    1: v := 'en';
  else
    v := 'auto';
  end;
  if v = Store.Settings.Lang then
    Exit;
  Store.Lock;
  Store.Settings.Lang := v;
  Store.Unlock;
  Store.Save;
  QueueRelive;   // áp dụng ngay – dựng lại giao diện sau khi menu đóng
end;

procedure TMainForm.ZoomClick(Sender: TObject);
var
  p: TPoint;
begin
  p := BtnZoom.ClientToScreen(Point(0, BtnZoom.Height));
  ZoomMenu.PopUp(p.X, p.Y);
end;

procedure TMainForm.ZoomPick(Sender: TObject);
var
  z: Integer;
begin
  z := (Sender as TMenuItem).Tag;
  (Sender as TMenuItem).Checked := True;
  if z = Store.Settings.Zoom then
    Exit;
  Store.Lock;
  Store.Settings.Zoom := z;
  Store.Unlock;
  Store.Save;
  QueueRelive;
end;

{ ---------- đổi ngôn ngữ / cỡ chữ áp dụng ngay (dựng lại giao diện, không mở lại app) ----------
  Giao diện dựng bằng mã một lần theo ngôn ngữ (_()) và cỡ chữ (S() / FS()) → đổi thì dựng lại TOÀN BỘ giao diện
  trong CÙNG cửa sổ (giữ vị trí, kích thước, phóng to, khay hệ thống, Application.MainForm) – cùng cách tNetKit:
    1. chụp trạng thái người dùng chọn / gõ (TUiSnap – thẻ, trang Cài đặt, ô nhập, ô chọn) + dữ liệu chỉ có trong
       bộ nhớ của giao diện: danh sách video thẻ Xử lý video (TProcItem ở bảng ẩn LvProc – tách khỏi dòng trước khi huỷ),
       thẻ gợi ý từ bảng tạm (ClipNotes), nhật ký công cụ (MemoLog), đoạn đang chỉnh ở trình cắt (PvSaveEditor);
    2. huỷ mọi component của form trừ Timer / MovedTimer / khay (+ menu khay);
    3. xoá con trỏ cũ trỏ tới component đã huỷ (chỉ quét khối trường giao diện FUiFirst … FUiLast), I18nInit / UiZoom đã
       đổi, BuildUI lại (FBuilt: không đặt lại cửa sổ, không tạo lại khay / đồng hồ, không chạy biến chụp ảnh);
    4. nạp lại từ dữ liệu & trạng thái nằm ngoài giao diện rồi khôi phục.
  Việc dài KHÔNG dừng vì không nằm trong component nào: Hàng đợi (JobMgr – yt-dlp / ffmpeg / ghi live / xử lý / tải lên),
  theo dõi kênh (ChanMonitor), Telegram, MCP 127.0.0.1 + từ xa, Lịch đăng / thư mục nóng / inbox extension (Timer giữ
  nguyên), và các luồng trong trường của form: quét / ảnh bìa / chuyển file Thư viện (FLibScan, FLibThumbs, FLibMover),
  việc nền (FBg – cài công cụ, đăng nhập Google…), kiểm tra / tải bản mới (FUpd), đọc thông tin video (FProbe), khung hình /
  phát thử thẻ Xuất (FPvThumb / FPvTrial), mở link rút gọn (FClipExp). Việc thoát app (dừng dịch vụ, lưu, cài bản mới,
  nhả khoá một phiên) ở FormCloseQuery / FormDestroy – không chạy. }

{$IFDEF WINDOWS}
const
  WM_SETREDRAW_ = $000B;   // WM_SETREDRAW (không dùng unit Windows – trùng tên DeleteFile / CopyFile…)
{$ENDIF}

procedure TMainForm.QueueRelive;
begin
  if FReliveQueued then
    Exit;
  FReliveQueued := True;
  // chạy sau khi menu / nút gọi đã xong – huỷ chính menu đang bấm trong lúc xử lý sự kiện của nó là lỗi
  Application.QueueAsyncCall(@ReliveAsync, 0);
end;

{ hộp thoại modal đang mở (Sửa quy tắc, chọn tệp…) hoặc cửa sổ chính đang bị khoá (hộp kết nối tài khoản) – không thể huỷ
  chủ của nó → hoãn tới khi hộp thoại đóng (FRelivePending) }
function TMainForm.CanRebuild: Boolean;
var
  i: Integer;
begin
  Result := not FRebuilding and Enabled;
  if not Result then
    Exit;
  for i := 0 to Screen.FormCount - 1 do
    if (Screen.Forms[i] <> Self) and (fsModal in Screen.Forms[i].FormState) then
      Exit(False);
  if Screen.ActiveForm <> nil then
    if (Screen.ActiveForm <> Self) and (fsModal in Screen.ActiveForm.FormState) then
      Exit(False);
end;

procedure TMainForm.ReliveAsync(Data: PtrInt);
var
  phase: Integer;
begin
  FReliveQueued := False;
  if FQuitting then
    Exit;
  if not CanRebuild then
  begin
    // đang mở hộp thoại (sửa quy tắc, chọn tệp, kết nối tài khoản…): không hỏi mở lại – hoãn, TimerTick tự áp dụng khi hộp thoại đóng
    FRelivePending := True;
    if LblStatus <> nil then
      LblStatus.Caption := _('Ngôn ngữ / cỡ chữ mới sẽ áp dụng ngay khi đóng hộp thoại đang mở.');
    Exit;
  end;
  FRelivePending := False;
  phase := 0;
  try
    I18nInit(Store.Settings.Lang);
    TranslateLclStrings;
    UiZoom := Store.Settings.Zoom;
    phase := RebuildUI;   // 2 = đã huỷ giao diện cũ
  except
    on E: Exception do
    begin
      if phase < 2 then
        phase := 2;   // RebuildUI ném lỗi thì không biết đã huỷ tới đâu – coi như giao diện hỏng
      MessageDlg(AppName, _('Không áp dụng ngay được ngôn ngữ / cỡ chữ mới: ') + E.Message + LineEnding + LineEnding +
        _('tVideoAuto sẽ mở lại để áp dụng.'), mtWarning, [mbOK], 0);
      FRelaunch := True;
      FQuitting := True;
      Close;
    end;
  end;
end;

{ mục menu tạo bằng NewItem (Owner = nil) không nằm trong cây sở hữu – chỉ nằm trong cây Items của menu }
procedure AddMenuItems(L: TFPList; M: TMenuItem);
var
  j: Integer;
begin
  for j := 0 to M.Count - 1 do
  begin
    if L.IndexOf(M.Items[j]) < 0 then
      L.Add(M.Items[j]);
    AddMenuItems(L, M.Items[j]);
  end;
end;

{ huỷ mọi component của form trừ Timer / MovedTimer / khay; xong thì gán nil mọi trường giao diện còn trỏ vào cái đã huỷ }
procedure TMainForm.DestroyUi;
var
  freed: TFPList;
  keep: TFPList;

  procedure Collect(C: TComponent);
  var
    j: Integer;
  begin
    freed.Add(C);
    for j := 0 to C.ComponentCount - 1 do
      Collect(C.Components[j]);
    if C is TMenu then
      AddMenuItems(freed, TMenu(C).Items);
    if C is TWinControl then
      for j := 0 to TWinControl(C).ControlCount - 1 do
        if freed.IndexOf(TWinControl(C).Controls[j]) < 0 then
          Collect(TWinControl(C).Controls[j]);
  end;

  function Kept(C: TComponent): Boolean;
  begin
    Result := keep.IndexOf(C) >= 0;
  end;

var
  i: Integer;
  p: PPointer;
  c: TComponent;
begin
  freed := TFPList.Create;
  keep := TFPList.Create;
  try
    keep.Add(Timer);
    keep.Add(MovedTimer);
    if Tray <> nil then
      keep.Add(Tray);
    if TrayMenu <> nil then
    begin
      keep.Add(TrayMenu);
      AddMenuItems(keep, TrayMenu.Items);
    end;
    for i := 0 to ComponentCount - 1 do
      if not Kept(Components[i]) then
        Collect(Components[i]);
    // huỷ từ cuối – component huỷ thì tự rời danh sách của chủ (và có thể kéo theo con), nên tìm lại mỗi lượt
    repeat
      c := nil;
      for i := ComponentCount - 1 downto 0 do
        if not Kept(Components[i]) then
        begin
          c := Components[i];
          Break;
        end;
      if c <> nil then
        c.Free;
    until c = nil;
    // control còn gắn vào form mà không thuộc form (hiếm) cũng huỷ
    for i := ControlCount - 1 downto 0 do
      if not Kept(Controls[i]) then
        Controls[i].Free;
    { xoá con trỏ cũ: trường giao diện (khối FUiFirst…FUiLast – chỉ trường kiểu component) còn trỏ vào component vừa
      huỷ thì gán nil – BuildUI gán lại cái nó tạo; cái tạo có điều kiện / khi cần (menu link đã đăng, trình cắt…) thành
      nil thay vì trỏ vào vùng nhớ đã giải phóng. Không quét ngoài khối: số / chuỗi / mảng động không bao giờ bị ghi đè }
    p := PPointer(@FUiFirst);
    Inc(p);
    while PtrUInt(p) < PtrUInt(@FUiLast) do
    begin
      if (p^ <> nil) and (freed.IndexOf(p^) >= 0) then
        p^ := nil;
      Inc(p);
    end;
  finally
    keep.Free;
    freed.Free;
  end;
  // mảng động chứa component (ngoài khối) – BuildSettings tạo lại; SetPages dựng bằng cách nối thêm nên phải về rỗng
  SetPages := nil;
  LblMcpCli := nil;
  LblLink := nil;
  LnkMove := nil;
  LnkAbout := nil;
end;

{ kiểm tra khối trường giao diện (chạy thử – TVA_RELIVE_LOG): mọi ô giữa FUiFirst và FUiLast là nil hoặc trỏ tới một
  component còn sống thuộc form – phát hiện trường không phải component lọt vào khối, hoặc con trỏ treo (mục menu tính
  theo cây Items). Trả về '' nếu ổn, không thì mô tả ô sai đầu tiên }
function TMainForm.CheckUiFields: string;
var
  live: TFPList;
  p: PPointer;
  n: Integer;

  procedure Collect(C: TComponent);
  var
    j: Integer;
  begin
    live.Add(C);
    for j := 0 to C.ComponentCount - 1 do
      Collect(C.Components[j]);
    if C is TMenu then
      AddMenuItems(live, TMenu(C).Items);
  end;

begin
  Result := '';
  if PtrUInt(@FUiLast) <= PtrUInt(@FUiFirst) then
    Exit('FUiLast <= FUiFirst');  {noi18n}
  live := TFPList.Create;
  try
    Collect(Self);
    p := PPointer(@FUiFirst);
    Inc(p);
    n := 0;
    while PtrUInt(p) < PtrUInt(@FUiLast) do
    begin
      if (p^ <> nil) and (live.IndexOf(p^) < 0) then
        Exit(Format('slot %d (offset %d): %p not a live component', [n,  {noi18n}
          PtrUInt(p) - PtrUInt(Self), p^]));
      Inc(p);
      Inc(n);
    end;
  finally
    live.Free;
  end;
end;

{ dựng lại giao diện theo ngôn ngữ / cỡ chữ hiện tại; trả về 2 khi xong }
function TMainForm.RebuildUI: Integer;
var
  snap: TUiSnap;
  ws: TWindowState;
  procs: TList;
  clips: TStringList;
  logTxt, toolsCap: string;
  toolsClr: TColor;
  pvSel, pvStep, libScope, i: Integer;
  pi: TProcItem;
  it: TListItem;
begin
  Result := 0;
  FRebuilding := True;
  Timer.Enabled := False;
  snap := TUiSnap.Create;
  procs := TList.Create;
  clips := TStringList.Create;
  try
    // 1. chụp trạng thái
    snap.Capture(Self);
    ws := WindowState;
    PvSaveEditor;   // đoạn đang chỉnh ở trình cắt → TProcItem
    pvSel := FPvSel;
    pvStep := FPvStep;
    // danh sách video thẻ Xử lý video chỉ có trong bảng ẩn LvProc: tách TProcItem khỏi dòng (OnDeletion không giải phóng)
    LvProc.OnDeletion := nil;
    for i := 0 to LvProc.Items.Count - 1 do
    begin
      procs.Add(LvProc.Items[i].Data);
      LvProc.Items[i].Data := nil;
    end;
    ClipNotes.SaveTo(clips);
    logTxt := MemoLog.Text;
    toolsCap := LblTools.Caption;
    toolsClr := LblTools.Font.Color;
    libScope := FLibScope;
    Result := 1;

    // 2. huỷ giao diện cũ
    DisableAutoSizing;
    {$IFDEF WINDOWS}
    SendMessage(Handle, WM_SETREDRAW_, 0, 0);   // Windows: không vẽ dở dang trong lúc huỷ / dựng (đỡ nháy)
    {$ENDIF}
    try
      Result := 2;
      DestroyUi;
      FPvEdIdx := -1;
      FSchedStamp := '';   // Lịch đăng: dựng lại danh sách dù Lịch sử chưa đổi
      FHistStamp := '';

      // 3. dựng lại
      BuildUI;
      LoadSettingsUI;
      // Xử lý video: trả các video vào bảng ẩn (cùng cột như ProcAddFiles)
      for i := 0 to procs.Count - 1 do
      begin
        pi := TProcItem(procs[i]);
        if pi = nil then
          Continue;
        it := LvProc.Items.Add;
        it.Data := pi;
        it.Caption := ExtractFileName(pi.Path);
        it.SubItems.Add(ExtractFilePath(pi.Path));
        it.SubItems.Add(HumanBytes(pi.Size));
        it.SubItems.Add('');
        it.SubItems.Add('');
        ProcRowUpdate(it);
      end;
      procs.Clear;
      FPvSel := pvSel;
      FPvStep := pvStep;
      PvRefreshList;
      PvShow;
      ClipNotes.LoadFrom(clips);
      MemoLog.Text := logTxt;
      if FBg <> nil then   // việc nền đang chạy: giữ chữ trạng thái; không thì đọc lại phiên bản công cụ (chữ theo ngôn ngữ mới)
      begin
        LblTools.Caption := toolsCap;
        LblTools.Font.Color := toolsClr;
      end
      else
        StartBg(4);
      RefreshChannels;
      RefreshRules;
      RefreshHistory;
      RefreshAccounts;
      RefreshVerBtn;
      FLibScope := libScope;
      if FLibScan <> nil then   // đang quét Thư viện – luồng chạy tiếp, LibPoll cập nhật
      begin
        BtnLibScan.Caption := _('Dừng quét');
        BtnLibScan.Icon := 'square';
        BarResize(BtnLibScan.Parent);
      end
      else if FLibScanned then
        LibFill;
      BtnMonitor.Caption := IfThen((ChanMonitor <> nil) and ChanMonitor.Enabled, _('Theo dõi: BẬT'), _('Theo dõi: TẮT'));
      if (ChanMonitor <> nil) and ChanMonitor.Enabled then BtnMonitor.Kind := bkOk else BtnMonitor.Kind := bkLight;
      SetTrayCaptions;
    finally
      EnableAutoSizing;
      {$IFDEF WINDOWS}
      SendMessage(Handle, WM_SETREDRAW_, 1, 0);
      RedrawWindow(Handle, nil, 0, RDW_ERASE or RDW_FRAME or RDW_INVALIDATE or RDW_ALLCHILDREN);
      {$ENDIF}
    end;

    // 4. khôi phục trạng thái
    snap.Restore(Self);
    LoadLangZoomUI;   // ô Ngôn ngữ / Cỡ chữ ở Cài đặt theo giá trị mới, không theo ô cũ
    FLastVer := -1;   // Hàng đợi vẽ lại ngay ở nhịp đồng hồ kế
    FYtqVer := -1;
    PagesChange(nil);
    TabBar.Sync;
    RefreshStatus;
    if WindowState <> ws then
      WindowState := ws;
    Application.QueueAsyncCall(@ReliveRepaint, 0);
    Result := 2;
  finally
    for i := 0 to procs.Count - 1 do   // lỗi giữa chừng trước khi trả lại bảng – không rò
      TObject(procs[i]).Free;
    procs.Free;
    clips.Free;
    snap.Free;
    FRebuilding := False;
    Timer.Enabled := True;
  end;
end;

{ GTK2: ô nhập / ô chữ nhiều dòng tạo trong lúc cửa sổ đang hiện thì khung bo tròn (TFieldFrame) có thể giữ cỡ mặc
  và nằm trên ô – đặt lại sau khi bố cục đã xong }
procedure TMainForm.ReliveRepaint(Data: PtrInt);
begin
  if FRebuilding or (Pages = nil) then
    Exit;
  SyncFieldFrames(Self);
  ClipLayout(nil);   // thẻ gợi ý từ bảng tạm lên trên cùng (thẻ Xử lý video đưa khung của nó lên trước khi bố cục xong)
end;

{ chữ menu khay theo ngôn ngữ hiện tại – khay giữ nguyên khi dựng lại cửa sổ (không chớp biểu tượng) }
procedure TMainForm.SetTrayCaptions;
begin
  if (TrayMenu = nil) or (TrayMenu.Items.Count < 4) then
    Exit;
  TrayMenu.Items[0].Caption := _('Mở tVideoAuto');
  TrayMenu.Items[1].Caption := _('Theo dõi kênh');
  TrayMenu.Items[3].Caption := _('Thoát (dừng ghi live)');
  if Tray <> nil then
    Tray.Hint := AppName;
end;

{ chạy thử (chỉ khi đặt biến môi trường): TVA_RELANG=en,vi,en · TVA_REZOOM=125,100 · TVA_RELIVE_EVERY=<ms> (mặc định
  2000) · TVA_RELIVE_LOG=<tệp> ghi mỗi lượt: thời gian dựng, RSS, số việc đang chạy, uifields · TVA_RELIVE_QUIT=<ms>
  đóng app sau lượt cuối (đo rò bộ nhớ bằng bản -gh) }
procedure TMainForm.ReliveTestTick;
var
  ln, lg, zm, rss: string;
  p, k: Integer;
  t0: QWord;
  sl: TStringList;
  f: TextFile;
begin
  if FReliveSteps = nil then
  begin
    lg := GetEnvironmentVariable('TVA_RELANG');
    zm := GetEnvironmentVariable('TVA_REZOOM');
    FReliveSteps := TStringList.Create;
    if (lg = '') and (zm = '') then
      Exit;
    sl := TStringList.Create;
    try
      sl.CommaText := lg;
      for k := 0 to sl.Count - 1 do
        FReliveSteps.Add(sl[k] + '|');
      sl.CommaText := zm;
      for k := 0 to sl.Count - 1 do
        if k < FReliveSteps.Count then
          FReliveSteps[k] := FReliveSteps[k] + sl[k]
        else
          FReliveSteps.Add('|' + sl[k]);
    finally
      sl.Free;
    end;
    FReliveLog := GetEnvironmentVariable('TVA_RELIVE_LOG');
    if FReliveLog <> '' then   // khối trường giao diện sau BuildUI lần đầu
      with TStringList.Create do
        try
          Add(Format('start win=%d,%d,%dx%d uifields=%s', [Left, Top, Width, Height, IfThen(CheckUiFields = '', 'ok', CheckUiFields)]));  {noi18n}
          try
            SaveToFile(FReliveLog);
          except
          end;
        finally
          Free;
        end;
    FReliveAt := GetTickCount64 + QWord(StrToIntDef(GetEnvironmentVariable('TVA_RELIVE_EVERY'), 2000)) + 3000;
    Exit;
  end;
  if (FReliveSteps.Count = 0) or (GetTickCount64 < FReliveAt) then
  begin
    if (FReliveSteps.Count = 0) and (FReliveAt > 0) and (GetEnvironmentVariable('TVA_RELIVE_QUIT') <> '') and
      (GetTickCount64 > FReliveAt + QWord(StrToIntDef(GetEnvironmentVariable('TVA_RELIVE_QUIT'), 3000))) then
    begin
      FReliveAt := 0;
      FQuitting := True;
      Close;
    end;
    Exit;
  end;
  ln := FReliveSteps[0];
  FReliveSteps.Delete(0);
  p := Pos('|', ln);
  lg := Copy(ln, 1, p - 1);
  zm := Copy(ln, p + 1, MaxInt);
  if lg <> '' then
    Store.Settings.Lang := lg;
  if zm <> '' then
    Store.Settings.Zoom := StrToIntDef(zm, Store.Settings.Zoom);
  t0 := GetTickCount64;
  ReliveAsync(0);
  rss := '';
  {$IFDEF LINUX}
  sl := TStringList.Create;
  try
    try
      sl.LoadFromFile('/proc/self/status');  {noi18n}
      for k := 0 to sl.Count - 1 do
        if Copy(sl[k], 1, 6) = 'VmRSS:' then  {noi18n}
          rss := Trim(Copy(sl[k], 7, MaxInt));
    except
    end;
  finally
    sl.Free;
  end;
  {$ENDIF}
  if FReliveLog <> '' then
  begin
    AssignFile(f, FReliveLog);
    try
      if FileExists(FReliveLog) then
        Append(f)
      else
        Rewrite(f);
      WriteLn(f, Format('step lang=%s zoom=%d ms=%d rss=%s running=%d live=%d done=%d procs=%d clips=%d comps=%d win=%d,%d,%dx%d uifields=%s',  {noi18n}
        [CurLang, UiZoom, GetTickCount64 - t0, rss, JobMgr.CountState([jsRunning, jsProcessing, jsUploading]),
        JobMgr.CountLive, JobMgr.CountState([jsDone]), LvProc.Items.Count, ClipNotes.Count, ComponentCount, Left, Top, Width, Height,
        IfThen(CheckUiFields = '', 'ok', CheckUiFields)]));
      CloseFile(f);
    except
    end;
  end;
  FReliveAt := GetTickCount64 + QWord(StrToIntDef(GetEnvironmentVariable('TVA_RELIVE_EVERY'), 2000));
end;

procedure TMainForm.StartUpdCheck(Manual: Boolean);
begin
  if FUpd <> nil then
    Exit;
  if Manual and (LblUpd <> nil) then
    LblUpd.Caption := _('Đang kiểm tra bản mới…');
  FUpd := TUpdTask.Create(False, Manual, Default(TUpdateInfo));
end;

{ theo dõi bảng tạm: mỗi giây xem bảng tạm có link http(s) mới không → thẻ gợi ý (không tự tải) }
procedure TMainForm.CheckClipboard;
var
  txt, u, site: string;
  {$IFDEF WINDOWS}
  seq: LongWord;
  {$ENDIF}
begin
  if GetEnvironmentVariable('TVA_CLIP') <> '' then
    // chụp ảnh / kiểm thử: giả lập sao chép các link (cách nhau ';') sau ~3 giây
    txt := IfThen(FTick < 6, '', StringReplace(GetEnvironmentVariable('TVA_CLIP'), ';', LineEnding, [rfReplaceAll]))
  else
  begin
    {$IFDEF WINDOWS}
    seq := GetClipboardSequenceNumber;   // không đọc bảng tạm khi chưa đổi
    if FClipInit and (seq = FClipSeq) then
      Exit;
    FClipSeq := seq;
    {$ENDIF}
    try
      if not Clipboard.HasFormat(CF_TEXT) then
        txt := ''
      else
        txt := Clipboard.AsText;
    except
      Exit;   // ứng dụng khác đang giữ bảng tạm – thử lại nhịp sau
    end;
  end;
  if FClipInit and (txt = FClipLast) then
    Exit;
  FClipLast := txt;
  if not FClipInit then
  begin
    FClipInit := True;   // lần đầu (mở app / vừa bật): chỉ ghi nhận, không gợi ý cái đã có sẵn
    Exit;
  end;
  if Length(txt) > 20000 then
    Exit;
  for u in LinksInText(txt) do
  begin
    // chỉ link của nền tảng video (bỏ link trang web thường, tài liệu…), chưa tải / chưa có trong Hàng đợi
    if (FClipSeen.IndexOf(u) >= 0) or ClipNotes.Has(u) then
      Continue;
    if IsShortLink(u) then
    begin
      // bit.ly, t.co… chưa biết đích → mở ở luồng nền, gợi ý khi đích là nền tảng video (ClipExpandPoll)
      FClipSeen.Add(u);
      ClipExpand(u);
      Continue;
    end;
    site := ClipSite(u);
    if (site = '') or ClipIsDone(u) then
      Continue;
    FClipSeen.Add(u);
    while FClipSeen.Count > 200 do
      FClipSeen.Delete(0);
    ClipNotes.Add(u, site);
    if NeedsExpand(u) then
      ClipExpand(u);   // vt.tiktok.com, fb.watch, …/share/… → link thật để nhận ra video đã tải
  end;
end;

procedure TMainForm.ClipExpand(const Url: string);
var
  t: TExpandThread;
begin
  if (FClipExp.Count >= 4) or (CurlExe = '') then
    Exit;
  t := TExpandThread.Create(True);
  t.Url := Url;
  FClipExp.Add(t);
  t.Start;
end;

procedure TMainForm.ClipExpandPoll;
var
  i: Integer;
  t: TExpandThread;
  f, site: string;
begin
  for i := FClipExp.Count - 1 downto 0 do
  begin
    t := TExpandThread(FClipExp[i]);
    if not t.Finished then
      Continue;
    FClipExp.Delete(i);
    f := t.Final;
    if IsShortLink(t.Url) then
    begin
      site := ClipSite(f);
      if (site <> '') and not IsShortLink(f) and not ClipNotes.Has(f) and (FClipSeen.IndexOf(f) < 0) and not ClipIsDone(f) then
      begin
        FClipSeen.Add(f);
        ClipNotes.Add(f, site);   // gợi ý link thật (TẢI thêm link thật vào Hàng đợi)
      end;
    end
    else if (f <> '') and not SameText(f, t.Url) then
      ClipNotes.SetAlt(t.Url, f);
    t.Free;
  end;
end;

{ link đã có trong Hàng đợi (đang chờ / đang tải / xong) hoặc đã có trong Lịch sử tải }
function TMainForm.ClipIsDone(const Url: string): Boolean;
var
  i: Integer;
  st: string;
begin
  if JobMgr.HasUrl(Url, True) then   // so theo VideoKey – cùng video dù khác dạng link
    Exit(True);
  st := FHistStamp + '#' + IntToStr(Length(FHist));
  if st <> FHistKeysOf then
  begin
    FHistKeys.Clear;
    for i := 0 to High(FHist) do
      if FHist[i].Url <> '' then
        FHistKeys.Add(VideoKey(FHist[i].Url));
    FHistKeysOf := st;
  end;
  Result := FHistKeys.IndexOf(VideoKey(Url)) >= 0;
end;

procedure TMainForm.ClipDownload(const Url: string);
begin
  JobMgr.AddUrl(Url, jkVideo, CurQuality, CurRuleName);
  JobMgr.Tick;
end;

procedure TMainForm.ClipLayout(Sender: TObject);
begin
  if FRebuilding then
    Exit;   // đang dựng lại giao diện – thanh trạng thái / thẻ gợi ý có thể đã huỷ
  if ClipNotes <> nil then
  begin
    ClipNotes.BottomGap := StatusBar.Height;
    ClipNotes.Layout;
  end;
end;

procedure TMainForm.ProcTestSetup(const V: string);
var
  p: TStringArray;
  st: TProcSteps;
  e: string;
begin
  p := V.Split(['|']);
  if Length(p) < 2 then
    Exit;
  ProcAddFiles([p[1]]);
  if ParseSpec(p[0], st, e) then
    ProcSetSteps(st);
  if Length(p) >= 3 then
    ProcPreview.TestTime := StrToFloatDef(p[2], 0, DefaultFormatSettings);
end;

{ xem trước: file đang chọn (chuỗi riêng của file đó) }
procedure TMainForm.UpdateProcPreview;
var
  it: TListItem;
begin
  if ProcPreview = nil then
    Exit;
  it := LvProc.ItemFocused;
  if (it = nil) or not it.Selected then
    it := LvProc.Selected;
  if (it = nil) or (it.Data = nil) then
    ProcPreview.SetFile('')
  else
    ProcPreview.SetFile(TProcItem(it.Data).Path);
end;

procedure TMainForm.ProcSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if FProcLoading then
    Exit;
  if LvProc.SelCount > 0 then
    ProcLoadSelected;   // hiện chuỗi riêng của file vừa chọn (cập nhật cả dòng "Áp dụng cho N file")
  UpdateProcPreview;
end;

procedure TMainForm.ShowMcpUrl;
var
  u: string;
begin
  u := McpRemoteUrl;
  if u = '' then
    LblMcpUrl.Caption := _('Chưa có link – bật ô trên rồi Lưu cài đặt.')
  else
    LblMcpUrl.Caption := Copy(u, 1, Length(u) - 32) + DupeString('•', 8);   // không hiện trọn mã trên màn hình
end;

procedure TMainForm.SMcpCopy(Sender: TObject);
var
  i: Integer;
begin
  i := (Sender as TComponent).Tag;
  if (i < 0) or (i > High(MemoMcp)) then
    Exit;
  Clipboard.AsText := MemoMcp[i].Text;
  if not ProActive then
    ProLockedDlg(_('Trợ lý AI (MCP)'));
end;

procedure TMainForm.McpCliRefresh;
var
  i: Integer;
  st: TMcpClientState;
begin
  for i := 0 to High(LblMcpCli) do
    if LblMcpCli[i] <> nil then
    begin
      st := McpClientState(i);
      if st.Broken then
      begin
        LblMcpCli[i].Caption := MCP_CLIENTS[i].Name + ' – ' + _('cấu hình lỗi / đặt sai chỗ – bấm Thêm / sửa');
        LblMcpCli[i].Font.Color := ClrDanger;
      end
      else if st.Configured then
      begin
        LblMcpCli[i].Caption := MCP_CLIENTS[i].Name + ' – ' + _('đã thêm');
        LblMcpCli[i].Font.Color := ClrOk;
      end
      else if st.Installed then
      begin
        LblMcpCli[i].Caption := MCP_CLIENTS[i].Name + ' – ' + _('có trên máy, chưa thêm');
        LblMcpCli[i].Font.Color := ClrInk;
      end
      else
      begin
        LblMcpCli[i].Caption := MCP_CLIENTS[i].Name + ' – ' + _('không thấy trên máy');
        LblMcpCli[i].Font.Color := ClrMuted;
      end;
    end;
end;

{ Tag = chỉ số trợ lý AI × 10 + thao tác (0 thêm / sửa · 1 gỡ); 9999 = thêm vào mọi trợ lý AI có trên máy }
procedure TMainForm.SMcpCli(Sender: TObject);
var
  k, a, i: Integer;
  msg, all: string;
  ok, done: Boolean;
begin
  if not ProActive then
  begin
    ProLockedDlg(_('Trợ lý AI (MCP)'));
    Exit;
  end;
  k := TComponent(Sender).Tag;
  all := '';
  done := False;
  Screen.Cursor := crHourGlass;
  try
    if k = 9999 then
    begin
      for i := 0 to High(MCP_CLIENTS) do
        if McpClientState(i).Installed then
        begin
          ok := McpClientInstall(i, McpCliPath, [], msg);
          all := all + IfThen(ok, '✓ ', '✗ ') + MCP_CLIENTS[i].Name + LineEnding + IfThen(msg <> '', msg + LineEnding);
          done := True;
        end;
      if not done then
        all := _('Không thấy trợ lý AI nào trên máy này – cài Claude Desktop (claude.ai/download) hoặc chọn từng dòng ở dưới để tạo cấu hình.');
    end
    else
    begin
      a := k mod 10;
      k := k div 10;
      if (k < 0) or (k > High(MCP_CLIENTS)) then
        Exit;
      if a = 1 then
        ok := McpClientUninstall(k, msg)
      else
        ok := McpClientInstall(k, McpCliPath, [], msg);
      all := IfThen(ok, IfThen(a = 1, _('Đã gỡ khỏi '), _('Đã thêm vào ')), _('Lỗi – ')) + MCP_CLIENTS[k].Name + LineEnding + msg;
      done := ok and (a = 0);
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  McpCliRefresh;
  if done then
    all := all + LineEnding + _('Bước cuối: thoát hẳn trợ lý AI (Claude Desktop: chuột phải biểu tượng ở khay hệ thống › Quit) rồi mở lại. Trong chat mới hỏi: "Dùng tvideoauto xem hàng đợi – việc nào bị lỗi?"');
  MessageDlg(AppName, all, mtInformation, [mbOK], 0);
end;

procedure TMainForm.SMcpCopyUrl(Sender: TObject);
begin
  if McpRemoteUrl = '' then
  begin
    MessageDlg(AppName, _('Chưa có link – bật ô trên rồi Lưu cài đặt.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  Clipboard.AsText := McpRemoteUrl;
  if not ProActive then
    ProLockedDlg(_('Trợ lý AI (MCP)'))
  else
    MessageDlg(AppName, _('Đã chép link. Dán vào trợ lý AI: thêm máy chủ MCP (connector) kiểu HTTP / "Streamable HTTP".'), mtInformation, [mbOK], 0);
end;

procedure TMainForm.SMcpToken(Sender: TObject);
begin
  if (McpRemoteUrl <> '') and (MessageDlg(AppName, _('Tạo mã mới? Link cũ hết hiệu lực – phải dán link mới vào trợ lý AI.'),
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then
    Exit;
  McpNewToken;
  RestartMcp;
  ShowMcpUrl;
end;

procedure TMainForm.SMcpLog(Sender: TObject);
begin
  if not FileExists(McpLogFile) then
    MessageDlg(AppName, _('Chưa có lần gọi nào.'), mtInformation, [mbOK], 0)
  else
    OpenDocument(McpLogFile);
end;

procedure TMainForm.STgCustom(Sender: TObject);
begin
  if EditTelegramHelp(Self) then
    RestartTelegram;   // menu lệnh: cài lại (hoặc thôi cài) ngay
end;

procedure TMainForm.ShowKitLinks;
var
  i: Integer;
begin
  for i := 0 to High(LblLink) do
    if LblLink[i] <> nil then
    begin
      LblLink[i].Caption := KitStatusText(KIT_APPS[i].Key);
      // Di chuyển… chỉ hiện khi app đã có; ẩn thì Giới thiệu dời vào chỗ đó
      if (LnkMove[i] <> nil) and (LnkAbout[i] <> nil) then
      begin
        LnkMove[i].Visible := KitInstalledDir(KIT_APPS[i].Key) <> '';
        if LnkMove[i].Visible then
          LnkAbout[i].Left := LnkMove[i].Left + LnkMove[i].Width + S(10)
        else
          LnkAbout[i].Left := LnkMove[i].Left;
      end;
    end;
  if LblInstDir <> nil then
    LblInstDir.Caption := ExcludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(ParamStr(0)))) + '  ·  ' +
      IfThen(IsPortable, _('bản portable – cấu hình nằm trong thư mục này, đi theo khi di chuyển'),
      Format(_('cấu hình ở %s (không di chuyển)'), [ExcludeTrailingPathDelimiter(DataDir)]));
end;

procedure TMainForm.SetNavChange(Sender: TObject);
begin
  if (Length(SetPages) > 7) and (SetNav.ActivePage = TPanel(SetPages[7].Parent)) then
    ShowKitLinks;
  if (Length(SetPages) > 9) and (SetNav.ActivePage = TPanel(SetPages[9].Parent)) and (LblPro <> nil) then
  begin
    LblPro.Caption := ProSettingsText;
    ShowKitLinks;   // dòng Thư mục cài
  end;
end;

procedure TMainForm.SProClick(Sender: TObject);
begin
  ShowProActivate(Self);
  if LblPro <> nil then
    LblPro.Caption := ProSettingsText;
end;

procedure TMainForm.SCleanKitClick(Sender: TObject);
var
  f: TKitFound;
  why: string;
begin
  // ổ lưu đầy mà video đã dọn hết → rác hệ thống / trình duyệt / cache AI: để tCleanKit dọn (tKit Link – không tự xoá thay)
  why := _('Dọn rác hệ thống, trình duyệt, Zalo, cache AI & lập trình để lấy thêm chỗ cho video.');
  f := KitFind('tck');
  if f.Ok and KitHasCap(f, 'page') then
    KitOpenApp('tck', ['--page', 'clean'], why)
  else
    KitOpenApp('tck', [], why);
end;

procedure TMainForm.SBuyClick(Sender: TObject);
begin
  OpenURL(LICENSE_BUY_URL);
end;

procedure TMainForm.SLinkClick(Sender: TObject);
var
  k, a: Integer;
  f: TKitFound;
begin
  // Tag = chỉ số app × 10 + thao tác (0 mở · 1 cài / cài lại · 2 chọn đường dẫn · 3 trang giới thiệu)
  k := TComponent(Sender).Tag div 10;
  a := TComponent(Sender).Tag mod 10;
  if (k < 0) or (k > High(KIT_APPS)) then
    Exit;
  case TKitAction(a) of
    kaOpen: KitOpenApp(KIT_APPS[k].Key, [], '');
    kaInstall: KitInstallDialog(KIT_APPS[k].Key, '', f);
    kaChoose: KitChooseExe(KIT_APPS[k].Key, f);
    kaMove: KitMoveDialog(KIT_APPS[k].Key);
    kaAbout: OpenURL(KIT_APPS[k].Page);
  end;
  ShowKitLinks;
end;

var
  GAfterMoveMsg: string = '';

{$IFDEF UNIX}
{ KitCopyTree (tkit_link) chép nội dung, không giữ quyền chạy trên Linux / macOS → chép lại bit thực thi từ thư mục cũ
  (exe, tVideoAuto-cli, tools/yt-dlp, ffmpeg…) để bản ở chỗ mới mở được }
procedure CopyExecBits(const OldDir, NewDir: string);
var
  sr: TSearchRec;
  st: Stat;
begin
  if FindFirst(IncludeTrailingPathDelimiter(OldDir) + '*', faAnyFile, sr) <> 0 then
    Exit;
  try
    repeat
      if (sr.Name = '.') or (sr.Name = '..') then
        Continue;
      if (sr.Attr and faDirectory) <> 0 then
        CopyExecBits(IncludeTrailingPathDelimiter(OldDir) + sr.Name, IncludeTrailingPathDelimiter(NewDir) + sr.Name)
      else if (FpStat(IncludeTrailingPathDelimiter(OldDir) + sr.Name, st) = 0) and ((st.st_mode and &111) <> 0) then
        FpChmod(IncludeTrailingPathDelimiter(NewDir) + sr.Name, st.st_mode and &7777);
    until FindNext(sr) <> 0;
  finally
    FindClose(sr);
  end;
end;
{$ENDIF}

{ thư mục cài vừa đổi chỗ (Di chuyển…): sửa những chỗ ghi đường dẫn exe cũ – khởi động cùng máy, trợ lý AI (MCP) đã thêm.
  Lối tắt Desktop / Start menu, ghi danh tKit Link do KitHandleMoved sửa. }
procedure TvaAfterMove(const OldDir, NewDir: string);
var
  i, nm: Integer;
  msg, err: string;
begin
  nm := 0;
  for i := 0 to High(MCP_CLIENTS) do
    if McpClientState(i).Configured and McpClientInstall(i, McpCliPath, [], msg) then
      Inc(nm);
  if StartupEnabled then
    SetStartup(True, err);
  KitBrowserRefresh('tva', McpCliPath);   // extension trình duyệt: ghi lại đường dẫn bản dòng lệnh mới   {noi18n}
  GAfterMoveMsg := Format(_('Đã sửa: lối tắt Desktop / Start menu, khởi động cùng máy, %d trợ lý AI, extension trình duyệt.'), [nm]);
end;

procedure TMainForm.SCautionClick(Sender: TObject);
begin
  FCaution := TComponent(Sender).Tag;
  ShowCaution;
end;

{ Mức thận trọng: tô nút đang chọn; mức đặt sẵn điền giá trị vào 4 ô (khoá lại), Tuỳ chỉnh mở khoá để tự đặt }
procedure TMainForm.ShowCaution;
var
  i: Integer;
  pre: Boolean;
begin
  if BtnCaution[0] = nil then
    Exit;
  FCaution := EnsureRange(FCaution, CAUTION_OFF, CAUTION_CUSTOM);
  for i := 0 to 3 do
  begin
    if i = FCaution then
      BtnCaution[i].Kind := bkPrimary
    else
      BtnCaution[i].Kind := bkLight;
    BtnCaution[i].Invalidate;
  end;
  pre := FCaution < CAUTION_CUSTOM;
  if pre then
  begin
    SReqGap.Value := CAUTION_GAP[FCaution];
    SPerSite.Value := CAUTION_SITE[FCaution];
    SLiveBudget.Value := CAUTION_BUDGET[FCaution];
    ELiveDelay.Text := CAUTION_DELAY[FCaution];
  end;
  SReqGap.Enabled := not pre;
  SPerSite.Enabled := not pre;
  SLiveBudget.Enabled := not pre;
  ELiveDelay.Enabled := not pre;
  case FCaution of
    CAUTION_OFF: LblCaution.Caption := _('Không giãn cách – nhanh nhất nhưng dễ bị nền tảng giới hạn tần suất (429 / captcha). Chỉ nên dùng khi tải ít.');
    CAUTION_CAREFUL: LblCaution.Caption := _('Hợp khi bị giới hạn tần suất thường xuyên hoặc theo dõi rất nhiều kênh: chậm hơn nhưng ít bị chặn.');
    CAUTION_CUSTOM: LblCaution.Caption := _('Tự đặt các ô bên dưới và ở trang Theo dõi kênh & live.');
  else
    LblCaution.Caption := _('Mặc định, hợp với đa số người dùng.');
  end;
  if pre and (FCaution <> CAUTION_OFF) then
    LblCaution.Caption := LblCaution.Caption + ' ' +
      Format(_('Giãn cách %d giây · tối đa %d tải / nền tảng · %d lượt kiểm tra live / phút · chờ %s giây trước khi ghi live.'),
      [CAUTION_GAP[FCaution], CAUTION_SITE[FCaution], CAUTION_BUDGET[FCaution], CAUTION_DELAY[FCaution]]);
end;

procedure TMainForm.BulkClick(Sender: TObject);
var
  t: string;
begin
  t := EUrl.Text;
  if Pos('://', t) = 0 then
    t := '';
  OpenBulk(t);
end;

{ 0 chưa có · 1 đang trong Hàng đợi · 2 đã tải (Lịch sử) – so theo VideoKey }
function TMainForm.BulkState(const Url: string): Integer;
begin
  Result := 0;
  if JobMgr.HasUrl(Url, True) then
    Exit(1);
  if ClipIsDone(Url) then
    Result := 2;
end;

procedure TMainForm.OpenBulk(const Txt: string);
var
  urls: TStringList;
  prof, rule, u: string;
begin
  urls := TStringList.Create;
  try
    if not BulkDownloadDialog(Self, Txt, @BulkState, CRule.ItemIndex, urls, prof, rule) then
      Exit;
    for u in urls do
      JobMgr.AddUrl(u, jkVideo, CurQuality, rule, nil, prof);
    EUrl.Text := '';
    Pages.ActivePage := TsQueue;
    JobMgr.Tick;
    if urls.Count > 0 then
      JobMgr.Event(Format(_('Đã thêm %d video vào Hàng đợi (Tải nhiều link).'), [urls.Count]));
  finally
    urls.Free;
  end;
end;

{ ---------- Hàng đợi: sắp xếp, thanh thao tác nhiều mục ---------- }

function QStateRank(j: TJob): Integer;
begin
  case j.State of
    jsRunning, jsProcessing, jsUploading: Result := 0;
    jsWaiting, jsQueued: Result := 1;
    jsFailed: if j.HoldAt > 0 then Result := 1 else Result := 2;
    jsStopped, jsSkipped: Result := 3;
  else
    Result := 4;
  end;
end;

{ thứ tự hiện Hàng đợi theo Settings.QueueSort (gọi khi đang giữ JobMgr.Lock); ghi TJob.SortRank cho bảng }
function TMainForm.QueueOrdered: TJobArray;
var
  i, k, n, mode: Integer;
  t: TJob;

  // a đứng trước b?
  function Before(a, b: TJob): Boolean;
  var
    c: Integer;
  begin
    c := 0;
    case mode of
      1: c := CompareValue(a.Added, b.Added);
      2: c := AnsiCompareText(a.Title, b.Title);
      3: c := -CompareValue(a.Bytes, b.Bytes);
      4: c := CompareValue(QStateRank(a), QStateRank(b));
      5: c := -CompareValue(IfThen(a.State = jsDone, 100.0, a.Pct), IfThen(b.State = jsDone, 100.0, b.Pct));
    end;
    if c = 0 then
      c := -CompareValue(a.Id, b.Id);   // cùng hạng → mới thêm trước
    Result := c < 0;
  end;

begin
  mode := Store.Settings.QueueSort;
  n := JobMgr.Jobs.Count;
  SetLength(Result, n);
  for i := 0 to n - 1 do
    Result[i] := JobMgr.Job(n - 1 - i);   // mặc định: mới thêm trước
  if mode <> 0 then
    for i := 1 to n - 1 do   // sắp xếp chèn – ổn định, Hàng đợi ít mục
    begin
      t := Result[i];
      k := i - 1;
      while (k >= 0) and Before(t, Result[k]) do
      begin
        Result[k + 1] := Result[k];
        Dec(k);
      end;
      Result[k + 1] := t;
    end;
  for i := 0 to n - 1 do
    Result[i].SortRank := i;
end;

function QRankCompare(Item1, Item2: TListItem; AOptionalParam: PtrInt): Integer stdcall;
begin
  Result := 0;
  if (Item1.Data <> nil) and (Item2.Data <> nil) then
    Result := CompareValue(TJob(Item1.Data).SortRank, TJob(Item2.Data).SortRank);
end;

procedure TMainForm.ApplySort(Mode: Integer);
const
  // cột bảng → kiểu sắp xếp (0 Trạng thái · 2 Tiêu đề · 4 Tiến độ · 5 Dung lượng · 11 Thêm lúc)
  COLS: array[0..5] of Integer = (11, 11, 2, 5, 0, 4);
var
  i: Integer;
begin
  Mode := EnsureRange(Mode, 0, 5);
  Store.Lock;
  Store.Settings.QueueSort := Mode;
  Store.Unlock;
  for i := 0 to SortMenu.Items.Count - 1 do
    SortMenu.Items[i].Checked := SortMenu.Items[i].Tag = Mode;
  for i := 0 to LvQueue.Columns.Count - 1 do
    LvQueue.Columns[i].Tag := 0;
  if COLS[Mode] < LvQueue.Columns.Count then
    if Mode = 1 then
      LvQueue.Columns[COLS[Mode]].Tag := 1
    else if Mode in [0, 3, 5] then
      LvQueue.Columns[COLS[Mode]].Tag := 2
    else
      LvQueue.Columns[COLS[Mode]].Tag := 1;
  BtnSort.Hint := _('Sắp xếp') + ': ' + StripHotkey(SortMenu.Items[Mode].Caption);
  BtnSort.ShowHint := True;
  RefreshQueue;
end;

procedure TMainForm.SortClick(Sender: TObject);
var
  p: TPoint;
begin
  p := BtnSort.ClientToScreen(Point(0, BtnSort.Height));
  SortMenu.PopUp(p.X, p.Y);
end;

procedure TMainForm.SortPick(Sender: TObject);
begin
  ApplySort(TMenuItem(Sender).Tag);
  Store.Save;
end;

{ bấm tiêu đề cột bảng: Thêm lúc đổi mới ↔ cũ; cột khác bấm lần 2 trở về mặc định }
procedure TMainForm.QColClick(Sender: TObject; Column: TListColumn);
var
  m: Integer;
begin
  case Column.Index of
    0: m := 4;
    2: m := 2;
    4: m := 5;
    5: m := 3;
    11: if Store.Settings.QueueSort = 0 then m := 1 else m := 0;
  else
    Exit;
  end;
  if (m = Store.Settings.QueueSort) and (Column.Index <> 11) then
    m := 0;
  ApplySort(m);
  Store.Save;
end;

procedure TMainForm.SelResize(Sender: TObject);
var
  x, i: Integer;
begin
  x := S(12);
  LblSel.SetBounds(x, (SelBar.ClientHeight - S(20)) div 2, S(150), S(20));
  LblSel.AutoSize := True;
  x := x + Max(S(120), LblSel.Width + S(14));
  for i := 0 to High(FSelBtns) do
  begin
    FSelBtns[i].Height := S(32);
    FSelBtns[i].FitWidth;
    FSelBtns[i].SetBounds(x, (SelBar.ClientHeight - S(32)) div 2, FSelBtns[i].Width, S(32));
    Inc(x, FSelBtns[i].Width + S(6));
  end;
end;

{ hiện thanh thao tác khi chọn từ 2 mục (gọi từ Timer) }
procedure TMainForm.UpdateSelBar;
var
  n: Integer;
begin
  if (SelBar = nil) or (Pages.ActivePage <> TsQueue) then
    Exit;
  n := Length(SelJobIds);
  if n = FSelN then
    Exit;
  FSelN := n;
  if n >= 2 then
  begin
    LblSel.Caption := Format(_('%d mục đã chọn'), [n]);
    SelBar.Top := FilterBar.Top + FilterBar.Height;
    SelBar.Visible := True;
    SelResize(SelBar);
  end
  else
    SelBar.Visible := False;
end;

procedure TMainForm.QUnselect(Sender: TObject);
begin
  if FJobList.Visible then
    FJobList.SelectIds([])
  else
    LvQueue.ClearSelection;
  UpdateSelBar;
end;

procedure TMainForm.SDiagClick(Sender: TObject);
var
  sd: TSaveDialog;
  k: TModalResult;
  err, dl: string;
begin
  k := QuestionDlg(_('Lưu file chẩn đoán'),
    _('File chẩn đoán có kèm link & tiêu đề các video bị lỗi không? (Giúp tìm lỗi nhanh hơn; bỏ nếu không muốn chia sẻ.)'),
    mtConfirmation, [mrYes, _('Kèm link & tiêu đề'), mrNo, _('Bỏ link & tiêu đề'), mrCancel, _('Hủy')], 0);
  if not (k in [mrYes, mrNo]) then
    Exit;
  sd := TSaveDialog.Create(Self);
  try
    sd.Filter := 'Zip (*.zip)|*.zip';   {noi18n}
    sd.DefaultExt := 'zip';   {noi18n}
    sd.FileName := DiagFileName;
    dl := IncludeTrailingPathDelimiter(GetUserDir) + 'Downloads';   {noi18n}
    if DirectoryExists(dl) then
      sd.InitialDir := dl;
    sd.Options := sd.Options + [ofOverwritePrompt];
    if not sd.Execute then
      Exit;
    Screen.Cursor := crHourGlass;
    try
      if not MakeDiagZip(sd.FileName, k = mrYes, err) then
      begin
        Screen.Cursor := crDefault;
        MessageDlg(AppName, Format(_('Không lưu được file chẩn đoán: %s'), [err]), mtError, [mbOK], 0);
        Exit;
      end;
    finally
      Screen.Cursor := crDefault;
    end;
    if QuestionDlg(AppName, Format(_('Đã lưu file chẩn đoán: %s'), [sd.FileName]) + LineEnding + LineEnding +
      _('Gửi file này kèm mô tả lỗi tới tinsoftware89@gmail.com (hoặc qua Zalo / Telegram hỗ trợ).'), mtInformation,
      [mrYes, _('Mở thư mục'), mrOk, _('Đóng')], 0) = mrYes then
      OpenDocument(ExtractFilePath(sd.FileName));
  finally
    sd.Free;
  end;
end;

procedure TMainForm.SInstOpenClick(Sender: TObject);
begin
  OpenDocument(ExtractFilePath(ExpandFileName(ParamStr(0))));
end;

{ Di chuyển… chính tVideoAuto (skill tkit-link mục 6c): chép sang chỗ mới → đóng hẳn (dừng việc, lưu dữ liệu) → mở bản ở chỗ mới
  (--moved-from, chờ phiên cũ thoát như --relaunch) → bản mới xoá thư mục cũ & sửa đường dẫn (MovedTick → KitHandleMoved → TvaAfterMove) }
procedure TMainForm.SMoveSelfClick(Sender: TObject);
var
  dst, exe, err, old, msg: string;
  busy: Integer;
begin
  old := ExcludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(ParamStr(0))));
  dst := KitPickDir('tva', ExtractFilePath(old) + AppName, Format(_('Di chuyển %s'), [AppName]), False);
  if dst = '' then
    Exit;
  if KitDirKind('tva', dst) <> kdEmpty then
    dst := IncludeTrailingPathDelimiter(dst) + AppName;
  msg := Format(_('Từ: %s'), [old]) + LineEnding + Format(_('Tới: %s'), [dst]) + LineEnding + LineEnding +
    _('App sẽ chép cả thư mục cài sang chỗ mới, mở lại ở đó rồi xoá chỗ cũ. Lối tắt, khởi động cùng máy, trợ lý AI được sửa theo.');
  busy := JobMgr.CountState([jsRunning, jsWaiting, jsProcessing, jsUploading]);
  if busy > 0 then
    msg := msg + LineEnding + LineEnding + Format(_('Đang có %d việc chạy (tải / ghi live / đăng) – sẽ dừng; phần đã ghi vẫn được lưu.'), [busy]);
  if MessageDlg(Format(_('Di chuyển %s'), [AppName]), msg, mtConfirmation, [mbOK, mbCancel], 0) <> mrOK then
    Exit;
  Store.Save;   // cấu hình portable mới nhất đi theo bản chép
  Screen.Cursor := crHourGlass;
  try
    if not KitMoveSelfPrepare('tva', dst, nil, exe, err) then
    begin
      Screen.Cursor := crDefault;
      MessageDlg(Format(_('Không chuyển được %s: %s'), [AppName, err]), mtError, [mbOK], 0);
      Exit;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  {$IFDEF UNIX}
  CopyExecBits(old, ExtractFilePath(exe));
  {$ENDIF}
  // đóng hẳn (không thu về khay, không hỏi lại việc đang ghi) rồi mở exe ở chỗ mới trong FormCloseQuery
  FMoveExe := exe;
  FMoveOld := old;
  FQuitting := True;
  Close;
end;

procedure TMainForm.MovedTick(Sender: TObject);
var
  old: string;
begin
  MovedTimer.Enabled := False;
  Screen.Cursor := crHourGlass;
  try
    old := KitHandleMoved('tva');
  finally
    Screen.Cursor := crDefault;
  end;
  if old <> '' then
    MessageDlg(AppName, Format(_('Đã chuyển %s từ %s tới %s.'), [AppName, old, ExcludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(ParamStr(0))))]) +
      LineEnding + LineEnding + GAfterMoveMsg, mtInformation, [mbOK], 0);
end;

procedure TMainForm.ShowLeftovers;
var
  L: TStringList;
  n: Int64;
begin
  L := TStringList.Create;
  try
    n := UpdateLeftovers(L);
    if L.Count = 0 then
      LblClean.Caption := _('Không có bản cũ / file tạm của lần cập nhật trước.')
    else
      LblClean.Caption := Format(_('Bản cũ & file tạm của lần cập nhật trước: %d mục · %s (tự dọn khi mở app).'),
        [L.Count, HumanBytes(n)]);
    LblClean.Hint := L.Text;
    LblClean.ShowHint := L.Count > 0;
  finally
    L.Free;
  end;
end;

procedure TMainForm.SCleanUpdates(Sender: TObject);
var
  n: Int64;
begin
  n := CleanUpdateLeftovers;
  ShowLeftovers;
  if n > 0 then
    LblClean.Caption := Format(_('Đã dọn %s.'), [HumanBytes(n)]) + ' ' + LblClean.Caption;
end;

procedure TMainForm.SCheckUpdate(Sender: TObject);
begin
  if FUpd = nil then
    StartUpdCheck(True);
end;

{ gọi từ Timer: xử lý kết quả kiểm tra / tải bản mới }
procedure TMainForm.PollUpdate;
var
  t: TUpdTask;
  pct: Integer;
begin
  if FUpd = nil then
    Exit;
  if not FUpd.Finished then
  begin
    if FUpd.Download and (FUpdInfo.AssetSize > 0) then
    begin
      pct := Round(100 * FileSizeOf(UpdateStageDir + SafeFileName(FUpdInfo.AssetName)) / FUpdInfo.AssetSize);
      BtnUpd.Caption := Format(_('Đang tải bản mới… %d%%'), [EnsureRange(pct, 0, 100)]);
      LayoutHeader;
    end;
    Exit;
  end;
  t := FUpd;
  FUpd := nil;
  try
    if not t.Download then
    begin
      if t.Ok then
      begin
        FUpdInfo := t.Info;
        Store.Lock;
        Store.Settings.LastUpdateCheck := Now;
        Store.Settings.UpdLatest := t.Info.Version;   // nút phiên bản nhớ bản mới nhất + ngày phát hành
        Store.Settings.UpdPub := t.Info.PubDate;
        Store.Unlock;
        Store.Save;
      end;
      if LblUpd <> nil then
        if not t.Ok then
          LblUpd.Caption := Format(_('Không kiểm tra được bản mới: %s'), [t.Err])
        else if t.Info.Newer then
          LblUpd.Caption := Format(_('Có bản mới %s.'), [t.Info.Version])
        else
          LblUpd.Caption := Format(_('Bạn đang dùng bản mới nhất (%s).'), [AppVersion]);
      if t.Ok and t.Info.Newer and (t.Manual or (t.Info.Version <> Store.Settings.SkipVersion)) then
      begin
        RefreshVerBtn;
        if t.Manual then
          ShowUpdate
        else
          Notify(AppName, Format(_('Có bản mới tVideoAuto %s – bấm nút trên thanh đầu để cập nhật.'), [t.Info.Version]));
      end
      else if t.Manual and not t.Ok then
        MessageDlg(AppName, Format(_('Không kiểm tra được bản mới: %s'), [t.Err]), mtWarning, [mbOK], 0)
      else if t.Manual then
        MessageDlg(AppName, Format(_('Bạn đang dùng bản mới nhất (%s).'), [AppVersion]), mtInformation, [mbOK], 0);
    end
    else if t.Ok then
    begin
      FUpdZip := t.Zip;
      RefreshVerBtn;
      ShowUpdate;
    end
    else
    begin
      RefreshVerBtn;
      if MessageDlg(AppName, Format(_('Tải bản mới không thành công: %s'), [t.Err]) + LineEnding + LineEnding +
        _('Mở trang tải về để tải tay?'), mtWarning, [mbYes, mbNo], 0) = mrYes then
        OpenInShell(IfThen(FUpdInfo.PageUrl <> '', FUpdInfo.PageUrl, ReleasesUrl));
    end;
  finally
    t.Free;
  end;
end;

procedure TMainForm.ShowUpdate;
var
  k: Integer;
  can: Boolean;
begin
  if FUpd <> nil then
    Exit;
  // đã tải xong → cài
  if FUpdZip <> '' then
  begin
    if MessageDlg(AppName, Format(_('Đã tải xong tVideoAuto %s. Mở lại app để cài đặt ngay?'), [FUpdInfo.Version]),
      mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    begin
      FApplyZip := FUpdZip;
      FRelaunch := True;
      FQuitting := True;
      Close;
    end;
    Exit;
  end;
  // khung "Có bản mới" kèm Có gì mới (ghi chú thay đổi của bản phát hành – CI tự ghi từ các commit)
  can := (FUpdInfo.AssetUrl <> '') and CanSelfUpdate;
  k := UpdateDialog(Self, FUpdInfo.Version, FUpdInfo.Notes, can);
  if (k = 1) and not can then
  begin
    // Linux / thư mục không ghi được (VD Program Files) → tải tay
    OpenInShell(IfThen(FUpdInfo.PageUrl <> '', FUpdInfo.PageUrl, ReleasesUrl));
    Exit;
  end;
  if k = 2 then
  begin
    Store.Lock;
    Store.Settings.SkipVersion := FUpdInfo.Version;
    Store.Unlock;
    Store.Save;
    RefreshVerBtn;
  end
  else if k = 1 then
  begin
    FUpd := TUpdTask.Create(True, True, FUpdInfo);
    RefreshVerBtn;
    BtnUpd.Caption := Format(_('Đang tải bản mới… %d%%'), [0]);
    LayoutHeader;
  end;
end;

procedure TMainForm.HeaderResize(Sender: TObject);
begin
  if BtnUpd <> nil then
    RefreshVerBtn;
end;

{ nút phiên bản – bấm tuỳ tình huống: có bản mới / đã tải → bảng cập nhật; mới nhất → Giới thiệu; chưa kiểm tra → kiểm tra ngay }
procedure TMainForm.UpdClick(Sender: TObject);
begin
  if FUpd <> nil then
    Exit;
  if (FUpdZip <> '') or FUpdInfo.Newer then
    ShowUpdate
  else if (Store.Settings.UpdLatest <> '') and (CompareVersion(Store.Settings.UpdLatest, AppVersion) > 0) then
    StartUpdCheck(True)   // biết có bản mới từ lần trước nhưng chưa có chi tiết → hỏi lại rồi hiện bảng cập nhật
  else if Store.Settings.LastUpdateCheck > 0 then
    AboutClick(nil)
  else
    StartUpdCheck(True);
end;

{ màu & chữ nút phiên bản (Chuẩn tKit 12/2026 – tGKIT mục 5): xanh = mới nhất · cam = có bản mới / đang tải / chờ khởi động lại ·
  đỏ = bản đang dùng đã cũ (bản mới ra ≥ 30 ngày hoặc cách ≥ 2 bản) · tối = chưa kiểm tra }
procedure TMainForm.RefreshVerBtn;
var
  latest, h: string;
  behind: Integer;
  pa, pb: TStringArray;
  narrow: Boolean;
begin
  if BtnUpd = nil then
    Exit;
  latest := Store.Settings.UpdLatest;
  if FUpdInfo.Newer then
    latest := FUpdInfo.Version;
  narrow := (Header <> nil) and (Header.Width > 0) and (Header.Width < S(980));
  BtnUpd.Icon := '';
  if FUpdZip <> '' then
  begin
    BtnUpd.Kind := bkWarn;
    BtnUpd.Icon := 'rotate-cw';
    BtnUpd.Caption := IfThen(narrow, latest, _('Khởi động lại để cập nhật'));
    h := Format(_('Đã tải xong bản %s – bấm để khởi động lại và cài'), [latest]);
  end
  else if (FUpd <> nil) and FUpd.Download then
  begin
    BtnUpd.Kind := bkWarn;
    BtnUpd.Icon := 'cloud-download';
    h := Format(_('Đang tải bản %s…'), [latest]);
  end
  else if (latest <> '') and (CompareVersion(latest, AppVersion) > 0) and (latest <> Store.Settings.SkipVersion) then
  begin
    // cách mấy bản: cùng x.y thì so số cuối, khác thì coi như ≥ 2
    pa := latest.Split(['.']);
    pb := AppVersion.Split(['.']);
    if (Length(pa) = 3) and (Length(pb) = 3) and (pa[0] = pb[0]) and (pa[1] = pb[1]) then
      behind := StrToIntDef(pa[2], 0) - StrToIntDef(pb[2], 0)
    else
      behind := 2;
    if (behind >= 2) or ((Store.Settings.UpdPub > 0) and (Date - Store.Settings.UpdPub >= 30)) then
    begin
      BtnUpd.Kind := bkErr;
      BtnUpd.Icon := 'triangle-alert';
      BtnUpd.Caption := IfThen(narrow, AppVersion, Format(_('%s · đã cũ'), [AppVersion]));
      if (Store.Settings.UpdPub > 0) and (Date - Store.Settings.UpdPub >= 30) then
        h := Format(_('Bản đang dùng đã cũ: bản %s đã ra %d ngày – bấm để cập nhật'), [latest, Trunc(Date - Store.Settings.UpdPub)])
      else
        h := Format(_('Bản đang dùng đã cũ: cách bản mới nhất %s %d bản – bấm để cập nhật'), [latest, behind]);
    end
    else
    begin
      BtnUpd.Kind := bkWarn;
      BtnUpd.Icon := 'cloud-download';
      BtnUpd.Caption := IfThen(narrow, latest, Format(_('Có bản %s'), [latest]));
      h := Format(_('Có bản mới %s – bấm để xem có gì mới và cập nhật'), [latest]);
    end;
  end
  else if Store.Settings.LastUpdateCheck > 0 then
  begin
    BtnUpd.Kind := bkOk;
    BtnUpd.Icon := 'check';
    BtnUpd.Caption := AppVersion;
    h := Format(_('Đang dùng bản mới nhất · kiểm tra lúc %s'), [FormatDateTime('hh:nn dd/mm/yyyy', Store.Settings.LastUpdateCheck)]);
  end
  else
  begin
    BtnUpd.Kind := bkGhost;
    BtnUpd.Caption := AppVersion;
    h := _('Chưa kiểm tra bản mới – bấm để kiểm tra');
  end;
  BtnUpd.Hint := Format('%s %s · ', [AppName, AppVersion]) + h;
  BtnUpd.Invalidate;
  LayoutHeader;
end;

procedure TMainForm.OpenOutClick(Sender: TObject);
begin
  ForceDirectories(Store.Settings.OutputDir);
  OpenDocument(Store.Settings.OutputDir);
end;

procedure TMainForm.TrayShow(Sender: TObject);
begin
  Show;
  if WindowState = wsMinimized then   // đang phóng to thì giữ nguyên (mở app lần 2 / extension gọi hiện cửa sổ)
    WindowState := wsNormal;
  BringToFront;
end;

{ --page <trang> (TVA_PAGES – cùng thứ tự thẻ) }
procedure TMainForm.ShowPage(const Id: string);
var
  i: Integer;
begin
  i := TvaPageIndex(Id);
  if (i < 0) or (i >= Pages.PageCount) then
    Exit;
  Pages.ActivePageIndex := i;
  if Pages.ActivePage = TsLibrary then
    LibScan(nil);
end;

{ hộp thư inbox (tva_nativehost): link từ extension trình duyệt → Hàng đợi; mở app lần 2 → hiện cửa sổ }
procedure TMainForm.InboxPoll;
var
  it: TInboxItem;
  n: Integer;
  last: string;
begin
  n := 0;
  last := '';
  for it in InboxTake(False) do
    if it.Show then
    begin
      TrayShow(nil);
      Application.BringToFront;
      if it.Page <> '' then
        ShowPage(it.Page);
    end
    else if InboxAddJob(it, Ord(CurQuality), CurRuleName) then
    begin
      Inc(n);
      last := it.Url;
    end;
  if n > 0 then
  begin
    RefreshQueue;
    if n = 1 then
      Notify(AppName, _('Nhận link từ trình duyệt: ') + last)
    else
      Notify(AppName, Format(_('Nhận %d link từ trình duyệt'), [n]));
  end;
end;

procedure TMainForm.RefreshExtBrowser;
begin
  if LblExtBrowser <> nil then
    LblExtBrowser.Caption := KitBrowserSummary('tva');   {noi18n}
end;

procedure TMainForm.ExtBrowserConnectClick(Sender: TObject);
var
  msg: string;
  n: Integer;
begin
  n := KitBrowserInstallAll('tva', McpCliPath, msg);   {noi18n}
  RefreshExtBrowser;
  if n > 0 then
    MessageDlg(AppName, Format(_('Đã kết nối %d trình duyệt. Cài extension tKit tinsoftware rồi bấm Làm mới trong extension.'), [n]) +
      LineEnding + LineEnding + Trim(msg), mtInformation, [mbOK], 0)
  else
    MessageDlg(AppName, Trim(msg), mtWarning, [mbOK], 0);
end;

procedure TMainForm.ExtBrowserRemoveClick(Sender: TObject);
var
  b: TKitBrowser;
  m, all: string;
begin
  all := '';
  for b := Low(TKitBrowser) to High(TKitBrowser) do
    if KitBrowserState('tva', b).Registered then   {noi18n}
    begin
      KitBrowserUninstall('tva', b, m);   {noi18n}
      all := all + m + LineEnding;
    end;
  RefreshExtBrowser;
  MessageDlg(AppName, IfThen(all <> '', Trim(all), _('Chưa kết nối trình duyệt nào.')), mtInformation, [mbOK], 0);
end;

procedure TMainForm.TrayQuit(Sender: TObject);
begin
  FQuitting := True;
  Close;
end;

procedure TMainForm.QueueCustomDraw(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  j: TJob;
  st: TJobState;
  live, err, hold: Boolean;
begin
  DefaultDraw := True;
  // đọc trạng thái trong khoá và chỉ khi việc còn trong danh sách (luồng nền có thể vừa gỡ việc – dòng bảng còn trỏ tới)
  JobMgr.Lock;
  try
    j := TJob(Item.Data);
    if (j = nil) or (JobMgr.Jobs.IndexOf(j) < 0) then
      Exit;
    st := j.State;
    live := j.Kind = jkLive;
    err := j.Error <> '';
    hold := (j.HoldAt > 0) and not j.Active;
  finally
    JobMgr.Unlock;
  end;
  Sender.Canvas.Font.Style := [];
  if SubItem = 0 then
  begin
    case st of
      jsRunning: if live then Sender.Canvas.Font.Color := HexToColor(HexLive) else Sender.Canvas.Font.Color := ClrPrimary;
      jsWaiting: Sender.Canvas.Font.Color := ClrWarn;
      jsDone: Sender.Canvas.Font.Color := ClrOk;
      jsFailed: if hold then Sender.Canvas.Font.Color := ClrWarn else Sender.Canvas.Font.Color := ClrDanger;
    else
      Sender.Canvas.Font.Color := ClrText;
    end;
    Sender.Canvas.Font.Style := [fsBold];
  end
  else if (SubItem = 8) and hold then
    Sender.Canvas.Font.Color := ClrWarn
  else if (SubItem = 8) and err then
    Sender.Canvas.Font.Color := ClrDanger
  else
    Sender.Canvas.Font.Color := ClrText;
end;

{ Lịch sử dạng bảng: dòng tiêu đề nhóm (Data = nil) chữ đậm, nền xám nhạt }
procedure TMainForm.HistCustomDraw(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  k: Integer;
begin
  DefaultDraw := True;
  if Item.Data = nil then
  begin
    Sender.Canvas.Font.Style := [fsBold];
    if not (cdsSelected in State) then
      Sender.Canvas.Brush.Color := HexToColor('#F1F5F9');
  end
  else
  begin
    Sender.Canvas.Font.Style := [];
    if not (cdsSelected in State) then
    begin
      Sender.Canvas.Brush.Color := clWhite;
      // chữ cả dòng theo màu của dạng (đã tải / đã lên YouTube / lỗi…); cột Trạng thái đậm
      k := PtrInt(Item.Data) - 1;
      if (k >= 0) and (k <= High(FHist)) then
        Sender.Canvas.Font.Color := HexToColor(HistCatHex[HistCat(FHist[k])]);
      if SubItem = 1 then
        Sender.Canvas.Font.Style := [fsBold];
    end;
  end;
end;

{ màu C pha với nền trắng: A = tỉ lệ của C (0..1) }
function TintColor(C: TColor; A: Double): TColor;
var
  v: LongInt;
begin
  v := ColorToRGB(C);
  Result := RGBToColor(Round(255 - (255 - Red(v)) * A), Round(255 - (255 - Green(v)) * A), Round(255 - (255 - Blue(v)) * A));
end;

{ ---- Giờ đăng tốt nhất (thẻ Lịch đăng): bản đồ nhiệt giờ × thứ từ lượt xem 24 giờ đầu – màu xanh lá = dữ liệu của tôi }

function BestDayName(D: Integer): string;
begin
  case D of
    0: Result := _('Thứ Hai');
    1: Result := _('Thứ Ba');
    2: Result := _('Thứ Tư');
    3: Result := _('Thứ Năm');
    4: Result := _('Thứ Sáu');
    5: Result := _('Thứ Bảy');
  else
    Result := _('Chủ Nhật');
  end;
end;

function BestDayShort(D: Integer): string;
begin
  case D of
    0: Result := _('T2');
    1: Result := _('T3');
    2: Result := _('T4');
    3: Result := _('T5');
    4: Result := _('T6');
    5: Result := _('T7');
  else
    Result := _('CN');
  end;
end;

{$I tva_main_week.inc}

procedure TMainForm.BestRefresh(const H: THistItems);
var
  acc: string;
begin
  acc := '';
  if (BestCombo <> nil) and (BestCombo.ItemIndex > 0) and (BestCombo.ItemIndex <= Length(FBestAccs)) then
    acc := FBestAccs[BestCombo.ItemIndex - 1].Id;
  FBest := BestTimes(H, acc);
  if BestPb <> nil then
    BestPb.Invalidate;
end;

procedure TMainForm.BestAccChange(Sender: TObject);
begin
  BestRefresh(HistLoad(3000));
end;

{ vùng lưới: trái chừa nhãn thứ, phải chừa chú giải }
function TMainForm.BestCellRect(D, Hr: Integer): TRect;
var
  x0, y0, cw, ch: Integer;
begin
  x0 := S(52);
  y0 := S(40);
  cw := Max(S(10), (BestPb.Width - x0 - S(150)) div 24);
  ch := S(19);
  Result := Rect(x0 + Hr * cw, y0 + D * (ch + S(2)), x0 + (Hr + 1) * cw - S(2), y0 + D * (ch + S(2)) + ch);
end;

procedure TMainForm.BestPaint(Sender: TObject);
var
  c: TCanvas;
  d, hr, i, x, y: Integer;
  rc: TRect;
  lo, hi, v, a: Double;
  enough: Boolean;
  my: TColor;
  t: string;
  tops: TMinutes;
begin
  c := BestPb.Canvas;
  c.Brush.Color := clWhite;
  c.FillRect(BestPb.ClientRect);
  my := HexToColor(HexMy);
  enough := FBest.Videos >= BEST_MIN_VIDEOS;
  // tiêu đề + tóm tắt
  c.Font.Name := UIFontHead;
  c.Font.Size := FS(10);
  c.Font.Style := [fsBold];
  c.Font.Color := ClrText;
  c.Brush.Style := bsClear;
  t := _('Giờ đăng tốt nhất');
  c.TextOut(S(12), S(10), t);
  x := S(12) + c.TextWidth(t) + S(14);
  c.Font.Name := Font.Name;
  c.Font.Size := FS(9);
  c.Font.Style := [];
  c.Font.Color := ClrMuted;
  if enough then
  begin
    tops := BestTopHours(FBest, 3);
    t := '';
    for i in tops do
      t := t + IfThen(t <> '', ', ', '') + Format('%.2d:00', [i]);
    t := Format(_('Dựa trên %d video YouTube (lượt xem 24 giờ đầu so với mức thường của kênh) · tốt nhất: %s'), [FBest.Videos, t]);
  end
  else
    t := Format(_('Đang có %d / %d video YouTube có lượt xem 24 giờ'), [FBest.Videos, BEST_MIN_VIDEOS]);
  c.TextOut(x, S(12), t);
  // điểm thấp / cao nhất để tô màu
  lo := 1E9;
  hi := -1E9;
  for d := 0 to 6 do
    for hr := 0 to 23 do
    begin
      lo := Min(lo, FBest.Cell[d, hr]);
      hi := Max(hi, FBest.Cell[d, hr]);
    end;
  for d := 0 to 6 do
  begin
    rc := BestCellRect(d, 0);
    c.Brush.Style := bsClear;
    c.Font.Color := ClrMuted;
    c.TextOut(S(12), rc.Top + (rc.Height - c.TextHeight('T')) div 2, BestDayShort(d));
    for hr := 0 to 23 do
    begin
      rc := BestCellRect(d, hr);
      if enough and (hi > lo) then
      begin
        v := (FBest.Cell[d, hr] - lo) / (hi - lo);
        a := 0.08 + 0.92 * v;
        c.Brush.Color := TintColor(my, a);
      end
      else
        c.Brush.Color := HexToColor('#EEF1F4');
      c.Brush.Style := bsSolid;
      c.Pen.Style := psClear;
      c.RoundRect(rc, S(4), S(4));
      // chấm nhỏ: đã có video đăng vào ô này
      if FBest.Cnt[d, hr] > 0 then
      begin
        c.Brush.Color := IfThen(enough and (hi > lo) and ((FBest.Cell[d, hr] - lo) / (hi - lo) > 0.55), clWhite, ClrMuted);
        x := (rc.Left + rc.Right) div 2;
        y := (rc.Top + rc.Bottom) div 2;
        c.Ellipse(x - S(2), y - S(2), x + S(2) + 1, y + S(2) + 1);
      end;
    end;
  end;
  c.Pen.Style := psSolid;
  c.Brush.Style := bsClear;
  // giờ dưới lưới
  c.Font.Color := ClrMuted;
  for hr := 0 to 23 do
    if hr mod 3 = 0 then
    begin
      rc := BestCellRect(6, hr);
      c.TextOut(rc.Left, rc.Bottom + S(4), Format('%dh', [hr]));
    end;
  // chú giải bên phải
  rc := BestCellRect(0, 23);
  x := rc.Right + S(22);
  y := rc.Top;
  c.TextOut(x, y, _('Lượt xem'));
  for i := 0 to 4 do
  begin
    c.Brush.Style := bsSolid;
    c.Pen.Style := psClear;
    c.Brush.Color := TintColor(my, 0.08 + 0.23 * i);
    c.RoundRect(x + i * S(20), y + S(22), x + i * S(20) + S(17), y + S(38), S(3), S(3));
  end;
  c.Brush.Style := bsClear;
  c.Pen.Style := psSolid;
  c.TextOut(x, y + S(42), _('thấp'));
  t := _('cao');
  c.TextOut(x + 5 * S(20) - S(3) - c.TextWidth(t), y + S(42), t);
  c.Brush.Color := ClrMuted;
  c.Brush.Style := bsSolid;
  c.Pen.Style := psClear;
  c.Ellipse(x + S(2), y + S(72), x + S(7), y + S(77));
  c.Brush.Style := bsClear;
  c.TextOut(x + S(12), y + S(66), _('đã có video'));
  // chưa đủ dữ liệu: ghi chú giữa lưới
  if not enough then
  begin
    rc := Rect(BestCellRect(2, 3).Left, BestCellRect(2, 3).Top, BestCellRect(4, 20).Right, BestCellRect(4, 20).Bottom);
    c.Brush.Color := clWhite;
    c.Brush.Style := bsSolid;
    c.Pen.Color := ClrLine;
    c.Pen.Style := psSolid;
    c.RoundRect(rc, S(8), S(8));
    c.Font.Color := ClrText;
    c.Font.Style := [fsBold];
    t := _('Chưa đủ dữ liệu');
    c.TextOut((rc.Left + rc.Right - c.TextWidth(t)) div 2, rc.Top + S(14), t);
    c.Font.Style := [];
    c.Font.Color := ClrMuted;
    t := _('Bật Cài đặt › Tải lên & đăng › Theo dõi lượt xem – mỗi video YouTube đăng qua app được tính sau 24 giờ.');
    c.TextRect(rc, Max(rc.Left + S(10), (rc.Left + rc.Right - c.TextWidth(t)) div 2), rc.Top + S(40), t);
  end;
end;

procedure TMainForm.BestMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  d, hr: Integer;
  t: string;
begin
  t := '';
  if FBest.Videos >= BEST_MIN_VIDEOS then
    for d := 0 to 6 do
      for hr := 0 to 23 do
        if PtInRect(BestCellRect(d, hr), Point(X, Y)) then
          t := Format(_('%s %.2d:00 – %s× mức thường · %d video đã đăng'), [BestDayName(d), hr,
            FormatFloat('0.0#', FBest.Cell[d, hr]), FBest.Cnt[d, hr]]);
  if t <> BestPb.Hint then
  begin
    BestPb.Hint := t;
    Application.CancelHint;
  end;
end;

{ ---- Tự dọn ổ đĩa (Cài đặt › Tải xuống) }

procedure TMainForm.FillCleanArc(const SelId: string);
var
  a: TUpAccount;
begin
  CCleanArc.Items.Clear;
  FCleanAccIds := nil;
  for a in UpAccounts do
    if IsCloudKind(a.Kind) or (a.Kind = 'ftp') or (a.Kind = 'sftp') then
    begin
      CCleanArc.Items.Add(UpAccountLabel(a));
      Insert(a.Id, FCleanAccIds, Length(FCleanAccIds));
    end;
  CCleanArc.ItemIndex := -1;
  if Length(FCleanAccIds) = 0 then
  begin
    CCleanArc.Items.Add(_('Chưa có tài khoản lưu trữ'));
    CCleanArc.ItemIndex := 0;
  end
  else
    CCleanArc.ItemIndex := Max(0, AnsiIndexStr(SelId, FCleanAccIds));
end;

function TMainForm.CleanCfgUI: TCleanCfg;
begin
  Result.Mode := Max(0, CClean.ItemIndex);
  Result.Days := SCleanDays.Value;
  Result.FreeGB := SCleanGB.Value;
  Result.Archive := '';
  if (CCleanArc.ItemIndex >= 0) and (CCleanArc.ItemIndex <= High(FCleanAccIds)) then
    Result.Archive := FCleanAccIds[CCleanArc.ItemIndex];
  Result.OutDir := Trim(EOut.Text);
end;

{ gọi từ luồng nền → chỉ đẩy vào sự kiện của JobMgr (an toàn luồng), giao diện hiện như thông báo thường }
procedure TMainForm.CleanLog(const Msg: string);
begin
  JobMgr.Event(Msg);
end;

procedure TMainForm.SCleanNow(Sender: TObject);
var
  cfg: TCleanCfg;
  items: TCleanItems;
  i: Integer;
  tot: Int64;
  t: string;
begin
  cfg := CleanCfgUI;
  if cfg.Mode = CLEAN_OFF then
  begin
    MessageDlg(AppName, _('Chọn cách dọn trước (Thùng rác / Xóa hẳn / Chuyển lên nơi lưu trữ).'), mtInformation, [mbOK], 0);
    Exit;
  end;
  if (cfg.Mode = CLEAN_ARCHIVE) and (cfg.Archive = '') then
  begin
    MessageDlg(AppName, _('Chưa có nơi lưu trữ – thêm tài khoản Google Drive / OneDrive / Dropbox / FTP / SFTP ở Cài đặt › Tải lên & đăng.'),
      mtInformation, [mbOK], 0);
    Exit;
  end;
  if CleanBusy then
  begin
    MessageDlg(AppName, _('Đang dọn – chờ lượt này xong.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  items := CleanPlan(cfg, HistLoad(5000), Now);
  if Length(items) = 0 then
  begin
    MessageDlg(AppName, _('Chưa có video nào cần dọn theo cài đặt này.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  tot := 0;
  t := '';
  for i := 0 to High(items) do
  begin
    Inc(tot, items[i].Size);
    if i < 12 then
      t := t + '• ' + ExtractFileName(items[i].FileName) + '  (' + HumanBytes(items[i].Size) + ', ' +
        FormatDateTime('dd/mm/yyyy', items[i].Posted) + ')' + LineEnding;
  end;
  if Length(items) > 12 then
    t := t + Format(_('… và %d video khác'), [Length(items) - 12]) + LineEnding;
  if MessageDlg(AppName, Format(_('%s %d video đã đăng (%s)?'), [CleanModeName(cfg.Mode), Length(items), HumanBytes(tot)]) +
    LineEnding + LineEnding + t, mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  TCleanThread.Create(cfg, items, @CleanLog);
end;

{ bấm thanh Ổ lưu ở thanh trạng thái → Cài đặt › Tải xuống, cuộn tới Tự dọn ổ đĩa }
procedure TMainForm.UsageClick(Sender: TObject);
begin
  Pages.ActivePage := TsSettings;
  SetNav.ActivePage := TPanel(SetPages[1].Parent);
  SetPages[1].VertScrollBar.Position := Max(0, FCleanTop);
end;

{ chú giải màu trên danh sách Lịch sử = nút lọc: [Tất cả N] [● Đã tải N] [● Đã ghi live N] … (chọn được nhiều dạng) }
procedure TMainForm.HistLegendPaint(Sender: TObject);
var
  pb: TPaintBox;
  c, x, w, tot: Integer;
  t: string;
  rc: TRect;
  on_: Boolean;
  clr: TColor;
begin
  pb := Sender as TPaintBox;
  pb.Canvas.Brush.Color := clWhite;
  pb.Canvas.FillRect(pb.ClientRect);
  pb.Canvas.Font.Size := 9;
  SetLength(FHistChipR, HIST_CATS + 1);
  tot := 0;
  for c := 0 to HIST_CATS - 1 do
    Inc(tot, FHistCnt[c]);
  x := S(12);
  for c := -1 to HIST_CATS - 1 do
  begin
    if c < 0 then
    begin
      t := Format('%s  %d', [_('Tất cả'), tot]);
      on_ := FHistFilter = [];
      clr := ClrText;
    end
    else
    begin
      t := Format('%s  %d', [HistCatName(c), FHistCnt[c]]);
      on_ := c in FHistFilter;
      clr := HexToColor(HistCatHex[c]);
    end;
    pb.Canvas.Font.Style := [];
    if on_ then
      pb.Canvas.Font.Style := [fsBold];
    w := pb.Canvas.TextWidth(t) + S(20) + IfThen(c >= 0, S(14), 0);
    rc := Rect(x, S(3), x + w, pb.Height - S(3));
    FHistChipR[c + 1] := rc;
    // nút đang chọn: nền nhạt cùng màu + viền đậm; chưa chọn: viền xám mảnh
    if on_ then
    begin
      pb.Canvas.Brush.Color := TintColor(clr, 0.12);
      pb.Canvas.Pen.Color := clr;
      pb.Canvas.Pen.Width := S(2) div 2 + 1;
    end
    else
    begin
      pb.Canvas.Brush.Color := clWhite;
      pb.Canvas.Pen.Color := HexToColor('#D7DEE8');
      pb.Canvas.Pen.Width := 1;
    end;
    pb.Canvas.RoundRect(rc, rc.Height, rc.Height);
    pb.Canvas.Pen.Width := 1;
    x := rc.Left + S(10);
    if c >= 0 then
    begin
      pb.Canvas.Brush.Color := clr;
      pb.Canvas.Pen.Color := clr;
      pb.Canvas.Ellipse(x, rc.CenterPoint.Y - S(4), x + S(9), rc.CenterPoint.Y + S(5));
      Inc(x, S(14));
    end;
    pb.Canvas.Brush.Style := bsClear;
    pb.Canvas.Font.Color := IfThen(c < 0, ClrText, clr);
    if (c >= 0) and (FHistCnt[c] = 0) and not on_ then
      pb.Canvas.Font.Color := HexToColor('#A0AEC0');
    pb.Canvas.TextOut(x, rc.Top + (rc.Height - pb.Canvas.TextHeight('Ag')) div 2, t);
    pb.Canvas.Brush.Style := bsSolid;
    x := rc.Right + S(6);
  end;
end;

procedure TMainForm.HistLegendUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  k: Integer;
begin
  if Button <> mbLeft then
    Exit;
  for k := 0 to High(FHistChipR) do
    if PtInRect(FHistChipR[k], Point(X, Y)) then
    begin
      if k = 0 then
        FHistFilter := []
      else if (k - 1) in FHistFilter then
        Exclude(FHistFilter, k - 1)
      else
        Include(FHistFilter, k - 1);
      RefreshHistory;
      Exit;
    end;
end;

procedure TMainForm.HistFilterEnv(const V: string);
var
  t: string;
begin
  for t in V.Split([','], TStringSplitOptions.ExcludeEmpty) do
    if StrToIntDef(t, -1) in [0..HIST_CATS - 1] then
      Include(FHistFilter, StrToInt(t));
  RefreshHistory;
end;

procedure TMainForm.HistLegendMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  k: Integer;
begin
  for k := 0 to High(FHistChipR) do
    if PtInRect(FHistChipR[k], Point(X, Y)) then
    begin
      FHistLegend.Cursor := crHandPoint;
      Exit;
    end;
  FHistLegend.Cursor := crDefault;
end;

procedure TMainForm.ChanCustomDraw(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  c: TChannel;
begin
  DefaultDraw := True;
  c := TChannel(Item.Data);
  if c = nil then
    Exit;
  Sender.Canvas.Font.Style := [];
  // kênh đã tắt: cả dòng nền xám, chữ mờ nghiêng; cột Trạng thái chữ cam đậm – nhìn là biết không được theo dõi
  // nền: luôn màu cụ thể (clWindow / clDefault qua vẽ tùy biến của Windows ra màu đen); dòng đang chọn để hệ thống tô
  if not (cdsSelected in State) then
  begin
    if not c.Enabled then
      Sender.Canvas.Brush.Color := HexToColor('#E2E8F0')
    else
      Sender.Canvas.Brush.Color := clWhite;
  end;
  if not c.Enabled then
  begin
    if SubItem = 7 then
    begin
      Sender.Canvas.Font.Color := ClrWarn;
      Sender.Canvas.Font.Style := [fsBold];
    end
    else
    begin
      Sender.Canvas.Font.Color := ClrMuted;
      Sender.Canvas.Font.Style := [fsItalic];
    end;
  end
  else if c.IsLive and (SubItem in [0, 7]) then
  begin
    Sender.Canvas.Font.Color := HexToColor(HexLive);
    Sender.Canvas.Font.Style := [fsBold];
  end
  else if (SubItem = 7) and StartsText(_('Lỗi'), c.StatusText) then
    Sender.Canvas.Font.Color := ClrDanger
  else if SubItem = 9 then
    Sender.Canvas.Font.Color := ClrOk
  else
    Sender.Canvas.Font.Color := ClrText;
  // cột Live / Video mới: dấu ✓ vẽ bằng phông ký hiệu
  if SubItem in [3, 4] then
    Sender.Canvas.Font.Name := SymFont
  else
    Sender.Canvas.Font.Name := UIFontBody;
end;

{ bảng Quy tắc: cột MP4 (✓) vẽ bằng phông ký hiệu }
procedure TMainForm.RulesCustomDraw(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
  State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  DefaultDraw := True;
  if SubItem = 3 then
    Sender.Canvas.Font.Name := SymFont
  else
    Sender.Canvas.Font.Name := UIFontBody;
end;

end.
