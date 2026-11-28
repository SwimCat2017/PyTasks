// Проверки таймера/секундомера в СТРОКЕ списка: формат и шрифт табло,
// кнопки-иконки, мигание по завершении, отсутствие полей настройки,
// фиксированный размер цифр и отсутствие наложения на привычки.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/timer/task_timer.dart';
import 'package:py_tasks2/state/task_timers.dart';
import 'package:py_tasks2/ui/appearance.dart';
import 'package:py_tasks2/ui/timer/task_timer_controls.dart';
import 'package:py_tasks2/ui/timer/task_timer_row.dart';

class _TestTaskTimers extends TaskTimers {
  int alerts = 0;

  @override
  void playAlert() {
    alerts++;
  }
}

void main() {
  late ProviderContainer container;
  late _TestTaskTimers timers;
  late DateTime now;

  setUp(() {
    now = DateTime(2026, 1, 1, 12);
    container = ProviderContainer(
      overrides: [
        taskTimerAutoTickProvider.overrideWithValue(false),
        taskTimerNowProvider.overrideWithValue(() => now),
        taskTimersProvider.overrideWith(_TestTaskTimers.new),
      ],
    );
    addTearDown(container.dispose);
    timers = container.read(taskTimersProvider.notifier) as _TestTaskTimers;
  });

  Future<void> pumpRow(WidgetTester tester, TaskTimerSettings settings) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: TaskTimerRow(noteId: 1, settings: settings),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  const stopwatch = TaskTimerSettings(enabled: true);
  const timer5 = TaskTimerSettings(
    enabled: true,
    mode: TaskTimerMode.timer,
    targetSeconds: 5,
  );

  Finder inTimer(Finder matching) => find.descendant(
    of: find.byType(TimerTimeText),
    matching: matching,
  );

  testWidgets('табло: HH:MM:SS, моноширинный, 20 sp, чёрный', (tester) async {
    await pumpRow(tester, stopwatch);

    expect(find.text('00:00:00'), findsOneWidget);
    final text = tester.widget<Text>(find.text('00:00:00'));
    expect(text.style?.fontSize, AppAppearance.timerFontSize);
    expect(text.style?.color, AppAppearance.timerText);
    expect(text.style?.fontFamily, AppAppearance.timerFontFamily);
    // Шрифт свой, но fallback на случай недоступного ассета — на месте.
    expect(text.style?.fontFamilyFallback, contains('monospace'));
    // Поля настройки в строке недоступны — только кнопки.
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('системный масштаб шрифта не раздувает табло: ровно 20 sp',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pumpRow(tester, stopwatch);

    final text = tester.widget<Text>(find.text('00:00:00'));
    expect(text.style?.fontSize, AppAppearance.timerFontSize);
    // Внутри табло масштаб зафиксирован — Android-настройка «размер шрифта»
    // его не увеличивает.
    final scaler = MediaQuery.textScalerOf(
      tester.element(find.text('00:00:00')),
    );
    expect(scaler.scale(10), 10);
  });

  testWidgets('в узкой строке табло сжимается и не заходит на привычки',
      (tester) async {
    const habitKey = Key('habit-history');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 200,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const TaskTimerRow(noteId: 1, settings: stopwatch),
                        ],
                      ),
                    ),
                    // Мини-история привычки справа: 4 клетки 22 + зазоры.
                    const SizedBox(key: habitKey, width: 102, height: 22),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Ни переполнения ряда (жёлто-чёрной плашки), ни наложения на привычки.
    expect(tester.takeException(), isNull);
    final fitted = find.descendant(
      of: find.byType(TaskTimerRow),
      matching: find.byType(FittedBox),
    );
    expect(fitted, findsOneWidget);
    expect(
      tester.getTopRight(fitted).dx,
      lessThanOrEqualTo(tester.getTopLeft(find.byKey(habitKey)).dx),
    );
  });

  testWidgets('пуск/пауза/сброс: одна кнопка меняет иконку и состояние',
      (tester) async {
    await pumpRow(tester, stopwatch);

    expect(find.byTooltip('Старт'), findsOneWidget);
    expect(find.byTooltip('Сброс'), findsNothing);

    await tester.tap(find.byTooltip('Старт'));
    await tester.pump();
    expect(find.byTooltip('Пауза'), findsOneWidget);
    expect(find.byTooltip('Сброс'), findsOneWidget);

    now = now.add(const Duration(seconds: 2));
    timers.sync(now);
    await tester.pump();
    expect(find.text('00:00:02'), findsOneWidget);

    await tester.tap(find.byTooltip('Пауза'));
    await tester.pump();
    expect(find.byTooltip('Старт'), findsOneWidget);
    expect(find.byTooltip('Сброс'), findsOneWidget);

    await tester.tap(find.byTooltip('Сброс'));
    await tester.pump();
    expect(find.text('00:00:00'), findsOneWidget);
    expect(find.byTooltip('Старт'), findsOneWidget);
    expect(find.byTooltip('Сброс'), findsNothing);
  });

  testWidgets('таймер показывает остаток и мигает по завершении',
      (tester) async {
    await pumpRow(tester, timer5);
    expect(find.text('00:00:05'), findsOneWidget);

    await tester.tap(find.byTooltip('Старт'));
    await tester.pump();

    now = now.add(const Duration(seconds: 2));
    timers.sync(now);
    await tester.pump();
    expect(find.text('00:00:03'), findsOneWidget);

    now = now.add(const Duration(seconds: 3));
    timers.sync(now);
    await tester.pump();
    expect(find.text('00:00:00'), findsOneWidget);
    expect(timers.alerts, 1);

    // Мигание: затухание/появление, полный цикл 500 мс (2 мерцания/с).
    FadeTransition fade() =>
        tester.widget<FadeTransition>(inTimer(find.byType(FadeTransition)));
    expect(fade().opacity.value, closeTo(1, 0.001));

    await tester.pump(const Duration(milliseconds: 125));
    expect(fade().opacity.value, closeTo(0.5, 0.2));

    await tester.pump(const Duration(milliseconds: 125));
    expect(fade().opacity.value, closeTo(0, 0.2));

    await tester.pump(const Duration(milliseconds: 125));
    expect(fade().opacity.value, closeTo(0.5, 0.2));

    await tester.pump(const Duration(milliseconds: 125));
    expect(fade().opacity.value, closeTo(1, 0.2));

    // Повторная сверка времени звук не повторяет.
    now = now.add(const Duration(seconds: 3));
    timers.sync(now);
    await tester.pump();
    expect(timers.alerts, 1);
  });

  testWidgets('сброс прекращает мигание и возвращает непрозрачность 1.0',
      (tester) async {
    await pumpRow(tester, timer5);
    await tester.tap(find.byTooltip('Старт'));
    await tester.pump();
    now = now.add(const Duration(seconds: 5));
    timers.sync(now);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));

    await tester.tap(find.byTooltip('Сброс'));
    await tester.pump();

    final fade =
        tester.widget<FadeTransition>(inTimer(find.byType(FadeTransition)));
    expect(fade.opacity.value, 1);
    expect(find.text('00:00:05'), findsOneWidget); // установленное значение
    expect(find.byTooltip('Сброс'), findsNothing); // отсчёт не начат
  });

  testWidgets('выключенное свойство в строке ничего не рисует',
      (tester) async {
    await pumpRow(tester, const TaskTimerSettings());
    expect(find.byType(TimerTimeText), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.byTooltip('Старт'), findsNothing);
  });

  test('шрифт табло объявлен в pubspec, файл лежит в assets', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('family: ${AppAppearance.timerFontFamily}'));
    expect(
      pubspec,
      contains('asset: assets/fonts/RobotoMono-VariableFont_wght.ttf'),
    );
    expect(
      File('assets/fonts/RobotoMono-VariableFont_wght.ttf').existsSync(),
      isTrue,
    );
  });
}
