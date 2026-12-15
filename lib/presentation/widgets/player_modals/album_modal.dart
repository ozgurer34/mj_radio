import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:mjj_radio/presentation/screens/album_detail_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../data/models/track_info.dart';
import '../../../service_locator.dart';
// YENİ EKLENDİ: Albüm detay sayfasına gitmek için
//import 'package:mjj_radio/presentation/screens/album_detail_screen.dart';

void showAlbumModal(
  BuildContext context, {
  required TrackInfo track,
  required Color bgStart,
  required Color bgEnd,
  required Color accent,
  required Color textMain,
  required Color textSub,
  required Color buttonBg,
}) {
  final fullData = metadataService.getFullAlbumData(track.title);

  if (fullData == null) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("No album data found.")));
    return;
  }

  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    barrierColor: Colors.black.withValues(alpha: 0.25),
    builder: (ctx) {
      return DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.25,
        maxChildSize: 0.92,
        expand: false,
        snap: true,
        snapSizes: const [0.65, 0.92],
        builder: (ctx, scrollController) {
          return AlbumModalContent(
            fullData: fullData,
            scrollController: scrollController,
            bgStart: bgStart,
            bgEnd: bgEnd,
            accent: accent,
            textMain: textMain,
            textSub: textSub,
            buttonBg: buttonBg,
          );
        },
      );
    },
  );
}

class AlbumModalContent extends StatefulWidget {
  final Map<String, dynamic> fullData;
  final ScrollController scrollController;
  final Color bgStart, bgEnd, accent, textMain, textSub, buttonBg;

  const AlbumModalContent({
    super.key,
    required this.fullData,
    required this.scrollController,
    required this.bgStart,
    required this.bgEnd,
    required this.accent,
    required this.textMain,
    required this.textSub,
    required this.buttonBg,
  });

  @override
  State<AlbumModalContent> createState() => _AlbumModalContentState();
}

class _AlbumModalContentState extends State<AlbumModalContent> {
  Map<String, dynamic>? _selectedOtherAlbum;

  void _goBack() => setState(() => _selectedOtherAlbum = null);

  @override
  Widget build(BuildContext context) {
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
                widget.bgStart.withValues(alpha: 0.75),
                widget.bgEnd.withValues(alpha: 0.95),
              ],
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            transitionBuilder: (child, animation) => SlideTransition(
              position:
                  Tween<Offset>(
                    begin: _selectedOtherAlbum == null
                        ? const Offset(-0.15, 0)
                        : const Offset(0.15, 0),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    ),
                  ),
              child: FadeTransition(opacity: animation, child: child),
            ),
            child: _selectedOtherAlbum == null
                ? _buildMainPage()
                : _buildOtherAlbumPage(_selectedOtherAlbum!),
          ),
        ),
      ),
    );
  }

  Widget _buildMainPage() {
    final song = widget.fullData['song'] as Map<String, dynamic>?;
    final mainAlbum = widget.fullData['main_album'] as Map<String, dynamic>?;
    final otherAlbums =
        widget.fullData['other_albums'] as List<Map<String, dynamic>>? ?? [];
    final videoId = song?['video'] as String?;

    return KeyedSubtree(
      key: const ValueKey('main'),
      child: ListView(
        controller: widget.scrollController,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          _buildHandle(),
          _buildModalTitle(
            'Album',
            subtitle: mainAlbum?['album'] ?? song?['album'] ?? '',
          ),
          const SizedBox(height: 16),
          if (mainAlbum != null) _buildMainAlbumCard(mainAlbum),
          const SizedBox(height: 20),
          if (videoId != null && videoId.isNotEmpty)
            _buildYouTubeSection(videoId, song?['name'] ?? ''),
          const SizedBox(height: 20),
          if (otherAlbums.isNotEmpty) ...[
            _buildSectionLabel('Also Appears On'),
            const SizedBox(height: 12),
            _buildOtherAlbumsRow(otherAlbums),
          ],
          SizedBox(height: MediaQuery.of(context).padding.bottom + 32),
        ],
      ),
    );
  }

  Widget _buildMainAlbumCard(Map<String, dynamic> album) {
    final coverPath = album['album_cover'] as String?;
    final tracks =
        album['tracks_named'] as List? ?? album['tracks'] as List? ?? [];
    final date = album['date'] as String? ?? '';
    final era = album['era'] as String? ?? '';

    // YENİ EKLENDİ: Tüm kartı tıklanabilir yaptık!
    return GestureDetector(
      onTap: () {
        // 1. Önce modalı (BottomSheet) kapat
        Navigator.pop(context);

        // 2. The Vault'taki tam ekran Albüm sayfasına geçiş yap
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AlbumDetailScreen(albumData: album),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _buildCoverWidget(coverPath, size: 90),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        album['album'] ?? '',
                        style: TextStyle(
                          color: widget.textMain,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          shadows: const [
                            Shadow(
                              color: Colors.black54,
                              blurRadius: 6,
                              offset: Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                      if (era.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          era,
                          style: TextStyle(
                            color: widget.accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (date.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          date,
                          style: TextStyle(
                            color: widget.textSub.withValues(alpha: 0.6),
                            fontSize: 11,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      // Tıklanabilir olduğunu belli etmek için küçük bir ibare eklendi
                      Row(
                        children: [
                          Text(
                            '${tracks.length} tracks',
                            style: TextStyle(
                              color: widget.textSub.withValues(alpha: 0.45),
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.open_in_new,
                            size: 10,
                            color: widget.accent.withValues(alpha: 0.7),
                          ),
                          const SizedBox(width: 2),
                          Text(
                            "View Full Album",
                            style: TextStyle(
                              color: widget.accent.withValues(alpha: 0.7),
                              fontSize: 9,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (tracks.isNotEmpty) ...[
              const SizedBox(height: 14),
              Divider(color: Colors.white.withValues(alpha: 0.07)),
              const SizedBox(height: 8),
              ...tracks.asMap().entries.map((e) {
                final i = e.key;
                final t = e.value.toString();
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 22,
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            color: widget.textSub.withValues(alpha: 0.3),
                            fontSize: 11,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          t,
                          style: TextStyle(
                            color: widget.textSub,
                            fontSize: 12,
                            shadows: const [
                              Shadow(
                                color: Colors.black38,
                                blurRadius: 3,
                                offset: Offset(0, 1),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildYouTubeSection(String videoId, String songName) {
    // URL düzeltildi
    final thumbUrl = 'https://img.youtube.com/vi/$videoId/mqdefault.jpg';
    return GestureDetector(
      onTap: () => _launchYouTube(videoId),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(
                thumbUrl,
                width: double.infinity,
                height: 160,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  height: 160,
                  color: widget.buttonBg,
                  child: Icon(
                    Icons.play_circle_outline,
                    color: widget.textSub,
                    size: 48,
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.65),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: Center(
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.5),
                      width: 2,
                    ),
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 10,
              left: 12,
              right: 12,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF0000).withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'YouTube',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      songName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        shadows: [
                          Shadow(
                            color: Colors.black,
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOtherAlbumsRow(List<Map<String, dynamic>> albums) {
    return SizedBox(
      height: 150,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: albums.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final album = albums[i];
          final hasDetails = album.containsKey('album_cover');
          return GestureDetector(
            onTap: hasDetails
                ? () => setState(() => _selectedOtherAlbum = album)
                : null,
            child: SizedBox(
              width: 100,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: _buildCoverWidget(
                          album['album_cover'] as String?,
                          size: 100,
                        ),
                      ),
                      if (hasDetails)
                        Positioned(
                          right: 4,
                          bottom: 4,
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: widget.accent.withValues(alpha: 0.85),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.chevron_right,
                              color: Colors.white,
                              size: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    album['album'] as String? ?? 'Unknown',
                    style: TextStyle(
                      color: widget.textSub,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if ((album['date'] as String? ?? '').isNotEmpty)
                    Text(
                      album['date'],
                      style: TextStyle(
                        color: widget.textSub.withValues(alpha: 0.4),
                        fontSize: 9,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildOtherAlbumPage(Map<String, dynamic> album) {
    return KeyedSubtree(
      key: const ValueKey('other'),
      child: ListView(
        controller: widget.scrollController,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          _buildHandle(),
          Row(
            children: [
              GestureDetector(
                onTap: _goBack,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.arrow_back_ios_rounded,
                    color: widget.textMain,
                    size: 14,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildModalTitle(
                  'Album',
                  subtitle: album['album'] ?? '',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildMainAlbumCard(album), // Bu kart da tıklanabilir oldu!
          SizedBox(height: MediaQuery.of(context).padding.bottom + 32),
        ],
      ),
    );
  }

  Widget _buildHandle() => Center(
    child: Container(
      margin: const EdgeInsets.only(top: 12, bottom: 18),
      width: 32,
      height: 3.5,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );

  Widget _buildModalTitle(String label, {String subtitle = ''}) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 20,
          decoration: BoxDecoration(
            color: widget.accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: widget.textSub.withValues(alpha: 0.5),
                  fontSize: 10,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (subtitle.isNotEmpty)
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: widget.textMain,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    shadows: const [
                      Shadow(
                        color: Colors.black54,
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSectionLabel(String text) => Text(
    text.toUpperCase(),
    style: TextStyle(
      color: widget.textSub.withValues(alpha: 0.45),
      fontSize: 10,
      letterSpacing: 1.5,
      fontWeight: FontWeight.w700,
    ),
  );

  Widget _buildCoverWidget(String? path, {double size = 80}) {
    if (path == null || path.isEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: widget.buttonBg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          Icons.album_rounded,
          color: widget.textSub.withValues(alpha: 0.4),
          size: size * 0.4,
        ),
      );
    }
    final isLocal = !path.startsWith('http');
    return SizedBox(
      width: size,
      height: size,
      child: isLocal
          ? Image.asset(
              path,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: widget.buttonBg,
                child: Icon(
                  Icons.album_rounded,
                  color: widget.textSub.withValues(alpha: 0.4),
                ),
              ),
            )
          : Image.network(
              path,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: widget.buttonBg,
                child: Icon(
                  Icons.album_rounded,
                  color: widget.textSub.withValues(alpha: 0.4),
                ),
              ),
            ),
    );
  }

  void _launchYouTube(String videoId) async {
    // URL Düzeltildi
    final uri = Uri.parse('https://www.youtube.com/watch?v=$videoId');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not open YouTube.')));
    }
  }
}
