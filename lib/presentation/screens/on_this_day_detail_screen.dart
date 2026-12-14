import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/models/on_this_day_model.dart';
import '../../data/services/on_this_day_service.dart';
import '../../logic/translation/on_this_day_translator.dart';
import '../widgets/linkified_text.dart';
import '../widgets/translate_toggle_button.dart';
import '../widgets/fullscreen_image_viewer.dart';
import '../widgets/peek_carousel.dart';
import 'dart:ui';

class OnThisDayDetailScreen extends StatefulWidget {
  final OnThisDayEntry entry;

  const OnThisDayDetailScreen({super.key, required this.entry});

  @override
  State<OnThisDayDetailScreen> createState() => _OnThisDayDetailScreenState();
}

class _OnThisDayDetailScreenState extends State<OnThisDayDetailScreen> {
  static const _bg = Color(0xFF1E1E2C);
  static const _card = Color(0xFF2D2D44);
  static const _accent = Color(0xFFBF616A);
  static const _textMain = Colors.white;
  static const _textSub = Color(0xFFD8DEE9);

  final OnThisDayService _service = OnThisDayService();
  final _translator = OnThisDayTranslator.instance;

  bool _isTranslating = false;
  bool _isTranslated = false;
  OnThisDayTranslation? _translated;
  String? _targetLangCode;

  bool _isLiked = false;

  @override
  void initState() {
    super.initState();
    _targetLangCode = PlatformDispatcher.instance.locale.languageCode;
    _loadLikeState();
  }

  Future<void> _loadLikeState() async {
    final liked = await _service.isLiked(widget.entry.id);
    if (mounted) setState(() => _isLiked = liked);
  }

  Future<void> _toggleLike() async {
    final newState = await _service.toggleLike(widget.entry.id);
    if (mounted) setState(() => _isLiked = newState);
  }

  /// title + tarih + description'ı TEK butonla, paralel olarak çevirir.
  Future<void> _translate() async {
    if (_isTranslated) {
      setState(() {
        _isTranslated = false;
        _translated = null;
      });
      return;
    }

    if (_targetLangCode == 'en') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This content is already in English.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() => _isTranslating = true);
    try {
      final result = await _translator.translateEntry(
        widget.entry,
        _targetLangCode ?? 'en',
      );
      setState(() {
        _translated = result;
        _isTranslated = true;
        _isTranslating = false;
      });
    } catch (e) {
      setState(() => _isTranslating = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Translation failed: $e')),
        );
      }
    }
  }

  Future<void> _openLink(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Kırık link uygulamayı etkilemesin.
    }
  }

  void _openImageViewer(int initialIndex) {
    final urls = widget.entry.images.map((i) => i.url).toList();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullscreenImageViewer(
          imageUrls: urls,
          initialIndex: initialIndex,
        ),
        fullscreenDialog: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final displayTitle = _isTranslated ? (_translated?.title ?? entry.shortTitle) : entry.shortTitle;
    final displayDate = _isTranslated ? (_translated?.date ?? entry.displayDate) : entry.displayDate;
    final displayDescription = _isTranslated
        ? (_translated?.description ??
            (entry.description.isNotEmpty ? entry.description : entry.title))
        : (entry.description.isNotEmpty ? entry.description : entry.title);

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        iconTheme: const IconThemeData(color: _textMain),
        title: Text(
          displayDate,
          style: const TextStyle(color: _textMain, fontWeight: FontWeight.w700),
        ),
        actions: [
          TranslateToggleButton(
            isTranslating: _isTranslating,
            isTranslated: _isTranslated,
            targetLangCode: _targetLangCode,
            accent: _accent,
            textSub: _textSub,
            onTap: _translate,
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _toggleLike,
            child: Icon(
              _isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: _isLiked ? _accent : _textSub,
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text(
            displayTitle,
            style: const TextStyle(
              color: _textMain,
              fontSize: 19,
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 16),

          LinkifiedText(
            text: displayDescription,
            style: const TextStyle(
              color: _textSub,
              fontSize: 14.5,
              height: 1.6,
            ),
          ),

          if (entry.hasImages) ...[
            const SizedBox(height: 24),
            const _SectionLabel('Images'),
            const SizedBox(height: 10),
            PeekCarousel(
              imageUrls: entry.images
                  .map((img) => img.thumbnail ?? img.url)
                  .toList(),
              onTapImage: _openImageViewer,
              height: 170,
            ),
          ],

          if (entry.hasVideos) ...[
            const SizedBox(height: 24),
            const _SectionLabel('Videos'),
            const SizedBox(height: 10),
            ...entry.videos.map(
              (v) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _LinkButton(
                  icon: Icons.play_circle_fill_rounded,
                  iconColor: const Color(0xFFFF0000),
                  label: 'Watch on YouTube',
                  onTap: () => _openLink(v),
                ),
              ),
            ),
          ],

          if (entry.hasSourceLink) ...[
            const SizedBox(height: 24),
            const _SectionLabel('Source'),
            const SizedBox(height: 10),
            _LinkButton(
              icon: Icons.open_in_new_rounded,
              iconColor: _accent,
              label: 'View original source',
              onTap: () => _openLink(entry.sourceLink),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: _OnThisDayDetailScreenState._textSub,
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.5,
      ),
    );
  }
}

class _LinkButton extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;

  const _LinkButton({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: _OnThisDayDetailScreenState._card.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: iconColor, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: _OnThisDayDetailScreenState._textMain,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                color: _OnThisDayDetailScreenState._textSub, size: 18),
          ],
        ),
      ),
    );
  }
}
