#!/usr/bin/env bash
# gen_dashboard.sh - Generate dashboard HTML bertema Biodiversity (DevOps)
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
OUT="/var/www/html/dashboard"
mkdir -p "$OUT"

VER=$(git -C "$REPO" describe --tags --always 2>/dev/null || echo "dev")
LATEST=$((ls -1 "$REPO/data/clean" 2>/dev/null || true) | sort | tail -1)

STATUS="BELUM ADA"
STATUS_TIME="-"
if [[ -s "$REPO/logs/status.txt" ]]; then
  IFS='|' read -r STATUS STATUS_TIME < "$REPO/logs/status.txt"
fi
LAST_OK=$(cat "$REPO/logs/last_success.txt" 2>/dev/null || echo "-")

if [[ "$STATUS" == "OK" ]]; then
  BADGE_CLASS="badge-ok"
  STATUS_ICON="&#9679; OPERASIONAL (OK)"
else
  BADGE_CLASS="badge-fail"
  STATUS_ICON="&#9888; GANGGUAN / DATA CADANGAN ($STATUS)"
fi

# Salin file dataset bersih & statistik ke folder web Apache
for f in data_bersih.csv apache_access_clean.csv; do
  if [[ -n "$LATEST" && -f "$REPO/data/clean/$LATEST/$f" ]]; then
    cp "$REPO/data/clean/$LATEST/$f" "$OUT/$f"
  fi
done
[[ -f "$REPO/output/statistik.txt" ]] && cp "$REPO/output/statistik.txt" "$OUT/statistik.txt"
[[ -f "$REPO/output/statistik.csv" ]] && cp "$REPO/output/statistik.csv" "$OUT/statistik.csv"

# Hitung metrik utama
ROWS_GBIF=0
UNIQUE_SP=0
if [[ -f "$OUT/data_bersih.csv" ]]; then
  ROWS_GBIF=$(( $(wc -l < "$OUT/data_bersih.csv") - 1 ))
  UNIQUE_SP=$(awk -F',' 'NR>1 {gsub(/"/,"",$2); if($2!="") print $2}' "$OUT/data_bersih.csv" | sort -u | wc -l)
fi

ROWS_LOG=0
if [[ -f "$OUT/apache_access_clean.csv" ]]; then
  ROWS_LOG=$(( $(wc -l < "$OUT/apache_access_clean.csv") - 1 ))
fi

COORD_RANGE="Indonesia (ID)"
if [[ -f "$OUT/statistik.csv" ]]; then
  LAT_MIN=$(awk -F',' '$1=="koordinat" && $2=="latitude_min"{print $3}' "$OUT/statistik.csv")
  LAT_MAX=$(awk -F',' '$1=="koordinat" && $2=="latitude_max"{print $3}' "$OUT/statistik.csv")
  if [[ -n "$LAT_MIN" && -n "$LAT_MAX" ]]; then
    COORD_RANGE="${LAT_MIN}&deg; s/d ${LAT_MAX}&deg; Lat"
  fi
fi

# Bangun bar chart HTML untuk Top 10 Spesies dari statistik.csv
TOP_BARS="<p class='muted'>Data spesies belum tersedia.</p>"
if [[ -f "$OUT/statistik.csv" ]]; then
  TOP_BARS=$(awk -F',' '
    $1=="top_spesies" {
      n++; name[n]=$2; val[n]=$3+0;
      if (val[n] > max) max = val[n];
    }
    END {
      if (n == 0) { print "<p class=\"muted\">Belum ada data spesies.</p>"; exit }
      for (i=1; i<=n; i++) {
        pct = (max > 0) ? int((val[i] / max) * 100) : 0;
        printf "<div class=\"bar-row\"><div class=\"bar-meta\"><span class=\"sp-name\">%d. <em>%s</em></span><span class=\"sp-val\">%d obs</span></div><div class=\"bar-track\"><div class=\"bar-fill\" style=\"width:%d%%\"></div></div></div>\n", i, name[i], val[i], pct;
      }
    }
  ' "$OUT/statistik.csv")
fi

# Bangun baris tabel pratinjau (8 baris pertama dari data_bersih.csv)
PREVIEW_ROWS="<tr><td colspan='6' class='muted'>Dataset bersih belum tersedia.</td></tr>"
if [[ -f "$OUT/data_bersih.csv" ]]; then
  PREVIEW_ROWS=$(awk -F',' '
    NR>1 && NR<=9 {
      for(i=1;i<=NF;i++) gsub(/"/,"",$i);
      printf "<tr><td><code>%s</code></td><td><em>%s</em></td><td>%s</td><td>%s</td><td>%s, %s</td><td><span class=\"pill\">%s</span></td></tr>\n", $1, $2, $3, $5, $7, $8, $9;
    }
  ' "$OUT/data_bersih.csv")
fi

SUMMARY="Statistik belum tersedia."
if [[ -f "$OUT/statistik.txt" ]]; then
  SUMMARY=$(sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g' "$OUT/statistik.txt")
fi

GENERATED_AT=$(date '+%F %T')

cat > "$OUT/index.html" << HTML
<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>BioWatch Indonesia &mdash; Self-Hosted Biodiversity Data Portal</title>
  <style>
    :root {
      --bg: #f1f7f4;
      --surface: #ffffff;
      --forest: #064e3b;
      --emerald: #059669;
      --mint: #d1fae5;
      --text: #1e293b;
      --muted: #64748b;
      --border: #dcece4;
      --ok-bg: #dcfce7;
      --ok-text: #166534;
      --fail-bg: #fee2e2;
      --fail-text: #991b1b;
    }
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      font-family: system-ui, -apple-system, "Segoe UI", Roboto, sans-serif;
      background: var(--bg);
      color: var(--text);
      line-height: 1.5;
    }
    .hero {
      background: linear-gradient(135deg, #022c22 0%, #064e3b 55%, #047857 100%);
      color: #fff;
      padding: 2rem 1.5rem 3.2rem;
      border-bottom: 4px solid #10b981;
    }
    .container { max-width: 1120px; margin: 0 auto; }
    .hero-top {
      display: flex; flex-wrap: wrap; justify-content: space-between;
      align-items: center; gap: 1rem;
    }
    .brand { display: flex; align-items: center; gap: 0.75rem; }
    .leaf-icon {
      width: 42px; height: 42px; border-radius: 10px;
      background: rgba(16, 185, 129, 0.22); border: 1px solid rgba(167, 243, 208, 0.4);
      display: flex; align-items: center; justify-content: center; font-size: 1.4rem;
    }
    .brand h1 { font-size: 1.45rem; font-weight: 700; letter-spacing: -0.02em; }
    .brand p { font-size: 0.88rem; color: #a7f3d0; }
    .badge-ok, .badge-fail {
      padding: 0.45rem 0.9rem; border-radius: 999px; font-weight: 700;
      font-size: 0.82rem; letter-spacing: 0.03em;
    }
    .badge-ok { background: var(--ok-bg); color: var(--ok-text); border: 1px solid #86efac; }
    .badge-fail { background: var(--fail-bg); color: var(--fail-text); border: 1px solid #fca5a5; }
    .meta-strip {
      margin-top: 1.1rem; display: flex; flex-wrap: wrap; gap: 1.2rem;
      font-size: 0.82rem; color: #d1fae5;
    }
    .meta-strip span strong { color: #fff; }
    .main { padding: 0 1.5rem 3rem; margin-top: -2rem; }
    .kpi-grid {
      display: grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
      gap: 1rem; margin-bottom: 1.5rem;
    }
    .kpi-card {
      background: var(--surface); border: 1px solid var(--border);
      border-radius: 12px; padding: 1.15rem 1.25rem;
      box-shadow: 0 4px 12px rgba(6, 78, 59, 0.05);
      border-top: 3px solid var(--emerald);
    }
    .kpi-label { font-size: 0.78rem; text-transform: uppercase; letter-spacing: 0.05em; color: var(--muted); font-weight: 600; }
    .kpi-value { font-size: 1.75rem; font-weight: 800; color: var(--forest); margin: 0.25rem 0; }
    .kpi-sub { font-size: 0.8rem; color: var(--muted); }
    .grid-2 {
      display: grid; grid-template-columns: 1.35fr 1fr; gap: 1.25rem;
      margin-bottom: 1.5rem;
    }
    @media (max-width: 860px) { .grid-2 { grid-template-columns: 1fr; } }
    .card {
      background: var(--surface); border: 1px solid var(--border);
      border-radius: 12px; padding: 1.35rem;
      box-shadow: 0 4px 12px rgba(6, 78, 59, 0.04);
      margin-bottom: 1.5rem;
    }
    .card h2 {
      font-size: 1.05rem; color: var(--forest); margin-bottom: 0.9rem;
      padding-bottom: 0.55rem; border-bottom: 1px solid var(--border);
      display: flex; justify-content: space-between; align-items: center;
    }
    .bar-row { margin-bottom: 0.7rem; }
    .bar-meta { display: flex; justify-content: space-between; font-size: 0.84rem; margin-bottom: 0.22rem; }
    .sp-name { color: var(--text); font-weight: 500; }
    .sp-val { color: var(--emerald); font-weight: 700; }
    .bar-track { background: #e6f4ed; height: 8px; border-radius: 999px; overflow: hidden; }
    .bar-fill { background: linear-gradient(90deg, #10b981, #047857); height: 100%; border-radius: 999px; }
    .dl-list { list-style: none; display: flex; flex-direction: column; gap: 0.65rem; }
    .dl-item {
      display: flex; justify-content: space-between; align-items: center;
      padding: 0.75rem 0.9rem; background: #f8fcfa; border: 1px solid var(--border);
      border-radius: 8px;
    }
    .dl-info strong { display: block; font-size: 0.9rem; color: var(--forest); }
    .dl-info span { font-size: 0.78rem; color: var(--muted); }
    .btn-dl {
      text-decoration: none; background: var(--emerald); color: #fff;
      font-size: 0.8rem; font-weight: 600; padding: 0.42rem 0.85rem;
      border-radius: 6px; transition: background 0.15s;
    }
    .btn-dl:hover { background: var(--forest); }
    .table-wrap { overflow-x: auto; }
    table { width: 100%; border-collapse: collapse; font-size: 0.84rem; }
    th {
      background: #ecfdf5; color: var(--forest); text-align: left;
      padding: 0.65rem 0.75rem; font-weight: 700; border-bottom: 2px solid #a7f3d0;
    }
    td { padding: 0.6rem 0.75rem; border-bottom: 1px solid var(--border); }
    tr:hover td { background: #f8fcfa; }
    .pill {
      background: var(--mint); color: var(--forest); padding: 0.18rem 0.5rem;
      border-radius: 4px; font-size: 0.74rem; font-weight: 600;
    }
    pre {
      background: #0f172a; color: #e2e8f0; padding: 1rem; border-radius: 8px;
      font-size: 0.82rem; overflow-x: auto; line-height: 1.45;
    }
    .muted { color: var(--muted); font-size: 0.85rem; }
    footer { text-align: center; color: var(--muted); font-size: 0.8rem; padding-bottom: 2rem; }
  </style>
</head>
<body>
  <header class="hero">
    <div class="container">
      <div class="hero-top">
        <div class="brand">
          <div class="leaf-icon">&#127807;</div>
          <div>
            <h1>BioWatch Indonesia Data Portal</h1>
            <p>End-to-End Automated Biodiversity Pipeline (GBIF Public API &amp; Apache Log)</p>
          </div>
        </div>
        <div class="$BADGE_CLASS">$STATUS_ICON</div>
      </div>
      <div class="meta-strip">
        <span>Dataset Tanggal: <strong>${LATEST:-"-"}</strong></span>
        <span>Dicek: <strong>$STATUS_TIME</strong></span>
        <span>Sukses Terakhir: <strong>$LAST_OK</strong></span>
        <span>Versi Pipeline: <strong>$VER</strong></span>
      </div>
    </div>
  </header>

  <main class="main">
    <div class="container">
      <section class="kpi-grid">
        <div class="kpi-card">
          <div class="kpi-label">Total Occurrence GBIF</div>
          <div class="kpi-value">$ROWS_GBIF</div>
          <div class="kpi-sub">Record tervalidasi &amp; bersih</div>
        </div>
        <div class="kpi-card">
          <div class="kpi-label">Spesies Teridentifikasi</div>
          <div class="kpi-value">$UNIQUE_SP</div>
          <div class="kpi-sub">Taksa unik wilayah Indonesia</div>
        </div>
        <div class="kpi-card">
          <div class="kpi-label">Traffic Web Server</div>
          <div class="kpi-value">$ROWS_LOG</div>
          <div class="kpi-sub">Entri Apache access log bersih</div>
        </div>
        <div class="kpi-card">
          <div class="kpi-label">Cakupan Geografis</div>
          <div class="kpi-value" style="font-size:1.25rem;padding-top:0.35rem;">$COORD_RANGE</div>
          <div class="kpi-sub">Sumber: api.gbif.org/v1</div>
        </div>
      </section>

      <div class="grid-2">
        <section class="card" style="margin-bottom:0;">
          <h2><span>Top 10 Spesies Paling Sering Tercatat</span><span class="muted">GBIF Indonesia</span></h2>
          $TOP_BARS
        </section>

        <section class="card" style="margin-bottom:0;">
          <h2><span>Unduh Dataset &amp; Laporan</span><span class="muted">Format Bersih</span></h2>
          <ul class="dl-list">
            <li class="dl-item">
              <div class="dl-info">
                <strong>data_bersih.csv</strong>
                <span>Dataset biodiversitas GBIF terstruktur ($ROWS_GBIF baris)</span>
              </div>
              <a class="btn-dl" href="data_bersih.csv" download>Unduh CSV</a>
            </li>
            <li class="dl-item">
              <div class="dl-info">
                <strong>apache_access_clean.csv</strong>
                <span>Log akses Apache web server lokal ($ROWS_LOG baris)</span>
              </div>
              <a class="btn-dl" href="apache_access_clean.csv" download>Unduh CSV</a>
            </li>
            <li class="dl-item">
              <div class="dl-info">
                <strong>statistik.csv</strong>
                <span>Agregasi statistik spesies, tahun &amp; koordinat</span>
              </div>
              <a class="btn-dl" href="statistik.csv" download>Unduh CSV</a>
            </li>
            <li class="dl-item">
              <div class="dl-info">
                <strong>statistik.txt</strong>
                <span>Ringkasan laporan teks siap baca</span>
              </div>
              <a class="btn-dl" href="statistik.txt" download>Unduh TXT</a>
            </li>
          </ul>
        </section>
      </div>

      <section class="card" style="margin-top:1.5rem;">
        <h2><span>Pratinjau Data Biodiversitas Terbaru</span><span class="muted">8 sampel teratas</span></h2>
        <div class="table-wrap">
          <table>
            <thead>
              <tr>
                <th>GBIF ID</th>
                <th>Nama Ilmiah (Scientific Name)</th>
                <th>Kingdom</th>
                <th>Tanggal Observasi</th>
                <th>Koordinat (Lat, Lon)</th>
                <th>Basis Observasi</th>
              </tr>
            </thead>
            <tbody>
              $PREVIEW_ROWS
            </tbody>
          </table>
        </div>
      </section>

      <section class="card">
        <h2><span>Ringkasan Statistik Lengkap</span><span class="muted">output/statistik.txt</span></h2>
        <pre>$SUMMARY</pre>
      </section>
    </div>
  </main>

  <footer>
    Auto-generated by DevOps Pipeline &bull; Diperbarui pada $GENERATED_AT &bull; Apache Self-Hosted Portal
  </footer>
</body>
</html>
HTML

echo "dashboard diperbarui"
