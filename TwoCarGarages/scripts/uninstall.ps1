# Two-Car Garages uninstaller. Run "Uninstall Two-Car Garages.bat", or:
#   powershell -ExecutionPolicy Bypass -File uninstall.ps1 [-Yes]
# Takes the mod out of every mods folder the installer put it in. Saves are not changed: an upgraded garage keeps
# its second slot in the save, but without the mod the game shows one car there; the second car stays registered
# (take it out and it becomes your personal car, as with any car).
param([switch]$Yes)
. (Join-Path $PSScriptRoot 'common.ps1')

$rec = Read-Record
if (-not $rec -or -not $rec.Mods) { Write-Host ('Two-Car Garages is not installed (no install record in ' + $App + ').'); exit 0 }
Assert-GameClosed
Write-Host 'Two-Car Garages will be removed from:'
$rec.Mods | ForEach-Object { Write-Host "   $($_.Path)" }
Write-Host ''
Write-Host 'Before you remove it: a garage with two cars shows only one without the mod. The second car is not lost;'
Write-Host 'it stays registered. If you want it parked somewhere, drive it out of the garage first.'
if (-not $Yes) {
  $a = Read-Host 'Remove now? (Y/N)'
  if ($a -notmatch '^[Yy]') { Write-Host 'Cancelled: nothing was changed.'; exit 0 }
}

$vicerpf = $null
# shared copies first: they point at a vicerpf-installed folder's archive
foreach ($m in @($rec.Mods | Sort-Object { if ($_.Method -eq 'vicerpf') { 1 } else { 0 } })) {
  Write-Step $m.Path
  if (-not (Test-Path $m.Path)) { Write-Warn 'folder is gone, nothing to do'; continue }
  $archive = Join-Path $m.Path $ArchiveRel
  if ($m.Method -eq 'loose') {
    $dst = Join-Path $m.Path $LooseRel
    if (Test-Path $dst) { Remove-Item $dst -Recurse -Force; Write-Ok 'removed its loose files' }
    $looseDir = Join-Path $m.Path 'loose'
    if ((Test-Path $looseDir) -and -not (Get-ChildItem $looseDir -Force)) { Remove-Item $looseDir -Force }
  } elseif ($m.Method -eq 'link') {
    if (Test-Path $archive) { Remove-Item $archive -Force; Write-Ok 'removed the shared copy' }
  } else {
    if (-not $vicerpf) { $vicerpf = Get-Vicerpf }
    Invoke-Vicerpf $vicerpf @('mod', 'uninstall', $rec.Game, $ModName, '--mods', $m.Path)
    Write-Ok 'removed with vicerpf'
  }
  $rpf = Join-Path $m.Path 'rpf'
  $left = if (Test-Path $rpf) { @(Get-ChildItem $rpf -Recurse -File | Where-Object { $_.Extension -ne '.txt' }) } else { @() }
  $looseLeft = Test-Path (Join-Path $m.Path 'loose')          # other mods' loose files still need the loader
  if ($m.AddedLoader -and $left.Count -eq 0 -and -not $looseLeft) {
    Remove-Item (Join-Path $m.Path 'vicerpf_mods.dll') -Force -ErrorAction SilentlyContinue
    if (Test-Path $rpf) { Remove-Item $rpf -Recurse -Force }
    Write-Ok 'removed the mod loader the installer had added (no other mods there use it)'
  }
}
Remove-Item $Record -Force
Write-Host ''
Write-Host 'Two-Car Garages is removed. Your save backups are still in:' -ForegroundColor Green
Write-Host "   $(Join-Path $App 'save-backups')"
