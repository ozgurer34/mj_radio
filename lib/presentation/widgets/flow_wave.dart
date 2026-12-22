import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Dalganın görünümünü belirleyen durum. Mantık katmanından bağımsızdır:
/// ekran, çalma durumunu bu dört değerden birine çevirip verir.
enum WaveMode { idle, loading, playing, unavailable }

/// Kapak renklerinden beslenen, akışkan şerit biçiminde ses dalgası.
///
/// - Arka plan çizmez; bulunduğu yüzeyin üzerinde şeffaf durur.
/// - Yalnızca gerçekten ses varken (playing) kare üretir. Yüklenirken, radyo
///   değişirken, durakladığında dalga düz çizgiye iner ve Ticker durur (pil).
/// - [trackToken] değişirse (parça geçişi) dalga kısa bir an sessizliğe iner,
///   sonra yeniden yükselir.
/// - Kare hızı yaklaşık 30'a sabitlenir.
/// - Sistemde "animasyonları kaldır" açıksa hareket etmez, sabit durur.
/// - [bpm] verilirse taklit ritim: genlik o tempoda nabız gibi atar.
///   Gerçek ses verisi gelirse buraya eklenebilir (şimdilik yok).
class FlowWave extends StatefulWidget {
  const FlowWave({
    super.key,
    required this.mode,
    required this.colors,
    this.bpm,
    this.height = 84,
    this.trackToken,
  });

  final WaveMode mode;

  /// Tam 3 renk: sol, orta, sağ.
  final List<Color> colors;

  /// Şarkının tempo değeri; yoksa yalnızca yavaş nefes alma uygulanır.
  final double? bpm;

  final double height;

  /// Parça kimliği (örn. parça adı). Çalarken değişirse kısa sessizlik gibi
  /// bir çöküş uygulanır. null ise hiç uygulanmaz.
  final Object? trackToken;

  @override
  State<FlowWave> createState() => _FlowWaveState();
}

/// Ulaşılamıyor durumunda dalganın rengi.
const Color _kUnavailable = Color(0xFFFF9A3C);

class _Layer {
  const _Layer(this.scale, this.freq, this.speed, this.alpha, this.phase);

  final double scale; // boy çarpanı
  final double freq; // dalga sıklığı
  final double speed; // faz hızı (rad/sn)
  final double alpha; // dolgu saydamlığı
  final double phase;
}

const List<_Layer> _layers = [
  _Layer(1.00, 0.9, 3.6, 0.34, 0.0),
  _Layer(0.75, 1.3, 5.4, 0.28, 1.7),
  _Layer(0.55, 1.8, 7.4, 0.22, 3.1),
  _Layer(0.40, 2.4, 10.0, 0.18, 4.6),
];

/// Painter'ın okuduğu değişken durum. Değiştiğinde yalnızca çizimi yeniler.
class _WaveState extends ChangeNotifier {
  double t = 0; // saniye (yüklenirken hızlı akar)
  double energy = 0; // 0..1 etkin genlik
  List<Color> colors = const [];

  void repaint() => notifyListeners();
}

class _FlowWaveState extends State<FlowWave>
    with SingleTickerProviderStateMixin {
  final _WaveState _s = _WaveState();
  late final _FlowPainter _painter = _FlowPainter(_s);
  late final Ticker _ticker = createTicker(_onTick);

  Duration _last = Duration.zero;
  bool _reduce = false;

  double _amp = 0; // yumuşatılmış taban genlik
  double _ct = 1; // renk geçişi ilerlemesi 0..1
  double _dipStart = -100; // son parça geçişi çöküşünün başladığı an (_s.t)
  List<Color> _from = const [];
  List<Color> _to = const [];

  /// Yalnızca ses gerçekten gelirken canlı animasyon. Yüklenirken radyo
  /// sessizdir, dalga da düz kalır (bağlanma göstergesi düğmedeki halkadır).
  bool get _isLive => !_reduce && widget.mode == WaveMode.playing;

  double get _targetAmp {
    switch (widget.mode) {
      case WaveMode.playing:
        return _reduce ? 0.35 : 0.60;
      case WaveMode.loading:
        return 0.04;
      case WaveMode.idle:
        return 0.04;
      case WaveMode.unavailable:
        return 0.03;
    }
  }

  List<Color> get _targetColors => widget.mode == WaveMode.unavailable
      ? const [_kUnavailable, _kUnavailable, _kUnavailable]
      : List<Color>.of(widget.colors);

  bool get _settled => (_amp - _targetAmp).abs() < 0.004 && _ct >= 1;

  @override
  void initState() {
    super.initState();
    assert(widget.colors.length == 3, 'FlowWave tam 3 renk bekler.');
    _to = _targetColors;
    _from = _to;
    _s.colors = List<Color>.of(_to);
    _amp = _targetAmp;
    _s.energy = _amp;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.disableAnimationsOf(context);
    _ensureTicker();
  }

  @override
  void didUpdateWidget(FlowWave oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trackToken != null &&
        widget.trackToken != oldWidget.trackToken &&
        widget.mode == WaveMode.playing &&
        !_reduce) {
      _dipStart = _s.t;
    }
    final target = _targetColors;
    if (!_sameColors(target, _to)) {
      _from = List<Color>.of(_s.colors);
      _to = target;
      _ct = 0;
    }
    _ensureTicker();
  }

  bool _sameColors(List<Color> a, List<Color> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _ensureTicker() {
    final need = _isLive || !_settled;
    if (need && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    } else if (!need && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    if (dt < 0.032) return; // ~30 kare/sn
    _last = elapsed;
    final d = math.min(dt, 0.1);
    final mode = widget.mode;

    _s.t += d;
    _amp += (_targetAmp - _amp) * (1 - math.exp(-d * 5));

    if (_ct < 1) {
      _ct = math.min(1.0, _ct + d / 0.6);
      final k = Curves.easeOut.transform(_ct);
      _s.colors = [
        for (var i = 0; i < 3; i++) Color.lerp(_from[i], _to[i], k)!,
      ];
    }

    if (mode == WaveMode.playing && !_reduce) {
      final breath = math.sin(_s.t * 0.9) * math.sin(_s.t * 0.37 + 1);
      double kick;
      final bpm = widget.bpm;
      if (bpm != null && bpm > 0) {
        final beat = _s.t * bpm / 60;
        final p1 = beat % 1;
        final p2 = (beat + 0.5) % 1;
        kick = math.pow(1 - p1, 3).toDouble() +
            0.35 * math.pow(1 - p2, 4).toDouble();
      } else {
        kick = 0.35;
      }
      _s.energy =
          (_amp *
                  (0.72 + 0.5 * math.min(kick, 1.0) + 0.12 * breath) *
                  _dipFactor())
              .clamp(0.0, 1.0)
              .toDouble();
    } else {
      _s.energy = _amp;
    }
    _s.repaint();

    if (!_isLive && _settled) {
      _amp = _targetAmp;
      _s.energy = _amp;
      _s.repaint();
      _ticker.stop();
    }
  }

  /// Parça geçişi çöküşü: 0,25 sn'de sessizliğe iner, 1,15 sn'de geri yükselir.
  /// Çarpan 1 = normal, 0,08 = neredeyse sessiz.
  double _dipFactor() {
    final dt = _s.t - _dipStart;
    if (dt < 0 || dt >= 1.4) return 1;
    if (dt < 0.25) return 1 - 0.92 * (dt / 0.25);
    return 0.08 + 0.92 * Curves.easeOut.transform((dt - 0.25) / 1.15);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _s.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // RepaintBoundary: BlendMode.plus yalnızca bu katmanın içinde karışsın,
    // ekranın geri kalanı her karede yeniden çizilmesin.
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox(
          height: widget.height,
          width: double.infinity,
          child: CustomPaint(painter: _painter),
        ),
      ),
    );
  }
}

class _FlowPainter extends CustomPainter {
  _FlowPainter(this.s) : super(repaint: s);

  final _WaveState s;

  Paint _paint(Rect rect, double alpha, {required bool stroke}) {
    final shader = LinearGradient(
      colors: [for (final c in s.colors) c.withValues(alpha: alpha)],
    ).createShader(rect);
    return Paint()
      ..shader = shader
      ..blendMode = BlendMode.plus
      ..isAntiAlias = true
      ..style = stroke ? PaintingStyle.stroke : PaintingStyle.fill
      ..strokeWidth = 1.5;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0 || s.colors.length != 3) return;

    final mid = h / 2;
    final rect = Rect.fromLTWH(0, 0, w, h);
    final n = (w / 6).ceil();
    final ys = List<double>.filled(n + 1, 0);

    double xAt(int i) => math.min(i * 6.0, w);

    for (final l in _layers) {
      final amp = (mid - 4) * l.scale * s.energy;
      for (var i = 0; i <= n; i++) {
        final u = xAt(i) / w;
        // Uçlarda sönen pencere: şerit kenarlarda sivrilir, maske gerekmez.
        final win = math.pow(math.sin(math.pi * u).abs(), 1.3).toDouble();
        ys[i] = amp *
            win *
            (0.7 *
                    math.sin(
                        u * 2 * math.pi * l.freq + s.t * l.speed + l.phase) +
                0.3 *
                    math.sin(u * 10 * math.pi * l.freq -
                        s.t * l.speed * 0.67 +
                        l.phase));
      }

      final path = Path()..moveTo(0, mid - ys[0]);
      for (var i = 1; i <= n; i++) {
        path.lineTo(xAt(i), mid - ys[i]);
      }
      for (var i = n; i >= 0; i--) {
        path.lineTo(xAt(i), mid + ys[i]);
      }
      path.close();

      canvas.drawPath(path, _paint(rect, l.alpha, stroke: false));
      canvas.drawPath(
        path,
        _paint(rect, math.min(1.0, l.alpha * 2.4), stroke: true),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FlowPainter oldDelegate) => false;
}
