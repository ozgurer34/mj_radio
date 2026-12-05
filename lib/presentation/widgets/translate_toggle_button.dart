import 'package:flutter/material.dart';

/// details_modal.dart'taki çeviri butonuyla aynı görsel dil.
/// 4 farklı yerde (detay, timeline'ın iki bölümü, startup modal) aynı
/// bileşen kullanılıyor.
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
    this.iconSize = 13,
  });

  @override
  Widget build(BuildContext context) {
    if (isTranslating) {
      return SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2, color: accent),
      );
    }

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isTranslated
              ? accent.withOpacity(0.25)
              : Colors.white.withOpacity(0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isTranslated
                ? accent.withOpacity(0.6)
                : Colors.white.withOpacity(0.15),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.translate_rounded,
              size: iconSize,
              color: isTranslated ? accent : textSub,
            ),
            const SizedBox(width: 4),
            Text(
              isTranslated ? 'Original' : (targetLangCode?.toUpperCase() ?? 'EN'),
              style: TextStyle(
                fontSize: 11,
                color: isTranslated ? accent : textSub,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
