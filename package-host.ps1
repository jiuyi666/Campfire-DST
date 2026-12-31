param([ValidateSet('Source','Portable','Lite','Text','TextNodeRequired','Offline')][string]$Edition='Source')
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$source=[IO.Path]::GetFullPath($PSScriptRoot)
$release=Join-Path $source 'release'
New-Item -ItemType Directory -Force -Path $release | Out-Null
$version=(Select-String -LiteralPath "$source\mod\modinfo.lua" -Pattern '^version = "([0-9.]+)"').Matches.Groups[1].Value
if(-not $version -or (Get-Content -LiteralPath "$source\package.json" -Raw -Encoding UTF8|ConvertFrom-Json).version -ne $version){throw 'Invalid or inconsistent version'}
$suffix=@{Source='Source';Portable='Windows-x64';Text='Text-Windows-x64';TextNodeRequired='Text-NodeRequired-Windows-x64';Lite='Lite-Windows-x64';Offline='Host-Windows-x64'}[$Edition]
$archive=Join-Path $release "Campfire-$version-$suffix.zip"
$temporary="$archive.pack"
$spec=Get-Content -LiteralPath "$source\release-files.json" -Encoding UTF8 -Raw | ConvertFrom-Json
$groups=@('app','mod')
if($Edition -eq 'Source'){$groups+='development'}
else{
    $groups+='runtime'
    if($Edition -eq 'Portable'){$groups+='portable'}
    if($Edition -notin @('Text','TextNodeRequired','Portable')){$groups+='voiceRuntime'}
    if($Edition -eq 'Offline'){$groups+='llamaRuntime';$groups+='weights'}
}
$expected=@{
    'Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf'='9ac1d6d207656af457571f7acd06896f0af1a71c40cd14ea1c99d2c1d2bd1832'
    'Qwen4-35B-A3B-UD-IQ4_XS-00002-of-00002.gguf'='419b93856e79a6f2338160d98d3b6b75042c57786af92c3010405b7b808dc4b4'
}
$files=@{}
$manifest=@{}
$bytes=[long]0
foreach($group in $groups){
    if(-not $spec.$group){throw "Empty group $group"}
    foreach($name in $spec.$group){
        if ($Edition -eq 'TextNodeRequired' -and $group -eq 'runtime' -and $name -in @('runtime/node.exe','runtime/NODE-LICENSE.txt')) { continue }
        if ($Edition -eq 'TextNodeRequired' -and $name -like 'runtime/*' -and $name -ne 'runtime/CampfireModels.exe') { throw "Unexpected external component: $name" }
        if($name -notmatch '^[^/\\:]' -or $name -match '(?:^|/)\.\.?(?:/|$)|[\\:]|(?:^|/)(?:\.codex|worlds|sessions|campaigns|dst-lab|backups|private|secrets)(?:/|$)|(?:^|/)(?:cluster_token\.txt|model-config\.json|credentials\..+|\.env.*)$|\.(?:sqlite.*|env|log|jsonl|db|key|pem|pfx|wav|mp3|mp4|ogg|flac|part)$'){
            throw "Private or invalid path rejected: $name"
        }
        if($Edition -eq 'Source' -and ($name -like 'runtime/*' -or $name -match '\.(?:exe|dll|gguf|onnx|bin)$')){throw "Runtime file in source package: $name"}
        if($group -in @('app','mod','development') -and $name -like 'runtime/*'){throw "Unexpected runtime file $name"}
        if($name -like 'runtime/*' -and $name -notmatch '^runtime/(?:(?:node\.exe|NODE-LICENSE\.txt|Campfire(?:Models|Voice(?:Windows)?)?\.exe|sherpa-onnx(?:-c-api)?\.dll|onnxruntime\.dll)$|kokoro/|sensevoice/|llama/|models/)'){throw "Unexpected runtime path $name"}
        if($Edition -eq 'Portable' -and $name -like 'runtime/*' -and $name -notin @('runtime/CampfireModels.exe','runtime/CampfireVoiceWindows.exe','runtime/Campfire.exe','runtime/node.exe','runtime/NODE-LICENSE.txt')){throw "Unexpected component in portable package: $name"}
        if($files.ContainsKey($name)){throw "Duplicate release entry $name"}
        $item=Get-Item -LiteralPath (Join-Path $source $name) -Force
        if($item.PSIsContainer -or -not $item.FullName.StartsWith(($source+'\'),[StringComparison]::OrdinalIgnoreCase)){throw "Unexpected path $name"}
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Unexpected linked file: $name" }
        $parent=$item.Directory
        while($parent -and $parent.FullName -ne $source){
            if($parent.Attributes -band [IO.FileAttributes]::ReparsePoint){throw "Linked parent $name"}
            $parent=$parent.Parent
        }
        if(-not $parent){throw "External file $name"}
        if($item.Extension -in @('.gguf','.onnx') -and $Edition -in @('Text','TextNodeRequired')){throw "Unexpected weights in text package"}
        $files[$name]=$item
        $bytes+=$item.Length
    }
}
if ($Edition -eq 'TextNodeRequired' -and -not $files.ContainsKey('runtime/CampfireModels.exe')){throw 'Missing settings program'}
if ($Edition -eq 'Portable'){
    foreach($name in 'runtime/CampfireModels.exe','runtime/CampfireVoiceWindows.exe','runtime/Campfire.exe','runtime/node.exe','runtime/NODE-LICENSE.txt','HELP.html','practice.mjs'){
        if(-not $files.ContainsKey($name)){throw "Missing portable file: $name"}
    }
    if((Get-FileHash -LiteralPath $files['runtime/node.exe'].FullName).Hash -ne '48d1892809ac34d21aed7b21b3fbf6d6a4273b34a6637215e02f2d8fcefcb38e'){throw 'Expected official Node.js v24.24.0 Windows x64 executable.'}
    if((Get-FileHash -LiteralPath $files['runtime/NODE-LICENSE.txt'].FullName).Hash -ne '64baf6633cdbe45fcb8c0cabcb9c278b325b1ff1f828b51481d4e4e2b4c8c7c6'){throw 'Expected unmodified Node.js license from Windows zip.'}
}
foreach ($notice in @('LICENSE','THIRD_PARTY.md')) {
    if (-not $files.ContainsKey($notice)) { throw "Missing license notice: $notice" }
}
if((Get-PSDrive -Name ([IO.Path]::GetPathRoot($source).Substring(0,1))).Free -lt ($bytes+512MB)){throw 'Not enough space in the release directory.'}
$stream=[IO.File]::Open($temporary,[IO.FileMode]::Create,[IO.FileAccess]::Write)
$zip=[IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Create)
try {
    foreach($name in ($files.Keys|Sort-Object)){
        $file=$files[$name]
        $entry="Campfire/$name"
        if ($Edition -eq 'Portable' -and $name -eq 'runtime/Campfire.exe'){$entry='Campfire.exe'}
        $level=[IO.Compression.CompressionLevel]::Optimal
        if ($file.Extension -eq '.gguf') {
            if (-not $expected.ContainsKey($file.Name)){throw "Unexpected model file $name"}
            $manifest[$entry]=$expected[$file.Name]
            $level=[IO.Compression.CompressionLevel]::NoCompression
            Write-Host "Packing $($file.Name)"
        }else{
            $manifest[$entry]=(Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
            if($file.Length -gt 50MB){$level=[IO.Compression.CompressionLevel]::Fastest}
        }
        [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$file.FullName,$entry,$level)|Out-Null
    }
} finally { $zip.Dispose();$stream.Dispose() }
$check=[IO.Compression.ZipFile]::OpenRead($temporary)
try {
    if ($check.Entries.Count -ne $manifest.Count){throw 'Wrong entry count'}
    foreach ($entry in $check.Entries) {
        if (-not $manifest.ContainsKey($entry.FullName)){throw "Unexpected entry $($entry.FullName)"}
        $reader=$entry.Open()
        try {
            $hash=(Get-FileHash -InputStream $reader -Algorithm SHA256).Hash
            if ($hash -ne $manifest[$entry.FullName]){throw "Hash mismatch $($entry.FullName)"}
        }finally{$reader.Dispose()}
        $manifest.Remove($entry.FullName)
    }
    if($manifest.Count){throw 'Missing files in package'}
} finally { $check.Dispose() }
Move-Item -Force -LiteralPath $temporary -Destination $archive
$shaFile=Join-Path $release "Campfire-$version-SHA256.txt"
$digests=foreach($item in (Get-ChildItem -LiteralPath $release -File -Filter "Campfire-$version-*.zip"|Sort-Object Name)){
    (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash.ToLowerInvariant()+'  '+$item.Name
}
$digests|Set-Content -LiteralPath $shaFile -Encoding Ascii
Write-Host "PASS $Edition - $($files.Count) entries - $((Get-Item -LiteralPath $archive).Length) bytes - $archive"
