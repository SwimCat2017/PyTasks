// ─────────────────────────────────────────────────────────────────────────
// rule.dart — правила периодического повторения задач
//
// МОДЕЛЬ (согласована):
//   4 типа: daily / weekly / monthly / yearly.
//   Внутри типа — взаимоисключающие варианты (режимы):
//     daily:   everyN (каждый N день), weekdays (пн–пт),
//              afterComplete (через N дней ПОСЛЕ завершения);
//     weekly:  everyN+дни недели, afterComplete;
//     monthly: dayNofM (числа-чипы месяца [+ «посл»] × месяцы-сегменты),
//              nthWeekdayM (СписокНомер × СписокДень × месяцы),
//              everyN (N-я неделя месяца × дни недели), afterComplete;
//     yearly:  dayOfMonth (N-е число × СписокМесяц),
//              nthWeekday (СписокНомер × СписокДень × СписокМесяц),
//              afterComplete.
//   Общие блоки: «Следующий повтор» — руками, с мягкой проверкой
//   (прошедшая — предупреждение, НЕ запрет; несоответствие правилу —
//   предупреждение); завершение: never / after N / until дата.
//
// ХРАНЕНИЕ: JSON-МАССИВ правил в note_attributes (код 17). У задачи
// может быть несколько повторов сразу (например «каждый день» И
// «последний день месяца»). Каждое правило — объект прежнего вида:
//   [{"t":"weekly","m":"everyN","n":2,"days":[1,3,5]}]
//   [{"t":"monthly","m":"dayNofM","days":[1],"months":[2],"fe":true}]
//   (fe: true — числа считаются с конца месяца, 1 = последний день)
//
// ПОИСК ДАТЫ: у каждого правила — перебор от точки отсчёта до +10
// лет, по одному дню; у правила один вопрос: «моя ли это дата?»
// (matches). 3650 проверок чистой арифметики — микросекунды.
// «31 февраля» в переборе не существует — правило честно ответит
// «нет дат». Для СПИСКА правил ближайшая дата — минимум по правилам
// (nextAfterAll).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:convert';

/// Тип повторения.
enum RecurrenceType { daily, weekly, monthly, yearly }

/// Режим (вариант) внутри типа.
enum RecurrenceMode {
  everyN, // каждый N день/неделю/... (календарный)
  weekdays, // каждый будний день (только daily)
  dayNofM, // числа месяца (+ «посл») × месяцы (monthly)
  nthWeekdayM, // номер-день × месяцы (monthly)
  dayOfMonth, // N-е число × месяц (yearly)
  nthWeekday, // номер-день × месяц (yearly)
  afterComplete, // через N после ЗАВЕРШЕНИЯ (не календарный)
}

/// Номер недели в месяце/годе.
enum Nth { first, second, third, fourth, last }

/// Правило повторения. Immutable; JSON-кодек ниже.
class RecurrenceRule {
  const RecurrenceRule({
    required this.type,
    required this.mode,
    this.n = 1,
    this.days = const [],
    this.months = const [],
    this.nth,
    this.weekday,
    this.fromEnd = false,
    this.end,
    this.doneCount = 0,
  });

  final RecurrenceType type;
  final RecurrenceMode mode;

  /// N: шаг «каждый N день/неделю/месяц/год» или «через N после
  /// завершения». ≥ 1.
  final int n;

  /// Числа месяца (1–31) — для dayNofM; дни недели (1=пн..7=вс) —
  /// для weekly.everyN и monthly.everyN (N-я неделя месяца).
  final List<int> days;

  /// Месяцы (1–12) — для monthly-режимов; месяц (один) — для yearly.
  final List<int> months;

  /// Номер (первый..четвёртый, последний) — для nth-режимов И для
  /// monthly.everyN («вторая неделя месяца»).
  final Nth? nth;

  /// День недели (1=пн..7=вс) — для nth-режимов.
  final int? weekday;

  /// Числа месяца считаются с конца (true) или с начала (false).
  final bool fromEnd;

  /// Окончание повторения. null — «всегда». after(n) — после n
  /// выполненных циклов дат больше нет; until(d) — даты только до d
  /// включительно.
  final RecurrenceEnd? end;

  /// Сколько циклов уже выполнено под этим правилом — счётчик для
  /// «после N раз». Хранится в самом правиле (поле 'dc' в JSON).
  final int doneCount;

  /// Календарное ли правило (у afterComplete даты нет до выполнения).
  bool get isCalendar => mode != RecurrenceMode.afterComplete;

  /// «Моя ли эта дата?» — единственный вопрос правила. Чистая функция.
  bool matches(DateTime d) {
    switch (mode) {
      case RecurrenceMode.afterComplete:
        return false; // не календарное: дат нет
      case RecurrenceMode.weekdays:
        return d.weekday >= 1 && d.weekday <= 5;
      case RecurrenceMode.everyN:
        switch (type) {
          case RecurrenceType.daily:
            return _diffDays(_anchor, d) % n == 0 &&
                !_diffDays(_anchor, d).isNegative;
          case RecurrenceType.weekly:
            return days.contains(d.weekday) && _diffWeeks(_anchor, d) % n == 0;
          case RecurrenceType.monthly:
            // «N-я неделя месяца в выбранные дни недели». Недели —
            // календарные, заканчиваются воскресеньем: первая — с
            // 1-го числа по первое воскресенье, дальше — с понедельника
            // по воскресенье; «последняя» — от последнего понедельника
            // месяца до конца. Месяцы не выбраны — каждый месяц.
            final nth = this.nth;
            if (nth == null) return false;
            if (months.isNotEmpty && !months.contains(d.month)) {
              return false;
            }
            return days.contains(d.weekday) && _weekOfMonthIs(nth, d);
          default:
            return false; // yearly.everyN не используется
        }
      case RecurrenceMode.dayNofM:
        // Отсчёт: с начала (день = d.day) или с конца (1 = последний
        // день месяца).
        final target = fromEnd ? _lastDayOf(d) - d.day + 1 : d.day;
        if (!days.contains(target)) return false;
        // Месяцы заданы явно (старые правила) — фильтр по ним.
        // Иначе — интервал «каждого N месяца»: месяц подходит, если
        // его номер отстоит от января на кратное N (N=1 — каждый).
        if (months.isNotEmpty) return months.contains(d.month);
        return n <= 1 || (d.month - 1) % n == 0;
      case RecurrenceMode.nthWeekdayM:
        if (!_nthPositionOk(d)) return false;
        if (!nthWeekdays.contains(d.weekday)) return false;
        // Явные месяцы — фильтр; иначе интервал «каждого N месяца».
        if (months.isNotEmpty) return months.contains(d.month);
        return n <= 1 || (d.month - 1) % n == 0;
      case RecurrenceMode.dayOfMonth:
        // «С конца месяца» учитывается: 1 = последний день месяца.
        final dayToMatch = fromEnd ? _lastDayOf(d) - d.day + 1 : d.day;
        return days.contains(dayToMatch) && months.contains(d.month);
      case RecurrenceMode.nthWeekday:
        return _nthPositionOk(d) &&
            nthWeekdays.contains(d.weekday) &&
            months.contains(d.month);
    }
  }

  /// Ближайшее наступление строго ПОСЛЕ [from] (не включая сам from).
  /// null — дат нет (afterComplete, «31 февраля», предел до/после N).
  DateTime? nextAfter(
    DateTime from, {
    Duration horizon = const Duration(days: 3650),
  }) {
    if (!isCalendar) return null;

    // «После N раз»: N циклов уже выполнено — дат больше нет.
    final e = end;
    if (e != null &&
        e.kind == RecurrenceEndKind.after &&
        e.count != null &&
        doneCount >= e.count!) {
      return null;
    }

    var d = DateTime(from.year, from.month, from.day);
    final limit = from.add(horizon);
    while (d.isBefore(limit)) {
      d = DateTime(d.year, d.month, d.day + 1);
      if (matches(d)) {
        // «До даты»: сам день предела допустим, позже — нет.
        final until = e?.kind == RecurrenceEndKind.until ? e!.date : null;
        if (until != null) {
          final u = DateTime(until.year, until.month, until.day);
          if (d.isAfter(u)) return null;
        }
        return d;
      }
    }
    return null;
  }

  /// Подходит ли [date] правилу (для «Следующий повтор» руками).
  bool dateFits(DateTime date) => isCalendar && matches(date);

  /// Копия правила с новым счётчиком выполненных циклов — для учёта
  /// «после N раз» (правило immutable, счётчик меняется переписыванием).
  RecurrenceRule withDoneCount(int count) => RecurrenceRule(
    type: type,
    mode: mode,
    n: n,
    days: days,
    months: months,
    nth: nth,
    weekday: weekday,
    fromEnd: fromEnd,
    end: end,
    doneCount: count,
  );

  /// Дни недели nth-режимов («номер-день месяца»): новый формат —
  /// список days (1=пн..7=вс, несколько); старые правила хранили
  /// один день в weekday. Чтение объединяет оба формата.
  List<int> get nthWeekdays {
    if (days.isNotEmpty) return days;
    final w = weekday;
    return w == null ? const [] : [w];
  }

  // ── Помощники ─────────────────────────────────────────────────────

  /// Эталонная точка отсчёта шагов. 6 января 2020 — ПОНЕДЕЛЬНИК:
  /// недели считаются от понедельника, как в календаре (иначе
  /// «каждую 2-ю неделю» начиналась со среды — тест ловил).
  static final DateTime _anchor = DateTime(2020, 1, 6);

  int _diffDays(DateTime a, DateTime b) => DateTime(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime(a.year, a.month, a.day)).inDays;

  int _diffWeeks(DateTime a, DateTime b) => _diffDays(a, b) ~/ 7;

  int _lastDayOf(DateTime d) =>
      DateTime(d.year, d.month + 1, 0).day; // день 0 след. месяца = последний

  /// Позиция N-го дня недели в месяце: «d — первый/второй/.../
  /// последний [день недели] своего месяца». Сам день недели
  /// проверяется отдельно — их теперь может быть несколько.
  bool _nthPositionOk(DateTime d) {
    final nth = this.nth;
    if (nth == null) return false;
    switch (nth) {
      case Nth.first:
        return d.day <= 7;
      case Nth.second:
        return d.day > 7 && d.day <= 14;
      case Nth.third:
        return d.day > 14 && d.day <= 21;
      case Nth.fourth:
        return d.day > 21 && d.day <= 28;
      case Nth.last:
        return d.day + 7 > _lastDayOf(d);
    }
  }

  /// Принадлежит ли день d неделе [nth] месяца по календарю:
  /// недели заканчиваются воскресеньем. Первая — с 1-го числа по
  /// первое воскресенье; далее с понедельника по воскресенье.
  /// «Последняя» — от последнего понедельника месяца до конца месяца.
  bool _weekOfMonthIs(Nth nth, DateTime d) {
    if (nth == Nth.last) {
      final lastDay = _lastDayOf(d);
      final wd = DateTime(d.year, d.month, lastDay).weekday;
      final lastMonday = lastDay - (wd - 1);
      return d.day >= lastMonday;
    }
    final firstSunday = 1 + (7 - DateTime(d.year, d.month, 1).weekday) % 7;
    final idx = d.day <= firstSunday ? 1 : 2 + (d.day - firstSunday - 1) ~/ 7;
    switch (nth) {
      case Nth.first:
        return idx == 1;
      case Nth.second:
        return idx == 2;
      case Nth.third:
        return idx == 3;
      case Nth.fourth:
        return idx == 4;
      case Nth.last:
        return false; // обработан выше
    }
  }
}

/// Завершение повторений.
class RecurrenceEnd {
  const RecurrenceEnd.never()
    : kind = RecurrenceEndKind.never,
      count = null,
      date = null;
  const RecurrenceEnd.after(this.count)
    : kind = RecurrenceEndKind.after,
      date = null;
  const RecurrenceEnd.until(this.date)
    : kind = RecurrenceEndKind.until,
      count = null;

  final RecurrenceEndKind kind;
  final int? count;
  final DateTime? date;
}

enum RecurrenceEndKind { never, after, until }

// ── JSON-кодек ────────────────────────────────────────────────────────────

// ── JSON-кодек ────────────────────────────────────────────────────────────
//
// Одиночные функции (ruleFromJson/ruleToJson) оставлены. Задача хранит
// СПИСОК правил — rulesFromJson/rulesToJson.

/// Правило → карта для JSON (общая для одиночной и списковой записи).
Map<String, Object?> _ruleToMap(RecurrenceRule r) => {
  't': r.type.name,
  'm': r.mode.name,
  if (r.n != 1) 'n': r.n,
  if (r.days.isNotEmpty) 'days': r.days,
  if (r.months.isNotEmpty) 'months': r.months,
  if (r.nth != null) 'nth': r.nth!.name,
  if (r.weekday != null) 'wd': r.weekday,
  if (r.fromEnd) 'fe': true,
  if (r.end != null) 'end': _endToMap(r.end!),
  if (r.doneCount > 0) 'dc': r.doneCount,  
};

/// Карта → правило. null — карта битая (незнакомые имена значений).
RecurrenceRule? _ruleFromMap(Map<String, dynamic> m) {
  try {
    return RecurrenceRule(
      type: RecurrenceType.values.byName(m['t'] as String),
      mode: RecurrenceMode.values.byName(m['m'] as String),
      n: (m['n'] as num?)?.toInt() ?? 1,
      days: (m['days'] as List? ?? const [])
          .map((e) => (e as num).toInt())
          .toList(),
      months: (m['months'] as List? ?? const [])
          .map((e) => (e as num).toInt())
          .toList(),
      nth: m['nth'] == null ? null : Nth.values.byName(m['nth'] as String),
      weekday: (m['wd'] as num?)?.toInt(),
      fromEnd: (m['fe'] as bool?) ?? false,
      end: _endFromMap(
        m['end'] == null ? null : Map<String, dynamic>.from(m['end'] as Map),
      ),
      doneCount: (m['dc'] as num?)?.toInt() ?? 0,      
    );
  } catch (_) {
    return null;
  }
}

/// Одиночное правило: чтение. Ошибки — никогда: мусорный JSON → null.
RecurrenceRule? ruleFromJson(String json) {
  try {
    return _ruleFromMap(jsonDecode(json) as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
}

/// Одиночное правило: запись.
String ruleToJson(RecurrenceRule r) => jsonEncode(_ruleToMap(r));

/// СПИСОК правил → JSON-массив. Именно так повторы одной задачи
/// лежат в базе: [{"t":...},{...}].
String rulesToJson(List<RecurrenceRule> rules) =>
    jsonEncode([for (final r in rules) _ruleToMap(r)]);

/// JSON-массив → список правил. Мусор не ломает чтение: не массив
/// или битый JSON — пустой список; битый элемент пропускается, живые
/// остаются (та же философия, что у решателя вида).
List<RecurrenceRule> rulesFromJson(String json) {
  try {
    final raw = jsonDecode(json);
    if (raw is! List) return const [];
    final out = <RecurrenceRule>[];
    for (final e in raw) {
      if (e is Map) {
        final r = _ruleFromMap(Map<String, dynamic>.from(e));
        if (r != null) out.add(r);
      }
    }
    return out;
  } catch (_) {
    return const [];
  }
}

/// Окончание → карта для вложения в JSON правила.
Map<String, Object?>? _endToMap(RecurrenceEnd? e) {
  if (e == null) return null;
  switch (e.kind) {
    case RecurrenceEndKind.never:
      return {'k': 'never'};
    case RecurrenceEndKind.after:
      return {'k': 'after', 'c': e.count};
    case RecurrenceEndKind.until:
      return {'k': 'until', 'd': e.date!.toIso8601String()};
  }
}

/// Карта → окончание. Мусор — null (как у всего кодека).
RecurrenceEnd? _endFromMap(Map<String, dynamic>? m) {
  if (m == null) return null;
  try {
    switch (m['k'] as String) {
      case 'after':
        return RecurrenceEnd.after((m['c'] as num).toInt());
      case 'until':
        return RecurrenceEnd.until(DateTime.parse(m['d'] as String));
      default:
        return const RecurrenceEnd.never();
    }
  } catch (_) {
    return null;
  }
}

String endToJson(RecurrenceEnd e) => jsonEncode(_endToMap(e));

RecurrenceEnd? endFromJson(String json) {
  try {
    return _endFromMap(jsonDecode(json) as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
}

/// Ближайшее наступление среди всех правил строго ПОСЛЕ [from]:
/// у задачи несколько повторов — срок двигается по ближайшему из них.
/// null — ни одно правило не дало дату (или список пуст).
DateTime? nextAfterAll(Iterable<RecurrenceRule> rules, DateTime from) {
  DateTime? best;
  for (final r in rules) {
    final d = r.nextAfter(from);
    if (d != null && (best == null || d.isBefore(best))) best = d;
  }
  return best;
}
