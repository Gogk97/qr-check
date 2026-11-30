import 'dart:convert';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/transfer_receipt.dart';
import 'gallery_permission_service.dart';
import 'image_storage_service.dart';
import 'receipt_parser.dart';

/// Hasil satu kali pemindaian bukti transfer.
class ReceiptScanResult {
  final int processed;
  final int found;
  final bool cancelled;
  final List<TransferReceipt> receipts;

  const ReceiptScanResult({
    required this.processed,
    required this.found,
    required this.cancelled,
    required this.receipts,
  });
}

/// Membaca screenshot bukti transfer dari galeri memakai OCR on-device.
///
/// Tidak ada gambar yang dikirim ke server: ML Kit berjalan sepenuhnya lokal.
class ReceiptScanService {
  ReceiptScanService._();

  static const String _receiptsKey = 'saved_transfer_receipts_v1';
  static const String _seenKey = 'receipt_scan_seen_v1';
  static const int _maxSeen = 8000;

  // ── Penyimpanan ───────────────────────────────────────────────────────────

  static Future<List<TransferReceipt>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_receiptsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      final receipts = list
          .map((e) => TransferReceipt.fromJson(e as Map<String, dynamic>))
          .toList();
      // Buang entri yang gambarnya sudah tidak ada.
      return receipts.where((r) => r.image.existsSync()).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(List<TransferReceipt> receipts) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _receiptsKey,
      jsonEncode(receipts.map((e) => e.toJson()).toList()),
    );
  }

  static Future<Set<String>> _loadSeen() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_seenKey) ?? const []).toSet();
  }

  static Future<void> _saveSeen(Set<String> seen) async {
    final prefs = await SharedPreferences.getInstance();
    final list = seen.toList();
    await prefs.setStringList(
      _seenKey,
      list.length > _maxSeen ? list.sublist(list.length - _maxSeen) : list,
    );
  }

  /// Hapus satu bukti transfer beserta file gambarnya.
  static Future<List<TransferReceipt>> delete(
    List<TransferReceipt> all,
    TransferReceipt target,
  ) async {
    final remaining = all.where((r) => r.id != target.id).toList();
    try {
      if (target.image.existsSync()) await target.image.delete();
    } catch (_) {}
    await save(remaining);
    return remaining;
  }

  // ── Pemindaian ────────────────────────────────────────────────────────────

  /// Pindai galeri untuk bukti transfer.
  ///
  /// [onlyScreenshots] membatasi ke berkas bernama "screenshot" — jauh lebih
  /// cepat dan mencakup mayoritas bukti transfer.
  static Future<ReceiptScanResult> scanGallery({
    required List<TransferReceipt> existing,
    Set<String> skipAssetIds = const {},
    bool onlyScreenshots = true,
    void Function(int processed, int total, int found)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final album = await GalleryPermissionService.resolveAllAlbum();
    if (album == null) {
      return ReceiptScanResult(
        processed: 0,
        found: 0,
        cancelled: false,
        receipts: existing,
      );
    }

    final total = await album.assetCountAsync;
    final entities = await album.getAssetListRange(start: 0, end: total);

    final seen = await _loadSeen();
    final knownIds = existing.map((e) => e.assetId).whereType<String>().toSet();

    final candidates = entities.where((entity) {
      if (seen.contains(entity.id) || knownIds.contains(entity.id)) return false;
      if (skipAssetIds.contains(entity.id)) return false;
      if (!onlyScreenshots) return true;
      final title = (entity.title ?? '').toLowerCase();
      return title.contains('screenshot') || title.contains('screen_shot');
    }).toList();

    final results = <TransferReceipt>[...existing];
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    var processed = 0;
    var found = 0;
    var cancelled = false;

    try {
      for (final entity in candidates) {
        if (isCancelled?.call() ?? false) {
          cancelled = true;
          break;
        }
        processed++;
        try {
          final file = await entity.file;
          if (file != null) {
            final input = InputImage.fromFilePath(file.path);
            final recognized = await recognizer.processImage(input);
            final draft = ReceiptParser.parse(recognized.text);
            if (draft != null) {
              final savedFile = await ImageStorageService.saveOptimized(file);
              results.insert(
                0,
                TransferReceipt(
                  id: 'receipt_${DateTime.now().microsecondsSinceEpoch}',
                  assetId: entity.id,
                  image: savedFile,
                  amount: draft.amount,
                  date: draft.date ?? entity.createDateTime,
                  bank: draft.bank,
                  sender: draft.sender,
                  recipient: draft.recipient,
                  reference: draft.reference,
                  success: draft.success,
                  rawText: recognized.text,
                  scannedAt: DateTime.now(),
                ),
              );
              found++;
            }
          }
        } catch (_) {
          // Satu gambar gagal dibaca tidak boleh menghentikan pemindaian.
        }
        seen.add(entity.id);
        onProgress?.call(processed, candidates.length, found);
      }
    } finally {
      await recognizer.close();
      await _saveSeen(seen);
      await save(results);
    }

    return ReceiptScanResult(
      processed: processed,
      found: found,
      cancelled: cancelled,
      receipts: results,
    );
  }

  /// Total nominal dari bukti transfer yang berhasil.
  static int totalAmount(List<TransferReceipt> receipts) => receipts
      .where((r) => r.success)
      .fold(0, (sum, r) => sum + r.amount);
}
