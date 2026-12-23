# Two-Car Garages: shared parts of install.ps1 and uninstall.ps1 (Windows PowerShell 5.1).
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$ModName = 'twocar-garages'
$ModVersion = '1.1.0'
$App = Join-Path $env:LOCALAPPDATA 'TwoCarGarages'          # tools, the built mod, save backups, the install record
$Record = Join-Path $App 'installed.json'
$ArchiveRel = 'rpf\pack\story000\story000.rpf'              # 1.0.x: the rebuilt 20 GB archive, under a mods folder
$LooseRel = "loose\$ModName"                               # 1.1: our loose files, under a mods folder
# The two small archives inside the story pack (mount story000) that hold the garage data, as loose files.
$LooseFiles = @('story000\data\itemdatabase\catalog_sp.rpf', 'story000\levels\americas\script_data.rpf')

# The tools, from their official releases only, each checked before use.
$VicerpfVersion = 'v0.5.0'
$VicerpfUrl = "https://github.com/0x000NULL/vicerpf/releases/download/$VicerpfVersion/vicerpf-$VicerpfVersion-windows-x64.zip"
$VicerpfSha256 = '3b998d65694b0b0a17f694053369ccef1c5ca83e520cd9be02b4f036f0f8c1ed'
# vicerpf-modloader 0.2 reads loose files (mods\loose\<mod>\<mount>\<path>) without rebuilding any archive.
$LoaderVersion = 'v0.2.1'
$LoaderUrl = "https://github.com/0x000NULL/vicerpf-modloader/releases/download/$LoaderVersion/vicerpf_mods.dll"
$LoaderSha256 = '342c9e718b0dc9620e2ac4603783f467f84d5818d8e1c18af46782f7485c58bb'
# Official loaders older than that one, which the installer may replace with it (anything else is left alone).
$OlderLoaders = @{
  '0d09b392b65ce32cadcd727a5a9a7bc158ed28572deb2f0e100a0cea0310ea69' = 'v0.1.0'
  '7914c16d3349c9a123355cc4f73e91dd1a6ff98d6b621649fe9865c31ba44de2' = 'v0.1.1'
  '6e7fdf778cfdf6bfda37163cb4cfe75550572338e2643a6ba6164bf11c8a008f' = 'v0.2.0'
}
$NodeVersion = 'v24.20.0'
$NodeUrl = "https://nodejs.org/dist/$NodeVersion/node-$NodeVersion-win-x64.zip"
$NodeSums = "https://nodejs.org/dist/$NodeVersion/SHASUMS256.txt"
$EditorUrl = 'https://projects.ethanaldrich.net/gta6-save-editor/editor.html'

function Write-Step($t) { Write-Host ''; Write-Host "== $t" -ForegroundColor Cyan }
function Write-Ok($t) { Write-Host "   $t" -ForegroundColor Green }
function Write-Note($t) { Write-Host "   $t" }
function Write-Warn($t) { Write-Host "   $t" -ForegroundColor Yellow }

function Stop-Install($t) {
  Write-Host ''
  Write-Host "STOPPED: $t" -ForegroundColor Red
  Write-Host 'Nothing after this point was changed. The log is in the window above.'
  exit 1
}

function Assert-GameClosed {
  $names = 'victory', 'foxhound', 'darner', 'larp', 'vodka', 'OceanDrive', 'game_scarlett_master'
  $running = Get-Process -ErrorAction SilentlyContinue | Where-Object { $names -contains $_.ProcessName }
  if ($running) { Stop-Install ("Close the game first (running: " + (($running | ForEach-Object ProcessName | Select-Object -Unique) -join ', ') + ').') }
}

function Get-Download($url, $file) {
  Write-Note "downloading $url"
  Invoke-WebRequest -Uri $url -OutFile $file -UseBasicParsing
}

function Get-Vicerpf {
  $dir = Join-Path $App "tools\vicerpf-$VicerpfVersion"
  $exe = Get-ChildItem $dir -Recurse -Filter vicerpf.exe -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($exe) { return $exe.FullName }
  New-Item -ItemType Directory -Force $dir | Out-Null
  $zip = Join-Path $dir 'vicerpf.zip'
  Get-Download $VicerpfUrl $zip
  if ((Get-FileHash $zip -Algorithm SHA256).Hash.ToLower() -ne $VicerpfSha256) { Remove-Item $zip; Stop-Install 'the vicerpf download does not match its published SHA-256.' }
  Expand-Archive $zip $dir -Force; Remove-Item $zip
  return (Get-ChildItem $dir -Recurse -Filter vicerpf.exe | Select-Object -First 1).FullName
}

# vicerpf-modloader, its official release, checked against the pinned SHA-256.
function Get-Loader {
  $dir = Join-Path $App "tools\vicerpf-modloader-$LoaderVersion"
  $dll = Join-Path $dir 'vicerpf_mods.dll'
  if ((Test-Path $dll) -and (Get-FileHash $dll -Algorithm SHA256).Hash.ToLower() -eq $LoaderSha256) { return $dll }
  New-Item -ItemType Directory -Force $dir | Out-Null
  Get-Download $LoaderUrl $dll
  if ((Get-FileHash $dll -Algorithm SHA256).Hash.ToLower() -ne $LoaderSha256) { Remove-Item $dll; Stop-Install 'the mod loader download does not match its published SHA-256.' }
  return $dll
}

function Get-Node {
  $onPath = Get-Command node -ErrorAction SilentlyContinue
  if ($onPath) {
    $v = (& $onPath.Source --version) -replace '^v', ''
    if ([int]($v.Split('.')[0]) -ge 18) { return $onPath.Source }
  }
  $dir = Join-Path $App "tools\node-$NodeVersion"
  $exe = Get-ChildItem $dir -Recurse -Filter node.exe -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($exe) { return $exe.FullName }
  New-Item -ItemType Directory -Force $dir | Out-Null
  $zip = Join-Path $dir 'node.zip'; $sums = Join-Path $dir 'SHASUMS256.txt'
  Get-Download $NodeUrl $zip
  Get-Download $NodeSums $sums
  $want = (Select-String -Path $sums -Pattern ("node-$NodeVersion-win-x64.zip") -SimpleMatch | Select-Object -First 1).Line.Split(' ')[0]
  if ((Get-FileHash $zip -Algorithm SHA256).Hash.ToLower() -ne $want) { Remove-Item $zip; Stop-Install 'the Node.js download does not match its published SHA-256.' }
  Expand-Archive $zip $dir -Force; Remove-Item $zip, $sums
  return (Get-ChildItem $dir -Recurse -Filter node.exe | Select-Object -First 1).FullName
}

# Runs vicerpf with a name list of just the four names this mod needs (the two small archives and the files in
# them), so vicerpf's slow scan of the whole game for names isn't needed.
function Invoke-Vicerpf {
  param([string]$Exe, [string[]]$Arguments)
  $names = Join-Path $App 'twocar-names.txt'
  Set-Content -Path $names -Value @('data/itemdatabase/catalog_sp', 'levels/americas/script_data', 'catalog_sp', 'realestate_data') -Encoding ascii
  $env:VICERPF_NAMES = $names
  & $Exe @Arguments
  if ($LASTEXITCODE -ne 0) { Stop-Install ("vicerpf " + ($Arguments -join ' ') + " failed (exit $LASTEXITCODE).") }
}

function Find-GameDir([string]$given) {
  if ($given) { return $given }
  $cfg = Join-Path $App 'config.json'
  if (Test-Path $cfg) { $g = (Get-Content $cfg -Raw | ConvertFrom-Json).GameDir; if ($g -and (Test-Path (Join-Path $g 'game_scarlett_master.exe'))) { return $g } }
  Write-Note 'looking for the game folder (game_scarlett_master.exe) on your drives...'
  foreach ($d in (Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Free -ne $null -and $_.Root -match '^[A-Z]:\\$' })) {
    $hit = Get-ChildItem $d.Root -Filter game_scarlett_master.exe -Recurse -Depth 3 -ErrorAction SilentlyContinue |
      Where-Object { $_.FullName -notmatch '\\(Windows|ProgramData|\$Recycle\.Bin)\\' } | Select-Object -First 1
    if ($hit) { return $hit.DirectoryName }
  }
  Add-Type -AssemblyName System.Windows.Forms
  $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
  $dlg.Description = 'Pick the GTA VI game folder (the one with game_scarlett_master.exe)'
  if ($dlg.ShowDialog() -eq 'OK') { return $dlg.SelectedPath }
  return $null
}

# vodka.exe / larp.exe copies: a game layer's own folder, not a build tool's.
function Find-LayerExes([string]$name, [int]$depth = 5) {
  $roots = @($env:USERPROFILE) + (Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Free -ne $null -and $_.Root -match '^[A-Z]:\\$' } | ForEach-Object Root)
  $found = foreach ($r in $roots) {
    Get-ChildItem $r -Filter $name -Recurse -Depth $depth -ErrorAction SilentlyContinue |
      Where-Object { $_.FullName -notmatch '\\(deps|build|incremental|examples|Windows|ProgramData|\$Recycle\.Bin)\\' }
  }
  $found | Sort-Object FullName -Unique
}

# The folder a path really is, following junctions and symbolic links on the way (two names for one folder,
# like a %LOCALAPPDATA%\victory junction to darner, must not be treated as two folders).
function Resolve-RealPath([string]$p) {
  $full = [IO.Path]::GetFullPath($p).TrimEnd('\')
  for ($round = 0; $round -lt 8; $round++) {
    $parts = $full.Split('\'); $cur = $parts[0] + '\'; $changed = $false
    for ($i = 1; $i -lt $parts.Count; $i++) {
      $cur = Join-Path $cur $parts[$i]
      $item = Get-Item -LiteralPath $cur -Force -ErrorAction SilentlyContinue
      if ($item -and ($item.LinkType -eq 'Junction' -or $item.LinkType -eq 'SymbolicLink') -and $item.Target) {
        $t = @($item.Target)[0]
        if (-not [IO.Path]::IsPathRooted($t)) { $t = Join-Path (Split-Path $cur) $t }
        $rest = if ($i + 1 -lt $parts.Count) { '\' + (($parts[($i + 1)..($parts.Count - 1)]) -join '\') } else { '' }
        $full = ([IO.Path]::GetFullPath($t).TrimEnd('\')) + $rest; $changed = $true; break
      }
    }
    if (-not $changed) { return $full }
  }
  return $full
}

function Read-Record {
  if (Test-Path $Record) { return Get-Content $Record -Raw | ConvertFrom-Json }
  return $null
}
