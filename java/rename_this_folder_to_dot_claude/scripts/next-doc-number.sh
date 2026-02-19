#!/bin/bash
# Returns the next available document number for a given docs folder
# Usage: ./next-doc-number.sh <folder-path>
# Example: ./next-doc-number.sh docs/01_change_plans

set -e

FOLDER="${1:-.}"

if [ ! -d "$FOLDER" ]; then
    echo "000001"
    exit 0
fi

# Find the highest numbered file in the folder
HIGHEST=$(ls -1 "$FOLDER" 2>/dev/null | grep -E '^[0-9]{6}-' | sed 's/-.*//' | sort -n | tail -1)

if [ -z "$HIGHEST" ]; then
    echo "000001"
else
    # Remove leading zeros, increment, then re-pad
    NEXT=$((10#$HIGHEST + 1))
    printf "%06d\n" "$NEXT"
fi
