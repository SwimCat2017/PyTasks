// Проверки планировщика v6.1: дроп на строку под курсором, сторона —
// половина строки (верх → перед прицелом, низ → после его ветки);
// глубина — сдвигом ОТ ТОЧКИ ВЗЯТИЯ; невалидная глубина → ближайшая
// валидная.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart' show Note;
import 'package:py_tasks2/core/view/view_resolver.dart' show RowView;
import 'package:py_tasks2/state/app_state.dart' show UiTask;
import 'package:py_tasks2/ui/drop_planner.dart';

void main() {
  final dt = DateTime(2024, 1, 1);

  UiTask t(
    int id,
    int depth, {
    int? parent,
    String title = 't',
    String sortKey = 'V',
  }) => UiTask(
    note: Note(
      id: id,
      uuid: Uint8List(16),
      parentId: parent,
      sortKey: sortKey,
      title: title,
      content: '',
      createdAt: dt,
      updatedAt: dt,
      deletedAt: null,
      doneAt: null,
      version: 1,
    ),
    depth: depth,
    attrs: const {},
    rowView: const RowView(
      checkbox: true,
      deadline: true,
      progress: true,
      title: true,
      previewLines: -1,
      note: true,
      drawing: true,
      pinned: true,
      media: true,
      calendar: true,
      timer: true,
    ),
    hasChildren: false,
  );

  // 1(0) 2(0) 3(1,род.2) 4(2,род.3) 5(2,род.3) 6(3,род.5) 7(0)
  final tree = [
    t(1, 0, sortKey: 'V', title: '1'),
    t(2, 0, sortKey: 'W', title: '2'),
    t(3, 1, parent: 2, sortKey: 'V', title: '3'),
    t(4, 2, parent: 3, sortKey: 'V', title: '4'),
    t(5, 2, parent: 3, sortKey: 'W', title: '5'),
    t(6, 3, parent: 5, sortKey: 'V', title: '6'),
    t(7, 0, sortKey: 'X', title: '7'),
  ];

  final indent = 24.0;

  // Порядок ВСЕХ живых братьев. В этом дереве скрытых нет, поэтому
  // видимые строки и порядок братьев совпадают — ожидания прежних
  // проверок не меняются.
  final order = siblingOrderOf(tree.map((r) => r.note));

  /// Тащим [draggedId]; прицел — строка превью [overId] (null = ниже
  /// всех); [below] — курсор в НИЖНЕЙ половине строки прицела (true →
  /// вставка после её ветки, false → перед ней); [ownRow] — курсор на
  /// своей строке; [dx] — горизонтальный сдвиг ОТ ТОЧКИ ВЗЯТИЯ
  /// (0 = уровень не менять; indent = один уровень).
  DropPlan run({
    required int draggedId,
    int? overId,
    bool below = true,
    bool ownRow = false,
    double dx = 0,
  }) {
    final di = tree.indexWhere((r) => r.note.id == draggedId);
    final dragged = tree[di];
    var span = 1;
    for (var i = di + 1; i < tree.length; i++) {
      if (tree[i].depth > dragged.depth) {
        span++;
      } else {
        break;
      }
    }
    final rest = <UiTask>[...tree]..removeRange(di, di + span);

    final int anchor;
    if (ownRow) {
      anchor = di; // свой слот в rest
    } else if (overId == null) {
      anchor = rest.length - 1; // ниже всех: последняя строка
    } else {
      anchor = rest.indexWhere((r) => r.note.id == overId);
    }

    return planDrop(
      rest: rest,
      dragged: dragged,
      anchorIndex: anchor,
      ownRow: ownRow,
      anchorLowerHalf: ownRow ? false : (overId == null || below),
      delta: dx,
      grabDepth: dragged.depth,
      indent: indent,
      draggedSpan: span,
      order: order,
    );
  }

  // ── Обмены: «на строку», без сдвига ────────────────────────────────────

  test('2 → на 1 (была выше), сдвиг 0: обмен', () {
    final p = run(draggedId: 2, overId: 1, below: false);
    expect(p.draggedIndex, 0);
    expect(p.rows[0].note.id, 2);
    expect(p.rows[1].note.id, 1);
    expect(p.rows[2].note.id, 7);
    expect(p.parentId, isNull);
    expect(p.into, isFalse);
  });

  test('2 → на 1 (была выше), сдвиг +96: ТОЖЕ обмен', () {
    final p = run(draggedId: 2, overId: 1, below: false, dx: 96);
    expect(p.draggedIndex, 0);
    expect(p.rows[0].note.id, 2);
    expect(p.parentId, isNull);
  });

  test('2 → на 7 (ниже), сдвиг 0: обмен', () {
    final p = run(draggedId: 2, overId: 7, below: true);
    expect(p.draggedIndex, 2);
    expect(p.rows[0].note.id, 1);
    expect(p.rows[1].note.id, 7);
    expect(p.rows[2].note.id, 2);
    expect(p.parentId, isNull);
    expect(p.position, 2);
  });

  test('2 → на 7 (ниже), сдвиг +24: ребёнок 7', () {
    final p = run(draggedId: 2, overId: 7, below: true, dx: 24);
    expect(p.rows[2].note.id, 2);
    expect(p.rows[2].depth, 1);
    expect(p.parentId, 7);
    expect(p.into, isTrue);
  });

  test('1 → на 2 (ниже), сдвиг 0: обмен (2span наверх, 1 перед 7)', () {
    final p = run(draggedId: 1, overId: 2, below: true);
    expect(p.draggedIndex, 5);
    expect(p.rows[0].note.id, 2);
    expect(p.rows[4].note.id, 6);
    expect(p.rows[5].note.id, 1);
    expect(p.rows[6].note.id, 7);
    expect(p.parentId, isNull);
    expect(p.position, 1);
  });

  // ── Точка вставки: верхняя половина = перед, нижняя = после ветки ───────

  test('1 → на 3 (ниже), сдвиг 0: уровень прицела, ребёнок 2', () {
    final p = run(draggedId: 1, overId: 3, below: true);
    expect(p.draggedIndex, 5);
    expect(p.rows[5].note.id, 1);
    expect(p.rows[5].depth, 1);
    expect(p.parentId, 2);
    expect(p.position, 1);
  });

  test('1 → на 3 (ниже), сдвиг +24: ребёнок 3 (после всей ветки 3)', () {
    final p = run(draggedId: 1, overId: 3, below: true, dx: 24);
    expect(p.draggedIndex, 5);
    expect(p.rows[5].depth, 2);
    expect(p.parentId, 3);
    expect(p.position, 2);
  });

  test('1 → на 3 (выше), сдвиг 0: перед 3, ребёнок 2', () {
    final p = run(draggedId: 1, overId: 3, below: false);
    expect(p.draggedIndex, 1);
    expect(p.rows[1].note.id, 1);
    expect(p.rows[1].depth, 1);
    expect(p.rows[2].note.id, 3);
    expect(p.parentId, 2);
  });

  // ── Промежутки между соседями: сторона — половина прицела ──────────────

  test('7 → на 4: верхняя половина — между 3 и 4', () {
    final p = run(draggedId: 7, overId: 4, below: false);
    expect(p.draggedIndex, 3);
    expect(p.rows[3].note.id, 7);
    expect(p.rows[4].note.id, 4);
    expect(p.rows[4].depth, 2);
    expect(p.parentId, 3);
    expect(p.position, 0);
  });

  test('7 → на 4: нижняя половина — между 4 и 5', () {
    final p = run(draggedId: 7, overId: 4, below: true);
    expect(p.draggedIndex, 4);
    expect(p.rows[3].note.id, 4);
    expect(p.rows[4].note.id, 7);
    expect(p.rows[5].note.id, 5);
    expect(p.rows[4].depth, 2);
    expect(p.parentId, 3);
    expect(p.position, 1);
  });

  test('4 → на 5: верхняя половина — исходная позиция', () {
    final p = run(draggedId: 4, overId: 5, below: false);
    expect(p.draggedIndex, 3);
    expect(p.rows[3].note.id, 4);
    expect(p.rows[4].note.id, 5);
    expect(p.parentId, 3);
    expect(p.position, 0);
  });

  test('4 → на 5: нижняя половина — после ветки 5', () {
    final p = run(draggedId: 4, overId: 5, below: true);
    expect(p.draggedIndex, 5);
    expect(p.rows[4].note.id, 6);
    expect(p.rows[5].note.id, 4);
    expect(p.parentId, 3);
    expect(p.position, 1);
  });

  // ── Своя строка: сдвиг = уровни от глубины взятия ──────────────────────

  test('5 → своя строка, сдвиг 0: на месте', () {
    final p = run(draggedId: 5, ownRow: true);
    expect(p.draggedIndex, 4);
    expect(p.rows[4].note.id, 5);
    expect(p.rows[4].depth, 2);
    expect(p.parentId, 3);
    expect(p.position, 1);
  });

  test('5 → своя строка, сдвиг +24: ребёнок 4', () {
    final p = run(draggedId: 5, ownRow: true, dx: 24);
    expect(p.rows[4].note.id, 5);
    expect(p.rows[4].depth, 3);
    expect(p.parentId, 4);
    expect(p.into, isTrue);
  });

  test('5 → своя строка, сдвиг −24: сосед 3, ниже 4 (6 при 5)', () {
    final p = run(draggedId: 5, ownRow: true, dx: -24);
    expect(p.draggedIndex, 4);
    expect(p.rows[3].note.id, 4);
    expect(p.rows[4].note.id, 5);
    expect(p.rows[4].depth, 1);
    expect(p.parentId, 2);
    expect(p.position, 1);
  });

  test('5 → своя строка, сдвиг −48: корень', () {
    final p = run(draggedId: 5, ownRow: true, dx: -48);
    expect(p.rows[4].note.id, 5);
    expect(p.rows[4].depth, 0);
    expect(p.parentId, isNull);
  });

  test('2 → своя строка, сдвиг 0: на месте', () {
    final p = run(draggedId: 2, ownRow: true);
    expect(p.draggedIndex, 1);
    expect(p.rows[1].note.id, 2);
    expect(p.rows[1].depth, 0);
    expect(p.parentId, isNull);
  });

  test('2 → своя строка, сдвиг +24: ребёнок 1', () {
    final p = run(draggedId: 2, ownRow: true, dx: 24);
    expect(p.rows[1].note.id, 2);
    expect(p.rows[1].depth, 1);
    expect(p.parentId, 1);
    expect(p.into, isTrue);
  });

  test('2 → своя строка, сдвиг −24: на месте (выше корня нельзя)', () {
    final p = run(draggedId: 2, ownRow: true, dx: -24);
    expect(p.draggedIndex, 1);
    expect(p.rows[1].depth, 0);
    expect(p.parentId, isNull);
  });

  test('6 → своя строка, сдвиг −24: ребёнок 3 после 5', () {
    final p = run(draggedId: 6, ownRow: true, dx: -24);
    expect(p.rows[5].note.id, 6);
    expect(p.rows[5].depth, 2);
    expect(p.parentId, 3);
    expect(p.position, 2);
  });

  test('6 → своя строка, сдвиг −48: ребёнок 2', () {
    final p = run(draggedId: 6, ownRow: true, dx: -48);
    expect(p.rows[5].note.id, 6);
    expect(p.rows[5].depth, 1);
    expect(p.parentId, 2);
    expect(p.position, 1);
  });

  test('6 → своя строка, сдвиг −72: корень', () {
    final p = run(draggedId: 6, ownRow: true, dx: -72);
    expect(p.rows[5].note.id, 6);
    expect(p.rows[5].depth, 0);
    expect(p.parentId, isNull);
    expect(p.position, 2);
  });

  test('6 → своя строка, сдвиг 0: на месте (ребёнок 5)', () {
    final p = run(draggedId: 6, ownRow: true);
    expect(p.rows[5].note.id, 6);
    expect(p.rows[5].depth, 3);
    expect(p.parentId, 5);
  });

  test('6 → своя строка, сдвиг +24: на месте (уже в самой глубине)', () {
    final p = run(draggedId: 6, ownRow: true, dx: 24);
    expect(p.rows[5].depth, 3);
    expect(p.parentId, 5);
  });

  test('7 → своя строка, сдвиг +24: ребёнок 2 (после ветки 3)', () {
    final p = run(draggedId: 7, ownRow: true, dx: 24);
    expect(p.rows[6].note.id, 7);
    expect(p.rows[6].depth, 1);
    expect(p.parentId, 2);
    expect(p.position, 1);
  });

  test('7 → своя строка, сдвиг +48: ребёнок 3', () {
    final p = run(draggedId: 7, ownRow: true, dx: 48);
    expect(p.rows[6].depth, 2);
    expect(p.parentId, 3);
    expect(p.position, 2);
  });

  test('7 → своя строка, сдвиг +72: ребёнок 5', () {
    final p = run(draggedId: 7, ownRow: true, dx: 72);
    expect(p.rows[6].depth, 3);
    expect(p.parentId, 5);
    expect(p.position, 1);
  });

  test('7 → своя строка, сдвиг +96 и дальше: предел — ребёнок 6', () {
    final p = run(draggedId: 7, ownRow: true, dx: 96);
    expect(p.rows[6].depth, 4);
    expect(p.parentId, 6);
    expect(p.into, isTrue);

    final far = run(draggedId: 7, ownRow: true, dx: 240);
    expect(far.rows[6].depth, 4);
    expect(far.parentId, 6);
  });

  // ── Прицел на чужую строку: ближайшая валидная к желаемой ──────────────

  test('7 → на 5 (выше), сдвиг 0: под 4', () {
    final p = run(draggedId: 7, overId: 5, below: false);
    expect(p.draggedIndex, 4);
    expect(p.rows[3].note.id, 4);
    expect(p.rows[4].note.id, 7);
    expect(p.rows[4].depth, 2);
    expect(p.rows[5].note.id, 5);
    expect(p.parentId, 3);
    expect(p.position, 1);
  });

  test('7 → на 5 (выше), сдвиг −24: ВСЁ РАВНО под 4 (не прыгать вправо)',
      () {
    final p = run(draggedId: 7, overId: 5, below: false, dx: -24);
    expect(p.rows[4].note.id, 7);
    expect(p.rows[4].depth, 2);
    expect(p.parentId, 3);
  });

  test('7 → на 5 (выше), сдвиг +24: ребёнок 4', () {
    final p = run(draggedId: 7, overId: 5, below: false, dx: 24);
    expect(p.draggedIndex, 4);
    expect(p.rows[4].note.id, 7);
    expect(p.rows[4].depth, 3);
    expect(p.rows[5].note.id, 5);
    expect(p.parentId, 4);
    expect(p.into, isTrue);
  });

  test('7 → на 5 (выше), сдвиг +48 и больше: предел — ребёнок 4', () {
    final p = run(draggedId: 7, overId: 5, below: false, dx: 48);
    expect(p.rows[4].depth, 3);
    expect(p.parentId, 4);

    final far = run(draggedId: 7, overId: 5, below: false, dx: 96);
    expect(far.rows[4].depth, 3);
    expect(far.parentId, 4);
  });

  test('5 → на 4 (выше), сдвиг 0: обмен', () {
    final p = run(draggedId: 5, overId: 4, below: false);
    expect(p.draggedIndex, 3);
    expect(p.rows[3].note.id, 5);
    expect(p.rows[4].note.id, 4);
    expect(p.rows[5].note.id, 7);
    expect(p.parentId, 3);
    expect(p.position, 0);
    expect(p.subtreeRows, 2);
  });

  test('5 → на 4 (ниже): своя позиция (после ветки 4 = как было)', () {
    final p = run(draggedId: 5, overId: 4, below: true);
    expect(p.draggedIndex, 4);
    expect(p.rows[3].note.id, 4);
    expect(p.rows[4].note.id, 5);
    expect(p.rows[4].depth, 2);
    expect(p.parentId, 3);
  });

  test('6 → на 4 (выше), сдвиг −24: ребёнок 3 перед 4', () {
    final p = run(draggedId: 6, overId: 4, below: false, dx: -24);
    expect(p.parentId, 3);
    expect(p.rows[3].note.id, 6);
    expect(p.rows[3].depth, 2);
    expect(p.rows[4].note.id, 4);
  });

  test('6 → на 4 (выше), сдвиг −48: то же прилипание', () {
    final p = run(draggedId: 6, overId: 4, below: false, dx: -48);
    expect(p.parentId, 3);
    expect(p.rows[3].note.id, 6);
  });

  test('7 → на 6 (выше), сдвиг 0: ребёнок 5 перед 6', () {
    final p = run(draggedId: 7, overId: 6, below: false);
    expect(p.parentId, 5);
    expect(p.rows[5].note.id, 7);
    expect(p.rows[5].depth, 3);
    expect(p.rows[6].note.id, 6);
  });

  test('6 → на 7 (ниже), сдвиг 0: корень после 7', () {
    final p = run(draggedId: 6, overId: 7, below: true);
    expect(p.draggedIndex, 6);
    expect(p.rows[5].note.id, 7);
    expect(p.rows[6].note.id, 6);
    expect(p.rows[6].depth, 0);
    expect(p.parentId, isNull);
  });

  // ── Ниже всех (гэп) ────────────────────────────────────────────────────

  test('1 → ниже всех, сдвиг 0: в конец, в корне', () {
    final p = run(draggedId: 1, overId: null);
    expect(p.draggedIndex, 6);
    expect(p.rows.last.note.id, 1);
    expect(p.rows.last.depth, 0);
    expect(p.parentId, isNull);
    expect(p.position, 2);
  });

  test('1 → ниже всех, сдвиг +24: ребёнок 7', () {
    final p = run(draggedId: 1, overId: null, dx: 24);
    expect(p.rows.last.note.id, 1);
    expect(p.rows.last.depth, 1);
    expect(p.parentId, 7);
    expect(p.into, isTrue);
  });

  test('6 → ниже всех, сдвиг 0: корень в конце', () {
    final p = run(draggedId: 6, overId: null);
    expect(p.rows.last.note.id, 6);
    expect(p.rows.last.depth, 0);
    expect(p.parentId, isNull);
  });

  // ── Пустой список ──────────────────────────────────────────────────────

  test('список пуст — тащимая становится единственным корнем', () {
    final dragged = t(1, 0, title: '1');
    final p = planDrop(
      rest: const [],
      dragged: dragged,
      anchorIndex: 0,
      ownRow: false,
      anchorLowerHalf: true,
      delta: 0,
      grabDepth: 0,
      indent: indent,
      draggedSpan: 1,
      order: const SiblingOrder.empty(),
    );
    expect(p.draggedIndex, 0);
    expect(p.parentId, isNull);
    expect(p.rows.length, 1);
  });

  // ── Скрытые братья: позиция — среди ВСЕХ живых, как в базе ─────────────
  //
  // Дети 10 в базе (по sortKey): 11 «A» (скрыт), 12 «B», 13 «C»,
  // 14 «D» (скрыт). Видимые строки: 10(0) 12(1) 13(1). Позиция в базе
  // считается с 11 и 14, а индикатор их не показывает — ровно случай,
  // из-за которого задача «уезжала» выше индикатора.

  group('скрытые братья', () {
    final p10 = t(10, 0, sortKey: 'V');
    final h11 = t(11, 1, parent: 10, sortKey: 'A');
    final v12 = t(12, 1, parent: 10, sortKey: 'B');
    final v13 = t(13, 1, parent: 10, sortKey: 'C');
    final h14 = t(14, 1, parent: 10, sortKey: 'D');
    final visible = [p10, v12, v13];
    final hiddenOrder = siblingOrderOf(
      [p10, h11, v12, v13, h14].map((r) => r.note),
    );

    DropPlan runHidden({
      required int draggedId,
      int? overId,
      bool below = true,
      bool ownRow = false,
    }) {
      final di = visible.indexWhere((r) => r.note.id == draggedId);
      final dragged = visible[di];
      final rest = <UiTask>[...visible]..removeAt(di);
      final int anchor;
      if (ownRow) {
        anchor = di.clamp(0, rest.length);
      } else if (overId == null) {
        anchor = rest.length - 1;
      } else {
        anchor = rest.indexWhere((r) => r.note.id == overId);
      }
      return planDrop(
        rest: rest,
        dragged: dragged,
        anchorIndex: anchor,
        ownRow: ownRow,
        anchorLowerHalf: ownRow ? false : (overId == null || below),
        delta: 0,
        grabDepth: dragged.depth,
        indent: indent,
        draggedSpan: 1,
        order: hiddenOrder,
      );
    }

    test('12 → на низ 13: после 13 (позиция 2), а не между 11 и 12', () {
      final p = runHidden(draggedId: 12, overId: 13, below: true);
      expect(p.draggedIndex, 2);
      expect(p.parentId, 10);
      // Без 12 в базе: [11, 13, 14]; «после 13» — это 2.
      expect(p.position, 2);
    });

    test('12 → в конец списка: после 13, перед скрытым 14', () {
      final p = runHidden(draggedId: 12, overId: null);
      expect(p.draggedIndex, 2);
      expect(p.parentId, 10);
      expect(p.position, 2);
    });

    test('13 → на верх 12: перед 12, то есть после скрытого 11', () {
      final p = runHidden(draggedId: 13, overId: 12, below: false);
      expect(p.draggedIndex, 1);
      expect(p.parentId, 10);
      // Без 13 в базе: [11, 12, 14]; «перед 12» — это 1.
      expect(p.position, 1);
    });

    test('13 → своя строка: место в базе не меняется (2), видимая позиция 1',
        () {
      final p = runHidden(draggedId: 13, ownRow: true);
      expect(p.draggedIndex, 2);
      expect(p.parentId, 10);
      expect(p.position, 2);
    });

    test('12 → своя строка: место в базе не меняется (1) — не прыгать '
        'перед скрытым 11', () {
      final p = runHidden(draggedId: 12, ownRow: true);
      expect(p.draggedIndex, 1);
      expect(p.parentId, 10);
      expect(p.position, 1);
    });

    test('13 → на низ 12: уже там (2) — места не меняем', () {
      final p = runHidden(draggedId: 13, overId: 12, below: true);
      expect(p.draggedIndex, 2);
      expect(p.parentId, 10);
      expect(p.position, 2);
    });
  });
}