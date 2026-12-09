import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Applies the "keep screen on" preference through `wakelock_plus`.
///
/// Persistence is deliberately left to callers that go through
/// `SettingsService`/`BackendService.persistLocalSettings`, so timestamps
/// and sync queueing stay consistent. This service only tracks whether
/// the global preference is on and drives the platform wakelock.
class WakelockService {
  static final WakelockService _instance = WakelockService._internal();

  static const String _keepScreenOnKey = 'keep_screen_on';

  bool _isEnabled = false;

  factory WakelockService() {
    return _instance;
  }

  WakelockService._internal();

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isEnabled = prefs.getBool(_keepScreenOnKey) ?? false;
      if (_isEnabled) {
        await WakelockPlus.enable();
        debugPrint('Wakelock enabled on app start');
      } else {
        await WakelockPlus.disable();
        debugPrint('Wakelock disabled on app start');
      }
    } catch (e) {
      debugPrint('Error initializing wakelock service: $e');
    }
  }

  bool get isEnabled => _isEnabled;

  Future<void> enable() async {
    try {
      await WakelockPlus.enable();
      _isEnabled = true;
      debugPrint('Wakelock enabled');
    } catch (e) {
      debugPrint('Error enabling wakelock: $e');
    }
  }

  Future<void> disable() async {
    try {
      await WakelockPlus.disable();
      _isEnabled = false;
      debugPrint('Wakelock disabled');
    } catch (e) {
      debugPrint('Error disabling wakelock: $e');
    }
  }

  Future<bool> toggle() async {
    if (_isEnabled) {
      await disable();
    } else {
      await enable();
    }
    return _isEnabled;
  }

  /// Enables the wakelock for one workout session without changing the
  /// global preference.
  Future<void> enableForSession() async {
    try {
      await WakelockPlus.enable();
      debugPrint('Wakelock enabled for session');
    } catch (e) {
      debugPrint('Error enabling wakelock for session: $e');
    }
  }

  /// Releases a session wakelock unless the global preference keeps the
  /// screen on.
  Future<void> disableAfterSession() async {
    try {
      if (!_isEnabled) {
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
