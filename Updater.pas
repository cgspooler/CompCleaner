unit Updater;

// Автообновление. На сайте лежат файл версии (version.json) и архив с программой
// (CompCleaner-<версия>.zip). Программа читает файл версии, сравнивает его со
// своей версией, скачивает архив, сверяет размер и контрольную сумму и ставит
// новую программу на место работающей. Работающий файл нельзя перезаписать,
// поэтому он переименовывается в CompCleaner.old; новую программу запускает
// старая, а удаляет старую уже новая (ключ /updated).

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Zip, System.Hash, Winapi.Windows, Winapi.WinInet, Common, Lang;

type
  { содержимое файла версии на сайте }
  TUpdateInfo = record
    Version: string;     // '1.0.0.0'
    Url: string;         // адрес архива
    Sha256: string;      // контрольная сумма архива
    Size: Int64;         // размер архива в байтах; 0 — в файле не указан
    Notes: string;       // что нового
    ReleaseDate: string; // дата выпуска 'YYYY-MM-DD'
  end;

  { ход скачивания: скачано байт и сколько всего (0 — сервер не сообщил) }
  TDownloadProgress = procedure(Done, Total: Int64) of object;

const
  { предел для программы в архиве: защита от повреждённого или поддельного архива }
  MaxProgramSize = 200 * 1048576;

{ сравнивает версии из четырёх чисел: результат меньше нуля, если A старее B }
function CompareVersions(const A, B: string): Integer;
{ читает файл версии по адресу Url и разбирает его }
function FetchUpdateInfo(const Url: string; var Cancel: Boolean; out Info: TUpdateInfo;
  out Error: string): Boolean;
{ скачивает файл в DestFile; Cancel = True прерывает скачивание }
function DownloadFile(const Url, DestFile: string; OnProgress: TDownloadProgress; var Cancel: Boolean;
  out Error: string): Boolean;
{ размер файла в байтах; -1, если файл недоступен }
function FileSizeOf(const FileName: string): Int64;
{ контрольная сумма SHA-256 файла строчными шестнадцатеричными цифрами }
function FileSha256(const FileName: string): string;
{ архив соответствует файлу версии: контрольная сумма и размер }
function CheckUpdateArchive(const ZipFile: string; const Info: TUpdateInfo; out Error: string): Boolean;
{ распаковывает программу из архива и ставит её на место работающей: работающая
  переименовывается в CompCleaner.old, новая получает её имя. После этого
  осталось запустить программу ещё раз }
function InstallUpdate(const ZipFile: string; const Info: TUpdateInfo; out Error: string): Boolean;
{ новую программу запустить не удалось: прежняя возвращается на место }
procedure RollbackUpdate(out Error: string);
{ удаляет прежнюю версию (CompCleaner.old) и скачанный архив }
procedure CleanupAfterUpdate;

implementation

const
  { таймауты соединения, мс }
  ConnectTimeout = 15000;
  SendTimeout = 30000;
  ReceiveTimeout = 30000;
  { файл версии и архив читаются заново при каждом обращении }
  HttpFlags = INTERNET_FLAG_RELOAD or INTERNET_FLAG_NO_CACHE_WRITE or INTERNET_FLAG_PRAGMA_NOCACHE or
    INTERNET_FLAG_NO_COOKIES or INTERNET_FLAG_NO_UI or INTERNET_FLAG_KEEP_CONNECTION;
  BufferSize = 65536;

{ число под номером Index в записи версии: '1.2' даёт 1, 2, 0, 0 }
function VersionPart(const V: string; Index: Integer): Integer;
var
  Parts: TArray<string>;
begin
  Result := 0;
  Parts := V.Split(['.']);
  if (Index >= 0) and (Index <= High(Parts)) then
    Result := StrToIntDef(Trim(Parts[Index]), 0);
end;

function CompareVersions(const A, B: string): Integer;
var
  I: Integer;
begin
  for I := 0 to 3 do
  begin
    Result := VersionPart(A, I) - VersionPart(B, I);
    if Result <> 0 then
      Exit;
  end;
end;

{ текст ошибки WinInet; пишется после двоеточия в сообщении }
function HttpErrorText(Code: DWORD): string;
begin
  case Code of
    ERROR_INTERNET_TIMEOUT:
      Result := Tr('сервер не отвечает (истекло время ожидания)');
    ERROR_INTERNET_CANNOT_CONNECT:
      Result := Tr('не удалось подключиться к серверу');
    ERROR_INTERNET_NAME_NOT_RESOLVED:
      Result := Tr('домен не найден — нет подключения к интернету?');
    ERROR_INTERNET_SEC_CERT_DATE_INVALID:
      Result := Tr('у сертификата сайта истёк срок действия');
    ERROR_INTERNET_SEC_CERT_CN_INVALID:
      Result := Tr('сертификат сайта выдан для другого имени');
    ERROR_INTERNET_INVALID_CA:
      Result := Tr('сертификат сайта подписан неизвестным центром');
  else
    Result := Tr('код ошибки ') + IntToStr(Code);
  end;
end;

{ GET по HTTPS: ответ сервера пишется в Stream; Cancel останавливает скачивание.
  StatusCode — код ответа, если сервер ответил }
function HttpGet(const Url: string; Stream: TStream; OnProgress: TDownloadProgress; var Cancel: Boolean;
  out StatusCode: DWORD; out Error: string): Boolean;
var
  Internet, Request: HINTERNET;
  Buffer: array[0..BufferSize - 1] of Byte;
  ContentLength, Size, Read, Reserved: DWORD;
  Done: Int64;

  procedure SetTimeout(Option, Value: DWORD);
  begin
    InternetSetOption(Internet, Option, @Value, SizeOf(Value));
  end;

begin
  Result := False;
  Error := '';
  StatusCode := 0;
  { настройки доступа берутся из системы: так работает и через системный прокси }
  Internet := InternetOpenW('CompCleaner', INTERNET_OPEN_TYPE_PRECONFIG, nil, nil, 0);
  if Internet = nil then
  begin
    Error := HttpErrorText(GetLastError);
    Exit;
  end;
  try
    SetTimeout(INTERNET_OPTION_CONNECT_TIMEOUT, ConnectTimeout);
    SetTimeout(INTERNET_OPTION_SEND_TIMEOUT, SendTimeout);
    SetTimeout(INTERNET_OPTION_RECEIVE_TIMEOUT, ReceiveTimeout);
    Request := InternetOpenUrlW(Internet, PChar(Url), nil, 0, HttpFlags, 0);
    if Request = nil then
    begin
      Error := HttpErrorText(GetLastError);
      Exit;
    end;
    try
      Reserved := 0;
      Size := SizeOf(StatusCode);
      if not HttpQueryInfoW(Request, HTTP_QUERY_STATUS_CODE or HTTP_QUERY_FLAG_NUMBER, @StatusCode, Size, Reserved) then
        StatusCode := 0;
      if StatusCode <> HTTP_STATUS_OK then
      begin
        if StatusCode = 0 then
          Error := HttpErrorText(GetLastError);
        Exit;
      end;
      { для ответа без длины (потоковая передача) останется нулём }
      ContentLength := 0;
      Size := SizeOf(ContentLength);
      HttpQueryInfoW(Request, HTTP_QUERY_CONTENT_LENGTH or HTTP_QUERY_FLAG_NUMBER, @ContentLength, Size, Reserved);
      Done := 0;
      repeat
        if Cancel then
        begin
          Error := Tr('скачивание отменено');
          Exit;
        end;
        Read := 0;
        if not InternetReadFile(Request, @Buffer, BufferSize, Read) then
        begin
          Error := HttpErrorText(GetLastError);
          Exit;
        end;
        if Read > 0 then
        begin
          Stream.WriteBuffer(Buffer, Read);
          Inc(Done, Read);
          if Assigned(OnProgress) then
            OnProgress(Done, ContentLength);
        end;
      until Read = 0;
      Result := True;
    finally
      InternetCloseHandle(Request);
    end;
  finally
    InternetCloseHandle(Internet);
  end;
end;

function FetchUpdateInfo(const Url: string; var Cancel: Boolean; out Info: TUpdateInfo;
  out Error: string): Boolean;
var
  Data: TMemoryStream;
  Bytes: TBytes;
  StatusCode: DWORD;
  Value: TJSONValue;
begin
  Result := False;
  Info := Default(TUpdateInfo);
  Error := '';
  if not IsHttpsUrl(Url) then
  begin
    Error := Tr('адрес должен начинаться с https://');
    Exit;
  end;
  Data := TMemoryStream.Create;
  try
    if not HttpGet(Url, Data, nil, Cancel, StatusCode, Error) then
    begin
      if StatusCode = HTTP_STATUS_NOT_FOUND then
        Error := Tr('файл версии не найден на сайте');
      Exit;
    end;
    SetLength(Bytes, Data.Size);
    if Data.Size > 0 then
    begin
      Data.Position := 0;
      Data.ReadBuffer(Bytes[0], Data.Size);
    end;
  finally
    Data.Free;
  end;
  { файл версии пишет наш скрипт публикации, но читать его надо с опаской }
  Value := nil;
  try
    try
      Value := TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(Bytes));
      if Value = nil then
      begin
        Error := Tr('файл версии повреждён');
        Exit;
      end;
      Info.Version := Trim(Value.GetValue<string>('version', ''));
      Info.Url := Trim(Value.GetValue<string>('url', ''));
      Info.Sha256 := LowerCase(Trim(Value.GetValue<string>('sha256', '')));
      Info.Size := Value.GetValue<Int64>('size', 0);
      Info.Notes := Value.GetValue<string>('notes', '');
      Info.ReleaseDate := Value.GetValue<string>('published', '');
    except
      { недопустимое значение любого поля }
      on E: Exception do
      begin
        Error := Tr('файл версии повреждён (') + E.Message + ')';
        Exit;
      end;
    end;
  finally
    Value.Free;
  end;
  if Info.Version = '' then
    Error := Tr('в файле версии нет номера версии')
  else if not IsHttpsUrl(Info.Url) then
    Error := Tr('в файле версии нет адреса архива')
  else if Length(Info.Sha256) <> 64 then
    Error := Tr('в файле версии нет контрольной суммы архива')
  else
    Result := True;
end;

function DownloadFile(const Url, DestFile: string; OnProgress: TDownloadProgress; var Cancel: Boolean;
  out Error: string): Boolean;
var
  Stream: TFileStream;
  StatusCode: DWORD;
begin
  Result := False;
  Error := '';
  if not IsHttpsUrl(Url) then
  begin
    Error := Tr('адрес должен начинаться с https://');
    Exit;
  end;
  { недокачанный остаток прежней попытки не годится: файл создаётся заново }
  Stream := TFileStream.Create(DestFile, fmCreate or fmShareDenyWrite);
  try
    Result := HttpGet(Url, Stream, OnProgress, Cancel, StatusCode, Error);
    if StatusCode = HTTP_STATUS_NOT_FOUND then
      Error := Tr('архив не найден на сайте');
  finally
    Stream.Free;
  end;
end;

function FileSizeOf(const FileName: string): Int64;
var
  Attr: TWin32FileAttributeData;
begin
  Result := -1;
  if GetFileAttributesExW(PChar(FileName), GetFileExInfoStandard, @Attr) then
    Result := (Int64(Attr.nFileSizeHigh) shl 32) or Attr.nFileSizeLow;
end;

function FileSha256(const FileName: string): string;
begin
  Result := LowerCase(THashSHA2.GetHashStringFromFile(FileName));
end;

function CheckUpdateArchive(const ZipFile: string; const Info: TUpdateInfo; out Error: string): Boolean;
begin
  Result := False;
  Error := '';
  if (Info.Size > 0) and (FileSizeOf(ZipFile) <> Info.Size) then
    Error := Format(Tr('размер архива не совпадает: скачано %d байт, должно быть %d'),
      [FileSizeOf(ZipFile), Info.Size])
  else if not SameText(FileSha256(ZipFile), Info.Sha256) then
    Error := Tr('контрольная сумма архива не совпадает: файл повреждён при скачивании')
  else
    Result := True;
end;

{ находит в корне архива программу и распаковывает её в DestFile }
function ExtractProgram(const ZipFile, DestFile: string; out Error: string): Boolean;
var
  Zip: TZipFile;
  Bytes: TBytes;
  Stream: TFileStream;
  I: Integer;
begin
  Result := False;
  Error := '';
  Zip := TZipFile.Create;
  try
    if not TZipFile.IsValid(ZipFile) then
    begin
      Error := Tr('архив повреждён');
      Exit;
    end;
    try
      Zip.Open(ZipFile, zmRead);
    except
      on E: Exception do
      begin
        Error := Tr('архив не открывается: ') + E.Message;
        Exit;
      end;
    end;
    for I := 0 to Zip.FileCount - 1 do
      if SameText(Zip.FileNames[I], AppName + '.exe') then
      begin
        { размер из архива проверяем до распаковки }
        if Zip.FileInfo[I].UncompressedSize > MaxProgramSize then
          Error := Tr('программа в архиве непомерно велика')
        else
        begin
          Zip.Read(I, Bytes);
          Stream := TFileStream.Create(DestFile, fmCreate);
          try
            if Length(Bytes) > 0 then
              Stream.WriteBuffer(Bytes[0], Length(Bytes));
          finally
            Stream.Free;
          end;
          Result := True;
        end;
        Exit;
      end;
    Error := Tr('в архиве нет файла ') + AppName + '.exe';
  finally
    Zip.Free;
  end;
end;

{ переименование с несколькими попытками: новый файл на мгновение бывает занят антивирусом }
function RenameRetry(const FromFile, ToFile: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to 5 do
  begin
    Result := RenameFile(FromFile, ToFile);
    if Result then
      Exit;
    Sleep(250);
  end;
end;

{ удаляет файл, если он есть }
function DeleteIfExists(const FileName: string): Boolean;
begin
  Result := not FileExists(FileName) or DeleteFileW(PChar(FileName));
end;

function InstallUpdate(const ZipFile: string; const Info: TUpdateInfo; out Error: string): Boolean;
var
  Exe, Base, NewFile, OldFile, NewVersion: string;
begin
  Result := False;
  Error := '';
  Exe := ParamStr(0);
  Base := ChangeFileExt(Exe, '');
  NewFile := Base + '.new';
  OldFile := Base + '.old';
  { остатки прежних попыток }
  if not DeleteIfExists(NewFile) then
    Error := Tr('не удалось удалить ') + ExtractFileName(NewFile) + Tr(' — закройте другие экземпляры программы')
  else if FileExists(OldFile) and not DeleteFileW(PChar(OldFile)) then
    Error := Tr('не удалось удалить ') + ExtractFileName(OldFile) + Tr(' — закройте другие экземпляры программы');
  if Error <> '' then
    Exit;
  if not ExtractProgram(ZipFile, NewFile, Error) then
  begin
    DeleteIfExists(NewFile);
    Exit;
  end;
  { в архиве должна быть именно та версия, что объявлена в файле версии }
  NewVersion := GetVersionString(NewFile, 'FileVersion');
  if CompareVersions(NewVersion, Info.Version) <> 0 then
  begin
    if NewVersion = '' then
      NewVersion := Tr('неизвестная');
    Error := Format(Tr('в архиве другая версия: %s вместо %s'), [NewVersion, Info.Version]);
    DeleteIfExists(NewFile);
    Exit;
  end;
  { работающую программу можно переименовать, но нельзя перезаписать }
  if not RenameRetry(Exe, OldFile) then
    Error := Tr('не удалось переименовать работающую программу')
  else if not RenameRetry(NewFile, Exe) then
  begin
    { новая не встала на место — старая возвращается }
    RenameRetry(OldFile, Exe);
    DeleteIfExists(NewFile);
    Error := Tr('не удалось поставить новую программу на место старой');
  end
  else
    Result := True;
end;

procedure RollbackUpdate(out Error: string);
var
  Exe, Base: string;
begin
  Error := '';
  Exe := ParamStr(0);
  Base := ChangeFileExt(Exe, '');
  { новая программа стоит на месте старой: убираем её и возвращаем старую }
  if not RenameRetry(Exe, Base + '.new') then
    Error := Tr('не удалось убрать новую программу')
  else if not RenameRetry(Base + '.old', Exe) then
  begin
    RenameRetry(Base + '.new', Exe);
    Error := Tr('не удалось вернуть прежнюю программу на место');
  end
  else
    DeleteIfExists(Base + '.new');
end;

procedure CleanupAfterUpdate;
var
  Base: string;
begin
  Base := ChangeFileExt(ParamStr(0), '');
  DeleteIfExists(Base + '.download');
  { прежний экземпляр к этому моменту завершился и файл свободен;
    если нет — удалим при следующем запуске }
  if FileExists(Base + '.old') then
    if DeleteFileW(PChar(Base + '.old')) then
      Log(Tr('Прежняя версия удалена: ') + ExtractFileName(Base) + '.old')
    else
      Log(Tr('Прежнюю версию удалить не удалось: будет удалена при следующем запуске'));
end;

end.
