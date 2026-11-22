import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:warrieck/timer/timer_engine.dart';
import 'package:warrieck/timer/timer_session_controller.dart';

void main() {
  test('controller starts, pauses, resumes, and persists state', () async {
    var current = DateTime(2025, 1, 1, 12);
    final store = MemoryTimerStateStore();
    final controller = TimerSessionController(
      TimerEngine(
        const TimerPlan(mode: TimerMode.amrap, duration: Duration(seconds: 10)),
      ),
      store: store,
      now: () => current,
    );

    await controller.start();
    current = current.add(const Duration(seconds: 3));
    await controller.advance();
    expect(controller.state.elapsed, const Duration(seconds: 3));

    await controller.pause();
    expect(controller.state.status, TimerSessionStatus.paused);
    final persisted = await store.read();
    expect(persisted?.elapsed, const Duration(seconds: 3));

    current = current.add(const Duration(seconds: 30));
    await controller.resume();
    expect(controller.state.status, TimerSessionStatus.running);
    controller.dispose();
  });

  test('shared preferences store survives a new controller instance', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final store = SharedPreferencesTimerStateStore(
      preferences,
      key: 'active_timer:amrap',
    );
    var current = DateTime(2025, 1, 1, 12);
    final first = TimerSessionController(
      TimerEngine(
        const TimerPlan(mode: TimerMode.amrap, duration: Duration(seconds: 10)),
      ),
      store: store,
      now: () => current,
    );

    await first.start();
    expect(await store.readPlan(), isNotNull);
    current = current.add(const Duration(seconds: 4));
    await first.advance();
    first.dispose();

    final second = TimerSessionController(
      TimerEngine(
        const TimerPlan(mode: TimerMode.amrap, duration: Duration(seconds: 10)),
      ),
      store: store,
      now: () => current,
    );
    await second.restore();

    expect(second.state.status, TimerSessionStatus.running);
    expect(second.state.elapsed, const Duration(seconds: 4));
    expect(second.state.remaining, const Duration(seconds: 6));
    await store.clear();
    expect(await store.read(), isNull);
    expect(await store.readPlan(), isNull);
    second.dispose();
  });

  test('malformed shared preferences state is ignored', () async {
    SharedPreferences.setMockInitialValues({'timer': '{not-json'});
    final preferences = await SharedPreferences.getInstance();
    final store = SharedPreferencesTimerStateStore(preferences, key: 'timer');

    expect(await store.read(), isNull);
  });

  test('controller completion is persisted after a delayed tick', () async {
    var current = DateTime(2025, 1, 1, 12);
    final store = MemoryTimerStateStore();
    final controller = TimerSessionController(
      TimerEngine(
        const TimerPlan(
          mode: TimerMode.emom,
          rounds: 2,
          intervalTime: Duration(seconds: 2),
        ),
      ),
      store: store,
      now: () => current,
    );

    await controller.start();
    current = current.add(const Duration(seconds: 20));
    await controller.advance();

    expect(controller.state.status, TimerSessionStatus.completed);
    expect((await store.read())?.status, TimerSessionStatus.completed);
    controller.dispose();
  });
}
