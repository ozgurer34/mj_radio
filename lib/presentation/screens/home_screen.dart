import 'package:flutter/material.dart';
import 'package:audio_service/audio_service.dart';
import 'package:mjj_radio/presentation/screens/library_screen.dart';
import 'package:mjj_radio/presentation/screens/on_this_day_screen.dart';
import '../widgets/equalizer_bars.dart';
import 'package:palette_generator/palette_generator.dart';
import '../widgets/on_this_day_card.dart';

import '../../data/models/station_model.dart';
import '../../data/models/track_info.dart';
import '../../data/services/json_service.dart';
import '../../service_locator.dart';
import 'player_screen.dart';
import '../widgets/history_modal.dart';

import '../../data/services/update_service.dart';
import '../../presentation/widgets/on_this_day_card.dart';
import '../widgets/on_this_day_startup_modal.dart';
import '../../data/services/on_this_day_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final JsonService _jsonService = JsonService();
  final OnThisDayService _onThisDayService = OnThisDayService();
  late Future<List<StationModel>> _stationsFuture;

  Color _bgStart = const Color(0xFF4C566A);
  Color _bgEnd = const Color(0xFF000000);

  final Color _textMain = const Color(0xFFECEFF4);
  final Color _textSub = const Color(0xFFD8DEE9);
  final Color _accent = const Color(0xFFBF616A);
  final Color _card = const Color(0xFF2E3440);

  String? _lastActiveCoverUrl;
  final Map<String, Color> _vibrantColors = {};

  @override
  void initState() {
    super.initState();
    _stationsFuture = _initData();
    // Uygulama açıldıktan 3 saniye sonra güncelleme kontrolü yap.
    // Kullanıcı önce ana ekranı görür, müzik başlar, sonra (varsa) dialog çıkar.
    // 7 günde bir kontrol eder, araya girmez.
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        UpdateService.checkForUpdate(context);
      }
    });
    Future.delayed(const Duration(milliseconds: 800), _maybeShowOnThisDay);
  }

  Future<void> _maybeShowOnThisDay() async {
    final showOnLaunch = await _onThisDayService.getShowOnLaunch();
    if (!showOnLaunch) return;
    final entries = await _onThisDayService.fetchTodaysEntries();
    if (entries.isEmpty || !mounted) return;
    showOnThisDayStartupModal(
      context,
      entries: entries,
      bgStart: _bgStart,
      bgEnd: _bgEnd,
      accent: _accent,
      textMain: _textMain,
      textSub: _textSub,
      cardBg: _card,
    );
  }

  Future<List<StationModel>> _initData() async {
    final stations = await _jsonService.fetchStations();
    final songs = await _jsonService.fetchSongs();
    final albums = await _jsonService.fetchAlbums();

    metadataService.setLocalDatabase(songs);
    metadataService.setAlbumDatabase(albums);
    metadataService.startGlobalTracking(stations);
    return stations;
  }

  Future<void> _updateBgFromCover(String? coverUrl, {String? stationId}) async {
    if (coverUrl == null || coverUrl == _lastActiveCoverUrl) return;
    _lastActiveCoverUrl = coverUrl;
    try {
      final ImageProvider provider = coverUrl.startsWith('http')
          ? NetworkImage(coverUrl)
          : AssetImage(coverUrl) as ImageProvider;
      final palette = await PaletteGenerator.fromImageProvider(
        provider,
        size: const Size(100, 100),
      );
      if (!mounted) return;

      final dominant = palette.dominantColor?.color;
      final darkMuted = palette.darkMutedColor?.color;
      final vibrant =
          palette.vibrantColor?.color ??
          palette.lightVibrantColor?.color ??
          palette.dominantColor?.color;

      setState(() {
        if (darkMuted != null) {
          _bgStart = darkMuted;
          _bgEnd = Color.lerp(darkMuted, Colors.black, 0.85)!;
        } else if (dominant != null) {
          _bgStart = Color.lerp(dominant, Colors.black, 0.6)!;
          _bgEnd = Color.lerp(dominant, Colors.black, 0.95)!;
        }
        if (stationId != null && vibrant != null) {
          _vibrantColors[stationId] = vibrant;
        }
      });
    } catch (_) {}
  }

  void _showHistory() {
    showHistoryModal(
      context,
      bgStart: _bgStart,
      bgEnd: _bgEnd,
      accent: _accent,
      textMain: _textMain,
      textSub: _textSub,
      buttonBg: _card,
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'MJJ Radio',
                style: TextStyle(
                  color: _textMain,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'made in mjizle.com',
                style: TextStyle(
                  color: _textSub.withOpacity(0.6),
                  fontSize: 8,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const OnThisDayScreen()),
              );
            },
            child: Container(
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(left: 8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.calendar_today_rounded,
                color: _textSub,
                size: 16,
              ),
            ),
          ),
          /*
          GestureDetector(
            onTap: _showHistory,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.08),
                shape: BoxShape.circle,
                // border: Border.all(color: Colors.white.withOpacity(0.1)),
              ),
              child: Icon(Icons.history_rounded, color: _textSub, size: 16),
            ),
          ),
*/
          IconButton(
            icon: Icon(Icons.library_music_rounded, color: _textMain),
            onPressed: () {
              // Kütüphane sayfasına git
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
      backgroundColor: Colors.transparent,
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bgStart, _bgEnd],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: FutureBuilder<List<StationModel>>(
                  future: _stationsFuture,
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return Center(
                        child: CircularProgressIndicator(color: _accent),
                      );
                    }
                    final stations = snapshot.data!;

                    return StreamBuilder<Map<String, TrackInfo>>(
                      stream: metadataService.globalStream,
                      initialData: const {},
                      builder: (context, metaSnapshot) {
                        final metaMap = metaSnapshot.data ?? {};

                        return StreamBuilder<MediaItem?>(
                          stream: audioHandler.mediaItem,
                          builder: (context, mediaSnapshot) {
                            final activeStreamUrl = mediaSnapshot.data?.id;

                            if (activeStreamUrl != null) {
                              try {
                                final activeStation = stations.firstWhere(
                                  (s) => s.streamUrl == activeStreamUrl,
                                );
                                final activeMeta = metaMap[activeStation.id];
                                final activeCover =
                                    activeMeta?.coverUrl ??
                                    activeStation.imageUrl;
                                if (activeCover != null) {
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    _updateBgFromCover(
                                      activeCover,
                                      stationId: activeStation.id,
                                    );
                                  });
                                }
                              } catch (_) {}
                            }

                            return LayoutBuilder(
                              builder: (context, constraints) {
                                final int count = stations.length;
                                final double spacing = 10.0;
                                final double totalSpacing =
                                    spacing * (count - 1);

                                final double availableHeight =
                                    constraints.maxHeight -
                                    totalSpacing -
                                    MediaQuery.of(context).padding.bottom -
                                    20;

                                double inactiveHeight =
                                    (availableHeight * 0.55) /
                                    (count > 1 ? count - 1 : 1);
                                if (inactiveHeight < 70.0) {
                                  inactiveHeight = 70.0;
                                }
                                if (inactiveHeight > 90.0) {
                                  inactiveHeight = 90.0;
                                }

                                final bool hasActive =
                                    activeStreamUrl != null &&
                                    stations.any(
                                      (s) => s.streamUrl == activeStreamUrl,
                                    );
                                double activeHeight =
                                    availableHeight -
                                    (inactiveHeight * (count - 1));

                                if (!hasActive) {
                                  activeHeight = availableHeight / count;
                                  inactiveHeight = availableHeight / count;
                                }

                                return SingleChildScrollView(
                                  physics: const BouncingScrollPhysics(),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16.0,
                                    vertical: 8.0,
                                  ),
                                  child: Column(
                                    children: stations.map((station) {
                                      final bool isActive =
                                          station.streamUrl == activeStreamUrl;

                                      return Padding(
                                        padding: EdgeInsets.only(
                                          bottom: station == stations.last
                                              ? 0
                                              : spacing,
                                        ),
                                        child: _AccordionStationCard(
                                          height: isActive
                                              ? activeHeight
                                              : inactiveHeight,
                                          isActive: isActive,
                                          station: station,
                                          trackInfo: metaMap[station.id],
                                          stations: stations,
                                          vibrantColor:
                                              _vibrantColors[station.id] ??
                                              _accent,
                                          cardBg: _card,
                                          textMain: _textMain,
                                          textSub: _textSub,
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                );
                              },
                            );
                          },
                        );
                      },
                    );
                  },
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
// DİNAMİK AKORDEON KARTI - İNTERAKTİF DASHBOARD VERSİYONU
// ============================================================
class _AccordionStationCard extends StatelessWidget {
  final double height;
  final bool isActive;
  final StationModel station;
  final TrackInfo? trackInfo;
  final List<StationModel> stations;
  final Color vibrantColor;
  final Color cardBg;
  final Color textMain;
  final Color textSub;

  const _AccordionStationCard({
    required this.height,
    required this.isActive,
    required this.station,
    required this.trackInfo,
    required this.stations,
    required this.vibrantColor,
    required this.cardBg,
    required this.textMain,
    required this.textSub,
  });

  // MAYMUNCUK FONKSİYONU GÜNCELLENDİ (Senin MyAudioHandler'ı Kullanır)
  Future<void> _playStation() async {
    try {
      // Senin yazdığın "playStation(StationModel station)" metodunu
      // dynamic ile doğrudan tetikliyoruz. Bu sayede iç yapıyı hiç bozmadan çalar!
      await (audioHandler as dynamic).playStation(station);
    } catch (e) {
      debugPrint("Radyo Başlatma Hatası: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? coverUrl = trackInfo?.coverUrl ?? station.imageUrl;
    final bool isLocal = trackInfo?.isLocalMatch ?? false;
    final String trackTitle = trackInfo?.title ?? station.desc ?? station.name;
    final String artistName = trackInfo?.artist ?? station.name;

    final String coverKey = coverUrl ?? station.id;
    final String titleKey = trackTitle;

    return StreamBuilder<PlaybackState>(
      stream: audioHandler.playbackState,
      builder: (context, playbackSnapshot) {
        final bool isPlaying =
            isActive && (playbackSnapshot.data?.playing ?? false);

        return GestureDetector(
          // HitTestBehavior.opaque ÇOK ÖNEMLİ: Şeffaf alanlara tıklamayı da algılar.
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (isActive) {
              Navigator.push(
                context,
                PageRouteBuilder(
                  // YENİ: Uçuş süresini daha premium (yavaş) hissettirmesi için uzattık
                  transitionDuration: const Duration(milliseconds: 550),
                  reverseTransitionDuration: const Duration(milliseconds: 500),
                  pageBuilder: (_, animation, _) => PlayerScreen(
                    initialStation: station,
                    stations: stations,
                    initialTrack: trackInfo,
                  ),
                  transitionsBuilder: (_, animation, _, child) =>
                      FadeTransition(
                        opacity: CurvedAnimation(
                          parent: animation,
                          curve: Curves.easeOutCubic,
                        ),
                        child: child,
                      ),
                ),
              );
            } else {
              _playStation();
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutCubic,
            height: height,
            width: double.infinity,
            decoration: BoxDecoration(
              color: cardBg.withOpacity(0.4),
              borderRadius: BorderRadius.circular(isActive ? 28 : 20),
              border: isActive
                  ? Border.all(color: vibrantColor.withOpacity(0.8), width: 2)
                  : Border.all(color: Colors.white.withOpacity(0.05), width: 1),
              boxShadow: isActive
                  ? [
                      BoxShadow(
                        color: vibrantColor.withOpacity(0.3),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ]
                  : [],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(isActive ? 26 : 18),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 1. Katman: Arka Plan Resmi
                  // ── 1. Katman: Arka Plan Resmi (Hero Animasyonlu) ──
                  Hero(
                    tag: 'cover_${station.id}', // Benzersiz uçuş bileti etiketi
                    child: Material(
                      type: MaterialType
                          .transparency, // Uçarken sarı çizgi hatalarını önler
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 800),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder:
                            (Widget child, Animation<double> animation) {
                              final isIncoming =
                                  (child.key as ValueKey).value == coverKey;
                              final offsetAnimation = isIncoming
                                  ? Tween<Offset>(
                                      begin: const Offset(1.0, 0.0),
                                      end: Offset.zero,
                                    ).animate(animation)
                                  : Tween<Offset>(
                                      begin: const Offset(-1.0, 0.0),
                                      end: Offset.zero,
                                    ).animate(animation);

                              return SlideTransition(
                                position: offsetAnimation,
                                child: child,
                              );
                            },
                        child: SizedBox(
                          key: ValueKey(coverKey),
                          width: double.infinity,
                          height: double.infinity,
                          child: _buildCoverBg(coverUrl, isLocal, isActive),
                        ),
                      ),
                    ),
                  ),

                  // 2. Katman: Karartma Filtresi
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 600),
                    decoration: BoxDecoration(
                      gradient: isActive
                          ? LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withOpacity(0.2),
                                Colors.black.withOpacity(0.9),
                              ],
                            )
                          : LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [
                                Colors.black.withOpacity(0.85),
                                Colors.black.withOpacity(0.6),
                              ],
                            ),
                    ),
                  ),

                  // 3. Katman: İçerik
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 400),
                    child: isActive
                        ? _buildActiveUI(
                            trackTitle,
                            artistName,
                            titleKey,
                            isPlaying,
                          )
                        : _buildInactiveUI(
                            trackTitle,
                            titleKey,
                            coverUrl,
                            isLocal,
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ── AKTİF (GENİŞLETİLMİŞ) ARAYÜZ ──
  Widget _buildActiveUI(
    String title,
    String artist,
    String titleKey,
    bool isPlaying,
  ) {
    return Padding(
      key: const ValueKey('activeUI'),
      padding: const EdgeInsets.all(20.0),
      child: Stack(
        children: [
          // Sol üst: Radyo Logosu
          Positioned(
            top: 0,
            left: 0,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                /*
                border: Border.all(
                  color: Colors.white.withOpacity(0.2),
                  width: 1.5,
                ),
                */
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.4),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: ClipOval(
                child: _buildCoverBg(station.imageUrl, false, false),
              ),
            ),
          ),

          // Sağ üst: Ekolayzer ve Play/Pause Butonu
          Positioned(
            top: 0,
            right: 0,
            child: Row(
              children: [
                EqualizerBars(isPlaying: isPlaying, color: vibrantColor),
                const SizedBox(width: 12),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    // Senin sınıfında standart play() ve pause() metotları bulunuyor
                    if (isPlaying) {
                      audioHandler.pause();
                    } else {
                      audioHandler.play();
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: vibrantColor.withOpacity(0.2),
                      shape: BoxShape.circle,
                      border: Border.all(color: vibrantColor.withOpacity(0.5)),
                    ),
                    child: Icon(
                      isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      color: textMain,
                      size: 24,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Sol alt: Şarkı ve Sanatçı Bilgisi
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 600),
              switchInCurve: Curves.easeOutBack,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final isIncoming = (child.key as ValueKey).value == titleKey;
                final offsetAnimation = isIncoming
                    ? Tween<Offset>(
                        begin: const Offset(0.0, 0.5),
                        end: Offset.zero,
                      ).animate(animation)
                    : Tween<Offset>(
                        begin: const Offset(0.0, -0.5),
                        end: Offset.zero,
                      ).animate(animation);

                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: offsetAnimation,
                    child: child,
                  ),
                );
              },
              child: SizedBox(
                key: ValueKey(titleKey),
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: textMain,
                        fontSize: 18,
                        height: 1.1,
                        fontWeight: FontWeight.bold,
                        shadows: [
                          Shadow(
                            color: Colors.black.withOpacity(0.8),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: textSub.withOpacity(0.9),
                        fontSize: 12,
                        shadows: [
                          Shadow(
                            color: Colors.black.withOpacity(0.8),
                            blurRadius: 6,
                          ),
                        ],
                      ),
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

  // ── PASİF (SIKIŞTIRILMIŞ) ARAYÜZ ──
  Widget _buildInactiveUI(
    String title,
    String titleKey,
    String? coverUrl,
    bool isLocal,
  ) {
    return Padding(
      key: const ValueKey('inactiveUI'),
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        children: [
          // Küçük Yuvarlak Logo
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withOpacity(0.2),
                width: 1.5,
              ),
            ),
            child: ClipOval(child: _buildCoverBg(coverUrl, isLocal, false)),
          ),
          const SizedBox(width: 16),

          // Metin Alanı
          // Metin Alanı
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 500),
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.3),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              // ÇÖZÜM: SizedBox ile genişliği fulleyip sola yaslıyoruz
              child: SizedBox(
                key: ValueKey(titleKey),
                width: double.infinity, // <--- İŞTE BÜTÜN SIR BURADA
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, // Sola hizalar
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: textMain,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      station.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: textSub.withOpacity(0.6),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Dinle / Play Butonu
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _playStation,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.play_arrow_rounded, color: textMain, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoverBg(String? url, bool isLocal, bool scaleAnim) {
    Widget imageWidget;
    if (url == null || url.isEmpty) {
      imageWidget = _buildFallbackBg();
    } else if (isLocal) {
      imageWidget = Image.asset(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildFallbackBg(),
      );
    } else {
      imageWidget = Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildFallbackBg(),
      );
    }

    if (scaleAnim) {
      return AnimatedScale(
        scale: 1.05,
        duration: const Duration(seconds: 10),
        curve: Curves.linear,
        child: imageWidget,
      );
    }
    return imageWidget;
  }

  Widget _buildFallbackBg() {
    final stationImg = station.imageUrl;
    if (stationImg != null && stationImg.isNotEmpty) {
      return Opacity(
        opacity: isActive ? 0.7 : 0.4,
        child: stationImg.startsWith('http')
            ? Image.network(stationImg, fit: BoxFit.cover)
            : Image.asset(stationImg, fit: BoxFit.cover),
      );
    }
    return Container(color: cardBg);
  }
}
