@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "%~dp0install.ps1"
if errorlevel 1 (
  echo 安装未完成，请检查上方的游戏路径或已有模组目录。
) else (
  echo 模组已安装。请双击启动篝火，等待模型就绪后进入游戏。
)
pause
endlocal
