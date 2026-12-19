object frmUpdate: TfrmUpdate
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = #1054#1073#1085#1086#1074#1083#1077#1085#1080#1077' CompCleaner'
  ClientHeight = 333
  ClientWidth = 480
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  OldCreateOrder = False
  Position = poOwnerFormCenter
  OnCloseQuery = FormCloseQuery
  TextHeight = 15
  object lblTitle: TLabel
    Left = 16
    Top = 14
    Width = 448
    Height = 20
    AutoSize = False
    Caption = #1044#1086#1089#1090#1091#1087#1085#1072' '#1085#1086#1074#1072#1103' '#1074#1077#1088#1089#1080#1103
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -14
    Font.Name = 'Segoe UI'
    Font.Style = [fsBold]
    ParentFont = False
  end
  object lblVersions: TLabel
    Left = 16
    Top = 40
    Width = 448
    Height = 15
    AutoSize = False
    Caption = 'lblVersions'
  end
  object lblPublished: TLabel
    Left = 16
    Top = 59
    Width = 448
    Height = 15
    AutoSize = False
    Caption = 'lblPublished'
  end
  object memoNotes: TMemo
    Left = 16
    Top = 82
    Width = 448
    Height = 150
    Lines.Strings = (
      'memoNotes')
    ReadOnly = True
    ScrollBars = ssVertical
    TabOrder = 0
  end
  object lblStatus: TLabel
    Left = 16
    Top = 240
    Width = 448
    Height = 34
    AutoSize = False
    Caption = 'lblStatus'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    Transparent = True
    Visible = False
    WordWrap = True
  end
  object pbDownload: TProgressBar
    Left = 16
    Top = 262
    Width = 448
    Height = 17
    TabOrder = 1
    Visible = False
  end
  object btnLater: TButton
    Left = 16
    Top = 290
    Width = 110
    Height = 27
    Cancel = True
    Caption = #1053#1072#1087#1086#1084#1085#1080#1090#1100' '#1087#1086#1079#1078#1077
    TabOrder = 2
    OnClick = btnLaterClick
  end
  object btnInstall: TButton
    Left = 134
    Top = 290
    Width = 110
    Height = 27
    Caption = #1054#1073#1085#1086#1074#1080#1090#1100
    Default = True
    TabOrder = 3
    OnClick = btnInstallClick
  end
  object btnSkip: TButton
    Left = 252
    Top = 290
    Width = 212
    Height = 27
    Caption = #1055#1088#1086#1087#1091#1089#1090#1080#1090#1100' '#1101#1090#1091' '#1074#1077#1088#1089#1080#1102
    TabOrder = 4
    OnClick = btnSkipClick
  end
  object btnCancelDownload: TButton
    Left = 184
    Top = 290
    Width = 110
    Height = 27
    Caption = #1054#1090#1084#1077#1085#1072
    TabOrder = 5
    Visible = False
    OnClick = btnCancelDownloadClick
  end
end
