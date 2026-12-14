import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';

class SmartEqualizer extends StatefulWidget {
  final bool isPlaying;
  final Color color;

  /// Çubuk sayısı. Çalışma sırasında değiştirilmemeli.
  final int barCount;

  /// Tek çubuğun genişliği.
  final double barWidth;

  /// Çubukların sağ/sol boşluğu (her yana).
  final double barMargin;

  /// Dinlenme (sessiz) yüksekliği.
  final double minHeight;

  /// minHeight'in üstüne eklenebilecek en fazla yükseklik.
  final double amplitude;

  // Varsayılanlar önceki görünümle birebir aynıdır (Player ekranı).
  const SmartEqualizer({
    super.key,
    required this.isPlaying,
    required this.color,
    this.barCount = 12,
    this.barWidth = 3.5,
    this.barMargin = 1.5,
    this.minHeight = 4.0,
    this.amplitude = 24.0,
  });

  @override
  State<SmartEqualizer> createState() => _SmartEqualizerState();
}

class _SmartEqualizerState extends State<SmartEqualizer> {
  late List<double> _heights;
  Timer? _timer;
  final Random _rnd = Random();

  @override
  void initState() {
    super.initState();
    _heights = List.generate(widget.barCount, (index) => widget.minHeight);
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
      final count = _heights.length;
      setState(() {
        for (int i = 0; i < count; i++) {
          // Ortadaki çubuklar daha yükseğe zıplar (Gerçekçi Spektrum mantığı)
          double multiplier = 1.0 - (abs(i - (count / 2)) / (count / 2)) * 0.5;
          _heights[i] =
              widget.minHeight + _rnd.nextDouble() * widget.amplitude * multiplier;
        }
      });
    });
  }

  void _stopAnimation() {
    _timer?.cancel();
    if (!mounted) return;
    setState(() {
      // Pause'a basıldığında çubuklar yumuşakça en alçak yüksekliğe insin
      for (int i = 0; i < _heights.length; i++) {
        _heights[i] = widget.minHeight;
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
      children: List.generate(_heights.length, (index) {
        return AnimatedContainer(
          duration: Duration(milliseconds: widget.isPlaying ? 200 : 600),
          curve: widget.isPlaying ? Curves.easeOutCubic : Curves.bounceOut,
          margin: EdgeInsets.symmetric(horizontal: widget.barMargin),
          width: widget.barWidth,
          height: _heights[index],
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.circular(2),
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: 0.5),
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
