import 'package:material_ui/material_ui.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UpdateService {
  static const String _lastCheckKey = 'last_update_check';
  static const int _checkIntervalDays = 7; // Haftalık kontrol

  /// Ana metod: HomeScreen'den çağrılacak
  static Future<void> checkForUpdate(BuildContext context) async {
    try {
      // 7 gün geçmedi mi? Geçmediyse hiç Play Store'a istek atma
      final shouldCheck = await _shouldCheck();
      if (!shouldCheck) return;

      // Play Store'a sor
      final updateInfo = await InAppUpdate.checkForUpdate();

      // Kontrol tarihini kaydet (istek atıldı, sonucu ne olursa olsun)
      await _saveCheckDate();

      // Güncelleme yoksa çık
      if (updateInfo.updateAvailability != UpdateAvailability.updateAvailable) {
        return;
      }

      // context hâlâ geçerli mi?
      if (!context.mounted) return;

      // Flexible update başlat (arka planda indirir, kullanıcı uygulamayı kullanmaya devam eder)
      await InAppUpdate.startFlexibleUpdate();

      // İndirme bitince "Yeniden Başlat" snackbar'ı göster
      if (context.mounted) {
        _showInstallSnackbar(context);
      }
    } catch (e) {
      // Emülatörde veya Play Store dışı ortamda hata verir — sessizce geç
      debugPrint('[UpdateService] Güncelleme kontrolü atlandı: $e');
    }
  }

  /// Son kontrolden 7 gün geçti mi?
  static Future<bool> _shouldCheck() async {
    final prefs = await SharedPreferences.getInstance();
    final lastCheckMs = prefs.getInt(_lastCheckKey);

    if (lastCheckMs == null) return true; // İlk açılış, kontrol et

    final lastCheck = DateTime.fromMillisecondsSinceEpoch(lastCheckMs);
    final diff = DateTime.now().difference(lastCheck);
    return diff.inDays >= _checkIntervalDays;
  }

  /// Kontrol tarihini kaydet
  static Future<void> _saveCheckDate() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastCheckKey, DateTime.now().millisecondsSinceEpoch);
  }

  /// İndirme tamamlandıktan sonra "Yeniden Başlat" snackbar'ı
  static void _showInstallSnackbar(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF2D2D44),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 10),
        content: const Text(
          'Yeni sürüm indirildi!',
          style: TextStyle(color: Colors.white),
        ),
        action: SnackBarAction(
          label: 'Şimdi Yükle',
          textColor: Color(0xFF7EC8E3),
          onPressed: () {
            InAppUpdate.completeFlexibleUpdate();
          },
        ),
      ),
    );
  }
}
