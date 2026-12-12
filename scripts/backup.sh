#!/usr/bin/env bash
# backup.sh - backup data bersih ke user/VM lain via rsync + SSH key (SysAdmin)
# Tujuan bisa diganti: BACKUP_DEST="backupuser@IP:/home/backupuser/backup/" scripts/backup.sh
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$REPO/logs" "$REPO/data/clean"
LOG="$REPO/logs/pipeline.log"
KEY="${BACKUP_KEY:-$HOME/.ssh/id_backup}"
DEST="${BACKUP_DEST:-backupuser@localhost:/home/backupuser/backup/}"

echo "[$(date '+%F %T')] backup: mulai -> $DEST" >> "$LOG"
if rsync -az -e "ssh -i $KEY -o StrictHostKeyChecking=accept-new -o BatchMode=yes" "$REPO/data/clean/" "$DEST" >> "$LOG" 2>&1; then
    echo "[$(date '+%F %T')] backup: selesai" >> "$LOG"
    echo "backup selesai"
else
    echo "[$(date '+%F %T')] backup: GAGAL" >> "$LOG"
    echo "backup GAGAL, lihat $LOG" >&2
    exit 1
fi
