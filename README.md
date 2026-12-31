<div align="center">

<img src="docs/logo.svg" alt="MG Toolkit logo" width="96">

# MG Toolkit

**Cleaning, repair and diagnostics for Windows in a single <code>.bat</code> file.**

Windows 10 &nbsp;·&nbsp; Window and console modes &nbsp;·&nbsp; Nothing to install &nbsp;·&nbsp; MIT License

</div>

<br>

MG Toolkit collects the checks a support technician runs on a PC: cleaning, speed, Windows repair, malware and leftover software, backup, updates and diagnostics. Each tool shows what it will change before it runs, and most changes can be undone.

![MG Toolkit main window](docs/captura-gui.png)

## How to install

MG Toolkit is a single file and needs no installer. `MG Toolkit - Consola.bat` is an optional shortcut that opens the text menu.

**Option 1: download the ZIP (recommended)**

1. On this page, click **Code**, then **Download ZIP**, and extract it.
2. Double-click `MG Toolkit.bat` and accept the administrator prompt.

**Option 2: clone the repository**

```bat
git clone https://github.com/Matthew-Garay/MG-Toolkit.git
```

Then double-click `MG Toolkit.bat` inside the folder.

**Other ways to open it**

| Mode | How to start | What it does |
|---|---|---|
| Window (default) | Double-click `MG Toolkit.bat` | Sections, search, guided mode, and buttons to run a tool or preview it without changes |
| Text console | Double-click `MG Toolkit - Consola.bat`, or run `"MG Toolkit.bat" --consola` | The numbered menu; type a number, or a word to search (*disco*, *virus*) |
| One tool | `"MG Toolkit.bat" --opcion 5` | Runs one option and closes; useful in scripts |
| Preview | `"MG Toolkit.bat" --dry-run` | Shows what would change without changing anything (also works with `--opcion`) |

Press **Ctrl+C** in the console to cancel a running task.

> MG Toolkit does not change your PowerShell execution policy and does not install anything on its own.

## Guided mode

Guided mode is in the **Modo guiado** entry of the window's left menu. Choose the problem you have, and it walks you through the steps one at a time:

- **My PC is slow**, **I am running out of disk space**, **I think I have a virus**, **There is no internet or it is very slow**, **Windows or programs fail**, and **I only want to check, without changing anything**.
- Each step explains what it does before it runs. You can run it, test it without changing anything, or skip it.

Tools run inside the window and do not open the console menu. The text console (`--consola`) stays available and works on its own.

## Requirements

<table>
  <tr>
    <td align="center" valign="top" width="56"><img src="assets/requirements/windows.svg" alt="" width="40" height="40"></td>
    <td valign="top"><b>Windows 10</b><br><sub>Tested on Windows 10 Pro (build 19045). Windows 11 and older versions have not been tested yet.</sub></td>
  </tr>
  <tr>
    <td align="center" valign="top" width="56"><img src="assets/requirements/admin.svg" alt="" width="40" height="40"></td>
    <td valign="top"><b>Administrator account</b><br><sub>Most tools need it. The program asks for permission when it starts.</sub></td>
  </tr>
  <tr>
    <td align="center" valign="top" width="56"><img src="assets/requirements/powershell.svg" alt="" width="40" height="40"></td>
    <td valign="top"><b>PowerShell</b><br><sub>Included with Windows. There is nothing else to install.</sub></td>
  </tr>
  <tr>
    <td align="center" valign="top" width="56"><img src="assets/requirements/network.svg" alt="" width="40" height="40"></td>
    <td valign="top"><b>Internet connection</b><br><sub>Only for Windows Update, installing programs and antivirus updates.</sub></td>
  </tr>
</table>

## What's included

The window groups the tools into sections. The full list and what each option does is in the [manual](MANUAL.md) (in Spanish).

| Section | Summary |
|---|---|
| **Hacer todo** | Full maintenance in one run, or a step-by-step run where you approve each change |
| **Limpieza** | Temporary files, Windows disk cleanup, browser caches, large files and duplicates |
| **Velocidad** | Startup programs, services and the settings that slow the PC, with a before/after check |
| **Acelerar y diagnosticar** | Detects what slows the PC and applies only the changes that fit it; disk tests and a 0–100 report |
| **Actualizar e instalar** | Windows Update, drivers and programs through winget |
| **Red e internet** | Connection tests, DNS, shared folders and saved Wi-Fi profiles |
| **Seguridad y respaldo** | Antivirus scans, malware and unwanted-software checks, restore point, file backup |
| **Reparación** | DISM and SFC, disk check, Windows Update and printer repair |
| **Información** | Hardware details, disk health, temperatures, battery and Windows activation |
| **Técnico** | Scheduled weekly maintenance, migration to another PC and a service report |
| **Otros** | Preview mode, reports folder and the manual |

## Security

MG Toolkit changes system settings, so read this before you run it.

**What it changes**

- Registry values, Windows services and scheduled tasks, depending on the option you run.
- Temporary files, Windows caches and, when you ask for it, installed programs.
- Optionally, a weekly scheduled task that runs maintenance without opening the window.

**What you can undo**

- Speed and privacy settings that MG Toolkit saves before changing: the original value is kept, and option **21** restores it.
- Startup programs that were turned off, and Windows services whose startup type was changed.
- Malware and unwanted-software findings are turned off, not deleted, so they can be turned back on.

**What cannot be undone**

- Files deleted from temporary folders and caches.
- Programs uninstalled.
- Power-plan and visual-effect changes made by some options: they are not saved before changing yet, so option **21** restores fixed Windows defaults for them instead of your previous values.

**Built-in limits**

- Sensitive actions (network, firewall, restarts, uninstalling, removing `Windows.old`) always ask first, even if you choose "yes to all".
- Temporary files are removed only when they are more than one day old.
- The file backup only copies; it never deletes or moves.
- Wi-Fi passwords are not written to the activity log.
- Browser and Adobe/Java/Zoom updaters are never turned off.

See [SECURITY.md](SECURITY.md) to report a problem.

## FAQ

<details>
<summary><strong>Do I need administrator rights?</strong></summary>

Yes, for most tools. The window asks for permission when it starts. Some tools only read information and work without it, but MG Toolkit does not check that for each one.
</details>

<details>
<summary><strong>Can I see what it will do before changing anything?</strong></summary>

Yes. Use the preview button in the window, or start the file with `--dry-run`. Nothing is changed in preview mode.
</details>

<details>
<summary><strong>How do I undo a change?</strong></summary>

Run option **21** (Undo). It restores what was saved before the change. The "What cannot be undone" section above lists what it cannot restore.
</details>

<details>
<summary><strong>Where are the reports saved?</strong></summary>

On the Desktop, in `MG Toolkit - Informes` (option **87**).
</details>

<details>
<summary><strong>Does it work on Windows 7, 8 or 8.1?</strong></summary>

Not verified. The script has some code paths for older Windows versions, but they have not been tested, so this README does not claim support for them.
</details>

## Project structure

```
MG Toolkit.bat          The program: window, console and tools in one file (PowerShell inside a batch file)
MG Toolkit - Consola.bat  Shortcut that opens the text menu instead of the window
MANUAL.md               Manual of every option (Spanish)
CHANGELOG.md            Version history
SECURITY.md             How to report problems
CONTRIBUTING.md         How to propose changes and run the tests
LICENSE                 MIT license
docs/                   Screenshots and design notes
tests/                  Automated tests (run with Run-Tests.ps1)
.github/workflows/      Checks that run on every change
```

## Contact

<div align="center">

<a href="https://github.com/Matthew-Garay" title="GitHub"><img src="assets/contact/github.svg" alt="GitHub" width="52" height="52"></a>&nbsp;&nbsp;&nbsp;&nbsp;<a href="https://www.linkedin.com/in/matthewgarayperez/" title="LinkedIn"><img src="assets/contact/linkedin.svg" alt="LinkedIn" width="52" height="52"></a>&nbsp;&nbsp;&nbsp;&nbsp;<a href="mailto:1911.garay.perez@gmail.com" title="Gmail"><img src="assets/contact/gmail.svg" alt="Gmail" width="52" height="52"></a>

</div>

<br>

---

<div align="center">

<sub><b>MG Toolkit</b> &nbsp;·&nbsp; Version 2.7.0 &nbsp;·&nbsp; <a href="LICENSE">MIT License</a></sub><br>
<sub>Found a problem? <a href="https://github.com/Matthew-Garay/MG-Toolkit/issues">Open an issue</a>.</sub>

</div>
