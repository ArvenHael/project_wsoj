#!/usr/bin/env bash
# archive.sh - arsipkan folder tanggal lama di data/raw dan data/clean ke data/archive/*.tar.gz (DevOps)
# KEEP_DAYS = berapa hari terakhir yang dibiarkan (default 7). Folder terbaru tidak pernah diarsipkan.
set -euo pipefail
cd "$(dirname "$0")/.."
KEEP_DAYS="${KEEP_DAYS:-7}"
CUTOFF=$(date -d "-$KEEP_DAYS days" +%F)
mkdir -p data/archive logs
for base in raw clean; do
  [[ -d "data/$base" ]] || continue
  LATEST=$( (ls -1 "data/$base" || true) | sort | tail -1 )
  for d in data/$base/*/; do
    [[ -d "$d" ]] || continue
    name=$(basename "$d")
    [[ "$name" == "$LATEST" ]] && continue
    [[ "$name" < "$CUTOFF" ]] || continue
    tar -czf "data/archive/${base}_${name}.tar.gz" -C "data/$base" "$name"
    rm -rf "data/$base/$name"
    echo "[$(date '+%F %T')] archive: $base/$name -> data/archive/${base}_${name}.tar.gz" >> logs/pipeline.log
  done
done
echo "arsip selesai"
