// ─────────────────────────────────────────────────────────────────────────
// drop_planner.dart — планировщик дропа v6.1
//
// ПРАВИЛА (согласованы):
//   • ВЕРТИКАЛЬ: дроп на строку под курсором; сторона — по половине
//     строки, в которой курсор. ВЕРХНЯЯ половина → ПЕРЕД прицелом,
//     НИЖНЯЯ → сразу ПОСЛЕ всей ветки прицела. Поэтому любой промежуток
//     между соседями достижим, в том числе исходный: он же — верхняя
//     половина следующей строки. Курсор над САМОЙ тащимой — свой слот
//     (она уже стоит в превью, сторона не участвует).
//   • ГОРИЗОНТАЛЬ: сдвиг считается ОТ ТОЧКИ ВЗЯТИЯ (запомнены X
//     и глубина тащимой). Желаемая глубина = база + сдвиг/отступ:
//       своя строка  → база = глубина при взятии;
//       чужая строка → база = уровень прицела.
//     Сдвиг 0 — уровень не меняется; один шаг (~отступ) — один
//     уровень. Желаемая глубина дробная — берём БЛИЖАЙШУЮ валидную
//     (перебор всех глубин точки вставки; невалидные порвали бы
//     дерево).
//   • ВИДИМОСТЬ: превью — только видимые строки, а позиция в базе
//     считается среди ВСЕХ живых братьев (childrenOf). Между видимыми
//     соседями в базе может стоять невидимый брат (выполненный,
//     «дальний»…), поэтому промежуток — это ДИАПАЗОН мест в базе:
//     тащимая, уже стоящая в нём, остаётся на своём месте, иначе
//     встаёт к той границе, куда метит курсор (перевод — по SiblingOrder,
//     см. _positionAmongAll). Один и тот же расчёт даёт и индикатор,
//     и дроп.
//   • Пустой список — единственный корень.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../core/db/app_database.dart' show Note;
import '../state/app_state.dart';

class DropPlan {
  const DropPlan({
    required this.rows,
    required this.draggedIndex, // −1 = запрет (страховка)
    required this.parentId,
    required this.position,
    required this.subtreeRows,
    required this.into, // «внутрь»: первым ребёнком строки перед точкой
  });

  final List<UiTask> rows;
  final int draggedIndex;
  final int? parentId;

  /// Позиция среди ВСЕХ живых братьев [parentId] (0 — первый): ровно то,
  /// что ждёт moveNote, а не индекс среди видимых строк.
  final int position;
  final int subtreeRows;
  final bool into;
}

/// Порядок ВСЕХ живых братьев — включая невидимых фильтром видимости
/// (выполненные, «дальние», спрятанные свёрнутой папкой). Один на снимок
/// дерева: строится в refresh() из loadTree().
class SiblingOrder {
  const SiblingOrder({required this.rank, required this.childCount});

  const SiblingOrder.empty()
    : rank = const <int, int>{},
      childCount = const <int?, int>{};

  /// id задачи → её индекс среди всех живых братьев (0 — первый).
  final Map<int, int> rank;

  /// Родитель (null — корень) → число живых детей.
  final Map<int?, int> childCount;

  /// Индекс задачи среди её живых братьев; 0 — снимок её не знает.
  int positionOf(int id) => rank[id] ?? 0;

  /// Число живых детей родителя.
  int childrenOf(int? parentId) => childCount[parentId] ?? 0;
}

/// Построить порядок братьев по всем живым задачам снимка: группируем по
/// родителю и сортируем по sortKey — тем же порядком, что отдаёт
/// репозиторий (childrenOf), и нумеруем с нуля.
SiblingOrder siblingOrderOf(Iterable<Note> notes) {
  final byParent = <int?, List<Note>>{};
  for (final n in notes) {
    byParent.putIfAbsent(n.parentId, () => <Note>[]).add(n);
  }
  final rank = <int, int>{};
  final childCount = <int?, int>{};
  for (final entry in byParent.entries) {
    final kids = entry.value..sort((a, b) => a.sortKey.compareTo(b.sortKey));
    childCount[entry.key] = kids.length;
    for (var i = 0; i < kids.length; i++) {
      rank[kids[i].id] = i;
    }
  }
  return SiblingOrder(rank: rank, childCount: childCount);
}

DropPlan planDrop({
  required List<UiTask> rest,
  required UiTask dragged,
  required int anchorIndex, // свой слот (ownRow) или прицел в rest
  required bool ownRow,
  required bool anchorLowerHalf, // курсор в НИЖНЕЙ половине прицела
  required double delta, // горизонтальный сдвиг ОТ ТОЧКИ ВЗЯТИЯ, px
  required int grabDepth, // глубина тащимой при взятии
  required double indent,
  required int draggedSpan,
  required SiblingOrder order, // порядок всех живых братьев (с невидимыми)
}) {
  DropPlan forbidden() => DropPlan(
    rows: rest,
    draggedIndex: -1,
    parentId: null,
    position: 0,
    subtreeRows: draggedSpan,
    into: false,
  );

  // Пустой список: единственный корень.
  if (rest.isEmpty) {
    return _build(rest, dragged, 0, null, 0, 0, draggedSpan, false);
  }

  // ── Точка вставки (вертикаль) и базовая глубина ──────────────────────
  final int gap;
  final int baseDepth;
  if (ownRow) {
    gap = anchorIndex.clamp(0, rest.length); // свой слот
    baseDepth = grabDepth; // глубина при взятии, НЕ текущая в превью
  } else {
    final a = anchorIndex.clamp(0, rest.length - 1);
    baseDepth = rest[a].depth;
    if (anchorLowerHalf) {
      // Нижняя половина строки — после ВСЕЙ ветки прицела.
      var g = a + 1;
      while (g < rest.length && rest[g].depth > baseDepth) {
        g++;
      }
      gap = g;
    } else {
      // Верхняя половина строки — перед прицелом.
      gap = a;
    }
  }

  // ── Проверки целостности ─────────────────────────────────────────────
  bool breaksTree(int depth) =>
      gap < rest.length && rest[gap].depth > depth;

  int? parentIdxFor(int depth) {
    if (depth <= 0) return null;
    for (var i = gap - 1; i >= 0; i--) {
      final d = rest[i].depth;
      if (d == depth - 1) return i;
      if (d < depth - 1) return null; // ветка закрыта — родителя нет
    }
    return null;
  }

  DropPlan? tryAt(int depth) {
    if (breaksTree(depth)) return null;
    final pIdx = parentIdxFor(depth);
    if (depth > 0 && pIdx == null) return null;
    final parentId = pIdx == null ? null : rest[pIdx].note.id;
    final position = _positionAmongAll(
      order: order,
      rest: rest,
      dragged: dragged,
      parentId: parentId,
      gap: gap,
      // Курсор в верхней половине прицела метит «перед прицелом», в
      // нижней — «после его ветки»: по этой стороне выбирается граница
      // диапазона, когда тащимая в него ещё не попала.
      preferUpper: !anchorLowerHalf,
    );
    if (position == null) return null; // снимок порядка не знает строку
    return _build(
      rest,
      dragged,
      gap,
      parentId,
      position,
      depth,
      draggedSpan,
      // «Внутрь»: родитель — строка ПЕРЕД точкой, глубина = его + 1.
      pIdx != null && pIdx == gap - 1 && depth == rest[pIdx].depth + 1,
    );
  }

  // ── Ближайшая валидная глубина к желаемой (горизонталь) ──────────────
  final desired = baseDepth + delta / indent;

  DropPlan? best;
  var bestDist = double.infinity;
  for (var d = 0; d <= rest.length; d++) {
    final plan = tryAt(d);
    if (plan == null) continue;
    final dist = (desired - d).abs();
    if (dist < bestDist) {
      best = plan;
      bestDist = dist;
    }
  }
  return best ?? forbidden();
}

DropPlan _build(
  List<UiTask> rest,
  UiTask dragged,
  int insertAt,
  int? parentId,
  int position,
  int depth,
  int draggedSpan,
  bool into,
) {
  if (parentId == dragged.note.id) {
    // Внутрь самой себя — недостижимо (тащимой в rest нет), но защита
    // дешевле разбора.
    return DropPlan(
      rows: rest,
      draggedIndex: -1,
      parentId: null,
      position: 0,
      subtreeRows: draggedSpan,
      into: false,
    );
  }
  final placed = UiTask(
    note: dragged.note,
    depth: depth,
    attrs: dragged.attrs,
    rowView: dragged.rowView,
    hasChildren: dragged.hasChildren,
  );
  final rows = [...rest];
  rows.insert(insertAt, placed);
  return DropPlan(
    rows: rows,
    draggedIndex: insertAt,
    parentId: parentId,
    position: position,
    subtreeRows: draggedSpan,
    into: into,
  );
}

/// Позиция вставки среди ВСЕХ живых братьев [parentId] — ровно то, что
/// ждёт репозиторий (moveNote). Единственное место, где «место на экране»
/// (точка [gap] в [rest], только видимые строки) переводится в «место в
/// базе», поэтому превью и дроп получают один и тот же индекс.
///
/// Промежуток между видимыми соседями — это ДИАПАЗОН мест в базе: между
/// ним могут стоять невидимые братья (выполненные, «дальние»…). Любое
/// место из диапазона выглядит на экране одинаково, поэтому:
///   • тащимая уже в этом диапазоне — остаётся на своём месте (иначе
///     дроп «на своё место» писал бы в базу и в дневник невидимый перенос);
///   • иначе — к той границе, куда метит курсор: верхняя половина прицела
///     → перед следующим видимым братом, нижняя → сразу после предыдущего.
///
/// null — снимок порядка не знает строку (страховка от рассинхрона).
int? _positionAmongAll({
  required SiblingOrder order,
  required List<UiTask> rest,
  required UiTask dragged,
  required int? parentId,
  required int gap,
  required bool preferUpper,
}) {
  final draggedHere = dragged.note.parentId == parentId;
  final draggedRank = order.rank[dragged.note.id];
  // Снимок порядка не знает тащимой при том же родителе — рассинхрон,
  // двигать нечем (страховка: остаётся последний валидный план).
  if (draggedHere && draggedRank == null) return null;

  // Место видимого брата в списке БЕЗ тащимой: если она стоит выше него,
  // индексы после неё сдвинуты на один.
  final current = draggedHere ? draggedRank : null;
  int idx(int rank) => rank - (current != null && rank > current ? 1 : 0);

  // Нижняя граница — сразу после предыдущего видимого брата.
  var lower = 0;
  for (var i = gap - 1; i >= 0; i--) {
    final prev = rest[i].note;
    if (prev.parentId != parentId) continue;
    final rank = order.rank[prev.id];
    if (rank == null) return null;
    lower = idx(rank) + 1;
    break;
  }

  // Верхняя граница — перед следующим видимым братом (нет его — в конец).
  var upper = order.childrenOf(parentId) - (draggedHere ? 1 : 0);
  for (var i = gap; i < rest.length; i++) {
    final next = rest[i].note;
    if (next.parentId != parentId) continue;
    final rank = order.rank[next.id];
    if (rank == null) return null;
    upper = idx(rank);
    break;
  }

  // Тащимая уже в этом диапазоне — место не меняется.
  if (current != null && current >= lower && current <= upper) return current;
  return preferUpper ? upper : lower;
}