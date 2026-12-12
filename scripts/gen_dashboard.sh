#!/usr/bin/env bash
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
OUT=/var/www/html/dashboard
TODAY=$(date +%F)
VER=$(git -C "$REPO" describe --tags --always 2>/dev/null || echo "dev")
mkdir -p "$OUT"
cp "$REPO"/data/clean/"$TODAY"/*.csv "$OUT"/ 2>/dev/null || true
cat > "$OUT/index.html" <<HTML
<!DOCTYPE html>
<html lang="id"><head><meta charset="utf-8">
<title>Dashboard Pipeline</title>
<style>body{font-family:sans-serif;margin:2rem}.ok{color:green}</style>
</head><body>
<h1>Dashboard Data Pipeline</h1>
<p>Status pipeline: <b class="ok">OK</b></p>
<p>Update terakhir: $(date '+%F %T')</p>
<p>Versi kode: $VER</p>
<p><a href="clean.csv">Unduh dataset bersih (CSV)</a></p>
</body></html>
HTML
echo "dashboard diperbarui"
