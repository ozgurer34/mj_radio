import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';

import 'presentation/screens/home_screen.dart';
import 'presentation/screens/radio_screen.dart';
import 'presentation/screens/splash_screen.dart';
import 'presentation/theme/app_colors.dart';
import 'presentation/theme/app_theme.dart';
import 'service_locator.dart';

/// Tasarım geçişi (derleme zamanı bayrağı).
/// Yeni tasarım (varsayılan):  flutter run -d emulator-5554
/// Eski liste tasarımı:        flutter run -d emulator-5554 --dart-define=YENI=false
const bool kYeniTasarim = bool.fromEnvironment('YENI', defaultValue: true);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: WidgetsBinding.instance);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.background,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  runApp(const MjjRadioApp());
}

class MjjRadioApp extends StatelessWidget {
  const MjjRadioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mjj Radio',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      theme: AppTheme.dark,
      home: SplashScreen(
        nextScreen: kYeniTasarim ? const RadioScreen() : HomeScreen(),
      ),
    );
  }
}
