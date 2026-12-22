import 'dart:async';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import '../models/station_model.dart';
import '../models/track_info.dart';
import '../../service_locator.dart';

/// Yayın koptuğunda sessiz toparlanma ayarları (tek yerde).
class RecoveryConfig {
  /// Hata gelmese bile bu kadar süre arabellekte kalırsa kopmuş sayılır.
  static const stallTimeout = Duration(seconds: 20);

  /// Aynı istasyon bu kadar süre düzelmezse alternatiflere bakılır.
  static const switchAfter = Duration(seconds: 25);

  /// Hiçbir alternatif çalışmıyorsa (ağ sorunu) bir sonraki bakışa kadar bekleme.
  static const allDownWait = Duration(minutes: 5);

  /// Bu süre sonunda hâlâ düzelmediyse denemeyi bırak (pil/veri).
  static const giveUpAfter = Duration(minutes: 30);

  static const backoff = [
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 10),
    Duration(seconds: 20),
    Duration(seconds: 30),
  ];
}

class MyAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  final _player = AudioPlayer();
  final Map<String, Uri> _assetUriCache = {};

  String? _activeStationId;
  StationModel? _activeStation;
  StreamSubscription<Map<String, TrackInfo>>? _metaSub;
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  /// Her yeni istasyon seçiminde artar; eski denemeleri iptal etmek için.
  int _playToken = 0;
  Object? _lastError;

  /// Kullanıcı çalmak istiyor mu? (pause/stop ile false olur)
  bool _wantPlaying = false;

  /// Kullanıcı DURAKLATTI (stop değil): bildirim "hazır, çalmıyor" olarak
  /// kalır ve oradan tekrar çalınabilir. stop() (bildirim kaydırılınca da bu
  /// çağrılır) ya da yeni bir çalma başlatılınca sıfırlanır.
  bool _paused = false;

  /// Süren playStation çağrılarının sayısı. Bu sürede oynatıcı kısa süre
  /// "boşta" (idle) görünse bile servise "yükleniyor" bildirilir; aksi halde
  /// Android bildirimi kaldırıp bağlantı kurulunca geri getirir.
  int _starting = 0;

  /// Şu an setUrl ile bağlanılıyor (bu sırada gelen hatalar ayrıca işlenir).
  bool _connecting = false;
  bool _recovering = false;
  bool _wake = false;
  Timer? _stallTimer;

  MyAudioHandler() {
    _player.playbackEventStream.listen(
      _broadcastState,
      onError: (Object e, StackTrace st) {
        if (_connecting || _recovering) return;
        if (_wantPlaying) {
          _lastError = e;
          unawaited(_recover());
        } else {
          _handlePlaybackError(e);
        }
      },
    );
    _listenToMetadata();

    // Bağlantı geri gelince toparlanma beklemesini atla.
    _connSub = Connectivity().onConnectivityChanged.listen((results) {
      if (results.any((r) => r != ConnectivityResult.none)) _wake = true;
    });

    // --- YENİ EKLENEN ICY DİNLEYİCİSİ (Sıfır Gecikme İçin) ---
    _player.icyMetadataStream.listen(_handleIcyMetadata);
  }

  // Sesten Anlık Metadata Geldiğinde:
  void _handleIcyMetadata(IcyMetadata? metadata) {
    if (metadata != null && metadata.info?.title != null) {
      final streamTitle = metadata.info!.title!;
      // Anlamsız kısaları veya jingle'ları filtrele
      if (_activeStationId != null &&
          streamTitle.trim().length > 3 &&
          !streamTitle.toLowerCase().contains("planet -")) {
        // Servisteki yeni ICY işleyiciye gönder (Puanlama sistemine girecek)
        metadataService.processIcyMetadata(_activeStationId!, streamTitle);
      }
    }
  }

  void _listenToMetadata() {
    _metaSub?.cancel();
    _metaSub = metadataService.globalStream.listen((metaMap) async {
      final stationId = _activeStationId;
      if (stationId == null) return;

      final track = metaMap[stationId];
      if (track == null) return;

      final artUri = await _resolveUri(track.coverUrl);
      final current = mediaItem.value;
      if (current == null) return;

      if (current.title == track.title && current.artist == track.artist) {
        return;
      }

      mediaItem.add(
        MediaItem(
          id: current.id,
          album: current.album ?? "Canlı Radyo",
          title: track.title,
          artist: track.artist,
          artUri: artUri,
        ),
      );
    });
  }

  // ------------------------------------------------------------
  // YENİ İSTASYON SEÇİMİ
  // ------------------------------------------------------------

  /// İstasyonu çalar. Başarısız olursa listedeki sıradaki çalışan istasyona
  /// geçer, kullanıcıya küçük bir toast ile haber verir.
  Future<void> playStation(StationModel station) async {
    _starting++;
    try {
      await _playStationImpl(station);
    } finally {
      _starting--;
    }
  }

  Future<void> _playStationImpl(StationModel station) async {
    final token = ++_playToken;
    _wantPlaying = true;
    _paused = false;
    _recovering = false;
    final tried = <String>{};
    StationModel? current = station;

    while (current != null) {
      tried.add(current.id);
      final ok = await _tryPlay(current);
      if (token != _playToken) return; // Bu arada başka istasyon seçildi.

      if (ok) {
        if (current.id != station.id) {
          showAppMessage(
            '${station.name} is unavailable. Switched to ${current.name}.',
          );
        }
        return;
      }

      final hasInternet = await stationHealthService.reportPlayFailure(
        current.id,
      );
      if (token != _playToken) return;

      if (!hasInternet) {
        // İnternet yok: diğer istasyonları denemek anlamsız.
        _wantPlaying = false;
        _handlePlaybackError(_lastError ?? const SocketException('offline'));
        showAppMessage('Check your internet connection.');
        return;
      }

      current = stationHealthService.nextCandidate(current.id, tried);
    }

    // Denenecek istasyon kalmadı.
    _wantPlaying = false;
    _handlePlaybackError(_lastError ?? Exception('No station available'));
    showAppMessage(
      tried.length == 1
          ? '${station.name} is currently unavailable.'
          : 'Streams are currently unavailable. Please try again later.',
    );
  }

  /// Tek bir istasyonu dener. Başarılıysa true döner, hata fırlatmaz.
  Future<bool> _tryPlay(StationModel station) async {
    playbackState.add(
      playbackState.value.copyWith(
        processingState: AudioProcessingState.loading,
        errorCode: null,
        errorMessage: null,
      ),
    );
    _activeStationId = station.id;
    _activeStation = station;
    metadataService.setActiveStation(station.id);

    final imageUri = await _resolveUri(station.imageUrl);

    final item = MediaItem(
      id: station.streamUrl,
      album: "Canlı Radyo",
      title: station.name,
      artist: station.desc ?? "MJJ Radio",
      artUri: imageUri,
    );

    mediaItem.add(item);

    _connecting = true;
    try {
      await _player
          .setUrl(station.streamUrl)
          .timeout(const Duration(seconds: 15));
      stationHealthService.markOk(station.id);
      _player.play();
      return true;
    } catch (e) {
      debugPrint("Radyo çalma hatası (${station.id}): $e");
      _lastError = e;
      await _player.stop();
      return false;
    } finally {
      _connecting = false;
    }
  }

  // ------------------------------------------------------------
  // SESSİZ TOPARLANMA (çalarken yayın koparsa)
  // ------------------------------------------------------------

  Future<void> _recover() async {
    if (_recovering) return;
    final station = _activeStation;
    if (station == null || !_wantPlaying) return;

    _recovering = true;
    _stallTimer?.cancel();
    _stallTimer = null;

    final token = _playToken;
    final started = DateTime.now();
    var attempt = 0;
    var altCheckAt = RecoveryConfig.switchAfter;
    StationModel? switchTo;

    // Kullanıcı hata değil "yükleniyor" görür.
    playbackState.add(
      playbackState.value.copyWith(
        processingState: AudioProcessingState.buffering,
        playing: true,
      ),
    );

    try {
      while (_wantPlaying && token == _playToken) {
        final elapsed = DateTime.now().difference(started);

        if (elapsed >= RecoveryConfig.giveUpAfter) {
          _wantPlaying = false;
          _handlePlaybackError(_lastError ?? Exception('Stream lost'));
          return;
        }

        // Aynı istasyon düzelmiyor: diğerleri çalışıyorsa geç, değilse bekle.
        if (elapsed >= altCheckAt) {
          final alt = await stationHealthService.findAlternative(station.id);
          if (token != _playToken || !_wantPlaying) return;
          if (alt != null) {
            switchTo = alt;
            break;
          }
          altCheckAt = elapsed + RecoveryConfig.allDownWait;
        }

        if (await _attemptReconnect(station, token)) return;
        if (token != _playToken || !_wantPlaying) return;

        final i = attempt < RecoveryConfig.backoff.length
            ? attempt
            : RecoveryConfig.backoff.length - 1;
        attempt++;
        await _wait(RecoveryConfig.backoff[i], token);
      }
    } finally {
      _recovering = false;
    }

    if (switchTo != null && _wantPlaying && token == _playToken) {
      showAppMessage(
        '${station.name} is unavailable. Switched to ${switchTo.name}.',
      );
      await playStation(switchTo);
    }
  }

  Future<bool> _attemptReconnect(StationModel station, int token) async {
    _connecting = true;
    try {
      await _player
          .setUrl(station.streamUrl)
          .timeout(const Duration(seconds: 15));
      if (token != _playToken || !_wantPlaying) return false;
      stationHealthService.markOk(station.id);
      _player.play();
      return true;
    } catch (e) {
      _lastError = e;
      return false;
    } finally {
      _connecting = false;
    }
  }

  /// Süre dolana ya da bağlantı geri gelene (veya iptal edilene) kadar bekler.
  Future<void> _wait(Duration d, int token) async {
    _wake = false;
    final end = DateTime.now().add(d);
    while (DateTime.now().isBefore(end)) {
      if (_wake || token != _playToken || !_wantPlaying) return;
      await Future.delayed(const Duration(milliseconds: 500));
    }
  }

  /// Hata gelmese de uzun süre arabellekte kalırsa (zayıf sinyal) toparlan.
  void _updateStallWatch() {
    final ps = _player.processingState;
    final stalled =
        _wantPlaying &&
        !_connecting &&
        (ps == ProcessingState.buffering || ps == ProcessingState.loading);
    if (stalled) {
      _stallTimer ??= Timer(RecoveryConfig.stallTimeout, () {
        _stallTimer = null;
        unawaited(_recover());
      });
    } else {
      _stallTimer?.cancel();
      _stallTimer = null;
    }
  }

  // ------------------------------------------------------------

  Future<void> updateNowPlaying({
    required String title,
    required String artist,
    String? coverUrl,
  }) async {
    final artUri = await _resolveUri(coverUrl);
    final current = mediaItem.value;
    if (current == null) return;
    if (current.title == title && current.artist == artist) return;

    mediaItem.add(
      MediaItem(
        id: current.id,
        album: current.album ?? "Canlı Radyo",
        title: title,
        artist: artist,
        artUri: artUri,
      ),
    );
  }

  Future<Uri?> _resolveUri(String? path) async {
    if (path == null || path.isEmpty) return null;

    if (path.startsWith('http')) {
      return Uri.parse(path);
    }

    if (_assetUriCache.containsKey(path)) {
      return _assetUriCache[path];
    }

    try {
      final ByteData data = await rootBundle.load(path);
      final Uint8List bytes = data.buffer.asUint8List();
      final dir = await getTemporaryDirectory();
      final safeName = path.replaceAll('/', '_').replaceAll(' ', '_');
      final file = File('${dir.path}/$safeName');
      await file.writeAsBytes(bytes);
      final uri = Uri.file(file.path);
      _assetUriCache[path] = uri;
      return uri;
    } catch (e) {
      debugPrint("Asset URI çözümleme hatası ($path): $e");
      return null;
    }
  }

  @override
  Future<void> play() {
    _wantPlaying = true;
    _paused = false;
    if (_recovering) return Future.value(); // Toparlanma zaten sürüyor.

    // Duraklatılmış (bağlantısı kesilmiş) ya da hata/pes sonrası boşta kalmış
    // oynatıcıda _player.play() tek başına yetmez; canlı yayın için istasyonu
    // baştan, taze bağlantıyla başlat. (Bildirim, kulaklık tuşu ve ekran
    // düğmesi hepsi bu yoldan geçer.)
    final station = _activeStation;
    if (station != null &&
        (_player.processingState == ProcessingState.idle ||
            playbackState.value.processingState ==
                AudioProcessingState.error)) {
      return playStation(station);
    }
    return _player.play();
  }

  /// Duraklat: yayın bağlantısı kesilir (veri harcamaz) ama bildirim
  /// "çalmıyor" durumunda kalır; oradan tekrar çalınabilir.
  @override
  Future<void> pause() {
    _paused = true;
    return _userStop();
  }

  /// Durdur: bildirim kalkar (bildirim kaydırılıp kapatılınca da bu çağrılır).
  @override
  Future<void> stop() {
    _paused = false;
    return _userStop();
  }

  Future<void> _userStop() async {
    _wantPlaying = false;
    _playToken++; // Süren toparlanma/deneme döngülerini iptal et.
    _recovering = false;
    _stallTimer?.cancel();
    _stallTimer = null;
    metadataService.stopActivePolling();
    await _player.stop();
    // Oynatıcıdan olay gelmese bile yeni durum (duraklatıldı/durduruldu) hemen
    // yayınlansın.
    _broadcastState(_player.playbackEvent);
  }

  @override
  Future<void> onTaskRemoved() async {
    _wantPlaying = false;
    _stallTimer?.cancel();
    _metaSub?.cancel();
    _connSub?.cancel();
    await _player.dispose();
    await super.onTaskRemoved();
  }

  void _handlePlaybackError(Object e) {
    final message = _describeError(e);
    debugPrint("Radyo çalma hatası: $e");
    _player.stop();
    playbackState.add(
      playbackState.value.copyWith(
        processingState: AudioProcessingState.error,
        playing: false,
        errorCode: 0,
        errorMessage: message,
      ),
    );
  }

  String _describeError(Object e) {
    if (e is TimeoutException) {
      return "The stream server did not respond in time.";
    }
    if (e is PlayerException || e is PlayerInterruptedException) {
      final text = e.toString().toLowerCase();
      if (text.contains('403') || text.contains('451')) {
        return "This stream may be blocked in your region.";
      }
      if (text.contains('404') || text.contains('410')) {
        return "Stream address not found. The station may have moved.";
      }
      if (text.contains('ssl') || text.contains('cert')) {
        return "Could not establish a secure connection.";
      }
    }
    if (e is SocketException) {
      return "Check your internet connection.";
    }
    return "This stream is not playing right now.";
  }

  void _broadcastState(PlaybackEvent event) {
    // Toparlanma sırasında "buffering" durumunu oynatıcı olayları ezmesin.
    if (_recovering) return;
    _updateStallWatch();

    if (playbackState.value.processingState == AudioProcessingState.error &&
        _player.processingState == ProcessingState.idle) {
      return;
    }
    final playing = _player.playing;
    // Duraklatılmışsa oynatıcı boşta (idle) olsa da servise "hazır, çalmıyor"
    // bildirilir; böylece bildirim kalkmaz.
    final pausedIdle =
        _paused &&
        !_wantPlaying &&
        _activeStation != null &&
        _player.processingState == ProcessingState.idle;
    // Yeni istasyona bağlanırken oynatıcı kısa süre idle olabilir; "yükleniyor"
    // göster ki bildirim kaybolmasın.
    final starting =
        _starting > 0 &&
        _wantPlaying &&
        _activeStation != null &&
        _player.processingState == ProcessingState.idle;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          if (playing) MediaControl.pause else MediaControl.play,
        ], // Durdur yerine Pause (Player UI'ında Stop yerine Pause kullanıyorsun)
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0],
        processingState: pausedIdle
            ? AudioProcessingState.ready
            : starting
            ? AudioProcessingState.loading
            : const {
                ProcessingState.idle: AudioProcessingState.idle,
                ProcessingState.loading: AudioProcessingState.loading,
                ProcessingState.buffering: AudioProcessingState.buffering,
                ProcessingState.ready: AudioProcessingState.ready,
                ProcessingState.completed: AudioProcessingState.completed,
              }[_player.processingState]!,
        playing: playing,
      ),
    );
  }
}
