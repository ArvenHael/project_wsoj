#!/usr/bin/env bash
# run_pipeline.sh - akses log -> cek jaringan -> ingestion -> cleaning -> analytics -> arsip -> backup -> dashboard
# Usage: scripts/run_pipeline.sh [KODE_NEGARA] [MAX_HALAMAN]
# Jika tarik data gagal, pipeline tetap lanjut dengan data lama dan status dicatat.
set -uo pipefail
cd "$(dirname "$0")/.."
export DATE=$(date +%F)
COUNTRY="${1:-ID}"; MAX_PAGES="${2:-3}"
mkdir -p logs
LOG="logs/pipeline.log"
log() { echo "[$(date '+%F %T')] $*" | tee -a "$LOG"; }

OK=1
./scripts/fetch_access_log.sh || log "WARN fetch_access_log gagal"

if ! { ./scripts/network_check.sh && ./scripts/ingestion.sh "$COUNTRY" "$MAX_PAGES"; }; then
  OK=0; log "WARN tarik data gagal, memakai data lama"
fi

# kalau data hari ini tidak ada, pakai tanggal data mentah terakhir
if [[ ! -s "data/raw/$DATE/data_raw.json" ]]; then
  LATEST=$(ls -d data/raw/*/ 2>/dev/null | sort | tail -1 | xargs -r basename)
  if [[ -n "$LATEST" ]]; then DATE="$LATEST"; export DATE; fi
fi

if [[ -s "data/raw/$DATE/data_raw.json" ]]; then
  ./scripts/cleaning.sh && ./scripts/analytics.sh || { OK=0; log "WARN cleaning/analytics gagal"; }
else
  OK=0; log "WARN belum ada data mentah sama sekali"
fi

./scripts/archive.sh || log "WARN arsip gagal"
./scripts/backup.sh || log "WARN backup gagal"

if [[ $OK -eq 1 ]]; then
  echo "OK|$(date '+%F %T')" > logs/status.txt
  date '+%F %T' > logs/last_success.txt
else
  echo "GAGAL|$(date '+%F %T')" > logs/status.txt
fi

./scripts/gen_dashboard.sh
log "Pipeline selesai (status=$([[ $OK -eq 1 ]] && echo OK || echo GAGAL), data=$DATE)"
