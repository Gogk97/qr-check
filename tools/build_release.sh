#!/usr/bin/env bash
# Build AAB rilis Qristal.
#
# DUA MODE:
#
#   1) Default — IKLAN TEST (aman untuk closed testing, QA, dan demo):
#        ./tools/build_release.sh
#
#   2) Produksi — IKLAN ASLI (hanya untuk build yang akan di-PUBLISH):
#        ADMOB_REAL=1 ADMOB_APP_ID=ca-app-pub-4687923312961117~1572651590 \
#          ./tools/build_release.sh
#
# Iklan asli sengaja tidak menjadi default: menayangkan iklan produksi ke
# penguji (atau ke diri sendiri) berisiko invalid traffic dan pendapatan yang
# tidak sah. Aktifkan hanya saat aplikasi benar-benar tayang di Play.

set -euo pipefail

FLUTTER="${FLUTTER_BIN:-$HOME/SDK/flutter/bin/flutter}"
ADMOB_REAL="${ADMOB_REAL:-0}"

ADMOB_APP_ID="${ADMOB_APP_ID:-}"
ADMOB_BANNER_ID="${ADMOB_BANNER_ID:-ca-app-pub-4687923312961117/9452296563}"
ADMOB_INTERSTITIAL_ID="${ADMOB_INTERSTITIAL_ID:-ca-app-pub-4687923312961117/1353159749}"
ADMOB_REWARDED_ID="${ADMOB_REWARDED_ID:-ca-app-pub-4687923312961117/1357029178}"

if [[ "$ADMOB_REAL" == "1" ]]; then
  if [[ -z "$ADMOB_APP_ID" ]]; then
    echo "❌ Mode produksi: ADMOB_APP_ID wajib diisi."
    echo "   Contoh: ADMOB_REAL=1 ADMOB_APP_ID=ca-app-pub-4687923312961117~1572651590 $0"
    exit 1
  fi
  if [[ "$ADMOB_APP_ID" != *"~"* ]]; then
    echo "❌ ADMOB_APP_ID harus memakai '~' (bukan '/')."
    exit 1
  fi
  echo "Mode         : PRODUKSI (iklan asli)"
  echo "App ID       : $ADMOB_APP_ID"
  echo "Banner       : $ADMOB_BANNER_ID"
  echo "Interstitial : $ADMOB_INTERSTITIAL_ID"
  echo "Rewarded     : $ADMOB_REWARDED_ID"
  DEFINES=(
    -PadmobAppId="$ADMOB_APP_ID"
    --dart-define=ADMOB_TEST_MODE=false
    --dart-define=ADMOB_BANNER_ID="$ADMOB_BANNER_ID"
    --dart-define=ADMOB_INTERSTITIAL_ID="$ADMOB_INTERSTITIAL_ID"
    --dart-define=ADMOB_REWARDED_ID="$ADMOB_REWARDED_ID"
  )
else
  echo "Mode         : TEST ADS (bukan produksi)"
  DEFINES=()
fi
echo

# Hanya ABI perangkat nyata (buang x86/x86_64 untuk emulator) -> AAB lebih kecil.
# --obfuscate + --split-debug-info: libapp.so lebih ramping; file simbol
# disimpan di build/symbols untuk membaca stack trace bila perlu.
"${FLUTTER}" build appbundle --release \
  --target-platform android-arm,android-arm64 \
  --obfuscate \
  --split-debug-info=build/symbols \
  ${DEFINES[@]+"${DEFINES[@]}"}

echo
echo "✅ Selesai: build/app/outputs/bundle/release/app-release.aab"
