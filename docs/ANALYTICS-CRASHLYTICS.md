# Analytics & Crashlytics — Qristal

Integrasi Firebase Analytics (GA4) dan Crashlytics untuk aplikasi Qristal
(`com.qrcheck.app.qr_check`, project `qristal-2da58`).

## Yang sudah terpasang di kode

| Berkas | Isi |
| :--- | :--- |
| `lib/services/analytics_service.dart` | Pembungkus `FirebaseAnalytics`: `logScreen`, `logEvent`, user property (`is_pro`, `account_type`), sanitasi parameter (bool→1/0, string dipotong 100 char). Aman dipanggil walau Firebase mati. |
| `lib/services/crash_service.dart` | Pembungkus `FirebaseCrashlytics`: `FlutterError.onError`, `PlatformDispatcher.onError`, `recordError`, `log` (breadcrumb), `setKey`, `setUser`. Koleksi dimatikan di build debug. |
| `lib/main.dart` | Inisialisasi keduanya setelah Firebase siap, `runZonedGuarded` meneruskan error async ke Crashlytics, `app_open` dicatat. |
| `android/app/build.gradle` | Plugin `com.google.firebase.crashlytics` di-apply bila `google-services.json` ada. |
| `android/settings.gradle` | Kotlin **2.2.20** (wajib: `play-services-measurement 23.2.0` dikompilasi dengan metadata Kotlin 2.2). |

## Event yang dikirim

| Event | Parameter |
| :--- | :--- |
| `app_open`, `login`, `logout` | `method` = google/guest |
| `scan_start`, `scan_complete` | `source`, `scanned`, `found`, `duration_ms`, `cancelled` |
| `delete_qris`, `undo_delete` | `count`, `is_pro`, `remaining_quota` |
| `trash_open`, `trash_restore`, `trash_empty` | `item_count` / `count` |
| `audit_open` | `items`, `suspicious` |
| `receipt_scan` | `found`, `saved` |
| `purchase_start`, `purchase_success`, `purchase_failed` | `product_id`, `value`, `currency` |
| `report_export`, `backup_create`, `backup_restore` | format/jumlah |
| `account_deleted` | `is_guest` |
| `feature_tour` | `event` = start/complete/skip, `tour_id` |

Tidak ada PII: nama merchant, email, nominal spesifik, isi QRIS, dan path file
tidak pernah dikirim.

## Langkah yang HARUS dilakukan di Firebase Console

Project `qristal-2da58` belum punya properti Google Analytics, sehingga
`google-services.json` belum berisi blok `analytics_service`. Tanpa langkah ini
event Analytics tidak akan tercatat (Crashlytics tetap bisa, setelah diaktifkan).

1. Buka <https://console.firebase.google.com/project/qristal-2da58/settings/integrations>
   dengan akun pemilik project.
2. Tab **Integrations** → **Google Analytics** → **Enable** →
   pilih *Create new Google Analytics account* (atau tautkan yang sudah ada) →
   **Save**. Ini membuat properti GA4 `qristal-2da58`.
3. Unduh ulang konfigurasi:
   `firebase apps:sdkconfig ANDROID 1:164527004887:android:7199b5b58b140993f4e492 --project qristal-2da58`
   lalu timpa `android/app/google-services.json`.
4. Buka **Crashlytics** di console → pilih app Android → **Enable Crashlytics**.
5. Build ulang + unggah (versionCode baru).

## Verifikasi

- **Analytics (real-time)**: pasang build debug/release di perangkat,
  lalu jalankan
  `adb shell setprop debug.firebase.analytics.app com.qrcheck.app.qr_check`
  dan buka Firebase Console → Analytics → **DebugView**.
  Event `app_open`, `login`, `scan_start` harus muncul dalam ~30 detik.
- **Crashlytics**: `adb shell am force-stop com.qrcheck.app.qr_check` tidak
  cukup — buat crash nyata dengan menambahkan tombol uji yang memanggil
  `CrashService.crashTest()` di build debug, atau kirim non-fatal:
  `CrashService.recordError(...)`. Laporan muncul di dashboard setelah
  aplikasi dijalankan ulang.

## Catatan

- Build release memakai `--obfuscate --split-debug-info=build/symbols`.
  Untuk membaca stack trace Dart yang ter-obfuscate, unggah simbol:
  `firebase crashlytics:symbols:upload --app=1:164527004887:android:7199b5b58b140993f4e492 build/symbols`
  (butuh login Firebase CLI pada akun pemilik project).
- Build debug tidak mengirim crash (`setCrashlyticsCollectionEnabled(!kDebugMode)`)
  agar dashboard tidak dipenuhi error developer.
