<#
.SYNOPSIS
   FJF.DYNAMIC.ENGINE // Multi-Core MSVC 2022 Performance & Build Pipeline
.DESCRIPTION
   Forced multi-core compiler execution and isolated .NET SDK environment purging.
   Dynamically resolves any .NET SDK version from 6.0 to 10.0 and enforces Visual Studio 2022.
.PARAMETER TargetDotNetVersion
   The .NET Major/Minor version to enforce for the build pipeline (e.g., "6.0", "8.0", "9.0", "10.0").
.LICENSE
   Licensed under the Business Source License 1.1 (BSL 1.1) until July 22, 2037.
   Change License after Change Date: Apache License 2.0 / MIT License.
.PRICING
   - Private / Non-Commercial Use: 100% FREE forever.
   - SMB (Up to 100 employees): $5.00 USD per developer.
   - Enterprises & Public Sector (101+ employees / Gov): $1,500,000.00 USD flat-rate.
   Commercial deployment without verified payment constitutes direct copyright infringement.
.COPYRIGHT
   Copyright (c) 2026 luckyowl. All rights reserved under German/EU jurisdiction.
#>

param (
    [ValidateSet("6.0", "7.0", "8.0", "9.0", "10.0")]
    [string]$TargetDotNetVersion = "9.0"
)

#requires -Version 7.4
#requires -PSEdition Core

$Stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

$ScriptDir  = $PSScriptRoot
$LogPath    = Join-Path $ScriptDir "build_log-2026.txt"
$JsonPath   = Join-Path $ScriptDir "build_report-2026.json"

# 1. DYNAMISCHE ERMITTLUNG DER GLOBALEN .NET INSTALLATION
$sdkRegistry = Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP" -ErrorAction SilentlyContinue
$DotNetRoot = "C:\Program Files\dotnet"
if (-not (Test-Path $sdkRegistry)) {
    $envDotNet = Get-Command dotnet -ErrorAction SilentlyContinue
    if ($envDotNet) {
        $DotNetRoot = Split-Path (Split-Path $envDotNet.Path -Parent) -Parent
    }
}

$GlobalDotNet = Join-Path $DotNetRoot "dotnet.exe"
if (-not (Test-Path $GlobalDotNet)) {
    Write-Error "CRITICAL ERROR: Global .NET SDK path could not be resolved!"
    $Stopwatch.Stop()
    Exit
}

# 2. DYNAMISCHE AUFLOESUNG DER GEWUENSCHTEN .NET SDK REVISION
$SdkBaseDir = Join-Path $DotNetRoot "sdk"
if (-not (Test-Path $SdkBaseDir)) {
    Write-Error "CRITICAL ERROR: .NET SDK directory does not exist at $SdkBaseDir"
    $Stopwatch.Stop()
    Exit
}

$DetectedSdk = Get-ChildItem $SdkBaseDir | 
    Where-Object { $_.PSIsContainer -and $_.Name -like "$TargetDotNetVersion*" } | 
    Sort-Object Name -Descending | 
    Select-Object -First 1

if ($null -eq $DetectedSdk) {
    Write-Error "CRITICAL ERROR: Enforced .NET SDK Version $TargetDotNetVersion is not installed on this machine!"
    $Stopwatch.Stop()
    Exit
}

$SdkVersion = $DetectedSdk.Name

# 3. GEZIELTE VISUAL STUDIO 2022 LOKALISIERUNG VIA VSWHERE
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
if (-not (Test-Path $vswhere)) {
    Write-Error "CRITICAL ERROR: Microsoft vswhere.exe not found! Visual Studio installer corrupt?" -ForegroundColor Red
    $Stopwatch.Stop()
    Exit
}

# Erzwingt die Suche im Versionsbereich 18...19 von Visual Studio 2026
$vsInstallPath = & $vswhere -version '[18.0,19.0)' -latest -property installationPath
if (-not $vsInstallPath) {
    Write-Error "CRITICAL ERROR: Visual Studio 2026 installation was not detected on this system!"
    $Stopwatch.Stop()
    Exit
}
$DevEnvPath = Join-Path $vsInstallPath "Common7\IDE\devenv.com"

# 4. INJEKTION DER MULTI-CORE & SDK VARIABLEN (DYNAMIC MATRIX)
$env:BuildPassReferences = "true"
$env:CL_MP = "true"
$env:EnforceProcessCountAcrossBuilds = "true"
$env:MSBuildUseMultiToolTask = "true"

# Isoliert die Umgebung von lokalen Benutzer-SDKs aus AppData
$env:PATH = ($env:PATH -split ';' | Where-Object { $_ -notlike "*AppData\Local\dotnet*" }) -join ';'

# Erzwingt die dynamisch ermittelte .NET Version fuer MSBuild
$env:DOTNET_MSBUILD_SDK_RESOLVER_SDKS_DIR = Join-Path $SdkBaseDir $SdkVersion
$env:MSBuildSDKsPath = Join-Path $SdkBaseDir "$SdkVersion\Sdks"

# Stellt sicher, dass das korrekte globale dotnet-Verzeichnis im Pfad priorisiert ist
if (($env:PATH -split ';') -notcontains $DotNetRoot) {
    $env:PATH = "$DotNetRoot;$env:PATH"
}

# 5. EXECUTE BUILD PROCESS WITH VS 2022
Start-Process -FilePath $DevEnvPath -ArgumentList "`"OpenConsole.slnx`" /Build `"Release|x64`" /Out `"$LogPath`"" -WorkingDirectory $ScriptDir -NoNewWindow -Wait

$Stopwatch.Stop()
$ElapsedTime = $Stopwatch.Elapsed

# 6. LOG EVALUATION & REPORTING
$Errors = [System.Collections.Generic.List[string]]::new()
$Warnings = [System.Collections.Generic.List[string]]::new()

if (Test-Path $LogPath) {
   $Reader = $null
   try {
      $Reader = [System.IO.StreamReader]::new($LogPath)
      while ($true) {
         $line = $Reader.ReadLine()
         if ($null -eq $line) {
            break 
         }
         $trimmedLine = $line.Trim()
         if ($trimmedLine -match "error") {
            $Errors.Add($trimmedLine)
         }
         elseif ($trimmedLine -match "warning") {
            $Warnings.Add($trimmedLine)
         }
      }
   }
   finally {
      if ($null -ne $Reader) {
         $Reader.Close()
         $Reader.Dispose()
      }
   }   
}

# Generiert den dynamischen Report-Inhalt
$ReportObject = [pscustomobject]@{
   Timestamp       = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
   Project         = "OpenConsole.slnx"
   Configuration   = "Release"
   Platform        = "x64"
   EnforcedDotNet  = $SdkVersion
   CompilerEngine  = "Visual Studio 2026"
   Duration        = "$($ElapsedTime.Minutes)m $($ElapsedTime.Seconds)s"
   Status          = if ($Errors.Count -eq 0) { "Success" } else { "Failed" }
   ErrorCount      = $Errors.Count
   WarningCount    = $Warnings.Count
   Errors          = [string[]]$Errors
   Warnings        = [string[]]$Warnings
}

$JsonString = $ReportObject | ConvertTo-Json -Depth 4
Set-Content -Path $JsonPath -Value $JsonString -Encoding utf8 -Force 

# 7. CONSOLE DASHBOARD OUTPUT
Write-Host "----------------------------------------" -ForegroundColor Gray
Write-Host "Prozess beendet!" -ForegroundColor Green
Write-Host "Engine: Visual Studio 2026" -ForegroundColor Gray
Write-Host "Erzwungene Version: .NET $SdkVersion" -ForegroundColor Cyan
Write-Host "Dauer: $($ElapsedTime.Minutes) Minuten, $($ElapsedTime.Seconds) Sekunden" -ForegroundColor Yellow
Write-Host "JSON-Report generiert: $JsonPath" -ForegroundColor Magenta
Write-Host "----------------------------------------" -ForegroundColor Gray