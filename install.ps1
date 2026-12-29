param([string]$Game)
$ErrorActionPreference = 'Stop'
if (-not $Game) {
    $steam = (Get-ItemProperty -Path 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    $libraries = @()
    if ($steam) {
        $libraries += $steam
        $folders = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $folders) {
            foreach ($line in Get-Content -LiteralPath $folders -Encoding UTF8) {
                if ($line -match '"path"\s+"([^"]+)"') { $libraries += $Matches[1].Replace('\\','\') }
            }
        }
    }
    if (${env:ProgramFiles(x86)}) { $libraries += Join-Path ${env:ProgramFiles(x86)} 'Steam' }
    foreach ($library in $libraries) {
        $candidate = Join-Path $library "steamapps\common\Don't Starve Together"
        if (Test-Path -LiteralPath "$candidate\data\databundles\scripts.zip") { $Game = $candidate; break }
    }
    if (-not $Game) { throw 'Could not locate the game. Specify install.ps1 -Game <DST folder>.' }
}
if (-not (Test-Path -LiteralPath "$Game\data\databundles\scripts.zip")) { throw "DST installation not found at $Game" }
$target = Join-Path $Game 'mods\campfire_local'
if ((Test-Path -LiteralPath $target) -and -not (Test-Path -LiteralPath "$target\.campfire-managed")) { throw "Unmanaged folder already exists at $target" }
New-Item -ItemType Directory -Path $target -Force | Out-Null
New-Item -ItemType File -Path "$target\.campfire-managed" -Force | Out-Null
Copy-Item -Path "$PSScriptRoot\mod\*" -Destination $target -Recurse -Force
Copy-Item -LiteralPath "$PSScriptRoot\LICENSE","$PSScriptRoot\THIRD_PARTY.md" -Destination $target -Force
Write-Host "Installed $target"
