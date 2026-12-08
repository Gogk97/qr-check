import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../utils/app_log.dart';

/// Pembungkus Firebase Analytics.
///
/// Semua pemanggilan aman walau Firebase tidak tersedia (mis. tanpa
/// google-services.json): kegagalan hanya dicatat di log, alur pengguna tidak
/// pernah terhenti karena analytics.
///
/// Aturan: jangan pernah mengirim data pribadi (nama merchant, email, nominal
/// spesifik, isi QRIS). Yang dikirim hanya jenis aksi dan angka agregat.
class AnalyticsService {
  AnalyticsService._();
  static final AnalyticsService instance = AnalyticsService._();

  FirebaseAnalytics? _analytics;
  bool _enabled = true;

  bool get isReady => _analytics != null;
  bool get isEnabled => _enabled;

  Future<void> initialize() async {
    try {
      if (Firebase.apps.isEmpty) {
        AppLog.d('📊 Analytics dilewati: Firebase belum siap');
        return;
      }
      _analytics = FirebaseAnalytics.instance;
      await _analytics!.setAnalyticsCollectionEnabled(_enabled);
      AppLog.d('📊 Firebase Analytics aktif');
    } catch (e) {
      AppLog.d('⚠️ Analytics tidak aktif: $e');
    }
  }

  /// Nyalakan/matikan pengumpulan data (mis. dari pengaturan privasi).
  Future<void> setEnabled(bool value) async {
    _enabled = value;
    try {
      await _analytics?.setAnalyticsCollectionEnabled(value);
    } catch (e) {
      AppLog.d('⚠️ Gagal mengubah status analytics: $e');
    }
  }

  Future<void> setUserId(String? id) async {
    if (!_enabled) return;
    try {
      await _analytics?.setUserId(id: id);
    } catch (e) {
      AppLog.d('⚠️ Analytics setUserId gagal: $e');
    }
  }

  Future<void> setUserProperties({
    bool? isPro,
    bool? isGuest,
    String? platform,
    String? appVersion,
  }) async {
    if (!_enabled || _analytics == null) return;
    try {
      final a = _analytics!;
      if (isPro != null) {
        await a.setUserProperty(name: 'is_pro', value: isPro ? 'yes' : 'no');
      }
      if (isGuest != null) {
        await a.setUserProperty(
            name: 'account_type', value: isGuest ? 'guest' : 'google');
      }
      if (platform != null) {
        await a.setUserProperty(name: 'device_platform', value: platform);
      }
      if (appVersion != null) {
        await a.setUserProperty(name: 'app_version', value: appVersion);
      }
    } catch (e) {
      AppLog.d('⚠️ Analytics user property gagal: $e');
    }
  }

  Future<void> logScreen(String screenName) async {
    if (!_enabled) return;
    try {
      await _analytics?.logScreenView(screenName: screenName);
    } catch (e) {
      AppLog.d('⚠️ Analytics logScreen gagal: $e');
    }
  }

  Future<void> logEvent(String name, {Map<String, Object?>? params}) async {
    if (!_enabled) return;
    try {
      await _analytics?.logEvent(
        name: name,
        parameters: params == null ? null : sanitizeParams(params),
      );
    } catch (e) {
      AppLog.d('⚠️ Analytics "$name" gagal: $e');
    }
  }

  /// GA4 hanya menerima String/num sebagai parameter. Nilai lain (bool, enum,
  /// null) dibuang atau diubah supaya tidak melempar exception di runtime.
  static Map<String, Object> sanitizeParams(Map<String, Object?> params) {
    final out = <String, Object>{};
    params.forEach((key, value) {
      if (value == null) return;
      if (value is String) {
        out[key] = value.length > 100 ? value.substring(0, 100) : value;
      } else if (value is num) {
        out[key] = value;
      } else if (value is bool) {
        out[key] = value ? 1 : 0;
      }
    });
    return out;
  }

  // ── Event yang dipakai aplikasi ──────────────────────────────────────────

  Future<void> logAppOpen() => logEvent('app_open');

  Future<void> logLogin(String method) =>
      logEvent('login', params: {'method': method});

  Future<void> logLogout() => logEvent('logout');

  Future<void> logScanStart(String source) =>
      logEvent('scan_start', params: {'source': source});

  Future<void> logScanComplete({
    required int scanned,
    required int found,
    required int durationMs,
    required bool cancelled,
  }) =>
      logEvent('scan_complete', params: {
        'scanned': scanned,
        'found': found,
        'duration_ms': durationMs,
        'cancelled': cancelled,
      });

  Future<void> logDeleteQris({
    required int count,
    required bool isPro,
    required int remainingQuota,
  }) =>
      logEvent('delete_qris', params: {
        'count': count,
        'is_pro': isPro,
        'remaining_quota': remainingQuota,
      });

  Future<void> logUndoDelete(int count) =>
      logEvent('undo_delete', params: {'count': count});

  Future<void> logTrashOpen(int itemCount) =>
      logEvent('trash_open', params: {'item_count': itemCount});

  Future<void> logTrashRestore(int count) =>
      logEvent('trash_restore', params: {'count': count});

  Future<void> logTrashEmpty(int count) =>
      logEvent('trash_empty', params: {'count': count});

  Future<void> logPurchaseStart(String productId, num price) =>
      logEvent('purchase_start', params: {
        'product_id': productId,
        'value': price,
        'currency': 'IDR',
      });

  Future<void> logPurchaseSuccess(String productId, {num? price}) =>
      logEvent('purchase_success', params: {
        'product_id': productId,
        if (price != null) 'value': price,
        if (price != null) 'currency': 'IDR',
      });

  Future<void> logPurchaseFailed(String reason) =>
      logEvent('purchase_failed', params: {'reason': reason});

  Future<void> logReportExport(String format, int rows) =>
      logEvent('report_export', params: {'format': format, 'rows': rows});

  Future<void> logBackupCreate(int itemCount) =>
      logEvent('backup_create', params: {'item_count': itemCount});

  Future<void> logBackupRestore({required int added, required int skipped}) =>
      logEvent('backup_restore',
          params: {'added': added, 'skipped': skipped});

  Future<void> logReceiptScan({required int found, required int saved}) =>
      logEvent('receipt_scan', params: {'found': found, 'saved': saved});

  Future<void> logAuditOpen({required int items, required int suspicious}) =>
      logEvent('audit_open', params: {
        'items': items,
        'suspicious': suspicious,
      });

  Future<void> logAccountDeleted({required bool isGuest}) =>
      logEvent('account_deleted', params: {'is_guest': isGuest});

  Future<void> logTour(String event, String tourId) =>
      logEvent('feature_tour', params: {'event': event, 'tour_id': tourId});

  /// Hanya dipakai saat memverifikasi integrasi di DebugView.
  @visibleForTesting
  Future<void> logDebugCheck() =>
      logEvent('debug_check', params: {'source': 'manual'});
}
