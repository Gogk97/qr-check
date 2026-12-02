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

  test('kunci lokal yang dibersihkan mencakup data pribadi penting', () {
    expect(AccountService.localKeysToClear, contains('saved_scanned_items_v1'));
    expect(AccountService.localKeysToClear, contains('user_is_pro_status_v1'));
    expect(AccountService.localKeysToClear, contains('last_active_user_id_v1'));
  });
}
