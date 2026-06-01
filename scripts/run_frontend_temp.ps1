param(
    [string[]]$NpmArgs = @("run", "build"),
    [switch]$SkipInstall,
    [switch]$Keep,
    [string]$CopyDistTo
)

$ErrorActionPreference = "Stop"

function Invoke-Npm {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments
    )

    & npm.cmd @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "npm.cmd $($Arguments -join ' ') failed with exit code $LASTEXITCODE"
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
$frontendSource = Join-Path $repoRoot "APP\local_web_admin_server\frontend"

if (-not (Test-Path -LiteralPath (Join-Path $frontendSource "package.json"))) {
    throw "Frontend package.json not found: $frontendSource"
}

Get-Command npm.cmd -ErrorAction Stop | Out-Null
New-Item -ItemType Directory -Force -Path $tempRoot | Out-Null

$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$workRoot = Join-Path $tempRoot "frontend_run_$timestamp"
$npmCache = Join-Path $tempRoot "caches\npm"
New-Item -ItemType Directory -Force -Path $npmCache | Out-Null

$oldNpmCache = $env:npm_config_cache
$succeeded = $false
$NpmArgs = Normalize-ArgumentList -Arguments $NpmArgs

try {
    Write-Host "[INFO] Copying frontend to temp workspace: $workRoot"
    Invoke-RobocopyChecked `
        -Source $frontendSource `
        -Destination $workRoot `
        -ExcludeDirs @("node_modules", "dist", "coverage", ".vitest")

    $env:npm_config_cache = $npmCache

    Push-Location $workRoot
    try {
        if (-not $SkipInstall) {
            if (Test-Path -LiteralPath "package-lock.json") {
                Invoke-Npm @("ci", "--include=optional")
            }
            else {
                Invoke-Npm @("install", "--include=optional")
            }
        }

        if ($NpmArgs.Count -gt 0) {
            Invoke-Npm $NpmArgs
        }
    }
    finally {
        Pop-Location
    }

    if ($CopyDistTo) {
        $distSource = Join-Path $workRoot "dist"
        if (-not (Test-Path -LiteralPath (Join-Path $distSource "index.html"))) {
            throw "Requested CopyDistTo, but temp build did not create dist/index.html."
        }

        $distTarget = [System.IO.Path]::GetFullPath($CopyDistTo)
        if (Test-Path -LiteralPath $distTarget) {
            Remove-Item -LiteralPath $distTarget -Recurse -Force
        }
        New-Item -ItemType Directory -Force -Path (Split-Path $distTarget -Parent) | Out-Null
        Copy-Item -LiteralPath $distSource -Destination $distTarget -Recurse -Force
        Write-Host "[INFO] Copied frontend dist to: $distTarget"
    }

    $succeeded = $true
}
finally {
    $env:npm_config_cache = $oldNpmCache

    if ($succeeded -and -not $Keep -and (Test-Path -LiteralPath $workRoot)) {
        Remove-Item -LiteralPath $workRoot -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "[INFO] Removed temp frontend workspace. Use -Keep to retain it."
    }
    elseif (Test-Path -LiteralPath $workRoot) {
        Write-Host "[INFO] Temp frontend workspace retained: $workRoot"
    }
}
