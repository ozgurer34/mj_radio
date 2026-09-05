import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../service_locator.dart';

class SleepTimerService {
  static final SleepTimerService _instance = SleepTimerService._internal();
  factory SleepTimerService() => _instance;
  SleepTimerService._internal();

  Timer? _timer;
  Timer? _countdown;

  // UI'ın anlık olarak kalan süreyi dinleyebilmesi için ValueNotifier kullanıyoruz
  final ValueNotifier<Duration?> remainingTime = ValueNotifier(null);

  void startTimer(Duration duration) {
    cancelTimer();
    remainingTime.value = duration;

    // Saniyede bir geri sayım yapan UI güncelleyici
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (remainingTime.value == null || remainingTime.value!.inSeconds <= 0) {
        cancelTimer();
        audioHandler.stop(); // Süre bitince radyoyu durdur
      } else {
        remainingTime.value = remainingTime.value! - const Duration(seconds: 1);
      }
    });

    // Asıl durdurma garantisi veren arka plan sayacı
    _timer = Timer(duration, () {
      audioHandler.stop();
      cancelTimer();
    });
  }

  void cancelTimer() {
    _timer?.cancel();
    _countdown?.cancel();
    remainingTime.value = null;
  }

  // 01:25:05 formatında saati metne çevirir
  String get formattedTime {
    final d = remainingTime.value;
    if (d == null) return '';
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }
}

// Global olarak her yerden erişilebilir instance
final sleepTimerService = SleepTimerService();
