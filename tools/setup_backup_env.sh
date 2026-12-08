#!/usr/bin/env bash
# ============================================================================
# Setup sekali jalan untuk backup lokal + Google Drive.
# ----------------------------------------------------------------------------
# Menyimpan password database (input tersembunyi) dan passphrase enkripsi ke
# ~/.config/qristal/backup.env dengan izin 600, lalu menguji koneksi.
#
# Jalankan: ./tools/setup_backup_env.sh
# ============================================================================

set -euo pipefail

ENV_DIR="$HOME/.config/qristal"
ENV_FILE="$ENV_DIR/backup.env"
HOST="aws-0-ap-northeast-1.pooler.supabase.com"
REF="oljiqzttttxjrbwtfzze"
PG_DUMP="${PG_DUMP:-/opt/homebrew/opt/libpq/bin/pg_dump}"

mkdir -p "$ENV_DIR"
chmod 700 "$ENV_DIR"

echo "Setup backup Qristal"
echo "--------------------"
echo "Ambil password dari: Supabase → Project Settings → Database →"
echo "                     Connection string → URI (bagian setelah 'postgres.$REF:')"
echo

read -r -s -p "Password database: " DB_PASS
echo
[[ -n "$DB_PASS" ]] || { echo "❌ Password kosong."; exit 1; }

# Karakter yang perlu URL-encoding pada connection string.
if [[ "$DB_PASS" == *"@"* || "$DB_PASS" == *"/"* || "$DB_PASS" == *"#"* || "$DB_PASS" == *"%"* ]]; then
  echo "⚠️  Password mengandung karakter khusus (@ / # %)."
  echo "    Bila koneksi gagal, encode karakter tersebut (mis. @ → %40)."
fi

read -r -p "Buat passphrase enkripsi otomatis? [Y/n]: " MAKE_PASS
MAKE_PASS="${MAKE_PASS:-Y}"
if [[ "$MAKE_PASS" =~ ^[Yy]$ ]]; then
  PASSPHRASE="$(openssl rand -base64 24 | tr -d '\n')"
else
  read -r -s -p "Passphrase enkripsi (kosongkan untuk tanpa enkripsi): " PASSPHRASE
  echo
fi

URL="postgresql://postgres.$REF:$DB_PASS@$HOST:5432/postgres"
DRIVE_DIR="$HOME/Library/CloudStorage/GoogleDrive-gekaogenk@gmail.com/My Drive/Qristal Backups"

umask 077
{
  echo "# Dibuat otomatis oleh tools/setup_backup_env.sh"
  echo "SUPABASE_DB_URL=$URL"
  [[ -n "$PASSPHRASE" ]] && echo "BACKUP_PASSPHRASE=$PASSPHRASE"
  echo "QRISTAL_DRIVE_DIR=$DRIVE_DIR"
  echo "QRISTAL_BACKUP_KEEP=12"
} > "$ENV_FILE"
chmod 600 "$ENV_FILE"

echo
echo "🔎 Menguji koneksi database…"
if "$PG_DUMP" --schema-only --no-owner --no-privileges -f /dev/null "$URL" 2>/tmp/qristal-dbtest.log; then
  echo "✅ Koneksi berhasil, kredensial valid."
else
  echo "❌ Koneksi gagal. Pesan:"
  tail -3 /tmp/qristal-dbtest.log
  echo
  echo "   File $ENV_FILE sudah dibuat; perbaiki nilainya bila perlu."
  exit 1
fi

if [[ -n "$PASSPHRASE" ]]; then
  echo
  echo "════════════════════════════════════════════════════════════"
  echo " SIMPAN PASSPHRASE INI SEKARANG (Keychain / password manager):"
  echo
  echo "   $PASSPHRASE"
  echo
  echo " Tanpa passphrase ini, backup terenkripsi TIDAK bisa dibuka."
  echo "════════════════════════════════════════════════════════════"
fi

echo
echo "Selesai. Jalankan backup pertama: ./tools/backup_local.sh"
