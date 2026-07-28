<#
.SYNOPSIS
    FJF.DYNAMIC.ENGINE // MSVC INTELLIGENCE CORE (VS 2022 & VS 2026)
.DESCRIPTION
    Ermittelt laufende pwsh-Infos, umgeht die fehlerhafte VsDevCmd.bat vollständig
    und injiziert die korrekten MSVC- und SDK-Umgebungsvariablen live via vswhere.exe.
.EXAMPLE
    C:\WINDOWS\system32\WindowsPowerShell\v1.0\powershell.exe -NoExit -ExecutionPolicy Bypass -File ".\msvc_init.ps1"
.NOTES 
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
.AUTHOR
    https://github.com/Mr-Luckyowl
#>

$ErrorActionPreference = 'Stop'

Clear-Host
Write-Host "=====================================================================" -ForegroundColor DarkGray
Write-Host " FJF.UDDS // ARCHITECTURE & ENGINE SELECTOR" -ForegroundColor Cyan
Write-Host "=====================================================================" -ForegroundColor DarkGray

# 1. INTERAKTIVE SELEKTION (VERSION)
Write-Host "`n[STEP 1] Wähle MSVC Compiler-Version:" -ForegroundColor White
Write-Host "  1 -> Visual Studio 2022 (v143)" -ForegroundColor Yellow
Write-Host "  2 -> Visual Studio 2026 (v145)" -ForegroundColor Yellow
$vsChoice = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown').Character

# 2. COMPILER-DISCOVERY VIA MS-VSWHERE (REGISTRY-FREE & ALLGEMEINGÜLTIG)
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"

if (-not (Test-Path $vswhere)) {
    Write-Host "`n[ERROR] Microsoft vswhere.exe wurde nicht gefunden! Installer korrupt?" -ForegroundColor Red
    return
}

# Live-Scan der exakten Installationspfade unabhängig vom Laufwerk (Unterstützt C:\, E:\, etc.)
if ($vsChoice -eq '2') {
    $vsInstallPath = & $vswhere -version '[18.0,19.0)' -property installationPath
    $vsName = 'MSVC 2026 (v145)'
    $vsVersionFilter = '[18.0,19.0)'
} else {
    $vsInstallPath = & $vswhere -version '[17.0,18.0)' -property installationPath
    $vsName = 'MSVC 2022 (v143)'
    $vsVersionFilter = '[17.0,18.0)'
}

if (-not $vsInstallPath) {
    Write-Host "`n[ERROR] $vsName wurde auf diesem System nicht gefunden!" -ForegroundColor Red
    return
}

# 3. INTERAKTIVE SELEKTION (ARCHITEKTUR)
# BEHOBEN: Syntaxfehler bei der String-Ausgabe behoben
Write-Host "`n[STEP 2] Wähle Ziel-Architektur für $vsName :" -ForegroundColor White
Write-Host "  1 -> x64 (Native 64-Bit Compiler)" -ForegroundColor Yellow
Write-Host "  2 -> x86 (Cross-Compiler Hostx64\x86)" -ForegroundColor Yellow
$archChoice = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown').Character

$arch = if ($archChoice -eq '2') { 'x86' } else { 'x64' }
$hostArch = if ($archChoice -eq '2') { 'Hostx64\x86' } else { 'Hostx64\x64' }

# 4. AUTOMATISCHE DISCOVERY (SDK & COMPILER REVISION)
$msvcRoot = Join-Path $vsInstallPath "VC\Tools\MSVC"
if (-not (Test-Path $msvcRoot)) {
    Write-Host "`n[ERROR] MSVC Tools-Verzeichnis nicht gefunden unter: $msvcRoot" -ForegroundColor Red
    return
}
$v = (Get-ChildItem $msvcRoot | Sort-Object Name -Descending | Select-Object -First 1).Name
$vsPath = Join-Path $msvcRoot $v

# BEHOBEN: Windows SDK Pfad dynamisch aus der Registry auslesen statt C:\ aufzuzwingen
$sdkRegistry = Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows Kits\Installed Roots" -ErrorAction SilentlyContinue
if (-not $sdkRegistry.KitsRoot10) {
    Write-Host "`n[ERROR] Windows 10/11 SDK Pfad konnte nicht in der Registry ermittelt werden!" -ForegroundColor Red
    return
}
$sdkFolder = Join-Path $sdkRegistry.KitsRoot10 "Include\"

if (-not (Test-Path $sdkFolder)) {
    Write-Host "`n[ERROR] Windows 10/11 SDK Include-Verzeichnis existiert nicht!" -ForegroundColor Red
    return
}
$sdkList = Get-ChildItem $sdkFolder | Where-Object { $_.Name -like '10.*' } | Sort-Object Name -Descending

Write-Host "`n[STEP 3] Verfügbare Windows SDKs erkannt. Wähle Target:" -ForegroundColor White
for ($i = 0; $i -lt $sdkList.Count; $i++) {
    Write-Host ("  {0} -> Windows SDK {1}" -f ($i + 1), $sdkList[$i].Name) -ForegroundColor Yellow
}
$sdkChoice = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown').Character

$sdkIndex = -1
$isNumber = [int]::TryParse([string]$sdkChoice, [ref]$sdkIndex)
$sdkIndex = $sdkIndex - 1

# BEHOBEN: Verhindert Array-Injektion bei fehlerhafter Eingabe (wählt bei Fehler strikt das erste/neueste Element)
$sdk = if ($isNumber -and $sdkIndex -ge 0 -and $sdkIndex -lt $sdkList.Count) { $sdkList[$sdkIndex].Name } else { $sdkList[0].Name }

# DYNAMISCHE MSBUILD-ERMITTLUNG: Findet msbuild.exe live auf jedem Laufwerk passend zur VS-Wahl
$msbuildBin = & $vswhere -version $vsVersionFilter -find MSBuild\**\Bin\MSBuild.exe | Select-Object -First 1
$msbuildPath = if ($msbuildBin) { Split-Path $msbuildBin -Parent } else { Join-Path $vsInstallPath "MSBuild\Current\Bin" }

# 5. INJEKTION DER UMGEBUNGSVARIABLEN (DYNAMIC MATRIX)
# NEU: $msbuildPath wurde hier erfolgreich in den PATH integriert
$env:PATH = "$vsPath\bin\$hostArch;$msbuildPath;$($sdkRegistry.KitsRoot10)bin\$sdk\$arch;" + $env:PATH

$env:INCLUDE = "$vsPath\include;" +
               "$($sdkRegistry.KitsRoot10)Include\$sdk\ucrt;" +
               "$($sdkRegistry.KitsRoot10)Include\$sdk\um;" +
               "$($sdkRegistry.KitsRoot10)Include\$sdk\shared;"

$env:LIB = "$vsPath\lib\$arch;" +
           "$($sdkRegistry.KitsRoot10)Lib\$sdk\ucrt\$arch;" +
           "$($sdkRegistry.KitsRoot10)Lib\$sdk\um\$arch;"

# 6. HIGH-FINESSE STATUS DASHBOARD
Clear-Host
Write-Host "=====================================================================" -ForegroundColor DarkGray
Write-Host " >>> FJF.UDDS MATRIX ENGINE DEPLOYED COMPLIANT <<<" -ForegroundColor Green
Write-Host "=====================================================================" -ForegroundColor DarkGray
Write-Host ("   ENGINE:    {0} ({1})" -f $vsName, $v) -ForegroundColor Gray
Write-Host ("   ARCH:      {0} (via {1})" -f $arch.ToUpper(), $hostArch) -ForegroundColor Gray
Write-Host ("   WIN SDK:   {0}" -f $sdk) -ForegroundColor Gray
Write-Host "=====================================================================" -ForegroundColor DarkGray

# 7. WORKSPACE LOCATION (Dynamische Kaskade für maximale Allgemeingültigkeit)
$targetWorkspace = $null

# Priorität 1: Ein 'Dev'-Ordner auf dem aktuellen Systemlaufwerk (z. B. C:\Dev)
$systemDev = Join-Path (Split-Path $env:SystemDrive -Qualifier) "Dev"
# Priorität 2: Festes Entwickler-Verzeichnis auf D:\Dev
$dDev = "D:\Dev"
# Priorität 3: Standard Benutzer-Repository
$userRepos = Join-Path $env:USERPROFILE "source\repos"

if (Test-Path $systemDev) {
    $targetWorkspace = $systemDev
} elseif (Test-Path $dDev) {
    $targetWorkspace = $dDev
} elseif (Test-Path $userRepos) {
    $targetWorkspace = $userRepos
}

# Falls einer der Ordner existiert, dorthin wechseln
if ($targetWorkspace) {
    Set-Location $targetWorkspace
}