import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:mjj_radio/service_locator.dart';

class SplashScreen extends StatefulWidget {
  final Widget nextScreen;

  const SplashScreen({super.key, required this.nextScreen});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  // ── Logo animasyonu ──
  late AnimationController _logoController;
  late Animation<double> _logoScale;
  late Animation<double> _logoOpacity;

  // ── Işık patlaması ──
  late AnimationController _burstController;
  late Animation<double> _burstRadius;
  late Animation<double> _burstOpacity;

  // ── Renk dönüşümü (siyahbeyaz → renkli) ──
  late AnimationController _colorController;
  late Animation<double> _colorValue;

  // ── Yazı animasyonu ──
  late AnimationController _textController;
  late Animation<double> _textSlide;
  late Animation<double> _textOpacity;

  // ── Çıkış (HomeScreen'e geçiş) ──
  late AnimationController _exitController;
  late Animation<double> _exitOpacity;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _startSequence();
    // Audio servisi splash açıkken arka planda başlasın
    // main()'deki await'i kaldırdık, burada bekliyoruz
    _initAudioInBackground();
  }

  Future<void> _initAudioInBackground() async {
    await setupAudioService(); // artık burada bekliyoruz
    // Servis hazır olduğunda native splash kaldırılabilir
    if (mounted) {
      FlutterNativeSplash.remove();
    }
  }

  void _setupAnimations() {
    // Logo: scale + fade in
    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _logoScale = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.easeOutBack),
    );
    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _logoController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
      ),
    );

    // Işık patlaması
    _burstController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _burstRadius = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _burstController, curve: Curves.easeOutCubic),
    );
    _burstOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.85), weight: 30),
      TweenSequenceItem(tween: Tween(begin: 0.85, end: 0.0), weight: 70),
    ]).animate(_burstController);

    // Renk: grayscale → full color
    _colorController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _colorValue = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _colorController, curve: Curves.easeInOut),
    );

    // Yazı: slide up + fade in
    _textController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _textSlide = Tween<double>(begin: 24.0, end: 0.0).animate(
      CurvedAnimation(parent: _textController, curve: Curves.easeOutCubic),
    );
    _textOpacity = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _textController, curve: Curves.easeOut));

    // Çıkış: fade out
    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _exitOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _exitController, curve: Curves.easeInOut),
    );
  }

  Future<void> _startSequence() async {
    // 1. Logo belirir
    await Future.delayed(const Duration(milliseconds: 200));
    _logoController.forward();

    // 2. Işık patlaması + renk dönüşümü
    await Future.delayed(const Duration(milliseconds: 600));
    _burstController.forward();
    _colorController.forward();

    // 3. Yazı aşağıdan yükselir
    await Future.delayed(const Duration(milliseconds: 400));
    _textController.forward();

    // 4. Bekle, sonra çıkış
    await Future.delayed(const Duration(milliseconds: 1200));
    _exitController.forward();

    // 5. HomeScreen'e geç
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
    _logoController.dispose();
    _burstController.dispose();
    _colorController.dispose();
    _textController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final logoSize = size.width * 0.55;

    return Scaffold(
      backgroundColor: Colors.black,
      body: AnimatedBuilder(
        animation: _exitController,
        builder: (context, _) {
          return Opacity(
            opacity: _exitOpacity.value,
            child: Container(
              width: double.infinity,
              height: double.infinity,
              // Derin koyu mavi arka plan — logo renkleriyle uyumlu
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.center,
                  radius: 1.2,
                  colors: [
                    Color(0xFF0A1628), // koyu lacivert merkez
                    Color(0xFF000000), // siyah kenar
                  ],
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // ── Arka plan yıldız parçacıkları ──
                  ..._buildStars(size),

                  // ── Işık patlaması halkası ──
                  AnimatedBuilder(
                    animation: _burstController,
                    builder: (context, _) {
                      return CustomPaint(
                        size: Size(size.width, size.height),
                        painter: _BurstPainter(
                          progress: _burstRadius.value,
                          opacity: _burstOpacity.value,
                          center: Offset(size.width / 2, size.height / 2),
                          maxRadius: size.width * 0.85,
                        ),
                      );
                    },
                  ),

                  // ── İkinci halka — biraz gecikmeli ──
                  AnimatedBuilder(
                    animation: _burstController,
                    builder: (context, _) {
                      final delayed = (_burstRadius.value - 0.15).clamp(
                        0.0,
                        1.0,
                      );
                      final delayedOpacity = _burstOpacity.value * 0.5;
                      return CustomPaint(
                        size: Size(size.width, size.height),
                        painter: _BurstPainter(
                          progress: delayed,
                          opacity: delayedOpacity,
                          center: Offset(size.width / 2, size.height / 2),
                          maxRadius: size.width * 1.1,
                        ),
                      );
                    },
                  ),

                  // ── Ana içerik: Logo + Yazı ──
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Logo
                      AnimatedBuilder(
                        animation: Listenable.merge([
                          _logoController,
                          _colorController,
                        ]),
                        builder: (context, _) {
                          return Transform.scale(
                            scale: _logoScale.value,
                            child: Opacity(
                              opacity: _logoOpacity.value,
                              child: ColorFiltered(
                                // Grayscale → renkli geçiş
                                colorFilter: ColorFilter.matrix(
                                  _grayscaleMatrix(_colorValue.value),
                                ),
                                child: Image.asset(
                                  'assets/images/mjj_radio_logo.png',
                                  width: logoSize,
                                  height: logoSize,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          );
                        },
                      ),

                      const SizedBox(height: 32),

                      // Yazı: T-Swift Radio
                      AnimatedBuilder(
                        animation: _textController,
                        builder: (context, _) {
                          return Opacity(
                            opacity: _textOpacity.value,
                            child: Transform.translate(
                              offset: Offset(0, _textSlide.value),
                              child: Column(
                                children: [
                                  ShaderMask(
                                    shaderCallback: (bounds) =>
                                        const LinearGradient(
                                          colors: [
                                            Color(0xFF7EC8E3), // açık mavi
                                            Color(0xFFFFFFFF), // beyaz
                                            Color(0xFF4A90D9), // orta mavi
                                          ],
                                        ).createShader(bounds),
                                    child: const Text(
                                      'MJJ Radio',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 32,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 8,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'mjizle.com',
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.3),
                                      fontSize: 12,
                                      letterSpacing: 4,
                                      fontWeight: FontWeight.w300,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // Arka plan yıldız noktaları
  List<Widget> _buildStars(Size size) {
    final rng = Random(42); // sabit seed → her seferinde aynı yerde
    return List.generate(40, (i) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      final s = rng.nextDouble() * 2 + 0.5;
      final opacity = rng.nextDouble() * 0.4 + 0.1;
      return Positioned(
        left: x,
        top: y,
        child: AnimatedBuilder(
          animation: _logoController,
          builder: (_, _) => Opacity(
            opacity: _logoOpacity.value * opacity,
            child: Container(
              width: s,
              height: s,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      );
    });
  }

  // Grayscale matrix: t=0 → tamamen gri, t=1 → orijinal renk
  List<double> _grayscaleMatrix(double t) {
    // Tam gri matris (luminance coefficients)
    const r = 0.2126;
    const g = 0.7152;
    const b = 0.0722;

    // t=0: gri, t=1: orijinal
    final sr = r + (1 - r) * t;
    final sg = g + (1 - g) * t;
    final sb = b + (1 - b) * t;
    final or_ = r * (1 - t);
    final og = g * (1 - t);
    final ob = b * (1 - t);

    return [
      sr, or_, ob, 0, 0, // R kanalı
      or_, sg, ob, 0, 0, // G kanalı
      or_, og, sb, 0, 0, // B kanalı
      0, 0, 0, 1, 0, // Alpha
    ];
  }
}

// ── Işık patlaması CustomPainter ──
class _BurstPainter extends CustomPainter {
  final double progress;
  final double opacity;
  final Offset center;
  final double maxRadius;

  _BurstPainter({
    required this.progress,
    required this.opacity,
    required this.center,
    required this.maxRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;

    final radius = progress * maxRadius;

    // Dış parlayan halka
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF4A90D9).withValues(alpha: opacity),
          const Color(0xFF7EC8E3).withValues(alpha: opacity * 0.6),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(center, radius, paint);

    // İç parlayan dolgu — küçük bir parıltı noktası
    if (progress < 0.4) {
      final glowPaint = Paint()
        ..style = PaintingStyle.fill
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: opacity * 0.6),
            const Color(0xFF4A90D9).withValues(alpha: opacity * 0.3),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 0.5));
      canvas.drawCircle(center, radius * 0.5, glowPaint);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) =>
      old.progress != progress || old.opacity != opacity;
}
