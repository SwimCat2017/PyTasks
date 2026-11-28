// Проверки AppState: создание, тапы, правка, выполнение, сворачивание.
// Состояние гоняется через ProviderContainer поверх базы в памяти.

// hide: в drift есть свои isNull/isNotNull (для SQL-запросов) — прячем их,
// чтобы не спорили с проверялками expect из matcher.
import 'package:drift/drift.dart' hide isNull, isNotNull;

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Rect;

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/db/note_repository.dart';
import 'package:py_tasks2/core/debug_trace.dart'
    show TraceCategory, setTraceCategory;
import 'package:py_tasks2/core/view/visibility_filter.dart';
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/core/recurrence/rule.dart';
import 'package:py_tasks2/ui/create_location.dart'
    show CreateLocation, CreateMode;

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late AppState state;
  late NoteRepository repo;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    // Вернуть бдительность drift после проверки (мы её временно
    // приглушили в setUp ради двух in-memory баз).
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false,
    );
    repo = container.read(noteRepositoryProvider);
    state = container.read(appStateProvider.notifier);
    await state.init();
  });

  test('init на пустой базе: строк нет, глубины отмены нулевые', () {
    expect(state.state.rows, isEmpty);
    expect(state.state.undoDepth, 0);
  });

  test('создание без выделения: в корень, выделена и сразу в правке', () async {
    await state.createNote();
    final s = state.state;
    expect(s.rows.length, 1);
    expect(s.rows.first.depth, 0);
    expect(s.selectedId, s.rows.first.note.id);
    expect(s.editingId, s.selectedId);
  });

  test('создание при выделении вставляет сразу ниже выделенной', () async {
    await state.createNote();
    state.updateDraft('A');
    await state.commitEditing();
    await state.createNote();
    state.updateDraft('B');
    await state.commitEditing();

    final titles = state.state.rows.map((r) => r.note.title).toList();
    expect(titles, ['A', 'B']);
  });

  test('черновик и коммит переименовывают; отмена доступна', () async {
    await state.createNote();
    state.updateDraft('Новое имя');
    await state.commitEditing();

    final s = state.state;
    expect(s.rows.first.note.title, 'Новое имя');
    expect(s.editingId, isNull);
    expect(s.undoDepth, 2); // создание + правка
  });

  test('пустой черновик — не действие', () async {
    await state.createNote();
    state.updateDraft(''); // ничего не печатали
    await state.commitEditing();

    expect(state.state.rows.first.note.title, '');
    expect(state.state.undoDepth, 1); // только создание
  });

  test('первый тап выделяет, второй включает правку', () async {
    final note = await repo.createNote(title: 'А');
    await state.refresh();

    await state.tapRow(note.id);
    expect(state.state.selectedId, note.id);
    expect(state.state.editingId, isNull);

    await state.tapRow(note.id);
    expect(state.state.editingId, note.id);
  });

  test('чекбокс: выполнение и отмена', () async {
    final note = await repo.createNote(title: 'Y');
    await state.refresh();

    await state.toggleDone(note.id);
    expect((await repo.findByUuid(note.uuid))!.doneAt, isNotNull);

    await state.undo();
    expect((await repo.findByUuid(note.uuid))!.doneAt, isNull);
  });

  test('сворачивание прячет детей и отменяется', () async {
    final folder = await repo.createNote(title: 'Папка');
    await repo.createNote(parentId: folder.id, title: 'Ребёнок');
    await state.refresh();
    expect(state.state.rows.length, 2);

    await state.collapseToggle(folder.id);
    expect(state.state.rows.length, 1);

    await state.undo(); // сворачивание — в дневнике, отмена работает
    expect(state.state.rows.length, 2);
  });

  test(
    'completedVisibility: прячет завершённую, «показывать» — показывает',
    () async {
      final note = await repo.createNote(title: 'X');
      await state.refresh();
      await state.toggleDone(note.id);
      expect(state.state.rows.length, 1);

      await state.setVisibility(
        const VisibilitySettings(
          completedVisibility: CompletedVisibility.hideCompleted,
        ),
      );
      expect(state.state.rows, isEmpty);

      await state.setVisibility(
        const VisibilitySettings(
          completedVisibility: CompletedVisibility.showCompleted,
        ),
      );
      expect(state.state.rows.length, 1);
    },
  );

  test('hideLateCompleted: только что выполненная остаётся видимой', () async {
    final note = await repo.createNote(title: 'X');
    await state.refresh();
    await state.toggleDone(note.id);
    expect(state.state.rows.length, 1);

    // Порог по умолчанию — 5 секунд: задача выполнена только что,
    // значит остаётся в списке (границу — «ровно через порог скрыта» —
    // проверяет visibility_filter_test, там время передаётся явно).
    await state.setVisibility(
      const VisibilitySettings(
        completedVisibility: CompletedVisibility.hideLateCompleted,
      ),
    );
    expect(state.state.rows.length, 1);
  });

  group('Повторы: несколько правил на одну задачу', () {
    UiTask rowOf(int id) =>
        state.state.rows.where((r) => r.note.id == id).first;

    test('два правила сохраняются и читаются обратно', () async {
      final note = await repo.createNote(title: 'X');
      await state.refresh();
      const daily = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        n: 2,
      );
      const weekly = RecurrenceRule(
        type: RecurrenceType.weekly,
        mode: RecurrenceMode.everyN,
        days: [1, 3],
      );

      await state.setRecurrences(note.id, [daily, weekly]);

      final got = state.recurrencesOf(note.id);
      expect(got.length, 2);
      expect(got[0].n, 2);
      expect(got[1].days, [1, 3]);

      // В базе лежит JSON-массив (список), а не одиночный объект.
      final raw = rowOf(note.id).attrs[FieldCodes.recurrenceRule];
      expect(jsonDecode(raw!), isA<List<dynamic>>());
    });

    test('пустой список убирает повторение совсем', () async {
      final note = await repo.createNote(title: 'X');
      await state.refresh();
      const daily = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
      );

      await state.setRecurrences(note.id, [daily]);
      expect(rowOf(note.id).attrs[FieldCodes.recurrenceRule], isNotNull);

      await state.setRecurrences(note.id, const []);
      expect(rowOf(note.id).attrs[FieldCodes.recurrenceRule], isNull);
      expect(state.recurrencesOf(note.id), isEmpty);
    });

    test('сохранение повторов отменяется и повторяется', () async {
      final note = await repo.createNote(title: 'X');
      await state.refresh();
      const daily = RecurrenceRule(
        type: RecurrenceType.daily,
        mode: RecurrenceMode.everyN,
        n: 3,
      );

      await state.setRecurrences(note.id, [daily]);
      expect(state.recurrencesOf(note.id).length, 1);

      await state.undo();
      expect(state.recurrencesOf(note.id), isEmpty);

      await state.redo();
      expect(state.recurrencesOf(note.id).first.n, 3);
    });

    test(
      'выполнение: ближайший срок, галочка снята, ОДИН шаг отмены',
      () async {
        final note = await repo.createNote(title: 'R');
        await state.refresh();
        await state.setRecurrences(note.id, const [
          RecurrenceRule(
            type: RecurrenceType.daily,
            mode: RecurrenceMode.everyN,
          ),
          RecurrenceRule(
            type: RecurrenceType.monthly,
            mode: RecurrenceMode.dayNofM,
            days: [1],
            months: [7],
          ),
        ]);

        final now = DateTime.now();
        final tomorrow = DateTime(now.year, now.month, now.day + 1);
        final depthBefore = state.state.undoDepth;

        await state.toggleDoneWithRecurrence(note.id);

        final row = rowOf(note.id);
        expect(row.note.doneAt, isNull); // новый цикл
        expect(row.attrs[FieldCodes.deadline], tomorrow.toIso8601String());
        expect(state.recurrencesOf(note.id).first.doneCount, 1);
        expect(state.state.undoDepth, depthBefore + 1); // весь тап — один шаг

        await state.undo();
        final back = rowOf(note.id);
        expect(back.note.doneAt, isNull);
        expect(back.attrs[FieldCodes.deadline], isNull);
        expect(state.recurrencesOf(note.id).first.doneCount, 0);
      },
    );

    test('исчерпанное правило: выполнение оставляет галочку', () async {
      final note = await repo.createNote(title: 'R');
      await state.refresh();
      await state.setRecurrences(note.id, const [
        // «31 февраля» — дат нет вовсе.
        RecurrenceRule(
          type: RecurrenceType.yearly,
          mode: RecurrenceMode.dayOfMonth,
          days: [31],
          months: [2],
        ),
      ]);

      await state.toggleDoneWithRecurrence(note.id);

      expect(rowOf(note.id).note.doneAt, isNotNull); // последняя выполнена
    });

    test(
      'тап по выполненной (исчерпанной) снимает галочку, срок цел',
      () async {
        final note = await repo.createNote(title: 'R');
        await state.refresh();
        await state.setDeadline(note.id, DateTime(2025, 3, 5));
        await state.setRecurrences(note.id, const [
          RecurrenceRule(
            type: RecurrenceType.yearly,
            mode: RecurrenceMode.dayOfMonth,
            days: [31],
            months: [2],
          ),
        ]);
        await state.toggleDoneWithRecurrence(note.id); // выполнена, даты нет
        expect(rowOf(note.id).note.doneAt, isNotNull);

        await state.toggleDoneWithRecurrence(note.id); // снять галочку

        expect(rowOf(note.id).note.doneAt, isNull);
        expect(
          rowOf(note.id).attrs[FieldCodes.deadline],
          DateTime(2025, 3, 5).toIso8601String(), // срок не тронут
        );
      },
    );

    test('цикл родителя сбрасывает ветку: галочки сняты, сроки детей — '
        'после нового срока родителя', () async {
      final parent = await repo.createNote(title: 'P');
      await state.refresh();
      await state.setRecurrences(parent.id, const [
        RecurrenceRule(type: RecurrenceType.daily, mode: RecurrenceMode.everyN),
      ]);
      final c1 = await repo.createNote(parentId: parent.id, title: 'C1');
      final c2 = await repo.createNote(parentId: parent.id, title: 'C2');
      await state.refresh();
      await state.setRecurrences(c2.id, const [
        RecurrenceRule(
          type: RecurrenceType.monthly,
          mode: RecurrenceMode.dayNofM,
          days: [1],
          months: [7],
        ),
      ]);
      await state.toggleDone(c1.id);
      await state.toggleDone(c2.id);

      await state.toggleDoneWithRecurrence(parent.id);

      final now = DateTime.now();
      final tomorrow = DateTime(now.year, now.month, now.day + 1);

      final p = rowOf(parent.id);
      expect(p.note.doneAt, isNull);
      expect(p.attrs[FieldCodes.deadline], tomorrow.toIso8601String());

      // Ребёнок без правила: только галочка снята, срок не появился.
      final r1 = rowOf(c1.id);
      expect(r1.note.doneAt, isNull);
      expect(r1.attrs[FieldCodes.deadline], isNull);

      // Ребёнок с правилом: срок — 1 июля, но строго ПОСЛЕ родителя.
      final r2 = rowOf(c2.id);
      expect(r2.note.doneAt, isNull);
      var july = DateTime(now.year, 7, 1);
      if (!july.isAfter(tomorrow)) july = DateTime(now.year + 1, 7, 1);
      expect(DateTime.tryParse(r2.attrs[FieldCodes.deadline]!), july);

      // Один Ctrl+Z откатывает весь каскад.
      await state.undo();
      expect(rowOf(c1.id).note.doneAt, isNotNull);
      expect(rowOf(c2.id).note.doneAt, isNotNull);
      expect(rowOf(c2.id).attrs[FieldCodes.deadline], isNull);
      expect(rowOf(parent.id).attrs[FieldCodes.deadline], isNull);
    });

    test('выполнение двигает срок от даты срока, не от «сегодня»', () async {
      final note = await repo.createNote(title: 'R');
      await state.refresh();
      await state.setRecurrences(note.id, const [
        RecurrenceRule(
          type: RecurrenceType.monthly,
          mode: RecurrenceMode.dayNofM,
          days: [1], // 1-го числа каждого месяца
        ),
      ]);

      // Срок — 1-е СЛЕДУЮЩЕГО месяца (всегда в будущем).
      final now = DateTime.now();
      await state.setDeadline(note.id, DateTime(now.year, now.month + 1, 1));

      await state.toggleDoneWithRecurrence(note.id);

      // Следующий цикл — 1-е месяца ПОСЛЕ выполненного.
      expect(
        rowOf(note.id).attrs[FieldCodes.deadline],
        DateTime(now.year, now.month + 2, 1).toIso8601String(),
      );
      expect(rowOf(note.id).note.doneAt, isNull);
    });

    test(
      'перенастройка правила сбрасывает счётчик выполненных циклов',
      () async {
        final note = await repo.createNote(title: 'R');
        await state.refresh();
        await state.setRecurrences(note.id, const [
          RecurrenceRule(
            type: RecurrenceType.daily,
            mode: RecurrenceMode.everyN,
            end: RecurrenceEnd.after(1),
          ),
        ]);

        // Один цикл выполнен: счётчик 1, правило исчерпано —
        // галочка остаётся (последняя задача выполнена).
        await state.toggleDoneWithRecurrence(note.id);
        expect(rowOf(note.id).note.doneAt, isNotNull);
        expect(state.recurrencesOf(note.id).first.doneCount, 1);

        // Пользователь перенастраивает: редактор передаёт ТЕКУЩЕЕ
        // правило (со счётчиком) с новыми настройками.
        final current = state.recurrencesOf(note.id).first;
        await state.setRecurrences(note.id, [current]);

        // Счётчик обнулён — серия началась заново.
        expect(state.recurrencesOf(note.id).first.doneCount, 0);
      },
    );
  });

  // ── «Как ребёнка» (createChildNote) ──────────────────────────────────
  // Новая задача — последним ребёнком выделенной. Кнопка в нижней
  // панели главного экрана видна только при выделенной задаче без
  // правки; без выделения — не действие.

  test('createChildNote без выделения — не действие', () async {
    // Пустая база: ни строк, ни выделения.
    final depthBefore = state.state.undoDepth;
    await state.createChildNote();

    expect(state.state.rows, isEmpty);
    expect(state.state.undoDepth, depthBefore);
  });

  test(
    'createChildNote: новая задача — ребёнок выделенной, сразу в правке',
    () async {
      final parent = await repo.createNote(title: 'Папка');
      await state.refresh();
      await state.tapRow(parent.id); // первый тап — выделение (не правка)
      expect(state.state.selectedId, parent.id);
      expect(state.state.editingId, isNull);

      await state.createChildNote();

      final s = state.state;
      expect(s.rows.length, 2);
      final child = s.rows.firstWhere((r) => r.note.parentId == parent.id);
      expect(child.depth, 1); // на уровень глубже родителя
      expect(s.selectedId, child.note.id);
      expect(s.editingId, child.note.id); // сразу в правке
    },
  );

  test(
    'createChildNote от ребёнка создаёт внука (вложенность глубже)',
    () async {
      final root = await repo.createNote(title: 'Корень');
      final child = await repo.createNote(parentId: root.id, title: 'Ребёнок');
      await state.refresh();
      await state.tapRow(child.id);
      await state.createChildNote();

      final grand = state.state.rows.firstWhere(
        (r) => r.note.parentId == child.id,
      );
      expect(grand.depth, 2); // корень (0) → ребёнок (1) → внук (2)
      expect(state.state.editingId, grand.note.id);
    },
  );

  test('createChildNote отменяется одним Ctrl+Z', () async {
    // Родитель создаётся через state, а не через repo напрямую: только
    // так запись его создания подхватывается UndoManager.pull() ДО
    // createChildNote, и depthBefore ниже — реальная глубина стека.
    await state.createNote();
    state.updateDraft('Папка');
    await state.commitEditing();
    await state.tapBackground(); // снять выделение

    final parentId = state.state.rows.first.note.id;
    final depthBefore = state.state.undoDepth;

    await state.tapRow(parentId); // выделить родителя
    await state.createChildNote();

    expect(state.state.rows.length, 2);
    expect(state.state.undoDepth, depthBefore + 1); // ровно один шаг

    await state.undo();
    expect(state.state.rows.length, 1); // ребёнок убран целиком
    expect(state.state.rows.first.note.id, parentId);
  });

  // ── «Добавить список» (createNoteBatch) ──────────────────────────────
  // Несколько задач одной операцией. Один Ctrl+Z отменяет весь пакет.
  // Порядок в списке — как в тексте: первая строка = первая задача.

  test('createNoteBatch: пустой список — не действие', () async {
    final depthBefore = state.state.undoDepth;
    await state.createNoteBatch(titles: const []);

    expect(state.state.rows, isEmpty);
    expect(state.state.undoDepth, depthBefore);
  });

  test(
    'createNoteBatch создаёт задачи в порядке текста, ОДИН шаг отмены',
    () async {
      final depthBefore = state.state.undoDepth;
      await state.createNoteBatch(titles: const ['A', 'B', 'C']);

      final titles = state.state.rows.map((r) => r.note.title).toList();
      expect(titles, ['A', 'B', 'C']);
      // Первая выделена (без автоправки — фокус не выдёргиваем).
      expect(state.state.selectedId, state.state.rows.first.note.id);
      expect(state.state.editingId, isNull);
      // Все три задачи — одна группа undo.
      expect(state.state.undoDepth, depthBefore + 1);

      await state.undo();
      expect(state.state.rows, isEmpty);
    },
  );

  test('createNoteBatch с родителем кладёт все задачи внутрь', () async {
    final parent = await repo.createNote(title: 'Папка');
    await state.refresh();

    await state.createNoteBatch(titles: const ['A', 'B'], parentId: parent.id);

    final kids = state.state.rows
        .where((r) => r.note.parentId == parent.id)
        .toList();
    expect(kids.length, 2);
    expect(kids.map((r) => r.note.title).toList(), ['A', 'B']);
    // Обе — дети: глубина на 1 больше родителя (родитель 0).
    expect(kids[0].depth, 1);
    expect(kids[1].depth, 1);
  });

  test('createNoteBatch с position ставит пакет на нужное место', () async {
    // Готовим список: A, B, C (по одной через createNote).
    for (final t in ['A', 'B', 'C']) {
      await state.createNote();
      state.updateDraft(t);
      await state.commitEditing();
    }
    expect(state.state.rows.map((r) => r.note.title).toList(), ['A', 'B', 'C']);

    // Вставить пакет [X, Y] на позицию 1 (между A и B).
    await state.createNoteBatch(titles: const ['X', 'Y'], position: 1);

    expect(state.state.rows.map((r) => r.note.title).toList(), [
      'A',
      'X',
      'Y',
      'B',
      'C',
    ]);

    // Один Ctrl+Z — оба вставленных исчезли.
    await state.undo();
    expect(state.state.rows.map((r) => r.note.title).toList(), ['A', 'B', 'C']);
  });

  test(
    'createNoteBatch с afterTaskId ставит пакет СРАЗУ после якоря',
    () async {
      for (final t in ['A', 'B', 'C']) {
        await state.createNote();
        state.updateDraft(t);
        await state.commitEditing();
      }
      final bId = state.state.rows[1].note.id; // B

      await state.createNoteBatch(titles: const ['X', 'Y'], afterTaskId: bId);

      expect(state.state.rows.map((r) => r.note.title).toList(), [
        'A',
        'B',
        'X',
        'Y',
        'C',
      ]);
    },
  );

  test(
    'createNoteBatch с afterTaskId НЕ промахивается из-за скрытых',
    () async {
      // A, B, C — все в корне. Делаем A выполненной и скрываем выполненные.
      for (final t in ['A', 'B', 'C']) {
        await state.createNote();
        state.updateDraft(t);
        await state.commitEditing();
      }
      final aId = state.state.rows[0].note.id;
      await state.toggleDone(aId);
      await state.setVisibility(
        const VisibilitySettings(
          completedVisibility: CompletedVisibility.hideCompleted,
        ),
      );
      // ВИДИМЫМИ остались [B, C], но в базе A всё ещё на месте.
      expect(state.state.rows.map((r) => r.note.title).toList(), ['B', 'C']);

      final bId = state.state.rows[0].note.id;
      // «Ниже B» — должен встать МЕЖДУ B и C (в базе — между A/B и C).
      await state.createNoteBatch(titles: const ['X'], afterTaskId: bId);

      // В видимых: B, X, C (A скрыт).
      expect(state.state.rows.map((r) => r.note.title).toList(), [
        'B',
        'X',
        'C',
      ]);
    },
  );

  test(
    'saveBatchCreateLocation / loadBatchCreateLocation сохраняют выбор',
    () async {
      await state.createNote();
      state.updateDraft('Якорь');
      await state.commitEditing();
      final anchorId = state.state.rows.first.note.id;

      // Ничего не сохранено — null.
      expect(await state.loadBatchCreateLocation(), isNull);

      // Сохраняем «Детьми якоря».
      await state.saveBatchCreateLocation(
        CreateLocation(
          mode: CreateMode.asChild,
          anchorTaskId: anchorId,
          label: 'Детьми',
        ),
      );
      final loaded = await state.loadBatchCreateLocation();
      expect(loaded, isNotNull);
      expect(loaded!.mode, CreateMode.asChild);
      expect(loaded.anchorTaskId, anchorId);
    },
  );

  test('loadBatchCreateLocation: якорь удалён — отдаёт «В корень»', () async {
    await state.createNote();
    state.updateDraft('Якорь');
    await state.commitEditing();
    final anchorId = state.state.rows.first.note.id;
    await state.saveBatchCreateLocation(
      CreateLocation(
        mode: CreateMode.below,
        anchorTaskId: anchorId,
        label: 'Ниже',
      ),
    );

    // Удаляем якорь.
    await state.tapRow(anchorId);
    await state.deleteSelected();

    // Восстановленная локация — «В корень» (якоря нет).
    final loaded = await state.loadBatchCreateLocation();
    expect(loaded, isNotNull);
    expect(loaded!.mode, CreateMode.root);
    expect(loaded.anchorTaskId, isNull);
  });

  // ── Клавиатурная навигация по списку (Windows) ──────────────────────
  // Стрелки/Home/End двигают ВЫДЕЛЕНИЕ по видимым строкам, НЕ входя в
  // правку. Если идёт правка — методы бездействуют (в реальном UI
  // Action выключен, но метод должен быть безопасен и при прямом
  // вызове — тесты это и проверяют). Книги в state.rows не входят:
  // выделенная книга при шаге стрелкой снимается (см. в UI-тестах).

  group('Навигация по списку (moveSelection / selectFirstVisible / '
      'selectLastVisible)', () {
    /// Готовит список A, B, C в корне и снимает выделение.
    Future<List<int>> prepareABC() async {
      for (final t in ['A', 'B', 'C']) {
        await state.createNote();
        state.updateDraft(t);
        await state.commitEditing();
      }
      await state.tapBackground();
      return state.state.rows.map((r) => r.note.id).toList();
    }

    test('moveSelection вниз с пустого выделения — первая видимая', () async {
      final ids = await prepareABC();

      final moved = await state.moveSelection(1);

      expect(moved, isTrue);
      expect(state.state.selectedId, ids.first);
      expect(state.state.editingId, isNull); // в правку НЕ вошли
    });

    test(
      'moveSelection вверх с пустого выделения — последняя видимая',
      () async {
        final ids = await prepareABC();

        final moved = await state.moveSelection(-1);

        expect(moved, isTrue);
        expect(state.state.selectedId, ids.last);
      },
    );

    test('moveSelection вниз шагает по видимым строкам', () async {
      final ids = await prepareABC();
      await state.moveSelection(1); // A
      await state.moveSelection(1); // B

      expect(state.state.selectedId, ids[1]);

      await state.moveSelection(1); // C
      expect(state.state.selectedId, ids[2]);
    });

    test('moveSelection вверх шагает по видимым строкам', () async {
      final ids = await prepareABC();
      await state.selectLastVisible();
      await state.moveSelection(-1); // B

      expect(state.state.selectedId, ids[1]);

      await state.moveSelection(-1); // A
      expect(state.state.selectedId, ids[0]);
    });

    test(
      'moveSelection на последней вниз — остаёмся (не уходим в null)',
      () async {
        final ids = await prepareABC();
        await state.selectLastVisible();

        final moved = await state.moveSelection(1);

        expect(moved, isFalse);
        expect(state.state.selectedId, ids.last);
      },
    );

    test('moveSelection на первой вверх — остаёмся', () async {
      final ids = await prepareABC();
      await state.moveSelection(1); // A (первая)

      final moved = await state.moveSelection(-1);

      expect(moved, isFalse);
      expect(state.state.selectedId, ids.first);
    });

    test('moveSelection на пустом списке — false, выделения нет', () async {
      // База пуста.
      final moved = await state.moveSelection(1);
      expect(moved, isFalse);
      expect(state.state.selectedId, isNull);
    });

    test('moveSelection во время правки — не двигает и не коммитит', () async {
      final ids = await prepareABC();
      // Входим в правку B.
      await state.tapRow(ids[1]); // выделение
      await state.tapRow(ids[1]); // правка
      expect(state.state.editingId, ids[1]);
      state.updateDraft('B-правка');

      final moved = await state.moveSelection(1);

      expect(moved, isFalse);
      // Правка идёт, выделение и черновик не тронуты.
      expect(state.state.editingId, ids[1]);
      expect(state.state.selectedId, ids[1]);
    });

    test('selectFirstVisible выделяет первую видимую', () async {
      final ids = await prepareABC();
      await state.selectLastVisible(); // сдвинем с первой

      final moved = await state.selectFirstVisible();

      expect(moved, isTrue);
      expect(state.state.selectedId, ids.first);
    });

    test('selectLastVisible выделяет последнюю видимую', () async {
      final ids = await prepareABC();

      final moved = await state.selectLastVisible();

      expect(moved, isTrue);
      expect(state.state.selectedId, ids.last);
    });

    test(
      'selectFirstVisible/selectLastVisible на пустом списке — false',
      () async {
        expect(await state.selectFirstVisible(), isFalse);
        expect(await state.selectLastVisible(), isFalse);
        expect(state.state.selectedId, isNull);
      },
    );

    test('moveSelection при выделенной книге снимает книгу и берёт '
        'первую/последнюю задачу', () async {
      final ids = await prepareABC();
      // Имитируем выделение книги (AppState.tapBook).
      await state.tapBook('alias/book.txt');
      expect(state.state.selectedBook, 'alias/book.txt');
      expect(state.state.selectedId, isNull);

      await state.moveSelection(1); // вниз с книги — первая задача
      expect(state.state.selectedBook, isNull); // книга снята
      expect(state.state.selectedId, ids.first);

      // Повторно выделим книгу и сходим вверх.
      await state.tapBook('alias/book.txt');
      await state.moveSelection(-1); // вверх с книги — последняя задача
      expect(state.state.selectedBook, isNull);
      expect(state.state.selectedId, ids.last);
    });
  });

  // ── Страничная навигация и отмена правки (Windows) ──────────────────
  // PgUp/PgDown двигают выделение на «страницу» — на высоту видимой
  // области списка. Шаг считает home_screen по пикселям и зовёт
  // moveSelectionByPage. Здесь — юнит-уровень: сдвиг по индексам,
  // поведение у краёв и отмена правки.

  group('Страничная навигация (moveSelectionByPage)', () {
    /// Пять задач A..E в корне, выделение снято.
    Future<List<int>> prepareABCDE() async {
      for (final t in ['A', 'B', 'C', 'D', 'E']) {
        await state.createNote();
        state.updateDraft(t);
        await state.commitEditing();
      }
      await state.tapBackground();
      return state.state.rows.map((r) => r.note.id).toList();
    }

    test('вниз с пустого выделения — первая', () async {
      final ids = await prepareABCDE();
      final moved = await state.moveSelectionByPage(down: true);
      expect(moved, isTrue);
      expect(state.state.selectedId, ids.first);
    });

    test('вверх с пустого выделения — последняя', () async {
      final ids = await prepareABCDE();
      final moved = await state.moveSelectionByPage(down: false);
      expect(moved, isTrue);
      expect(state.state.selectedId, ids.last);
    });

    test('вниз шагает дальше одной строки (страница > 1)', () async {
      final ids = await prepareABCDE();
      await state.moveSelection(1); // A
      final moved = await state.moveSelectionByPage(down: true);
      expect(moved, isTrue);
      final idx = ids.indexOf(state.state.selectedId!);
      expect(idx, greaterThan(1)); // не B (1), а дальше
    });

    test('вниз меньше страницы до конца — встаём на последнюю', () async {
      final ids = await prepareABCDE();
      // Ставим выделение на D (индекс 3): до конца одна строка,
      // страница (5) не влезает.
      await state.selectLastVisible();
      await state.moveSelection(-1); // D
      expect(state.state.selectedId, ids[3]);

      final moved = await state.moveSelectionByPage(down: true);
      expect(moved, isTrue); // не «отказ» — доехали до конца
      expect(state.state.selectedId, ids.last);
    });

    test('вверх меньше страницы до начала — встаём на первую', () async {
      final ids = await prepareABCDE();
      await state.moveSelection(1); // A
      await state.moveSelection(1); // B (индекс 1): до начала одна строка

      final moved = await state.moveSelectionByPage(down: false);
      expect(moved, isTrue);
      expect(state.state.selectedId, ids.first);
    });

    test('на последней вниз — уже некуда, false', () async {
      final ids = await prepareABCDE();
      await state.selectLastVisible();
      final moved = await state.moveSelectionByPage(down: true);
      expect(moved, isFalse);
      expect(state.state.selectedId, ids.last);
    });

    test('на первой вверх — уже некуда, false', () async {
      final ids = await prepareABCDE();
      await state.selectFirstVisible();
      final moved = await state.moveSelectionByPage(down: false);
      expect(moved, isFalse);
      expect(state.state.selectedId, ids.first);
    });

    test('в правке — не двигает', () async {
      final ids = await prepareABCDE();
      await state.tapRow(ids[1]);
      await state.tapRow(ids[1]); // правка B
      expect(state.state.editingId, ids[1]);

      final moved = await state.moveSelectionByPage(down: true);
      expect(moved, isFalse);
      expect(state.state.selectedId, ids[1]);
      expect(state.state.editingId, ids[1]);
    });

    test('при выделенной книге снимает книгу и берёт крайнюю', () async {
      final ids = await prepareABCDE();
      await state.tapBook('alias/book.txt');
      final moved = await state.moveSelectionByPage(down: true);
      expect(moved, isTrue);
      expect(state.state.selectedBook, isNull);
      expect(state.state.selectedId, ids.first);
    });
  });

  group('cancelEditing — Esc в правке', () {
    test('возвращает исходный заголовок и выходит из правки', () async {
      await state.createNote();
      state.updateDraft('Исходный');
      await state.commitEditing();

      final id = state.state.rows.first.note.id;
      await state.tapRow(id);
      await state.tapRow(id); // правка
      expect(state.state.editingId, id);
      state.updateDraft('Изменённый');

      final cancelled = await state.cancelEditing();

      expect(cancelled, isTrue);
      expect(state.state.editingId, isNull);
      expect(state.state.rows.first.note.title, 'Исходный');
    });

    test('cancelEditing вне правки — не действие', () async {
      await state.createNote();
      state.updateDraft('A');
      await state.commitEditing();
      final depthBefore = state.state.undoDepth;

      final cancelled = await state.cancelEditing();

      expect(cancelled, isFalse);
      expect(state.state.undoDepth, depthBefore);
    });
  });

  // ── Команды над выделенной строкой (F2-клавиши) ─────────────────────
  // Alt+Shift+↑/↓ — сдвиг среди братьев; ←/→ — свернуть/развернуть.
  // F2 (открытие редактора) — это UI, покрыт в home_screen_test.

  group('moveSelectedSibling (Alt+Shift+↑/↓)', () {
    Future<List<int>> prepareABC() async {
      for (final t in ['A', 'B', 'C']) {
        await state.createNote();
        state.updateDraft(t);
        await state.commitEditing();
      }
      await state.tapBackground();
      return state.state.rows.map((r) => r.note.id).toList();
    }

    test('вверх сдвигает среди братьев', () async {
      final ids = await prepareABC();
      await state.tapRow(ids[1]); // B
      expect(state.state.rows.map((r) => r.note.title).toList(), ['A', 'B', 'C']);

      final moved = await state.moveSelectedSibling(-1);

      expect(moved, isTrue);
      expect(state.state.rows.map((r) => r.note.title).toList(), ['B', 'A', 'C']);
      expect(state.state.selectedId, ids[1]); // выделение осталось на B
    });

    test('вниз сдвигает среди братьев', () async {
      await prepareABC();
      final bId = state.state.rows[1].note.id;
      await state.tapRow(bId);

      final moved = await state.moveSelectedSibling(1);

      expect(moved, isTrue);
      expect(state.state.rows.map((r) => r.note.title).toList(), ['A', 'C', 'B']);
      expect(state.state.selectedId, bId);
    });

    test('на первом вверх — false, порядок не меняется', () async {
      final ids = await prepareABC();
      await state.tapRow(ids.first);

      final moved = await state.moveSelectedSibling(-1);

      expect(moved, isFalse);
      expect(state.state.rows.map((r) => r.note.title).toList(), ['A', 'B', 'C']);
    });

    test('на последнем вниз — false', () async {
      final ids = await prepareABC();
      await state.tapRow(ids.last);

      final moved = await state.moveSelectedSibling(1);

      expect(moved, isFalse);
    });

    test('без выделения — false, не действие', () async {
      await prepareABC();
      await state.tapBackground();
      final depthBefore = state.state.undoDepth;

      final moved = await state.moveSelectedSibling(1);

      expect(moved, isFalse);
      expect(state.state.undoDepth, depthBefore);
    });

    test('один Ctrl+Z возвращает порядок', () async {
      final ids = await prepareABC();
      await state.tapRow(ids[1]); // B
      await state.moveSelectedSibling(-1);
      expect(state.state.rows.map((r) => r.note.title).toList(), ['B', 'A', 'C']);

      await state.undo();
      expect(state.state.rows.map((r) => r.note.title).toList(), ['A', 'B', 'C']);
    });

    test('сдвигает только среди братьев своего уровня (не через родителя)',
        () async {
      // Корень A с детьми A1, A2; корень B.
      final a = await repo.createNote(title: 'A');
      await repo.createNote(parentId: a.id, title: 'A1');
      final a2 = await repo.createNote(parentId: a.id, title: 'A2');
      await repo.createNote(title: 'B');
      await state.refresh();
      await state.tapRow(a2.id);

      final moved = await state.moveSelectedSibling(-1);

      expect(moved, isTrue);
      // Дети A переставились между собой; корень B не двинулся.
      final titles = state.state.rows.map((r) => r.note.title).toList();
      expect(titles, ['A', 'A2', 'A1', 'B']);
    });

    test('регрессия: B с развёрнутым братом A с одним ребёнком — ОДНО '
        'нажатие вверх ставит B перед A', () async {
      // Воспроизводит сценарий пользователя: A и B — корневые братья,
      // у A один ребёнок A1, A развёрнута, выделен B. После ОДНОГО
      // moveSelectedSibling(-1) порядок должен стать [B, A, A1] —
      // B перепрыгивает всё поддерево A, а не «на место A1».
      final a = await repo.createNote(title: 'A');
      await repo.createNote(parentId: a.id, title: 'A1');
      final b = await repo.createNote(title: 'B');
      await state.refresh();
      // Стартовый порядок: A, A1, B.
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['A', 'A1', 'B'],
      );
      await state.tapRow(b.id);

      final moved = await state.moveSelectedSibling(-1);

      expect(moved, isTrue);
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['B', 'A', 'A1'],
      );
    });

    test('регрессия: прыгает через СКРЫТОГО брата (выполнен) за ОДНО '
        'нажатие', () async {
      // Сценарий пользователя: A, B, C — братья в корне. B — выполнен
      // и скрыт настройкой «скрывать выполненные». Выделен C. Одно
      // нажатие Alt+Shift+↑ должно поставить C перед A (визуально
      // перепрыгнуть A), а не «встать после A», потому что B не виден.
      final a = await repo.createNote(title: 'A');
      final b = await repo.createNote(title: 'B');
      final c = await repo.createNote(title: 'C');
      await state.refresh();
      await state.toggleDone(b.id); // B выполнен
      await state.setVisibility(
        const VisibilitySettings(
          completedVisibility: CompletedVisibility.hideCompleted,
        ),
      );
      // Видимы: A, C. Выделяем C.
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['A', 'C'],
      );
      await state.tapRow(c.id);

      final moved = await state.moveSelectedSibling(-1);

      expect(moved, isTrue);
      // C перепрыгнул A и встал перед ним; B остаётся скрытым.
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['C', 'A'],
      );
      // В базе порядок: C, A, B (B остался после A).
      final all = await repo.childrenOf(null);
      expect(all.map((n) => n.title).toList(), ['C', 'A', 'B']);
    });

    test('шаг по видимым при НЕСКОЛЬКИХ скрытых братьях между ними',
        () async {
      // A, X1, B, X2, C. X1, X2 — выполнены и скрыты. Видимы: A, B, C.
      // Выделен C. Одно нажатие ↑ — C перед B (перепрыгнуть B, а не
      // встать после X2). Второе нажатие — C перед A.
      final a = await repo.createNote(title: 'A');
      final x1 = await repo.createNote(title: 'X1');
      final b = await repo.createNote(title: 'B');
      final x2 = await repo.createNote(title: 'X2');
      final c = await repo.createNote(title: 'C');
      await state.refresh();
      await state.toggleDone(x1.id);
      await state.toggleDone(x2.id);
      await state.setVisibility(
        const VisibilitySettings(
          completedVisibility: CompletedVisibility.hideCompleted,
        ),
      );
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['A', 'B', 'C'],
      );
      await state.tapRow(c.id);

      await state.moveSelectedSibling(-1);
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['A', 'C', 'B'],
      );

      await state.moveSelectedSibling(-1);
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['C', 'A', 'B'],
      );
    });

    test('вниз: прыгает через скрытого брата за ОДНО нажатие', () async {
      final a = await repo.createNote(title: 'A');
      final x = await repo.createNote(title: 'X');
      final c = await repo.createNote(title: 'C');
      await state.refresh();
      await state.toggleDone(x.id);
      await state.setVisibility(
        const VisibilitySettings(
          completedVisibility: CompletedVisibility.hideCompleted,
        ),
      );
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['A', 'C'],
      );
      await state.tapRow(a.id);

      final moved = await state.moveSelectedSibling(1);

      expect(moved, isTrue);
      // A перепрыгнул C и встал после него; X остаётся скрытым.
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['C', 'A'],
      );
      final all = await repo.childrenOf(null);
      expect(all.map((n) => n.title).toList(), ['X', 'C', 'A']);
    });

    test('вверх/вниз по видимым не выходят за край', () async {
      final a = await repo.createNote(title: 'A');
      final x = await repo.createNote(title: 'X');
      final c = await repo.createNote(title: 'C');
      await state.refresh();
      await state.toggleDone(x.id);
      await state.setVisibility(
        const VisibilitySettings(
          completedVisibility: CompletedVisibility.hideCompleted,
        ),
      );
      // Видимы: A, C. На A вверх — false (A первый видимый).
      await state.tapRow(a.id);
      expect(await state.moveSelectedSibling(-1), isFalse);
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['A', 'C'],
      );
      // На C вниз — false (C последний видимый).
      await state.tapRow(c.id);
      expect(await state.moveSelectedSibling(1), isFalse);
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['A', 'C'],
      );
    });
  });

  group('setCollapsedSelected (←/→)', () {
    test('→ разворачивает, ← сворачивает задачу с детьми', () async {
      final parent = await repo.createNote(title: 'Папка');
      await repo.createNote(parentId: parent.id, title: 'Ребёнок');
      await state.refresh();
      // Свернём, чтобы проверить разворот.
      await state.collapseToggle(parent.id);
      expect(state.state.rows.length, 1); // ребёнок скрыт
      // Выделяем родителя: collapseToggle выделение не ставит, а
      // setCollapsedSelected без выделения — false. Один tapRow при
      // пустом selectedId — это выделение (не правка): editingId
      // остаётся null, setCollapsedSelected работает.
      await state.tapRow(parent.id);
      expect(state.state.editingId, isNull); // именно выделение

      final expanded = await state.setCollapsedSelected(false);
      expect(expanded, isTrue);
      expect(state.state.rows.length, 2); // ребёнок виден

      // После разворота выделение на родителе (refresh сохранил его).
      final collapsed = await state.setCollapsedSelected(true);
      expect(collapsed, isTrue);
      expect(state.state.rows.length, 1);
    });

    test('уже в нужном состоянии — false, не действие', () async {
      final parent = await repo.createNote(title: 'Папка');
      await repo.createNote(parentId: parent.id, title: 'Ребёнок');
      await state.refresh();
      await state.tapRow(parent.id);

      // Сейчас развёрнута — сворачивать true, но вызов «развернуть»
      // ничего не меняет.
      final noop = await state.setCollapsedSelected(false);
      expect(noop, isFalse);
    });

    test('без реальных детей — false (внешняя папка больше не считается)',
        () async {
      // Согласовано 2026-11-20: виртуальных строк внешней папки в
      // списке больше нет, сворачивать папку без реальных детей
      // нечего.
      final note = await repo.createNote(title: 'Одиночка');
      await state.refresh();
      await state.tapRow(note.id);

      expect(await state.setCollapsedSelected(true), isFalse);
      expect(await state.setCollapsedSelected(false), isFalse);
    });

    test('без выделения — false', () async {
      final parent = await repo.createNote(title: 'Папка');
      await repo.createNote(parentId: parent.id, title: 'Ребёнок');
      await state.refresh();
      await state.tapBackground();

      expect(await state.setCollapsedSelected(true), isFalse);
    });
  });

  // ── Уровень вложенности (Alt+Shift+→ / Alt+Shift+←) ──────────────────
  // → — последним ребёнком брата сверху (свёрнутый брат разворачивается).
  // ← — следующим братом родителя; в корне — некуда.

  group('indentSelected (Alt+Shift+→)', () {
    test('становится последним ребёнком брата сверху', () async {
      final a = await repo.createNote(title: 'A');
      final b = await repo.createNote(title: 'B');
      final c = await repo.createNote(title: 'C');
      await state.refresh();
      await state.tapRow(b.id);

      final moved = await state.indentSelected();

      expect(moved, isTrue);
      // B — ребёнок A; порядок: A, B, C.
      final aRow = state.state.rows.firstWhere(
        (r) => r.note.id == a.id,
      );
      final bRow = state.state.rows.firstWhere(
        (r) => r.note.id == b.id,
      );
      final cRow = state.state.rows.firstWhere(
        (r) => r.note.id == c.id,
      );
      expect(bRow.note.parentId, a.id);
      expect(aRow.depth, 0);
      expect(bRow.depth, 1);
      expect(cRow.depth, 0);
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['A', 'B', 'C'],
      );
    });

    test('у первого брата — false (нет брата сверху)', () async {
      final a = await repo.createNote(title: 'A');
      await repo.createNote(title: 'B');
      await state.refresh();
      await state.tapRow(a.id);

      final moved = await state.indentSelected();

      expect(moved, isFalse);
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['A', 'B'],
      );
    });

    test('свёрнутый брат сверху разворачивается', () async {
      final a = await repo.createNote(title: 'A');
      final a1 = await repo.createNote(parentId: a.id, title: 'A1');
      final b = await repo.createNote(title: 'B');
      await state.refresh();
      // Свернём A — B не видит A1, но A виден.
      await state.collapseToggle(a.id);
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['A', 'B'],
      );
      await state.tapRow(b.id);

      final moved = await state.indentSelected();

      expect(moved, isTrue);
      // A развёрнут, B — последний ребёнок A: порядок A, A1, B.
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['A', 'A1', 'B'],
      );
      final bRow = state.state.rows.firstWhere((r) => r.note.id == b.id);
      expect(bRow.note.parentId, a.id);
      expect(a1.id, isNot(bRow.note.id));
    });

    test('один Ctrl+Z отменяет перенос и разворот брата', () async {
      final a = await repo.createNote(title: 'A');
      await repo.createNote(parentId: a.id, title: 'A1');
      final b = await repo.createNote(title: 'B');
      await state.refresh();
      await state.collapseToggle(a.id);
      await state.tapRow(b.id);

      await state.indentSelected();
      await state.undo();

      // B снова в корне, A свёрнут (как было).
      final bRow = state.state.rows.firstWhere((r) => r.note.id == b.id);
      expect(bRow.note.parentId, isNull);
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['A', 'B'],
      );
    });
  });

  group('outdentSelected (Alt+Shift+←)', () {
    test('становится следующим братом родителя', () async {
      final p = await repo.createNote(title: 'P');
      final x = await repo.createNote(parentId: p.id, title: 'X');
      final y = await repo.createNote(parentId: p.id, title: 'Y');
      await state.refresh();
      await state.tapRow(x.id);

      final moved = await state.outdentSelected();

      expect(moved, isTrue);
      // X — в корне, сразу после P; Y остаётся ребёнком P.
      final xRow = state.state.rows.firstWhere((r) => r.note.id == x.id);
      expect(xRow.note.parentId, isNull);
      // В дереве: P (корень) → Y (его ребёнок), затем X (корень,
      // следующий брат P). Дети P всегда идут после P, поэтому X
      // визуально оказывается ПОСЛЕ Y — это и есть «следующий брат
      // родителя»: X на уровне P, сразу за его поддеревом.
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['P', 'Y', 'X'],
      );
      final depths = {
        for (final r in state.state.rows) r.note.title: r.depth,
      };
      expect(depths['P'], 0);
      expect(depths['X'], 0);
      expect(depths['Y'], 1);
    });

    test('в корне — false (родителя нет)', () async {
      final a = await repo.createNote(title: 'A');
      await state.refresh();
      await state.tapRow(a.id);

      final moved = await state.outdentSelected();

      expect(moved, isFalse);
    });

    test('без выделения — false', () async {
      await repo.createNote(title: 'A');
      await state.refresh();
      await state.tapBackground();

      expect(await state.outdentSelected(), isFalse);
    });

    test('один Ctrl+Z возвращает в родителя', () async {
      final p = await repo.createNote(title: 'P');
      final x = await repo.createNote(parentId: p.id, title: 'X');
      await state.refresh();
      await state.tapRow(x.id);

      await state.outdentSelected();
      await state.undo();

      final xRow = state.state.rows.firstWhere((r) => r.note.id == x.id);
      expect(xRow.note.parentId, p.id);
    });
  });

  // ── Выделение после удаления (deleteSelected) ────────────────────────
  // Правило (согласовано): видимый брат снизу → видимый брат сверху →
  // родитель → никуда. Одна и та же логика работает и для иконки
  // «Удалить задачу», и для клавиши Delete (оба входа — deleteSelected).

  group('deleteSelected — выделение после удаления', () {
    /// Готовит список A, B, C в корне; возвращает их id по порядку.
    Future<List<int>> prepareABC() async {
      for (final t in ['A', 'B', 'C']) {
        await state.createNote();
        state.updateDraft(t);
        await state.commitEditing();
      }
      return state.state.rows.map((r) => r.note.id).toList();
    }

    test('удалён средний — выделен брат снизу', () async {
      final ids = await prepareABC();
      await state.tapRow(ids[1]); // B

      await state.deleteSelected();

      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['A', 'C'],
      );
      // Брат снизу — C, а не A (снизу приоритетнее).
      expect(state.state.selectedId, ids[2]);
    });

    test('удалён последний — выделен брат сверху', () async {
      final ids = await prepareABC();
      await state.tapRow(ids[2]); // C

      await state.deleteSelected();

      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['A', 'B'],
      );
      expect(state.state.selectedId, ids[1]); // B
    });

    test('удалён единственный ребёнок — выделен родитель', () async {
      final parent = await repo.createNote(title: 'P');
      final child = await repo.createNote(parentId: parent.id, title: 'X');
      await state.refresh();
      await state.tapRow(child.id);

      await state.deleteSelected();

      expect(state.state.rows.map((r) => r.note.title).toList(), ['P']);
      expect(state.state.selectedId, parent.id);
    });

    test('удалён ребёнок среди нескольких — выделен следующий брат, '
        'а не родитель', () async {
      final parent = await repo.createNote(title: 'P');
      final c1 = await repo.createNote(parentId: parent.id, title: 'C1');
      final c2 = await repo.createNote(parentId: parent.id, title: 'C2');
      await state.refresh();
      await state.tapRow(c1.id);

      await state.deleteSelected();

      expect(state.state.rows.map((r) => r.note.title).toList(), ['P', 'C2']);
      expect(state.state.selectedId, c2.id); // брат, не P
    });

    test('удалена единственная задача — выделения нет', () async {
      await state.createNote();
      state.updateDraft('Одна');
      await state.commitEditing();
      final onlyId = state.state.rows.first.note.id;
      await state.tapRow(onlyId);

      await state.deleteSelected();

      expect(state.state.rows, isEmpty);
      expect(state.state.selectedId, isNull);
    });

    test('брат снизу приоритетнее брата сверху', () async {
      final ids = await prepareABC();
      await state.tapRow(ids[1]); // B, есть и A (сверху), и C (снизу)

      await state.deleteSelected();

      expect(state.state.selectedId, ids[2]); // именно C
    });
  });

  group('перетаскивание — логи категории drag', () {
    /// A, B, C в корне; прямоугольники строк — по 40 px в контентных
    /// координатах превью.
    Future<List<Rect>> prepareRows() async {
      for (final t in ['A', 'B', 'C']) {
        await state.createNote();
        state.updateDraft(t);
        await state.commitEditing();
      }
      return [
        for (var i = 0; i < state.state.rows.length; i++)
          Rect.fromLTWH(0, i * 40.0, 300, 40),
      ];
    }

    /// Прогнать драг (A вниз, курсор над третьей строкой) и вернуть
    /// напечатанные строки.
    Future<List<String>> runDrag({required bool category}) async {
      setTraceCategory(TraceCategory.drag, on: category);
      addTearDown(() => setTraceCategory(TraceCategory.drag, on: false));
      final rects = await prepareRows();

      final lines = <String>[];
      await runZoned(
        () async {
          state.startDrag(0, 10);
          state.updateDrag(100, 10, rects);
          await state.commitDrag();
        },
        zoneSpecification: ZoneSpecification(
          print: (self, parent, zone, line) => lines.add(line),
        ),
      );
      return lines;
    }

    /// Поля строки: всё после «tag |».
    String fields(String line) => line.substring(line.indexOf('|') + 2);

    test('категория выключена — ни одной строки', () async {
      final lines = await runDrag(category: false);
      expect(lines, isEmpty);
    });

    test('включена — start/preview/drop/commit, поля превью = поля drop', () async {
      final lines = await runDrag(category: true);

      expect(lines.where((l) => l.contains('drag:start |')), hasLength(1));
      expect(lines.where((l) => l.contains('drag:preview |')), hasLength(1));
      expect(lines.where((l) => l.contains('drag:drop |')), hasLength(1));
      expect(lines.where((l) => l.contains('drag:commit |')), hasLength(1));

      final preview = lines.singleWhere((l) => l.contains('drag:preview |'));
      final drop = lines.singleWhere((l) => l.contains('drag:drop |'));
      // У превью сверху добавка shown (что реально показано) — без неё
      // набор полей и значения совпадают построчно.
      expect(
        fields(preview).replaceAll(RegExp(r' shown=\d+$'), ''),
        fields(drop),
      );
      expect(fields(preview), contains('dy=100.0'));
      expect(fields(preview), contains('rest=['));

      final commit = lines.singleWhere((l) => l.contains('drag:commit |'));
      expect(fields(commit), contains('parent=-'));
      expect(fields(commit), contains('position=2'));
      expect(fields(commit), contains('applied=true'));
    });

    test('скрытый (выполненный) брат не сдвигает дроп: B вниз за C '
        'встаёт за C, а не возвращается на место', () async {
      // Дети корня: A, B, C. A выполнена и скрыта режимом «скрывать
      // сразу»: индикатор её не видит, а позиция в базе считается с ней —
      // именно здесь задача «уезжала» выше индикатора.
      final parent = await repo.createNote(title: 'P');
      final a = await repo.createNote(parentId: parent.id, title: 'A');
      final b = await repo.createNote(parentId: parent.id, title: 'B');
      final c = await repo.createNote(parentId: parent.id, title: 'C');
      // Заметки созданы в обход состояния — сначала перечитываем дерево,
      // иначе toggleDoneWithRecurrence не найдёт строку и A не выполнится.
      await state.refresh();
      await state.toggleDoneWithRecurrence(a.id);
      await state.setCompletedVisibility(CompletedVisibility.hideCompleted);
      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['P', 'B', 'C'],
      );

      final rects = [
        for (var i = 0; i < state.state.rows.length; i++)
          Rect.fromLTWH(0, i * 40.0, 300, 40),
      ];
      state.startDrag(1, 10); // B
      state.updateDrag(100, 10, rects); // нижняя половина C
      // Индикатор показывает B после C — позиция в базе та же: 2.
      expect(state.state.dragPlan?.position, 2);
      expect(state.state.dragPlan?.parentId, parent.id);
      await state.commitDrag();

      expect(
        state.state.rows.map((r) => r.note.title).toList(),
        ['P', 'C', 'B'],
      );
      final order = await repo.childrenOf(parent.id);
      expect(order.map((n) => n.title).toList(), ['A', 'C', 'B']);
      expect(b.id, order.last.id);
      expect(c.id, order[1].id);
    });
  });
}
