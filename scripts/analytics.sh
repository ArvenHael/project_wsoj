#!/usr/bin/env bash
# analytics.sh - statistik dari data bersih -> output/statistik.csv, output/statistik.txt,
# dan salinan bertanggal output/YYYY-MM-DD/statistik.txt
set -euo pipefail
cd "$(dirname "$0")/.."
DATE="${DATE:-$(date +%F)}"
IN="data/clean/$DATE/data_bersih.csv"
CSV="output/statistik.csv"
TXT="output/statistik.txt"
[[ -s "$IN" ]] || { echo "$IN tidak ada, jalankan cleaning.sh dulu" >&2; exit 1; }
mkdir -p output

{
  echo "kategori,label,nilai"
  echo "total,data_bersih,$(($(wc -l < "$IN") - 1))"
  awk -F',' 'NR>1{gsub(/"/,"",$2); print $2}' "$IN" | sort | uniq -c | sort -rn | awk 'NR<=10' \
    | awk '{c=$1; $1=""; sub(/^ /,""); print "top_spesies," $0 "," c}'
  awk -F',' 'NR>1{gsub(/"/,"",$6); if ($6!="") print $6}' "$IN" | sort | uniq -c \
    | awk '{print "per_tahun," $2 "," $1}' | sort -t, -k2,2n
  awk -F',' 'NR>1{gsub(/"/,"",$9); print $9}' "$IN" | sort | uniq -c | sort -rn \
    | awk '{print "basis_of_record," $2 "," $1}'
  awk -F',' 'NR>1 {
      lat=$7; lon=$8; gsub(/"/,"",lat); gsub(/"/,"",lon); lat+=0; lon+=0
      if (n==0) { minla=maxla=lat; minlo=maxlo=lon }
      if (lat<minla) minla=lat; if (lat>maxla) maxla=lat
      if (lon<minlo) minlo=lon; if (lon>maxlo) maxlo=lon
      sla+=lat; slo+=lon; n++
    } END {
      if (n>0) {
        printf "koordinat,latitude_min,%.4f\nkoordinat,latitude_max,%.4f\nkoordinat,latitude_rata,%.4f\n", minla, maxla, sla/n
        printf "koordinat,longitude_min,%.4f\nkoordinat,longitude_max,%.4f\nkoordinat,longitude_rata,%.4f\n", minlo, maxlo, slo/n
      }
    }' "$IN"
} > "$CSV"

awk -F',' '
  NR==1 {next}
  $1=="total" { print "Total data bersih: " $3; print ""; next }
  $1!=prev {
    if (prev!="") print ""
    if ($1=="top_spesies")          print "Top 10 spesies:"
    else if ($1=="per_tahun")       print "Jumlah occurrence per tahun:"
    else if ($1=="basis_of_record") print "Jumlah per basisOfRecord:"
    else if ($1=="koordinat")       print "Ringkasan koordinat:"
    prev=$1
  }
  { print "  " $2 ": " $3 }
' "$CSV" > "$TXT"

mkdir -p "output/$DATE"
cp "$TXT" "output/$DATE/statistik.txt"
echo "Statistik ditulis: $CSV, $TXT, dan output/$DATE/statistik.txt"
