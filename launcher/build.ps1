$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$framework="$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
New-Item -ItemType Directory -Force -Path "$root\runtime"|Out-Null
$spec=Get-Content -LiteralPath "$root\release-files.json" -Encoding UTF8 -Raw|ConvertFrom-Json
$lines=foreach($f in (@($spec.mod)+@('LICENSE','THIRD_PARTY.md'))){
    $item=Get-Item -LiteralPath (Join-Path $root $f)
    if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw "Unexpected linked file $f"}
    (Get-FileHash -LiteralPath $item.FullName).Hash.ToLowerInvariant()+'  '+$f
}
$manifest="$root\runtime\mod-files.txt"
[IO.File]::WriteAllLines($manifest,[string[]]$lines,[Text.UTF8Encoding]::new($false))
$references=@('System','System.Core','System.Drawing','System.Windows.Forms')|ForEach-Object {"/reference:$framework\$_.dll"}
$files=@("$root\launcher\Installation.cs","$root\launcher\Program.cs")
& "$framework\csc.exe" /nologo /codepage:65001 /optimize+ /target:winexe /platform:x64 "/resource:$manifest,mod-files" "/win32icon:$root\art\campfire.ico" "/out:$root\runtime\Campfire.exe" $references $files
if ($LASTEXITCODE -ne 0) {throw 'Launcher compilation failed.'}
