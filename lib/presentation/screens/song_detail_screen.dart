import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:translator/translator.dart';
import 'package:palette_generator/palette_generator.dart'; // DİNAMİK RENK İÇİN
import '../../service_locator.dart';
import 'album_detail_screen.dart';

class SongDetailScreen extends StatefulWidget {
  final Map<String, dynamic> songData;

  const SongDetailScreen({super.key, required this.songData});

  @override
  State<SongDetailScreen> createState() => _SongDetailScreenState();
}

class _SongDetailScreenState extends State<SongDetailScreen> {
  // Sabit Tema Renkleri
  final Color _bgEnd = const Color(0xFF000000); // Alt taraf hep siyah kalacak
  final Color _accent = const Color(0xFFBF616A);
  final Color _textMain = const Color(0xFFECEFF4);
  final Color _textSub = const Color(0xFFD8DEE9);
  final Color _cardBg = const Color(0xFF3B4252);

  // Dinamik Değişecek Arka Plan Rengi (Varsayılan Nordic Grisi)
  Color _dynamicBgColor = const Color(0xFF4C566A);

  @override
  void initState() {
    super.initState();
    _extractDominantColor();
  }

  // --- RESİMDEN RENK ALMA İŞLEMİ ---
  Future<void> _extractDominantColor() async {
    final coverUrl = widget.songData['song_cover']?.toString().replaceFirst(
      '/',
      'assets/',
    );
    if (coverUrl == null || coverUrl.isEmpty) return;

    final isLocal = !coverUrl.startsWith('http');
    final imageProvider = isLocal
        ? AssetImage(coverUrl)
        : NetworkImage(coverUrl) as ImageProvider;

    try {
      final PaletteGenerator generator =
          await PaletteGenerator.fromImageProvider(imageProvider);
      if (mounted) {
        setState(() {
          // Beyaz yazıların şık durması için Koyu ve Canlı renkleri tercih ediyoruz
          _dynamicBgColor =
              generator.darkVibrantColor?.color ??
              generator.darkMutedColor?.color ??
              generator.dominantColor?.color ??
              const Color(0xFF4C566A);
        });
      }
    } catch (e) {
      debugPrint("Renk çıkarma hatası: $e");
    }
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _navigateToAlbum(BuildContext context, String albumName) {
    final albumMap = metadataService.allAlbums.firstWhere(
      (a) => a['album'] == albumName,
      orElse: () => null,
    );

    if (albumMap != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              AlbumDetailScreen(albumData: albumMap as Map<String, dynamic>),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Albüm detayları bulunamadı.")),
      );
    }
  }

  void _openTranslationModal(
    BuildContext context,
    String title,
    String content,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      barrierColor: Colors.black.withValues(alpha: 0.5),
      builder: (ctx) => _TranslationModal(
        title: title,
        content: content,
        bgStart: _dynamicBgColor, // Modala da dinamik rengi gönderiyoruz!
        bgEnd: _bgEnd,
        accent: _accent,
        textMain: _textMain,
        textSub: _textSub,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final coverUrl = widget.songData['song_cover']?.toString().replaceFirst(
      '/',
      'assets/',
    );
    final title = widget.songData['name'] ?? 'Unknown Song';
    final artist = widget.songData['artist'] ?? 'Taylor Swift';
    final albumName = widget.songData['album'] ?? '';

    final spotify = widget.songData['spotify']?.toString();
    final soundcloud = widget.songData['soundcloud']?.toString();
    final youtube = widget.songData['video']?.toString();
    final appleId = widget.songData['apple_music_id']?.toString();

    return Scaffold(
      // AnimatedContainer sayesinde renk bulunduğunda yumuşak bir geçiş yapar
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 600),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_dynamicBgColor, _bgEnd],
          ),
        ),
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 350,
              pinned: true,
              backgroundColor: Colors.transparent,
              iconTheme: IconThemeData(color: _textMain),
              // --- SİHİRLİ HOME BUTONU ---
              actions: [
                IconButton(
                  icon: const Icon(Icons.home_rounded),
                  tooltip: "Ana Ekrana Dön",
                  onPressed: () {
                    // Ne kadar derine inilmiş olursa olsun en baştaki ekrana anında döner
                    Navigator.popUntil(context, (route) => route.isFirst);
                  },
                ),
              ],
              flexibleSpace: FlexibleSpaceBar(
                title: Text(
                  title,
                  style: TextStyle(
                    color: _textMain,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    shadows: const [
                      Shadow(color: Colors.black, blurRadius: 10),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (coverUrl != null && coverUrl.isNotEmpty)
                      Image.asset(
                        coverUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(color: _cardBg),
                      )
                    else
                      Container(
                        color: _cardBg,
                        child: Icon(
                          Icons.music_note,
                          size: 100,
                          color: _textSub.withValues(alpha: 0.3),
                        ),
                      ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, _bgEnd.withValues(alpha: 0.9)],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      artist,
                      style: TextStyle(
                        color: _accent,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),

                    GestureDetector(
                      onTap: () => _navigateToAlbum(context, albumName),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.1),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.album, color: _textSub, size: 16),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                albumName,
                                style: TextStyle(
                                  color: _textSub,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(Icons.chevron_right, color: _accent, size: 16),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        if (youtube != null && youtube.isNotEmpty)
                          _buildPlayButton(
                            Icons.play_arrow_rounded,
                            "YouTube",
                            const Color(0xFFFF0000),
                            () => _launchUrl(
                              'https://www.youtube.com/watch?v=$youtube',
                            ),
                          ),
                        if (spotify != null && spotify.isNotEmpty)
                          _buildPlayButton(
                            Icons.music_note,
                            "Spotify",
                            const Color(0xFF1DB954),
                            () => _launchUrl(spotify),
                          ),
                        if (appleId != null && appleId.isNotEmpty)
                          _buildPlayButton(
                            Icons.apple,
                            "Apple Music",
                            const Color(0xFFFA243C),
                            () => _launchUrl(
                              'https://music.apple.com/album/$appleId',
                            ),
                          ),
                        if (soundcloud != null && soundcloud.isNotEmpty)
                          _buildPlayButton(
                            Icons.cloud,
                            "SoundCloud",
                            const Color(0xFFFF5500),
                            () => _launchUrl(soundcloud),
                          ),
                      ],
                    ),
                    const SizedBox(height: 30),

                    _buildSectionTitle("Track Info"),
                    _buildInfoCard(),
                    const SizedBox(height: 30),

                    if (widget.songData['about'] != null &&
                        widget.songData['about'].toString().length > 1)
                      _buildPreviewCard(
                        context,
                        "About",
                        widget.songData['about'],
                        Icons.info_outline,
                      ),

                    if (widget.songData['lrc'] != null &&
                        widget.songData['lrc'].toString().isNotEmpty)
                      _buildPreviewCard(
                        context,
                        "Lyrics",
                        widget.songData['lrc'],
                        Icons.mic,
                      ),

                    const SizedBox(height: 50),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewCard(
    BuildContext context,
    String title,
    String content,
    IconData icon,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: _accent, size: 18),
              const SizedBox(width: 8),
              Text(
                title.toUpperCase(),
                style: TextStyle(
                  color: _textSub.withValues(alpha: 0.7),
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            content,
            maxLines: 4,
            overflow: TextOverflow.fade,
            style: TextStyle(color: _textSub, height: 1.6, fontSize: 14),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              onTap: () => _openTranslationModal(context, title, content),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _accent.withValues(alpha: 0.5)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "Read More & Translate",
                      style: TextStyle(
                        color: _accent,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.open_in_new, color: _accent, size: 12),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayButton(
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap,
  ) {
    return ActionChip(
      avatar: Icon(icon, color: Colors.white, size: 18),
      label: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
      backgroundColor: color.withValues(alpha: 0.85),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      side: BorderSide.none,
      onPressed: onTap,
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: _textSub.withValues(alpha: 0.5),
          letterSpacing: 1.5,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildInfoCard() {
    String getList(String key) {
      final val = widget.songData[key];
      if (val == null) return "-";
      if (val is List) return val.join(", ");
      return val.toString();
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        children: [
          // YENİ EKLENDİ: Otomatik olarak Albümden Era bilgisini çeker
          _infoRow("Era", metadataService.getSongEra(widget.songData['album'])),
          const SizedBox(height: 10),
          _infoRow("Writers", getList('writer')),
          const SizedBox(height: 10),
          _infoRow("Producers", getList('producer')),
          const SizedBox(height: 10),
          _infoRow("Feat", getList('featured_artists')),
          const SizedBox(height: 10),
          _infoRow("Release", widget.songData['date'] ?? "-"),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: TextStyle(
              color: _accent,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Text(value, style: TextStyle(color: _textMain, fontSize: 12)),
        ),
      ],
    );
  }
}

// --- ÇEVİRİ MODALI ---
class _TranslationModal extends StatefulWidget {
  final String title, content;
  final Color bgStart, bgEnd, accent, textMain, textSub;

  const _TranslationModal({
    required this.title,
    required this.content,
    required this.bgStart,
    required this.bgEnd,
    required this.accent,
    required this.textMain,
    required this.textSub,
  });

  @override
  State<_TranslationModal> createState() => _TranslationModalState();
}

class _TranslationModalState extends State<_TranslationModal> {
  final _translator = GoogleTranslator();
  bool _isTranslating = false;
  bool _isTranslated = false;
  String? _translatedText;
  String? _targetLangCode;

  @override
  void initState() {
    super.initState();
    final locale = PlatformDispatcher.instance.locale;
    _targetLangCode = locale.languageCode;
  }

  Future<void> _translate() async {
    if (_isTranslated) {
      setState(() {
        _isTranslated = false;
        _translatedText = null;
      });
      return;
    }
    if (_targetLangCode == 'en') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("System language is already English.")),
      );
      return;
    }
    setState(() => _isTranslating = true);
    try {
      final translation = await _translator.translate(
        widget.content,
        from: 'auto',
        to: _targetLangCode ?? 'en',
      );
      setState(() {
        _translatedText = translation.text;
        _isTranslated = true;
        _isTranslating = false;
      });
    } catch (e) {
      setState(() => _isTranslating = false);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Translation failed: $e")));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.3,
      maxChildSize: 0.9,
      expand: false,
      snap: true,
      builder: (ctx, scrollController) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    widget.bgStart.withValues(alpha: 0.8),
                    widget.bgEnd.withValues(alpha: 0.95),
                  ],
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              ),
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                children: [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 12, bottom: 20),
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 4,
                        height: 20,
                        decoration: BoxDecoration(
                          color: widget.accent,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          widget.title,
                          style: TextStyle(
                            color: widget.textMain,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      _isTranslating
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: widget.accent,
                              ),
                            )
                          : GestureDetector(
                              onTap: _translate,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: _isTranslated
                                      ? widget.accent.withValues(alpha: 0.2)
                                      : Colors.white.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: _isTranslated
                                        ? widget.accent
                                        : Colors.transparent,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.translate,
                                      size: 14,
                                      color: _isTranslated
                                          ? widget.accent
                                          : widget.textSub,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      _isTranslated
                                          ? "Original"
                                          : (_targetLangCode?.toUpperCase() ??
                                                "TR"),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: _isTranslated
                                            ? widget.accent
                                            : widget.textSub,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Divider(color: Colors.white.withValues(alpha: 0.1)),
                  const SizedBox(height: 16),
                  Text(
                    _isTranslated
                        ? (_translatedText ?? widget.content)
                        : widget.content,
                    style: TextStyle(
                      color: widget.textSub,
                      fontSize: 14,
                      height: 1.8,
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
