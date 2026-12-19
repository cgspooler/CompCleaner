unit Lang;

// Два языка интерфейса — русский и английский. Все надписи в программе и на
// формах написаны по-русски и служат ключами перевода: Tr('Очистка') даёт
// перевод для действующего языка, а если перевода нет — саму русскую фразу.
// Язык берётся из настроек; вариант «как в Windows» означает русский, если
// русским является язык интерфейса или региональный формат Windows, иначе
// английский.

interface

uses
  System.SysUtils, System.Classes, System.TypInfo, Winapi.Windows, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls;

type
  { язык, выбранный в настройках }
  TLanguage = (lgAuto, lgRussian, lgEnglish);

  { одна надпись: у какого элемента, в каком свойстве и её русский текст }
  TLangItem = record
    Obj: TPersistent;
    Info: PPropInfo;
    Russian: string;
  end;

  { надписи одной формы. Русские тексты из файла формы запоминаются, чтобы при
    смене языка переводить их заново, а не переводить перевод }
  TLangLabels = class(TComponent)
  private
    fItems: TArray<TLangItem>;
    procedure Collect(Obj: TPersistent);
  public
    { создаётся владельцем-формой после загрузки файла формы и сразу переводит надписи }
    constructor Create(AOwner: TComponent); override;
    { применяет действующий язык ко всем запомненным надписям }
    procedure Apply;
    { надписи, в которых после перевода осталась кириллица: «Имя=Текст; …» }
    function Untranslated: string;
  end;

{ перевод русской фразы; без перевода возвращается сама фраза }
function Tr(const Text: string): string;
{ действующий язык — английский }
function IsEnglish: Boolean;
{ сделать язык интерфейса действующим; lgAuto — по языку Windows }
procedure SetLanguage(Lang: TLanguage);
{ окно сообщения с заголовком и кнопками на языке программы; параметры как у MessageDlg }
function ShowAppMsg(const Msg: string; DlgType: TMsgDlgType; Buttons: TMsgDlgButtons;
  HelpCtx: Longint = 0): Integer;

implementation

type
  TTranslate = record
    Ru: string;
    En: string;
  end;

const
  { перевод: русский текст → английский. Новая надпись сначала пишется
    по-русски, затем добавляется сюда; без записи в таблице она останется русской }
  Translations: array [0..245] of TTranslate = (
    (Ru: ' (пропущено при анализе: %d)'; En: ' (skipped during analysis: %d)'),
    (Ru: ' пропущена'; En: ' skipped'),
    (Ru: ' — закройте другие экземпляры программы'; En: ' — close other instances of the program'),
    (Ru: '%s %s — без прав администратора: очистка системных папок и изменение служб недоступны'; En: '%s %s — without administrator rights: system folder cleanup and service changes are unavailable'),
    (Ru: '%s %s — запущено от имени администратора'; En: '%s %s — running as administrator'),
    (Ru: '%s %s: анализ корзин, ничего не удаляется'; En: '%s %s: analyzing categories, nothing is deleted'),
    (Ru: ', не удалено: %d'; En: ', not deleted: %d'),
    (Ru: ', остановлена'; En: ', stopped'),
    (Ru: ', прервано'; En: ', cancelled'),
    (Ru: ': освобождено %s (%s)'; En: ': freed %s (%s)'),
    (Ru: 'CompCleaner обновлён до версии %s.'; En: 'CompCleaner has been updated to version %s.'),
    (Ru: 'CompCleaner уже запущен'; En: 'CompCleaner is already running'),
    (Ru: 'Temp пользователя'; En: 'User Temp'),
    (Ru: 'Temp системы'; En: 'System Temp'),
    (Ru: 'Авто'; En: 'Automatic'),
    (Ru: 'Авто (отложенный)'; En: 'Automatic (delayed)'),
    (Ru: 'Автозагрузка'; En: 'Startup'),
    (Ru: 'Автозагрузка включена: '; En: 'Startup item enabled: '),
    (Ru: 'Автозагрузка отключена: '; En: 'Startup item disabled: '),
    (Ru: 'Адрес файла версии (необязательно)'; En: 'Version file address (optional)'),
    (Ru: 'Адрес файла версии должен начинаться с https://.'#13#10'Пока он не исправлен, обновления проверяются на сайте программы.'; En: 'The version file address must start with https://.'#13#10'Until it is fixed, updates are checked on the program website.'),
    (Ru: 'Анализ'; En: 'Analyze'),
    (Ru: 'Анализ без окна: корзин %d, файлов %d, байт %d'; En: 'Analysis without a window: %d categories, %d files, %d bytes'),
    (Ru: 'Анализ прерван'; En: 'Analysis cancelled'),
    (Ru: 'Анализ: %s… найдено %d'; En: 'Analyzing: %s… found %d'),
    (Ru: 'Анализ: к удалению %s в %s, пропущено %d'; En: 'Analysis: %s in %s to delete, %d skipped'),
    (Ru: 'Анализ…'; En: 'Analyzing…'),
    (Ru: 'Архив забракован: '; En: 'Archive rejected: '),
    (Ru: 'Архив не скачан: '; En: 'Archive not downloaded: '),
    (Ru: 'Архив обновления забракован: '; En: 'Update archive rejected: '),
    (Ru: 'Архив скачан: '; En: 'Archive downloaded: '),
    (Ru: 'Б'; En: 'B'),
    (Ru: 'Браузер запущен — пропущено'; En: 'Browser is running — skipped'),
    (Ru: 'Браузер не закрылся и держит свои файлы. Закройте его и повторите очистку.'; En: 'The browser did not close and keeps its files locked. Close it and try cleaning again.'),
    (Ru: 'Будут окончательно удалены %s (%s), минуя корзину.'#13#10'Продолжить?'; En: '%s (%s) will be permanently deleted, bypassing the Recycle Bin.'#13#10'Continue?'),
    (Ru: 'В Temp пропускать файлы младше'; En: 'In Temp, skip files newer than'),
    (Ru: 'Версия '; En: 'Version '),
    (Ru: 'Включено'; En: 'Enabled'),
    (Ru: 'Включено (файл не найден)'; En: 'Enabled (file not found)'),
    (Ru: 'Возврат к русскому не сработал: '; En: 'Switching back to Russian failed: '),
    (Ru: 'Возобновляется'; En: 'Resuming'),
    (Ru: 'Вручную'; En: 'Manual'),
    (Ru: 'ГБ'; En: 'GB'),
    (Ru: 'Группа'; En: 'Group'),
    (Ru: 'Да'; En: 'Yes'),
    (Ru: 'Дампы памяти'; En: 'Memory dumps'),
    (Ru: 'Дата выпуска: '; En: 'Release date: '),
    (Ru: 'Доступна версия '; En: 'Version available: '),
    (Ru: 'Доступна новая версия'; En: 'New version available'),
    (Ru: 'Журнал'; En: 'Log'),
    (Ru: 'Закрытие: %s…'; En: 'Closing: %s…'),
    (Ru: 'Закрыть'; En: 'Close'),
    (Ru: 'Записей: %d'; En: 'Entries: %d'),
    (Ru: 'Записей: 0'; En: 'Entries: 0'),
    (Ru: 'Запуск после обновления в режиме /exit: выход'; En: 'Started after update in /exit mode: quitting'),
    (Ru: 'Запускается'; En: 'Starting'),
    (Ru: 'Запущены: %s.'#13#10#13#10'Браузер держит свои файлы, и очистить его кэш и историю не получится. Закрыть его?'; En: 'Running: %s.'#13#10#13#10'The browser keeps its files locked, so its cache and history cannot be cleaned. Close it?'),
    (Ru: 'Издатель'; En: 'Publisher'),
    (Ru: 'Изменения не описаны.'; En: 'No changes described.'),
    (Ru: 'Имя'; En: 'Name'),
    (Ru: 'Информация'; En: 'Information'),
    (Ru: 'Исправлены ошибки, добавлена сортировка списков.'; En: 'Fixed bugs, added list sorting.'),
    (Ru: 'История'; En: 'History'),
    (Ru: 'Итого'#9#9'%d'#9'%d'#9'%d'; En: 'Total'#9#9'%d'#9'%d'#9'%d'),
    (Ru: 'К очистке: %s (%s). Нажмите «Очистка»'; En: 'To clean: %s (%s). Click "Clean up"'),
    (Ru: 'КБ'; En: 'KB'),
    (Ru: 'Как в Windows'; En: 'As in Windows'),
    (Ru: 'Категория'; En: 'Category'),
    (Ru: 'Команда'; En: 'Command'),
    (Ru: 'Корзина'; En: 'Recycle Bin'),
    (Ru: 'Куки'; En: 'Cookies'),
    (Ru: 'Кэш'; En: 'Cache'),
    (Ru: 'Кэш эскизов и значков'; En: 'Thumbnail and icon cache'),
    (Ru: 'МБ'; En: 'MB'),
    (Ru: 'На сайте версия %s, установлена %s'; En: 'Version on the site %s, installed %s'),
    (Ru: 'Напомнить позже'; En: 'Remind me later'),
    (Ru: 'Настройки'; En: 'Settings'),
    (Ru: 'Настройки сохранены'; En: 'Settings saved'),
    (Ru: 'Не отображать службы Microsoft'; En: 'Hide Microsoft services'),
    (Ru: 'Не удалось %s автозагрузку «%s».'#13#10'%s'; En: 'Could not %s the startup item "%s".'#13#10'%s'),
    (Ru: 'Не удалось %s автозагрузку «%s»: %s'; En: 'Could not %s the startup item "%s": %s'),
    (Ru: 'Не удалось включить службу «%s»: %s'; En: 'Could not enable service "%s": %s'),
    (Ru: 'Не удалось изменить службу «%s»: %s'; En: 'Could not change service "%s": %s'),
    (Ru: 'Не удалось изменить тип запуска службы «%s».'#13#10'%s'; En: 'Could not change the startup type of service "%s".'#13#10'%s'),
    (Ru: 'Не удалось открыть папку '; En: 'Could not open folder '),
    (Ru: 'Не удалось открыть раздел StartupApproved'; En: 'Could not open the StartupApproved key'),
    (Ru: 'Не удалось очистить корзину (0x%.8x)'; En: 'Could not empty the Recycle Bin (0x%.8x)'),
    (Ru: 'Не удалось проверить обновления: '; En: 'Could not check for updates: '),
    (Ru: 'Не удалось прочитать службы: '; En: 'Could not read services: '),
    (Ru: 'Не удалось скачать обновление: '; En: 'Could not download the update: '),
    (Ru: 'Не удалось скачать обновление: сервер не отвечает (истекло время ожидания)'; En: 'Could not download the update: the server is not responding (timed out)'),
    (Ru: 'Не удалось удалить '; En: 'Could not delete '),
    (Ru: 'Не удалось установить обновление: '; En: 'Could not install the update: '),
    (Ru: 'Неизвестен'; En: 'Unknown'),
    (Ru: 'Неизвестный тип запуска службы '; En: 'Unknown service start type '),
    (Ru: 'Нет'; En: 'No'),
    (Ru: 'Нечего удалять'; En: 'Nothing to delete'),
    (Ru: 'Новая версия запущена'; En: 'New version started'),
    (Ru: 'Новая версия установлена, но запустить её не удалось. Прежняя версия возвращена.'; En: 'The new version was installed but could not be started. The previous version has been restored.'),
    (Ru: 'Новую версию запустить не удалось, возвращена прежняя.'; En: 'The new version could not be started; the previous one has been restored.'),
    (Ru: 'Новую версию запустить не удалось: код '; En: 'Could not start the new version: code '),
    (Ru: 'ОК'; En: 'OK'),
    (Ru: 'Обновить'; En: 'Update'),
    (Ru: 'Обновление'; En: 'Update'),
    (Ru: 'Обновление CompCleaner'; En: 'CompCleaner Update'),
    (Ru: 'Обновление не установлено: '; En: 'Update not installed: '),
    (Ru: 'Обновление установлено, запущена версия %s'; En: 'Update installed, version %s started'),
    (Ru: 'Обновлений нет'; En: 'No updates'),
    (Ru: 'Обновлений нет: установлена %s, на сайте %s'; En: 'No updates: %s installed, %s on the site'),
    (Ru: 'Общая папка «Автозагрузка»'; En: 'Common Startup folder'),
    (Ru: 'Описание'; En: 'Description'),
    (Ru: 'Остался русский текст: '; En: 'Russian text left: '),
    (Ru: 'Останавливаем…'; En: 'Stopping…'),
    (Ru: 'Останавливается'; En: 'Stopping'),
    (Ru: 'Остановлена'; En: 'Stopped'),
    (Ru: 'Отключена'; En: 'Disabled'),
    (Ru: 'Отключено'; En: 'Disabled'),
    (Ru: 'Открыть «Службы» (services.msc)'; En: 'Open Services (services.msc)'),
    (Ru: 'Открыть расположение файла'; En: 'Open file location'),
    (Ru: 'Открыть файл журнала'; En: 'Open log file'),
    (Ru: 'Отмена'; En: 'Cancel'),
    (Ru: 'Отметьте флажками, что нужно очистить.'; En: 'Check the items you want to clean.'),
    (Ru: 'Отметьте, что очищать, и нажмите «Анализ»'; En: 'Check what to clean and click "Analyze"'),
    (Ru: 'Отчёты об ошибках'; En: 'Error reports'),
    (Ru: 'Очистить журнал'; En: 'Clear log'),
    (Ru: 'Очистка'; En: 'Clean up'),
    (Ru: 'Очистка временных файлов и кэша браузеров, управление автозагрузкой и службами Windows.'; En: 'Cleans temporary files and browser cache, manages startup items and Windows services.'),
    (Ru: 'Очистка завершена'; En: 'Cleaning complete'),
    (Ru: 'Очистка прервана'; En: 'Cleaning cancelled'),
    (Ru: 'Очистка: %s… удалено %d из %d'; En: 'Cleaning: %s… deleted %d of %d'),
    (Ru: 'Очистка…'; En: 'Cleaning…'),
    (Ru: 'Очищать нечего: в отмеченных корзинах ничего нет'; En: 'Nothing to clean: the checked categories are empty'),
    (Ru: 'Ошибка'; En: 'Error'),
    (Ru: 'Ошибка анализа: '; En: 'Analysis error: '),
    (Ru: 'Ошибка при запуске: '; En: 'Startup error: '),
    (Ru: 'Ошибка проверки сортировки: '; En: 'Sorting check error: '),
    (Ru: 'Ошибка самостоятельного обновления: '; En: 'Self-update error: '),
    (Ru: 'Ошибка снятия вкладок: '; En: 'Snapshot error: '),
    (Ru: 'Ошибка: '; En: 'Error: '),
    (Ru: 'Папка «Автозагрузка»'; En: 'Startup folder'),
    (Ru: 'Переключение на английский не сработало: '; En: 'Switching to English failed: '),
    (Ru: 'Повторить'; En: 'Retry'),
    (Ru: 'Подтверждение'; En: 'Confirmation'),
    (Ru: 'Показано: %d из %d'; En: 'Shown: %d of %d'),
    (Ru: 'Предлагать закрыть запущенный браузер'; En: 'Offer to close a running browser'),
    (Ru: 'Предупреждение'; En: 'Warning'),
    (Ru: 'Прежнюю версию удалить не удалось: будет удалена при следующем запуске'; En: 'Could not delete the previous version: it will be deleted at the next start'),
    (Ru: 'Прежняя версия удалена: '; En: 'Previous version deleted: '),
    (Ru: 'Прервать'; En: 'Abort'),
    (Ru: 'Приостанавливается'; En: 'Pausing'),
    (Ru: 'Приостановлена'; En: 'Paused'),
    (Ru: 'Проверить обновления'; En: 'Check for updates'),
    (Ru: 'Проверить сейчас'; En: 'Check now'),
    (Ru: 'Проверка обновлений: '; En: 'Checking for updates: '),
    (Ru: 'Проверка обновлений…'; En: 'Checking for updates…'),
    (Ru: 'Проверка сортировки: ошибок %d'; En: 'Sorting check: errors %d'),
    (Ru: 'Проверять обновления раз в неделю'; En: 'Check for updates weekly'),
    (Ru: 'Программа закрыта'; En: 'Program closed'),
    (Ru: 'Программа запущена'; En: 'Program started'),
    (Ru: 'Программа обновлена до версии %s'; En: 'Program updated to version %s'),
    (Ru: 'Пропустить'; En: 'Ignore'),
    (Ru: 'Пропустить эту версию'; En: 'Skip this version'),
    (Ru: 'Пропущено: %d'; En: 'Skipped: %d'),
    (Ru: 'Прочитано служб: %d за %d мс'; En: 'Services read: %d in %d ms'),
    (Ru: 'Пусто — проверять на сайте программы'; En: 'Empty — check on the program website'),
    (Ru: 'Путь'; En: 'Path'),
    (Ru: 'Работает'; En: 'Running'),
    (Ru: 'Размер'; En: 'Size'),
    (Ru: 'Размещение'; En: 'Location'),
    (Ru: 'Реестр, все пользователи'; En: 'Registry, all users'),
    (Ru: 'Реестр, все пользователи (32-разрядные)'; En: 'Registry, all users (32-bit)'),
    (Ru: 'Реестр, текущий пользователь'; En: 'Registry, current user'),
    (Ru: 'Результат'; En: 'Result'),
    (Ru: 'Сессии'; En: 'Sessions'),
    (Ru: 'Система'; En: 'System'),
    (Ru: 'Скачивание версии %s: %s'; En: 'Downloading version %s: %s'),
    (Ru: 'Скачивание отменено.'; En: 'Download cancelled.'),
    (Ru: 'Скачивание: '; En: 'Downloading: '),
    (Ru: 'Скачивание: %s из %s'; En: 'Downloading: %s of %s'),
    (Ru: 'Скачивание…'; En: 'Downloading…'),
    (Ru: 'Служба «%s» будет запускаться автоматически (тип запуска «%s»). Продолжить?'; En: 'Service "%s" will start automatically (startup type "%s"). Continue?'),
    (Ru: 'Служба «%s» не будет запускаться при загрузке Windows (тип запуска «Вручную»).'#13#10'Остановить её, если она работает сейчас?'; En: 'Service "%s" will not start when Windows loads (startup type "Manual").'#13#10'Stop it now if it is running?'),
    (Ru: 'Служба «%s» не остановлена: %s'; En: 'Service "%s" was not stopped: %s'),
    (Ru: 'Служба «%s»: тип запуска «%s»'; En: 'Service "%s": startup type "%s"'),
    (Ru: 'Служба «%s»: тип запуска «Вручную»%s'; En: 'Service "%s": startup type "Manual"%s'),
    (Ru: 'Служба не остановилась за отведённое время'; En: 'The service did not stop within the allotted time'),
    (Ru: 'Служба: %s…'; En: 'Service: %s…'),
    (Ru: 'Службы'; En: 'Services'),
    (Ru: 'Сортировка: список %s, колонок %d, ошибок %d'; En: 'Sorting: list %s, columns %d, errors %d'),
    (Ru: 'Состояние'; En: 'Status'),
    (Ru: 'Сохранить настройки'; En: 'Save settings'),
    (Ru: 'Спрашивать подтверждение перед очисткой'; En: 'Ask for confirmation before cleaning'),
    (Ru: 'Тип запуска'; En: 'Startup type'),
    (Ru: 'Тип запуска службы «%s» изменён на «Вручную».'#13#10#13#10'Остановить её не удалось: %s'; En: 'The startup type of service "%s" has been changed to "Manual".'#13#10#13#10'It could not be stopped: %s'),
    (Ru: 'У вас последняя версия — %s.'; En: 'You have the latest version — %s.'),
    (Ru: 'Удалено %s (%s)'; En: 'Deleted %s (%s)'),
    (Ru: 'Установка и удаление программ'; En: 'Programs and Features'),
    (Ru: 'Установлена %s, доступна %s'; En: 'Installed %s, available %s'),
    (Ru: 'Файл версии не прочитан: '; En: 'Version file not read: '),
    (Ru: 'Файл не найден: '; En: 'File not found: '),
    (Ru: 'Файлов'; En: 'Files'),
    (Ru: 'Фильтр:'; En: 'Filter:'),
    (Ru: 'Чтение служб…'; En: 'Reading services…'),
    (Ru: 'Эту службу не рекомендуется отключать: от неё зависят другие компоненты Windows.'#13#10#13#10; En: 'Disabling this service is not recommended: other Windows components depend on it.'#13#10#13#10),
    (Ru: 'Язык'; En: 'Language'),
    (Ru: 'Язык интерфейса:'; En: 'Interface language:'),
    (Ru: 'Яндекс Браузер'; En: 'Yandex Browser'),
    (Ru: 'адрес должен начинаться с https://'; En: 'the address must start with https://'),
    (Ru: 'архив не найден на сайте'; En: 'archive not found on the site'),
    (Ru: 'архив не открывается: '; En: 'archive cannot be opened: '),
    (Ru: 'архив повреждён'; En: 'archive is corrupt'),
    (Ru: 'в архиве другая версия: %s вместо %s'; En: 'archive contains a different version: %s instead of %s'),
    (Ru: 'в архиве нет файла '; En: 'archive has no file '),
    (Ru: 'в файле версии нет адреса архива'; En: 'version file has no archive address'),
    (Ru: 'в файле версии нет контрольной суммы архива'; En: 'version file has no archive checksum'),
    (Ru: 'в файле версии нет номера версии'; En: 'version file has no version number'),
    (Ru: 'включить'; En: 'enable'),
    (Ru: 'домен не найден — нет подключения к интернету?'; En: 'domain not found — no Internet connection?'),
    (Ru: 'код ошибки '; En: 'error code '),
    (Ru: 'контрольная сумма архива не совпадает: файл повреждён при скачивании'; En: 'archive checksum mismatch: the file was corrupted during download'),
    (Ru: 'не удалось вернуть прежнюю программу на место'; En: 'could not restore the previous program'),
    (Ru: 'не удалось переименовать работающую программу'; En: 'could not rename the running program'),
    (Ru: 'не удалось подключиться к серверу'; En: 'could not connect to the server'),
    (Ru: 'не удалось поставить новую программу на место старой'; En: 'could not put the new program in place of the old one'),
    (Ru: 'не удалось убрать новую программу'; En: 'could not remove the new program'),
    (Ru: 'не удалось удалить '; En: 'could not delete '),
    (Ru: 'неизвестная'; En: 'unknown'),
    (Ru: 'объект'; En: 'item'),
    (Ru: 'объекта'; En: 'items'),
    (Ru: 'объектов'; En: 'items'),
    (Ru: 'отключить'; En: 'disable'),
    (Ru: 'программа в архиве непомерно велика'; En: 'the program inside the archive is implausibly large'),
    (Ru: 'размер архива не совпадает: скачано %d байт, должно быть %d'; En: 'archive size mismatch: downloaded %d bytes, expected %d'),
    (Ru: 'сервер не отвечает (истекло время ожидания)'; En: 'the server is not responding (timed out)'),
    (Ru: 'сертификат сайта выдан для другого имени'; En: 'the site''s certificate was issued for a different name'),
    (Ru: 'сертификат сайта подписан неизвестным центром'; En: 'the site''s certificate is signed by an unknown authority'),
    (Ru: 'скачивание отменено'; En: 'download cancelled'),
    (Ru: 'список %s, колонка %d, строка %d: стоит %d, должно быть %d ("%s" и "%s")'; En: 'list %s, column %d, row %d: got %d, expected %d (%s and %s)'),
    (Ru: 'у сертификата сайта истёк срок действия'; En: 'the site''s certificate has expired'),
    (Ru: 'файл'; En: 'file'),
    (Ru: 'файл версии не найден на сайте'; En: 'version file not found on the site'),
    (Ru: 'файл версии повреждён'; En: 'version file is corrupt'),
    (Ru: 'файл версии повреждён ('; En: 'version file is corrupt ('),
    (Ru: 'файла'; En: 'files'),
    (Ru: 'файлов'; En: 'files'),
    (Ru: 'часов'; En: 'hours')
  );

var
  { та же таблица, упорядоченная по русскому тексту }
  fSorted: TArray<TTranslate>;
  fEnglish: Boolean;

{ в идентификаторе языка старшие десять бит — подвариант: для выбора языка достаточно первых }
function PrimaryLanguage(LangId: LANGID): WORD;
begin
  Result := LangId and $3FF;
end;

{ русский ли язык Windows: язык интерфейса или региональный формат }
function SystemIsRussian: Boolean;
begin
  Result := (PrimaryLanguage(GetUserDefaultUILanguage) = LANG_RUSSIAN) or
    (PrimaryLanguage(Word(GetUserDefaultLCID)) = LANG_RUSSIAN);
end;

procedure SetLanguage(Lang: TLanguage);
begin
  case Lang of
    lgRussian:
      fEnglish := False;
    lgEnglish:
      fEnglish := True;
  else
    fEnglish := not SystemIsRussian;
  end;
end;

function IsEnglish: Boolean;
begin
  Result := fEnglish;
end;

function Tr(const Text: string): string;
var
  Lo, Hi, Mid, Cmp: Integer;
begin
  Result := Text;
  if not fEnglish then
    Exit;
  { таблица упорядочена тем же сравнением, каким ищем: двоичный поиск.
    Регистр учитывается: «Файлов» (колонка) и «файлов» (форма слова) — разные надписи }
  Lo := 0;
  Hi := High(fSorted);
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    Cmp := CompareStr(Text, fSorted[Mid].Ru);
    if Cmp = 0 then
      Exit(fSorted[Mid].En);
    if Cmp < 0 then
      Hi := Mid - 1
    else
      Lo := Mid + 1;
  end;
end;

{ TLangLabels }

constructor TLangLabels.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  if AOwner is TCustomForm then
    Collect(AOwner);
  Apply;
end;

procedure TLangLabels.Collect(Obj: TPersistent);
var
  I: Integer;
  Item: TLangItem;
begin
  { надпись есть у кнопок, меток, вкладок, пунктов меню и колонок списков }
  Item.Obj := Obj;
  Item.Info := GetPropInfo(Obj.ClassInfo, 'Caption');
  if Item.Info <> nil then
  begin
    Item.Russian := GetStrProp(Obj, Item.Info);
    SetLength(fItems, Length(fItems) + 1);
    fItems[High(fItems)] := Item;
  end;
  if Obj is TListView then
    for I := 0 to TListView(Obj).Columns.Count - 1 do
      Collect(TListView(Obj).Columns[I]);
  if Obj is TComponent then
    { все вложенные элементы: вкладки, меню, подписи полей }
    for I := 0 to TComponent(Obj).ComponentCount - 1 do
      Collect(TComponent(Obj).Components[I]);
end;

procedure TLangLabels.Apply;
var
  I: Integer;
begin
  for I := 0 to High(fItems) do
    SetStrProp(fItems[I].Obj, fItems[I].Info, Tr(fItems[I].Russian));
end;

{ в тексте есть русские буквы }
function HasCyrillic(const Text: string): Boolean;
var
  C: Char;
begin
  Result := False;
  for C in Text do
    if ((C >= 'А') and (C <= 'я')) or (C = 'Ё') or (C = 'ё') then
      Exit(True);
end;

function TLangLabels.Untranslated: string;
var
  I: Integer;
  Value: string;
begin
  Result := '';
  for I := 0 to High(fItems) do
  begin
    Value := GetStrProp(fItems[I].Obj, fItems[I].Info);
    if not HasCyrillic(Value) then
      Continue;
    if fItems[I].Obj is TComponent then
      Result := Result + TComponent(fItems[I].Obj).Name
    else
      Result := Result + fItems[I].Obj.ClassName;
    Result := Result + '=' + Value + '; ';
  end;
end;

{ ShowAppMsg }

function ShowAppMsg(const Msg: string; DlgType: TMsgDlgType; Buttons: TMsgDlgButtons;
  HelpCtx: Longint): Integer;
const
  { заголовки на языке программы: у MessageDlg они всегда английские }
  Titles: array [TMsgDlgType] of string = ('Предупреждение', 'Ошибка', 'Информация', 'Подтверждение',
    'CompCleaner');
var
  Dialog: TCustomForm;
  I: Integer;
  Button: TButton;
begin
  Dialog := CreateMessageDialog(Tr(Msg), DlgType, Buttons);
  try
    Dialog.Caption := Tr(Titles[DlgType]);
    Dialog.HelpContext := HelpCtx;
    for I := 0 to Dialog.ControlCount - 1 do
      if Dialog.Controls[I] is TButton then
      begin
        Button := TButton(Dialog.Controls[I]);
        { кнопка узнаётся по результату, который она возвращает }
        case Button.ModalResult of
          mrYes:
            Button.Caption := Tr('Да');
          mrNo:
            Button.Caption := Tr('Нет');
          mrOk:
            Button.Caption := Tr('ОК');
          mrCancel:
            Button.Caption := Tr('Отмена');
          mrAbort:
            Button.Caption := Tr('Прервать');
          mrRetry:
            Button.Caption := Tr('Повторить');
          mrIgnore:
            Button.Caption := Tr('Пропустить');
          mrClose:
            Button.Caption := Tr('Закрыть');
        end;
      end;
    Result := Dialog.ShowModal;
  finally
    Dialog.Free;
  end;
end;

{ таблица упорядочивается вставками: она невелика, а порядок задаёт CompareStr }
procedure SortTranslations;
var
  I, J: Integer;
  Item: TTranslate;
begin
  SetLength(fSorted, Length(Translations));
  for I := 0 to High(Translations) do
    fSorted[I] := Translations[I];
  for I := 1 to High(fSorted) do
  begin
    Item := fSorted[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(fSorted[J].Ru, Item.Ru) > 0) do
    begin
      fSorted[J + 1] := fSorted[J];
      Dec(J);
    end;
    fSorted[J + 1] := Item;
  end;
end;

initialization
  SortTranslations;

end.
