import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../data/models/station_model.dart';
import '../../data/models/track_info.dart';
import 'metadata_parser.dart';

// --- GEÇMİŞ (HISTORY) İÇİN MODEL SINIFI ---
class HistoryEntry {
  final String stationName;
  final String trackTitle;
  final String trackArtist;
  final String? coverUrl;
  final DateTime playedAt;
  final String? youtubeId;

  HistoryEntry({
    required this.stationName,
    required this.trackTitle,
    required this.trackArtist,
    this.coverUrl,
    required this.playedAt,
    this.youtubeId,
  });
}

List<StationModel> _stations = []; // İstasyon listesini hafızada tutalım
final Map<String, DateTime> _lastIcyUpdate =
    {}; // ICY'dan gelen en son güncelleme zamanı
final Map<String, DateTime> _lastApiOk =
    {}; // API'den son başarılı veri zamanı (ICY mi API mı esas, buna bakılır)

// --- TEST LOGGER ---
// Şarkı eşleştirmesini hata ayıklarken true yap. Kapalıyken konsolu doldurmaz.
class MatchLogger {
  static const bool enabled = false;

  static final Set<String> _loggedItems = {};

  static void log(
    String stationId,
    String rawTitle,
    String cleanTitle,
    String matchedName,
    int score,
  ) {
    if (!enabled) return;
    if (_loggedItems.contains(rawTitle)) return;
    _loggedItems.add(rawTitle);

    debugPrint('\n================ EŞLEŞME TESTİ ================');
    debugPrint('Radyo       : $stationId');
    debugPrint('1. Gelen Veri: $rawTitle');
    debugPrint('2. Temizlenen: $cleanTitle');
    debugPrint('3. JSON Sonuç: $matchedName (Puan: $score)');
    debugPrint('================================================\n');
  }
}

class MetadataService {
  Timer? _globalTimer;
  final StreamController<Map<String, TrackInfo>> _controller =
      StreamController<Map<String, TrackInfo>>.broadcast();
  final Map<String, TrackInfo> _currentData = {};

  Stream<Map<String, TrackInfo>> get globalStream => _controller.stream;

  // --- AKTİF İSTASYON ---
  String? _activeStationId;

  Timer? _activeTimer;

  void setActiveStation(String stationId) {
    _activeStationId = stationId;
    _activeTimer?.cancel();
    _activeTimer = null;

    // Radyo değişince tam 15 sn'lik turu beklemeden taze veriyi hemen al ve
    // çalarken bu radyoyu 5 sn'de bir yokla. Yalnızca küçük JSON API'li
    // radyolar için: ICY'li ve "subscribe" (Zeno) radyolarında canlı akıştaki
    // ICY zaten anında geliyor, boş yere veri çekilmez.
    final s = _stations.where((x) => x.id == stationId).firstOrNull;
    if (s == null || !_hasFastApi(s)) return;
    _fetchSingleStation(s);
    _activeTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _fetchSingleStation(s),
    );
  }

  /// Çalma durdu/duraklatıldı: hızlı yoklamayı bırak (pil ve veri).
  /// Genel 15 sn'lik tur (ekranda seçili radyonun parçası için) sürer.
  void stopActivePolling() {
    _activeTimer?.cancel();
    _activeTimer = null;
  }

  /// Küçük JSON API'si olan, "subscribe" olmayan radyo mu?
  bool _hasFastApi(StationModel s) {
    final url = s.metaDataUrl;
    return url != null &&
        url.isNotEmpty &&
        !url.contains('subscribe') &&
        MetadataParser.isKnown(s.parserKey);
  }

  /// API bir süredir sağlıklıysa API esastır: akıştaki (ICY) metin gecikmeli
  /// ya da radyo adı/jingle olabiliyor ve doğru parçayı geçici ezip logoya
  /// döndürüyordu. "subscribe" (Zeno) radyolarında API gecikmeli, orada ICY
  /// esas. API 60 sn'dir yanıt vermiyorsa ICY devreye girer.
  bool _apiIsAuthoritative(StationModel s) {
    if (!_hasFastApi(s)) return false;
    final ok = _lastApiOk[s.id];
    return ok != null && DateTime.now().difference(ok).inSeconds < 60;
  }

  /// Akışın başlık yerine kendi/radyo adını basması parça değildir.
  bool _isStationName(StationModel s, String title) {
    final t = _sanitize(title);
    return t.isEmpty || t == _sanitize(s.name);
  }

  String? get activeStationId => _activeStationId;

  // --- VERİTABANLARI ---
  List<dynamic> _localSongsDb = [];
  List<dynamic> _localAlbumsDb = [];
  // YENİ EKLENEN KISIM: Kütüphane ekranının bu verilere ulaşabilmesi için:
  List<dynamic> get allSongs => _localSongsDb;
  List<dynamic> get allAlbums => _localAlbumsDb;
  // --- GEÇMİŞ (HISTORY) DEĞİŞKENLERİ ---
  final List<HistoryEntry> _history = [];
  List<HistoryEntry> get history => _history;
  final Map<String, String> _lastPlayedTracks = {};

  // --- EKSİK OLAN CLEAR FONKSİYONU ---
  void clearHistory() {
    _history.clear();
    _lastPlayedTracks.clear();
  }

  // --- VERİTABANI YÜKLEME METOTLARI ---
  void setLocalDatabase(List<dynamic> songs) {
    _localSongsDb = songs;
  }

  void setAlbumDatabase(List<dynamic> albums) {
    _localAlbumsDb = albums;
  }

  void startGlobalTracking(List<StationModel> stations) {
    _stations = stations; // YENİ EKLENDİ

    if (_globalTimer != null && _globalTimer!.isActive) return;

    // stations.json'da yazım hatası (örn. "metaParser": "rmf") olursa fark edilsin.
    for (final s in stations) {
      final hasApi = s.metaDataUrl != null && s.metaDataUrl!.isNotEmpty;
      if (hasApi && !MetadataParser.isKnown(s.parserKey)) {
        debugPrint(
          'Metadata: ${s.id} için çözücü yok (${s.parserKey}), ICY kullanılacak',
        );
      }
    }

    _fetchAll(stations);

    _globalTimer = Timer.periodic(const Duration(seconds: 15), (timer) {
      _fetchAll(stations);
    });
  }

  void stopTracking() {
    _globalTimer?.cancel();
    _globalTimer = null;
  }

  Future<void> _fetchAll(List<StationModel> stations) async {
    for (var station in stations) {
      _fetchSingleStation(station);
    }
  }

  // --- YENİ: ICY (Sesten Gelen) METADATA İŞLEYİCİSİ ---
  void processIcyMetadata(String stationId, String streamTitle) {
    try {
      // İstasyonu bul
      final station = _stations.firstWhere((s) => s.id == stationId);

      // Jingle'ları ve boş kayıtları ele
      if (streamTitle.toLowerCase().contains("planet") ||
          streamTitle.length < 3 ||
          MetadataParser.isJunkIcy(streamTitle)) {
        return;
      }

      // API sağlıklıysa API esas; akışın radyo adı basması da parça değildir.
      if (_apiIsAuthoritative(station)) return;
      if (_isStationName(station, streamTitle)) return;

      // Son güncellenme zamanını kaydet (API'yi engellemek için)
      _lastIcyUpdate[stationId] = DateTime.now();

      // Metni ayrıştır (Parser)
      TrackInfo icyTrack = MetadataParser.parseIcy(stationId, streamTitle);

      // Zeki eşleştirme sistemimize sok (O puanlama burada da çalışacak!)
      TrackInfo finalTrack = _matchWithDatabase(icyTrack, station);

      // Ekrana ve Geçmişe bas!
      _handleNewTrack(station, finalTrack);
    } catch (e) {
      debugPrint("ICY İşleme Hatası: $e");
    }
  }

  Future<void> _fetchSingleStation(StationModel station) async {
    // 1. ZENO FM (Subscribe Akışı)
    if (station.metaDataUrl != null &&
        station.metaDataUrl!.contains('subscribe')) {
      try {
        final client = http.Client();
        final request = http.Request('GET', Uri.parse(station.metaDataUrl!));
        final response = await client
            .send(request)
            .timeout(const Duration(seconds: 5));
        final stream = response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter());

        await for (final line in stream) {
          if (line.startsWith('data:')) {
            final jsonStr = line.substring(5);
            TrackInfo? apiTrack = MetadataParser.parse(
              station.parserKey,
              jsonStr,
            );
            client.close();
            if (apiTrack != null) {
              _processParsedTrack(station, apiTrack);
            } else {
              // Bu istasyon için çözücü yok ya da veri okunamadı: sesten dene.
              await _fetchViaIcy(station);
            }
            return; // Burada işimiz bitti
          }
        }
        // YENİ EKLENEN KORUMA:
        // Eğer bu istasyon için sesten (ICY) son 20 saniye içinde bir şarkı yakaladıysak,
        // API'den gelecek gecikmeli veriyi Yoksay (Skip et).
        if (_lastIcyUpdate.containsKey(station.id)) {
          final timeSinceIcy = DateTime.now().difference(
            _lastIcyUpdate[station.id]!,
          );
          if (timeSinceIcy.inSeconds < 20) return;
        }
      } catch (_) {}
    }

    // 2. NORMAL API (JSON)
    if (station.metaDataUrl != null && station.metaDataUrl!.isNotEmpty) {
      try {
        final response = await http
            .get(Uri.parse(station.metaDataUrl!))
            .timeout(const Duration(seconds: 5));
        if (response.statusCode == 200) {
          TrackInfo? apiTrack = MetadataParser.parse(
            station.parserKey,
            response.body,
          );
          if (apiTrack != null) {
            _lastApiOk[station.id] = DateTime.now();
            _processParsedTrack(station, apiTrack);
            return; // Başarılıysa çık
          }
        }
      } catch (_) {}
    }

    // 3. API ÇÖKTÜYSE VEYA YOKSA -> PYTHON MANTIĞI (VUR VE KAÇ ICY)
    await _fetchViaIcy(station);
  }

  // Sesi indirmeye başla, metadatayı görür görmez bağlantıyı kes!
  Future<void> _fetchViaIcy(StationModel station) async {
    try {
      final streamTitle = await _scrapeIcyMetadata(station.streamUrl);
      if (streamTitle != null &&
          streamTitle.isNotEmpty &&
          !MetadataParser.isJunkIcy(streamTitle) &&
          !_isStationName(station, streamTitle)) {
        TrackInfo icyTrack = MetadataParser.parseIcy(station.id, streamTitle);
        _processParsedTrack(station, icyTrack);
      }
    } catch (_) {}
  }

  // --- YARDIMCI FONKSİYON ---
  // Kodu tekrar etmemek için ayırdık
  void _processParsedTrack(StationModel station, TrackInfo track) {
    TrackInfo finalTrack = _matchWithDatabase(track, station);
    _handleNewTrack(station, finalTrack);
  }

  // --- İŞTE SENİN PYTHON KODUNUN DART VERSİYONU (VUR VE KAÇ) ---
  Future<String?> _scrapeIcyMetadata(String streamUrl) async {
    final client = http.Client();
    try {
      final request = http.Request('GET', Uri.parse(streamUrl));
      request.headers['Icy-MetaData'] = '1'; // Bana metadata ver!

      final response = await client
          .send(request)
          .timeout(const Duration(seconds: 4));

      // En fazla 40 KB okuyacağız, internet sömürmeyeceğiz.
      int bytesRead = 0;
      final maxBytes = 40960;
      final buffer = <int>[];

      await for (final chunk in response.stream) {
        buffer.addAll(chunk);
        bytesRead += chunk.length;
        if (bytesRead >= maxBytes) break; // 40KB ulaştıysa akışı kes!
      }

      client.close(); // Bağlantıyı kapat, sesi indirmeyi bırak.

      final rawString = utf8.decode(buffer, allowMalformed: true);

      // StreamTitle='Şarkı Adı'; kısmını regex ile bul (Python'daki split mantığı)
      final match = RegExp(r"StreamTitle='([^']*)';").firstMatch(rawString);
      if (match != null) {
        return match.group(1); // Şarkı adını döndür
      }
    } catch (e) {
      client.close();
    }
    return null;
  }

  // --- ŞARKI DEĞİŞTİĞİNDE HISTORY'E EKLEME ---
  void _handleNewTrack(StationModel station, TrackInfo track) {
    final trackIdentifier = "${track.artist} - ${track.title}";

    if (_lastPlayedTracks[station.id] != trackIdentifier) {
      _lastPlayedTracks[station.id] = trackIdentifier;

      String? yId;
      if (track.isLocalMatch) {
        final details = getSongDetails(track.title);
        if (details != null &&
            details['video'] != null &&
            details['video'].toString().isNotEmpty) {
          yId = details['video'].toString();
        }
      }

      // Radyonun kendi anons/jingle'ları geçmiş listesine yazılmaz.
      final isJingle =
          !track.isLocalMatch &&
          MetadataParser.isJingle(station.parserKey, track.artist, track.title);

      if (!isJingle) {
        _history.insert(
          0,
          HistoryEntry(
            stationName: station.name,
            trackTitle: track.title,
            trackArtist: track.artist,
            coverUrl: track.coverUrl,
            playedAt: DateTime.now(),
            youtubeId: yId,
          ),
        );
      }

      if (_history.length > 100) {
        _history.removeLast();
      }
    }

    _currentData[station.id] = track;
    _controller.add(_currentData);
  }

  // --- YENİ VE AKILLI PUANLAMALI EŞLEŞTİRME SİSTEMİ ---
  TrackInfo _matchWithDatabase(TrackInfo apiTrack, StationModel station) {
    // Radyonun kendi anons/jingle/reklamı şarkı değildir: kütüphane ile
    // eşleştirmeye çalışma (yanlış şarkıya yapışıyordu).
    if (MetadataParser.isJingle(
      station.parserKey,
      apiTrack.artist,
      apiTrack.title,
    )) {
      return apiTrack.copyWith(coverUrl: apiTrack.coverUrl ?? station.imageUrl);
    }

    final String rawTitle = apiTrack.title;
    final String cleanApiTitle = _sanitize(rawTitle);

    Map<String, dynamic>? bestMatch;
    int highestScore = 0;

    for (var localSong in _localSongsDb) {
      final String rawLocalName = localSong['name'] ?? '';
      final String cleanLocalName = _sanitize(rawLocalName);

      int currentScore = 0;

      if (rawLocalName.toLowerCase() == rawTitle.toLowerCase()) {
        currentScore = 100;
      } else if (cleanLocalName == cleanApiTitle) {
        currentScore = 90;
      } else if (cleanLocalName.startsWith('$cleanApiTitle ') ||
          cleanApiTitle.startsWith('$cleanLocalName ')) {
        currentScore = 70;
      } else if (cleanApiTitle.length > 3 && cleanLocalName.length > 3) {
        if (cleanLocalName.contains(cleanApiTitle)) {
          currentScore = 60;
        } else if (cleanApiTitle.contains(cleanLocalName)) {
          currentScore = 50;
        }
      }

      if (currentScore > highestScore) {
        highestScore = currentScore;
        bestMatch = localSong;
      } else if (currentScore == highestScore && currentScore > 0) {
        final String previousMatchName = bestMatch?['name'] ?? '';
        if (rawLocalName.length < previousMatchName.length) {
          bestMatch = localSong;
        }
      }
    }

    if (highestScore < 50) bestMatch = null;

    MatchLogger.log(
      station.name,
      rawTitle,
      cleanApiTitle,
      bestMatch != null ? bestMatch['name'] : "❌ EŞLEŞMEDİ",
      highestScore,
    );

    if (bestMatch != null) {
      String? localImage = bestMatch['song_cover'];
      String finalCoverPath;

      if (localImage != null && localImage.isNotEmpty) {
        if (localImage.startsWith('/')) localImage = localImage.substring(1);
        finalCoverPath = "assets/$localImage";
      } else {
        finalCoverPath = apiTrack.coverUrl ?? station.imageUrl ?? '';
      }

      return TrackInfo(
        artist: bestMatch['artist'] ?? "Michael Jackson",
        title: bestMatch['name'],
        coverUrl: finalCoverPath,
        isLocalMatch: true,
      );
    }

    return apiTrack.copyWith(coverUrl: apiTrack.coverUrl ?? station.imageUrl);
  }

  // --- ALBÜM POPUP'I İÇİN ALBÜM DETAYLARINI BULMA EKLENDİ ---
  // --- YENİ VE AKILLI ALBÜM BULUCU (ID'leri İsimlere Çevirir) ---
  Map<String, dynamic>? getFullAlbumData(String trackTitle) {
    // 1. Şarkıyı bul
    final songDetails = getSongDetails(trackTitle);
    if (songDetails == null) return null;

    final geniusId = songDetails['genius_id'];

    Map<String, dynamic>? mainAlbum;
    List<Map<String, dynamic>> otherAlbums = [];

    // 2. Şarkının ID'sine göre bulunduğu tüm albümleri bul
    for (var album in _localAlbumsDb) {
      final tracks = album['tracks'] as List<dynamic>? ?? [];

      // Eğer albüm bu şarkı ID'sini içeriyorsa
      if (geniusId != null && tracks.contains(geniusId)) {
        if (album['album'] == songDetails['album']) {
          mainAlbum = Map<String, dynamic>.from(album);
        } else {
          otherAlbums.add(Map<String, dynamic>.from(album));
        }
      }
      // Fallback: ID yoksa (Eski format) albüm ismine göre eşleştir
      else if (album['album'] == songDetails['album']) {
        mainAlbum = Map<String, dynamic>.from(album);
      }
    }

    // Ana albüm veritabanında yoksa sahte bir tane oluştur
    mainAlbum ??= {'album': songDetails['album'] ?? 'Unknown Album'};

    // 3. Veriyi UI'ın beklediği hale formatla (ID->İsim Çevirisi ve Resim Yolu)
    Map<String, dynamic> formatAlbum(Map<String, dynamic> rawAlbum) {
      final formatted = Map<String, dynamic>.from(rawAlbum);

      // Resim yolunu düzelt (/images/... -> assets/images/...)
      String? cover = formatted['album_cover'];
      if (cover != null && cover.isNotEmpty) {
        if (cover.startsWith('/')) cover = cover.substring(1);
        formatted['album_cover'] = 'assets/$cover';
      }

      // Track ID'lerini Şarkı İsimlerine Çevir
      final tracks = formatted['tracks'] as List<dynamic>? ?? [];
      List<String> trackNames = [];

      for (var id in tracks) {
        if (id is int) {
          final trackSong = _localSongsDb.firstWhere(
            (s) => s['genius_id'] == id,
            orElse: () => null,
          );
          if (trackSong != null) {
            trackNames.add(trackSong['name'] ?? 'Unknown Track');
          } else {
            trackNames.add('Unknown Track'); // Veritabanında yoksa
          }
        } else {
          trackNames.add(id.toString()); // Zaten metinse direkt ekle
        }
      }
      // Dönüştürülmüş isimleri yeni bir alana kaydet
      formatted['tracks_named'] = trackNames;
      return formatted;
    }

    return {
      'song': songDetails,
      'main_album': formatAlbum(mainAlbum),
      'other_albums': otherAlbums.map((a) => formatAlbum(a)).toList(),
    };
  }

  // Player sayfası detay popup'ı için arama
  Map<String, dynamic>? getSongDetails(String title) {
    final cleanTitle = _sanitize(title);

    for (var localSong in _localSongsDb) {
      final rawLocalName = localSong['name'] ?? '';
      if (rawLocalName.toLowerCase() == title.toLowerCase()) return localSong;
      if (_sanitize(rawLocalName) == cleanTitle) return localSong;
    }
    return null;
  }

  String _sanitize(String input) {
    if (input.isEmpty) return "";
    String text = input.toLowerCase();
    text = text.replaceAll(RegExp(r'\(.*?\)|\[.*?\]'), '');
    text = text.replaceAll(RegExp(r'[^a-z0-9 ]'), '');
    text = text.replaceAll(RegExp(r'\s+'), ' ');
    return text.trim();
  }

  // --- AKILLI ERA BULUCU ---
  // Şarkının içine bakmadan, doğrudan ait olduğu albümden Era değerini getirir.
  String getSongEra(String? albumName) {
    if (albumName == null || albumName.isEmpty) return "-";

    final albumMap = _localAlbumsDb.firstWhere(
      (a) => a['album'] == albumName,
      orElse: () => null,
    );

    return albumMap != null ? (albumMap['era'] ?? "-") : "-";
  }
}

// --- EKSİK OLAN COPYWITH EKLENTİSİ BURAYA GERİ DÖNDÜ ---
extension TrackInfoCopy on TrackInfo {
  TrackInfo copyWith({
    String? title,
    String? artist,
    String? coverUrl,
    bool? isLocalMatch,
  }) {
    return TrackInfo(
      title: title ?? this.title,
      artist: artist ?? this.artist,
      coverUrl: coverUrl ?? this.coverUrl,
      isLocalMatch: isLocalMatch ?? this.isLocalMatch,
    );
  }
}
