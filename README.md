# vps-backup

Backup & Restore otomatis ke Cloudflare R2 untuk VPS.

## Fitur

- 📦 **Data backup** — backup data.json semua klien ke R2 (setiap 6 jam)
- 🖥️ **Full VPS backup** — Nginx, SSL, PM2, config, crontab ke R2
- 🔄 **Restore data** — restore 1 klien atau semua dari R2
- 🚀 **VPS migration** — pindah VPS dengan 2 command

## Setup (1x saja)

### 1. Buat R2 Bucket di Cloudflare
- Cloudflare Dashboard → R2 → Create Bucket (misal: `my-backup`)
- Create R2 API Token → Admin Read & Write

### 2. Install di VPS
```bash
git clone https://github.com/rezaulin/vps-backup.git /root/vps-backup
cd /root/vps-backup
bash setup.sh
```

### 3. Isi credentials
```bash
nano /root/.r2-config
```
```env
R2_ENDPOINT=https://ACCOUNT_ID.r2.cloudflarestorage.com
R2_ACCESS_KEY=your_access_key
R2_SECRET_KEY=your_secret_key
R2_BUCKET=my-backup
```

## Cara Pakai

### Backup data (otomatis tiap 6 jam)
```bash
bash backup.sh
```

### Backup full VPS (sebelum migrasi)
```bash
bash backup-vps.sh
```

### Restore data klien
```bash
bash restore.sh list                    # lihat semua backup
bash restore.sh list --r2               # lihat backup di R2
bash restore.sh nama-klien              # restore lokal (terbaru)
bash restore.sh nama-klien --r2         # restore dari R2
bash restore.sh nama-klien 20260417     # restore timestamp tertentu
```

### Migrasi ke VPS baru
```bash
# Di VPS LAMA:
bash backup-vps.sh

# Di VPS BARU:
bash setup.sh
# Download dari R2, lalu:
bash restore-vps.sh vps-backup-XXXX.tar.gz
```

## Struktur File

```
/root/.r2-config        # credentials R2 (chmod 600)
/root/backups/          # backup lokal
/root/vps-backup/       # script ini
```

## Cron Jobs (auto-set oleh setup.sh)

| Waktu | Script | Fungsi |
|-------|--------|--------|
| Setiap 6 jam | `backup.sh` | Backup data ke R2 |
| Setiap hari jam 3 | `backup-vps.sh` | Backup full VPS ke R2 |

## Folder yang di-scan

Script backup otomatis scan **semua folder** di `/var/www/*/` yang ada `data.json`-nya.
Nama folder bebas, gak harus diawali tertentu.
