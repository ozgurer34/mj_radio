import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import '../../data/models/station_model.dart';

/// Tüm eşik/süre değerleri tek yerde.
class HealthConfig {
  static const checkTimeout = Duration(seconds: 5);
  static const internetTimeout = Duration(seconds: 4);
  static const recheckInterval = Duration(minutes: 3);
  static const hiddenRecheckInterval = Duration(minutes: 30);
  static const allDownRetryInterval = Duration(seconds: 45);
  static const resumeMinGap = Duration(seconds: 20);
  static const connectivityDebounce = Duration(seconds: 1);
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

class StationHealthService extends ChangeNotifier with WidgetsBindingObserver {
  final Map<String, StationHealth> _health = {};
  NetworkState _network = NetworkState.unknown;

  List<StationModel> _stations = [];
  bool _running = false;
  bool _started = false;
  bool _foreground = true;
  DateTime? _lastCycle;
  Timer? _timer;
  Timer? _debounce;
  Timer? _offlineTimer;
  bool _offlineVisible = false;

  /// İnternet yokluğu birkaç sn sürdüyse true (şerit + soluk liste için).
  bool get offlineVisible => _offlineVisible;
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  NetworkState get network => _network;

  StationHealth healthOf(String id) => _health[id] ?? const StationHealth();

  bool isOk(String id) => healthOf(id).status == StationStatus.ok;

  // ------------------------------------------------------------
  // BAŞLATMA / YAŞAM DÖNGÜSÜ
  // ------------------------------------------------------------

  /// Açılışta bir kez çağrılır: ilk kontrolü yapar, ardından periyodik,
  /// uygulamaya dönüş ve internet değişimi tetikleyicilerini devreye alır.
  void start(List<StationModel> stations) {
    _stations = stations;
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _connSub = Connectivity().onConnectivityChanged.listen(_onConnectivity);
    unawaited(_cycle(full: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _foreground = true;
      final last = _lastCycle;
      if (last == null ||
          DateTime.now().difference(last) > HealthConfig.resumeMinGap) {
        unawaited(_cycle());
      } else {
        _schedule();
      }
    } else if (state == AppLifecycleState.paused) {
      // Arka planda kontrol yok (pil/veri). Çalma hataları zaten yakalanıyor.
      _foreground = false;
      _timer?.cancel();
    }
  }

  void _onConnectivity(List<ConnectivityResult> results) {
    final none =
        results.isEmpty || results.every((r) => r == ConnectivityResult.none);
    _debounce?.cancel();
    if (none) {
      // İnternet yokken tekrar denemek mantıksız: zamanlayıcıyı durdur.
      _timer?.cancel();
      _setNetwork(NetworkState.offline);
      return;
    }
    // Bağlantı geri geldi/değişti: kısa bekleyip kontrol et.
    _debounce = Timer(HealthConfig.connectivityDebounce, () {
      if (_foreground) unawaited(_cycle());
    });
  }

  Future<void> _cycle({bool full = false}) async {
    _timer?.cancel();
    _lastCycle = DateTime.now();
    await checkAll(_stations, onlyProblematic: !full);
    debugPrint('Sağlık turu bitti: ağ=$_network');
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    if (!_foreground) return;
    if (_network == NetworkState.offline) return;

    // Sık denenmesi gerekenler (bilinmiyor/çalışmıyor) ile gizlenenler ayrı.
    final hasActiveProblem = _stations.any((s) {
      final st = healthOf(s.id).status;
      return st == StationStatus.unknown || st == StationStatus.down;
    });
    final hasHidden = _stations.any(
      (s) => healthOf(s.id).status == StationStatus.hidden,
    );
    if (_network == NetworkState.online && !hasActiveProblem && !hasHidden) {
      return;
    }

    final Duration delay;
    if (_network == NetworkState.stationsUnreachable) {
      delay = HealthConfig.allDownRetryInterval;
    } else if (_network == NetworkState.online && !hasActiveProblem) {
      // Yalnız gizli istasyonlar kaldı: 3 dk'da bir boşuna internet testi
      // yapmak yerine 30 dk bekle (+5 sn: _isDue eşiğini kesin geçsin).
      delay = HealthConfig.hiddenRecheckInterval + const Duration(seconds: 5);
    } else {
      delay = HealthConfig.recheckInterval;
    }
    _timer = Timer(delay, () => unawaited(_cycle()));
  }

  /// Bir istasyon gerçekten çalmaya başladıysa durumunu düzeltir.
  void markOk(String id) {
    _health[id] = StationHealth(
      status: StationStatus.ok,
      failures: 0,
      lastChecked: DateTime.now(),
    );
    _setNetwork(NetworkState.online);
  }

  /// Çalma başarısız oldu. İnternet varsa istasyon "down" işaretlenir ve
  /// true döner. İnternet yoksa istasyona dokunulmaz, false döner.
  Future<bool> reportPlayFailure(String id) async {
    if (!await _hasInternet()) {
      _setNetwork(NetworkState.offline);
      return false;
    }
    final old = healthOf(id);
    _health[id] = StationHealth(
      status: old.status == StationStatus.hidden
          ? StationStatus.hidden
          : StationStatus.down,
      failures: old.failures,
      lastChecked: DateTime.now(),
    );
    notifyListeners();
    // Zamanlayıcı kapalıysa (her şey ok sanılıyordu) yeniden kontrol planla.
    if (_timer == null || !_timer!.isActive) _schedule();
    return true;
  }

  /// Listede [failedId]'den sonra gelen, denenmemiş ve bozuk işaretli
  /// olmayan ilk istasyon (sona gelince başa döner). Yoksa null.
  StationModel? nextCandidate(String failedId, Set<String> tried) {
    if (_stations.isEmpty) return null;
    final start = _stations.indexWhere((s) => s.id == failedId);
    for (var i = 1; i <= _stations.length; i++) {
      final s = _stations[(start + i) % _stations.length];
      if (tried.contains(s.id)) continue;
      final st = healthOf(s.id).status;
      if (st == StationStatus.ok || st == StationStatus.unknown) return s;
    }
    return null;
  }

  Future<bool> hasInternet() => _hasInternet();

  /// Çalan istasyon koptuğunda: internet varsa ve başka bir istasyon
  /// çalışıyorsa onu döner (bozulanı "down" işaretler). Aksi halde null.
  /// İnternet yoksa ya da hiçbiri çalışmıyorsa sayaçlara dokunulmaz.
  Future<StationModel?> findAlternative(String failedId) async {
    if (!await _hasInternet()) {
      _setNetwork(NetworkState.offline);
      return null;
    }
    final start = _stations.indexWhere((s) => s.id == failedId);
    final others = start < 0
        ? _stations.where((s) => s.id != failedId).toList()
        : [
            for (var i = 1; i < _stations.length; i++)
              _stations[(start + i) % _stations.length],
          ];
    if (others.isEmpty) return null;

    final results = await Future.wait(
      others.map((s) async => MapEntry(s, await _probe(s.streamUrl))),
    );

    final alt = results.where((r) => r.value).map((r) => r.key).firstOrNull;
    if (alt == null) {
      if (await _hasInternet()) {
        _setNetwork(NetworkState.stationsUnreachable);
      }
      return null;
    }

    final old = healthOf(failedId);
    _health[failedId] = StationHealth(
      status: old.status == StationStatus.hidden
          ? StationStatus.hidden
          : StationStatus.down,
      failures: old.failures,
      lastChecked: DateTime.now(),
    );
    notifyListeners();
    if (_timer == null || !_timer!.isActive) _schedule();
    return alt;
  }
  // ------------------------------------------------------------
  // KONTROL
  // ------------------------------------------------------------

  bool _isDue(StationModel s) {
    final h = healthOf(s.id);
    if (h.status == StationStatus.ok) return false;
    if (h.status == StationStatus.hidden) {
      final last = h.lastChecked;
      return last == null ||
          DateTime.now().difference(last) >= HealthConfig.hiddenRecheckInterval;
    }
    return true; // unknown / down
  }

  /// [onlyProblematic] true ise sadece çalışmayan/bilinmeyen olanlar
  /// (gizli olanlar 30 dk'da bir) denenir.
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
          ? stations.where(_isDue).toList()
          : stations;

      if (targets.isEmpty) {
        // İnternet var, kontrol edilecek bir şey yok.
        if (stations.any((s) => isOk(s.id))) _setNetwork(NetworkState.online);
        return;
      }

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

      for (final r in results.where((r) => r.value)) {
        _health[r.key.id] = StationHealth(
          status: StationStatus.ok,
          failures: 0,
          lastChecked: now,
        );
      }

      final anyOk = stations.any((s) => isOk(s.id));

      if (!anyOk) {
        // Hepsi başarısız: istasyon arızası değil ağ sorunu sayılır.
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
    if (s == NetworkState.offline) {
      if (!_offlineVisible && !(_offlineTimer?.isActive ?? false)) {
        _offlineTimer = Timer(const Duration(seconds: 3), () {
          if (_network == NetworkState.offline) {
            _offlineVisible = true;
            notifyListeners();
          }
        });
      }
    } else {
      _offlineTimer?.cancel();
      _offlineVisible = false;
    }
    notifyListeners();
  }

  /// 2xx + ses benzeri içerik + ilk veri parçası gelirse true.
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
        return false;
      }

      final chunk = await res.stream.first.timeout(HealthConfig.checkTimeout);
      return chunk.isNotEmpty;
    } catch (e) {
      debugPrint('Sağlık kontrolü başarısız ($url): $e');
      return false;
    } finally {
      client.close();
    }
  }

  /// Gerçek internet erişimi testi (captive portal'ı da yakalar: sadece 204).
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

  @override
  void dispose() {
    _timer?.cancel();
    _debounce?.cancel();
    _offlineTimer?.cancel();
    _connSub?.cancel();
    if (_started) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
