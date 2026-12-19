unit CleanTargets;

// Описания «корзин» очистки: Windows и браузеры. Здесь только данные и поиск
// корзин на этом компьютере; подсчёт размера и удаление — в CleanEngine (этап 1).

interface

uses
  System.SysUtils, System.Classes, System.IOUtils, Winapi.Windows, Winapi.ShlObj, Winapi.ActiveX,
  Winapi.KnownFolders, Common, Lang;

type
  { способ очистки }
  TTargetKind = (
    tkFolder,       // очистить содержимое папок, сами папки не трогать
    tkFiles,        // удалить файлы; в имени допускаются маски * и ?
    tkRecycleBin);  // корзина всех дисков

  { корзина = одна строка списка на вкладке «Очистка» }
  TCleanTarget = record
    Id: string;              // неизменный ключ для файла настроек
    Group: string;           // 'Windows', 'Google Chrome'
    Caption: string;         // 'Кэш', 'История'
    Kind: TTargetKind;
    Paths: TArray<string>;
    EnabledByDefault: Boolean;
    SkipAgeHours: Integer;   // 0 = удалять файлы любого возраста
  end;

  TCleanTargets = array of TCleanTarget;

  { браузер на движке Chromium }
  TChromiumBrowser = record
    Name: string;     // название в списке
    Key: string;      // ключ для идентификаторов корзин
    DataDir: string;  // каталог с профилями
    ExeName: string;  // имя процесса браузера
  end;

const
  ChromiumBrowsers: array[0..6] of TChromiumBrowser = (
    (Name: 'Google Chrome';  Key: 'chrome';   DataDir: '%LOCALAPPDATA%\Google\Chrome\User Data';                ExeName: 'chrome.exe'),
    (Name: 'Microsoft Edge'; Key: 'edge';     DataDir: '%LOCALAPPDATA%\Microsoft\Edge\User Data';               ExeName: 'msedge.exe'),
    (Name: 'Яндекс Браузер'; Key: 'yandex';   DataDir: '%LOCALAPPDATA%\Yandex\YandexBrowser\User Data';         ExeName: 'browser.exe'),
    (Name: 'Brave';          Key: 'brave';    DataDir: '%LOCALAPPDATA%\BraveSoftware\Brave-Browser\User Data'; ExeName: 'brave.exe'),
    (Name: 'Opera';          Key: 'opera';    DataDir: '%LOCALAPPDATA%\Opera Software\Opera Stable';            ExeName: 'opera.exe'),
    (Name: 'Vivaldi';        Key: 'vivaldi';  DataDir: '%LOCALAPPDATA%\Vivaldi\User Data';                      ExeName: 'vivaldi.exe'),
    (Name: 'Chromium';       Key: 'chromium'; DataDir: '%LOCALAPPDATA%\Chromium\User Data';                     ExeName: 'chrome.exe')
  );

{ корзины, найденные на этом компьютере; у неустановленных браузеров корзин нет }
function EnumTargets: TCleanTargets;

implementation

procedure Add(var List: TCleanTargets; const Target: TCleanTarget);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := Target;
end;

function MakeTarget(const Id, Group, Caption: string; Kind: TTargetKind; const Paths: TArray<string>;
  EnabledByDefault: Boolean; SkipAgeHours: Integer): TCleanTarget;
begin
  Result := Default(TCleanTarget);
  Result.Id := Id;
  Result.Group := Group;
  Result.Caption := Caption;
  Result.Kind := Kind;
  Result.Paths := Paths;
  Result.EnabledByDefault := EnabledByDefault;
  Result.SkipAgeHours := SkipAgeHours;
end;

{ существует ли файл, папка или хотя бы один файл по маске }
function PathExists(const Path: string): Boolean;
var
  SR: TSearchRec;
begin
  if (Pos('*', Path) > 0) or (Pos('?', Path) > 0) then
  begin
    Result := FindFirst(Path, faAnyFile, SR) = 0;
    if Result then
      { FindClose есть и в Winapi.Windows (для поиска файлов WinAPI) — вызываем именно системный }
      System.SysUtils.FindClose(SR);
  end
  else
    Result := FileExists(Path) or DirectoryExists(Path);
end;

{ корзина попадает в список, только если на диске есть хоть один из её путей }
procedure AddExisting(var List: TCleanTargets; const Target: TCleanTarget);
var
  I: Integer;
begin
  for I := 0 to High(Target.Paths) do
    if PathExists(Target.Paths[I]) then
    begin
      Add(List, Target);
      Exit;
    end;
end;

procedure AddWindowsTargets(var List: TCleanTargets);
var
  Local, WinDir, ProgramData: string;
begin
  Local := GetKnownFolder(FOLDERID_LocalAppData);
  WinDir := GetKnownFolder(FOLDERID_Windows);
  ProgramData := GetKnownFolder(FOLDERID_ProgramData);
  Add(List, MakeTarget('win.temp.user', 'Windows', Tr('Temp пользователя'), tkFolder, [Local + '\Temp'], True, 24));
  Add(List, MakeTarget('win.temp.system', 'Windows', Tr('Temp системы'), tkFolder, [WinDir + '\Temp'], True, 24));
  Add(List, MakeTarget('win.recycle', 'Windows', Tr('Корзина'), tkRecycleBin, [], False, 0));
  AddExisting(List, MakeTarget('win.thumbnails', 'Windows', Tr('Кэш эскизов и значков'), tkFiles,
    [Local + '\Microsoft\Windows\Explorer\thumbcache_*.db',
     Local + '\Microsoft\Windows\Explorer\iconcache_*.db'], False, 0));
  AddExisting(List, MakeTarget('win.dumps', 'Windows', Tr('Дампы памяти'), tkFiles,
    [WinDir + '\MEMORY.DMP', WinDir + '\Minidump\*', Local + '\CrashDumps\*'], False, 0));
  AddExisting(List, MakeTarget('win.wer', 'Windows', Tr('Отчёты об ошибках'), tkFolder,
    [ProgramData + '\Microsoft\Windows\WER', Local + '\Microsoft\Windows\WER'], False, 0));
end;

{ признак папки профиля: в ней есть настройки, история или кэш
  (у Opera, например, файла Preferences в профиле нет) }
function IsProfileDir(const Dir: string): Boolean;
begin
  Result := FileExists(TPath.Combine(Dir, 'Preferences')) or FileExists(TPath.Combine(Dir, 'History')) or
    DirectoryExists(TPath.Combine(Dir, 'Cache'));
end;

{ профили браузера: сам каталог, если профиль один, иначе его подпапки Default и Profile N }
function FindChromiumProfiles(const DataDir: string): TArray<string>;
var
  Dirs: TArray<string>;
  I: Integer;
  Name: string;
begin
  SetLength(Result, 0);
  if not DirectoryExists(DataDir) then
    Exit;
  if IsProfileDir(DataDir) then
  begin
    SetLength(Result, 1);
    Result[0] := DataDir;
    Exit;
  end;
  Dirs := TDirectory.GetDirectories(DataDir);
  for I := 0 to High(Dirs) do
  begin
    Name := TPath.GetFileName(Dirs[I]);
    if ((Name = 'Default') or (Copy(Name, 1, 8) = 'Profile ')) and IsProfileDir(Dirs[I]) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Dirs[I];
    end;
  end;
end;

procedure AddChromiumTargets(var List: TCleanTargets; const Browser: TChromiumBrowser);
var
  Profiles: TArray<string>;
  I: Integer;
  P, Group, Id, ProfileName: string;
begin
  Profiles := FindChromiumProfiles(ExpandEnv(Browser.DataDir));
  for I := 0 to High(Profiles) do
  begin
    P := IncludeTrailingPathDelimiter(Profiles[I]);
    ProfileName := 'default';
    Group := Tr(Browser.Name);
    if Length(Profiles) > 1 then
    begin
      ProfileName := TPath.GetFileName(Profiles[I]);
      Group := Format('%s (%s)', [Tr(Browser.Name), ProfileName]);
    end;
    Id := Browser.Key + '.' + ProfileName + '.';
    AddExisting(List, MakeTarget(Id + 'cache', Group, Tr('Кэш'), tkFolder,
      [P + 'Cache\Cache_Data', P + 'Code Cache', P + 'GPUCache', P + 'DawnCache', P + 'DawnGraphiteCache',
       P + 'DawnWebGPUCache', P + 'ShaderCache', P + 'GrShaderCache', P + 'Service Worker\CacheStorage',
       P + 'Service Worker\ScriptCache', P + 'System Cache'], True, 0));
    AddExisting(List, MakeTarget(Id + 'history', Group, Tr('История'), tkFiles,
      [P + 'History', P + 'History-journal', P + 'Visited Links', P + 'Top Sites', P + 'Top Sites-journal',
       P + 'Favicons', P + 'Favicons-journal', P + 'Media History', P + 'Media History-journal',
       P + 'Network Action Predictor'], True, 0));
    AddExisting(List, MakeTarget(Id + 'cookies', Group, Tr('Куки'), tkFiles,
      [P + 'Network\Cookies', P + 'Network\Cookies-journal'], False, 0));
    AddExisting(List, MakeTarget(Id + 'sessions', Group, Tr('Сессии'), tkFolder,
      [P + 'Sessions', P + 'Session Storage'], False, 0));
  end;
end;

procedure AddFirefoxTargets(var List: TCleanTargets);
var
  Root, P, ProfileName: string;
  Profiles: TArray<string>;
  I: Integer;
begin
  Root := ExpandEnv('%LOCALAPPDATA%\Mozilla\Firefox\Profiles');
  if not DirectoryExists(Root) then
    Exit;
  Profiles := TDirectory.GetDirectories(Root);
  for I := 0 to High(Profiles) do
  begin
    P := IncludeTrailingPathDelimiter(Profiles[I]);
    ProfileName := TPath.GetFileName(Profiles[I]);
    { история Firefox хранится в одном файле с закладками, поэтому чистится только кэш }
    AddExisting(List, MakeTarget('firefox.' + ProfileName + '.cache', Format('Mozilla Firefox (%s)', [ProfileName]),
      Tr('Кэш'), tkFolder, [P + 'cache2\entries', P + 'startupCache', P + 'shader-cache'], True, 0));
  end;
end;

function EnumTargets: TCleanTargets;
var
  I: Integer;
begin
  SetLength(Result, 0);
  AddWindowsTargets(Result);
  for I := Low(ChromiumBrowsers) to High(ChromiumBrowsers) do
    AddChromiumTargets(Result, ChromiumBrowsers[I]);
  AddFirefoxTargets(Result);
end;

end.
