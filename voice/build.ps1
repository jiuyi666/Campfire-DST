$ErrorActionPreference = 'Stop'
$framework = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
$root = Split-Path $PSScriptRoot
$refs = @(
    "$root\runtime\sherpa-onnx.dll",
    "$framework\System.dll", "$framework\System.Core.dll", "$framework\System.Drawing.dll", "$framework\System.Windows.Forms.dll",
    "$framework\System.Web.Extensions.dll", "$framework\WPF\System.Speech.dll", "$framework\System.Runtime.dll"
)
$references = $refs | ForEach-Object { "/reference:$_" }
$files = Get-ChildItem -LiteralPath $PSScriptRoot -File -Filter '*.cs' | ForEach-Object FullName
& "$framework\csc.exe" /nologo /codepage:65001 /optimize+ /target:winexe /platform:x64 "/win32icon:$root\art\campfire.ico" "/out:$root\runtime\CampfireVoice.exe" $references $files
if ($LASTEXITCODE -ne 0) { throw 'Campfire voice compilation failed.' }
