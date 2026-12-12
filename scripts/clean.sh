#!/usr/bin/env bash
# PLACEHOLDER (milik Data Engineer)
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
D="$REPO/data/clean/$(date +%F)"
mkdir -p "$D"
printf 'id,nilai\n1,10\n2,20\n' > "$D/clean.csv"
echo "clean selesai"
