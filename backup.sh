#!/bin/bash
# ══════════════════════════════════════════════════════════
# Data Backup - Backup data.json semua klien ke R2
# Jalankan via crontab atau manual
# ══════════════════════════════════════════════════════════

# Load R2 config
if [ -f /root/.r2-config ]; then
    source /root/.r2-config
else
    echo "Error: /root/.r2-config tidak ditemukan!"
    exit 1
fi

BUCKET="s3://${R2_BUCKET}"
ENDPOINT="$R2_ENDPOINT"
LOCAL_DIR="/root/backups"
RETENTION_DAYS=30

mkdir -p "$LOCAL_DIR"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

# 1. Backup lokal dulu
UPLOAD_COUNT=0
for dir in /var/www/*/; do
    if [ -f "$dir/data.json" ]; then
        NAME=$(basename "$dir")
        TIMESTAMP=$(date '+%Y%m%d_%H%M')
        cp "$dir/data.json" "$LOCAL_DIR/${NAME}_${TIMESTAMP}.json"
        UPLOAD_COUNT=$((UPLOAD_COUNT + 1))
    fi
done

log "Backup lokal: $UPLOAD_COUNT file"

# 2. Upload ke R2
ERROR_COUNT=0
UPLOAD_OK=0
for file in "$LOCAL_DIR"/*.json; do
    if [ -f "$file" ]; then
        FILENAME=$(basename "$file")
        if aws --endpoint-url "$ENDPOINT" s3 cp "$file" "$BUCKET/backups/$FILENAME" --quiet 2>/dev/null; then
            UPLOAD_OK=$((UPLOAD_OK + 1))
        else
            ERROR_COUNT=$((ERROR_COUNT + 1))
            log "ERROR: Gagal upload $FILENAME"
        fi
    fi
done

log "R2 upload: $UPLOAD_OK berhasil, $ERROR_COUNT gagal"

# 3. Cleanup lokal
DELETED=$(find "$LOCAL_DIR" -name "*.json" -mtime +$RETENTION_DAYS -delete -print | wc -l)
if [ "$DELETED" -gt 0 ]; then
    log "Cleanup lokal: hapus $DELETED file lama"
fi

echo "Backup: $UPLOAD_COUNT data, $UPLOAD_OK uploaded to R2"
