// Проверки секции «Таймер» в настройках задачи: режимы, инлайн-поля
// HH/MM/SS, клампы, пуск/сброс, сброс состояния при смене режима.

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/timer/task_timer.dart';
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/state/task_timers.dart';
import 'package:py_tasks2/ui/common_controls.dart';
import 'package:py_tasks2/ui/timer/task_timer_block.dart';

/// Харнесс как в редакторе: блок получает СВЕЖИЕ настройки из состояния
/// после каждой записи (сам редактор пересобирается через ref.watch).
class _BlockHarness extends ConsumerWidget {
  const _BlockHarness(this.noteId);

  final int noteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appStateProvider);
    final settings =
        ref.read(appStateProvider.notifier).taskTimerOf(noteId) ??
        const TaskTimerSettings(enabled: true);
    return TaskTimerBlock(noteId: noteId, settings: settings);
  }
}

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late AppState appState;
  late DateTime now;
  late int noteId;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 1, 1, 12);
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        // Тикер выключен: тест сам двигает время, кадры не «пляшут».
        taskTimerAutoTickProvider.overrideWithValue(false),
        taskTimerNowProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false,
    );
    appState = container.read(appStateProvider.notifier);
    await appState.init();

    await appState.createNote();
    appState.updateDraft('Задача');
    await appState.commitEditing();
    noteId = appState.state.rows.first.note.id;
  });

  tearDown(() async {
    await db.close();
  });

  /// Кадры без pumpAndSettle: в полях мигает курсор, анимации не затихают.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> pumpBlock(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: _BlockHarness(noteId),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  TaskTimerRuntime? runtime() =>
      container.read(taskTimersProvider)[noteId];

  group('Режимы', () {
    testWidgets('секундомер по умолчанию: табло, без полей ввода',
        (tester) async {
      await appState.setTaskTimer(
        noteId,
        const TaskTimerSettings(enabled: true),
      );
      await pumpBlock(tester);

      expect(find.widgetWithText(SegmentChip, 'Секундомер'), findsOneWidget);
      expect(find.widgetWithText(SegmentChip, 'Таймер'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('00:00:00'), findsOneWidget);
    });

    testWidgets('переключение на таймер показывает поля HH : MM : SS',
        (tester) async {
      await appState.setTaskTimer(
        noteId,
        const TaskTimerSettings(enabled: true),
      );
      await pumpBlock(tester);

      await tester.tap(find.widgetWithText(SegmentChip, 'Таймер'));
      await settle(tester);

      expect(appState.taskTimerOf(noteId)!.mode, TaskTimerMode.timer);
      expect(find.byType(TextField), findsNWidgets(3));
      expect(runtime()!.mode, TaskTimerMode.timer);
      expect(runtime()!.started, isFalse);
    });

    testWidgets('смена режима сохраняет набранное значение без пуска',
        (tester) async {
      await appState.setTaskTimer(
        noteId,
        const TaskTimerSettings(
          enabled: true,
          mode: TaskTimerMode.timer,
        ),
      );
      await pumpBlock(tester);

      await tester.enterText(find.byType(TextField).at(2), '7');
      await tester.tap(find.widgetWithText(SegmentChip, 'Секундомер'));
      await settle(tester);

      final settings = appState.taskTimerOf(noteId)!;
      expect(settings.mode, TaskTimerMode.stopwatch);
      expect(settings.targetSeconds, 7);
      expect(runtime()!.mode, TaskTimerMode.stopwatch);
      expect(runtime()!.targetSeconds, 7);
      expect(runtime()!.started, isFalse);
    });
  });

  group('Поля и пуск', () {
    testWidgets('старт из полей сохраняет значение и запускает отсчёт',
        (tester) async {
      await appState.setTaskTimer(
        noteId,
        const TaskTimerSettings(
          enabled: true,
          mode: TaskTimerMode.timer,
        ),
      );
      await pumpBlock(tester);
      expect(find.byType(TextField), findsNWidgets(3));

      await tester.enterText(find.byType(TextField).at(2), '5');
      await tester.tap(find.byTooltip('Старт'));
      await settle(tester);

      expect(appState.taskTimerOf(noteId)!.targetSeconds, 5);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('00:00:05'), findsOneWidget);
      expect(runtime()!.running, isTrue);
      expect(find.byTooltip('Пауза'), findsOneWidget);
      expect(find.byTooltip('Сброс'), findsOneWidget);
    });

    testWidgets('минуты и секунды клампятся до 59', (tester) async {
      await appState.setTaskTimer(
        noteId,
        const TaskTimerSettings(
          enabled: true,
          mode: TaskTimerMode.timer,
        ),
      );
      await pumpBlock(tester);

      await tester.enterText(find.byType(TextField).at(1), '99');
      await tester.enterText(find.byType(TextField).at(2), '99');
      await tester.tap(find.byTooltip('Старт'));
      await settle(tester);

      expect(appState.taskTimerOf(noteId)!.targetSeconds, 59 * 60 + 59);
      expect(find.text('00:59:59'), findsOneWidget);
    });

    testWidgets('сброс возвращает поля с установленным значением',
        (tester) async {
      await appState.setTaskTimer(
        noteId,
        const TaskTimerSettings(
          enabled: true,
          mode: TaskTimerMode.timer,
          targetSeconds: 65,
        ),
      );
      await pumpBlock(tester);
      expect(find.byType(TextField), findsNWidgets(3));

      await tester.tap(find.byTooltip('Старт'));
      await settle(tester);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('00:01:05'), findsOneWidget);

      await tester.tap(find.byTooltip('Сброс'));
      await settle(tester);

      expect(find.byType(TextField), findsNWidgets(3));
      final hours = tester.widget<TextField>(find.byType(TextField).at(0));
      final minutes = tester.widget<TextField>(find.byType(TextField).at(1));
      final seconds = tester.widget<TextField>(find.byType(TextField).at(2));
      expect(hours.controller!.text, '00');
      expect(minutes.controller!.text, '01');
      expect(seconds.controller!.text, '05');
      expect(runtime()!.started, isFalse);
    });
  });

  group('Состояние', () {
    testWidgets('смена режима сбрасывает идущий отсчёт', (tester) async {
      await appState.setTaskTimer(
        noteId,
        const TaskTimerSettings(
          enabled: true,
          mode: TaskTimerMode.timer,
          targetSeconds: 30,
        ),
      );
      await pumpBlock(tester);

      await tester.tap(find.byTooltip('Старт'));
      await settle(tester);
      expect(runtime()!.running, isTrue);

      now = now.add(const Duration(seconds: 5));
      container.read(taskTimersProvider.notifier).sync(now);
      await tester.pump();
      expect(find.text('00:00:25'), findsOneWidget);

      await tester.tap(find.widgetWithText(SegmentChip, 'Секундомер'));
      await settle(tester);

      expect(runtime()!.mode, TaskTimerMode.stopwatch);
      expect(runtime()!.running, isFalse);
      expect(runtime()!.elapsedMs, 0);
      expect(find.text('00:00:00'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });
  });

  group('Размер шрифта', () {
    testWidgets('системный масштаб не раздувает поля таймера: ровно 20 sp',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await appState.setTaskTimer(
        noteId,
        const TaskTimerSettings(
          enabled: true,
          mode: TaskTimerMode.timer,
        ),
      );
      await pumpBlock(tester);

      expect(find.byType(TextField), findsNWidgets(3));
      final scaler = MediaQuery.textScalerOf(
        tester.element(find.byType(TextField).first),
      );
      expect(scaler.scale(10), 10);
    });
  });
}
