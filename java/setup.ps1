# Setup Claude Rules for Java/Spring Boot Projects
# Usage: .\setup.ps1 -TargetProject "C:\path\to\your\project"
# Or:    .\setup.ps1  (uses current directory)

param(
    [string]$TargetProject = "."
)

$ErrorActionPreference = "Stop"

# Get script directory
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$SourceDir = Join-Path $ScriptDir "rename_this_folder_to_dot_claude"

# Resolve target path
$TargetProject = Resolve-Path $TargetProject -ErrorAction SilentlyContinue
if (-not $TargetProject) {
    $TargetProject = $PWD
}
$TargetDir = Join-Path $TargetProject ".claude"

Write-Host "Claude Rules Setup for Java/Spring Boot" -ForegroundColor Green
Write-Host "=========================================="
Write-Host ""

# Validate source exists
if (-not (Test-Path $SourceDir)) {
    Write-Host "Error: Source folder not found: $SourceDir" -ForegroundColor Red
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
Write-Host "Copying Claude rules..."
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
