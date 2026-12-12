#!/usr/bin/env bash
# cleaning.sh - bersihkan data GBIF (JSON -> CSV) dan proses access log Apache
# Usage: scripts/cleaning.sh [FILE_ACCESS_LOG]   (atau DATE=YYYY-MM-DD scripts/cleaning.sh)
set -euo pipefail
cd "$(dirname "$0")/.."
DATE="${DATE:-$(date +%F)}"
RAW="data/raw/$DATE/data_raw.json"
CLEAN_DIR="data/clean/$DATE"
OUT="$CLEAN_DIR/data_bersih.csv"
OUT_APACHE="$CLEAN_DIR/apache_access_clean.csv"
ACCESS_LOG="${1:-logs/access.log}"
mkdir -p "$CLEAN_DIR"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

# ---------- Bagian 1: data GBIF ----------
[[ -s "$RAW" ]] || { echo "$RAW tidak ada, jalankan ingestion.sh dulu" >&2; exit 1; }
HEADER="gbifID,scientificName,kingdom,country,eventDate,year,decimalLatitude,decimalLongitude,basisOfRecord,datasetKey"

# jq: ubah nilai kosong jadi string kosong, buang koma dan tanda kutip dari teks,
#     lalu tulis CSV. Dengan begitu tidak ada koma yang menggeser kolom.
jq -r 'def s: (. // "") | tostring | gsub(","; " ") | gsub("\""; "");
  .results[]? | [
    (.gbifID | s), (.scientificName | s), (.kingdom | s), (.country | s),
    (.eventDate | s), (.year | s), (.decimalLatitude | s),
    (.decimalLongitude | s), (.basisOfRecord | s), (.datasetKey | s)
  ] | @csv' "$RAW" > "$TMP/raw.csv"

# grep: buang baris kosong -> sed: rapikan spasi -> awk: validasi & dedupe
grep -v '^[[:space:]]*$' "$TMP/raw.csv" > "$TMP/g.csv" || true
sed -E 's/  +/ /g; s/^ +| +$//g' "$TMP/g.csv" > "$TMP/s.csv"
awk -F',' -v hdr="$HEADER" '
  BEGIN { print hdr }
  {
    id=$1; name=$2; lat=$7; lon=$8
    gsub(/"/, "", id); gsub(/"/, "", name); gsub(/"/, "", lat); gsub(/"/, "", lon)
    if (id == "" || name == "") next
    if (lat == "" || lon == "") next
    if (lat+0 < -90 || lat+0 > 90 || lon+0 < -180 || lon+0 > 180) next
    if (id in seen) next
    seen[id]=1
    printf "\"%s\",%s,%s,%s,%s,%s,\"%.5f\",\"%.5f\",%s,%s\n", id, $2, $3, $4, $5, $6, lat, lon, $9, $10
    valid++
  }
  END { printf "GBIF valid=%d\n", valid > "/dev/stderr" }
' "$TMP/s.csv" > "$OUT"
echo "Data bersih: $OUT ($(($(wc -l < "$OUT") - 1)) baris)"

# ---------- Bagian 2: access log Apache ----------
if [[ -s "$ACCESS_LOG" ]]; then
    grep -E '^[0-9a-fA-F:.]+ .* "[A-Z]+ [^"]*" [0-9]{3} ' "$ACCESS_LOG" > "$TMP/a.log" || true
    sed -E 's/^([^ ]+) [^ ]+ [^ ]+ \[([^]]+)\] "([A-Z]+) ([^ "]+)[^"]*" ([0-9]{3}) ([0-9-]+).*/\1,\2,\3,\4,\5,\6/' "$TMP/a.log" \
      | awk -F',' 'BEGIN{OFS=","; print "ip,timestamp,method,path,status,bytes"} { if ($6=="-") $6=0; print }' > "$OUT_APACHE"
    echo "Access log bersih: $OUT_APACHE ($(($(wc -l < "$OUT_APACHE") - 1)) baris)"
else
    echo "[INFO] $ACCESS_LOG tidak ditemukan, lewati parsing access log"
fi
