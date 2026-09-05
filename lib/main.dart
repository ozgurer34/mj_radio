import 'dart:io'; // Bu importu eklemeyi unutma
import 'package:flutter/material.dart';
import 'presentation/screens/home_screen.dart';
import 'presentation/screens/splash_screen.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: WidgetsBinding.instance);
  HttpOverrides.global = MyHttpOverrides();
  // setupAudioService() satırı tamamen kaldırıldı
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
      theme: ThemeData(
        brightness: Brightness.dark,
        primaryColor: Colors.deepPurple,
        scaffoldBackgroundColor: const Color(0xFF1E1E2C),

        textTheme: Theme.of(context).textTheme
            .copyWith(
              bodyMedium: const TextStyle(fontFamily: 'Poppins'),
              titleLarge: const TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
              ),
              // diğer stilleri de istersen buraya ekle
            )
            .apply(bodyColor: Colors.white, displayColor: Colors.white),

        cardTheme: CardThemeData(
          color: const Color(0xFF2D2D44),
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),

        useMaterial3: true,
      ),
      home: SplashScreen(nextScreen: HomeScreen()),
    );
  }
}
