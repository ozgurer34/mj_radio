import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import '../models/station_model.dart';

// --- ARKA PLAN FONKSİYONU ---
// Sadece tek bir fonksiyonla tüm JSON'u bir kerede çözüyoruz
Map<String, dynamic> _parseFullJson(String jsonString) {
  return json.decode(jsonString) as Map<String, dynamic>;
}

class JsonService {
  // RAM'de veriyi tutacağımız önbellek (Cache)
  static Map<String, dynamic>? _cachedData;
  //static bool _isLoading = false; // ← bunu ekle
  static Future<void>? _loadingFuture;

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

  // İstasyonları Getir (Anında yanıt verir)
  Future<List<StationModel>> fetchStations() async {
    await _ensureDataLoaded(); // Verinin yüklü olduğundan emin ol

    if (_cachedData != null && _cachedData!['stations'] != null) {
      final List stationsJson = _cachedData!['stations'];
      return stationsJson.map((e) => StationModel.fromJson(e)).toList();
    }
    return [];
  }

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
