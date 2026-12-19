object frmMain: TfrmMain
  Left = 0
  Top = 0
  Caption = 'CompCleaner'
  ClientHeight = 640
  ClientWidth = 1000
  Color = clBtnFace
  Constraints.MinHeight = 480
  Constraints.MinWidth = 820
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  OnClose = FormClose
  OnCreate = FormCreate
  OnShow = FormShow
  TextHeight = 15
  object pgcMain: TPageControl
    Left = 0
    Top = 0
    Width = 1000
    Height = 599
    ActivePage = tsClean
    Align = alClient
    TabOrder = 0
    OnChange = pgcMainChange
    object tsClean: TTabSheet
      Caption = #1054#1095#1080#1089#1090#1082#1072
      object lvTargets: TListView
        Left = 0
        Top = 0
        Width = 992
        Height = 497
        Align = alClient
        Checkboxes = True
        Columns = <
          item
            Caption = #1043#1088#1091#1087#1087#1072
            Width = 170
          end
          item
            Caption = #1050#1072#1090#1077#1075#1086#1088#1080#1103
            Width = 250
          end
          item
            Alignment = taRightJustify
            Caption = #1060#1072#1081#1083#1086#1074
            Width = 80
          end
          item
            Alignment = taRightJustify
            Caption = #1056#1072#1079#1084#1077#1088
            Width = 100
          end
          item
            Caption = #1056#1077#1079#1091#1083#1100#1090#1072#1090
            MinWidth = 160
            Width = 392
          end>
        GridLines = True
        HideSelection = False
        MultiSelect = True
        ReadOnly = True
        RowSelect = True
        TabOrder = 0
        ViewStyle = vsReport
        OnColumnClick = lvTargetsColumnClick
        OnItemChecked = lvTargetsItemChecked
        OnResize = lvListsResize
      end
      object pnlCleanBottom: TPanel
        Left = 0
        Top = 497
        Width = 992
        Height = 46
        Align = alBottom
        BevelOuter = bvNone
        Caption = ''
        ShowCaption = False
        TabOrder = 1
        object lblCleanTotal: TLabel
          Left = 10
          Top = 15
          Width = 660
          Height = 15
          Anchors = [akLeft, akTop, akRight]
          AutoSize = False
          Caption = #1054#1090#1084#1077#1090#1100#1090#1077', '#1095#1090#1086' '#1086#1095#1080#1097#1072#1090#1100', '#1080' '#1085#1072#1078#1084#1080#1090#1077' '#171#1040#1085#1072#1083#1080#1079#187
          EllipsisPosition = epEndEllipsis
        end
        object btnAnalyze: TButton
          Left = 690
          Top = 10
          Width = 96
          Height = 25
          Anchors = [akTop, akRight]
          Caption = #1040#1085#1072#1083#1080#1079
          Enabled = False
          TabOrder = 0
          OnClick = btnAnalyzeClick
        end
        object btnClean: TButton
          Left = 790
          Top = 10
          Width = 96
          Height = 25
          Anchors = [akTop, akRight]
          Caption = #1054#1095#1080#1089#1090#1082#1072
          Enabled = False
          TabOrder = 1
          OnClick = btnCleanClick
        end
        object btnCancel: TButton
          Left = 890
          Top = 10
          Width = 96
          Height = 25
          Anchors = [akTop, akRight]
          Cancel = True
          Caption = #1054#1090#1084#1077#1085#1072
          Enabled = False
          TabOrder = 2
          OnClick = btnCancelClick
        end
      end
    end
    object tsStartup: TTabSheet
      Caption = #1040#1074#1090#1086#1079#1072#1075#1088#1091#1079#1082#1072
      object pnlStartupTop: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 34
        Align = alTop
        BevelOuter = bvNone
        Caption = ''
        ShowCaption = False
        TabOrder = 0
        object lblStartupCount: TLabel
          Left = 10
          Top = 10
          Width = 80
          Height = 15
          Caption = #1047#1072#1087#1080#1089#1077#1081': 0'
        end
        object btnStartupRefresh: TButton
          Left = 886
          Top = 4
          Width = 100
          Height = 25
          Anchors = [akTop, akRight]
          Caption = #1054#1073#1085#1086#1074#1080#1090#1100
          TabOrder = 0
          OnClick = btnStartupRefreshClick
        end
      end
      object lvStartup: TListView
        Left = 0
        Top = 34
        Width = 992
        Height = 509
        Align = alClient
        Checkboxes = True
        Columns = <
          item
            Caption = #1048#1084#1103
            Width = 200
          end
          item
            Caption = #1048#1079#1076#1072#1090#1077#1083#1100
            Width = 160
          end
          item
            Caption = #1050#1086#1084#1072#1085#1076#1072
            Width = 300
          end
          item
            Caption = #1056#1072#1079#1084#1077#1097#1077#1085#1080#1077
            Width = 180
          end
          item
            Caption = #1057#1086#1089#1090#1086#1103#1085#1080#1077
            MinWidth = 130
            Width = 152
          end>
        GridLines = True
        HideSelection = False
        PopupMenu = pmStartup
        ReadOnly = False
        RowSelect = True
        TabOrder = 1
        ViewStyle = vsReport
        OnColumnClick = lvStartupColumnClick
        OnItemChecked = lvStartupItemChecked
        OnMouseUp = lvStartupMouseUp
        OnResize = lvListsResize
      end
    end
    object tsServices: TTabSheet
      Caption = #1057#1083#1091#1078#1073#1099
      object pnlServicesTop: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 36
        Align = alTop
        BevelOuter = bvNone
        Caption = ''
        ShowCaption = False
        TabOrder = 0
        object lblServicesFilter: TLabel
          Left = 10
          Top = 10
          Width = 44
          Height = 15
          Caption = #1060#1080#1083#1100#1090#1088':'
        end
        object edServicesFilter: TEdit
          Left = 62
          Top = 6
          Width = 270
          Height = 25
          TabOrder = 0
          OnChange = edServicesFilterChange
        end
        object chkHideMicrosoft: TCheckBox
          Left = 348
          Top = 8
          Width = 270
          Height = 17
          Caption = #1053#1077' '#1086#1090#1086#1073#1088#1072#1078#1072#1090#1100' '#1089#1083#1091#1078#1073#1099' Microsoft'
          TabOrder = 1
          OnClick = chkHideMicrosoftClick
        end
        object btnServicesRefresh: TButton
          Left = 886
          Top = 5
          Width = 100
          Height = 25
          Anchors = [akTop, akRight]
          Caption = #1054#1073#1085#1086#1074#1080#1090#1100
          TabOrder = 2
          OnClick = btnServicesRefreshClick
        end
        object lblServicesCount: TLabel
          Left = 636
          Top = 10
          Width = 240
          Height = 15
          Alignment = taRightJustify
          Anchors = [akTop, akRight]
          Caption = ''
        end
      end
      object lvServices: TListView
        Left = 0
        Top = 36
        Width = 992
        Height = 507
        Align = alClient
        Checkboxes = True
        Columns = <
          item
            Caption = #1048#1084#1103
            Width = 230
          end
          item
            Caption = #1048#1079#1076#1072#1090#1077#1083#1100
            Width = 150
          end
          item
            Caption = #1057#1086#1089#1090#1086#1103#1085#1080#1077
            Width = 100
          end
          item
            Caption = #1058#1080#1087' '#1079#1072#1087#1091#1089#1082#1072
            Width = 130
          end
          item
            Caption = #1054#1087#1080#1089#1072#1085#1080#1077
            Width = 190
          end
          item
            Caption = #1055#1091#1090#1100
            MinWidth = 175
            Width = 192
          end>
        GridLines = True
        HideSelection = False
        PopupMenu = pmServices
        ReadOnly = False
        RowSelect = True
        TabOrder = 1
        ViewStyle = vsReport
        OnColumnClick = lvServicesColumnClick
        OnItemChecked = lvServicesItemChecked
        OnMouseUp = lvServicesMouseUp
        OnResize = lvListsResize
      end
    end
    object tsLog: TTabSheet
      Caption = #1046#1091#1088#1085#1072#1083
      object pnlLogTop: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 36
        Align = alTop
        BevelOuter = bvNone
        Caption = ''
        ShowCaption = False
        TabOrder = 0
        object btnLogOpen: TButton
          Left = 8
          Top = 5
          Width = 190
          Height = 25
          Caption = #1054#1090#1082#1088#1099#1090#1100' '#1092#1072#1081#1083' '#1078#1091#1088#1085#1072#1083#1072
          TabOrder = 0
          OnClick = btnLogOpenClick
        end
        object btnLogClear: TButton
          Left = 210
          Top = 5
          Width = 130
          Height = 25
          Caption = #1054#1095#1080#1089#1090#1080#1090#1100' '#1078#1091#1088#1085#1072#1083
          TabOrder = 1
          OnClick = btnLogClearClick
        end
      end
      object memoLog: TMemo
        Left = 0
        Top = 36
        Width = 992
        Height = 507
        Align = alClient
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -13
        Font.Name = 'Consolas'
        Font.Style = []
        Lines.Strings = ()
        ParentFont = False
        ReadOnly = True
        ScrollBars = ssBoth
        TabOrder = 1
        WordWrap = False
      end
    end
    object tsSettings: TTabSheet
      Caption = #1053#1072#1089#1090#1088#1086#1081#1082#1080
      object grpClean: TGroupBox
        Left = 10
        Top = 10
        Width = 470
        Height = 150
        Caption = #1054#1095#1080#1089#1090#1082#1072
        TabOrder = 0
        object chkConfirmClean: TCheckBox
          Left = 12
          Top = 24
          Width = 440
          Height = 17
          Caption = #1057#1087#1088#1072#1096#1080#1074#1072#1090#1100' '#1087#1086#1076#1090#1074#1077#1088#1078#1076#1077#1085#1080#1077' '#1087#1077#1088#1077#1076' '#1086#1095#1080#1089#1090#1082#1086#1081
          TabOrder = 0
        end
        object chkSkipRecent: TCheckBox
          Left = 12
          Top = 54
          Width = 210
          Height = 17
          Caption = #1042' Temp '#1087#1088#1086#1087#1091#1089#1082#1072#1090#1100' '#1092#1072#1081#1083#1099' '#1084#1083#1072#1076#1096#1077
          TabOrder = 1
        end
        object edAgeHours: TEdit
          Left = 232
          Top = 51
          Width = 50
          Height = 25
          TabOrder = 2
          Text = '24'
        end
        object lblAgeHours: TLabel
          Left = 292
          Top = 55
          Width = 38
          Height = 15
          Caption = #1095#1072#1089#1086#1074
        end
        object chkCloseBrowsers: TCheckBox
          Left = 12
          Top = 86
          Width = 440
          Height = 17
          Caption = #1055#1088#1077#1076#1083#1072#1075#1072#1090#1100' '#1079#1072#1082#1088#1099#1090#1100' '#1079#1072#1087#1091#1097#1077#1085#1085#1099#1081' '#1073#1088#1072#1091#1079#1077#1088
          TabOrder = 3
        end
      end
      object grpUpdate: TGroupBox
        Left = 10
        Top = 172
        Width = 470
        Height = 198
        Caption = #1054#1073#1085#1086#1074#1083#1077#1085#1080#1077
        TabOrder = 1
        object chkAutoUpdate: TCheckBox
          Left = 12
          Top = 24
          Width = 440
          Height = 17
          Caption = #1055#1088#1086#1074#1077#1088#1103#1090#1100' '#1086#1073#1085#1086#1074#1083#1077#1085#1080#1103' '#1088#1072#1079' '#1074' '#1085#1077#1076#1077#1083#1102
          TabOrder = 0
        end
        object leUpdateUrl: TLabeledEdit
          Left = 12
          Top = 73
          Width = 440
          Height = 25
          EditLabel.Left = 12
          EditLabel.Top = 57
          EditLabel.Width = 340
          EditLabel.Height = 15
          EditLabel.Caption = #1040#1076#1088#1077#1089' '#1092#1072#1081#1083#1072' '#1074#1077#1088#1089#1080#1080' ('#1085#1077#1086#1073#1103#1079#1072#1090#1077#1083#1100#1085#1086')'
          TabOrder = 1
        end
        object lblUpdateUrlHint: TLabel
          Left = 12
          Top = 100
          Width = 440
          Height = 15
          AutoSize = False
          Caption = #1055#1091#1089#1090#1086' '#8212' '#1087#1088#1086#1074#1077#1088#1103#1090#1100' '#1085#1072' '#1089#1072#1081#1090#1077' '#1087#1088#1086#1075#1088#1072#1084#1084#1099
        end
        object btnCheckUpdate: TButton
          Left = 12
          Top = 124
          Width = 150
          Height = 25
          Caption = #1055#1088#1086#1074#1077#1088#1080#1090#1100' '#1089#1077#1081#1095#1072#1089
          TabOrder = 2
          OnClick = btnCheckUpdateClick
        end
      end
      object btnSaveSettings: TButton
        Left = 10
        Top = 384
        Width = 170
        Height = 25
        Caption = #1057#1086#1093#1088#1072#1085#1080#1090#1100' '#1085#1072#1089#1090#1088#1086#1081#1082#1080
        TabOrder = 2
        OnClick = btnSaveSettingsClick
      end
      object grpLanguage: TGroupBox
        Left = 500
        Top = 10
        Width = 470
        Height = 70
        Caption = #1071#1079#1099#1082
        TabOrder = 3
        object lblLanguage: TLabel
          Left = 12
          Top = 31
          Width = 160
          Height = 15
          Caption = #1071#1079#1099#1082' '#1080#1085#1090#1077#1088#1092#1077#1081#1089#1072':'
        end
        object cbLanguage: TComboBox
          Left = 180
          Top = 27
          Width = 200
          Height = 23
          Style = csDropDownList
          TabOrder = 0
          OnChange = cbLanguageChange
        end
      end
      object lblAbout: TLabel
        Left = 500
        Top = 96
        Width = 470
        Height = 200
        AutoSize = False
        Caption = ''
        WordWrap = True
      end
    end
  end
  object pnlBottom: TPanel
    Left = 0
    Top = 599
    Width = 1000
    Height = 41
    Align = alBottom
    BevelOuter = bvNone
    Caption = ''
    ShowCaption = False
    TabOrder = 1
    object lblStatus: TLabel
      Left = 10
      Top = 13
      Width = 500
      Height = 15
      Caption = ''
    end
    object pbStatus: TProgressBar
      Left = 520
      Top = 8
      Width = 90
      Height = 25
      Anchors = [akLeft, akTop, akRight]
      TabOrder = 2
      Visible = False
    end
    object btnUpdate: TButton
      Left = 622
      Top = 8
      Width = 150
      Height = 25
      Anchors = [akTop, akRight]
      Caption = #1055#1088#1086#1074#1077#1088#1080#1090#1100' '#1086#1073#1085#1086#1074#1083#1077#1085#1080#1103
      TabOrder = 0
      OnClick = btnUpdateClick
    end
    object btnAppWiz: TButton
      Left = 782
      Top = 8
      Width = 210
      Height = 25
      Anchors = [akTop, akRight]
      Caption = #1059#1089#1090#1072#1085#1086#1074#1082#1072' '#1080' '#1091#1076#1072#1083#1077#1085#1080#1077' '#1087#1088#1086#1075#1088#1072#1084#1084
      TabOrder = 1
      OnClick = btnAppWizClick
    end
  end
  object pmStartup: TPopupMenu
    Left = 640
    Top = 556
    object miStartupRefresh: TMenuItem
      Caption = #1054#1073#1085#1086#1074#1080#1090#1100
      OnClick = miStartupRefreshClick
    end
    object miStartupSep1: TMenuItem
      Caption = '-'
    end
    object miStartupOpenFile: TMenuItem
      Caption = #1054#1090#1082#1088#1099#1090#1100' '#1088#1072#1089#1087#1086#1083#1086#1078#1077#1085#1080#1077' '#1092#1072#1081#1083#1072
      OnClick = miStartupOpenFileClick
    end
  end
  object pmServices: TPopupMenu
    Left = 680
    Top = 556
    OnPopup = pmServicesPopup
    object miSvcRefresh: TMenuItem
      Caption = #1054#1073#1085#1086#1074#1080#1090#1100
      OnClick = miSvcRefreshClick
    end
    object miSvcSep1: TMenuItem
      Caption = '-'
    end
    object miSvcOpenFile: TMenuItem
      Caption = #1054#1090#1082#1088#1099#1090#1100' '#1088#1072#1089#1087#1086#1083#1086#1078#1077#1085#1080#1077' '#1092#1072#1081#1083#1072
      OnClick = miSvcOpenFileClick
    end
    object miSvcMsc: TMenuItem
      Caption = #1054#1090#1082#1088#1099#1090#1100' '#171#1057#1083#1091#1078#1073#1099#187' (services.msc)'
      OnClick = miSvcMscClick
    end
  end
end
