# Two-Car Garages installer. Run "Install Two-Car Garages.bat", or:
#   powershell -ExecutionPolicy Bypass -File install.ps1 [-GameDir <folder>] [-ModsFolder <folder>,...]
#     [-SavesFolder <folder>,...] [-NoAutoDetect] [-SkipSaves] [-DryRun] [-Yes]
param(
  [string]$GameDir,
  [string[]]$ModsFolder = @(),
  [string[]]$SavesFolder = @(),
  [switch]$NoAutoDetect,
  [switch]$SkipSaves,
  [switch]$DryRun,
  [switch]$Yes
)
. (Join-Path $PSScriptRoot 'common.ps1')
$Root = Split-Path $PSScriptRoot -Parent
$Garages = Join-Path $Root 'data\garages.json'
$Helper = Join-Path $PSScriptRoot 'twocar.js'
$garageList = (Get-Content $Garages -Raw | ConvertFrom-Json).garages

Write-Host "Two-Car Garages ${ModVersion}: makes $($garageList.Count) one-car garages hold two cars (GTA VI 1.0.2.1, story mode)."
if ($DryRun) { Write-Warn 'Dry run: builds and checks everything, installs and writes nothing.' } else { Assert-GameClosed }

# ---- 1. the game ---------------------------------------------------------------------------------------------
Write-Step 'Game folder'
$game = Find-GameDir $GameDir
if (-not $game -or -not (Test-Path (Join-Path $game 'game_scarlett_master.exe'))) { Stop-Install 'no game folder (the one with game_scarlett_master.exe).' }
$story = Join-Path $game 'pack\story000\story000.rpf'
if (-not (Test-Path $story)) { Stop-Install "no pack\story000\story000.rpf in $game." }
New-Item -ItemType Directory -Force $App | Out-Null
@{ GameDir = $game } | ConvertTo-Json | Set-Content (Join-Path $App 'config.json')
Write-Ok $game

# ---- 2. where to install -------------------------------------------------------------------------------------
Write-Step 'Finding your launchers'
$mods = New-Object System.Collections.ArrayList
$saves = New-Object System.Collections.ArrayList
$labels = @{}   # folder -> which launcher it's for, shown in the list
function Add-Unique($list, $p, $label) {
  if (-not $p) { return }
  $full = Resolve-RealPath $p                          # one entry per real folder, junctions followed
  $given = [IO.Path]::GetFullPath($p).TrimEnd('\')
  $have = $list | Where-Object { $_ -ieq $full }
  if (-not $have) { [void]$list.Add($full); $labels[$full.ToLower()] = $label + $(if ($given -ine $full) { ", via $given" } else { '' }) }
  elseif ($labels[$full.ToLower()] -notlike "*$label*") { $labels[$full.ToLower()] += " = $label (the same folder)" }
}
function Add-Saves($p, $label) {
  if (-not $p) { return }
  foreach ($c in @((Join-Path $p '7952987A\saves'), (Join-Path $p 'saves'), $p)) {
    if ((Test-Path $c) -and (Split-Path $c -Leaf) -ieq 'saves') { Add-Unique $saves $c $label; return }
  }
}
$victoryHome = if ($env:VICTORY_HOME) { $env:VICTORY_HOME } else { Join-Path $env:LOCALAPPDATA 'victory' }
$darnerHome = if ($env:DARNER_HOME) { $env:DARNER_HOME } else { Join-Path $env:LOCALAPPDATA 'darner' }
$larpHome = Join-Path $env:LOCALAPPDATA 'larp'
if (-not $NoAutoDetect) {
  if (Test-Path $larpHome) {
    Add-Unique $mods (Join-Path $larpHome 'mods') 'larp / LarpCity and larp builds made from source'
    Add-Saves (Join-Path $larpHome 'data') 'larp / LarpCity / larp-more-better (their shared saves folder)'
  }
  if (Test-Path $victoryHome) { Add-Unique $mods (Join-Path $victoryHome 'mods') 'VIctory'; Add-Saves (Join-Path $victoryHome 'data') 'VIctory' }
  if (Test-Path $darnerHome) { Add-Unique $mods (Join-Path $darnerHome 'mods') 'darner'; Add-Saves (Join-Path $darnerHome 'data') 'darner' }
  if ($env:LARP_MODS_DIR) { Add-Unique $mods $env:LARP_MODS_DIR 'LARP_MODS_DIR' }
  if ($env:LARP_DATA_DIR) { Add-Saves $env:LARP_DATA_DIR 'LARP_DATA_DIR' }
  Write-Note 'larp / LarpCity, VIctory and darner use fixed folders (found). Now looking for VODKA and larp release'
  Write-Note 'packages like larp-more-better, which keep their mods beside themselves; this can take a minute...'
  foreach ($v in (Find-LayerExes 'vodka.exe' 5)) { Add-Unique $mods (Join-Path $v.DirectoryName 'mods') 'VODKA'; Add-Saves (Join-Path $v.DirectoryName 'data') 'VODKA (portable)' }
  # larp release packages (larp-more-better...) have larp-launcher.exe and load <its folder>\mods; larp itself (and
  # builds made from source) read %LOCALAPPDATA%\larp\mods, found above. Old larp.exe copies are not searched.
  foreach ($l in (Find-LayerExes 'larp-launcher.exe' 6)) { Add-Unique $mods (Join-Path $l.DirectoryName 'mods') 'larp release package (larp-more-better...)'; Add-Saves (Join-Path $l.DirectoryName 'data') 'larp release package (portable)' }
  # A folder on another drive would need its own 20 GB copy: only when you add it yourself.
  $home0 = Split-Path $env:LOCALAPPDATA -Qualifier
  $other = @($mods | Where-Object { (Split-Path $_ -Qualifier) -ine $home0 })
  foreach ($o in $other) { [void]$mods.Remove($o); Write-Warn "found $o, on another drive: not included (it would need its own 20 GB copy; add it below if you want it)" }
}
# (powershell -File passes "a,b" as one string: split lists here)
foreach ($m in ($ModsFolder | ForEach-Object { $_ -split '[,;]' } | Where-Object { $_.Trim() })) { Add-Unique $mods $m.Trim() 'given with -ModsFolder' }
foreach ($s in ($SavesFolder | ForEach-Object { $_ -split '[,;]' } | Where-Object { $_.Trim() })) { Add-Saves $s.Trim() 'given with -SavesFolder' }

function Show-Plan {
  Write-Host ''
  Write-Host 'The mod goes into these mods folders:'
  if ($mods.Count -eq 0) { Write-Warn '(none found)' } else { $mods | ForEach-Object { Write-Note ($_ + '   [' + $labels[$_.ToLower()] + ']') } }
  Write-Host ('These saves folders get their garages upgraded. Each is backed up first, to ' + (Join-Path $App 'save-backups') + ':')
  if ($SkipSaves) { Write-Warn '(skipped: -SkipSaves)' } elseif ($saves.Count -eq 0) { Write-Warn '(none found)' } else { $saves | ForEach-Object { Write-Note ($_ + '   [' + $labels[$_.ToLower()] + ']') } }
}
Show-Plan
if (-not $Yes) {
  Write-Host ''
  Write-Host 'Most people just press Enter here.' -ForegroundColor Cyan
  Write-Host 'Only if a launcher of yours keeps its mods or saves somewhere custom (a launch script setting'
  Write-Host 'LARP_DATA_DIR or LARP_MODS_DIR, a portable install) and it is missing above: paste that folder.'
  while ($true) {
    $p = (Read-Host 'Paste a folder, or press Enter to continue').Trim('"', ' ')
    if (-not $p) { break }
    Write-Note 'checking it...'
    if (-not (Test-Path $p)) { Write-Warn "no such folder: $p"; continue }
    if ((Split-Path $p -Leaf) -ieq 'mods') {
      $before = $mods.Count; Add-Unique $mods $p 'added by you'
      if ($mods.Count -gt $before) { Write-Ok ('added as a MODS folder: ' + $mods[$mods.Count - 1]) } else { Write-Warn 'that mods folder is already in the list' }
    } else {
      $before = $saves.Count; Add-Saves $p 'added by you'
      if ($saves.Count -gt $before) { Write-Ok ('added as a SAVES folder: ' + $saves[$saves.Count - 1]) }
      else {
        $already = @($saves | Where-Object { $_ -ieq [IO.Path]::GetFullPath((Join-Path $p '7952987A\saves')).TrimEnd('\') -or $_ -ieq [IO.Path]::GetFullPath($p).TrimEnd('\') })
        if ($already) { Write-Warn 'that saves folder is already in the list' } else { Write-Warn 'not a mods folder, and no saves in it (expected ...\data or ...\saves)' }
      }
    }
  }
  Write-Host ''
  Write-Host 'The final list (check the folders you added are in it):' -ForegroundColor Cyan
  Show-Plan
}
if ($mods.Count -eq 0) { Stop-Install 'no mods folder to install into. Run again with -ModsFolder <folder>.' }
Write-Host ''
Write-Note 'The mod adds about 10 MB to each mods folder: two small edited archives, which the mod loader gives the'
Write-Note 'game as loose files. Nothing of the game is rebuilt. (Version 1.0.x wrote a 20 GB archive copy; it is removed.)'
if (-not $Yes) {
  $a = Read-Host 'Install now? (Y/N)'
  if ($a -notmatch '^[Yy]') { Write-Host 'Cancelled: nothing was changed.'; exit 0 }
}

# ---- 3. tools ---------------------------------------------------------------------------------------------------
Write-Step 'Tools'
$vicerpf = Get-Vicerpf; Write-Ok "vicerpf: $vicerpf"
$loader = Get-Loader; Write-Ok "mod loader ${LoaderVersion}: $loader"
$node = Get-Node; Write-Ok "Node.js: $node"
$exe = Join-Path $game 'game_scarlett_master.exe'

# ---- 4. build the edit from your own game files ------------------------------------------------------------------
Write-Step 'Building the edit from your game files'
$work = Join-Path $App 'build'
if (Test-Path $work) { Remove-Item $work -Recurse -Force }
New-Item -ItemType Directory -Force $work | Out-Null
# 1. the two small archives, as your game has them
$orig = Join-Path $work 'orig'
Invoke-Vicerpf $vicerpf @('extract', $story, '-p', 'data/itemdatabase/catalog_sp.rpf', '-o', $orig, '--exe', $exe)
Invoke-Vicerpf $vicerpf @('extract', $story, '-p', 'levels/americas/script_data.rpf', '-o', $orig, '--exe', $exe)
$origCat = Join-Path $orig 'story000.rpf\data\itemdatabase\catalog_sp.rpf'
$origRea = Join-Path $orig 'story000.rpf\levels\americas\script_data.rpf'
if (-not (Test-Path $origCat) -or -not (Test-Path $origRea)) { Stop-Install 'vicerpf did not extract the two archives (is this build 1.0.2.1?).' }
# 2. their garage data as XML, and the garage changes on it
Invoke-Vicerpf $vicerpf @('convert', "$origCat/catalog_sp.zmt", '-o', (Join-Path $work 'catalog'), '--exe', $exe)
Invoke-Vicerpf $vicerpf @('convert', "$origRea/realestate_data.zmt", '-o', (Join-Path $work 'realestate'), '--exe', $exe)
$cat = @(Get-ChildItem (Join-Path $work 'catalog') -Recurse -Filter *.zmt.xml)
$rea = @(Get-ChildItem (Join-Path $work 'realestate') -Recurse -Filter *.zmt.xml)
if ($cat.Count -ne 1 -or $rea.Count -ne 1) { Stop-Install 'vicerpf did not convert the two files (is this build 1.0.2.1?).' }
$edits = Join-Path $work 'edits'
& $node $Helper build $cat[0].FullName $rea[0].FullName $Garages $edits
if ($LASTEXITCODE -ne 0) { Stop-Install 'building the edit failed (see above).' }
$editCat = Join-Path $edits 'pack\story000\story000.rpf\data\itemdatabase\catalog_sp.rpf\catalog_sp.zmt.xml'
$editRea = Join-Path $edits 'pack\story000\story000.rpf\levels\americas\script_data.rpf\realestate_data.zmt.xml'
# 3. rebuild just those two archives: a small folder holding them stands in for the game folder
$mini = Join-Path $work 'mini'; $miniMod = Join-Path $work 'mini-mod'; $packed = Join-Path $work 'packed'
New-Item -ItemType Directory -Force $mini, (Join-Path $miniMod 'catalog_sp.rpf'), (Join-Path $miniMod 'script_data.rpf') | Out-Null
Copy-Item $origCat, $origRea $mini
Copy-Item $editCat (Join-Path $miniMod 'catalog_sp.rpf')
Copy-Item $editRea (Join-Path $miniMod 'script_data.rpf')
Invoke-Vicerpf $vicerpf @('mod', 'pack', $mini, $miniMod, '-o', $packed, '--exe', $exe)
$newCat = Join-Path $packed 'catalog_sp.rpf'; $newRea = Join-Path $packed 'script_data.rpf'
if (-not (Test-Path $newCat) -or -not (Test-Path $newRea)) { Stop-Install 'vicerpf did not write the two archives.' }
# 4. check: read back, they hold exactly the garage changes
$check = Join-Path $work 'check'
Invoke-Vicerpf $vicerpf @('convert', "$newCat/catalog_sp.zmt", '-o', $check, '--exe', $exe)
Invoke-Vicerpf $vicerpf @('convert', "$newRea/realestate_data.zmt", '-o', $check, '--exe', $exe)
function Get-XmlData($f) { ((Get-Content $f -Raw) -replace "`r", '' -replace '(?m)^\s*<!--.*-->\s*\n', '') }   # the data, without comments
foreach ($pair in @(@('catalog_sp.zmt.xml', $editCat), @('realestate_data.zmt.xml', $editRea))) {
  $back = @(Get-ChildItem $check -Recurse -Filter $pair[0])
  if ($back.Count -ne 1 -or (Get-XmlData $back[0].FullName) -ne (Get-XmlData $pair[1])) {
    Stop-Install "the rebuilt $($pair[0]) does not read back as the garage changes."
  }
}
Write-Ok ('built and checked: two archives, {0:N1} MB' -f (((Get-Item $newCat).Length + (Get-Item $newRea).Length) / 1MB))

# ---- 5. install into each mods folder --------------------------------------------------------------------------
# 1.0.x wrote a rebuilt 20 GB story000.rpf (vicerpf mod install) or a hard link to one: take it out of this folder.
function Remove-OldArchive($m, $prev) {
  $mj = Join-Path $m 'vicerpf\mods.json'
  if ((Test-Path $mj) -and ((Get-Content $mj -Raw | ConvertFrom-Json).mods | Where-Object { $_.name -eq $ModName })) {
    Invoke-Vicerpf $vicerpf @('mod', 'uninstall', $game, $ModName, '--mods', $m)
    Write-Ok "$m : the 1.0.x archive copy is removed"
  } elseif ($prev -and $prev.Method -eq 'link' -and (Test-Path (Join-Path $m $ArchiveRel))) {
    Remove-Item (Join-Path $m $ArchiveRel) -Force
    Write-Ok "$m : the 1.0.x shared archive link is removed"
  }
  foreach ($d in @('rpf\pack\story000', 'rpf\pack', 'rpf')) {
    $p = Join-Path $m $d
    if ((Test-Path $p) -and -not (Get-ChildItem $p -Recurse -File | Where-Object { $_.Name -ne 'vicerpf-signed.txt' })) { Remove-Item $p -Recurse -Force }
  }
}
$old = Read-Record
$installed = New-Object System.Collections.ArrayList
if (-not $DryRun) {
  Write-Step 'Installing'
  Assert-GameClosed
  foreach ($m in $mods) {
    New-Item -ItemType Directory -Force $m | Out-Null
    $prev = if ($old) { $old.Mods | Where-Object { $_.Path -ieq $m } } else { $null }
    Remove-OldArchive $m $prev
    # the mod loader: 0.2 or newer reads loose files
    $dll = Join-Path $m 'vicerpf_mods.dll'
    $added = [bool]($prev -and $prev.AddedLoader)
    if (-not (Test-Path $dll)) { Copy-Item $loader $dll; $added = $true; Write-Ok "$m : mod loader $LoaderVersion added" }
    else {
      $h = (Get-FileHash $dll -Algorithm SHA256).Hash.ToLower()
      if ($h -eq $LoaderSha256) { }
      elseif ($OlderLoaders.ContainsKey($h)) { Copy-Item $loader $dll -Force; Write-Ok "$m : mod loader updated from $($OlderLoaders[$h]) to $LoaderVersion" }
      else { Write-Warn "$m : another build of the mod loader is here, left alone (loose files need vicerpf-modloader 0.2 or newer)" }
    }
    # the two small archives, as loose files under the story pack's mount
    $dst = Join-Path $m $LooseRel
    if (Test-Path $dst) { Remove-Item $dst -Recurse -Force }
    foreach ($pair in @(@($newCat, $LooseFiles[0]), @($newRea, $LooseFiles[1]))) {
      $to = Join-Path $dst $pair[1]
      New-Item -ItemType Directory -Force (Split-Path $to) | Out-Null
      Copy-Item $pair[0] $to
    }
    [void]$installed.Add([pscustomobject]@{ Path = $m; Method = 'loose'; AddedLoader = $added })
    Write-Ok "$m : installed"
  }
  $keep = if ($old) { @($old.Mods | Where-Object { $p = $_.Path; -not ($mods | Where-Object { $_ -ieq $p }) }) } else { @() }
  @{ Version = $ModVersion; Game = $game; Date = (Get-Date -Format s); Mods = @($installed) + $keep; Saves = @($saves) } |
    ConvertTo-Json -Depth 4 | Set-Content $Record
}

# ---- 6. saves -------------------------------------------------------------------------------------------------------
if (-not $SkipSaves -and $saves.Count) {
  Write-Step 'Upgrading the garages you own in your saves'
  $html = Join-Path $App 'editor.html'; $core = Join-Path $App 'savecore'
  Get-Download $EditorUrl $html
  & $node $Helper extract-core $html $core
  if ($LASTEXITCODE -ne 0) { Stop-Install 'could not prepare the save editor core (see above). The mod is installed; run this again later for the saves.' }
  foreach ($s in $saves) {
    Write-Note $s
    if ($DryRun) { & $node $Helper saves $core $s $Garages; continue }
    Assert-GameClosed
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backup = Join-Path $App ('save-backups\' + (($s -replace '[:\\/]+', '_').Trim('_')) + '-' + $stamp)
    Copy-Item $s $backup -Recurse
    Write-Note "backed up to $backup"
    & $node $Helper saves $core $s $Garages --write
    if ($LASTEXITCODE -eq 2) { Write-Warn 'some saves were left alone (see above); they keep their 1-car garages.' }
    elseif ($LASTEXITCODE -ne 0) { Stop-Install "upgrading $s failed. Your backup is in $backup." }
  }
}

Write-Host ''
if ($DryRun) { Write-Host 'Dry run finished: nothing was installed or written.' -ForegroundColor Green; exit 0 }
Write-Host 'Done. Start the game through your launcher as usual.' -ForegroundColor Green
Write-Host 'Your owned garages from the list now hold two cars. Save backups are in:'
Write-Host "   $(Join-Path $App 'save-backups')"
