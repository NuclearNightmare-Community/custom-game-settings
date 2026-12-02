<#
.SYNOPSIS
  Unit tests for scenarios.psd1 (UI design system story 40), the one table of the driver scenarios: every entry has a limit
  and, where only the VM can run it, the reason; the screen scenarios list their parts; the driver, check.ps1 and the README
  carry the same names, parts and shots; the limits of the parts are VM-measured values.
.EXAMPLE
  pwsh -NoProfile -File test/unit/scenarios_test.ps1
#>
$ErrorActionPreference = 'Stop'
$repo = Split-Path (Split-Path $PSScriptRoot)
$script:passed = 0; $script:failed = 0
function Ok([bool] $cond, [string] $name, $detail) {
    if ($cond) { $script:passed++ } else { $script:failed++; Write-Host "FAIL $name$(if ($null -ne $detail) { " -- $detail" })" }
}
$table = Import-PowerShellDataFile (Join-Path $repo 'scenarios.psd1')
$driverDir = Join-Path $repo 'test\CustomGameSettingsDriver\Scripts'
$main = Get-Content (Join-Path $driverDir 'main.lua') -Raw
$readme = Get-Content (Join-Path $repo 'README.md') -Raw
$PartNames = @('opens', 'tabs', 'rows', 'enemies', 'marks', 'theme')

# Every entry: a limit; a reason where only the VM can run it.
foreach ($k in @($table.GetEnumerator() | ForEach-Object { $_.Key })) {
    $e = $table[$k]
    Ok ($e.HostLimit -is [int] -and $e.HostLimit -gt 0) "$k has a positive HostLimit" $e.HostLimit
    if ($e.ContainsKey('VmOnly')) { Ok ($e.VmOnly -is [string] -and $e.VmOnly.Length -gt 5) "$k has a VM-only reason" $e.VmOnly }
}
foreach ($k in 'screen', 'tabspike', 'cardgc', 'keys', 'signal', 'no-core', 'old-core') { Ok ([bool]$table[$k].VmOnly) "$k is VM only" }
Ok ($table['screen'].HostLimit -eq 1200 -and $table['spread'].HostLimit -eq 2400 -and $table['no-core'].HostLimit -eq 300 -and $table['scaled'].HostLimit -eq 900) 'the limits the table took over (screen 1200, spread 2400, no-core 300, others 900)'

# The screen scenarios: screen runs every part, each other one a single part; every new one is VM only and has a measured time.
$screenNames = @(@($table.GetEnumerator() | ForEach-Object { $_.Key }) | Where-Object { $_ -like 'screen-*' } | Sort-Object)
Ok ($screenNames.Count -ge 5) 'at least five screen-* scenarios (story 40 suggests five areas)' ($screenNames -join ',')
Ok ((@($table['screen'].Parts) -join ',') -eq ($PartNames -join ',')) 'screen runs every part, in the driver''s order' (@($table['screen'].Parts) -join ',')
$seen = @()
foreach ($k in $screenNames) {
    $e = $table[$k]
    Ok (@($e.Parts).Count -eq 1 -and $e.Parts[0] -in $PartNames -and $k -eq "screen-$($e.Parts[0])") "$k runs the one part it names" (@($e.Parts) -join ',')
    Ok ([bool]$e.VmOnly) "$k is refused on the host (VM only)"
    $seen += @($e.Parts)
    # The limit is VM-measured: HostLimit x 1.5 is the VM limit, about 1.5 x the measured VM time (rounded up to 10 s).
    Ok ($e.MeasuredVmSec -is [int] -and $e.MeasuredVmSec -ge 60) "$k has a measured VM time" $e.MeasuredVmSec
    $ratio = $e.HostLimit * 1.5 / [double]$e.MeasuredVmSec
    Ok ($ratio -ge 1.5 -and $ratio -le 1.7) "$k's VM limit is about 1.5 x its measured time" ("{0:N2}" -f $ratio)
    Ok ($e.MeasuredVmSec -le 8 * 60) "$k ran in at most 8 minutes (else split it again)" $e.MeasuredVmSec
}
Ok ((($seen | Sort-Object) -join ',') -eq (($PartNames | Sort-Object) -join ',')) 'the screen-* scenarios together cover every part once' ($seen -join ',')

# The driver knows the same scenarios: every table entry but the two-launch signal is in main.lua's SCENARIOS, and its parts agree.
foreach ($k in @($table.GetEnumerator() | ForEach-Object { $_.Key })) {
    if ($k -eq 'signal') { continue }
    Ok ($main -match ('(?m)^\s*\["' + [regex]::Escape($k) + '"\] = \{')) "main.lua has the scenario $k"
}
foreach ($k in $screenNames) {
    $m = [regex]::Match($main, '\["' + [regex]::Escape($k) + '"\] = \{[^\r\n]*parts = \{ ([^}]*) \}')
    $parts = if ($m.Success) { @(([regex]::Matches($m.Groups[1].Value, '"(\w+)"') | ForEach-Object { $_.Groups[1].Value })) } else { @() }
    Ok ((@($table[$k].Parts) -join ',') -eq ($parts -join ',')) "main.lua's parts of $k are the table's" ($parts -join ',')
}
Ok ($main -match '\["screen"\] = \{ diff = 2, special = "screen", cases = \{\} \}') 'main.lua: screen has no parts list (every part)'

# The README documents each scenario and every screenshot the driver takes (shots of the screen flow: screen-*, sp-screen-*).
foreach ($k in $screenNames + @('screen')) { Ok ($readme -match ('`' + [regex]::Escape($k) + '`')) "README names the scenario $k" }
$shots = @()
foreach ($f in 'main.lua', 'look.lua', 'marks.lua') {
    $text = Get-Content (Join-Path $driverDir $f) -Raw
    $shots += @([regex]::Matches($text, '\bshot\("(screen-[\w-]+?)(-?)"') | ForEach-Object { $_.Groups[1].Value })
    $shots += @([regex]::Matches($text, 'request\("shot (screen-[\w-]+)"') | ForEach-Object { $_.Groups[1].Value })
}
$shots = @($shots | Sort-Object -Unique)
Ok ($shots.Count -ge 15) 'the driver''s screenshots found' ($shots -join ',')
foreach ($s in $shots) { Ok ($readme.Contains($s)) "README lists the shot $s" }
foreach ($s in 'screen-theme-enemies-', 'screen-mm') { Ok ($readme.Contains($s)) "README lists the shot $s (also the dynamic names)" }

Write-Host "scenarios_test: $script:passed passed, $script:failed failed"
if ($script:failed) { exit 1 }
