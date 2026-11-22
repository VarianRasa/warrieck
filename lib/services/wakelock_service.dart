import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WakelockService {
  static final WakelockService _instance = WakelockService._internal();

  // Kunci untuk menyimpan pengaturan di SharedPreferences
  static const String _keepScreenOnKey = 'keep_screen_on';

  // Status saat ini
  bool _isEnabled = false;

  factory WakelockService() {
    return _instance;
  }

  WakelockService._internal();

  // Inisialisasi service dan muat pengaturan dari SharedPreferences
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isEnabled = prefs.getBool(_keepScreenOnKey) ?? false;

      // Terapkan pengaturan yang disimpan
      if (!kIsWeb) {
        if (_isEnabled) {
          await WakelockPlus.enable();
          debugPrint('Wakelock enabled on app start');
        } else {
          await WakelockPlus.disable();
          debugPrint('Wakelock disabled on app start');
        }
      }
    } catch (e) {
      debugPrint('Error initializing wakelock service: $e');
    }
  }

  // Dapatkan status saat ini
  bool get isEnabled => _isEnabled;

  // Aktifkan wakelock (layar tetap menyala)
  Future<void> enable() async {
    try {
      if (!kIsWeb) {
        await WakelockPlus.enable();
      }
      _isEnabled = true;

      // Simpan pengaturan
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keepScreenOnKey, true);

      debugPrint('Wakelock enabled');
    } catch (e) {
      debugPrint('Error enabling wakelock: $e');
    }
  }

  // Nonaktifkan wakelock (biarkan layar mati secara normal)
  Future<void> disable() async {
    try {
      if (!kIsWeb) {
        await WakelockPlus.disable();
      }
      _isEnabled = false;

      // Simpan pengaturan
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keepScreenOnKey, false);

      debugPrint('Wakelock disabled');
    } catch (e) {
      debugPrint('Error disabling wakelock: $e');
    }
  }

  // Toggle status wakelock
  Future<bool> toggle() async {
    if (_isEnabled) {
      await disable();
    } else {
      await enable();
    }
    return _isEnabled;
  }

  // Aktifkan wakelock hanya untuk sesi tertentu (misalnya selama workout)
  Future<void> enableForSession() async {
    try {
      if (!kIsWeb) {
        await WakelockPlus.enable();
      }
      debugPrint('Wakelock enabled for session');
    } catch (e) {
      debugPrint('Error enabling wakelock for session: $e');
    }
  }

  // Nonaktifkan wakelock setelah sesi selesai
  Future<void> disableAfterSession() async {
    try {
      // Jika pengaturan global tidak aktif, matikan wakelock
      if (!_isEnabled && !kIsWeb) {
        await WakelockPlus.disable();
        debugPrint('Wakelock disabled after session');
      } else {
        debugPrint('Keeping wakelock enabled after session (global setting)');
      }
    } catch (e) {
      debugPrint('Error disabling wakelock after session: $e');
    }
  }
}
