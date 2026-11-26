import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../widgets/gallery_permission_sheet.dart';

/// Status akses galeri yang dipakai aplikasi.
///
/// Berbeda dari `PermissionState` milik photo_manager karena kita perlu
/// membedakan **akses penuh** dan **akses sebagian** (Android 14 "Select photos"),
/// serta **ditolak permanen** yang hanya bisa diperbaiki lewat Pengaturan.
enum GalleryAccessStatus {
  granted,
  limited,
  denied,
  restricted,
}

/// Petakan state plugin ke status aplikasi. Fungsi murni agar mudah diuji.
GalleryAccessStatus galleryStatusFrom(PermissionState state) {
  switch (state) {
    case PermissionState.authorized:
      return GalleryAccessStatus.granted;
    case PermissionState.limited:
      return GalleryAccessStatus.limited;
    case PermissionState.denied:
      return GalleryAccessStatus.denied;
    case PermissionState.restricted:
    case PermissionState.notDetermined:
      return GalleryAccessStatus.restricted;
  }
}

/// Apakah status ini masih memungkinkan pemindaian (penuh atau sebagian).
bool canScanWith(GalleryAccessStatus status) =>
    status == GalleryAccessStatus.granted ||
    status == GalleryAccessStatus.limited;

/// Service izin galeri: satu pintu untuk minta, cek, dan memperbaiki izin.
class GalleryPermissionService {
  GalleryPermissionService._();

  static const PermissionRequestOption _requestOption = PermissionRequestOption(
    androidPermission: AndroidPermission(
      type: RequestType.image,
      mediaLocation: false,
    ),
  );

  /// Cek status tanpa memunculkan dialog sistem.
  static Future<GalleryAccessStatus> check() async {
    try {
      final state = await PhotoManager.getPermissionState(
        requestOption: _requestOption,
      );
      return galleryStatusFrom(state);
    } catch (_) {
      return GalleryAccessStatus.restricted;
    }
  }

  /// Minta izin (memunculkan dialog sistem bila perlu).
  static Future<GalleryAccessStatus> request() async {
    try {
      final state = await PhotoManager.requestPermissionExtend(
        requestOption: _requestOption,
      );
      return galleryStatusFrom(state);
    } catch (_) {
      return GalleryAccessStatus.restricted;
    }
  }

  /// Buka halaman Pengaturan aplikasi — satu-satunya jalan keluar untuk
  /// izin yang sudah ditolak permanen.
  static Future<void> openSettings() async {
    try {
      await PhotoManager.openSetting();
    } catch (_) {}
  }

  /// Android 14+: minta pengguna memilih foto tambahan (akses sebagian).
  static Future<void> pickMorePhotos() async {
    try {
      await PhotoManager.presentLimited(type: RequestType.image);
    } catch (_) {}
  }

  /// Paksa MediaStore dibaca ulang. Beberapa perangkat (Xiaomi/Oppo/Infinix)
  /// masih mengembalikan daftar kosong tepat setelah izin diberikan.
  static Future<void> refreshMediaStore() async {
    try {
      await PhotoManager.clearFileCache();
    } catch (_) {}
  }

  /// Ambil album "All" dengan retry singkat, lalu bersihkan cache MediaStore
  /// bila hasilnya kosong padahal izin sudah diberikan.
  static Future<AssetPathEntity?> resolveAllAlbum({
    int attempts = 3,
    Duration delay = const Duration(milliseconds: 400),
  }) async {
    for (var i = 0; i < attempts; i++) {
      try {
        final paths = await PhotoManager.getAssetPathList(
          type: RequestType.image,
          onlyAll: true,
        );
        if (paths.isNotEmpty) {
          final count = await paths.first.assetCountAsync;
          if (count > 0) return paths.first;
        }
      } catch (_) {
        // lanjut ke percobaan berikutnya
      }
      if (i < attempts - 1) {
        await refreshMediaStore();
        await Future<void>.delayed(delay);
      }
    }
    return null;
  }

  /// Buka bottom sheet penjelasan izin. Mengembalikan `true` bila pengguna
  /// memilih untuk mencoba memindai lagi.
  static Future<bool> explain(BuildContext context, GalleryAccessStatus status) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => GalleryPermissionSheet(status: status),
    );
    return result ?? false;
  }
}
