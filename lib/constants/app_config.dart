/// Konfigurasi perilaku aplikasi.
///
/// Nilai di sini adalah sumber kebenaran untuk hal-hal yang biasanya perlu
/// disetel ulang tanpa menyentuh logika (mis. masa simpan Tempat Sampah).
/// Nilainya bisa ditimpa saat runtime oleh Remote Config, lihat
/// `FeatureFlags.trashRetentionHours`.
class AppConfig {
  AppConfig._();

  /// Berapa **jam** item yang dihapus tetap disimpan di Tempat Sampah
  /// sebelum dibersihkan permanen.
  ///
  /// Dipakai `TrashService.retention`; semua teks UI ("otomatis dibersihkan
  /// setelah N jam") dihitung dari nilai ini, jadi cukup ubah angka di sini.
  /// Remote Config key: `trash_retention_hours`.
  static const int trashRetentionHours = 24;
}
