import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_check/widgets/feature_highlight.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final keyA = GlobalKey();
  final keyB = GlobalKey();

  Widget host(Future<void> Function(BuildContext) start) {
    return MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Column(
            children: [
              ElevatedButton(key: keyA, onPressed: () {}, child: const Text('target A')),
              ElevatedButton(key: keyB, onPressed: () {}, child: const Text('target B')),
              TextButton(
                onPressed: () => start(ctx),
                child: const Text('mulai'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<HighlightStep> steps() => [
        HighlightStep(targetKey: keyA, title: 'Judul Satu', body: 'Isi satu'),
        HighlightStep(targetKey: keyB, title: 'Judul Dua', body: 'Isi dua'),
      ];

  testWidgets('menyorot target dan berpindah antar langkah', (tester) async {
    await tester.pumpWidget(host((ctx) => FeatureHighlight.show(ctx, steps: steps())));
    await tester.tap(find.text('mulai'));
    await tester.pumpAndSettle();

    expect(find.text('Judul Satu'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('Lewati'), findsOneWidget);

    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    expect(find.text('Judul Dua'), findsOneWidget);
    expect(find.text('2/2'), findsOneWidget);

    await tester.tap(find.text('Selesai'));
    await tester.pumpAndSettle();
    expect(find.text('Judul Dua'), findsNothing);
  });

  testWidgets('"Lewati" menutup panduan', (tester) async {
    await tester.pumpWidget(host((ctx) => FeatureHighlight.show(ctx, steps: steps())));
    await tester.tap(find.text('mulai'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();

    expect(find.text('Judul Satu'), findsNothing);
    expect(find.text('Judul Dua'), findsNothing);
  });

  testWidgets('showOnce hanya tampil sekali lalu menandai sudah dilihat',
      (tester) async {
    await tester.pumpWidget(host(
      (ctx) => FeatureHighlight.showOnce(ctx, id: 'demo', steps: steps()),
    ));
    await tester.tap(find.text('mulai'));
    await tester.pumpAndSettle();
    expect(find.text('Judul Satu'), findsOneWidget);

    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();

    expect(await FeatureHighlight.hasSeen('demo'), isTrue);

    // Panggilan kedua tidak memunculkan overlay.
    await tester.tap(find.text('mulai'));
    await tester.pumpAndSettle();
    expect(find.text('Judul Satu'), findsNothing);
  });

  test('resetAll menghapus penanda semua panduan', () async {
    await FeatureHighlight.markSeen(FeatureHighlight.homeTour);
    await FeatureHighlight.markSeen(FeatureHighlight.trashTour);
    expect(await FeatureHighlight.hasSeen(FeatureHighlight.homeTour), isTrue);

    await FeatureHighlight.resetAll();

    expect(await FeatureHighlight.hasSeen(FeatureHighlight.homeTour), isFalse);
    expect(await FeatureHighlight.hasSeen(FeatureHighlight.trashTour), isFalse);
  });
}
