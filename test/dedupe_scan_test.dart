import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:qr_check/models/scanned_item.dart';

ScannedItem _item({required String id, String? assetId}) {
  return ScannedItem(
    id: id,
    file: File('/tmp/$id.png'),
    fileName: '$id.png',
    assetId: assetId,
    fileSize: 1024,
    addedAt: DateTime(2026, 11, 26),
    hasQR: true,
    isQRIS: true,
  );
}

void main() {
  group('dedupeByAssetId', () {
    test('membuang entri dengan assetId sama (hasil scan ganda)', () {
      final items = [
        _item(id: 'a1', assetId: 'asset-1'),
        _item(id: 'a2', assetId: 'asset-2'),
        _item(id: 'a3', assetId: 'asset-1'), // duplikat
        _item(id: 'a4', assetId: 'asset-2'), // duplikat
      ];
      final result = dedupeByAssetId(items);
      expect(result.length, 2);
      expect(result.map((e) => e.assetId), ['asset-1', 'asset-2']);
      // Entri pertama dipertahankan, bukan yang terakhir.
      expect(result.first.id, 'a1');
    });

    test('tidak menyentuh entri tanpa assetId (hasil share intent)', () {
      final items = [
        _item(id: 's1'),
        _item(id: 's2'),
        _item(id: 'a1', assetId: 'asset-1'),
      ];
      final result = dedupeByAssetId(items);
      expect(result.length, 3);
    });

    test('assetId kosong dianggap bukan duplikat', () {
      final items = [
        _item(id: 'e1', assetId: ''),
        _item(id: 'e2', assetId: ''),
      ];
      expect(dedupeByAssetId(items).length, 2);
    });

    test('daftar kosong tetap kosong', () {
      expect(dedupeByAssetId([]).length, 0);
    });
  });
}
