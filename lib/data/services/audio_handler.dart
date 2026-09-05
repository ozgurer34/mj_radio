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

  MyAudioHandler() {
    _player.playbackEventStream.listen(_broadcastState);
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

  Future<void> playStation(StationModel station) async {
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
      await _player.setUrl(station.streamUrl);
      _player.play();
    } catch (e) {
      print("Radyo çalma hatası: $e");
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

  void _broadcastState(PlaybackEvent event) {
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
