program CompCleaner;

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Common in 'Common.pas',
  Lang in 'Lang.pas',
  Settings in 'Settings.pas',
  CleanTargets in 'CleanTargets.pas',
  CleanEngine in 'CleanEngine.pas',
  BrowserMgr in 'BrowserMgr.pas',
  StartupMgr in 'StartupMgr.pas',
  ServicesMgr in 'ServicesMgr.pas',
  Updater in 'Updater.pas',
  UpdateForm in 'UpdateForm.pas' {frmUpdate},
  Main in 'Main.pas' {frmMain};

{$R *.res}

{$IFDEF DEBUG}
{ отладочный режим «/analyze файл»: обходит отмеченные корзины, пишет отчёт и ничего не удаляет }
procedure AnalyzeMode(const ReportFile: string);
var
  Targets: TCleanTargets;
  Included: TArray<Boolean>;
  Results: TCleanResults;
  Engine: TCleanEngine;
  I, Files, Skipped: Integer;
  Bytes: Int64;
  Report: TStringList;
begin
  Targets := EnumTargets;
  SetLength(Included, Length(Targets));
  for I := 0 to High(Targets) do
    Included[I] := TargetEnabled(Targets[I].Id, Targets[I].EnabledByDefault);
  Engine := TCleanEngine.Create;
  try
    Results := Engine.Analyze(Targets, Included, Sett.SkipAgeHours);
  finally
    Engine.Free;
  end;
  Report := TStringList.Create;
  try
    Report.Add(Format(Tr('%s %s: анализ корзин, ничего не удаляется'), [AppName, AppVersion]));
    Files := 0;
    Bytes := 0;
    Skipped := 0;
    for I := 0 to High(Results) do
    begin
      Report.Add(Format('%s'#9'%s'#9'%d'#9'%d'#9'%d', [Targets[Results[I].TargetIndex].Group,
        Targets[Results[I].TargetIndex].Caption, Results[I].FileCount, Results[I].Bytes, Results[I].Skipped]));
      Inc(Files, Results[I].FileCount);
      Inc(Bytes, Results[I].Bytes);
      Inc(Skipped, Results[I].Skipped);
    end;
    Report.Add(Format(Tr('Итого'#9#9'%d'#9'%d'#9'%d'), [Files, Bytes, Skipped]));
    Report.SaveToFile(ReportFile, TEncoding.UTF8);
  finally
    Report.Free;
  end;
  Log(Format(Tr('Анализ без окна: корзин %d, файлов %d, байт %d'), [Length(Results), Files, Bytes]));
end;

{ отладочный режим «/selfupdate [адрес]»: вся цепочка обновления без окна —
  прочитать файл версии, скачать архив, сверить, заменить программу и запустить
  новую; она запускается с ключами «/updated /exit» и, убрав старую, выходит }
procedure SelfUpdateMode;
var
  Url, Dest, Error: string;
  Info: TUpdateInfo;
  Cancel: Boolean;
  Se: TShellExecuteInfoW;
begin
  if ParamCount >= 2 then
    Url := ParamStr(2)
  else
    Url := UpdateCheckUrl;
  Cancel := False;
  if not FetchUpdateInfo(Url, Cancel, Info, Error) then
  begin
    Log(Tr('Файл версии не прочитан: ') + Error);
    Exit;
  end;
  Log(Format(Tr('На сайте версия %s, установлена %s'), [Info.Version, AppVersion]));
  if CompareVersions(Info.Version, AppVersion) <= 0 then
  begin
    Log(Tr('Обновлений нет'));
    Exit;
  end;
  Dest := ChangeFileExt(ParamStr(0), '.download');
  if not DownloadFile(Info.Url, Dest, nil, Cancel, Error) then
  begin
    Log(Tr('Архив не скачан: ') + Error);
    Exit;
  end;
  Log(Tr('Архив скачан: ') + FormatSize(FileSizeOf(Dest)));
  if not CheckUpdateArchive(Dest, Info, Error) then
  begin
    Log(Tr('Архив забракован: ') + Error);
    Exit;
  end;
  if not InstallUpdate(Dest, Info, Error) then
  begin
    Log(Tr('Обновление не установлено: ') + Error);
    Exit;
  end;
  FillChar(Se, SizeOf(Se), 0);
  Se.cbSize := SizeOf(Se);
  Se.lpFile := PChar(ParamStr(0));
  Se.lpParameters := '/updated /exit';
  Se.lpDirectory := PChar(ProgramPath);
  Se.nShow := SW_SHOWNORMAL;
  if ShellExecuteExW(@Se) then
    Log(Tr('Новая версия запущена'))
  else
    Log(Tr('Новую версию запустить не удалось: код ') + IntToStr(GetLastError));
end;
{$ENDIF}

var
  Mutex: THandle;
  Shots, Updated: Boolean;
  {$IFDEF DEBUG}
  SortCheck: Boolean;      // режим /sortcheck
  LangOverride: string;   // язык для режима /shots: /shots папка ru|en
  {$ENDIF}
  Ticks: Cardinal;

begin
  { второй экземпляр не запускаем. Исключение — запуск после обновления: новая
    версия стартует, не дожидаясь выхода прежней, и ждёт, пока та освободит имя }
  Updated := (ParamCount >= 1) and SameText(ParamStr(1), '/updated');
  Ticks := GetTickCount;
  repeat
    Mutex := CreateMutexW(nil, True, 'CompCleanerSingleInstance');
    if Mutex = 0 then
      Break;
    if GetLastError <> ERROR_ALREADY_EXISTS then
      Break;
    CloseHandle(Mutex);
    Mutex := 0;
    if not Updated or (GetTickCount - Ticks >= 15000) then
      Break;
    Sleep(250);
  until False;
  if Mutex = 0 then
  begin
    MessageBoxW(0, PChar(Tr('CompCleaner уже запущен')), PChar(AppName), MB_ICONINFORMATION);
    Exit;
  end;

  { отладочный режим: CompCleaner.exe /shots папка — снять все вкладки и выйти }
  Shots := (ParamCount >= 2) and SameText(ParamStr(1), '/shots');
  {$IFDEF DEBUG}
  { режимы /sortcheck (проверка сортировки списков) и /shots папка ru|en
    (снимки на заданном языке) }
  SortCheck := (ParamCount >= 1) and SameText(ParamStr(1), '/sortcheck');
  if Shots and (ParamCount >= 3) then
    LangOverride := ParamStr(3);
  SilentMode := Shots or SortCheck;
  {$ELSE}
  SilentMode := Shots;
  {$ENDIF}

  InitCommon;
  IniFileName := ProgramPath + ChangeFileExt(ExtractFileName(ParamStr(0)), '.ini');
  LoadSettings;
  { язык интерфейса выбирается до создания окон }
  SetLanguage(Sett.Language);
  {$IFDEF DEBUG}
  if LangOverride <> '' then
  begin
    SetLanguage(LanguageByCode(LangOverride));
    LangShots := LangOverride;
  end;
  {$ENDIF}
  { после обновления новая версия убирает за собой старую и скачанный архив;
    остатки прежних попыток убираются и при обычном запуске }
  CleanupAfterUpdate;
  AppUpdated := Updated;

  {$IFDEF DEBUG}
  { отладочный режим: CompCleaner.exe /analyze файл — отчёт по корзинам без окна }
  if (ParamCount >= 2) and SameText(ParamStr(1), '/analyze') then
  begin
    SilentMode := True;
    try
      AnalyzeMode(ParamStr(2));
    except
      on E: Exception do
        Log(Tr('Ошибка анализа: ') + E.ClassName + ' — ' + E.Message);
    end;
    Exit;
  end;
  { отладочный режим: CompCleaner.exe /selfupdate [адрес] — обновить программу без окна }
  if (ParamCount >= 1) and SameText(ParamStr(1), '/selfupdate') then
  begin
    SilentMode := True;
    try
      SelfUpdateMode;
    except
      on E: Exception do
        Log(Tr('Ошибка самостоятельного обновления: ') + E.ClassName + ' — ' + E.Message);
    end;
    Exit;
  end;
  { отладочный режим «/autoupdate»: обычный запуск, но окно обновления само
    отвечает «Обновить» — проверка всего пути через интерфейс }
  if (ParamCount >= 1) and SameText(ParamStr(1), '/autoupdate') then
    AutoInstallUpdate := True;
  { отладочный режим: CompCleaner.exe /sortcheck — проверить сортировку списков }
  if SortCheck then
  begin
    SilentMode := True;
    Application.Initialize;
    Application.MainFormOnTaskbar := True;
    Application.CreateForm(TfrmMain, frmMain);
    try
      Log(Format(Tr('Проверка сортировки: ошибок %d'), [frmMain.CheckSorting]));
    except
      on E: Exception do
        Log(Tr('Ошибка проверки сортировки: ') + E.Message);
    end;
    Exit;
  end;
  { отладочный запуск после обновления: новая версия выходит, ничего не показывая }
  if Updated and (ParamCount >= 2) and SameText(ParamStr(2), '/exit') then
  begin
    Log(Tr('Запуск после обновления в режиме /exit: выход'));
    Exit;
  end;
  {$ENDIF}

  try
    Application.Initialize;
    Application.MainFormOnTaskbar := True;
    { оформление стандартное, средствами Windows; VCL-стили не используются }
    Application.CreateForm(TfrmMain, frmMain);
  except
    { ошибка запуска должна остаться в журнале }
    on E: Exception do
    begin
      Log(Tr('Ошибка при запуске: ') + E.ClassName + ' — ' + E.Message);
      if Shots then
        Exit;
      raise;
    end;
  end;
  {$IFDEF DEBUG}
  if Shots then
  begin
    try
      frmMain.SaveShots(ParamStr(2));
    except
      on E: Exception do
        Log(Tr('Ошибка снятия вкладок: ') + E.ClassName + ' — ' + E.Message);
    end;
    Exit;
  end;
  {$ENDIF}

  Application.Run;
end.
