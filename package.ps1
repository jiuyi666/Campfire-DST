$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$source = Join-Path $PSScriptRoot 'mod'
$release = Join-Path $PSScriptRoot 'release'
New-Item -ItemType Directory -Force -Path $release | Out-Null
$version = (Select-String -LiteralPath "$source\modinfo.lua" -Pattern '^version = "([0-9.]+)"').Matches.Groups[1].Value
if (-not $version) { throw 'Missing version' }
$archive = Join-Path $release "Campfire-$version-DST.zip"
$temporary = "$archive.pack"
$files = @(Get-ChildItem -LiteralPath $source -File -Recurse | Sort-Object FullName)
if ($files.Count -lt 10) { throw 'Incomplete mod' }
$approved=(Get-Content -LiteralPath "$PSScriptRoot\release-files.json" -Encoding UTF8 -Raw|ConvertFrom-Json).mod
$actual=@($files|ForEach-Object{'mod/'+$_.FullName.Substring($source.Length+1).Replace('\','/')})
if (Compare-Object -ReferenceObject $approved -DifferenceObject $actual) { throw 'Mod file list has changed; review release-files.json.' }
if ($files | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint }) {throw 'Unexpected linked mod file.'}
$payload = [ordered]@{}
foreach ($file in $files) {
    $relative = $file.FullName.Substring($source.Length + 1).Replace('\','/')
    if ($file.Extension -notin @('.lua','.zip','.tex','.xml')) { throw "Unexpected mod file $relative" }
    $payload["campfire_local/$relative"] = $file.FullName
}
foreach ($notice in @('LICENSE','THIRD_PARTY.md')) {
    $item = Get-Item -LiteralPath (Join-Path $PSScriptRoot $notice)
    if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Invalid notice: $notice" }
    $payload["campfire_local/$notice"] = $item.FullName
}
$stream = [System.IO.File]::Open($temporary,[IO.FileMode]::Create,[IO.FileAccess]::Write)
$package = [IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($entryName in $payload.Keys) {
        [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($package,$payload[$entryName],$entryName) | Out-Null
    }
} finally {
    $package.Dispose()
    $stream.Dispose()
}
$verify = [IO.Compression.ZipFile]::OpenRead($temporary)
try {
    if ($verify.Entries.Count -ne $payload.Count) { throw 'Wrong archive entry count' }
    foreach ($entry in $verify.Entries) {
        if (-not $payload.Contains($entry.FullName)) { throw "Unexpected entry: $($entry.FullName)" }
        $local = $payload[$entry.FullName]
        $reader = $entry.Open()
        try {
            $hash = (Get-FileHash -InputStream $reader -Algorithm SHA256).Hash
            if ($hash -ne (Get-FileHash -LiteralPath $local -Algorithm SHA256).Hash) { throw "Archive mismatch: $local" }
        } finally {
            $reader.Dispose()
        }
        $payload.Remove($entry.FullName)
    }
    if ($payload.Count) { throw 'Missing mod files or notices' }
} finally {
    $verify.Dispose()
}
Move-Item -Force -LiteralPath $temporary -Destination $archive
Get-Item -LiteralPath $archive | Format-Table Name,Length
Get-FileHash -LiteralPath $archive | Format-List Hash
