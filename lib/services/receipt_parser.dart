/// Parser teks OCR bukti transfer (fungsi murni, mudah diuji).
///
/// Dirancang untuk screenshot umum di Indonesia: BCA mobile, Mandiri Livin',
/// BRImo, BNI, GoPay, OVO, DANA, ShopeePay, LinkAja, dan QRIS.
library;

class ReceiptDraft {
  final int amount;
  final DateTime? date;
  final String bank;
  final String? sender;
  final String? recipient;
  final String? reference;
  final bool success;

  const ReceiptDraft({
    required this.amount,
    required this.date,
    required this.bank,
    required this.sender,
    required this.recipient,
    required this.reference,
    required this.success,
  });
}

class ReceiptParser {
  ReceiptParser._();

  /// Kata kunci yang menandakan gambar ini memang bukti transaksi.
  static const List<String> _receiptMarkers = [
    'TRANSFER',
    'BERHASIL',
    'SUKSES',
    'PEMBAYARAN',
    'TRANSAKSI',
    'TOP UP',
    'TOPUP',
    'TARIK TUNAI',
    'KIRIM UANG',
    'BUKTI',
    'NOMINAL',
    'JUMLAH',
  ];

  /// Peta bank/e-wallet → kata kunci yang muncul di screenshot.
  static const Map<String, List<String>> _bankKeywords = {
    'BCA': ['BCA', 'BANK CENTRAL ASIA', 'BLU BY BCA'],
    'Mandiri': ['MANDIRI', 'LIVIN'],
    'BNI': ['BNI', 'WONDER'],
    'BRI': ['BRI', 'BRIMO'],
    'BSI': ['BSI', 'BANK SYARIAH INDONESIA'],
    'CIMB': ['CIMB', 'OCTO'],
    'Permata': ['PERMATA'],
    'Danamon': ['DANAMON'],
    'BTN': ['BTN'],
    'Jago': ['JAGO'],
    'SeaBank': ['SEABANK'],
    'GoPay': ['GOPAY', 'GO-PAY', 'GOJEK'],
    'OVO': ['OVO'],
    'DANA': ['DANA'],
    'ShopeePay': ['SHOPEEPAY', 'SHOPEE PAY', 'SPAY'],
    'LinkAja': ['LINKAJA'],
    'Flip': ['FLIP'],
    'QRIS': ['QRIS'],
  };

  static const Map<String, int> _months = {
    'JAN': 1, 'JANUARI': 1, 'JANUARY': 1,
    'FEB': 2, 'FEBRUARI': 2, 'FEBRUARY': 2,
    'MAR': 3, 'MARET': 3, 'MARCH': 3,
    'APR': 4, 'APRIL': 4,
    'MEI': 5, 'MAY': 5,
    'JUN': 6, 'JUNI': 6, 'JUNE': 6,
    'JUL': 7, 'JULI': 7, 'JULY': 7,
    'AGU': 8, 'AGT': 8, 'AGUSTUS': 8, 'AUG': 8, 'AUGUST': 8,
    'SEP': 9, 'SEPT': 9, 'SEPTEMBER': 9,
    'OKT': 10, 'OKTOBER': 10, 'OCT': 10, 'OCTOBER': 10,
    'NOV': 11, 'NOVEMBER': 11,
    'DES': 12, 'DESEMBER': 12, 'DEC': 12, 'DECEMBER': 12,
  };

  /// Kembalikan null bila teks tidak terlihat seperti bukti transfer.
  static ReceiptDraft? parse(String rawText) {
    final text = _normalize(rawText);
    if (text.isEmpty) return null;

    final upper = text.toUpperCase();
    final looksLikeReceipt = _receiptMarkers.any(upper.contains);
    if (!looksLikeReceipt) return null;

    final amount = _extractAmount(text);
    if (amount == null) return null;

    return ReceiptDraft(
      amount: amount,
      date: _extractDate(text),
      bank: _extractBank(upper),
      sender: _extractParty(text, const ['PENGIRIM', 'DARI', 'NAMA PENGIRIM', 'SUMBER DANA']),
      recipient: _extractParty(
          text, const ['PENERIMA', 'NAMA PENERIMA', 'KE', 'TUJUAN', 'KEPADA']),
      reference: _extractReference(text),
      success: _isSuccess(upper),
    );
  }

  // ── Normalisasi ───────────────────────────────────────────────────────────

  static String _normalize(String input) {
    return input
        .replaceAll('\u00a0', ' ')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAll(RegExp(r'\r\n?'), '\n')
        .trim();
  }

  // ── Nominal ───────────────────────────────────────────────────────────────

  static final RegExp _amountRegex =
      RegExp(r'(?:RP|IDR)?\s*([0-9]{1,3}(?:[.,][0-9]{3})*(?:[.,][0-9]{2})?)',
          caseSensitive: false);

  static int? _extractAmount(String text) {
    final lines = text.split('\n');

    // 1) Baris berlabel lebih dipercaya (Total/Nominal/Jumlah).
    for (final line in lines) {
      final upper = line.toUpperCase();
      final labelled = upper.contains('TOTAL') ||
          upper.contains('NOMINAL') ||
          upper.contains('JUMLAH') ||
          upper.contains('SEBESAR') ||
          upper.contains('BAYAR');
      if (!labelled) continue;
      final parsed = _amountsIn(line);
      if (parsed.isNotEmpty) return parsed.reduce((a, b) => a > b ? a : b);
    }

    // 2) Semua nominal yang mengandung "Rp" — ambil yang terbesar.
    final withCurrency = <int>[];
    for (final line in lines) {
      if (!line.toUpperCase().contains('RP')) continue;
      withCurrency.addAll(_amountsIn(line));
    }
    if (withCurrency.isNotEmpty) {
      return withCurrency.reduce((a, b) => a > b ? a : b);
    }

    // 3) Fallback: angka besar tanpa label (mis. "50.000").
    final all = _amountsIn(text);
    if (all.isEmpty) return null;
    return all.reduce((a, b) => a > b ? a : b);
  }

  static List<int> _amountsIn(String chunk) {
    final out = <int>[];
    for (final m in _amountRegex.allMatches(chunk)) {
      final token = m.group(1);
      if (token == null) continue;
      final value = _toRupiah(token);
      if (value != null) out.add(value);
    }
    return out;
  }

  static int? _toRupiah(String token) {
    var t = token.trim();
    // Buang desimal ",00" / ".00" di akhir.
    t = t.replaceAll(RegExp(r'[.,][0-9]{2}$'), '');
    t = t.replaceAll(RegExp(r'[.,]'), '');
    final value = int.tryParse(t);
    if (value == null) return null;
    if (value < 1000 || value > 1000000000000) return null;
    return value;
  }

  // ── Tanggal ───────────────────────────────────────────────────────────────

  static final RegExp _dateTextRegex =
      RegExp(r'(\d{1,2})\s+([A-Za-z]{3,9})\s+(\d{4})');
  static final RegExp _dateNumericRegex =
      RegExp(r'(\d{1,2})[/-](\d{1,2})[/-](\d{4})');
  static final RegExp _dateIsoRegex = RegExp(r'(\d{4})-(\d{1,2})-(\d{1,2})');
  static final RegExp _timeRegex = RegExp(r'(\d{1,2})[:.](\d{2})');

  static DateTime? _extractDate(String text) {
    final time = _timeRegex.firstMatch(text);
    final hour = time != null ? int.tryParse(time.group(1)!) : null;
    final minute = time != null ? int.tryParse(time.group(2)!) : null;

    DateTime? build(int? d, int? m, int? y) {
      if (d == null || m == null || y == null) return null;
      if (d < 1 || d > 31 || m < 1 || m > 12 || y < 2000 || y > 2100) return null;
      return DateTime(y, m, d,
          (hour != null && hour >= 0 && hour < 24) ? hour : 0,
          (minute != null && minute >= 0 && minute < 60) ? minute : 0);
    }

    final textual = _dateTextRegex.firstMatch(text);
    if (textual != null) {
      final month = _months[textual.group(2)!.toUpperCase()];
      final result =
          build(int.tryParse(textual.group(1)!), month, int.tryParse(textual.group(3)!));
      if (result != null) return result;
    }

    final numeric = _dateNumericRegex.firstMatch(text);
    if (numeric != null) {
      final result = build(int.tryParse(numeric.group(1)!),
          int.tryParse(numeric.group(2)!), int.tryParse(numeric.group(3)!));
      if (result != null) return result;
    }

    final iso = _dateIsoRegex.firstMatch(text);
    if (iso != null) {
      final result = build(int.tryParse(iso.group(3)!),
          int.tryParse(iso.group(2)!), int.tryParse(iso.group(1)!));
      if (result != null) return result;
    }

    return null;
  }

  // ── Bank / e-wallet ───────────────────────────────────────────────────────

  static String _extractBank(String upper) {
    for (final entry in _bankKeywords.entries) {
      for (final keyword in entry.value) {
        if (upper.contains(keyword)) return entry.key;
      }
    }
    return 'Lainnya';
  }

  // ── Pihak terkait ─────────────────────────────────────────────────────────

  static String? _extractParty(String text, List<String> labels) {
    final lines = text.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final upper = lines[i].toUpperCase().trim();
      for (final label in labels) {
        if (!upper.startsWith(label) && !upper.contains('$label :')) continue;
        // Nilai bisa berada di baris yang sama setelah ':' ...
        final afterColon = lines[i].split(':').skip(1).join(':').trim();
        if (afterColon.length >= 2 && !_isNoise(afterColon)) return afterColon;
        // ... atau di baris berikutnya.
        if (i + 1 < lines.length) {
          final next = lines[i + 1].trim();
          if (next.length >= 2 && !_isNoise(next)) return next;
        }
      }
    }
    return null;
  }

  static bool _isNoise(String value) {
    final upper = value.toUpperCase();
    const noise = ['RP', 'TRANSFER', 'BERHASIL', 'SUKSES', 'TANGGAL', 'WAKTU'];
    return noise.any(upper.startsWith) || RegExp(r'^[0-9\s.,:/-]+$').hasMatch(value);
  }

  // ── Referensi & status ────────────────────────────────────────────────────

  static String? _extractReference(String text) {
    final regex = RegExp(
      r'(?:NO\.?\s*REF\w*|NOMOR\s*REF\w*|REF\w*\s*ID|ID\s*TRANSAKSI|NO\.?\s*TRANSAKSI|NOMOR\s*TRANSAKSI|KODE\s*TRANSAKSI)\s*[:#]?\s*([A-Za-z0-9\-]{4,})',
      caseSensitive: false,
    );
    return regex.firstMatch(text)?.group(1);
  }

  static bool _isSuccess(String upper) {
    const failed = ['GAGAL', 'DIBATALKAN', 'CANCELED', 'CANCELLED', 'PENDING', 'MENUNGGU'];
    if (failed.any(upper.contains)) return false;
    const success = ['BERHASIL', 'SUKSES', 'SUCCESS', 'DITERIMA'];
    return success.any(upper.contains);
  }
}
