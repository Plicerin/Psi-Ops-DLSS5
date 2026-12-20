<#
.SYNOPSIS
    Starts Psi-Ops after checking that the two DLSS 5 settings are still in place.

.DESCRIPTION
    A dgVoodoo or DLSS5-Feeder reinstall can quietly put these back to their defaults:
      dgVoodoo.conf   [General] FullScreenMode = false
      dlss5-feed.cfg  host_window=3
    If either has changed, this runs Apply-PsiOpsDLSS5Fixes.ps1 (same folder) to set it again,
    then starts PsiOps.exe and exits. If something cannot be fixed, it shows a message and does
    not start the game.

    Double-click Start-PsiOps.cmd to use it, or make a shortcut to that file.

.PARAMETER NoStart
    Check (and fix) only; do not start the game.
#>
[CmdletBinding()]
param([switch] $NoStart)

$ErrorActionPreference = 'Stop'
$dir = $PSScriptRoot
$exe = Join-Path $dir 'PsiOps.exe'
$fixer = Join-Path $dir 'Apply-PsiOpsDLSS5Fixes.ps1'

function Show-Problem([string] $Text) {
    Add-Type -AssemblyName System.Windows.Forms
    [void][System.Windows.Forms.MessageBox]::Show($Text, 'Psi-Ops DLSS 5', 'OK', 'Warning')
}

function Test-Settings {
    $problems = @()
    $conf = Join-Path $dir 'dgVoodoo.conf'
    $cfg = Join-Path $dir 'dlss5-feed.cfg'
    if (-not (Test-Path -LiteralPath $conf)) { $problems += 'dgVoodoo.conf is missing' }
    else {
        $section = ''; $ok = $false
        foreach ($l in [IO.File]::ReadAllLines($conf)) {
            if ($l -match '^\s*\[([^\]]+)\]') { $section = $Matches[1]; continue }
            if ($section -eq 'General' -and $l -match '^FullScreenMode\s*=\s*(\S*)') { $ok = ($Matches[1] -eq 'false'); break }
        }
        if (-not $ok) { $problems += 'dgVoodoo is not set to windowed' }
    }
    # No dlss5-feed.cfg yet is fine only if the fixer writes one, so treat it as a problem too.
    if (-not (Test-Path -LiteralPath $cfg) -or -not ([IO.File]::ReadAllLines($cfg) -match '^\s*host_window\s*=\s*3\s*$')) {
        $problems += 'dlss5-feed.cfg does not have host_window=3'
    }
    return , $problems
}

if (-not (Test-Path -LiteralPath $exe)) {
    Show-Problem "PsiOps.exe was not found next to this launcher:`n$dir`n`nPut the fix pack files in the Psi-Ops folder."
    exit 1
}

$problems = Test-Settings
if ($problems.Count) {
    if (-not (Test-Path -LiteralPath $fixer)) {
        Show-Problem ("These settings need fixing:`n- " + ($problems -join "`n- ") + "`n`nApply-PsiOpsDLSS5Fixes.ps1 is not next to this launcher, so they could not be set.")
        exit 1
    }
    $out = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $fixer $dir -NoPause 2>&1 | Out-String
    $after = Test-Settings
    if ($LASTEXITCODE -ne 0 -or $after.Count) {
        Show-Problem ("The DLSS 5 settings could not be put back, so the game was not started.`n`n" + $out.Trim())
        exit 1
    }
}

if (-not $NoStart) { Start-Process -FilePath $exe -WorkingDirectory $dir }
exit 0
