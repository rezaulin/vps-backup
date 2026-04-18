#!/bin/bash
# ══════════════════════════════════════════════════════════
# Data Restore - Restore data.json klien dari lokal/R2
# Cara pakai:
#   bash restore.sh list                 → Lihat semua klien & backup
#   bash restore.sh list --r2            → Lihat backup di R2
#   bash restore.sh <nama>               → Restore terbaru (lokal)
#   bash restore.sh <nama> --r2          → Restore dari R2
#   bash restore.sh <nama> <timestamp>   → Restore timestamp tertentu
# ══════════════════════════════════════════════════════════

BACKUP_DIR="/root/backups"

# Load R2 config
if [ -f /root/.r2-config ]; then
    source /root/.r2-config
    R2_BUCKET="s3://${R2_BUCKET}/backups"
    R2_ENDPOINT="$R2_ENDPOINT"
else
    R2_BUCKET="s3://my-backup/backups"
    R2_ENDPOINT=""
fi

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# ── List R2 ──
if [ "$1" = "list" ] && [ "$2" = "--r2" ]; then
    echo ""
    echo "═══════════════════════════════════════════"
    echo "  Backup di R2"
    echo "═══════════════════════════════════════════"
    echo ""
    aws --endpoint-url "$R2_ENDPOINT" s3 ls "$R2_BUCKET/" 2>/dev/null | sort | while read line; do
        FILENAME=$(echo "$line" | awk '{print $4}')
        SIZE=$(echo "$line" | awk '{print $3}')
        [ -n "$FILENAME" ] && echo "  📦 $FILENAME ($SIZE bytes)"
    done
    echo ""
    exit 0
fi

# ── List lokal ──
if [ "$1" = "list" ] || [ -z "$1" ]; then
    echo ""
    echo "═══════════════════════════════════════════"
    echo "  Daftar Backup Klien"
    echo "═══════════════════════════════════════════"
    echo ""
    for dir in /var/www/*/; do
        if [ -d "$dir" ]; then
            NAME=$(basename "$dir")
            LATEST=$(ls -t "$BACKUP_DIR/${NAME}_"*.json 2>/dev/null | head -1)
            if [ -n "$LATEST" ]; then
                TIME=$(basename "$LATEST" | sed "s/${NAME}_//;s/\.json//")
                SIZE=$(du -h "$LATEST" | cut -f1)
                echo -e "  ${GREEN}●${NC} $NAME"
                echo -e "    Backup: ${YELLOW}$TIME${NC} ($SIZE)"
            else
                echo -e "  ${RED}●${NC} $NAME (belum ada backup)"
            fi
            echo ""
        fi
    done
    echo "───────────────────────────────────────────"
    echo "  Restore lokal: bash restore.sh <nama>"
    echo "  Restore R2:    bash restore.sh <nama> --r2"
    echo ""
    exit 0
fi

# ── Restore ──
CLIENT_NAME="$1"
TIMESTAMP="$2"
USE_R2=false
[ "$TIMESTAMP" = "--r2" ] && USE_R2=true && TIMESTAMP=""

# Find client directory
CLIENT_DIR=""
PM2_NAME=""
for dir in /var/www/*/; do
    if [ "$(basename "$dir")" = "$CLIENT_NAME" ] && [ -f "$dir/data.json" ]; then
        CLIENT_DIR="$dir"
        PM2_NAME="absensi-${CLIENT_NAME}"
        break
    fi
done

if [ -z "$CLIENT_DIR" ]; then
    echo -e "${RED}Error: Klien '$CLIENT_NAME' tidak ditemukan di /var/www/${NC}"
    exit 1
fi

# Find backup file
if [ "$USE_R2" = true ]; then
    echo -e "  ${YELLOW}Mengambil dari R2...${NC}"
    R2_FILE=$(aws --endpoint-url "$R2_ENDPOINT" s3 ls "$R2_BUCKET/" 2>/dev/null | grep "${CLIENT_NAME}_" | sort | tail -1 | awk '{print $4}')
    [ -z "$R2_FILE" ] && echo -e "${RED}Error: Tidak ada backup di R2${NC}" && exit 1
    BACKUP_FILE="$BACKUP_DIR/$R2_FILE"
    mkdir -p "$BACKUP_DIR"
    aws --endpoint-url "$R2_ENDPOINT" s3 cp "$R2_BUCKET/$R2_FILE" "$BACKUP_FILE" --quiet 2>/dev/null
    [ ! -f "$BACKUP_FILE" ] && echo -e "${RED}Error: Gagal download${NC}" && exit 1
    echo -e "  ${GREEN}✓${NC} Downloaded: $R2_FILE"
elif [ -n "$TIMESTAMP" ]; then
    BACKUP_FILE="$BACKUP_DIR/${CLIENT_NAME}_${TIMESTAMP}.json"
    [ ! -f "$BACKUP_FILE" ] && echo -e "${RED}Error: Backup tidak ditemukan${NC}" && exit 1
else
    BACKUP_FILE=$(ls -t "$BACKUP_DIR/${CLIENT_NAME}_"*.json 2>/dev/null | head -1)
    [ -z "$BACKUP_FILE" ] && echo -e "${RED}Error: Tidak ada backup lokal${NC}" && echo "Coba: bash restore.sh $CLIENT_NAME --r2" && exit 1
fi

BACKUP_TIME=$(basename "$BACKUP_FILE" | sed "s/${CLIENT_NAME}_//;s/\.json//")
BACKUP_SIZE=$(du -h "$BACKUP_FILE" | cut -f1)

echo ""
echo "═══════════════════════════════════════════"
echo "  Restore: $CLIENT_NAME"
echo "═══════════════════════════════════════════"
echo ""
echo -e "  Backup: ${YELLOW}$BACKUP_TIME${NC} ($BACKUP_SIZE)"
echo -e "  Target: ${CLIENT_DIR}data.json"
echo ""
read -p "  Lanjut? (y/N): " CONFIRM
[ "$CONFIRM" != "y" ] && [ "$CONFIRM" != "Y" ] && echo "  Batal." && exit 0

# Safety backup
SAFETY="$BACKUP_DIR/${CLIENT_NAME}_pre-restore_$(date '+%Y%m%d_%H%M%S').json"
cp "${CLIENT_DIR}data.json" "$SAFETY" 2>/dev/null
echo -e "  ${GREEN}✓${NC} Safety backup: $(basename "$SAFETY")"

# Restore
cp "$BACKUP_FILE" "${CLIENT_DIR}data.json"
echo -e "  ${GREEN}✓${NC} data.json restored"

# Restart PM2
if pm2 describe "$PM2_NAME" &>/dev/null; then
    pm2 restart "$PM2_NAME" --silent
    echo -e "  ${GREEN}✓${NC} PM2 restarted"
fi

echo ""
echo -e "  ${GREEN}✅ Restore selesai!${NC}"
echo ""
