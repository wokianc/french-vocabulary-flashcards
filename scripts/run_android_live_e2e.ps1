param(
    [string]$Avd = "Pixel_API_35_QA",
    [Parameter(Mandatory = $true)]
    [string]$ServerUrl,
    [string]$Target = "integration_test/android_live_ui_e2e_test.dart",
    [int]$BootTimeoutSeconds = 180
)

$ErrorActionPreference = "Stop"

$RepoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$MobileRoot = Join-Path $RepoRoot "APP/mobile_app"
$SdkRoot = $env:ANDROID_HOME
if (-not $SdkRoot) {
    $SdkRoot = $env:ANDROID_SDK_ROOT
}

function Resolve-AndroidTool {
    param(
        [string]$Name,
        [string]$RelativePath
    )

    if ($SdkRoot) {
        $Candidate = Join-Path $SdkRoot $RelativePath
        if (Test-Path $Candidate) {
            return $Candidate
        }
    }

    $Command = Get-Command $Name -ErrorAction SilentlyContinue
    if ($Command) {
        return $Command.Source
    }

    throw "Cannot find $Name. Set ANDROID_HOME/ANDROID_SDK_ROOT or add it to PATH."
}

function Get-ReadyDevice {
    param([string]$Adb)

    $DeviceLines = & $Adb devices | Select-Object -Skip 1
    foreach ($Line in $DeviceLines) {
        if ($Line -match "^\s*(\S+)\s+device\s*$") {
            return $Matches[1]
        }
    }
    return $null
}

function Wait-ForBootedDevice {
    param(
        [string]$Adb,
        [int]$TimeoutSeconds
    )

    $Deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $Deadline) {
        $Device = Get-ReadyDevice -Adb $Adb
        if ($Device) {
            $BootCompleted = (& $Adb -s $Device shell getprop sys.boot_completed).Trim()
            if ($BootCompleted -eq "1") {
                return $Device
            }
        }
        Start-Sleep -Seconds 3
    }

    throw "No booted Android device became ready within $TimeoutSeconds seconds."
}

if ([string]::IsNullOrWhiteSpace($ServerUrl)) {
    throw "ServerUrl is required, for example http://192.168.1.20:8765."
}

$Adb = Resolve-AndroidTool -Name "adb" -RelativePath "platform-tools/adb.exe"
$Emulator = Resolve-AndroidTool -Name "emulator" -RelativePath "emulator/emulator.exe"

& $Adb start-server | Out-Null
$Device = Get-ReadyDevice -Adb $Adb
if (-not $Device) {
    Write-Host "Starting Android emulator '$Avd'..."
    Start-Process `
        -FilePath $Emulator `
        -ArgumentList @("-avd", $Avd, "-no-snapshot-load", "-no-boot-anim") `
        -WindowStyle Hidden | Out-Null
}

$Device = Wait-ForBootedDevice -Adb $Adb -TimeoutSeconds $BootTimeoutSeconds
Write-Host "Using Android device: $Device"

$TempRoot = Join-Path (Split-Path $RepoRoot -Parent) "AI Work Temp/APP lang"
New-Item -ItemType Directory -Force -Path $TempRoot | Out-Null
$LogcatPath = Join-Path $TempRoot "android_live_e2e_logcat_latest.txt"

Push-Location $MobileRoot
try {
    $Defines = @(
        "--dart-define=E2E_MODE=1",
        "--dart-define=E2E_SERVER_URL=$ServerUrl"
    )

    & flutter test $Target -d $Device @Defines
    $ExitCode = $LASTEXITCODE
    if ($ExitCode -ne 0) {
        Write-Host "flutter test failed; retrying with flutter drive..."
        & flutter drive `
            --driver=test_driver/integration_test.dart `
            --target=$Target `
            -d $Device `
            @Defines
        $ExitCode = $LASTEXITCODE
    }

    & $Adb -s $Device logcat -d -t 4000 | Set-Content -Encoding UTF8 $LogcatPath
    Write-Host "Logcat snapshot: $LogcatPath"

    if ($ExitCode -ne 0) {
        exit $ExitCode
    }
}
finally {
    Pop-Location
}
