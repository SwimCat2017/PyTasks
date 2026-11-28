// ─────────────────────────────────────────────────────────────────────────
// review_repository.dart — единственная «дверь» к обзорам
//
// Обзоры — плоский список (не дерево): одна запись = тип + дата.
//   • типы обзоров (Прогноз, День, ...) — настройка программы: имя и
//     место в списке засеваются при открытии базы, читаются здесь;
//   • заголовки разделов обзоров — настройка программы: имя, порядок,
//     мягкое удаление. Блок обзора хранит uuid заголовка, поэтому
//     переименование меняет название во всех обзорах сразу;
//   • структурные блоки обзора — аналог свойств задачи: тип блока
//     хранится текстом (kind), значение — текстом. Новый тип блока не
//     требует изменения схемы базы;
//   • порядок блоков — строковые ключи (те же буквы, что у задач);
//   • признак «выделен» — поле блока, по умолчанию false.
//
// ОТМЕНА: одно СОХРАНЕНИЕ обзора = одна строка дневника (reviewUpdate)
// с полным состоянием «было/стало». Поэтому один Ctrl+Z отменяет всё
// сохранение целиком, сколько бы правок ни было сделано до него.
// Стопка отмены общая с задачами — её ведёт UndoManager.
//
// Пара «тип + дата» уникальна среди живых обзоров. Повтор запрещён:
// репозиторий бросает DuplicateReviewException, база дополнительно
// держит частичный уникальный индекс.
//
// ФИЛЬТР СПИСКА — настройка программы (settings 'review.filter'): типы,
// кратности неделя/месяц/год, дни до/после и галочка «По сроку «Прогноз»»
// (срок выделенного блока — дополнительная дата обзора). Отбор по датам —
// review_filter.dart; выборка и счётчик — listReviews/countReviews с
// параметром filter.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:convert'; // jsonEncode — текст записи дневника

import 'package:drift/drift.dart';

import '../calendar/date_key.dart' show dateKeyOf, dateOfKey;
import '../id/id_codec.dart';
import '../review/review_filter.dart';
import '../review/review_forecast.dart'
    show ReviewForecast, validateReviewForecastValue;
import 'app_database.dart';
import 'sort_keys.dart';

/// Типы структурных блоков обзора. Строки — значения колонки kind.
/// Список открыт: новый тип блока добавляется здесь, схема базы та же.
class ReviewBlockKinds {
  static const String text = 'text'; // текст (строка)
  static const String rating = 'rating'; // оценка (целое 0–5, 0 — без звёзд)
  static const String heading = 'heading'; // uuid заголовка из review_headings

  /// «Прогноз»: JSON в value (два текста, срок, процент «Сделано»).
  static const String forecast = 'forecast';
}

/// Пределы оценки обзора (аналог звёзд). 0 — «без звёзд»: пустые
/// звёзды блока, а не удаление блока.
const int reviewRatingMin = 0;
const int reviewRatingMax = 5;

/// Обзор с таким типом на такую дату уже есть. Сообщение — для
/// интерфейса (предупреждение), поэтому исключение отдельного типа.
class DuplicateReviewException implements Exception {
  const DuplicateReviewException(this.typeUuid, this.date);

  final String typeUuid;
  final String date;

  @override
  String toString() => 'Обзор этого типа на $date уже существует';
}

/// Заголовок раздела обзора используется в блоках: удалять нельзя, иначе
/// старые обзоры потеряют название раздела.
class ReviewHeadingInUseException implements Exception {
  const ReviewHeadingInUseException(this.name);

  final String name;

  @override
  String toString() => 'Заголовок «$name» используется в обзорах';
}

/// Блок в порядке отображения — вход для создания/сохранения обзора.
/// uuid необязателен: редактор передаёт uuid существующего блока, чтобы
/// репозиторий обновил его, а не пересоздавал.
class ReviewBlockInput {
  const ReviewBlockInput({
    this.uuid,
    required this.kind,
    required this.value,
    this.selected = false,
  });

  final String? uuid;
  final String kind;
  final String value;

  /// Признак «Выделен / Не выделен». По умолчанию не выделен.
  final bool selected;
}

/// Блок в состоянии обзора для дневника отмены/повтора.
class ReviewBlockState {
  const ReviewBlockState({
    required this.uuid,
    required this.kind,
    required this.value,
    required this.sortKey,
    this.selected = false,
  });

  final String uuid;
  final String kind;
  final String value;
  final String sortKey;
  final bool selected;

  factory ReviewBlockState.fromJson(Map<String, dynamic> json) {
    return ReviewBlockState(
      uuid: json['uuid'] as String,
      kind: json['kind'] as String,
      value: json['value'] as String? ?? '',
      sortKey: json['sortKey'] as String,
      // Старые записи дневника признака не знали — по умолчанию не выделен.
      selected: json['selected'] as bool? ?? false,
    );
  }

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'kind': kind,
    'value': value,
    'sortKey': sortKey,
    'selected': selected,
  };
}

/// Полное состояние обзора: тип, дата и блоки по порядку. Именно оно
/// лежит в дневнике («было» и «стало»), поэтому отмена/повтор
/// возвращают обзор целиком — со всеми блоками и их порядком.
class ReviewState {
  const ReviewState({
    required this.typeUuid,
    required this.date,
    required this.blocks,
  });

  final String typeUuid; // uuid строкой
  final String date; // ключ 'ГГГГ-ММ-ДД'
  final List<ReviewBlockState> blocks;

  factory ReviewState.fromJson(Object? raw) {
    final map = (raw as Map).cast<String, dynamic>();
    final blocks = (map['blocks'] as List<dynamic>?) ?? const <dynamic>[];
    return ReviewState(
      typeUuid: map['typeUuid'] as String,
      date: map['date'] as String,
      blocks: [
        for (final b in blocks)
          ReviewBlockState.fromJson((b as Map).cast<String, dynamic>()),
      ],
    );
  }

  Map<String, Object?> toJson() => {
    'typeUuid': typeUuid,
    'date': date,
    'blocks': [for (final b in blocks) b.toJson()],
  };
}

/// Строка списка обзоров: обзор, его тип и блоки. Тип может быть null,
/// только если строку типа когда-то удалили безвозвратно; живой тип
/// находится всегда. Порядок строк задаёт запрос (дата по убыванию, тип по
/// ключу). Блоки — содержимое карточки списка (только выделенные блоки и
/// заголовки над ними).
class ReviewEntry {
  const ReviewEntry({
    required this.review,
    required this.type,
    this.blocks = const [],
  });

  final Review review;
  final ReviewType? type;
  final List<ReviewBlock> blocks;
}

class ReviewRepository {
  ReviewRepository(this._db);

  final AppDatabase _db;

  /// Номер устройства (16 байт) — как в NoteRepository: читаем один раз.
  Uint8List? _deviceIdCache;

  // ── Типы обзоров ────────────────────────────────────────────────────────

  /// Живые типы обзоров в порядке списка (имя и место — настройки
  /// программы). Новый обзор выбирает тип отсюда.
  Future<List<ReviewType>> reviewTypes() {
    final query = _db.select(_db.reviewTypes)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.asc(t.sortKey)]);
    return query.get();
  }

  /// Тип обзора по uuid — в том числе мягко удалённый: обзоры удалённого
  /// типа продолжают показывать его имя.
  Future<ReviewType?> reviewTypeByUuid(Uint8List uuid) {
    final query = _db.select(
      _db.reviewTypes,
    )..where((t) => t.uuid.equals(uuid));
    return query.getSingleOrNull();
  }

  /// Переименовать тип обзора. Это настройка ПРОГРАММЫ, а не действие
  /// пользователя: в дневник отмены не пишется (как правки слоёв
  /// календаря). Пустое имя (после trim) не сохраняем — остаётся прежнее.
  Future<void> renameReviewType(Uint8List uuid, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final type = await reviewTypeByUuid(uuid);
    if (type == null || type.name == trimmed) return;
    await (_db.update(_db.reviewTypes)..where((t) => t.uuid.equals(uuid)))
        .write(
          ReviewTypesCompanion(
            name: Value(trimmed),
            updatedAt: Value(DateTime.now()),
          ),
        );
  }

  /// Сдвиг типа по порядку: -1 — выше, +1 — ниже, 0 — ничего.
  /// Ключ пересчитывается между новыми соседями (буквенный, как у задач).
  Future<void> moveReviewType(Uint8List uuid, int delta) async {
    if (delta == 0) return;
    final types = await reviewTypes();
    final id = bytesToUuid(uuid);
    final from = types.indexWhere((t) => bytesToUuid(t.uuid) == id);
    if (from < 0) return;
    final to = from + delta;
    if (to < 0 || to >= types.length) return;

    final rest = <ReviewType>[...types]..removeAt(from);
    final lower = to > 0 ? rest[to - 1].sortKey : null;
    final upper = to < rest.length ? rest[to].sortKey : null;
    final key = sortKeyBetween(lower, upper);

    await (_db.update(_db.reviewTypes)..where((t) => t.uuid.equals(uuid)))
        .write(
          ReviewTypesCompanion(
            sortKey: Value(key),
            updatedAt: Value(DateTime.now()),
          ),
        );
  }

  // ── Заголовки разделов ─────────────────────────────────────────────────

  /// Живые заголовки в порядке списка. Именно в этом порядке они
  /// предлагаются при добавлении блока-заголовка.
  Future<List<ReviewHeading>> reviewHeadings() {
    final query = _db.select(_db.reviewHeadings)
      ..where((h) => h.deletedAt.isNull())
      ..orderBy([(h) => OrderingTerm.asc(h.sortKey)]);
    return query.get();
  }

  /// Заголовок по uuid — в том числе мягко удалённый: старые обзоры
  /// продолжают показывать его название.
  Future<ReviewHeading?> reviewHeadingByUuid(Uint8List uuid) {
    final query = _db.select(
      _db.reviewHeadings,
    )..where((h) => h.uuid.equals(uuid));
    return query.getSingleOrNull();
  }

  /// Названия ВСЕХ заголовков (включая мягко удалённые) по uuid строкой —
  /// для содержимого карточек списка: раздел старого обзора показывается
  /// даже после того, как заголовок убрали из настройки.
  Future<Map<String, String>> reviewHeadingNames() async {
    final rows = await _db.select(_db.reviewHeadings).get();
    return {for (final h in rows) bytesToUuid(h.uuid): h.name};
  }

  /// Создать заголовок в конце списка. Пустое имя не создаём.
  Future<ReviewHeading> createReviewHeading(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Имя заголовка не может быть пустым');
    }
    final headings = await reviewHeadings();
    final last = headings.isEmpty ? null : headings.last.sortKey;
    final now = DateTime.now();
    final uuid = newIdBytes();
    final id = await _db
        .into(_db.reviewHeadings)
        .insert(
          ReviewHeadingsCompanion.insert(
            uuid: uuid,
            name: Value(trimmed),
            sortKey: Value(sortKeyBetween(last, null)),
            createdAt: now,
            updatedAt: now,
          ),
        );
    final created = await (_db.select(
      _db.reviewHeadings,
    )..where((h) => h.id.equals(id))).getSingle();
    return created;
  }

  /// Переименовать заголовок. Пустое имя (после trim) не сохраняем —
  /// остаётся прежнее. Обзоры хранят uuid, поэтому название меняется в них
  /// само при следующем показе.
  Future<void> renameReviewHeading(Uint8List uuid, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final heading = await reviewHeadingByUuid(uuid);
    if (heading == null || heading.name == trimmed) return;
    await (_db.update(_db.reviewHeadings)..where((h) => h.uuid.equals(uuid)))
        .write(
          ReviewHeadingsCompanion(
            name: Value(trimmed),
            updatedAt: Value(DateTime.now()),
          ),
        );
  }

  /// Сдвиг заголовка по порядку: -1 — выше, +1 — ниже, 0 — ничего.
  Future<void> moveReviewHeading(Uint8List uuid, int delta) async {
    if (delta == 0) return;
    final headings = await reviewHeadings();
    final id = bytesToUuid(uuid);
    final from = headings.indexWhere((h) => bytesToUuid(h.uuid) == id);
    if (from < 0) return;
    final to = from + delta;
    if (to < 0 || to >= headings.length) return;

    final rest = <ReviewHeading>[...headings]..removeAt(from);
    final lower = to > 0 ? rest[to - 1].sortKey : null;
    final upper = to < rest.length ? rest[to].sortKey : null;
    final key = sortKeyBetween(lower, upper);

    await (_db.update(_db.reviewHeadings)..where((h) => h.uuid.equals(uuid)))
        .write(
          ReviewHeadingsCompanion(
            sortKey: Value(key),
            updatedAt: Value(DateTime.now()),
          ),
        );
  }

  /// Используется ли заголовок хотя бы в одном блоке (включая блоки
  /// мягко удалённых обзоров: их ещё можно вернуть).
  Future<bool> isReviewHeadingUsed(Uint8List uuid) async {
    final value = bytesToUuid(uuid);
    final query = _db.select(_db.reviewBlocks)..where(
      (b) =>
          b.kind.equals(ReviewBlockKinds.heading) & b.value.equals(value),
    );
    return (await query.get()).isNotEmpty;
  }

  /// Мягко удалить заголовок. Используемый заголовок удалить нельзя —
  /// ReviewHeadingInUseException.
  Future<void> deleteReviewHeading(Uint8List uuid) async {
    final heading = await reviewHeadingByUuid(uuid);
    if (heading == null || heading.deletedAt != null) return;
    if (await isReviewHeadingUsed(uuid)) {
      throw ReviewHeadingInUseException(heading.name);
    }
    final now = DateTime.now();
    await (_db.update(_db.reviewHeadings)..where((h) => h.uuid.equals(uuid)))
        .write(
          ReviewHeadingsCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
          ),
        );
  }

  // ── Чтение ──────────────────────────────────────────────────────────────

  /// Обзор по «паспортному» номеру, в том числе мягко удалённый.
  Future<Review?> findByUuid(Uint8List uuid) {
    final query = _db.select(_db.reviews)..where((r) => r.uuid.equals(uuid));
    return query.getSingleOrNull();
  }

  /// Страница плоского списка: свежие даты сверху, в рамках одной даты —
  /// типы в порядке настроек программы. offset/limit — ленивая подгрузка.
  /// Блоки всей страницы читаются ОДНИМ запросом: карточка списка показывает
  /// содержимое обзора.
  ///
  /// [filter] — фильтр списка (настройка программы). Выключенный или
  /// отсутствующий — обычный список. Включённый: сначала отбираются обзоры
  /// выбранных типов, затем по датам (review_filter.dart), и уже из
  /// отобранных режется страница — догрузка и счётчик идут по тому же
  /// правилу. [today] — день отсчёта кратностей; в работе — сегодняшний,
  /// параметр открыт для тестов.
  Future<List<ReviewEntry>> listReviews({
    int offset = 0,
    int limit = 100,
    ReviewFilter? filter,
    DateTime? today,
  }) async {
    if (filter != null && filter.enabled) {
      final matched = await _filteredReviewRows(
        filter: filter,
        today: today ?? DateTime.now(),
      );
      return _withBlocks(matched.skip(offset).take(limit).toList());
    }

    final query = _db.select(_db.reviews).join([
      leftOuterJoin(
        _db.reviewTypes,
        _db.reviewTypes.uuid.equalsExp(_db.reviews.typeUuid),
      ),
    ]);
    query
      ..where(_db.reviews.deletedAt.isNull())
      ..orderBy([
        OrderingTerm.desc(_db.reviews.date),
        // Тип, чей ключ порядка меньше, идёт выше. У неизвестного типа
        // ключа нет — он окажется первым (NULL в SQLite), но это
        // возможно лишь при поломке ссылки, не в обычной работе.
        OrderingTerm.asc(_db.reviewTypes.sortKey),
        OrderingTerm.asc(_db.reviews.id),
      ])
      ..limit(limit, offset: offset);
    final rows = await query.get();
    return _withBlocks([
      for (final row in rows)
        ReviewEntry(
          review: row.readTable(_db.reviews),
          type: row.readTableOrNull(_db.reviewTypes),
        ),
    ]);
  }

  /// Сколько живых обзоров — для ленивого списка (догрузка «есть ещё?»).
  /// С включённым фильтром — сколько под него подходит.
  Future<int> countReviews({ReviewFilter? filter, DateTime? today}) async {
    if (filter != null && filter.enabled) {
      return (await _filteredReviewRows(
        filter: filter,
        today: today ?? DateTime.now(),
      )).length;
    }
    final count = _db.reviews.id.count();
    final query = _db.selectOnly(_db.reviews)
      ..addColumns([count])
      ..where(_db.reviews.deletedAt.isNull());
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  /// Обзоры, подходящие под включённый фильтр, в обычном порядке списка:
  /// по типам отбирает SQL, по датам — чистое правило review_filter.dart.
  /// Дополнительно при галочке читаются сроки ВЫДЕЛЕННЫХ «Прогнозов» —
  /// это вторые даты обзора. Содержимое карточек здесь не читается: его
  /// берём только для показанной страницы.
  Future<List<ReviewEntry>> _filteredReviewRows({
    required ReviewFilter filter,
    required DateTime today,
  }) async {
    final typeUuids = <Uint8List>[];
    for (final raw in filter.typeUuids) {
      try {
        typeUuids.add(uuidToBytes(raw));
      } on FormatException {
        continue; // мусор в настройке не должен ронять список
      }
    }
    if (typeUuids.isEmpty) return const [];

    final query = _db.select(_db.reviews).join([
      leftOuterJoin(
        _db.reviewTypes,
        _db.reviewTypes.uuid.equalsExp(_db.reviews.typeUuid),
      ),
    ]);
    query
      ..where(
        _db.reviews.deletedAt.isNull() &
            _db.reviews.typeUuid.isIn(typeUuids),
      )
      ..orderBy([
        OrderingTerm.desc(_db.reviews.date),
        OrderingTerm.asc(_db.reviewTypes.sortKey),
        OrderingTerm.asc(_db.reviews.id),
      ]);
    final rows = await query.get();
    final entries = <ReviewEntry>[];
    // Сроки выделенных «Прогнозов» нужны только при отмеченной галочке:
    // они — дополнительные даты обзора для фильтра. Читаем по тем же
    // типам, что и строки, без перечисления uuid (не упираемся в предел
    // переменных SQL).
    final forecastDues = filter.forecast
        ? await _selectedForecastDues(typeUuids)
        : const <String, List<DateTime>>{};
    for (final row in rows) {
      final review = row.readTable(_db.reviews);
      final date = dateOfKey(review.date);
      var matches =
          date != null &&
          reviewDateMatchesFilter(date: date, today: today, filter: filter);
      if (!matches && filter.forecast) {
        final dues =
            forecastDues[bytesToUuid(review.uuid)] ?? const <DateTime>[];
        matches = dues.any(
          (due) => reviewDateMatchesFilter(
            date: due,
            today: today,
            filter: filter,
          ),
        );
      }
      if (!matches) continue;
      entries.add(
        ReviewEntry(review: review, type: row.readTableOrNull(_db.reviewTypes)),
      );
    }
    return entries;
  }

  /// Сроки ВЫДЕЛЕННЫХ блоков «Прогноз» по обзорам (uuid строкой) —
  /// только живые обзоры выбранных типов. Испорченные значения
  /// пропускаем: фильтр не должен ронять список.
  Future<Map<String, List<DateTime>>> _selectedForecastDues(
    List<Uint8List> typeUuids,
  ) async {
    if (typeUuids.isEmpty) return const <String, List<DateTime>>{};
    final query = _db.select(_db.reviewBlocks).join([
      innerJoin(
        _db.reviews,
        _db.reviews.uuid.equalsExp(_db.reviewBlocks.reviewUuid),
      ),
    ]);
    query.where(
      _db.reviews.deletedAt.isNull() &
          _db.reviews.typeUuid.isIn(typeUuids) &
          _db.reviewBlocks.kind.equals(ReviewBlockKinds.forecast) &
          _db.reviewBlocks.selected.equals(true),
    );
    final rows = await query.get();
    final result = <String, List<DateTime>>{};
    for (final row in rows) {
      final block = row.readTable(_db.reviewBlocks);
      final due = ReviewForecast.fromValue(block.value).due;
      if (due == null) continue;
      result
          .putIfAbsent(bytesToUuid(block.reviewUuid), () => <DateTime>[])
          .add(due);
    }
    return result;
  }

  /// Добавить содержимое карточек: блоки всей страницы одним запросом.
  Future<List<ReviewEntry>> _withBlocks(List<ReviewEntry> entries) async {
    if (entries.isEmpty) return entries;

    final blockQuery = _db.select(_db.reviewBlocks)
      ..where(
        (b) => b.reviewUuid.isIn([
          for (final entry in entries) entry.review.uuid,
        ]),
      )
      ..orderBy([(b) => OrderingTerm.asc(b.sortKey)]);
    final blocks = await blockQuery.get();
    if (blocks.isEmpty) return entries;

    final byReview = <String, List<ReviewBlock>>{};
    for (final block in blocks) {
      byReview.putIfAbsent(bytesToUuid(block.reviewUuid), () => []).add(block);
    }
    return [
      for (final entry in entries)
        ReviewEntry(
          review: entry.review,
          type: entry.type,
          blocks: byReview[bytesToUuid(entry.review.uuid)] ?? const [],
        ),
    ];
  }

  // ── Фильтр списка ───────────────────────────────────────────────────────

  /// Настройки фильтра списка обзоров. Строки в settings нет или она
  /// испорчена — значения по умолчанию: фильтр выключен, отмечены ВСЕ
  /// живые типы, периоды и дни — 0. Пустой набор типов сохранённой
  /// настройки НЕ пополняется: это осознанный выбор «никаких типов».
  Future<ReviewFilter> reviewFilter() async {
    final saved = ReviewFilter.fromJsonString(
      await _readSetting(reviewFilterSettingKey),
    );
    if (saved != null) return saved;
    final types = await reviewTypes();
    return ReviewFilter(
      typeUuids: {for (final t in types) bytesToUuid(t.uuid)},
    );
  }

  /// Сохранить настройки фильтра. Это настройка программы — в дневник
  /// отмены не пишется (как типы и заголовки обзоров).
  Future<void> saveReviewFilter(ReviewFilter filter) async {
    await _writeSetting(reviewFilterSettingKey, filter.toJsonString());
  }

  Future<String?> _readSetting(String key) async {
    final query = _db.select(_db.settings)..where((s) => s.key.equals(key));
    return (await query.getSingleOrNull())?.value;
  }

  Future<void> _writeSetting(String key, String value) async {
    await _db.into(_db.settings).insertOnConflictUpdate(
      SettingsCompanion.insert(key: key, value: value),
    );
  }

  /// Блоки обзора в порядке отображения.
  Future<List<ReviewBlock>> blocksOf(Uint8List reviewUuid) {
    final query = _db.select(_db.reviewBlocks)
      ..where((b) => b.reviewUuid.equals(reviewUuid))
      ..orderBy([(b) => OrderingTerm.asc(b.sortKey)]);
    return query.get();
  }

  /// Полное состояние обзора (для редактора и отмены). null — нет обзора.
  Future<ReviewState?> stateOf(Uint8List reviewUuid) async {
    final review = await findByUuid(reviewUuid);
    if (review == null) return null;
    return _stateOf(review);
  }

  /// Обзоры-источники для «Саммари»: живые, дата в диапазоне
  /// [dateFrom]..[dateTo] включительно (ключи 'ГГГГ-ММ-ДД'), только
  /// выбранные типы, кроме [exceptUuid] (сам редактируемый обзор).
  /// Порядок — от старых дат к новым, внутри даты — порядок типов из
  /// настроек; блоки каждой строки — в порядке отображения.
  Future<List<ReviewEntry>> reviewsForSummary({
    required String dateFrom,
    required String dateTo,
    required List<Uint8List> typeUuids,
    Uint8List? exceptUuid,
  }) async {
    if (typeUuids.isEmpty) return const [];
    final query = _db.select(_db.reviews).join([
      leftOuterJoin(
        _db.reviewTypes,
        _db.reviewTypes.uuid.equalsExp(_db.reviews.typeUuid),
      ),
    ]);
    var where = _db.reviews.deletedAt.isNull() &
        _db.reviews.date.isBiggerOrEqualValue(dateFrom) &
        _db.reviews.date.isSmallerOrEqualValue(dateTo) &
        _db.reviews.typeUuid.isIn(typeUuids);
    if (exceptUuid != null) {
      where = where & _db.reviews.uuid.equals(exceptUuid).not();
    }
    query
      ..where(where)
      ..orderBy([
        OrderingTerm.asc(_db.reviews.date),
        OrderingTerm.asc(_db.reviewTypes.sortKey),
        OrderingTerm.asc(_db.reviews.id),
      ]);
    final rows = await query.get();
    final entries = [
      for (final row in rows)
        ReviewEntry(
          review: row.readTable(_db.reviews),
          type: row.readTableOrNull(_db.reviewTypes),
        ),
    ];
    if (entries.isEmpty) return entries;

    final blockQuery = _db.select(_db.reviewBlocks)
      ..where(
        (b) => b.reviewUuid.isIn([
          for (final entry in entries) entry.review.uuid,
        ]),
      )
      ..orderBy([(b) => OrderingTerm.asc(b.sortKey)]);
    final blocks = await blockQuery.get();
    if (blocks.isEmpty) return entries;

    final byReview = <String, List<ReviewBlock>>{};
    for (final block in blocks) {
      byReview.putIfAbsent(bytesToUuid(block.reviewUuid), () => []).add(block);
    }
    return [
      for (final entry in entries)
        ReviewEntry(
          review: entry.review,
          type: entry.type,
          blocks: byReview[bytesToUuid(entry.review.uuid)] ?? const [],
        ),
    ];
  }

  // ── Создание и сохранение ───────────────────────────────────────────────

  /// Создать обзор: тип + дата (время отбрасывается). Повтор пары
  /// «тип + дата» — DuplicateReviewException.
  Future<Review> createReview({
    required Uint8List typeUuid,
    required DateTime date,
    List<ReviewBlockInput> blocks = const [],
  }) {
    return _db.transaction(() async {
      await _requireType(typeUuid);
      final key = dateKeyOf(date);
      await _ensureDateFree(typeUuid: typeUuid, date: key);
      _validateBlocks(blocks);

      final now = DateTime.now();
      final uuid = newIdBytes();
      final id = await _db
          .into(_db.reviews)
          .insert(
            ReviewsCompanion.insert(
              uuid: uuid,
              typeUuid: typeUuid,
              date: key,
              createdAt: now,
              updatedAt: now,
            ),
          );

      var prevKey = '';
      for (final input in blocks) {
        final sortKey = prevKey.isEmpty
            ? firstSortKey()
            : sortKeyBetween(prevKey, null);
        prevKey = sortKey;
        await _db
            .into(_db.reviewBlocks)
            .insert(
              ReviewBlocksCompanion.insert(
                uuid: newIdBytes(),
                reviewUuid: uuid,
                kind: input.kind,
                value: Value(input.value),
                sortKey: Value(sortKey),
                selected: Value(input.selected),
                createdAt: now,
                updatedAt: now,
              ),
            );
      }

      final created = await _findById(id);
      await _journal(
        opType: OpTypes.reviewCreate,
        entityUuid: uuid,
        payload: (await _stateOf(created!)).toJson(),
      );
      return created;
    });
  }

  /// Сохранить обзор ЦЕЛИКОМ: тип, дата и блоки по порядку. Одно
  /// сохранение = одна запись дневника, даже если внутри изменено много
  /// всего: Ctrl+Z вернёт обзор к состоянию до сохранения.
  ///
  /// Блоки перечислены в порядке отображения; ключи порядка назначаются
  /// заново. Блок с переданным uuid обновляется на месте, новые
  /// создаются, отсутствующие в списке — удаляются.
  ///
  /// Ничего не изменилось (тот же тип, дата и значения блоков по
  /// порядку) — не действие: ни записи в базу, ни строки в дневник.
  Future<void> saveReview(
    Uint8List reviewUuid, {
    required Uint8List typeUuid,
    required DateTime date,
    required List<ReviewBlockInput> blocks,
  }) {
    return _db.transaction(() async {
      final review = await findByUuid(reviewUuid);
      if (review == null || review.deletedAt != null) {
        throw StateError(
          'Обзор ${bytesToUuid(reviewUuid)} не найден или удалён',
        );
      }
      await _requireType(typeUuid);
      final key = dateKeyOf(date);

      final before = await _stateOf(review);
      if (before.typeUuid == bytesToUuid(typeUuid) &&
          before.date == key &&
          _sameBlockValues(before.blocks, blocks)) {
        return;
      }

      await _ensureDateFree(
        typeUuid: typeUuid,
        date: key,
        exceptId: review.id,
      );
      _validateBlocks(blocks);

      final now = DateTime.now();
      await (_db.update(_db.reviews)..where((r) => r.id.equals(review.id)))
          .write(
            ReviewsCompanion(
              typeUuid: Value(typeUuid),
              date: Value(key),
              updatedAt: Value(now),
              version: Value(review.version + 1),
            ),
          );

      final existing = await blocksOf(reviewUuid);
      final byUuid = {for (final b in existing) bytesToUuid(b.uuid): b};
      final keptIds = <int>{};
      final afterBlocks = <ReviewBlockState>[];
      var prevKey = '';

      for (final input in blocks) {
        final sortKey = prevKey.isEmpty
            ? firstSortKey()
            : sortKeyBetween(prevKey, null);
        prevKey = sortKey;

        ReviewBlock? reuse;
        final given = input.uuid;
        if (given != null) {
          final row = byUuid[given];
          if (row != null && !keptIds.contains(row.id)) reuse = row;
        }

        final reused = reuse;
        if (reused != null) {
          keptIds.add(reused.id);
          await (_db.update(_db.reviewBlocks)
                ..where((b) => b.id.equals(reused.id)))
              .write(
                ReviewBlocksCompanion(
                  kind: Value(input.kind),
                  value: Value(input.value),
                  sortKey: Value(sortKey),
                  selected: Value(input.selected),
                  updatedAt: Value(now),
                ),
              );
          afterBlocks.add(
            ReviewBlockState(
              uuid: bytesToUuid(reused.uuid),
              kind: input.kind,
              value: input.value,
              sortKey: sortKey,
              selected: input.selected,
            ),
          );
        } else {
          final blockUuid = newIdBytes();
          await _db
              .into(_db.reviewBlocks)
              .insert(
                ReviewBlocksCompanion.insert(
                  uuid: blockUuid,
                  reviewUuid: reviewUuid,
                  kind: input.kind,
                  value: Value(input.value),
                  sortKey: Value(sortKey),
                  selected: Value(input.selected),
                  createdAt: now,
                  updatedAt: now,
                ),
              );
          afterBlocks.add(
            ReviewBlockState(
              uuid: bytesToUuid(blockUuid),
              kind: input.kind,
              value: input.value,
              sortKey: sortKey,
              selected: input.selected,
            ),
          );
        }
      }

      // Всё, чего нет в новом списке, — удалить.
      for (final b in existing) {
        if (keptIds.contains(b.id)) continue;
        await (_db.delete(_db.reviewBlocks)..where((x) => x.id.equals(b.id)))
            .go();
      }

      await _journal(
        opType: OpTypes.reviewUpdate,
        entityUuid: reviewUuid,
        payload: {
          'before': before.toJson(),
          'after': ReviewState(
            typeUuid: bytesToUuid(typeUuid),
            date: key,
            blocks: afterBlocks,
          ).toJson(),
        },
      );
    });
  }

  /// Восстановить состояние обзора ТОЧНО как в дневнике (отмена/повтор).
  /// Ничего не пересчитывает: uuid и ключи блоков — из состояния.
  /// Обзор мягко удалён — состояние всё равно восстановится (отмена
  /// удаления не пользуется этим методом, но повтор правки после
  /// восстановления — пользуется).
  Future<void> applyState(Uint8List reviewUuid, ReviewState state) {
    return _db.transaction(() async {
      final review = await findByUuid(reviewUuid);
      if (review == null) return; // обзора нет — применять не к чему

      // Дата в состоянии — уже ключ 'ГГГГ-ММ-ДД'; проверяем, что он
      // существует в календаре, и пишем строкой (как в saveReview).
      final key = state.date;
      if (dateOfKey(key) == null) {
        throw ArgumentError('Некорректная дата обзора: "$key"');
      }
      final typeUuid = uuidToBytes(state.typeUuid);
      await _requireType(typeUuid);

      final before = await _stateOf(review);
      final now = DateTime.now();

      await (_db.update(_db.reviews)..where((r) => r.id.equals(review.id)))
          .write(
            ReviewsCompanion(
              typeUuid: Value(typeUuid),
              date: Value(key),
              updatedAt: Value(now),
              version: Value(review.version + 1),
            ),
          );

      await (_db.delete(
        _db.reviewBlocks,
      )..where((b) => b.reviewUuid.equals(reviewUuid))).go();

      for (final b in state.blocks) {
        _validateBlock(b.kind, b.value);
        await _db
            .into(_db.reviewBlocks)
            .insert(
              ReviewBlocksCompanion.insert(
                uuid: uuidToBytes(b.uuid),
                reviewUuid: reviewUuid,
                kind: b.kind,
                value: Value(b.value),
                sortKey: Value(b.sortKey),
                selected: Value(b.selected),
                createdAt: now,
                updatedAt: now,
              ),
            );
      }

      await _journal(
        opType: OpTypes.reviewUpdate,
        entityUuid: reviewUuid,
        payload: {'before': before.toJson(), 'after': state.toJson()},
      );
    });
  }

  // ── Удаление и восстановление ────────────────────────────────────────────

  /// Мягко удалить обзор: пометка deletedAt вместо стирания. Блоки
  /// остаются — восстановление вернёт обзор целиком.
  Future<void> deleteReview(Uint8List uuid) {
    return _db.transaction(() async {
      final review = await findByUuid(uuid);
      if (review == null || review.deletedAt != null) {
        throw StateError('Обзор ${bytesToUuid(uuid)} не найден или уже удалён');
      }
      final now = DateTime.now();
      await (_db.update(_db.reviews)..where((r) => r.id.equals(review.id)))
          .write(
            ReviewsCompanion(
              deletedAt: Value(now),
              updatedAt: Value(now),
              version: Value(review.version + 1),
            ),
          );
      await _journal(
        opType: OpTypes.reviewDelete,
        entityUuid: uuid,
        payload: {'uuid': bytesToUuid(uuid)},
      );
    });
  }

  /// Вернуть обзор из корзины. Если пара «тип + дата» уже занята живым
  /// обзором — DuplicateReviewException (в отмене такого быть не может,
  /// там проверяет restoreIfDeleted).
  Future<void> restoreReview(Uint8List uuid) {
    return _db.transaction(() async {
      final review = await findByUuid(uuid);
      if (review == null) {
        throw StateError('Обзор ${bytesToUuid(uuid)} не найден');
      }
      if (review.deletedAt == null) {
        throw StateError('Обзор ${bytesToUuid(uuid)} не удалён');
      }
      if (await _dateTaken(
        typeUuid: review.typeUuid,
        date: review.date,
        exceptId: review.id,
      )) {
        throw DuplicateReviewException(
          bytesToUuid(review.typeUuid),
          review.date,
        );
      }
      await (_db.update(_db.reviews)..where((r) => r.id.equals(review.id)))
          .write(
            ReviewsCompanion(
              deletedAt: const Value(null),
              updatedAt: Value(DateTime.now()),
              version: Value(review.version + 1),
            ),
          );
      await _journal(
        opType: OpTypes.reviewRestore,
        entityUuid: uuid,
        payload: {'uuid': bytesToUuid(uuid)},
      );
    });
  }

  // ── Методы для откатчика (UndoManager) ───────────────────────────────────
  //
  // «Осторожные» варианты: не ругаются, если обзор уже в нужном
  // состоянии, а тихо пропускают. Возвращают true, если что-то сделали.

  /// Удалить обзор, если он жив. Нет или уже в корзине — false.
  Future<bool> deleteIfAlive(Uint8List uuid) async {
    final review = await findByUuid(uuid);
    if (review == null || review.deletedAt != null) return false;
    await deleteReview(uuid);
    return true;
  }

  /// Вернуть обзор из корзины, если он там и пара «тип + дата» свободна.
  /// Иначе — false (отмена не должна падать из-за конфликта).
  Future<bool> restoreIfDeleted(Uint8List uuid) async {
    final review = await findByUuid(uuid);
    if (review == null || review.deletedAt == null) return false;
    if (await _dateTaken(
      typeUuid: review.typeUuid,
      date: review.date,
      exceptId: review.id,
    )) {
      return false;
    }
    await restoreReview(uuid);
    return true;
  }

  // ── Служебное ────────────────────────────────────────────────────────────

  /// Тип обязателен: обзор без типа невозможен. Мягко удалённый тип
  /// принимаем — старые обзоры должны открываться и сохраняться.
  Future<void> _requireType(Uint8List typeUuid) async {
    if (await reviewTypeByUuid(typeUuid) == null) {
      throw ArgumentError('Тип обзора ${bytesToUuid(typeUuid)} не найден');
    }
  }

  /// Свободна ли пара «тип + дата» среди ЖИВЫХ обзоров (кроме exceptId).
  Future<void> _ensureDateFree({
    required Uint8List typeUuid,
    required String date,
    int? exceptId,
  }) async {
    if (await _dateTaken(typeUuid: typeUuid, date: date, exceptId: exceptId)) {
      throw DuplicateReviewException(bytesToUuid(typeUuid), date);
    }
  }

  /// Есть ли уже живой обзор этой пары. Нужен редактору для мгновенной
  /// подсказки «такой обзор уже есть» ещё до нажатия «сохранить».
  /// exceptUuid — сам редактируемый обзор: он паре не мешает.
  Future<bool> isReviewDateTaken({
    required Uint8List typeUuid,
    required DateTime date,
    Uint8List? exceptUuid,
  }) async {
    int? exceptId;
    if (exceptUuid != null) {
      final own = await findByUuid(exceptUuid);
      exceptId = own?.id;
    }
    return _dateTaken(
      typeUuid: typeUuid,
      date: dateKeyOf(date),
      exceptId: exceptId,
    );
  }

  Future<bool> _dateTaken({
    required Uint8List typeUuid,
    required String date,
    int? exceptId,
  }) async {
    final query = _db.select(_db.reviews)..where(
      (r) =>
          r.typeUuid.equals(typeUuid) &
          r.date.equals(date) &
          r.deletedAt.isNull(),
    );
    final rows = await query.get();
    if (exceptId == null) return rows.isNotEmpty;
    // Свой обзор паре не мешает: он и есть это место.
    return rows.any((r) => r.id != exceptId);
  }

  Future<Review?> _findById(int id) {
    final query = _db.select(_db.reviews)..where((r) => r.id.equals(id));
    return query.getSingleOrNull();
  }

  Future<ReviewState> _stateOf(Review review) async {
    final blocks = await blocksOf(review.uuid);
    return ReviewState(
      typeUuid: bytesToUuid(review.typeUuid),
      date: review.date,
      blocks: [
        for (final b in blocks)
          ReviewBlockState(
            uuid: bytesToUuid(b.uuid),
            kind: b.kind,
            value: b.value,
            sortKey: b.sortKey,
            selected: b.selected,
          ),
      ],
    );
  }

  /// Совпадают ли значения блоков по порядку (uuid и ключи не важны).
  /// Для «не действие, если ничего не изменилось».
  bool _sameBlockValues(
    List<ReviewBlockState> before,
    List<ReviewBlockInput> after,
  ) {
    if (before.length != after.length) return false;
    for (var i = 0; i < before.length; i++) {
      if (before[i].kind != after[i].kind) return false;
      if (before[i].value != after[i].value) return false;
      if (before[i].selected != after[i].selected) return false;
    }
    return true;
  }

  /// Проверка всего списка блоков: значения по типам и запрет двух
  /// блоков с одним и тем же заголовком в одном обзоре.
  void _validateBlocks(List<ReviewBlockInput> blocks) {
    final headingIds = <String>{};
    for (final b in blocks) {
      _validateBlock(b.kind, b.value);
      if (b.kind != ReviewBlockKinds.heading) continue;
      if (!headingIds.add(b.value.trim())) {
        throw ArgumentError(
          'Заголовок "${b.value}" уже есть в этом обзоре',
        );
      }
    }
  }

  /// Проверка значения блока. Неизвестный тип блока пропускаем как есть:
  /// типы задумано добавлять без изменения схемы базы.
  void _validateBlock(String kind, String value) {
    if (kind.isEmpty) {
      throw ArgumentError('Не задан тип блока обзора');
    }
    if (kind == ReviewBlockKinds.rating) {
      final n = int.tryParse(value);
      if (n == null || n < reviewRatingMin || n > reviewRatingMax) {
        throw ArgumentError(
          'Оценка обзора — целое от $reviewRatingMin до $reviewRatingMax, '
          'пришло "$value"',
        );
      }
    }
    if (kind == ReviewBlockKinds.heading) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) {
        throw ArgumentError('Не задан заголовок блока обзора');
      }
      try {
        uuidToBytes(trimmed);
      } on FormatException {
        throw ArgumentError('Некорректный идентификатор заголовка: "$value"');
      }
    }
    if (kind == ReviewBlockKinds.forecast) {
      // Срок обязателен, процент — пусто или 0–100 (review_forecast.dart).
      validateReviewForecastValue(value);
    }
  }

  Future<void> _journal({
    required String opType,
    required Uint8List entityUuid,
    required Map<String, Object?> payload,
  }) async {
    await _db
        .into(_db.opJournal)
        .insert(
          OpJournalCompanion.insert(
            deviceId: await _deviceIdBytes(),
            opType: opType,
            entityUuid: entityUuid,
            // Каждое действие обзора — одна строка: свой txId достаточен,
            // склейка по окну к обзорам не применяется (одно сохранение =
            // один шаг отмены по определению).
            txId: newIdBase32(),
            payload: Value(jsonEncode(payload)),
            createdAt: DateTime.now(),
          ),
        );
  }

  Future<Uint8List> _deviceIdBytes() async {
    final cached = _deviceIdCache;
    if (cached != null) return cached;
    final bytes = base32ToBytes(await _db.deviceId());
    _deviceIdCache = bytes;
    return bytes;
  }
}
