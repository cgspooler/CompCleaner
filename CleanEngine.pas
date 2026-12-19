unit CleanEngine;

// Ядро очистки. Анализ обходит корзины и составляет список файлов с размерами,
// очистка удаляет ровно то, что найдено анализом. Работает в рабочем потоке:
// ход выполнения сообщает через OnProgress, остановка — методом Cancel.

interface

uses
  System.SysUtils, System.Classes, System.Math, Winapi.Windows, Winapi.ShellAPI, Common, CleanTargets, Lang;

type
  { один файл из результата анализа }
  TCleanFile = record
    Path: string;      // полный путь с префиксом \\?\ — с ним нет ограничения на длину
    Size: Int64;
  end;

  { стадия работы }
  TCleanStage = (csAnalyzing, csCleaning);

  { ход выполнения; вызывается из рабочего потока не чаще нескольких раз в секунду.
    TargetIndex — номер корзины; при анализе Done — найдено в ней файлов,
    при очистке Done и Total — удалено и всего файлов }
  TCleanProgress = procedure(Stage: TCleanStage; TargetIndex, Done, Total: Integer) of object;

  { результат по одной корзине }
  TTargetResult = record
    TargetIndex: Integer;        // номер корзины в списке корзин
    Files: TArray<TCleanFile>;   // что удалять
    Dirs: TArray<string>;        // папки, которые удаляются, когда в них не останется файлов
    FileCount: Integer;          // найдено файлов (для корзины — объектов)
    Bytes: Int64;                // их размер
    Skipped: Integer;            // не учтено: свежие файлы, ссылки, нет доступа
    { заполняется при очистке }
    DeletedCount: Integer;
    DeletedBytes: Int64;
    FailedCount: Integer;        // не удалось удалить: занят, нет доступа
    ErrorText: string;           // первая ошибка — для журнала
    Cancelled: Boolean;          // работу по корзине прервали
  end;

  TCleanResults = TArray<TTargetResult>;

  TCleanEngine = class
  private
    fCancelled: Integer;
    fOnProgress: TCleanProgress;
    fLastTick: Cardinal;
    fDirCount: Integer;          // сколько папок записано в Dirs текущей корзины
    fOwnPrefix: string;          // папка самой программы: её не трогаем
    { диски с непустой корзиной и число объектов в ней }
    fBinDrives: TArray<string>;
    fBinCounts: TArray<Int64>;
    function IsCancelled: Boolean;
    function IsOwnPath(const Path: string): Boolean;
    procedure Report(Stage: TCleanStage; TargetIndex, Done, Total: Integer; Force: Boolean);
    procedure NoteError(const Text: string; ErrorCode: DWORD; var Res: TTargetResult);
    procedure AddFile(const Path: string; Size: Int64; var Res: TTargetResult);
    procedure AddDir(const Dir: string; var Res: TTargetResult);
    procedure ScanDir(const Dir: string; const FreshFrom: TFileTime; var Res: TTargetResult);
    procedure ScanPath(const Path: string; KeepRoot: Boolean; const FreshFrom: TFileTime;
      var Res: TTargetResult);
    procedure ScanRecycleBin(var Res: TTargetResult);
    procedure EmptyRecycleBin(var Res: TTargetResult);
  public
    constructor Create;
    { обходит отмеченные корзины: Included[I] — отмечена ли корзина I; SkipAgeHours — сколько часов
      пропускать свежие файлы в корзинах с такой защитой (0 = не пропускать) }
    function Analyze(const Targets: TCleanTargets; const Included: array of Boolean;
      SkipAgeHours: Integer): TCleanResults;
    { удаляет найденное анализом и заполняет счётчики в результатах }
    procedure Clean(const Targets: TCleanTargets; var Results: TCleanResults);
    { остановка: работа прекращается при ближайшей проверке }
    procedure Cancel;
    property OnProgress: TCleanProgress read fOnProgress write fOnProgress;
  end;

{ путь для файловых функций: префикс \\?\ снимает ограничение на длину пути }
function LongPath(const Path: string): string;
{ путь без служебного префикса — для показа и журнала }
function DisplayPath(const Path: string): string;
{ суммарные файлы и размер по результатам }
procedure SumResults(const Results: TCleanResults; var Files: Integer; var Bytes: Int64);

implementation

const
  { как часто интерфейсу сообщается ход работы }
  ProgressInterval = 120;                // мс
  FileTimeHour = Int64(3600) * 10000000; // время файла считается по 100 наносекунд
  FileChunk = 4096;                      // на столько сразу растёт список файлов

function LongPath(const Path: string): string;
begin
  Result := Path;
  if Copy(Result, 1, 4) = '\\?\' then
    Exit;
  if (Length(Result) > 2) and (Result[1] = '\') and (Result[2] = '\') then
    Result := '\\?\UNC\' + Copy(Result, 3, MaxInt)
  else
    Result := '\\?\' + Result;
end;

function DisplayPath(const Path: string): string;
begin
  Result := Path;
  if SameText(Copy(Result, 1, 8), '\\?\UNC\') then
    Result := '\\' + Copy(Result, 9, MaxInt)
  else if Copy(Result, 1, 4) = '\\?\' then
    Result := Copy(Result, 5, MaxInt);
end;

procedure SumResults(const Results: TCleanResults; var Files: Integer; var Bytes: Int64);
var
  I: Integer;
begin
  Files := 0;
  Bytes := 0;
  for I := 0 to High(Results) do
  begin
    Inc(Files, Results[I].FileCount);
    Inc(Bytes, Results[I].Bytes);
  end;
end;

{ граница «свежести»: файлы, изменённые в этот момент или позже, не трогаем;
  0 часов — сейчас, то есть без ограничения }
function FileTimeAgo(Hours: Integer): TFileTime;
var
  NowFT: TFileTime;
  Value: Int64;
begin
  GetSystemTimeAsFileTime(NowFT);
  Value := PInt64(@NowFT)^ - Int64(Max(Hours, 0)) * FileTimeHour;
  Move(Value, Result, SizeOf(Result));
end;

{ имя из результата поиска: массив символов заканчивается нулём }
function FindName(const FD: TWin32FindDataW): string;
begin
  Result := string(PChar(@FD.cFileName));
end;

function FileSizeOf(HighPart, LowPart: DWORD): Int64;
begin
  Result := (Int64(HighPart) shl 32) or LowPart;
end;

constructor TCleanEngine.Create;
begin
  inherited Create;
  fOwnPrefix := LongPath(ExcludeTrailingPathDelimiter(ProgramPath)) + '\';
end;

procedure TCleanEngine.Cancel;
begin
  fCancelled := 1;
end;

function TCleanEngine.IsCancelled: Boolean;
begin
  Result := fCancelled <> 0;
end;

function TCleanEngine.IsOwnPath(const Path: string): Boolean;
var
  P: string;
begin
  P := LongPath(Path);
  Result := SameText(Copy(P, 1, Length(fOwnPrefix)), fOwnPrefix);
end;

procedure TCleanEngine.Report(Stage: TCleanStage; TargetIndex, Done, Total: Integer; Force: Boolean);
var
  Tick: Cardinal;
begin
  if not Assigned(fOnProgress) then
    Exit;
  { событие нужно интерфейсу, а не каждому файлу }
  Tick := GetTickCount;
  if not Force and (Tick - fLastTick < ProgressInterval) then
    Exit;
  fLastTick := Tick;
  fOnProgress(Stage, TargetIndex, Done, Total);
end;

procedure TCleanEngine.NoteError(const Text: string; ErrorCode: DWORD; var Res: TTargetResult);
var
  Msg: string;
begin
  if ErrorCode <> 0 then
    Msg := Text + ': ' + SysErrorMessage(ErrorCode)
  else
    Msg := Text;
  if Res.ErrorText = '' then
  begin
    Res.ErrorText := Msg;
    Log(Msg);
  end;
end;

procedure TCleanEngine.AddFile(const Path: string; Size: Int64; var Res: TTargetResult);
begin
  { массив растёт кусками: расширять его на каждый файл слишком дорого }
  if Res.FileCount = Length(Res.Files) then
    SetLength(Res.Files, Res.FileCount + FileChunk);
  Res.Files[Res.FileCount].Path := LongPath(Path);
  Res.Files[Res.FileCount].Size := Size;
  Inc(Res.FileCount);
  Inc(Res.Bytes, Size);
end;

procedure TCleanEngine.AddDir(const Dir: string; var Res: TTargetResult);
begin
  if fDirCount = Length(Res.Dirs) then
    SetLength(Res.Dirs, fDirCount + 256);
  Res.Dirs[fDirCount] := Dir;
  Inc(fDirCount);
end;

procedure TCleanEngine.ScanDir(const Dir: string; const FreshFrom: TFileTime; var Res: TTargetResult);
var
  FD: TWin32FindDataW;
  Handle: THandle;
  Full: string;
  IsDir, IsLink: Boolean;
begin
  Handle := FindFirstFileW(PChar(LongPath(IncludeTrailingPathDelimiter(Dir) + '*')), FD);
  if Handle = INVALID_HANDLE_VALUE then
  begin
    { папка не открывается: для пользователя это пропуск, причина — в журнале }
    Inc(Res.Skipped);
    NoteError(Tr('Не удалось открыть папку ') + Dir, GetLastError, Res);
    Exit;
  end;
  try
    repeat
      if IsCancelled then
      begin
        Res.Cancelled := True;
        Exit;
      end;
      Report(csAnalyzing, Res.TargetIndex, Res.FileCount, 0, False);
      IsDir := (FD.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0;
      IsLink := (FD.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT) <> 0;
      if (FD.cFileName[0] = '.') and ((FD.cFileName[1] = #0) or
        ((FD.cFileName[1] = '.') and (FD.cFileName[2] = #0))) then
        Continue;
      Full := IncludeTrailingPathDelimiter(Dir) + FindName(FD);
      if IsLink then
        { ссылка на другой файл или папку: внутрь не идём и саму не удаляем }
        Inc(Res.Skipped)
      else if IsDir then
      begin
        ScanDir(Full, FreshFrom, Res);
        { папка записывается после обхода: при удалении младшие уходят раньше старших }
        AddDir(Full, Res);
      end
      else if CompareFileTime(FD.ftLastWriteTime, FreshFrom) >= 0 then
        Inc(Res.Skipped)      // свежий файл — его может использовать работающая программа
      else
        AddFile(Full, FileSizeOf(FD.nFileSizeHigh, FD.nFileSizeLow), Res);
    until not FindNextFileW(Handle, FD);
  finally
    { FindClose есть и в System.SysUtils — вызываем именно системный }
    Winapi.Windows.FindClose(Handle);
  end;
end;

procedure TCleanEngine.ScanPath(const Path: string; KeepRoot: Boolean; const FreshFrom: TFileTime;
  var Res: TTargetResult);
var
  FD: TWin32FindDataW;
  Data: TWin32FileAttributeData;
  Handle: THandle;
  Dir, Full: string;
  IsDir, IsLink: Boolean;
begin
  if (Pos('*', Path) > 0) or (Pos('?', Path) > 0) then
  begin
    { маска: подходят файлы и папки в её каталоге, и они удаляются сами }
    Dir := ExtractFileDir(Path);
    Handle := FindFirstFileW(PChar(LongPath(Path)), FD);
    if Handle = INVALID_HANDLE_VALUE then
      Exit;      // нет ни одного подходящего
    try
      repeat
        if IsCancelled then
        begin
          Res.Cancelled := True;
          Exit;
        end;
        Report(csAnalyzing, Res.TargetIndex, Res.FileCount, 0, False);
        IsDir := (FD.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0;
        IsLink := (FD.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT) <> 0;
        Full := IncludeTrailingPathDelimiter(Dir) + FindName(FD);
        if IsLink then
          Inc(Res.Skipped)
        else if IsDir then
        begin
          ScanDir(Full, FreshFrom, Res);
          AddDir(Full, Res);
        end
        else
          AddFile(Full, FileSizeOf(FD.nFileSizeHigh, FD.nFileSizeLow), Res);
      until not FindNextFileW(Handle, FD);
    finally
      Winapi.Windows.FindClose(Handle);
    end;
    Exit;
  end;

  if not GetFileAttributesExW(PChar(LongPath(Path)), GetFileExInfoStandard, @Data) then
    Exit;        // нет такого файла или папки — не ошибка
  IsDir := (Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0;
  IsLink := (Data.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT) <> 0;
  if IsLink then
    Inc(Res.Skipped)
  else if IsDir then
  begin
    ScanDir(Path, FreshFrom, Res);
    if not KeepRoot then
      AddDir(Path, Res);
  end
  else if CompareFileTime(Data.ftLastWriteTime, FreshFrom) >= 0 then
    Inc(Res.Skipped)
  else
    AddFile(Path, FileSizeOf(Data.nFileSizeHigh, Data.nFileSizeLow), Res);
end;

procedure TCleanEngine.ScanRecycleBin(var Res: TTargetResult);
var
  Disks: DWORD;
  I: Integer;
  Root: string;
  Info: TSHQueryRBInfo;
begin
  SetLength(fBinDrives, 0);
  SetLength(fBinCounts, 0);
  Disks := GetLogicalDrives;
  for I := 0 to 25 do
  begin
    if (Disks and (DWORD(1) shl I)) = 0 then
      Continue;
    Root := Chr(Ord('A') + I) + ':\';
    { корзины бывают на местных дисках; сетевые и съёмные не трогаем }
    if GetDriveTypeW(PChar(Root)) <> DRIVE_FIXED then
      Continue;
    FillChar(Info, SizeOf(Info), 0);
    Info.cbSize := SizeOf(Info);
    if SHQueryRecycleBinW(PChar(Root), @Info) < 0 then
      Continue;
    if Info.i64NumItems = 0 then
      Continue;
    Inc(Res.FileCount, Integer(Info.i64NumItems));
    Inc(Res.Bytes, Int64(Info.i64Size));
    SetLength(fBinDrives, Length(fBinDrives) + 1);
    fBinDrives[High(fBinDrives)] := Root;
    SetLength(fBinCounts, Length(fBinCounts));
    fBinCounts[High(fBinCounts)] := Int64(Info.i64NumItems);
  end;
end;

procedure TCleanEngine.EmptyRecycleBin(var Res: TTargetResult);
var
  Hr: HRESULT;
begin
  Res.DeletedCount := Res.FileCount;
  Res.DeletedBytes := Res.Bytes;
  if Res.FileCount = 0 then
    Exit;
  { функция оболочки вызывается в главном потоке: у рабочего потока нет своего цикла сообщений }
  Hr := S_OK;
  TThread.Synchronize(nil,
    procedure
    var
      I: Integer;
    begin
      for I := 0 to High(fBinDrives) do
        Hr := SHEmptyRecycleBinW(0, PChar(fBinDrives[I]), SHERB_NOCONFIRMATION or SHERB_NOPROGRESSUI or SHERB_NOSOUND);
    end);
  if Hr < 0 then
  begin
    Res.DeletedCount := 0;
    Res.DeletedBytes := 0;
    Res.FailedCount := Res.FileCount;
    Res.ErrorText := Format(Tr('Не удалось очистить корзину (0x%.8x)'), [Cardinal(Hr)]);
    Log(Res.ErrorText);
  end;
end;

function TCleanEngine.Analyze(const Targets: TCleanTargets; const Included: array of Boolean;
  SkipAgeHours: Integer): TCleanResults;
var
  I, P, Hours: Integer;
  FreshFrom: TFileTime;
  T: TCleanTarget;
begin
  SetLength(Result, 0);
  { флаг остановки не сбрасывается: Cancel мог прийти до начала работы }
  for I := 0 to High(Targets) do
  begin
    if (I > High(Included)) or not Included[I] then
      Continue;
    T := Targets[I];
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Default(TTargetResult);
    Result[High(Result)].TargetIndex := I;
    fDirCount := 0;
    Report(csAnalyzing, I, 0, 0, True);

    { свежее границы — не трогаем; настройка из окна действует только для корзин,
      у которых такая защита есть }
    Hours := 0;
    if T.SkipAgeHours > 0 then
      Hours := SkipAgeHours;
    FreshFrom := FileTimeAgo(Hours);

    case T.Kind of
      tkRecycleBin:
        ScanRecycleBin(Result[High(Result)]);
      tkFolder:
        for P := 0 to High(T.Paths) do
          ScanPath(T.Paths[P], True, FreshFrom, Result[High(Result)]);
      tkFiles:
        for P := 0 to High(T.Paths) do
          ScanPath(T.Paths[P], False, FreshFrom, Result[High(Result)]);
    end;
    SetLength(Result[High(Result)].Files, Result[High(Result)].FileCount);
    SetLength(Result[High(Result)].Dirs, fDirCount);
    Report(csAnalyzing, I, Result[High(Result)].FileCount, 0, True);
    if IsCancelled then
      Break;
  end;
end;

procedure TCleanEngine.Clean(const Targets: TCleanTargets; var Results: TCleanResults);
var
  I, J, Done, Total: Integer;
  Path: string;
begin
  Total := 0;
  for I := 0 to High(Results) do
    Inc(Total, Length(Results[I].Files));
  Done := 0;
  for I := 0 to High(Results) do
  begin
    Results[I].DeletedCount := 0;
    Results[I].DeletedBytes := 0;
    Results[I].FailedCount := 0;
    Results[I].ErrorText := '';
    Results[I].Cancelled := False;
    if (Results[I].TargetIndex <= High(Targets)) and (Targets[Results[I].TargetIndex].Kind = tkRecycleBin) then
    begin
      Report(csCleaning, Results[I].TargetIndex, Done, Total, True);
      EmptyRecycleBin(Results[I]);
      Continue;
    end;
    Report(csCleaning, Results[I].TargetIndex, Done, Total, True);
    for J := 0 to High(Results[I].Files) do
    begin
      if IsCancelled then
      begin
        Results[I].Cancelled := True;
        Break;
      end;
      Path := Results[I].Files[J].Path;
      { после анализа в корзине могла появиться папка самой программы — её не трогаем }
      if IsOwnPath(Path) then
        Continue;
      { файл мог стать «только чтение» или скрытым: атрибуты снимаем }
      SetFileAttributesW(PChar(Path), FILE_ATTRIBUTE_NORMAL);
      if DeleteFileW(PChar(Path)) then
      begin
        Inc(Results[I].DeletedCount);
        Inc(Results[I].DeletedBytes, Results[I].Files[J].Size);
      end
      else
      begin
        Inc(Results[I].FailedCount);
        NoteError(Tr('Не удалось удалить ') + DisplayPath(Path), GetLastError, Results[I]);
      end;
      Inc(Done);
      Report(csCleaning, Results[I].TargetIndex, Done, Total, False);
    end;
    if Results[I].Cancelled then
      Break;
    { папки — с самых глубоких: список записан при обходе, младшие раньше старших.
      Непустая папка не удалится, и это нормально }
    for J := High(Results[I].Dirs) downto 0 do
      if not IsOwnPath(Results[I].Dirs[J]) then
        RemoveDirectoryW(PChar(LongPath(Results[I].Dirs[J])));
    Report(csCleaning, Results[I].TargetIndex, Done, Total, True);
  end;
end;

end.
