// ─────────────────────────────────────────────────────────────────────────
// view_resolver.dart — решатель: что РЕАЛЬНО показывать
//
// Судья с тремя источниками (по убыванию приоритета):
//   1. личное мнение задачи (taskValue — строка из note_attributes);
//   2. отклонение настройки программы (overrides — строки из settings);
//   3. дефолт из реестра (ViewRegistry).
// Любой мусор в сохранённых значениях («да» вместо '1') решатель молча
// игнорирует и идёт к следующему источнику — настройки не ломают экран.
// ─────────────────────────────────────────────────────────────────────────

import 'view_elements.dart';

class ViewResolver {
  /// [overrides] — отклонения настроек программы: 'view.<код>' → значение.
  /// Придут из таблицы settings (загрузка — следующий шаг). Пустая карта
  /// = всё по дефолтам.
  ViewResolver({Map<String, String> overrides = const {}})
    : _overrides = overrides;

  final Map<String, String> _overrides;

  /// Ключ в settings для элемента вида. Префикс 'view.' отличает наши
  /// настройки от прочих записей той же таблицы (там же лежит device_id).
  static String settingsKey(String code) => 'view.$code';

  // ── Глобальные переключатели ───────────────────────────────────────────

  /// Включён ли глобальный переключатель (стрелки отмены, подтверждение
  /// удаления, кнопка обзора). У задач своих мнений об этих элементах нет.
  bool globalOn(String code) {
    final el = ViewRegistry.global(code);
    final stored = _overrides[settingsKey(code)];
    if (stored == null) return el.defaultOn;
    return _decodeBool(stored) ?? el.defaultOn;
  }

  // ── Элементы строки задачи ─────────────────────────────────────────────

  /// Показывать ли элемент строки (чекбокс, ползунок, срок, прогресс,
  /// заголовок). [taskValue] — мнение задачи:
  ///   null — «наследовать» (своего мнения нет);
  ///   '1'  — показывать;  '0' — скрыть.
  bool rowBoolOn(String code, String? taskValue) {
    final el = ViewRegistry.rowBool(code);

    if (taskValue != null) {
      final own = _decodeBool(taskValue);
      if (own != null) return own; // мусор = «как будто мнения нет»
    }

    final stored = _overrides[settingsKey(code)];
    if (stored != null) {
      final global = _decodeBool(stored);
      if (global != null) return global;
    }

    return el.defaultOn;
  }

  /// Сколько строк текста заметки показывать в списке:
  /// previewFull — весь текст, previewHide — не показывать, N — N строк.
  int previewLines(String? taskValue) {
    final el = ViewRegistry.preview;

    if (taskValue != null) {
      final own = _decodeLines(taskValue);
      if (own != null) return own;
    }

    final stored = _overrides[settingsKey(el.code)];
    if (stored != null) {
      final global = _decodeLines(stored);
      if (global != null) return global;
    }

    return el.defaultLines;
  }

  /// Полный расчёт для одной строки задачи — все решения разом.
  /// [attributes] — строки note_attributes этой задачи: код поля → значение.
  /// Экран списка вызовет это один раз при сборке строки.
  RowView resolveRow(Map<int, String>? attributes) {
    final attrs = attributes ?? const <int, String>{};

    // Мелкая функция-помощник: решить булев элемент по коду поля.
    bool onByField(int fieldCode) {
      for (final e in ViewRegistry.rowOverrides) {
        if (e.fieldCode == fieldCode) {
          return rowBoolOn(e.code, attrs[fieldCode]);
        }
      }
      throw ArgumentError('Неизвестный код поля вида: $fieldCode');
    }

    return RowView(
      checkbox: onByField(ViewFieldCodes.showCheckbox),
      deadline: onByField(ViewFieldCodes.showDeadline),
      progress: onByField(ViewFieldCodes.showProgress),
      title: onByField(ViewFieldCodes.showTitle),
      note: onByField(ViewFieldCodes.showNote),
      previewLines: previewLines(attrs[ViewFieldCodes.showPreview]),
      drawing: onByField(ViewFieldCodes.showDrawing),
      pinned: onByField(ViewFieldCodes.showPinned),
      media: onByField(ViewFieldCodes.showMedia),
      calendar: onByField(ViewFieldCodes.showCalendar),
      timer: onByField(ViewFieldCodes.showTimer),
    );
  }

  // ── Декодирование сохранённых значений ─────────────────────────────────

  /// '1' → true, '0' → false, всё остальное → null («значения нет»).
  static bool? _decodeBool(String s) {
    if (s == viewOn) return true;
    if (s == viewOff) return false;
    return null;
  }

  /// '-1' (и любое отрицательное) → previewFull, '0' → previewHide,
  /// 'N' → N строк. Не число → null.
  static int? _decodeLines(String s) {
    final n = int.tryParse(s);
    if (n == null) return null;
    if (n < 0) return previewFull;
    return n;
  }
}

/// Итоговые решения для одной строки задачи.
class RowView {
  const RowView({
    required this.checkbox,
    required this.deadline,
    required this.progress,
    required this.title,
    required this.note,
    required this.previewLines,
    required this.drawing,
    required this.pinned,
    required this.media,
    required this.calendar,
    required this.timer,
  });

  final bool checkbox;
  final bool deadline;
  final bool progress;
  final bool title;

  /// Примечание (текст заметки) — трёхпозиция показа. Гибрид: и bool
  /// (показ), и.lines управляются showPreview (сколько строк) — как
  /// договорено ещё в начале Части 2.
  final bool note;
  final int previewLines; // previewFull / previewHide / N строк

  /// Разделы задачи в строке дерева: закреплённый рисунок, закреплённые
  /// файлы, медиа галереи, календарь, таймер. true — показывать.
  final bool drawing;
  final bool pinned;
  final bool media;
  final bool calendar;
  final bool timer;
}
