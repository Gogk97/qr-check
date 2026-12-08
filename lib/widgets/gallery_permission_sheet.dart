import 'package:flutter/material.dart';

import '../services/gallery_permission_service.dart';
import '../theme/app_theme.dart';

/// Bottom sheet penjelasan izin galeri dengan aksi yang jelas per kondisi.
class GalleryPermissionSheet extends StatelessWidget {
  const GalleryPermissionSheet({super.key, required this.status});

  final GalleryAccessStatus status;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = AppTheme.inkColor(isDark);
    final muted = AppTheme.mutedColor(isDark);
    final limited = status == GalleryAccessStatus.limited;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardColor(isDark),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: AppTheme.borderColor(isDark))),
      ),
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 26),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.borderColor(isDark),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    limited
                        ? Icons.photo_library_outlined
                        : Icons.lock_outline_rounded,
                    color: AppTheme.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    limited ? 'Akses foto terbatas' : 'Izin galeri diperlukan',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: ink,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              limited
                  ? 'Qristal hanya boleh membaca foto yang Anda pilih. '
                      'Supaya seluruh galeri bisa dipindai, pilih "Izinkan semua" '
                      'atau tambahkan foto lewat tombol di bawah.'
                  : 'Untuk menemukan foto QRIS, Qristal perlu membaca foto di '
                      'galeri Anda. Pemindaian berjalan di perangkat — tidak ada '
                      'foto yang diunggah.',
              style: TextStyle(fontSize: 13.5, height: 1.55, color: muted),
            ),
            const SizedBox(height: 20),
            if (limited) ...[
              ElevatedButton.icon(
                onPressed: () async {
                  await GalleryPermissionService.pickMorePhotos();
                  if (context.mounted) Navigator.of(context).pop(true);
                },
                icon: const Icon(Icons.add_photo_alternate_outlined,
                    size: 18),
                label: const Text('Pilih foto tambahan'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  await GalleryPermissionService.openSettings();
                  if (context.mounted) Navigator.of(context).pop(true);
                },
                icon: const Icon(Icons.settings_outlined, size: 18),
                label: const Text('Beri akses penuh di Pengaturan'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: ink,
                  side: BorderSide(color: AppTheme.borderColor(isDark)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text(
                  'Pindai foto yang dipilih saja',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            ] else ...[
              ElevatedButton.icon(
                onPressed: () async {
                  await GalleryPermissionService.openSettings();
                  if (context.mounted) Navigator.of(context).pop(true);
                },
                icon: const Icon(Icons.settings_outlined, size: 18),
                label: const Text('Buka Pengaturan'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final next = await GalleryPermissionService.request();
                  if (context.mounted) {
                    Navigator.of(context).pop(canScanWith(next));
                  }
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Coba minta izin lagi'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: ink,
                  side: BorderSide(color: AppTheme.borderColor(isDark)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(
                  'Nanti saja',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.verified_user_outlined, size: 13, color: muted),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    'Foto diproses di perangkat, tidak diunggah',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: muted,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
