import 'package:material_ui/material_ui.dart';

/// Uygulamanın tek renk kaynağı. Yeni ekranlar Color(0x...) yazmak yerine
/// buradan okur.
class AppColors {
  AppColors._();

  // Zemin ve yüzeyler (splash'taki #0A1628 ile aynı aile)
  static const background = Color(0xFF0A1628);
  static const surface = Color(0xFF111C30);
  static const surfaceHigh = Color(0xFF18253D);

  // Metin
  static const textMain = Color(0xFFECEFF4);
  static const textSub = Color(0x8CECEFF4); // %55 opaklık

  // Vurgu: dolgu için accent, küçük yazı ve ikon için accentSoft
  static const accent = Color(0xFF0386FE);
  static const accentSoft = Color(0xFF5DB2FF);

  static const divider = Color(0x14FFFFFF); // %8 beyaz
}