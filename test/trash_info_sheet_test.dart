import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_check/constants/app_config.dart';
import 'package:qr_check/services/trash_service.dart';
import 'package:qr_check/widgets/trash_info_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _host(Future<void> Function(BuildContext) onPressed) {
  return MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (ctx) => Center(
          child: TextButton(
            onPressed: () => onPressed(ctx),
            child: const Text('hapus'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TrashService.setRetentionHours(AppConfig.trashRetentionHours);
  });

  testWidgets('menampilkan info hapus permanen dengan masa simpan dari config',
      (tester) async {
    TrashService.setRetentionHours(6);
    await tester.pumpWidget(_host((ctx) async {
      await showTrashInfoSheet(ctx, itemCount: 3, forceShow: true);
    }));
    await tester.tap(find.text('hapus'));
    await tester.pumpAndSettle();

    expect(find.text('Dipindahkan ke Tempat Sampah'), findsOneWidget);
    expect(find.textContaining('6 jam'), findsWidgets);
    expect(find.textContaining('dihapus permanen'), findsWidgets);
    expect(find.text('Buka Tempat Sampah'), findsOneWidget);
  });

  testWidgets('"Buka Tempat Sampah" mengembalikan true', (tester) async {
    bool? result;
    await tester.pumpWidget(_host((ctx) async {
      result = await showTrashInfoSheet(ctx, itemCount: 1, forceShow: true);
    }));
    await tester.tap(find.text('hapus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buka Tempat Sampah'));
    await tester.pumpAndSettle();

    expect(result, isTrue);
  });

  testWidgets('"Nanti saja" mengembalikan false', (tester) async {
    bool? result;
    await tester.pumpWidget(_host((ctx) async {
      result = await showTrashInfoSheet(ctx, itemCount: 1, forceShow: true);
    }));
    await tester.tap(find.text('hapus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nanti saja'));
    await tester.pumpAndSettle();

    expect(result, isFalse);
  });

  testWidgets('"Jangan tampilkan lagi" menyimpan preferensi', (tester) async {
    await tester.pumpWidget(_host((ctx) async {
      await showTrashInfoSheet(ctx, itemCount: 1, forceShow: true);
    }));
    await tester.tap(find.text('hapus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jangan tampilkan lagi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nanti saja'));
    await tester.pumpAndSettle();

    expect(await TrashInfoPreference.isHidden(), isTrue);
    // Panggilan berikutnya tidak lagi menampilkan sheet.
    final shown = await showTrashInfoSheet(tester.element(find.text('hapus')),
        itemCount: 1);
    expect(shown, isFalse);
  });
}
