import 'package:shared_preferences/shared_preferences.dart';
import 'crash_service.dart';
import 'analytics_service.dart';
import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/app_log.dart';
import 'auth_service.dart';
import 'supabase_service.dart';

/// Kesalahan hapus akun yang sudah diterjemahkan ke bahasa manusia.
///
/// UI cukup menampilkan [toString], sehingga pengguna tidak pernah melihat
/// `PostgrestException(message: ...)` mentah.
class AccountException implements Exception {
  final String message;
  final String? code;

  const AccountException(this.message, {this.code});

  @override
  String toString() => message;
}

/// Penghapusan akun mandiri dari dalam aplikasi.
///
/// Syarat Google Play (kebijakan "Data deletion"): aplikasi yang memungkinkan
/// pembuatan akun **wajib** menyediakan jalur hapus akun di dalam aplikasi,
/// bukan hanya tautan web.
///
/// Yang dihapus di server: profil, pembelian, riwayat kuota, riwayat reward,
/// rate limit, dan identitas login (auth.users).
/// Yang TIDAK dihapus: foto QRIS di galeri pengguna — file itu milik pengguna
/// dan tidak pernah diunggah ke server.
class AccountService {
  AccountService._();

  /// Teks yang harus diketik pengguna untuk mengonfirmasi.
  static const String confirmationWord = 'HAPUS';

  /// Kunci SharedPreferences yang dibersihkan setelah akun dihapus.
  ///
  /// Identitas login (`current_user_v1`, `is_logged_in_v1`) dibersihkan oleh
  /// [AuthService.logout]. `persistent_device_id_v1` sengaja DIPERTAHANKAN:
  /// itu identitas perangkat, bukan data pribadi akun.
  static const List<String> localKeysToClear = [
    'saved_scanned_items_v1',
    'saved_transfer_receipts_v1',
    'user_is_pro_status_v1',
    'last_active_user_id_v1',
    'pro_celebration_seen_v1',
    'user_delete_quota_v1',
    'initialized_quota_users_v1',
    'quota_pending_ops_v1',
    'quota_offline_allowance_v1',
    'quota_offline_date_v1',
    'local_payments_v1',
  ];

  /// Apakah teks konfirmasi sudah tepat (tidak peka huruf besar/kecil).
  static bool isConfirmationValid(String input) =>
      input.trim().toUpperCase() == confirmationWord;

  /// Hapus akun di server, lalu bersihkan status lokal dan sesi.
  ///
  /// Melempar [AccountException] bila server menolak, supaya UI tidak memberi
  /// tahu pengguna bahwa akun sudah terhapus padahal belum.
  static Future<void> deleteAccount() async {
    // Guest mode "offline" (anonymous sign-in gagal) hanya punya identitas
    // lokal: tidak ada apa pun di server untuk dihapus, dan RPC pasti ditolak
    // (permission denied for function delete_my_account).
    if (!SupabaseService.isInitialized) {
      throw const AccountException(
        'Akun ini belum terhubung ke server (mode tamu lokal). '
        'Silakan keluar lalu masuk kembali, kemudian ulangi hapus akun.',
        code: 'NO_SESSION',
      );
    }

    final client = SupabaseService.client;
    if (client.auth.currentSession == null) {
      throw const AccountException(
        'Akun ini belum terhubung ke server (mode tamu lokal). '
        'Silakan keluar lalu masuk kembali, kemudian ulangi hapus akun.',
        code: 'NO_SESSION',
      );
    }

    Map<String, dynamic> result;
    try {
      final res = await client.rpc('delete_my_account');
      if (res is Map) {
        result = Map<String, dynamic>.from(res);
      } else {
        result = const {'success': false, 'code': 'INVALID_RESPONSE'};
      }
    } on PostgrestException catch (e) {
      AppLog.d('❌ delete_my_account ditolak server: ${e.code} ${e.message}');
      throw AccountException(
        friendlyError(e.code, e.message),
        code: e.code,
      );
    } catch (e) {
      AppLog.d('❌ delete_my_account gagal: $e');
      throw const AccountException(
        'Tidak dapat menghubungi server. Periksa koneksi internet Anda lalu '
        'coba lagi.',
        code: 'NETWORK',
      );
    }

    if (result['success'] != true) {
      final code = result['code']?.toString() ?? 'UNKNOWN';
      final detail = result['detail']?.toString();
      AppLog.d('❌ Server menolak penghapusan akun ($code): $detail');
      throw AccountException(
        friendlyError(code, detail),
        code: code,
      );
    }

    final guest = (await AuthService.getCurrentUser())?.isGuest ?? true;
    unawaited(AnalyticsService.instance.logAccountDeleted(isGuest: guest));
    unawaited(CrashService.log('account_deleted'));

    // Bersihkan sesi + identitas login lokal, lalu data akun lainnya.
    try {
      await AuthService.logout();
    } catch (e) {
      AppLog.d('⚠️ Logout setelah hapus akun gagal: $e');
    }

    final prefs = await SharedPreferences.getInstance();
    for (final key in localKeysToClear) {
      await prefs.remove(key);
    }
  }

  /// Terjemahkan kode error server menjadi kalimat yang bisa ditindaklanjuti.
  /// Publik agar bisa diuji unit tanpa memanggil server.
  static String friendlyError(String? code, String? detail) {
    switch (code) {
      case 'UNAUTHORIZED':
      case 'NO_SESSION':
        return 'Sesi Anda sudah berakhir. Silakan masuk kembali lalu ulangi '
            'hapus akun.';
      case 'AUTH_DELETE_FORBIDDEN':
        return 'Server belum berwenang menghapus identitas login. Hubungi '
            'dukungan Qristal.';
      case 'FK_CONSTRAINT':
        return 'Akun tidak bisa dihapus karena masih terhubung ke data lain. '
            'Hubungi dukungan Qristal.';
      case 'P0001':
        return 'Server menolak menghapus riwayat kuota. Perbarui aplikasi ke '
            'versi terbaru lalu coba lagi.';
      case 'NETWORK':
        return 'Tidak dapat menghubungi server. Periksa koneksi internet Anda '
            'lalu coba lagi.';
      default:
        return detail != null && detail.trim().isNotEmpty
            ? 'Gagal menghapus akun ($code): $detail'
            : 'Gagal menghapus akun ($code). Coba lagi beberapa saat lagi.';
    }
  }
}
