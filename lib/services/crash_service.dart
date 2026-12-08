import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import '../utils/app_log.dart';

/// Pembungkus Firebase Crashlytics.
///
/// Semua panggilan aman walau Firebase tidak tersedia: kegagalan hanya masuk
/// log, aplikasi tidak pernah ikut gagal karena crash reporter.
class CrashService {
  CrashService._();

  static FirebaseCrashlytics? _crashlytics;
  static bool _ready = false;

  static bool get isReady => _ready;

  /// Pasang handler error global. Panggil setelah Firebase.initializeApp().
  ///
  /// - [FlutterError.onError] menangkap error build/layout (fatal).
  /// - [PlatformDispatcher.onError] menangkap error async di luar Flutter.
  /// - Error di zona lain ditangani lewat `runZonedGuarded` di `main()`.
  static Future<void> initialize() async {
    try {
      if (Firebase.apps.isEmpty) {
        AppLog.d('🧯 Crashlytics dilewati: Firebase belum siap');
        return;
      }
      _crashlytics = FirebaseCrashlytics.instance;
      // Build debug tidak dikirim supaya dashboard tidak penuh error dev.
      await _crashlytics!.setCrashlyticsCollectionEnabled(!kDebugMode);
      _ready = true;

      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        previous?.call(details);
        recordError(
          details.exception,
          details.stack ?? StackTrace.current,
          fatal: true,
          reason: details.library,
        );
      };

      PlatformDispatcher.instance.onError = (error, stack) {
        recordError(error, stack, fatal: true);
        return true;
      };

      AppLog.d('🧯 Crashlytics aktif (koleksi: ${!kDebugMode})');
    } catch (e) {
      AppLog.d('⚠️ Crashlytics tidak aktif: $e');
    }
  }

  static Future<void> setEnabled(bool value) async {
    try {
      await _crashlytics?.setCrashlyticsCollectionEnabled(value);
    } catch (e) {
      AppLog.d('⚠️ Gagal mengubah status Crashlytics: $e');
    }
  }

  static Future<void> setUser(String? id) async {
    try {
      await _crashlytics?.setUserIdentifier(id ?? '');
    } catch (_) {}
  }

  /// Data konteks yang ikut terkirim pada laporan crash (bukan PII).
  static Future<void> setKey(String key, Object? value) async {
    try {
      await _crashlytics?.setCustomKey(key, value ?? '');
    } catch (_) {}
  }

  /// Jejak langkah sebelum crash ("breadcrumb").
  static Future<void> log(String message) async {
    try {
      await _crashlytics?.log(message);
    } catch (_) {}
  }

  static Future<void> recordError(
    Object error,
    StackTrace stack, {
    bool fatal = false,
    String? reason,
  }) async {
    AppLog.d('${fatal ? '💥' : '⚠️'} Crashlytics: $error');
    try {
      await _crashlytics?.recordError(error, stack,
          reason: reason ?? '', fatal: fatal);
    } catch (_) {}
  }

  /// Memicu crash uji (hanya dipakai manual untuk memastikan integrasi).
  static void crashTest() {
    if (kDebugMode) {
      FirebaseCrashlytics.instance.crash();
    }
  }
}
