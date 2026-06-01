param(
    [string[]]$FlutterArgs = @("analyze"),
    [switch]$SkipPubGet,
    [switch]$Keep
)

$ErrorActionPreference = "Stop"

function Invoke-Flutter {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments
    )

    & flutter @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "flutter $($Arguments -join ' ') failed with exit code $LASTEXITCODE"
    }
}

function Normalize-ArgumentList {
    param([string[]]$Arguments)

    if ($Arguments.Count -eq 1 -and $Arguments[0].Contains(",")) {
        return @(
            $Arguments[0].Split(",") |
                ForEach-Object { $_.Trim() } |
                Where-Object { $_ }
        )
    }

    return @($Arguments)
}

function Invoke-RobocopyChecked {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Source,
        [Parameter(Mandatory = $true)]
        [string]$Destination,
        [string[]]$ExcludeDirs = @()
    )

    $arguments = @(
        $Source,
        $Destination,
        "/MIR",
        "/R:2",
        "/W:2",
        "/NFL",
        "/NDL",
        "/NP"
    )

    if ($ExcludeDirs.Count -gt 0) {
        $arguments += "/XD"
        $arguments += $ExcludeDirs
    }

    & robocopy @arguments | Out-Host
    $code = $LASTEXITCODE
    if ($code -gt 7) {
        throw "Robocopy failed with exit code $code."
    }
}

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$projectName = Split-Path $repoRoot -Leaf
$tempRoot = Join-Path (Split-Path $repoRoot -Parent) "AI Work Temp\$projectName"
$mobileSource = Join-Path $repoRoot "APP\mobile_app"

if (-not (Test-Path -LiteralPath (Join-Path $mobileSource "pubspec.yaml"))) {
    throw "Flutter pubspec.yaml not found: $mobileSource"
}

Get-Command flutter -ErrorAction Stop | Out-Null
New-Item -ItemType Directory -Force -Path $tempRoot | Out-Null

$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$workRoot = Join-Path $tempRoot "mobile_run_$timestamp"
$pubCache = Join-Path $tempRoot "caches\pub"
$gradleHome = Join-Path $tempRoot "caches\gradle"
New-Item -ItemType Directory -Force -Path $pubCache, $gradleHome | Out-Null

$oldPubCache = $env:PUB_CACHE
$oldGradleHome = $env:GRADLE_USER_HOME
$succeeded = $false
$FlutterArgs = Normalize-ArgumentList -Arguments $FlutterArgs

try {
    Write-Host "[INFO] Copying Flutter app to temp workspace: $workRoot"
    Invoke-RobocopyChecked `
        -Source $mobileSource `
        -Destination $workRoot `
        -ExcludeDirs @(
            "build",
            ".dart_tool",
            ".gradle",
            ".plugin_symlinks",
            ".symlinks",
            "Pods",
            "ephemeral"
        )

    $env:PUB_CACHE = $pubCache
    $env:GRADLE_USER_HOME = $gradleHome

    Push-Location $workRoot
    try {
        if (-not $SkipPubGet) {
            Invoke-Flutter @("pub", "get")
        }

        if ($FlutterArgs.Count -gt 0) {
            Invoke-Flutter $FlutterArgs
        }
    }
    finally {
        Pop-Location
    }

    $succeeded = $true
}
finally {
    $env:PUB_CACHE = $oldPubCache
    $env:GRADLE_USER_HOME = $oldGradleHome

    if ($succeeded -and -not $Keep -and (Test-Path -LiteralPath $workRoot)) {
        Remove-Item -LiteralPath $workRoot -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "[INFO] Removed temp mobile workspace. Use -Keep to retain it."
    }
    elseif (Test-Path -LiteralPath $workRoot) {
        Write-Host "[INFO] Temp mobile workspace retained: $workRoot"
    }
}
