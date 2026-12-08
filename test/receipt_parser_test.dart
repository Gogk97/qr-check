import 'package:flutter_test/flutter_test.dart';
import 'dart:io';

import 'package:qr_check/models/transfer_receipt.dart';
import 'package:qr_check/services/receipt_parser.dart';
import 'package:qr_check/services/receipt_scan_service.dart';

void main() {
  group('ReceiptParser — bukti transfer nyata', () {
    test('BCA mobile: nominal, tanggal, pengirim, penerima, referensi', () {
      const text = '''
Transaksi Berhasil
Transfer ke BCA
Tanggal 20 Nov 2026 14:32:10
Dari
YUDI BAIDILLAH
Ke
PT TOKOPEDIA
Nominal
Rp 100.000
Total
Rp 100.000
No. Referensi 20261120143210
''';
      final r = ReceiptParser.parse(text);
      expect(r, isNotNull);
      expect(r!.amount, 100000);
      expect(r.bank, 'BCA');
      expect(r.sender, 'YUDI BAIDILLAH');
      expect(r.recipient, 'PT TOKOPEDIA');
      expect(r.reference, '20261120143210');
      expect(r.success, isTrue);
      expect(r.date?.year, 2026);
      expect(r.date?.month, 11);
      expect(r.date?.day, 20);
      expect(r.date?.hour, 14);
      expect(r.date?.minute, 32);
    });

    test('GoPay: nominal menempel tanpa spasi', () {
      const text = '''
GoPay
Pembayaran Berhasil
Rp50.000
Ke Warung Bu Sri
20 November 2026, 08:15
ID Transaksi GP-882193
''';
      final r = ReceiptParser.parse(text);
      expect(r, isNotNull);
      expect(r!.amount, 50000);
      expect(r.bank, 'GoPay');
      expect(r.reference, 'GP-882193');
      expect(r.date?.day, 20);
    });

    test('DANA: tanggal numerik dan penerima satu baris', () {
      const text = '''
Transaksi Berhasil
DANA
Rp 25.000
Penerima: ANDI
Tanggal: 18/11/2026
''';
      final r = ReceiptParser.parse(text);
      expect(r!.amount, 25000);
      expect(r.bank, 'DANA');
      expect(r.recipient, 'ANDI');
      expect(r.date, DateTime(2026, 11, 18));
    });

    test('ShopeePay: baris berlabel Total diprioritaskan', () {
      const text = '''
Pembayaran Berhasil
ShopeePay
Biaya admin Rp 1.000
Total Rp 12.500
Merchant: Toko Makmur
20/11/2026 19:04
''';
      final r = ReceiptParser.parse(text);
      expect(r!.amount, 12500, reason: 'harus ambil baris Total, bukan biaya admin');
      expect(r.bank, 'ShopeePay');
    });

    test('transfer gagal tetap dikenali tapi ditandai tidak sukses', () {
      const text = '''
Transfer Gagal
Rp 50.000
Ke BUDI
20/11/2026
''';
      final r = ReceiptParser.parse(text);
      expect(r, isNotNull);
      expect(r!.success, isFalse);
      expect(r.amount, 50000);
    });

    test('nominal ribuan tidak terpotong desimal', () {
      const text = '''
Transfer Berhasil
Rp 5.000
20/11/2026
''';
      expect(ReceiptParser.parse(text)!.amount, 5000);
    });

    test('nominal dengan desimal ,00 dibaca benar', () {
      const text = '''
Transaksi Berhasil
Total Rp 1.250.000,00
20/11/2026
''';
      expect(ReceiptParser.parse(text)!.amount, 1250000);
    });

    test('teks bukan bukti transfer ditolak', () {
      const text = '''
Resep Kue Lapis
Bahan: tepung 500 gram, gula 250 gram
''';
      expect(ReceiptParser.parse(text), isNull);
    });

    test('bukti transfer tanpa nominal ditolak', () {
      const text = '''
Transfer Berhasil
Ke BUDI
''';
      expect(ReceiptParser.parse(text), isNull);
    });

    test('teks kosong ditolak', () {
      expect(ReceiptParser.parse(''), isNull);
      expect(ReceiptParser.parse('   \n  '), isNull);
    });
  });

  group('TransferReceipt', () {
    TransferReceipt sample({required int amount, required bool success}) {
      return TransferReceipt(
        id: 'r1',
        assetId: 'asset-1',
        image: File('/tmp/r1.png'),
        amount: amount,
        date: DateTime(2026, 11, 20, 14, 32),
        bank: 'BCA',
        sender: 'YUDI',
        recipient: 'TOKOPEDIA',
        reference: 'REF123',
        success: success,
        rawText: 'Transaksi Berhasil',
        scannedAt: DateTime(2026, 11, 26),
      );
    }

    test('JSON bolak-balik mempertahankan semua field', () {
      final original = sample(amount: 100000, success: true);
      final restored = TransferReceipt.fromJson(original.toJson());
      expect(restored.amount, 100000);
      expect(restored.bank, 'BCA');
      expect(restored.recipient, 'TOKOPEDIA');
      expect(restored.date, DateTime(2026, 11, 20, 14, 32));
      expect(restored.success, isTrue);
    });

    test('reportDate memakai tanggal transaksi bila ada', () {
      expect(sample(amount: 1, success: true).reportDate, DateTime(2026, 11, 20, 14, 32));
    });

    test('totalAmount hanya menjumlah yang berhasil', () {
      final list = [
        sample(amount: 50000, success: true),
        sample(amount: 25000, success: true),
        sample(amount: 999999, success: false),
      ];
      expect(ReceiptScanService.totalAmount(list), 75000);
    });
  });
}
