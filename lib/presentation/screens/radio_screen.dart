import 'dart:async';
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/station_model.dart';
import '../../data/models/track_info.dart';
import '../../data/services/json_service.dart';
import '../../data/services/on_this_day_service.dart';
import '../../data/services/sleep_timer_service.dart';
import '../../data/services/update_service.dart';
import '../../logic/health/station_health_service.dart';
import '../../service_locator.dart';
import '../theme/app_colors.dart';
import '../theme/cover_palette.dart';
import '../widgets/flow_wave.dart';
import '../widgets/glass_play_button.dart';
import '../widgets/on_this_day_startup_modal.dart';
import '../widgets/player_modals/album_modal.dart';
import '../widgets/player_modals/details_modal.dart';
import '../widgets/player_modals/sleep_timer_modal.dart';
import '../widgets/station_selector.dart';
import 'library_screen.dart';
import 'on_this_day_screen.dart';

const Color _kWarn = Color(0xFFFFB74D);
const Color _kTextSubModal = Color(0xFFD8DEE9);

/// AnimatedSwitcher'ın varsayılan geçişi, FadeTransition'a çocuğun anahtarını
/// verir. Hızlı A→B→A değişimlerinde (örn. radyolar arasında hızlı kaydırınca
/// şarkı adı boş→dolu→boş) solmakta olan eski çocukla yenisi aynı anahtarı
/// taşıyıp "Duplicate keys found" hatası verir. Anahtarsız geçişte
/// AnimatedSwitcher kendi benzersiz sayaç anahtarını kullanır.
Widget _fadeNoKey(Widget child, Animation<double> animation) =>
    FadeTransition(opacity: animation, child: child);

/// YENİ ANA EKRAN: tek sayfa. Üstte kapak, altında çentikli radyo seçici,
/// radyo/şarkı adı, dalga, büyük çal düğmesi ve Lyrics/About/Info/Album.
///
/// Home'un yaptığı başlatma işleri (istasyonlar, şarkı veritabanı, metadata
/// ve sağlık takibi, güncelleme kontrolü, Tarihte Bugün açılış penceresi)
/// burada aynen yapılır. Mantık katmanı (audio_handler, sağlık, metadata)
/// değişmedi, yalnızca okunur.
class RadioScreen extends StatefulWidget {
  const RadioScreen({super.key});

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> {
  final JsonService _jsonService = JsonService();
  final OnThisDayService _onThisDayService = OnThisDayService();
  late final Future<List<StationModel>> _stationsFuture;

  @override
  void initState() {
    super.initState();
    _stationsFuture = _initData();
    // Home ile aynı: önce ekran, sonra (varsa) güncelleme kontrolü.
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) UpdateService.checkForUpdate(context);
    });
    Future.delayed(const Duration(milliseconds: 800), _maybeShowOnThisDay);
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

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<StationModel>>(
      future: _stationsFuture,
      builder: (context, snap) {
        if (snap.hasError) return const _Message('Could not load stations.');
        if (!snap.hasData) return const _Message(null);
        if (snap.data!.isEmpty) {
          return const _Message('No stations available right now.');
        }
        return _RadioView(stations: snap.data!);
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String? text;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: text == null
            ? const CircularProgressIndicator()
            : Text(text!, style: const TextStyle(color: AppColors.textSub)),
      ),
    );
  }
}

/// Şarkı veritabanından küçük bilgiler (albüm adı, isteğe bağlı tempo).
class _SongMeta {
  const _SongMeta(this.album, this.bpm);

  final String? album;
  final double? bpm;
}

class _RadioView extends StatefulWidget {
  const _RadioView({required this.stations});

  final List<StationModel> stations;

  @override
  State<_RadioView> createState() => _RadioViewState();
}

class _RadioViewState extends State<_RadioView> {
  late String _selectedId;

  /// Kullanıcının başlattığı, henüz bitmemiş playStation çağrıları. Bu
  /// sürede ses servisinin istasyonu seçimi geri çekmesin diye sayılır.
  int _switching = 0;

  String? _lastActiveUrl;
  StreamSubscription<MediaItem?>? _mediaSub;

  CoverPalette _palette = CoverPalette.fallback;
  String? _colorUrl;

  final Map<String, _SongMeta> _songMetaCache = {};

  // ── Yardımcılar ──

  bool _isDown(StationModel s) {
    final st = stationHealthService.healthOf(s.id).status;
    return st == StationStatus.down || st == StationStatus.hidden;
  }

  StationModel? _byUrl(String? url) {
    if (url == null) return null;
    return widget.stations.where((s) => s.streamUrl == url).firstOrNull;
  }

  StationModel get _selected => widget.stations.firstWhere(
    (s) => s.id == _selectedId,
    orElse: () => widget.stations.first,
  );

  /// Kaydırma listesi: bozuk (down/hidden) istasyonlar çıkarılmış hali;
  /// seçili istasyon bozulsa bile listede kalır (Player ile aynı kural).
  List<StationModel> _playable() {
    final list = widget.stations
        .where((s) => s.id == _selectedId || !_isDown(s))
        .toList();
    return list.isEmpty ? widget.stations : list;
  }

  _SongMeta _songMeta(String title) {
    return _songMetaCache.putIfAbsent(title, () {
      final d = metadataService.getSongDetails(title);
      final album = d?['album']?.toString();
      final b = d?['bpm'];
      final bpm = b is num
          ? (b > 0 ? b.toDouble() : null)
          : (b is String ? double.tryParse(b) : null);
      return _SongMeta(album == null || album.isEmpty ? null : album, bpm);
    });
  }

  // ── Yaşam döngüsü ──

  @override
  void initState() {
    super.initState();
    final url = audioHandler.mediaItem.value?.id;
    _lastActiveUrl = url;
    final active = _byUrl(url);
    _selectedId =
        (active ??
                widget.stations.where((s) => !_isDown(s)).firstOrNull ??
                widget.stations.first)
            .id;
    _mediaSub = audioHandler.mediaItem.listen(_onMediaItem);
  }

  @override
  void dispose() {
    _mediaSub?.cancel();
    super.dispose();
  }

  /// Ses servisi başka bir istasyona geçtiğinde (yedek istasyon, toparlanma)
  /// seçim de oraya kayar. Yalnızca çalan istasyon DEĞİŞTİĞİNDE: parça adı
  /// değişince (aynı istasyon) gezinen kullanıcı geri çekilmez.
  void _onMediaItem(MediaItem? item) {
    final url = item?.id;
    if (url == _lastActiveUrl) return;
    _lastActiveUrl = url;
    _syncToActive();
  }

  void _syncToActive() {
    if (!mounted || _switching > 0) return;
    final active = _byUrl(audioHandler.mediaItem.value?.id);
    if (active != null && active.id != _selectedId) {
      setState(() => _selectedId = active.id);
    }
  }

  // ── Eylemler ──

  Future<void> _play(StationModel s) async {
    setState(() => _switching++);
    try {
      // Home ve Player ile aynı çağrı biçimi.
      await (audioHandler as dynamic).playStation(s);
    } catch (e) {
      debugPrint('Radyo başlatma hatası: $e');
    }
    if (!mounted) return;
    setState(() => _switching--);
    _syncToActive();
  }

  bool _isPlayingOrBusy() {
    final ps = audioHandler.playbackState.value;
    return ps.playing ||
        ps.processingState == AudioProcessingState.loading ||
        ps.processingState == AudioProcessingState.buffering;
  }

  void _toggle() {
    if (_isPlayingOrBusy()) {
      audioHandler.pause(); // bağlanırken dokunmak da iptal eder
    } else {
      _play(_selected);
    }
  }

  void _onSelected(StationModel s) {
    if (s.id == _selectedId) return;
    setState(() => _selectedId = s.id);
    // Çalıyorken (ya da bağlanırken) radyo değişirse yenisi çalar;
    // çalmıyorsa yalnızca seçilir.
    if (_isPlayingOrBusy() || _switching > 0) _play(s);
  }

  /// Kapağı sağa/sola kaydırınca komşu radyoya geçer (dir: +1 sonraki).
  void _swipeStation(int dir) {
    final list = _playable();
    if (list.length < 2) return;
    final i = list.indexWhere((s) => s.id == _selectedId);
    _onSelected(list[((i < 0 ? 0 : i) + dir) % list.length]);
  }

  void _openSleep() {
    final start = Color.lerp(AppColors.background, _palette.mid, 0.30)!;
    final end = Color.lerp(start, Colors.black, 0.7)!;
    showSleepTimerModal(
      context,
      bgStart: start,
      bgEnd: end,
      accent: _palette.mid,
      textMain: AppColors.textMain,
      textSub: _kTextSubModal,
      buttonBg: AppColors.surfaceHigh,
    );
  }

  void _openScreen(Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  void _openModal(String type, TrackInfo track) {
    final start = Color.lerp(AppColors.background, _palette.mid, 0.30)!;
    final end = Color.lerp(start, Colors.black, 0.7)!;
    if (type == 'ALBUM') {
      showAlbumModal(
        context,
        track: track,
        bgStart: start,
        bgEnd: end,
        accent: _palette.mid,
        textMain: AppColors.textMain,
        textSub: _kTextSubModal,
        buttonBg: AppColors.surfaceHigh,
      );
    } else {
      showDetailsModal(
        context,
        type: type,
        track: track,
        bgStart: start,
        bgEnd: end,
        accent: _palette.mid,
        textMain: AppColors.textMain,
        textSub: _kTextSubModal,
      );
    }
  }

  void _ensurePalette(String? url) {
    if (url == _colorUrl) return;
    _colorUrl = url;
    if (url == null || url.isEmpty) {
      if (mounted) setState(() => _palette = CoverPalette.fallback);
      return;
    }
    CoverPalette.fromUrl(url).then((p) {
      if (!mounted || _colorUrl != url) return;
      setState(() => _palette = p);
    });
  }

  // ── Arayüz ──

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: stationHealthService,
      builder: (context, _) => StreamBuilder<Map<String, TrackInfo>>(
        stream: metadataService.globalStream,
        initialData: const {},
        builder: (context, metaSnap) => StreamBuilder<MediaItem?>(
          stream: audioHandler.mediaItem,
          initialData: audioHandler.mediaItem.value,
          builder: (context, mediaSnap) => StreamBuilder<PlaybackState>(
            stream: audioHandler.playbackState,
            initialData: audioHandler.playbackState.value,
            builder: (context, psSnap) => _buildScreen(
              context,
              metaSnap.data ?? const {},
              mediaSnap.data,
              psSnap.data ?? audioHandler.playbackState.value,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScreen(
    BuildContext context,
    Map<String, TrackInfo> metaMap,
    MediaItem? item,
    PlaybackState ps,
  ) {
    final selected = _selected;
    final active = _byUrl(item?.id);
    final activeIsSelected = active?.id == selected.id;

    // Yalnızca seçili radyonun parçası gösterilir.
    final track = metaMap[selected.id];
    final matched = track != null && track.isLocalMatch;
    final meta = matched ? _songMeta(track.title) : null;

    // ── Durum → dalga/düğme modu ──
    final busy =
        ps.processingState == AudioProcessingState.loading ||
        ps.processingState == AudioProcessingState.buffering;
    final isError = ps.processingState == AudioProcessingState.error;
    final offline = stationHealthService.offlineVisible;
    final unreachable =
        !offline &&
        stationHealthService.network == NetworkState.stationsUnreachable;

    WaveMode mode;
    if (activeIsSelected) {
      if (isError) {
        mode = WaveMode.unavailable;
      } else if (busy) {
        mode = WaveMode.loading;
      } else if (ps.playing &&
          ps.processingState == AudioProcessingState.ready) {
        mode = WaveMode.playing;
      } else {
        mode = _isDown(selected) ? WaveMode.unavailable : WaveMode.idle;
      }
    } else if (_switching > 0) {
      mode = WaveMode.loading;
    } else {
      mode = _isDown(selected) ? WaveMode.unavailable : WaveMode.idle;
    }
    if (offline && mode == WaveMode.unavailable) mode = WaveMode.idle;

    String sub;
    switch (mode) {
      case WaveMode.unavailable:
        sub = activeIsSelected && isError
            ? (ps.errorMessage ?? 'This stream is not playing right now.')
            : 'Currently unavailable';
      case WaveMode.loading:
        sub = 'Connecting…';
      case WaveMode.playing:
        sub = matched ? (meta?.album ?? track.artist) : 'Live';
      case WaveMode.idle:
        sub = offline ? 'Waiting for connection' : 'Tap to play';
    }

    // ── Renkler ──
    final colorUrl = matched ? track.coverUrl : selected.imageUrl;
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensurePalette(colorUrl));
    final pal = _palette.colors;
    final top = Color.lerp(AppColors.background, _palette.mid, 0.22)!;
    final bottom = Color.lerp(
      Color.lerp(AppColors.background, Colors.black, 0.5)!,
      _palette.right,
      0.12,
    )!;

    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: top),
      duration: const Duration(milliseconds: 600),
      builder: (context, topC, _) => TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: bottom),
        duration: const Duration(milliseconds: 600),
        builder: (context, botC, _) => _layout(
          context: context,
          top: topC!,
          bottom: botC!,
          pal: pal,
          selected: selected,
          track: track,
          matched: matched,
          meta: meta,
          mode: mode,
          sub: sub,
          bannerKind: offline
              ? _BannerKind.offline
              : unreachable
              ? _BannerKind.unreachable
              : _BannerKind.none,
        ),
      ),
    );
  }

  Widget _layout({
    required BuildContext context,
    required Color top,
    required Color bottom,
    required List<Color> pal,
    required StationModel selected,
    required TrackInfo? track,
    required bool matched,
    required _SongMeta? meta,
    required WaveMode mode,
    required String sub,
    required _BannerKind bannerKind,
  }) {
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    final cover = _Cover(
      url: matched ? track?.coverUrl : null,
      logoUrl: selected.imageUrl,
      colors: pal,
      onTap: _toggle,
      onSwipe: _swipeStation,
      actions: _CoverActions(
        accent: _palette.right,
        onToday: () => _openScreen(const OnThisDayScreen()),
        onLibrary: () => _openScreen(const LibraryScreen()),
        onSleep: _openSleep,
      ),
    );

    final selector = StationSelector(
      stations: _playable(),
      selectedId: _selectedId,
      onSelected: _onSelected,
      barColor: top,
      accent: _palette.right,
      isDown: _isDown,
      showNotch: !landscape,
    );

    final info = _Info(
      name: selected.name,
      song: matched ? track?.title : null,
      sub: sub,
      warn: mode == WaveMode.unavailable,
      accent: _palette.right,
    );

    final wave = FlowWave(
      mode: mode,
      colors: pal,
      bpm: meta?.bpm,
      trackToken: track?.title,
      height: landscape ? 56 : 84,
    );

    final play = GlassPlayButton(
      mode: mode,
      accent: _palette.right,
      onPressed: _toggle,
      size: landscape ? 84 : 112,
    );

    final nav = _NavRow(
      enabled: matched,
      onTap: (type) {
        if (track != null) _openModal(type, track);
      },
    );

    final panelGradient = BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, bottom],
      ),
    );

    final Widget body;
    if (!landscape) {
      body = LayoutBuilder(
        builder: (context, c) {
          // Albüm kapakları kare: görünen kapak (çentik çubuğuna kadar)
          // ekran genişliği kadar olur. Alt kısım sığmazsa kapak küçülür.
          final lowerMin =
              kStationSelectorHeight +
              80 + // bilgi
              84 + // dalga
              136 + // çal düğmesi alanı
              60 + // alt düğmeler
              MediaQuery.paddingOf(context).bottom;
          final coverBox = math.max(
            120.0,
            math.min(
              c.maxWidth - kStationSelectorOverlap,
              c.maxHeight - lowerMin,
            ),
          );
          return Column(
            children: [
              // Kapak, seçicinin saydam başlığının altına doğru uzar.
              SizedBox(
                height: coverBox,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      bottom: -kStationSelectorOverlap,
                      child: cover,
                    ),
                  ],
                ),
              ),
              selector,
              // Artan boşluk çal düğmesinin etrafına dağılır.
              Expanded(
                child: DecoratedBox(
                  decoration: panelGradient,
                  child: SafeArea(
                    top: false,
                    child: Column(
                      children: [
                        info,
                        wave,
                        Expanded(
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: play,
                            ),
                          ),
                        ),
                        nav,
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
    } else {
      body = Row(
        children: [
          Expanded(flex: 4, child: cover),
          Expanded(
            flex: 6,
            child: DecoratedBox(
              decoration: panelGradient,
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
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.only(top: 52, left: 16, right: 16),
                child: _StatusBanner(kind: bannerKind),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// KAPAK
// ============================================================

/// Eşleşen şarkının kapağı; yoksa radyonun logosu renkli zeminde.
class _Cover extends StatelessWidget {
  const _Cover({
    required this.url,
    required this.logoUrl,
    required this.colors,
    required this.onTap,
    required this.onSwipe,
    required this.actions,
  });

  final String? url;
  final String? logoUrl;
  final List<Color> colors;
  final VoidCallback onTap;
  final ValueChanged<int> onSwipe;

  /// Kapağın sağ üst köşesine binen küçük düğmeler (ayrı alan açmaz).
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    final hasCover = url != null && url!.isNotEmpty;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 300) onSwipe(v < 0 ? 1 : -1);
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 600),
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.2),
                radius: 0.95,
                colors: [
                  Color.lerp(AppColors.background, colors[1], 0.45)!,
                  AppColors.background,
                ],
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 500),
            transitionBuilder: _fadeNoKey,
            child: hasCover
                ? SizedBox.expand(
                    key: ValueKey(url),
                    child: _CoverImage(url: url!),
                  )
                : Center(
                    key: ValueKey('logo-$logoUrl'),
                    child: _LogoDisc(url: logoUrl),
                  ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.only(top: 2, right: 10),
                child: actions,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kapağın sağ üstündeki yarı saydam yuvarlak düğmeler:
/// Uyku zamanlayıcı (açıksa kalan süre), Tarihte Bugün, Kütüphane.
class _CoverActions extends StatelessWidget {
  const _CoverActions({
    required this.accent,
    required this.onToday,
    required this.onLibrary,
    required this.onSleep,
  });

  final Color accent;
  final VoidCallback onToday;
  final VoidCallback onLibrary;
  final VoidCallback onSleep;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ValueListenableBuilder<Duration?>(
          valueListenable: sleepTimerService.remainingTime,
          builder: (context, remaining, _) {
            if (remaining == null) {
              return _RoundButton(
                icon: Icons.bedtime_outlined,
                label: 'Sleep timer',
                onTap: onSleep,
              );
            }
            // Zamanlayıcı açık: kalan süre rozeti
            return Semantics(
              button: true,
              label: 'Sleep timer',
              child: Material(
                color: Colors.black.withValues(alpha: 0.4),
                shape: StadiumBorder(
                  side: BorderSide(color: accent.withValues(alpha: 0.6)),
                ),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: onSleep,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: SizedBox(
                      height: 32,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.bedtime_rounded, size: 14, color: accent),
                          const SizedBox(width: 5),
                          Text(
                            sleepTimerService.formattedTime,
                            style: TextStyle(
                              color: accent,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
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
        const SizedBox(width: 12),
        _RoundButton(
          icon: Icons.calendar_today_outlined,
          label: 'On This Day',
          onTap: onToday,
        ),
        const SizedBox(width: 12),
        _RoundButton(
          icon: Icons.library_music_outlined,
          label: 'Library',
          onTap: onLibrary,
        ),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.black.withValues(alpha: 0.4),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(
              icon,
              size: 17,
              color: Colors.white.withValues(alpha: 0.92),
            ),
          ),
        ),
      ),
    );
  }
}

class _CoverImage extends StatelessWidget {
  const _CoverImage({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final px =
        MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context);
    final w = math.min(1200, math.max(300, px.round()));
    if (url.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        memCacheWidth: w,
        errorWidget: (_, _, _) => const SizedBox.shrink(),
      );
    }
    return Image.asset(
      url,
      fit: BoxFit.cover,
      cacheWidth: w,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
  }
}

class _LogoDisc extends StatelessWidget {
  const _LogoDisc({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final u = url;
    Widget child;
    if (u == null || u.isEmpty) {
      child = const Icon(
        Icons.radio_rounded,
        size: 56,
        color: AppColors.textSub,
      );
    } else if (u.startsWith('http')) {
      child = CachedNetworkImage(
        imageUrl: u,
        fit: BoxFit.cover,
        memCacheWidth: 360,
        errorWidget: (_, _, _) =>
            const Icon(Icons.radio_rounded, size: 56, color: AppColors.textSub),
      );
    } else {
      child = Image.asset(
        u,
        fit: BoxFit.cover,
        cacheWidth: 360,
        errorBuilder: (_, _, _) =>
            const Icon(Icons.radio_rounded, size: 56, color: AppColors.textSub),
      );
    }
    return Container(
      width: 132,
      height: 132,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.black26,
        border: Border.all(color: Colors.white.withValues(alpha: 0.12), width: 2),
        boxShadow: const [
          BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 10)),
        ],
      ),
      child: ClipOval(child: child),
    );
  }
}

// ============================================================
// BİLGİ, DÜĞMELER, ŞERİT
// ============================================================

/// Radyo adı (logoların hemen altında), biraz boşluk, sonra şarkı adı ve
/// albüm/durum satırı. Sabit yükseklik: durum değişince alttaki parçalar
/// kaymaz. Şarkı adı ve alt satır sığmazsa "…" ile kesilmez, yazı küçülerek
/// tek satıra sığar.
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
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            // Radyo adı: logoların hemen altında
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: _fadeNoKey,
              child: Text(
                name,
                key: ValueKey(name),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'monospace',
                  color: accent,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            // Radyo adı ile şarkı adı arasındaki boşluk
            const SizedBox(height: 14),
            // Şarkı adı: sığmazsa küçülür, kesilmez
            SizedBox(
              height: 28,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                transitionBuilder: _fadeNoKey,
                child: FittedBox(
                  key: ValueKey(song),
                  fit: BoxFit.scaleDown,
                  child: Text(
                    song ?? '',
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(
                      color: AppColors.textMain,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
            // Albüm / durum satırı: o da sığmazsa küçülür
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                sub,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: warn ? _kWarn : AppColors.textSub,
                  fontSize: 12,
                ),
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

enum _BannerKind { none, offline, unreachable }

/// İnternet yok / hiçbir radyoya ulaşılamıyor şeridi (Home ile aynı görünüm).
/// Sadece yumuşak fade; tıklamayı geçirir; kaybolurken son yazısını korur.
class _StatusBanner extends StatefulWidget {
  const _StatusBanner({required this.kind});

  final _BannerKind kind;

  @override
  State<_StatusBanner> createState() => _StatusBannerState();
}

class _StatusBannerState extends State<_StatusBanner> {
  late _BannerKind _shown;

  @override
  void initState() {
    super.initState();
    _shown = widget.kind == _BannerKind.none
        ? _BannerKind.offline
        : widget.kind;
  }

  @override
  void didUpdateWidget(_StatusBanner oldWidget) {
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
                color: _kWarn,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  unreachable
                      ? 'Could not reach any station. Retrying...'
                      : 'No internet connection',
                  style: const TextStyle(
                    color: _kWarn,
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