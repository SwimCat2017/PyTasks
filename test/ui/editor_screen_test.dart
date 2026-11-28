// Проверки логики редактора: срок, трёхпозиция вида, открытие,
// правка заголовка+текста одной операцией.

import 'dart:convert' show base64Decode;
import 'dart:math' as math;

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart'
    show AppDatabase, FieldCodes, Note;
import 'package:py_tasks2/core/db/note_repository.dart' show NoteRepository;
import 'package:py_tasks2/core/habit/habit_config.dart';
import 'package:py_tasks2/core/timer/task_timer.dart';
import 'package:py_tasks2/core/view/view_elements.dart'
    show ViewFieldCodes, viewOff;
import 'package:py_tasks2/core/view/task_default_action.dart';
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/ui/appearance.dart';
import 'package:py_tasks2/ui/common_controls.dart' show TriRow;
import 'package:py_tasks2/ui/editor_screen.dart';
import 'package:py_tasks2/ui/habit_block.dart';
import 'package:py_tasks2/ui/timer/task_timer_block.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late NoteRepository repo;
  late AppState appState;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    addTearDown(() =>
        driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);
    repo = container.read(noteRepositoryProvider);
    appState = container.read(appStateProvider.notifier);
    await appState.init();
  });

  /// Создать задачу И загрузить её в состояние (одной строкой).
  Future<Note> newTask(String title) async {
    final note = await repo.createNote(title: title);
    await appState.refresh();
    return note;
  }

  /// Строка задачи из состояния.
  UiTask rowOf(int id) =>
      appState.state.rows.where((r) => r.note.id == id).first;

  group('Срок', () {
    test('deadline пишется и читается', () async {
      final note = await newTask('X');
      await appState.setDeadline(note.id, DateTime(2025, 3, 5));
      expect(rowOf(note.id).attrs[FieldCodes.deadline],
          DateTime(2025, 3, 5).toIso8601String());
    });

    test('снятие срока — null', () async {
      final note = await newTask('X');
      await appState.setDeadline(note.id, DateTime(2025, 3, 5));
      await appState.setDeadline(note.id, null);
      expect(rowOf(note.id).attrs[FieldCodes.deadline], isNull);
    });

    test('срок отменяется Ctrl+Z', () async {
      final note = await newTask('X');
      await appState.setDeadline(note.id, DateTime(2025, 3, 5));
      await appState.undo();
      expect(rowOf(note.id).attrs[FieldCodes.deadline], isNull);
    });
  });

  group('Трёхпозиция вида', () {
    test('«скрыть» и «наследовать» через setViewOverride', () async {
      final note = await newTask('X');
      await appState.setViewOverride(
          note.id, ViewFieldCodes.showCheckbox, false);
      expect(rowOf(note.id).rowView.checkbox, false);

      await appState.setViewOverride(
          note.id, ViewFieldCodes.showCheckbox, null);
      expect(rowOf(note.id).rowView.checkbox, true);
    });

    test('трёхпозиция отменяется', () async {
      final note = await newTask('X');
      await appState.setViewOverride(
          note.id, ViewFieldCodes.showCheckbox, false);
      await appState.undo();
      expect(rowOf(note.id).rowView.checkbox, true);
    });
  });

  group('Разделы задачи в «Вид»', () {
    /// Редактор открывается ПОВЕРХ домашней страницы: кнопка «назад»
    /// штатно возвращает на неё (pop корневого маршрута не проверяем).
    Future<void> pumpEditor(WidgetTester tester, int noteId) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => EditorScreen(noteId: noteId),
                    ),
                  ),
                  child: const Text('открыть'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('открыть'));
      await tester.pumpAndSettle();
    }

    test('трёхпозиция раздела сохраняется и отменяется', () async {
      final note = await newTask('X');
      await appState.setViewOverride(
          note.id, ViewFieldCodes.showTimer, false);
      expect(rowOf(note.id).rowView.timer, false);

      await appState.setViewOverride(note.id, ViewFieldCodes.showTimer, null);
      expect(rowOf(note.id).rowView.timer, true);

      await appState.setViewOverride(
          note.id, ViewFieldCodes.showMedia, false);
      await appState.undo();
      expect(rowOf(note.id).rowView.media, true);
    });

    testWidgets('блок «Вид» перечисляет разделы задачи', (tester) async {
      final note = await newTask('X');
      await pumpEditor(tester, note.id);

      await tester.tap(find.byTooltip('Вид'));
      await tester.pumpAndSettle();

      for (final label in [
        'Рисунок',
        'Закреплено',
        'Медиа',
        'Календарь',
        'Таймер',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
    });

    testWidgets('«нет» на разделе сохраняется при выходе', (tester) async {
      final note = await newTask('X');
      await pumpEditor(tester, note.id);

      await tester.tap(find.byTooltip('Вид'));
      await tester.pumpAndSettle();

      final timerRow = find.widgetWithText(TriRow, 'Таймер');
      await tester.ensureVisible(timerRow);
      await tester.pumpAndSettle();
      final no = find.descendant(of: timerRow, matching: find.text('нет'));
      await tester.ensureVisible(no);
      await tester.pumpAndSettle();
      await tester.tap(no);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Назад (сохранить)'));
      await tester.pumpAndSettle();

      expect(rowOf(note.id).attrs[ViewFieldCodes.showTimer], viewOff);
      expect(rowOf(note.id).rowView.timer, false);
    });
  });

  group('Редактор', () {
    test('openEditor завершает инлайн-правку и запоминает задачу',
        () async {
      final note = await newTask('X');
      await appState.tapRow(note.id); // выделили
      await appState.tapRow(note.id); // правка
      await appState.openEditor(note.id);
      expect(appState.state.editingId, isNull);
      expect(appState.state.editorNoteId, note.id);
      appState.closeEditor();
      expect(appState.state.editorNoteId, isNull);
    });

    test('updateNoteFull: заголовок и текст одной операцией', () async {
      final note = await newTask('Старый');
      await appState.updateNoteFull(note.id,
          title: 'Новый', content: 'Текст');
      expect(rowOf(note.id).note.title, 'Новый');
      expect(rowOf(note.id).note.content, 'Текст');
      expect(appState.state.undoDepth, 2); // создание + одна правка
    });
  });

  group('Рисунок', () {
    /// Валидный PNG 1×1: превьюшка рисуется настоящим Image — декодер
    /// не ругается (мусорные байты уронили бы тест ошибкой кодека).
    final png1x1 = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhf'
      'DwAChwGA60e6kgAAAABJRU5ErkJggg==',
    );

    Future<void> pumpEditor(WidgetTester tester, int noteId) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(home: EditorScreen(noteId: noteId)),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('без рисунка — кнопка «Рисунок» в нижнем ряду',
        (tester) async {
      final note = await newTask('X');
      await pumpEditor(tester, note.id);
      expect(find.byTooltip('Рисунок'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
    });

    testWidgets('с рисунком — превьюшка, крестик в углу, без кнопки',
        (tester) async {
      final note = await newTask('X');
      await appState.setDrawing(note.id, 'сцена', png1x1);
      await pumpEditor(tester, note.id);
      await tester.pump(); // превьюшка приезжает из базы асинхронно

      expect(find.byType(Image), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsOneWidget);
      // Кнопки и подписи нет — вместо них превьюшка.
      expect(find.byTooltip('Рисунок'), findsNothing);
      expect(find.text('Рисунок'), findsNothing);
    });

    testWidgets('крестик удаляет рисунок', (tester) async {
      final note = await newTask('X');
      await appState.setDrawing(note.id, 'сцена', png1x1);
      await pumpEditor(tester, note.id);

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();

      // Рисунка нет — вернулась кнопка «Рисунок».
      expect(find.byTooltip('Рисунок'), findsOneWidget);
      expect(rowOf(note.id).attrs[FieldCodes.drawing], isNull);
    });

    testWidgets('скрепка сверху справа, удаление снизу справа',
        (tester) async {
      final note = await newTask('X');
      await appState.setDrawing(note.id, 'сцена', png1x1);
      await pumpEditor(tester, note.id);
      await tester.pump(); // превьюшка приезжает из базы асинхронно

      final image = tester.getRect(find.byType(Image));
      final pin = tester.getRect(find.byTooltip('Закрепить рисунок'));
      final remove = tester.getRect(find.byTooltip('удалить рисунок'));

      // Скрепка — верхняя половина, крестик — нижняя.
      expect(pin.center.dy, lessThan(image.center.dy));
      expect(remove.center.dy, greaterThan(image.center.dy));
      // Обе — у правого края.
      expect(pin.center.dx, greaterThan(image.center.dx));
      expect(remove.center.dx, greaterThan(image.center.dx));
    });

    testWidgets('скрепка рисунка: серая → чёрная под 45°, код 28',
        (tester) async {
      final note = await newTask('X');
      await appState.setDrawing(note.id, 'сцена', png1x1);
      await pumpEditor(tester, note.id);
      await tester.pump();

      Icon pinIcon() =>
          tester.widget<Icon>(find.byIcon(Icons.attach_file));
      double pinRotation() => _rotationOf(tester, pinIcon());

      expect(pinIcon().color, AppAppearance.pinIdle);
      expect(pinRotation(), 0);

      await tester.tap(find.byTooltip('Закрепить рисунок'));
      await tester.pumpAndSettle();

      expect(pinIcon().color, AppAppearance.accent);
      expect(pinRotation(), closeTo(AppAppearance.pinPinnedAngle, 1e-9));
      expect(rowOf(note.id).attrs[FieldCodes.drawingPinned], '1');

      // Повторный клик снимает состояние.
      await tester.tap(find.byTooltip('Открепить рисунок'));
      await tester.pumpAndSettle();
      expect(pinIcon().color, AppAppearance.pinIdle);
      expect(rowOf(note.id).attrs[FieldCodes.drawingPinned], isNull);
    });

    testWidgets('скрепка восстанавливается при повторном открытии задачи',
        (tester) async {
      final note = await newTask('X');
      await appState.setDrawing(note.id, 'сцена', png1x1);
      await appState.setDrawingPinned(note.id, true);

      await pumpEditor(tester, note.id);

      expect(find.byTooltip('Открепить рисунок'), findsOneWidget);
      final pin = tester.widget<Icon>(find.byIcon(Icons.attach_file));
      expect(pin.color, AppAppearance.accent);
      expect(
        _rotationOf(tester, pin),
        closeTo(AppAppearance.pinPinnedAngle, 1e-9),
      );
    });

    testWidgets('кнопка «Рисунок» → холст → выход сохраняет сцену',
        (tester) async {
      final note = await newTask('X');
      await pumpEditor(tester, note.id);

      await tester.tap(find.byTooltip('Рисунок'));
      await tester.pumpAndSettle();
      // Полный экран холста: подпись «Рисунок» — его (редактор под
      // ним offstage, файндер его текст не видит).
      expect(find.text('Рисунок'), findsOneWidget);

      await tester.tap(find.byTooltip('Вернуться к задаче (сохранить)'));
      await tester.pumpAndSettle();
      // Сохранение асинхронно после тапа — добиваем очереди и кадры.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      // Вернулись: кнопки нет — рисунок есть (сцена сохранилась).
      // Холст открывали и сразу вышли: штрихов нет, экспорт PNG
      // пустой сцены даёт null — превьюшки в кэше нет, заглушка
      // «открыть рисунок» — штатная деградация (см. setDrawing:
      // устаревшая превьюшка хуже отсутствующей). Превьюшка
      // с настоящим PNG — тестом «с рисунком — превьюшка…» выше.
      expect(find.byTooltip('Рисунок'), findsNothing);
      expect(find.text('открыть рисунок'), findsOneWidget);
      expect(rowOf(note.id).attrs[FieldCodes.drawing], isNotNull);
    });
  });

  group('Файлы', () {
    Future<void> pumpEditor(WidgetTester tester, int noteId) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(home: EditorScreen(noteId: noteId)),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('нижний ряд: «Медиа» и «Галерея» убраны, «Папка» осталась',
        (tester) async {
      final note = await newTask('X');
      await pumpEditor(tester, note.id);

      expect(find.byTooltip('Медиа'), findsNothing);
      expect(find.byTooltip('Галерея'), findsNothing);
      expect(find.byTooltip('Папка'), findsOneWidget);
    });

    testWidgets('выключение «Папки» стирает код 21 сразу', (tester) async {
      final note = await newTask('X');
      await appState.setExternalFolder(note.id, 'books');
      await pumpEditor(tester, note.id);
      expect(rowOf(note.id).attrs[FieldCodes.externalFolder], 'books');

      await tester.tap(find.byTooltip('Папка'));
      await tester.pumpAndSettle();

      expect(rowOf(note.id).attrs[FieldCodes.externalFolder], isNull);
      // Кнопка осталась на месте — блок просто скрыт.
      expect(find.byTooltip('Папка'), findsOneWidget);
    });

    testWidgets('выключенная «Папка» не включается при повторном входе',
        (tester) async {
      final note = await newTask('X');
      await appState.setExternalFolder(note.id, 'books');
      // Пути панелей (26/27) переживают выключение блока — раньше они
      // и включали признак «Папка» обратно при следующем входе.
      await appState.setFilePanelPath(note.id, 0, 'books/shelf1');
      await appState.setFilePanelPath(note.id, 1, 'books/shelf2');

      await pumpEditor(tester, note.id);
      expect(find.byTooltip('Файловый менеджер'), findsOneWidget);

      await tester.tap(find.byTooltip('Папка'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Файловый менеджер'), findsNothing);
      expect(rowOf(note.id).attrs[FieldCodes.filePanelLeft], isNull);
      expect(rowOf(note.id).attrs[FieldCodes.filePanelRight], isNull);

      // Полный повторный вход: старый редактор убираем из дерева.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await pumpEditor(tester, note.id);

      expect(find.byTooltip('Файловый менеджер'), findsNothing);
      expect(rowOf(note.id).attrs[FieldCodes.externalFolder], isNull);
    });
  });

  group('Таймер', () {
    /// Редактор открывается ПОВЕРХ домашней страницы: «Назад» штатно
    /// возвращает на неё (pop корневого маршрута не проверяем).
    Future<void> pumpEditor(WidgetTester tester, int noteId) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => EditorScreen(noteId: noteId),
                    ),
                  ),
                  child: const Text('открыть'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('открыть'));
      await tester.pumpAndSettle();
    }

    /// Поля HH/MM/SS именно таймера (в редакторе есть ещё заголовок
    /// и текст задачи).
    Finder timerFields() => find.descendant(
          of: find.byType(TaskTimerBlock),
          matching: find.byType(TextField),
        );

    testWidgets('кнопка «Таймер» в нижнем ряду включает блок',
        (tester) async {
      final note = await newTask('X');
      await pumpEditor(tester, note.id);

      expect(find.byTooltip('Таймер'), findsOneWidget);
      expect(find.byType(TaskTimerBlock), findsNothing);

      await tester.tap(find.byTooltip('Таймер'));
      await tester.pumpAndSettle();

      expect(find.byType(TaskTimerBlock), findsOneWidget);
      final settings = appState.taskTimerOf(note.id)!;
      expect(settings.enabled, isTrue);
      expect(settings.mode, TaskTimerMode.stopwatch);
      expect(settings.targetSeconds, 0);
    });

    testWidgets('выключение прячет блок и снимает признак включения',
        (tester) async {
      final note = await newTask('X');
      await appState.setTaskTimer(
        note.id,
        const TaskTimerSettings(enabled: true, mode: TaskTimerMode.timer),
      );
      await pumpEditor(tester, note.id);

      expect(find.byType(TaskTimerBlock), findsOneWidget);
      expect(find.text('Режим'), findsOneWidget);

      await tester.tap(find.byTooltip('Таймер'));
      await tester.pumpAndSettle();

      expect(find.byType(TaskTimerBlock), findsNothing);
      final settings = appState.taskTimerOf(note.id)!;
      expect(settings.enabled, isFalse);
      expect(settings.mode, TaskTimerMode.timer); // режим сохранился
    });

    testWidgets('ввод цифр без пуска сохраняется при выходе',
        (tester) async {
      final note = await newTask('X');
      await appState.setTaskTimer(
        note.id,
        const TaskTimerSettings(enabled: true, mode: TaskTimerMode.timer),
      );
      await pumpEditor(tester, note.id);
      expect(timerFields(), findsNWidgets(3));

      await tester.enterText(timerFields().at(2), '17');
      await tester.pump();
      // Отсчёт не запускаем — просто выходим из настроек задачи.
      await tester.tap(find.byTooltip('Назад (сохранить)'));
      await tester.pumpAndSettle();

      final settings = appState.taskTimerOf(note.id)!;
      expect(settings.enabled, isTrue);
      expect(settings.mode, TaskTimerMode.timer);
      expect(settings.targetSeconds, 17);
    });

    testWidgets('ввод цифр без пуска сохраняется при выключении свойства',
        (tester) async {
      final note = await newTask('X');
      await appState.setTaskTimer(
        note.id,
        const TaskTimerSettings(enabled: true, mode: TaskTimerMode.timer),
      );
      await pumpEditor(tester, note.id);

      await tester.enterText(timerFields().at(1), '3');
      await tester.pump();
      await tester.tap(find.byTooltip('Таймер'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Назад (сохранить)'));
      await tester.pumpAndSettle();

      final settings = appState.taskTimerOf(note.id)!;
      expect(settings.enabled, isFalse);
      expect(settings.targetSeconds, 3 * 60);
    });
  });

  group('Привычка', () {
    /// Редактор открывается ПОВЕРХ домашней страницы (как в группах
    /// «Таймер» и «Вид»): «Назад» возвращает на неё.
    Future<void> pumpEditor(WidgetTester tester, int noteId) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => EditorScreen(noteId: noteId),
                    ),
                  ),
                  child: const Text('открыть'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('открыть'));
      await tester.pumpAndSettle();
    }

    const config = HabitConfig(
      type: HabitType.boolean,
      freqNum: 1,
      freqDen: 1,
    );

    /// Задача с привычкой и длинным текстом: блок привычки уезжает ниже
    /// вьюпорта и ленивым ListView не строится — именно этот случай
    /// раньше стирал конфиг при выходе.
    Future<Note> habitTaskOffscreen() async {
      final note = await newTask('Привычка');
      await appState.updateNoteFull(
        note.id,
        title: 'Привычка',
        content: List.filled(80, 'строка текста').join('\n'),
      );
      await appState.setHabit(note.id, config);
      return note;
    }

    testWidgets('не пропадает, если правится другое свойство, а блок не построен',
        (tester) async {
      final note = await habitTaskOffscreen();
      await pumpEditor(tester, note.id);
      expect(find.byType(HabitBlock), findsNothing);

      await tester.tap(find.byTooltip('Таймер'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Назад (сохранить)'));
      await tester.pumpAndSettle();

      expect(rowOf(note.id).attrs[FieldCodes.habitConfig], isNotNull);
      expect(appState.habitOf(note.id), isNotNull);
    });

    testWidgets('выключил и снова включил — конфиг сохраняется',
        (tester) async {
      final note = await habitTaskOffscreen();
      await pumpEditor(tester, note.id);
      expect(find.byType(HabitBlock), findsNothing);

      await tester.tap(find.byTooltip('Привычка')); // выключили
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Привычка')); // снова включили
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Назад (сохранить)'));
      await tester.pumpAndSettle();

      expect(rowOf(note.id).attrs[FieldCodes.habitConfig], isNotNull);
    });

    testWidgets('явное выключение привычки по-прежнему удаляет конфиг',
        (tester) async {
      final note = await newTask('Привычка');
      await appState.setHabit(note.id, config);
      await pumpEditor(tester, note.id);

      await tester.tap(find.byTooltip('Привычка'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Назад (сохранить)'));
      await tester.pumpAndSettle();

      expect(rowOf(note.id).attrs[FieldCodes.habitConfig], isNull);
    });

    testWidgets('новая привычка создаётся дефолтной и без построенного блока',
        (tester) async {
      final note = await newTask('X');
      await appState.updateNoteFull(
        note.id,
        title: 'X',
        content: List.filled(80, 'строка текста').join('\n'),
      );
      await pumpEditor(tester, note.id);
      expect(find.byType(HabitBlock), findsNothing);

      await tester.tap(find.byTooltip('Привычка'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Назад (сохранить)'));
      await tester.pumpAndSettle();

      final saved = appState.habitOf(note.id);
      expect(saved, isNotNull);
      expect(saved!.type, HabitType.boolean);
      expect(saved.freqNum, 1);
      expect(saved.freqDen, 1);
    });
  });

  group('Действие по умолчанию', () {
    Future<void> pumpEditor(WidgetTester tester, int noteId) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(home: EditorScreen(noteId: noteId)),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// Блок «Вид» — последний в теле редактора: прокручиваем до низа,
    /// иначе строки могут ещё не построиться (ListView ленивый).
    Future<void> scrollBodyToBottom(WidgetTester tester) async {
      final scrollable = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      final position = tester.state<ScrollableState>(scrollable).position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
    }

    testWidgets('блок «Вид»: три варианта под переключателями',
        (tester) async {
      final note = await newTask('X');
      await pumpEditor(tester, note.id);

      await tester.tap(find.byTooltip('Вид'));
      await tester.pumpAndSettle();
      await scrollBodyToBottom(tester);

      expect(find.text('Действие по умолчанию'), findsOneWidget);
      expect(find.text('ничего'), findsOneWidget);
      expect(find.text('открыть первый закрепленный'), findsOneWidget);
      expect(find.text('запустить секундомер / таймер'), findsOneWidget);
    });

    testWidgets('выбор сохраняется при выходе (код 36)', (tester) async {
      final note = await newTask('X');
      await pumpEditor(tester, note.id);
      await tester.tap(find.byTooltip('Вид'));
      await tester.pumpAndSettle();
      await scrollBodyToBottom(tester);

      final open = find.text('открыть первый закрепленный');
      await tester.ensureVisible(open);
      await tester.pumpAndSettle();
      await tester.tap(open);
      await tester.pumpAndSettle();

      // Отмечен ровно один вариант — выбранный.
      final row = find.ancestor(of: open, matching: find.byType(Row)).first;
      expect(
        find.descendant(
          of: row,
          matching: find.byIcon(Icons.radio_button_checked),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Назад (сохранить)'));
      await tester.pumpAndSettle();

      expect(rowOf(note.id).attrs[FieldCodes.defaultAction], 'openPinned');
      expect(appState.defaultActionOf(note.id), TaskDefaultAction.openPinned);
    });

    testWidgets('выбор один: «ничего» стирает прежний', (tester) async {
      final note = await newTask('X');
      await appState.setDefaultAction(note.id, TaskDefaultAction.timer);
      await pumpEditor(tester, note.id);
      await tester.tap(find.byTooltip('Вид'));
      await tester.pumpAndSettle();
      await scrollBodyToBottom(tester);

      final none = find.text('ничего');
      await tester.ensureVisible(none);
      await tester.pumpAndSettle();
      await tester.tap(none);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Назад (сохранить)'));
      await tester.pumpAndSettle();

      expect(rowOf(note.id).attrs[FieldCodes.defaultAction], isNull);
      expect(appState.defaultActionOf(note.id), TaskDefaultAction.none);
    });

    testWidgets('сохранённый выбор отмечен при новом открытии',
        (tester) async {
      final note = await newTask('X');
      await appState.setDefaultAction(note.id, TaskDefaultAction.timer);
      await pumpEditor(tester, note.id);
      await tester.tap(find.byTooltip('Вид'));
      await tester.pumpAndSettle();
      await scrollBodyToBottom(tester);

      final timerRow = find
          .ancestor(
            of: find.text('запустить секундомер / таймер'),
            matching: find.byType(Row),
          )
          .first;
      await tester.ensureVisible(timerRow);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: timerRow,
          matching: find.byIcon(Icons.radio_button_checked),
        ),
        findsOneWidget,
      );
    });
  });
}

/// Угол поворота иконки: ближайший Transform-предок (скрепка
/// рисунка заворачивается в Transform.rotate, матрица — поворот вокруг Z).
double _rotationOf(WidgetTester tester, Icon icon) {
  final transform = tester.widget<Transform>(
    find
        .ancestor(
          of: find.byWidget(icon),
          matching: find.byType(Transform),
        )
        .first,
  );
  final m = transform.transform.storage;
  return math.atan2(m[1], m[0]);
}