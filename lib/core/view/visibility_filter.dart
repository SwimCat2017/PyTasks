// ─────────────────────────────────────────────────────────────────────────
// visibility_filter.dart — фильтр видимости («сырьё → готовый продукт»)
//
// Правило проекта: в базе — только сырье (все живые задачи), «видимость»
// НИКОГДА не хранится — она зависит от «сейчас» и вычисляется при каждой
// сборке списка. Функция чистая: список + настройки + момент → видимые
// строки. Поэтому проверяется тестами без базы и экрана.
//
// Задача видима, если:
//   1. среди её предков нет СВЁРНУТОЙ папки (collapsed — параметр,
//      хранится в базе);
//   2. она не скрыта правилом завершённости (завершённые скрываются
//      целиком, вместе с поддеревом — как и удалённые);
//   3. она не скрыта правилом «дальние» (hideLaterOn/hideLaterDays у
//      ПРЕДКА): лист со сроком дальше «сегодня + N дней» не виден.
//      Задачи с детьми правилом не прячем — иначе дети стали бы
//      недостижимы; без срока — не прячем; несколько предков с
//      правилом — самая ранняя отсечка (самое строгое). Задача с
//      правилом сама не прячется — прячутся её дети.
// Будущие правила (показывать предстоящие за N дней до события)
// добавятся сюда же — в настройки и в эту функцию, без изменения
// схемы. «Скрывать выполненные через время» — уже здесь.
// ─────────────────────────────────────────────────────────────────────────

import '../db/app_database.dart'; // Note, FieldCodes

/// Какие задачи показывать по признаку «выполнена» — настройка
/// «Видимость» («Настройки → Вид»). Порт режима из сторонней программы,
/// адаптация: выполненная задача скрывается ЦЕЛИКОМ, с поддеревом.
enum CompletedVisibility {
  /// Показывать выполненные (дефолт).
  showCompleted,

  /// Скрывать сразу после выполнения.
  hideCompleted,

  /// Скрывать через время: выполненная видна, пока с момента
  /// выполнения не прошло [VisibilitySettings.hideCompletedAfter].
  hideLateCompleted,
}

/// Настройки видимости. Поля добавятся с правилами сроков.
class VisibilitySettings {
  const VisibilitySettings({
    this.completedVisibility = CompletedVisibility.showCompleted,
    this.hideCompletedAfter = defaultHideCompletedAfter,
  });

  /// Режим показа выполненных задач.
  final CompletedVisibility completedVisibility;

  /// «Скрывать через время»: сколько выполненная задача остаётся
  /// видимой после момента выполнения (на границе — уже скрыта).
  final Duration hideCompletedAfter;

  /// Стартовый порог «скрывать через время» — 5 секунд: значение для
  /// отладки. На постоянную работу порог правится в настройках
  /// (значение сохраняется в базу); константа — только первый старт.
  /// Поднять дефолт до минут — поменять здесь.
  static const Duration defaultHideCompletedAfter = Duration(seconds: 5);
}

/// Одна видимая строка списка: задача, её глубина, её параметры.
class VisibleTask {
  const VisibleTask({
    required this.note,
    required this.depth,
    required this.attrs,
  });

  final Note note;
  final int depth; // 0 = корень, 1 = ребёнок...
  final Map<int, String> attrs;
}

/// Строит плоский список видимых строк из полного списка живых задач.
/// [now] — «сегодня» правила «дальние»: от него отсечки «сегодня + N».
List<VisibleTask> filterVisible({
  required List<Note> notes,
  required Map<int, Map<int, String>> attrsByNote,
  required VisibilitySettings settings,
  DateTime? now,
}) {
  now ??= DateTime.now();
  final DateTime today = DateTime(now.year, now.month, now.day);

  // Группируем детей по родителям и сортируем каждую группу по ключу
  // (сравнение строк — как в базе, порядок согласован).
  final childrenByParent = <int?, List<Note>>{};
  for (final n in notes) {
    childrenByParent.putIfAbsent(n.parentId, () => []).add(n);
  }
  for (final group in childrenByParent.values) {
    group.sort((a, b) => a.sortKey.compareTo(b.sortKey));
  }

  bool isCollapsed(Note n) =>
      attrsByNote[n.id]?[FieldCodes.collapsed] == '1';

  // Выполненная задача скрывается ЦЕЛИКОМ — вместе с поддеревом (как
  // и удалённая). Режимы: «показывать» — не прячем; «скрывать сразу» —
  // прячем; «через время» — пока с момента выполнения не прошло порога
  // (на границе — уже скрыта; момент — с временем суток, не дата).
  // «!» у now: внутри замыкания продвижение после «??=» не видно.
  bool isHidden(Note n) {
    final done = n.doneAt;
    if (done == null) return false;
    switch (settings.completedVisibility) {
      case CompletedVisibility.showCompleted:
        return false;
      case CompletedVisibility.hideCompleted:
        return true;
      case CompletedVisibility.hideLateCompleted:
        return now!.difference(done) >= settings.hideCompletedAfter;
    }
  }

  // Отсечка правила «дальние» у задачи: «сегодня + N дней» или null
  // (правило выключено: нет атрибута, не '1', мусорный/неположительный N).
  DateTime? farCutoff(Note n) {
    final attrs = attrsByNote[n.id];
    if (attrs == null) return null;
    if (attrs[FieldCodes.hideLaterOn] != '1') return null;
    final int? days = int.tryParse(attrs[FieldCodes.hideLaterDays] ?? '');
    if (days == null || days <= 0) return null;
    // Плюс-дни арифметикой конструктора: нормализует переполнение
    // месяца/года и не зависит от перевода часов (UI_RULES §2).
    return DateTime(today.year, today.month, today.day + days);
  }

  // Лист со сроком дальше отсечки предков? [cutoffs] — отсечки всех
  // активных предков (пусто — правила нет). Задача с детьми (ветка)
  // не прячется — иначе дети стали бы недостижимы; без срока или с
  // мусорным сроком — не прячется; граница «сегодня + N» — ещё видна.
  bool hiddenByFar(Note n, List<DateTime> cutoffs) {
    if (cutoffs.isEmpty) return false;
    final kids = childrenByParent[n.id];
    if (kids != null && kids.isNotEmpty) return false;
    final String? raw = attrsByNote[n.id]?[FieldCodes.deadline];
    if (raw == null) return false;
    final DateTime? dl = DateTime.tryParse(raw);
    if (dl == null) return false;
    final DateTime day = DateTime(dl.year, dl.month, dl.day);
    // Несколько предков с правилом — самая ранняя отсечка (строгая).
    final DateTime cutoff = cutoffs.reduce(
      (DateTime a, DateTime b) => a.isBefore(b) ? a : b,
    );
    return day.isAfter(cutoff);
  }

  final out = <VisibleTask>[];
  void walk(int? parentId, int depth, List<DateTime> cutoffs) {
    for (final n in childrenByParent[parentId] ?? const <Note>[]) {
      if (isHidden(n)) continue;
      if (hiddenByFar(n, cutoffs)) continue; // «дальние» — только лист
      out.add(VisibleTask(
        note: n,
        depth: depth,
        attrs: attrsByNote[n.id] ?? const {},
      ));
      final kids = childrenByParent[n.id];
      // В поддерево идём, только если дети есть И папка не свернута.
      // Правило «дальние» папки действует на её ДЕТЕЙ (сама папка
      // видна всегда): отсечка добавляется к стопке активных. Свёрнутая
      // папка детей не показывает — правило не участвует.
      if (kids != null && kids.isNotEmpty && !isCollapsed(n)) {
        final DateTime? own = farCutoff(n);
        walk(
          n.id,
          depth + 1,
          own == null ? cutoffs : <DateTime>[...cutoffs, own],
        );
      }
    }
  }

  walk(null, 0, const <DateTime>[]);
  return out;
}