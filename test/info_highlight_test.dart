import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_check/constants/app_config.dart';
import 'package:qr_check/services/trash_service.dart';
import 'package:qr_check/widgets/info_highlight.dart';

Widget _inAppBar(Widget child) => MaterialApp(
      home: Scaffold(
        appBar: AppBar(actions: [child]),
        body: const SizedBox.shrink(),
      ),
    );

Widget _inBody(Widget child) => MaterialApp(
      home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)),
    );

void main() {
  setUp(() => TrashService.setRetentionHours(AppConfig.trashRetentionHours));

  testWidgets('tombol info compact membuka bottom sheet topik', (tester) async {
    await tester.pumpWidget(_inAppBar(
      InfoHighlightButton(topic: AppInfo.audit(), compact: true),
    ));
    await tester.tap(find.byType(InfoHighlightButton));
    await tester.pumpAndSettle();

    expect(find.text('Cara membaca Audit QRIS'), findsOneWidget);
    expect(find.textContaining('Mencurigakan'), findsOneWidget);
    expect(find.text('Mengerti'), findsOneWidget);

    await tester.tap(find.text('Mengerti'));
    await tester.pumpAndSettle();
    expect(find.text('Cara membaca Audit QRIS'), findsNothing);
  });

  testWidgets('tombol pil menampilkan label dan sheet', (tester) async {
    await tester.pumpWidget(_inAppBar(
      InfoHighlightButton(topic: AppInfo.trash(), label: '24 jam'),
    ));
    expect(find.text('24 jam'), findsOneWidget);

    await tester.tap(find.text('24 jam'));
    await tester.pumpAndSettle();
    expect(find.text('Tentang Tempat Sampah'), findsOneWidget);
  });

  testWidgets('banner highlight di body bisa diketuk', (tester) async {
    await tester.pumpWidget(_inBody(
      InfoHighlightBanner(
        topic: AppInfo.report(),
        label: '3 item · bisa dipulihkan 24 jam',
        trailing: 'Detail',
      ),
    ));
    expect(find.text('Detail'), findsOneWidget);

    await tester.tap(find.byType(InfoHighlightBanner));
    await tester.pumpAndSettle();
    expect(find.text('Laporan QRIS (PRO)'), findsOneWidget);
  });

  testWidgets('sheet tidak overflow di layar kecil', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_inAppBar(
      InfoHighlightButton(topic: AppInfo.home(), compact: true),
    ));
    await tester.tap(find.byType(InfoHighlightButton));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Cara kerja Qristal'), findsOneWidget);
  });

  group('AppInfo mengikuti konfigurasi', () {
    test('topik Tempat Sampah memakai masa simpan dari config', () {
      TrashService.setRetentionHours(8);
      final topic = AppInfo.trash();
      expect(topic.points.first, contains('8 jam'));
      expect(topic.footer, contains('8 jam'));
    });

    test('topik beranda memakai kuota harian dari feature flag', () {
      final topic = AppInfo.home();
      expect(topic.points.first, contains('foto/hari'));
      expect(topic.summary.toLowerCase(), contains('perangkat'));
    });
  });
}
