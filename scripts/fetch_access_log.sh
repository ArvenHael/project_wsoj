#!/usr/bin/env bash
# fetch_access_log.sh - salin access log Apache ke logs/access.log untuk cleaning.sh (SysAdmin)
# pipeuser harus anggota grup adm agar bisa membaca log Apache.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${ACCESS_LOG_SRC:-/var/log/apache2/access.log}"
DST="$REPO/logs/access.log"
LOG="$REPO/logs/pipeline.log"
mkdir -p "$REPO/logs"

if [[ -r "$SRC" ]]; then
    cp "$SRC" "$DST"
    echo "[$(date '+%F %T')] fetch_access_log: $(wc -l < "$DST") baris disalin" >> "$LOG"
    echo "access log disalin ($(wc -l < "$DST") baris)"
else
    echo "[$(date '+%F %T')] fetch_access_log: PERINGATAN tidak bisa membaca $SRC" >> "$LOG"
    echo "peringatan: $SRC tidak terbaca, dilewati" >&2
fi
