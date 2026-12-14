import 'package:material_ui/material_ui.dart';
import 'package:palette_generator/palette_generator.dart'; // DİNAMİK RENK İÇİN
import '../../service_locator.dart';
import 'song_detail_screen.dart';

class AlbumDetailScreen extends StatefulWidget {
  final Map<String, dynamic> albumData;

  const AlbumDetailScreen({super.key, required this.albumData});

  @override
  State<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends State<AlbumDetailScreen> {
  // Sabit Renkler
  final Color _bgEnd = const Color(0xFF000000);
  final Color _accent = const Color(0xFFBF616A);
  final Color _textMain = const Color(0xFFECEFF4);
  final Color _textSub = const Color(0xFFD8DEE9);
  final Color _cardBg = const Color(0xFF3B4252);

  // Dinamik Renk
  Color _dynamicBgColor = const Color(0xFF4C566A);
  String? _coverUrl;

  @override
  void initState() {
    super.initState();
    _coverUrl = widget.albumData['album_cover']?.toString();
    if (_coverUrl != null) {
      if (_coverUrl!.startsWith('/')) {
        _coverUrl = 'assets$_coverUrl';
      } else if (!_coverUrl!.startsWith('assets/')) {
        _coverUrl = 'assets/$_coverUrl';
      }
    }
    _extractDominantColor();
  }

  Future<void> _extractDominantColor() async {
    if (_coverUrl == null || _coverUrl!.isEmpty) return;

    final isLocal = !_coverUrl!.startsWith('http');
    final imageProvider = isLocal
        ? AssetImage(_coverUrl!)
        : NetworkImage(_coverUrl!) as ImageProvider;

    try {
      final PaletteGenerator generator =
          await PaletteGenerator.fromImageProvider(imageProvider);
      if (mounted) {
        setState(() {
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

  @override
  Widget build(BuildContext context) {
    final title = widget.albumData['album'] ?? 'Unknown Album';
    final date = widget.albumData['date'] ?? '';
    final tracksIds = widget.albumData['tracks'] as List<dynamic>? ?? [];

    return Scaffold(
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
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (_coverUrl != null && _coverUrl!.isNotEmpty)
                      Image.asset(
                        _coverUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(color: _cardBg),
                      )
                    else
                      Container(
                        color: _cardBg,
                        child: Icon(
                          Icons.album,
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
                    // YENİ ROZET TASARIMI BURADA
                    Row(
                      children: [
                        if (widget.albumData['era'] != null &&
                            widget.albumData['era'].toString().isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _accent.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: _accent.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Text(
                              widget.albumData['era'],
                              style: TextStyle(
                                color: _accent,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        if (widget.albumData['era'] != null)
                          const SizedBox(width: 12),
                        if (date.isNotEmpty)
                          Text(
                            "Release: $date",
                            style: TextStyle(
                              color: _textSub.withValues(alpha: 0.8),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      "TRACKLIST",
                      style: TextStyle(
                        color: _textSub.withValues(alpha: 0.5),
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),

            SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final geniusId = tracksIds[index];

                final songMap = metadataService.allSongs.firstWhere(
                  (s) => s['genius_id'] == geniusId,
                  orElse: () => null,
                );

                final songName = songMap != null
                    ? songMap['name']
                    : "Unknown Track";

                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 4,
                  ),
                  leading: Text(
                    "${index + 1}",
                    style: TextStyle(
                      color: _textSub.withValues(alpha: 0.5),
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  title: Text(
                    songName,
                    style: TextStyle(
                      color: _textMain,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  trailing: songMap != null
                      ? Icon(Icons.chevron_right, color: _accent)
                      : null,
                  onTap: songMap != null
                      ? () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  SongDetailScreen(songData: songMap),
                            ),
                          );
                        }
                      : null,
                );
              }, childCount: tracksIds.length),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 50)),
          ],
        ),
      ),
    );
  }
}
