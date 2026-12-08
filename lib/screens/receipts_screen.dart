import 'dart:convert';
import '../services/analytics_service.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/transfer_receipt.dart';
import '../services/receipt_scan_service.dart';
import '../theme/app_theme.dart';
import '../widgets/feature_highlight.dart';

/// Daftar bukti transfer hasil OCR on-device.
class ReceiptsScreen extends StatefulWidget {
  const ReceiptsScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ReceiptsScreen()),
    );
  }

  @override
  State<ReceiptsScreen> createState() => _ReceiptsScreenState();
}

class _ReceiptsScreenState extends State<ReceiptsScreen> {
  // Target sorotan panduan fitur.
  final GlobalKey _tourScanKey = GlobalKey();

  final TextEditingController _search = TextEditingController();
  final NumberFormat _money =
      NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  final DateFormat _dateFmt = DateFormat('d MMM yyyy · HH:mm', 'id_ID');

  List<TransferReceipt> _receipts = [];
  bool _loading = true;
  bool _scanning = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowFeatureTour());
  }

  /// Sorotan fitur halaman (sekali per pengguna).
  Future<void> _maybeShowFeatureTour() async {
    if (!mounted) return;
    await FeatureHighlight.showOnce(
      context,
      id: FeatureHighlight.receiptsTour,
      steps: [
        HighlightStep(
          targetKey: _tourScanKey,
          icon: Icons.document_scanner_outlined,
          title: 'Pindai bukti transfer',
          body: 'OCR membaca nominal, bank, dan tanggal dari screenshot. Hasilnya '
              'disimpan di perangkat, tidak diunggah.',
        ),],
    );
  }


  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final items = await ReceiptScanService.load();
    items.sort((a, b) => b.reportDate.compareTo(a.reportDate));
    if (!mounted) return;
    setState(() {
      _receipts = items;
      _loading = false;
    });
  }

  List<TransferReceipt> get _filtered {
    if (_query.trim().isEmpty) return _receipts;
    final q = _query.toLowerCase();
    return _receipts.where((r) {
      return r.bank.toLowerCase().contains(q) ||
          (r.recipient ?? '').toLowerCase().contains(q) ||
          (r.sender ?? '').toLowerCase().contains(q) ||
          r.amount.toString().contains(q);
    }).toList();
  }

  Future<void> _startScan() async {
    if (_scanning) return;
    setState(() => _scanning = true);

    final progress = ValueNotifier<(int, int, int)>((0, 0, 0));
    var cancelled = false;
    final nav = Navigator.of(context, rootNavigator: true);

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ScanProgressDialog(
        progress: progress,
        onCancel: () => cancelled = true,
      ),
    );

    try {
      final skip = await _qrisAssetIds();
      final result = await ReceiptScanService.scanGallery(
        existing: _receipts,
        skipAssetIds: skip,
        onProgress: (p, t, f) => progress.value = (p, t, f),
        isCancelled: () => cancelled,
      );

      if (mounted) nav.pop();
      if (!mounted) return;
      setState(() => _receipts = result.receipts);
      unawaited(AnalyticsService.instance.logReceiptScan(
        found: result.found,
        saved: result.receipts.length,
      ));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(result.found > 0
              ? '🧾 ${result.found} bukti transfer ditemukan dari ${result.processed} screenshot'
              : 'Tidak ada bukti transfer baru di ${result.processed} screenshot'),
        ),
      );
    } catch (e) {
      if (mounted) nav.pop();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('Pemindaian gagal. Coba lagi.'),
        ),
      );
    } finally {
      progress.dispose();
      if (mounted) setState(() => _scanning = false);
    }
  }

  /// Lewati gambar yang sudah dikenali sebagai QRIS.
  Future<Set<String>> _qrisAssetIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('saved_scanned_items_v1');
      if (raw == null || raw.isEmpty) return {};
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => (e as Map<String, dynamic>)['assetId'] as String?)
          .whereType<String>()
          .toSet();
    } catch (_) {
      return {};
    }
  }

  Future<void> _delete(TransferReceipt receipt) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus bukti transfer?',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        content: const Text(
            'Entri dan salinan gambarnya akan dihapus dari Qristal. '
            'Foto asli di galeri tidak terpengaruh.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal')),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.dangerRed,
                foregroundColor: Colors.white),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final updated = await ReceiptScanService.delete(_receipts, receipt);
    if (!mounted) return;
    setState(() => _receipts = updated);
  }

  void _openDetail(TransferReceipt receipt) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final ink = AppTheme.inkColor(isDark);
        final muted = AppTheme.mutedColor(isDark);
        return Container(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.85),
          decoration: BoxDecoration(
            color: AppTheme.cardColor(isDark),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: AppTheme.borderColor(isDark))),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.borderColor(isDark),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(_money.format(receipt.amount),
                    style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: ink)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _badge(receipt.bank, AppTheme.primary),
                    const SizedBox(width: 8),
                    _badge(
                      receipt.success ? 'Berhasil' : 'Tidak berhasil',
                      receipt.success ? AppTheme.primary : AppTheme.dangerRed,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _row('Tanggal', _dateFmt.format(receipt.reportDate), ink, muted),
                if (receipt.sender != null)
                  _row('Pengirim', receipt.sender!, ink, muted),
                if (receipt.recipient != null)
                  _row('Penerima', receipt.recipient!, ink, muted),
                if (receipt.reference != null)
                  _row('Referensi', receipt.reference!, ink, muted),
                const SizedBox(height: 18),
                Text('Teks terbaca',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: muted)),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.subtleBg(isDark),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: SelectableText(
                    receipt.rawText,
                    style: TextStyle(
                        fontSize: 11.5, height: 1.5, color: muted),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _delete(receipt);
                    },
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Hapus dari daftar'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.dangerRed,
                      side: BorderSide(
                          color: AppTheme.dangerRed.withOpacity(0.4)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _badge(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(text,
            style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w800, color: color)),
      );

  Widget _row(String label, String value, Color ink, Color muted) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
              width: 82,
              child: Text(label,
                  style: TextStyle(fontSize: 12.5, color: muted))),
          Expanded(
              child: Text(value,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: ink))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = AppTheme.inkColor(isDark);
    final muted = AppTheme.mutedColor(isDark);
    final filtered = _filtered;
    final total = ReceiptScanService.totalAmount(_receipts);

    return Scaffold(
      backgroundColor: AppTheme.bgColor(isDark),
      appBar: AppBar(
        backgroundColor: AppTheme.bgColor(isDark),
        elevation: 0,
        title: Text('Bukti Transfer',
            style: TextStyle(
                fontSize: 17, fontWeight: FontWeight.w800, color: ink)),
        actions: [
          IconButton(
            key: _tourScanKey,
            tooltip: 'Pindai bukti transfer',
            onPressed: _scanning ? null : _startScan,
            icon: _scanning
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(Icons.document_scanner_outlined, color: ink),
          ),
        ],
      ),
      // Banner adaptif di bawah konten (otomatis hilang untuk PRO).
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  _summaryCard(isDark, ink, muted, total),
                  const SizedBox(height: 12),
                  if (_receipts.isNotEmpty) ...[
                    TextField(
                      controller: _search,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'Cari bank, nama, atau nominal',
                        hintStyle: TextStyle(fontSize: 13, color: muted),
                        prefixIcon: Icon(Icons.search_rounded,
                            size: 19, color: muted),
                        filled: true,
                        fillColor: AppTheme.cardColor(isDark),
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              BorderSide(color: AppTheme.borderColor(isDark)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              BorderSide(color: AppTheme.borderColor(isDark)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_receipts.isEmpty)
                    _emptyState(isDark, ink, muted)
                  else if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                          child: Text('Tidak ada yang cocok dengan pencarian',
                              style: TextStyle(fontSize: 13, color: muted))),
                    )
                  else
                    ...filtered.map((r) => _receiptTile(r, isDark, ink, muted)),
                ],
              ),
            ),
    );
  }

  Widget _summaryCard(bool isDark, Color ink, Color muted, int total) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardColor(isDark),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor(isDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Total bukti transfer',
              style: TextStyle(fontSize: 11.5, color: muted)),
          const SizedBox(height: 2),
          Text(_money.format(total),
              style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: ink,
                  fontFeatures: const [FontFeature.tabularFigures()])),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.receipt_long_rounded, size: 13, color: muted),
              const SizedBox(width: 5),
              Text('${_receipts.length} bukti tersimpan',
                  style: TextStyle(fontSize: 11.5, color: muted)),
              const SizedBox(width: 12),
              Icon(Icons.lock_outline_rounded, size: 13, color: muted),
              const SizedBox(width: 4),
              Flexible(
                child: Text('OCR di perangkat, tanpa upload',
                    style: TextStyle(fontSize: 11.5, color: muted)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _emptyState(bool isDark, Color ink, Color muted) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 34),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.document_scanner_outlined,
                size: 30, color: AppTheme.primary),
          ),
          const SizedBox(height: 14),
          Text('Belum ada bukti transfer',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 6),
          Text(
            'Qristal bisa membaca screenshot bukti transfer dari galeri '
            'dan mencatat nominal serta tanggalnya — semuanya di perangkat.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, height: 1.5, color: muted),
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: _scanning ? null : _startScan,
            icon: const Icon(Icons.document_scanner_outlined, size: 18),
            label: const Text('Pindai Bukti Transfer'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              padding:
                  const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _receiptTile(
      TransferReceipt r, bool isDark, Color ink, Color muted) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppTheme.cardColor(isDark),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppTheme.borderColor(isDark)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: () => _openDetail(r),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: r.image.existsSync()
                      ? Image.file(r.image, fit: BoxFit.cover)
                      : Container(
                          color: AppTheme.subtleBg(isDark),
                          child: Icon(Icons.image_not_supported_outlined,
                              size: 18, color: muted),
                        ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(_money.format(r.amount),
                            style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: ink)),
                        if (!r.success) ...[
                          const SizedBox(width: 6),
                          _badge('Gagal', AppTheme.dangerRed),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        r.bank,
                        if ((r.recipient ?? '').isNotEmpty) r.recipient!,
                        _dateFmt.format(r.reportDate),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: muted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScanProgressDialog extends StatelessWidget {
  const _ScanProgressDialog({required this.progress, required this.onCancel});

  final ValueNotifier<(int, int, int)> progress;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AlertDialog(
      backgroundColor: AppTheme.cardColor(isDark),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text('Membaca bukti transfer',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
      content: ValueListenableBuilder<(int, int, int)>(
        valueListenable: progress,
        builder: (_, value, __) {
          final (processed, total, found) = value;
          final ratio = total > 0 ? processed / total : null;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LinearProgressIndicator(
                value: ratio,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
              ),
              const SizedBox(height: 10),
              Text(
                total > 0
                    ? '$processed / $total screenshot · $found ditemukan'
                    : 'Menyiapkan…',
                style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.mutedColor(isDark),
                    fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          );
        },
      ),
      actions: [
        TextButton(onPressed: onCancel, child: const Text('Hentikan')),
      ],
    );
  }
}
