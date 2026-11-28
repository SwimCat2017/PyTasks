// ─────────────────────────────────────────────────────────────────────────
// roster.dart — ростер: карта строк для перетаскивания
//
// Ростер спрашивает у каждой строки её прямоугольник на экране (через
// Element → RenderBox; у виджетов контекста нет — это мы уже проходили).
// Карточки запрашиваются заново на каждый кадр — автопрокрутка меняет
// позиции сама собой. Расчёт цели броска — в drop_planner.dart.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import 'task_row.dart';

/// Одна запись ростера: строка и её прямоугольник на экране.
class RosterEntry {
  RosterEntry({required this.row, required this.rect});

  final TaskRow row;
  final Rect? rect;
}

/// Ростер — «кто где лежит» на текущий кадр.
class Roster {
  final List<RosterEntry> entries = [];

  /// Пересобрать карту: обойти дерево элементов списка и спросить у
  /// каждой строки её render-объект (размер и положение на экране).
  void refresh(BuildContext listContext) {
    entries.clear();

    void visitor(Element element) {
      final widget = element.widget;
      if (widget is TaskRow) {
        // Скрытые (hidden) строки в карту не попадают: они лежат в
        // конце списка нулевого размера и сбили бы порядок «строка за
        // строкой», а с ним и весь расчёт плана.
        if (!widget.hidden) {
          final box = element.findRenderObject();
          if (box is RenderBox && box.attached) {
            final pos = box.localToGlobal(Offset.zero);
            entries.add(RosterEntry(row: widget, rect: pos & box.size));
          }
        }
      } else {
        element.visitChildren(visitor);
      }
    }

    // BuildContext — «ручка», visitChildren есть у Element: приводим.
    (listContext as Element).visitChildren(visitor);
    entries.sort((a, b) => (a.rect?.top ?? 0).compareTo(b.rect?.top ?? 0));
  }
}