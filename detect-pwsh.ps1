<#
.SYNOPSIS
    Generate local-{version}.profile-objects.md file.
.DESCRIPTION
    Analyzes current PowerShell session details and exports a Markdown report: local-{version}.profile-objects.md
    This script assists with diagnostic analysis and debugging environment profiles.
.EXAMPLE
    Open a PowerShell console and run .\detect-pwsh.ps1. This allows you to inspect the environment loaded into the current shell.
.NOTES
    Dieses Projekt steht unter der Business Source License 1.1 (BSL 1.1).
    Nutzung in Firmenumgebungen, staatlichen Stellen, Behörden sowie deren
    EDV-Abteilungen (Commercial & Public Sector Use) ist strikt kostenpflichtig!
    Kontakt für Lizenzanfragen: franjo_kiel [at] web [dot] de
    Alles Weitere in den Dateien: BITTE_Lesen.md und LICENSE.md
.AUTHOR
    https://github.com/Mr-Luckyowl
#>

Set-StrictMode -Version Latest

try {
    $pwshVersion = $PSVersionTable.PSVersion.ToString()
    $safeVersion = $pwshVersion -replace '\.', '_'
    $hostName    = $Host.Name

    try {
        $exePath        = (Get-Process -Id $PID -ErrorAction Stop).Path
        $exeFileVersion = (Get-Item -LiteralPath $exePath -ErrorAction Stop).VersionInfo.FileVersion
    }
    catch {
        $exePath        = $null
        $exeFileVersion = $null
    }

    $profiles = $PROFILE | Select-Object *

    $appx          = Get-AppxPackage -Name *PowerShellPreview* -ErrorAction SilentlyContinue
    $isAppxPreview = $null -ne $appx

    $outDir = $HOME
    if (-not (Test-Path -Path $outDir)) {
        New-Item -ItemType Directory -Path $outDir -Force | Out-Null
    }
    $outFile = Join-Path -Path $outDir -ChildPath ("local-{0}.profile-objects.md" -f $safeVersion)

    # Sichere Abfrage von Umgebungsvariablen unter StrictMode
    $hasConanEnv = @(Get-ChildItem -Path Env: -Filter "CONAN*" -ErrorAction SilentlyContinue).Count -gt 0
    $isDevShell  = (
        -not [string]::IsNullOrEmpty([Environment]::GetEnvironmentVariable('VSINSTALLDIR')) -or
        -not [string]::IsNullOrEmpty([Environment]::GetEnvironmentVariable('VSAPPIDNAME')) -or
        ([Environment]::GetEnvironmentVariable('DeveloperCommandPrompt') -eq '1') -or
        $hasConanEnv
    )

    $payload = [PSCustomObject]@{
        SavedAt        = (Get-Date).ToString('o')
        PwshVersion    = $pwshVersion
        SafeVersion    = $safeVersion
        HostName       = $hostName
        ExePath        = $exePath
        ExeFileVersion = $exeFileVersion
        IsAppxPreview  = $isAppxPreview
        AppxPackage    = if ($isAppxPreview) { $appx | Select-Object Name, PackageFullName, InstallLocation } else { $null }
        CommandLine    = if ($isDevShell) { [Environment]::CommandLine } else { $null }
        Profiles       = $profiles
    }

    $jsonBlock = $payload | ConvertTo-Json -Depth 6
    $cmdLineMd = if ($payload.CommandLine) { "`n**CommandLine:** $($payload.CommandLine)" } else { "" }

    $markdown = @"
# Profile objects for pwsh $pwshVersion

**SavedAt:** $($payload.SavedAt)  
**ExePath:** $($payload.ExePath)  
**ExeFileVersion:** $($payload.ExeFileVersion)  
**HostName:** $($payload.HostName)  
**IsAppxPreview:** $($payload.IsAppxPreview)$cmdLineMd

``````json
$jsonBlock
``````
"@

    $markdown | Set-Content -Path $outFile -Encoding utf8
    Write-Host "File generated successfully at: $outFile" -ForegroundColor Green
}
catch {
    Write-Error "An error occurred while executing the script: $_"
}