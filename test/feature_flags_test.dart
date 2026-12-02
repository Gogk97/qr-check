import 'package:flutter_test/flutter_test.dart';
import 'package:qr_check/services/feature_flags_service.dart';
import 'package:qr_check/services/monetization_service.dart';
import 'package:qr_check/services/quota_service.dart';

void main() {
  setUp(() => FeatureFlags.instance.resetForTest());
  tearDown(() => FeatureFlags.instance.resetForTest());

  group('FeatureFlags', () {
    test('default: pembayaran PRO aktif, interstitial aktif, kuota 20', () {
      final f = FeatureFlags.instance;
      expect(f.proPaymentEnabled.value, isTrue);
      expect(f.interstitialEnabled.value, isTrue);
      expect(f.freeQuotaDaily.value, 20);
      expect(f.proPaymentsDisabled, isFalse);
    });

    test('applyForTest mengubah nilai flag', () {
      FeatureFlags.instance.applyForTest(
        proPayment: false,
        interstitial: false,
        freeQuota: 8,
      );
      final f = FeatureFlags.instance;
      expect(f.proPaymentEnabled.value, isFalse);
      expect(f.interstitialEnabled.value, isFalse);
      expect(f.freeQuotaDaily.value, 8);
      expect(f.proPaymentsDisabled, isTrue);
    });

    test('flag pro bisa dikembalikan ke default', () {
      FeatureFlags.instance.applyForTest(proPayment: false);
      expect(FeatureFlags.instance.proPaymentEnabled.value, isFalse);
      FeatureFlags.instance.resetForTest();
      expect(FeatureFlags.instance.proPaymentEnabled.value, isTrue);
    });
  });

  group('QuotaService.dailyAllowance', () {
    test('mengikuti flag free_quota_daily dari Remote Config', () {
      FeatureFlags.instance.applyForTest(freeQuota: 12);
      expect(QuotaService.dailyAllowance, 12);
    });

    test('kembali ke nilai cadangan bila flag 0', () {
      FeatureFlags.instance.applyForTest(freeQuota: 0);
      expect(QuotaService.dailyAllowance, QuotaService.offlineDailyAllowance);
    });
  });

  group('MonetizationService.hasProAccess', () {
    test('semua fitur terbuka saat pembayaran PRO dimatikan', () async {
      FeatureFlags.instance.applyForTest(proPayment: false);
      // Tidak menyentuh jaringan: flag dicek lebih dulu.
      expect(await MonetizationService.hasProAccess(), isTrue);
    });
  });
}
