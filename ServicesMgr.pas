unit ServicesMgr;

// Службы Windows: перечисление, сведения, тип запуска и остановка.

interface

uses
  System.SysUtils, System.Win.Registry, Winapi.Windows, Winapi.WinSvc, Common, Lang;

type
  TServiceStartType = (stSystem, stAuto, stAutoDelayed, stManual, stDisabled, stUnknown);
  TServiceState = (ssStopped, ssStarting, ssStopping, ssRunning, ssPausing, ssPaused, ssResuming);

  TServiceInfo = record
    Name: string;            // короткое имя службы
    DisplayName: string;     // отображаемое имя
    Description: string;     // описание
    Company: string;         // издатель по сведениям о версии файла ('' — неизвестен)
    ExePath: string;         // exe службы, а для служб внутри svchost — DLL службы
    StartType: TServiceStartType;
    State: TServiceState;
  end;

  TServiceArray = array of TServiceInfo;

{ службы этого компьютера; службы пользователя Windows 11 (шаблоны) не включаются }
function ReadServices: TServiceArray;
{ издатель службы — Microsoft; при неизвестном издателе False (службу лучше показать) }
function IsMicrosoftService(const Svc: TServiceInfo): Boolean;
{ служба запускается автоматически — флажок в списке; «Вручную» и «Отключена» — без флажка }
function ServiceAutoStart(const Svc: TServiceInfo): Boolean;
{ службы, от которых зависят сеть, звук, печать, обновления: их отключение требует предупреждения }
function IsCriticalService(const Name: string): Boolean;
{ меняет тип запуска службы, как это делает services.msc; ошибка — исключение }
procedure ChangeServiceStart(const Name: string; StartType: TServiceStartType);
{ останавливает работающую службу и ждёт до TimeoutMs; OnWait вызывается каждые 100 мс
  с числом прошедших миллисекунд, чтобы окно отвечало и показывало прогресс.
  Результат — текст ошибки, '' если служба остановлена }
function StopService(const Name: string; TimeoutMs: DWORD; OnWait: TProc<Cardinal>): string;
function StartTypeName(StartType: TServiceStartType): string;
function ServiceStateName(State: TServiceState): string;

implementation

{$POINTERMATH ON}

const
  { путь в реестре — с начальной косой чертой: иначе TRegistry отсчитывает его
    от уже открытого раздела, а не от корня }
  ServicesKey = '\SYSTEM\CurrentControlSet\Services';
  { биты типа службы в реестре: служба пользователя Windows и её экземпляр }
  UserService = $0040;
  UserServiceInstance = $0080;
  { общие процессы-хозяева: издатель таких служб определяется по DLL службы }
  SharedHosts: array[0..1] of string = ('svchost.exe', 'dllhost.exe');

procedure Add(var List: TServiceArray; const Svc: TServiceInfo);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := Svc;
end;

function ServiceStateFromDWORD(Value: DWORD): TServiceState;
begin
  case Value of
    SERVICE_START_PENDING: Result := ssStarting;
    SERVICE_STOP_PENDING: Result := ssStopping;
    SERVICE_RUNNING: Result := ssRunning;
    SERVICE_CONTINUE_PENDING: Result := ssResuming;
    SERVICE_PAUSE_PENDING: Result := ssPausing;
    SERVICE_PAUSED: Result := ssPaused;
  else
    Result := ssStopped;
  end;
end;

{ сведения из реестра: имя, описание, тип запуска, путь и издатель }
procedure ReadDetails(Reg: TRegistry; var Svc: TServiceInfo; out IsUserService: Boolean);
var
  Path: string;
  I: Integer;
  Shared: Boolean;

  function ReadStr(const Name: string): string;
  begin
    Result := '';
    if Reg.ValueExists(Name) and (Reg.GetDataType(Name) in [rdString, rdExpandString]) then
      Result := Reg.ReadString(Name);
  end;

  function ReadInt(const Name: string; Default: Integer): Integer;
  begin
    Result := Default;
    if Reg.ValueExists(Name) and (Reg.GetDataType(Name) = rdInteger) then
      Result := Reg.ReadInteger(Name);
  end;

begin
  IsUserService := False;
  Svc.StartType := stUnknown;
  Svc.ExePath := '';
  Svc.Company := '';
  if not Reg.OpenKeyReadOnly(ServicesKey + '\' + Svc.Name) then
    Exit;
  { в именах и описаниях служб встречаются переменные среды: %ProgramFiles%, %SystemRoot% }
  Svc.DisplayName := ExpandEnv(ReadStr('DisplayName'));
  if Svc.DisplayName = '' then
    Svc.DisplayName := Svc.Name;
  Svc.Description := ExpandEnv(ReadStr('Description'));
  case ReadInt('Start', -1) of
    0, 1: Svc.StartType := stSystem;
    2:
      if ReadInt('DelayedAutoStart', 0) = 1 then
        Svc.StartType := stAutoDelayed
      else
        Svc.StartType := stAuto;
    3: Svc.StartType := stManual;
    4: Svc.StartType := stDisabled;
  end;
  IsUserService := (ReadInt('Type', 0) and (UserService or UserServiceInstance)) <> 0;
  Path := ExtractExePath(ReadStr('ImagePath'));
  Shared := False;
  for I := Low(SharedHosts) to High(SharedHosts) do
    if SameText(ExtractFileName(Path), SharedHosts[I]) then
      Shared := True;
  if Shared and Reg.OpenKeyReadOnly(ServicesKey + '\' + Svc.Name + '\Parameters') then
  begin
    Path := NormalizeFullPath(ReadStr('ServiceDll'));
    Reg.CloseKey;
  end;
  Svc.ExePath := Path;
  if (Path <> '') and FileExists(Path) then
    Svc.Company := GetVersionString(Path, 'CompanyName');
end;

procedure SortByName(var List: TServiceArray);
var
  I, J: Integer;
  Svc: TServiceInfo;
begin
  for I := 1 to High(List) do
  begin
    Svc := List[I];
    J := I - 1;
    while (J >= 0) and (CompareText(List[J].DisplayName, Svc.DisplayName) > 0) do
    begin
      List[J + 1] := List[J];
      Dec(J);
    end;
    List[J + 1] := Svc;
  end;
end;

function ReadServices: TServiceArray;
var
  Mgr: SC_HANDLE;
  Reg: TRegistry;
  Buf: PByte;
  BufSize, Need, Returned, Resume: DWORD;
  Item: LPENUM_SERVICE_STATUS_PROCESSW;
  I, Count: Integer;
  Svc: TServiceInfo;
  IsUser: Boolean;
  Ok: BOOL;
begin
  SetLength(Result, 0);
  Buf := nil;
  BufSize := 0;
  Need := 0;
  Returned := 0;
  Resume := 0;
  Mgr := OpenSCManagerW(nil, nil, SC_MANAGER_CONNECT or SC_MANAGER_ENUMERATE_SERVICE);
  if Mgr = 0 then
    RaiseLastOsError;
  try
    repeat
      { первый вызов — с пустым буфером: он возвращает ERROR_MORE_DATA и нужный размер.
        Большой запас не даём: на новых сборках Windows из-за него функция падает с ошибкой 1783 }
      Ok := EnumServicesStatusExW(Mgr, SC_ENUM_PROCESS_INFO, SERVICE_WIN32, SERVICE_STATE_ALL,
        Buf, BufSize, @Need, @Returned, @Resume, nil);
      if (not Ok) and (GetLastError <> ERROR_MORE_DATA) then
        RaiseLastOsError;
      Item := LPENUM_SERVICE_STATUS_PROCESSW(Buf);
      for I := 0 to Integer(Returned) - 1 do
      begin
        Svc := Default(TServiceInfo);
        Svc.Name := Item.lpServiceName;
        Svc.DisplayName := Item.lpDisplayName;
        Svc.State := ServiceStateFromDWORD(Item.ServiceStatus.dwCurrentState);
        Add(Result, Svc);
        Inc(Item);
      end;
      if Ok then
        Break;
      { буфера не хватило: Need — размер для оставшихся служб }
      FreeMem(Buf);
      Buf := nil;
      Inc(BufSize, Need + 4096);
      GetMem(Buf, BufSize);
    until False;
  finally
    CloseServiceHandle(Mgr);
    if Buf <> nil then
      FreeMem(Buf);
  end;

  Reg := TRegistry.Create(KEY_READ);
  try
    Reg.RootKey := HKEY_LOCAL_MACHINE;
    Count := 0;
    for I := 0 to High(Result) do
    begin
      Svc := Result[I];
      ReadDetails(Reg, Svc, IsUser);
      if not IsUser then
      begin
        Result[Count] := Svc;
        Inc(Count);
      end;
    end;
    SetLength(Result, Count);
    SortByName(Result);
  finally
    Reg.Free;
  end;
end;

function IsMicrosoftService(const Svc: TServiceInfo): Boolean;
begin
  Result := Pos('microsoft', LowerCase(Svc.Company)) > 0;
end;

function StartTypeName(StartType: TServiceStartType): string;
begin
  case StartType of
    stSystem: Result := Tr('Система');
    stAuto: Result := Tr('Авто');
    stAutoDelayed: Result := Tr('Авто (отложенный)');
    stManual: Result := Tr('Вручную');
    stDisabled: Result := Tr('Отключена');
  else
    Result := Tr('Неизвестен');
  end;
end;

{ число, которое система использует для типа запуска в ChangeServiceConfig }
function StartValue(StartType: TServiceStartType): DWORD;
begin
  case StartType of
    stSystem: Result := SERVICE_SYSTEM_START;
    stAuto, stAutoDelayed: Result := SERVICE_AUTO_START;
    stManual: Result := SERVICE_DEMAND_START;
    stDisabled: Result := SERVICE_DISABLED;
  else
    Result := SERVICE_NO_CHANGE;
  end;
end;

function ServiceAutoStart(const Svc: TServiceInfo): Boolean;
begin
  Result := Svc.StartType in [stSystem, stAuto, stAutoDelayed];
end;

function IsCriticalService(const Name: string): Boolean;
const
  { от этих служб зависят сеть, звук, печать, обновления и запись событий }
  Critical: array [0..17] of string = (
    'Dhcp', 'Dnscache', 'NlaSvc', 'Audiosrv', 'AudioEndpointBuilder', 'Spooler', 'wuauserv', 'BITS', 'Winmgmt',
    'EventLog', 'Schedule', 'Themes', 'LanmanServer', 'LanmanWorkstation', 'CryptSvc', 'ProfSvc', 'W32Time',
    'DispBrokerDesktopSvc');
var
  I: Integer;
begin
  for I := Low(Critical) to High(Critical) do
    if SameText(Critical[I], Name) then
      Exit(True);
  Result := False;
end;

procedure ChangeServiceStart(const Name: string; StartType: TServiceStartType);
var
  Mgr, Svc: SC_HANDLE;
  Delayed: BOOL;
begin
  if StartType = stUnknown then
    raise Exception.Create(Tr('Неизвестный тип запуска службы ') + Name);
  Mgr := OpenSCManagerW(nil, nil, SC_MANAGER_CONNECT);
  if Mgr = 0 then
    RaiseLastOsError;
  try
    Svc := OpenServiceW(Mgr, PChar(Name), SERVICE_CHANGE_CONFIG);
    if Svc = 0 then
      RaiseLastOsError;
    try
      if not ChangeServiceConfigW(Svc, SERVICE_NO_CHANGE, StartValue(StartType), SERVICE_NO_CHANGE,
        nil, nil, nil, nil, nil, nil, nil) then
        RaiseLastOsError;
      { отложенный запуск имеет смысл только для автоматических служб }
      if StartType in [stAuto, stAutoDelayed] then
      begin
        Delayed := StartType = stAutoDelayed;
        ChangeServiceConfig2W(Svc, SERVICE_CONFIG_DELAYED_AUTO_START_INFO, @Delayed);
      end;
    finally
      CloseServiceHandle(Svc);
    end;
  finally
    CloseServiceHandle(Mgr);
  end;
end;

function StopService(const Name: string; TimeoutMs: DWORD; OnWait: TProc<Cardinal>): string;
var
  Mgr, Svc: SC_HANDLE;
  Status: TServiceStatus;
  Ticks: Cardinal;
begin
  Result := '';
  Mgr := OpenSCManagerW(nil, nil, SC_MANAGER_CONNECT);
  if Mgr = 0 then
    Exit(SysErrorMessage(GetLastError));
  try
    Svc := OpenServiceW(Mgr, PChar(Name), SERVICE_STOP or SERVICE_QUERY_STATUS);
    if Svc = 0 then
      Exit(SysErrorMessage(GetLastError));
    try
      FillChar(Status, SizeOf(Status), 0);
      if not QueryServiceStatus(Svc, Status) then
        Exit(SysErrorMessage(GetLastError));
      if Status.dwCurrentState = SERVICE_STOPPED then
        Exit;
      if not ControlService(Svc, SERVICE_CONTROL_STOP, Status) then
        Exit(SysErrorMessage(GetLastError));
      { служба останавливается не сразу: ждём, каждые 100 мс сообщая об этом }
      Ticks := GetTickCount;
      repeat
        Sleep(100);
        if Assigned(OnWait) then
          OnWait(GetTickCount - Ticks);
        FillChar(Status, SizeOf(Status), 0);
        if not QueryServiceStatus(Svc, Status) then
          Break;
      until (Status.dwCurrentState = SERVICE_STOPPED) or (GetTickCount - Ticks >= TimeoutMs);
      if Status.dwCurrentState <> SERVICE_STOPPED then
        Result := Tr('Служба не остановилась за отведённое время');
    finally
      CloseServiceHandle(Svc);
    end;
  finally
    CloseServiceHandle(Mgr);
  end;
end;

function ServiceStateName(State: TServiceState): string;
begin
  case State of
    ssStarting: Result := Tr('Запускается');
    ssStopping: Result := Tr('Останавливается');
    ssRunning: Result := Tr('Работает');
    ssPausing: Result := Tr('Приостанавливается');
    ssPaused: Result := Tr('Приостановлена');
    ssResuming: Result := Tr('Возобновляется');
  else
    Result := Tr('Остановлена');
  end;
end;

end.
