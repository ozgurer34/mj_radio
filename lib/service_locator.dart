import 'package:audio_service/audio_service.dart';
import 'data/services/audio_handler.dart';
import 'logic/metadata/metadata_service.dart'; // Metadata servisini import et
import 'logic/health/station_health_service.dart';

// Global değişkenler
late AudioHandler audioHandler;
final MetadataService metadataService = MetadataService(); // Yeni servisimiz
final StationHealthService stationHealthService = StationHealthService();

// Servisi başlatan fonksiyon
Future<void> setupAudioService() async {
  audioHandler = await AudioService.init(
    builder: () => MyAudioHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.mjradio.channel.audio',
      androidNotificationChannelName: 'T-Swift Radio Playback',
      androidNotificationOngoing: true,
    ),
  );
}
