#!/bin/bash
# ══════════════════════════════════════════════════════════
# VPS Restore - Restore semua dari backup ke VPS baru
# Cara pakai:
#   1. Download dari R2:
#      aws --endpoint-url $R2_ENDPOINT s3 ls s3://BUCKET/vps-migration/
#      aws --endpoint-url $R2_ENDPOINT s3 cp s3://BUCKET/vps-migration/vps-backup-XXXX.tar.gz .
#   2. Jalankan:
#      bash restore-vps.sh vps-backup-XXXX.tar.gz
# ══════════════════════════════════════════════════════════

set -e

ARCHIVE="$1"

if [ -z "$ARCHIVE" ] || [ ! -f "$ARCHIVE" ]; then
    echo "Usage: bash restore-vps.sh <vps-backup-XXXX.tar.gz>"
    echo ""
    echo "Download dari R2 dulu:"
    echo "  pip install awscli"
    echo "  # Setup /root/.r2-config"
    echo "  aws --endpoint-url \$R2_ENDPOINT s3 ls s3://BUCKET/vps-migration/"
    exit 1
fi

echo "═══════════════════════════════════════════"
echo "  VPS Restore dari: $ARCHIVE"
echo "═══════════════════════════════════════════"

RESTORE_DIR="/tmp/vps-restore"
rm -rf "$RESTORE_DIR"
mkdir -p "$RESTORE_DIR"
tar -xzf "$ARCHIVE" -C "$RESTORE_DIR"
BACKUP="$RESTORE_DIR/vps-full-backup"

# 1. Dependencies
echo "[1/8] Install dependencies..."
apt update -qq 2>/dev/null
apt install -y -qq nginx nodejs npm 2>/dev/null
npm install -g pm2 2>/dev/null || true
pip install awscli -q 2>/dev/null || true

# 2. R2 & AWS config
echo "[2/8] Configs..."
[ -f "$BACKUP/config/.r2-config" ] && cp "$BACKUP/config/.r2-config" /root/.r2-config && chmod 600 /root/.r2-config
[ -d "$BACKUP/config/.aws" ] && cp -r "$BACKUP/config/.aws" /root/.aws
echo "  ✓ R2 & AWS config"

# 3. SSL
echo "[3/8] SSL..."
mkdir -p /etc/nginx/ssl
cp -r "$BACKUP/ssl/"* /etc/nginx/ssl/ 2>/dev/null && echo "  ✓ SSL certs" || echo "  ⚠ No SSL"

# 4. Nginx
echo "[4/8] Nginx..."
mkdir -p /etc/nginx/sites-enabled
cp -r "$BACKUP/nginx/"* /etc/nginx/sites-enabled/ 2>/dev/null && echo "  ✓ Nginx configs" || echo "  ⚠ No Nginx"

# 5. App & data
echo "[5/8] App & data..."
for datafile in "$BACKUP/data/"*.json; do
    [ -f "$datafile" ] || continue
    NAME=$(basename "$datafile" .json)
    if [ -d "/var/www/$NAME" ]; then
        cp "$datafile" "/var/www/$NAME/data.json"
        echo "  ✓ $NAME"
    else
        echo "  ⚠ /var/www/$NAME belum ada (deploy dulu)"
    fi
done

# 6. PM2
echo "[6/8] PM2..."
if [ -f "$BACKUP/pm2/dump.pm2" ]; then
    mkdir -p /root/.pm2
    cp "$BACKUP/pm2/dump.pm2" /root/.pm2/
    pm2 resurrect 2>/dev/null || true
    echo "  ✓ PM2 resurrected"
fi

# 7. Crontab
echo "[7/8] Crontab..."
[ -f "$BACKUP/config/crontab.txt" ] && crontab "$BACKUP/config/crontab.txt" && echo "  ✓ Crontab" || echo "  ⚠ No crontab"

# 8. Restart
echo "[8/8] Restart..."
nginx -t 2>/dev/null && systemctl restart nginx && echo "  ✓ Nginx" || echo "  ⚠ Nginx error"
pm2 restart all 2>/dev/null || true

rm -rf "$RESTORE_DIR"

echo ""
echo "═══════════════════════════════════════════"
echo "  ✅ VPS Restore selesai!"
echo "═══════════════════════════════════════════"
echo ""
echo "  Checklist:"
echo "  □ pm2 list"
echo "  □ nginx -t"
echo "  □ Update DNS A Record ke IP baru"
echo "  □ Test akses domain klien"
echo ""
