// ─────────────────────────────────────────────────────────────────────────
// date_key.dart — дата без времени и её ключ ('ГГГГ-ММ-ДД')
//
// Подход повторяет привычки (core/habit, note_completions.deadline_date):
// дата — это ДЕНЬ, часовые пояса не учитываем, сравниваем нормализованные
// год/месяц/день. Ключ — текст: он хранится в базе, сортируется как дата
// и читается обратно без арифметики с DateTime.
//
// Класса DateKey в проекте не было (у привычек ключ собирает приватная
// функция репозитория) — здесь эти же правила собраны в одном месте,
// чтобы календарь и тесты пользовались одним и тем же.
// ─────────────────────────────────────────────────────────────────────────

/// Дата без времени: год, месяц, день. Время отбрасываем — сравниваем
/// только день (UI_RULES §2).
DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Ключ дня: '2026-04-01'. Время суток не участвует.
String dateKeyOf(DateTime d) {
  final mm = d.month.toString().padLeft(2, '0');
  final dd = d.day.toString().padLeft(2, '0');
  return '${d.year}-$mm-$dd';
}

/// Ключ → дата (без времени). Мусор и несуществующие даты — null.
/// '2026-02-30' не существует: DateTime молча перенёс бы это на март,
/// поэтому проверяем, что разобранная дата совпадает с ключом.
DateTime? dateOfKey(String? key) {
  if (key == null || key.length != 10) return null;
  final parts = key.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  if (!isRealDate(y, m, d)) return null;
  return DateTime(y, m, d);
}

/// Существует ли такая календарная дата (30 февраля — нет).
bool isRealDate(int year, int month, int day) {
  if (month < 1 || month > 12) return false;
  if (day < 1 || day > 31) return false;
  final probe = DateTime(year, month, day);
  return probe.year == year && probe.month == month && probe.day == day;
}

/// Понедельник недели, в которую попадает дата (неделя — с понедельника).
DateTime mondayOf(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// Дата через n дней. Февраль и смена года нормализуются конструктором.
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Тот же ли это день (время не сравниваем).
bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Короткие названия месяцев (для меток недель): 'янв' … 'дек'.
const List<String> monthShortRu = <String>[
  'янв', 'фев', 'мар', 'апр', 'май', 'июн',
  'июл', 'авг', 'сен', 'окт', 'ноя', 'дек',
];

/// Полные названия месяцев (для заголовков блоков): 'январь' … 'декабрь'.
const List<String> monthFullRu = <String>[
  'январь', 'февраль', 'март', 'апрель', 'май', 'июнь',
  'июль', 'август', 'сентябрь', 'октябрь', 'ноябрь', 'декабрь',
];

/// Подписи дней недели: неделя с понедельника (UI_RULES §2).
const List<String> weekdayShortRu = <String>['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'];

/// Заголовок месяца для блока monthly: «Май 2026».
String monthTitleRu(int year, int month) {
  final name = monthFullRu[month - 1];
  final cap = name.isEmpty ? name : name[0].toUpperCase() + name.substring(1);
  return '$cap $year';
}

/// Дата в виде 'ДД.ММ.ГГГГ' — формат импорта и экспорта слоя.
String dateTextRu(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}.${d.year}';
}

/// 'ДД.ММ.ГГГГ' → ключ 'ГГГГ-ММ-ДД'. Мусор/несуществующая дата — null.
String? keyFromDateText(String text) {
  final m = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})$').firstMatch(text);
  if (m == null) return null;
  final d = int.parse(m.group(1)!);
  final mo = int.parse(m.group(2)!);
  final y = int.parse(m.group(3)!);
  if (!isRealDate(y, mo, d)) return null;
  return dateKeyOf(DateTime(y, mo, d));
}

/// Ключ → 'ДД.ММ.ГГГГ'. Мусор — пустая строка.
String dateTextRuFromKey(String key) {
  final d = dateOfKey(key);
  return d == null ? '' : dateTextRu(d);
}
