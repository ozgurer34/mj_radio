import 'dart:math';
import 'package:material_ui/material_ui.dart';

class DynamicParticles extends StatefulWidget {
  final bool isPlaying;
  final Color particleColor;

  const DynamicParticles({
    super.key,
    required this.isPlaying,
    required this.particleColor,
  });

  @override
  State<DynamicParticles> createState() => _DynamicParticlesState();
}

class _DynamicParticlesState extends State<DynamicParticles>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final List<_Particle> _particles = [];
  final Random _rnd = Random();
  double _speedMultiplier = 0.0; // Akıllı yavaşlama/hızlanma çarpanı

  @override
  void initState() {
    super.initState();
    // 30 adet parçacık oluştur
    for (int i = 0; i < 30; i++) {
      _particles.add(
        _Particle(
          x: _rnd.nextDouble(),
          y: _rnd.nextDouble(),
          speed: 0.001 + _rnd.nextDouble() * 0.003,
          size: 5 + _rnd.nextDouble() * 20,
          opacity: 0.1 + _rnd.nextDouble() * 0.3,
        ),
      );
    }

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_updateParticles);

    if (widget.isPlaying) {
      _speedMultiplier = 1.0;
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(DynamicParticles oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !oldWidget.isPlaying) {
      if (!_controller.isAnimating) _controller.repeat();
    }
  }

  void _updateParticles() {
    // AKILLI KISIM: Play ise yavaşça 1.0'a çık, Pause ise yavaşça 0.0'a in
    final targetSpeed = widget.isPlaying ? 1.0 : 0.0;
    _speedMultiplier += (targetSpeed - _speedMultiplier) * 0.05;

    // Eğer tamamen durduysa animasyon motorunu yorma, kapat
    if (_speedMultiplier < 0.01 && !widget.isPlaying) {
      _speedMultiplier = 0.0;
      _controller.stop();
    }

    setState(() {
      for (var p in _particles) {
        // Parçacıklar yukarı doğru hareket eder
        p.y -= p.speed * _speedMultiplier;

        // Hafif sağa sola salınım (Sinüs dalgası ile organik hareket)
        p.x += sin(p.y * 20) * 0.0005 * _speedMultiplier;

        // Ekrandan çıkan parçacığı en alta geri gönder
        if (p.y < -0.1) {
          p.y = 1.1;
          p.x = _rnd.nextDouble();
        }
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ParticlePainter(
        particles: _particles,
        color: widget.particleColor,
      ),
      child: Container(),
    );
  }
}

class _Particle {
  double x, y, speed, size, opacity;
  _Particle({
    required this.x,
    required this.y,
    required this.speed,
    required this.size,
    required this.opacity,
  });
}

class _ParticlePainter extends CustomPainter {
  final List<_Particle> particles;
  final Color color;

  _ParticlePainter({required this.particles, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      // MaskFilter.blur parçacıklara "Glow (Parlama)" efekti verir
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

    for (var p in particles) {
      paint.color = color.withValues(alpha: p.opacity);
      canvas.drawCircle(
        Offset(p.x * size.width, p.y * size.height),
        p.size,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
