unit StartupMgr;

// Автозагрузка Windows: чтение записей из разделов Run и папок «Автозагрузка»
// и их включение/отключение. Состояние хранится в ключе StartupApproved —
// именно его использует Диспетчер задач; сама запись автозагрузки не удаляется.

interface

uses
  System.SysUtils, System.Classes, System.Win.Registry, Winapi.Windows, Winapi.ShlObj,
  Winapi.ActiveX, System.Win.ComObj, Winapi.KnownFolders, Common, Lang;

type
  TStartupLocation = (slRunUser, slRunMachine, slRunMachine32, slStartupFolder, slCommonStartupFolder);

  TStartupEntry = record
    Name: string;          // имя параметра реестра или имя файла в папке «Автозагрузка»
    Command: string;       // команда запуска ('' если запись пуста)
    ExePath: string;       // программа, на которую указывает запись
    Company: string;       // издатель по сведениям о версии файла ('' если неизвестен)
    Location: TStartupLocation;
    Enabled: Boolean;      // False, если запись отключена
    FileMissing: Boolean;  // программа, на которую указывает запись, не найдена
  end;

  TStartupEntries = array of TStartupEntry;

function ReadStartup: TStartupEntries;
{ включает или отключает запись автозагрузки так же, как Диспетчер задач;
  запись остаётся на месте, действие обратимо. Ошибка записи — исключение }
procedure SetStartupEnabled(const Entry: TStartupEntry; Enabled: Boolean);
{ текст состояния записи для колонки «Состояние» }
function StartupEnabledName(const Entry: TStartupEntry): string;
function StartupLocationName(Location: TStartupLocation): string;

implementation

const
  { пути в реестре — с начальной косой чертой: иначе TRegistry отсчитывает их
    от уже открытого раздела, а не от корня }
  RunKey = '\Software\Microsoft\Windows\CurrentVersion\Run';
  RunKey32 = '\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run';
  ApprovedKey = '\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved';

procedure Add(var List: TStartupEntries; const Entry: TStartupEntry);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := Entry;
end;

{ состояние записи по ключу StartupApproved; самой записи нет — значит включено }
function IsApproved(Reg: TRegistry; const Name: string): Boolean;
var
  Info: TRegDataInfo;
  Data: TBytes;
begin
  Result := True;
  if (Reg.CurrentKey = 0) or not Reg.ValueExists(Name) then
    Exit;
  if not Reg.GetDataInfo(Name, Info) or (Info.RegData <> rdBinary) or (Info.DataSize < 1) then
    Exit;
  { ReadBinaryData требует буфер не меньше самого значения, поэтому читаем целиком }
  SetLength(Data, Info.DataSize);
  if Reg.ReadBinaryData(Name, Data[0], Info.DataSize) >= 1 then
    Result := (Data[0] and 1) = 0;   // первый байт 02 — включено, 03 — отключено
end;

{ подраздел StartupApproved, где хранится состояние записи }
function ApprovedSubKey(Location: TStartupLocation): string;
begin
  case Location of
    slRunMachine32: Result := 'Run32';
    slStartupFolder, slCommonStartupFolder: Result := 'StartupFolder';
  else
    Result := 'Run';
  end;
end;

procedure ReadRunKey(Root: HKEY; const Key, ApprovedSubKey: string; Location: TStartupLocation;
  var List: TStartupEntries);
var
  Reg, Approved: TRegistry;
  Names: TStringList;
  I: Integer;
  E: TStartupEntry;
begin
  Reg := TRegistry.Create(KEY_READ);
  Names := TStringList.Create;
  try
    Reg.RootKey := Root;
    if not Reg.OpenKeyReadOnly(Key) then
      Exit;
    Reg.GetValueNames(Names);
    Approved := TRegistry.Create(KEY_READ);
    try
      Approved.RootKey := HKEY_CURRENT_USER;
      { если подраздела ещё нет, ни одной записи не отключали }
      Approved.OpenKeyReadOnly(ApprovedKey + '\' + ApprovedSubKey);
      for I := 0 to Names.Count - 1 do
      begin
        E := Default(TStartupEntry);
        E.Name := Names[I];
        if Reg.GetDataType(E.Name) in [rdString, rdExpandString] then
          E.Command := Reg.ReadString(E.Name);
        E.ExePath := ExtractExePath(E.Command);
        E.Location := Location;
        E.Enabled := IsApproved(Approved, E.Name);
        E.FileMissing := (E.ExePath = '') or not FileExists(E.ExePath);
        if not E.FileMissing then
          E.Company := GetVersionString(E.ExePath, 'CompanyName');
        Add(List, E);
      end;
    finally
      Approved.Free;
    end;
  finally
    Names.Free;
    Reg.Free;
  end;
end;

{ цель и аргументы ярлыка }
procedure ReadLink(const LinkFile: string; out Target, Arguments: string);
var
  Link: IShellLinkW;
  S: string;
  FD: TWin32FindDataW;
begin
  Target := '';
  Arguments := '';
  Link := CreateComObject(CLSID_ShellLink) as IShellLinkW;
  if Succeeded((Link as IPersistFile).Load(PChar(LinkFile), STGM_READ)) then
  begin
    SetLength(S, MAX_PATH);
    if Succeeded(Link.GetPath(PChar(S), MAX_PATH, FD, 0)) then
      Target := PChar(S);
    SetLength(S, 1024);
    if Succeeded(Link.GetArguments(PChar(S), 1024)) then
      Arguments := PChar(S);
  end;
end;

procedure ReadStartupFolder(const Folder: string; Location: TStartupLocation; var List: TStartupEntries);
var
  SR: TSearchRec;
  E: TStartupEntry;
  Target, Arguments: string;
  Approved: TRegistry;
begin
  if (Folder = '') or not DirectoryExists(Folder) then
    Exit;
  Approved := TRegistry.Create(KEY_READ);
  try
    Approved.RootKey := HKEY_CURRENT_USER;
    Approved.OpenKeyReadOnly(ApprovedKey + '\StartupFolder');
    if FindFirst(Folder + '\*', faAnyFile, SR) <> 0 then
      Exit;
    try
      repeat
        if ((SR.Attr and faDirectory) = 0) and not SameText(SR.Name, 'desktop.ini') then
        begin
          E := Default(TStartupEntry);
          E.Name := SR.Name;
          E.ExePath := Folder + '\' + SR.Name;
          E.Command := E.ExePath;
          if SameText(ExtractFileExt(SR.Name), '.lnk') then
          begin
            ReadLink(E.ExePath, Target, Arguments);
            if Target <> '' then
            begin
              E.ExePath := NormalizeFullPath(Target);
              E.Command := Target;
              if Arguments <> '' then
                E.Command := E.Command + ' ' + Arguments;
            end;
          end;
          E.Location := Location;
          { в StartupApproved папка автозагрузки записана по имени файла }
          E.Enabled := IsApproved(Approved, E.Name);
          E.FileMissing := not FileExists(E.ExePath);
          if not E.FileMissing then
            E.Company := GetVersionString(E.ExePath, 'CompanyName');
          Add(List, E);
        end;
      until FindNext(SR) <> 0;
    finally
      System.SysUtils.FindClose(SR);
    end;
  finally
    Approved.Free;
  end;
end;

procedure SortByName(var List: TStartupEntries);
var
  I, J: Integer;
  E: TStartupEntry;
begin
  for I := 1 to High(List) do
  begin
    E := List[I];
    J := I - 1;
    while (J >= 0) and (CompareText(List[J].Name, E.Name) > 0) do
    begin
      List[J + 1] := List[J];
      Dec(J);
    end;
    List[J + 1] := E;
  end;
end;

function ReadStartup: TStartupEntries;
var
  ComInit: HRESULT;
begin
  SetLength(Result, 0);
  ComInit := CoInitializeEx(nil, COINIT_APARTMENTTHREADED or COINIT_DISABLE_OLE1DDE);
  try
    ReadRunKey(HKEY_CURRENT_USER, RunKey, 'Run', slRunUser, Result);
    ReadRunKey(HKEY_LOCAL_MACHINE, RunKey, 'Run', slRunMachine, Result);
    ReadRunKey(HKEY_LOCAL_MACHINE, RunKey32, 'Run32', slRunMachine32, Result);
    ReadStartupFolder(GetKnownFolder(FOLDERID_Startup), slStartupFolder, Result);
    ReadStartupFolder(GetKnownFolder(FOLDERID_CommonStartup), slCommonStartupFolder, Result);
  finally
    if Succeeded(ComInit) then
      CoUninitialize;
  end;
  SortByName(Result);
end;

procedure SetStartupEnabled(const Entry: TStartupEntry; Enabled: Boolean);
var
  Reg: TRegistry;
  Data: array [0..11] of Byte;
  Stamp: TFileTime;
begin
  { включено — 02 и одиннадцать нулей; отключено — 03 и время отключения }
  FillChar(Data, SizeOf(Data), 0);
  if Enabled then
    Data[0] := 2
  else
  begin
    Data[0] := 3;
    GetSystemTimeAsFileTime(Stamp);
    Move(Stamp, Data[4], SizeOf(Stamp));
  end;
  Reg := TRegistry.Create;
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    if not Reg.OpenKey(ApprovedKey + '\' + ApprovedSubKey(Entry.Location), True) then
      raise ERegistryException.Create(Tr('Не удалось открыть раздел StartupApproved'));
    Reg.WriteBinaryData(Entry.Name, Data, SizeOf(Data));
  finally
    Reg.Free;
  end;
end;

function StartupEnabledName(const Entry: TStartupEntry): string;
begin
  if not Entry.Enabled then
    Result := Tr('Отключено')
  else if Entry.FileMissing then
    Result := Tr('Включено (файл не найден)')
  else
    Result := Tr('Включено');
end;

function StartupLocationName(Location: TStartupLocation): string;
begin
  case Location of
    slRunUser: Result := Tr('Реестр, текущий пользователь');
    slRunMachine: Result := Tr('Реестр, все пользователи');
    slRunMachine32: Result := Tr('Реестр, все пользователи (32-разрядные)');
    slStartupFolder: Result := Tr('Папка «Автозагрузка»');
  else
    Result := Tr('Общая папка «Автозагрузка»');
  end;
end;

end.
