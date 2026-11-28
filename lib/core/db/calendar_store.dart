// ─────────────────────────────────────────────────────────────────────────
// calendar_store.dart — «дверь» к слоям календаря программы
//
// Слои — настройка ПРОГРАММЫ, а не действие с данными: правки идут
// напрямую в базу, без дневника (op_journal) и без отмены. Так же живут
// отклонения вида (ViewStore) и настройки читалки. Задачи лишь ССЫЛАЮТСЯ
// на слои (код 29) — и эти ссылки, наоборот, отменяются (AppState).
//
// Записи содержимого: дата текстом 'ГГГГ-ММ-ДД' + название (nullable).
// Вставка из буфера заменяет записи слоя В РАМКАХ диапазона: внутри
// диапазона всё сносится и вставляется заново, за пределами — остаётся
// как было.
// ─────────────────────────────────────────────────────────────────────────

import 'package:drift/drift.dart';

import '../id/id_codec.dart';
import 'app_database.dart';
import 'sort_keys.dart';
import '../calendar/calendar_layer.dart';
import '../calendar/import_parser.dart';
import '../calendar/row_heights.dart';
import '../../ui/appearance.dart' show AppAppearance;

class CalendarStore {
  CalendarStore(this._db);

  final AppDatabase _db;

  // ── Чтение ──────────────────────────────────────────────────────────────

  /// Все слои в порядке настроек программы (верхний — приоритетнее).
  Future<List<CalendarLayer>> loadLayers() async {
    final rows = await (_db.select(_db.calendarLayers)
          ..orderBy([(t) => OrderingTerm.asc(t.sortKey)]))
        .get();
    return [for (final r in rows) _toLayer(r)];
  }

  /// Слои с индексом записей: ключ дня → сколько записей. Один проход
  /// по записям на все слои (строк обычно тысячи, не миллионы).
  Future<List<CalendarLayerView>> loadLayerViews() async {
    final layers = await loadLayers();
    final counts = <String, Map<String, int>>{};
    final rows = await _db.select(_db.calendarEntries).get();
    for (final row in rows) {
      final layerUuid = bytesToBase32(row.layerUuid);
      final byDate = counts.putIfAbsent(layerUuid, () => <String, int>{});
      byDate[row.date] = (byDate[row.date] ?? 0) + 1;
    }
    return [
      for (final layer in layers)
        CalendarLayerView(
          layer: layer,
          entryCountByDate: counts[layer.uuid] ?? const <String, int>{},
        ),
    ];
  }

  /// Записи одного слоя в порядке дат (внутри даты — порядок добавления).
  Future<List<CalendarEntry>> entriesOf(String layerUuid) async {
    final rows = await (_db.select(_db.calendarEntries)
          ..where((t) => t.layerUuid.equals(base32ToBytes(layerUuid)))
          ..orderBy([
            (t) => OrderingTerm.asc(t.date),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get();
    return [
      for (final r in rows) (date: r.date, title: r.title),
    ];
  }

  /// Сколько всего записей в слое.
  Future<int> entryCountOf(String layerUuid) async {
    final count = _db.calendarEntries.id.count();
    final query = _db.selectOnly(_db.calendarEntries)
      ..addColumns([count])
      ..where(_db.calendarEntries.layerUuid.equals(base32ToBytes(layerUuid)));
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  // ── Слои: создание и правка ─────────────────────────────────────────────

  /// Новый слой: имя, стиль по умолчанию, место — в конец списка.
  /// Цвет не задан (null) — новый слой ничего не перекрашивает, пока
  /// человек сам не выберет цвет или фон (согласовано).
  Future<CalendarLayer> createLayer(String name) async {
    final layers = await loadLayers();
    final sortKey = layers.isEmpty
        ? firstSortKey()
        : sortKeyBetween(layers.last.sortKey, null);
    final now = DateTime.now();
    final uuid = newIdBytes();

    await _db.into(_db.calendarLayers).insert(
          CalendarLayersCompanion.insert(
            uuid: uuid,
            name: Value(name),
            sortKey: Value(sortKey),
            createdAt: now,
            updatedAt: now,
          ),
        );

    return CalendarLayer(
      uuid: bytesToBase32(uuid),
      name: name,
      sortKey: sortKey,
    );
  }

  Future<void> renameLayer(String layerUuid, String name) async {
    await (_db.update(_db.calendarLayers)
          ..where((t) => t.uuid.equals(base32ToBytes(layerUuid))))
        .write(
      CalendarLayersCompanion(
        name: Value(name),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Жирность ячейки: true — слой задаёт жирный шрифт.
  Future<void> setBold(String layerUuid, bool value) async {
    await _updateStyle(
      layerUuid,
      CalendarLayersCompanion(
        bold: Value(value),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Цвет числа. null — «не задаёт» (действует слой ниже).
  Future<void> setTextColor(String layerUuid, String? hex) async {
    await _updateStyle(
      layerUuid,
      CalendarLayersCompanion(
        textColor: Value(hex),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Заливка фона. null — заливки нет (действует слой ниже).
  Future<void> setBackgroundColor(String layerUuid, String? hex) async {
    await _updateStyle(
      layerUuid,
      CalendarLayersCompanion(
        backgroundColor: Value(hex),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> setShowAsBadge(String layerUuid, bool value) async {
    await _updateStyle(
      layerUuid,
      CalendarLayersCompanion(
        showAsBadge: Value(value),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> setIcon(String layerUuid, String iconCode) async {
    await _updateStyle(
      layerUuid,
      CalendarLayersCompanion(
        icon: Value(iconCode),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> _updateStyle(
    String layerUuid,
    CalendarLayersCompanion companion,
  ) async {
    await (_db.update(_db.calendarLayers)
          ..where((t) => t.uuid.equals(base32ToBytes(layerUuid))))
        .write(companion);
  }

  /// Удалить слой вместе с записями. Задачи, ссылавшиеся на него, просто
  /// его больше не видят (ссылки не чистим — согласовано).
  Future<void> deleteLayer(String layerUuid) async {
    final bytes = base32ToBytes(layerUuid);
    await _db.transaction(() async {
      await (_db.delete(_db.calendarEntries)
            ..where((t) => t.layerUuid.equals(bytes)))
          .go();
      await (_db.delete(_db.calendarLayers)..where((t) => t.uuid.equals(bytes)))
          .go();
    });
  }

  /// Сдвиг слоя по порядку: delta = -1 (выше), +1 (ниже), 0 — ничего.
  Future<void> moveLayer(String layerUuid, int delta) async {
    if (delta == 0) return;
    final layers = await loadLayers();
    final from = layers.indexWhere((l) => l.uuid == layerUuid);
    if (from < 0) return;
    final to = from + delta;
    if (to < 0 || to >= layers.length) return;

    final rest = <CalendarLayer>[...layers]..removeAt(from);
    final lower = to > 0 ? rest[to - 1].sortKey : null;
    final upper = to < rest.length ? rest[to].sortKey : null;
    final key = sortKeyBetween(lower, upper);

    await (_db.update(_db.calendarLayers)
          ..where((t) => t.uuid.equals(base32ToBytes(layerUuid))))
        .write(
      CalendarLayersCompanion(
        sortKey: Value(key),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  // ── Записи слоя ─────────────────────────────────────────────────────────

  /// Импорт: заменить записи слоя в диапазоне [from; to] (границы —
  /// ключи дней, включительно). Внутри диапазона всё удаляется, затем
  /// вставляются записи импорта. Записи слоя ВНЕ диапазона не трогаются.
  ///
  /// Строки импорта вне диапазона тоже вставляются: диапазон ограничивает
  /// только «что заменить», а не «что взять из текста» (текст — это
  /// содержимое слоя, человек сам решает, что вставлять).
  Future<void> replaceRange({
    required String layerUuid,
    required String from,
    required String to,
    required List<CalendarEntry> entries,
  }) async {
    final bytes = base32ToBytes(layerUuid);
    await _db.transaction(() async {
      await (_db.delete(_db.calendarEntries)..where(
            (t) =>
                t.layerUuid.equals(bytes) &
                t.date.isBiggerOrEqualValue(from) &
                t.date.isSmallerOrEqualValue(to),
          ))
          .go();

      if (entries.isEmpty) return;
      final companions = <CalendarEntriesCompanion>[
        for (final e in entries)
          CalendarEntriesCompanion.insert(
            layerUuid: bytes,
            date: e.date,
            title: Value(e.title),
          ),
      ];
      await _db.batch((b) => b.insertAll(_db.calendarEntries, companions));
    });
  }

  /// «Очистить диапазон» — удаляет записи слоя ТОЛЬКО внутри [from; to]
  /// (границы — ключи дней, включительно). Записи вне диапазона остаются.
  /// Возвращает, сколько удалили.
  Future<int> clearRange({
    required String layerUuid,
    required String from,
    required String to,
  }) async {
    final bytes = base32ToBytes(layerUuid);
    return (_db.delete(_db.calendarEntries)..where(
          (t) =>
              t.layerUuid.equals(bytes) &
              t.date.isBiggerOrEqualValue(from) &
              t.date.isSmallerOrEqualValue(to),
        ))
        .go();
  }

  /// Двойной тап по дню в редакторе слоя: день был отмечен — снять все
  /// записи этого дня (их может быть несколько), не был — поставить одну
  /// запись без названия. Возвращает true, если день снова отмечен.
  Future<bool> toggleDate(String layerUuid, String dateKey) async {
    final bytes = base32ToBytes(layerUuid);
    return _db.transaction(() async {
      final existing = await (_db.select(_db.calendarEntries)..where(
            (t) => t.layerUuid.equals(bytes) & t.date.equals(dateKey),
          ))
          .get();
      if (existing.isNotEmpty) {
        await (_db.delete(_db.calendarEntries)..where(
              (t) => t.layerUuid.equals(bytes) & t.date.equals(dateKey),
            ))
            .go();
        return false;
      }
      await _db.into(_db.calendarEntries).insert(
            CalendarEntriesCompanion.insert(
              layerUuid: bytes,
              date: dateKey,
              title: const Value(null),
            ),
          );
      return true;
    });
  }

  // ── Высоты в строке списка (settings) ──────────────────────────────────

  Future<CalendarRowHeights> loadHeights() async {
    final rows = await _db.select(_db.settings).get();
    final map = <String, String>{for (final r in rows) r.key: r.value};
    final weekly = int.tryParse(map[CalendarRowHeights.weeklyKey] ?? '');
    final monthly = int.tryParse(map[CalendarRowHeights.monthlyKey] ?? '');
    return CalendarRowHeights(
      weekly: _clampHeight(weekly ?? CalendarRowHeights.defaults.weekly),
      monthly: _clampHeight(monthly ?? CalendarRowHeights.defaults.monthly),
    );
  }

  Future<void> setWeeklyHeight(int px) async {
    await _writeSetting(
      CalendarRowHeights.weeklyKey,
      _clampHeight(px).toString(),
    );
  }

  Future<void> setMonthlyHeight(int px) async {
    await _writeSetting(
      CalendarRowHeights.monthlyKey,
      _clampHeight(px).toString(),
    );
  }

  Future<void> _writeSetting(String key, String value) async {
    await _db.into(_db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(key: key, value: value),
        );
  }

  // ── Служебное ───────────────────────────────────────────────────────────

  static CalendarLayer _toLayer(CalendarLayerRow row) {
    return CalendarLayer(
      uuid: bytesToBase32(row.uuid),
      name: row.name,
      sortKey: row.sortKey,
      bold: row.bold,
      textColor: row.textColor,
      backgroundColor: row.backgroundColor,
      showAsBadge: row.showAsBadge,
      icon: row.icon,
    );
  }

  static int _clampHeight(int v) {
    if (v < AppAppearance.calendarRowHeightMin) {
      return AppAppearance.calendarRowHeightMin;
    }
    if (v > AppAppearance.calendarRowHeightMax) {
      return AppAppearance.calendarRowHeightMax;
    }
    return v;
  }
}
