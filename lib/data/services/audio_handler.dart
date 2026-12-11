import 'dart:async';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import '../models/station_model.dart';
import '../models/track_info.dart';
import '../../service_locator.dart';

class MyAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  final _player = AudioPlayer();
  final Map<String, Uri> _assetUriCache = {};

  String? _activeStationId;
  StreamSubscription<Map<String, TrackInfo>>? _metaSub;

  /// Her yeni istasyon seçiminde artar; eski denemeleri iptal etmek için.
  int _playToken = 0;
  Object? _lastError;

  MyAudioHandler() {
    _player.playbackEventStream.listen(
      _broadcastState,
      onError: (Object e, StackTrace st) => _handlePlaybackError(e),
    );
    _listenToMetadata();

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

  /// İstasyonu çalar. Başarısız olursa listedeki sıradaki çalışan istasyona
  /// geçer, kullanıcıya küçük bir toast ile haber verir.
  Future<void> playStation(StationModel station) async {
    final token = ++_playToken;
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
        _handlePlaybackError(_lastError ?? const SocketException('offline'));
        showAppMessage('Check your internet connection.');
        return;
      }

      current = stationHealthService.nextCandidate(current.id, tried);
    }

    // Denenecek istasyon kalmadı.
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
    metadataService.setActiveStation(station.id);

    final imageUri = await _resolveUri(station.imageUrl);

    final item = MediaItem(
      id: station.streamUrl,
      album: "Canlı Radyo",
      title: station.name,
      artist: station.desc ?? "T-Swift Radio",
      artUri: imageUri,
    );

    mediaItem.add(item);

    try {
      await _player
          .setUrl(station.streamUrl)
          .timeout(const Duration(seconds: 15));
      stationHealthService.markOk(station.id);
      _player.play();
      return true;
    } catch (e) {
      print("Radyo çalma hatası (${station.id}): $e");
      _lastError = e;
      await _player.stop();
      return false;
    }
  }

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
      print("Asset URI çözümleme hatası ($path): $e");
      return null;
    }
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.stop();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> onTaskRemoved() async {
    _metaSub?.cancel();
    await _player.dispose();
    await super.onTaskRemoved();
  }

  void _handlePlaybackError(Object e) {
    final message = _describeError(e);
    print("Radyo çalma hatası: $e");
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
    if (playbackState.value.processingState == AudioProcessingState.error &&
        _player.processingState == ProcessingState.idle) {
      return;
    }
    final playing = _player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          if (playing) MediaControl.pause else MediaControl.play,
        ], // Durdur yerine Pause (Player UI'ında Stop yerine Pause kullanıyorsun)
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0],
        processingState: const {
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
