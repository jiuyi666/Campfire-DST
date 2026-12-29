param([Parameter(Mandatory=$true)][int]$ModelProcessId)
$ErrorActionPreference = 'Stop'
$model = Get-Process -Id $ModelProcessId
if ($model.Path -ne "$PSScriptRoot\runtime\llama\llama-server.exe") { throw 'Unexpected process' }
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class CampfireMemory
{
    [DllImport("psapi.dll", SetLastError = true)]
    public static extern bool EmptyWorkingSet(IntPtr process);
}
'@
if (-not [CampfireMemory]::EmptyWorkingSet($model.Handle)) { throw 'Memory trim failed' }
