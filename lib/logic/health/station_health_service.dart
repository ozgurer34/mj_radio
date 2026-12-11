import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../data/models/station_model.dart';

/// Tüm eşik/süre değerleri tek yerde.
class HealthConfig {
  static const checkTimeout = Duration(seconds: 5);
  static const internetTimeout = Duration(seconds: 4);
  static const recheckInterval = Duration(minutes: 3);
  static const hiddenRecheckInterval = Duration(minutes: 30);
  static const allDownRetryInterval = Duration(seconds: 45);
  static const hideAfterFailures = 5;
  static const internetProbeUrl = 'https://www.gstatic.com/generate_204';
}

enum StationStatus { unknown, ok, down, hidden }

enum NetworkState {
  unknown,
  offline, // internet yok
  stationsUnreachable, // internet var ama hiçbir istasyona ulaşılamıyor
  online, // en az bir istasyon çalışıyor
}

class StationHealth {
  final StationStatus status;
  final int failures;
  final DateTime? lastChecked;

  const StationHealth({
    this.status = StationStatus.unknown,
    this.failures = 0,
    this.lastChecked,
  });
}

class StationHealthService extends ChangeNotifier {
  final Map<String, StationHealth> _health = {};
  NetworkState _network = NetworkState.unknown;
  bool _running = false;

  NetworkState get network => _network;

  StationHealth healthOf(String id) => _health[id] ?? const StationHealth();

  bool isOk(String id) => healthOf(id).status == StationStatus.ok;

  /// Verilen istasyonları kontrol eder.
  /// [onlyProblematic] true ise sadece çalışmayan/gizli olanlar denenir.
  Future<void> checkAll(
    List<StationModel> stations, {
    bool onlyProblematic = false,
  }) async {
    if (_running) return;
    _running = true;
    try {
      // 1) İnternet yoksa tur iptal: sayaç artmaz.
      if (!await _hasInternet()) {
        _setNetwork(NetworkState.offline);
        return;
      }

      final targets = onlyProblematic
          ? stations.where((s) => !isOk(s.id)).toList()
          : stations;
      if (targets.isEmpty) return;

      // 2) Paralel kontrol
      final results = await Future.wait(
        targets.map((s) async => MapEntry(s, await _probe(s.streamUrl))),
      );

      // 3) Kontrol sırasında internet gittiyse sonucu yok say.
      if (!await _hasInternet()) {
        _setNetwork(NetworkState.offline);
        return;
      }

      final now = DateTime.now();

      // Başarılıları işle
      for (final r in results.where((r) => r.value)) {
        _health[r.key.id] = StationHealth(
          status: StationStatus.ok,
          failures: 0,
          lastChecked: now,
        );
      }

      // Hiç çalışan istasyon kaldı mı?
      final anyOk = stations.any((s) => isOk(s.id));

      if (!anyOk) {
        // Hepsi başarısız: istasyon arızası değil ağ sorunu sayılır, sayaç artmaz.
        for (final r in results) {
          final old = healthOf(r.key.id);
          _health[r.key.id] = StationHealth(
            status: old.status,
            failures: old.failures,
            lastChecked: now,
          );
        }
        _setNetwork(NetworkState.stationsUnreachable);
        return;
      }

      // Bazıları çalışıyor: başarısızlar gerçekten sorunlu sayılır.
      for (final r in results.where((r) => !r.value)) {
        final old = healthOf(r.key.id);
        final failures = old.failures + 1;
        _health[r.key.id] = StationHealth(
          status: failures >= HealthConfig.hideAfterFailures
              ? StationStatus.hidden
              : StationStatus.down,
          failures: failures,
          lastChecked: now,
        );
      }
      _setNetwork(NetworkState.online);
    } finally {
      _running = false;
    }
  }

  void _setNetwork(NetworkState s) {
    _network = s;
    notifyListeners();
  }

  /// İstasyona bağlanır; 2xx + ses benzeri içerik + ilk veri parçası gelirse true.
  Future<bool> _probe(String url) async {
    if (url.isEmpty) return false;
    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(url));
      final res = await client.send(req).timeout(HealthConfig.checkTimeout);
      if (res.statusCode < 200 || res.statusCode >= 300) return false;

      final type = (res.headers['content-type'] ?? '').toLowerCase();
      if (type.startsWith('text/') ||
          type.contains('json') ||
          type.contains('xml')) {
        return false; // HTML hata sayfası vb.
      }

      final chunk = await res.stream.first.timeout(HealthConfig.checkTimeout);
      return chunk.isNotEmpty;
    } catch (e) {
      debugPrint('Sağlık kontrolü başarısız ($url): $e');
      return false;
    } finally {
      client.close(); // akışı keser, gereksiz veri indirmez
    }
  }

  /// Gerçek internet erişimi testi (captive portal'ı da yakalar: sadece 204 kabul).
  Future<bool> _hasInternet() async {
    try {
      final res = await http
          .get(Uri.parse(HealthConfig.internetProbeUrl))
          .timeout(HealthConfig.internetTimeout);
      return res.statusCode == 204;
    } catch (_) {
      return false;
    }
  }
}