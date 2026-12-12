#!/usr/bin/env bash
# log_resource.sh - catat penggunaan resource (top & ps) ke logs/resource.log (SysAdmin)
set -euo pipefail
export TERM="${TERM:-dumb}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$REPO/logs"
{
    echo "===== $(date '+%F %T') ====="
    top -bn1 | head -5
    echo "--- 5 proses terbesar (ps) ---"
    ps aux --sort=-%mem | head -6
} >> "$REPO/logs/resource.log"
echo "resource tercatat"
