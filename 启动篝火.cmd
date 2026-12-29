@echo off
chcp 65001 >nul
cd /d "%~dp0"
setlocal
set "NODE_USE_ENV_PROXY=0"
set "NO_PROXY=127.0.0.1,localhost"
set "NODE_NO_WARNINGS=1"
if exist "runtime\node.exe" (
    "runtime\node.exe" start.mjs
) else (
    node.exe start.mjs
)
if errorlevel 1 pause
endlocal
