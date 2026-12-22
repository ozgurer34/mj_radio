import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../../data/models/track_info.dart';

class MetadataParser {
  /// Tanımlı çözücü adları. stations.json'daki `"metaParser"` alanına
  /// (alan boşsa `id`'ye) bunlardan biri yazılabilir.
  static const Set<String> knownParsers = {
    'rmf_mj',
    'exclusive_mj',
    '24_7_mj',
    'ilove_mj',
    '80s80s',
    '101ru',
    'music_star',
    'mjtunes',
  };

  static bool isKnown(String parserKey) => knownParsers.contains(parserKey);

  // Çözücü adına göre (StationModel.parserKey) hangi ayrıştırıcının
  // kullanılacağını seçer. Bilinmeyen ad için null döner.
  static TrackInfo? parse(String parserKey, String jsonString) {
    try {
      final dynamic data = json.decode(jsonString);

      switch (parserKey) {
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
        case 'mjtunes':
          return _parseMjtunes(data);
        default:
          return null;
      }
    } catch (e) {
      debugPrint("Metadata Parse Hatası ($parserKey): $e");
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
  // Servis bazen parça bilgisi yerine {"status":1,"result":"Ok",...} döner
  // ("result" bir Map değil metin olur). Bu durumda parça bilgisi yoktur:
  // hata fırlatmadan null döneriz, eski parça ekranda kalır.
  static TrackInfo? _parse101ru(dynamic data) {
    final result = data is Map ? data['result'] : null;
    if (result is! Map) return null;
    final short = result['short'];
    if (short is! Map) return null;
    final cover = short['cover'];

    return TrackInfo(
      artist: short['titleExecutor'] ?? 'Michael Jackson',
      title: short['titleTrack'] ?? '',
      coverUrl: cover is Map ? (cover['cover400'] ?? cover['coverHTTP']) : null,
    );
  }

  // 7. Michael Jackson Music Star
  static TrackInfo _parseMusicStar(dynamic data) {
    return TrackInfo(
      artist: data['artist'] ?? 'Michael Jackson',
      title: data['title'] ?? '',
    );
  }

  // 8. MjTunes
  // API örneği: {"title":"Michael Jackson - Mind Is The Magic","age":89}
  // age alanı kullanılmaz.
  static TrackInfo _parseMjtunes(dynamic data) {
    final fullTitle = data['title']?.toString() ?? '';
    final parts = fullTitle.split(' - ');

    return TrackInfo(
      artist: parts.length > 1
          ? parts.first.trim()
          : 'Michael Jackson',
      title: parts.length > 1
          ? parts.sublist(1).join(' - ').trim()
          : fullTitle.trim(),
    );
  }

  // --- ICY METADATA (Sesten Gelen Metin) TEMİZLEYİCİSİ ---

  /// Bazı radyolar (örn. 101.ru) ses akışının başlık alanına parça adı yerine
  /// bir API yanıtı (JSON) basar. Böyle bir metin parça adı sayılmamalıdır.
  static bool isJunkIcy(String streamTitle) {
    final t = streamTitle.trimLeft();
    return t.startsWith('{') || t.startsWith('[');
  }

  /// Radyonun kendi anons/jingle/reklamları şarkı değildir ve kütüphane ile
  /// eşleştirilmemelidir (yanlış şarkıya yapışıyordu). Şimdilik yalnızca
  /// MjTunes: şarkı adlarında/sanatçıda "mjtunes" ya da "advertisement" geçmez.
  static bool isJingle(String parserKey, String artist, String title) {
    if (parserKey != 'mjtunes') return false;
    final t = '$artist $title'.toLowerCase();
    return t.contains('mjtunes') || t.contains('advertisement');
  }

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

    // "Artist - Şarkı Adı" şeklindeyse ayır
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
