# Dokumentasi SysAdmin (Tahap 3 dan 4)

## Ringkasan
| Kebutuhan | Hasil |
|---|---|
| Cron + log eksekusi dan resource | config/crontab.txt, scripts/log_resource.sh |
| Access log Apache untuk pipeline | scripts/fetch_access_log.sh |
| Hak akses ketat | script mode 750, data/ dan logs/ hanya pipeuser |
| Backup rsync via SSH key | scripts/backup.sh |
| Apache menyajikan dashboard | config/dashboard.conf |
| Penerapan satu perintah | config/setup_sysadmin.sh |

## Penerapan di VM
Sebagai user dengan sudo, dari folder /opt/pipeline:

    sudo config/setup_sysadmin.sh            # user, SSH key backup, Apache, cron
    sudo config/setup_sysadmin.sh --harden   # PALING AKHIR: kencangkan hak akses

Setelah --harden, user selain pipeuser tidak bisa membaca /opt/pipeline.
Untuk git pull atau merge, masuk dengan: sudo -u pipeuser -i

## Backup (scripts/backup.sh)
- rsync data/clean/ ke backupuser@localhost:/home/backupuser/backup/
- Autentikasi: SSH key ed25519 (~/.ssh/id_backup milik pipeuser), tanpa password
- Tujuan bisa diganti: BACKUP_DEST="backupuser@IP-VM:/home/backupuser/backup/" scripts/backup.sh
- Tanpa --delete, jadi data lama yang diarsipkan Data Engineer tetap ada di backup
- Hasil dicatat di logs/pipeline.log

## Resource (scripts/log_resource.sh)
Mencatat top dan 5 proses terbesar (ps) ke logs/resource.log.

## Access log (scripts/fetch_access_log.sh)
Menyalin /var/log/apache2/access.log ke logs/access.log, dibaca cleaning.sh.
pipeuser harus anggota grup adm (diatur setup_sysadmin.sh).
Harus dijalankan SEBELUM cleaning.sh.

## Cron (config/crontab.txt, dipasang untuk pipeuser)
- Tiap 5 menit: log_resource.sh
- Tiap jam: fetch_access_log.sh lalu run_pipeline.sh ID 3
- Memakai batas 3 halaman. Jangan pakai 0 (semua halaman GBIF, jutaan record).
- Log eksekusi: logs/cron.log

## Hak akses
- Script mode 750, pemilik pipeuser
- data/ dan logs/ mode 750, hanya pipeuser yang menulis
- Dashboard /var/www/html/dashboard: pipeuser:www-data, mode 775
- Bukti: ls -l scripts, dan ls /opt/pipeline/data dari user lain menghasilkan Permission denied

## Apache (config/dashboard.conf)
Alias /dashboard ke /var/www/html/dashboard, diaktifkan dengan a2enconf.
URL: http://IP-VM/dashboard/

## Verifikasi
    sudo -u pipeuser crontab -l
    tail -5 /opt/pipeline/logs/resource.log
    sudo ls -R /home/backupuser/backup
    sudo apache2ctl configtest
