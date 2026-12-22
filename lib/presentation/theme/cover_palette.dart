import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:palette_generator/palette_generator.dart';

import 'app_colors.dart';

/// Kapaktan çıkarılan 3 renk: dalga soldan sağa bu renklerle boyanır,
/// panel üstü [mid], radyo adı ve düğme vurgusu [right] ile renklenir.
class CoverPalette {
  const CoverPalette(this.left, this.mid, this.right);

  final Color left;
  final Color mid;
  final Color right;

  List<Color> get colors => [left, mid, right];

  /// Kapak yokken ya da renk çıkarılamazken: uygulamanın mavi ailesi.
  static const CoverPalette fallback = CoverPalette(
    AppColors.accentSoft,
    AppColors.accent,
    Color(0xFFB9DBFF),
  );

  static final Map<String, CoverPalette> _cache = {};

  /// [url] http adresi ya da assets yolu olabilir. Sonuçlar önbelleğe alınır;
  /// hata olursa [fallback] döner (asla fırlatmaz).
  static Future<CoverPalette> fromUrl(String url) async {
    final cached = _cache[url];
    if (cached != null) return cached;
    try {
      final ImageProvider provider = url.startsWith('http')
          ? CachedNetworkImageProvider(url)
          : AssetImage(url);
      final p = await PaletteGenerator.fromImageProvider(
        provider,
        size: const Size(100, 100),
        maximumColorCount: 16,
      );
      final result = _fromPalette(p);
      _cache[url] = result;
      return result;
    } catch (_) {
      return fallback;
    }
  }

  static CoverPalette _fromPalette(PaletteGenerator p) {
    final raw = <Color>[
      for (final c in [
        p.vibrantColor,
        p.lightVibrantColor,
        p.dominantColor,
        p.mutedColor,
        p.darkVibrantColor,
        p.lightMutedColor,
        p.darkMutedColor,
      ])
        if (c != null) c.color,
    ];
    if (raw.isEmpty) return fallback;

    // Birbirinden yeterince farklı tonda en fazla 3 renk seç.
    final picked = <HSLColor>[];
    for (final c in raw) {
      final h = HSLColor.fromColor(c);
      if (picked.every((q) => _hueGap(q.hue, h.hue) >= 28)) picked.add(h);
      if (picked.length == 3) break;
    }
    // Yeterince farklı ton yoksa ilkinden türet.
    var i = 0;
    while (picked.length < 3) {
      final base = picked.first;
      i++;
      picked.add(base.withHue((base.hue + 40.0 * i) % 360));
    }

    // Koyu zeminde parlak durması için doygunluk ve açıklık aralığa çekilir.
    // Siyah-beyaz kapaklar gri kalır (rastgele renk tonu çıkmaz).
    Color tune(HSLColor c) {
      final sat = c.saturation < 0.12
          ? c.saturation
          : c.saturation.clamp(0.5, 0.95).toDouble();
      return c
          .withSaturation(sat)
          .withLightness(c.lightness.clamp(0.5, 0.72).toDouble())
          .toColor();
    }

    return CoverPalette(tune(picked[1]), tune(picked[0]), tune(picked[2]));
  }

  static double _hueGap(double a, double b) {
    final d = (a - b).abs() % 360;
    return d > 180 ? 360 - d : d;
  }
}
