unit Settings;

// Настройки программы: CompCleaner.ini рядом с exe.
// Состояние корзин очистки (включена/выключена) хранится в разделе [Targets].

interface

uses
  System.SysUtils, System.IniFiles, Common, Lang;

const
  { постоянный адрес файла версии на сайте программы: используется, когда в
    настройках адрес не указан }
  DefaultUpdateUrl = 'https://swift-meadow.cfd/update/version.json';

type
  TSettings = record
    { очистка }
    ConfirmClean: Boolean;      // спрашивать подтверждение перед очисткой
    SkipAgeHours: Integer;      // в Temp пропускать файлы младше N часов (0 = удалять все)
    CloseBrowsers: Boolean;     // предлагать закрыть запущенный браузер
    { обновление }
    AutoUpdate: Boolean;        // проверять обновления раз в неделю
    UpdateUrl: string;          // адрес файла версии на сайте; '' — постоянный адрес сайта программы
    LastUpdateCheck: TDateTime; // дата последней успешной проверки
    SkipVersion: string;        // версию, которую решили пропустить, больше не предлагаем
    { окно }
    WindowLeft: Integer;
    WindowTop: Integer;
    WindowWidth: Integer;
    WindowHeight: Integer;
    ActiveTab: Integer;
    { интерфейс }
    Language: TLanguage;       // язык интерфейса; lgAuto — как в Windows
  end;

var
  IniFileName: string;
  Sett: TSettings;

procedure SetDefaultSettings;
procedure LoadSettings;
procedure SaveSettings;
{ язык в файле настроек записан словами auto, ru, en }
function LanguageCode(Lang: TLanguage): string;
function LanguageByCode(const Code: string): TLanguage;
{ адрес, по которому ищется файл версии: из настроек или, если там пусто, постоянный }
function UpdateCheckUrl: string;
{ состояние корзины очистки: из файла настроек, а если там её ещё нет — по умолчанию }
function TargetEnabled(const Id: string; DefaultEnabled: Boolean): Boolean;
procedure SetTargetEnabled(const Id: string; Enabled: Boolean);
{ исходный тип запуска службы, который программа изменила; -1 — программа её не меняла }
function SavedServiceStart(const Name: string): Integer;
{ запомнить исходный тип; -1 — запись удалить (исходный тип восстановлен) }
procedure SaveServiceStart(const Name: string; StartType: Integer);

implementation

procedure SetDefaultSettings;
begin
  Sett.ConfirmClean := True;
  Sett.SkipAgeHours := 24;
  Sett.CloseBrowsers := True;
  Sett.AutoUpdate := True;
  Sett.UpdateUrl := '';
  Sett.LastUpdateCheck := 0;
  Sett.SkipVersion := '';
  Sett.WindowLeft := -1;
  Sett.WindowTop := -1;
  Sett.WindowWidth := 0;
  Sett.WindowHeight := 0;
  Sett.ActiveTab := 0;
  Sett.Language := lgAuto;
end;

procedure LoadSettings;
var
  Ini: TIniFile;
begin
  SetDefaultSettings;
  if not FileExists(IniFileName) then
    Exit;
  Ini := TIniFile.Create(IniFileName);
  try
    Sett.ConfirmClean := Ini.ReadBool('Clean', 'ConfirmClean', Sett.ConfirmClean);
    Sett.SkipAgeHours := Ini.ReadInteger('Clean', 'SkipAgeHours', Sett.SkipAgeHours);
    Sett.CloseBrowsers := Ini.ReadBool('Clean', 'CloseBrowsers', Sett.CloseBrowsers);
    Sett.AutoUpdate := Ini.ReadBool('Update', 'AutoUpdate', Sett.AutoUpdate);
    Sett.UpdateUrl := Ini.ReadString('Update', 'Url', Sett.UpdateUrl);
    Sett.LastUpdateCheck := Ini.ReadDateTime('Update', 'LastCheck', Sett.LastUpdateCheck);
    Sett.SkipVersion := Ini.ReadString('Update', 'SkipVersion', Sett.SkipVersion);
    Sett.WindowLeft := Ini.ReadInteger('Window', 'Left', Sett.WindowLeft);
    Sett.WindowTop := Ini.ReadInteger('Window', 'Top', Sett.WindowTop);
    Sett.WindowWidth := Ini.ReadInteger('Window', 'Width', Sett.WindowWidth);
    Sett.WindowHeight := Ini.ReadInteger('Window', 'Height', Sett.WindowHeight);
    Sett.ActiveTab := Ini.ReadInteger('Window', 'ActiveTab', Sett.ActiveTab);
    Sett.Language := LanguageByCode(Ini.ReadString('Interface', 'Language',
      LanguageCode(Sett.Language)));
  finally
    Ini.Free;
  end;
end;

procedure SaveSettings;
var
  Ini: TIniFile;
begin
  Ini := TIniFile.Create(IniFileName);
  try
    Ini.WriteBool('Clean', 'ConfirmClean', Sett.ConfirmClean);
    Ini.WriteInteger('Clean', 'SkipAgeHours', Sett.SkipAgeHours);
    Ini.WriteBool('Clean', 'CloseBrowsers', Sett.CloseBrowsers);
    Ini.WriteBool('Update', 'AutoUpdate', Sett.AutoUpdate);
    Ini.WriteString('Update', 'Url', Sett.UpdateUrl);
    Ini.WriteDateTime('Update', 'LastCheck', Sett.LastUpdateCheck);
    Ini.WriteString('Update', 'SkipVersion', Sett.SkipVersion);
    Ini.WriteInteger('Window', 'Left', Sett.WindowLeft);
    Ini.WriteInteger('Window', 'Top', Sett.WindowTop);
    Ini.WriteInteger('Window', 'Width', Sett.WindowWidth);
    Ini.WriteInteger('Window', 'Height', Sett.WindowHeight);
    Ini.WriteInteger('Window', 'ActiveTab', Sett.ActiveTab);
    Ini.WriteString('Interface', 'Language', LanguageCode(Sett.Language));
    { разделы [Targets] и [ServiceStart] не трогаем: в них состояние корзин
      и исходные типы запуска служб }
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
end;

function UpdateCheckUrl: string;
begin
  Result := Trim(Sett.UpdateUrl);
  { пустой адрес — постоянный адрес сайта программы; неверный значит то же самое,
    иначе обновления перестанут искаться совсем }
  if not IsHttpsUrl(Result) then
    Result := DefaultUpdateUrl;
end;

function LanguageCode(Lang: TLanguage): string;
begin
  case Lang of
    lgRussian: Result := 'ru';
    lgEnglish: Result := 'en';
  else
    Result := 'auto';
  end;
end;

function LanguageByCode(const Code: string): TLanguage;
begin
  if SameText(Code, 'ru') then
    Result := lgRussian
  else if SameText(Code, 'en') then
    Result := lgEnglish
  else
    Result := lgAuto;
end;

function TargetEnabled(const Id: string; DefaultEnabled: Boolean): Boolean;
var
  Ini: TIniFile;
begin
  Result := DefaultEnabled;
  if not FileExists(IniFileName) then
    Exit;
  Ini := TIniFile.Create(IniFileName);
  try
    if Ini.ValueExists('Targets', Id) then
      Result := Ini.ReadBool('Targets', Id, Result);
  finally
    Ini.Free;
  end;
end;

function SavedServiceStart(const Name: string): Integer;
var
  Ini: TIniFile;
begin
  Result := -1;
  if not FileExists(IniFileName) then
    Exit;
  Ini := TIniFile.Create(IniFileName);
  try
    if Ini.ValueExists('ServiceStart', Name) then
      Result := Ini.ReadInteger('ServiceStart', Name, -1);
  finally
    Ini.Free;
  end;
end;

procedure SaveServiceStart(const Name: string; StartType: Integer);
var
  Ini: TIniFile;
begin
  Ini := TIniFile.Create(IniFileName);
  try
    if StartType < 0 then
      Ini.DeleteKey('ServiceStart', Name)
    else
      Ini.WriteInteger('ServiceStart', Name, StartType);
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
end;

procedure SetTargetEnabled(const Id: string; Enabled: Boolean);
var
  Ini: TIniFile;
begin
  Ini := TIniFile.Create(IniFileName);
  try
    Ini.WriteBool('Targets', Id, Enabled);
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
end;

end.
