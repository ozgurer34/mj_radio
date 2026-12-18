import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../widgets/flow_wave.dart';

/// ADIM 1: Önizleme iskeleti. Henüz ses/istasyon mantığına bağlı değil;
/// yalnızca yeni tasarımın zemini ve akışkan dalga animasyonu denenir.
/// Sonraki adımlarda içi gerçek verilerle doldurulacak.
class RadioScreen extends StatefulWidget {
  const RadioScreen({super.key});

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

/// Her palet: [sol, orta, sağ] = kapağın 3 baskın rengi.
/// Panel üstü orta rengi, panel altı sağ rengi kullanır.
const List<List<Color>> _palettes = [
  [Color(0xFF2BB5FF), Color(0xFFFF4F9A), Color(0xFFFFB020)],
  [Color(0xFFFF6A3D), Color(0xFF7CF29A), Color(0xFFF2E35C)],
  [Color(0xFF35E0D2), Color(0xFFB07CFF), Color(0xFFFF7AB8)],
];

const Map<WaveMode, String> _modeLabels = {
  WaveMode.idle: 'Çalmıyor',
  WaveMode.loading: 'Yükleniyor',
  WaveMode.playing: 'Çalıyor',
  WaveMode.unavailable: 'Ulaşılamıyor',
};

const List<double?> _bpms = [null, 90, 110, 128];

class _RadioScreenState extends State<RadioScreen> {
  WaveMode _mode = WaveMode.idle;
  int _pal = 0;
  double? _bpm = 110;

  @override
  Widget build(BuildContext context) {
    final pal = _palettes[_pal];
    final top = Color.lerp(AppColors.background, pal[1], 0.22)!;
    final bottom = Color.lerp(
      Color.lerp(AppColors.background, Colors.black, 0.5)!,
      pal[2],
      0.12,
    )!;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          // Kapak yer tutucusu
          Expanded(
            flex: 5,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 600),
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.4, -0.4),
                  radius: 1.2,
                  colors: [pal[1], pal[2], pal[0]],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
              child: const SafeArea(
                bottom: false,
                child: Center(
                  child: Text(
                    'KAPAK (örnek)',
                    style: TextStyle(
                      color: AppColors.textMain,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Çentikten aşağısı tek gradyan (çentik sonraki adımda)
          Expanded(
            flex: 6,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 600),
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [top, bottom],
                ),
              ),
              child: SafeArea(
                top: false,
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  children: [
                    FlowWave(
                      mode: _mode,
                      colors: pal,
                      bpm: _bpm,
                      height: 96,
                    ),
                    const SizedBox(height: 16),
                    _Group(
                      title: 'Durum',
                      children: [
                        for (final m in WaveMode.values)
                          ChoiceChip(
                            label: Text(_modeLabels[m]!),
                            selected: _mode == m,
                            onSelected: (_) => setState(() => _mode = m),
                          ),
                      ],
                    ),
                    _Group(
                      title: 'Renk',
                      children: [
                        for (var i = 0; i < _palettes.length; i++)
                          ChoiceChip(
                            label: Text('Renk ${i + 1}'),
                            selected: _pal == i,
                            onSelected: (_) => setState(() => _pal = i),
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
                            onSelected: (_) => setState(() => _bpm = b),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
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
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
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
