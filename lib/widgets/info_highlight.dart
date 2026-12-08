import 'package:flutter/material.dart';

import '../services/feature_flags_service.dart';
import '../services/trash_service.dart';
import '../theme/app_theme.dart';

/// Satu topik informasi bantuan yang bisa dipanggil dari halaman mana pun.
class InfoTopic {
  const InfoTopic({
    required this.icon,
    required this.title,
    required this.summary,
    this.points = const [],
    this.footer,
  });

  final IconData icon;
  final String title;
  final String summary;
  final List<String> points;
  final String? footer;
}

/// Bottom sheet informasi yang konsisten di seluruh aplikasi.
Future<void> showInfoSheet(BuildContext context, InfoTopic topic) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _InfoSheet(topic: topic),
  );
}

class _InfoSheet extends StatelessWidget {
  const _InfoSheet({required this.topic});

  final InfoTopic topic;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final media = MediaQuery.of(context);

    return Container(
      constraints: BoxConstraints(maxHeight: media.size.height * 0.86),
      decoration: BoxDecoration(
        color: AppTheme.cardColor(isDark),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        border: Border(
          top: BorderSide(color: AppTheme.borderColor(isDark), width: 1),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderColor(isDark),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppTheme.qrAmber.withOpacity(isDark ? 0.18 : 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(topic.icon, size: 21, color: AppTheme.qrAmber),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        topic.title,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: AppTheme.inkColor(isDark),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                topic.summary,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.55,
                  color: AppTheme.mutedColor(isDark),
                ),
              ),
              if (topic.points.isNotEmpty) const SizedBox(height: 12),
              ...topic.points.map(
                (point) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(Icons.check_circle_outline_rounded,
                            size: 15, color: AppTheme.primary),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          point,
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.inkColor(isDark),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (topic.footer != null) ...[
                const SizedBox(height: 4),
                Text(
                  topic.footer!,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.45,
                    fontStyle: FontStyle.italic,
                    color: AppTheme.mutedColor(isDark),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text(
                  'Mengerti',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tombol info yang "menonjol" (highlight) untuk dipasang di AppBar.
///
/// [compact] = ikon 36×36 dengan titik aksen, cocok untuk AppBar yang sudah
/// berisi banyak tombol. Mode lebar menampilkan label pil (mis. "24 jam").
class InfoHighlightButton extends StatelessWidget {
  const InfoHighlightButton({
    super.key,
    required this.topic,
    this.label,
    this.compact = false,
    this.tooltip = 'Info',
  });

  final InfoTopic topic;
  final String? label;
  final bool compact;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Tooltip(
          message: tooltip,
          child: Semantics(
            button: true,
            label: tooltip,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => showInfoSheet(context, topic),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppTheme.qrAmber.withOpacity(isDark ? 0.16 : 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border:
                          Border.all(color: AppTheme.qrAmber.withOpacity(0.45)),
                    ),
                    child: const Icon(Icons.info_outline_rounded,
                        size: 18, color: AppTheme.qrAmber),
                  ),
                  Positioned(
                    right: 2,
                    top: 2,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: AppTheme.qrAmber,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => showInfoSheet(context, topic),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.qrAmber.withOpacity(isDark ? 0.16 : 0.12),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppTheme.qrAmber.withOpacity(0.45)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.info_outline_rounded,
                    size: 14, color: AppTheme.qrAmber),
                if (label != null) ...[
                  const SizedBox(width: 5),
                  Text(
                    label!,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.qrAmber,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Kartu highlight di dalam body halaman: satu baris ringkas + chevron.
class InfoHighlightBanner extends StatelessWidget {
  const InfoHighlightBanner({
    super.key,
    required this.topic,
    this.label,
    this.trailing,
  });

  final InfoTopic topic;
  final String? label;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: () => showInfoSheet(context, topic),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppTheme.qrAmber.withOpacity(isDark ? 0.12 : 0.10),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: AppTheme.qrAmber.withOpacity(0.35)),
          ),
          child: Row(
            children: [
              Icon(topic.icon, size: 15, color: AppTheme.qrAmber),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label ?? topic.title,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.inkColor(isDark),
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                Text(
                  trailing!,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.qrAmber,
                  ),
                ),
              ],
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded,
                  size: 16, color: AppTheme.qrAmber.withOpacity(0.85)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kumpulan topik informasi per halaman (satu sumber teks, mudah diperbarui).
class AppInfo {
  AppInfo._();

  static String get _trashHours => TrashService.retentionLabel;

  static int get _dailyQuota => FeatureFlags.instance.freeQuotaDaily.value;

  static InfoTopic home() => InfoTopic(
        icon: Icons.auto_awesome_rounded,
        title: 'Cara kerja Qristal',
        summary: 'Semua pemindaian berjalan di perangkat Anda. Foto tidak '
            'pernah diunggah ke server.',
        points: [
          'Hapus QRIS memakai kuota: $_dailyQuota foto/hari (gratis), '
              'unlimited untuk PRO.',
          'Foto asli di galeri terhapus permanen; salinan Qristal disimpan di '
              'Tempat Sampah $_trashHours.',
          'QRIS yang sudah dihapus bisa dipulihkan dari Tempat Sampah sebelum '
              'masa simpannya habis.',
          'Hasil audit, favorit, dan laporan bekerja dari data yang sudah '
              'dipindai di perangkat ini.',
        ],
        footer: 'Kuota dan masa simpan bisa berubah dari server tanpa update '
            'aplikasi.',
      );

  static InfoTopic trash() => InfoTopic(
        icon: Icons.delete_outline_rounded,
        title: 'Tentang Tempat Sampah',
        summary: 'Item yang Anda hapus tidak langsung hilang — ada jendela '
            'waktu untuk membatalkan.',
        points: [
          'Bisa dipulihkan selama $_trashHours sejak dihapus.',
          'Setelah $_trashHours item dibersihkan otomatis dan tidak bisa '
              'dikembalikan.',
          '"Kosongkan" atau tombol hapus permanen menghapus file saat itu juga.',
          'Foto asli di galeri ponsel tidak bisa dipulihkan dari aplikasi ini.',
        ],
        footer: 'Masa simpan mengikuti pengaturan aplikasi (saat ini '
            '$_trashHours).',
      );

  static InfoTopic audit() => const InfoTopic(
        icon: Icons.verified_user_rounded,
        title: 'Cara membaca Audit QRIS',
        summary: 'Audit memeriksa struktur data QRIS (CRC, NMID, merchant, '
            'nominal) langsung di perangkat.',
        points: [
          'Aman: struktur valid dan tidak ada keanehan yang terdeteksi.',
          'Perlu dicek: ada bagian yang tidak lengkap atau tidak lazim.',
          'Mencurigakan: pola yang sering dipakai QRIS palsu — verifikasi ke '
              'merchant sebelum membayar.',
          'Audit bersifat saran, bukan jaminan. Selalu cocokkan nama merchant '
              'dan nominal.',
        ],
      );

  static InfoTopic favorites() => const InfoTopic(
        icon: Icons.star_rounded,
        title: 'Favorit (PRO)',
        summary: 'Tandai QRIS yang sering dipakai agar cepat ditemukan.',
        points: [
          'Ketuk ikon bintang pada kartu QRIS untuk menambah/menghapus favorit.',
          'Daftar favorit tersimpan di perangkat dan ikut pada file backup.',
          'Fitur ini bagian dari PRO — data favorit tidak hilang saat PRO '
              'berakhir, hanya tampilannya yang dibatasi.',
        ],
      );

  static InfoTopic report() => const InfoTopic(
        icon: Icons.insights_rounded,
        title: 'Laporan QRIS (PRO)',
        summary: 'Ringkasan nominal, merchant, dan tren dari QRIS yang sudah '
            'dipindai.',
        points: [
          'Filter tanggal dan nominal untuk melihat periode tertentu.',
          'Ekspor ke CSV atau Excel untuk diolah di spreadsheet.',
          'Laporan dihitung dari data lokal, jadi tetap jalan tanpa internet.',
        ],
      );

  static InfoTopic backup() => const InfoTopic(
        icon: Icons.cloud_sync_rounded,
        title: 'Backup & Pulihkan',
        summary: 'Simpan seluruh data Qristal ke satu file .qristal yang bisa '
            'dipindahkan ke perangkat lain.',
        points: [
          'File berisi daftar QRIS beserta gambarnya dan metadata aplikasi.',
          'Pulihkan bersifat menambah: item yang sudah ada akan dilewati, '
              'bukan ditimpa.',
          'Simpan file di penyimpanan yang aman — siapa pun yang memegang file '
              'bisa membaca isinya.',
        ],
      );

  static InfoTopic receipts() => const InfoTopic(
        icon: Icons.receipt_long_rounded,
        title: 'Bukti Transfer (OCR)',
        summary: 'Membaca nominal, bank, dan tanggal dari screenshot bukti '
            'transfer langsung di perangkat.',
        points: [
          'Hasil OCR disimpan lokal dan tidak diunggah ke server.',
          'Selalu periksa kembali nominal hasil bacaan sebelum dipakai.',
          'Gunakan screenshot yang jelas; foto miring/blur menurunkan akurasi.',
        ],
      );

  static InfoTopic account() => const InfoTopic(
        icon: Icons.person_outline_rounded,
        title: 'Akun tamu & akun Google',
        summary: 'Qristal bisa dipakai tanpa mendaftar. Akun hanya diperlukan '
            'untuk pembelian PRO dan pemulihan antar-perangkat.',
        points: [
          'Tamu: tanpa email, data scan tetap tersimpan di perangkat ini.',
          'Google: memudahkan PRO melekat pada akun Anda, bukan perangkat.',
          'Kuota hapus dihitung per perangkat agar tidak bisa diakali dengan '
              'membuat akun baru.',
          'Akun bisa dihapus permanen kapan saja dari menu Profil.',
        ],
      );

  static InfoTopic payment() => const InfoTopic(
        icon: Icons.workspace_premium_rounded,
        title: 'Pembayaran PRO',
        summary: 'PRO dibayar sekali dan aktif selamanya untuk akun Anda.',
        points: [
          'Pembayaran QRIS manual diverifikasi oleh admin (biasanya < 1×24 jam).',
          'Sertakan bukti transfer yang jelas agar verifikasi cepat.',
          'Setelah aktif, semua batas kuota hapus dan iklan dihilangkan.',
        ],
      );
}
