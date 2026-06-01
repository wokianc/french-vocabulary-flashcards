param(
    [Parameter(Mandatory = $true)]
    [string]$Destination,

    [switch]$Mirror
)

$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$destinationFullPath = [System.IO.Path]::GetFullPath($Destination)

if ($destinationFullPath.TrimEnd('\') -eq $repoRoot.TrimEnd('\')) {
    throw "Destination must not be the project root."
}

$repoPrefix = $repoRoot.TrimEnd('\') + '\'
if ($destinationFullPath.StartsWith($repoPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "Destination must not be inside the project root: $destinationFullPath"
}

$excludeDirs = @(
    "build",
    ".dart_tool",
    ".gradle",
    ".plugin_symlinks",
    ".symlinks",
    "Pods",
    "ephemeral",
    "node_modules",
    "dist",
    "coverage",
    ".pytest_cache",
    "__pycache__",
    ".venv",
    "venv",
    "APP_WORKTREES",
    "Tests temp",
    "AI Work Temp"
)

$copyMode = if ($Mirror) { "/MIR" } else { "/E" }
$arguments = @(
    $repoRoot,
    $destinationFullPath,
    $copyMode,
    "/R:2",
    "/W:2",
    "/NFL",
    "/NDL",
    "/NP",
    "/XD"
) + $excludeDirs

Write-Host "Source:      $repoRoot"
Write-Host "Destination: $destinationFullPath"
Write-Host "Mode:        $(if ($Mirror) { 'mirror destination' } else { 'copy/update only' })"
Write-Host "Excluding:   $($excludeDirs -join ', ')"

& robocopy @arguments
$code = $LASTEXITCODE

if ($code -le 7) {
    Write-Host "Slim backup completed. Robocopy exit code: $code"
    exit 0
}

throw "Robocopy failed with exit code $code."
