import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:qr_check/services/gallery_permission_service.dart';

void main() {
  group('galleryStatusFrom', () {
    test('authorized -> granted (akses penuh)', () {
      expect(galleryStatusFrom(PermissionState.authorized),
          GalleryAccessStatus.granted);
    });

    test('limited -> limited (Android 14 pilih sebagian foto)', () {
      expect(galleryStatusFrom(PermissionState.limited),
          GalleryAccessStatus.limited);
    });

    test('denied -> denied (harus lewat Pengaturan)', () {
      expect(galleryStatusFrom(PermissionState.denied),
          GalleryAccessStatus.denied);
    });

    test('restricted dan notDetermined -> restricted', () {
      expect(galleryStatusFrom(PermissionState.restricted),
          GalleryAccessStatus.restricted);
      expect(galleryStatusFrom(PermissionState.notDetermined),
          GalleryAccessStatus.restricted);
    });
  });

  group('canScanWith', () {
    test('akses penuh dan sebagian tetap boleh memindai', () {
      expect(canScanWith(GalleryAccessStatus.granted), isTrue);
      expect(canScanWith(GalleryAccessStatus.limited), isTrue);
    });

    test('ditolak tidak boleh memindai', () {
      expect(canScanWith(GalleryAccessStatus.denied), isFalse);
      expect(canScanWith(GalleryAccessStatus.restricted), isFalse);
    });
  });
}
