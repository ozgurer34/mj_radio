import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:translator/translator.dart';
import '../../../data/models/track_info.dart';
import '../../../service_locator.dart';
import 'package:url_launcher/url_launcher.dart';

void showDetailsModal(
  BuildContext context, {
  required String type,
  required TrackInfo track,
  required Color bgStart,
  required Color bgEnd,
  required Color accent,
  required Color textMain,
  required Color textSub,
}) {
  final songData = metadataService.getSongDetails(track.title);

  if (songData == null) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("No details found.")));
    return;
  }

  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    barrierColor: Colors.black.withValues(alpha: 0.25),
    builder: (ctx) {
      return _DetailsSheet(
        type: type,
        songData: songData,
        bgStart: bgStart,
        bgEnd: bgEnd,
        accent: accent,
        textMain: textMain,
        textSub: textSub,
      );
    },
  );
}

class _DetailsSheet extends StatefulWidget {
  final String type;
  final Map<String, dynamic> songData;
  final Color bgStart, bgEnd, accent, textMain, textSub;

  const _DetailsSheet({
    required this.type,
    required this.songData,
    required this.bgStart,
    required this.bgEnd,
    required this.accent,
    required this.textMain,
    required this.textSub,
  });

  @override
  State<_DetailsSheet> createState() => _DetailsSheetState();
}

class _DetailsSheetState extends State<_DetailsSheet> {
  final _translator = GoogleTranslator();

  // Çeviri durumları
  bool _isTranslating = false;
  bool _isTranslated = false;
  String? _translatedText;
  String? _targetLangCode;

  @override
  void initState() {
    super.initState();
    // Sistem dilini al (örn: "tr", "de", "fr")
    final locale = PlatformDispatcher.instance.locale;
    _targetLangCode = locale.languageCode;
  }

  String get _originalText {
    if (widget.type == "LRC") {
      return widget.songData['lrc'] ?? "No lyrics available.";
    } else {
      return widget.songData['about'] ?? "No information available.";
    }
  }

  Future<void> _translate() async {
    if (_isTranslated) {
      // Orijinale geri dön
      setState(() {
        _isTranslated = false;
        _translatedText = null;
      });
      return;
    }

    // Sistem dili İngilizce ise çeviri anlamsız, uyar
    if (_targetLangCode == 'en') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("System language is already English."),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() => _isTranslating = true);

    try {
      final translation = await _translator.translate(
        _originalText,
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
    final bool showTranslateButton =
        widget.type == "LRC" || widget.type == "ABOUT";

    // HATA BURADAYDI, SİLDİK: final songData = metadataService.getSongDetails(track.title);
    // Artık direkt olarak üstten gelen "widget.songData" kullanacağız.

    final TextStyle bodyStyle = TextStyle(
      color: widget.textSub,
      fontSize: 12,
      height: 1.8,
      shadows: [
        Shadow(
          color: Colors.black.withValues(alpha: 0.8),
          offset: const Offset(1.5, 1.5),
          blurRadius: 3.0,
        ),
      ],
    );

    // Başlık
    String title = "";
    Widget content = const SizedBox();

    switch (widget.type) {
      case "LRC":
        title = "Lyrics";
        content = Text(
          _isTranslated ? (_translatedText ?? _originalText) : _originalText,
          style: bodyStyle,
        );
        break;
      case "ABOUT":
        title = "About";
        content = Text(
          _isTranslated ? (_translatedText ?? _originalText) : _originalText,
          style: bodyStyle,
        );
        break;
      case "INFO":
        title = "Song Info";

        // Liste olarak gelen verileri string'e çeviren basit yardımcı
        String getList(dynamic data, String key) {
          if (data == null) return "-";
          final val = data[key];
          if (val == null) return "-";
          if (val is List) return val.join(", ");
          return val.toString();
        }

        content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _infoRow("Writer", getList(widget.songData, 'writer')),
            _infoRow("Producer", getList(widget.songData, 'producer')),
            _infoRow(
              "Featured Artists",
              getList(widget.songData, 'featured_artists'),
            ),
            _infoRow("Date", widget.songData['date'] ?? "-"),

            // --- YENİ: SPOTIFY VE SOUNDCLOUD LİNKLERİ ---
            const SizedBox(height: 10),
            Row(
              children: [
                if (widget.songData['spotify'] != null &&
                    widget.songData['spotify'].toString().isNotEmpty)
                  ActionChip(
                    avatar: const Icon(
                      Icons.music_note,
                      color: Colors.white,
                      size: 16,
                    ),
                    label: const Text("Spotify"),
                    backgroundColor: const Color(0xFF1DB954),
                    labelStyle: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                    onPressed: () => launchUrl(
                      Uri.parse(widget.songData['spotify']),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                const SizedBox(width: 10),
                if (widget.songData['soundcloud'] != null &&
                    widget.songData['soundcloud'].toString().isNotEmpty)
                  ActionChip(
                    avatar: const Icon(
                      Icons.cloud,
                      color: Colors.white,
                      size: 16,
                    ),
                    label: const Text("SoundCloud"),
                    backgroundColor: const Color(0xFFFF5500),
                    labelStyle: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                    onPressed: () => launchUrl(
                      Uri.parse(widget.songData['soundcloud']),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
              ],
            ),
          ],
        );
        break;
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.52,
      minChildSize: 0.2,
      maxChildSize: 0.88,
      expand: false,
      snap: true,
      snapSizes: const [0.52, 0.88],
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
                    widget.bgStart.withValues(alpha: 0.72),
                    widget.bgEnd.withValues(alpha: 0.92),
                  ],
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
              ),
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                children: [
                  // Tutma çubuğu
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 12, bottom: 20),
                      width: 32,
                      height: 3.5,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  // Başlık satırı + çeviri butonu
                  Row(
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
                        child: Text(
                          title,
                          style: TextStyle(
                            color: widget.textMain,
                            fontSize: 16,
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
                      ),

                      // Çeviri butonu - sadece LRC ve ABOUT için göster
                      if (showTranslateButton)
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
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _isTranslated
                                        ? widget.accent.withValues(alpha: 0.25)
                                        : Colors.white.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: _isTranslated
                                          ? widget.accent.withValues(alpha: 0.6)
                                          : Colors.white.withValues(alpha: 0.15),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.translate_rounded,
                                        size: 13,
                                        color: _isTranslated
                                            ? widget.accent
                                            : widget.textSub,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        _isTranslated
                                            ? "Original"
                                            : (_targetLangCode?.toUpperCase() ??
                                                  "TR"),
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: _isTranslated
                                              ? widget.accent
                                              : widget.textSub,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                    ],
                  ),

                  const SizedBox(height: 14),
                  Divider(color: Colors.white.withValues(alpha: 0.08)),
                  const SizedBox(height: 12),

                  // İçerik
                  content,

                  SizedBox(height: MediaQuery.of(ctx).padding.bottom + 32),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: TextStyle(
                color: widget.accent.withValues(alpha: 0.8),
                fontWeight: FontWeight.w600,
                fontSize: 11,
                letterSpacing: 0.5,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: widget.textMain,
                fontSize: 12,
                shadows: const [
                  Shadow(
                    color: Colors.black45,
                    blurRadius: 4,
                    offset: Offset(0, 1),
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
