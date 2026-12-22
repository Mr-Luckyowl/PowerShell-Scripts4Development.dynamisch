[CmdletBinding()]
param(
    [ValidateSet('2022', '2026')]
    [string]$VsVersion,

    [ValidateSet('x64', 'x86')]
    [string]$Arch,

    [string]$SdkVersion,

    [switch]$Latest,

    [switch]$NoClear
)

$ErrorActionPreference = 'Stop'

if (-not $NoClear) { Clear-Host }
Write-Host "=====================================================================" -ForegroundColor Yellow
Write-Host " FJF.UDDS // ARCHITECTURE & ENGINE SELECTOR" -ForegroundColor Cyan
Write-Host "=====================================================================" -ForegroundColor Yellow

$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"

if (-not (Test-Path -LiteralPath $vswhere -PathType Leaf)) {
    Write-Host "`n[ERROR] Microsoft vswhere.exe wurde nicht gefunden! Installer korrupt?" -ForegroundColor Red
    return
}

$vsCandidates = @(
    @{ Key = '2022'; Name = 'MSVC 2022 (v143)'; Filter = '[17.0,18.0)' },
    @{ Key = '2026'; Name = 'MSVC 2026 (v145)'; Filter = '[18.0,19.0)' }
)

$installedVS = @()
foreach ($cand in $vsCandidates) {
    $path = & $vswhere -version $cand.Filter -latest -property installationPath | Select-Object -First 1
    if ($path -and (Test-Path -LiteralPath (Join-Path $path "VC\Tools\MSVC"))) {
        $installedVS += [PSCustomObject]@{
            Key    = $cand.Key
            Name   = $cand.Name
            Filter = $cand.Filter
            Path   = $path
        }
    }
}

if ($installedVS.Count -eq 0) {
    Write-Host "`n[ERROR] Keine unterstützte Visual Studio C++ Installation (2022/2026) gefunden!" -ForegroundColor Red
    return
}

# VS-Auswahl auflösen (Parameter -> Latest -> Auto-Single -> Interaktiv)
$selectedVS = $null
if ($VsVersion) {
    $selectedVS = $installedVS | Where-Object { $_.Key -eq $VsVersion } | Select-Object -First 1
    if (-not $selectedVS) {
        Write-Host "`n[ERROR] Angeforderte Version Visual Studio $VsVersion wurde nicht gefunden!" -ForegroundColor Red
        return
    }
} elseif ($Latest) {
    $selectedVS = $installedVS[-1]
} elseif ($installedVS.Count -eq 1) {
    $selectedVS = $installedVS[0]
    Write-Host "`n[STEP 1] Compiler automatisch erkannt: $($selectedVS.Name)" -ForegroundColor Green
} else {
    Write-Host "`n[STEP 1] Wähle MSVC Compiler-Version:" -ForegroundColor White
    for ($i = 0; $i -lt $installedVS.Count; $i++) {
        Write-Host ("  {0} -> {1}" -f ($i + 1), $installedVS[$i].Name) -ForegroundColor Yellow
    }
    $validVsKeys = 1..$installedVS.Count | ForEach-Object { [string]$_ }
    do {
        $vsChoice = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown').Character
    } while ($vsChoice -notin $validVsKeys)

    $selectedVS = $installedVS[[int][string]$vsChoice - 1]
}

$vsInstallPath   = $selectedVS.Path
$vsName          = $selectedVS.Name
$vsVersionFilter = $selectedVS.Filter

# 2. ARCHITEKTUR-SELEKTION (Parameter -> Latest -> Interaktiv)
if ($Arch) {
    $targetArch = $Arch.ToLower()
} elseif ($Latest) {
    $targetArch = 'x64'
} else {
    Write-Host "`n[STEP 2] Wähle Ziel-Architektur für $vsName :" -ForegroundColor White
    Write-Host "  1 -> x64 (Native 64-Bit Compiler)" -ForegroundColor Yellow
    Write-Host "  2 -> x86 (Cross-Compiler Hostx64\x86)" -ForegroundColor Yellow
    do {
        $archChoice = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown').Character
    } while ($archChoice -notin '1', '2')

    $targetArch = if ($archChoice -eq '2') { 'x86' } else { 'x64' }
}

$hostArch = if ($targetArch -eq 'x86') { 'Hostx64\x86' } else { 'Hostx64\x64' }

# 3. AUTOMATISCHE DISCOVERY (SDK & COMPILER REVISION)
$msvcRoot = Join-Path $vsInstallPath "VC\Tools\MSVC"
$v = (Get-ChildItem $msvcRoot | Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1).Name
$vsPath = Join-Path $msvcRoot $v

$sdkRegistry = Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows Kits\Installed Roots" -ErrorAction SilentlyContinue
if (-not $sdkRegistry.KitsRoot10) {
    Write-Host "`n[ERROR] Windows 10/11 SDK Pfad konnte nicht in der Registry ermittelt werden!" -ForegroundColor Red
    return
}
$kitsRoot  = $sdkRegistry.KitsRoot10
$sdkFolder = Join-Path $kitsRoot "Include"

if (-not (Test-Path -LiteralPath $sdkFolder)) {
    Write-Host "`n[ERROR] Windows 10/11 SDK Include-Verzeichnis existiert nicht!" -ForegroundColor Red
    return
}

$sdkList = @(Get-ChildItem $sdkFolder | Where-Object { $_.Name -like '10.*' } | Sort-Object { [version]$_.Name } -Descending)

if ($sdkList.Count -eq 0) {
    Write-Host "`n[ERROR] Keine Windows 10/11 SDK-Versionen unter $sdkFolder gefunden!" -ForegroundColor Red
    return
}

# SDK-Auswahl auflösen (Parameter -> Latest -> Auto-Single -> Interaktiv)
$sdk = $null
if ($SdkVersion) {
    $matchedSdk = $sdkList | Where-Object { $_.Name -eq $SdkVersion } | Select-Object -First 1
    if (-not $matchedSdk) {
        Write-Host "`n[ERROR] Angefordertes Windows SDK '$SdkVersion' ist nicht installiert!" -ForegroundColor Red
        return
    }
    $sdk = $matchedSdk.Name
} elseif ($Latest -or $sdkList.Count -eq 1) {
    $sdk = $sdkList[0].Name
    if (-not $Latest) {
        Write-Host "`n[STEP 3] Windows SDK automatisch erkannt: $sdk" -ForegroundColor Green
    }
} else {
    Write-Host "`n[STEP 3] Verfügbare Windows SDKs erkannt. Wähle Target:" -ForegroundColor White
    for ($i = 0; $i -lt $sdkList.Count; $i++) {
        Write-Host ("  {0} -> Windows SDK {1}" -f ($i + 1), $sdkList[$i].Name) -ForegroundColor Yellow
    }

    if ($sdkList.Count -le 9) {
        $validSdkKeys = 1..$sdkList.Count | ForEach-Object { [string]$_ }
        do {
            $sdkChoice = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown').Character
        } while ($sdkChoice -notin $validSdkKeys)
        $sdk = $sdkList[[int][string]$sdkChoice - 1].Name
    } else {
        do {
            $rawInput = Read-Host "  Nummer eingeben (1-$($sdkList.Count), Enter = 1)"
            if ([string]::IsNullOrWhiteSpace($rawInput)) {
                $sdkNum = 1
                break
            }
            $parsed = 0
            $ok = [int]::TryParse($rawInput, [ref]$parsed) -and $parsed -ge 1 -and $parsed -le $sdkList.Count
            if ($ok) { $sdkNum = $parsed }
        } while (-not $ok)
        $sdk = $sdkList[$sdkNum - 1].Name
    }
}

# DYNAMISCHE MSBUILD-ERMITTLUNG
$msbuildBin  = & $vswhere -version $vsVersionFilter -latest -find MSBuild\**\Bin\MSBuild.exe | Select-Object -First 1
$msbuildPath = if ($msbuildBin) { Split-Path $msbuildBin -Parent } else { Join-Path $vsInstallPath "MSBuild\Current\Bin" }

# 4. DYNAMISCHE VCPKG-DISCOVERY (Standalone hat Vorrang vor VS-Bundled)
$cmdVcpkg     = Get-Command "vcpkg.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
$cmdVcpkgRoot = if ($cmdVcpkg) { Split-Path $cmdVcpkg.Source -Parent } else { $null }

$vcpkgSearchPaths = @(
    $env:VCPKG_ROOT,
    $cmdVcpkgRoot,
    (Join-Path "$env:SystemDrive\" "vcpkg"),
    "D:\vcpkg",
    (Join-Path "$env:SystemDrive\" "Dev\vcpkg"),
    "D:\Dev\vcpkg",
    (Join-Path $HOME "vcpkg"),
    (Join-Path $HOME "source\vcpkg"),
    # Letzter Fallback: das mit VS gebündelte vcpkg (nur wenn kein Standalone existiert)
    (Join-Path $vsInstallPath "VC\vcpkg")
) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Unique

$vcpkgRoot = $null
foreach ($vp in $vcpkgSearchPaths) {
    if (Test-Path -LiteralPath (Join-Path $vp "vcpkg.exe") -PathType Leaf) {
        $vcpkgRoot = $vp
        break
    }
}

# 5. INJEKTION DER UMGEBUNGSVARIABLEN (DYNAMIC MATRIX)
$env:Platform = $targetArch

$sdkBinPath = Join-Path $kitsRoot "bin\$sdk\$targetArch"
$newPaths   = @("$vsPath\bin\$hostArch", $msbuildPath, $sdkBinPath)

if ($vcpkgRoot) {
    $env:VCPKG_ROOT               = $vcpkgRoot
    $env:VCPKG_DEFAULT_TRIPLET    = "$targetArch-windows"
    $env:VCPKG_VISUAL_STUDIO_PATH = $vsInstallPath
    $newPaths += $vcpkgRoot
}

$env:PATH = ($newPaths -join ';') + ';' + $env:PATH

$sdkIncBase  = Join-Path $kitsRoot "Include\$sdk"
$env:INCLUDE = "$vsPath\include;$sdkIncBase\ucrt;$sdkIncBase\um;$sdkIncBase\shared;$sdkIncBase\winrt;$sdkIncBase\cppwinrt;"

$sdkLibBase = Join-Path $kitsRoot "Lib\$sdk"
$env:LIB    = "$vsPath\lib\$targetArch;$sdkLibBase\ucrt\$targetArch;$sdkLibBase\um\$targetArch;"

# 6. HIGH-FINESSE STATUS DASHBOARD
if (-not $NoClear) { Clear-Host }
Write-Host "=====================================================================" -ForegroundColor Yellow
Write-Host " >>> FJF.UDDS MATRIX ENGINE DEPLOYED COMPLIANT <<<" -ForegroundColor Green
Write-Host "=====================================================================" -ForegroundColor Yellow
Write-Host ("   ENGINE:    {0} ({1})" -f $vsName, $v) -ForegroundColor Gray
Write-Host ("   ARCH:      {0} (via {1})" -f $targetArch.ToUpper(), $hostArch) -ForegroundColor Gray
Write-Host ("   WIN SDK:   {0}" -f $sdk) -ForegroundColor Gray
if ($vcpkgRoot) {
Write-Host ("   VCPKG:     {0} [Triplet: {1}]" -f $vcpkgRoot, $env:VCPKG_DEFAULT_TRIPLET) -ForegroundColor Gray
} else {
Write-Host "   VCPKG:     Nicht gefunden (optional)" -ForegroundColor Yellow
}
Write-Host "=====================================================================" -ForegroundColor Yellow
$systemDev = Join-Path "$env:SystemDrive\" "Dev"
$dDev      = "D:\Dev"
$userRepos = Join-Path $env:USERPROFILE "source\repos"
$targetWorkspace = @($systemDev, $dDev, $userRepos) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if ($targetWorkspace) {
Set-Location $targetWorkspace
}