# Mini Project
## Pipeline Data GBIF
Alur: network_check.sh -> ingestion.sh -> cleaning.sh -> analytics.sh
Jalankan: ./scripts/run_pipeline.sh ID 3   (default 3 halaman; 0 = semua halaman)

Output:
- data/raw/YYYY-MM-DD/data_raw.json
- data/clean/YYYY-MM-DD/data_bersih.csv dan apache_access_clean.csv
- output/statistik.csv dan output/statistik.txt
- output/YYYY-MM-DD/statistik.txt

Jika API GBIF gagal, error dicatat di logs/ingest.log dan data lama tidak dihapus.
