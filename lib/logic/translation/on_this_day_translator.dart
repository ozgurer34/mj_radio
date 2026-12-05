import 'package:translator/translator.dart';
import '../../data/models/on_this_day_model.dart';

/// Tüm "On This Day" ekranlarında (detay, timeline, startup modal) ortak
/// kullanılan çeviri katmanı. İki amacı var:
///  1) GoogleTranslator çağrısını tek yerden yönetmek.
///  2) Aynı metnin tekrar tekrar çevrilmesini önlemek için basit bir
///     bellek-içi (in-memory) cache tutmak. Cache sadece uygulama açıkken
///     yaşar, kalıcı değildir - buna gerek yok çünkü çeviri ucuz bir işlem
///     değil ama kalıcı saklamaya değecek kadar da kritik değil.
class OnThisDayTranslator {
  OnThisDayTranslator._();
  static final OnThisDayTranslator instance = OnThisDayTranslator._();

  final GoogleTranslator _translator = GoogleTranslator();
  final Map<String, String> _cache = {};

  String _cacheKey(String text, String targetLang) => '$targetLang::$text';

  Future<String> translateText(String text, String targetLang) async {
    if (text.isEmpty) return text;
    final key = _cacheKey(text, targetLang);
    final cached = _cache[key];
    if (cached != null) return cached;

    final result = await _translator.translate(
      text,
      from: 'auto',
      to: targetLang,
    );
    _cache[key] = result.text;
    return result.text;
  }

  /// Bir kaydın title + tarih + description alanlarını PARALEL olarak çevirir.
  /// Tek bir metin haline getirip sonra bölmek yerine ayrı istekler kullanmak,
  /// çeviri motorunun sırayı/satırları bozma riskini ortadan kaldırır.
  Future<OnThisDayTranslation> translateEntry(
    OnThisDayEntry entry,
    String targetLang,
  ) async {
    final results = await Future.wait([
      translateText(entry.shortTitle, targetLang),
      translateText(entry.displayDate, targetLang),
      translateText(
        entry.description.isNotEmpty ? entry.description : entry.title,
        targetLang,
      ),
    ]);
    return OnThisDayTranslation(
      title: results[0],
      date: results[1],
      description: results[2],
    );
  }

  /// Birden fazla kaydın SADECE başlığını çevirir (liste/kart görünümleri
  /// için - description gibi uzun metinleri her kart için çevirmek gereksiz
  /// ve yavaş olur).
  Future<Map<String, String>> translateTitles(
    List<OnThisDayEntry> entries,
    String targetLang,
  ) async {
    final futures = entries.map(
      (e) => translateText(e.shortTitle, targetLang).then((t) => MapEntry(e.id, t)),
    );
    final results = await Future.wait(futures);
    return Map.fromEntries(results);
  }
}

class OnThisDayTranslation {
  final String title;
  final String date;
  final String description;

  OnThisDayTranslation({
    required this.title,
    required this.date,
    required this.description,
  });
}
