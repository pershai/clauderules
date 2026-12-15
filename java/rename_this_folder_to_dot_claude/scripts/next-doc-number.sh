#!/bin/bash
# Prints the next free document number (6 digits) in a docs folder.
# Usage: ./next-doc-number.sh <folder-path>
# Example: ./next-doc-number.sh docs/01_change_plans
# A folder that does not exist yet starts at 000001. Numbered files and
# numbered folders (docs/05_bug_reports/000001-x/) both count.
# Same behaviour as next-doc-number.bat.

set -e

if [ -z "$1" ]; then
    echo "Usage: $0 <folder-path>" >&2
    echo "Example: $0 docs/01_change_plans" >&2
    exit 1
fi

FOLDER="$1"

if [ ! -d "$FOLDER" ]; then
    echo "000001"
    exit 0
fi

# Find the highest numbered entry in the folder
HIGHEST=$(ls -1 "$FOLDER" 2>/dev/null | grep -E '^[0-9]{6}-' | sed 's/-.*//' | sort -n | tail -1)

if [ -z "$HIGHEST" ]; then
    echo "000001"
else
    # 10#: decimal even with leading zeros (000008 is not octal)
    NEXT=$((10#$HIGHEST + 1))
    printf "%06d\n" "$NEXT"
fi
