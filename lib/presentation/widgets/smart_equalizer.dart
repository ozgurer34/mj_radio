import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

class SmartEqualizer extends StatefulWidget {
  final bool isPlaying;
  final Color color;

  const SmartEqualizer({
    super.key,
    required this.isPlaying,
    required this.color,
  });

  @override
  State<SmartEqualizer> createState() => _SmartEqualizerState();
}

class _SmartEqualizerState extends State<SmartEqualizer> {
  final int _barCount = 12; // Daha profesyonel görünüm için 12 çubuk
  late List<double> _heights;
  Timer? _timer;
  final Random _rnd = Random();

  @override
  void initState() {
    super.initState();
    _heights = List.generate(_barCount, (index) => 4.0); // Başlangıç yüksekliği
    if (widget.isPlaying) _startAnimation();
  }

  @override
  void didUpdateWidget(SmartEqualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !oldWidget.isPlaying) {
      _startAnimation();
    } else if (!widget.isPlaying && oldWidget.isPlaying) {
      _stopAnimation();
    }
  }

  void _startAnimation() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 150), (timer) {
      if (!mounted) return;
      setState(() {
        for (int i = 0; i < _barCount; i++) {
          // Ortadaki çubuklar daha yükseğe zıplar (Gerçekçi Spektrum mantığı)
          double multiplier =
              1.0 - (abs(i - (_barCount / 2)) / (_barCount / 2)) * 0.5;
          _heights[i] = 4.0 + _rnd.nextDouble() * 24.0 * multiplier;
        }
      });
    });
  }

  void _stopAnimation() {
    _timer?.cancel();
    if (!mounted) return;
    setState(() {
      // Pause'a basıldığında çubuklar yumuşakça 4.0 piksele insin
      for (int i = 0; i < _barCount; i++) {
        _heights[i] = 4.0;
      }
    });
  }

  // Mutlak değer fonksiyonu (ortayı bulmak için)
  double abs(double x) => x < 0 ? -x : x;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(_barCount, (index) {
        return AnimatedContainer(
          duration: Duration(milliseconds: widget.isPlaying ? 200 : 600),
          curve: widget.isPlaying ? Curves.easeOutCubic : Curves.bounceOut,
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          width: 3.5,
          height: _heights[index],
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.circular(2),
            boxShadow: [
              BoxShadow(
                color: widget.color.withOpacity(0.5),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
        );
      }),
    );
  }
}
