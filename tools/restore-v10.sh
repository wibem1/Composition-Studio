#!/bin/sh
# Restores a previously backed-up Composition Studio v10.0.0 installation.
set -eu

BACKUP_DIR="${1:-}"
DST_DIR="${2:-$HOME/Library/Application Support/REAPER/Scripts/Composition Studio}"

if [ -z "$BACKUP_DIR" ] || [ ! -d "$BACKUP_DIR" ]; then
  echo "Usage: $0 <backup-directory> [target-directory]" >&2
  exit 1
fi

echo "Restoring $BACKUP_DIR -> $DST_DIR"
rm -rf "$DST_DIR"
cp -a "$BACKUP_DIR" "$DST_DIR"
echo "Restore complete. Restart Composition Studio in REAPER to reload v10.0.0."
