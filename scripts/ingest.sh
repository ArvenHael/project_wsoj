#!/usr/bin/env bash
# PLACEHOLDER (milik Data Engineer)
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
D="$REPO/data/raw/$(date +%F)"
mkdir -p "$D"
echo "data mentah contoh $(date '+%T')" > "$D/raw.txt"
echo "ingest selesai"
