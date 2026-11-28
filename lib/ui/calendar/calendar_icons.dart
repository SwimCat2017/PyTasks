// ─────────────────────────────────────────────────────────────────────────
// calendar_icons.dart — набор иконок значков слоя календаря
//
// Семантика набора из плана B.1: круг (нейтральная отметка), звезда
// (праздник), флаг (официальное), подарок (день рождения), сердце
// (личное), самолёт (поездка), дом (бытовое/выходной), предупреждение
// (дедлайн), молния (срочное), капля (погода), лист (сезонное).
// Все иконки — из стандартного Material (пакета за пределы проекта не
// добавляем). Код иконки хранится строкой в calendar_layers.icon.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

/// Одна иконка набора: код для базы, подпись для интерфейса, глиф.
class CalendarIconChoice {
  const CalendarIconChoice(this.code, this.label, this.icon);

  final String code;
  final String label;
  final IconData icon;
}

/// Стандартный набор значков (порядок — как в плане).
const List<CalendarIconChoice> calendarIconChoices = <CalendarIconChoice>[
  CalendarIconChoice('circle', 'круг', Icons.circle),
  CalendarIconChoice('star', 'звезда', Icons.star),
  CalendarIconChoice('flag', 'флаг', Icons.flag),
  CalendarIconChoice('gift', 'подарок', Icons.card_giftcard),
  CalendarIconChoice('heart', 'сердце', Icons.favorite),
  CalendarIconChoice('plane', 'самолёт', Icons.flight),
  CalendarIconChoice('home', 'дом', Icons.home),
  CalendarIconChoice('warning', 'предупреждение', Icons.warning_amber),
  CalendarIconChoice('bolt', 'молния', Icons.bolt),
  CalendarIconChoice('drop', 'капля', Icons.water_drop),
  CalendarIconChoice('leaf', 'лист', Icons.eco),
];

/// Глиф по коду. Неизвестный код (мусор в базе) — круг по умолчанию.
IconData calendarIconOf(String code) {
  for (final choice in calendarIconChoices) {
    if (choice.code == code) return choice.icon;
  }
  return Icons.circle;
}
