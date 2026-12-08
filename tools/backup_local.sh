#!/usr/bin/env bash
# ============================================================================
# Backup lokal database Qristal (opsi D)
# ----------------------------------------------------------------------------
# Membuat dump database Supabase ke folder lokal, terkompresi, dengan rotasi.
# Opsional: enkripsi AES-256 bila BACKUP_PASSPHRASE diisi.
#
# Konfigurasi (file di luar repo, mode 600):
#   ~/.config/qristal/backup.env
#     SUPABASE_DB_URL=postgresql://postgres.<ref>:<PASSWORD>@<host>:5432/postgres
#     BACKUP_PASSPHRASE=<passphrase>     # opsional
#
# Menjalankan manual:
#   ./tools/backup_local.sh
# ============================================================================

set -euo pipefail

ENV_FILE="${QRISTAL_BACKUP_ENV:-$HOME/.config/qristal/backup.env}"
BACKUP_DIR="${QRISTAL_BACKUP_DIR:-$HOME/Documents/qristal-backups}"
# Salinan offsite ke Google Drive (kosongkan untuk menonaktifkan).
DRIVE_DIR="${QRISTAL_DRIVE_DIR:-$HOME/Library/CloudStorage/GoogleDrive-gekaogenk@gmail.com/My Drive/Qristal Backups}"
KEEP="${QRISTAL_BACKUP_KEEP:-12}"
PG_DUMP="${PG_DUMP:-/opt/homebrew/opt/libpq/bin/pg_dump}"
PG_RESTORE="${PG_RESTORE:-/opt/homebrew/opt/libpq/bin/pg_restore}"

log() { printf '%s  %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"; }
fail() { log "❌ $*"; exit 1; }

[[ -f "$ENV_FILE" ]] || fail "File konfigurasi tidak ada: $ENV_FILE (lihat komentar di skrip)"
# shellcheck disable=SC1090
set -a; source "$ENV_FILE"; set +a

[[ -n "${SUPABASE_DB_URL:-}" ]] || fail "SUPABASE_DB_URL kosong di $ENV_FILE"
[[ -x "$PG_DUMP" ]] || fail "pg_dump tidak ditemukan di $PG_DUMP (install: brew install libpq)"

mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"

STAMP="$(date '+%Y%m%d-%H%M')"
RAW="$BACKUP_DIR/qristal-$STAMP.dump"
OUT="$RAW"

log "Mulai backup → $RAW"
if ! "$PG_DUMP" --no-owner --no-privileges --format=custom \
      --file="$RAW" "$SUPABASE_DB_URL" 2>>"$BACKUP_DIR/backup.log"; then
  rm -f "$RAW"
  fail "pg_dump gagal (lihat $BACKUP_DIR/backup.log)"
fi

# Verifikasi dump bisa dibaca ulang sebelum dianggap sah.
if ! "$PG_RESTORE" --list "$RAW" >/dev/null 2>&1; then
  rm -f "$RAW"
  fail "Dump tidak valid (gagal dibaca pg_restore)"
fi

# Enkripsi bila passphrase tersedia.
if [[ -n "${BACKUP_PASSPHRASE:-}" ]]; then
  ENC="$RAW.enc"
  if openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt \
      -in "$RAW" -out "$ENC" -pass "pass:$BACKUP_PASSPHRASE" 2>>"$BACKUP_DIR/backup.log"; then
    rm -f "$RAW"
    OUT="$ENC"
    log "Dienkripsi AES-256 → $(basename "$OUT")"
  else
    log "⚠️ Enkripsi gagal, menyimpan versi tidak terenkripsi"
  fi
fi

chmod 600 "$OUT"
SIZE=$(du -h "$OUT" | cut -f1)
log "✅ Dump lokal: $(basename "$OUT") ($SIZE)"

# --- Salinan offsite ke Google Drive (bila terpasang) ---
if [[ -n "$DRIVE_DIR" ]]; then
  if [[ -d "$DRIVE_DIR" ]]; then
    if cp -f "$OUT" "$DRIVE_DIR/" 2>>"$BACKUP_DIR/backup.log"; then
      log "☁️  Disalin ke Google Drive: $(basename "$OUT")"
      # Rotasi di Drive: sisakan 12 terbaru.
      DC=$(ls -1t "$DRIVE_DIR"/qristal-*.dump* 2>/dev/null | wc -l | tr -d ' ')
      if [[ "$DC" -gt "$KEEP" ]]; then
        ls -1t "$DRIVE_DIR"/qristal-*.dump* 2>/dev/null | tail -n +$((KEEP + 1)) \
          | while read -r old; do rm -f "$old"; log "Rotasi Drive: hapus $(basename "$old")"; done
      fi
    else
      log "⚠️ Gagal menyalin ke Google Drive (backup lokal tetap aman)"
    fi
  else
    log "⚠️ Folder Google Drive tidak ditemukan, backup hanya lokal"
  fi
fi

# Rotasi: simpan N terbaru saja.
COUNT=$(ls -1t "$BACKUP_DIR"/qristal-*.dump "$BACKUP_DIR"/qristal-*.dump.enc 2>/dev/null | wc -l | tr -d ' ')
if [[ "$COUNT" -gt "$KEEP" ]]; then
  ls -1t "$BACKUP_DIR"/qristal-*.dump "$BACKUP_DIR"/qristal-*.dump.enc 2>/dev/null \
    | tail -n +$((KEEP + 1)) | while read -r old; do
        rm -f "$old"; log "Rotasi: hapus $(basename "$old")"
      done
fi

log "Total backup tersimpan: $(ls -1 "$BACKUP_DIR"/qristal-*.dump* 2>/dev/null | wc -l | tr -d ' ')"
