$colorKeys = @('brightness', 'contrast', 'saturation', 'hue', 'temperature')
function Get-ColorPaths {
  $d = Join-Path $env:ProgramData 'SkYn3tLab'
  @{ dir = $d; profile = Join-Path $d 'om3n-command-color.txt'; picture = Join-Path $d 'om3n-command-color-om3n.txt'; startup = Join-Path $d 'om3n-command-startup.txt' }
}

function Read-DisplayColors([string[]]$listing) {
  $out = @(); $cur = $null
  foreach ($line in $listing) {
    if ("$line" -match '^display (\d+): (.+?)\s+\(adapter.*?(?:, serial ([^)]*))?\)') {
      $key = if ($Matches[3] -and $Matches[3].Trim()) { $Matches[3].Trim() } else { $Matches[2].Trim() }
      $cur = [pscustomobject]@{ index = [int]$Matches[1]; name = $Matches[2].Trim(); key = $key; colors = @{} }; $out += $cur
    } elseif ($cur -and "$line" -match '^\s+(brightness|contrast|saturation|hue|temperature)\s+current=(-?\d+) default=(-?\d+)') {
      $cur.colors[$Matches[1]] = @{ current = [int]$Matches[2]; default = [int]$Matches[3] }
    }
  }
  $out
}

function Get-ColorPicture($displays) {
  $p = Get-ColorPaths
  if (Test-Path $p.picture) {
    return @(Get-Content $p.picture | Where-Object { $_ -match '^([^\t#][^\t]*)\t(brightness|contrast|saturation|hue|temperature)\t(-?\d+)$' } | ForEach-Object {
      $null = $_ -match '^([^\t]+)\t(\w+)\t(-?\d+)$'; @{ key = $Matches[1]; setting = $Matches[2]; value = [int]$Matches[3] } })
  }
  $pic = @()
  if ($displays -and (Test-Path $p.startup)) {
    foreach ($l in (Get-Content $p.startup)) {
      if ($l -match '^\s*display -Display (\d+) -Set (brightness|contrast|saturation|hue|temperature) -Value (-?\d+)\s*$') {
        $d = $displays | Where-Object { $_.index -eq [int]$Matches[1] } | Select-Object -First 1
        if ($d) { $pic += @{ key = $d.key; setting = $Matches[2]; value = [int]$Matches[3] } }
      }
    }
    if ($pic) { Save-ColorPicture $pic }
  }
  $pic
}
function Save-ColorPicture($pic) {
  $p = Get-ColorPaths; if (-not (Test-Path $p.dir)) { New-Item -ItemType Directory -Path $p.dir | Out-Null }
  Set-Content $p.picture (@('# the Om3n monitor picture: monitor (serial number, or name when it has none), setting, value. Written by the app.') +
    @($pic | ForEach-Object { "$($_.key)`t$($_.setting)`t$($_.value)" }))
}
function Get-ColorProfile {
  $p = Get-ColorPaths
  try { $n = (Get-Content $p.profile -ErrorAction Stop | Select-Object -First 1).Trim(); if ($n -in 'om3n', 'amd') { return $n } } catch {}
  if ((Test-Path $p.picture) -or ((Test-Path $p.startup) -and (Get-Content $p.startup | Where-Object { $_ -match '^\s*display -Display \d+ -Set (brightness|contrast|saturation|hue|temperature) ' }))) { 'om3n' } else { 'amd' }
}

function Set-ColorSignin([bool]$on) {
  $p = Get-ColorPaths
  $old = @(if (Test-Path $p.startup) { Get-Content $p.startup })
  $keep = @($old | Where-Object { $_.Trim() -and $_ -notmatch '^\s*#' -and $_ -notmatch '^\s*display -Display \d+ -Set (brightness|contrast|saturation|hue|temperature) ' -and $_ -notmatch '^\s*display (om3n|amd)\s*$' })
  $new = @('# om3n-command commands to run at every sign-in, one per line (see "om3n-command.ps1 startup"). Written by the app.') + $keep + @(if ($on) { 'display om3n' })
  if (-not $old.Count -and -not $on) { return }
  if (($old -join "`n") -ne ($new -join "`n")) { Set-Content $p.startup $new }
}

function Invoke-ColorProfile([string]$name, $displays, [scriptblock]$set, [switch]$Simulate) {
  if ($name -notin 'om3n', 'amd') { throw 'say which: om3n or amd' }
  $pic = @(if ($name -eq 'om3n') { Get-ColorPicture $displays })
  $ok = $true
  foreach ($d in $displays) {
    foreach ($k in $colorKeys) {
      if (-not $d.colors.ContainsKey($k)) { continue }
      $e = $pic | Where-Object { $_.key -eq $d.key -and $_.setting -eq $k } | Select-Object -First 1
      $want = if ($e) { $e.value } else { $d.colors[$k].default }
      if ($d.colors[$k].current -eq $want) { "$($d.name): $k already $want"; continue }
      $r = "$(@(& $set $d.index $k $want) | Where-Object { "$_" -match '^set ' } | Select-Object -First 1)"
      "$($d.name): $k $($d.colors[$k].current) -> $want ($r)"
      if ($r -notmatch 'rc=0') { $ok = $false }
    }
  }
  if (-not $displays) { 'no monitor answered' }
  if ($Simulate) { return }
  $p = Get-ColorPaths; if (-not (Test-Path $p.dir)) { New-Item -ItemType Directory -Path $p.dir | Out-Null }
  if ((Get-Content $p.profile -ErrorAction SilentlyContinue | Select-Object -First 1) -ne $name) { Set-Content $p.profile $name }
  Set-ColorSignin ($name -eq 'om3n')
  "color profile: $name$(if (-not $ok) { ' (a monitor refused a setting, see above)' })"
}

function Save-ColorSlider($displays, [int]$index, [string]$setting, [int]$value, [scriptblock]$set) {
  $d = $displays | Where-Object { $_.index -eq $index } | Select-Object -First 1
  if (-not $d -or -not $d.colors.ContainsKey($setting)) { return }
  $was = Get-ColorProfile
  $pic = @(Get-ColorPicture $displays | Where-Object { -not ($_.key -eq $d.key -and $_.setting -eq $setting) })
  if ($value -ne $d.colors[$setting].default) { $pic += @{ key = $d.key; setting = $setting; value = $value } }
  Save-ColorPicture $pic
  $d.colors[$setting].current = $value
  if ($was -ne 'om3n') { Invoke-ColorProfile 'om3n' $displays $set }
  else { if ((Get-Content (Get-ColorPaths).profile -ErrorAction SilentlyContinue | Select-Object -First 1) -ne 'om3n') { Set-Content (Get-ColorPaths).profile 'om3n' }; Set-ColorSignin $true; "kept in the Om3n picture: $($d.name) $setting $value" }
}
