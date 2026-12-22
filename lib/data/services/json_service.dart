import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../models/station_model.dart';

/// İstasyon listesi kaynağı ayarları (tek yerde).
class StationSourceConfig {
  /// GitHub'a yüklenen stations.json dosyasının RAW adresi, örneğin:
  /// `https://raw.githubusercontent.com/<kullanıcı>/<repo>/<dal>/stations.json`
  ///
  /// Boş bırakılırsa uzak kaynak hiç denenmez, doğrudan assets kullanılır.
  static const remoteStationsUrl =
      'https://raw.githubusercontent.com/ozgurer34/sub/refs/heads/main/stations.json';

  /// Uzak listeyi beklemek için azami süre. Aşılırsa assets'e düşülür.
  static const remoteTimeout = Duration(seconds: 4);
}

// --- ARKA PLAN FONKSİYONU ---
// Sadece tek bir fonksiyonla tüm JSON'u bir kerede çözüyoruz
Map<String, dynamic> _parseFullJson(String jsonString) {
  return json.decode(jsonString) as Map<String, dynamic>;
}

class JsonService {
  // RAM'de veriyi tutacağımız önbellek (Cache)
  static Map<String, dynamic>? _cachedData;
  static Future<void>? _loadingFuture;

  // İstasyon listesi bir kez belirlenir (uzak ya da assets), sonra aynısı döner.
  static Future<List<StationModel>>? _stationsFuture;

  // Veriyi 1 kez okuyan ve önbelleğe alan fonksiyon
  static Future<void> _ensureDataLoaded() async {
    if (_cachedData != null) return;

    // Zaten yükleniyorsa aynı Future'ı bekle, yeni başlatma
    _loadingFuture ??= _loadData();
    await _loadingFuture;
  }

  static Future<void> _loadData() async {
    try {
      final String response = await rootBundle.loadString(
        'assets/data/songs.json',
      );
      _cachedData = await compute(_parseFullJson, response);
    } catch (e) {
      debugPrint("JSON Dosyası Yükleme Hatası: $e");
      _cachedData = {};
    }
  }

  // ------------------------------------------------------------
  // İSTASYONLAR: önce GitHub, olmazsa assets
  // ------------------------------------------------------------

  Future<List<StationModel>> fetchStations() {
    return _stationsFuture ??= _loadStations();
  }

  static Future<List<StationModel>> _loadStations() async {
    // Şarkı/albüm verisi zaten assets'ten okunuyor. Uzak istek beklenirken
    // paralel başlatılır, böylece ana ekran gecikmez.
    unawaited(_ensureDataLoaded());

    final remote = await _fetchRemoteStations();
    if (remote != null) {
      debugPrint('Istasyonlar: github (${remote.length})');
      return remote;
    }

    final local = await _assetStations();
    debugPrint('Istasyonlar: asset (${local.length})');
    return local;
  }

  /// Uzak listeyi indirir. Her türlü sorunda (adres boş, internet yok,
  /// zaman aşımı, HTTP hatası, bozuk/boş JSON) null döner; sessizce assets'e düşülür.
  static Future<List<StationModel>?> _fetchRemoteStations() async {
    const url = StationSourceConfig.remoteStationsUrl;
    if (url.isEmpty) return null;

    try {
      final res = await http
          .get(Uri.parse(url))
          .timeout(StationSourceConfig.remoteTimeout);
      if (res.statusCode != 200) {
        debugPrint('Uzak istasyon listesi HTTP ${res.statusCode}');
        return null;
      }
      final decoded = json.decode(utf8.decode(res.bodyBytes));
      if (decoded is! Map) return null;
      return _validStations(decoded['stations']);
    } catch (e) {
      debugPrint('Uzak istasyon listesi alinamadi: $e');
      return null;
    }
  }

  static Future<List<StationModel>> _assetStations() async {
    await _ensureDataLoaded();
    return _validStations(_cachedData?['stations']) ?? [];
  }

  /// Ham listeyi StationModel'e çevirir. id ya da streamUrl'i olmayan, okunamayan
  /// ya da `"enabled": false` olan kayıtları atlar. Hiç geçerli kayıt yoksa null döner.
  static List<StationModel>? _validStations(Object? raw) {
    if (raw is! List) return null;
    final result = <StationModel>[];
    for (final e in raw) {
      if (e is! Map) continue;
      try {
        final s = StationModel.fromJson(Map<String, dynamic>.from(e));
        if (s.id.isEmpty || s.streamUrl.isEmpty) continue;
        if (!s.enabled) continue; // "enabled": false ile kapatılmış istasyon
        result.add(s);
      } catch (_) {
        continue;
      }
    }
    return result.isEmpty ? null : result;
  }

  // ------------------------------------------------------------
  // ŞARKILAR VE ALBÜMLER (yalnızca assets)
  // ------------------------------------------------------------

  // Şarkıları Getir (Anında yanıt verir)
  Future<List<dynamic>> fetchSongs() async {
    await _ensureDataLoaded();

    if (_cachedData != null && _cachedData!['songs'] != null) {
      return _cachedData!['songs'] as List<dynamic>;
    }
    return [];
  }

  // Albümleri Getir (Anında yanıt verir)
  Future<List<dynamic>> fetchAlbums() async {
    await _ensureDataLoaded();

    if (_cachedData != null && _cachedData!['albums'] != null) {
      return _cachedData!['albums'] as List<dynamic>;
    }
    return [];
  }
}
