unit UpdateForm;

// Окно «Доступна новая версия»: что нового, скачивание с прогрессом и отмена.
// Интерфейс создан на форме (UpdateForm.dfm).

interface

uses
  Winapi.Windows, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.Dialogs, Vcl.StdCtrls, Vcl.ComCtrls, Common, Updater, Lang;

type
  { что решил пользователь }
  TUpdateAction = (uaInstall, uaSkip, uaLater);

  TfrmUpdate = class(TForm)
    lblTitle: TLabel;
    lblVersions: TLabel;
    lblPublished: TLabel;
    memoNotes: TMemo;
    lblStatus: TLabel;
    pbDownload: TProgressBar;
    btnLater: TButton;
    btnInstall: TButton;
    btnSkip: TButton;
    btnCancelDownload: TButton;
    procedure btnInstallClick(Sender: TObject);
    procedure btnSkipClick(Sender: TObject);
    procedure btnLaterClick(Sender: TObject);
    procedure btnCancelDownloadClick(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
  private
    fAction: TUpdateAction;
    fDownloading: Boolean;
    { нажата «Отмена»: рабочий поток прекращает скачивание }
    fCancel: Boolean;
    { нажата «Обновить»: скачивание начинает владелец окна }
    fOnDownload: TNotifyEvent;
  public
    { заполняет окно сведениями о найденной версии }
    procedure Prepare(const Info: TUpdateInfo; const CurrentVersion: string);
    { окно в режиме скачивания: прогресс и «Отмена» вместо кнопок }
    procedure SetDownloading(Value: Boolean);
    { ход скачивания, его конец и неудача — вызываются в главном потоке }
    procedure DownloadProgress(Done, Total: Int64);
    procedure DownloadDone;
    procedure DownloadFailed(const Error: string);
    property Action: TUpdateAction read fAction;
    property CancelRequested: Boolean read fCancel;
    property OnDownload: TNotifyEvent read fOnDownload write fOnDownload;
  end;

implementation

{$R *.dfm}

constructor TfrmUpdate.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  { надписи окна — на языке программы }
  TLangLabels.Create(Self);
end;

procedure TfrmUpdate.Prepare(const Info: TUpdateInfo; const CurrentVersion: string);
begin
  lblVersions.Caption := Format(Tr('Установлена %s, доступна %s'), [CurrentVersion, Info.Version]);
  if Info.ReleaseDate <> '' then
    lblPublished.Caption := Tr('Дата выпуска: ') + Info.ReleaseDate
  else
    lblPublished.Caption := '';
  if Info.Notes <> '' then
    memoNotes.Lines.Text := Info.Notes
  else
    memoNotes.Lines.Text := Tr('Изменения не описаны.');
end;

procedure TfrmUpdate.SetDownloading(Value: Boolean);
begin
  fDownloading := Value;
  { во время скачивания остаются только прогресс и «Отмена» }
  lblStatus.Visible := Value;
  pbDownload.Visible := Value;
  btnCancelDownload.Visible := Value;
  btnCancelDownload.Enabled := Value;
  btnInstall.Visible := not Value;
  btnSkip.Visible := not Value;
  btnLater.Visible := not Value;
  if Value then
  begin
    lblStatus.Font.Color := clWindowText;
    lblStatus.Caption := Tr('Скачивание…');
    pbDownload.Max := 1000;
    pbDownload.Position := 0;
  end;
end;

procedure TfrmUpdate.btnInstallClick(Sender: TObject);
begin
  if fDownloading then
    Exit;
  if Assigned(fOnDownload) then
    fOnDownload(Self);
end;

procedure TfrmUpdate.btnSkipClick(Sender: TObject);
begin
  if fDownloading then
    Exit;
  fAction := uaSkip;
  ModalResult := mrOk;
end;

procedure TfrmUpdate.btnLaterClick(Sender: TObject);
begin
  if fDownloading then
    Exit;
  fAction := uaLater;
  ModalResult := mrOk;
end;

procedure TfrmUpdate.btnCancelDownloadClick(Sender: TObject);
begin
  { рабочий поток заметит флажок и закончится; окно вернётся к сведениям о версии }
  fCancel := True;
  btnCancelDownload.Enabled := False;
  lblStatus.Caption := Tr('Останавливаем…');
end;

procedure TfrmUpdate.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  { во время скачивания окно закрывается только через «Отмена» }
  CanClose := not fDownloading;
end;

procedure TfrmUpdate.DownloadProgress(Done, Total: Int64);
begin
  if Total > 0 then
  begin
    pbDownload.Position := Integer((Done * 1000) div Total);
    lblStatus.Caption := Format(Tr('Скачивание: %s из %s'), [FormatSize(Done), FormatSize(Total)]);
  end
  else
  begin
    { сервер не сообщил размер: полоса просто бежит }
    pbDownload.Position := (GetTickCount div 2) mod 1000;
    lblStatus.Caption := Tr('Скачивание: ') + FormatSize(Done);
  end;
end;

procedure TfrmUpdate.DownloadDone;
begin
  { архив скачан и проверен: окно закрывается, владелец ставит обновление }
  fDownloading := False;
  fAction := uaInstall;
  ModalResult := mrOk;
end;

procedure TfrmUpdate.DownloadFailed(const Error: string);
begin
  SetDownloading(False);
  { после ошибки можно попробовать ещё раз или отложить }
  lblStatus.Visible := True;
  lblStatus.Font.Color := clRed;
  lblStatus.Caption := Error;
end;

end.
