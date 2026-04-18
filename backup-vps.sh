#!/bin/bash
# ══════════════════════════════════════════════════════════
# Full VPS Backup - Backup semua konfigurasi + data ke R2
# Jalankan sebelum migrasi VPS
# ══════════════════════════════════════════════════════════

set -e

# Load R2 config
source /root/.r2-config
R2_ENDPOINT="$R2_ENDPOINT"
BACKUP_DIR="/tmp/vps-full-backup"
TIMESTAMP=$(date '+%Y%m%d_%H%M')
ARCHIVE="vps-backup-${TIMESTAMP}.tar.gz"

echo "═══════════════════════════════════════════"
echo "  Full VPS Backup"
echo "  Timestamp: $TIMESTAMP"
echo "═══════════════════════════════════════════"

rm -rf "$BACKUP_DIR"
mkdir -p "$BACKUP_DIR"/{nginx,ssl,pm2,config,data}

# 1. Nginx
echo "[1/7] Nginx..."
cp -r /etc/nginx/sites-enabled/* "$BACKUP_DIR/nginx/" 2>/dev/null || true
cp /etc/nginx/nginx.conf "$BACKUP_DIR/nginx/" 2>/dev/null || true

# 2. SSL
echo "[2/7] SSL..."
cp -r /etc/nginx/ssl/* "$BACKUP_DIR/ssl/" 2>/dev/null || true

# 3. PM2
echo "[3/7] PM2..."
pm2 save --force 2>/dev/null || true
cp /root/.pm2/dump.pm2 "$BACKUP_DIR/pm2/" 2>/dev/null || true

# 4. Data klien
echo "[4/7] Data klien..."
for dir in /var/www/*/; do
    if [ -f "$dir/data.json" ]; then
        NAME=$(basename "$dir")
        cp "$dir/data.json" "$BACKUP_DIR/data/${NAME}.json"
        echo "  ✓ $NAME"
    fi
done

# 5. Config
echo "[5/7] Config..."
cp /root/.r2-config "$BACKUP_DIR/config/" 2>/dev/null || true
cp -r /root/.aws "$BACKUP_DIR/config/" 2>/dev/null || true

# 6. Crontab
echo "[6/7] Crontab..."
crontab -l > "$BACKUP_DIR/config/crontab.txt" 2>/dev/null || true

# 7. Compress & upload
echo "[7/7] Compress & upload..."
cd /tmp
tar -czf "$ARCHIVE" -C /tmp vps-full-backup/ 2>/dev/null

aws --endpoint-url "$R2_ENDPOINT" s3 cp "/tmp/$ARCHIVE" "s3://${R2_BUCKET}/vps-migration/$ARCHIVE" 2>/dev/null

ARCHIVE_SIZE=$(du -h "/tmp/$ARCHIVE" | cut -f1)
rm -rf "$BACKUP_DIR"

echo ""
echo "═══════════════════════════════════════════"
echo "  ✅ Backup selesai! ($ARCHIVE_SIZE)"
echo "═══════════════════════════════════════════"
echo ""
echo "  R2: s3://${R2_BUCKET}/vps-migration/$ARCHIVE"
echo ""
