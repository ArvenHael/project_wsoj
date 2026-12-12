#!/usr/bin/env bash
# ingestion.sh - ambil data GBIF per halaman, gabungkan ke data/raw/YYYY-MM-DD/data_raw.json
# Usage: scripts/ingestion.sh [KODE_NEGARA] [MAX_HALAMAN]   (MAX_HALAMAN 0 = semua)
# Jika gagal, file lama TIDAK dihapus dan error dicatat di logs/ingest.log
set -euo pipefail
cd "$(dirname "$0")/.."
DATE="${DATE:-$(date +%F)}"
GBIF_BASE="${GBIF_BASE_URL:-https://api.gbif.org/v1}"
COUNTRY="${1:-ID}"
MAX_PAGES="${2:-3}"
LIMIT=300
SLEEP_SEC="${SLEEP_SEC:-1}"
OUT_DIR="data/raw/$DATE"
RAW="$OUT_DIR/data_raw.json"
LOG="logs/ingest.log"
mkdir -p "$OUT_DIR" logs
TMP_DIR="$(mktemp -d)"; trap 'rm -rf "$TMP_DIR"' EXIT

log()  { echo "[$(date '+%F %T')] $*" | tee -a "$LOG"; }
fail() { log "ERROR ingestion: $*"; log "File lama tidak dihapus: $RAW"; exit 1; }

log "Mulai ingestion tanggal=$DATE country=$COUNTRY"
OFFSET=0; PAGE=0
while true; do
    OUT="$TMP_DIR/page_$(printf %04d $PAGE).json"
    code=$(curl -s --max-time 120 -o "$OUT" -w "%{http_code}" \
        "$GBIF_BASE/occurrence/search?country=$COUNTRY&limit=$LIMIT&offset=$OFFSET") || code=000
    [[ "$code" == "200" ]] || fail "request offset=$OFFSET gagal (HTTP $code)"
    jq -e '.results' "$OUT" >/dev/null 2>&1 || fail "respons offset=$OFFSET bukan JSON GBIF yang valid"
    COUNT=$(jq '.results | length' "$OUT")
    END=$(jq -r '.endOfRecords' "$OUT")
    log "halaman $PAGE: $COUNT record (offset=$OFFSET)"
    PAGE=$((PAGE + 1))
    [[ "$END" == "true" ]] && break
    [[ "$MAX_PAGES" -gt 0 && "$PAGE" -ge "$MAX_PAGES" ]] && break
    OFFSET=$((OFFSET + LIMIT))
    sleep "$SLEEP_SEC"
done

# Hanya tulis file baru setelah semua halaman berhasil
jq -s '{results: [.[].results[]]}' "$TMP_DIR"/page_*.json > "$TMP_DIR/merged.json"
mv "$TMP_DIR/merged.json" "$RAW"
log "Selesai: $PAGE halaman -> $RAW"
