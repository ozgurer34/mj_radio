import 'dart:math';
import 'package:material_ui/material_ui.dart';

/// Gelişmiş animasyonlu ekolayzer widget'ı.
/// [isPlaying] true olduğunda barlar rastgele yüksekliklerle dans eder,
/// false olduğunda yavaşça söner.
class EqualizerBars extends StatefulWidget {
  final bool isPlaying;
  final Color color;

  /// Kaç bar gösterileceği (varsayılan: 28)
  final int barCount;

  /// Bar genişliği (varsayılan: 3)
  final double barWidth;

  /// Barlar arası boşluk (varsayılan: 2.5)
  final double barSpacing;

  /// Widget yüksekliği (varsayılan: 36)
  final double height;

  const EqualizerBars({
    super.key,
    required this.isPlaying,
    required this.color,
    this.barCount = 28,
    this.barWidth = 2.0,
    this.barSpacing = 4.5,
    this.height = 36,
  });

  @override
  State<EqualizerBars> createState() => _EqualizerBarsState();
}

class _EqualizerBarsState extends State<EqualizerBars>
    with TickerProviderStateMixin {
  late List<AnimationController> _controllers;
  late List<Animation<double>> _animations;
  late List<double> _targetHeights;
  final Random _random = Random();

  // Her bar için bağımsız "hedef yükseklik güncelleme" timer'ı
  late List<AnimationController> _phaseControllers;

  @override
  void initState() {
    super.initState();
    _initBars();
  }

  void _initBars() {
    _controllers = List.generate(widget.barCount, (i) {
      return AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 300 + _random.nextInt(400)),
      );
    });

    _targetHeights = List.generate(
      widget.barCount,
      (_) => widget.isPlaying ? _random.nextDouble() : 0.05,
    );

    _animations = List.generate(widget.barCount, (i) {
      return Tween<double>(begin: 0.05, end: _targetHeights[i]).animate(
        CurvedAnimation(parent: _controllers[i], curve: Curves.easeInOut),
      );
    });

    // Faz kontrolcüleri — her bar kendi hızında döner
    _phaseControllers = List.generate(widget.barCount, (i) {
      final ctrl = AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 500 + _random.nextInt(800)),
      );
      ctrl.addStatusListener((status) {
        if (status == AnimationStatus.completed && widget.isPlaying) {
          _updateBar(i);
        }
      });
      return ctrl;
    });

    if (widget.isPlaying) {
      _startAll();
    }
  }

  void _startAll() {
    for (int i = 0; i < widget.barCount; i++) {
      Future.delayed(Duration(milliseconds: _random.nextInt(200)), () {
        if (mounted) _updateBar(i);
      });
    }
  }

  void _updateBar(int i) {
    if (!mounted) return;
    final newHeight = widget.isPlaying
        ? 0.1 + _random.nextDouble() * 0.9
        : 0.05;

    _animations[i] =
        Tween<double>(begin: (_animations[i].value), end: newHeight).animate(
          CurvedAnimation(parent: _controllers[i], curve: Curves.easeInOut),
        );

    _controllers[i].duration = Duration(
      milliseconds: 200 + _random.nextInt(350),
    );
    _controllers[i].forward(from: 0);

    _phaseControllers[i].duration = Duration(
      milliseconds: 400 + _random.nextInt(600),
    );
    _phaseControllers[i].forward(from: 0);
  }

  @override
  void didUpdateWidget(EqualizerBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      if (widget.isPlaying) {
        _startAll();
      } else {
        // Dur → tüm barları minimuma indir
        for (int i = 0; i < widget.barCount; i++) {
          _animations[i] = Tween<double>(begin: _animations[i].value, end: 0.05)
              .animate(
                CurvedAnimation(parent: _controllers[i], curve: Curves.easeOut),
              );
          _controllers[i].duration = const Duration(milliseconds: 500);
          _controllers[i].forward(from: 0);
        }
      }
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final c in _phaseControllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: AnimatedBuilder(
        animation: Listenable.merge(_controllers),
        builder: (context, _) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(widget.barCount, (i) {
              final fraction = _animations[i].value.clamp(0.05, 1.0);
              final barHeight = fraction * widget.height;

              // Ortadaki barlar daha parlak
              final center = widget.barCount / 2;
              final dist = (i - center).abs() / center;
              final opacity = widget.isPlaying
                  ? (0.4 + (1 - dist) * 0.6)
                  : (0.15 + fraction * 0.25);

              return Container(
                margin: EdgeInsets.symmetric(horizontal: widget.barSpacing / 2),
                width: widget.barWidth,
                height: barHeight.clamp(2.0, widget.height),
                decoration: BoxDecoration(
                  color: widget.color.withValues(alpha: opacity.clamp(0.0, 1.0)),
                  borderRadius: BorderRadius.circular(widget.barWidth / 2),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}
