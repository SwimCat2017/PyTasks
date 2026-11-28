// ─────────────────────────────────────────────────────────────────────────
// rule_text.dart — читаемое описание правила повтора на русском языке
//
// Чистая функция: правило → строка («Вторая суббота января и марта»).
// Ничего не рисует и не хранит, поэтому легко проверяется тестами.
// Потребуется списку повторов в редакторе: там задумано показывать
// каждый повтор текстом, а править — по нажатию на текст.
//
// Гарантия: функция НИКОГДА не бросает ошибок. Недообъяснённое
// правило (пустые дни/месяцы) и мусор из JSON дают краткую подпись
// типа («Еженедельно», «Ежемесячно»...) — как недообъяснённое правило
// не сохраняется в задаче.
// ─────────────────────────────────────────────────────────────────────────

import 'rule.dart';

// ── Словарики ──────────────────────────────────────────────────────────────

/// Короткие дни недели (1 = понедельник): «пн, ср и пт».
const List<String> _weekdayShort = ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'];

/// Полные дни недели: «вторая суббота».
const List<String> _weekdayFull = [
  'понедельник',
  'вторник',
  'среда',
  'четверг',
  'пятница',
  'суббота',
  'воскресенье',
];

/// Род дня недели: м/ж/с — чтобы согласовать «первый/первая/первое».
const List<String> _weekdayGender = ['м', 'м', 'ж', 'м', 'ж', 'ж', 'с'];

/// Месяцы в родительном падеже: «4 числа марта».
const List<String> _monthGenitive = [
  'января',
  'февраля',
  'марта',
  'апреля',
  'мая',
  'июня',
  'июля',
  'августа',
  'сентября',
  'октября',
  'ноября',
  'декабря',
];

/// Порядковые в трёх родах: первый/первая/первое … последний.
const List<String> _nthMasc = [
  'первый',
  'второй',
  'третий',
  'четвёртый',
  'последний',
];
const List<String> _nthFem = [
  'первая',
  'вторая',
  'третья',
  'четвёртая',
  'последняя',
];
const List<String> _nthNeut = [
  'первое',
  'второе',
  'третье',
  'четвёртое',
  'последнее',
];

/// Порядковые ж.р. в родительном падеже: «второй недели».
const List<String> _nthFemGen = [
  'первой',
  'второй',
  'третьей',
  'четвёртой',
  'последней',
];

// ── Помощники ──────────────────────────────────────────────────────────────

/// Русские формы числа: 1 день, 2 дня, 5 дней; 11 дней (исключение),
/// 21 день, 22 дня.
String _plural(int n, String one, String few, String many) {
  final m10 = n % 10;
  final m100 = n % 100;
  if (m10 == 1 && m100 != 11) return one;
  if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return few;
  return many;
}

/// Русские формы числа — наружу, для интерфейса («после N раз»).
String ruPlural(int n, String one, String few, String many) =>
    _plural(n, one, few, many);
    
/// Список через запятую, перед последним — «и»: «пн, ср и пт».
String _joinAnd(List<String> parts) {
  if (parts.isEmpty) return '';
  if (parts.length == 1) return parts.first;
  return '${parts.take(parts.length - 1).join(', ')} и ${parts.last}';
}

/// Месяцы-часть фразы: «каждого месяца», «марта и августа».
String _monthsPart(List<int> months) {
  final sorted = months.toList()..sort();
  if (sorted.length == 12) return 'каждого месяца';
  return _joinAnd([for (final m in sorted) _monthGenitive[m - 1]]);
}

/// Месяцы-часть фразы. Явный список (старые правила): «марта и
/// августа». Списка нет: интервал — «каждого месяца» (N=1) или
/// «каждого N месяца» (N>1).
String _everyMonthsPart(List<int> months, int interval) {
  if (months.isNotEmpty) return _monthsPart(months);
  if (interval > 1) return 'каждого $interval месяца';
  return 'каждого месяца';
}

/// «31 декабря 2026» — для окончания «до даты».
String _dateRu(DateTime d) =>
    '${d.day} ${_monthGenitive[d.month - 1]} ${d.year}';

/// Согласование порядкового с родом дня недели: «вторая суббота»,
/// «первое воскресенье», «последний понедельник».
String _ordinalFor(Nth nth, int weekday) {
  final i = Nth.values.indexOf(nth);
  switch (_weekdayGender[weekday - 1]) {
    case 'ж':
      return _nthFem[i];
    case 'с':
      return _nthNeut[i];
    default:
      return _nthMasc[i];
  }
}

/// Фраза «с конца месяца»: 1 → «в последний день», 2 → «2-й день
/// с конца», 3 → «3-й день с конца»…
String _fromEndPhrase(List<int> days) {
  final parts = <String>[];
  for (final k in days) {
    if (k <= 1) {
      parts.add('в последний день');
    } else {
      parts.add('$k-й день с конца');
    }
  }
  return parts.join(' и ');
}

bool _monthsOk(List<int> ms) =>
    ms.isNotEmpty && ms.every((m) => m >= 1 && m <= 12);

/// Первая буква — заглавная: строка становится подписью.
String _capitalize(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

// ── Главная функция ────────────────────────────────────────────────────────

/// Читаемое описание одного правила повтора.
String ruleToText(RecurrenceRule r) {
  final base = _describe(r);
  // К недообъяснённому правилу (серая подпись типа) ничего не лепим.
  if (base == _fallback(r.type)) return _capitalize(base);
  final e = r.end;

  // Прогресс серии — только у «после N раз»: видно, где правило в
  // своей серии. У «всегда» и «до даты» счётчик в текст не добавляем.
  String progress = '';
  if (e != null && e.kind == RecurrenceEndKind.after && r.doneCount > 0) {
    progress = ' (выполнено ${r.doneCount} '
        '${_plural(r.doneCount, 'раз', 'раза', 'раз')})';
  }

  if (e == null || e.kind == RecurrenceEndKind.never) {
    return _capitalize('$base$progress');
  }
  switch (e.kind) {
    case RecurrenceEndKind.after:
      final c = e.count ?? 0;
      return _capitalize(
        '$base, всего $c ${_plural(c, 'раз', 'раза', 'раз')}$progress',
      );
    case RecurrenceEndKind.until:
      return _capitalize('$base, до ${_dateRu(e.date!)}');
    case RecurrenceEndKind.never:
      return _capitalize(base);
  }
}

/// По режиму выбираем, КАК описывать; внутри — свои помощники.
String _describe(RecurrenceRule r) => switch (r.mode) {
  RecurrenceMode.everyN => _everyN(r),
  RecurrenceMode.weekdays => 'каждый будний день (пн–пт)',
  RecurrenceMode.dayNofM => _dayNofM(r),
  RecurrenceMode.nthWeekdayM || RecurrenceMode.nthWeekday => _nthWeekday(r),
  RecurrenceMode.dayOfMonth => _dayOfMonth(r),
  RecurrenceMode.afterComplete => _afterComplete(r),
};

String _everyN(RecurrenceRule r) {
  switch (r.type) {
    case RecurrenceType.daily:
      return r.n <= 1 ? 'каждый день' : 'каждый ${r.n}-й день';
    case RecurrenceType.weekly:
      if (r.days.isEmpty || !r.days.every((d) => d >= 1 && d <= 7)) {
        return _fallback(r.type); // недообъяснено или мусор
      }
      if (r.days.length == 7) {
        return r.n <= 1
            ? 'каждую неделю в любой день'
            : 'каждую ${r.n}-ю неделю в любой день';
      }
      final days = _joinAnd([
        for (final d in r.days.toList()..sort()) _weekdayShort[d - 1],
      ]);
      return r.n <= 1
          ? 'каждую неделю в $days'
          : 'каждую ${r.n}-ю неделю в $days';
    case RecurrenceType.monthly:
      // «Вт второй недели каждого месяца»: неделя месяца — по
      // календарю (недели кончаются воскресеньем; «последняя» — от
      // последнего понедельника месяца до конца).
      if (r.nth == null ||
          r.days.isEmpty ||
          !r.days.every((x) => x >= 1 && x <= 7)) {
        return _fallback(r.type);
      }
      if (r.months.isNotEmpty && !_monthsOk(r.months)) {
        return _fallback(r.type);
      }
      final wd = _joinAnd([
        for (final w in r.days.toList()..sort()) _weekdayShort[w - 1],
      ]);
      final nth = _nthFemGen[Nth.values.indexOf(r.nth!)];
      final months = r.months.isEmpty
          ? 'каждого месяца'
          : _monthsPart(r.months);
      return '$wd $nth недели $months';
    case RecurrenceType.yearly:
      return _fallback(r.type);
  }
}

String _dayNofM(RecurrenceRule r) {
  if (r.days.isEmpty) return _fallback(r.type);
  if (r.months.isNotEmpty && !_monthsOk(r.months)) {
    return _fallback(r.type); // мусорные месяцы из JSON
  }
  final every = _everyMonthsPart(r.months, r.n);
  if (r.fromEnd) {
    return '${_fromEndPhrase(r.days.toList()..sort())} $every';
  }
  final nums = r.days.toList()..sort();
  return '${_joinAnd([for (final d in nums) '$d'])} числа $every';
}

/// Общая фраза для monthly.nthWeekdayM и yearly.nthWeekday:
/// «вторая суббота января и марта».
String _nthWeekday(RecurrenceRule r) {
  final wds = r.nthWeekdays;
  if (r.nth == null || wds.isEmpty) return _fallback(r.type);
  if (wds.any((w) => w < 1 || w > 7)) return _fallback(r.type);
  if (r.months.isNotEmpty && !_monthsOk(r.months)) {
    return _fallback(r.type); // мусорные месяцы из JSON
  }
  // Ежегодным месяц обязателен (интервалов у них нет).
  if (r.type == RecurrenceType.yearly && r.months.isEmpty) {
    return _fallback(r.type);
  }
  // Несколько дней недели — каждый со своим порядковым:
  // «второй вторник и вторая пятница марта».
  final parts = [
    for (final w in wds.toList()..sort())
      '${_ordinalFor(r.nth!, w)} ${_weekdayFull[w - 1]}',
  ];
  return '${_joinAnd(parts)} ${_everyMonthsPart(r.months, r.n)}';
}

String _dayOfMonth(RecurrenceRule r) {
  if (r.days.isEmpty || !_monthsOk(r.months)) return _fallback(r.type);
  final dayNums = r.days.toList()..sort();
  final daysPhrase = _joinAnd([for (final d in dayNums) '$d']);
  if (r.fromEnd) {
    return 'каждый год ${_fromEndPhrase(dayNums)} ${_monthsPart(r.months)}';
  }
  return 'каждый год $daysPhrase ${_monthsPart(r.months)}';
}

String _afterComplete(RecurrenceRule r) {
  switch (r.type) {
    case RecurrenceType.daily:
      return 'вернуть через ${r.n} '
          '${_plural(r.n, 'день', 'дня', 'дней')} после завершения';
    case RecurrenceType.weekly:
      return 'вернуть через ${r.n} '
          '${_plural(r.n, 'неделю', 'недели', 'недель')} после завершения';
    case RecurrenceType.monthly:
      return 'вернуть через ${r.n} '
          '${_plural(r.n, 'месяц', 'месяца', 'месяцев')} после завершения';
    case RecurrenceType.yearly:
      return 'вернуть через ${r.n} '
          '${_plural(r.n, 'год', 'года', 'лет')} после завершения';
  }
}

/// Краткая подпись типа для недообъяснённых и несочетаемых правил.
String _fallback(RecurrenceType t) => switch (t) {
  RecurrenceType.daily => 'ежедневно',
  RecurrenceType.weekly => 'еженедельно',
  RecurrenceType.monthly => 'ежемесячно',
  RecurrenceType.yearly => 'ежегодно',
};

/// Краткая подпись типа — для карточек в режиме просмотра, у которых
/// правило ещё не настроено (в задачу такое не сохранится).
String ruleTypeText(RecurrenceType t) => _fallback(t);
