import 'dart:ui' show PlatformDispatcher;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../data/models/on_this_day_model.dart';
import '../../data/services/on_this_day_service.dart';
import '../../logic/translation/on_this_day_translator.dart';
import '../screens/on_this_day_detail_screen.dart';
import '../screens/on_this_day_screen.dart';
import '../theme/app_colors.dart';
import 'translate_toggle_button.dart';

/// Modalda en fazla bu kadar olay gösterilir, gerisi "See all" ekranında.
const int _kMaxEntries = 4;

const List<String> _kMonths = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

class OnThisDayStartupModal extends StatefulWidget {
  final List<OnThisDayEntry> entries;
  final ScrollController scrollController;

  const OnThisDayStartupModal({
    super.key,
    required this.entries,
    required this.scrollController,
  });

  @override
  State<OnThisDayStartupModal> createState() => _OnThisDayStartupModalState();
}

class _OnThisDayStartupModalState extends State<OnThisDayStartupModal> {
  final OnThisDayService _service = OnThisDayService();
  final _translator = OnThisDayTranslator.instance;
  final String _targetLangCode =
      PlatformDispatcher.instance.locale.languageCode;

  late final List<OnThisDayEntry> _visible;

  bool _showOnLaunch = true;
  bool _prefLoaded = false;

  bool _isTranslating = false;
  bool _isTranslated = false;
  Map<String, String> _translatedTitles = {};

  @override
  void initState() {
    super.initState();
    _visible = widget.entries.take(_kMaxEntries).toList();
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

  Future<void> _toggleLaunchPref() async {
    final next = !_showOnLaunch;
    setState(() => _showOnLaunch = next);
    await _service.setShowOnLaunch(next);
  }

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
          await _translator.translateTitles(_visible, _targetLangCode);
      if (!mounted) return;
      setState(() {
        _translatedTitles = titles;
        _isTranslated = true;
        _isTranslating = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isTranslating = false);
    }
  }

  void _openSeeAll() {
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.push(
      MaterialPageRoute(builder: (_) => const OnThisDayScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              controller: widget.scrollController,
              slivers: [
                SliverToBoxAdapter(child: _buildHandle()),
                SliverToBoxAdapter(child: _buildHeader()),
                SliverList.builder(
                  itemCount: _visible.length,
                  itemBuilder: (context, index) {
                    final entry = _visible[index];
                    return _EntryRow(
                      entry: entry,
                      overrideTitle: _translatedTitles[entry.id],
                    );
                  },
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 8)),
              ],
            ),
          ),
          _buildFooter(MediaQuery.of(context).padding.bottom),
        ],
      ),
    );
  }

  Widget _buildHandle() {
    return Center(
      child: Container(
        margin: const EdgeInsets.only(top: 10, bottom: 14),
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final now = DateTime.now();
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'On This Day',
                  style: TextStyle(
                    color: AppColors.textMain,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${now.day} ${_kMonths[now.month - 1]}',
                  style: const TextStyle(
                    color: AppColors.textSub,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          // Cihaz dili İngilizce ise çevirecek bir şey yok, buton gizlenir.
          if (_targetLangCode != 'en')
            TranslateToggleButton(
              isTranslating: _isTranslating,
              isTranslated: _isTranslated,
              targetLangCode: _targetLangCode,
              accent: AppColors.accentSoft,
              textSub: AppColors.textSub,
              onTap: _translate,
            ),
        ],
      ),
    );
  }

  Widget _buildFooter(double bottomInset) {
    const subStyle = TextStyle(color: AppColors.textSub, fontSize: 12);

    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      padding: EdgeInsets.fromLTRB(24, 0, 16, bottomInset),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: !_prefLoaded
                  ? const SizedBox(height: 48)
                  : GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _toggleLaunchPref,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: _showOnLaunch
                            ? const Text(
                                "Don't show on launch",
                                style: subStyle,
                              )
                            : Text.rich(
                                const TextSpan(
                                  style: subStyle,
                                  children: [
                                    TextSpan(text: "Won't show on launch · "),
                                    TextSpan(
                                      text: 'Undo',
                                      style: TextStyle(
                                        color: AppColors.accentSoft,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                      ),
                    ),
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _openSeeAll,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'See all',
                    style: TextStyle(
                      color: AppColors.accentSoft,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.accentSoft,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  final OnThisDayEntry entry;
  final String? overrideTitle;

  const _EntryRow({required this.entry, this.overrideTitle});

  @override
  Widget build(BuildContext context) {
    final coverUrl = entry.hasImages
        ? (entry.images.first.thumbnail ?? entry.images.first.url)
        : null;

    return InkWell(
      onTap: () {
        final navigator = Navigator.of(context);
        navigator.pop(); // Önce modalı kapat
        navigator.push(
          MaterialPageRoute(
            builder: (_) => OnThisDayDetailScreen(entry: entry),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Sol kolon: yıl + (varsa) küçük kapak
            SizedBox(
              width: 56,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${entry.year}',
                    style: const TextStyle(
                      color: AppColors.accentSoft,
                      fontSize: 13,
                      height: 1.65,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (coverUrl != null) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: CachedNetworkImage(
                        imageUrl: coverUrl,
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => Container(
                          width: 44,
                          height: 44,
                          color: AppColors.surfaceHigh,
                        ),
                        errorWidget: (_, __, ___) => Container(
                          width: 44,
                          height: 44,
                          color: AppColors.surfaceHigh,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: Text(
                overrideTitle ?? entry.shortTitle,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textMain,
                  fontSize: 14.5,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Modalı gösterir. Renkler artık AppColors'tan okunduğu için
/// çağıran tarafın renk geçirmesine gerek yok.
void showOnThisDayStartupModal(
  BuildContext context, {
  required List<OnThisDayEntry> entries,
}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    barrierColor: Colors.black.withValues(alpha: 0.5),
    builder: (_) => DraggableScrollableSheet(
      initialChildSize: 0.62,
      minChildSize: 0.3,
      maxChildSize: 0.92,
      expand: false,
      snap: true,
      snapSizes: const [0.62, 0.92],
      builder: (_, scrollController) => OnThisDayStartupModal(
        entries: entries,
        scrollController: scrollController,
      ),
    ),
  );
}