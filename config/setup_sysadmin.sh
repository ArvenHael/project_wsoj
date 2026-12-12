#!/usr/bin/env bash
# setup_sysadmin.sh - menerapkan konfigurasi SysAdmin di sebuah VM (SysAdmin)
# Pakai: sudo config/setup_sysadmin.sh            -> user, SSH key backup, Apache, cron
#        sudo config/setup_sysadmin.sh --harden   -> ditambah pengetatan hak akses (jalankan PALING AKHIR)
# Aman dijalankan berulang kali.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "Jalankan dengan sudo" >&2; exit 1; }

REPO="$(cd "$(dirname "$0")/.." && pwd)"
PIPE_USER="pipeuser"
BACKUP_USER="backupuser"
WEB_DIR="/var/www/html/dashboard"
HARDEN=0
[[ "${1:-}" == "--harden" ]] && HARDEN=1
[[ "$REPO" == "/opt/pipeline" ]] || echo "PERINGATAN: repo di $REPO, padahal crontab memakai /opt/pipeline"

echo "[1/6] Paket"
apt-get update -qq
apt-get install -y -qq rsync cron openssh-server apache2 netcat-openbsd iputils-ping gawk jq curl >/dev/null
systemctl enable --now ssh cron apache2 >/dev/null 2>&1

echo "[2/6] User dan akses log Apache"
id "$PIPE_USER" >/dev/null 2>&1 || adduser --disabled-password --gecos "" "$PIPE_USER"
id "$BACKUP_USER" >/dev/null 2>&1 || adduser --disabled-password --gecos "" "$BACKUP_USER"
usermod -aG adm "$PIPE_USER"
install -d -m 700 -o "$BACKUP_USER" -g "$BACKUP_USER" "/home/$BACKUP_USER/.ssh"
install -d -m 750 -o "$BACKUP_USER" -g "$BACKUP_USER" "/home/$BACKUP_USER/backup"

echo "[3/6] SSH key untuk backup"
PIPE_HOME="$(getent passwd "$PIPE_USER" | cut -d: -f6)"
sudo -u "$PIPE_USER" mkdir -p "$PIPE_HOME/.ssh"
chmod 700 "$PIPE_HOME/.ssh"
if [[ ! -f "$PIPE_HOME/.ssh/id_backup" ]]; then
    sudo -u "$PIPE_USER" ssh-keygen -t ed25519 -C "pipeuser-backup" -N "" -f "$PIPE_HOME/.ssh/id_backup" >/dev/null
fi
PUB="$(cat "$PIPE_HOME/.ssh/id_backup.pub")"
AUTH="/home/$BACKUP_USER/.ssh/authorized_keys"
touch "$AUTH"
grep -qF "$PUB" "$AUTH" || echo "$PUB" >> "$AUTH"
chown "$BACKUP_USER:$BACKUP_USER" "$AUTH"
chmod 600 "$AUTH"
if sudo -u "$PIPE_USER" ssh -i "$PIPE_HOME/.ssh/id_backup" -o StrictHostKeyChecking=accept-new -o BatchMode=yes "$BACKUP_USER@localhost" 'echo koneksi-ok'; then
    echo "SSH key backup OK"
else
    echo "PERINGATAN: login SSH backup gagal" >&2
fi

echo "[4/6] Apache"
install -d -m 775 -o "$PIPE_USER" -g www-data "$WEB_DIR"
cp "$REPO/config/dashboard.conf" /etc/apache2/conf-available/dashboard.conf
a2enconf dashboard >/dev/null
apache2ctl configtest
systemctl reload apache2

echo "[5/6] Cron untuk $PIPE_USER"
mkdir -p "$REPO/logs"
chown "$PIPE_USER:$PIPE_USER" "$REPO/logs"
sudo -u "$PIPE_USER" crontab "$REPO/config/crontab.txt"
sudo -u "$PIPE_USER" crontab -l

echo "[6/6] Hak akses"
if [[ $HARDEN -eq 1 ]]; then
    mkdir -p "$REPO/data" "$REPO/logs"
    chown -R "$PIPE_USER:$PIPE_USER" "$REPO"
    chmod 750 "$REPO"/scripts/*.sh "$REPO"/hooks/post-merge
    chmod 750 "$REPO/data" "$REPO/logs"
    chmod -R o-rwx "$REPO"
    ls -l "$REPO/scripts"
    ls -ld "$REPO" "$REPO/data" "$REPO/logs"
else
    echo "Dilewati. Jalankan dengan --harden setelah semua script masuk."
fi
echo "Selesai."
