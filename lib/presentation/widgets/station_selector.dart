import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/station_model.dart';

const double _kSlot = 58; // her radyonun kapladığı yatay alan
const double _kLogo = 44; // logo çapı
const double _kLift = 32; // ortadaki logonun yükselme miktarı
const double _kBarHeight = 64;
const double _kNotchRadius = 37;
const int _kBase = 10000; // sonsuz kaydırma için başlangıç kaydırması

/// Seçicinin kapağın üstüne taşan (saydam) kısmı. Ekran, kapağı bu kadar
/// aşağı uzatmalıdır.
const double kStationSelectorOverlap = 36;

/// Seçicinin toplam yüksekliği (taşan kısım + çubuk).
const double kStationSelectorHeight = kStationSelectorOverlap + _kBarHeight;

/// Çentikli kayan radyo seçici.
///
/// - Çentik ortada sabit; logolar altından kayar. Ortadaki logo çentiğe
///   oturup yükselir, yükselme kaydırma konumuna bağlı olarak sürekli akar.
/// - Sonsuz kaydırma (Player'daki gibi); liste bileşimi değişirse seçili
///   istasyon korunarak yeniden kurulur.
/// - [onSelected] yalnızca kaydırma durup yerleşince çağrılır; böylece hızlı
///   kaydırırken aradaki radyolar çalmaya başlamaz.
/// - Mantık katmanını bilmez: sağlık durumunu [isDown] ile dışarıdan alır.
class StationSelector extends StatefulWidget {
  const StationSelector({
    super.key,
    required this.stations,
    required this.selectedId,
    required this.onSelected,
    required this.barColor,
    required this.accent,
    this.isDown,
    this.showNotch = true,
  });

  final List<StationModel> stations;

  /// Dışarıdan seçili istasyon. Değişirse seçici oraya kayar.
  final String selectedId;

  final ValueChanged<StationModel> onSelected;

  /// Çubuğun rengi: altındaki panelin üst rengiyle aynı olmalı.
  final Color barColor;

  /// Ortadaki logonun parlama rengi.
  final Color accent;

  /// true dönen istasyonun logosunda küçük turuncu nokta çıkar.
  final bool Function(StationModel station)? isDown;

  /// Yatay modda çentik çizilmez (arkasında kapak yok).
  final bool showNotch;

  @override
  State<StationSelector> createState() => _StationSelectorState();
}

bool _sameIds(List<StationModel> a, List<StationModel> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i].id != b[i].id) return false;
  }
  return true;
}

int _indexOf(List<StationModel> list, String id) {
  final i = list.indexWhere((s) => s.id == id);
  return i < 0 ? 0 : i;
}

class _StationSelectorState extends State<StationSelector> {
  late List<StationModel> _stations;
  late ScrollController _c;
  late int _current; // son yerleşen gerçek indeks
  bool _swapPending = false;

  int get _n => _stations.length;

  @override
  void initState() {
    super.initState();
    _stations = List.of(widget.stations);
    _current = _indexOf(_stations, widget.selectedId);
    _c = _newController(_current);
  }

  ScrollController _newController(int real) {
    final n = _stations.length;
    if (n <= 1) return ScrollController();
    final aligned = _kBase - (_kBase % n);
    return ScrollController(initialScrollOffset: (aligned + real) * _kSlot);
  }

  @override
  void didUpdateWidget(StationSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameIds(widget.stations, _stations)) {
      _applyNewList();
      return;
    }
    if (_n > 0 && widget.selectedId != _stations[_current].id) {
      final i = _stations.indexWhere((s) => s.id == widget.selectedId);
      if (i >= 0) {
        _current = i; // geri çağrıyı tetiklemeden kay
        _goTo(i);
      }
    }
  }

  /// Liste değişti: kaydırma sürüyorsa bekler, sonra seçili istasyonu
  /// koruyarak denetleyiciyi yeniden kurar.
  void _applyNewList() {
    if (_c.hasClients && _c.position.isScrollingNotifier.value) {
      if (_swapPending) return;
      _swapPending = true;
      Future.delayed(const Duration(milliseconds: 300), () {
        _swapPending = false;
        if (mounted) _applyNewList();
      });
      return;
    }
    final old = _c;
    setState(() {
      _stations = List.of(widget.stations);
      _current = _indexOf(_stations, widget.selectedId);
      _c = _newController(_current);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// [real] indeksli istasyona en kısa yoldan kayar.
  void _goTo(int real) {
    if (!_c.hasClients || _n <= 1) return;
    final cur = (_c.offset / _kSlot).round();
    var delta = (real - (cur % _n)) % _n;
    if (delta > _n / 2) delta -= _n;
    _c.animateTo(
      (cur + delta) * _kSlot,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  void _onSettled() {
    if (!_c.hasClients || _n <= 1) return;
    final idx = (_c.offset / _kSlot).round() % _n;
    if (idx != _current) {
      _current = idx;
      HapticFeedback.selectionClick();
      widget.onSelected(_stations[idx]);
    }
  }

  Widget _buildItem(int index) {
    final real = index % _n;
    final s = _stations[real];
    final down = widget.isDown?.call(s) ?? false;

    return Semantics(
      button: true,
      selected: s.id == widget.selectedId,
      label: s.name,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _goTo(real),
        child: AnimatedBuilder(
          animation: _c,
          child: _Logo(
            station: s,
            size: _kLogo,
            down: down,
            borderColor: widget.barColor,
          ),
          builder: (context, child) {
            final off = _c.hasClients ? _c.offset : _c.initialScrollOffset;
            final t = (1 - (off / _kSlot - index).abs())
                .clamp(0.0, 1.0)
                .toDouble();
            final e = Curves.easeOut.transform(t);
            return Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Transform.translate(
                  offset: Offset(0, -_kLift * e),
                  child: Transform.scale(
                    scale: 0.82 + 0.48 * e,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: e < 0.02
                            ? null
                            : [
                                // Çentiğe "oturma" halkası
                                BoxShadow(
                                  color: widget.barColor,
                                  spreadRadius: 4 * e,
                                ),
                                BoxShadow(
                                  color: widget.accent.withValues(
                                    alpha: 0.6 * e,
                                  ),
                                  blurRadius: 22 * e,
                                ),
                              ],
                      ),
                      child: Stack(
                        children: [
                          child!,
                          // Seçili olmayanlar soluk görünür (Opacity katmanı yok).
                          Positioned.fill(
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.black.withValues(
                                    alpha: 0.45 * (1 - e),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_n == 0) return const SizedBox(height: kStationSelectorHeight);

    return SizedBox(
      height: kStationSelectorHeight,
      child: Stack(
        children: [
          if (widget.showNotch)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: _kBarHeight,
              child: CustomPaint(painter: _NotchBarPainter(widget.barColor)),
            ),
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, box) {
                final pad = math.max(0.0, (box.maxWidth - _kSlot) / 2);
                return NotificationListener<ScrollEndNotification>(
                  onNotification: (n) {
                    if (n.depth == 0) _onSettled();
                    return false;
                  },
                  child: ListView.builder(
                    controller: _c,
                    scrollDirection: Axis.horizontal,
                    physics: const _SnapPhysics(slot: _kSlot),
                    padding: EdgeInsets.symmetric(horizontal: pad),
                    itemExtent: _kSlot,
                    itemCount: _n == 1 ? 1 : null,
                    itemBuilder: (context, index) => _buildItem(index),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Üst ortasında yuvarlak çentik olan çubuk.
class _NotchBarPainter extends CustomPainter {
  const _NotchBarPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final bar = Path()..addRect(Offset.zero & size);
    final hole = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(size.width / 2, 0),
          radius: _kNotchRadius,
        ),
      );
    canvas.drawPath(
      Path.combine(PathOperation.difference, bar, hole),
      Paint()
        ..color = color
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _NotchBarPainter old) => old.color != color;
}

/// Her bırakışta en yakın radyoya oturan, hıza göre birkaç radyo atlayabilen
/// kaydırma fiziği.
class _SnapPhysics extends ScrollPhysics {
  const _SnapPhysics({required this.slot, super.parent});

  final double slot;

  @override
  _SnapPhysics applyTo(ScrollPhysics? ancestor) =>
      _SnapPhysics(slot: slot, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    final projected = position.pixels + velocity * 0.14;
    final target = ((projected / slot).round() * slot)
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}

/// Radyo logosu: resim yoksa ya da yüklenemezse renkli baş harfler.
class _Logo extends StatelessWidget {
  const _Logo({
    required this.station,
    required this.size,
    required this.down,
    required this.borderColor,
  });

  final StationModel station;
  final double size;
  final bool down;
  final Color borderColor;

  Widget _initials() {
    final name = station.name.trim();
    String text;
    if (name.isEmpty) {
      text = '?';
    } else {
      final words = name.split(RegExp(r'\s+'));
      text = words.length > 1
          ? '${words[0][0]}${words[1][0]}'
          : name.substring(0, math.min(2, name.length));
    }
    final hue = (name.hashCode.abs() % 360).toDouble();
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            HSLColor.fromAHSL(1, hue, 0.55, 0.42).toColor(),
            HSLColor.fromAHSL(1, hue, 0.55, 0.18).toColor(),
          ],
        ),
      ),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = station.imageUrl;
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round();

    Widget img;
    if (url == null || url.isEmpty) {
      img = _initials();
    } else if (url.startsWith('http')) {
      img = Image.network(
        url,
        fit: BoxFit.cover,
        cacheWidth: px,
        errorBuilder: (_, _, _) => _initials(),
      );
    } else {
      img = Image.asset(
        url,
        fit: BoxFit.cover,
        cacheWidth: px,
        errorBuilder: (_, _, _) => _initials(),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: ClipOval(child: img)),
          if (down)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: const Color(0xFFFF9A3C),
                  shape: BoxShape.circle,
                  border: Border.all(color: borderColor, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
