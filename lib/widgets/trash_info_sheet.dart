import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/trash_service.dart';
import '../theme/app_theme.dart';

/// Preferensi "jangan tampilkan lagi" untuk info Tempat Sampah.
class TrashInfoPreference {
  TrashInfoPreference._();

  static const String key = 'trash_info_hide_v1';

  static Future<bool> isHidden() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(key) ?? false;
  }

  static Future<void> setHidden(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }
}

/// Info setelah QRIS dihapus: foto galeri sudah hilang, salinan Qristal masih
/// bisa dipulihkan selama [TrashService.retentionLabel], lalu dihapus permanen.
///
/// Mengembalikan `true` bila pengguna memilih membuka halaman Tempat Sampah.
/// Dialog tidak muncul lagi setelah pengguna mencentang "Jangan tampilkan
/// lagi" (atau memanggil [TrashInfoPreference.setHidden]).
Future<bool> showTrashInfoSheet(
  BuildContext context, {
  required int itemCount,
  bool galleryDeleted = true,
  bool forceShow = false,
}) async {
  if (!forceShow && await TrashInfoPreference.isHidden()) return false;
  if (!context.mounted) return false;

  final open = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _TrashInfoSheet(
      itemCount: itemCount,
      galleryDeleted: galleryDeleted,
    ),
  );
  return open == true;
}

class _TrashInfoSheet extends StatefulWidget {
  const _TrashInfoSheet({
    required this.itemCount,
    required this.galleryDeleted,
  });

  final int itemCount;
  final bool galleryDeleted;

  @override
  State<_TrashInfoSheet> createState() => _TrashInfoSheetState();
}

class _TrashInfoSheetState extends State<_TrashInfoSheet> {
  bool _dontShowAgain = false;

  Future<void> _close({required bool openTrash}) async {
    if (_dontShowAgain) {
      await TrashInfoPreference.setHidden(true);
    }
    if (!mounted) return;
    Navigator.of(context).pop(openTrash);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hours = TrashService.retentionLabel;

    return Container(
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
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppTheme.qrAmber.withOpacity(isDark ? 0.18 : 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(Icons.schedule_rounded,
                        size: 21, color: AppTheme.qrAmber),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dipindahkan ke Tempat Sampah',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: AppTheme.inkColor(isDark),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.itemCount} foto · bisa dipulihkan $hours',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.mutedColor(isDark),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                widget.galleryDeleted
                    ? 'Foto asli di galeri ponsel sudah dihapus permanen. '
                        'Salinan Qristal masih tersimpan dan bisa dipulihkan '
                        'selama $hours ke depan.'
                    : 'Salinan Qristal masih tersimpan dan bisa dipulihkan '
                        'selama $hours ke depan.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  color: AppTheme.mutedColor(isDark),
                ),
              ),
              const SizedBox(height: 12),
              _bullet(
                isDark,
                Icons.restore_rounded,
                AppTheme.qrisGreen,
                'Sebelum $hours: pulihkan kapan saja dari Tempat Sampah.',
              ),
              const SizedBox(height: 8),
              _bullet(
                isDark,
                Icons.delete_forever_rounded,
                AppTheme.dangerRed,
                'Setelah $hours: dihapus permanen, tidak bisa dikembalikan.',
              ),
              const SizedBox(height: 8),
              _bullet(
                isDark,
                Icons.photo_library_outlined,
                AppTheme.mutedColor(isDark),
                'Foto di galeri yang sudah terhapus tidak bisa dipulihkan '
                'dari aplikasi.',
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                value: _dontShowAgain,
                onChanged: (v) => setState(() => _dontShowAgain = v ?? false),
                contentPadding: EdgeInsets.zero,
                dense: true,
                visualDensity: VisualDensity.compact,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  'Jangan tampilkan lagi',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.mutedColor(isDark),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              FilledButton.icon(
                onPressed: () => _close(openTrash: true),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text(
                  'Buka Tempat Sampah',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => _close(openTrash: false),
                child: Text(
                  'Nanti saja',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.mutedColor(isDark),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bullet(bool isDark, IconData icon, Color color, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.45,
              fontWeight: FontWeight.w600,
              color: AppTheme.inkColor(isDark),
            ),
          ),
        ),
      ],
    );
  }
}
