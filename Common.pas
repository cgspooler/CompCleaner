unit Common;

// Общие помощники: каталог программы, версия, размер, сведения о файле,
// известные папки, журнал, права администратора.

interface

uses
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, Winapi.Windows, Winapi.ShlObj,
  Winapi.ActiveX, Winapi.KnownFolders, Winapi.ShellAPI, Lang;

const
  AppName = 'CompCleaner';

type
  TLogEvent = procedure(const Line: string) of object;

var
  { каталог программы с завершающим слешем }
  ProgramPath: string;
  { версия exe из ресурса версии, например '0.9.0.0' }
  AppVersion: string;
  { файл журнала; пустая строка — в файл не пишем }
  LogFileName: string;
  { получатель строк журнала (форма выводит их в TMemo) }
  OnLogEvent: TLogEvent;
  { ошибки не показывать диалогом, а писать только в журнал (отладочный режим /shots) }
  SilentMode: Boolean;
  { программа запущена сразу после обновления (ключ /updated): старая версия удалена }
  AppUpdated: Boolean;

{ заполняет ProgramPath, AppVersion и LogFileName; вызывается один раз при старте }
procedure InitCommon;
function IsAdmin: Boolean;
{ размер в читаемом виде: '745 Б', '812 КБ', '1,2 ГБ' }
function FormatSize(const Bytes: Int64): string;
{ размер из текста, выданного FormatSize («745 КБ», «1,2 ГБ»); не размер — False,
  пустой текст — ноль }
function TryParseSize(const Text: string; out Bytes: Double): Boolean;
{ слово в нужной форме после числа: Plural(5, 'файл', 'файла', 'файлов') даёт 'файлов' }
function Plural(N: Integer; const One, Few, Many: string): string;
{ число со словом в нужной форме: CountText(5, 'файл', 'файла', 'файлов') даёт '5 файлов' }
function CountText(N: Integer; const One, Few, Many: string): string;
{ есть ли строка в списке, без учёта регистра }
function InList(const List: TArray<string>; const Value: string): Boolean;
{ адрес начинается с https:// }
function IsHttpsUrl(const Url: string): Boolean;
{ строка из сведений о версии файла (CompanyName, FileDescription...); '' если их нет }
function GetVersionString(const FileName, KeyName: string): string;
{ раскрывает переменные среды, например %SystemRoot% }
function ExpandEnv(const S: string): string;
{ полный путь: раскрывает переменные среды, путь вида system32\... отсчитывает от каталога Windows }
function NormalizeFullPath(const S: string): string;
{ путь к exe из командной строки: '"C:\P\svc.exe" -k netsvcs' -> 'C:\P\svc.exe'; '' если пусто }
function ExtractExePath(const CmdLine: string): string;
{ каталог по идентификатору FOLDERID_...; '' если не найден }
function GetKnownFolder(const Guid: TGUID): string;
{ открыть в Проводнике папку с выделенным файлом }
procedure ShowInExplorer(const FileName: string);
{ запись в журнал с указанием времени; может вызываться из любого потока }
procedure Log(const Msg: string);

implementation

var
  LogLock: TCriticalSection;

const
  Utf8Bom: array[0..2] of Byte = ($EF, $BB, $BF);
  { пороги и множители единиц размера }
  SizeK = 1024;
  SizeM = 1048576;
  SizeG = 1073741824;

procedure InitCommon;
begin
  ProgramPath := ExtractFileDir(ParamStr(0)) + '\';
  AppVersion := GetVersionString(ParamStr(0), 'FileVersion');
  LogFileName := ProgramPath + ChangeFileExt(ExtractFileName(ParamStr(0)), '.log');
end;

function IsAdmin: Boolean;
var
  Token: THandle;
  Elevation: TTokenElevation;
  Size: DWORD;
begin
  Result := False;
  if OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, Token) then
  try
    Size := SizeOf(Elevation);
    Result := GetTokenInformation(Token, TokenElevation, @Elevation, Size, Size) and
      (Elevation.TokenIsElevated <> 0);
  finally
    CloseHandle(Token);
  end;
end;

function FormatSize(const Bytes: Int64): string;
begin
  if Bytes >= SizeG then
    Result := Format('%.1f %s', [Bytes / SizeG, Tr('ГБ')])
  else if Bytes >= SizeM then
    Result := Format('%.1f %s', [Bytes / SizeM, Tr('МБ')])
  else if Bytes >= SizeK then
    Result := Format('%.0f %s', [Bytes / SizeK, Tr('КБ')])
  else
    Result := Format('%d %s', [Bytes, Tr('Б')]);
  { в дроби запятая или точка — как принято в языке интерфейса,
    независимо от региональных настроек Windows }
  if IsEnglish then
    Result := StringReplace(Result, ',', '.', [rfReplaceAll])
  else
    Result := StringReplace(Result, '.', ',', [rfReplaceAll]);
end;

function TryParseSize(const Text: string; out Bytes: Double): Boolean;
var
  S, UnitName: string;
  P: Integer;
begin
  Bytes := 0;
  S := Trim(Text);
  Result := S = '';
  if not Result then
  begin
    P := Pos(' ', S);
    if P = 0 then
      Exit;
    UnitName := Trim(Copy(S, P + 1, MaxInt));
    S := StringReplace(Trim(Copy(S, 1, P - 1)), ',', '.', []);
    if not TryStrToFloat(S, Bytes, TFormatSettings.Invariant) then
      Exit(False);
    if SameText(UnitName, Tr('Б')) then
      Result := True
    else if SameText(UnitName, Tr('КБ')) then
    begin Bytes := Bytes * SizeK; Result := True; end
    else if SameText(UnitName, Tr('МБ')) then
    begin Bytes := Bytes * SizeM; Result := True; end
    else if SameText(UnitName, Tr('ГБ')) then
    begin Bytes := Bytes * SizeG; Result := True; end;
  end;
end;

function Plural(N: Integer; const One, Few, Many: string): string;
var
  N10, N100: Integer;
begin
  N := Abs(N);
  { в английском форм всего две: одно число и много }
  if IsEnglish then
  begin
    if N = 1 then
      Result := One
    else
      Result := Many;
    Exit;
  end;
  N10 := N mod 10;
  N100 := N mod 100;
  if (N10 = 1) and (N100 <> 11) then
    Result := One
  else if (N10 >= 2) and (N10 <= 4) and not (N100 >= 12) and (N100 <= 14) then
    Result := Few
  else
    Result := Many;
end;

function CountText(N: Integer; const One, Few, Many: string): string;
begin
  { формы слова заданы по-русски и переводятся здесь }
  Result := Format('%d %s', [N, Plural(N, Tr(One), Tr(Few), Tr(Many))]);
end;

function InList(const List: TArray<string>; const Value: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(List) do
    if SameText(List[I], Value) then
      Exit(True);
end;

function IsHttpsUrl(const Url: string): Boolean;
begin
  Result := SameText(Copy(Trim(Url), 1, 8), 'https://');
end;

function GetVersionString(const FileName, KeyName: string): string;
var
  Size, Handle: DWORD;
  Len: UINT;
  Buf, Info, Trans: Pointer;
  Lang, CodePage: Word;
begin
  Result := '';
  Size := GetFileVersionInfoSizeW(PChar(FileName), Handle);
  if Size = 0 then
    Exit;
  Buf := nil;
  try
    GetMem(Buf, Size);
    if not GetFileVersionInfoW(PChar(FileName), 0, Size, Buf) then
      Exit;
    { язык и кодовая страница блока строк: первая пара из \VarFileInfo\Translation }
    Lang := $409;
    CodePage := $4E4;
    Len := 0;
    if VerQueryValueW(Buf, '\VarFileInfo\Translation', Trans, Len) and (Len >= 4) then
    begin
      Lang := PWord(Trans)^;
      CodePage := PWord(PByte(Trans) + 2)^;
    end;
    Len := 0;
    if VerQueryValueW(Buf, PChar(Format('\StringFileInfo\%.4x%.4x\%s', [Lang, CodePage, KeyName])), Info, Len) and
      (Len > 0) then
      Result := PChar(Info);
  finally
    FreeMem(Buf);
  end;
end;

function ExpandEnv(const S: string): string;
var
  N: DWORD;
begin
  { N включает завершающий #0 }
  N := ExpandEnvironmentStringsW(PChar(S), nil, 0);
  SetLength(Result, N - 1);
  if N > 1 then
    ExpandEnvironmentStringsW(PChar(S), PChar(Result), N);
end;

function NormalizeFullPath(const S: string): string;
begin
  Result := Trim(S);
  { путь вида \SystemRoot\... означает %SystemRoot%\... }
  if SameText(Copy(Result, 1, 11), '\SystemRoot') then
    Result := '%SystemRoot%' + Copy(Result, 12, MaxInt);
  Result := ExpandEnv(Result);
  if (Result = '') or ((Length(Result) > 1) and (Result[2] = ':')) or (Result[1] = '\') then
    Exit;
  Result := GetKnownFolder(FOLDERID_Windows) + '\' + Result;
end;

function ExtractExePath(const CmdLine: string): string;
var
  S: string;
  I: Integer;
begin
  S := Trim(CmdLine);
  if (S <> '') and (S[1] = '"') then
  begin
    { путь в кавычках }
    Delete(S, 1, 1);
    I := Pos('"', S);
    if I > 0 then
      S := Copy(S, 1, I - 1);
  end
  else
  begin
    { путь без кавычек: до конца расширения .exe, иначе до первого пробела }
    I := Pos('.exe', LowerCase(S));
    if I > 0 then
      S := Copy(S, 1, I + 3)
    else
    begin
      I := Pos(' ', S);
      if I > 0 then
        S := Copy(S, 1, I - 1);
    end;
  end;
  Result := NormalizeFullPath(S);
end;

function GetKnownFolder(const Guid: TGUID): string;
var
  P: PChar;
begin
  Result := '';
  P := nil;
  if Succeeded(SHGetKnownFolderPath(Guid, 0, 0, P)) and (P <> nil) then
  try
    Result := string(P);
  finally
    CoTaskMemFree(P);
  end;
end;

procedure ShowInExplorer(const FileName: string);
begin
  if FileName = '' then
    Exit;
  if not FileExists(FileName) then
  begin
    Log(Tr('Файл не найден: ') + FileName);
    Exit;
  end;
  ShellExecute(0, 'open', 'explorer.exe', PChar('/select,"' + FileName + '"'), nil, SW_SHOWNORMAL);
end;

procedure Log(const Msg: string);
var
  Line: string;
  Bytes: TBytes;
  F: TFileStream;
begin
  Line := Format('[%s] %s', [FormatDateTime('hh:nn:ss', Now), Msg]);
  LogLock.Enter;
  try
    if LogFileName <> '' then
    begin
      try
        { fmCreate пересоздаёт файл, поэтому существующий журнал открываем на дозапись }
        if FileExists(LogFileName) then
          F := TFileStream.Create(LogFileName, fmOpenWrite or fmShareDenyNone)
        else
          F := TFileStream.Create(LogFileName, fmCreate or fmShareDenyNone);
        try
          if F.Size = 0 then
            F.WriteBuffer(Utf8Bom, SizeOf(Utf8Bom))
          else
            F.Position := F.Size;
          Bytes := TEncoding.UTF8.GetBytes(FormatDateTime('yyyy.mm.dd ', Now) + Line + sLineBreak);
          F.WriteBuffer(Bytes[0], Length(Bytes));
        finally
          F.Free;
        end;
      except
        { журнал не должен мешать работе программы }
      end;
    end;
  finally
    LogLock.Leave;
  end;
  if Assigned(OnLogEvent) then
    OnLogEvent(Line);
end;

initialization
  LogLock := TCriticalSection.Create;

finalization
  FreeAndNil(LogLock);

end.
