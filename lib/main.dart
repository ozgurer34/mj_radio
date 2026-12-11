import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';

import 'presentation/screens/home_screen.dart';
import 'presentation/screens/splash_screen.dart';
import 'presentation/theme/app_colors.dart';
import 'presentation/theme/app_theme.dart';
import 'data/services/json_service.dart';
import 'service_locator.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: WidgetsBinding.instance);
  HttpOverrides.global = MyHttpOverrides();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.background,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  // GEÇİCİ: sağlık kontrolü test çıktısı
  JsonService().fetchStations().then((stations) async {
    await stationHealthService.checkAll(stations);
    debugPrint('AĞ DURUMU: ${stationHealthService.network}');
    for (final s in stations) {
      final h = stationHealthService.healthOf(s.id);
      debugPrint('${s.id}: ${h.status.name} (hata: ${h.failures})');
    }
  });
  runApp(const MjjRadioApp());
}

class MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback =
          (X509Certificate cert, String host, int port) => true;
  }
}

class MjjRadioApp extends StatelessWidget {
  const MjjRadioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mjj Radio',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: SplashScreen(nextScreen: HomeScreen()),
    );
  }
}