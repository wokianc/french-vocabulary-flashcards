@echo off
setlocal EnableExtensions
chcp 65001 >nul

set "ROOT=%~dp0"
set "MODE=prod"
set "OPEN_BROWSER=1"
set "PAUSE_ON_EXIT=1"

:parse_args
if "%~1"=="" goto args_done
if /I "%~1"=="--help" goto SHOW_HELP
if /I "%~1"=="-h" goto SHOW_HELP
if /I "%~1"=="--prod" (
    set "MODE=prod"
    shift
    goto parse_args
)
if /I "%~1"=="--dev" (
    set "MODE=dev"
    shift
    goto parse_args
)
if /I "%~1"=="--no-browser" (
    set "OPEN_BROWSER=0"
    shift
    goto parse_args
)
if /I "%~1"=="--no-pause" (
    set "PAUSE_ON_EXIT=0"
    shift
    goto parse_args
)
echo [ERROR] Unknown option: %~1
echo Run start_local_web_admin.bat --help for usage.
call :MAYBE_PAUSE
exit /b 1

:args_done
cd /d "%ROOT%"
if errorlevel 1 (
    echo [ERROR] Cannot enter project folder: %ROOT%
    call :MAYBE_PAUSE
    exit /b 1
)
set "PROJECT_ROOT=%ROOT%"
if "%PROJECT_ROOT:~-1%"=="\" set "PROJECT_ROOT=%PROJECT_ROOT:~0,-1%"

if "%FRENCH_VOCAB_SERVER_HOST%"=="" set "FRENCH_VOCAB_SERVER_HOST=0.0.0.0"
if "%FRENCH_VOCAB_SERVER_PORT%"=="" set "FRENCH_VOCAB_SERVER_PORT=8765"
if "%FRENCH_VOCAB_SERVER_DATA_DIR%"=="" (
    set "DISPLAY_DATA_DIR=%LOCALAPPDATA%\FrenchVocabLocalServer"
) else (
    set "DISPLAY_DATA_DIR=%FRENCH_VOCAB_SERVER_DATA_DIR%"
)

if not exist "backend\app\main.py" (
    echo [ERROR] backend\app\main.py not found.
    echo Run this script from APP\local_web_admin_server after W00 has created the backend skeleton.
    call :MAYBE_PAUSE
    exit /b 1
)

if exist ".venv\Scripts\python.exe" (
    set "PYTHON_EXE=.venv\Scripts\python.exe"
) else (
    set "PYTHON_EXE=python"
)

if /I "%PYTHON_EXE%"=="python" (
    where python >nul 2>&1
    if errorlevel 1 (
        echo [ERROR] Python was not found.
        echo Run install_local_web_env_robust.bat first, or install Python 3.12+.
        call :MAYBE_PAUSE
        exit /b 1
    )
) else (
    if not exist "%PYTHON_EXE%" (
        echo [ERROR] Python virtual environment was not found.
        echo Run install_local_web_env_robust.bat first.
        call :MAYBE_PAUSE
        exit /b 1
    )
)

"%PYTHON_EXE%" -c "import uvicorn" >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Backend dependencies are missing in the selected Python environment.
    echo Run install_local_web_env_robust.bat first.
    call :MAYBE_PAUSE
    exit /b 1
)

set "LAN_IP="
for /f "usebackq delims=" %%i in (`powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "try { Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -ne '127.0.0.1' -and $_.IPAddress -notlike '169.254*' -and $_.PrefixOrigin -ne 'WellKnown' } | Select-Object -First 1 -ExpandProperty IPAddress } catch { '' }"`) do if not defined LAN_IP set "LAN_IP=%%i"
if "%LAN_IP%"=="" set "LAN_IP=%COMPUTERNAME%"

set "BACKEND_URL=http://127.0.0.1:%FRENCH_VOCAB_SERVER_PORT%"
set "LAN_URL=http://%LAN_IP%:%FRENCH_VOCAB_SERVER_PORT%"
set "VITE_URL=http://127.0.0.1:5173"

echo ============================================================
echo French Vocabulary Local Web Admin
echo Mode: %MODE%
echo Backend local URL: %BACKEND_URL%
echo LAN URL for phone: %LAN_URL%
echo Host binding: %FRENCH_VOCAB_SERVER_HOST%:%FRENCH_VOCAB_SERVER_PORT%
echo Data dir: %DISPLAY_DATA_DIR%
echo ============================================================
echo.

if /I "%MODE%"=="dev" goto START_DEV
goto START_PROD

:START_PROD
if not exist "frontend\dist\index.html" (
    echo [INFO] frontend\dist\index.html was not found. Building the admin UI...
    powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%ROOT%build_frontend_prod.ps1" -ProjectRoot "%PROJECT_ROOT%"
    if errorlevel 1 (
        echo [ERROR] Frontend production build failed.
        call :MAYBE_PAUSE
        exit /b 1
    )
)

if not exist "frontend\dist\index.html" (
    echo [ERROR] Frontend production build did not create frontend\dist\index.html.
    call :MAYBE_PAUSE
    exit /b 1
)

if "%OPEN_BROWSER%"=="1" start "" "%BACKEND_URL%"
"%PYTHON_EXE%" -m backend.app
set "FINAL_CODE=%ERRORLEVEL%"

echo.
echo [INFO] Server stopped with exit code %FINAL_CODE%.
call :MAYBE_PAUSE
exit /b %FINAL_CODE%

:START_DEV
if not exist "frontend\package.json" (
    echo [ERROR] frontend\package.json not found.
    call :MAYBE_PAUSE
    exit /b 1
)

where npm.cmd >nul 2>&1
if errorlevel 1 (
    echo [ERROR] npm.cmd was not found. Run install_local_web_env_robust.bat first.
    call :MAYBE_PAUSE
    exit /b 1
)

if not exist "frontend\node_modules" (
    echo [ERROR] frontend\node_modules not found. Run install_local_web_env_robust.bat first.
    call :MAYBE_PAUSE
    exit /b 1
)

echo [INFO] Starting backend and Vite dev server in separate windows.
echo [INFO] Close those windows to stop the dev environment.
echo.

start "French Vocab Backend" /D "%ROOT%" cmd /k "set FRENCH_VOCAB_SERVER_RELOAD=1 && %PYTHON_EXE% -m backend.app"
timeout /t 2 /nobreak >nul
start "French Vocab Admin Vite" /D "%ROOT%frontend" cmd /k "npm.cmd run dev -- --host 127.0.0.1 --port 5173"
timeout /t 2 /nobreak >nul

if "%OPEN_BROWSER%"=="1" start "" "%VITE_URL%"

echo Backend: %BACKEND_URL%
echo Admin UI: %VITE_URL%
echo LAN API: %LAN_URL%
echo.
echo [OK] Dev environment launch requested.
exit /b 0

:SHOW_HELP
echo French Vocabulary Local Web Admin starter
echo.
echo Usage:
echo   start_local_web_admin.bat [--prod^|--dev] [--no-browser] [--no-pause]
echo.
echo Modes:
echo   --prod        Start FastAPI and serve frontend/dist when built. Default.
echo   --dev         Start FastAPI reload server and Vite dev server in separate windows.
echo.
echo Options:
echo   --no-browser  Do not open the browser automatically.
echo   --no-pause    Do not pause before exiting after errors or server stop.
echo   --help        Show this help.
echo.
echo Environment:
echo   FRENCH_VOCAB_SERVER_HOST       Default: 0.0.0.0
echo   FRENCH_VOCAB_SERVER_PORT       Default: 8765
echo   FRENCH_VOCAB_SERVER_DATA_DIR   Default: %%LOCALAPPDATA%%\FrenchVocabLocalServer
echo   FRENCH_VOCAB_SERVER_MDNS_ENABLED Default: 1
exit /b 0

:MAYBE_PAUSE
if "%PAUSE_ON_EXIT%"=="1" pause
exit /b 0
