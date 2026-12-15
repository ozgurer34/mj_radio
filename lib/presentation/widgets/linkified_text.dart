import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Metin içindeki http(s) linklerini bulup tıklanabilir hale getiren basit
/// bir Text alternatifi. Yeni bir paket eklemeye gerek kalmadan, mevcut
/// url_launcher bağımlılığını kullanır.
class LinkifiedText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final TextStyle? linkStyle;

  const LinkifiedText({
    super.key,
    required this.text,
    this.style,
    this.linkStyle,
  });

  static final RegExp _urlPattern = RegExp(
    r'(https?:\/\/[^\s\)\]]+)',
    caseSensitive: false,
  );

  static Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Sessizce yut: kırık/geçersiz bir link uygulamayı çökertmemeli.
    }
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = style ?? DefaultTextStyle.of(context).style;
    final effectiveLinkStyle =
        linkStyle ??
        baseStyle.copyWith(
          color: Theme.of(context).colorScheme.secondary,
          decoration: TextDecoration.underline,
        );

    if (text.isEmpty) return const SizedBox.shrink();

    final spans = <InlineSpan>[];
    int lastEnd = 0;

    for (final match in _urlPattern.allMatches(text)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: text.substring(lastEnd, match.start)));
      }

      final url = match.group(0)!;
      spans.add(
        TextSpan(
          text: url,
          style: effectiveLinkStyle,
          recognizer: TapGestureRecognizer()..onTap = () => _openUrl(url),
        ),
      );

      lastEnd = match.end;
    }

    if (lastEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastEnd)));
    }

    return RichText(
      text: TextSpan(style: baseStyle, children: spans),
    );
  }
}
