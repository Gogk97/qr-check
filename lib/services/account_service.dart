import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_log.dart';
import 'supabase_service.dart';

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
  static const List<String> localKeysToClear = [
    'saved_scanned_items_v1',
    'user_is_pro_status_v1',
    'last_active_user_id_v1',
    'pro_celebration_seen_v1',
  ];

  /// Apakah teks konfirmasi sudah tepat (tidak peka huruf besar/kecil).
  static bool isConfirmationValid(String input) =>
      input.trim().toUpperCase() == confirmationWord;

  /// Hapus akun di server, lalu bersihkan status lokal dan sesi.
  ///
  /// Melempar [Exception] bila server menolak, supaya UI tidak memberi tahu
  /// pengguna bahwa akun sudah terhapus padahal belum.
  static Future<void> deleteAccount() async {
    final res = await SupabaseService.client.rpc('delete_my_account');
    final ok = res is Map && res['success'] == true;
    if (!ok) {
      final code = (res is Map ? res['code'] : null) ?? 'UNKNOWN';
      throw Exception('Server menolak penghapusan akun ($code)');
    }

    try {
      await SupabaseService.client.auth.signOut();
    } catch (e) {
      AppLog.d('⚠️ Sign out setelah hapus akun gagal: $e');
    }

    final prefs = await SharedPreferences.getInstance();
    for (final key in localKeysToClear) {
      await prefs.remove(key);
    }
  }
}
