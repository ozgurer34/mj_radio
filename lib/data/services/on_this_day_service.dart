import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/on_this_day_model.dart';

// Arka plan isolate'inde çalışacak parse fonksiyonu (json_service.dart'taki
// desenin aynısı).
List<OnThisDayEntry> _parseOnThisDay(String jsonString) {
  final decoded = json.decode(jsonString) as List;
  return decoded
      .map((e) => OnThisDayEntry.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// ÖNEMLİ: Bu servis, JsonService (songs/stations/albums) akışından
/// bilerek tamamen bağımsız tutuldu. Şu iki sebeple:
///  1) on_this_day.json boyutu büyük olabileceği için uygulama açılışını
///     (radyo başlatmayı) YAVAŞLATMAMASI gerekiyor.
///  2) Bu yüzden veri, sadece "Tarihte Bugün" özelliği ilk kullanıldığında
///     (ekran açıldığında veya home kartı ilk render olduğunda) yüklenir,
///     _initData() içine hiç eklenmez.
class OnThisDayService {
  static List<OnThisDayEntry>? _cachedEntries;
  static Future<void>? _loadingFuture;
  static const String _prefKeyShowOnLaunch = 'on_this_day_show_on_launch';

  static const List<String> _months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  Future<void> _ensureLoaded() async {
    if (_cachedEntries != null) return;
    _loadingFuture ??= _load();
    await _loadingFuture;
  }

  Future<void> _load() async {
    try {
      final raw = await rootBundle.loadString('assets/data/on_this_day.json');
      _cachedEntries = await compute(_parseOnThisDay, raw);
    } catch (e) {
      debugPrint('OnThisDay JSON yükleme hatası: $e');
      _cachedEntries = [];
    }
  }

  /// Tüm kayıtlar (tam timeline ekranı için). Yıla göre eskiden yeniye sıralı;
  /// yılı olmayan (year boş) kayıtlar en sona atılır.
  Future<List<OnThisDayEntry>> fetchAll() async {
    await _ensureLoaded();
    final all = List<OnThisDayEntry>.from(_cachedEntries ?? const []);
    all.sort((a, b) {
      final ay = a.yearAsInt;
      final by = b.yearAsInt;
      if (ay == null && by == null) return 0;
      if (ay == null) return 1;
      if (by == null) return -1;
      return ay.compareTo(by);
    });
    return all;
  }

  /// Belirli bir gün/aya denk gelen (sadece date_precision == "day" olan)
  /// kayıtlar, en yeni yıldan en eskiye sıralı. Gün gezinme (prev/next) için
  /// genel amaçlı metod - "bugün" de dahil olmak üzere herhangi bir tarih
  /// sorgulanabilir.
  Future<List<OnThisDayEntry>> fetchEntriesForDate(
    int day,
    String monthName,
  ) async {
    await _ensureLoaded();
    final matches = (_cachedEntries ?? const [])
        .where((e) => e.matchesMonthDay(day, monthName))
        .toList();
    matches.sort((a, b) => (b.yearAsInt ?? 0).compareTo(a.yearAsInt ?? 0));
    return matches;
  }

  Future<List<OnThisDayEntry>> fetchTodaysEntries({DateTime? now}) {
    final today = now ?? DateTime.now();
    return fetchEntriesForDate(today.day, _months[today.month - 1]);
  }

  String monthNameForIndex(int monthIndex1to12) => _months[monthIndex1to12 - 1];

  /// Verideki tüm farklı yıllar, artan sırada. "Yıl gezinme" ekranı için.
  /// fetchAll() zaten tüm veriyi RAM'e yüklediğinden bu işlem ek bir
  /// dosya/ağ erişimi gerektirmez - sadece bellekteki listeden süzme yapar.
  Future<List<String>> fetchDistinctYearsSorted() async {
    await _ensureLoaded();
    final years = (_cachedEntries ?? const [])
        .map((e) => e.year)
        .where((y) => y.isNotEmpty)
        .toSet()
        .toList();
    years.sort((a, b) => (int.tryParse(a) ?? 0).compareTo(int.tryParse(b) ?? 0));
    return years;
  }

  /// Belirli bir yıla ait tüm kayıtlar. Yine bellekteki cache'ten anında
  /// okunur, yıl değiştirmek "loading" gerektirmez.
  Future<List<OnThisDayEntry>> fetchEntriesForYear(String year) async {
    await _ensureLoaded();
    final matches =
        (_cachedEntries ?? const []).where((e) => e.year == year).toList();
    // Aynı yıl içinde ay/gün sırasına göre değil, JSON'daki doğal sırayla
    // bırakıyoruz; istenirse burada ay bazlı sıralama eklenebilir.
    return matches;
  }

  /// Uygulama açılışında "On This Day" modal'ının otomatik gösterilip
  /// gösterilmeyeceği. Varsayılan: true (kullanıcı hiç ayarlamadıysa göster).
  Future<bool> getShowOnLaunch() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefKeyShowOnLaunch) ?? true;
  }

  Future<void> setShowOnLaunch(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKeyShowOnLaunch, value);
  }

  // ── Beğenilen (Liked) olaylar ──
  // Sadece kayıt ID'leri saklanır; tam detay her zaman fetchAll() cache'inden
  // ID ile eşleştirilerek çekilir. Böylece depolama minimal kalır.
  static const String _prefKeyLikedIds = 'on_this_day_liked_ids';

  Future<Set<String>> getLikedIds() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_prefKeyLikedIds) ?? const []).toSet();
  }

  Future<bool> isLiked(String id) async {
    final ids = await getLikedIds();
    return ids.contains(id);
  }

  /// Beğeni durumunu tersine çevirir, yeni durumu (true = artık beğenilmiş)
  /// döner.
  Future<bool> toggleLike(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final ids = (prefs.getStringList(_prefKeyLikedIds) ?? const []).toSet();
    final nowLiked = !ids.contains(id);
    if (nowLiked) {
      ids.add(id);
    } else {
      ids.remove(id);
    }
    await prefs.setStringList(_prefKeyLikedIds, ids.toList());
    return nowLiked;
  }

  /// Beğenilen ID'lere karşılık gelen tam kayıtlar (Liked Events ekranı için).
  Future<List<OnThisDayEntry>> fetchLikedEntries() async {
    await _ensureLoaded();
    final ids = await getLikedIds();
    if (ids.isEmpty) return const [];
    return (_cachedEntries ?? const [])
        .where((e) => ids.contains(e.id))
        .toList();
  }
}
