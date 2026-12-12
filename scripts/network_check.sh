#!/usr/bin/env bash
# network_check.sh - cek internet, DNS, dan API GBIF. Error dicatat ke logs/ingest.log
set -uo pipefail
cd "$(dirname "$0")/.."
GBIF_BASE="${GBIF_BASE_URL:-https://api.gbif.org/v1}"
LOG="logs/ingest.log"
mkdir -p logs
status=0
log() { echo "[$(date '+%F %T')] $*" | tee -a "$LOG"; }

if ping -c 1 -W 3 8.8.8.8 >/dev/null 2>&1; then
    echo "[OK]    Koneksi internet (ping 8.8.8.8)"
else
    echo "[WARN]  Ping 8.8.8.8 gagal (ICMP mungkin diblokir)"
fi

if getent hosts api.gbif.org >/dev/null 2>&1 || [[ "$GBIF_BASE" != *api.gbif.org* ]]; then
    echo "[OK]    DNS resolve berhasil"
else
    log "ERROR network_check: DNS gagal resolve api.gbif.org"; status=1
fi

code=$(curl -s --max-time 10 -o /dev/null -w "%{http_code}" "$GBIF_BASE/occurrence/search?limit=1") || code=000
if [[ "$code" == "200" ]]; then
    echo "[OK]    API GBIF dapat diakses ($GBIF_BASE)"
else
    log "ERROR network_check: API GBIF tidak dapat diakses (HTTP $code)"; status=1
fi
exit $status
