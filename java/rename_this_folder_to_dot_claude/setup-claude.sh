#!/bin/bash
# setup-claude.sh - Add Claude standards to a Java project
#
# Usage:
#   ./setup-claude.sh [branch]
#
# Or run directly from URL:
#   curl -sL https://raw.githubusercontent.com/your-org/claude-standards/main/setup-claude.sh | bash
#
# Environment variables:
#   CLAUDE_STANDARDS_REPO - Override the default repo URL

set -e

REPO="${CLAUDE_STANDARDS_REPO:-git@github.com:your-org/claude-standards.git}"
BRANCH="${1:-main}"

echo "==========================================="
echo "  Claude Standards Setup"
echo "==========================================="
echo ""
echo "Repository: $REPO"
echo "Branch: $BRANCH"
echo ""

# Check if we're in a git repo
if ! git rev-parse --is-inside-work-tree > /dev/null 2>&1; then
    echo "Error: Not inside a git repository."
    echo "Please run 'git init' first or navigate to your project root."
    exit 1
fi

# Check if .claude already exists
if [ -d ".claude" ]; then
    echo "Warning: .claude directory already exists."
    read -p "Do you want to remove it and re-add? (y/N) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        rm -rf .claude
        git add -A
        git commit -m "Remove .claude for re-setup" || true
    else
        echo "Aborted."
        exit 1
    fi
fi

# Add via git subtree
echo "Adding Claude standards via git subtree..."
git subtree add --prefix=.claude "$REPO" "$BRANCH" --squash

# Initialize context.md from template
if [ -f .claude/context.template.md ]; then
    if [ ! -f .claude/context.md ]; then
        echo "Initializing context.md from template..."
        mv .claude/context.template.md .claude/context.md
    else
        echo "context.md already exists, removing template..."
        rm .claude/context.template.md
    fi
    git add .claude/
    git commit -m "Initialize project context.md from template"
fi

# Remove setup script from project (it's for the shared repo)
if [ -f .claude/setup-claude.sh ]; then
    rm .claude/setup-claude.sh
    git add .claude/
    git commit -m "Remove setup script (not needed in project)" || true
fi

# Create docs structure if it doesn't exist
if [ ! -d "docs" ]; then
    echo "Creating docs structure..."
    mkdir -p docs/{00_adr,01_change_plans,02_implementation_logs,03_testing_guides}

    # Create .gitkeep files to track empty directories
    touch docs/00_adr/.gitkeep
    touch docs/01_change_plans/.gitkeep
    touch docs/02_implementation_logs/.gitkeep
    touch docs/03_testing_guides/.gitkeep

    git add docs/
    git commit -m "Add documentation structure"
fi

echo ""
echo "==========================================="
echo "  Setup Complete!"
echo "==========================================="
echo ""
echo "Your project now has Claude Code standards in .claude/"
echo ""
echo "Next steps:"
echo "  1. Edit .claude/context.md with your project's info:"
echo "     - Tech versions (Java, Spring Boot, etc.)"
echo "     - Current state and known issues"
echo "     - What you're currently working on"
echo ""
echo "  2. Start Claude Code:"
echo "     $ claude"
echo ""
echo "  3. Try a skill:"
echo "     /backend   - For service implementation"
echo "     /qa        - For testing"
echo "     /deploy    - To build and deploy"
echo ""
echo "To update standards later:"
echo "  $ git subtree pull --prefix=.claude $REPO $BRANCH --squash"
echo ""
