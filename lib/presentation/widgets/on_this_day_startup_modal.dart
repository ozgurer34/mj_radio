import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../data/models/on_this_day_model.dart';
import '../../data/services/on_this_day_service.dart';
import '../../logic/translation/on_this_day_translator.dart';
import '../screens/on_this_day_detail_screen.dart';
import 'translate_toggle_button.dart';

class OnThisDayStartupModal extends StatefulWidget {
  final List<OnThisDayEntry> entries;
  final Color bgStart;
  final Color bgEnd;
  final Color accent;
  final Color textMain;
  final Color textSub;
  final Color cardBg;

  const OnThisDayStartupModal({
    super.key,
    required this.entries,
    required this.bgStart,
    required this.bgEnd,
    required this.accent,
    required this.textMain,
    required this.textSub,
    required this.cardBg,
  });

  @override
  State<OnThisDayStartupModal> createState() => _OnThisDayStartupModalState();
}

class _OnThisDayStartupModalState extends State<OnThisDayStartupModal> {
  final OnThisDayService _service = OnThisDayService();
  final _translator = OnThisDayTranslator.instance;
  final String _targetLangCode =
      PlatformDispatcher.instance.locale.languageCode;
  bool _showOnLaunch = true;
  bool _prefLoaded = false;

  bool _isTranslating = false;
  bool _isTranslated = false;
  Map<String, String> _translatedTitles = {};

  Future<void> _translate() async {
    if (_isTranslated) {
      setState(() {
        _isTranslated = false;
        _translatedTitles = {};
      });
      return;
    }
    if (_targetLangCode == 'en') return;
    setState(() => _isTranslating = true);
    try {
      final titles =
          await _translator.translateTitles(widget.entries, _targetLangCode);
      setState(() {
        _translatedTitles = titles;
        _isTranslated = true;
        _isTranslating = false;
      });
    } catch (_) {
      setState(() => _isTranslating = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _loadPref();
  }

  Future<void> _loadPref() async {
    final value = await _service.getShowOnLaunch();
    if (!mounted) return;
    setState(() {
      _showOnLaunch = value;
      _prefLoaded = true;
    });
  }

  Future<void> _togglePref(bool value) async {
    setState(() => _showOnLaunch = value);
    await _service.setShowOnLaunch(value);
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
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(28)),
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
                padding: const EdgeInsets.fromLTRB(24, 12, 16, 8),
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
                    Icon(Icons.calendar_today_rounded,
                        color: widget.accent, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'On This Day',
                        style: TextStyle(
                          color: widget.textMain,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    TranslateToggleButton(
                      isTranslating: _isTranslating,
                      isTranslated: _isTranslated,
                      targetLangCode: _targetLangCode,
                      accent: widget.accent,
                      textSub: widget.textSub,
                      onTap: _translate,
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Icon(
                        Icons.close_rounded,
                        color: widget.textSub.withOpacity(0.6),
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(color: Colors.white.withOpacity(0.07), height: 1),
              Expanded(
                child: widget.entries.isEmpty
                    ? Center(
                        child: Text(
                          'Nothing found for today.',
                          style: TextStyle(
                            color: widget.textSub.withOpacity(0.5),
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: widget.entries.length,
                        itemBuilder: (context, index) {
                          final entry = widget.entries[index];
                          return _EntryMiniCard(
                            entry: entry,
                            overrideTitle: _translatedTitles[entry.id],
                            accent: widget.accent,
                            textMain: widget.textMain,
                            textSub: widget.textSub,
                            cardBg: widget.cardBg,
                          );
                        },
                      ),
              ),
              Divider(color: Colors.white.withOpacity(0.07), height: 1),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  MediaQuery.of(context).padding.bottom + 12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Show this on launch',
                        style: TextStyle(color: widget.textSub, fontSize: 13),
                      ),
                    ),
                    if (_prefLoaded)
                      Switch(
                        value: _showOnLaunch,
                        activeColor: widget.accent,
                        onChanged: _togglePref,
                      )
                    else
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EntryMiniCard extends StatelessWidget {
  final OnThisDayEntry entry;
  final String? overrideTitle;
  final Color accent;
  final Color textMain;
  final Color textSub;
  final Color cardBg;

  const _EntryMiniCard({
    required this.entry,
    this.overrideTitle,
    required this.accent,
    required this.textMain,
    required this.textSub,
    required this.cardBg,
  });

  @override
  Widget build(BuildContext context) {
    final coverUrl = entry.hasImages
        ? (entry.images.first.thumbnail ?? entry.images.first.url)
        : null;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Navigator.pop(context); // Önce modal'ı kapat
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => OnThisDayDetailScreen(entry: entry),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: cardBg.withOpacity(0.4),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withOpacity(0.05)),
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
                  placeholder: (_, __) => Container(
                    width: 52,
                    height: 52,
                    color: Colors.white.withOpacity(0.05),
                  ),
                  errorWidget: (_, __, ___) => Container(
                    width: 52,
                    height: 52,
                    color: Colors.white.withOpacity(0.05),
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
                    style: TextStyle(
                      color: accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    overrideTitle ?? entry.shortTitle,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textMain,
                      fontSize: 13,
                      height: 1.3,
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
}

/// Gösterme fonksiyonu - history_modal.dart'taki showHistoryModal ile aynı desen.
void showOnThisDayStartupModal(
  BuildContext context, {
  required List<OnThisDayEntry> entries,
  required Color bgStart,
  required Color bgEnd,
  required Color accent,
  required Color textMain,
  required Color textSub,
  required Color cardBg,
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
      builder: (_, __) => OnThisDayStartupModal(
        entries: entries,
        bgStart: bgStart,
        bgEnd: bgEnd,
        accent: accent,
        textMain: textMain,
        textSub: textSub,
        cardBg: cardBg,
      ),
    ),
  );
}
