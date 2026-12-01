import 'package:flutter/widgets.dart';

import 'monetization_service.dart';

/// Gerbang iklan untuk **tombol fitur**.
///
/// Kebijakan Qristal: tidak ada banner/section iklan di layar mana pun.
/// Iklan hanya muncul saat pengguna menekan tombol fitur (interstitial),
/// sehingga tampilan tetap bersih.
///
/// Aturan yang tetap dihormati:
/// - PRO = bebas iklan (dicek di [MonetizationService.showInterstitialAd]).
/// - Remote Config `interstitial_enabled` = false → tidak ada iklan.
/// - Jeda minimum antar iklan + jumlah aksi (lihat `AdsConfig`) agar tidak
///   melanggar kebijakan Play soal iklan yang mengganggu.
class AdGate {
  AdGate._();

  /// Tampilkan iklan (bila layak) lalu kembalikan `true` bila aksi boleh lanjut.
  ///
  /// Mengembalikan `false` hanya jika widget sudah tidak terpasang saat iklan
  /// selesai — pemanggil cukup `return` agar tidak memakai `context` yang mati.
  static Future<bool> allow(BuildContext context) async {
    await MonetizationService.showInterstitialAd(context);
    return context.mounted;
  }
}
