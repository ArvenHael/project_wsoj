#!/usr/bin/env bash
# run_pipeline.sh - network check -> ingestion -> cleaning -> analytics (satu tanggal yang sama)
# Usage: scripts/run_pipeline.sh [KODE_NEGARA] [MAX_HALAMAN]
set -euo pipefail
cd "$(dirname "$0")/.."
export DATE=$(date +%F)
COUNTRY="${1:-ID}"; MAX_PAGES="${2:-3}"

./scripts/network_check.sh
./scripts/ingestion.sh "$COUNTRY" "$MAX_PAGES"
./scripts/cleaning.sh
./scripts/analytics.sh
echo "Pipeline selesai untuk $DATE."
