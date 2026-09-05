import 'dart:ui';
import 'package:flutter/material.dart';
import '../../logic/metadata/metadata_service.dart';
import '../../service_locator.dart';
import '../screens/song_detail_screen.dart';

class HistoryModal extends StatefulWidget {
  final Color bgStart;
  final Color bgEnd;
  final Color accent;
  final Color textMain;
  final Color textSub;
  final Color buttonBg;

  const HistoryModal({
    super.key,
    required this.bgStart,
    required this.bgEnd,
    required this.accent,
    required this.textMain,
    required this.textSub,
    required this.buttonBg,
  });

  @override
  State<HistoryModal> createState() => _HistoryModalState();
}

class _HistoryModalState extends State<HistoryModal> {
  late List<HistoryEntry> _entries;

  @override
  void initState() {
    super.initState();
    _entries = List.from(metadataService.history);
  }

  void _clearHistory() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: widget.buttonBg,
        title: Text(
          'Clear History',
          style: TextStyle(color: widget.textMain, fontSize: 16),
        ),
        content: Text(
          'All listening history will be deleted.',
          style: TextStyle(color: widget.textSub, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: widget.textSub)),
          ),
          TextButton(
            onPressed: () {
              metadataService.clearHistory();
              setState(() => _entries.clear());
              Navigator.pop(ctx);
            },
            child: Text('Clear', style: TextStyle(color: widget.accent)),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);

    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';

    return '${dt.day}/${dt.month}/${dt.year}';
  }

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
                widget.bgStart.withOpacity(0.82),
                widget.bgEnd.withOpacity(0.97),
              ],
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: Colors.white.withOpacity(0.07)),
          ),
          child: Column(
            children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 4),
                  width: 32,
                  height: 3.5,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 16, 12),
                child: Row(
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
                    Text(
                      'Recently Played',
                      style: TextStyle(
                        color: widget.textMain,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    if (_entries.isNotEmpty)
                      GestureDetector(
                        onTap: _clearHistory,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.07),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Clear',
                            style: TextStyle(
                              color: widget.textSub.withOpacity(0.6),
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Divider(color: Colors.white.withOpacity(0.07), height: 1),
              Expanded(
                child: _entries.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        padding: EdgeInsets.only(
                          top: 8,
                          bottom: MediaQuery.of(context).padding.bottom + 20,
                        ),
                        itemCount: _entries.length,
                        itemBuilder: (context, index) {
                          return _buildEntry(_entries[index], index);
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.history_rounded,
            size: 48,
            color: widget.textSub.withOpacity(0.2),
          ),
          const SizedBox(height: 12),
          Text(
            'No history yet',
            style: TextStyle(
              color: widget.textSub.withOpacity(0.35),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Matched songs will appear here',
            style: TextStyle(
              color: widget.textSub.withOpacity(0.2),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEntry(HistoryEntry entry, int index) {
    // O anki şarkının objesini çekiyoruz ki platform detaylarını görebilelim
    final songMap = metadataService.getSongDetails(entry.trackTitle);

    // Platformlarda var mı yok mu kontrolleri
    final hasYoutube =
        songMap != null && songMap['video']?.toString().isNotEmpty == true;
    final hasSpotify =
        songMap != null && songMap['spotify']?.toString().isNotEmpty == true;
    final hasSoundcloud =
        songMap != null && songMap['soundcloud']?.toString().isNotEmpty == true;
    final hasApple =
        songMap != null &&
        songMap['apple_music_id']?.toString().isNotEmpty == true;

    return GestureDetector(
      onTap: () {
        if (songMap != null) {
          Navigator.pop(context);
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => SongDetailScreen(songData: songMap),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Song details not found.")),
          );
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.04),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    color: widget.textSub.withOpacity(0.25),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.trackTitle,
                      style: TextStyle(
                        color: widget.textMain,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          Icons.radio_rounded,
                          size: 10,
                          color: widget.accent.withOpacity(0.7),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            "${entry.stationName} · ${_formatTime(entry.playedAt)}",
                            style: TextStyle(
                              color: widget.accent.withOpacity(0.7),
                              fontSize: 11,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // PLATFORM İKONLARI ALANI (Bilgi Amaçlı)
              if (songMap != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hasYoutube)
                      const Icon(
                        Icons.play_circle_fill,
                        color: Color(0xFFFF0000),
                        size: 16,
                      ),
                    if (hasYoutube) const SizedBox(width: 4),
                    if (hasSpotify)
                      const Icon(
                        Icons.music_note,
                        color: Color(0xFF1DB954),
                        size: 16,
                      ),
                    if (hasSpotify) const SizedBox(width: 4),
                    if (hasApple)
                      const Icon(
                        Icons.apple,
                        color: Color(0xFFFA243C),
                        size: 16,
                      ),
                    if (hasApple) const SizedBox(width: 4),
                    if (hasSoundcloud)
                      const Icon(
                        Icons.cloud,
                        color: Color(0xFFFF5500),
                        size: 16,
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Gösterme fonksiyonu ──
void showHistoryModal(
  BuildContext context, {
  required Color bgStart,
  required Color bgEnd,
  required Color accent,
  required Color textMain,
  required Color textSub,
  required Color buttonBg,
}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    barrierColor: Colors.black.withOpacity(0.3),
    builder: (_) => DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.3,
      maxChildSize: 0.92,
      expand: false,
      snap: true,
      snapSizes: const [0.6, 0.92],
      builder: (_, scrollController) => HistoryModal(
        bgStart: bgStart,
        bgEnd: bgEnd,
        accent: accent,
        textMain: textMain,
        textSub: textSub,
        buttonBg: buttonBg,
      ),
    ),
  );
}
