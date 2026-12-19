unit BrowserMgr;

// Запущенные браузеры: по каким процессам видно, что браузер открыт, и как
// попросить его закрыться перед очисткой кэша и истории.

interface

uses
  System.SysUtils, Winapi.Windows, Winapi.Messages, Winapi.TlHelp32, CleanTargets, Lang;

type
  { браузер, которому принадлежат корзины }
  TBrowser = record
    Name: string;      // 'Google Chrome' — для сообщений
    ExeName: string;   // 'chrome.exe' — имя процесса
    IdPrefix: string;  // с этого начинаются идентификаторы его корзин
  end;

const
  { Firefox в таблице Chromium-браузеров отсутствует, но для нас устроен так же }
  FirefoxBrowser: TBrowser = (Name: 'Mozilla Firefox'; ExeName: 'firefox.exe'; IdPrefix: 'firefox.');

{ браузер корзины; ExeName пуст, если корзина браузеру не принадлежит }
function BrowserOfTarget(const Target: TCleanTarget): TBrowser;
{ запущен ли процесс с таким именем файла }
function IsProcessRunning(const ExeName: string): Boolean;
{ просит браузер закрыть свои окна; завершения процесса не ждёт }
procedure RequestCloseBrowser(const ExeName: string);

implementation

var
  { процессы, окнам которых отправлена команда закрытия }
  ClosePids: TArray<DWORD>;

function BrowserOfTarget(const Target: TCleanTarget): TBrowser;
var
  I: Integer;
  Prefix: string;
begin
  Result := Default(TBrowser);
  if SameText(Copy(Target.Id, 1, Length(FirefoxBrowser.IdPrefix)), FirefoxBrowser.IdPrefix) then
    Exit(FirefoxBrowser);
  for I := Low(ChromiumBrowsers) to High(ChromiumBrowsers) do
  begin
    Prefix := ChromiumBrowsers[I].Key + '.';
    if SameText(Copy(Target.Id, 1, Length(Prefix)), Prefix) then
    begin
      { название браузера показывается пользователю и переводится }
      Result.Name := Tr(ChromiumBrowsers[I].Name);
      Result.ExeName := ChromiumBrowsers[I].ExeName;
      Exit;
    end;
  end;
end;

{ идентификаторы процессов с таким именем файла }
function ProcessIds(const ExeName: string): TArray<DWORD>;
var
  Snapshot: THandle;
  Entry: TProcessEntry32W;
begin
  SetLength(Result, 0);
  Snapshot := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snapshot = INVALID_HANDLE_VALUE then
    Exit;
  try
    FillChar(Entry, SizeOf(Entry), 0);
    Entry.dwSize := SizeOf(Entry);
    if Process32FirstW(Snapshot, Entry) then
      repeat
        if SameText(string(PChar(@Entry.szExeFile)), ExeName) then
        begin
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := Entry.th32ProcessID;
        end;
      until not Process32NextW(Snapshot, Entry);
  finally
    CloseHandle(Snapshot);
  end;
end;

function IsProcessRunning(const ExeName: string): Boolean;
begin
  Result := Length(ProcessIds(ExeName)) > 0;
end;

{ видимые окна процессов из ClosePids просят закрыться }
function CloseWindowsProc(Wnd: HWND; LParam: LPARAM): BOOL; stdcall;
var
  Pid: DWORD;
  I: Integer;
begin
  Result := True;
  Pid := 0;
  GetWindowThreadProcessId(Wnd, @Pid);
  for I := 0 to High(ClosePids) do
    if ClosePids[I] = Pid then
    begin
      if IsWindowVisible(Wnd) then
        PostMessageW(Wnd, WM_CLOSE, 0, 0);
      Break;
    end;
end;

procedure RequestCloseBrowser(const ExeName: string);
begin
  ClosePids := ProcessIds(ExeName);
  if Length(ClosePids) = 0 then
    Exit;
  { как если бы пользователь выбрал «Закрыть»: браузер сам сохранит всё, что нужно }
  EnumWindows(@CloseWindowsProc, 0);
end;

end.
