import 'dart:io';

/// Satu bukti transfer yang berhasil dikenali dari screenshot.
class TransferReceipt {
  final String id;
  final String? assetId;
  final File image;

  /// Nominal dalam rupiah (tanpa desimal).
  final int amount;

  /// Tanggal transaksi hasil pembacaan OCR (null bila tidak terbaca).
  final DateTime? date;

  /// Nama bank / e-wallet, mis. "BCA", "GoPay".
  final String bank;
  final String? sender;
  final String? recipient;
  final String? reference;

  /// true bila teks menunjukkan transaksi berhasil.
  final bool success;

  /// Teks mentah OCR, disimpan agar pengguna bisa memeriksa ulang.
  final String rawText;
  final DateTime scannedAt;

  TransferReceipt({
    required this.id,
    required this.assetId,
    required this.image,
    required this.amount,
    required this.date,
    required this.bank,
    required this.sender,
    required this.recipient,
    required this.reference,
    required this.success,
    required this.rawText,
    required this.scannedAt,
  });

  /// Tanggal yang dipakai untuk pengelompokan laporan.
  DateTime get reportDate => date ?? scannedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'assetId': assetId,
        'imagePath': image.path,
        'amount': amount,
        'date': date?.toIso8601String(),
        'bank': bank,
        'sender': sender,
        'recipient': recipient,
        'reference': reference,
        'success': success,
        'rawText': rawText,
        'scannedAt': scannedAt.toIso8601String(),
      };

  factory TransferReceipt.fromJson(Map<String, dynamic> json) {
    return TransferReceipt(
      id: json['id'] as String,
      assetId: json['assetId'] as String?,
      image: File(json['imagePath'] as String? ?? ''),
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      date: json['date'] != null ? DateTime.tryParse(json['date'] as String) : null,
      bank: json['bank'] as String? ?? 'Lainnya',
      sender: json['sender'] as String?,
      recipient: json['recipient'] as String?,
      reference: json['reference'] as String?,
      success: json['success'] as bool? ?? true,
      rawText: json['rawText'] as String? ?? '',
      scannedAt:
          DateTime.tryParse(json['scannedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
