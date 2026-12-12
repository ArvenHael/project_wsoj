#!/usr/bin/env bash
# gen_dashboard.sh - buat dashboard HTML statis dari hasil pipeline (DevOps)
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
OUT=/var/www/html/dashboard
mkdir -p "$OUT"
VER=$(git -C "$REPO" describe --tags --always 2>/dev/null || echo dev)
LATEST=$( (ls -1 "$REPO/data/clean" 2>/dev/null || true) | sort | tail -1 )
STATUS="BELUM ADA"; STATUS_TIME="-"
if [[ -s "$REPO/logs/status.txt" ]]; then
  IFS='|' read -r STATUS STATUS_TIME < "$REPO/logs/status.txt"
fi
LAST_OK=$(cat "$REPO/logs/last_success.txt" 2>/dev/null || echo "-")
CLS="gagal"; [[ "$STATUS" == "OK" ]] && CLS="ok"

ROWS=0
for f in data_bersih.csv apache_access_clean.csv; do
  if [[ -n "$LATEST" && -f "$REPO/data/clean/$LATEST/$f" ]]; then
    cp "$REPO/data/clean/$LATEST/$f" "$OUT/$f"
  fi
done
if [[ -f "$OUT/data_bersih.csv" ]]; then ROWS=$(( $(wc -l < "$OUT/data_bersih.csv") - 1 )); fi
SUMMARY="Statistik belum tersedia."
if [[ -f "$REPO/output/statistik.txt" ]]; then
  cp "$REPO/output/statistik.txt" "$OUT/statistik.txt"
  SUMMARY=$(sed 's/&/\&amp;/g; s/</\&lt;/g' "$REPO/output/statistik.txt")
fi

cat > "$OUT/index.html" <<HTML
<!DOCTYPE html>
<html lang="id"><head><meta charset="utf-8">
<title>Dashboard Pipeline</title>
<style>body{font-family:sans-serif;margin:2rem;max-width:760px}.ok{color:green}.gagal{color:#c00}pre{background:#f4f4f4;padding:1rem;overflow:auto}</style>
</head><body>
<h1>Dashboard Data Pipeline</h1>
<p>Status pipeline: <b class="$CLS">$STATUS</b> (dicek $STATUS_TIME)</p>
<p>Terakhir sukses: $LAST_OK</p>
<p>Dashboard dibuat: $(date '+%F %T')</p>
<p>Data terbaru: $LATEST ($ROWS baris data GBIF bersih)</p>
<p>Versi kode: $VER</p>
<h2>Unduh dataset</h2>
<ul>
<li><a href="data_bersih.csv">data_bersih.csv</a> (GBIF)</li>
<li><a href="apache_access_clean.csv">apache_access_clean.csv</a> (access log)</li>
<li><a href="statistik.txt">statistik.txt</a></li>
</ul>
<h2>Ringkasan statistik</h2>
<pre>$SUMMARY</pre>
</body></html>
HTML
echo "dashboard diperbarui"
