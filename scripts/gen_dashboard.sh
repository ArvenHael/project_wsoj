#!/usr/bin/env bash
# BioWatch Indonesia — redesigned biodiversity dashboard generator
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
OUT="/var/www/html/dashboard"
mkdir -p "$OUT"

VER=$(git -C "$REPO" describe --tags --always 2>/dev/null || echo "dev")
LATEST=$(ls -1 "$REPO/data/clean" 2>/dev/null | sort | tail -1 || true)

STATUS="BELUM ADA"
STATUS_TIME="-"
if [[ -s "$REPO/logs/status.txt" ]]; then
  IFS='|' read -r STATUS STATUS_TIME < "$REPO/logs/status.txt"
fi
LAST_OK=$(cat "$REPO/logs/last_success.txt" 2>/dev/null || echo "-")

if [[ "$STATUS" == "OK" ]]; then
  BADGE_CLASS="status-ok"
  STATUS_LABEL="SYSTEM OPERATIONAL"
else
  BADGE_CLASS="status-warn"
  STATUS_LABEL="ATTENTION REQUIRED · $STATUS"
fi

# Publish the latest clean datasets and summaries to Apache's document root.
for f in data_bersih.csv apache_access_clean.csv; do
  if [[ -n "$LATEST" && -f "$REPO/data/clean/$LATEST/$f" ]]; then
    cp "$REPO/data/clean/$LATEST/$f" "$OUT/$f"
  fi
done
[[ -f "$REPO/output/statistik.txt" ]] && cp "$REPO/output/statistik.txt" "$OUT/statistik.txt"
[[ -f "$REPO/output/statistik.csv" ]] && cp "$REPO/output/statistik.csv" "$OUT/statistik.csv"

# Main metrics
ROWS_GBIF=0
UNIQUE_SP=0
if [[ -f "$OUT/data_bersih.csv" ]]; then
  ROWS_GBIF=$(( $(wc -l < "$OUT/data_bersih.csv") - 1 ))
  (( ROWS_GBIF < 0 )) && ROWS_GBIF=0
  UNIQUE_SP=$(awk -F',' 'NR>1 {gsub(/"/,"",$2); if($2!="") print $2}' "$OUT/data_bersih.csv" | sort -u | wc -l)
fi

ROWS_LOG=0
if [[ -f "$OUT/apache_access_clean.csv" ]]; then
  ROWS_LOG=$(( $(wc -l < "$OUT/apache_access_clean.csv") - 1 ))
  (( ROWS_LOG < 0 )) && ROWS_LOG=0
fi

COORD_RANGE="Indonesia"
if [[ -f "$OUT/statistik.csv" ]]; then
  LAT_MIN=$(awk -F',' '$1=="koordinat" && $2=="latitude_min"{print $3}' "$OUT/statistik.csv")
  LAT_MAX=$(awk -F',' '$1=="koordinat" && $2=="latitude_max"{print $3}' "$OUT/statistik.csv")
  if [[ -n "$LAT_MIN" && -n "$LAT_MAX" ]]; then
    COORD_RANGE="${LAT_MIN}° — ${LAT_MAX}°"
  fi
fi

# Species ranking chart. Values come directly from statistik.csv.
TOP_BARS="<div class='empty-state'>Data spesies belum tersedia.</div>"
if [[ -f "$OUT/statistik.csv" ]]; then
  TOP_BARS=$(awk -F',' '
    $1=="top_spesies" {
      n++; name[n]=$2; val[n]=$3+0;
      if (val[n] > max) max = val[n];
    }
    END {
      if (n == 0) { print "<div class=\"empty-state\">Belum ada data spesies.</div>"; exit }
      for (i=1; i<=n; i++) {
        pct = (max > 0) ? int((val[i] / max) * 100) : 0;
        printf "<div class=\"species-row\"><div class=\"species-line\"><span class=\"species-name\"><i>%s</i></span><strong>%d <small>obs</small></strong></div><div class=\"track\"><span style=\"width:%d%%\"></span></div></div>\n", name[i], val[i], pct;
      }
    }
  ' "$OUT/statistik.csv")
fi

# Preview rows from the cleaned occurrence dataset.
PREVIEW_ROWS="<tr><td colspan='6' class='empty-cell'>Dataset bersih belum tersedia.</td></tr>"
if [[ -f "$OUT/data_bersih.csv" ]]; then
  PREVIEW_ROWS=$(awk -F',' '
    NR>1 && NR<=9 {
      for(i=1;i<=NF;i++) gsub(/"/,"",$i);
      printf "<tr><td><span class=\"id-tag\">%s</span></td><td><i class=\"scientific\">%s</i></td><td>%s</td><td>%s</td><td>%s, %s</td><td><span class=\"basis-tag\">%s</span></td></tr>\n", $1, $2, $3, $5, $7, $8, $9;
    }
  ' "$OUT/data_bersih.csv")
fi

SUMMARY="Statistik belum tersedia."
if [[ -f "$OUT/statistik.txt" ]]; then
  SUMMARY=$(sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g' "$OUT/statistik.txt")
fi

GENERATED_AT=$(date '+%d %b %Y · %H:%M:%S')

cat > "$OUT/index.html" << HTML
<!DOCTYPE html>
<html lang="id">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="theme-color" content="#102b22">
<title>BioWatch Indonesia — Biodiversity Intelligence</title>
<style>
:root{
  --forest:#102b22;--forest-2:#183d30;--leaf:#2f7958;--mint:#b9d8bd;
  --lime:#d7e7a5;--paper:#f5f4ed;--card:#fffefa;--ink:#20352c;
  --muted:#78867c;--line:#e6e8de;--orange:#d99a58;--shadow:0 12px 34px rgba(20,48,35,.07);
}
*{box-sizing:border-box;margin:0;padding:0}
body{font-family:Inter,ui-sans-serif,system-ui,-apple-system,"Segoe UI",sans-serif;background:var(--paper);color:var(--ink);line-height:1.55}
a{color:inherit}
.shell{max-width:1440px;margin:auto;padding:0 34px}
.topbar{height:76px;display:flex;align-items:center;justify-content:space-between;gap:20px}
.brand{display:flex;align-items:center;gap:12px;text-decoration:none}
.brand-mark{width:42px;height:42px;border-radius:14px;background:var(--forest);display:grid;place-items:center;color:var(--lime);font-size:22px}
.brand-name{font-size:17px;font-weight:800;letter-spacing:-.5px;color:var(--forest)}
.brand-name span{display:block;font-size:10px;letter-spacing:2.1px;color:var(--muted);font-weight:700}
.nav-note{font-size:12px;color:var(--muted);letter-spacing:.08em;text-transform:uppercase}
.hero{position:relative;overflow:hidden;background:var(--forest);border-radius:26px;color:white;padding:42px 46px 38px;min-height:285px;display:grid;grid-template-columns:1.15fr .85fr;align-items:center;gap:24px}
.hero:after{content:"";position:absolute;width:460px;height:460px;border:1px solid rgba(215,231,165,.13);border-radius:50%;right:4%;top:-270px;box-shadow:0 0 0 42px rgba(215,231,165,.035),0 0 0 86px rgba(215,231,165,.025)}
.eyebrow{display:inline-flex;align-items:center;gap:9px;color:var(--lime);font-size:11px;font-weight:800;letter-spacing:2px;text-transform:uppercase;margin-bottom:17px}
.eyebrow:before{content:"";width:22px;height:1px;background:var(--lime)}
.hero h1{font-size:clamp(34px,4.2vw,58px);line-height:1.04;letter-spacing:-2.6px;max-width:650px}
.hero h1 em{font-family:Georgia,serif;font-weight:400;color:var(--lime)}
.hero-copy{max-width:560px;color:#c4d4c8;font-size:14px;margin-top:17px}
.hero-foot{display:flex;align-items:center;gap:12px;margin-top:27px;flex-wrap:wrap}
.status{display:inline-flex;align-items:center;gap:8px;padding:8px 12px;border-radius:99px;font-size:10px;font-weight:800;letter-spacing:.8px}
.status:before{content:"";width:7px;height:7px;border-radius:50%;background:currentColor}
.status-ok{background:rgba(185,216,189,.14);color:#c5e7c7;border:1px solid rgba(185,216,189,.22)}
.status-warn{background:rgba(217,154,88,.16);color:#ffd3a4;border:1px solid rgba(217,154,88,.35)}
.hero-meta{font-size:11px;color:#a7bdb0}
.archipelago{position:relative;z-index:1;min-height:190px;display:flex;align-items:center;justify-content:center}
.archipelago svg{width:min(100%,440px);height:auto;overflow:visible}
main{padding:26px 0 54px}
.section-head{display:flex;align-items:end;justify-content:space-between;gap:18px;margin:30px 0 15px}
.section-kicker{font-size:10px;font-weight:800;letter-spacing:1.8px;text-transform:uppercase;color:var(--leaf)}
.section-title{font-size:21px;letter-spacing:-.6px;color:var(--forest);margin-top:3px}
.section-desc{font-size:12px;color:var(--muted);margin-top:3px}
.updated{font-size:11px;color:var(--muted);text-align:right}
.kpis{display:grid;grid-template-columns:repeat(4,1fr);gap:14px}
.kpi{background:var(--card);border:1px solid var(--line);border-radius:17px;padding:19px 20px;box-shadow:var(--shadow);position:relative;overflow:hidden}
.kpi:after{content:"";position:absolute;width:75px;height:75px;border-radius:50%;right:-27px;top:-30px;background:#e9f0df}
.kpi-top{display:flex;justify-content:space-between;align-items:center;gap:10px;position:relative;z-index:1}
.kpi-label{font-size:10px;font-weight:800;letter-spacing:1.1px;text-transform:uppercase;color:var(--muted)}
.kpi-icon{width:30px;height:30px;border-radius:10px;background:#edf3e8;display:grid;place-items:center;color:var(--leaf);font-size:15px}
.kpi-value{font-size:32px;line-height:1.2;font-weight:800;letter-spacing:-1.3px;color:var(--forest);margin:13px 0 4px}
.kpi-sub{font-size:11px;color:var(--muted)}
.content-grid{display:grid;grid-template-columns:1.15fr .85fr;gap:16px;margin-top:17px}
.panel{background:var(--card);border:1px solid var(--line);border-radius:18px;padding:22px;box-shadow:var(--shadow);min-width:0}
.panel-head{display:flex;align-items:flex-start;justify-content:space-between;gap:12px;margin-bottom:20px}
.panel-title{font-size:15px;font-weight:800;color:var(--forest)}
.panel-sub{font-size:11px;color:var(--muted);margin-top:3px}
.mini-label{font-size:9px;letter-spacing:1px;text-transform:uppercase;color:var(--leaf);font-weight:800;background:#edf3e8;border-radius:99px;padding:6px 9px;white-space:nowrap}
.species-row{margin:0 0 16px}
.species-line{display:flex;align-items:center;justify-content:space-between;gap:12px;margin-bottom:7px;font-size:12px}
.species-name{font-weight:600;color:#354a3e;overflow-wrap:anywhere}
.species-line strong{font-size:11px;color:var(--leaf);white-space:nowrap}
.species-line small{font-size:9px;color:var(--muted);font-weight:600}
.track{height:7px;background:#edf0e8;border-radius:99px;overflow:hidden}
.track span{height:100%;display:block;border-radius:99px;background:linear-gradient(90deg,#a8c99e,#397b58)}
.empty-state{padding:24px;text-align:center;border:1px dashed var(--line);border-radius:12px;color:var(--muted);font-size:12px}
.download-list{display:grid;gap:9px}
.download-item{display:flex;align-items:center;justify-content:space-between;gap:12px;padding:12px 13px;border:1px solid var(--line);border-radius:12px;background:#fff}
.file-info{display:flex;align-items:center;gap:11px;min-width:0}
.file-icon{width:34px;height:34px;flex:0 0 34px;border-radius:10px;background:#edf3e8;display:grid;place-items:center;color:var(--leaf);font-size:11px;font-weight:900}
.file-name{font-size:11px;font-weight:800;color:var(--forest);overflow-wrap:anywhere}
.file-detail{font-size:10px;color:var(--muted)}
.download-btn{font-size:10px;font-weight:800;color:var(--leaf);text-decoration:none;border:1px solid #cbdcc8;padding:7px 10px;border-radius:8px;white-space:nowrap;transition:.2s}
.download-btn:hover{background:var(--forest);border-color:var(--forest);color:white}
.table-panel{margin-top:17px;padding:22px 22px 10px}
.table-tools{display:flex;align-items:center;gap:10px}
.search{width:220px;max-width:45vw;border:1px solid var(--line);background:#fff;border-radius:9px;padding:9px 11px;font:inherit;font-size:11px;outline:none}
.search:focus{border-color:#83a88b;box-shadow:0 0 0 3px #e7f0e5}
.table-wrap{overflow-x:auto}
table{border-collapse:collapse;width:100%;min-width:730px;font-size:11px}
th{text-align:left;color:#839087;font-size:9px;letter-spacing:1px;text-transform:uppercase;font-weight:800;padding:12px 11px;border-bottom:1px solid var(--line)}
td{padding:13px 11px;border-bottom:1px solid #eff0e9;color:#536359}
tbody tr:hover{background:#f8f9f3}
.id-tag{font-family:ui-monospace,monospace;font-size:10px;color:#718077;background:#f0f2eb;padding:5px 7px;border-radius:6px}
.scientific{font-family:Georgia,serif;color:var(--forest);font-size:12px}
.basis-tag{background:#edf3e8;color:var(--leaf);font-size:9px;font-weight:800;padding:5px 8px;border-radius:99px}
.empty-cell{text-align:center;padding:25px;color:var(--muted)}
.lower-grid{display:grid;grid-template-columns:1fr 1fr;gap:16px;margin-top:17px}
.pipeline-list{display:grid;gap:11px}
.pipeline-step{display:flex;align-items:center;gap:11px;font-size:11px;color:#536359}
.step-dot{width:27px;height:27px;border-radius:9px;background:#edf3e8;color:var(--leaf);display:grid;place-items:center;font-size:11px;font-weight:900;flex:0 0 27px}
.pipeline-step strong{display:block;color:var(--forest);font-size:11px}
.pipeline-step span{display:block;color:var(--muted);font-size:10px}
pre{white-space:pre-wrap;overflow-wrap:anywhere;background:#172d24;color:#d9e7d8;padding:16px;border-radius:12px;font:11px/1.7 ui-monospace,SFMono-Regular,Consolas,monospace;max-height:260px;overflow:auto}
footer{padding:22px 0 32px;text-align:center;color:#8a968c;font-size:10px}
footer strong{color:var(--leaf)}
@media(max-width:900px){.shell{padding:0 20px}.hero{grid-template-columns:1fr;padding:34px 30px}.archipelago{min-height:130px}.archipelago svg{max-width:360px}.kpis{grid-template-columns:repeat(2,1fr)}.content-grid{grid-template-columns:1fr}}
@media(max-width:600px){.shell{padding:0 14px}.topbar{height:65px}.nav-note{display:none}.hero{padding:29px 22px;border-radius:20px}.hero h1{font-size:38px}.archipelago{min-height:100px}.kpis{gap:9px}.kpi{padding:14px}.kpi-value{font-size:26px}.kpi-label{font-size:9px}.section-head{align-items:flex-start;flex-direction:column}.updated{text-align:left}.panel{padding:17px}.table-panel{padding:17px 14px 8px}.table-tools{width:100%}.search{width:100%;max-width:none}.lower-grid{grid-template-columns:1fr}}
</style>
</head>
<body>
<div class="shell">
  <nav class="topbar">
    <a class="brand" href="#">
      <div class="brand-mark">✳</div>
      <div class="brand-name">BioWatch<span>INDONESIA · BIODIVERSITY DATA</span></div>
    </a>
    <div class="nav-note">Explore · Observe · Protect</div>
  </nav>

  <header class="hero">
    <div>
      <div class="eyebrow">Biodiversity intelligence platform</div>
      <h1>Discover the living<br><em>Indonesia.</em></h1>
      <p class="hero-copy">Memantau kekayaan hayati Nusantara melalui data kemunculan spesies. Satu ruang untuk melihat temuan, membaca pola, dan mengikuti kesehatan alur data biodiversitas.</p>
      <div class="hero-foot">
        <span class="status $BADGE_CLASS">$STATUS_LABEL</span>
        <span class="hero-meta">Pipeline version · $VER</span>
      </div>
    </div>
    <div class="archipelago" aria-label="Ilustrasi abstrak kepulauan Indonesia">
      <svg viewBox="0 0 440 220" role="img" aria-hidden="true">
        <defs><linearGradient id="island" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#d7e7a5"/><stop offset="1" stop-color="#77a77b"/></linearGradient></defs>
        <g fill="url(#island)" opacity=".95">
          <path d="M24 83l20-9 17 5 10-8 22 8 12 14-13 8-17-2-11 9-18-5-9-10-14 1z"/>
          <path d="M110 122l18-8 13 6 9 15-9 11-17-2-13-10z"/>
          <path d="M162 92l15-8 20 4 12 10-8 9-19-1-14 6-12-8z"/>
          <path d="M190 132l21-8 20 5 8 12-12 10-25-1-15-9z"/>
          <path d="M253 86l14-11 17 5 8 12-10 11-18-3z"/>
          <path d="M292 115l21-12 27 5 15 15-8 13-28-2-18 8-16-13z"/>
          <path d="M359 154l12-6 17 7 8 12-14 8-18-7z"/>
          <path d="M74 157l9-4 7 8-5 8-10-3z"/>
          <path d="M228 65l6-5 8 5-5 8z"/>
        </g>
        <g fill="none" stroke="#b9d8bd" stroke-width="1" opacity=".4">
          <path d="M15 190Q115 145 210 178T425 150"/>
          <path d="M35 45Q145 10 240 48T420 35"/>
        </g>
        <g fill="#d7e7a5">
          <circle cx="55" cy="57" r="3"/><circle cx="145" cy="44" r="2"/><circle cx="274" cy="42" r="3"/><circle cx="380" cy="82" r="2"/>
        </g>
        <g font-family="sans-serif" font-size="9" fill="#c4d4c8" letter-spacing="1.5">
          <text x="24" y="207">INDONESIAN ARCHIPELAGO</text><text x="336" y="207">17K+ ISLANDS</text>
        </g>
      </svg>
    </div>
  </header>

  <main>
    <div class="section-head">
      <div><div class="section-kicker">At a glance</div><h2 class="section-title">Biodiversity overview</h2><p class="section-desc">Ringkasan data hasil pemrosesan pipeline terbaru.</p></div>
      <div class="updated">DATASET · ${LATEST:-"-"}<br>UPDATED · $GENERATED_AT</div>
    </div>

    <section class="kpis">
      <article class="kpi"><div class="kpi-top"><span class="kpi-label">Occurrence records</span><span class="kpi-icon">⌁</span></div><div class="kpi-value">$ROWS_GBIF</div><div class="kpi-sub">Record GBIF yang telah dibersihkan</div></article>
      <article class="kpi"><div class="kpi-top"><span class="kpi-label">Identified species</span><span class="kpi-icon">✳</span></div><div class="kpi-value">$UNIQUE_SP</div><div class="kpi-sub">Nama spesies unik dalam dataset</div></article>
      <article class="kpi"><div class="kpi-top"><span class="kpi-label">Web activity</span><span class="kpi-icon">↗</span></div><div class="kpi-value">$ROWS_LOG</div><div class="kpi-sub">Entri Apache access log bersih</div></article>
      <article class="kpi"><div class="kpi-top"><span class="kpi-label">Latitude coverage</span><span class="kpi-icon">◎</span></div><div class="kpi-value" style="font-size:23px">$COORD_RANGE</div><div class="kpi-sub">Rentang koordinat dari statistik dataset</div></article>
    </section>

    <div class="content-grid">
      <section class="panel">
        <div class="panel-head"><div><h3 class="panel-title">Species in the spotlight</h3><p class="panel-sub">Spesies dengan jumlah catatan kemunculan tertinggi.</p></div><span class="mini-label">TOP SPECIES</span></div>
        $TOP_BARS
      </section>
      <section class="panel">
        <div class="panel-head"><div><h3 class="panel-title">Data library</h3><p class="panel-sub">Dataset dan laporan yang dihasilkan pipeline.</p></div><span class="mini-label">DOWNLOADS</span></div>
        <div class="download-list">
          <div class="download-item"><div class="file-info"><div class="file-icon">CSV</div><div><div class="file-name">data_bersih.csv</div><div class="file-detail">$ROWS_GBIF occurrence records</div></div></div><a class="download-btn" href="data_bersih.csv" download>Download ↗</a></div>
          <div class="download-item"><div class="file-info"><div class="file-icon">CSV</div><div><div class="file-name">apache_access_clean.csv</div><div class="file-detail">$ROWS_LOG server log records</div></div></div><a class="download-btn" href="apache_access_clean.csv" download>Download ↗</a></div>
          <div class="download-item"><div class="file-info"><div class="file-icon">CSV</div><div><div class="file-name">statistik.csv</div><div class="file-detail">Agregasi spesies, tahun, koordinat</div></div></div><a class="download-btn" href="statistik.csv" download>Download ↗</a></div>
          <div class="download-item"><div class="file-info"><div class="file-icon">TXT</div><div><div class="file-name">statistik.txt</div><div class="file-detail">Ringkasan statistik pipeline</div></div></div><a class="download-btn" href="statistik.txt" download>Download ↗</a></div>
        </div>
      </section>
    </div>

    <section class="panel table-panel">
      <div class="panel-head"><div><h3 class="panel-title">Latest observations</h3><p class="panel-sub">Pratinjau delapan catatan pertama dari dataset bersih.</p></div><div class="table-tools"><input id="tableSearch" class="search" type="search" placeholder="Cari spesies, kingdom, ID..." aria-label="Cari data observasi"></div></div>
      <div class="table-wrap"><table id="observationTable">
        <thead><tr><th>GBIF ID</th><th>Scientific name</th><th>Kingdom</th><th>Observed</th><th>Coordinates</th><th>Basis</th></tr></thead>
        <tbody>$PREVIEW_ROWS</tbody>
      </table></div>
    </section>

    <div class="lower-grid">
      <section class="panel">
        <div class="panel-head"><div><h3 class="panel-title">Pipeline monitor</h3><p class="panel-sub">Informasi status pemrosesan dan publikasi data.</p></div><span class="mini-label">SYSTEM</span></div>
        <div class="pipeline-list">
          <div class="pipeline-step"><div class="step-dot">01</div><div><strong>GBIF occurrence data</strong><span>Data kemunculan spesies sebagai sumber biodiversitas.</span></div></div>
          <div class="pipeline-step"><div class="step-dot">02</div><div><strong>Data cleaning & statistics</strong><span>Dataset bersih dan ringkasan statistik disiapkan.</span></div></div>
          <div class="pipeline-step"><div class="step-dot">03</div><div><strong>Apache dashboard publishing</strong><span>Data dan dashboard disajikan melalui web server.</span></div></div>
        </div>
      </section>
      <section class="panel">
        <div class="panel-head"><div><h3 class="panel-title">Run summary</h3><p class="panel-sub">Ringkasan statistik yang dihasilkan pipeline.</p></div><span class="mini-label">REPORT</span></div>
        <pre>$SUMMARY</pre>
      </section>
    </div>
  </main>
  <footer><strong>BioWatch Indonesia</strong> · Explore biodiversity through data · Auto-generated dashboard · $GENERATED_AT<br>Last successful run: $LAST_OK &nbsp;|&nbsp; Status checked: $STATUS_TIME</footer>
</div>
<script>
const searchInput = document.getElementById('tableSearch');
searchInput.addEventListener('input', function () {
  const query = this.value.toLowerCase().trim();
  document.querySelectorAll('#observationTable tbody tr').forEach(row => {
    row.hidden = !row.textContent.toLowerCase().includes(query);
  });
});
</script>
</body>
</html>
HTML

echo "BioWatch dashboard berhasil diperbarui: $OUT/index.html"

