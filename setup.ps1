# Setup Claude Rules
# Usage: .\setup.ps1 -Language java -TargetProject "C:\path\to\project"
# Or:    .\setup.ps1 -Language go -TargetProject "."

param(
    [Parameter(Mandatory=$true)]
    [ValidateSet("java", "go")]
    [string]$Language,

    [string]$TargetProject = "."
)

$ErrorActionPreference = "Stop"

# Get script directory
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$SourceDir = Join-Path $ScriptDir "$Language\rename_this_folder_to_dot_claude"

# Resolve target path
if ($TargetProject -eq ".") {
    $TargetProject = $PWD
} else {
    $TargetProject = Resolve-Path $TargetProject -ErrorAction SilentlyContinue
    if (-not $TargetProject) {
        Write-Host "Error: Target project path does not exist" -ForegroundColor Red
        exit 1
    }
}
$TargetDir = Join-Path $TargetProject ".claude"

Write-Host "Claude Rules Setup ($Language)" -ForegroundColor Green
Write-Host "=========================================="
Write-Host ""

# Validate source exists
if (-not (Test-Path $SourceDir)) {
    Write-Host "Error: Source folder not found: $SourceDir" -ForegroundColor Red
    Write-Host "Available languages:" -ForegroundColor Yellow
    Get-ChildItem $ScriptDir -Directory | Where-Object { Test-Path (Join-Path $_.FullName "rename_this_folder_to_dot_claude") } | ForEach-Object { Write-Host "  - $($_.Name)" }
    exit 1
}

Write-Host "Source: $SourceDir"
Write-Host "Target: $TargetDir"
Write-Host ""

# Check if target already exists
if (Test-Path $TargetDir) {
    Write-Host "Warning: .claude folder already exists at $TargetDir" -ForegroundColor Yellow
    Write-Host ""
    $reply = Read-Host "Overwrite? (y/N)"
    if ($reply -notmatch "^[Yy]$") {
        Write-Host "Aborted."
        exit 0
    }

    # Backup context.md if it exists
    $contextFile = Join-Path $TargetDir "context.md"
    $contextBackup = Join-Path $TargetDir "context.md.backup"
    if (Test-Path $contextFile) {
        Write-Host "Backing up existing context.md..."
        Copy-Item $contextFile $contextBackup -Force
    }

    Remove-Item $TargetDir -Recurse -Force
}

# Copy files
Write-Host "Copying Claude rules ($Language)..."
Copy-Item $SourceDir $TargetDir -Recurse

# Setup context.md
$templateFile = Join-Path $TargetDir "context.template.md"
$contextFile = Join-Path $TargetDir "context.md"
$contextBackup = Join-Path $TargetDir "context.md.backup"

if (Test-Path $templateFile) {
    if (Test-Path $contextBackup) {
        Write-Host "Restoring your context.md from backup..."
        Move-Item $contextBackup $contextFile -Force
    } else {
        Write-Host "Creating context.md from template..."
        Copy-Item $templateFile $contextFile
    }
}

Write-Host ""
Write-Host "Setup complete!" -ForegroundColor Green
Write-Host ""
Write-Host "Next steps:"
Write-Host "  1. Edit $TargetDir\context.md with your project info"
Write-Host "  2. Run 'claude' in your project directory"
Write-Host ""
