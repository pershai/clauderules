#!/bin/bash
# Setup Claude Rules for Java/Spring Boot Projects
# Usage: ./setup.sh /path/to/your/project

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Get script directory (where this repo is cloned)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_DIR="$SCRIPT_DIR/rename_this_folder_to_dot_claude"

# Target project path
TARGET_PROJECT="${1:-.}"
TARGET_DIR="$TARGET_PROJECT/.claude"

echo -e "${GREEN}Claude Rules Setup for Java/Spring Boot${NC}"
echo "=========================================="
echo ""

# Validate source exists
if [ ! -d "$SOURCE_DIR" ]; then
    echo -e "${RED}Error: Source folder not found: $SOURCE_DIR${NC}"
    exit 1
fi

# Resolve absolute path
TARGET_PROJECT=$(cd "$TARGET_PROJECT" 2>/dev/null && pwd || echo "$TARGET_PROJECT")
TARGET_DIR="$TARGET_PROJECT/.claude"

echo "Source: $SOURCE_DIR"
echo "Target: $TARGET_DIR"
echo ""

# Check if target already exists
if [ -d "$TARGET_DIR" ]; then
    echo -e "${YELLOW}Warning: .claude folder already exists at $TARGET_DIR${NC}"
    echo ""
    read -p "Overwrite? (y/N): " -n 1 -r
    echo ""
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo "Aborted."
        exit 0
    fi

    # Backup context.md if it exists and is not a template
    if [ -f "$TARGET_DIR/context.md" ]; then
        echo "Backing up existing context.md..."
        cp "$TARGET_DIR/context.md" "$TARGET_DIR/context.md.backup"
    fi

    rm -rf "$TARGET_DIR"
fi

# Copy files
echo "Copying Claude rules..."
cp -r "$SOURCE_DIR" "$TARGET_DIR"

# Setup context.md
if [ -f "$TARGET_DIR/context.template.md" ]; then
    if [ -f "$TARGET_DIR/context.md.backup" ]; then
        echo "Restoring your context.md from backup..."
        mv "$TARGET_DIR/context.md.backup" "$TARGET_DIR/context.md"
    else
        echo "Creating context.md from template..."
        cp "$TARGET_DIR/context.template.md" "$TARGET_DIR/context.md"
    fi
fi

# Make scripts executable
if [ -d "$TARGET_DIR/scripts" ]; then
    chmod +x "$TARGET_DIR/scripts/"*.sh 2>/dev/null || true
fi

echo ""
echo -e "${GREEN}Setup complete!${NC}"
echo ""
echo "Next steps:"
echo "  1. Edit $TARGET_DIR/context.md with your project info"
echo "  2. Run 'claude' in your project directory"
echo ""
