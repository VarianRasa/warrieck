import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:warrieck/theme/app_theme.dart';
import 'package:warrieck/widgets/confirm_dialog.dart';
import 'package:warrieck/widgets/time_picker_widget.dart';
import 'package:warrieck/widgets/timer_completion_dialog.dart';
import 'package:warrieck/widgets/timer_controls.dart';

Widget _testApp(Widget child) {
  return MaterialApp(
    theme: AppThemeData.light(),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets('TimePicker falls back safely and forwards selected values', (
    tester,
  ) async {
    int? selectedValue;

    await tester.pumpWidget(
      _testApp(
        TimePicker(
          label: 'Minutes',
          options: [0, 5, 10],
          selectedValue: 99,
          onSelectedItemChanged: (value) => selectedValue = value,
        ),
      ),
    );

    final menu = tester.widget<DropdownMenu<int>>(
      find.byType(DropdownMenu<int>),
    );
    expect(menu.initialSelection, 0);
    expect(menu.enabled, isTrue);

    menu.onSelected?.call(10);
    expect(selectedValue, 10);
  });

  testWidgets('TimePicker exposes disabled state and empty options', (
    tester,
  ) async {
    await tester.pumpWidget(
      _testApp(
        TimePicker(
          label: 'Seconds',
          options: [0, 30],
          selectedValue: 30,
          enabled: false,
          onSelectedItemChanged: (_) {},
        ),
      ),
    );

    final disabledMenu = tester.widget<DropdownMenu<int>>(
      find.byType(DropdownMenu<int>),
    );
    expect(disabledMenu.enabled, isFalse);

    await tester.pumpWidget(
      _testApp(
        TimePicker(
          label: 'Rounds',
          options: const [],
          selectedValue: 0,
          onSelectedItemChanged: (_) {},
        ),
      ),
    );

    expect(find.text('No options available'), findsOneWidget);
    expect(find.byType(DropdownMenu<int>), findsNothing);
  });

  testWidgets(
    'TimerControls maps running and paused states to labeled actions',
    (tester) async {
      var pausePressed = false;
      var startPressed = false;
      var resetPressed = false;

      await tester.pumpWidget(
        _testApp(
          TimerControls(
            isRunning: true,
            onPause: () => pausePressed = true,
            onReset: () => resetPressed = true,
          ),
        ),
      );

      expect(find.text('Pause'), findsOneWidget);
      expect(find.text('Start'), findsNothing);
      expect(find.text('Reset'), findsOneWidget);

      await tester.tap(find.text('Pause'));
      await tester.tap(find.text('Reset'));
      expect(pausePressed, isTrue);
      expect(resetPressed, isTrue);

      await tester.pumpWidget(
        _testApp(
          TimerControls(
            isRunning: false,
            onStart: () => startPressed = true,
            onReset: () => resetPressed = true,
          ),
        ),
      );

      expect(find.text('Start'), findsOneWidget);
      expect(find.text('Pause'), findsNothing);
      await tester.tap(find.text('Start'));
      expect(startPressed, isTrue);
    },
  );

  testWidgets('TimerControls hides start and pause after completion', (
    tester,
  ) async {
    await tester.pumpWidget(
      _testApp(const TimerControls(isRunning: false, isComplete: true)),
    );

    expect(find.text('Start'), findsNothing);
    expect(find.text('Pause'), findsNothing);
    expect(find.text('Reset'), findsOneWidget);
  });

  testWidgets('confirm dialog returns the destructive confirmation result', (
    tester,
  ) async {
    bool? result;

    await tester.pumpWidget(
      _testApp(
        Builder(
          builder: (context) => FilledButton(
            onPressed: () async {
              result = await showConfirmDialog(
                context,
                title: 'Delete workout?',
                message: 'This cannot be undone.',
                confirmLabel: 'Delete',
                destructive: true,
              );
            },
            child: const Text('Open dialog'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open dialog'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Cancel'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Delete'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('timer completion dialog returns the selected action', (
    tester,
  ) async {
    await tester.pumpWidget(_testApp(const SizedBox.shrink()));

    final dialogFuture = showTimerCompletionDialog(
      tester.element(find.byType(Scaffold)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Timer Selesai!'), findsOneWidget);
    expect(find.text('Restart'), findsOneWidget);
    expect(find.text('Complete'), findsOneWidget);

    await tester.tap(find.text('Restart'));
    await tester.pumpAndSettle();
    expect(await dialogFuture, TimerCompletionAction.restart);
  });
}
