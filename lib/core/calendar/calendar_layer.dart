// ─────────────────────────────────────────────────────────────────────────
// calendar_layer.dart — слой календаря и его записи (чистые данные)
//
// Слой — «набор дат» с оформлением: производственный календарь, праздники,
// отпуска. Живёт в настройках ПРОГРАММЫ; задача выбирает слои и задаёт им
// свой порядок (верхний важнее).
//
// Две роли слоя (поле showAsBadge):
//   • false — задаёт атрибуты оформления ячейки (жирность, цвет числа,
//     фон). Атрибуты разных слоёв НАКАПЛИВАЮТСЯ, при конфликте одного
//     атрибута побеждает слой выше;
//   • true — рисует значок в ячейке (иконка слоя, цвет — цвет текста).
//     В накоплении атрибутов оформления такой слой НЕ участвует.
//
// Цвета — hex-строки '#RRGGBB' из палитры AppAppearance. null — «слой
// это свойство не задаёт» (тогда действует значение слоя ниже).
// ─────────────────────────────────────────────────────────────────────────

/// Слой календаря как он лежит в базе (без записей).
class CalendarLayer {
  const CalendarLayer({
    required this.uuid,
    required this.name,
    required this.sortKey,
    this.bold = false,
    this.textColor,
    this.backgroundColor,
    this.showAsBadge = false,
    this.icon = CalendarLayer.defaultIcon,
  });

  /// Идентичность слоя — base32-строка (как имена файлов). Задачи
  /// ссылаются именно на неё, а не на внутренний id базы.
  final String uuid;
  final String name;

  /// Ключ порядка в настройках программы (в задачах порядок свой).
  final String sortKey;

  final bool bold;
  final String? textColor;
  final String? backgroundColor;
  final bool showAsBadge;

  /// Код иконки значка; список — в ui/calendar/calendar_icons.dart.
  final String icon;

  /// Иконка значка по умолчанию — круг (нейтральная отметка).
  static const String defaultIcon = 'circle';

  CalendarLayer copyWith({
    String? name,
    String? sortKey,
    bool? bold,
    String? textColor,
    String? backgroundColor,
    bool? showAsBadge,
    String? icon,
  }) {
    return CalendarLayer(
      uuid: uuid,
      name: name ?? this.name,
      sortKey: sortKey ?? this.sortKey,
      bold: bold ?? this.bold,
      textColor: textColor ?? this.textColor,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      showAsBadge: showAsBadge ?? this.showAsBadge,
      icon: icon ?? this.icon,
    );
  }
}

/// Слой вместе с индексом его записей: ключ дня → сколько записей.
/// Одинаковые даты в слое — норма (два праздника в один день), поэтому
/// храним число, а не флаг: по нему редактор слоя понимает, что день
/// занят, и при выключении убирает все записи этого дня сразу.
class CalendarLayerView {
  const CalendarLayerView({required this.layer, required this.entryCountByDate});

  final CalendarLayer layer;
  final Map<String, int> entryCountByDate;

  String get uuid => layer.uuid;
  bool get showAsBadge => layer.showAsBadge;

  bool contains(String dateKey) => (entryCountByDate[dateKey] ?? 0) > 0;

  int countOn(String dateKey) => entryCountByDate[dateKey] ?? 0;

  /// Сколько всего записей в слое (для удаления слоя и отчётов).
  int get entryCount =>
      entryCountByDate.values.fold<int>(0, (sum, n) => sum + n);
}
