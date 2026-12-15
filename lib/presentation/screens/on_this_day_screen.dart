import 'package:material_ui/material_ui.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'dart:ui';
import '../../data/models/on_this_day_model.dart';
import '../../data/services/on_this_day_service.dart';
import '../../logic/translation/on_this_day_translator.dart';
import '../widgets/translate_toggle_button.dart';
import 'on_this_day_detail_screen.dart';
import 'liked_events_screen.dart';

const _bg = Color(0xFF1E1E2C);
const _card = Color(0xFF2D2D44);
const _accent = Color(0xFFBF616A);
const _textMain = Colors.white;
const _textSub = Color(0xFFD8DEE9);

class OnThisDayScreen extends StatefulWidget {
  const OnThisDayScreen({super.key});

  @override
  State<OnThisDayScreen> createState() => _OnThisDayScreenState();
}

class _OnThisDayScreenState extends State<OnThisDayScreen> {
  final OnThisDayService _service = OnThisDayService();
  final _translator = OnThisDayTranslator.instance;
  final String _targetLangCode =
      PlatformDispatcher.instance.locale.languageCode;

  // ── "Today in History" bölümü: gün gezinme ──
  late DateTime _refDate; // yıl önemsiz, sadece gün/ay taşıyıcı
  Future<List<OnThisDayEntry>>? _dayEntriesFuture;
  bool _dayTranslating = false;
  bool _dayTranslated = false;
  Map<String, String> _dayTranslatedTitles = {};

  // ── Yıl gezinme bölümü ──
  List<String>? _years;
  int _yearIndex = 0;
  int _yearSlideDirection = 1; // 1: sağdan gel, -1: soldan gel
  Future<List<OnThisDayEntry>>? _yearEntriesFuture;
  bool _yearTranslating = false;
  bool _yearTranslated = false;
  Map<String, String> _yearTranslatedTitles = {};

  // ── Açılışta göster tercihi (AppBar'dan her zaman erişilebilir olsun diye) ──
  bool? _showOnLaunchPref; // null = henüz yüklenmedi

  @override
  void initState() {
    super.initState();
    _refDate = DateTime.now();
    _reloadDayEntries();
    _initYears();
    _loadShowOnLaunchPref();
  }

  Future<void> _loadShowOnLaunchPref() async {
    final value = await _service.getShowOnLaunch();
    if (mounted) setState(() => _showOnLaunchPref = value);
  }

  Future<void> _toggleShowOnLaunchPref() async {
    final newValue = !(_showOnLaunchPref ?? true);
    await _service.setShowOnLaunch(newValue);
    if (!mounted) return;
    setState(() => _showOnLaunchPref = newValue);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          newValue
              ? 'On This Day will show automatically on launch'
              : 'On This Day launch popup turned off',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  bool get _isRealToday {
    final now = DateTime.now();
    return _refDate.day == now.day && _refDate.month == now.month;
  }

  void _reloadDayEntries() {
    _dayTranslated = false;
    _dayTranslatedTitles = {};
    _dayEntriesFuture = _service.fetchEntriesForDate(
      _refDate.day,
      _service.monthNameForIndex(_refDate.month),
    );
  }

  void _shiftDay(int delta) {
    setState(() {
      _refDate = _refDate.add(Duration(days: delta));
      _reloadDayEntries();
    });
  }

  Future<void> _initYears() async {
    final years = await _service.fetchDistinctYearsSorted();
    if (!mounted || years.isEmpty) return;
    setState(() {
      _years = years;
      _yearIndex = years.length - 1; // en güncel yıldan başla
      _yearEntriesFuture = _service.fetchEntriesForYear(years[_yearIndex]);
    });
  }

  void _shiftYear(int delta) {
    if (_years == null) return;
    final newIndex = _yearIndex + delta;
    if (newIndex < 0 || newIndex >= _years!.length) return;
    setState(() {
      _yearSlideDirection = delta;
      _yearIndex = newIndex;
      _yearTranslated = false;
      _yearTranslatedTitles = {};
      // Bellekteki cache'ten anında okunur, yeniden dosya/ağ erişimi yok.
      _yearEntriesFuture = _service.fetchEntriesForYear(_years![_yearIndex]);
    });
  }

  Future<void> _translateDaySection(List<OnThisDayEntry> entries) async {
    if (_dayTranslated) {
      setState(() {
        _dayTranslated = false;
        _dayTranslatedTitles = {};
      });
      return;
    }
    if (_targetLangCode == 'en') return;
    setState(() => _dayTranslating = true);
    try {
      final titles = await _translator.translateTitles(entries, _targetLangCode);
      setState(() {
        _dayTranslatedTitles = titles;
        _dayTranslated = true;
        _dayTranslating = false;
      });
    } catch (_) {
      setState(() => _dayTranslating = false);
    }
  }

  Future<void> _translateYearSection(List<OnThisDayEntry> entries) async {
    if (_yearTranslated) {
      setState(() {
        _yearTranslated = false;
        _yearTranslatedTitles = {};
      });
      return;
    }
    if (_targetLangCode == 'en') return;
    setState(() => _yearTranslating = true);
    try {
      final titles = await _translator.translateTitles(entries, _targetLangCode);
      setState(() {
        _yearTranslatedTitles = titles;
        _yearTranslated = true;
        _yearTranslating = false;
      });
    } catch (_) {
      setState(() => _yearTranslating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        title: const Text(
          'On This Day',
          style: TextStyle(color: _textMain, fontWeight: FontWeight.w700),
        ),
        iconTheme: const IconThemeData(color: _textMain),
        actions: [
          IconButton(
            icon: Icon(
              (_showOnLaunchPref ?? true)
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_off_rounded,
              color: (_showOnLaunchPref ?? true) ? _accent : _textSub,
            ),
            tooltip: (_showOnLaunchPref ?? true)
                ? 'Showing on launch (tap to turn off)'
                : 'Not showing on launch (tap to turn on)',
            onPressed: _showOnLaunchPref == null
                ? null
                : _toggleShowOnLaunchPref,
          ),
          IconButton(
            icon: const Icon(Icons.bookmark_rounded, color: _textSub),
            tooltip: 'Liked Events',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LikedEventsScreen()),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _buildDaySection(),
          const SizedBox(height: 8),
          Divider(color: Colors.white.withValues(alpha: 0.06), height: 32),
          _buildYearSection(),
        ],
      ),
    );
  }

  // ══════════════════════════ TODAY IN HISTORY ══════════════════════════

  Widget _buildDaySection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_today_rounded, color: _accent, size: 16),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Today in History',
                  style: TextStyle(
                    color: _accent,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TranslateToggleButton(
                isTranslating: _dayTranslating,
                isTranslated: _dayTranslated,
                targetLangCode: _targetLangCode,
                accent: _accent,
                textSub: _textSub,
                onTap: () async {
                  final entries = await _dayEntriesFuture;
                  if (entries != null) _translateDaySection(entries);
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Gün gezinme
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: () => _shiftDay(-1),
                child: const Icon(Icons.chevron_left_rounded, color: _textSub),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    _isRealToday
                        ? 'Today'
                        : '${_refDate.day} ${_service.monthNameForIndex(_refDate.month)}',
                    style: const TextStyle(
                      color: _textMain,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => _shiftDay(1),
                child: const Icon(Icons.chevron_right_rounded, color: _textSub),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FutureBuilder<List<OnThisDayEntry>>(
            future: _dayEntriesFuture,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: CircularProgressIndicator(color: _accent),
                  ),
                );
              }
              final entries = snapshot.data!;
              if (entries.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      'Nothing recorded for this day.',
                      style: TextStyle(color: _textSub.withValues(alpha: 0.4)),
                    ),
                  ),
                );
              }
              return Column(
                children: entries
                    .map((e) => _EntryTile(
                          entry: e,
                          overrideTitle: _dayTranslatedTitles[e.id],
                          highlighted: true,
                        ))
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  // ══════════════════════════ YIL GEZİNME BÖLÜMÜ ══════════════════════════

  Widget _buildYearSection() {
    if (_years == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator(color: _accent)),
      );
    }
    if (_years!.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Text(
          'No archive data found.',
          style: TextStyle(color: _textSub.withValues(alpha: 0.5)),
        ),
      );
    }

    final currentYear = _years![_yearIndex];

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Browse by Year',
                  style: TextStyle(
                    color: _textSub,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              TranslateToggleButton(
                isTranslating: _yearTranslating,
                isTranslated: _yearTranslated,
                targetLangCode: _targetLangCode,
                accent: _accent,
                textSub: _textSub,
                onTap: () async {
                  final entries = await _yearEntriesFuture;
                  if (entries != null) _translateYearSection(entries);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Kayan/silikleşen yıl seçici
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: () => _shiftYear(-1),
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: _yearIndex > 0 ? _textMain : _textSub.withValues(alpha: 0.2),
                  size: 32,
                ),
              ),
              SizedBox(
                width: 140,
                child: ClipRect(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 320),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      final isIncoming =
                          (child.key as ValueKey).value == currentYear;
                      final beginOffset = isIncoming
                          ? Offset(_yearSlideDirection.toDouble(), 0)
                          : Offset(-_yearSlideDirection.toDouble(), 0);
                      return ClipRect(
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: beginOffset,
                            end: Offset.zero,
                          ).animate(animation),
                          child: FadeTransition(
                            opacity: animation,
                            child: child,
                          ),
                        ),
                      );
                    },
                    child: Text(
                      currentYear,
                      key: ValueKey(currentYear),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _accent,
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => _shiftYear(1),
                child: Icon(
                  Icons.chevron_right_rounded,
                  color: _yearIndex < _years!.length - 1
                      ? _textMain
                      : _textSub.withValues(alpha: 0.2),
                  size: 32,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FutureBuilder<List<OnThisDayEntry>>(
            future: _yearEntriesFuture,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: CircularProgressIndicator(color: _accent),
                  ),
                );
              }
              final entries = snapshot.data!;
              if (entries.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      'No events recorded for $currentYear.',
                      style: TextStyle(color: _textSub.withValues(alpha: 0.4)),
                    ),
                  ),
                );
              }
              return Column(
                children: entries
                    .map((e) => _EntryTile(
                          entry: e,
                          overrideTitle: _yearTranslatedTitles[e.id],
                        ))
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  final OnThisDayEntry entry;
  final String? overrideTitle;
  final bool highlighted;

  const _EntryTile({
    required this.entry,
    this.overrideTitle,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final coverUrl = entry.hasImages
        ? (entry.images.first.thumbnail ?? entry.images.first.url)
        : null;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => OnThisDayDetailScreen(entry: entry),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _card.withValues(alpha: highlighted ? 0.7 : 0.4),
          borderRadius: BorderRadius.circular(14),
          border: highlighted
              ? Border.all(color: _accent.withValues(alpha: 0.35))
              : null,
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
                  errorWidget: (_, _, _) => Container(
                    width: 52,
                    height: 52,
                    color: Colors.white.withValues(alpha: 0.05),
                  ),
                  placeholder: (_, _) => Container(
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
                    overrideTitle ?? entry.shortTitle,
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
          ],
        ),
      ),
    );
  }
}
