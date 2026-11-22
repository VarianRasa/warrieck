import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:warrieck/theme/app_theme.dart';
import 'package:warrieck/widgets/app_page_shell.dart';

void main() {
  tearDown(() {
    // The test view is reset by each test's addTearDown callback.
  });

  testWidgets('TimerPageShell centers bounded content on wide screens', (
    tester,
  ) async {
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;

    const contentKey = Key('wide-timer-content');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemeData.light(),
        home: Scaffold(
          body: TimerPageShell(
            child: const SizedBox(key: contentKey, width: 800, height: 100),
          ),
        ),
      ),
    );

    final contentRect = tester.getRect(find.byKey(contentKey));
    expect(contentRect.center.dx, closeTo(960, 1));
    expect(contentRect.left, closeTo(560, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('TimerPageShell keeps content centered on compact screens', (
    tester,
  ) async {
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;

    const contentKey = Key('compact-timer-content');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemeData.light(),
        home: Scaffold(
          body: TimerPageShell(
            child: const SizedBox(key: contentKey, width: 200, height: 100),
          ),
        ),
      ),
    );

    final contentRect = tester.getRect(find.byKey(contentKey));
    expect(contentRect.center.dx, closeTo(195, 1));
    expect(contentRect.left, greaterThanOrEqualTo(16));
    expect(contentRect.right, lessThanOrEqualTo(374));
    expect(tester.takeException(), isNull);
  });

  testWidgets('AppPageShell centers bounded content on wide screens', (
    tester,
  ) async {
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    const contentKey = Key('page-content');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemeData.light(),
        home: Scaffold(
          body: AppPageShell(
            maxWidth: 800,
            child: const SizedBox(key: contentKey, width: 800, height: 100),
          ),
        ),
      ),
    );

    final contentRect = tester.getRect(find.byKey(contentKey));
    expect(contentRect.center.dx, closeTo(720, 1));
    expect(contentRect.left, closeTo(320, 1));
    expect(tester.takeException(), isNull);
  });
}
