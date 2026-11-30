#!/usr/bin/env bash
# Build AAB rilis Qristal dengan iklan AdMob ASLI (bukan test).
#
# Pemakaian:
#   ./tools/build_release.sh
#
# ADMOB_APP_ID wajib diisi (format: ca-app-pub-XXXX~YYYY).
# Dapatkan di AdMob Console → Apps → Qristal → App settings → App ID.

set -euo pipefail

ADMOB_APP_ID="${ADMOB_APP_ID:-}"   # wajib: ca-app-pub-4687923312961117~XXXXXXXXXX
ADMOB_BANNER_ID="${ADMOB_BANNER_ID:-ca-app-pub-4687923312961117/9452296563}"
ADMOB_INTERSTITIAL_ID="${ADMOB_INTERSTITIAL_ID:-ca-app-pub-4687923312961117/1353159749}"
ADMOB_REWARDED_ID="${ADMOB_REWARDED_ID:-ca-app-pub-4687923312961117/1357029178}"

if [[ -z "${ADMOB_APP_ID}" ]]; then
  echo "❌ ADMOB_APP_ID belum diisi."
  echo "   Jalankan: ADMOB_APP_ID=ca-app-pub-4687923312961117~XXXXXXXXXX ./tools/build_release.sh"
  exit 1
fi

if [[ "${ADMOB_APP_ID}" != *"~"* ]]; then
  echo "❌ ADMOB_APP_ID harus memakai '~' (bukan '/')."
  exit 1
fi

echo "App ID       : ${ADMOB_APP_ID}"
echo "Banner       : ${ADMOB_BANNER_ID}"
echo "Interstitial : ${ADMOB_INTERSTITIAL_ID}"
echo "Rewarded     : ${ADMOB_REWARDED_ID}"
echo

FLUTTER="${FLUTTER_BIN:-$HOME/SDK/flutter/bin/flutter}"

"${FLUTTER}" build appbundle --release \
  -PadmobAppId="${ADMOB_APP_ID}" \
  --dart-define=ADMOB_TEST_MODE=false \
  --dart-define=ADMOB_BANNER_ID="${ADMOB_BANNER_ID}" \
  --dart-define=ADMOB_INTERSTITIAL_ID="${ADMOB_INTERSTITIAL_ID}" \
  --dart-define=ADMOB_REWARDED_ID="${ADMOB_REWARDED_ID}"

echo
echo "✅ Selesai: build/app/outputs/bundle/release/app-release.aab"
