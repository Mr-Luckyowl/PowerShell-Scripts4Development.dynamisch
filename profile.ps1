<#
.SYNOPSIS
    FJF.DYNAMIC.ENGINE // POWERSHELL PROFILE CORE CONTROLLER
.DESCRIPTION
    Dynamisches PowerShell-Profil zur hersteller- und benutzerunabhängigen Terminal-Initialisierung.
    Lädt Umgebungsvariablen und verknüpft die MSVC Matrix-Engine plattformunabhängig.
.EXAMPLE
    Wird automatisch beim Start von pwsh.exe oder powershell.exe geladen.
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
# 1. DYNAMISCHE DOTNETUP-INTEGRATION 
$dotnetupExe = Join-Path $HOME ".dotnetup\dotnetup.exe"

if (Test-Path -LiteralPath $dotnetupExe -PathType Leaf)
{
    # Holt das Skript als String
    $dotnetupScript = & $dotnetupExe print-env-script --shell pwsh | Out-String
    if (-not [string]::IsNullOrWhiteSpace($dotnetupScript))
    {
        # Erstellt einen sicheren Skriptblock aus dem String und führt ihn aus
        $scriptBlock = [scriptblock]::Create($dotnetupScript)
        & $scriptBlock
    }
}

# 2. WORKAROUND FÜR SDK-BIBLIOTHEKEN
if ($env:LIB -and $env:LIB -match "10.0.26100.0 10.0.22621.0") {
    $env:LIB = $env:LIB -replace "10.0.26100.0 10.0.22621.0", "10.0.26100.0;C:\Program Files (x86)\Windows Kits\10\Lib\10.0.22621.0"
    $env:LIB = $env:LIB -replace ";+", ";"
}

# HINWEIS: Die alten Zeilen 15 & 16 ($env:VSINSTALLDIR) wurden entfernt, 
# da msvc_init.ps1 die Pfade nun vollautomatisch und dynamisch ermittelt!

#  PROMPT-FUNKTION erweitert
# Standardwert falls die Historie beim Start leer ist: Zeile 31
function prompt {
   $history = @(Get-History)
   $lastId = 0 
   
   if($history.Count -gt 0)
   {
      $lastItem = $history[$history.Count - 1]
      $lastId = $lastItem.Id
   }

   $nextCommand = $lastId + 1
   $currentDirectory = Get-Location
   "PS:[$currentDirectory] $nextCommand>"
}

# 4. ALLGEMEINGÜLTIGER AUFRUF DER INITIAlISIERUNG
# Sucht 'msvc_init.ps1' im Unterordner 'msvc-inits' relativ zum Speicherort dieses Profils
$msvcInitScript = Join-Path $PSScriptRoot "msvc-inits\msvc_init.ps1"

if (Test-Path $msvcInitScript) {
    . $msvcInitScript
} else {
    # Alternativer Fallback, falls die Datei direkt im selben Ordner wie das Profil liegt
    $msvcInitScriptFallback = Join-Path $PSScriptRoot "msvc_init.ps1"
    if (Test-Path $msvcInitScriptFallback) {
        . $msvcInitScriptFallback
    }
}