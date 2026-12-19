import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/models/station_model.dart';
import '../theme/app_colors.dart';
import '../widgets/flow_wave.dart';
import '../widgets/glass_play_button.dart';
import '../widgets/station_selector.dart';

/// ADIM 2: Tüm arayüz parçaları bir arada, SAHTE verilerle.
/// Henüz audioHandler / metadata / sağlık servisine bağlı değil; sağ üstteki
/// ayar düğmesinden durumlar elle denenir. Adım 3'te gerçek verilere bağlanır.
class RadioScreen extends StatefulWidget {
  const RadioScreen({super.key});

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

/// Her palet: [sol, orta, sağ] = kapağın 3 baskın rengi.
/// Panel üstü orta rengi, panel altı ve radyo adı sağ rengi kullanır.
const List<List<Color>> _palettes = [
  [Color(0xFF2BB5FF), Color(0xFFFF4F9A), Color(0xFFFFB020)],
  [Color(0xFFFF6A3D), Color(0xFF7CF29A), Color(0xFFF2E35C)],
  [Color(0xFF35E0D2), Color(0xFFB07CFF), Color(0xFFFF7AB8)],
];

/// (şarkı, albüm · yıl, kapaktaki albüm adı)
const List<(String, String, String)> _songs = [
  ('Billie Jean', 'Thriller · 1982', 'THRILLER'),
  ('Smooth Criminal', 'Bad · 1987', 'BAD'),
  ('Black or White', 'Dangerous · 1991', 'DANGEROUS'),
];

const Map<WaveMode, String> _modeLabels = {
  WaveMode.idle: 'Çalmıyor',
  WaveMode.loading: 'Yükleniyor',
  WaveMode.playing: 'Çalıyor',
  WaveMode.unavailable: 'Ulaşılamıyor',
};

const List<double?> _bpms = [null, 90, 110, 128];

const Color _kWarn = Color(0xFFFF9A3C);

final List<StationModel> _fakeStations = [
  for (final name in const [
    'MJ Radio',
    '80s Hits',
    'Wi-Fi Pop',
    'Lima FM',
    'King of Pop',
    'Moonwalk',
    'Dance Floor',
    'Neverland',
    'Smooth',
  ])
    StationModel(
      id: name.toLowerCase().replaceAll(' ', '_'),
      name: name,
      streamUrl: 'https://example.invalid/stream',
    ),
];

/// Önizlemede "ulaşılamıyor" sayılan istasyon.
const String _downId = 'dance_floor';

class _RadioScreenState extends State<RadioScreen> {
  String _selectedId = _fakeStations.first.id;
  WaveMode _mode = WaveMode.idle;
  int _pal = 0;
  double? _bpm = 110;
  bool _matched = true;
  bool _offline = false;
  Timer? _timer;

  StationModel get _selected =>
      _fakeStations.firstWhere((s) => s.id == _selectedId);

  bool _isDown(StationModel s) => s.id == _downId;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // ── Sahte çalma akışı (Adım 3'te audioHandler ile değişecek) ──

  void _start() {
    _timer?.cancel();
    setState(() => _mode = WaveMode.loading);
    _timer = Timer(const Duration(milliseconds: 1100), () {
      if (!mounted) return;
      setState(
        () => _mode = _isDown(_selected)
            ? WaveMode.unavailable
            : WaveMode.playing,
      );
    });
  }

  void _toggle() {
    if (_offline) return;
    if (_mode == WaveMode.playing) {
      _timer?.cancel();
      setState(() => _mode = WaveMode.idle);
    } else if (_mode != WaveMode.loading) {
      _start();
    }
  }

  void _onSelected(StationModel s) {
    setState(() => _selectedId = s.id);
    // Çalıyorken radyo değişirse yenisi çalar; çalmıyorsa yalnızca seçilir.
    if (_mode != WaveMode.idle) _start();
  }

  void _openSheet(String type) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text("$type penceresi Adım 3'te bağlanacak"),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _openDebug() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          void upd(VoidCallback f) {
            setState(f);
            setSheet(() {});
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Group(
                    title: 'Durum',
                    children: [
                      for (final m in WaveMode.values)
                        ChoiceChip(
                          label: Text(_modeLabels[m]!),
                          selected: _mode == m,
                          onSelected: (_) => upd(() {
                            _timer?.cancel();
                            _mode = m;
                          }),
                        ),
                      FilterChip(
                        label: const Text('İnternet yok'),
                        selected: _offline,
                        onSelected: (v) => upd(() => _offline = v),
                      ),
                    ],
                  ),
                  _Group(
                    title: 'Şarkı ve renk',
                    children: [
                      FilterChip(
                        label: const Text('Şarkı eşleşti'),
                        selected: _matched,
                        onSelected: (v) => upd(() => _matched = v),
                      ),
                      for (var i = 0; i < _palettes.length; i++)
                        ChoiceChip(
                          label: Text('Renk ${i + 1}'),
                          selected: _pal == i,
                          onSelected: (_) => upd(() => _pal = i),
                        ),
                    ],
                  ),
                  _Group(
                    title: 'Taklit ritim',
                    children: [
                      for (final b in _bpms)
                        ChoiceChip(
                          label: Text(
                            b == null ? 'Ritim yok' : '${b.toInt()} BPM',
                          ),
                          selected: _bpm == b,
                          onSelected: (_) => upd(() => _bpm = b),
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

  // ── Arayüz ──

  @override
  Widget build(BuildContext context) {
    final pal = _palettes[_pal];
    final top = Color.lerp(AppColors.background, pal[1], 0.22)!;
    final bottom = Color.lerp(
      Color.lerp(AppColors.background, Colors.black, 0.5)!,
      pal[2],
      0.12,
    )!;

    // Renk geçişleri 0,6 sn'de akar; çubuk ve panel aynı değerden beslenir.
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: top),
      duration: const Duration(milliseconds: 600),
      builder: (context, topC, _) => TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: bottom),
        duration: const Duration(milliseconds: 600),
        builder: (context, botC, _) =>
            _buildScaffold(context, pal, topC!, botC!),
      ),
    );
  }

  Widget _buildScaffold(
    BuildContext context,
    List<Color> pal,
    Color top,
    Color bottom,
  ) {
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final station = _selected;
    final down = _isDown(station);
    final mode = _offline ? WaveMode.idle : _mode;
    final playing = mode == WaveMode.playing;
    final loading = mode == WaveMode.loading;
    final matched = _matched && playing;
    final (songTitle, songSub, albumName) = _songs[_pal];

    String sub;
    if (_offline) {
      sub = 'Waiting for connection';
    } else if (mode == WaveMode.unavailable) {
      sub = 'Could not reach this station';
    } else if (down) {
      sub = 'Currently unavailable';
    } else if (loading) {
      sub = 'Connecting…';
    } else if (playing) {
      sub = matched ? songSub : 'Live';
    } else {
      sub = 'Tap to play';
    }

    final cover = _Cover(
      colors: pal,
      matched: matched,
      albumName: albumName,
      stationName: station.name,
      onTap: _toggle,
    );

    final selector = StationSelector(
      stations: _fakeStations,
      selectedId: _selectedId,
      onSelected: _onSelected,
      barColor: top,
      accent: pal[2],
      isDown: _isDown,
      showNotch: !landscape,
    );

    final info = _Info(
      name: station.name,
      song: matched ? songTitle : null,
      sub: sub,
      warn: down || mode == WaveMode.unavailable,
      accent: pal[2],
    );

    final wave = FlowWave(
      mode: mode,
      colors: pal,
      bpm: _bpm,
      height: landscape ? 56 : 84,
    );

    final play = GlassPlayButton(
      mode: mode,
      accent: pal[2],
      onPressed: _toggle,
      size: landscape ? 84 : 112,
    );

    final nav = _NavRow(enabled: matched, onTap: _openSheet);

    final Widget body;
    if (!landscape) {
      body = Column(
        children: [
          // Kapak, seçicinin saydam başlığının altına doğru uzar.
          Expanded(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(bottom: -kStationSelectorOverlap, child: cover),
              ],
            ),
          ),
          selector,
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [top, bottom],
              ),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  info,
                  wave,
                  const SizedBox(height: 8),
                  play,
                  const SizedBox(height: 4),
                  nav,
                ],
              ),
            ),
          ),
        ],
      );
    } else {
      body = Row(
        children: [
          Expanded(flex: 4, child: cover),
          Expanded(
            flex: 6,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [top, bottom],
                ),
              ),
              child: SafeArea(
                left: false,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: 420,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [selector, info, wave, play, nav],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Positioned.fill(child: body),
          if (_offline)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Material(
                color: const Color(0xFFC2410C),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'No internet connection',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.95),
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          // Önizleme ayarları (Adım 3'te kaldırılacak)
          Positioned(
            top: 0,
            right: 0,
            child: SafeArea(
              child: IconButton(
                tooltip: 'Önizleme ayarları',
                icon: const Icon(Icons.tune_rounded, color: Colors.white70),
                onPressed: _openDebug,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kapak yer tutucusu. Eşleşme varsa renkli kapak, yoksa radyonun sade zemini.
class _Cover extends StatelessWidget {
  const _Cover({
    required this.colors,
    required this.matched,
    required this.albumName,
    required this.stationName,
    required this.onTap,
  });

  final List<Color> colors;
  final bool matched;
  final String albumName;
  final String stationName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 600),
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: matched
              ? RadialGradient(
                  center: const Alignment(-0.4, -0.4),
                  radius: 1.2,
                  colors: [colors[1], colors[2], colors[0]],
                  stops: const [0.0, 0.5, 1.0],
                )
              : RadialGradient(
                  center: const Alignment(0, -0.2),
                  radius: 0.9,
                  colors: [
                    Color.lerp(AppColors.background, colors[1], 0.4)!,
                    AppColors.background,
                  ],
                ),
        ),
        child: SafeArea(
          bottom: false,
          child: matched
              ? Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 56, 0),
                    child: Text(
                      'ALBUM\nNAME\n($albumName)',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        height: 0.95,
                        fontWeight: FontWeight.w900,
                        shadows: [Shadow(color: Colors.black54, blurRadius: 12)],
                      ),
                    ),
                  ),
                )
              : Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.radio_rounded,
                          size: 64,
                          color: AppColors.textSub,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          stationName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.textMain,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// Radyo adı, (eşleşirse) şarkı adı ve durum satırı. Sabit yükseklik: durum
/// değişince alttaki parçalar kaymaz.
class _Info extends StatelessWidget {
  const _Info({
    required this.name,
    required this.song,
    required this.sub,
    required this.warn,
    required this.accent,
  });

  final String name;
  final String? song;
  final String sub;
  final bool warn;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 80,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Text(
                name,
                key: ValueKey(name),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'monospace',
                  color: accent,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            SizedBox(
              height: 28,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                child: Text(
                  song ?? '',
                  key: ValueKey(song),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textMain,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            Text(
              sub,
              style: TextStyle(
                color: warn ? _kWarn : AppColors.textSub,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lyrics / About / Info / Album. Arka planı yok: panelle bütünleşik.
/// Şarkı eşleşmediyse soluk ve basılamaz (düzen kaymasın diye gizlenmez).
class _NavRow extends StatelessWidget {
  const _NavRow({required this.enabled, required this.onTap});

  final bool enabled;
  final ValueChanged<String> onTap;

  static const _items = <(String, IconData, String)>[
    ('LRC', Icons.mic_none_rounded, 'Lyrics'),
    ('ABOUT', Icons.info_outline_rounded, 'About'),
    ('INFO', Icons.person_outline_rounded, 'Info'),
    ('ALBUM', Icons.album_rounded, 'Album'),
  ];

  @override
  Widget build(BuildContext context) {
    final color = AppColors.textSub.withValues(alpha: enabled ? 0.9 : 0.3);
    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            for (final (type, icon, label) in _items)
              Semantics(
                button: true,
                enabled: enabled,
                label: label,
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: enabled ? () => onTap(type) : null,
                  child: SizedBox(
                    width: 72,
                    height: 52,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, size: 22, color: color),
                        const SizedBox(height: 2),
                        Text(
                          label,
                          style: TextStyle(color: color, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(color: AppColors.textSub, fontSize: 12),
          ),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: children),
        ],
      ),
    );
  }
}
