unit Main;

// Главная форма. Интерфейс целиком создан на форме (Main.dfm), здесь только логика.

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.CommCtrl, System.SysUtils, System.Variants, System.Classes, System.UITypes,
  System.Math, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.ComCtrls, Vcl.ExtCtrls, Vcl.StdCtrls, Vcl.Menus, Winapi.ShellAPI,
  Common, Settings, CleanTargets, CleanEngine, BrowserMgr, StartupMgr, ServicesMgr, Updater, UpdateForm, Lang;

type
  { сортировка списка: по какой колонке и в каком направлении }
  TSortState = record
    Column: Integer;      // номер колонки; -1 — естественный порядок
    Descending: Boolean;
  end;

  { текст ячейки по номеру строки данных и номеру колонки }
  TGetCellEvent = function(Index, Column: Integer): string of object;

  TfrmMain = class(TForm)
    pgcMain: TPageControl;
    tsClean: TTabSheet;
    lvTargets: TListView;
    pnlCleanBottom: TPanel;
    lblCleanTotal: TLabel;
    btnAnalyze: TButton;
    btnClean: TButton;
    btnCancel: TButton;
    tsStartup: TTabSheet;
    pnlStartupTop: TPanel;
    lblStartupCount: TLabel;
    btnStartupRefresh: TButton;
    lvStartup: TListView;
    tsServices: TTabSheet;
    pnlServicesTop: TPanel;
    lblServicesFilter: TLabel;
    edServicesFilter: TEdit;
    chkHideMicrosoft: TCheckBox;
    lblServicesCount: TLabel;
    btnServicesRefresh: TButton;
    lvServices: TListView;
    tsLog: TTabSheet;
    pnlLogTop: TPanel;
    btnLogOpen: TButton;
    btnLogClear: TButton;
    memoLog: TMemo;
    tsSettings: TTabSheet;
    grpClean: TGroupBox;
    chkConfirmClean: TCheckBox;
    chkSkipRecent: TCheckBox;
    edAgeHours: TEdit;
    lblAgeHours: TLabel;
    chkCloseBrowsers: TCheckBox;
    grpUpdate: TGroupBox;
    chkAutoUpdate: TCheckBox;
    leUpdateUrl: TLabeledEdit;
    lblUpdateUrlHint: TLabel;
    grpLanguage: TGroupBox;
    lblLanguage: TLabel;
    cbLanguage: TComboBox;
    btnCheckUpdate: TButton;
    btnSaveSettings: TButton;
    lblAbout: TLabel;
    pnlBottom: TPanel;
    lblStatus: TLabel;
    pbStatus: TProgressBar;
    btnUpdate: TButton;
    btnAppWiz: TButton;
    pmStartup: TPopupMenu;
    miStartupRefresh: TMenuItem;
    miStartupSep1: TMenuItem;
    miStartupOpenFile: TMenuItem;
    pmServices: TPopupMenu;
    miSvcRefresh: TMenuItem;
    miSvcSep1: TMenuItem;
    miSvcOpenFile: TMenuItem;
    miSvcMsc: TMenuItem;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure AppException(Sender: TObject; E: Exception);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure pgcMainChange(Sender: TObject);
    procedure lvTargetsItemChecked(Sender: TObject; Item: TListItem);
    procedure lvListsResize(Sender: TObject);
    procedure lvStartupItemChecked(Sender: TObject; Item: TListItem);
    procedure lvServicesItemChecked(Sender: TObject; Item: TListItem);
    procedure btnAnalyzeClick(Sender: TObject);
    procedure btnCleanClick(Sender: TObject);
    procedure btnCancelClick(Sender: TObject);
    procedure btnStartupRefreshClick(Sender: TObject);
    procedure lvStartupMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure miStartupRefreshClick(Sender: TObject);
    procedure miStartupOpenFileClick(Sender: TObject);
    procedure edServicesFilterChange(Sender: TObject);
    procedure chkHideMicrosoftClick(Sender: TObject);
    procedure btnServicesRefreshClick(Sender: TObject);
    procedure lvServicesMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure pmServicesPopup(Sender: TObject);
    procedure miSvcRefreshClick(Sender: TObject);
    procedure miSvcOpenFileClick(Sender: TObject);
    procedure miSvcMscClick(Sender: TObject);
    procedure btnLogOpenClick(Sender: TObject);
    procedure btnLogClearClick(Sender: TObject);
    procedure btnSaveSettingsClick(Sender: TObject);
    procedure btnCheckUpdateClick(Sender: TObject);
    procedure btnUpdateClick(Sender: TObject);
    procedure cbLanguageChange(Sender: TObject);
    procedure lvTargetsColumnClick(Sender: TObject; Column: TListColumn);
    procedure lvStartupColumnClick(Sender: TObject; Column: TListColumn);
    procedure lvServicesColumnClick(Sender: TObject; Column: TListColumn);
    procedure btnAppWizClick(Sender: TObject);
  private
    fTargets: TCleanTargets;
    fStartup: TStartupEntries;
    fServices: TServiceArray;
    fServicesLoading: Boolean;
    { форма закрывается: в элементы управления больше ничего не пишем }
    fClosing: Boolean;
    { списки заполняются один раз, при первом показе окна }
    fShown: Boolean;
    { списки заполняются программно — события флажков в это время не обрабатываются }
    fUpdating: Boolean;
    { очистка: анализ и удаление идут в рабочем потоке }
    fEngine: TCleanEngine;
    fWorker: TThread;
    fWorkerDone: Boolean;
    fBusy: Boolean;
    fStage: TCleanStage;
    fIncluded: TArray<Boolean>;  // какие корзины отмечены для текущего анализа
    fCheckedCount: Integer;
    fResults: TCleanResults;
    { анализ закончен, и его результат можно применять кнопкой «Очистка» }
    fAnalyzed: Boolean;
    fJobError: string;
    { неизменные подписи: подсказка на вкладке очистки и текст состояния внизу окна }
    fIdleHint: string;
    fStatusText: string;
    { обновление: файл версии читается и архив скачивается в рабочем потоке }
    fUpdateInfo: TUpdateInfo;
    fUpdateWorker: TThread;
    fUpdateManual: Boolean;      // проверка запущена кнопкой: её результат показывается на экран
    fUpdateOk: Boolean;
    fUpdateError: string;
    fUpdatePending: Boolean;     // новая версия найдена во время очистки: окно показывается после неё
    fUpdateDialog: TfrmUpdate;
    fUpdateDest: string;         // куда скачан архив
    fUpdateCancel: Boolean;
    { надписи формы и их перевод }
    fLang: TLangLabels;
    { что сейчас показано в списке корзин }
    fCleanView: (srNone, srAnalyzed, srCleaned);
    { сортировка списков }
    fTargetSort, fStartupSort, fServiceSort: TSortState;
    procedure CheckUpdate(Manual: Boolean);
    procedure RunCheckUpdate;
    procedure CheckUpdateDone(Sender: TObject);
    procedure ShowUpdateDialog;
    procedure UpdateDownloadRequest(Sender: TObject);
    procedure RunUpdateDownload;
    procedure ReportUpdateProgress(Done, Total: Int64);
    procedure UpdateDownloadDone(Sender: TObject);
    procedure InstallDownloadedUpdate;
    { еженедельная проверка запускается, когда окно уже показано }
    procedure WmAutoUpdate(var Msg: TMessage); message WM_APP + 1;
    procedure ApplyLanguage;
    { сведения о программе и текст состояния внизу окна — на текущем языке }
    function AboutText: string;
    function StatusText: string;
    { строки списков — в порядке сортировки }
    procedure FillTargetRows;
    procedure FillStartupRows;
    { строка списка с таким значением Data; nil, если её нет }
    function RowByData(ListView: TListView; Data: Integer): TListItem;
    function TargetItem(Index: Integer): TListItem;
    function TargetCell(Index, Column: Integer): string;
    { тексты колонок по данным, без участия строк списка }
    function ServiceCell(Index, Column: Integer): string;
    function StartupCell(Index, Column: Integer): string;
    { порядок строк 0..Count-1 по колонке из State: числа по значению, текст
      по алфавиту; равные сохраняют естественный порядок }
    function SortedOrder(Count: Integer; const State: TSortState; GetCell: TGetCellEvent): TArray<Integer>;
    { стрелка в заголовке отсортированной колонки }
    procedure MarkSortColumn(ListView: TListView; const State: TSortState);
    procedure AddLogLine(const Line: string);
    procedure LogToMemo(const Line: string);
    procedure SettingsToControls;
    procedure ControlsToSettings;
    procedure FillTargets;
    procedure FillStartup;
    procedure FillServices;
    procedure RefreshServices;
    procedure ShowServices(Data: TServiceArray; Msec: Cardinal; const ErrorMsg: string);
    procedure WaitForServices;
    procedure StartJob(Stage: TCleanStage);
    procedure RunJob;
    procedure JobDone(Sender: TObject);
    procedure EngineProgress(Stage: TCleanStage; TargetIndex, Done, Total: Integer);
    procedure ShowProgress(Stage: TCleanStage; TargetIndex, Done, Total: Integer);
    procedure ShowAnalyzeResults(LogResult: Boolean);
    procedure ShowCleanResults(LogResult: Boolean);
    { браузеры, чьи корзины ждут очистки: запущенным предлагается закрыться }
    function CloseRunningBrowsers: TArray<string>;
    procedure ExcludeRunningBrowsers(const Exes: TArray<string>);
    procedure ClearResults;
    procedure UpdateCleanButtons;
    { колонки службы после изменения её типа запуска }
    procedure UpdateServiceRow(Item: TListItem; const Svc: TServiceInfo);
    { вернуть флажок, если изменить службу не удалось или пользователь передумал }
    procedure RevertCheck(Item: TListItem; Checked: Boolean);
    { вызывается, пока служба останавливается }
    procedure WaitService(Elapsed: Cardinal);
    { общий прогресс-бар в нижней панели окна: виден только во время работы }
    procedure BeginProgress(const Text: string; Total: Integer);
    procedure SetProgress(Done, Total: Integer);
    procedure EndProgress;
    { отмеченные корзины: их список и число }
    function CheckedTargets(out Included: TArray<Boolean>): Integer;
    function SelectedStartup: Integer;
    function SelectedService: Integer;
  public
    constructor Create(AOwner: TComponent); override;
    {$IFDEF DEBUG}
    { отладочный режим «/shots папка»: снимки всех вкладок в BMP-файлы }
    procedure SaveShots(const Folder: string);
    { отладочный режим «/sortcheck»: проверяет сортировку всех списков и
      возвращает число ошибок }
    function CheckSorting: Integer;
    {$ENDIF}
  end;

var
  frmMain: TfrmMain;
  {$IFDEF DEBUG}
  { отладочный режим «/autoupdate»: окно обновления отвечает «Обновить» само }
  AutoInstallUpdate: Boolean;
  { отладочный режим «/shots папка ru|en»: язык, заданный ключом }
  LangShots: string;
  {$ENDIF}

implementation

{$R *.dfm}

const
  ServiceStopTimeout = 20000;        // сколько ждать остановки службы, мс
  UpdateCheckInterval = 7;           // через сколько дней после проверки ищем обновления снова

{ число колонок, созданных в самом окне списка }
function NativeColumnCount(ListView: TListView): Integer;
var
  Header: HWND;
begin
  Result := 0;
  if not ListView.HandleAllocated then
    Exit;
  Header := ListView_GetHeader(ListView.Handle);
  if Header <> 0 then
    Result := Header_GetItemCount(Header);
end;

{ последняя колонка занимает остаток ширины списка; её MinWidth задан на форме и
  VCL не даёт сделать колонку уже }
procedure FitLastColumn(ListView: TListView);
var
  I, Rest: Integer;
begin
  { событие изменения размера приходит ещё при создании окна, когда колонок в нём нет:
    чтение Width в этот момент заставляет VCL взять ширину из пустого заголовка и обнулить её }
  if (ListView.Columns.Count = 0) or (NativeColumnCount(ListView) <> ListView.Columns.Count) then
    Exit;
  Rest := ListView.ClientWidth;
  for I := 0 to ListView.Columns.Count - 2 do
    Dec(Rest, ListView.Columns[I].Width);
  if Rest < 0 then
    Rest := 0;
  if ListView.Columns[ListView.Columns.Count - 1].Width <> Rest then
    ListView.Columns[ListView.Columns.Count - 1].Width := Rest;
end;

procedure TfrmMain.AddLogLine(const Line: string);
begin
  if fClosing then
    Exit;
  memoLog.Lines.Add(Line);
end;

procedure TfrmMain.LogToMemo(const Line: string);
begin
  { журнал пишется и из рабочих потоков }
  if GetCurrentThreadId = MainThreadID then
    AddLogLine(Line)
  else
    TThread.Queue(nil, procedure begin AddLogLine(Line); end);
end;

procedure TfrmMain.SettingsToControls;
begin
  chkConfirmClean.Checked := Sett.ConfirmClean;
  chkSkipRecent.Checked := Sett.SkipAgeHours > 0;
  edAgeHours.Text := IntToStr(Sett.SkipAgeHours);
  chkCloseBrowsers.Checked := Sett.CloseBrowsers;
  chkAutoUpdate.Checked := Sett.AutoUpdate;
  leUpdateUrl.Text := Sett.UpdateUrl;
  { выбор в списке не должен сработать как смена языка }
  fUpdating := True;
  try
    cbLanguage.ItemIndex := Ord(Sett.Language);
  finally
    fUpdating := False;
  end;
end;

procedure TfrmMain.ControlsToSettings;
var
  Hours: Integer;
begin
  Sett.ConfirmClean := chkConfirmClean.Checked;
  Hours := StrToIntDef(Trim(edAgeHours.Text), 24);
  if not chkSkipRecent.Checked then
    Hours := 0;
  Sett.SkipAgeHours := Hours;
  Sett.CloseBrowsers := chkCloseBrowsers.Checked;
  Sett.AutoUpdate := chkAutoUpdate.Checked;
  Sett.UpdateUrl := Trim(leUpdateUrl.Text);
  if cbLanguage.ItemIndex >= 0 then
    Sett.Language := TLanguage(cbLanguage.ItemIndex);
end;

procedure TfrmMain.FillTargets;
begin
  fTargets := EnumTargets;
  fAnalyzed := False;
  fCleanView := srNone;
  FillTargetRows;
end;

{ строки списка корзин. Data строки — номер корзины в fTargets, поэтому порядок
  строк может быть любым: результаты поиска и очистки идут по нему }
procedure TfrmMain.FillTargetRows;
var
  Order: TArray<Integer>;
  I: Integer;
  Item: TListItem;
begin
  { ключи сортировки — тексты прежних строк, поэтому порядок считается до очистки }
  Order := SortedOrder(Length(fTargets), fTargetSort, TargetCell);
  fUpdating := True;
  try
    lvTargets.Items.BeginUpdate;
    try
      lvTargets.Items.Clear;
      { строки добавляются по одной: свойство Count у обычного списка не создаёт строки }
      for I := 0 to High(Order) do
      begin
        Item := lvTargets.Items.Add;
        Item.Data := Pointer(NativeInt(Order[I]));
        Item.Caption := fTargets[Order[I]].Group;
        Item.SubItems.Add(fTargets[Order[I]].Caption);
        Item.SubItems.Add('');
        Item.SubItems.Add('');
        Item.SubItems.Add('');
        Item.Checked := TargetEnabled(fTargets[Order[I]].Id, fTargets[Order[I]].EnabledByDefault);
      end;
    finally
      lvTargets.Items.EndUpdate;
    end;
  finally
    fUpdating := False;
  end;
  FitLastColumn(lvTargets);
  MarkSortColumn(lvTargets, fTargetSort);
  { показанные результаты переносятся в новые строки }
  case fCleanView of
    srAnalyzed:
      ShowAnalyzeResults(False);
    srCleaned:
      ShowCleanResults(False);
  else
    lblCleanTotal.Caption := fIdleHint;
  end;
  UpdateCleanButtons;
end;

procedure TfrmMain.FillStartup;
begin
  fStartup := ReadStartup;
  FillStartupRows;
end;

{ строки списка автозагрузки — в порядке сортировки; выделенная строка сохраняется }
procedure TfrmMain.FillStartupRows;
var
  Order: TArray<Integer>;
  I, Selected: Integer;
  E: TStartupEntry;
  Item: TListItem;
begin
  Selected := SelectedStartup;
  Order := SortedOrder(Length(fStartup), fStartupSort, StartupCell);
  fUpdating := True;
  try
    lvStartup.Items.BeginUpdate;
    try
      lvStartup.Items.Clear;
      for I := 0 to High(Order) do
      begin
        E := fStartup[Order[I]];
        Item := lvStartup.Items.Add;
        Item.Data := Pointer(NativeInt(Order[I]));
        Item.Caption := E.Name;
        Item.SubItems.Add(E.Company);
        Item.SubItems.Add(E.Command);
        Item.SubItems.Add(StartupLocationName(E.Location));
        Item.SubItems.Add(StartupEnabledName(E));
        Item.Checked := E.Enabled;
      end;
    finally
      lvStartup.Items.EndUpdate;
    end;
  finally
    fUpdating := False;
  end;
  lblStartupCount.Caption := Format(Tr('Записей: %d'), [Length(fStartup)]);
  { полоса прокрутки появляется после заполнения — подгоняем колонки уже с ней }
  FitLastColumn(lvStartup);
  MarkSortColumn(lvStartup, fStartupSort);
  Item := RowByData(lvStartup, Selected);
  if Item <> nil then
  begin
    lvStartup.Selected := Item;
    Item.MakeVisible(True);
  end;
end;

procedure TfrmMain.FillServices;
var
  Visible: TArray<Boolean>;
  Order: TArray<Integer>;
  Filter, Text: string;
  I, N, Selected, Shown: Integer;
  Svc: TServiceInfo;
  Item: TListItem;
begin
  Selected := SelectedService;
  { отбираем службы по фильтру, потом одним заходом заполняем список
    в порядке сортировки }
  Filter := LowerCase(Trim(edServicesFilter.Text));
  SetLength(Visible, Length(fServices));
  Shown := 0;
  for I := 0 to High(fServices) do
  begin
    Svc := fServices[I];
    Visible[I] := not (chkHideMicrosoft.Checked and IsMicrosoftService(Svc));
    if Visible[I] and (Filter <> '') then
    begin
      Text := LowerCase(Svc.DisplayName + ' ' + Svc.Name + ' ' + Svc.Description + ' ' + Svc.Company + ' ' + Svc.ExePath);
      Visible[I] := Pos(Filter, Text) > 0;
    end;
    if Visible[I] then
      Inc(Shown);
  end;
  Order := SortedOrder(Length(fServices), fServiceSort, ServiceCell);
  fUpdating := True;
  try
    lvServices.Items.BeginUpdate;
    try
      lvServices.Items.Clear;
      for N := 0 to High(Order) do
      begin
        if not Visible[Order[N]] then
          Continue;
        Svc := fServices[Order[N]];
        Item := lvServices.Items.Add;
        Item.Data := Pointer(NativeInt(Order[N]));
        Item.Caption := Svc.DisplayName;
        Item.SubItems.Add(Svc.Company);
        Item.SubItems.Add(ServiceStateName(Svc.State));
        Item.SubItems.Add(StartTypeName(Svc.StartType));
        Item.SubItems.Add(Svc.Description);
        Item.SubItems.Add(Svc.ExePath);
        Item.Checked := ServiceAutoStart(Svc);
      end;
    finally
      lvServices.Items.EndUpdate;
    end;
  finally
    fUpdating := False;
  end;
  lblServicesCount.Caption := Format(Tr('Показано: %d из %d'), [Shown, Length(fServices)]);
  { полоса прокрутки появляется после заполнения — подгоняем колонки уже с ней }
  FitLastColumn(lvServices);
  MarkSortColumn(lvServices, fServiceSort);
  Item := RowByData(lvServices, Selected);
  if Item <> nil then
  begin
    lvServices.Selected := Item;
    Item.MakeVisible(True);
  end;
end;

procedure TfrmMain.RefreshServices;
var
  Worker: TThread;
begin
  if fServicesLoading then
    Exit;
  fServicesLoading := True;
  btnServicesRefresh.Enabled := False;
  lblServicesCount.Caption := Tr('Чтение служб…');
  { сведения о сотнях файлов читаются в фоне, чтобы окно не замирало }
  Worker := TThread.CreateAnonymousThread(
    procedure
    var
      Data: TServiceArray;
      Ticks, Elapsed: Cardinal;
      ErrorMsg: string;
    begin
      Ticks := GetTickCount;
      ErrorMsg := '';
      try
        Data := ReadServices;
      except
        on E: Exception do
        begin
          ErrorMsg := E.Message;
          Data := nil;
        end;
      end;
      Elapsed := GetTickCount - Ticks;
      TThread.Synchronize(nil, procedure begin ShowServices(Data, Elapsed, ErrorMsg); end);
    end);
  Worker.Start;
end;

procedure TfrmMain.ShowServices(Data: TServiceArray; Msec: Cardinal; const ErrorMsg: string);
begin
  fServicesLoading := False;
  btnServicesRefresh.Enabled := True;
  if ErrorMsg <> '' then
    Log(Tr('Не удалось прочитать службы: ') + ErrorMsg);
  fServices := Data;
  FillServices;
  Log(Format(Tr('Прочитано служб: %d за %d мс'), [Length(fServices), Msec]));
end;

procedure TfrmMain.WaitForServices;
var
  Ticks: Cardinal;
begin
  { результат поток передаёт через Synchronize, поэтому главное окно должно выбирать сообщения }
  Ticks := GetTickCount;
  while fServicesLoading and (GetTickCount - Ticks < 10000) do
  begin
    Application.ProcessMessages;
    Sleep(5);
  end;
end;

function TfrmMain.SelectedStartup: Integer;
begin
  Result := -1;
  if lvStartup.Selected <> nil then
    Result := Integer(NativeInt(lvStartup.Selected.Data));
  if (Result < 0) or (Result > High(fStartup)) then
    Result := -1;
end;

function TfrmMain.SelectedService: Integer;
begin
  Result := -1;
  if lvServices.Selected <> nil then
    Result := Integer(NativeInt(lvServices.Selected.Data));
  if (Result < 0) or (Result > High(fServices)) then
    Result := -1;
end;

{ сведения о программе в правой части вкладки настроек }
function TfrmMain.AboutText: string;
begin
  Result := Format('%s %s'#13#10#13#10 +
    Tr('Очистка временных файлов и кэша браузеров, управление автозагрузкой и службами Windows.'),
    [AppName, AppVersion]);
end;

{ текст состояния внизу окна: с правами администратора программа или без }
function TfrmMain.StatusText: string;
begin
  if IsAdmin then
    Result := Format(Tr('%s %s — запущено от имени администратора'), [AppName, AppVersion])
  else
    Result := Format(Tr('%s %s — без прав администратора: очистка системных папок и изменение служб недоступны'),
      [AppName, AppVersion]);
end;

constructor TfrmMain.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  { элементы формы уже созданы из файла формы: их надписи переводятся на
    действующий язык, а русские запоминаются — при смене языка перевод повторится }
  fLang := TLangLabels.Create(Self);
  { до первого щелчка по заголовку списки идут в естественном порядке }
  fTargetSort.Column := -1;
  fStartupSort.Column := -1;
  fServiceSort.Column := -1;
end;

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  { настройки читаются при запуске программы, до создания формы }
  OnLogEvent := LogToMemo;
  { любая ошибка сначала попадает в журнал }
  Application.OnException := AppException;

  Caption := Format('%s %s', [AppName, AppVersion]);
  fStatusText := StatusText;
  { подсказка на вкладке очистки задана на форме и уже переведена }
  fIdleHint := lblCleanTotal.Caption;
  lblStatus.Caption := fStatusText;
  lblAbout.Caption := AboutText;
  { варианты языка: «как в Windows» и два языка; названия языков не переводятся }
  cbLanguage.Items.Add(Tr('Как в Windows'));
  cbLanguage.Items.Add('Русский');
  cbLanguage.Items.Add('English');

  { окно в том же месте и того же размера, что и в прошлый раз }
  if (Sett.WindowWidth > 0) and (Sett.WindowHeight > 0) then
    SetBounds(Sett.WindowLeft, Sett.WindowTop, Sett.WindowWidth, Sett.WindowHeight);
  if (Sett.ActiveTab >= 0) and (Sett.ActiveTab < pgcMain.PageCount) then
    pgcMain.ActivePageIndex := Sett.ActiveTab;

  SettingsToControls;
end;

procedure TfrmMain.FormShow(Sender: TObject);
begin
  { списки заполняются только при первом показе: в OnCreate окна списков ещё не созданы }
  if fShown then
    Exit;
  fShown := True;
  FillTargets;
  FillStartup;
  RefreshServices;
  if AppUpdated then
  begin
    Log(Format(Tr('Программа обновлена до версии %s'), [AppVersion]));
    ShowAppMsg(Format(Tr('CompCleaner обновлён до версии %s.'), [AppVersion]), mtInformation, [mbOK], 0);
  end
  else
    Log(Tr('Программа запущена'));
  { обновления проверяются не чаще раза в неделю, когда окно уже показано }
  if not SilentMode and Sett.AutoUpdate and (Now - Sett.LastUpdateCheck >= UpdateCheckInterval) then
    PostMessage(Handle, WM_APP + 1, 0, 0);
end;

procedure TfrmMain.WmAutoUpdate(var Msg: TMessage);
begin
  if not fBusy then
    CheckUpdate(False);
end;

procedure TfrmMain.AppException(Sender: TObject; E: Exception);
begin
  Log(Tr('Ошибка: ') + E.ClassName + ' — ' + E.Message);
  if not SilentMode then
    ShowAppMsg(E.Message, mtError, [mbOK], 0);
end;

procedure TfrmMain.FormClose(Sender: TObject; var Action: TCloseAction);
var
  Ticks: Cardinal;
begin
  fClosing := True;
  { дождаться фонового чтения служб: оно обращается к форме }
  WaitForServices;
  { остановить очистку и дождаться рабочего потока }
  if fBusy then
  begin
    if fEngine <> nil then
      fEngine.Cancel;
    Ticks := GetTickCount;
    while not fWorkerDone and (GetTickCount - Ticks < 30000) do
    begin
      Application.ProcessMessages;
      Sleep(5);
    end;
  end;
  { проверка обновлений могла идти в фоне: она обращается к форме, дожидаемся её }
  fUpdateCancel := True;
  Ticks := GetTickCount;
  while (fUpdateWorker <> nil) and (GetTickCount - Ticks < 5000) do
  begin
    Application.ProcessMessages;
    Sleep(5);
  end;

  ControlsToSettings;
  if WindowState = wsNormal then
  begin
    Sett.WindowLeft := Left;
    Sett.WindowTop := Top;
    Sett.WindowWidth := Width;
    Sett.WindowHeight := Height;
  end;
  Sett.ActiveTab := pgcMain.ActivePageIndex;
  SaveSettings;
  Log(Tr('Программа закрыта'));
end;

procedure TfrmMain.pgcMainChange(Sender: TObject);
begin
  if (pgcMain.ActivePage = tsServices) and (Length(fServices) = 0) and not fServicesLoading then
    RefreshServices;
end;

procedure TfrmMain.lvTargetsItemChecked(Sender: TObject; Item: TListItem);
var
  Idx: Integer;
begin
  if fUpdating or (Item = nil) then
    Exit;
  { строка могла переехать на другое место сортировкой: корзину сообщает Data }
  Idx := Integer(NativeInt(Item.Data));
  if (Idx < 0) or (Idx > High(fTargets)) then
    Exit;
  SetTargetEnabled(fTargets[Idx].Id, Item.Checked);
  { состав очистки изменился — прежние результаты не годятся
    (на время работы список отключается, поэтому очистка здесь уже не идёт) }
  if fCleanView <> srNone then
  begin
    ClearResults;
    UpdateCleanButtons;
  end;
end;

procedure TfrmMain.btnAnalyzeClick(Sender: TObject);
var
  Included: TArray<Boolean>;
begin
  if fBusy then
    Exit;
  SetLength(Included, 0);
  if CheckedTargets(Included) = 0 then
  begin
    ShowAppMsg(Tr('Отметьте флажками, что нужно очистить.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  ClearResults;
  StartJob(csAnalyzing);
end;

procedure TfrmMain.btnCleanClick(Sender: TObject);
var
  Files: Integer;
  Bytes: Int64;
  StillRunning: TArray<string>;
begin
  if fBusy then
    Exit;
  { запущенный браузер держит свои файлы: сначала разбираемся с ним }
  StillRunning := CloseRunningBrowsers;
  if Length(StillRunning) > 0 then
    ExcludeRunningBrowsers(StillRunning);
  SumResults(fResults, Files, Bytes);
  if Files = 0 then
  begin
    if Length(StillRunning) > 0 then
      ShowAppMsg(Tr('Браузер не закрылся и держит свои файлы. Закройте его и повторите очистку.'),
        mtInformation, [mbOK], 0);
    Exit;
  end;
  if Sett.ConfirmClean and
    (ShowAppMsg(Format(Tr('Будут окончательно удалены %s (%s), минуя корзину.'#13#10'Продолжить?'),
      [FormatSize(Bytes), CountText(Files, 'файл', 'файла', 'файлов')]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then
    Exit;
  StartJob(csCleaning);
end;

{ возвращает имена процессов браузеров, которые остались работать }
function TfrmMain.CloseRunningBrowsers: TArray<string>;
const
  CloseTimeout = 15000;      // сколько ждать закрытия браузера, мс
var
  Exes, Names: TArray<string>;
  B: TBrowser;
  I: Integer;
  Left: string;
  Ticks: Cardinal;
begin
  SetLength(Exes, 0);
  SetLength(Names, 0);
  SetLength(Result, 0);
  for I := 0 to High(fResults) do
  begin
    if (fResults[I].FileCount = 0) or (fResults[I].TargetIndex > High(fTargets)) then
      Continue;
    B := BrowserOfTarget(fTargets[fResults[I].TargetIndex]);
    if (B.ExeName = '') or not IsProcessRunning(B.ExeName) or InList(Exes, B.ExeName) then
      Continue;
    SetLength(Exes, Length(Exes) + 1);
    Exes[High(Exes)] := B.ExeName;
    SetLength(Names, Length(Names) + 1);
    Names[High(Names)] := B.Name;
  end;
  if Length(Exes) = 0 then
    Exit;
  { отказ или выключенная настройка — браузеры не трогаем }
  if not Sett.CloseBrowsers or
    (ShowAppMsg(Format(Tr('Запущены: %s.'#13#10#13#10'Браузер держит свои файлы, и очистить его кэш и историю не получится. Закрыть его?'),
      [string.Join(', ', Names)]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then
  begin
    Result := Exes;
    Exit;
  end;
  for I := 0 to High(Exes) do
    RequestCloseBrowser(Exes[I]);
  { браузеру нужно время, чтобы закрыться; окно программы в это время отвечает }
  Ticks := GetTickCount;
  repeat
    SetLength(Result, 0);
    Left := '';
    for I := 0 to High(Exes) do
      if IsProcessRunning(Exes[I]) then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Exes[I];
        if Left <> '' then
          Left := Left + ', ';
        Left := Left + Names[I];
      end;
    if Length(Result) = 0 then
      Break;
    BeginProgress(Format(Tr('Закрытие: %s…'), [Left]), CloseTimeout);
    SetProgress(GetTickCount - Ticks, CloseTimeout);
    Application.ProcessMessages;
    Sleep(100);
  until GetTickCount - Ticks >= CloseTimeout;
  EndProgress;
end;

{ корзины браузеров, которые остались запущенными, из очистки убираются }
procedure TfrmMain.ExcludeRunningBrowsers(const Exes: TArray<string>);
var
  Kept: TCleanResults;
  B: TBrowser;
  Item: TListItem;
  I: Integer;
begin
  SetLength(Kept, 0);
  for I := 0 to High(fResults) do
  begin
    if fResults[I].TargetIndex > High(fTargets) then
      Continue;
    B := BrowserOfTarget(fTargets[fResults[I].TargetIndex]);
    if (B.ExeName <> '') and InList(Exes, B.ExeName) then
    begin
      Item := TargetItem(fResults[I].TargetIndex);
      if Item <> nil then
        Item.SubItems[3] := Tr('Браузер запущен — пропущено');
      Continue;
    end;
    SetLength(Kept, Length(Kept) + 1);
    Kept[High(Kept)] := fResults[I];
  end;
  fResults := Kept;
end;

procedure TfrmMain.btnCancelClick(Sender: TObject);
begin
  if fEngine <> nil then
    fEngine.Cancel;
end;

{ флажок автозагрузки применяется сразу, как в Диспетчере задач }
procedure TfrmMain.lvStartupItemChecked(Sender: TObject; Item: TListItem);
var
  Idx: Integer;
  E: TStartupEntry;
  Action: string;
begin
  if fUpdating or (Item = nil) then
    Exit;
  Idx := Integer(NativeInt(Item.Data));
  if (Idx < 0) or (Idx > High(fStartup)) then
    Exit;
  E := fStartup[Idx];
  if E.Enabled = Item.Checked then
    Exit;
  if Item.Checked then
    Action := Tr('включить')
  else
    Action := Tr('отключить');
  try
    SetStartupEnabled(E, Item.Checked);
    fStartup[Idx].Enabled := Item.Checked;
    Item.SubItems[3] := StartupEnabledName(fStartup[Idx]);
    if Item.Checked then
      Log(Tr('Автозагрузка включена: ') + E.Name)
    else
      Log(Tr('Автозагрузка отключена: ') + E.Name);
  except
    on Ex: Exception do
    begin
      { не получилось: флажок возвращается, ошибка — в журнал и на экран }
      Log(Format(Tr('Не удалось %s автозагрузку «%s»: %s'), [Action, E.Name, Ex.Message]));
      fUpdating := True;
      try
        Item.Checked := E.Enabled;
      finally
        fUpdating := False;
      end;
      ShowAppMsg(Format(Tr('Не удалось %s автозагрузку «%s».'#13#10'%s'), [Action, E.Name, Ex.Message]),
        mtError, [mbOK], 0);
    end;
  end;
end;

procedure TfrmMain.UpdateServiceRow(Item: TListItem; const Svc: TServiceInfo);
begin
  { флажок ставится программно: событие флажка в это время не обрабатывается }
  fUpdating := True;
  try
    Item.SubItems[2] := ServiceStateName(Svc.State);
    Item.SubItems[3] := StartTypeName(Svc.StartType);
    Item.Checked := ServiceAutoStart(Svc);
  finally
    fUpdating := False;
  end;
end;

procedure TfrmMain.RevertCheck(Item: TListItem; Checked: Boolean);
begin
  fUpdating := True;
  try
    Item.Checked := Checked;
  finally
    fUpdating := False;
  end;
end;

{ пока служба останавливается, окно отвечает на действия и показывает прогресс }
procedure TfrmMain.WaitService(Elapsed: Cardinal);
begin
  SetProgress(Elapsed, ServiceStopTimeout);
  Application.ProcessMessages;
end;

{ флажок службы применяется сразу. Включён — служба запускается автоматически,
  выключен — тип запуска «Вручную». Исходный тип запоминается и восстанавливается }
procedure TfrmMain.lvServicesItemChecked(Sender: TObject; Item: TListItem);
var
  Idx, Saved, Answer: Integer;
  Svc: TServiceInfo;
  NewType: TServiceStartType;
  Question, Err, Note: string;
  StopIt: Boolean;
begin
  if fUpdating or (Item = nil) then
    Exit;
  Idx := Integer(NativeInt(Item.Data));
  if (Idx < 0) or (Idx > High(fServices)) then
    Exit;
  Svc := fServices[Idx];
  if ServiceAutoStart(Svc) = Item.Checked then
    Exit;

  if Item.Checked then
  begin
    { исходный тип восстанавливается; если программа службу не трогала — автоматический запуск }
    Saved := SavedServiceStart(Svc.Name);
    if (Saved >= Ord(stSystem)) and (Saved <= Ord(stAutoDelayed)) then
      NewType := TServiceStartType(Saved)
    else
      NewType := stAuto;
    Question := Format(Tr('Служба «%s» будет запускаться автоматически (тип запуска «%s»). Продолжить?'),
      [Svc.DisplayName, StartTypeName(NewType)]);
    if ShowAppMsg(Question, mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    begin
      RevertCheck(Item, False);
      Exit;
    end;
    try
      ChangeServiceStart(Svc.Name, NewType);
      SaveServiceStart(Svc.Name, -1);
      fServices[Idx].StartType := NewType;
      UpdateServiceRow(Item, fServices[Idx]);
      Log(Format(Tr('Служба «%s»: тип запуска «%s»'), [Svc.Name, StartTypeName(NewType)]));
    except
      on E: Exception do
      begin
        Log(Format(Tr('Не удалось включить службу «%s»: %s'), [Svc.Name, E.Message]));
        RevertCheck(Item, False);
        ShowAppMsg(Format(Tr('Не удалось изменить тип запуска службы «%s».'#13#10'%s'), [Svc.DisplayName, E.Message]),
          mtError, [mbOK], 0);
      end;
    end;
    Exit;
  end;

  { снятие флажка: «Вручную» вместо автоматического запуска }
  Question := Format(Tr('Служба «%s» не будет запускаться при загрузке Windows (тип запуска «Вручную»).'#13#10 +
    'Остановить её, если она работает сейчас?'), [Svc.DisplayName]);
  if IsCriticalService(Svc.Name) then
    Question := Tr('Эту службу не рекомендуется отключать: от неё зависят другие компоненты Windows.'#13#10#13#10) + Question;
  Answer := ShowAppMsg(Question, mtConfirmation, [mbYes, mbNo, mbCancel], 0);
  if Answer = mrCancel then
  begin
    RevertCheck(Item, True);
    Exit;
  end;
  StopIt := (Answer = mrYes) and (Svc.State <> ssStopped);
  BeginProgress(Format(Tr('Служба: %s…'), [Svc.DisplayName]), ServiceStopTimeout);
  try
    Err := '';
    if StopIt then
    begin
      Err := StopService(Svc.Name, ServiceStopTimeout, WaitService);
      if Err = '' then
        fServices[Idx].State := ssStopped
      else
        Log(Format(Tr('Служба «%s» не остановлена: %s'), [Svc.Name, Err]));
    end;
    { исходный тип запоминается, только если его ещё не запоминали }
    if SavedServiceStart(Svc.Name) < 0 then
      SaveServiceStart(Svc.Name, Ord(Svc.StartType));
    ChangeServiceStart(Svc.Name, stManual);
    fServices[Idx].StartType := stManual;
    UpdateServiceRow(Item, fServices[Idx]);
    Note := '';
    if StopIt and (Err = '') then
      Note := Tr(', остановлена');
    Log(Format(Tr('Служба «%s»: тип запуска «Вручную»%s'), [Svc.Name, Note]));
    if (Err <> '') and (Answer = mrYes) then
      ShowAppMsg(Format(Tr('Тип запуска службы «%s» изменён на «Вручную».'#13#10#13#10'Остановить её не удалось: %s'),
        [Svc.DisplayName, Err]), mtWarning, [mbOK], 0);
  except
    on E: Exception do
    begin
      Log(Format(Tr('Не удалось изменить службу «%s»: %s'), [Svc.Name, E.Message]));
      RevertCheck(Item, True);
      ShowAppMsg(Format(Tr('Не удалось изменить тип запуска службы «%s».'#13#10'%s'), [Svc.DisplayName, E.Message]),
        mtError, [mbOK], 0);
    end;
  end;
  EndProgress;
end;

procedure TfrmMain.lvListsResize(Sender: TObject);
begin
  FitLastColumn(TListView(Sender));
end;

{ текст ячейки: первой колонки — Caption строки, остальных — SubItems }
function CellText(Item: TListItem; Column: Integer): string;
begin
  Result := '';
  if Item = nil then
    Exit;
  if Column <= 0 then
    Result := Item.Caption
  else if Column - 1 < Item.SubItems.Count then
    Result := Item.SubItems[Column - 1];
end;

{ текст ячейки как число: пустая ячейка — ноль, размеры («745 КБ», «1,2 ГБ») —
  в байтах; не число — False }
function CellNumber(const Text: string; out Value: Double): Boolean;
var
  N: Integer;
begin
  Value := 0;
  Result := Trim(Text) = '';
  if Result then
    Exit;
  if TryStrToInt(Trim(Text), N) then
  begin
    Value := N;
    Result := True;
  end
  else
    Result := TryParseSize(Text, Value);
end;

{ ячейки для сортировки: числа по значению, остальное — по алфавиту без учёта регистра }
function CompareCells(const A, B: string): Integer;
var
  X, Y: Double;
begin
  if CellNumber(A, X) and CellNumber(B, Y) then
    Result := CompareValue(X, Y)
  else
    Result := CompareText(A, B);
end;

{ щелчок по заголовку: другая колонка — по возрастанию, та же — обратный порядок }
procedure ToggleSort(var State: TSortState; Column: Integer);
begin
  if State.Column = Column then
    State.Descending := not State.Descending
  else
  begin
    State.Column := Column;
    State.Descending := False;
  end;
end;

procedure TfrmMain.lvTargetsColumnClick(Sender: TObject; Column: TListColumn);
begin
  ToggleSort(fTargetSort, Column.Index);
  FillTargetRows;
end;

procedure TfrmMain.lvStartupColumnClick(Sender: TObject; Column: TListColumn);
begin
  ToggleSort(fStartupSort, Column.Index);
  FillStartupRows;
end;

procedure TfrmMain.lvServicesColumnClick(Sender: TObject; Column: TListColumn);
begin
  ToggleSort(fServiceSort, Column.Index);
  FillServices;
end;

function TfrmMain.RowByData(ListView: TListView; Data: Integer): TListItem;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to ListView.Items.Count - 1 do
    if Integer(NativeInt(ListView.Items[I].Data)) = Data then
      Exit(ListView.Items[I]);
end;

function TfrmMain.TargetItem(Index: Integer): TListItem;
begin
  Result := RowByData(lvTargets, Index);
end;

{ у корзин числа и результат известны только строкам списка: ключи берём из них }
function TfrmMain.TargetCell(Index, Column: Integer): string;
begin
  Result := CellText(TargetItem(Index), Column);
end;

{ тексты колонок службы — по данным, без участия строк списка: годятся и сразу
  после перечитывания служб }
function TfrmMain.ServiceCell(Index, Column: Integer): string;
var
  Svc: TServiceInfo;
begin
  Svc := fServices[Index];
  case Column of
    0:
      Result := Svc.DisplayName;
    1:
      Result := Svc.Company;
    2:
      Result := ServiceStateName(Svc.State);
    3:
      Result := StartTypeName(Svc.StartType);
    4:
      Result := Svc.Description;
  else
    Result := Svc.ExePath;
  end;
end;

function TfrmMain.StartupCell(Index, Column: Integer): string;
var
  E: TStartupEntry;
begin
  E := fStartup[Index];
  case Column of
    0:
      Result := E.Name;
    1:
      Result := E.Company;
    2:
      Result := E.Command;
    3:
      Result := StartupLocationName(E.Location);
  else
    Result := StartupEnabledName(E);
  end;
end;

{ должна ли ячейка A (строка IndexA) стоять раньше ячейки B: по значению,
  при равных — по естественному порядку номеров }
function SortBefore(const A, B: string; IndexA, IndexB: Integer; const State: TSortState): Boolean;
var
  Cmp: Integer;
begin
  Cmp := CompareCells(A, B);
  if Cmp = 0 then
    Result := IndexA < IndexB
  else
  begin
    if State.Descending then
      Cmp := -Cmp;
    Result := Cmp < 0;
  end;
end;

function TfrmMain.SortedOrder(Count: Integer; const State: TSortState; GetCell: TGetCellEvent): TArray<Integer>;
var
  Keys: TArray<string>;
  I, J, Row: Integer;
begin
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := I;
  if (State.Column < 0) or (Count < 2) then
    Exit;
  SetLength(Keys, Count);
  for I := 0 to Count - 1 do
    Keys[I] := GetCell(I, State.Column);
  { вставками: списки невелики, а сортировка устойчива — равные остаются
    в естественном порядке, как задано сравнением }
  for I := 1 to High(Result) do
  begin
    Row := Result[I];
    J := I - 1;
    while (J >= 0) and SortBefore(Keys[Row], Keys[Result[J]], Row, Result[J], State) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := Row;
  end;
end;

{ стрелка в заголовке отсортированной колонки — средствами самого заголовка }
procedure TfrmMain.MarkSortColumn(ListView: TListView; const State: TSortState);
var
  Header: HWND;
  Item: THDItem;
  I: Integer;
begin
  Header := ListView_GetHeader(ListView.Handle);
  FillChar(Item, SizeOf(Item), 0);
  Item.Mask := HDI_FORMAT;
  for I := 0 to ListView.Columns.Count - 1 do
  begin
    Header_GetItem(Header, I, Item);
    Item.fmt := Item.fmt and not (HDF_SORTUP or HDF_SORTDOWN);
    if I = State.Column then
      if State.Descending then
        Item.fmt := Item.fmt or HDF_SORTDOWN
      else
        Item.fmt := Item.fmt or HDF_SORTUP;
    Header_SetItem(Header, I, Item);
  end;
end;

procedure TfrmMain.btnStartupRefreshClick(Sender: TObject);
begin
  FillStartup;
end;

procedure TfrmMain.lvStartupMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Item: TListItem;
begin
  { правый щелчок выделяет строку под курсором — с ней работает контекстное меню }
  if Button <> mbRight then
    Exit;
  Item := lvStartup.GetItemAt(X, Y);
  if Item <> nil then
    lvStartup.Selected := Item;
end;

procedure TfrmMain.miStartupRefreshClick(Sender: TObject);
begin
  FillStartup;
end;

procedure TfrmMain.miStartupOpenFileClick(Sender: TObject);
begin
  if SelectedStartup >= 0 then
    ShowInExplorer(fStartup[SelectedStartup].ExePath);
end;

procedure TfrmMain.edServicesFilterChange(Sender: TObject);
begin
  FillServices;
end;

procedure TfrmMain.chkHideMicrosoftClick(Sender: TObject);
begin
  FillServices;
end;

procedure TfrmMain.btnServicesRefreshClick(Sender: TObject);
begin
  RefreshServices;
end;

procedure TfrmMain.lvServicesMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Item: TListItem;
begin
  if Button <> mbRight then
    Exit;
  Item := lvServices.GetItemAt(X, Y);
  if Item <> nil then
    lvServices.Selected := Item;
end;

procedure TfrmMain.pmServicesPopup(Sender: TObject);
begin
  miSvcOpenFile.Enabled := SelectedService >= 0;
end;

procedure TfrmMain.miSvcRefreshClick(Sender: TObject);
begin
  RefreshServices;
end;

procedure TfrmMain.miSvcOpenFileClick(Sender: TObject);
begin
  if SelectedService >= 0 then
    ShowInExplorer(fServices[SelectedService].ExePath);
end;

procedure TfrmMain.miSvcMscClick(Sender: TObject);
begin
  ShellExecute(0, 'open', 'services.msc', nil, nil, SW_SHOWNORMAL);
end;

procedure TfrmMain.btnLogOpenClick(Sender: TObject);
begin
  if FileExists(LogFileName) then
    ShellExecute(0, 'open', 'notepad.exe', PChar('"' + LogFileName + '"'), nil, SW_SHOWNORMAL);
end;

procedure TfrmMain.btnLogClearClick(Sender: TObject);
begin
  memoLog.Lines.Clear;
end;

procedure TfrmMain.btnSaveSettingsClick(Sender: TObject);
begin
  ControlsToSettings;
  { неверный адрес не мешает сохраниться, но обновления по нему искать нельзя }
  if (Sett.UpdateUrl <> '') and not IsHttpsUrl(Sett.UpdateUrl) then
    ShowAppMsg(Tr('Адрес файла версии должен начинаться с https://.'#13#10 +
      'Пока он не исправлен, обновления проверяются на сайте программы.'), mtWarning, [mbOK], 0);
  SaveSettings;
  Log(Tr('Настройки сохранены'));
end;

{ обе кнопки («Проверить сейчас» и «Проверить обновления») делают одно и то же }
procedure TfrmMain.btnCheckUpdateClick(Sender: TObject);
begin
  CheckUpdate(True);
end;

procedure TfrmMain.btnUpdateClick(Sender: TObject);
begin
  CheckUpdate(True);
end;

{ язык меняется сразу — результат видно; сохраняется выбор вместе
  с остальными настройками }
procedure TfrmMain.cbLanguageChange(Sender: TObject);
begin
  if fUpdating or fBusy or (cbLanguage.ItemIndex < 0) then
    Exit;
  Sett.Language := TLanguage(cbLanguage.ItemIndex);
  SetLanguage(Sett.Language);
  ApplyLanguage;
end;

{ надписи формы, списки и сводки перерисовываются на новом языке }
procedure TfrmMain.ApplyLanguage;
begin
  fLang.Apply;
  lblAbout.Caption := AboutText;
  fStatusText := StatusText;
  lblStatus.Caption := fStatusText;
  { после перевода в подсказке вкладки очистки — текст на новом языке }
  fIdleHint := lblCleanTotal.Caption;
  FillTargetRows;
  FillStartupRows;
  FillServices;
end;

procedure TfrmMain.btnAppWizClick(Sender: TObject);
begin
  { классический апплет; если в новой сборке Windows его нет — страница «Приложения» в Параметрах }
  if ShellExecute(0, 'open', 'appwiz.cpl', nil, nil, SW_SHOWNORMAL) <= 32 then
    ShellExecute(0, 'open', 'ms-settings:appsfeatures', nil, nil, SW_SHOWNORMAL);
end;

function TfrmMain.CheckedTargets(out Included: TArray<Boolean>): Integer;
var
  I, Idx: Integer;
begin
  SetLength(Included, Length(fTargets));
  for I := Low(Included) to High(Included) do
    Included[I] := False;
  Result := 0;
  { порядок строк зависит от сортировки: корзину сообщает Data строки }
  for I := 0 to lvTargets.Items.Count - 1 do
  begin
    Idx := Integer(NativeInt(lvTargets.Items[I].Data));
    if (Idx < 0) or (Idx > High(Included)) then
      Continue;
    Included[Idx] := lvTargets.Items[I].Checked;
    if Included[Idx] then
      Inc(Result);
  end;
end;

procedure TfrmMain.StartJob(Stage: TCleanStage);
begin
  if Stage = csAnalyzing then
    fCheckedCount := CheckedTargets(fIncluded)
  else
    fCheckedCount := 0;
  fStage := Stage;
  fBusy := True;
  fWorkerDone := False;
  fJobError := '';
  fEngine := TCleanEngine.Create;
  fEngine.OnProgress := EngineProgress;
  if Stage = csAnalyzing then
    BeginProgress(Tr('Анализ…'), fCheckedCount)
  else
    BeginProgress(Tr('Очистка…'), 0);
  UpdateCleanButtons;
  fWorker := TThread.CreateAnonymousThread(RunJob);
  fWorker.FreeOnTerminate := True;
  fWorker.OnTerminate := JobDone;
  fWorker.Start;
end;

{ рабочий поток }
procedure TfrmMain.RunJob;
begin
  try
    if fStage = csAnalyzing then
      fResults := fEngine.Analyze(fTargets, fIncluded, Sett.SkipAgeHours)
    else
      fEngine.Clean(fTargets, fResults);
  except
    { ошибка рабочего потока показывается в главном }
    on E: Exception do
    begin
      fJobError := E.Message;
      Log(Tr('Ошибка: ') + E.ClassName + ' — ' + E.Message);
    end;
  end;
end;

procedure TfrmMain.JobDone(Sender: TObject);
begin
  fWorkerDone := True;
  if fClosing then
    Exit;
  fBusy := False;
  FreeAndNil(fEngine);
  EndProgress;
  if fJobError <> '' then
  begin
    lblCleanTotal.Caption := fIdleHint;
    ShowAppMsg(fJobError, mtError, [mbOK], 0);
  end
  else if fStage = csAnalyzing then
    ShowAnalyzeResults(True)
  else
    ShowCleanResults(True);
  UpdateCleanButtons;
  { новая версия нашлась, пока шла очистка: теперь можно предложить её }
  if fUpdatePending then
  begin
    fUpdatePending := False;
    ShowUpdateDialog;
  end;
end;

procedure TfrmMain.EngineProgress(Stage: TCleanStage; TargetIndex, Done, Total: Integer);
begin
  { вызывается из рабочего потока: элементы управления трогает только главный поток }
  TThread.Queue(nil, procedure begin ShowProgress(Stage, TargetIndex, Done, Total); end);
end;

procedure TfrmMain.ShowProgress(Stage: TCleanStage; TargetIndex, Done, Total: Integer);
var
  I, Passed: Integer;
  Name: string;
begin
  if fClosing then
    Exit;
  Name := '';
  if (TargetIndex >= 0) and (TargetIndex <= High(fTargets)) then
    Name := fTargets[TargetIndex].Group + ' — ' + fTargets[TargetIndex].Caption;
  if Stage = csAnalyzing then
  begin
    { объём анализа заранее неизвестен: полоса показывает долю пройденных корзин }
    Passed := 0;
    for I := 0 to Min(TargetIndex, High(fIncluded)) do
      if fIncluded[I] then
        Inc(Passed);
    SetProgress(Passed, fCheckedCount);
    lblCleanTotal.Caption := Format(Tr('Анализ: %s… найдено %d'), [Name, Done]);
  end
  else
  begin
    SetProgress(Done, Total);
    lblCleanTotal.Caption := Format(Tr('Очистка: %s… удалено %d из %d'), [Name, Done, Total]);
  end;
end;

procedure TfrmMain.BeginProgress(const Text: string; Total: Integer);
begin
  lblStatus.Caption := Text;
  pbStatus.Position := 0;
  SetProgress(0, Total);
  { полоса занимает место между текстом состояния и кнопками }
  pbStatus.Left := lblStatus.Left + lblStatus.Width + 16;
  pbStatus.Width := btnUpdate.Left - pbStatus.Left - 16;
  pbStatus.Visible := True;
end;

procedure TfrmMain.SetProgress(Done, Total: Integer);
begin
  pbStatus.Max := Max(Max(Total, Done), 1);
  pbStatus.Position := Max(Done, 0);
end;

procedure TfrmMain.EndProgress;
begin
  pbStatus.Visible := False;
  lblStatus.Caption := fStatusText;
end;

procedure TfrmMain.ShowAnalyzeResults(LogResult: Boolean);
var
  I: Integer;
  R: TTargetResult;
  Item: TListItem;
  Files, Skipped: Integer;
  Bytes: Int64;
  Cancelled: Boolean;
begin
  SumResults(fResults, Files, Bytes);
  Skipped := 0;
  Cancelled := False;
  for I := 0 to High(fResults) do
  begin
    R := fResults[I];
    Inc(Skipped, R.Skipped);
    Cancelled := Cancelled or R.Cancelled;
    Item := TargetItem(R.TargetIndex);
    if Item = nil then
      Continue;
    Item.SubItems[1] := IntToStr(R.FileCount);
    Item.SubItems[2] := FormatSize(R.Bytes);
    if R.Skipped > 0 then
      Item.SubItems[3] := Format(Tr('Пропущено: %d'), [R.Skipped])
    else
      Item.SubItems[3] := '';
  end;
  { прерванный анализ применять нельзя }
  fAnalyzed := not Cancelled;
  fCleanView := srAnalyzed;
  if Cancelled then
    lblCleanTotal.Caption := Tr('Анализ прерван')
  else if Files = 0 then
    lblCleanTotal.Caption := Tr('Очищать нечего: в отмеченных корзинах ничего нет')
  else
    lblCleanTotal.Caption := Format(Tr('К очистке: %s (%s). Нажмите «Очистка»'),
      [FormatSize(Bytes), CountText(Files, 'файл', 'файла', 'файлов')]);
  { в журнал попадает только результат только что закончившегося анализа }
  if LogResult then
    Log(Format(Tr('Анализ: к удалению %s в %s, пропущено %d'),
      [FormatSize(Bytes), CountText(Files, 'файл', 'файла', 'файлов'), Skipped]));
end;

procedure TfrmMain.ShowCleanResults(LogResult: Boolean);
var
  I: Integer;
  R: TTargetResult;
  Item: TListItem;
  Text, FilesText: string;
  DelFiles, Failed, Skipped: Integer;
  DelBytes: Int64;
  Cancelled: Boolean;
begin
  DelFiles := 0;
  Failed := 0;
  Skipped := 0;
  DelBytes := 0;
  Cancelled := False;
  for I := 0 to High(fResults) do
  begin
    R := fResults[I];
    Inc(DelFiles, R.DeletedCount);
    Inc(DelBytes, R.DeletedBytes);
    Inc(Failed, R.FailedCount);
    Inc(Skipped, R.Skipped);
    Cancelled := Cancelled or R.Cancelled;
    Item := TargetItem(R.TargetIndex);
    if Item = nil then
      Continue;
    { в корзине лежат объекты, а не файлы }
    if fTargets[R.TargetIndex].Kind = tkRecycleBin then
      FilesText := CountText(R.DeletedCount, 'объект', 'объекта', 'объектов')
    else
      FilesText := CountText(R.DeletedCount, 'файл', 'файла', 'файлов');
    Text := Format(Tr('Удалено %s (%s)'), [FormatSize(R.DeletedBytes), FilesText]);
    if R.FailedCount > 0 then
      Text := Text + Format(Tr(', не удалено: %d'), [R.FailedCount]);
    if R.Cancelled then
      Text := Text + Tr(', прервано');
    Item.SubItems[1] := IntToStr(R.FileCount - R.DeletedCount);
    Item.SubItems[2] := FormatSize(R.Bytes - R.DeletedBytes);
    Item.SubItems[3] := Text;
  end;
  { результат анализа применён: чтобы очистить ещё раз, нужен новый анализ }
  fAnalyzed := False;
  fCleanView := srCleaned;
  if Cancelled then
    Text := Tr('Очистка прервана')
  else if DelFiles > 0 then
    Text := Tr('Очистка завершена')
  else
    Text := Tr('Нечего удалять');
  if DelFiles > 0 then
    Text := Text + Format(Tr(': освобождено %s (%s)'),
      [FormatSize(DelBytes), CountText(DelFiles, 'файл', 'файла', 'файлов')]);
  if Failed > 0 then
    Text := Text + Format(Tr(', не удалено: %d'), [Failed]);
  lblCleanTotal.Caption := Text;
  if LogResult then
    Log(Text + Format(Tr(' (пропущено при анализе: %d)'), [Skipped]));
end;

procedure TfrmMain.ClearResults;
var
  I: Integer;
begin
  fResults := nil;
  fAnalyzed := False;
  fCleanView := srNone;
  for I := 0 to lvTargets.Items.Count - 1 do
  begin
    lvTargets.Items[I].SubItems[1] := '';
    lvTargets.Items[I].SubItems[2] := '';
    lvTargets.Items[I].SubItems[3] := '';
  end;
  lblCleanTotal.Caption := fIdleHint;
end;

procedure TfrmMain.UpdateCleanButtons;
var
  I, Files: Integer;
  Bytes: Int64;
  Checked: Boolean;
begin
  if fBusy then
  begin
    btnAnalyze.Enabled := False;
    btnClean.Enabled := False;
    btnCancel.Enabled := True;
    { пока идёт работа, состав очистки не меняют и не меняют язык }
    lvTargets.Enabled := False;
    cbLanguage.Enabled := False;
    Exit;
  end;
  btnCancel.Enabled := False;
  lvTargets.Enabled := True;
  cbLanguage.Enabled := True;
  Checked := False;
  for I := 0 to lvTargets.Items.Count - 1 do
    Checked := Checked or lvTargets.Items[I].Checked;
  btnAnalyze.Enabled := Checked;
  SumResults(fResults, Files, Bytes);
  btnClean.Enabled := fAnalyzed and (Files > 0);
end;

procedure TfrmMain.CheckUpdate(Manual: Boolean);
begin
  if fUpdateWorker <> nil then
    Exit;
  fUpdateManual := Manual;
  Log(Tr('Проверка обновлений: ') + UpdateCheckUrl);
  BeginProgress(Tr('Проверка обновлений…'), 0);
  btnUpdate.Enabled := False;
  btnCheckUpdate.Enabled := False;
  fUpdateWorker := TThread.CreateAnonymousThread(RunCheckUpdate);
  fUpdateWorker.FreeOnTerminate := True;
  fUpdateWorker.OnTerminate := CheckUpdateDone;
  fUpdateWorker.Start;
end;

{ рабочий поток }
procedure TfrmMain.RunCheckUpdate;
begin
  fUpdateCancel := False;
  fUpdateOk := FetchUpdateInfo(UpdateCheckUrl, fUpdateCancel, fUpdateInfo, fUpdateError);
end;

procedure TfrmMain.CheckUpdateDone(Sender: TObject);
begin
  fUpdateWorker := nil;
  if fClosing then
    Exit;
  btnUpdate.Enabled := True;
  btnCheckUpdate.Enabled := True;
  { если очистка ещё идёт, полоса остаётся ей }
  if not fBusy then
    EndProgress;
  if not fUpdateOk then
  begin
    Log(Tr('Не удалось проверить обновления: ') + fUpdateError);
    if fUpdateManual then
      ShowAppMsg(Tr('Не удалось проверить обновления: ') + fUpdateError, mtError, [mbOK], 0);
    Exit;
  end;
  { дата запоминается после успешной проверки: пока проверки не удаются, они
    повторяются при каждом запуске }
  Sett.LastUpdateCheck := Now;
  SaveSettings;
  if CompareVersions(fUpdateInfo.Version, AppVersion) <= 0 then
  begin
    Log(Format(Tr('Обновлений нет: установлена %s, на сайте %s'), [AppVersion, fUpdateInfo.Version]));
    if fUpdateManual then
      ShowAppMsg(Format(Tr('У вас последняя версия — %s.'), [AppVersion]), mtInformation, [mbOK], 0);
    Exit;
  end;
  Log(Tr('Доступна версия ') + fUpdateInfo.Version);
  { пропущенную версию предлагаем снова только по кнопке }
  if not fUpdateManual and SameText(Sett.SkipVersion, fUpdateInfo.Version) then
  begin
    Log(Tr('Версия ') + fUpdateInfo.Version + Tr(' пропущена'));
    Exit;
  end;
  if fBusy then
  begin
    fUpdatePending := True;
    Exit;
  end;
  ShowUpdateDialog;
end;

procedure TfrmMain.ShowUpdateDialog;
begin
  fUpdateDialog := TfrmUpdate.Create(Self);
  try
    fUpdateDialog.Prepare(fUpdateInfo, AppVersion);
    fUpdateDialog.OnDownload := UpdateDownloadRequest;
    {$IFDEF DEBUG}
    { отладка: как будто нажали «Обновить» сразу }
    if AutoInstallUpdate then
      UpdateDownloadRequest(nil);
    {$ENDIF}
    fUpdateDialog.ShowModal;
    { uaInstall: архив скачан и проверен, осталось поставить его }
    if fUpdateDialog.Action = uaSkip then
    begin
      Sett.SkipVersion := fUpdateInfo.Version;
      SaveSettings;
      Log(Tr('Версия ') + fUpdateInfo.Version + Tr(' пропущена'));
    end
    else if fUpdateDialog.Action = uaInstall then
      InstallDownloadedUpdate;
  finally
    FreeAndNil(fUpdateDialog);
  end;
end;

{ в окне нажата «Обновить» }
procedure TfrmMain.UpdateDownloadRequest(Sender: TObject);
begin
  if fUpdateWorker <> nil then
    Exit;
  fUpdateCancel := False;
  fUpdateDest := ChangeFileExt(ParamStr(0), '.download');
  fUpdateDialog.SetDownloading(True);
  fUpdateWorker := TThread.CreateAnonymousThread(RunUpdateDownload);
  fUpdateWorker.FreeOnTerminate := True;
  fUpdateWorker.OnTerminate := UpdateDownloadDone;
  fUpdateWorker.Start;
end;

{ рабочий поток }
procedure TfrmMain.RunUpdateDownload;
begin
  Log(Format(Tr('Скачивание версии %s: %s'), [fUpdateInfo.Version, fUpdateInfo.Url]));
  fUpdateOk := DownloadFile(fUpdateInfo.Url, fUpdateDest, ReportUpdateProgress, fUpdateCancel, fUpdateError);
  if fUpdateOk then
  begin
    { архив сверяется с файлом версии до установки }
    fUpdateOk := CheckUpdateArchive(fUpdateDest, fUpdateInfo, fUpdateError);
    if not fUpdateOk then
      Log(Tr('Архив обновления забракован: ') + fUpdateError);
  end;
  if not fUpdateOk then
    DeleteFile(fUpdateDest);
end;

{ вызывается из рабочего потока: окно обновляет главный }
procedure TfrmMain.ReportUpdateProgress(Done, Total: Int64);
begin
  TThread.Queue(nil,
    procedure
    begin
      if fUpdateDialog <> nil then
        fUpdateDialog.DownloadProgress(Done, Total);
    end);
end;

procedure TfrmMain.UpdateDownloadDone(Sender: TObject);
begin
  fUpdateWorker := nil;
  if (fUpdateDialog = nil) or fClosing then
    Exit;
  if fUpdateOk then
    fUpdateDialog.DownloadDone
  else if fUpdateCancel then
    fUpdateDialog.DownloadFailed(Tr('Скачивание отменено.'))
  else
  begin
    Log(Tr('Не удалось скачать обновление: ') + fUpdateError);
    fUpdateDialog.DownloadFailed(Tr('Не удалось скачать обновление: ') + fUpdateError);
  end;
end;

procedure TfrmMain.InstallDownloadedUpdate;
var
  Error: string;
  Se: TShellExecuteInfoW;
begin
  Screen.Cursor := crHourGlass;
  try
    fUpdateOk := InstallUpdate(fUpdateDest, fUpdateInfo, Error);
  finally
    Screen.Cursor := crDefault;
  end;
  if not fUpdateOk then
  begin
    DeleteFile(fUpdateDest);
    Log(Tr('Не удалось установить обновление: ') + Error);
    ShowAppMsg(Tr('Не удалось установить обновление: ') + Error, mtError, [mbOK], 0);
    Exit;
  end;
  { новая программа уже лежит на месте этой: запускаем её, а она удалит старую
    и покажет сообщение об обновлении }
  FillChar(Se, SizeOf(Se), 0);
  Se.cbSize := SizeOf(Se);
  Se.lpFile := PChar(ParamStr(0));
  Se.lpParameters := '/updated';
  {$IFDEF DEBUG}
  if AutoInstallUpdate then
    Se.lpParameters := '/updated /exit';
  {$ENDIF}
  Se.lpDirectory := PChar(ProgramPath);
  Se.nShow := SW_SHOWNORMAL;
  if ShellExecuteExW(@Se) then
  begin
    Log(Format(Tr('Обновление установлено, запущена версия %s'), [fUpdateInfo.Version]));
    Close;
  end
  else
  begin
    { новая не запустилась: прежняя версия возвращается на место }
    RollbackUpdate(Error);
    if Error <> '' then
      Error := #13#10 + Error;
    Log(Tr('Новую версию запустить не удалось, возвращена прежняя.') + Error);
    ShowAppMsg(Tr('Новая версия установлена, но запустить её не удалось. Прежняя версия возвращена.') + Error,
      mtError, [mbOK], 0);
  end;
end;

{$IFDEF DEBUG}
procedure TfrmMain.SaveShots(const Folder: string);
var
  Bmp: TBitmap;

  { снимок окна: всё перерисовывается сразу, иначе на снимке бывают ещё не
    нарисованные части }
  procedure Snap(Form: TForm; const Name: string);
  begin
    Application.ProcessMessages;
    RedrawWindow(Form.Handle, nil, 0, RDW_INVALIDATE or RDW_ERASE or RDW_ALLCHILDREN or RDW_UPDATENOW);
    Application.ProcessMessages;
    { снимается само окно с экрана: ни WM_PRINT, ни PrintWindow список не отрисовывают }
    Bmp := Form.GetFormImage;
    try
      Bmp.SaveToFile(IncludeTrailingPathDelimiter(Folder) + Name + '.bmp');
    finally
      Bmp.Free;
    end;
  end;

var
  I: Integer;
  Info: TUpdateInfo;
  Error: string;
  Cancel: Boolean;
  Dlg: TfrmUpdate;
begin
  ForceDirectories(Folder);
  Show;
  { службы читаются в фоне — ждём, чтобы на снимке были данные }
  WaitForServices;
  { на английском ни одна надпись формы не должна остаться русской }
  if IsEnglish and (fLang.Untranslated <> '') then
    Log(Tr('Остался русский текст: ') + fLang.Untranslated);
  for I := 0 to pgcMain.PageCount - 1 do
  begin
    pgcMain.ActivePageIndex := I;
    Snap(Self, Format('%d_%s', [I + 1, pgcMain.Pages[I].Name]));
  end;

  { окно обновления: с настоящим файлом версии, а без сети — с примером }
  Cancel := False;
  if not FetchUpdateInfo(UpdateCheckUrl, Cancel, Info, Error) then
  begin
    Info := Default(TUpdateInfo);
    Info.Version := '0.9.9.9';
    Info.Sha256 := StringOfChar('0', 64);
    Info.Size := 1583024;
    Info.ReleaseDate := '2026-12-20';
    Info.Notes := Tr('Исправлены ошибки, добавлена сортировка списков.');
  end;
  Dlg := TfrmUpdate.Create(Self);
  try
    Dlg.Prepare(Info, AppVersion);
    Dlg.Show;
    Snap(Dlg, '8_update_dialog');
    { окно во время скачивания и после ошибки — без настоящей закачки }
    Dlg.SetDownloading(True);
    Dlg.DownloadProgress(734003, Info.Size);
    Snap(Dlg, '9_update_downloading');
    Dlg.DownloadFailed(Tr('Не удалось скачать обновление: сервер не отвечает (истекло время ожидания)'));
    Snap(Dlg, '10_update_failed');
  finally
    Dlg.Free;
  end;

  { язык переключается тем же обработчиком, что работает от списка в настройках;
    после возврата к русскому надписи должны стать прежними }
  pgcMain.ActivePage := tsSettings;
  cbLanguage.ItemIndex := Ord(lgEnglish);
  cbLanguageChange(nil);
  if fLang.Untranslated <> '' then
    Log(Tr('Остался русский текст: ') + fLang.Untranslated);
  if btnAnalyze.Caption <> Tr('Analyze') then
    Log(Tr('Переключение на английский не сработало: ') + btnAnalyze.Caption);
  Snap(Self, '11_lang_en');
  cbLanguage.ItemIndex := Ord(lgRussian);
  cbLanguageChange(nil);
  if btnAnalyze.Caption <> 'Анализ' then
    Log(Tr('Возврат к русскому не сработал: ') + btnAnalyze.Caption);
  Snap(Self, '12_lang_ru');
  { выбор в настройках не менялся: возвращаем его, чтобы журнал и снимки не сбили }
  fUpdating := True;
  try
    cbLanguage.ItemIndex := Ord(Sett.Language);
  finally
    fUpdating := False;
  end;
  SetLanguage(Sett.Language);
  if LangShots <> '' then
    SetLanguage(LanguageByCode(LangShots));
  ApplyLanguage;

  { проверка вкладки очистки: анализ через интерфейс, ничего не удаляется }
  pgcMain.ActivePage := tsClean;
  if btnAnalyze.Enabled then
  begin
    btnAnalyzeClick(nil);
    Snap(Self, '6_analyzing');
    while fBusy do
    begin
      Application.ProcessMessages;
      Sleep(5);
    end;
    Snap(Self, '7_analyzed');
  end;
end;

{ отладка: щёлкает заголовки всех колонок трёх списков и сверяет полученный
  порядок с рассчитанным здесь же напрямую. Возвращает число ошибок }
function TfrmMain.CheckSorting: Integer;

  { тексты ячеек колонки State.Column по номерам данных: Data строки — индекс в Keys }
  function CellKeys(ListView: TListView; const State: TSortState; out Count: Integer): TArray<string>;
  var
    I: Integer;
  begin
    { после фильтра строк меньше, чем данных: размер — по наибольшему Data }
    Count := 0;
    for I := 0 to ListView.Items.Count - 1 do
      Count := Max(Count, Integer(NativeInt(ListView.Items[I].Data)) + 1);
    SetLength(Result, Count);
    for I := 0 to ListView.Items.Count - 1 do
      Result[Integer(NativeInt(ListView.Items[I].Data))] :=
        CellText(ListView.Items[I], State.Column);
  end;

  { порядок Data строк, который должна дать сортировка State: от естественного
    порядка устойчивой перестановкой по текстам ячеек }
  function Expected(ListView: TListView; const State: TSortState): TArray<Integer>;
  var
    Keys: TArray<string>;
    I, J, Tmp, Count: Integer;
  begin
    Keys := CellKeys(ListView, State, Count);
    SetLength(Result, ListView.Items.Count);
    for I := 0 to High(Result) do
      Result[I] := I;
    if State.Column >= 0 then
      for I := High(Result) downto 1 do
        for J := 0 to I - 1 do
          if SortBefore(Keys[Result[J + 1]], Keys[Result[J]], Result[J + 1], Result[J], State) then
          begin
            Tmp := Result[J];
            Result[J] := Result[J + 1];
            Result[J + 1] := Tmp;
          end;
  end;

  { сверяет порядок строк с ожидаемым; расхождения — в журнал }
  function Mismatches(ListView: TListView; const State: TSortState; Col: Integer): Integer;
  var
    Want: TArray<Integer>;
    I: Integer;
  begin
    Result := 0;
    Want := Expected(ListView, State);
    for I := 0 to High(Want) do
      if Integer(NativeInt(ListView.Items[I].Data)) <> Want[I] then
      begin
        Inc(Result);
        if Result <= 3 then
          Log(Format(Tr('список %s, колонка %d, строка %d: стоит %d, должно быть %d ("%s" и "%s")'),
            [ListView.Name, Col, I, Integer(NativeInt(ListView.Items[I].Data)), Want[I],
            CellText(ListView.Items[I], Col), CellText(RowByData(ListView, Want[I]), Col)]));
      end;
  end;

  procedure CheckList(const Name: string; ListView: TListView; Click: TLVColumnClickEvent;
    Columns: Integer; var State: TSortState);
  var
    Col, Fails: Integer;
  begin
    Fails := 0;
    for Col := 0 to Columns - 1 do
    begin
      Click(ListView, ListView.Columns[Col]);
      { другая колонка — по возрастанию }
      if State.Descending then
        Inc(Fails);
      Inc(Fails, Mismatches(ListView, State, Col));
      Click(ListView, ListView.Columns[Col]);
      { та же колонка — по убыванию }
      if not State.Descending then
        Inc(Fails);
      Inc(Fails, Mismatches(ListView, State, Col));
    end;
    Log(Format(Tr('Сортировка: список %s, колонок %d, ошибок %d'), [Name, Columns, Fails]));
    Inc(Result, Fails);
  end;

begin
  Result := 0;
  Show;
  { службы читаются в фоне — ждём }
  WaitForServices;
  CheckList(Tr('Очистка'), lvTargets, lvTargetsColumnClick, lvTargets.Columns.Count, fTargetSort);
  CheckList(Tr('Автозагрузка'), lvStartup, lvStartupColumnClick, lvStartup.Columns.Count, fStartupSort);
  CheckList(Tr('Службы'), lvServices, lvServicesColumnClick, lvServices.Columns.Count, fServiceSort);
end;
{$ENDIF}

end.
