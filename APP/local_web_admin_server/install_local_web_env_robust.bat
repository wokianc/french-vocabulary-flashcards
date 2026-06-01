@echo off
setlocal EnableExtensions
chcp 65001 >nul

REM ============================================================
REM French Vocabulary Local Web Admin & Server - Robust Installer
REM
REM Run as Administrator from APP\local_web_admin_server.
REM
REM Strategy:
REM   1) reuse already installed tools
REM   2) prefer winget
REM   3) repair/install App Installer / winget when possible
REM   4) use official installers where possible
REM   5) use Chocolatey only as a last optional fallback
REM
REM The script writes a timestamped log and reports the exact failed step.
REM ============================================================

set "SELF_ELEVATE=1"
set "PAUSE_ON_EXIT=1"
set "CHECK_ONLY=0"
set "ROOT=%~dp0"

cd /d "%ROOT%"
if errorlevel 1 (
    echo [ERROR] Cannot enter installer folder: %ROOT%
    pause
    exit /b 1
)

if not exist "logs" mkdir "logs" >nul 2>&1
for /f %%i in ('powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$stamp=Get-Date -Format yyyyMMdd_HHmmss_fff; $suffix=([guid]::NewGuid().ToString('N')).Substring(0,8); \"$stamp`_$suffix\""') do set "STAMP=%%i"
if "%STAMP%"=="" set "STAMP=unknown_time"

set "LOG=%ROOT%logs\install_env_%STAMP%.log"
set "FAILED_STEP="
set "HAS_INTERNET=0"
set "HAS_WINGET=0"
set "HAS_CHOCO=0"
set "PYTHON_CMD="
set "ELEVATION_REQUESTED=0"

:parse_args
if "%~1"=="" goto args_done
if /I "%~1"=="--help" goto SHOW_HELP
if /I "%~1"=="-h" goto SHOW_HELP
if /I "%~1"=="--no-self-elevate" (
    set "SELF_ELEVATE=0"
    shift
    goto parse_args
)
if /I "%~1"=="--no-pause" (
    set "PAUSE_ON_EXIT=0"
    shift
    goto parse_args
)
if /I "%~1"=="--check-only" (
    set "CHECK_ONLY=1"
    shift
    goto parse_args
)
set "FAILED_STEP=Unknown installer option: %~1"
goto EARLY_FAIL

:args_done
echo [%DATE% %TIME%] Installer started > "%LOG%"

call :main
set "FINAL_CODE=%ERRORLEVEL%"

echo.
echo ============================================================
echo [INFO] Installer finished. Exit code: %FINAL_CODE%
echo [INFO] Log file: %LOG%
echo ============================================================
echo.
if "%PAUSE_ON_EXIT%"=="1" pause
exit /b %FINAL_CODE%

:main
echo ============================================================
echo French Vocabulary Local Web Admin Environment Installer
echo Project folder: %ROOT%
echo Log file: %LOG%
echo ============================================================
echo.

if "%CHECK_ONLY%"=="1" (
    echo [INFO] Check-only mode: no elevation, installation, venv creation, or npm install will run.
    echo [%DATE% %TIME%] Check-only mode enabled >> "%LOG%"
) else (
    call :require_admin
    if "%ELEVATION_REQUESTED%"=="1" exit /b 0
    if errorlevel 1 goto FAIL
)

call :check_windows
if errorlevel 1 goto FAIL

call :check_powershell
if errorlevel 1 goto FAIL

call :check_internet
call :add_known_paths

call :detect_package_managers
if "%CHECK_ONLY%"=="1" (
    call :check_only_summary
    if errorlevel 1 goto FAIL
    exit /b 0
)

if "%HAS_WINGET%"=="0" call :repair_winget
call :detect_package_managers

call :ensure_git
if errorlevel 1 goto FAIL

call :ensure_python
if errorlevel 1 goto FAIL

call :ensure_node
if errorlevel 1 goto FAIL

call :install_backend_dependencies
if errorlevel 1 goto FAIL

call :install_frontend_dependencies
if errorlevel 1 goto FAIL

if not exist "start_local_web_admin.bat" (
    set "FAILED_STEP=start_local_web_admin.bat not found in local_web_admin_server"
    goto FAIL
)

echo.
echo ============================================================
echo [SUCCESS] Environment setup finished.
echo Log file: %LOG%
echo.
echo Verified:
echo   - Git
echo   - Python 3.12+
echo   - Node.js and npm
echo   - backend virtual environment and dependencies
echo   - frontend npm dependencies
echo.
echo Next:
echo   start_local_web_admin.bat
echo   start_local_web_admin.bat --dev
echo ============================================================
echo [%DATE% %TIME%] SUCCESS >> "%LOG%"
exit /b 0

REM ============================================================
REM Checks
REM ============================================================

:require_admin
net session >nul 2>&1
if errorlevel 1 (
    if "%SELF_ELEVATE%"=="1" (
        echo [INFO] Administrator permission is required.
        echo [INFO] Opening a NEW elevated window and keeping it open with cmd /k.
        echo [%DATE% %TIME%] Requesting Administrator permission >> "%LOG%"
        powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath 'cmd.exe' -ArgumentList '/k', 'call ""%~f0"" --no-self-elevate' -Verb RunAs" >> "%LOG%" 2>&1
        if errorlevel 1 (
            set "FAILED_STEP=Failed to open elevated installer window"
            exit /b 1
        )
        echo [OK] Elevated installer window requested.
        echo If no new window appeared, check whether the UAC prompt is hidden behind other windows.
        echo [%DATE% %TIME%] Elevated installer requested >> "%LOG%"
        set "ELEVATION_REQUESTED=1"
        exit /b 0
    )

    set "FAILED_STEP=Administrator permission is required. Right-click the BAT and choose Run as administrator."
    exit /b 1
)

echo [OK] Administrator permission detected.
echo [%DATE% %TIME%] Administrator permission detected >> "%LOG%"
exit /b 0

:check_windows
echo.
echo [STEP] Checking Windows version and architecture...
for /f "usebackq delims=" %%i in (`powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$os=Get-CimInstance Win32_OperatingSystem; 'Caption={0}; Version={1}; Build={2}; OSArch={3}; ProcArch={4}' -f $os.Caption,$os.Version,$os.BuildNumber,$os.OSArchitecture,$env:PROCESSOR_ARCHITECTURE"`) do set "WINDOWS_INFO=%%i"
if "%WINDOWS_INFO%"=="" set "WINDOWS_INFO=Unknown Windows environment"
echo [INFO] %WINDOWS_INFO%
echo [%DATE% %TIME%] %WINDOWS_INFO% >> "%LOG%"

for /f "usebackq delims=" %%i in (`powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "try { if(([int](Get-CimInstance Win32_OperatingSystem).BuildNumber) -ge 22000) { 'OK' } else { 'OLD' } } catch { 'UNKNOWN' }"`) do set "WINDOWS_SUPPORT=%%i"
if /I "%WINDOWS_SUPPORT%"=="OLD" (
    echo [WARN] This installer is designed for Windows 11. Continuing, but Windows 10 may require manual fixes.
    echo [%DATE% %TIME%] Windows build below Windows 11 threshold >> "%LOG%"
) else if /I "%WINDOWS_SUPPORT%"=="UNKNOWN" (
    echo [WARN] Could not determine Windows build. Continuing with best-effort checks.
    echo [%DATE% %TIME%] Windows build unknown >> "%LOG%"
) else (
    echo [OK] Windows 11 build check passed.
    echo [%DATE% %TIME%] Windows 11 build check passed >> "%LOG%"
)
exit /b 0

:check_powershell
where powershell >nul 2>&1
if errorlevel 1 (
    set "FAILED_STEP=PowerShell not found. This installer requires PowerShell."
    exit /b 1
)
echo [OK] PowerShell found.
echo [%DATE% %TIME%] PowerShell found >> "%LOG%"
exit /b 0

:check_internet
echo.
echo [STEP] Checking internet access before downloads...
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "try { $r = Invoke-WebRequest -Uri 'https://www.microsoft.com' -UseBasicParsing -TimeoutSec 15; if ($r.StatusCode -ge 200) { exit 0 } else { exit 1 } } catch { exit 1 }" >> "%LOG%" 2>&1
if errorlevel 1 (
    set "HAS_INTERNET=0"
    echo [WARN] Internet check failed. Installation can continue only if required tools are already installed.
    echo [%DATE% %TIME%] Internet check failed >> "%LOG%"
) else (
    set "HAS_INTERNET=1"
    echo [OK] Internet appears available.
    echo [%DATE% %TIME%] Internet available >> "%LOG%"
)
exit /b 0

:add_known_paths
set "PATH=%PATH%;%ProgramFiles%\Git\cmd;%ProgramFiles%\nodejs;%ProgramData%\chocolatey\bin"
set "PATH=%PATH%;%LocalAppData%\Programs\Python\Python314;%LocalAppData%\Programs\Python\Python314\Scripts"
set "PATH=%PATH%;%LocalAppData%\Programs\Python\Python313;%LocalAppData%\Programs\Python\Python313\Scripts"
set "PATH=%PATH%;%LocalAppData%\Programs\Python\Python312;%LocalAppData%\Programs\Python\Python312\Scripts"
set "PATH=%PATH%;C:\Python314;C:\Python314\Scripts;C:\Python313;C:\Python313\Scripts;C:\Python312;C:\Python312\Scripts"
exit /b 0

:refresh_path
echo [STEP] Refreshing PATH from Machine/User environment...
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$machine=[Environment]::GetEnvironmentVariable('Path','Machine'); $user=[Environment]::GetEnvironmentVariable('Path','User'); [string]::Join(';', @($machine,$user) | Where-Object { $_ })" > "%TEMP%\french_vocab_path_%STAMP%.txt" 2>> "%LOG%"
if exist "%TEMP%\french_vocab_path_%STAMP%.txt" (
    set /p "REFRESHED_PATH="<"%TEMP%\french_vocab_path_%STAMP%.txt"
    if not "%REFRESHED_PATH%"=="" set "PATH=%REFRESHED_PATH%;%PATH%"
    del "%TEMP%\french_vocab_path_%STAMP%.txt" >nul 2>&1
)
call :add_known_paths
echo [%DATE% %TIME%] PATH refreshed >> "%LOG%"
exit /b 0

:detect_package_managers
set "HAS_WINGET=0"
set "HAS_CHOCO=0"
where winget >nul 2>&1
if not errorlevel 1 winget --version >> "%LOG%" 2>&1 && set "HAS_WINGET=1"
where choco >nul 2>&1
if not errorlevel 1 choco --version >> "%LOG%" 2>&1 && set "HAS_CHOCO=1"
echo [INFO] winget available: %HAS_WINGET%
echo [INFO] choco available: %HAS_CHOCO%
echo [%DATE% %TIME%] winget=%HAS_WINGET% choco=%HAS_CHOCO% >> "%LOG%"
exit /b 0

:check_only_summary
echo.
echo [STEP] Running non-installing tool and project checks...
set "CHECK_FAILED=0"

call :verify_git
if errorlevel 1 (
    echo [WARN] Git is not available.
    echo [%DATE% %TIME%] CHECK_ONLY missing Git >> "%LOG%"
    set "CHECK_FAILED=1"
)

call :find_python
if errorlevel 1 (
    echo [WARN] Python 3.12+ is not available.
    echo [%DATE% %TIME%] CHECK_ONLY missing Python 3.12+ >> "%LOG%"
    set "CHECK_FAILED=1"
) else (
    echo [OK] Python verified: %PYTHON_CMD%
    %PYTHON_CMD% --version >> "%LOG%" 2>&1
)

call :verify_node
if errorlevel 1 (
    echo [WARN] Node.js/npm is not available.
    echo [%DATE% %TIME%] CHECK_ONLY missing Node.js/npm >> "%LOG%"
    set "CHECK_FAILED=1"
)

if not exist "backend\requirements.txt" (
    echo [WARN] backend\requirements.txt not found.
    echo [%DATE% %TIME%] CHECK_ONLY missing backend requirements >> "%LOG%"
    set "CHECK_FAILED=1"
) else (
    echo [OK] backend\requirements.txt found.
)

if not exist "frontend\package.json" (
    echo [WARN] frontend\package.json not found.
    echo [%DATE% %TIME%] CHECK_ONLY missing frontend package.json >> "%LOG%"
    set "CHECK_FAILED=1"
) else (
    echo [OK] frontend\package.json found.
)

if not exist "start_local_web_admin.bat" (
    echo [WARN] start_local_web_admin.bat not found.
    echo [%DATE% %TIME%] CHECK_ONLY missing start script >> "%LOG%"
    set "CHECK_FAILED=1"
) else (
    echo [OK] start_local_web_admin.bat found.
)

if "%CHECK_FAILED%"=="1" (
    set "FAILED_STEP=Check-only verification found missing tools or project files"
    exit /b 1
)

echo.
echo ============================================================
echo [SUCCESS] Check-only verification passed.
echo Log file: %LOG%
echo No installation or dependency folders were created.
echo ============================================================
echo [%DATE% %TIME%] CHECK_ONLY SUCCESS >> "%LOG%"
exit /b 0

:repair_winget
if "%HAS_INTERNET%"=="0" (
    echo [WARN] winget is unavailable and internet is unavailable; skipping App Installer repair.
    echo [%DATE% %TIME%] Skipped winget repair because internet is unavailable >> "%LOG%"
    exit /b 0
)

echo.
echo [STEP] winget not available. Attempting App Installer / winget repair...
echo [%DATE% %TIME%] Attempting winget repair >> "%LOG%"

powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "try { $pkg = Get-AppxPackage Microsoft.DesktopAppInstaller; if ($pkg) { Add-AppxPackage -DisableDevelopmentMode -Register (Join-Path $pkg.InstallLocation 'AppxManifest.xml'); exit 0 } else { exit 1 } } catch { exit 1 }" >> "%LOG%" 2>&1
call :refresh_path
where winget >nul 2>&1
if not errorlevel 1 (
    echo [OK] winget became available after App Installer re-register.
    echo [%DATE% %TIME%] winget repaired by App Installer re-register >> "%LOG%"
    exit /b 0
)

echo [STEP] Downloading Microsoft App Installer package from aka.ms/getwinget...
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; $out=Join-Path $env:TEMP 'Microsoft.DesktopAppInstaller.msixbundle'; Invoke-WebRequest -Uri 'https://aka.ms/getwinget' -OutFile $out -TimeoutSec 180; Add-AppxPackage -Path $out" >> "%LOG%" 2>&1
call :refresh_path
where winget >nul 2>&1
if not errorlevel 1 (
    echo [OK] winget became available after App Installer package install.
    echo [%DATE% %TIME%] winget installed through App Installer package >> "%LOG%"
    exit /b 0
)

echo [WARN] winget is still unavailable. The installer will use official installer fallbacks.
echo [%DATE% %TIME%] winget repair did not make winget available >> "%LOG%"
exit /b 0

REM ============================================================
REM Tool installation
REM ============================================================

:try_winget_install
if not "%HAS_WINGET%"=="1" exit /b 1
set "WINGET_ID=%~1"
set "TOOL_NAME=%~2"
echo [STEP] Installing %TOOL_NAME% with winget...
echo [%DATE% %TIME%] winget install %WINGET_ID% >> "%LOG%"
winget install --id "%WINGET_ID%" -e --source winget --accept-source-agreements --accept-package-agreements >> "%LOG%" 2>&1
if errorlevel 1 (
    echo [WARN] winget install failed for %TOOL_NAME%. Trying fallback.
    echo [%DATE% %TIME%] winget install failed for %TOOL_NAME% >> "%LOG%"
    exit /b 1
)
call :refresh_path
exit /b 0

:install_chocolatey
if "%HAS_INTERNET%"=="0" exit /b 1
echo [STEP] Attempting Chocolatey fallback install...
echo [%DATE% %TIME%] Attempting Chocolatey install >> "%LOG%"
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "Set-ExecutionPolicy Bypass -Scope Process -Force; [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072; iex ((New-Object System.Net.WebClient).DownloadString('https://community.chocolatey.org/install.ps1'))" >> "%LOG%" 2>&1
call :refresh_path
call :detect_package_managers
if "%HAS_CHOCO%"=="1" exit /b 0
exit /b 1

:verify_git
where git >nul 2>&1
if errorlevel 1 exit /b 1
git --version >> "%LOG%" 2>&1
echo [OK] Git verified.
exit /b 0

:ensure_git
echo.
echo [STEP] Verifying Git...
call :verify_git
if not errorlevel 1 exit /b 0

call :try_winget_install Git.Git "Git"
call :verify_git
if not errorlevel 1 exit /b 0

if "%HAS_INTERNET%"=="1" call :install_git_official
call :refresh_path
call :verify_git
if not errorlevel 1 exit /b 0

if "%HAS_CHOCO%"=="0" call :install_chocolatey
if "%HAS_CHOCO%"=="1" choco install git -y --no-progress >> "%LOG%" 2>&1
call :refresh_path
call :verify_git
if not errorlevel 1 exit /b 0

set "FAILED_STEP=Git install failed. Check network, winget/App Installer, official Git download, or Chocolatey policy."
exit /b 1

:install_git_official
echo [STEP] Installing Git with official Git for Windows installer...
echo [%DATE% %TIME%] Official Git installer fallback >> "%LOG%"
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; $headers=@{'User-Agent'='FrenchVocabInstaller'}; $release=Invoke-RestMethod -Uri 'https://api.github.com/repos/git-for-windows/git/releases/latest' -Headers $headers -TimeoutSec 60; $asset=$release.assets | Where-Object { $_.name -match '64-bit\.exe$' } | Select-Object -First 1; if(-not $asset){ throw 'No Git 64-bit installer asset found' }; $out=Join-Path $env:TEMP $asset.name; Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $out -TimeoutSec 300; $p=Start-Process -FilePath $out -ArgumentList '/VERYSILENT','/NORESTART','/NOCANCEL' -Wait -PassThru; exit $p.ExitCode" >> "%LOG%" 2>&1
exit /b %ERRORLEVEL%

:find_python
set "PYTHON_CMD="
py -3.14 -c "import sys; raise SystemExit(0 if sys.version_info >= (3, 12) else 1)" >nul 2>&1 && set "PYTHON_CMD=py -3.14"
if not "%PYTHON_CMD%"=="" exit /b 0
py -3.13 -c "import sys; raise SystemExit(0 if sys.version_info >= (3, 12) else 1)" >nul 2>&1 && set "PYTHON_CMD=py -3.13"
if not "%PYTHON_CMD%"=="" exit /b 0
py -3.12 -c "import sys; raise SystemExit(0 if sys.version_info >= (3, 12) else 1)" >nul 2>&1 && set "PYTHON_CMD=py -3.12"
if not "%PYTHON_CMD%"=="" exit /b 0
py -3 -c "import sys; raise SystemExit(0 if sys.version_info >= (3, 12) else 1)" >nul 2>&1 && set "PYTHON_CMD=py -3"
if not "%PYTHON_CMD%"=="" exit /b 0
python -c "import sys; raise SystemExit(0 if sys.version_info >= (3, 12) else 1)" >nul 2>&1 && set "PYTHON_CMD=python"
if not "%PYTHON_CMD%"=="" exit /b 0
exit /b 1

:ensure_python
echo.
echo [STEP] Verifying Python 3.12+...
call :find_python
if not errorlevel 1 (
    echo [OK] Python verified: %PYTHON_CMD%
    %PYTHON_CMD% --version >> "%LOG%" 2>&1
    exit /b 0
)

call :try_winget_install Python.Python.3.12 "Python 3.12"
call :find_python
if not errorlevel 1 (
    echo [OK] Python verified: %PYTHON_CMD%
    %PYTHON_CMD% --version >> "%LOG%" 2>&1
    exit /b 0
)

if "%HAS_INTERNET%"=="1" call :install_python_official
call :refresh_path
call :find_python
if not errorlevel 1 (
    echo [OK] Python verified: %PYTHON_CMD%
    %PYTHON_CMD% --version >> "%LOG%" 2>&1
    exit /b 0
)

if "%HAS_CHOCO%"=="0" call :install_chocolatey
if "%HAS_CHOCO%"=="1" choco install python --version=3.12.10 -y --no-progress >> "%LOG%" 2>&1
call :refresh_path
call :find_python
if not errorlevel 1 (
    echo [OK] Python verified: %PYTHON_CMD%
    %PYTHON_CMD% --version >> "%LOG%" 2>&1
    exit /b 0
)

set "FAILED_STEP=Python 3.12+ install failed. Restart Windows if installed, then rerun this script."
exit /b 1

:install_python_official
echo [STEP] Installing Python with official python.org installer...
set "PYTHON_OFFICIAL_VERSION=3.12.10"
set "PYTHON_OFFICIAL_FILE=python-%PYTHON_OFFICIAL_VERSION%-amd64.exe"
if /I "%PROCESSOR_ARCHITECTURE%"=="ARM64" set "PYTHON_OFFICIAL_FILE=python-%PYTHON_OFFICIAL_VERSION%-arm64.exe"
set "PYTHON_OFFICIAL_URL=https://www.python.org/ftp/python/%PYTHON_OFFICIAL_VERSION%/%PYTHON_OFFICIAL_FILE%"
echo [%DATE% %TIME%] Official Python installer fallback: %PYTHON_OFFICIAL_URL% >> "%LOG%"
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; $out=Join-Path $env:TEMP '%PYTHON_OFFICIAL_FILE%'; Invoke-WebRequest -Uri '%PYTHON_OFFICIAL_URL%' -OutFile $out -TimeoutSec 300; $p=Start-Process -FilePath $out -ArgumentList '/quiet','InstallAllUsers=1','PrependPath=1','Include_test=0' -Wait -PassThru; exit $p.ExitCode" >> "%LOG%" 2>&1
exit /b %ERRORLEVEL%

:verify_node
where node >nul 2>&1
if errorlevel 1 exit /b 1
where npm.cmd >nul 2>&1
if errorlevel 1 exit /b 1
node --version >> "%LOG%" 2>&1
call npm.cmd --version >> "%LOG%" 2>&1
echo [OK] Node.js and npm verified.
exit /b 0

:ensure_node
echo.
echo [STEP] Verifying Node.js LTS and npm...
call :verify_node
if not errorlevel 1 exit /b 0

call :try_winget_install OpenJS.NodeJS.LTS "Node.js LTS"
call :verify_node
if not errorlevel 1 exit /b 0

if "%HAS_INTERNET%"=="1" call :install_node_official
call :refresh_path
call :verify_node
if not errorlevel 1 exit /b 0

if "%HAS_CHOCO%"=="0" call :install_chocolatey
if "%HAS_CHOCO%"=="1" choco install nodejs-lts -y --no-progress >> "%LOG%" 2>&1
call :refresh_path
call :verify_node
if not errorlevel 1 exit /b 0

set "FAILED_STEP=Node.js/npm install failed. Check network, winget/App Installer, official Node download, or Chocolatey policy."
exit /b 1

:install_node_official
echo [STEP] Installing Node.js with official nodejs.org LTS MSI...
echo [%DATE% %TIME%] Official Node.js installer fallback >> "%LOG%"
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; $arch=if([Environment]::Is64BitOperatingSystem){'x64'}else{'x86'}; $index=Invoke-RestMethod -Uri 'https://nodejs.org/dist/index.json' -TimeoutSec 60; $latest=$index | Where-Object { $_.lts -ne $false } | Select-Object -First 1; if(-not $latest){ throw 'No Node.js LTS release found' }; $ver=$latest.version; $msi='node-' + $ver + '-' + $arch + '.msi'; $url='https://nodejs.org/dist/' + $ver + '/' + $msi; $out=Join-Path $env:TEMP $msi; Invoke-WebRequest -Uri $url -OutFile $out -TimeoutSec 300; $p=Start-Process -FilePath 'msiexec.exe' -ArgumentList @('/i',$out,'/qn','/norestart') -Wait -PassThru; exit $p.ExitCode" >> "%LOG%" 2>&1
exit /b %ERRORLEVEL%

REM ============================================================
REM Project dependencies
REM ============================================================

:install_backend_dependencies
echo.
echo [STEP] Installing backend dependencies...
echo [%DATE% %TIME%] Installing backend dependencies >> "%LOG%"
set "VENV_RECREATED=0"

if not exist "backend\requirements.txt" (
    echo [WARN] backend\requirements.txt not found. Skipping backend dependency install.
    echo [%DATE% %TIME%] backend requirements missing >> "%LOG%"
    exit /b 0
)

if exist ".venv\Scripts\python.exe" (
    echo [OK] Existing .venv found. Reusing it.
    ".venv\Scripts\python.exe" -m pip --version >> "%LOG%" 2>&1
    if errorlevel 1 (
        echo [WARN] Existing .venv has an unusable pip. Recreating .venv...
        echo [%DATE% %TIME%] Existing .venv pip unusable; recreating .venv >> "%LOG%"
        powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "Remove-Item -LiteralPath '.venv' -Recurse -Force" >> "%LOG%" 2>&1
        if errorlevel 1 (
            set "FAILED_STEP=Failed to remove damaged Python virtual environment"
            exit /b 1
        )
    )
)

if exist ".venv\Scripts\python.exe" (
    echo [OK] Python virtual environment is usable.
) else (
    call :recreate_backend_venv
    if errorlevel 1 (
        exit /b 1
    )
    set "VENV_RECREATED=1"
)

if not exist ".venv\Scripts\python.exe" (
    set "FAILED_STEP=.venv was not created correctly"
    exit /b 1
)

".venv\Scripts\python.exe" -m pip install --upgrade pip >> "%LOG%" 2>&1
if errorlevel 1 (
    if "%VENV_RECREATED%"=="0" (
        echo [WARN] pip upgrade failed. Recreating .venv and retrying once...
        echo [%DATE% %TIME%] pip upgrade failed; recreating .venv and retrying >> "%LOG%"
        call :recreate_backend_venv
        if errorlevel 1 exit /b 1
        set "VENV_RECREATED=1"
        ".venv\Scripts\python.exe" -m pip install --upgrade pip >> "%LOG%" 2>&1
    )
    if errorlevel 1 (
        set "FAILED_STEP=Failed to upgrade pip in backend .venv"
        exit /b 1
    )
)

".venv\Scripts\python.exe" -m pip install -r backend\requirements.txt >> "%LOG%" 2>&1
if errorlevel 1 (
    if "%VENV_RECREATED%"=="0" (
        echo [WARN] Backend dependency install failed. Recreating .venv and retrying once...
        echo [%DATE% %TIME%] backend requirements install failed; recreating .venv and retrying >> "%LOG%"
        call :recreate_backend_venv
        if errorlevel 1 exit /b 1
        set "VENV_RECREATED=1"
        ".venv\Scripts\python.exe" -m pip install --upgrade pip >> "%LOG%" 2>&1
        if errorlevel 1 (
            set "FAILED_STEP=Failed to upgrade pip in recreated backend .venv"
            exit /b 1
        )
        ".venv\Scripts\python.exe" -m pip install -r backend\requirements.txt >> "%LOG%" 2>&1
    )
    if errorlevel 1 (
        set "FAILED_STEP=Failed to install backend\requirements.txt"
        exit /b 1
    )
)

echo [OK] Backend dependencies installed.
echo [%DATE% %TIME%] Backend dependencies installed >> "%LOG%"
exit /b 0

:recreate_backend_venv
if exist ".venv" (
    powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "Remove-Item -LiteralPath '.venv' -Recurse -Force" >> "%LOG%" 2>&1
    if errorlevel 1 (
        set "FAILED_STEP=Failed to remove damaged Python virtual environment"
        exit /b 1
    )
)
echo [STEP] Creating Python virtual environment .venv...
%PYTHON_CMD% -m venv .venv >> "%LOG%" 2>&1
if errorlevel 1 (
    set "FAILED_STEP=Failed to create Python virtual environment"
    exit /b 1
)
if not exist ".venv\Scripts\python.exe" (
    set "FAILED_STEP=.venv was not created correctly"
    exit /b 1
)
exit /b 0

:install_frontend_dependencies
echo.
echo [STEP] Installing frontend dependencies...
echo [%DATE% %TIME%] Installing frontend dependencies >> "%LOG%"

if not exist "frontend\package.json" (
    echo [WARN] frontend\package.json not found. Skipping frontend dependency install.
    echo [%DATE% %TIME%] frontend package missing >> "%LOG%"
    exit /b 0
)

pushd frontend
if errorlevel 1 (
    set "FAILED_STEP=Cannot enter frontend folder"
    exit /b 1
)

popd

powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%ROOT%build_frontend_prod.ps1" -ProjectRoot "%ROOT%" >> "%LOG%" 2>&1
if errorlevel 1 (
    set "FAILED_STEP=frontend production build failed"
    goto FAIL
) else (
    echo [OK] Frontend build succeeded.
    echo [%DATE% %TIME%] Frontend build succeeded >> "%LOG%"
)

echo [OK] Frontend production build verified.
exit /b 0

REM ============================================================
REM Failure / help
REM ============================================================

:FAIL
echo.
echo ============================================================
echo [FAILED]
echo Failed step: %FAILED_STEP%
echo Log file: %LOG%
echo.
echo Common causes:
echo   - No internet connection or proxy blocks downloads
echo   - Windows policy blocks installers or App Installer
echo   - Antivirus blocks winget, MSI, EXE, or Chocolatey
echo   - PowerShell execution policy is restricted
echo   - Python, Git, or Node installed but PATH needs refresh/restart
echo   - Corporate/school device management disables package installation
echo ============================================================
echo [%DATE% %TIME%] FAILED: %FAILED_STEP% >> "%LOG%"
exit /b 1

:EARLY_FAIL
echo [ERROR] %FAILED_STEP%
if not "%LOG%"=="" (
    echo [INFO] Log file: %LOG%
    echo [%DATE% %TIME%] FAILED: %FAILED_STEP% >> "%LOG%"
)
if "%PAUSE_ON_EXIT%"=="1" pause
exit /b 1

:SHOW_HELP
echo French Vocabulary Local Web Admin installer
echo.
echo Usage:
echo   install_local_web_env_robust.bat [options]
echo.
echo Options:
echo   --help               Show this help.
echo   --check-only         Verify tools/project files without installing anything.
echo   --no-self-elevate    Do not open an elevated window automatically.
echo   --no-pause           Do not pause before exiting.
echo.
echo This installer verifies or installs Git, Python 3.12+, Node.js LTS,
echo backend Python dependencies, and frontend npm dependencies.
exit /b 0
