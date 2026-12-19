<div align="center">

<img src="docs/readme/logo.png" alt="Sucking Simone" width="200">

# Sucking Simone

**Sucks away all your junk. No account, no license, no ads.**
<br>
An open, bloat-free alternative to CCleaner for Windows and Linux, in English and Dutch.

[![Latest release](https://img.shields.io/github/v/release/jmsuos/SuckingSimone?label=release&color=e3136f&style=for-the-badge)](https://github.com/jmsuos/SuckingSimone/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/jmsuos/SuckingSimone/total?color=ff70a6&style=for-the-badge)](https://github.com/jmsuos/SuckingSimone/releases)
[![License](https://img.shields.io/badge/license-MIT-760a42?style=for-the-badge)](LICENSE)
<br>
![Windows 10/11](https://img.shields.io/badge/Windows-10%20%2F%2011-760a42?style=flat-square&logo=windows11&logoColor=white)
![Linux Mint / Ubuntu](https://img.shields.io/badge/Linux-Mint%20%2F%20Ubuntu-760a42?style=flat-square&logo=linux&logoColor=white)
![C# / Python](https://img.shields.io/badge/C%23%20%C2%B7%20Python-WinForms%20%C2%B7%20GTK3-760a42?style=flat-square&logo=dotnet&logoColor=white)
![English / Nederlands](https://img.shields.io/badge/language-EN%20%2F%20NL-760a42?style=flat-square)
![No telemetry](https://img.shields.io/badge/telemetry-none-760a42?style=flat-square)

### [⬇️ Download the latest version](https://github.com/jmsuos/SuckingSimone/releases/latest)

[Download](#-download) ·
[Getting started](#-getting-started) ·
[Features](#-features) ·
[What's new](#-whats-new) ·
[Building](#-building-from-source) ·
[🇳🇱 Nederlands](#-nederlands)

</div>

---

## ✨ At a glance

<table>
<tr>
<td width="33%" valign="top">

### 🧹 All in one
Cleaning, registry, startup programs, software updates, drivers, disk analysis, duplicate files, system restore and drive wiping.

</td>
<td width="33%" valign="top">

### 🚫 No bloat
No account, license, upgrade screens, ads or telemetry. No background service, tray icon or automatic updater.

</td>
<td width="33%" valign="top">

### 📦 Nothing to install
One exe of about 1 MB on Windows. On Linux a `.deb` package or two Python files. Everything it needs is already on your system.

</td>
</tr>
<tr>
<td valign="top">

### 🗂️ See what fills your disk
A folder tree sorted by size, like TreeSize, with one-click removal to the Recycle Bin and a breakdown by file type.

</td>
<td valign="top">

### ♻️ Safe by default
Analyze first, then clean. Every registry fix is backed up, with a restore point first, and what's ticked by default is safe for everyone.

</td>
<td valign="top">

### 🔍 Open and readable
The full source code is in this repository. You can check for yourself what the program does, and build it yourself.

</td>
</tr>
</table>

<p align="center">
  <img src="docs/readme/screenshot.png" alt="Sucking Simone: the overview after a quick check" width="100%">
</p>

## 📦 Download

| Platform | File |
|---|---|
| 🪟 Windows 10/11 | `SuckingSimone.exe`: no installation needed |
| 🐧 Linux Mint, Ubuntu, Debian | `suckingsimone_<version>_all.deb` |

The Windows exe is on the [latest release](https://github.com/jmsuos/SuckingSimone/releases/latest); the Linux package is on the [1.1 release](https://github.com/jmsuos/SuckingSimone/releases/tag/v1.1) (nothing changed for Linux since). Each release has a `SHA256SUMS.txt`.

## 🚀 Getting started

### 🪟 Windows 10 / 11

1. Download **`SuckingSimone.exe`** from [Releases](https://github.com/jmsuos/SuckingSimone/releases/latest).
2. Double-click it and click **Yes** at the UAC prompt. Sucking Simone needs administrator rights to clean system folders.
3. That's it. There is nothing to install: it runs on .NET Framework 4.8, which ships with Windows.

> [!TIP]
> Seeing **"Windows protected your PC"** (SmartScreen)? Click *More info* → **Run anyway**. That message appears for every program without a digital signature.

### 🐧 Linux Mint / Ubuntu / Debian

```bash
sudo apt install ./suckingsimone_1.1_all.deb
```

Then start Sucking Simone from the menu as a **normal user** (not with `sudo`). For system parts, such as the apt cache, it asks for your password itself. Installing without a package also works: see [`linux/LEESMIJ.md`](linux/LEESMIJ.md).

### 🌐 Language

The app follows your system language. Change it under **Options → Language**, then click *Restart now*.

## 🧭 Features

<p align="center">
  <img src="docs/readme/banner-wide.jpg" alt="" width="100%">
</p>

This guide follows the Windows version in English. The Linux version has the same layout and the same buttons.

### 1. Overview

When it starts, Sucking Simone opens on the **Overview**, which shows at a glance how your PC is doing.

1. Click **Run quick check**. Sucking Simone counts how much junk there is, how many programs start with Windows, whether software updates are waiting and when the last restore point was made.
2. Each card gets a colored dot: 🟢 all fine, 🟠 something to gain. Click a card to go straight to that section.
3. Click **Clean up junk** to clean right away with the default selection.

Under **Storage** you see how much space is left on each drive.

### 2. Clean

On the **Clean** tab you decide what may go.

1. **Pick what to clean on the left.** Items are grouped: Windows, each installed browser and your apps. Only browsers and apps that are on your PC are shown. What's ticked by default is safe for everyone.
2. **Click Analyze.** Nothing is deleted yet. On the right you see how many files and how much space each item frees up.
3. **Click Clean.** The *Result* column shows what was cleaned and how many files were skipped because they were in use.

**Default selection** puts the ticks back the way they were.

> [!WARNING]
> Cleaning really deletes files; they don't go to the Recycle Bin. Only tick **Cookies** and **History** if you're fine signing in to websites again and losing your browser history.

> [!NOTE]
> Is a browser open? Sucking Simone asks whether it may close it, because otherwise its files can't be cleaned. In the options you can make this happen automatically.

### 3. Registry (Windows) or Leftovers (Linux)

Programs often leave references behind after they are removed. The **Registry** tab cleans those up.

1. Tick which kinds of references to check on the left. *Windows services* is off by default: only switch it on if you know what you're doing.
2. Click **Scan for issues**.
3. Review the list, untick what you want to keep, and click **Fix selected**.

Before every fix Sucking Simone makes a `.reg` backup, and by default also a system restore point. Something went wrong? Click **Restore backup...** and pick the backup.

On Linux this tab is called **Leftovers**. It finds configuration left over from removed packages, broken menu entries and shortcuts, and broken symbolic links. A backup is made there too.

### 4. Tools

Under **Tools** you'll find separate utilities, each on its own tab:

| Tab | What it does |
|---|---|
| **Uninstall** | Remove or repair programs, with a search box. On Windows also Store apps; on Linux APT, Flatpak and Snap programs. |
| **Software updates** | Finds outdated software (`winget` on Windows, APT/Flatpak/Snap on Linux). Update what you tick, or everything at once. |
| **Drivers** | An overview of your drivers, driver updates through Windows Update and a backup of all drivers. |
| **Startup** | Switch programs and tasks that start with Windows on or off. Switching off can be undone, just like in Task Manager. |
| **Context menu** | Switch items in the right-click menu of Explorer (or Nemo) on or off. |
| **Browser extensions** | View and remove extensions of Chromium browsers and Firefox. |
| **Disk analyzer** | A folder tree by size, like TreeSize. Pick a drive or folder, click **Analyze** and see right away what takes the most space. Folders and files go to the Recycle Bin with one click. The second tab shows the split by file type and the largest files. |
| **Duplicate files** | Finds duplicates by name, size, date and/or content (SHA-256). Removal goes through the Recycle Bin. |
| **System restore** | View, create and delete restore points (Windows) or Timeshift snapshots (Linux). The newest one is always protected. |
| **Drive wiper** | Securely overwrite free space, or wipe a whole drive that isn't in use. |

> [!CAUTION]
> **Drive wiper** can't be undone. Check twice which drive you pick.

### 5. Options

On the **Options** tab you set:

- **Age filter:** only delete temporary files older than 24 hours (recommended), so programs that are running now don't get confused.
- **Secure deletion:** overwrite files with zeros first. Slower, but makes recovery impossible.
- **Restore point before registry cleaning:** on by default.
- **Close apps automatically:** close open browsers and apps without asking first.
- **Language / Taal:** English or Dutch. Then click *Restart now*.
- **Exclusions:** folders and files that are never cleaned.
- **Log** and **backup folder:** see exactly what Sucking Simone did.

### ❓ FAQ

<details>
<summary><b>Is it safe?</b></summary>

What's ticked by default is safe for everyone: temporary files, caches and log files that Windows and your programs create again by themselves. *Analyze* always shows first what will go. For the registry, a backup is made before every fix.
</details>

<details>
<summary><b>Why does it ask for administrator rights?</b></summary>

Folders like `C:\Windows\Temp`, the Windows Update cache and the system part of the registry can only be cleaned with administrator rights.
</details>

<details>
<summary><b>Some files are skipped. Why?</b></summary>

Files that are in use at that moment can't be deleted. The *Result* column shows how many there are. Close the program in question and clean again, or restart your PC.
</details>

<details>
<summary><b>Whose profile is cleaned?</b></summary>

The profile of the user who starts Sucking Simone. If you sign in with a different administrator account at the UAC prompt, the profile of *that* account is cleaned.
</details>

## 🆕 What's new

### 1.1.3
- **MIT license:** free to use, modify and redistribute, as long as the license text is included.
- **Cleaner exe:** no local build paths in the embedded debug information anymore.

<details>
<summary><b>Earlier versions (1.0 – 1.1.2)</b></summary>

### 1.1.2
- **English translation fix:** the button on the *Registry* tab now reads "Restore backup..." instead of "Restoring backup...".
- **New README** with screenshots and a step-by-step guide.

### 1.1.1
- **Sharper text in the overview header:** the tagline, system info chips and status line are now drawn with ClearType.

### 1.1
- **Disk analyzer like TreeSize:** a folder tree sorted by size, with the contents of the selected folder, share bars and one-click Recycle Bin / trash.
- **New overview screen** with clickable status cards and drive usage bars.
- **Sort by column header** in every list (Windows).
- **Linux:** the package now also needs `python3-gi-cairo`; apt installs it automatically.

### 1.0
- **Windows:** rewritten from PowerShell to C# (WinForms). One exe of about 1 MB that stays responsive while scanning and cleaning.
- **Linux:** now also a `.deb` package, with a menu entry and the `suckingsimone` command.
- Both versions in English and Dutch (*Options → Language*).

</details>

## 🔐 Security and privacy

| What | How |
|---|---|
| Telemetry | None. Sucking Simone only goes online when you check for software or driver updates yourself. |
| Background | Nothing: no service, tray icon, scheduled task or automatic updater. |
| Registry fixes | A `.reg` backup before every fix, and by default a system restore point. |
| Deleting | Cleaning deletes for real; the disk analyzer and duplicate finder use the Recycle Bin. *Secure deletion* overwrites files with zeros first. |
| Settings | Windows: `%APPDATA%\SuckingSimone` (settings, log and registry backups). Linux: `~/.config/suckingsimone` and `~/.local/share/suckingsimone`. |

## 🚧 Known limitations

- **Deliberately not included:** an account, license, upgrade screens, news, offers and a background monitor.
- **Keeping cookies** and **Firefox history** are missing: they would require editing SQLite databases, which isn't possible without extra software. Firefox keeps history in the same file as your bookmarks, so that file is left alone.
- **Registry cleaning** rarely makes a PC noticeably faster. Use it mainly to clear out leftovers of removed programs.
- The Windows exe isn't code-signed yet, so SmartScreen warns the first time (see [Getting started](#-getting-started)).

## 🔨 Building from source

| Folder | Platform | Technology |
|---|---|---|
| [`windows/`](windows/) | Windows 10/11 | C# + WinForms (.NET Framework 4.8) |
| [`linux/`](linux/) | Linux Mint / Ubuntu | Python 3 + GTK3 |

**Windows** (needs the [.NET SDK](https://dotnet.microsoft.com/download) 8 or newer):

```powershell
cd windows
dotnet build -c Release
```

**Linux package:**

```bash
cd linux
python3 bouw-deb.py 1.1
```

More on the code layout, test options and files per folder is in [`windows/LEESMIJ.md`](windows/LEESMIJ.md) and [`linux/LEESMIJ.md`](linux/LEESMIJ.md) (Dutch).

## 📜 License

Sucking Simone is released under the **MIT license**. See [`LICENSE`](LICENSE) for the full text. You may use, change and redistribute the code, also commercially, as long as the license text is included. There is no warranty: use at your own risk.

---

## 🇳🇱 Nederlands

<p align="center">
  <img src="docs/readme/banner.jpg" alt="" width="100%">
</p>

**Sucking Simone** zuigt al je rommel weg: een open, bloatware-vrij alternatief voor CCleaner, voor Windows 10/11 en Linux Mint / Ubuntu. Geen account, licentie, reclame, telemetrie of achtergronddienst. Het programma volgt de taal van je systeem; wisselen kan onder **Opties → Taal**.

### 📦 Downloaden
- **Windows:** download `SuckingSimone.exe` bij [Releases](https://github.com/jmsuos/SuckingSimone/releases/latest), dubbelklik en klik bij de UAC-melding op **Ja**. Er is niets te installeren. Zie je *"Windows heeft uw pc beschermd"*? Klik op *Meer informatie* → **Toch uitvoeren**.
- **Linux:** download het `.deb`-pakket bij [release 1.1](https://github.com/jmsuos/SuckingSimone/releases/tag/v1.1), installeer met `sudo apt install ./suckingsimone_1.1_all.deb` en start het vanuit het menu als gewone gebruiker.

### 🚀 Aan de slag
1. **Overzicht:** klik op *Snelle controle uitvoeren* om rommel, opstartprogramma's, updates en het laatste herstelpunt te zien.
2. **Opschonen:** vink links aan wat weg mag, klik op *Analyseren* en daarna op *Opschonen*. Bestanden worden echt verwijderd, niet naar de prullenbak verplaatst.
3. **Register** (Windows) / **Restanten** (Linux): *Zoeken naar problemen*, lijst nakijken, *Geselecteerde oplossen*. Voor elke reparatie wordt een back-up gemaakt.
4. **Extra:** programma's verwijderen, software-updates, stuurprogramma's, opstarten, contextmenu, browserextensies, schijfanalyse, dubbele bestanden, systeemherstel en schijf wissen.
5. **Opties:** leeftijdsfilter, veilig verwijderen, herstelpunt vóór registeropschoning, uitsluitingen, logboek en taal.

Meer over de code staat in [`windows/LEESMIJ.md`](windows/LEESMIJ.md) en [`linux/LEESMIJ.md`](linux/LEESMIJ.md).

### 📜 Licentie
[MIT](LICENSE). Je mag de code gebruiken, aanpassen en verder verspreiden, zolang de licentietekst erbij blijft. Geen garantie: gebruik op eigen risico.

<div align="center">

<br>

<img src="docs/readme/logo.png" alt="" width="64">

<sub>Copyright © 2026 J.M. Suos · [MIT license](LICENSE)</sub>

</div>
