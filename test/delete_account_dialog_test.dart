import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_check/widgets/delete_account_dialog.dart';

Widget _host(void Function(BuildContext) onPressed) {
  return MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (ctx) => Center(
          child: TextButton(
            onPressed: () => onPressed(ctx),
            child: const Text('buka'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('tidak overflow saat keyboard terbuka di layar kecil',
      (tester) async {
    // Layar sempit + keyboard 260px: kondisi yang memicu "RenderFlex
    // overflowed" pada dialog non-scrollable.
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1.0;
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host((ctx) {
      showDeleteAccountConfirmDialog(ctx, isGuest: true);
    }));
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Hapus akun tamu & data?'), findsOneWidget);
    // Baris aksi tetap ada dan tidak menimpa field.
    expect(find.text('Batal'), findsOneWidget);
    expect(find.text('Hapus'), findsOneWidget);
  });

  testWidgets('konfirmasi salah memberi error inline, teks benar menutup dialog',
      (tester) async {
    bool? result;
    await tester.pumpWidget(_host((ctx) async {
      result = await showDeleteAccountConfirmDialog(ctx, isGuest: false);
    }));
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'hapus akun');
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();

    expect(result, isNull, reason: 'dialog belum boleh tertutup');
    expect(find.textContaining('huruf besar'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'hapus');
    await tester.pumpAndSettle();
    expect(find.textContaining('huruf besar'), findsNothing,
        reason: 'error hilang saat pengguna mengetik ulang');

    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });
}
