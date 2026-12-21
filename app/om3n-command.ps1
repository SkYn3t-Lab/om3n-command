param(
  [Parameter(Position = 0)][ValidateSet('status', 'sensors', 'fan', 'profile', 'selftest', 'gpu', 'cpu', 'light', 'lights', 'memory', 'display', 'startup', 'log', 'state', 'app', 'game', 'monitor', 'version')][string]$Command = 'status',
  [Parameter(Position = 1)][string]$Mode = '',
  [Parameter(Position = 2)][ValidateRange(-1, 255)][int]$Red = -1,
  [Parameter(Position = 3)][ValidateRange(-1, 255)][int]$Green = -1,
  [Parameter(Position = 4)][ValidateRange(-1, 255)][int]$Blue = -1,
  [switch]$Simulate, [switch]$PretendCrash, [switch]$Once, [int]$Seconds = 60, [int]$Interval = 5, [switch]$Background, [string]$ResetReports = '',
  [int]$QuietBelow = 50, [int]$TurboAbove = 75, [int]$Hysteresis = 5, [int]$DownAfter = 60,
  [uint32]$ControlId = 0, [string]$Value = '', [string[]]$FanCurve = @(),
  [ValidateSet('static', 'off', 'breathing', 'cycle', 'blinking', 'wave', 'spiral', 'vitals', 'audio', 'saved')][string]$Effect = 'static',
  [ValidateSet('custom', 'galaxy', 'volcano', 'jungle', 'ocean', 'unicorn', 'arcane', 'valorant', 'omen', 'hyperx')][string]$Theme = 'custom',
  [ValidateSet('slow', 'medium', 'fast')][string]$Speed = 'medium',
  [ValidateSet(0, 1)][int]$Direction = 0,
  [string]$Setting = '', [switch]$Reset,
  [ValidateSet('', 'antilag', 'boost', 'sharpen', 'chill', 'framecap', 'rsr', 'afmf', 'led')][string]$Feature = '', [ValidateSet(-1, 0, 1)][int]$Enable = -1,
  [int]$Display = -1, [string]$Set = '', [switch]$Dump,
  [ValidateSet(0, 25, 50, 75, 100)][int]$Brightness = 100,
  [string]$Colors = '', [ValidateSet('wake', 'sleep')][string]$State = 'wake', [ValidateSet('level', 'bass', 'treble')][string]$Band = 'level',
  [ValidateSet('cpuload', 'gpuload', 'cputemp', 'gputemp')][string]$Source = 'cputemp', [ValidateSet(1, 2)][int]$Preset = 1,
  [ValidateSet('show', 'apply', 'revert')][string]$Action = 'show'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'om3n-command-lib.ps1'); Protect-AppProcess
$toolParameters = @($MyInvocation.MyCommand.Parameters.Keys)
$AppVersion = '1.0.5'
$modeByte = @{ quiet = 0x10; normal = 0x20; turbo = 0x30 }
$stateDir = Join-Path $env:ProgramData 'SkYn3tLab'
function Write-Journal([string]$text) {
  try {
    if (-not (Test-Path $stateDir)) { New-Item -ItemType Directory -Path $stateDir | Out-Null }
    $j = Join-Path $stateDir 'om3n-command-changes.log'
    if ((Test-Path $j) -and (Get-Item $j).Length -gt 5MB) { Move-Item $j "$j.1" -Force }
    $fs = New-Object IO.FileStream (Join-Path $stateDir 'om3n-command-changes.log'), ([IO.FileMode]::Append), ([IO.FileAccess]::Write), ([IO.FileShare]::ReadWrite), 4096, ([IO.FileOptions]::WriteThrough)
    try { $b = [Text.Encoding]::UTF8.GetBytes(('{0:yyyy-MM-dd HH:mm:ss} [{1}] {2}' -f (Get-Date), $PID, $text) + "`r`n"); $fs.Write($b, 0, $b.Length); $fs.Flush($true) } finally { $fs.Close() }
  } catch { }
}
$stateFile = Join-Path $stateDir 'om3n-command-fanmode.txt'

function Get-CpuTemp {
  $s = (Get-Counter '\Thermal Zone Information(*)\Temperature').CounterSamples
  $cpu = $s | Where-Object { $_.InstanceName -match 'hptz' } | Select-Object -First 1
  if (-not $cpu) { throw "this PC has no HP processor thermal zone (hptz), so there is no processor temperature to read; Om3n fan mode needs it" }
  [int]($cpu.CookedValue - 273)
}
function Get-Hardware {
  $h = [ordered]@{ errors = @() }
  try {
    $p = Get-CimInstance Win32_Processor | Select-Object -First 1
    $h.processor = [ordered]@{ name = ($p.Name -replace '\s+', ' ').Trim(); cores = [int]$p.NumberOfCores; threads = [int]$p.NumberOfLogicalProcessors }
    $z = Get-CimInstance -Namespace root\wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop | Where-Object { $_.InstanceName -match 'hptz' } | Select-Object -First 1
    $h.processor.thermalZone = [bool]$z
    if ($z -and $z.CriticalTripPoint -gt 0) { $h.processor.criticalC = [int][Math]::Round($z.CriticalTripPoint / 10 - 273.15) }
  } catch { $h.errors += "processor: $($_.Exception.Message)" }
  try {
    $g = [ordered]@{ ranges = [ordered]@{} }
    foreach ($l in @(& (Join-Path $PSScriptRoot 'radeon-adlx.ps1') -Hardware)) {
      if ("$l" -match '^hardware name (.+)$') { $g.name = $Matches[1] }
      elseif ("$l" -match '^hardware vramMB (\d+)$') { $g.vramMB = [int]$Matches[1] }
      elseif ("$l" -match '^hardware range (\w+) (-?\d+) (-?\d+)$') { $g.ranges[$Matches[1]] = [ordered]@{ min = [int]$Matches[2]; max = [int]$Matches[3] } }
    }
    if (-not $g.name) { throw 'the driver named no graphics card' }
    $h.graphics = $g
  } catch { $h.errors += "graphics: $($_.Exception.Message)" }
  $hp = [ordered]@{ bios = $false; memoryProfiles = $false; caseLights = $false }
  try {
    $hp.bios = [bool](Get-CimInstance -Namespace root\wmi -ClassName hpqBIntM -ErrorAction Stop)
    if ($hp.bios) {
      $inst = Get-CimInstance -Namespace root\wmi -ClassName hpqBIntM
      $in = New-CimInstance -Namespace root\wmi -ClassName hpqBDataIn -ClientOnly -Property @{ Sign = [byte[]](0x53, 0x45, 0x43, 0x55); Command = [uint32]0x20008; CommandType = [uint32]0x18; Size = [uint32]4; hpqBData = [byte[]](0, 0, 0, 0) }
      $o = (Invoke-CimMethod -InputObject $inst -MethodName hpqBIOSInt128 -Arguments @{ InData = $in }).OutData
      $hp.memoryProfiles = ($o.rwReturnCode -eq 0 -and [bool]$o.Data[1])
    }
  } catch { $h.errors += "hp: $($_.Exception.Message)" }
  try {
    . (Join-Path $PSScriptRoot 'om3n-command-hid.ps1')
    $hp.caseLights = [bool][Om3nLightHid]::Find(0x103C, 0x84FD)
  } catch { $h.errors += "case lighting: $($_.Exception.Message)" }
  $h.hp = $hp
  $h
}
function Get-LastMode { if (Test-Path $stateFile) { (Get-Content $stateFile -TotalCount 1).Trim() } else { 'unknown' } }
function Invoke-Bios([uint32]$command, [uint32]$type, [byte[]]$data) {
  $inst = Get-CimInstance -Namespace root\wmi -ClassName hpqBIntM
  $in = New-CimInstance -Namespace root\wmi -ClassName hpqBDataIn -ClientOnly -Property @{
    Sign = [byte[]](0x53, 0x45, 0x43, 0x55); Command = $command; CommandType = $type; Size = [uint32]4; hpqBData = $data
  }
  (Invoke-CimMethod -InputObject $inst -MethodName hpqBIOSInt4 -Arguments @{ InData = $in }).OutData.rwReturnCode
}
function Set-FanMode([string]$m) {
  $rc = Invoke-Bios 0x20008 0x1A ([byte[]](0xFF, $modeByte[$m], 0, 0))
  if ($rc -ne 0) { throw "the BIOS returned code $rc for fan mode $m" }
  if (-not (Test-Path $stateDir)) { New-Item -ItemType Directory -Path $stateDir | Out-Null }
  Set-Content -Path $stateFile -Value $m
}
$autoFile = Join-Path $stateDir 'om3n-command-auto.pid'
$autoLog = Join-Path $stateDir 'om3n-command-auto.log'
function Get-AutoProcess {
  if (-not (Test-Path $autoFile)) { return }
  $id = [int](Get-Content $autoFile -TotalCount 1)
  Get-CimInstance Win32_Process -Filter "ProcessId=$id" | Where-Object { $_.Name -eq 'powershell.exe' -and $_.CommandLine -match 'om3n-command\.ps1"? profile' }
}
function Get-AppProcess {
  @(Get-CimInstance Win32_Process -Filter "Name='Om3n Command.exe' OR Name='powershell.exe'" |
    Where-Object { $_.CommandLine -match '\\Om3n Command\.exe|om3n-command-ui\.ps1' -and $_.CommandLine -notmatch 'SelfTest|OffScreen' })
}
function Stop-Auto {
  $p = Get-AutoProcess
  if ($p) { Stop-Process -Id $p.ProcessId -Force }
  Remove-Item $autoFile -ErrorAction SilentlyContinue
  [bool]$p
}
function Select-Mode([int]$t, [string]$current) {
  switch ($current) {
    'turbo'  { if ($t -ge ($TurboAbove - $Hysteresis)) { 'turbo' } elseif ($t -lt ($QuietBelow - $Hysteresis)) { 'quiet' } else { 'normal' } }
    'normal' { if ($t -ge $TurboAbove) { 'turbo' } elseif ($t -lt ($QuietBelow - $Hysteresis)) { 'quiet' } else { 'normal' } }
    'quiet'  { if ($t -ge $TurboAbove) { 'turbo' } elseif ($t -ge $QuietBelow) { 'normal' } else { 'quiet' } }
    default  { if ($t -ge $TurboAbove) { 'turbo' } elseif ($t -lt $QuietBelow) { 'quiet' } else { 'normal' } }
  }
}
function Test-SelectMode {
  $m = 'quiet'; $seen = @()
  foreach ($t in (40..80) + (79..40)) { $n = Select-Mode $t $m; if ($n -ne $m) { $seen += "$t`:$n"; $m = $n } }
  $want = "$QuietBelow`:normal $TurboAbove`:turbo $($TurboAbove - $Hysteresis - 1)`:normal $($QuietBelow - $Hysteresis - 1)`:quiet"
  if (($seen -join ' ') -ne $want) { throw "mode selection is wrong: got '$($seen -join ' ')', expected '$want'" }
  "selftest ok: $want"
}

function Test-ToolLine([string]$line, [string[]]$commands = @('cpu', 'gpu', 'fan', 'light', 'lights', 'display', 'monitor')) {
  $w = @($line -split ' ' | Where-Object { $_ })
  if (-not $w -or $commands -notcontains $w[0]) { return $false }
  foreach ($x in ($w | Select-Object -Skip 1)) {
    if ($x -match '^-[A-Za-z]') { if ($x -eq '-Command' -or $toolParameters -notcontains $x.Substring(1)) { return $false } }
    elseif ($x -notmatch '^[A-Za-z0-9_.,;:+-]+$') { return $false }
  }
  $true
}

$failPattern = '(?m)^\s*(ABORT|FAILED)\b|\(REFUSED\)|^(ProposeChange|ApplyChanges) -> general=(?!Success)'

function ConvertFrom-CpuLines([string[]]$lines) {
  $o = [ordered]@{}
  foreach ($l in $lines) {
    if ($l -notmatch '^(0x[0-9A-F]{8}) ') { continue }
    $w = @($l -split '\s+' | Where-Object { $_ })
    $k = [Math]::Max([Array]::LastIndexOf($w, 'rw'), [Array]::LastIndexOf($w, 'ro')); if ($k -lt 5) { continue }
    $o[$w[0]] = [ordered]@{ name = $(if ($k -gt 5) { $w[1..($k - 5)] -join ' ' } else { '' }); default = [double]$w[$k - 4]; active = [double]$w[$k - 3]; boot = [double]$w[$k - 2]; proposed = [double]$w[$k - 1]
      writable = ($w[$k] -eq 'rw'); range = $(if ($k + 1 -lt $w.Count) { $w[$k + 1] } else { '' }) }
  }
  $o
}
function ConvertFrom-GpuLines([string[]]$lines) {
  $g = [ordered]@{ sensors = [ordered]@{}; settings = [ordered]@{}; features = [ordered]@{} }
  foreach ($l in $lines) {
    if ($l -match '^\s*sensor\s+\d+\s+(\S+)\s+=\s+(-?\d+)') { $g.sensors[$Matches[1]] = [int]$Matches[2] }
    elseif ($l -match '^\s*setting\s+(\d+)\s+(\S+)\s+min=(-?\d+)\s+max=(-?\d+)\s+default=(-?\d+)\s+current=(-?\d+)') {
      $g.settings[$Matches[2]] = [ordered]@{ id = [int]$Matches[1]; min = [int]$Matches[3]; max = [int]$Matches[4]; default = [int]$Matches[5]; current = [int]$Matches[6] }
    }
    elseif ($l -match '^\s*(Anti-Lag|Radeon Boost|Image Sharpening|Radeon Chill|Frame rate target)\s+(.*)$') {
      $feature = $Matches[1]; $rest = $Matches[2]
      $f = [ordered]@{}; foreach ($m in [regex]::Matches($rest, '(\w[\w ]*?)=(-?\d+)')) { $f[$m.Groups[1].Value.Trim()] = [int]$m.Groups[2].Value }
      $r = [regex]::Match($rest, 'range (-?\d+)\.\.(-?\d+)(?: step (\d+))?')
      if ($r.Success) { $f.rangeMin = [int]$r.Groups[1].Value; $f.rangeMax = [int]$r.Groups[2].Value; if ($r.Groups[3].Success) { $f.rangeStep = [int]$r.Groups[3].Value } }
      $g.features[$feature] = $f
    }
  }
  $g
}
function Test-Parsers {
  $c = ConvertFrom-CpuLines @(
    '0x00000030 TurboPackageTdpExtended                          125.000   170.000       125   170.000  rw 1.000..4095.875',
    '0x0000002F                                                  250.000       250       250       250  rw 1.000..4095.875',
    '0x00000022 CpuVoltageOffset                                       0       -90         0       -90  rw -1000..4294967295',
    '0x0000001D Max Turbo for 1 Cores                                 51        47        51        47  rw 8..120',
    '0x00000050                                                        1         1         1         1  ro 0..1',
    '0xD0000002                                                 5100.000  5100.000  5100.000  5100.000  ro ',
    'controls=64')
  $g = ConvertFrom-GpuLines @(
    '    sensor  27 TEMPERATURE_HOTSPOT          = 66',
    '    setting 37 OD_VOLTAGE                                   min=700     max=1150    default=1150    current=1100  (featureID 0x20000)',
    '    setting  9 POWER_PERCENTAGE                             min=-10     max=15      default=0       current=-5  (featureID 0x8)',
    '      Image Sharpening   rc=0  on=0  sharpness=80 % (range 10..100 step 10)',
    '      Radeon Chill       rc=0  supported=1  on=0  fps min=75 max=140 (range 30..300 step 1)  (get rc=0)')
  $got = "$($c.Count) $($c['0x00000030'].active) $($c['0x0000002F'].name -eq '') $($c['0x00000022'].active) $($c['0x0000001D'].name)|$($c['0x0000001D'].active) $($c['0x00000050'].writable) $($c['0xD0000002'].active)" +
    " / $($g.sensors.TEMPERATURE_HOTSPOT) $($g.settings.OD_VOLTAGE.current) $($g.settings.POWER_PERCENTAGE.current) $($g.settings.POWER_PERCENTAGE.min) $($g.features['Image Sharpening'].sharpness) $($g.features['Image Sharpening'].rangeMin)..$($g.features['Image Sharpening'].rangeMax)/$($g.features['Image Sharpening'].rangeStep) $($g.features['Radeon Chill'].on) $($g.features['Radeon Chill'].'fps min')"
  $want = '6 170 True -90 Max Turbo for 1 Cores|47 False 5100 / 66 1100 -5 -10 80 10..100/10 0 75'
  if ($got -ne $want) { throw "the state parsers are wrong: got '$got', expected '$want'" }
  "selftest ok: parsers ($want)"
  $pass = 'cpu -ControlId 0x22 -Value -90', 'gpu -FanCurve 60,23,70,36', 'fan auto -QuietBelow 50 -TurboAbove 75 -Hysteresis 5'
  $refuse = 'app off', 'cpu -Command app -Mode off', 'cpu -Command:app', 'cpu -Contr 0x22', 'gpu -Setting "OD_VOLTAGE"', 'gpu -Value $env:x', ''
  $wrong = @($pass | Where-Object { -not (Test-ToolLine $_) }) + @($refuse | Where-Object { Test-ToolLine $_ })
  if (-not (Test-ToolLine 'light Logo 228 29 32 -Effect wave -Colors 228,29,32;255,70,20' @('light'))) { $wrong += 'a look line' }
  if ($wrong) { throw "the line check is wrong for: $($wrong -join ' | ')" }
  "selftest ok: line check ($($pass.Count + 1) accepted, $($refuse.Count) refused)"
  $failed = "controls=170`ntarget 0x00000022: default=0`nABORT: 99999 is outside the range", "controls=170`nProposeChange -> general=UnsupportedValueRequested", "FAILED: no adapter"
  $fine = "controls=170`nProposeChange -> general=Success`nApplyChanges -> general=Success", 'lights: profile Om3n'
  $wrong = @($failed | Where-Object { $_ -cnotmatch $failPattern }) + @($fine | Where-Object { $_ -cmatch $failPattern })
  if ($wrong) { throw "the failure check is wrong for: $($wrong -join ' | ')" }
  "selftest ok: failure check ($($failed.Count) failed, $($fine.Count) fine)"
  $card = Join-Path $PSScriptRoot 'card-light.ps1'
  $want = @{ off = '41 80 | 51 96 00 00 00 | 51 28 00 00 FE'; saved = '41 03 | 50 | 41 00' }
  foreach ($k in $want.Keys) {
    $got = "$(& $card -Do $k -Simulate)" -replace '^.*would send: ', ''
    if ($got -ne $want[$k]) { throw "the card light $k sequence is '$got', not '$($want[$k])'" }
  }
  if ((Get-Content $card -Raw) -match '0x50,\s*0x55') { throw 'card-light.ps1 holds the card save command (50 55)' }
  $cards = [ordered]@{ 'PCI\VEN_1002&DEV_744C&SUBSYS_0E3B1002&REV_C8' = $true; 'PCI\VEN_1002&DEV_744C&SUBSYS_471E1458&REV_C8' = $false
    'PCI\VEN_1002&DEV_73BF&SUBSYS_0E3A1002&REV_C1' = $false; 'PCI\VEN_10DE&DEV_744C&SUBSYS_0E3B1002' = $false; '' = $false }
  $wrong = @($cards.Keys | Where-Object { [bool](& $card -Do known -Pnp $_) -ne $cards[$_] })
  if ($wrong) { throw "the card light card check is wrong for: $($wrong -join ' | ')" }
  if (-not (Test-ToolLine 'light Graphics -Effect saved' @('light'))) { throw 'the line check refuses the card light line' }
  "selftest ok: card light sequences (off and saved, no save command) and card check ($($cards.Count) ids)"
}

$changes = switch ($Command) {
  'fan' { $Mode -ne '' -and -not $Background }
  'cpu' { [bool]$ControlId }
  'gpu' { ($Setting -and ($Value -ne '' -or $Reset)) -or ($Feature -and $Enable -ge 0) -or [bool]$FanCurve }
  'light' { $true }
  'lights' { $Mode -ne '' }
  'memory' { $Mode -ne '' }
  'display' { $Set -ne '' -or $Mode -in 'om3n', 'amd' }
  'monitor' { $Set -ne '' }
  'startup' { $Mode -in 'on', 'off', 'restore', 'drop' }
  'log' { $Mode -in 'on', 'off' }
  'app' { $Mode -in 'on', 'off', 'restart' }
  'game' { $Action -in 'apply', 'revert' }
  default { $false }
}
if ($Simulate) { $changes = $false }
$what = (@($Command) + @($PSBoundParameters.GetEnumerator() | Where-Object { $_.Key -ne 'Command' } | ForEach-Object { if ($_.Key -eq 'Mode') { "$($_.Value)" } else { "-$($_.Key) $($_.Value -join ',')" } })) -join ' '
if ($changes) { Write-Journal "START om3n-command $what" }
$finished = $false; $soft = $false
try {
& {
switch ($Command) {
  'version' { "om3n-command $AppVersion" }
  'log' {
    $tdir = Join-Path $stateDir 'telemetry'; $flag = Join-Path $tdir 'recording-off.txt'
    $today = Join-Path $tdir ('telemetry-{0:yyyy-MM-dd}.csv' -f (Get-Date))
    switch ($Mode) {
      '' {
        "black box: $(if (Test-Path $flag) { 'off (switched off with "log off")' } else { 'on' })"
        $age = if (Test-Path $today) { [int]((Get-Date) - (Get-Item $today).LastWriteTime).TotalSeconds } else { -1 }
        "  recording: $(if ($age -ge 0 -and $age -le 20) { "yes, the latest reading is $age s old" } else { 'NO reading in the last 20 s (the app records while it runs: see "om3n-command.ps1 app")' })"
        if (Test-Path $today) { $n = @(Get-Content $today).Count - 1; "  today: $n readings in $today"; "  latest: $(Get-Content $today -Tail 1)" } else { "  today: no readings yet ($today)" }
        $c = @(Get-ChildItem $tdir -Filter 'crash-*.txt' -ErrorAction SilentlyContinue | Sort-Object Name)
        "  crash reports: $($c.Count)$(if ($c) { ', newest ' + $c[-1].FullName })"
        "  settings journal: $(Join-Path $stateDir 'om3n-command-changes.log')"
        $e = Join-Path $tdir 'blackbox-errors.log'; if (Test-Path $e) { "  recorder's last error: $(Get-Content $e -Tail 1)" }
      }
      'on' { Remove-Item $flag -ErrorAction SilentlyContinue; 'black box: on. The app records while it runs.' }
      'off' { if (-not (Test-Path $tdir)) { New-Item -ItemType Directory -Path $tdir -Force | Out-Null }; Set-Content $flag ('switched off {0:yyyy-MM-dd HH:mm:ss}' -f (Get-Date)); 'black box: off. The app stops recording within a few seconds.' }
      'show' { if (Test-Path $today) { Get-Content $today -First 1; Get-Content $today -Tail 12 } else { "no readings today ($today)" } }
      'crash' { $c = @(Get-ChildItem $tdir -Filter 'crash-*.txt' -ErrorAction SilentlyContinue | Sort-Object Name); if ($c) { $c[-1].FullName; Get-Content $c[-1].FullName } else { 'no crash report has been written' } }
      'changes' { $j = Join-Path $stateDir 'om3n-command-changes.log'; if (Test-Path $j) { Get-Content $j -Tail 30 } else { 'no setting has been changed since the journal began' } }
      default { throw 'log takes: nothing (state), on, off, show, crash, or changes' }
    }
  }
  'app' {
    $exe = Join-Path (Split-Path $PSScriptRoot) 'Om3n Command.exe'; $tApp = 'SkYn3tLab-om3n-command-app'; $tOpen = 'SkYn3tLab-om3n-command-open'
    switch ($Mode) {
      '' {
        foreach ($t in $tApp, $tOpen) { $x = Get-ScheduledTask -TaskName $t -ErrorAction SilentlyContinue; "app: task $t $(if ($x) { "present ($($x.State))" } else { 'absent' })" }
        $p = @(Get-AppProcess)
        "app: $(if ($p) { "running (process $($p.ProcessId -join ', '))" } else { 'not running' })"
      }
      'on' {
        if (-not (Test-Path $exe)) { throw "$exe is missing: install.ps1 builds it" }
        $me = [Security.Principal.WindowsIdentity]::GetCurrent().Name
        $principal = New-ScheduledTaskPrincipal -UserId $me -LogonType Interactive -RunLevel Highest
        $atSignIn = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew -Priority 4
        $onDemand = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances Parallel -Priority 4
        $wsh = Join-Path $env:SystemRoot 'System32\wscript.exe'; $start = Join-Path $PSScriptRoot 'om3n-command-start.js'
        Register-ScheduledTask -TaskName $tApp -Action (New-ScheduledTaskAction -Execute $wsh -Argument "//B //NoLogo `"$start`" -Tray") -Trigger (New-ScheduledTaskTrigger -AtLogOn -User $me) -Principal $principal -Settings $atSignIn -Force | Out-Null
        Register-ScheduledTask -TaskName $tOpen -Action (New-ScheduledTaskAction -Execute $wsh -Argument "//B //NoLogo `"$start`"") -Principal $principal -Settings $onDemand -Force | Out-Null
        $old = 'SkYn3tLab-om3n-command-blackbox'
        if (Get-ScheduledTask -TaskName $old -ErrorAction SilentlyContinue) { Stop-ScheduledTask -TaskName $old -ErrorAction SilentlyContinue; Unregister-ScheduledTask -TaskName $old -Confirm:$false; "app: the separate recorder task $old is removed (the app records)" }
        "app: on. It starts in the notification area at every sign-in of $me, and the desktop shortcut opens it with no administrator prompt."
      }
      'off' {
        foreach ($t in $tApp, $tOpen) { Unregister-ScheduledTask -TaskName $t -Confirm:$false -ErrorAction SilentlyContinue }
        "app: off (tasks present = $([bool](Get-ScheduledTask -TaskName $tApp -ErrorAction SilentlyContinue)), $([bool](Get-ScheduledTask -TaskName $tOpen -ErrorAction SilentlyContinue))). Om3n Command.exe still starts it, with the administrator prompt."
      }
      'restart' {
        $p = @(Get-AppProcess)
        $p | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
        Start-Sleep -Seconds 1; Start-ScheduledTask -TaskName $tApp
        Start-Sleep -Seconds 3; Start-ScheduledTask -TaskName $tOpen
        "app: restarted, window open ($($p.Count) running app ended)"
      }
      default { throw 'app takes: nothing (state), on, off, or restart' }
    }
  }
  'game' {
    . (Join-Path $PSScriptRoot 'om3n-command-games.ps1')
    if ($Mode -eq '') { throw "game takes the game's id: $(@($gameDefs.Keys | Sort-Object) -join ', ')" }
    $def = Get-GameDef $Mode
    $files = @(Get-GameFiles $def)
    $running = [bool](Get-Process -Name $def.process -ErrorAction SilentlyContinue)
    if ($Action -eq 'show') {
      $disp = Get-CimInstance Win32_VideoController | Where-Object { $_.CurrentHorizontalResolution } | Select-Object -First 1
      $o = [ordered]@{ id = $Mode; name = $def.name; process = $def.process; running = $running
        files = @(foreach ($f in $files) { [ordered]@{ copy = $f.copy; file = $f.file; values = (Read-GameValues $def $f.file); original = (Get-GameOriginal $def $Mode $f.file) } })
        keys = @($def.keys | ForEach-Object { [ordered]@{ k = $_.k; v = $_.v; far = $_.far; d = $_.d } })
        display = $(if ($disp) { [ordered]@{ width = [int]$disp.CurrentHorizontalResolution; height = [int]$disp.CurrentVerticalResolution } } else { $null })
        scale = $def.scale; fsr = @($(if ($disp -and $def.fsr) { Get-FsrTable ([int]$disp.CurrentHorizontalResolution) ([int]$disp.CurrentVerticalResolution) }))
        session = (Get-GameSession $def); notes = @($def.notes) }
      $o | ConvertTo-Json -Depth 6 -Compress
    } else {
      if ($running) { "$($def.name) is running and rewrites its settings file when it exits; close it first (REFUSED)" }
      elseif (-not $files) { "no settings file of $($def.name) was found on this PC (REFUSED)" }
      else {
        foreach ($f in $files) {
          $want = if ($Action -eq 'apply') { $w = [ordered]@{}; foreach ($k in $def.keys) { $w[$k.k] = $k.v }; $w } else { Get-GameOriginal $def $Mode $f.file }
          if ($null -eq $want) { "$($f.copy): nothing to revert to; Apply has not been used on this file yet ($($f.file))"; continue }
          "$($f.copy): $Action $(Set-GameValues $def $Mode $f.file $want) ($($f.file))"
        }
      }
    }
  }
  'selftest' {
    Test-SelectMode; Test-Parsers
    $log = Join-Path (Split-Path $PSScriptRoot) 'CHANGELOG.md'
    $top = @(Get-Content $log | Where-Object { $_ -match '^## ' })[0]
    if ($top -notmatch "^## $([regex]::Escape($AppVersion))( |$)") { throw "CHANGELOG.md starts with '$top', not version $AppVersion" }
    "versiontest ok: $AppVersion heads CHANGELOG.md"
    . (Join-Path $PSScriptRoot 'om3n-command-hold.ps1')
    Test-HoldPlan | Select-Object -Last 1
    & (Join-Path $PSScriptRoot 'om3n-command-history.ps1') -HistoryTest alerts | Select-Object -Last 1
  }
  'state' {
    if ($Mode -notin '', 'cpu', 'gpu', 'hardware') { throw 'state takes: nothing (everything), cpu, gpu, or hardware' }
    if ($Mode -eq 'hardware') { Get-Hardware | ConvertTo-Json -Depth 5; break }
    $o = [ordered]@{ time = (Get-Date).ToString('s'); errors = @() }
    if ($Mode -in '', 'cpu') {
      try { $o.cpu = ConvertFrom-CpuLines @(& (Join-Path $PSScriptRoot 'cpu-tune.ps1')); if (-not $o.cpu.Count) { throw 'no control came back' } }
      catch { $o.errors += "cpu: $($_.Exception.Message)" }
    }
    if ($Mode -in '', 'gpu') {
      try {
        $o.gpu = ConvertFrom-GpuLines (@(& (Join-Path $PSScriptRoot 'radeon-read.ps1')) + @(& (Join-Path $PSScriptRoot 'radeon-features.ps1')))
        if (-not $o.gpu.settings.Count) { throw 'no setting came back' }
      } catch { $o.errors += "gpu: $($_.Exception.Message)" }
    }
    if ($Mode -eq '') {
      $auto = Get-AutoProcess
      $o.fan = if ($auto) { 'auto' } else { Get-LastMode }
      $sf = Join-Path $env:ProgramData 'SkYn3tLab\om3n-command-startup.txt'
      $o.startup = [ordered]@{ on = [bool](Get-ScheduledTask -TaskName 'SkYn3tLab-om3n-command-startup' -ErrorAction SilentlyContinue)
        lines = @(if (Test-Path $sf) { Get-Content $sf | Where-Object { $_.Trim() -and $_ -notmatch '^\s*#' } | ForEach-Object { "$_" } }) }
      $hf = Join-Path $stateDir 'om3n-command-held.txt'
      $rf = Join-Path $stateDir 'om3n-command-lastreset.txt'
      $wd = Get-ChildItem (Join-Path $(if ($ResetReports) { $ResetReports } else { Join-Path $env:SystemRoot 'LiveKernelReports\WATCHDOG' }) '*.dmp') -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
      if ($wd) {
        $reset = $wd.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'); $o.reset = $reset
        $seen = if (Test-Path $rf) { "$(Get-Content $rf -TotalCount 1)".Trim() } else { $null }
        if ($null -eq $seen -or $reset -gt $seen) {
          $gv = @($o.startup.lines | Where-Object { $_ -match '^\s*gpu\b.*-Setting\s+OD_VOLTAGE\b' })
          if ($Simulate) { $o.resetWould = [ordered]@{ reset = $reset; seen = $seen; hold = @(if ($null -ne $seen) { $gv }) } }
          else {
            if (-not (Test-Path $stateDir)) { New-Item -ItemType Directory -Path $stateDir | Out-Null }
            Set-Content $rf $reset
            if ($null -ne $seen -and $gv) {
              $old = @(if (Test-Path $hf) { Get-Content $hf | ForEach-Object { "$_" } })
              Set-Content $hf (@($(if ($old) { $old[0] } else { "graphics driver reset $reset" })) + @($old | Select-Object -Skip 1) + @($gv | Where-Object { $_ -notin $old }))
            }
          }
        }
      }
      $o.held = if (Test-Path $hf) { $h = @(Get-Content $hf | ForEach-Object { "$_" }); [ordered]@{ crash = $h[0]; lines = @($h | Select-Object -Skip 1) } } else { $null }
    }
    $o | ConvertTo-Json -Depth 6 -Compress
  }
  'gpu' {
    $reader = Join-Path $PSScriptRoot 'radeon-read.ps1'
    if (-not (Test-Path $reader)) { throw "radeon-read.ps1 must sit beside om3n-command.ps1 ($reader not found)" }
    $features = Join-Path $PSScriptRoot 'radeon-features.ps1'
    $adlx = Join-Path $PSScriptRoot 'radeon-adlx.ps1'
    if ($Setting -in 'chill', 'chillmin', 'chillmax', 'enhancedsync', 'vsync', 'aamode', 'aalevel', 'aamethod', 'maa', 'af', 'aflevel', 'tessmode', 'tesslevel') {
      if (-not (Test-Path $adlx)) { throw "radeon-adlx.ps1 must sit beside om3n-command.ps1 ($adlx not found)" }
      if ($Value -eq '') { & $adlx -Setting $Setting } else { & $adlx -Setting $Setting -Value ([int]$Value) -Simulate:$Simulate }
      break
    }
    if ($Setting -eq 'shadercache') {
      if (-not (Test-Path $adlx)) { throw "radeon-adlx.ps1 must sit beside om3n-command.ps1 ($adlx not found)" }
      if (-not $Reset -and -not $Simulate) { throw 'the shader cache can only be reset: add -Reset (or -Simulate to check that it is supported)' }
      & $adlx -ResetShaderCache -Simulate:$Simulate
      break
    }
    if ($Feature -in 'rsr', 'afmf') {
      if (-not (Test-Path $adlx)) { throw "radeon-adlx.ps1 must sit beside om3n-command.ps1 ($adlx not found)" }
      & $adlx -Feature $Feature -Enable $Enable -Simulate:$Simulate
      break
    }
    if ($Feature) {
      if (-not (Test-Path $features)) { throw "radeon-features.ps1 must sit beside om3n-command.ps1 ($features not found)" }
      if ($Enable -lt 0) { & $features -Feature $Feature }
      elseif ($Value -ne '') { & $features -Feature $Feature -Enable $Enable -Value ([int]$Value) -Simulate:$Simulate }
      else { & $features -Feature $Feature -Enable $Enable -Simulate:$Simulate }
      break
    }
    if ($FanCurve) {
      $setter = Join-Path $PSScriptRoot 'radeon-set.ps1'
      if (-not (Test-Path $setter)) { throw "radeon-set.ps1 must sit beside om3n-command.ps1 ($setter not found)" }
      & $setter -FanCurve ($FanCurve -join ',') -Simulate:$Simulate; break
    }
    if (-not $Setting) { & $reader; if (Test-Path $features) { '  graphics features:'; & $features | ForEach-Object { "    $_" } }; break }
    $setter = Join-Path $PSScriptRoot 'radeon-set.ps1'
    if (-not (Test-Path $setter)) { throw "radeon-set.ps1 must sit beside om3n-command.ps1 ($setter not found)" }
    if ($Reset) { & $setter -Setting $Setting -Reset -Simulate:$Simulate }
    elseif ($Value -eq '') { throw 'give -Value <number> or -Reset with -Setting' }
    else { & $setter -Setting $Setting -Value ([int]$Value) -Simulate:$Simulate }
  }
  'cpu' {
    if ([bool]$ControlId -ne [bool]$Value) { throw 'to set a control give both -ControlId and -Value; give neither to read' }
    $tool = Join-Path $PSScriptRoot 'cpu-tune.ps1'
    if (-not (Test-Path $tool)) { throw "$tool must sit beside om3n-command.ps1" }
    if (-not $ControlId) { & $tool; break }
    $out = & $tool -ControlId $ControlId -Value $Value
    $out
    if ($ControlId -ne 0x11B -and ($out -match 'CHANGED 0x0000011B active 0->1')) {
      '--- restoring Vmax Stress (0x11B) to 0, which the service changed on its own'
      & $tool -ControlId 0x11B -Value 0 | Where-Object { $_ -match 'ApplyChanges|CHANGED|controls changed|FAILED|ABORT' }
    }
    if ($ControlId -ne 0x30 -and "$out" -match 'CHANGED 0x00000030 active ([0-9.]+)->') {
      $was = $Matches[1]
      "--- restoring the power limit (0x30) to $was, which the service changed on its own"
      & $tool -ControlId 0x30 -Value $was | Where-Object { $_ -match 'ApplyChanges|CHANGED|controls changed|FAILED|ABORT|already' }
    }
  }
  'status' {
    $c = (Get-Counter '\Thermal Zone Information(*)\Temperature', '\Processor Information(_Total)\% Processor Utility', '\Processor Information(_Total)\% Processor Performance', '\GPU Engine(*engtype_3D)\Utilization Percentage').CounterSamples
    foreach ($z in ($c | Where-Object { $_.Path -like '*thermal zone*' })) { '{0,-22} {1} C' -f $z.InstanceName, [int]($z.CookedValue - 273) }
    Get-PhysicalDisk | ForEach-Object { $r = $_ | Get-StorageReliabilityCounter; if ($r.Temperature) { '{0,-22} {1} C' -f $_.FriendlyName, $r.Temperature } }
    'cpu load               {0:N0} %   performance {1:N0} %' -f ($c | Where-Object { $_.Path -like '*processor utility' }).CookedValue, ($c | Where-Object { $_.Path -like '*processor performance' }).CookedValue
    'gpu 3D load            {0:N0} %' -f (($c | Where-Object { $_.Path -like '*gpu engine*' }) | Measure-Object CookedValue -Sum).Sum
    $auto = Get-AutoProcess
    "fan mode (last set here) $(Get-LastMode)"
    "fan selection          $(if ($auto) { "automatic by CPU temperature (process $($auto.ProcessId))" } else { "$(Get-LastMode) (fixed)" })"
  }
  'light' {
    if ($Mode -eq 'Graphics') {
      if ($Effect -notin 'off', 'saved') { throw 'the graphics card light takes -Effect off or -Effect saved' }
      & (Join-Path $PSScriptRoot 'card-light.ps1') -Do $Effect -Simulate:$Simulate | ForEach-Object { "light: Graphics $_" }
      break
    }
    if ($Effect -eq 'saved') { throw '-Effect saved is for the graphics card light: light Graphics -Effect saved' }
    $zones = @{ Logo = 0; InternalBar = 1; FrontFan = 2; CpuFan = 3 }
    if ($Mode -ne 'Ram' -and -not $zones.ContainsKey($Mode)) { throw 'say which zone: Logo, InternalBar, FrontFan, CpuFan or Ram' }
    $themeColors = @{ unicorn = '236,110,173;207,78,214;111,72,170'; arcane = '15,211,250;191,15,250'; valorant = '36,189,255;255,255,255'
      omen = '11,1,255;11,242,252;243,10,213;158,3,255'; hyperx = '199,0,0;255,0,0;153,0,0;214,0,0' }
    if ($themeColors.ContainsKey($Theme)) {
      if ($Mode -eq 'Ram' -or $Effect -in 'static', 'off', 'vitals', 'audio') { throw "theme $Theme is a color list for an animated effect on a case zone" }
      $Colors = $themeColors[$Theme]; $Theme = 'custom'
    }
    $list = @()
    if ($Colors) {
      if ($Mode -eq 'Ram' -or $Effect -in 'static', 'off', 'vitals', 'audio') { throw '-Colors is for an animated effect on a case zone' }
      foreach ($t in ($Colors -split ';')) {
        $p = @($t -split ',' | ForEach-Object { [int]$_.Trim() })
        if ($p.Count -ne 3 -or ($p | Where-Object { $_ -lt 0 -or $_ -gt 255 })) { throw "-Colors: '$t' is not red,green,blue with each 0-255" }
        $list += , $p
      }
    }
    $needColor = $Effect -notin 'off', 'vitals' -and $Theme -eq 'custom' -and -not ($Mode -eq 'Ram' -and $Effect -eq 'cycle') -and -not $Colors
    if ($needColor -and ($Red -lt 0 -or $Green -lt 0 -or $Blue -lt 0)) { throw 'give the color as three numbers 0-255: red green blue (or -Colors, -Theme galaxy|volcano|jungle|ocean, or -Effect off)' }
    if ($needColor) { $list = @(, @($Red, $Green, $Blue)) }
    if ($Effect -in 'vitals', 'audio' -and $Mode -eq 'Ram') { throw 'vitals and audio are case-zone effects' }
    if ($Effect -eq 'static' -and $Theme -ne 'custom') { throw 'a static color has no theme; give red green blue' }
    if ($Mode -eq 'Ram') {
      if ($Effect -eq 'spiral') { throw 'the RAM has no spiral effect: static, off, breathing, cycle, blinking or wave' }
      if ($Theme -ne 'custom' -and $Effect -ne 'wave') { throw 'on the RAM a theme only exists for wave (any theme name gives the rainbow wave); give red green blue' }
      $b = $Brightness; $k = @{ slow = 0; medium = 1; fast = 2 }[$Speed]
      function Split16([int]$v) { ($v -shr 8), ($v -band 0xFF) }
      $color = @(0xEC, $Red), @(0xED, $Green), @(0xEE, $Blue)
      $body = @(switch ($Effect) {
        'static' { @(0xE4, 9), @(0xDD, 100), @(0xDD, $b); $color }
        'off' { , @(0xE2, 1) }
        'cycle' { $h, $l = Split16 (1312, 857, 437)[$k]; @(0xE3, 4), @(0xD3, $h), @(0xD4, $l), @(0xD5, $h), @(0xD6, $l), @(0xDD, $b) }
        'breathing' { $h, $l = Split16 (6516, 4344, 2172)[$k]; $h2, $l2 = Split16 (450, 300, 150)[$k]
          @(0xE4, 3), @(0xD7, $h), @(0xD8, $l), @(0xD9, $h), @(0xDA, $l), @(0xDB, $h2), @(0xDC, $l2), @(0xDE, $b), @(0xDF, 0); $color }
        'blinking' { $h, $l = Split16 (750, 500, 250)[$k]; @(0xE4, 6), @(0xDB, $h), @(0xDC, $l), @(0xD3, $h), @(0xD4, $l), @(0xDD, $b); $color }
        'wave' {
          if ($Theme -ne 'custom') { $h, $l = Split16 (76, 51, 25)[$k]; @(0xE3, 5), @(0xD1, $h), @(0xD2, $l), @(0xDD, $b) }   # rainbow wave
          else {
            $h, $l = Split16 (315, 212, 107)[$k]
            if ($Direction -eq 0) { @(0xE4, 2), @(0xD1, $h), @(0xD2, $l), @(0xDD, $b) } else { @(0xE4, 8), @(0xD1, $h), @(0xD2, $l), @(0xDD, $b), @(0xDE, $b), @(0xDF, $b) }
            $color
          }
        }
      })
      $seq = @(, @(0xE1, 1)) + @($body) + @(, @(0xE1, 2)) + @(, @(0xE1, 3))
      $what = if ($Effect -eq 'off') { 'off' } elseif ($Effect -eq 'cycle' -or ($Effect -eq 'wave' -and $Theme -ne 'custom')) { "$Effect (built-in colors), speed $Speed" } elseif ($Effect -eq 'static') { "static color $Red, $Green, $Blue" } else { "$Effect, color $Red, $Green, $Blue, speed $Speed" }
      "light: RAM, $what, brightness $b$(if ($Simulate) { ' -- SIMULATE, nothing is sent' })"
      foreach ($s in $seq) {
        if ($Simulate) { '  would write register {0:X2} = {1}' -f $s[0], $s[1]; continue }
        Start-Sleep -Milliseconds 50
        $rc = Invoke-Bios 0x20009 0x0A ([byte[]]($s[0], $s[1], 0, 0))
        if ($rc -ne 0) { throw ('the BIOS returned code {0} for RAM lighting register {1:X2}; stopped there' -f $rc, $s[0]) }
      }
      if (-not $Simulate) { "light: RAM, $($seq.Count) register writes accepted (BIOS return code 0 each)" }
      break
    }
    $zi = $zones[$Mode] + 1
    $what = switch ($Effect) {
      'off' { 'off' }
      'vitals' { "system vitals from $Source, gradient $Preset, for $Seconds s" }
      'audio' { "audio pulse ($Band), color $Red, $Green, $Blue, for $Seconds s" }
      default { if ($Theme -ne 'custom') { "$Effect, theme $Theme" } elseif ($list.Count -gt 1) { "$Effect, $($list.Count) colors" } else { "$Effect, color $($list[0] -join ', ')" } }
    }
    "light: zone $Mode (command zone $zi), $what$(if ($Effect -in 'breathing', 'cycle', 'blinking', 'wave', 'spiral') { ", speed $Speed" })$(if ($Effect -in 'wave', 'spiral') { ", direction $Direction" }), brightness $Brightness, state $State$(if ($Simulate) { ' -- SIMULATE, nothing is sent' })"
    if ($Simulate) { break }
    $sender = Join-Path $PSScriptRoot 'om3n-command-hid.ps1'
    if (-not (Test-Path $sender)) { throw "om3n-command-hid.ps1 must sit beside om3n-command.ps1 ($sender not found)" }
    . $sender
    $common = @{ Zone = $Mode; Brightness = $Brightness; State = $State }
    if ($Effect -in 'vitals', 'audio') {
      $live = Join-Path $PSScriptRoot 'om3n-command-live.ps1'
      if (-not (Test-Path $live)) { throw "om3n-command-live.ps1 must sit beside om3n-command.ps1 ($live not found)" }
      . $live
      $h = Open-LightController
      try {
        $end = (Get-Date).AddSeconds($Seconds); $n = 0; $last = -1
        while ((Get-Date) -lt $end) {
          if ($Effect -eq 'vitals') {
            $v = [Math]::Max(0, [Math]::Min(100, (Get-LiveValue $Source)))
            $null = Send-LightPackets $h (Get-LightPackets @common -Effect vitals -Value $v -Preset $Preset)
            Start-Sleep -Milliseconds 1000
          } else {
            $v = [Math]::Max(0, [Math]::Min(100, (Get-LiveValue $(if ($Band -eq 'level') { 'audio' } else { $Band }))))
            $null = Send-LightPackets $h (Get-LightPackets @common -Effect audio -Value $v -Colors $list)
            Start-Sleep -Milliseconds 100
          }
          $n++
          if ($v -ne $last -and ($n -le 3 -or $n % 10 -eq 0)) { "  frame $n value $v" }; $last = $v
        }
        "light: $n frames written to the controller"
      } finally { Close-LightController $h }
    }
    else { Send-LightZone @common -Effect $Effect -Colors $list -Theme $Theme -Speed $Speed -Direction $Direction }
  }
  'sensors' {
    $c = (Get-Counter @('\Thermal Zone Information(*)\Temperature', '\Processor Information(*)\% Processor Utility', '\Processor Information(*)\Actual Frequency',
        '\Energy Meter(*)\Power', '\Memory\Available Bytes', '\Memory\Committed Bytes', '\GPU Engine(*engtype_3D)\Utilization Percentage',
        '\GPU Adapter Memory(*)\Dedicated Usage', '\Network Interface(*)\Bytes Received/sec', '\Network Interface(*)\Bytes Sent/sec',
        '\PhysicalDisk(*)\Disk Read Bytes/sec', '\PhysicalDisk(*)\Disk Write Bytes/sec') -ErrorAction SilentlyContinue).CounterSamples
    function Pick([string]$like) { $c | Where-Object { $_.Path -like $like } }
    'CPU'
    foreach ($z in (Pick '*thermal zone information*')) { '  {0,-26} {1} C' -f $(if ($z.InstanceName -match 'hptz') { 'temperature (CPU zone)' } else { 'temperature (board zone)' }), [int]($z.CookedValue - 273) }
    foreach ($e in (Pick '*energy meter*' | Where-Object { $_.InstanceName -ne '_total' })) {
      $name = @{ rapl_package0_pkg = 'power, whole package'; rapl_package0_pp0 = 'power, cores'; rapl_package0_pp1 = 'power, integrated graphics'; rapl_package0_dram = 'power, memory' }[$e.InstanceName]
      '  {0,-26} {1:N1} W' -f $(if ($name) { $name } else { $e.InstanceName }), ($e.CookedValue / 1000)
    }
    $util = Pick '*% processor utility'; $freq = Pick '*actual frequency'
    '  {0,-26} {1:N0} %' -f 'load, all cores', ($util | Where-Object { $_.InstanceName -eq '_total' }).CookedValue
    foreach ($u in ($util | Where-Object { $_.InstanceName -match '^\d+,\d+$' } | Sort-Object { [int]($_.InstanceName -split ',')[1] })) {
      $f = ($freq | Where-Object { $_.InstanceName -eq $u.InstanceName }).CookedValue
      '  thread {0,-19} {1,3:N0} %  {2,5:N0} MHz' -f ($u.InstanceName -split ',')[1], $u.CookedValue, $f
    }
    'MEMORY'
    $total = (Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory; $avail = (Pick '*available bytes').CookedValue
    '  {0,-26} {1:N1} of {2:N1} GB' -f 'in use', (($total - $avail) / 1GB), ($total / 1GB)
    '  {0,-26} {1:N1} GB' -f 'committed', ((Pick '*committed bytes').CookedValue / 1GB)
    'GPU'
    '  {0,-26} {1:N0} %' -f '3D load', ((Pick '*gpu engine*') | Measure-Object CookedValue -Sum).Sum
    '  {0,-26} {1:N1} GB' -f 'video memory in use', (((Pick '*gpu adapter memory*') | Measure-Object CookedValue -Maximum).Maximum / 1GB)
    $reader = Join-Path $PSScriptRoot 'radeon-read.ps1'
    $gs = if (Test-Path $reader) { try { & $reader 2>$null | Where-Object { $_ -match '^\s+sensor' } } catch { } }
    if ($gs) { $gs | ForEach-Object { if ($_ -match 'sensor\s+\d+\s+(\S+)\s+=\s+(-?\d+)') { '  {0,-26} {1}' -f $Matches[1].ToLower(), $Matches[2] } } }
    else { '  (the Radeon''s own sensors need the desktop session)' }
    'DRIVES'
    foreach ($d in Get-PhysicalDisk) {
      $r = $d | Get-StorageReliabilityCounter
      '  {0,-26} {1}  hottest {2}  power-on hours {3}  wear {4} %' -f $d.FriendlyName, $(if ($r.Temperature) { "$($r.Temperature) C" } else { 'no temperature' }), $(if ($r.TemperatureMax) { "$($r.TemperatureMax) C" } else { '-' }), $(if ($r.PowerOnHours) { $r.PowerOnHours } else { '-' }), $r.Wear
    }
    foreach ($d in (Pick '*disk read bytes*' | Where-Object { $_.InstanceName -ne '_total' })) {
      $w = (Pick '*disk write bytes*' | Where-Object { $_.InstanceName -eq $d.InstanceName }).CookedValue
      '  disk {0,-21} read {1:N1} MB/s  write {2:N1} MB/s' -f $d.InstanceName, ($d.CookedValue / 1MB), ($w / 1MB)
    }
    'NETWORK'
    foreach ($n in (Pick '*bytes received/sec')) {
      $s = (Pick '*bytes sent/sec' | Where-Object { $_.InstanceName -eq $n.InstanceName }).CookedValue
      '  {0,-40} down {1:N2} Mbit/s  up {2:N2} Mbit/s' -f $n.InstanceName, ($n.CookedValue * 8 / 1e6), ($s * 8 / 1e6)
    }
    "FAN MODE (last set here)     $(Get-LastMode)"
  }
  'display' {
    $tool = Join-Path $PSScriptRoot 'radeon-display.ps1'
    if (-not (Test-Path $tool)) { throw "radeon-display.ps1 must sit beside om3n-command.ps1 ($tool not found)" }
    $adlx = Join-Path $PSScriptRoot 'radeon-adlx.ps1'
    . (Join-Path $PSScriptRoot 'om3n-command-color.ps1')
    $colorSet = { param($n, $k, $v) & $tool -Display $n -Set $k -Value $v -Simulate:$Simulate }
    if ($Mode) {
      if ($Mode -notin 'om3n', 'amd') { throw 'say which color profile: om3n or amd' }
      Invoke-ColorProfile $Mode (Read-DisplayColors @(& $tool)) $colorSet -Simulate:$Simulate
    }
    elseif (-not $Set) { & $tool; "  color profile: $(Get-ColorProfile)"; if (Test-Path $adlx) { '  through the newer interface:'; & $adlx | ForEach-Object { "  $_" } } }
    elseif ($Value -eq '') { throw 'give -Value with -Set' }
    elseif ($Set -in 'freesync', 'vsr', 'integerscaling') {
      if (-not (Test-Path $adlx)) { throw "radeon-adlx.ps1 must sit beside om3n-command.ps1 ($adlx not found)" }
      & $adlx -Feature $Set -Display $Display -Enable ([int]$Value) -Simulate:$Simulate
    }
    else {
      $out = @(& $tool -Display $Display -Set $Set -Value ([int]$Value) -Simulate:$Simulate); $out
      $r = "$($out | Where-Object { "$_" -match '^set ' } | Select-Object -First 1)"
      if ($Set -in $colorKeys -and -not $Simulate -and $r -match 'rc=0') { Save-ColorSlider (Read-DisplayColors @(& $tool)) $Display $Set ([int]$Value) $colorSet }
    }
  }
  'monitor' {
    . (Join-Path $PSScriptRoot 'om3n-command-monitor.ps1')
    if ($Dump) { Get-MonitorDump -Only $Display }
    elseif (-not $Set) { ConvertTo-Json -Depth 6 -Compress (Get-MonitorReport -Only $Display) }
    elseif ($Value -eq '') { throw 'give -Value with -Set' }
    else { Set-MonitorSetting -Index $Display -Id $Set -Value ([int]$Value) -Simulate:$Simulate }
  }
  'memory' {
    $inst = Get-CimInstance -Namespace root\wmi -ClassName hpqBIntM
    $in = New-CimInstance -Namespace root\wmi -ClassName hpqBDataIn -ClientOnly -Property @{ Sign = [byte[]](0x53, 0x45, 0x43, 0x55); Command = [uint32]0x20008; CommandType = [uint32]0x18; Size = [uint32]4; hpqBData = [byte[]](0, 0, 0, 0) }
    $o = (Invoke-CimMethod -InputObject $inst -MethodName hpqBIOSInt128 -Arguments @{ InData = $in }).OutData
    if ($o.rwReturnCode -ne 0) { throw "the BIOS returned code $($o.rwReturnCode) for the memory status" }
    $d = $o.Data; $base = $d[3] * 256 + $d[4]; $fast = $d[5] * 256 + $d[6]
    "memory: in use $(if ($d[0]) { $fast } else { $base }) MHz; profiles on offer $base and $fast MHz; switching supported = $([bool]$d[1]); modules HP-certified = $([bool]$d[2])"
    if (-not $Mode) { break }
    if ($Mode -notin "$base", "$fast") { throw "say which profile for the next boot: $base or $fast" }
    if (-not $d[1]) { throw 'the BIOS reports that switching the memory profile is not supported' }
    $pick = [byte][int]($Mode -eq "$fast")
    "memory: profile for the NEXT boot = $Mode MHz (BIOS command 0x20008 / 0x19, input $pick)$(if ($Simulate) { ' -- SIMULATE, nothing is sent' })"
    if ($Simulate) { break }
    $rc = Invoke-Bios 0x20008 0x19 ([byte[]]($pick, 0, 0, 0))
    if ($rc -ne 0) { throw "the BIOS returned code $rc" }
    'memory: accepted (BIOS return code 0). It takes effect after a restart; the BIOS retrains the memory then.'
  }
  'fan' {
    if ($Mode -notin 'quiet', 'normal', 'turbo', 'auto') { throw 'say which: quiet, normal, turbo or auto' }
    if ($TurboAbove - $Hysteresis -le $QuietBelow) { throw '-TurboAbove minus -Hysteresis must be above -QuietBelow' }
    if (-not (Test-Path $stateDir)) { New-Item -ItemType Directory -Path $stateDir | Out-Null }
    $was = Stop-Auto
    $sf = Join-Path $env:ProgramData 'SkYn3tLab\om3n-command-startup.txt'
    $keep = @(if (Test-Path $sf) { Get-Content $sf | Where-Object { $_.Trim() -and $_ -notmatch '^\s*#' -and $_ -notmatch '^\s*fan\s' } })
    $autoLine = @(if ($Mode -eq 'auto') { "fan auto -QuietBelow $QuietBelow -TurboAbove $TurboAbove -Hysteresis $Hysteresis" })
    if ($autoLine -or (Test-Path $sf)) { Set-Content $sf (@('# om3n-command commands to run at every sign-in, one per line (see "om3n-command.ps1 startup"). Written by the app.') + $keep + $autoLine) }
    if ($Mode -ne 'auto') {
      Set-FanMode $Mode
      "fan selection: $Mode (BIOS return code 0)$(if ($was) { '; the automatic selection was stopped' })"
      break
    }
    $a = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`" profile -Seconds 0 -Background -QuietBelow $QuietBelow -TurboAbove $TurboAbove -Hysteresis $Hysteresis -Interval $Interval -DownAfter $DownAfter"
    $p = Start-Process powershell.exe -ArgumentList $a -WindowStyle Hidden -PassThru
    Set-Content -Path $autoFile -Value $p.Id
    Start-Sleep -Seconds 2
    if (-not (Get-AutoProcess)) { Remove-Item $autoFile -ErrorAction SilentlyContinue; throw "the automatic selection did not stay running; see $autoLog" }
    "fan selection: automatic (quiet below $QuietBelow C, turbo from $TurboAbove C, back down $Hysteresis C below each, after $DownAfter s there; process $($p.Id))"
    'It runs until you choose quiet, normal or turbo, and is started again at every sign-in. Its mode changes are logged to ' + $autoLog
  }
  'lights' {
    $profiles = Get-Looks
    $names = @($profiles.Keys)
    if (-not $names) { throw 'no lighting looks: the built-in ones are missing from the install folder; reinstall the app' }
    if (-not $Mode) { foreach ($n in $names) { "$n"; $profiles[$n] | ForEach-Object { "    light $_" } }; break }
    $name = $names | Where-Object { $_ -eq $Mode } | Select-Object -First 1
    if (-not $name) { throw "no lighting profile named '$Mode'; there is: $($names -join ', ')" }
    "lights: profile $name$(if ($Simulate) { ' -- SIMULATE, nothing is sent' })"
    foreach ($line in $profiles[$name]) {
      if (-not (Test-ToolLine "light $line" @('light'))) { throw "REFUSED: the look $name holds a line the app does not write: '$line'" }
      $words = @($line -split ' ' | Where-Object { $_ }); if ($Simulate) { $words += '-Simulate' }
      $out = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath light @words 2>&1 | ForEach-Object { "$_" } | Where-Object { $_ -match '^light:' }
      $out | ForEach-Object { "  $_" }
      if (-not $Simulate -and $LASTEXITCODE -ne 0) { throw "the profile stopped at '$line': the zone was not accepted" }
    }
    if (-not ($profiles[$name] | Where-Object { $_ -match '^\s*Graphics\b' })) {
      try { & (Join-Path $PSScriptRoot 'card-light.ps1') -Do saved -Simulate:$Simulate | ForEach-Object { "  light: Graphics $_" } }
      catch { "  light: Graphics not changed: $($_.Exception.Message)" }
    }
  }
  'startup' {
    $file = Join-Path $env:ProgramData 'SkYn3tLab\om3n-command-startup.txt'; $task = 'SkYn3tLab-om3n-command-startup'
    $log = Join-Path $stateDir 'om3n-command-startup.log'
    $marker = Join-Path $stateDir 'om3n-command-lastcrash.txt'; $heldFile = Join-Path $stateDir 'om3n-command-held.txt'
    function Get-LastCrash {
      $ev = Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41 } -MaxEvents 1 -ErrorAction SilentlyContinue
      if ($ev) { $ev.TimeCreated.ToString('yyyy-MM-dd HH:mm:ss') } else { '' }
    }
    function Test-Undervolt([string]$line) { $line -match '^\s*cpu\b.*-ControlId\s+(0x22|34|0x4F|79)\b.*-Value\s+-\d' -or $line -match '^\s*gpu\b.*-Setting\s+OD_VOLTAGE\b' }
    function Invoke-StartupLine([string]$line) {
      if (-not (Test-ToolLine $line)) {
        $bad = 'REFUSED: not a line the app writes (a hardware command, its own parameters, plain values)'
        Add-Content $log ('{0:HH:mm:ss} om3n-command {1}  ->  {2}' -f (Get-Date), $line, $bad); return $bad
      }
      $words = @($line -split ' ' | Where-Object { $_ })
      foreach ($try in 1..3) {
        $out = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath @words 2>&1 | ForEach-Object { "$_" }
        $own = @(foreach ($l in $out) { if ($l -match '^--- lines the service logged') { break }; $l })
        $bad = $own | Where-Object { $_ -match 'FAILED|ABORT|REFUSED|Exception|must sit beside' } | Select-Object -First 1
        if (-not $bad) { break }
        Add-Content $log ('{0:HH:mm:ss} try {1} of "{2}" failed: {3}' -f (Get-Date), $try, $line, "$bad".Trim()); Start-Sleep -Seconds 20
      }
      $keep = $out | Where-Object { $_ -match 'ApplyChanges|CHANGED|controls changed|fan selection|written to the controller|accepted|rc=' } | Select-Object -First 6
      Add-Content $log ('{0:HH:mm:ss} om3n-command {1}  ->  {2}' -f (Get-Date), $line, $(if ($bad) { "FAILED: $("$bad".Trim())" } else { ($keep -join ' | ') }))
      $bad
    }
    $lines = @(if (Test-Path $file) { Get-Content $file | Where-Object { $_.Trim() -and $_ -notmatch '^\s*#' } })
    switch ($Mode) {
      '' {
        $t = Get-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue
        "startup: $(if ($t) { "on (task $task, $($t.State))" } else { 'off' })"
        if ($lines) { $lines | ForEach-Object { "    om3n-command $_" } } else { "    (nothing listed in $file)" }
        if (Test-Path $log) { '  last run:'; Get-Content $log -Tail 6 | ForEach-Object { "    $_" } }
      }
      'on' {
        if (-not $lines) { throw "there is nothing to run: put om3n-command commands, one per line, in $file" }
        $me = [Security.Principal.WindowsIdentity]::GetCurrent().Name
        $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`" startup run"
        $trigger = New-ScheduledTaskTrigger -AtLogOn -User $me; $trigger.Delay = 'PT1M'
        $principal = New-ScheduledTaskPrincipal -UserId $me -LogonType Interactive -RunLevel Highest
        Register-ScheduledTask -TaskName $task -Action $action -Trigger $trigger -Principal $principal -Force | Out-Null
        "startup: on. At every sign-in of $me, one minute in, this runs:"; $lines | ForEach-Object { "    om3n-command $_" }
      }
      'off' {
        Unregister-ScheduledTask -TaskName $task -Confirm:$false -ErrorAction SilentlyContinue
        "startup: off (task present = $([bool](Get-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue)))"
      }
      'run' {
        if (-not (Test-Path $stateDir)) { New-Item -ItemType Directory -Path $stateDir | Out-Null }
        $crash = Get-LastCrash
        $known = if (Test-Path $marker) { "$(Get-Content $marker -TotalCount 1)".Trim() } else { $null }
        $isNew = if ($Simulate -and $PretendCrash) { $true } else { $null -ne $known -and $crash -and $crash -gt $known }
        $hold = @(if ($isNew) { $lines | Where-Object { Test-Undervolt $_ } })
        if ($Simulate) {
          'startup run, SIMULATE (nothing is sent, no file is written)'
          "  newest unclean shutdown in the Windows log: $(if ($crash) { $crash } else { 'none' })$(if ($PretendCrash) { '   (pretending it is new)' })"
          "  the one already dealt with: $(if ($null -eq $known) { 'no record yet; a real run would only record the newest one and hold nothing' } else { $known })"
          foreach ($line in $lines) { "  $(if ($line -in $hold) { 'HOLD' } else { 'RUN ' })  om3n-command $line$(if ($line -in $hold) { '   (an undervolt, and the PC went down uncleanly since the last sign-in)' })" }
        }
        else {
          if ($null -eq $known -or $isNew) { Set-Content $marker $crash }
          if ($hold) { Set-Content $heldFile (@($crash) + $hold) } elseif (Test-Path $heldFile) { Remove-Item $heldFile }
          $prior = @(if (Test-Path $log) { Get-Content $log })
          if ($prior.Count -gt 3000) { $prior = $prior[-3000..-1]; Set-Content $log $prior }
          Add-Content $log ('{0:yyyy-MM-dd HH:mm:ss} startup run, {1} command(s)' -f (Get-Date), ($lines.Count - $hold.Count))
          if ($hold) { Add-Content $log ('{0:HH:mm:ss} the PC stopped without a clean shutdown at {1}: {2} undervolt line(s) held back this time: {3}' -f (Get-Date), $crash, $hold.Count, ($hold -join ' | ')) }
          foreach ($line in $lines) { if ($line -notin $hold) { [void](Invoke-StartupLine $line) } }
          Get-Content $log | Select-Object -Skip $prior.Count
        }
      }
      'restore' {
        if (-not (Test-Path $heldFile)) { 'startup: nothing is being held back' }
        else {
          $h = @(Get-Content $heldFile | Select-Object -Skip 1 | Where-Object { $_.Trim() })
          $failed = @(foreach ($line in $h) { $bad = Invoke-StartupLine $line; if ($bad) { "FAILED  om3n-command ${line}: $("$bad".Trim())" } })
          if ($failed) { $failed } else { Remove-Item $heldFile; "startup: put back now: $($h -join ' | ')" }
        }
      }
      'drop' {
        if (-not (Test-Path $heldFile)) { 'startup: nothing is being held back' }
        else {
          $h = @(Get-Content $heldFile | Select-Object -Skip 1 | Where-Object { $_.Trim() })
          Set-Content $file @(Get-Content $file | Where-Object { $_ -notin $h })
          Remove-Item $heldFile
          "startup: taken off the sign-in list: $($h -join ' | ')"
        }
      }
      default { throw 'startup takes: nothing (show), on, off, run, restore or drop' }
    }
  }
  'profile' {
    $current = Get-LastMode
    $end = (Get-Date).AddSeconds($Seconds)
    $start = "profile: quiet below $QuietBelow C, turbo from $TurboAbove C, hysteresis $Hysteresis C, down after $DownAfter s, start mode '$current'$(if ($Simulate) { ', SIMULATE (nothing is sent)' })"
    if ($Background) { Set-Content -Path $autoLog -Value ('{0:yyyy-MM-dd HH:mm:ss} {1}' -f (Get-Date), $start) } else { $start }
    $rank = @{ quiet = 0; normal = 1; turbo = 2 }; $lowSince = $null
    do {
      $t = Get-CpuTemp
      $want = Select-Mode $t $current
      if (-not $Once -and $want -ne $current -and $rank[$want] -lt $rank[$current]) {
        if (-not $lowSince) { $lowSince = Get-Date }
        if (((Get-Date) - $lowSince).TotalSeconds -lt $DownAfter) { $want = $current }
      } else { $lowSince = $null }
      $line = $null
      if ($want -ne $current) {
        if ($Simulate) { $line = '{0:HH:mm:ss} cpu {1} C: would change {2} -> {3}' -f (Get-Date), $t, $current, $want }
        else { Set-FanMode $want; $line = '{0:HH:mm:ss} cpu {1} C: changed {2} -> {3}' -f (Get-Date), $t, $current, $want }
        $current = $want
      } elseif (-not $Background) { $line = '{0:HH:mm:ss} cpu {1} C: stay {2}' -f (Get-Date), $t, $current }
      if ($line) { if ($Background) { Add-Content -Path $autoLog -Value $line } else { $line } }
      if ($Once) { break }
      Start-Sleep -Seconds $Interval
    } while ($Seconds -eq 0 -or (Get-Date) -lt $end)
  }
}
} | ForEach-Object { if ("$_" -cmatch $failPattern) { $soft = $true }; $_ }
$finished = $true
} finally { if ($changes) { Write-Journal "$(if (-not $finished) { 'ERROR' } elseif ($soft) { 'FAIL ' } else { 'END  ' }) om3n-command $what" } }
if ($soft) { exit 2 }
