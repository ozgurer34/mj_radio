import 'package:material_ui/material_ui.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../data/models/on_this_day_model.dart';
import '../../data/services/on_this_day_service.dart';
import 'on_this_day_detail_screen.dart';

class LikedEventsScreen extends StatefulWidget {
  const LikedEventsScreen({super.key});

  @override
  State<LikedEventsScreen> createState() => _LikedEventsScreenState();
}

class _LikedEventsScreenState extends State<LikedEventsScreen> {
  final OnThisDayService _service = OnThisDayService();
  late Future<List<OnThisDayEntry>> _likedFuture;

  static const _bg = Color(0xFF1E1E2C);
  static const _card = Color(0xFF2D2D44);
  static const _accent = Color(0xFFBF616A);
  static const _textMain = Colors.white;
  static const _textSub = Color(0xFFD8DEE9);

  @override
  void initState() {
    super.initState();
    _likedFuture = _service.fetchLikedEntries();
  }

  Future<void> _refresh() async {
    setState(() {
      _likedFuture = _service.fetchLikedEntries();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        iconTheme: const IconThemeData(color: _textMain),
        title: const Text(
          'Liked Events',
          style: TextStyle(color: _textMain, fontWeight: FontWeight.w700),
        ),
      ),
      body: FutureBuilder<List<OnThisDayEntry>>(
        future: _likedFuture,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: _accent),
            );
          }
          final entries = snapshot.data!;
          if (entries.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.bookmark_border_rounded,
                      size: 48, color: _textSub.withValues(alpha: 0.25)),
                  const SizedBox(height: 12),
                  Text(
                    'No liked events yet',
                    style: TextStyle(color: _textSub.withValues(alpha: 0.4)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap the heart icon on any event to save it here',
                    style: TextStyle(
                      color: _textSub.withValues(alpha: 0.25),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 12),
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final entry = entries[index];
              final coverUrl = entry.hasImages
                  ? (entry.images.first.thumbnail ?? entry.images.first.url)
                  : null;

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => OnThisDayDetailScreen(entry: entry),
                    ),
                  );
                  _refresh(); // detay sayfasında beğeni kaldırılmış olabilir
                },
                child: Container(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _card.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (coverUrl != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: CachedNetworkImage(
                            imageUrl: coverUrl,
                            width: 52,
                            height: 52,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => Container(
                              width: 52,
                              height: 52,
                              color: Colors.white.withValues(alpha: 0.05),
                            ),
                            errorWidget: (_, _, _) => Container(
                              width: 52,
                              height: 52,
                              color: Colors.white.withValues(alpha: 0.05),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.displayDate,
                              style: const TextStyle(
                                color: _accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              entry.shortTitle,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _textMain,
                                fontSize: 13,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.favorite_rounded,
                          color: _accent, size: 16),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
