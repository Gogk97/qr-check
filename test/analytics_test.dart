import 'package:flutter_test/flutter_test.dart';
import 'package:qr_check/services/analytics_service.dart';

void main() {
  group('AnalyticsService.sanitizeParams', () {
    test('meneruskan String dan num apa adanya', () {
      final out = AnalyticsService.sanitizeParams({
        'method': 'google',
        'count': 3,
        'ratio': 0.5,
      });
      expect(out['method'], 'google');
      expect(out['count'], 3);
      expect(out['ratio'], 0.5);
    });

    test('bool diubah ke 1/0 (GA4 tidak menerima bool)', () {
      final out = AnalyticsService.sanitizeParams({
        'is_pro': true,
        'cancelled': false,
      });
      expect(out['is_pro'], 1);
      expect(out['cancelled'], 0);
    });

    test('nilai null dan tipe tak didukung dibuang', () {
      final out = AnalyticsService.sanitizeParams({
        'empty': null,
        'list': [1, 2, 3],
        'map': {'a': 1},
        'ok': 'nilai',
      });
      expect(out.containsKey('empty'), isFalse);
      expect(out.containsKey('list'), isFalse);
      expect(out.containsKey('map'), isFalse);
      expect(out['ok'], 'nilai');
    });

    test('string panjang dipotong 100 karakter', () {
      final long = 'x' * 250;
      final out = AnalyticsService.sanitizeParams({'reason': long});
      expect((out['reason'] as String).length, 100);
    });
  });
}
