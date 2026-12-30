<div align="center">

<img src="docs/logo.svg" alt="MG Toolkit logo" width="96" height="96">

# MG Toolkit

**MG Toolkit collects cleaning, speed, repair and diagnostic tools for Windows in a single `.bat` file. It has a graphical window, a text console and a guided mode for common problems. Each tool shows what it will change before it runs, and most changes can be undone.**

<br>

**English** &nbsp;·&nbsp; [Manual (Spanish)](MANUAL.md) &nbsp;·&nbsp; [Changelog](CHANGELOG.md) &nbsp;·&nbsp; [Security](SECURITY.md)

<br>

<p align="center">
  <img src="docs/captura-gui.png" alt="MG Toolkit main window" width="900">
</p>

<table>
  <tr>
    <td align="center" valign="top" width="25%"><b>Window</b><br><sub>Sections, search and buttons. Preview any tool before it changes anything.</sub></td>
    <td align="center" valign="top" width="25%"><b>Guided mode</b><br><sub>Pick your problem and follow it step by step, with each step explained first.</sub></td>
    <td align="center" valign="top" width="25%"><b>Text console</b><br><sub>The numbered menu from earlier versions, for people who prefer it.</sub></td>
    <td align="center" valign="top" width="25%"><b>One tool</b><br><sub>Run a single option from a script and get the exit result back.</sub></td>
  </tr>
</table>

</div>

<br>

## How to install

MG Toolkit is a single file. It needs no installer and does not change your PowerShell execution policy.

<table>
  <tr>
    <td width="33%" valign="top"><a href="#option-1--download-the-zip"><b>1 · Download the ZIP</b></a><br><sub>For most people. Download the folder and double-click the file.</sub></td>
    <td width="33%" valign="top"><a href="#option-2--clone-the-repository"><b>2 · Clone the repository</b></a><br><sub>For people who use Git and want updates with one command.</sub></td>
    <td width="33%" valign="top"><a href="#option-3--other-ways-to-open-it"><b>3 · Other ways to open it</b></a><br><sub>Text console, one tool or preview mode, from the command line.</sub></td>
  </tr>
</table>

<br>

> [!IMPORTANT]
> Accept the administrator prompt when it appears. Most tools need administrator rights, and the window asks for them at startup.

### Option 1 · Download the ZIP

1. On the repository page, click **Code**, then **Download ZIP**, and extract it.
2. Double-click `MG Toolkit.bat` and accept the administrator prompt.

### Option 2 · Clone the repository

```bat
git clone https://github.com/Matthew-Garay/MG-Toolkit.git
```

Then double-click `MG Toolkit.bat` inside the folder.

### Option 3 · Other ways to open it

Open a command prompt in the folder and use one of these:

| Mode | Command | What it does |
|---|---|---|
| Window (default) | `"MG Toolkit.bat"` | Sections, search, guided mode, and buttons to run a tool or preview it |
| Text console | `"MG Toolkit.bat" --consola` | The numbered menu, as in earlier versions |
| One tool | `"MG Toolkit.bat" --opcion 5` | Runs one option and closes; useful in scripts |
| Preview | `"MG Toolkit.bat" --dry-run` | Shows what would change without changing anything (also works with `--opcion`) |

The window and the console are independent: running a tool from the window does not open the console menu.

Press **Ctrl+C** in the console to cancel a running task.

## Guided mode

Guided mode is in the window, under **Modo guiado**. Choose the problem you have and it walks you through the steps one at a time:

- **My PC is slow**, **I am running out of disk space**, **I think I have a virus**, **There is no internet or it is very slow**, **Windows or programs fail**, and **I only want to check, without changing anything**.
- Each step explains what it does before it runs. You can run it, test it without changing anything, or skip it.

## Requirements

| Requirement | Details |
|---|---|
| **Windows 10** | Tested on Windows 10 Pro (build 19045). Windows 11 and older versions have not been tested yet. |
| **Administrator account** | Most tools need it. The window asks for permission at startup. |
| **PowerShell** | Ships with Windows. No extra software is needed. |
| **Internet** | Only for Windows Update, installing programs and updating the antivirus. |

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
<summary><b>Do I need administrator rights?</b></summary>

Yes, for most tools. The window asks for permission when it starts. Some tools only read information and work without it, but MG Toolkit does not check that for each one.

</details>

<details>
<summary><b>Can I see what it will do before changing anything?</b></summary>

Yes. Use the preview button in the window, or start the file with `--dry-run`. Nothing is changed in preview mode.

</details>

<details>
<summary><b>How do I undo a change?</b></summary>

Run option **21** (Undo). It restores what was saved before the change. The "What cannot be undone" section above lists what it cannot restore.

</details>

<details>
<summary><b>Where are the reports saved?</b></summary>

On the Desktop, in `MG Toolkit - Informes` (option **87**).

</details>

<details>
<summary><b>Does it work on Windows 7, 8 or 8.1?</b></summary>

Not verified. The script has some code paths for older Windows versions, but they have not been tested, so this README does not claim support for them.

</details>

## Project structure

```text
MG-Toolkit/
├── MG Toolkit.bat        the program: window, console and tools in one file
├── MANUAL.md             manual of every option (Spanish)
├── CHANGELOG.md          version history
├── SECURITY.md           how to report problems
├── CONTRIBUTING.md       how to propose changes and run the tests
├── LICENSE               MIT license
├── docs/                 screenshot, logo and design notes
├── tests/                automated tests (run with Run-Tests.ps1)
└── .github/workflows/    checks that run on every change
```

## Contact

- GitHub: [@Matthew-Garay](https://github.com/Matthew-Garay)
- Issues: [github.com/Matthew-Garay/MG-Toolkit/issues](https://github.com/Matthew-Garay/MG-Toolkit/issues)

<br>

---

<div align="center">

<sub><b>MG Toolkit</b> &nbsp;·&nbsp; Version 2.5.0 &nbsp;·&nbsp; MIT License &nbsp;·&nbsp; Created by Matthew Garay</sub>

</div>
