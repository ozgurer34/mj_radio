import 'dart:ui';
import 'package:url_launcher/url_launcher.dart';

import 'package:material_ui/material_ui.dart';
import 'package:audio_service/audio_service.dart';
import 'package:palette_generator/palette_generator.dart';

import '../../data/models/station_model.dart';
import '../../data/models/track_info.dart';
import '../../service_locator.dart';
import '../../data/services/sleep_timer_service.dart';
import '../../logic/health/station_health_service.dart';

// YENİ GÖRSEL EFEKTLERİMİZ
import '../widgets/dynamic_particles.dart';
import '../widgets/smart_equalizer.dart';

import '../widgets/player_modals/sleep_timer_modal.dart';
import '../widgets/player_modals/details_modal.dart';
import '../widgets/player_modals/album_modal.dart';

import '../screens/on_this_day_screen.dart';

const int _kInfiniteOffset = 10000;

class PlayerScreen extends StatefulWidget {
  final StationModel initialStation;
  final List<StationModel> stations;
  final TrackInfo? initialTrack;

  const PlayerScreen({
    super.key,
    required this.initialStation,
    required this.stations,
    this.initialTrack,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  final GlobalKey _screenshotKey = GlobalKey();
  late PageController _pageController;
  late int _currentIndex;

  /// Kaydırma listesi: bozuk (down/hidden) istasyonlar çıkarılmış hali.
  /// Ekrandaki istasyon bozulsa bile listede kalır.
  late List<StationModel> _stations;

  /// Liste değişip PageView yeniden kurulurken anahtar olarak kullanılır.
  int _pageEpoch = 0;

  // Dinamik Renkler
  Color _bgStart = const Color(0xFF4C566A);
  Color _bgEnd = const Color(0xFF000000);
  Color _accent = const Color(0xFFBF616A);

  // Sabit Renkler
  final Color _textMain = const Color(0xFFECEFF4);
  final Color _textSub = const Color(0xFFD8DEE9);
  final Color _buttonBg = const Color(0xFF3B4252);

  String? _lastCoverUrl;

  @override
  void initState() {
    super.initState();
    _stations = _buildPlayable(widget.initialStation.id);
    _currentIndex = _stations.indexWhere((s) => s.id == widget.initialStation.id);
    if (_currentIndex == -1) _currentIndex = 0;
    _pageController = _newController(_currentIndex);

    stationHealthService.addListener(_onHealthChanged);

    _checkAndPlay(_stations[_currentIndex]);

    if (_stations[_currentIndex].imageUrl != null) {
      _extractColors(_stations[_currentIndex].imageUrl!);
    }
  }

  @override
  void dispose() {
    stationHealthService.removeListener(_onHealthChanged);
    _pageController.dispose();
    super.dispose();
  }

  // ── SAĞLIK DURUMUNA GÖRE KAYDIRMA LİSTESİ ──

  bool _isDown(StationModel s) {
    final st = stationHealthService.healthOf(s.id).status;
    return st == StationStatus.down || st == StationStatus.hidden;
  }

  /// Bozuk olmayanlar + [keepId] (ekrandaki istasyon). Orijinal sıra korunur.
  List<StationModel> _buildPlayable(String keepId) {
    final list = widget.stations
        .where((s) => s.id == keepId || !_isDown(s))
        .toList();
    return list.isEmpty ? List.of(widget.stations) : list;
  }

  PageController _newController(int index) {
    final n = _stations.length;
    final aligned = _kInfiniteOffset - (_kInfiniteOffset % n);
    return PageController(initialPage: aligned + index);
  }

  /// Sağlık durumu değişince liste bileşimi değiştiyse PageView'i, ekrandaki
  /// istasyonu koruyarak yeniden kurar. Kaydırma sürerken bekler.
  void _onHealthChanged() {
    if (!mounted) return;
    if (_pageController.hasClients &&
        _pageController.position.isScrollingNotifier.value) {
      Future.delayed(const Duration(milliseconds: 300), _onHealthChanged);
      return;
    }

    final keepId = _stations[_currentIndex].id;
    final next = _buildPlayable(keepId);
    final same =
        next.length == _stations.length &&
        List.generate(next.length, (i) => next[i].id == _stations[i].id)
            .every((e) => e);
    if (same) return;

    final old = _pageController;
    setState(() {
      _stations = next;
      _currentIndex = next.indexWhere((s) => s.id == keepId);
      if (_currentIndex == -1) _currentIndex = 0;
      _pageController = _newController(_currentIndex);
      _pageEpoch++;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void _checkAndPlay(StationModel station) {
    if (audioHandler.mediaItem.value?.id != station.streamUrl) {
      (audioHandler as dynamic).playStation(station);
    }
  }

  int _realIndex(int pageIndex) => pageIndex % _stations.length;

  void _onPageChanged(int pageIndex) {
    final real = _realIndex(pageIndex);
    setState(() => _currentIndex = real);
    _checkAndPlay(_stations[real]);
    if (_stations[real].imageUrl != null) {
      _extractColors(_stations[real].imageUrl!);
    }
  }

  void _togglePlayPause(StationModel station, bool isPlaying) {
    if (isPlaying) {
      audioHandler.pause();
    } else {
      (audioHandler as dynamic).playStation(station);
    }
  }

  Future<void> _extractColors(String imageUrl) async {
    try {
      final ImageProvider provider = imageUrl.startsWith('http')
          ? NetworkImage(imageUrl)
          : AssetImage(imageUrl) as ImageProvider;

      final palette = await PaletteGenerator.fromImageProvider(
        provider,
        size: const Size(100, 100),
      );
      if (!mounted) return;

      final dominant = palette.dominantColor?.color;
      final vibrant = palette.vibrantColor?.color;
      final darkMuted = palette.darkMutedColor?.color;

      setState(() {
        if (vibrant != null) {
          _accent = vibrant;
        } else if (dominant != null) {
          _accent = dominant;
        }

        if (darkMuted != null) {
          _bgStart = darkMuted;
          _bgEnd = Color.lerp(darkMuted, Colors.black, 0.7)!;
        } else if (dominant != null) {
          _bgStart = Color.lerp(dominant, Colors.black, 0.5)!;
          _bgEnd = Color.lerp(dominant, Colors.black, 0.85)!;
        }
      });
    } catch (_) {}
  }

  // ── CAM EFEKTLİ İSTASYON DETAY KUTUSU ──
  void _showStationModal(BuildContext context, StationModel station) {
    // Radyonun ana web sitesini Stream URL'den veya Metadata URL'den üretelim
    String websiteUrl =
        "https://play.google.com/store/apps/details?id=com.mjjradio.app"; // Varsayılan
    try {
      final uri = Uri.parse(station.streamUrl);
      websiteUrl = "${uri.scheme}://${uri.host}"; // Örn: https://stream.zeno.fm
    } catch (_) {}
    // İstasyonun kendi sitesi tanımlıysa o kullanılır.
    final ownSite = station.websiteUrl;
    if (ownSite != null && ownSite.isNotEmpty) websiteUrl = ownSite;

    showDialog(
      context: context,
      builder: (ctx) => BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: 15,
          sigmaY: 15,
        ), // Arka planı buzlandırır
        child: Dialog(
          backgroundColor:
              Colors.transparent, // Kendi tasarımımızı kullanacağız
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 16,
          ),
          child: ConstrainedBox(
            // Yatay ekranda kutu aşırı genişlemesin.
            constraints: const BoxConstraints(maxWidth: 440),
            child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(
                    0xFF3B4252,
                  ).withValues(alpha: 0.9), // Kart rengin (_cardBg)
                  const Color(0xFF000000).withValues(alpha: 0.95),
                ],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 20,
                  spreadRadius: 5,
                ),
              ],
            ),
            // Kısa (yatay) ekranda taşma yerine kaydırılabilsin.
            child: SingleChildScrollView(
              child: Column(
              mainAxisSize: MainAxisSize.min, // Sadece içeriği kadar yer kapla
              children: [
                // İSTASYON LOGOSU
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black26,
                    border: Border.all(
                      color: const Color(0xFFBF616A),
                      width: 2,
                    ), // Vurgu rengin (_accent)
                  ),
                  child: ClipOval(
                    child: station.imageUrl != null
                        ? (station.imageUrl!.startsWith('http')
                              ? Image.network(
                                  station.imageUrl!,
                                  fit: BoxFit.cover,
                                )
                              : Image.asset(
                                  station.imageUrl!,
                                  fit: BoxFit.cover,
                                ))
                        : Icon(
                            Icons.radio,
                            color: Colors.white.withValues(alpha: 0.5),
                            size: 40,
                          ),
                  ),
                ),
                const SizedBox(height: 20),

                // İSTASYON ADI
                Text(
                  station.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFECEFF4),
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 8),

                // LOKASYON
                if (station.location != null && station.location!.isNotEmpty)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.location_on,
                        color: const Color(0xFFBF616A).withValues(alpha: 0.8),
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        station.location!,
                        style: TextStyle(
                          color: const Color(0xFFD8DEE9).withValues(alpha: 0.8),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),

                const SizedBox(height: 20),
                Divider(color: Colors.white.withValues(alpha: 0.1)),
                const SizedBox(height: 20),

                // AÇIKLAMA (Long Desc)
                if (station.longDesc != null && station.longDesc!.isNotEmpty)
                  Text(
                    station.longDesc!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: const Color(0xFFD8DEE9).withValues(alpha: 0.9),
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),

                const SizedBox(height: 30),

                // WEB SİTESİNİ ZİYARET ET BUTONU
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFBF616A), // _accent
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.language, size: 18),
                    label: const Text(
                      "Visit Station Website",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onPressed: () async {
                      if (await canLaunchUrl(Uri.parse(websiteUrl))) {
                        await launchUrl(
                          Uri.parse(websiteUrl),
                          mode: LaunchMode.externalApplication,
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(height: 10),

                // KAPAT BUTONU (Şeffaf)
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    "Close",
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                  ),
                ),
              ],
            ),
            ),
          ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      extendBodyBehindAppBar: true,
      body: RepaintBoundary(
        key: _screenshotKey, // Yukarıda tanımladığımız anahtarı buraya verdik
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOut,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_bgStart, _bgEnd],
            ),
          ),
          // TÜM SAYFAYI KAPLAYAN STREAMBUILDER (Parçacıkların müzikle senkronize olması için)
          child: StreamBuilder<PlaybackState>(
            stream: audioHandler.playbackState,
            builder: (context, playbackSnapshot) {
              final isGlobalPlaying = playbackSnapshot.data?.playing ?? false;

              return Stack(
                children: [
                  // 1. SİHİRLİ ARKA PLAN PARÇACIKLARI (En arkada, tüm ekranı kaplar)
                  Positioned.fill(
                    child: DynamicParticles(
                      isPlaying: isGlobalPlaying,
                      particleColor:
                          _accent, // Parçacıklar albüm kapağının renginde parlayacak
                    ),
                  ),

                  // 2. KAYDIRILABİLİR SAYFALAR
                  PageView.builder(
                    key: ValueKey(_pageEpoch),
                    controller: _pageController,
                    onPageChanged: _onPageChanged,
                    itemBuilder: (context, pageIndex) {
                      final real = _realIndex(pageIndex);
                      return _buildPlayerPage(
                        _stations[real],
                        real,
                        topPadding,
                      );
                    },
                  ),

                  // 3. ÜST KONTROL BARI
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              icon: Icon(
                                Icons.arrow_back_ios_rounded,
                                color: _textMain,
                                size: 20,
                              ),
                              onPressed: () => Navigator.pop(context),
                            ),
                            const Spacer(),

                            // ── UYKU ZAMANLAYICI ──
                            ValueListenableBuilder<Duration?>(
                              valueListenable: sleepTimerService.remainingTime,
                              builder: (context, remaining, child) {
                                if (remaining == null) {
                                  return const SizedBox.shrink();
                                }
                                return GestureDetector(
                                  onTap: () => showSleepTimerModal(
                                    context,
                                    bgStart: _bgStart,
                                    bgEnd: _bgEnd,
                                    accent: _accent,
                                    textMain: _textMain,
                                    textSub: _textSub,
                                    buttonBg: _buttonBg,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _accent.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: _accent.withValues(alpha: 0.4),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.bedtime_rounded,
                                          color: _accent,
                                          size: 13,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          sleepTimerService.formattedTime,
                                          style: TextStyle(
                                            color: _accent,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(width: 10),
                            /*
                            // ── YENİ: EKRAN GÖRÜNTÜSÜ ALAN PAYLAŞ BUTONU ──
                            GestureDetector(
                              onTap: () async {
                                try {
                                  // 1. Ekranın o anki fotoğrafını çekiyoruz (Yüksek kalite: pixelRatio 3.0)
                                  RenderRepaintBoundary boundary =
                                      _screenshotKey.currentContext!
                                              .findRenderObject()
                                          as RenderRepaintBoundary;
                                  ui.Image image = await boundary.toImage(
                                    pixelRatio: 3.0,
                                  );
                                  ByteData? byteData = await image.toByteData(
                                    format: ui.ImageByteFormat.png,
                                  );
                                  Uint8List pngBytes = byteData!.buffer
                                      .asUint8List();

                                  // 2. Bu fotoğrafı telefonun geçici hafızasına kaydediyoruz
                                  final dir = await getTemporaryDirectory();
                                  final file = File(
                                    '${dir.path}/mjj_radio_share.png',
                                  );
                                  await file.writeAsBytes(pngBytes);

                                  // 3. Senin istediğin İngilizce metin ve Google Play linki
                                  final shareText =
                                      "MJJ Radio - Free Download on Google Play 🎵\nhttps://play.google.com/store/apps/details?id=com.mjjradio.app";

                                  // 4. Resmi ve Metni Birlikte Paylaş!
                                  await Share.shareXFiles([
                                    XFile(file.path),
                                  ], text: shareText);
                                } catch (e) {
                                  debugPrint("Ekran görüntüsü alınamadı: $e");
                                }
                              },
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.08),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.1),
                                  ),
                                ),
                                child: Icon(
                                  Icons.share_rounded,
                                  color: _textMain,
                                  size: 15,
                                ),
                              ),
                            ),
*/
                            GestureDetector(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const OnThisDayScreen(),
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                margin: const EdgeInsets.only(left: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.calendar_today_rounded,
                                  color: _textSub,
                                  size: 16,
                                ),
                              ),
                            ),
                            const SizedBox(width: 20),

                            // ── SAĞ ÜST İSTASYON LOGOSU ──
                            _buildStationAvatar(),
                            const SizedBox(width: 20),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStationAvatar() {
    final station = _stations[_currentIndex];
    final url = station.imageUrl;
    final isLocal = url != null && !url.startsWith('http');

    // GESTURE DETECTOR İLE TIKLANABİLİR YAPTIK!
    return GestureDetector(
      onTap: () {
        // İkona tıklandığında senin için hazırladığım o şık modal açılacak!
        _showStationModal(context, station);
      },
      child: Container(
        width: 32, // Tıklanması daha kolay olsun diye biraz büyüttük
        height: 32,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.1),
          ), // Paylaş butonuyla uyumlu olsun
        ),
        child: ClipOval(
          child: url == null || url.isEmpty
              ? Container(
                  color:
                      _buttonBg, // Eğer _buttonBg hata verirse Colors.white10 yazabilirsin
                  child: const Icon(
                    Icons.radio,
                    color: Colors.white70,
                    size: 18,
                  ),
                )
              : isLocal
              ? Image.asset(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(color: Colors.white10),
                )
              : Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(color: Colors.white10),
                ),
        ),
      ),
    );
  }

  Widget _buildPlayerPage(StationModel station, int index, double topPadding) {
    return StreamBuilder<Map<String, TrackInfo>>(
      stream: metadataService.globalStream,
      initialData: (widget.initialTrack != null && index == _currentIndex)
          ? {station.id: widget.initialTrack!}
          : {},
      builder: (context, snapshot) {
        final allMeta = snapshot.data ?? {};
        final track =
            allMeta[station.id] ??
            TrackInfo(
              title: station.desc ?? "Loading...",
              artist: station.name,
              coverUrl: station.imageUrl,
            );

        bool isLocal = track.isLocalMatch;
        if (!isLocal &&
            track.coverUrl != null &&
            !track.coverUrl!.startsWith('http')) {
          isLocal = true;
        }

        if (index == _currentIndex &&
            track.coverUrl != null &&
            track.coverUrl != _lastCoverUrl) {
          _lastCoverUrl = track.coverUrl;
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _extractColors(track.coverUrl!),
          );
        }

        if (index == _currentIndex) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            (audioHandler as dynamic).updateNowPlaying(
              title: track.title,
              artist: track.artist,
              coverUrl: track.coverUrl,
            );
          });
        }

        return StreamBuilder<PlaybackState>(
          stream: audioHandler.playbackState,
          builder: (context, playbackSnapshot) {
            final playing = playbackSnapshot.data?.playing ?? false;
            final processingState =
                playbackSnapshot.data?.processingState ??
                AudioProcessingState.idle;
            final isLoading =
                processingState == AudioProcessingState.loading ||
                processingState == AudioProcessingState.buffering;

            return GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => _togglePlayPause(station, playing),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final landscape = constraints.maxWidth > constraints.maxHeight;

                  // --- PARÇALAR (dikey ve yatay düzen ortak kullanır) ---
                  final Widget cover = Hero(
                      tag:
                          'cover_${station.id}', // Buradaki etiket ile Home'daki birebir aynı olmalı
                      child: Material(
                        type: MaterialType.transparency,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 500),
                          child: AspectRatio(
                            aspectRatio: 1,
                            key: ValueKey(track.coverUrl ?? station.id),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(28),
                                boxShadow: [
                                  BoxShadow(
                                    color: _accent.withValues(alpha: 0.35),
                                    blurRadius: 45,
                                    offset: const Offset(0, 20),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(28),
                                child: _buildCoverImage(
                                  track.coverUrl,
                                  isLocal,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );

                  final Widget titleBlock = Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 400),
                          child: Text(
                            track.title,
                            key: ValueKey(track.title),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: _textMain,
                              shadows: const [
                                Shadow(
                                  color: Colors.black54,
                                  blurRadius: 8,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 350),
                          child: Text(
                            track.artist,
                            key: ValueKey(track.artist),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15,
                              color: _textSub,
                              shadows: const [
                                Shadow(
                                  color: Colors.black45,
                                  blurRadius: 6,
                                  offset: Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                        ),
                        ListenableBuilder(
                          listenable: stationHealthService,
                          builder: (context, _) => _isDown(station)
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: _buildUnavailablePill(),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  );

                  final Widget? details = track.isLocalMatch
                      ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          GestureDetector(
                            onTap: () => showDetailsModal(
                              context,
                              type: "LRC",
                              track: track,
                              bgStart: _bgStart,
                              bgEnd: _bgEnd,
                              accent: _accent,
                              textMain: _textMain,
                              textSub: _textSub,
                            ),
                            behavior: HitTestBehavior.opaque,
                            child: SizedBox(
                              width: 42,
                              height: 42,
                              child: Icon(
                                Icons.mic_none_rounded,
                                size: 22,
                                color: _textSub.withValues(alpha: 0.8),
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => showDetailsModal(
                              context,
                              type: "ABOUT",
                              track: track,
                              bgStart: _bgStart,
                              bgEnd: _bgEnd,
                              accent: _accent,
                              textMain: _textMain,
                              textSub: _textSub,
                            ),
                            behavior: HitTestBehavior.opaque,
                            child: SizedBox(
                              width: 42,
                              height: 42,
                              child: Icon(
                                Icons.info_outline_rounded,
                                size: 22,
                                color: _textSub.withValues(alpha: 0.8),
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => showDetailsModal(
                              context,
                              type: "INFO",
                              track: track,
                              bgStart: _bgStart,
                              bgEnd: _bgEnd,
                              accent: _accent,
                              textMain: _textMain,
                              textSub: _textSub,
                            ),
                            behavior: HitTestBehavior.opaque,
                            child: SizedBox(
                              width: 42,
                              height: 42,
                              child: Icon(
                                Icons.person_outline_rounded,
                                size: 22,
                                color: _textSub.withValues(alpha: 0.8),
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => showAlbumModal(
                              context,
                              track: track,
                              bgStart: _bgStart,
                              bgEnd: _bgEnd,
                              accent: _accent,
                              textMain: _textMain,
                              textSub: _textSub,
                              buttonBg: _buttonBg,
                            ),
                            behavior: HitTestBehavior.opaque,
                            child: SizedBox(
                              width: 42,
                              height: 42,
                              child: Icon(
                                Icons.album_rounded,
                                size: 22,
                                color: _textSub.withValues(alpha: 0.8),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                      : null;

                  final Widget equalizerRow = SizedBox(
                    height: 40,
                    width: double.infinity,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (isLoading)
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              color: _accent,
                              strokeWidth: 2,
                            ),
                          )
                        // BURADA ESKİ EQUALIZER YERİNE YENİSİNİ KULLANDIK
                        else
                          SmartEqualizer(isPlaying: playing, color: _accent),

                        Positioned(
                          right: 32,
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: ValueListenableBuilder<Duration?>(
                              valueListenable: sleepTimerService.remainingTime,
                              builder: (context, remaining, _) {
                                final isActive = remaining != null;
                                return GestureDetector(
                                  onTap: () => showSleepTimerModal(
                                    context,
                                    bgStart: _bgStart,
                                    bgEnd: _bgEnd,
                                    accent: _accent,
                                    textMain: _textMain,
                                    textSub: _textSub,
                                    buttonBg: _buttonBg,
                                  ),
                                  child: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: isActive
                                          ? _accent.withValues(alpha: 0.18)
                                          : _buttonBg.withValues(alpha: 0.5),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      isActive
                                          ? Icons.bedtime_rounded
                                          : Icons.bedtime_outlined,
                                      size: 16,
                                      color: isActive
                                          ? _accent
                                          : _textSub.withValues(alpha: 0.7),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  );

                  final Widget swipeHint = Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chevron_left,
                          color: _textSub.withValues(alpha: 0.2),
                          size: 16,
                        ),
                        Text(
                          "swipe",
                          style: TextStyle(
                            color: _textSub.withValues(alpha: 0.2),
                            fontSize: 10,
                            letterSpacing: 1.5,
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          color: _textSub.withValues(alpha: 0.2),
                          size: 16,
                        ),
                      ],
                    ),
                  );

                  if (!landscape) {
                    return Column(
                      children: [
                        SizedBox(height: topPadding + 64),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: cover,
                        ),
                        const SizedBox(height: 26),
                        titleBlock,
                        const Spacer(),
                        ?details,
                        const Spacer(),
                        equalizerRow,
                        const SizedBox(height: 8),
                        swipeHint,
                        _buildPageIndicator(),
                        const SizedBox(height: 28),
                      ],
                    );
                  }

                  // --- YATAY DÜZEN: solda kapak, sağda bilgiler ---
                  final inset = MediaQuery.of(context).padding;
                  const topBarHeight = 56.0;
                  const bottomGap = 16.0;
                  final topGap = (inset.top > 0 ? inset.top : 0.0) + topBarHeight;
                  final availH = constraints.maxHeight - topGap - bottomGap;
                  final maxSide = constraints.maxWidth * 0.42;
                  var side = availH < maxSide ? availH : maxSide;
                  if (side < 120) side = 120;
                  if (side > 420) side = 420;
                  final leftGap = inset.left + 24;
                  final rightGap = inset.right + 16;
                  final rightWidth =
                      constraints.maxWidth - leftGap - side - 20 - rightGap;

                  return Padding(
                    padding: EdgeInsets.only(top: topGap, bottom: bottomGap),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(width: leftGap),
                        SizedBox(width: side, height: side, child: cover),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: SizedBox(
                                width: rightWidth > 0 ? rightWidth : 200,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    titleBlock,
                                    const SizedBox(height: 14),
                                    if (details != null) ...[
                                      details,
                                      const SizedBox(height: 10),
                                    ],
                                    equalizerRow,
                                    const SizedBox(height: 6),
                                    _buildPageIndicator(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: rightGap),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildUnavailablePill() {
    const orange = Color(0xFFFFB74D);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: orange.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: orange.withValues(alpha: 0.45)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_rounded, size: 13, color: orange),
          SizedBox(width: 6),
          Text(
            'Currently unavailable',
            style: TextStyle(
              color: orange,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPageIndicator() {
    final total = _stations.length;
    if (total <= 1) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(total, (i) {
          final isActive = i == _currentIndex;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: isActive ? 20 : 6,
            height: 5,
            decoration: BoxDecoration(
              color: isActive ? _accent : _textSub.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(3),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildCoverImage(String? url, bool isLocal) {
    if (url == null || url.isEmpty) {
      return Container(
        color: _buttonBg,
        child: Icon(Icons.music_note_rounded, size: 100, color: _textSub),
      );
    }
    if (isLocal) {
      return Image.asset(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Container(color: _buttonBg),
      );
    }
    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Container(color: _buttonBg),
    );
  }
}
