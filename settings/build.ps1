$ErrorActionPreference='Stop'
$framework = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
$root = Split-Path -Parent $PSScriptRoot
New-Item -ItemType Directory -Path "$root\runtime" -Force | Out-Null
$refs = 'System','System.Core','System.Windows.Forms','System.Drawing','System.Web.Extensions','System.Security'
$references=$refs | ForEach-Object { "/reference:$framework\$_.dll" }
$files = Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.cs' -File | ForEach-Object FullName
& "$framework\csc.exe" /nologo /codepage:65001 /optimize+ /target:winexe /platform:x64 "/win32icon:$root\art\campfire.ico" "/out:$root\runtime\CampfireModels.exe" $references $files
if ($LASTEXITCODE -ne 0) { throw 'Could not build Campfire model settings.' }
