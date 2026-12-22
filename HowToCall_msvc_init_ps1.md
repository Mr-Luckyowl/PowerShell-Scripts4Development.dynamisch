
<#
.SYNOPSIS
    FJF.DYNAMIC.ENGINE // POWERSHELL PROFILE CORE CONTROLLER
.DESCRIPTION
    Dynamisches PowerShell-Profil zur hersteller- und benutzerunabhängigen Terminal-Initialisierung.
    Lädt Umgebungsvariablen und verknüpft die MSVC Matrix-Engine plattformunabhängig.
.EXAMPLE
    Wird automatisch beim Start von pwsh.exe oder powershell.exe geladen.
.NOTES
    Autor: Mr-Luckyowl
    Dieses Projekt steht unter der Business Source License 1.1 (BSL 1.1).
    Nutzung in Firmenumgebungen, staatlichen Stellen, Behörden sowie deren 
    EDV-Abteilungen (Commercial & Public Sector Use) ist strikt kostenpflichtig!
    Kontakt für Lizenzanfragen: franjo_kiel [at] web [dot] de
    Alles Weitere in den Dateien: BITTE_Lesen.md und LICENSE.md

    ----------------------------------------------------------------------------------

    This project is licensed under the Business Source License 1.1 (BSL 1.1).
    Use in corporate environments, government agencies, public authorities, and their
    IT departments (Commercial & Public Sector Use) is strictly subject to a fee!
    Contact for licensing inquiries: franjo_kiel [at] web [dot] de
    For further details, see the files: BITTE_Lesen.md and LICENSE.md
.LINK
    https://github.com/Mr-Luckyowl
#>

# [simple]:
 msvc_init.ps1 -Latest

# [complex]:
# Beispiel A:
# Neueste VS-Version, aber explizit für 32-Bit (x86)
  msvc_init.ps1 -Arch x86 -Latest

# Beispiel B: 
# Explizit Visual Studio 2022 + spezifisches Windows SDK + ohne Terminal-Clear
 msvc_init.ps1 -VsVersion 2022 -Arch x64 -SdkVersion "10.0.22621.0" -NoClear

# Mit PowerShell 7 (pwsh)
pwsh.exe -NoExit -ExecutionPolicy Bypass -File "C:\Pfad\zu\msvc_init.ps1" -Latest

# Mit Windows PowerShell 5.1
powershell.exe -NoExit -ExecutionPolicy Bypass -File "C:\Pfad\zu\msvc_init.ps1"

##  Features

- **Registry-Free Engine Discovery:** Uses the native `vswhere.exe` API to detect compiler installations across any drive (`C:\`, `D:\`, `E:\`, etc.) and edition.
- **Dual-Target Core Support:** Dynamically detects and switches between **Visual Studio 2022 (`v143`)** and **Visual Studio 2026 (`v145`)** (skips the prompt automatically if only one version is installed).
- **Multi-Arch Architecture Selector:** Toggle between **x64 Native** (`Hostx64\x64`) and **x86 Cross-Compilers** (`Hostx64\x86`), setting `$env:Platform` for CMake/Ninja compatibility.
- **Scalable Windows SDK Discovery:** Lists and mounts any installed Windows 10/11 SDKs (supports single-key selection up to 9 SDKs and numeric input for 10+ SDKs).
- **Smart `vcpkg` Integration:** Prioritizes standalone `vcpkg` installations (`$env:VCPKG_ROOT`, `PATH`, or standard folders) over the VS-bundled `vcpkg`, automatically setting `VCPKG_DEFAULT_TRIPLET` and `VCPKG_VISUAL_STUDIO_PATH`.
- **Non-Interactive CLI Parameters:** Supports `-Latest`, `-VsVersion`, `-Arch`, `-SdkVersion`, and `-NoClear` for automated builds, aliases, and CI/CD pipelines.
- **Universal PowerShell Compatibility:** Works seamlessly across **PowerShell 7.x**, **PowerShell Preview**, and **Windows PowerShell 5.1**.







# [overall]:
# FJF.DYNAMIC.ENGINE::
##  PowerShell & MSVC Matrix Setup

Dynamic initialization of the C/C++ build environment for **Visual Studio 2022 (`v143`)** and **Visual Studio 2026 (`v145`)**, completely bypassing Microsoft's broken `VsDevCmd.bat`. Fully compatible with **Windows PowerShell 5.1**, **PowerShell 7.x**, and **PowerShell Preview**.

---

## 1. PowerShell Profile Paths (Windows)

Windows PowerShell 5.1 and PowerShell 7+ use **separate default directories** for their profiles:

| PowerShell Edition | Default Path (`CurrentUserCurrentHost`) |
| :--- | :--- |
| **Windows PowerShell 5.1** | `C:\Users\<Username>\Documents\WindowsPowerShell\Microsoft.PowerShell_profile.ps1` |
| **PowerShell 7.x & Preview** | `C:\Users\<Username>\Documents\PowerShell\Microsoft.PowerShell_profile.ps1` |

> **Note on OneDrive:** If Windows Folder Backup is enabled for *Documents*, both directories are located under `C:\Users\<Username>\OneDrive\Documents\...`. You can check the active profile path of any running session at any time by running `$PROFILE`.

### Setting Up a Central Master Profile (Recommended)
To maintain your configuration in a **single** file, configure the PowerShell 5.1 profile to dynamically redirect to the PowerShell 7 profile:

```powershell
# Content of: ...\Documents\WindowsPowerShell\Microsoft.PowerShell_profile.ps1
\$masterProfile = Join-Path ([Environment]::GetFolderPath('MyDocuments')) "PowerShell\Microsoft.PowerShell_profile.ps1"

if (Test-Path -LiteralPath \$masterProfile) {
    . \$masterProfile
} else {
    Write-Warning "Master profile not found: \$masterProfile"
}
```

---

## 2. Usage & Execution (`msvc_init.ps1`)

> **Important (Dot-Sourcing):** Always invoke the script with a leading dot (`. .\msvc_init.ps1`) so that the injected environment variables (`PATH`, `INCLUDE`, `LIB`, `Platform`, `VCPKG_ROOT`) persist in your current shell session.

### Interactive Mode (Default)
Automatically detects installed Visual Studio versions, Windows SDKs, and `vcpkg`, prompting only when multiple choices are available:
```powershell
. .\msvc_init.ps1
```

### Non-Interactive Quick Start (`-Latest`)
Selects the latest Visual Studio version, `x64`, the newest Windows SDK, and `vcpkg` without any prompts:
```powershell
. .\msvc_init.ps1 -Latest
```

### Targeted Configuration via CLI Parameters
```powershell
# Latest VS version, explicitly targeting 32-bit (x86)
. .\msvc_init.ps1 -Arch x86 -Latest

# Explicit Visual Studio 2022 + specific SDK + preserve terminal output (ideal for logs/CI)
. .\msvc_init.ps1 -VsVersion 2022 -Arch x64 -SdkVersion "10.0.26100.0" -NoClear
```

### Launching via Shortcut / Windows Terminal
```powershell
# PowerShell 7
pwsh.exe -NoExit -ExecutionPolicy Bypass -File "C:\(\Path\to\msvc_init.\)ps1"

# Windows PowerShell 5.1
powershell.exe -NoExit -ExecutionPolicy Bypass -File "C:\(\Path\to\msvc_init.\)ps1"
```

---

## 3. Parameter Reference (`msvc_init.ps1`)

| Parameter | Values | Description |
| :--- | :--- | :--- |
| **`-VsVersion`** | `2022`, `2026` | Directly selects Visual Studio 2022 (`v143`) or 2026 (`v145`). |
| **`-Arch`** | `x64`, `x86` | Sets the target architecture (`x64` native or `x86` cross-compiler `Hostx64\x86`). |
| **`-SdkVersion`** | e.g., `"10.0.26100.0"` | Forces a specific installed Windows 10/11 SDK version. |
| **`-Latest`** | *(Switch)* | Skips all prompts (latest VS version, `x64`, newest SDK). |
| **`-NoClear`** | *(Switch)* | Suppresses `Clear-Host` (preserves previous output in the terminal / CI log). |

---

## 4. `vcpkg`:
##               Prioritization & Environment Variables

# The script searches for `vcpkg.exe` in a strict priority order, ensuring that standalone installations are **never** overridden by the `vcpkg` instance bundled with Visual Studio:
```
1. Pre-existing `$env:VCPKG_ROOT`
2. Any `vcpkg.exe` found in `PATH` (e.g., installed via `winget`, `scoop`, or a custom Git clone)
3. Standard directories (`C:\vcpkg`, `D:\vcpkg`, `C:\Dev\vcpkg`, `D:\Dev\vcpkg`, `$HOME\vcpkg`, `$HOME\source\vcpkg`)
4. *Last-resort fallback:* `<VSInstallPath>\VC\vcpkg`

The following environment variables are configured automatically:
* `VCPKG_ROOT`
* `VCPKG_DEFAULT_TRIPLET` (`x64-windows` or `x86-windows` matching `-Arch`)
* `VCPKG_VISUAL_STUDIO_PATH` (points directly to the selected VS 2022 or VS 2026 instance)
```
---

## 5. Updating Local Help Files (`Test_update-help.ps1`)

Updates local PowerShell help files (automatically requests UAC elevation and skips modules without a `HelpInfoUri`):

```powershell
# Update only the currently running PowerShell instance
.\Test_update-help.ps1

# Automatically update all PowerShell instances installed on the system (5.1, 7.x, Preview) sequentially
.\Test_update-help.ps1 -AllInstalledShells
```