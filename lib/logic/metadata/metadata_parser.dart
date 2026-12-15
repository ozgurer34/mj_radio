import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../../data/models/track_info.dart';

class MetadataParser {
  // Radyonun ID'sine veya URL'ine göre hangi ayrıştırıcıyı kullanacağını seçer
  static TrackInfo? parse(String stationId, String jsonString) {
    try {
      final dynamic data = json.decode(jsonString);

      switch (stationId) {
        case 'rmf_mj':
          return _parseRMF(data);
        case 'exclusive_mj':
          return _parseExclusive(data);
        case '24_7_mj':
          return _parse247(data);
        case 'ilove_mj':
          return _parseILove(data);
        case '80s80s':
          return _parse80s80s(data);
        case '101ru':
          return _parse101ru(data);
        case 'music_star':
          return _parseMusicStar(data);
        default:
          return null;
      }
    } catch (e) {
      debugPrint("Metadata Parse Hatası ($stationId): $e");
      return null;
    }
  }

  // --- ÖZEL AYRIŞTIRICILAR (API / JSON) ---

  // 1. RMF Michael Jackson (Liste dönüyor, order:0 olanı alacağız)
  static TrackInfo _parseRMF(dynamic data) {
    var currentTrack = (data as List).firstWhere(
      (element) => element['order'] == 0,
      orElse: () => data[0],
    );
    return TrackInfo(
      artist: currentTrack['author'] ?? 'Michael Jackson',
      title: currentTrack['title'] ?? 'Unknown',
      coverUrl: currentTrack['coverBigUrl'] ?? currentTrack['coverUrl'],
    );
  }

  // 2. Exclusively MJ
  static TrackInfo _parseExclusive(dynamic data) {
    return TrackInfo(
      artist: data['artist'] ?? 'Michael Jackson',
      title: data['title'] ?? '',
    );
  }

  // 3. 24/7 MJ Radio (Artist ve Title 'title' alanında birleşik: "Artist - Song")
  static TrackInfo _parse247(dynamic data) {
    String fullTitle = data['title'] ?? '';
    String artist = data['iArtist'] ?? '';
    String song = data['iName'] ?? '';
    String? cover = data['iImg'];

    if (song.isEmpty && fullTitle.contains(' - ')) {
      final parts = fullTitle.split(' - ');
      artist = parts[0].trim();
      song = parts.sublist(1).join(' - ').trim();
    }

    return TrackInfo(artist: artist, title: song, coverUrl: cover);
  }

  // 4. I LOVE MICHAEL
  static TrackInfo _parseILove(dynamic data) {
    String artist = "Michael Jackson";
    String title = "";
    String? cover;

    if (data is Map) {
      if (data['title'] != null) title = data['title'].toString();

      if (data['artist'] != null && data['artist'] is Map) {
        artist = data['artist']['name'] ?? "Michael Jackson";
        cover = data['artist']['image'];
      } else if (data['artist'] is String) {
        artist = data['artist'];
      }
    }

    return TrackInfo(artist: artist, title: title, coverUrl: cover);
  }

  // 5. 80s80s
  static TrackInfo _parse80s80s(dynamic data) {
    final entry = data['result']['entry'][0]['song']['entry'][0];
    final artistList = entry['artist']['entry'];
    String artistName = 'Michael Jackson';

    if (artistList is List && artistList.isNotEmpty) {
      artistName = artistList[0]['name'];
    }

    return TrackInfo(
      artist: artistName,
      title: entry['title'] ?? '',
      coverUrl: entry['cover_art_url_xl'] ?? entry['cover_art_url_l'],
    );
  }

  // 6. 101.ru MJ
  static TrackInfo _parse101ru(dynamic data) {
    final short = data['result']['short'];
    return TrackInfo(
      artist: short['titleExecutor'] ?? 'Michael Jackson',
      title: short['titleTrack'] ?? '',
      coverUrl: short['cover']['cover400'] ?? short['cover']['coverHTTP'],
    );
  }

  // 7. Michael Jackson Music Star
  static TrackInfo _parseMusicStar(dynamic data) {
    return TrackInfo(
      artist: data['artist'] ?? 'Michael Jackson',
      title: data['title'] ?? '',
    );
  }

  // --- YENİ: ICY METADATA (Sesten Gelen Metin) TEMİZLEYİCİSİ ---
  // API'si olmayan veya çöken radyolar için doğrudan ses akışından gelen metni temizler
  static TrackInfo parseIcy(String stationId, String streamTitle) {
    String title = streamTitle;

    // Reklam/site linki basan radyoların başlıklarını temizle
    title = title.replaceAll(
      RegExp(r'^[\w\-]+\.(app|io|com|cc|net|org)\s*-\s*', caseSensitive: false),
      '',
    );
    // Kalite ve format takılarını temizle
    title = title
        .replaceAll(RegExp(r'\(\d{2,3}\s*kbps\)', caseSensitive: false), '')
        .replaceAll(RegExp(r'\[\d{2,3}\s*kbps\]', caseSensitive: false), '')
        .replaceAll(
          RegExp(
            r'\(official\s*(audio|video|music video)\)',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(
          RegExp(r'\((audio|video|hq|hd)\)', caseSensitive: false),
          '',
        )
        .trim();

    // "Artist - Şarkı Adı" şeklindeyse ayır (Örn: "Michael Jackson - Billie Jean")
    if (title.contains(' - ')) {
      final parts = title.split(' - ');
      return TrackInfo(
        artist: parts[0].trim(),
        title: parts.sublist(1).join(' - ').trim(),
      );
    }

    // Tire yoksa varsayılan olarak Michael Jackson ata
    return TrackInfo(artist: "Michael Jackson", title: title);
  }
}

// --- EŞLEŞTİRME TEST LOGLAYICISI ---
class MatchLogger {
  static final Set<String> _loggedItems = {};

  // metadata_service dosyasındaki çağrıya uyum sağlaması için "score" parametresini opsiyonel ([int? score]) yaptık.
  static void log(
    String stationId,
    String rawTitle,
    String cleanTitle,
    String matchedName, [
    int? score,
  ]) {
    if (_loggedItems.contains(rawTitle)) return;
    _loggedItems.add(rawTitle);

    // Konsola çok net görünecek şekilde rapor basar
    debugPrint('\n================ EŞLEŞME TESTİ ================');
    debugPrint('Radyo       : $stationId');
    debugPrint('1. Gelen Veri: $rawTitle');
    debugPrint('2. Temizlenen: $cleanTitle');
    debugPrint(
      '3. JSON Sonuç: $matchedName ${score != null ? '(Puan: $score)' : ''}',
    );
    debugPrint('================================================\n');
  }
}
