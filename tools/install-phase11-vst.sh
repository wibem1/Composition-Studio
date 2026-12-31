#!/bin/sh
# Controlled installer/updater for Composition Studio 11.0.0-test.2 (Phase 11 Universal VST).
# Always creates a full backup of the existing installation before copying any files.
set -eu

SRC_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DST_DIR="${1:-$HOME/Library/Application Support/REAPER/Scripts/Composition Studio}"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="${DST_DIR}.backup-before-11.0.0-test.2-${STAMP}"

if [ ! -d "$DST_DIR" ]; then
  echo "Error: target directory not found: $DST_DIR" >&2
  exit 1
fi

echo "1. Backing up existing installation to: $BACKUP_DIR"
cp -a "$DST_DIR" "$BACKUP_DIR"

echo "2. Installing Composition Studio 11.0.0-test.2 files..."
cp "$SRC_DIR/Composition Studio.lua" \
   "$SRC_DIR/Codex Bridge.lua" \
   "$SRC_DIR/Codex Revolt.lua" \
   "$SRC_DIR/Codex VST.lua" \
   "$SRC_DIR/Codex Instruments.lua" \
   "$SRC_DIR/Composition Studio MCP.py" \
   "$DST_DIR/"

rm -rf "$DST_DIR/InstrumentProfiles"
cp -R "$SRC_DIR/InstrumentProfiles" "$DST_DIR/InstrumentProfiles"

echo "3. Installed successfully."
echo "   Backup location: $BACKUP_DIR"
echo "   Note: Codex (~/.codex/config.toml) and Antigravity MCP configs remain unchanged."
echo "   Next: Restart Composition Studio in REAPER and verify cs_get_project reports 11.0.0-test.2 / phase 11."
