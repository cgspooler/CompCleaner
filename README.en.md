# CompCleaner

[Читать по-русски](README.md)

[![Release](https://img.shields.io/badge/release-0.9.1.0-blue)](https://github.com/cgspooler/CompCleaner/releases)
![Platform](https://img.shields.io/badge/platform-Windows%20x64-0078D6)

**CompCleaner** is a utility for Windows that cleans temporary files and browser data, manages startup items and services, and installs its own updates.

It is a single `CompCleaner.exe`: no installer, no extra libraries, and the settings and log files live next to the program.

| | |
|---|---|
| Version | 0.9.1.0 (pre-release, before 1.0) |
| System | Windows 11, 64-bit (not tested on Windows 10) |
| Rights | always runs as administrator |
| Interface languages | English, Russian |
| Built with | Delphi 12 (VCL), Windows standard libraries only |

!["Clean up" tab after analysis](docs/clean-en.png)

## Features

### Cleaning

Cleaning has two steps. **Analyze** only counts files and their size — nothing is deleted. **Clean up** deletes exactly what was shown after the analysis, and only after a confirmation. Both can be stopped with the **Cancel** button.

| What is cleaned | On by default |
|---|---|
| **Windows.** User Temp (`%LOCALAPPDATA%\Temp`) | yes |
| **Windows.** System Temp (`%WINDIR%\Temp`) | yes |
| **Windows.** Recycle bin, thumbnail and icon cache, memory dumps, error reports | no |
| **Browsers.** Cache | yes |
| **Browsers.** History: addresses, downloads, site icons, most visited | yes |
| **Browsers.** Cookies | no |
| **Browsers.** Sessions — open tabs | no |

Supported browsers: Google Chrome, Microsoft Edge, Yandex Browser, Brave, Opera, Vivaldi, Chromium and Mozilla Firefox (cache only for Firefox). Every installed browser and every profile is found.

- Saved passwords and form autofill are never touched.
- Cookies and sessions are enabled by hand — clearing them signs you out of websites.
- If a browser is running, the program offers to close it and waits up to 15 seconds. A browser that stays open is skipped; nothing is ever terminated forcibly.

Deletion safety:

- files newer than 24 hours are left alone (the threshold is configurable) — these are temporary files of running programs;
- files in use are skipped, and the reason goes to the log;
- symbolic links and junctions are neither followed nor deleted;
- paths longer than 260 characters are supported;
- the program's own folder is never cleaned;
- the read-only, hidden and system attributes are cleared before deletion; empty subfolders are removed, the cleaned folder itself stays.

### Startup

- Collects registry entries (for the current user and for all users) and both Startup folders; shortcuts are resolved, so the command and publisher are shown.
- The check box in a row enables or disables the item — immediately, like in Task Manager. The entry itself is not deleted, so everything is reversible, and the state is visible in Task Manager and in Windows Settings.
- Entries whose file is missing are marked.
- Context menu: Update, Open file location.

### Services

- The list of services with publisher, status, startup type, description and path. Windows 11 per-user services — copies of system services for each account — are left out.
- A filter by name, description and path; the "Hide Microsoft services" check box leaves third-party services only.
- The publisher is read from the version info of the executable; for services hosted by `svchost.exe`, from the service's own library.
- The check box means "the service starts automatically". Clearing it asks for a confirmation, sets the startup type to Manual and, optionally, stops the service. The original startup type is remembered and restored when the check box is set again.
- 18 system services (networking, sound, printing, updates, event log and others) come with a warning.
- Context menu: Update, Open file location, Open Services (services.msc).

### More

- **Programs and Features.** The button at the bottom of the window opens the Windows applet.
- **Auto-update.** See [Auto-update](#auto-update) below.
- **Log.** Every action with time and result: what was cleaned, what was skipped and why, which services were changed.
- **Sorting.** Click any column header to sort ascending; click again for descending. Numbers and sizes are compared as numbers.
- **Two languages.** Russian when the Windows UI language or regional format is Russian, English otherwise. The selector is on the Settings tab; the choice applies at once and is saved.

## Screenshots

| | |
|---|---|
| ![Services](docs/services-en.png) | ![Log](docs/log-en.png) |
| ![Settings](docs/settings-en.png) | ![Clean up in Russian](docs/clean-ru.png) |

More screenshots of the Russian interface: [services](docs/services-ru.png), [log](docs/log-ru.png), [settings](docs/settings-ru.png).

The screenshots were taken on a real computer in a debug run without administrator rights — that is why the status line at the bottom carries a warning about rights.

## Download and run

**[CompCleaner-0.9.1.0.zip](https://github.com/cgspooler/CompCleaner/releases/download/v0.9.1.0/CompCleaner-0.9.1.0.zip)** — 1.6 MB, a single `CompCleaner.exe` inside. The same copy is in the [`Release/`](Release/) folder; earlier versions are on the [Releases](https://github.com/cgspooler/CompCleaner/releases) page.

SHA-256 of the archive: `2fdcdda4bf3933b07a576b1d9809e2b7b1a4545adcfb5fa1d1f238e9110c663c`

1. Unpack the archive to any folder and run `CompCleaner.exe`.
2. Windows asks for administrator rights — they are needed to clean system folders and manage services.
3. The program has no digital signature, so SmartScreen may show a warning: "More info" → "Run anyway".

There is no installer. The settings (`CompCleaner.ini`) and the log (`CompCleaner.log`) are stored next to the exe; to remove the program, delete its folder.

## How to use

- **Clean up.** Tick what to clean and click **Analyze**. Check the list and click **Clean up**. The Result column shows how many files will be skipped — they are in use or newer than the configured age.
- **Startup.** Clear or set the check box of an entry — the state changes at once.
- **Services.** Turn on "Hide Microsoft services" and clear the check box of an unneeded service — the program asks for a confirmation and sets the startup type to Manual. Set the check box again — the original startup type returns.
- **Settings.** Confirmation before cleaning, the age of skipped files, the offer to close browsers, update checks and the version file address, the interface language. Changes apply and are saved with the **Save settings** button. Exceptions: the language changes at once and is saved together with the other settings; the cleaning check marks and the original service startup types are saved at once, without the button.

## Auto-update

- The program checks for updates on start, at most once a week (can be turned off in the settings), and also by the **Check for updates** button at the bottom of the window and **Check now** in the settings.
- When a new version is available, the "Update available" window opens with the list of changes and the buttons **Update**, **Skip this version** and **Remind me later**.
- On update, the archive is downloaded over HTTPS, and its size, SHA-256 and the version of the program inside are verified. The running file is replaced, the new version starts and removes the old one; if it fails to start, the previous version is put back.
- The address of the version file can be changed in the settings. An empty field means the program website's default address: `https://swift-meadow.cfd/update/version.json`.

The version file is plain JSON, so updates can be served from any HTTPS server:

```json
{
  "version": "0.9.1.0",
  "url": "https://example.com/CompCleaner-0.9.1.0.zip",
  "sha256": "<SHA-256 of the archive>",
  "size": 1595906,
  "notes": "What's new",
  "published": "2026-12-20"
}
```

The archive must contain a single `CompCleaner.exe`. If the version file is unreachable or damaged, the program keeps working and the error goes to the log.

## Building from source

You need Delphi 12 Athens (tested with Update 3) with the Win64 platform. No third-party components are used — the project is built on RTL, VCL and the Windows API only.

From the command line:

```
build.cmd          # same as build.cmd Release
build.cmd Debug
```

The program is built to `Win64\Release\CompCleaner.exe` or `Win64\Debug\CompCleaner.exe`. `build.cmd` has a hard-coded path to `rsvars.bat` — adjust it if Delphi is installed elsewhere.

In the IDE: open `CompCleaner.dproj`, select the Win64 platform and build.

The builds differ in compiler settings; Debug additionally has the debug modes below.

## Project layout

| File | Purpose |
|---|---|
| `CompCleaner.dpr`, `.dproj` | the project; `.rc`, `.manifest`, `.ico` — version, manifest (administrator rights), icon |
| `Main.pas`, `Main.dfm` | the main window: five tabs and all UI logic |
| `UpdateForm.pas`, `UpdateForm.dfm` | the "Update available" window |
| `Lang.pas` | two languages: the translation table, translation of form captions and message boxes |
| `Settings.pas` | settings, `CompCleaner.ini` |
| `Common.pas` | shared code: paths, file sizes, the log, single instance |
| `CleanTargets.pas` | descriptions of the cleaning targets — data, not code |
| `CleanEngine.pas` | folder traversal and deletion in a background thread |
| `BrowserMgr.pas` | installed browsers and their profiles, checking whether a browser is running |
| `StartupMgr.pas` | startup items: reading, state, enabling and disabling |
| `ServicesMgr.pas` | services: enumeration, publisher, management |
| `Updater.pas` | checking, downloading, verifying and installing updates |
| `build.cmd` | command-line build |
| `Release/` | ready builds |

Every control is created at design time and lives in the `.dfm` form files; the code creates no visual components. Captions are written in Russian and serve as translation keys: `Tr('Очистка')` returns the English text when English is selected, and the phrase itself otherwise. A new caption is added as a line of the `Translations` table in `Lang.pas`.

## Debug modes

They work in the Debug build only and are meant for unattended checks.

| Switch | What it does |
|---|---|
| `/analyze file` | counts the cleaning targets and writes a report, deleting nothing |
| `/shots folder [ru\|en]` | captures every tab in the given language and exits |
| `/sortcheck` | clicks every column header and verifies the row order |
| `/selfupdate [url]` | downloads and installs an update without the window |
| `/autoupdate` | checks for an update and answers "Update" on its own |

The Debug build can run without administrator rights with the `__COMPAT_LAYER=RunAsInvoker` environment variable — in this mode system folder cleaning and service changes are unavailable.

## Known limitations

- Browser cleaning works on files: cookies of a single site or part of the history cannot be removed.
- For Firefox only the cache is cleaned: its history is stored in the same file as the bookmarks.
- Scheduled tasks with the "at log on" trigger are neither shown nor managed.
- The program is not signed: antiviruses may be suspicious of the cleaning and of the self-replacement of the file.
- Version 0.9 is a pre-release: some checks under administrator rights are not finished yet.

## Version history

### 0.9.1.0 — December 20, 2026

- Interface language selection: Russian or English, automatically by the Windows language or manually in the settings.
- Sorting of every list by clicking a column header.
- Fixed a typo in the caption of a services column.

### 0.9.0.0

- First working version: cleaning, browsers, startup, services, log, auto-update.
