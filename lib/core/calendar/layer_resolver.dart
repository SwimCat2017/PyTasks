// ─────────────────────────────────────────────────────────────────────────
// layer_resolver.dart — что рисовать в одной ячейке календаря
//
// Чистая функция: на вход — слои в порядке приоритета (верхний первым)
// и ключ дня; на выход — накопленное оформление и список значков.
//
// ПРАВИЛА (план, B.1/B.3):
//   • Атрибуты оформления (жирность, цвет числа, фон) собираются со всех
//     слоёв с showAsBadge=false, содержащих дату. Каждый атрибут — свой:
//     если слой A задаёт фон, слой B — цвет числа, действуют оба.
//   • Конфликт ОДНОГО атрибута (два слоя задают цвет числа) — побеждает
//     слой выше по списку.
//   • «Не задаёт» = null у цвета и false у жирности: такой слой
//     атрибут не перекрывает.
//   • Значки — со всех слоёв с showAsBadge=true, содержащих дату, в
//     порядке приоритета (верхний — левее). Один слой = один значок на
//     день, сколько бы записей в этот день ни было.
// ─────────────────────────────────────────────────────────────────────────

import 'calendar_layer.dart';

/// Значок в ячейке: иконка слоя, цвет — цвет текста слоя.
class CalendarBadge {
  const CalendarBadge({
    required this.layerUuid,
    required this.icon,
    required this.colorHex,
  });

  final String layerUuid;
  final String icon;
  final String? colorHex;

  @override
  bool operator ==(Object other) =>
      other is CalendarBadge &&
      other.layerUuid == layerUuid &&
      other.icon == icon &&
      other.colorHex == colorHex;

  @override
  int get hashCode => Object.hash(layerUuid, icon, colorHex);
}

/// Итог для одной ячейки: атрибуты + значки.
class CalendarCellStyle {
  const CalendarCellStyle({
    this.bold = false,
    this.textColor,
    this.backgroundColor,
    this.badges = const <CalendarBadge>[],
  });

  final bool bold;
  final String? textColor;
  final String? backgroundColor;
  final List<CalendarBadge> badges;

  static const CalendarCellStyle empty = CalendarCellStyle();

  bool get isEmpty => !bold && textColor == null && backgroundColor == null &&
      badges.isEmpty;
}

/// Собрать оформление ячейки [dateKey] из слоёв [layers]
/// (порядок — приоритет: верхний слой первым).
CalendarCellStyle resolveCellStyle({
  required List<CalendarLayerView> layers,
  required String dateKey,
}) {
  var bold = false;
  String? textColor;
  String? backgroundColor;
  final badges = <CalendarBadge>[];

  for (final view in layers) {
    if (!view.contains(dateKey)) continue;
    final layer = view.layer;

    if (layer.showAsBadge) {
      badges.add(
        CalendarBadge(
          layerUuid: layer.uuid,
          icon: layer.icon,
          colorHex: layer.textColor,
        ),
      );
      continue; // badge-слой в атрибутах оформления не участвует
    }

    // Атрибуты: первый задавший побеждает (он выше по приоритету).
    if (layer.bold) bold = true;
    if (textColor == null && layer.textColor != null) {
      textColor = layer.textColor;
    }
    if (backgroundColor == null && layer.backgroundColor != null) {
      backgroundColor = layer.backgroundColor;
    }
  }

  return CalendarCellStyle(
    bold: bold,
    textColor: textColor,
    backgroundColor: backgroundColor,
    badges: List<CalendarBadge>.unmodifiable(badges),
  );
}
