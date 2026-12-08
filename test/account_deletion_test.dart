import 'package:flutter_test/flutter_test.dart';
import 'package:qr_check/services/account_service.dart';

void main() {
  group('AccountService.isConfirmationValid', () {
    test('menerima teks tepat', () {
      expect(AccountService.isConfirmationValid('HAPUS'), isTrue);
    });

    test('menerima huruf kecil dan spasi di tepi', () {
      expect(AccountService.isConfirmationValid('  hapus '), isTrue);
    });

    test('menolak teks lain', () {
      expect(AccountService.isConfirmationValid('hapus akun'), isFalse);
      expect(AccountService.isConfirmationValid('HAPU'), isFalse);
      expect(AccountService.isConfirmationValid(''), isFalse);
    });
  });

  group('AccountService.friendlyError', () {
    test('P0001 (ledger append-only) jadi instruksi perbarui aplikasi', () {
      final msg = AccountService.friendlyError('P0001', 'quota_ledger is append-only');
      expect(msg.toLowerCase(), contains('perbarui aplikasi'));
    });

    test('UNAUTHORIZED menyuruh masuk ulang, bukan menampilkan kode mentah', () {
      final msg = AccountService.friendlyError('UNAUTHORIZED', null);
      expect(msg.toLowerCase(), contains('masuk kembali'));
    });

    test('AUTH_DELETE_FORBIDDEN mengarahkan ke dukungan', () {
      expect(AccountService.friendlyError('AUTH_DELETE_FORBIDDEN', null).toLowerCase(),
          contains('dukungan'));
    });

    test('kode tak dikenal memakai detail bila ada', () {
      expect(AccountService.friendlyError('XX000', 'boom'), contains('boom'));
      expect(AccountService.friendlyError(null, null), contains('Coba lagi'));
    });
  });

  test('kunci lokal yang dibersihkan mencakup data pribadi penting', () {
    expect(AccountService.localKeysToClear, contains('saved_scanned_items_v1'));
    expect(AccountService.localKeysToClear, contains('user_is_pro_status_v1'));
    expect(AccountService.localKeysToClear, contains('last_active_user_id_v1'));
    expect(AccountService.localKeysToClear, contains('saved_transfer_receipts_v1'));
    expect(AccountService.localKeysToClear, contains('local_payments_v1'));
    // Identitas perangkat bukan data akun: harus tetap disimpan.
    expect(AccountService.localKeysToClear, isNot(contains('persistent_device_id_v1')));
  });
}
