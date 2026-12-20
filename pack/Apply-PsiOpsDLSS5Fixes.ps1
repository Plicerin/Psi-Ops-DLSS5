<#
.SYNOPSIS
    Psi-Ops: The Mindgate Conspiracy (PC) - the two settings DLSS5-Feeder needs for this game.

.DESCRIPTION
    Run this AFTER the official DLSS5-Feeder installer (Install-DLSS5Feeder.ps1) has set up
    the game folder. It changes two settings, backs up each file first, and checks the result:

      1. dgVoodoo.conf  [General] FullScreenMode = false
         Exclusive fullscreen through dgVoodoo hid the game behind the DLSS 5 host and dropped
         it to about 22 fps. Windowed mode fixes both.
      2. dlss5-feed.cfg host_window = 3
         dgVoodoo reports a fullscreen swapchain even in windowed mode; host_window=3 tells the
         feeder to show its host window anyway (DLSS5-Feeder issue #118).

    It also reports whether the two NVIDIA runtimes in host64\ carry a valid NVIDIA signature.

    Nothing outside the game folder is touched. Nothing is downloaded.

.PARAMETER GameDir
    The Psi-Ops folder (the one holding PsiOps.exe). Default: the folder this script is in.

.PARAMETER Restore
    Put back the files saved by an earlier run (*.before-psiops-fixes).

.PARAMETER TestedLook
    Optional. Also set the DLSS 5 look used for the page's screenshots, in host64\OptiScaler.ini
    [DlssNr]: Preset=1, Style=2, Intensity=1.36, LocalStructure=1.21, LocalTone=1.2,
    SkinStructure=0.82, TransferStrength=1.22. Without it the installer's defaults (auto) stay.
    You can change these later in the feeder's panel (Alt+C in the game).

.PARAMETER Test
    Also run host64\dlss5-feed-host64.exe --test (the feeder's own self-test of the
    NVIDIA runtime; it should end with "300/300 evaluates succeeded").

.PARAMETER NoPause
    Do not wait for Enter at the end.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\Apply-PsiOpsDLSS5Fixes.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\Apply-PsiOpsDLSS5Fixes.ps1 "D:\Games\Psi-Ops" -Test
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)] [string] $GameDir,
    [switch] $Restore,
    [switch] $TestedLook,
    [switch] $Test,
    [switch] $NoPause
)

$ErrorActionPreference = 'Stop'
$Suffix = '.before-psiops-fixes'
$TestedExeSha256 = '370C0F5963CEC66C2F9D52D63A4A1A3519E9BAEAA109BB6D75F94A79F0668818'
$script:failures = 0
$script:warnings = 0

# The dlss5-feed.cfg used on the tested setup. Written only if the game folder has none yet
# (the add-on normally creates it on the first start of the game).
$TestedFeedCfg = @'
enabled=1
mode=2
hdr=-1
depth_inverted=-1
flags=-1
reset_every=0
log_frames=3
host_window=3
host_gpu_priority=0
work_resolution=100
work_upscale=0
work_sharpness=0.30
async_home=1
mv_scale_x=1.000
mv_scale_y=1.000
cast_key=0
cast_mods=0
cast_scale=100
cast_mode=0
cast_anchor=1
settle_evals=0
hold_strength=0.000
hold_tolerance=0.040
'@

function Say([string] $Status, [string] $Text, [string] $Detail) {
    $colour = @{ OK = 'Green'; DONE = 'Cyan'; WARN = 'Yellow'; FAIL = 'Red'; INFO = 'Gray' }[$Status]
    if ($Status -eq 'FAIL') { $script:failures++ }
    if ($Status -eq 'WARN') { $script:warnings++ }
    Write-Host ('[{0,-4}] ' -f $Status) -ForegroundColor $colour -NoNewline
    Write-Host $Text
    if ($Detail) { foreach ($l in ($Detail -split "`n")) { Write-Host ('       ' + $l) -ForegroundColor DarkGray } }
}

function Finish {
    Write-Host ''
    if ($script:failures) { Write-Host ("{0} problem(s) found; see [FAIL] above." -f $script:failures) -ForegroundColor Red }
    elseif ($script:warnings) { Write-Host ("Done, with {0} warning(s)." -f $script:warnings) -ForegroundColor Yellow }
    else { Write-Host 'Done.' -ForegroundColor Green }
    if (-not $NoPause) { [void](Read-Host 'Press Enter to exit') }
    if ($script:failures) { exit 1 } else { exit 0 }
}

# Text files are read and written as bytes so line endings and encoding stay as they were.
function Read-Text([string] $Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    $enc = New-Object Text.UTF8Encoding($false)
    $text = $enc.GetString($bytes)
    if ($text.Length -gt 0 -and $text[0] -eq [char]0xFEFF) { $text = $text.Substring(1); $bom = $true } else { $bom = $false }
    $nl = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
    return @{ Text = $text; Bom = $bom; NL = $nl }
}

function Write-Text([string] $Path, [string] $Text, [bool] $Bom) {
    $enc = New-Object Text.UTF8Encoding($Bom)
    [IO.File]::WriteAllText($Path, $Text, $enc)
}

function Backup-Once([string] $Path) {
    $bak = $Path + $Suffix
    if (Test-Path -LiteralPath $bak) { return $false }
    Copy-Item -LiteralPath $Path -Destination $bak
    return $true
}

Write-Host ''
Write-Host 'Psi-Ops DLSS 5 fixes' -ForegroundColor White
Write-Host '--------------------'

if (-not $GameDir) { $GameDir = $PSScriptRoot }
$GameDir = $GameDir.Trim('"')
if ((Test-Path -LiteralPath $GameDir -PathType Leaf) -and ($GameDir -match '(?i)\.exe$')) { $GameDir = Split-Path -LiteralPath $GameDir }
$exe = Join-Path $GameDir 'PsiOps.exe'
if (-not (Test-Path -LiteralPath $exe)) {
    Say FAIL ('PsiOps.exe not found in ' + $GameDir) 'Put this script next to PsiOps.exe, or pass the folder: .\Apply-PsiOpsDLSS5Fixes.ps1 "D:\Games\Psi-Ops"'
    Finish
}
Say OK ('Game folder: ' + $GameDir)

$conf = Join-Path $GameDir 'dgVoodoo.conf'
$cfg = Join-Path $GameDir 'dlss5-feed.cfg'
$opti = Join-Path (Join-Path $GameDir 'host64') 'OptiScaler.ini'
$createdMarker = $cfg + '.created-by-psiops-fixes'

# ---------------------------------------------------------------------------------------
# Restore
# ---------------------------------------------------------------------------------------
if ($Restore) {
    $any = $false
    foreach ($p in @($conf, $cfg, $opti)) {
        $bak = $p + $Suffix
        if (Test-Path -LiteralPath $bak) {
            Copy-Item -LiteralPath $bak -Destination $p -Force
            Remove-Item -LiteralPath $bak
            Say DONE ('Restored ' + (Split-Path -Leaf $p))
            $any = $true
        }
    }
    if (Test-Path -LiteralPath $createdMarker) {
        if (Test-Path -LiteralPath $cfg) { Remove-Item -LiteralPath $cfg }
        Remove-Item -LiteralPath $createdMarker
        Say DONE 'Removed the dlss5-feed.cfg this script had created (the add-on writes a fresh one on the next start).'
        $any = $true
    }
    if (-not $any) { Say INFO 'Nothing to restore: no files saved by an earlier run were found.' }
    Finish
}

# ---------------------------------------------------------------------------------------
# What the official installer should have put here
# ---------------------------------------------------------------------------------------
$hash = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
if ($hash -eq $TestedExeSha256) { Say OK 'PsiOps.exe matches the tested executable.' }
else {
    Say WARN 'PsiOps.exe differs from the tested executable.' ("SHA-256 here:   $hash`nSHA-256 tested: $TestedExeSha256`nThe settings below do not depend on the exe, but this build was not tested.")
}

$need = @(
    @{ P = 'D3D9.dll'; What = 'dgVoodoo2 (Direct3D 9 wrapper)' },
    @{ P = 'dgVoodoo.conf'; What = 'dgVoodoo2 settings' },
    @{ P = 'dxgi.dll'; What = 'ReShade (32-bit, add-on build)' },
    @{ P = 'dlss5-feed.addon32'; What = 'DLSS5-Feeder add-on' },
    @{ P = 'host64\dlss5-feed-host64.exe'; What = 'DLSS5-Feeder 64-bit host' },
    @{ P = 'host64\nvngx_dlssnr.dll'; What = 'NVIDIA DLSS neural-rendering runtime' },
    @{ P = 'host64\nvngx_dlss.dll'; What = 'NVIDIA DLSS runtime' }
)
$missing = @($need | Where-Object { -not (Test-Path -LiteralPath (Join-Path $GameDir $_.P)) })
foreach ($m in $missing) { Say FAIL ('Missing: ' + $m.P + '  (' + $m.What + ')') }
if ($missing.Count) {
    Write-Host ''
    Write-Host 'Run the official DLSS5-Feeder installer on PsiOps.exe first, then run this script again:' -ForegroundColor Yellow
    Write-Host '  https://github.com/jlrouzies-fr/DLSS5-Feeder/blob/main/tools/Install-DLSS5Feeder.ps1' -ForegroundColor Yellow
    Finish
}
$dgv = (Get-Item -LiteralPath (Join-Path $GameDir 'D3D9.dll')).VersionInfo.ProductName
if ($dgv -notmatch '(?i)dgvoodoo') { Say WARN ('D3D9.dll next to the game is not dgVoodoo (' + $dgv + ').') }
else { Say OK 'dgVoodoo2, ReShade, the feeder add-on and host64\ are in place.' }

# ---------------------------------------------------------------------------------------
# 1. dgVoodoo.conf: [General] FullScreenMode = false
# ---------------------------------------------------------------------------------------
$t = Read-Text $conf
$lines = $t.Text -split "`r?`n"
$section = ''
$found = $false
$changed = $false
for ($i = 0; $i -lt $lines.Count; $i++) {
    $l = $lines[$i]
    if ($l -match '^\s*\[([^\]]+)\]') { $section = $Matches[1]; continue }
    if ($section -eq 'General' -and $l -match '^(FullScreenMode\s*=\s*)(\S*)\s*$') {
        $found = $true
        if ($Matches[2] -ne 'false') { $lines[$i] = $Matches[1] + 'false'; $changed = $true }
        break
    }
}
if (-not $found) {
    Say FAIL 'dgVoodoo.conf has no FullScreenMode line in [General].' 'Open dgVoodooCpl.exe in the game folder, General tab, and untick "Full screen" instead.'
}
elseif ($changed) {
    $saved = Backup-Once $conf
    Write-Text $conf (($lines -join $t.NL)) $t.Bom
    Say DONE 'dgVoodoo.conf: FullScreenMode = false (windowed).' $(if ($saved) { 'Original saved as dgVoodoo.conf' + $Suffix })
}
else { Say OK 'dgVoodoo.conf already has FullScreenMode = false.' }

# ---------------------------------------------------------------------------------------
# 2. dlss5-feed.cfg: host_window=3
# ---------------------------------------------------------------------------------------
if (Test-Path -LiteralPath $cfg) {
    $t = Read-Text $cfg
    $lines = [Collections.Generic.List[string]]($t.Text -split "`r?`n")
    $idx = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\s*host_window\s*=') { $idx = $i; break } }
    if ($idx -ge 0 -and $lines[$idx] -match '^\s*host_window\s*=\s*3\s*$') { Say OK 'dlss5-feed.cfg already has host_window=3.' }
    else {
        $saved = Backup-Once $cfg
        if ($idx -ge 0) { $lines[$idx] = 'host_window=3' }
        else {
            $at = $lines.Count
            while ($at -gt 0 -and $lines[$at - 1] -eq '') { $at-- }
            $lines.Insert($at, 'host_window=3')
        }
        Write-Text $cfg ($lines -join $t.NL) $t.Bom
        Say DONE 'dlss5-feed.cfg: host_window=3.' $(if ($saved) { 'Original saved as dlss5-feed.cfg' + $Suffix })
    }
}
else {
    Write-Text $cfg ((($TestedFeedCfg -split "`r?`n") -join "`r`n") + "`r`n") $false
    [IO.File]::WriteAllText($createdMarker, '')
    Say DONE 'dlss5-feed.cfg created with the tested settings (host_window=3).'
}

# ---------------------------------------------------------------------------------------
# 2b. Optional: the tested DLSS 5 look (host64\OptiScaler.ini [DlssNr])
# ---------------------------------------------------------------------------------------
if ($TestedLook) {
    $look = [ordered]@{ Preset = '1'; Style = '2'; Intensity = '1.36'; LocalStructure = '1.21'; LocalTone = '1.2'; SkinStructure = '0.82'; TransferStrength = '1.22' }
    if (-not (Test-Path -LiteralPath $opti)) {
        Say FAIL 'host64\OptiScaler.ini not found; the tested look was not applied.' 'Run the DLSS5-Feeder installer with -Consumer OptiScaler first.'
    }
    else {
        $t = Read-Text $opti
        $lines = $t.Text -split "`r?`n"
        $section = ''
        $seen = @{}
        $changed = $false
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($lines[$i] -match '^\s*\[([^\]]+)\]') { $section = $Matches[1]; continue }
            if ($section -ne 'DlssNr') { continue }
            if ($lines[$i] -match '^([A-Za-z]+)(\s*=\s*)(.*)$' -and $look.Contains($Matches[1])) {
                $k = $Matches[1]; $seen[$k] = $true
                if ($Matches[3].Trim() -ne $look[$k]) { $lines[$i] = $k + $Matches[2] + $look[$k]; $changed = $true }
            }
        }
        $absent = @($look.Keys | Where-Object { -not $seen.ContainsKey($_) })
        if ($absent.Count) {
            Say FAIL ('OptiScaler.ini [DlssNr] has no line for: ' + ($absent -join ', ') + '; the tested look was not applied.') 'This OptiScaler build may name these settings differently. Set them in the feeder panel (Alt+C) instead.'
        }
        elseif ($changed) {
            $saved = Backup-Once $opti
            Write-Text $opti ($lines -join $t.NL) $t.Bom
            Say DONE 'host64\OptiScaler.ini: tested DLSS 5 look applied (Preset 1, Style 2, Intensity 1.36, ...).' $(if ($saved) { 'Original saved as OptiScaler.ini' + $Suffix })
        }
        else { Say OK 'host64\OptiScaler.ini already has the tested DLSS 5 look.' }
    }
}

# ---------------------------------------------------------------------------------------
# 3. NVIDIA runtimes: signature check (report only)
# ---------------------------------------------------------------------------------------
foreach ($n in @('nvngx_dlssnr.dll', 'nvngx_dlss.dll')) {
    $p = Join-Path (Join-Path $GameDir 'host64') $n
    $s = Get-AuthenticodeSignature -LiteralPath $p
    $ver = (Get-Item -LiteralPath $p).VersionInfo.FileVersion
    $signer = if ($s.SignerCertificate) { $s.SignerCertificate.Subject } else { '' }
    if ($s.Status -eq 'Valid' -and $signer -match 'O=NVIDIA Corporation') {
        Say OK ("host64\$n $ver - signed by NVIDIA, signature valid.")
    }
    else {
        Say WARN ("host64\$n $ver - no valid NVIDIA signature ($($s.Status)).") `
            "This is a modified or repackaged build. It may work, but it is not what was tested.`nThe tested setup used NVIDIA-signed 310.9.16 runtimes; see the page's install notes."
    }
}

# ---------------------------------------------------------------------------------------
# 4. Optional self-test of the host
# ---------------------------------------------------------------------------------------
if ($Test) {
    Write-Host ''
    Say INFO 'Running host64\dlss5-feed-host64.exe --test (this can take a minute)...'
    # The host writes its result to host64\dlss5-feed-host.log, not to the console.
    $hostDir = Join-Path $GameDir 'host64'
    $hostLog = Join-Path $hostDir 'dlss5-feed-host.log'
    $started = Get-Date
    Push-Location -LiteralPath $hostDir
    try { $null = & (Join-Path $hostDir 'dlss5-feed-host64.exe') --test 2>&1 }
    finally { Pop-Location }
    $line = $null
    if ((Test-Path -LiteralPath $hostLog) -and (Get-Item -LiteralPath $hostLog).LastWriteTime -ge $started.AddSeconds(-2)) {
        $line = Select-String -LiteralPath $hostLog -Pattern '--test finished: (\d+)/(\d+) evaluates succeeded' | Select-Object -Last 1
    }
    if ($line -and $line.Matches[0].Groups[1].Value -eq $line.Matches[0].Groups[2].Value) {
        Say OK ('Host self-test: ' + $line.Matches[0].Groups[1].Value + '/' + $line.Matches[0].Groups[2].Value + ' evaluates succeeded.')
    }
    else {
        $tail = if (Test-Path -LiteralPath $hostLog) { (Get-Content -LiteralPath $hostLog -Tail 6) -join "`n" } else { 'host64\dlss5-feed-host.log was not written.' }
        Say FAIL 'Host self-test did not report all evaluates succeeding (see host64\dlss5-feed-host.log).' $tail
    }
}

Write-Host ''
Write-Host 'Start PsiOps.exe as usual. The "DLSS 5 Feed host" window that opens beside the game is' -ForegroundColor Gray
Write-Host 'expected: it is where the neural pass runs. Alt+C in the game opens the feeder panel.' -ForegroundColor Gray
Finish
