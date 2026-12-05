import 'package:flutter/material.dart';
import '../../data/models/on_this_day_model.dart';
import '../../data/services/on_this_day_service.dart';
import '../screens/on_this_day_screen.dart';

/// Home ekranının header'ı ile istasyon listesi arasına eklenecek, bugüne
/// ait bir olay varsa görünen; yoksa hiç yer kaplamayan (SizedBox.shrink)
/// küçük bir banner kart. Mevcut radyo akışına dokunmaz, kendi verisini
/// kendi başına, bağımsız olarak yükler.
class OnThisDayCard extends StatefulWidget {
  final Color cardBg;
  final Color accent;
  final Color textMain;
  final Color textSub;

  const OnThisDayCard({
    super.key,
    required this.cardBg,
    required this.accent,
    required this.textMain,
    required this.textSub,
  });

  @override
  State<OnThisDayCard> createState() => _OnThisDayCardState();
}

class _OnThisDayCardState extends State<OnThisDayCard> {
  final OnThisDayService _service = OnThisDayService();
  late final Future<List<OnThisDayEntry>> _todaysEntriesFuture;

  @override
  void initState() {
    super.initState();
    _todaysEntriesFuture = _service.fetchTodaysEntries();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<OnThisDayEntry>>(
      future: _todaysEntriesFuture,
      builder: (context, snapshot) {
        final entries = snapshot.data ?? const [];
        if (entries.isEmpty) return const SizedBox.shrink();

        final first = entries.first;
        final extraCount = entries.length - 1;

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const OnThisDayScreen()),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: widget.cardBg.withOpacity(0.5),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: widget.accent.withOpacity(0.25)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: widget.accent.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.calendar_today_rounded,
                      color: widget.accent,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          extraCount > 0
                              ? 'Bugün Tarihte · ${first.year} (+$extraCount)'
                              : 'Bugün Tarihte · ${first.year}',
                          style: TextStyle(
                            color: widget.accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          first.shortTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: widget.textMain,
                            fontSize: 12.5,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: widget.textSub.withOpacity(0.5),
                    size: 20,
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
