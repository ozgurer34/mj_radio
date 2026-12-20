import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:mjj_radio/service_locator.dart';

import '../theme/app_colors.dart';
import '../theme/cover_palette.dart';
import '../widgets/flow_wave.dart';

/// Açılış ekranı: koyu zeminde beyaz MJJ radio logosu belirir, üzerinden bir
/// ışık süzülür, logonun altında ana ekrandaki dalga akmaya başlar, sonra
/// yumuşakça ana ekrana geçilir. Logo zaten "MJJ radio" yazısını içerdiği için
/// ayrıca yazı animasyonu yoktur.
///
/// Zemin olarak [AppColors.background] korunur (native splash ile aynı renk:
/// ilk karelerde renk atlaması olmaz). Mavi vurgu rengi yalnızca logo
/// arkasındaki yumuşak parıltıda ve dalgada kullanılır, ekranı kaplamaz.
class SplashScreen extends StatefulWidget {
  final Widget nextScreen;

  const SplashScreen({super.key, required this.nextScreen});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const _logoAsset = 'assets/images/mjj_logo_wordmark.png';

  /// Girişin tamamı (logo, parıltı, ışık süzülmesi, alt yazı).
  late final AnimationController _master = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  /// Çıkış: ana ekrana geçmeden önce solma.
  late final AnimationController _exit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );

  late final Animation<double> _logoScale = Tween<double>(begin: 0.85, end: 1.0)
      .chain(
        CurveTween(
          curve: const Interval(0.0, 0.30, curve: Curves.easeOutBack),
        ),
      )
      .animate(_master);

  late final Animation<double> _logoOpacity = CurveTween(
    curve: const Interval(0.0, 0.20, curve: Curves.easeOut),
  ).animate(_master);

  late final Animation<double> _glow = CurveTween(
    curve: const Interval(0.15, 0.55, curve: Curves.easeOut),
  ).animate(_master);

  late final Animation<double> _shine = CurveTween(
    curve: const Interval(0.30, 0.65, curve: Curves.easeInOut),
  ).animate(_master);

  late final Animation<double> _footer = CurveTween(
    curve: const Interval(0.45, 0.75, curve: Curves.easeOut),
  ).animate(_master);

  late final Animation<double> _exitOpacity = Tween<double>(begin: 1.0, end: 0.0)
      .chain(CurveTween(curve: Curves.easeInOut))
      .animate(_exit);

  /// Dalga logonun belirmesinden biraz sonra başlar ve düz çizgiden yükselir.
  bool _waveOn = false;

  @override
  void initState() {
    super.initState();
    _startSequence();
    // Audio servisi splash açıkken arka planda başlasın
    _initAudioInBackground();
  }

  Future<void> _initAudioInBackground() async {
    await setupAudioService();
    // Servis hazır olduğunda native splash kaldırılabilir
    if (mounted) {
      FlutterNativeSplash.remove();
    }
  }

  Future<void> _startSequence() async {
    // 1. Logo belirir, parıltı yayılır, ışık süzülür
    await Future.delayed(const Duration(milliseconds: 200));
    if (!mounted) return;
    _master.forward();

    // 2. Dalga akmaya başlar
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    setState(() => _waveOn = true);

    // 3. Bekle, sonra çıkış
    await Future.delayed(const Duration(milliseconds: 1900));
    if (!mounted) return;
    _exit.forward();

    // 4. Ana ekrana geç
    await Future.delayed(const Duration(milliseconds: 500));
    if (mounted) {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (_, _, _) => widget.nextScreen,
          transitionsBuilder: (_, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
          transitionDuration: const Duration(milliseconds: 400),
        ),
      );
    }
  }

  @override
  void dispose() {
    _master.dispose();
    _exit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final landscape = size.width > size.height;
    final logoW = min(size.width * 0.78, min(420.0, size.height * 0.9));
    final waveH = landscape ? 64.0 : 96.0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: AnimatedBuilder(
        animation: _exit,
        child: _buildContent(size, logoW, waveH),
        builder: (context, child) =>
            Opacity(opacity: _exitOpacity.value, child: child),
      ),
    );
  }

  Widget _buildContent(Size size, double logoW, double waveH) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Zemin: koyu lacivert; ortada çok hafif aydınlık
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -0.1),
              radius: 1.1,
              colors: [
                Color.lerp(AppColors.background, AppColors.accentSoft, 0.10)!,
                AppColors.background,
              ],
            ),
          ),
        ),

        // Yıldız noktaları
        CustomPaint(painter: _StarsPainter(_logoOpacity)),

        // Logonun arkasında yumuşak mavi parıltı (ekranı kaplamaz)
        IgnorePointer(
          child: FadeTransition(
            opacity: _glow,
            child: Align(
              alignment: const Alignment(0, -0.12),
              child: Container(
                width: size.width * 1.05,
                height: size.width * 1.05,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.accentSoft.withValues(alpha: 0.26),
                      AppColors.accentSoft.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),

        // Logo + dalga
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedBuilder(
                animation: _master,
                builder: (context, _) => Opacity(
                  opacity: _logoOpacity.value,
                  child: Transform.scale(
                    scale: _logoScale.value,
                    child: ShaderMask(
                      // Tek seferlik ışık süzülmesi: logo beyaz, geçen bant mavi
                      blendMode: BlendMode.srcATop,
                      shaderCallback: (rect) {
                        final p = -0.25 + 1.5 * _shine.value;
                        double c(double v) => v.clamp(0.0, 1.0).toDouble();
                        return LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: const [
                            Colors.white,
                            AppColors.accentSoft,
                            Colors.white,
                          ],
                          stops: [c(p - 0.18), c(p), c(p + 0.18)],
                        ).createShader(rect);
                      },
                      child: Image.asset(
                        _logoAsset,
                        width: logoW,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              AnimatedOpacity(
                opacity: _waveOn ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 600),
                child: SizedBox(
                  width: size.width,
                  child: FlowWave(
                    mode: _waveOn ? WaveMode.playing : WaveMode.idle,
                    colors: CoverPalette.fallback.colors,
                    height: waveH,
                  ),
                ),
              ),
            ],
          ),
        ),

        // Küçük imza
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: FadeTransition(
                opacity: _footer,
                child: Text(
                  'made in mjizle.com',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.35),
                    fontSize: 11,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w300,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Sabit tohumlu yıldız noktaları (her açılışta aynı yerde). Tek çizim
/// nesnesi; yalnızca logo belirirken solarak görünür, sonra yeniden çizilmez.
class _StarsPainter extends CustomPainter {
  _StarsPainter(this.t) : super(repaint: t);

  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final rng = Random(42);
    final paint = Paint();
    for (var i = 0; i < 40; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      final r = (rng.nextDouble() * 2 + 0.5) / 2;
      final o = rng.nextDouble() * 0.4 + 0.1;
      paint.color = Colors.white.withValues(alpha: o * t.value * 0.8);
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StarsPainter oldDelegate) => false;
}
