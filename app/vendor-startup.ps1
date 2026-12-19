param([ValidateSet('show', 'off', 'on', 'guard', 'enforce')][string]$Mode = 'show', [switch]$CloseNow)
$tasks = 'OmenInstallMonitor*', 'OmenOverlay*', 'StartCN', 'StartDVR'
$services = 'HPOmenCap', 'HPAppHelperCap', 'HPDiagsCap', 'HPNetworkCap', 'HPSysInfoCap', 'HpTouchpointAnalyticsService'
$hub = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData\AD2F1837.OMENCommandCenter_v10z8vjag6ke6\OmenBackground'
$bgKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; $bgName = 'LetAppsRunInBackground_ForceDenyTheseApps'; $hubPfn = 'AD2F1837.OMENCommandCenter_v10z8vjag6ke6'
function Get-BgDenied { @((Get-ItemProperty $bgKey -Name $bgName -ErrorAction SilentlyContinue).$bgName | Where-Object { $_ }) }
$running = 'OmenCommandCenterBackground', 'OmenBGMonitor', 'OmenInstallMonitor', 'OverlayHelper', 'RadeonSoftware', 'cncmd', 'AMDRSServ', 'AMDRSSrcExt', 'amdow'

$guardTask = 'SkYn3tLab-om3n-command-vendor-guard'
$guardLog = Join-Path $env:ProgramData 'SkYn3tLab\om3n-command-vendor-guard.log'
function Test-ChoiceOff { (Get-BgDenied) -contains $hubPfn }

function Set-VendorOff([switch]$Close) {
  Get-ScheduledTask -TaskName $tasks -ErrorAction SilentlyContinue | Disable-ScheduledTask | Out-Null
  if (Test-Path $hub) { Set-ItemProperty $hub -Name State -Value 1 -Type DWord }
  if (-not (Test-Path $bgKey)) { New-Item $bgKey -Force | Out-Null }
  if ($null -eq (Get-ItemProperty $bgKey -Name LetAppsRunInBackground -ErrorAction SilentlyContinue)) { New-ItemProperty $bgKey -Name LetAppsRunInBackground -Value 0 -PropertyType DWord | Out-Null }
  New-ItemProperty $bgKey -Name $bgName -Value ([string[]]@(@(Get-BgDenied) + $hubPfn | Select-Object -Unique)) -PropertyType MultiString -Force | Out-Null
  Get-Service $services -ErrorAction SilentlyContinue | Set-Service -StartupType Disabled
  if ($Close) {
    Stop-Process -Name $running -Force -ErrorAction SilentlyContinue
    Get-Service $services -ErrorAction SilentlyContinue | Stop-Service -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 3
  }
}

function Set-Guard {
  $svc = New-Object -ComObject Schedule.Service; $svc.Connect(); $root = $svc.GetFolder('\')
  if (-not (Test-ChoiceOff)) {
    try { $root.DeleteTask($guardTask, 0) } catch { }
    return
  }
  $def = $svc.NewTask(0)
  $def.RegistrationInfo.Description = 'Om3n Command: keeps OMEN Gaming Hub, HP''s services and AMD Software from starting after a driver install turns them back on (vendor-startup.ps1 enforce).'
  $def.Principal.UserId = 'S-1-5-18'; $def.Principal.LogonType = 5; $def.Principal.RunLevel = 1
  $def.Settings.MultipleInstances = 2; $def.Settings.ExecutionTimeLimit = 'PT5M'; $def.Settings.Priority = 7
  $def.Settings.DisallowStartIfOnBatteries = $false; $def.Settings.StopIfGoingOnBatteries = $false; $def.Settings.StartWhenAvailable = $true
  [void]$def.Triggers.Create(8)
  $amd = "*[System[(EventID=106 or EventID=140)]] and *[EventData[Data[@Name='TaskName']='\StartCN' or Data[@Name='TaskName']='\StartDVR']]"
  $wu = "*[System[Provider[@Name='Microsoft-Windows-WindowsUpdateClient'] and EventID=19]]"
  foreach ($q in @(@('Microsoft-Windows-TaskScheduler/Operational', $amd), @('System', $wu))) {
    $t = $def.Triggers.Create(0); $t.Delay = 'PT30S'
    $t.Subscription = "<QueryList><Query Id=`"0`" Path=`"$($q[0])`"><Select Path=`"$($q[0])`">$([Security.SecurityElement]::Escape($q[1]))</Select></Query></QueryList>"
  }
  $a = $def.Actions.Create(0); $a.Path = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
  $a.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`" enforce"
  [void]$root.RegisterTaskDefinition($guardTask, $def, 6, $null, $null, 5)
}

if ($Mode -eq 'enforce') {
  if (-not (Test-ChoiceOff)) { return }
  $back = @(Get-ScheduledTask -TaskName $tasks -ErrorAction SilentlyContinue | Where-Object { $_.State -ne 'Disabled' } | ForEach-Object { 'task ' + ($_.TaskName -replace '-sid-.*', '') }) +
          @(Get-Service $services -ErrorAction SilentlyContinue | Where-Object { $_.StartType -ne 'Disabled' } | ForEach-Object { 'service ' + $_.Name })
  if (-not $back) { return }
  $up = @(Get-Process -Name $running -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name -Unique)
  Set-VendorOff -Close
  $left = @(Get-ScheduledTask -TaskName $tasks -ErrorAction SilentlyContinue | Where-Object { $_.State -ne 'Disabled' }).Count + @(Get-Service $services -ErrorAction SilentlyContinue | Where-Object { $_.StartType -ne 'Disabled' }).Count
  Add-Content $guardLog ('{0:yyyy-MM-dd HH:mm:ss} turned off: {1}; closed: {2}; still on afterwards: {3}' -f (Get-Date), ($back -join ', '), $(if ($up) { $up -join ', ' } else { 'none' }), $left)
  return
}
if ($Mode -eq 'off') { Set-VendorOff -Close:$CloseNow; Set-Guard }
if ($Mode -eq 'guard') { Set-Guard }
if ($Mode -eq 'on') {
  Get-ScheduledTask -TaskName $tasks -ErrorAction SilentlyContinue | Enable-ScheduledTask | Out-Null
  if (Test-Path $hub) { Set-ItemProperty $hub -Name State -Value 2 -Type DWord }
  $left = [string[]]@(Get-BgDenied | Where-Object { $_ -ne $hubPfn })
  if ($left) { New-ItemProperty $bgKey -Name $bgName -Value $left -PropertyType MultiString -Force | Out-Null } else { Remove-ItemProperty $bgKey -Name $bgName -ErrorAction SilentlyContinue }
  Get-Service $services -ErrorAction SilentlyContinue | Set-Service -StartupType Automatic
  Get-Service $services -ErrorAction SilentlyContinue | Start-Service -ErrorAction SilentlyContinue
  Set-Guard
}

Get-ScheduledTask -TaskName $tasks -ErrorAction SilentlyContinue | ForEach-Object { '{0,-9} task {1}' -f $(if ($_.State -eq 'Disabled') { 'off' } else { 'on' }), ($_.TaskName -replace '-sid-.*', '') }
if (Test-Path $hub) { '{0,-9} Gaming Hub startup task' -f $(if ((Get-ItemProperty $hub).State -eq 2) { 'on' } else { 'off' }) } else { 'missing   Gaming Hub startup task' }
'{0,-9} Gaming Hub background tasks' -f $(if (Test-ChoiceOff) { 'off' } else { 'on' })
'{0,-9} guard task (turns them off again after a driver install)' -f $(if (Get-ScheduledTask -TaskName $guardTask -ErrorAction SilentlyContinue) { 'on' } else { 'off' })
if (Test-Path $guardLog) { 'guard last: ' + (Get-Content $guardLog -Tail 1) }
Get-Service $services -ErrorAction SilentlyContinue | ForEach-Object { '{0,-9} service {1} ({2})' -f $(if ($_.StartType -eq 'Disabled') { 'off' } else { 'on' }), $_.Name, "$($_.Status)".ToLower() }
$up = Get-Process -Name $running -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name -Unique
if ($up) { 'running:  ' + ($up -join ', ') } else { 'running:  none' }
