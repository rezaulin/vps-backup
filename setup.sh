#!/bin/bash
# ══════════════════════════════════════════════════════════
# Setup - Install dependencies & cron jobs
# Jalankan 1x saja di VPS baru
# ══════════════════════════════════════════════════════════

set -e

echo "═══════════════════════════════════════════"
echo "  vps-backup Setup"
echo "═══════════════════════════════════════════"
echo ""

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# 1. Install AWS CLI
echo "[1/4] Install AWS CLI..."
if ! command -v aws &>/dev/null; then
    pip install awscli -q 2>/dev/null || apt install awscli -y -qq 2>/dev/null
    echo "  ✓ AWS CLI installed"
else
    echo "  ✓ AWS CLI sudah ada"
fi

# 2. Create R2 config template
echo "[2/4] Setup R2 config..."
if [ ! -f /root/.r2-config ]; then
    cat > /root/.r2-config << 'EOF'
R2_ENDPOINT=https://ACCOUNT_ID.r2.cloudflarestorage.com
R2_ACCESS_KEY=your_access_key_here
R2_SECRET_KEY=your_secret_key_here
R2_BUCKET=your_bucket_name
EOF
    chmod 600 /root/.r2-config
    echo "  ✓ /root/.r2-config dibuat"
    echo ""
    echo "  ⚠️  Edit /root/.r2-config dengan credentials R2 lo!"
    echo ""
else
    echo "  ✓ /root/.r2-config sudah ada"
fi

# 3. Setup AWS CLI config
echo "[3/4] Setup AWS CLI config..."
mkdir -p /root/.aws

if [ -f /root/.r2-config ]; then
    source /root/.r2-config
    cat > /root/.aws/credentials << EOF
[default]
aws_access_key_id = $R2_ACCESS_KEY
aws_secret_access_key = $R2_SECRET_KEY
EOF
    cat > /root/.aws/config << EOF
[default]
region = auto
s3 =
  endpoint_url = $R2_ENDPOINT
  signature_version = s3v4
EOF
    echo "  ✓ AWS CLI configured"
fi

# 4. Setup cron jobs
echo "[4/4] Setup cron..."
BACKUP_DATA="0 */6 * * * $SCRIPT_DIR/backup.sh >> /root/backup.log 2>&1"
BACKUP_VPS="0 3 * * * $SCRIPT_DIR/backup-vps.sh >> /root/backup-vps.log 2>&1"

# Remove old entries, add new
(crontab -l 2>/dev/null | grep -v "$SCRIPT_DIR/backup.sh" | grep -v "$SCRIPT_DIR/backup-vps.sh"
echo "$BACKUP_DATA"
echo "$BACKUP_VPS") | crontab -

echo "  ✓ Cron jobs set:"
echo "    - Data backup: setiap 6 jam"
echo "    - Full VPS backup: setiap hari jam 03:00"

# Make scripts executable
chmod +x "$SCRIPT_DIR"/*.sh

echo ""
echo "═══════════════════════════════════════════"
echo "  ✅ Setup selesai!"
echo "═══════════════════════════════════════════"
echo ""
echo "  Langkah terakhir:"
echo "  Edit /root/.r2-config dengan credentials R2 lo"
echo ""
echo "  Test backup:"
echo "  bash $SCRIPT_DIR/backup.sh"
echo ""
