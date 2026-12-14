import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:palette_generator/palette_generator.dart';

import '../../data/models/station_model.dart';
import '../../data/models/track_info.dart';
import '../../data/services/json_service.dart';
import '../../data/services/on_this_day_service.dart';
import '../../data/services/update_service.dart';
import '../../logic/health/station_health_service.dart';
import '../../service_locator.dart';
import '../theme/app_colors.dart';
import '../widgets/smart_equalizer.dart';
import '../widgets/on_this_day_startup_modal.dart';
import 'library_screen.dart';
import 'on_this_day_screen.dart';
import 'player_screen.dart';

// Arka plandaki kapak renginin yoğunluğu. Daha sakin istersen
// _kTintMaxLightness ve _kTintMaxSaturation değerlerini düşür.
const double _kTintMaxSaturation = 0.55;
const double _kTintMinLightness = 0.16;
const double _kTintMaxLightness = 0.26;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final JsonService _jsonService = JsonService();
  final OnThisDayService _onThisDayService = OnThisDayService();
  late final Future<List<StationModel>> _stationsFuture;

  /// Çalan radyonun (parça kapağı, yoksa logo) adresi. Arka plan buradan renk alır.
  final ValueNotifier<String?> _activeCover = ValueNotifier<String?>(null);

  @override
  void initState() {
    super.initState();
    _stationsFuture = _initData();
    // Kullanıcı önce ana ekranı görür, müzik başlar, sonra (varsa) güncelleme
    // kontrolü yapılır. UpdateService 7 günde bir kontrol eder.
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) UpdateService.checkForUpdate(context);
    });
    Future.delayed(const Duration(milliseconds: 800), _maybeShowOnThisDay);
  }

  @override
  void dispose() {
    _activeCover.dispose();
    super.dispose();
  }

  Future<void> _maybeShowOnThisDay() async {
    final showOnLaunch = await _onThisDayService.getShowOnLaunch();
    if (!showOnLaunch) return;
    final entries = await _onThisDayService.fetchTodaysEntries();
    if (entries.isEmpty || !mounted) return;
    showOnThisDayStartupModal(context, entries: entries);
  }

  Future<List<StationModel>> _initData() async {
    final stations = await _jsonService.fetchStations();
    final songs = await _jsonService.fetchSongs();
    final albums = await _jsonService.fetchAlbums();

    metadataService.setLocalDatabase(songs);
    metadataService.setAlbumDatabase(albums);
    metadataService.startGlobalTracking(stations);

    stationHealthService.start(stations);

    return stations;
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 10, 12, 6),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MJJ Radio',
                  style: TextStyle(
                    color: AppColors.textMain,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 1),
                Text(
                  'made in mjizle.com',
                  style: TextStyle(
                    color: Color(0x66ECEFF4), // %40, neredeyse görünmez
                    fontSize: 8,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'On This Day',
            icon: const Icon(Icons.calendar_today_outlined, size: 22),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const OnThisDayScreen()),
              );
            },
          ),
          IconButton(
            tooltip: 'Library',
            icon: const Icon(Icons.library_music_outlined, size: 22),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LibraryScreen()),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _CoverTintBackground(
        coverUrl: _activeCover,
        child: SafeArea(
          child: FutureBuilder<List<StationModel>>(
            future: _stationsFuture,
            builder: (context, snapshot) {
              if (snapshot.hasError || !snapshot.hasData) {
                return Column(
                  children: [
                    _buildHeader(),
                    Expanded(
                      child: Center(
                        child: snapshot.hasError
                            ? const Text(
                                'Could not load stations.',
                                style: TextStyle(color: AppColors.textSub),
                              )
                            : const CircularProgressIndicator(),
                      ),
                    ),
                  ],
                );
              }
              return _StationList(
                header: _buildHeader(),
                stations: snapshot.data!,
                activeCover: _activeCover,
              );
            },
          ),
        ),
      ),
    );
  }
}

// ============================================================
// KAPAK RENGİNDEN ARKA PLAN
// ============================================================

/// Çalan kapağın rengini ayıklayıp ekranın üst kısmına, laciverte karışan
/// yumuşak bir ton olarak uygular. Renkler önbelleğe alınır.
class _CoverTintBackground extends StatefulWidget {
  final ValueListenable<String?> coverUrl;
  final Widget child;

  const _CoverTintBackground({required this.coverUrl, required this.child});

  @override
  State<_CoverTintBackground> createState() => _CoverTintBackgroundState();
}

class _CoverTintBackgroundState extends State<_CoverTintBackground> {
  final Map<String, Color> _cache = {};
  Color _tint = AppColors.background;

  @override
  void initState() {
    super.initState();
    widget.coverUrl.addListener(_onCoverChanged);
    _onCoverChanged();
  }

  @override
  void dispose() {
    widget.coverUrl.removeListener(_onCoverChanged);
    super.dispose();
  }

  Future<void> _onCoverChanged() async {
    final url = widget.coverUrl.value;

    if (url == null || url.isEmpty) {
      _setTint(AppColors.background);
      return;
    }

    final cached = _cache[url];
    if (cached != null) {
      _setTint(cached);
      return;
    }

    try {
      final color = await _extractTint(url);
      // Bu arada başka bir kapağa geçildiyse eski sonucu uygulama.
      if (!mounted || widget.coverUrl.value != url) return;
      _cache[url] = color;
      _setTint(color);
    } catch (_) {
      // Renk çıkarılamazsa mevcut ton korunur.
    }
  }

  void _setTint(Color color) {
    if (!mounted || color == _tint) return;
    setState(() => _tint = color);
  }

  static Future<Color> _extractTint(String url) async {
    final ImageProvider provider = url.startsWith('http')
        ? CachedNetworkImageProvider(url)
        : AssetImage(url);

    final palette = await PaletteGenerator.fromImageProvider(
      provider,
      size: const Size(100, 100),
      maximumColorCount: 12,
    );

    final source =
        palette.darkMutedColor?.color ??
        palette.dominantColor?.color ??
        palette.vibrantColor?.color;
    if (source == null) return AppColors.background;

    final hsl = HSLColor.fromColor(source);
    return hsl
        .withSaturation(
          hsl.saturation.clamp(0.0, _kTintMaxSaturation).toDouble(),
        )
        .withLightness(
          hsl.lightness
              .clamp(_kTintMinLightness, _kTintMaxLightness)
              .toDouble(),
        )
        .toColor();
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: _tint),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeInOut,
      builder: (context, color, child) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color ?? AppColors.background, AppColors.background],
            stops: const [0.0, 0.65],
          ),
        ),
        child: child,
      ),
      child: widget.child,
    );
  }
}

// ============================================================
// İSTASYON LİSTESİ + MİNİ OYNATICI
// ============================================================
class _StationList extends StatelessWidget {
  /// Üst başlık (MJJ Radio + ikonlar). Dikeyde listenin üstünde,
  /// yatayda sol panelin üstünde gösterilir.
  final Widget header;
  final List<StationModel> stations;
  final ValueNotifier<String?> activeCover;

  const _StationList({
    required this.header,
    required this.stations,
    required this.activeCover,
  });

  Future<void> _play(StationModel station) async {
    try {
      await (audioHandler as dynamic).playStation(station);
    } catch (e) {
      debugPrint('Radyo başlatma hatası: $e');
    }
  }

  void _togglePlayback(bool isPlaying) {
    if (isPlaying) {
      audioHandler.pause();
    } else {
      audioHandler.play();
    }
  }

  void _openPlayer(
    BuildContext context,
    StationModel station,
    TrackInfo? track,
  ) {
    Navigator.push(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        reverseTransitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (_, _, _) => PlayerScreen(
          initialStation: station,
          stations: stations,
          initialTrack: track,
        ),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          ),
          child: child,
        ),
      ),
    );
  }

  bool _isDown(StationModel s) {
    final st = stationHealthService.healthOf(s.id).status;
    return st == StationStatus.down || st == StationStatus.hidden;
  }

  /// 5 başarısızlıktan sonra gizlenen istasyon (30 dk'da bir tekrar denenir,
  /// düzelirse servis durumunu ok yapar ve listeye kendiliğinden döner).
  bool _isHidden(StationModel s) =>
      stationHealthService.healthOf(s.id).status == StationStatus.hidden;

  /// Çalışanlar önde, çalışmayanlar (down/hidden) sonda. Kendi içlerinde
  /// orijinal sıra korunur (indeksle karşılaştırarak kararlı sıralama).
  List<StationModel> _sorted() {
    final indexed = stations.asMap().entries.toList()
      ..sort((a, b) {
        final byDown = (_isDown(a.value) ? 1 : 0).compareTo(
          _isDown(b.value) ? 1 : 0,
        );
        return byDown != 0 ? byDown : a.key.compareTo(b.key);
      });
    return indexed.map((e) => e.value).toList();
  }

  @override
  Widget build(BuildContext context) {
    // Sağlık durumu değişince liste yeniden sıralanır.
    return ListenableBuilder(
      listenable: stationHealthService,
      builder: (context, _) => _buildList(context),
    );
  }

  Widget _buildList(BuildContext context) {
    final sortedStations = _sorted();
    final offline = stationHealthService.offlineVisible;
    // İnternet var ama hiçbir radyoya ulaşılamıyor. İnternet yoksa o şerit öncelikli.
    final unreachable =
        !offline &&
        stationHealthService.network == NetworkState.stationsUnreachable;
    final bannerKind = offline
        ? _BannerKind.offline
        : unreachable
        ? _BannerKind.unreachable
        : _BannerKind.none;

    return StreamBuilder<Map<String, TrackInfo>>(
      stream: metadataService.globalStream,
      initialData: const {},
      builder: (context, metaSnapshot) {
        final metaMap = metaSnapshot.data ?? {};

        return StreamBuilder<MediaItem?>(
          stream: audioHandler.mediaItem,
          builder: (context, mediaSnapshot) {
            final activeUrl = mediaSnapshot.data?.id;
            final active = activeUrl == null
                ? null
                : stations.where((s) => s.streamUrl == activeUrl).firstOrNull;

            // Arka plan rengi için çalan kapağı bildir (parça kapağı, yoksa logo).
            final cover = active == null
                ? null
                : (metaMap[active.id]?.coverUrl ?? active.imageUrl);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted && activeCover.value != cover) {
                activeCover.value = cover;
              }
            });

            return StreamBuilder<PlaybackState>(
              stream: audioHandler.playbackState,
              builder: (context, playbackSnapshot) {
                final ps = playbackSnapshot.data?.processingState;
                final playing = playbackSnapshot.data?.playing ?? false;
                final isPlaying = active != null && playing;
                // Bağlanıyor / arabelleğe alıyor: spinner.
                final isLoading =
                    active != null &&
                    (ps == AudioProcessingState.loading ||
                        ps == AudioProcessingState.buffering);
                // Ses gerçekten gelmeye başladı: ekolayzır.
                final hasSound = isPlaying && ps == AudioProcessingState.ready;

                // Gizli istasyonlar listeden kalkar; ama şu an çalan istasyon
                // gizli işaretlense bile (yeni seçildi, 5. hata geldi) kalır.
                final visibleStations = sortedStations
                    .where((s) => !_isHidden(s) || s.id == active?.id)
                    .toList();

                final listPane = Stack(
                  children: [
                    ListView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                      itemCount: visibleStations.length,
                      itemBuilder: (context, index) {
                        final station = visibleStations[index];
                        final track = metaMap[station.id];
                        final isActive = active?.id == station.id;

                        return _StationRow(
                          station: station,
                          track: track,
                          isDown: _isDown(station),
                          offline: offline,
                          isActive: isActive,
                          isPlaying: isActive && isPlaying,
                          isLoading: isActive && isLoading,
                          hasSound: isActive && hasSound,
                          onTap: () {
                            if (isActive) {
                              _openPlayer(context, station, track);
                            } else {
                              _play(station);
                            }
                          },
                          onButton: () {
                            if (isActive) {
                              _togglePlayback(isPlaying);
                            } else {
                              _play(station);
                            }
                          },
                        );
                      },
                    ),
                    if (visibleStations.isEmpty)
                      const Center(
                        child: Text(
                          'No stations available right now.',
                          style: TextStyle(
                            color: AppColors.textSub,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    // Listeyi itmeden üstüne biner, tıklamayı engellemez.
                    Positioned(
                      top: 6,
                      left: 16,
                      right: 16,
                      child: _OfflineBanner(kind: bannerKind),
                    ),
                  ],
                );

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final landscape =
                        constraints.maxWidth > constraints.maxHeight;

                    // ── DİKEY: başlık, liste, altta mini oynatıcı ──
                    if (!landscape) {
                      return Column(
                        children: [
                          header,
                          Expanded(child: listPane),
                          if (active != null)
                            _MiniPlayer(
                              station: active,
                              track: metaMap[active.id],
                              isPlaying: isPlaying,
                              isLoading: isLoading,
                              hasSound: hasSound,
                              onOpen: () => _openPlayer(
                                context,
                                active,
                                metaMap[active.id],
                              ),
                              onToggle: () => _togglePlayback(isPlaying),
                            ),
                        ],
                      );
                    }

                    // ── YATAY: solda başlık + "şu an çalıyor", sağda liste ──
                    final leftW = (constraints.maxWidth * 0.38)
                        .clamp(280.0, 380.0)
                        .toDouble();
                    return Row(
                      children: [
                        SizedBox(
                          width: leftW,
                          child: Column(
                            children: [
                              header,
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    0,
                                    16,
                                    12,
                                  ),
                                  child: active == null
                                      ? const _NowPlayingPlaceholder()
                                      : _NowPlayingCard(
                                          station: active,
                                          track: metaMap[active.id],
                                          isPlaying: isPlaying,
                                          isLoading: isLoading,
                                          hasSound: hasSound,
                                          onOpen: () => _openPlayer(
                                            context,
                                            active,
                                            metaMap[active.id],
                                          ),
                                          onToggle: () =>
                                              _togglePlayback(isPlaying),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(child: listPane),
                      ],
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

// ============================================================
// İNTERNET YOK ŞERİDİ
// ============================================================

enum _BannerKind { none, offline, unreachable }

/// Animasyonsuz, sadece yumuşak fade. Tıklamayı geçirir.
/// Kaybolurken son mesajını korur, böylece fade sırasında yazı değişmez.
class _OfflineBanner extends StatefulWidget {
  final _BannerKind kind;

  const _OfflineBanner({required this.kind});

  @override
  State<_OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends State<_OfflineBanner> {
  late _BannerKind _shown;

  @override
  void initState() {
    super.initState();
    _shown = widget.kind == _BannerKind.none
        ? _BannerKind.offline
        : widget.kind;
  }

  @override
  void didUpdateWidget(_OfflineBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.kind != _BannerKind.none) _shown = widget.kind;
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.kind != _BannerKind.none;
    final unreachable = _shown == _BannerKind.unreachable;

    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: visible ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: AppColors.surfaceHigh.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                unreachable ? Icons.cloud_off_rounded : Icons.wifi_off_rounded,
                size: 16,
                color: const Color(0xFFFFB74D),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  unreachable
                      ? 'Could not reach any station. Retrying...'
                      : 'No internet connection',
                  style: const TextStyle(
                    color: Color(0xFFFFB74D),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// SATIR
// ============================================================
class _StationRow extends StatelessWidget {
  final StationModel station;
  final TrackInfo? track;
  final bool isDown;
  final bool offline;
  final bool isActive;
  final bool isPlaying;
  final bool isLoading;
  final bool hasSound;
  final VoidCallback onTap;
  final VoidCallback onButton;

  const _StationRow({
    required this.station,
    required this.track,
    required this.isDown,
    required this.offline,
    required this.isActive,
    required this.isPlaying,
    required this.isLoading,
    required this.hasSound,
    required this.onTap,
    required this.onButton,
  });

  @override
  Widget build(BuildContext context) {
    final title = track?.title ?? station.desc ?? station.name;
    // Önce çalan parçanın kapağı, yoksa radyo logosu.
    final coverUrl = track?.coverUrl ?? station.imageUrl;
    // Etiket sadece gerçekten bozuk istasyonlarda; internet yokken yalnızca soluk.
    final unavailable = isDown && !isActive && !offline;
    final dimmed = (isDown || offline) && !isActive;

    return AnimatedOpacity(
      opacity: dimmed ? 0.55 : 1.0,
      duration: const Duration(milliseconds: 400),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Material(
          color: isActive
              ? Colors.white.withValues(alpha: 0.07)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  _Artwork(url: coverUrl, size: 52, radius: 12),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          unavailable ? 'Currently unavailable' : title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: unavailable
                                ? const Color(0xFFFFB74D)
                                : (isActive
                                      ? AppColors.accentSoft
                                      : AppColors.textMain),
                            fontSize: 15,
                            fontWeight: unavailable
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          station.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textSub,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (isActive) ...[
                    _PlayStatus(isLoading: isLoading, hasSound: hasSound),
                    const SizedBox(width: 8),
                  ],
                  _RoundButton(
                    isActive: isActive,
                    isPlaying: isPlaying,
                    onTap: onButton,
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

// ============================================================
// MİNİ OYNATICI
// ============================================================
class _MiniPlayer extends StatelessWidget {
  final StationModel station;
  final TrackInfo? track;
  final bool isPlaying;
  final bool isLoading;
  final bool hasSound;
  final VoidCallback onOpen;
  final VoidCallback onToggle;

  const _MiniPlayer({
    required this.station,
    required this.track,
    required this.isPlaying,
    required this.isLoading,
    required this.hasSound,
    required this.onOpen,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final title = track?.title ?? station.desc ?? station.name;
    final coverUrl = track?.coverUrl ?? station.imageUrl;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Material(
        color: AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Hero(
                  tag: 'cover_${station.id}',
                  child: Material(
                    type: MaterialType.transparency,
                    child: _Artwork(url: coverUrl, size: 48, radius: 10),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        layoutBuilder: (current, previous) => Stack(
                          alignment: Alignment.centerLeft,
                          children: [...previous, if (current != null) current],
                        ),
                        child: Text(
                          title,
                          key: ValueKey(title),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textMain,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        station.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSub,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _PlayStatus(isLoading: isLoading, hasSound: hasSound),
                const SizedBox(width: 8),
                _RoundButton(
                  isActive: true,
                  isPlaying: isPlaying,
                  onTap: onToggle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// OYNATMA DURUMU (spinner / ekolayzır) + YATAY "ŞU AN ÇALIYOR"
// ============================================================

/// Sabit boyutlu yuva: bağlanırken dönen halka, ses gelince ekolayzır,
/// diğer durumlarda boş. Yuva sabit olduğu için düzen kaymaz.
class _PlayStatus extends StatelessWidget {
  final bool isLoading;
  final bool hasSound;

  const _PlayStatus({required this.isLoading, required this.hasSound});

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (isLoading) {
      child = SizedBox(
        key: const ValueKey('loading'),
        width: 16,
        height: 16,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: AppColors.accentSoft,
        ),
      );
    } else if (hasSound) {
      child = SmartEqualizer(
        key: const ValueKey('eq'),
        isPlaying: true,
        color: AppColors.accentSoft,
        barCount: 5,
        barWidth: 2.5,
        barMargin: 1.0,
        minHeight: 3.0,
        amplitude: 14.0,
      );
    } else {
      child = const SizedBox.shrink(key: ValueKey('none'));
    }

    return SizedBox(
      width: 28,
      height: 22,
      child: Center(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: child,
        ),
      ),
    );
  }
}

/// Yatay düzende sol panel: büyük kapak, parça/radyo adı, durum, oynat butonu.
class _NowPlayingCard extends StatelessWidget {
  final StationModel station;
  final TrackInfo? track;
  final bool isPlaying;
  final bool isLoading;
  final bool hasSound;
  final VoidCallback onOpen;
  final VoidCallback onToggle;

  const _NowPlayingCard({
    required this.station,
    required this.track,
    required this.isPlaying,
    required this.isLoading,
    required this.hasSound,
    required this.onOpen,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final title = track?.title ?? station.desc ?? station.name;
    final coverUrl = track?.coverUrl ?? station.imageUrl;

    return LayoutBuilder(
      builder: (context, c) {
        // Kapak: kalan yüksekliğe ve genişliğe göre kare.
        var side = c.maxHeight - 124;
        if (side > c.maxWidth) side = c.maxWidth;
        if (side > 280) side = 280;
        if (side < 96) side = 96;

        return Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: side,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onOpen,
                    child: Hero(
                      tag: 'cover_${station.id}',
                      child: Material(
                        type: MaterialType.transparency,
                        child: _Artwork(url: coverUrl, size: side, radius: 18),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onOpen,
                    child: Column(
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.textMain,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          station.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.textSub,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _PlayStatus(isLoading: isLoading, hasSound: hasSound),
                      const SizedBox(width: 12),
                      _RoundButton(
                        isActive: true,
                        isPlaying: isPlaying,
                        onTap: onToggle,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Henüz radyo seçilmediyse yatay sol panelde gösterilir.
class _NowPlayingPlaceholder extends StatelessWidget {
  const _NowPlayingPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.radio_rounded,
            size: 40,
            color: AppColors.textSub.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 10),
          const Text(
            'Select a station',
            style: TextStyle(color: AppColors.textSub, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// KÜÇÜK PARÇALAR
// ============================================================

/// Aktifse dolu mavi daire (oynat/duraklat), değilse sade oynat ikonu.
class _RoundButton extends StatelessWidget {
  final bool isActive;
  final bool isPlaying;
  final VoidCallback onTap;

  const _RoundButton({
    required this.isActive,
    required this.isPlaying,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isActive ? AppColors.accent : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Icon(
          isActive && isPlaying
              ? Icons.pause_rounded
              : Icons.play_arrow_rounded,
          color: isActive ? Colors.white : AppColors.textSub,
          size: isActive ? 22 : 28,
        ),
      ),
    );
  }
}

/// Asset veya ağ görselini aynı yerden yükler. Görsel değişince yumuşakça
/// geçiş yapar, hata/boş durumda yer tutucu gösterir.
class _Artwork extends StatelessWidget {
  final String? url;
  final double size;
  final double radius;

  const _Artwork({required this.url, required this.size, required this.radius});

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      color: AppColors.surfaceHigh,
      child: Icon(
        Icons.music_note_rounded,
        color: AppColors.textSub,
        size: size * 0.45,
      ),
    );

    final u = url;
    final Widget image;
    if (u == null || u.isEmpty) {
      image = placeholder;
    } else if (u.startsWith('http')) {
      image = CachedNetworkImage(
        imageUrl: u,
        width: size,
        height: size,
        fit: BoxFit.cover,
        placeholder: (_, _) => placeholder,
        errorWidget: (_, _, _) => placeholder,
      );
    } else {
      image = Image.asset(
        u,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: KeyedSubtree(key: ValueKey(u ?? ''), child: image),
      ),
    );
  }
}
