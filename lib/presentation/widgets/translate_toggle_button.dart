import 'package:material_ui/material_ui.dart';

/// Çeviri aç/kapat butonu. Kenarlıksız, ikon + kısa metin.
class TranslateToggleButton extends StatelessWidget {
  final bool isTranslating;
  final bool isTranslated;
  final String? targetLangCode;
  final Color accent;
  final Color textSub;
  final VoidCallback onTap;
  final double iconSize;

  const TranslateToggleButton({
    super.key,
    required this.isTranslating,
    required this.isTranslated,
    required this.targetLangCode,
    required this.accent,
    required this.textSub,
    required this.onTap,
    this.iconSize = 15,
  });

  @override
  Widget build(BuildContext context) {
    if (isTranslating) {
      return Padding(
        padding: const EdgeInsets.all(8),
        child: SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2, color: accent),
        ),
      );
    }

    final color = isTranslated ? accent : textSub;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.translate_rounded, size: iconSize, color: color),
            const SizedBox(width: 6),
            Text(
              isTranslated
                  ? 'Original'
                  : (targetLangCode?.toUpperCase() ?? 'EN'),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}