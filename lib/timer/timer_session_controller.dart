import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'timer_engine.dart';

abstract interface class TimerStateStore {
  Future<TimerState?> read();
  Future<void> write(TimerState state);
  Future<void> clear();
}

abstract interface class TimerPlanStore {
  Future<TimerPlan?> readPlan();
  Future<void> writePlan(TimerPlan plan);
}

class SharedPreferencesTimerStateStore
    implements TimerStateStore, TimerPlanStore {
  final SharedPreferences preferences;
  final String key;

  const SharedPreferencesTimerStateStore(this.preferences, {required this.key});

  @override
  Future<TimerState?> read() async {
    final encoded = preferences.getString(key);
    if (encoded == null) return null;
    try {
      final json = jsonDecode(encoded);
      if (json is! Map) return null;
      return _timerStateFromJson(Map<String, dynamic>.from(json));
    } on Object catch (error) {
      debugPrint('Invalid persisted timer state: $error');
      return null;
    }
  }

  @override
  Future<void> write(TimerState state) async {
    await preferences.setString(key, jsonEncode(_timerStateToJson(state)));
  }

  @override
  Future<TimerPlan?> readPlan() async {
    final encoded = preferences.getString('$key:plan');
    if (encoded == null) return null;
    try {
      final json = jsonDecode(encoded);
      if (json is! Map) return null;
      return TimerPlan.fromJson(Map<String, dynamic>.from(json));
    } on Object catch (error) {
      debugPrint('Invalid persisted timer plan: $error');
      return null;
    }
  }

  @override
  Future<void> writePlan(TimerPlan plan) async {
    await preferences.setString('$key:plan', jsonEncode(plan.toJson()));
  }

  @override
  Future<void> clear() async {
    await preferences.remove(key);
    await preferences.remove('$key:plan');
  }
}

class MemoryTimerStateStore implements TimerStateStore, TimerPlanStore {
  TimerState? _state;
  TimerPlan? _plan;

  @override
  Future<TimerState?> read() async => _state;

  @override
  Future<void> write(TimerState state) async => _state = state;

  @override
  Future<TimerPlan?> readPlan() async => _plan;

  @override
  Future<void> writePlan(TimerPlan plan) async => _plan = plan;

  @override
  Future<void> clear() async {
    _state = null;
    _plan = null;
  }
}

/// Flutter-facing adapter around the pure timer engine.
class TimerSessionController extends ChangeNotifier {
  final TimerEngine engine;
  final TimerStateStore? store;
  final DateTime Function() now;
  final Duration tickInterval;

  /// Receives every [TimerEvent] produced by a transition (phase/round/
  /// exercise changes, completion, ...). Previously events were discarded
  /// in `_apply`, so phase-change cues could never be played.
  final void Function(List<TimerEvent> events)? onEvents;

  Timer? _ticker;
  late TimerState _state;
  bool _disposed = false;

  TimerSessionController(
    this.engine, {
    this.store,
    DateTime Function()? now,
    this.tickInterval = const Duration(milliseconds: 250),
    this.onEvents,
  }) : now = now ?? DateTime.now,
       _state = engine.initialState();

  TimerState get state => _state;
  bool get isRunning => _state.status == TimerSessionStatus.running;
  bool get isComplete => _state.isTerminal;

  Future<void> restore() async {
    final persisted = await store?.read();
    if (persisted == null || _disposed) return;
    _state = persisted;
    if (isRunning) {
      _apply(engine.advance(_state, now()));
      if (isRunning) _startTicker();
      await _persist();
    }
    notifyListeners();
  }

  Future<void> start() async {
    final stateStore = store;
    if (stateStore is TimerPlanStore) {
      await (stateStore as TimerPlanStore).writePlan(engine.plan);
    }
    _apply(engine.start(_state, now()));
    if (isRunning) _startTicker();
    await _persist();
  }

  Future<void> pause() async {
    _apply(engine.pause(_state, now()));
    _stopTicker();
    await _persist();
  }

  Future<void> resume() async {
    _apply(engine.resume(_state, now()));
    if (isRunning) _startTicker();
    await _persist();
  }

  Future<void> finish() async {
    _apply(engine.finish(_state, now()));
    _stopTicker();
    await _persist();
  }

  Future<void> reset() async {
    _stopTicker();
    _apply(engine.reset(_state, now()));
    await store?.clear();
  }

  Future<void> clearPersistedState() async {
    await store?.clear();
  }

  /// Advances the engine explicitly. Useful for lifecycle recovery and tests.
  Future<void> advance() async {
    if (!isRunning) return;
    _apply(engine.advance(_state, now()));
    await _persist();
  }

  Future<void> onAppResumed() async {
    if (isRunning) {
      _apply(engine.advance(_state, now()));
      _startTicker();
      await _persist();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _stopTicker();
    super.dispose();
  }

  void _startTicker() {
    if (!isRunning || _disposed) return;
    _ticker ??= Timer.periodic(tickInterval, (_) {
      if (!_disposed) unawaited(advance());
    });
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  void _apply(TimerTransition transition) {
    if (_disposed) return;
    _state = transition.state;
    if (_state.isTerminal) _stopTicker();
    notifyListeners();
    if (transition.events.isNotEmpty && !_disposed) {
      try {
        onEvents?.call(transition.events);
      } on Object catch (error) {
        debugPrint('Timer event handler failed: $error');
      }
    }
  }

  Future<void> _persist() async {
    if (!_disposed) await store?.write(_state);
  }
}

Map<String, dynamic> _timerStateToJson(TimerState state) {
  return {
    'status': state.status.name,
    'phase': state.phase.name,
    'elapsedMicros': state.elapsed.inMicroseconds,
    'remainingMicros': state.remaining?.inMicroseconds,
    'phaseDurationMicros': state.phaseDuration?.inMicroseconds,
    'currentRound': state.currentRound,
    'currentExerciseIndex': state.currentExerciseIndex,
    'completedRounds': state.completedRounds,
    'startedAt': state.startedAt?.toIso8601String(),
    'lastUpdatedAt': state.lastUpdatedAt?.toIso8601String(),
  };
}

TimerState _timerStateFromJson(Map<String, dynamic> json) {
  T enumValue<T extends Enum>(List<T> values, Object? value, T fallback) {
    if (value is String) {
      return values.firstWhere(
        (item) => item.name == value,
        orElse: () => fallback,
      );
    }
    return fallback;
  }

  Duration? duration(Object? value) {
    if (value is int) return Duration(microseconds: value);
    if (value is num) return Duration(microseconds: value.toInt());
    return null;
  }

  DateTime? date(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;

  return TimerState(
    status: enumValue(
      TimerSessionStatus.values,
      json['status'],
      TimerSessionStatus.ready,
    ),
    phase: enumValue(TimerPhase.values, json['phase'], TimerPhase.work),
    elapsed: duration(json['elapsedMicros']) ?? Duration.zero,
    remaining: duration(json['remainingMicros']),
    phaseDuration: duration(json['phaseDurationMicros']),
    currentRound: _int(json['currentRound'], 1),
    currentExerciseIndex: _int(json['currentExerciseIndex'], 0),
    completedRounds: _int(json['completedRounds'], 0),
    startedAt: date(json['startedAt']),
    lastUpdatedAt: date(json['lastUpdatedAt']),
  );
}

int _int(Object? value, int fallback) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}
