// Проверки полного экрана рисунка: холст markdraw открывается с
// инструментами по умолчанию; выход стрелкой сохраняет сцену параметром
// заметки (код 22) — одним действием, отменяется Ctrl+Z.

import 'dart:convert' show base64Decode;

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markdraw/markdraw.dart' hide TextAlign;

import 'package:py_tasks2/core/db/app_database.dart'
    show AppDatabase, FieldCodes, Note;
import 'package:py_tasks2/core/db/note_repository.dart'
    show NoteRepository;
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/ui/drawing_screen.dart';
import 'package:py_tasks2/ui/drawing_tools.dart';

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
    addTearDown(
        () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);
    repo = container.read(noteRepositoryProvider);
    appState = container.read(appStateProvider.notifier);
    await appState.init();
  });

  Future<Note> newTask(String title) async {
    final note = await repo.createNote(title: title);
    await appState.refresh();
    return note;
  }

  Future<void> pumpDrawing(WidgetTester tester, Note note) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: DrawingScreen(noteId: note.id, initialContent: null),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('инструменты по умолчанию: без руки, рамки и лазера', () {
    // Порядок — как в drawing_tools.dart (порядок кнопок на панели):
    // select, фигуры, стрелки-линии, карандаш, подпись, ластик.
    expect(drawingDefaultTools, [
      ToolType.select,
      ToolType.rectangle,
      ToolType.diamond,
      ToolType.ellipse,
      ToolType.arrow,
      ToolType.line,
      ToolType.freedraw,
      ToolType.text,
      ToolType.eraser,
    ]);
  });

  testWidgets('холст открывается: markdraw и подпись', (tester) async {
    final note = await newTask('X');
    await pumpDrawing(tester, note);
    expect(find.byType(MarkdrawEditor), findsOneWidget);
    expect(find.text('Рисунок'), findsOneWidget);
  });

  testWidgets('выход стрелкой: сцена сохраняется и отменяется',
      (tester) async {
    final note = await newTask('X');
    await pumpDrawing(tester, note);

    await tester.tap(find.byTooltip('Вернуться к задаче (сохранить)'));
    await tester.pumpAndSettle();
    // Сохранение асинхронно после тапа — добиваем очереди и кадры.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    final attrs = await repo.attrsOf(note.id);
    expect(attrs[FieldCodes.drawing], isNotNull);
    // Создание задачи + сохранение рисунка = два действия.
    expect(container.read(appStateProvider).undoDepth, 2);

    await appState.undo();
    expect((await repo.attrsOf(note.id))[FieldCodes.drawing], isNull);
  });

  test('отмена и повтор рисунка убирают превьюшку из кэша', () async {
    // Валидный PNG 1×1 — как в editor_screen_test (мусорные байты
    // рисковали бы уронить сохранение, если стор что-то проверяет).
    final png1x1 = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhf'
      'DwAChwGA60e6kgAAAABJRU5ErkJggg==',
    );
    final note = await newTask('X');
    await appState.setDrawing(note.id, 'сцена', png1x1);
    final store = container.read(drawingPreviewStoreProvider);
    expect(await store.previewOf(note.uuid), isNotNull);

    // Отмена вернула «нет рисунка» — превьюшка из кэша ушла: сцена
    // откачена, а PNG был от новой версии, старых байтов больше нет.
    await appState.undo();
    expect((await repo.attrsOf(note.id))[FieldCodes.drawing], isNull);
    expect(await store.previewOf(note.uuid), isNull);

    // Повтор вернул сцену — превьюшки по-прежнему нет: она
    // производное, восстановит её выход с холста (шаг B2 — и сама).
    await appState.redo();
    expect((await repo.attrsOf(note.id))[FieldCodes.drawing], isNotNull);
    expect(await store.previewOf(note.uuid), isNull);
  });
}