import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibration/vibration.dart';

import '../timer/timer_engine.dart';

/// Audio/haptic cues for timer transitions.
///
/// Sound and vibration are user settings (`sound_enabled` /
/// `vibration_enabled`, default on). A cue failure must never break a
/// running session, so every path here swallows its own errors.
class TimerCueService {
  const TimerCueService._();

  static const String soundEnabledKey = 'sound_enabled';
  static const String vibrationEnabledKey = 'vibration_enabled';

  static const _cueEvents = <TimerEventType>{
    TimerEventType.phaseChanged,
    TimerEventType.roundChanged,
    TimerEventType.exerciseChanged,
  };

  static Future<bool> _isEnabled(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(key) ?? true;
    } on Object {
      return true;
    }
  }

  /// Plays the phase-change cue when [events] contains a phase, round, or
  /// exercise change. Completion sounds stay the caller's responsibility
  /// (they use a different asset).
  static Future<void> handleEvents(
    List<TimerEvent> events, {
    required AudioPlayer player,
  }) async {
    if (!events.any((event) => _cueEvents.contains(event.type))) return;
    if (await _isEnabled(soundEnabledKey)) {
      try {
        await player.play(AssetSource('sounds/round_change.mp3'));
      } on Object catch (error) {
        debugPrint('Error playing phase-change cue: $error');
      }
    }
    if (await _isEnabled(vibrationEnabledKey)) {
      try {
        await Vibration.vibrate(duration: 120);
      } on Object catch (error) {
        debugPrint('Error vibrating on phase change: $error');
      }
    }
  }

  /// Whether completion sound cues are enabled by the user.
  static Future<bool> soundEnabled() => _isEnabled(soundEnabledKey);

  /// Whether phase-change vibration is enabled by the user.
  static Future<bool> vibrationEnabled() => _isEnabled(vibrationEnabledKey);
}
