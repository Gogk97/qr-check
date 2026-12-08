import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/analytics_service.dart';
import '../theme/app_theme.dart';

/// Satu langkah sorotan: bagian UI mana yang disorot + teks penjelasannya.
class HighlightStep {
  const HighlightStep({
    required this.targetKey,
    required this.title,
    required this.body,
    this.icon = Icons.lightbulb_outline_rounded,
  });

  /// Key yang dipasang pada widget yang ingin disorot.
  final GlobalKey targetKey;
  final String title;
  final String body;
  final IconData icon;
}

/// Sorotan (coach-mark) bertahap di atas halaman: area gelap + "lubang" pada
/// widget target + kartu penjelasan dengan panah.
///
/// Dipakai sekali per halaman (`showOnce`) dan bisa diputar ulang dari menu
/// Profil (`resetAll`).
class FeatureHighlight {
  FeatureHighlight._();

  static const String _prefix = 'feature_highlight_seen_v1_';

  static const String loginTour = 'login';
  static const String homeTour = 'home';
  static const String trashTour = 'trash';
  static const String auditTour = 'audit';
  static const String favoritesTour = 'favorites';
  static const String reportTour = 'report';
  static const String backupTour = 'backup';
  static const String receiptsTour = 'receipts';

  static Future<bool> hasSeen(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool('$_prefix$id') ?? false;
    } catch (_) {
      // Penyimpanan tidak tersedia: anggap belum pernah melihat.
      return false;
    }
  }

  static Future<void> markSeen(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('$_prefix$id', true);
    } catch (_) {
      // Gagal menyimpan penanda bukan alasan menggagalkan alur pengguna.
    }
  }

  /// Hapus semua penanda supaya panduan bisa diputar lagi.
  static Future<void> resetAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in prefs.getKeys().where((k) => k.startsWith(_prefix))) {
        await prefs.remove(key);
      }
    } catch (_) {}
  }

  /// Tampilkan panduan hanya bila pengguna belum pernah melihatnya.
  static Future<void> showOnce(
    BuildContext context, {
    required String id,
    required List<HighlightStep> steps,
    bool force = false,
  }) async {
    if (steps.isEmpty) return;
    if (!force && await hasSeen(id)) return;
    if (!context.mounted) return;
    unawaited(AnalyticsService.instance.logTour('start', id));
    final completed = await show(context, steps: steps);
    unawaited(AnalyticsService.instance.logTour(
      completed ? 'complete' : 'skip',
      id,
    ));
    await markSeen(id);
  }

  /// Tampilkan sekarang juga (dipakai untuk "Putar ulang panduan").
  static Future<bool> show(
    BuildContext context, {
    required List<HighlightStep> steps,
  }) async {
    if (steps.isEmpty || !context.mounted) return true;
    final overlay = Overlay.of(context, rootOverlay: true);
    final done = Completer<bool>();
    late OverlayEntry entry;

    entry = OverlayEntry(
      builder: (_) => _HighlightTour(
        steps: steps,
        onDone: (completed) {
          if (entry.mounted) entry.remove();
          if (!done.isCompleted) done.complete(completed);
        },
      ),
    );
    overlay.insert(entry);
    return done.future;
  }
}

class _HighlightTour extends StatefulWidget {
  const _HighlightTour({required this.steps, required this.onDone});

  final List<HighlightStep> steps;
  final void Function(bool completed) onDone;

  @override
  State<_HighlightTour> createState() => _HighlightTourState();
}

class _HighlightTourState extends State<_HighlightTour> {
  int _index = 0;

  HighlightStep get _step => widget.steps[_index];

  bool get _isLast => _index >= widget.steps.length - 1;

  /// Posisi target di layar; `null` bila widget sudah tidak ada.
  Rect? _targetRect(HighlightStep step) {
    final box = step.targetKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return null;
    final offset = box.localToGlobal(Offset.zero);
    if (box.size.isEmpty) return null;
    return offset & box.size;
  }

  void _next() {
    if (_isLast) {
      widget.onDone(true);
      return;
    }
    setState(() => _index++);
  }

  @override
  Widget build(BuildContext context) {
    final rect = _targetRect(_step);

    // Target hilang (halaman berganti / list kosong): lanjut otomatis.
    if (rect == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _next();
      });
      return const SizedBox.shrink();
    }

    final mq = MediaQuery.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hole = rect.inflate(6);

    final cardWidth = (mq.size.width - 40).clamp(220.0, 340.0);
    final spaceBelow = mq.size.height - hole.bottom;
    final spaceAbove = hole.top - mq.padding.top;
    final placeBelow = spaceBelow >= 190 || spaceAbove < 190;
    final top = placeBelow
        ? (hole.bottom + 14).clamp(0.0, mq.size.height - 120)
        : (hole.top - 14).clamp(mq.padding.top + 12, mq.size.height - 120);
    final left = (hole.center.dx - cardWidth / 2)
        .clamp(12.0, (mq.size.width - cardWidth - 12).clamp(12.0, double.infinity));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onDone(false);
      },
      child: Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _next,
                child: CustomPaint(
                  painter: _SpotlightPainter(hole: hole, isDark: isDark),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: hole,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.qrAmber, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.qrAmber.withOpacity(0.35),
                        blurRadius: 18,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: left,
              top: top,
              width: cardWidth,
              child: _callout(isDark, placeBelow: placeBelow, hole: hole),
            ),
          ],
        ),
      ),
    );
  }

  Widget _callout(bool isDark, {required bool placeBelow, required Rect hole}) {
    final pointer = CustomPaint(
      size: const Size(18, 9),
      painter: _PointerPainter(
        color: AppTheme.cardColor(isDark),
        pointingUp: placeBelow,
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (placeBelow) Align(alignment: Alignment.center, child: pointer),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          decoration: BoxDecoration(
            color: AppTheme.cardColor(isDark),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.qrAmber.withOpacity(0.55)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.22),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(_step.icon, size: 16, color: AppTheme.qrAmber),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _step.title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.inkColor(isDark),
                      ),
                    ),
                  ),
                  Text(
                    '${_index + 1}/${widget.steps.length}',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.mutedColor(isDark),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _step.body,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.5,
                  color: AppTheme.mutedColor(isDark),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  TextButton(
                    onPressed: () => widget.onDone(false),
                    style: TextButton.styleFrom(
                      minimumSize: Size.zero,
                      padding:
                          const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Lewati',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.mutedColor(isDark),
                      ),
                    ),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _next,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text(
                      _isLast ? 'Selesai' : 'Lanjut',
                      style: const TextStyle(
                          fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (!placeBelow) Align(alignment: Alignment.center, child: pointer),
      ],
    );
  }
}

/// Latar gelap dengan lubang (spotlight) pada area target.
class _SpotlightPainter extends CustomPainter {
  _SpotlightPainter({required this.hole, required this.isDark});

  final Rect hole;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    final cutout = Path()
      ..addRRect(RRect.fromRectAndRadius(hole, const Radius.circular(14)));
    final scrim = Path.combine(PathOperation.difference, full, cutout);

    canvas.drawPath(
      scrim,
      Paint()..color = Colors.black.withOpacity(isDark ? 0.72 : 0.62),
    );
  }

  @override
  bool shouldRepaint(_SpotlightPainter oldDelegate) =>
      oldDelegate.hole != hole || oldDelegate.isDark != isDark;
}

/// Panah kecil yang menghubungkan kartu penjelasan ke area target.
class _PointerPainter extends CustomPainter {
  _PointerPainter({required this.color, required this.pointingUp});

  final Color color;
  final bool pointingUp;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    if (pointingUp) {
      path
        ..moveTo(size.width / 2, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height);
    } else {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width / 2, size.height);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PointerPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.pointingUp != pointingUp;
}
