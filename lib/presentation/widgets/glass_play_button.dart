import 'package:material_ui/material_ui.dart';

import 'flow_wave.dart' show WaveMode;

/// Büyük cam görünümlü çal/duraklat düğmesi.
///
/// - Çalarken dışa yayılan halka, yüklenirken dönen halka.
/// - Ulaşılamıyorken ikon turuncu ve düğme soluk.
/// - BackdropFilter (gerçek bulanıklık) kullanılmaz: dalganın üstünde pahalıdır.
///   Cam etkisi gradyan ve üst parlamayla verilir.
/// - Halka animasyonu yalnızca çalarken döner; sistemde "animasyonları kaldır"
///   açıksa hiç dönmez.
class GlassPlayButton extends StatefulWidget {
  const GlassPlayButton({
    super.key,
    required this.mode,
    required this.accent,
    required this.onPressed,
    this.size = 112,
  });

  final WaveMode mode;
  final Color accent;
  final VoidCallback onPressed;
  final double size;

  @override
  State<GlassPlayButton> createState() => _GlassPlayButtonState();
}

class _GlassPlayButtonState extends State<GlassPlayButton>
    with TickerProviderStateMixin {
  static const _orange = Color(0xFFFF9A3C);

  late final AnimationController _icon = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
  );
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  bool _reduce = false;
  bool _pressed = false;

  bool get _playing => widget.mode == WaveMode.playing;

  @override
  void initState() {
    super.initState();
    _icon.value = _playing ? 1 : 0;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.disableAnimationsOf(context);
    _sync();
  }

  @override
  void didUpdateWidget(GlassPlayButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (_playing) {
      _icon.forward();
    } else {
      _icon.reverse();
    }
    if (_playing && !_reduce) {
      if (!_pulse.isAnimating) _pulse.repeat();
    } else {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _icon.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final loading = widget.mode == WaveMode.loading;
    final down = widget.mode == WaveMode.unavailable;
    final iconColor = down ? _orange : Colors.white;

    return Semantics(
      button: true,
      label: _playing ? 'Pause' : 'Play',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: SizedBox(
          width: size + 24,
          height: size + 24,
          child: AnimatedScale(
            scale: _pressed ? 0.94 : 1,
            duration: const Duration(milliseconds: 120),
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                // Çalarken dışa yayılan halka
                if (_playing && !_reduce)
                  AnimatedBuilder(
                    animation: _pulse,
                    builder: (context, _) {
                      final v = _pulse.value;
                      return Transform.scale(
                        scale: 1 + 0.55 * v,
                        child: Container(
                          width: size,
                          height: size,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: widget.accent.withValues(
                                alpha: 0.7 * (1 - v),
                              ),
                              width: 2,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                // Yüklenirken dönen halka
                if (loading)
                  SizedBox(
                    width: size + 12,
                    height: size + 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 4,
                      color: widget.accent,
                    ),
                  ),
                // Cam gövde
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 250),
                  opacity: down ? 0.75 : 1,
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.33),
                      ),
                      gradient: const RadialGradient(
                        center: Alignment(-0.3, -0.45),
                        radius: 1.0,
                        colors: [
                          Color(0x88FFFFFF),
                          Color(0x22FFFFFF),
                          Color(0x30000000),
                        ],
                        stops: [0, 0.45, 1],
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x77000000),
                          blurRadius: 30,
                          offset: Offset(0, 14),
                        ),
                      ],
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Üstteki cam parlaması
                        Positioned(
                          top: size * 0.06,
                          left: size * 0.18,
                          right: size * 0.18,
                          height: size * 0.4,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.all(
                                Radius.elliptical(size * 0.4, size * 0.25),
                              ),
                              gradient: const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0x40FFFFFF), Color(0x00FFFFFF)],
                              ),
                            ),
                          ),
                        ),
                        Opacity(
                          opacity: loading ? 0.45 : 1,
                          child: AnimatedIcon(
                            icon: AnimatedIcons.play_pause,
                            progress: _icon,
                            size: size * 0.42,
                            color: iconColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
