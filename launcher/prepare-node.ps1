# Obtain only the Windows runtime and the complete upstream notices.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$dir=Join-Path $root runtime
New-Item -ItemType Directory -Force -Path $dir |Out-Null
$exe=Join-Path $dir 'node.exe'
$notice=Join-Path $dir 'NODE-LICENSE.txt'
$binaryHash='48d1892809ac34d21aed7b21b3fbf6d6a4273b34a6637215e02f2d8fcefcb38e'
$licenseHash='64baf6633cdbe45fcb8c0cabcb9c278b325b1ff1f828b51481d4e4e2b4c8c7c6'
$archiveHash='97cde0e6f2bfc44422cdb37ea507ca06f257b8bd70852ee532d44684e46561fc'
foreach ($target in @($exe,$notice)) {
    if(Test-Path -LiteralPath $target){
        $expected=if($target -eq $exe){$binaryHash}else{$licenseHash}
        if((Get-FileHash -LiteralPath $target).Hash -ne $expected){throw "Unexpected file already exists, please use a clean build folder: $target"}
    }
}
if((Test-Path -LiteralPath $exe) -and (Test-Path -LiteralPath $notice)){
    Write-Host 'PASS pinned Node.js runtime and notices already installed.'
    return
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$prefix='node-v24.24.0-win-x64'
$file=Join-Path $dir "$prefix.zip"
if(-not (Test-Path -LiteralPath $file)){
    Invoke-WebRequest -UseBasicParsing -Uri "https://nodejs.org/dist/v24.24.0/$prefix.zip" -OutFile $file -TimeoutSec 300
}
if((Get-FileHash -LiteralPath $file).Hash -ne $archiveHash){throw 'Node.js zip hash mismatch. Verify the download before retrying.'}
$archive=[IO.Compression.ZipFile]::OpenRead($file)
try{
    foreach($name in 'node.exe','LICENSE'){
        $entry=$archive.GetEntry("$prefix/$name")
        if(-not $entry){throw "Archive is missing $name"}
        $reader=$entry.Open()
        try{$hash=(Get-FileHash -InputStream $reader).Hash}finally{$reader.Dispose()}
        $target=if($name -eq 'node.exe'){$exe}else{$notice}
        $expected=if($name -eq 'node.exe'){$binaryHash}else{$licenseHash}
        if($hash -ne $expected){throw "Official distribution contents differ: $name"}
        if(-not (Test-Path -LiteralPath $target)){[IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$target,$false)}
    }
}finally{$archive.Dispose()}
Write-Host 'PASS verified Node.js v24.24.0 for Windows x64 with complete notices.'
