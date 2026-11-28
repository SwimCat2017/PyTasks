// ─────────────────────────────────────────────────────────────────────────
// task_default_action.dart — «Действие по умолчанию» задачи (код 36)
//
// Одно из трёх значений. Хранится строкой в note_attributes, как остальные
// свойства задачи; нет строки (или мусор) — «ничего». Решает, что делает
// кнопка быстрого действия в нижней панели главного экрана:
//   • openPinned — первый файл общего списка «закреплено + медиа»;
//   • timer      — пуск/пауза секундомера/таймера этой задачи.
//
// Отдельный файл — чтобы разбор значения тестировался без Flutter: у
// реестра вида (view_elements.dart) своя задача, у этого свойства — своя.
// ─────────────────────────────────────────────────────────────────────────

/// Что делает кнопка быстрого действия выделенной задачи.
enum TaskDefaultAction {
  /// Кнопки нет (значение по умолчанию).
  none,

  /// Открыть первый файл общего списка «закреплено + медиа».
  openPinned,

  /// Пуск/пауза секундомера/таймера задачи.
  timer,
}

/// Значение атрибута → действие. null/пусто/мусор — «ничего»: битая
/// настройка не должна ломать главный экран.
TaskDefaultAction taskDefaultActionFromValue(String? raw) {
  if (raw == null) return TaskDefaultAction.none;
  for (final a in TaskDefaultAction.values) {
    if (a != TaskDefaultAction.none && taskDefaultActionToValue(a) == raw) {
      return a;
    }
  }
  return TaskDefaultAction.none;
}

/// Действие → значение атрибута. «ничего» — null: строку в базе не держим
/// (нет строки = значение по умолчанию, как у остальных свойств задачи).
String? taskDefaultActionToValue(TaskDefaultAction action) {
  switch (action) {
    case TaskDefaultAction.none:
      return null;
    case TaskDefaultAction.openPinned:
      return 'openPinned';
    case TaskDefaultAction.timer:
      return 'timer';
  }
}
