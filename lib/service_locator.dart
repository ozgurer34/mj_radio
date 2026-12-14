import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart'
    show GlobalKey, ScaffoldMessengerState, SnackBar, SnackBarBehavior, Text;
import 'data/services/audio_handler.dart';
import 'logic/metadata/metadata_service.dart'; // Metadata servisini import et
import 'logic/health/station_health_service.dart';

// Global değişkenler
late AudioHandler audioHandler;
final MetadataService metadataService = MetadataService(); // Yeni servisimiz
final StationHealthService stationHealthService = StationHealthService();

/// Context'siz yerlerden (ses servisi) SnackBar göstermek için.
final GlobalKey<ScaffoldMessengerState> messengerKey =
    GlobalKey<ScaffoldMessengerState>();

/// Kullanıcıya küçük, rahatsız etmeyen bir bildirim (toast) gösterir.
void showAppMessage(String message) {
  final messenger = messengerKey.currentState;
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
}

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
