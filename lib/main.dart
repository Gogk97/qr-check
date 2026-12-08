import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'services/analytics_service.dart';
import 'services/auth_service.dart';
import 'services/ad_service.dart';
import 'services/crash_service.dart';
import 'services/feature_flags_service.dart';
import 'services/supabase_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  // Semua error async di luar Flutter ikut terkirim ke Crashlytics.
  await runZonedGuarded<Future<void>>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      // Nama bulan/hari berbahasa Indonesia untuk laporan & filter tanggal.
      await initializeDateFormatting('id_ID', null);
      // Batasi cache gambar di RAM agar tidak membengkak saat galeri besar.
      // Thumbnail grid memakai cacheWidth, jadi 80 MB sudah sangat cukup.
      PaintingBinding.instance.imageCache.maximumSizeBytes = 80 << 20; // 80 MB
      PaintingBinding.instance.imageCache.maximumSize = 300; // maks. 300 gambar
      await SupabaseService.initialize();
      // Remote Config: flag fitur (mis. mematikan pembayaran PRO) dari server.
      // Tidak menahan startup — nilai default dipakai lebih dulu, lalu diperbarui.
      // Firebase.initializeApp() berjalan di dalam langkah ini.
      await FeatureFlags.instance.initialize();
      // Analytics & Crashlytics dipasang setelah Firebase siap. Keduanya aman
      // dipanggil walau Firebase tidak tersedia (hanya menulis log).
      await AnalyticsService.instance.initialize();
      await CrashService.initialize();
      unawaited(AnalyticsService.instance.logAppOpen());
      unawaited(CrashService.log('app_start'));
      // AdMob diinisialisasi tanpa di-await: jangan menunda startup aplikasi.
      // Preload rewarded & interstitial berjalan di latar belakang.
      AdService.initialize();
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);

      runApp(const QRCheckApp());
    },
    (error, stack) {
      unawaited(CrashService.recordError(error, stack, fatal: true));
    },
  );
}

class QRCheckApp extends StatelessWidget {
  final Widget? home;
  const QRCheckApp({super.key, this.home});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Qristal - Audit & Bersihkan QRIS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: home ?? const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late Future<bool> _authCheckFuture;

  @override
  void initState() {
    super.initState();
    _authCheckFuture = AuthService.isLoggedIn();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _authCheckFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: AppTheme.primary),
            ),
          );
        }
        final isLoggedIn = snapshot.data ?? false;
        if (isLoggedIn) {
          return const HomeScreen();
        }
        return const LoginScreen();
      },
    );
  }
}
