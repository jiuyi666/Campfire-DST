param([string]$IsolatedRoot)
$ErrorActionPreference='Stop'
$source=Split-Path -Parent $PSScriptRoot
$framework="$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
$manifest="$source\runtime\mod-files.txt"
if(-not (Test-Path -LiteralPath $manifest)){throw 'First build launcher/build.ps1'}
$refs=@('System','System.Core','System.Drawing','System.Windows.Forms')|ForEach-Object {"/reference:$framework\$_.dll"}
$executable="$source\runtime\LauncherChecks.exe"
& "$framework\csc.exe" /nologo /codepage:65001 /optimize+ /target:exe /main:LauncherChecks /platform:x64 "/resource:$manifest,mod-files" "/win32icon:$source\art\campfire.ico" "/out:$executable" $refs "$source\launcher\Installation.cs" "$source\launcher\Program.cs" "$source\validation\LauncherChecks.cs"
if($LASTEXITCODE){throw 'Check compilation failed.'}
if($IsolatedRoot) {
    $fixture=(Resolve-Path -LiteralPath $IsolatedRoot).Path
    if(-not $fixture.StartsWith("$source\runtime\",[StringComparison]::OrdinalIgnoreCase)){throw 'Test only under runtime.'}
    & $executable $fixture --isolated
}else{ & $executable $source }
if($LASTEXITCODE){throw 'Launcher QA failed.'}
