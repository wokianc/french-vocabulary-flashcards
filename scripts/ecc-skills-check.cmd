@echo off
setlocal EnableExtensions
chcp 65001 >nul
for %%I in ("%~dp0..") do set "ROOT=%%~fI"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PS%" set "PS=powershell.exe"
pushd "%ROOT%" >nul 2>&1
if errorlevel 1 (
  echo [ERROR] Cannot enter project folder: "%ROOT%"
  exit /b 1
)
"%PS%" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%ROOT%\scripts\link_project_to_ecc.ps1" -ProjectRoot "%ROOT%" %*
set "EXITCODE=%ERRORLEVEL%"
popd >nul 2>&1
exit /b %EXITCODE%
