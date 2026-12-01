<#
.SYNOPSIS
  UI design system story 40's verification as one script: the unit tests, one VM run of each screen-* scenario and one of
  `screen`, check.ps1 on each kept log, and the measured times against scenarios.psd1's limits. One PASS / FAIL / SKIP line
  per step in summary.txt; each step's output in its own log file. Read the summary, open a step's log only when it fails.
.DESCRIPTION
  Steps, in order:
    unit              test.ps1 (every unit test, among them the table, the parts against `screen`, and the host refusals)
    vm <scenario>     run.ps1 -Scenario <s> -Target vm for each scenario of -Scenarios (the VM lock taken first and held
                      until the last VM step ends; waits and retries every 2 minutes while another lane holds it)
    check <scenario>  check.ps1 -Target vm on the kept log dumps/<copy>/custom-game-settings/<s>.vm.log (SKIP: no such log)
    time <scenario>   the run's game time (the kept log's first line to its END line) against scenarios.psd1: the VM limit
                      (HostLimit x 1.5) must be 1.4 to 1.8 times the time, the time at most 8 minutes (the parts)
  -SkipVm skips the VM steps (their kept logs, if any, are still judged). Exit 1 when a step FAILs.
.EXAMPLE
  pwsh -NoProfile -File test/split-verify.ps1 -Instance C:\...\nuclear-nightmare\game-instances\v8.3-build26967657
  pwsh -NoProfile -File test/split-verify.ps1 -Instance C:\...\game-instances\v8.3-build26967657 -Scenarios screen-tabs -SkipUnit
#>
param(
    [string] $Instance,
    [string[]] $Scenarios = @('screen-opens', 'screen-tabs', 'screen-rows', 'screen-enemies', 'screen-marks', 'screen-theme', 'screen'),
    [string] $LogDir,
    [switch] $SkipVm,
    [switch] $SkipUnit,
    [int] $LockWaitMin = 480,
    [int] $LockPollSec = 15 # while the VM lock is held, look again this often (the lock is free for only moments between some jobs)
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot
$table = Import-PowerShellDataFile (Join-Path $repo 'scenarios.psd1')
if (-not $LogDir) { $LogDir = Join-Path ([IO.Path]::GetTempPath()) ("split-verify-" + (Get-Date -Format 'yyyyMMdd-HHmmss')) }
New-Item -ItemType Directory -Force $LogDir | Out-Null
$summary = Join-Path $LogDir 'summary.txt'
Set-Content $summary @()
$failed = 0
function Add-Line([string] $state, [string] $step, [string] $note, [string] $log) {
    $line = "{0,-4} {1,-24} {2}{3}" -f $state, $step, $note, $(if ($log) { "  [$log]" } else { '' })
    Add-Content $summary $line
    Write-Host $line
    if ($state -eq 'FAIL') { $script:failed++ }
}
function Invoke-Step([string] $step, [scriptblock] $body) {
    $log = Join-Path $LogDir (($step -replace '[^\w.-]+', '-') + '.log')
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $code = 1
    try { & $body *>&1 | Out-File $log -Encoding utf8; $code = $LASTEXITCODE } catch { "EXCEPTION: $_" | Out-File $log -Append -Encoding utf8 }
    Add-Line $(if ($code -eq 0) { 'PASS' } else { 'FAIL' }) $step ("exit $code, {0:N0} s" -f $sw.Elapsed.TotalSeconds) $log
    $code
}

# ---------------------------------------------------------------- unit tests
if ($SkipUnit) { Add-Line 'SKIP' 'unit' '-SkipUnit' '' }
else { [void](Invoke-Step 'unit' { & pwsh -NoProfile -NonInteractive -File (Join-Path $repo 'test.ps1') }) }

# ---------------------------------------------------------------- VM runs
$copy = $null; $root = $null; $keptDir = $null
if ($Instance) {
    $inst = (Resolve-Path $Instance).Path
    $copy = Split-Path $inst -Leaf
    $root = Split-Path (Split-Path $inst)
    $keptDir = Join-Path $root "dumps\$copy\custom-game-settings"
}
$ran = @{}
if ($SkipVm -or -not $Instance) {
    foreach ($s in $Scenarios) { Add-Line 'SKIP' "vm $s" $(if ($SkipVm) { '-SkipVm' } else { 'no -Instance' }) '' }
} else {
    # The VM lock (tools/vm/README.md): created atomically, who and when inside, deleted when the last VM step ends.
    $lockFile = Join-Path $root 'dumps\vm.lock'
    $deadline = (Get-Date).AddMinutes($LockWaitMin)
    $held = $false
    while (-not $held) {
        try {
            $fs = [IO.File]::Open($lockFile, 'CreateNew')
            $b = [Text.Encoding]::UTF8.GetBytes((@{ token = [guid]::NewGuid().ToString('N'); pid = $PID; started = (Get-Date).ToUniversalTime().ToString('o'); lane = 'd'; story = 'ds40'; by = 'split-verify.ps1' } | ConvertTo-Json -Compress)) # the shape the other VM jobs write
            $fs.Write($b, 0, $b.Length); $fs.Dispose(); $held = $true
        } catch [IO.IOException] {
            if ((Get-Date) -gt $deadline) { break }
            Write-Host ("{0} VM lock held ({1})" -f (Get-Date -Format s), ((Get-Content $lockFile -ErrorAction SilentlyContinue) -join ' '))
            Start-Sleep -Seconds $LockPollSec
        }
    }
    if (-not $held) {
        foreach ($s in $Scenarios) { Add-Line 'FAIL' "vm $s" "the VM lock stayed held for $LockWaitMin minutes" '' }
    } else {
        try {
            foreach ($s in $Scenarios) {
                $extra = if ($s -in 'screen', 'screen-theme') { @('-WithModManager') } else { @() } # sp-screen-mm.png (a soft check)
                $kept = Join-Path $keptDir "$s.vm.log"
                Remove-Item $kept -ErrorAction SilentlyContinue
                [void](Invoke-Step "vm $s" { & pwsh -NoProfile -NonInteractive -File (Join-Path $repo 'run.ps1') -Instance $inst -Scenario $s -Target vm @extra })
                $ran[$s] = $true
            }
        } finally { Remove-Item $lockFile -ErrorAction SilentlyContinue }
    }
}

# ---------------------------------------------------------------- each kept log judged again, and its time
foreach ($s in $Scenarios) {
    $kept = if ($keptDir) { Join-Path $keptDir "$s.vm.log" } else { $null }
    if (-not $kept -or -not (Test-Path $kept)) { Add-Line 'SKIP' "check $s" 'no kept log' ''; Add-Line 'SKIP' "time $s" 'no kept log' ''; continue }
    [void](Invoke-Step "check $s" { & pwsh -NoProfile -NonInteractive -File (Join-Path $repo 'check.ps1') -Log $kept -Scenario $s -Target vm })
    $first = $null; $end = $null
    foreach ($l in Get-Content $kept) {
        if ($l -match '^\[(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d+)\]') {
            $ts = [datetime]::ParseExact($Matches[1].Substring(0, 23), 'yyyy-MM-dd HH:mm:ss.fff', [Globalization.CultureInfo]::InvariantCulture)
            if (-not $first) { $first = $ts }
            if ($l -match '\[CustomGameSettingsDriver\] END result=') { $end = $ts; break }
        }
    }
    if (-not $first -or -not $end) { Add-Line 'FAIL' "time $s" 'no first line or no END line in the kept log' ''; continue }
    $sec = [int][math]::Ceiling(($end - $first).TotalSeconds)
    $e = $table[$s]
    $limit = [int][math]::Ceiling($e.HostLimit * 1.5)
    $ratio = $limit / [double]$sec
    $ok = $ratio -ge 1.4 -and $ratio -le 1.8 -and ($s -eq 'screen' -or $sec -le 480)
    Add-Line $(if ($ok) { 'PASS' } else { 'FAIL' }) "time $s" ("game time {0} s, VM limit {1} s (x{2:N2}); table: HostLimit {3}, MeasuredVmSec {4}; set both to about {5}" -f $sec, $limit, $ratio, $e.HostLimit, $e.MeasuredVmSec, ([int][math]::Ceiling($sec / 10.0) * 10)) ''
}

Add-Content $summary ("{0} step(s) failed." -f $failed)
Write-Host "Summary: $summary ($failed failed)"
exit $(if ($failed) { 1 } else { 0 })
