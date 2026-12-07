import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

import '../constants/app_config.dart';
import '../utils/app_log.dart';
import 'trash_service.dart';

/// Flag fitur yang dikendalikan dari Firebase Remote Config.
///
/// Aplikasi tetap berjalan normal tanpa Firebase: semua flag memakai nilai
/// default yang aman (pembayaran PRO aktif, seperti sebelum fitur ini ada).
class FeatureFlags {
  FeatureFlags._();
  static final FeatureFlags instance = FeatureFlags._();

  // ── Nama parameter di Remote Config ──────────────────────────────────────
  static const String kProPaymentEnabled = 'pro_payment_enabled';
  static const String kInterstitialEnabled = 'interstitial_enabled';
  static const String kFreeQuotaDaily = 'free_quota_daily';
  static const String kTrashRetentionHours = 'trash_retention_hours';

  // ── Nilai default (dipakai bila Firebase belum tersedia) ─────────────────
  static const bool defaultProPaymentEnabled = true;
  static const bool defaultInterstitialEnabled = true;
  static const int defaultFreeQuotaDaily = 20;
  static const int defaultTrashRetentionHours = AppConfig.trashRetentionHours;

  final ValueNotifier<bool> proPaymentEnabled =
      ValueNotifier<bool>(defaultProPaymentEnabled);
  final ValueNotifier<bool> interstitialEnabled =
      ValueNotifier<bool>(defaultInterstitialEnabled);
  final ValueNotifier<int> freeQuotaDaily =
      ValueNotifier<int>(defaultFreeQuotaDaily);
  final ValueNotifier<int> trashRetentionHours =
      ValueNotifier<int>(defaultTrashRetentionHours);

  bool _ready = false;
  bool get isReady => _ready;

  String? lastError;

  /// Singkat: true bila pembayaran PRO dimatikan dari Remote Config.
  bool get proPaymentsDisabled => !proPaymentEnabled.value;

  Future<void> initialize() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      final rc = FirebaseRemoteConfig.instance;
      await rc.setDefaults(const {
        kProPaymentEnabled: defaultProPaymentEnabled,
        kInterstitialEnabled: defaultInterstitialEnabled,
        kFreeQuotaDaily: defaultFreeQuotaDaily,
        kTrashRetentionHours: defaultTrashRetentionHours,
      });
      await rc.setConfigSettings(RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        minimumFetchInterval:
            kDebugMode ? Duration.zero : const Duration(hours: 1),
      ));

      // Terapkan nilai cache/default lebih dulu agar startup tidak tertahan.
      _apply(rc);
      _ready = true;

      // Fetch di latar belakang, lalu perbarui flag.
      unawaited(_refresh(rc));
      rc.onConfigUpdated.listen((_) async {
        try {
          await rc.activate();
          _apply(rc);
        } catch (_) {}
      });
    } catch (e) {
      lastError = e.toString();
      AppLog.d('Remote Config tidak aktif, memakai default: $e');
      _applyDefaults();
    }
  }

  Future<void> _refresh(FirebaseRemoteConfig rc) async {
    try {
      await rc.fetchAndActivate().timeout(const Duration(seconds: 12));
      _apply(rc);
    } catch (e) {
      lastError = e.toString();
      AppLog.d('Fetch Remote Config gagal: $e');
    }
  }

  void _apply(FirebaseRemoteConfig rc) {
    proPaymentEnabled.value = rc.getBool(kProPaymentEnabled);
    interstitialEnabled.value = rc.getBool(kInterstitialEnabled);
    final quota = rc.getInt(kFreeQuotaDaily);
    freeQuotaDaily.value = quota > 0 ? quota : defaultFreeQuotaDaily;

    final trashHours = rc.getInt(kTrashRetentionHours);
    final validHours =
        trashHours > 0 ? trashHours : defaultTrashRetentionHours;
    trashRetentionHours.value = validHours;
    TrashService.setRetentionHours(validHours);
  }

  void _applyDefaults() {
    proPaymentEnabled.value = defaultProPaymentEnabled;
    interstitialEnabled.value = defaultInterstitialEnabled;
    freeQuotaDaily.value = defaultFreeQuotaDaily;
    trashRetentionHours.value = defaultTrashRetentionHours;
    TrashService.setRetentionHours(defaultTrashRetentionHours);
  }

  /// Hanya untuk pengujian: paksa nilai flag tanpa Firebase.
  @visibleForTesting
  void applyForTest({
    bool? proPayment,
    bool? interstitial,
    int? freeQuota,
    int? trashRetention,
  }) {
    if (proPayment != null) proPaymentEnabled.value = proPayment;
    if (interstitial != null) interstitialEnabled.value = interstitial;
    if (freeQuota != null) freeQuotaDaily.value = freeQuota;
    if (trashRetention != null) {
      trashRetentionHours.value = trashRetention;
      TrashService.setRetentionHours(trashRetention);
    }
  }

  @visibleForTesting
  void resetForTest() => _applyDefaults();
}
