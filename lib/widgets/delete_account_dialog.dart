import 'package:flutter/material.dart';

import '../services/account_service.dart';
import '../theme/app_theme.dart';

/// Dialog konfirmasi hapus akun.
///
/// Mengembalikan `true` hanya bila pengguna mengetik [AccountService
/// .confirmationWord] lalu menekan "Hapus".
///
/// Dialog dibuat `scrollable` karena isinya (3 paragraf + field) lebih tinggi
/// dari ruang yang tersisa saat keyboard terbuka di layar kecil — tanpa itu
/// muncul "RenderFlex overflowed" dan baris aksi menimpa field.
Future<bool> showDeleteAccountConfirmDialog(
  BuildContext context, {
  required bool isGuest,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => _DeleteAccountDialog(isGuest: isGuest),
  );
  return result == true;
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.isGuest});

  final bool isGuest;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  // Controller dimiliki State agar baru di-dispose setelah dialog (termasuk
  // animasi keluarnya) benar-benar dilepas dari tree.
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _body {
    if (widget.isGuest) {
      return 'Identitas tamu di server, riwayat kuota, dan data scan di '
          'perangkat ini akan dihapus dan tidak bisa dipulihkan.\n\n'
          'Foto QRIS di galeri Anda TIDAK dihapus — file itu tetap milik '
          'Anda.\n\n'
          'Kuota perangkat ini tidak di-reset, dan Anda bisa masuk lagi '
          'sebagai tamu baru kapan saja.\n\n'
          'Ketik ${AccountService.confirmationWord} untuk melanjutkan.';
    }
    return 'Akun, data pembelian, dan riwayat kuota akan dihapus dari server '
        'dan tidak bisa dipulihkan.\n\n'
        'Foto QRIS di galeri Anda TIDAK dihapus — file itu tetap milik '
        'Anda.\n\n'
        'Ketik ${AccountService.confirmationWord} untuk melanjutkan.';
  }

  void _submit() {
    if (!AccountService.isConfirmationValid(_controller.text)) {
      setState(() => _error = 'Ketik ${AccountService.confirmationWord} '
          '(huruf besar) untuk melanjutkan.');
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      // Konten boleh di-scroll saat keyboard terbuka -> tidak overflow.
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      backgroundColor: AppTheme.cardColor(isDark),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        widget.isGuest ? 'Hapus akun tamu & data?' : 'Hapus akun permanen?',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _body,
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: AppTheme.mutedColor(isDark),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: AccountService.confirmationWord,
              errorText: _error,
              errorMaxLines: 2,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            'Batal',
            style: TextStyle(color: AppTheme.mutedColor(isDark)),
          ),
        ),
        TextButton(
          onPressed: _submit,
          child: const Text(
            'Hapus',
            style: TextStyle(
              color: AppTheme.dangerRed,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
