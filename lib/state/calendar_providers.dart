// ─────────────────────────────────────────────────────────────────────────
// calendar_providers.dart — данные календаря для интерфейса
//
// Один снимок на приложение: слои программы (с индексом «дата → сколько
// записей») и высоты строки списка. Так строка задачи не ходит в базу на
// каждую перерисовку — читает уже готовое.
//
// Правки слоёв — настройка программы: пишутся в базу и перечитываются,
// в журнал отмены НЕ попадают (см. CalendarStore). Настройки календаря
// ЗАДАЧИ живут в параметрах задачи и отменяются через AppState.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/calendar/calendar_layer.dart';
import '../core/calendar/import_parser.dart';
import '../core/calendar/row_heights.dart';
import '../core/db/calendar_store.dart';
import 'app_state.dart' show appDatabaseProvider;

/// Хранилище слоёв — одна копия на приложение (как ViewStore).
final calendarStoreProvider = Provider<CalendarStore>((ref) {
  return CalendarStore(ref.read(appDatabaseProvider));
});

/// Снимок для интерфейса: слои в порядке программы + высоты строки.
class CalendarData {
  const CalendarData({
    this.layers = const <CalendarLayerView>[],
    this.heights = CalendarRowHeights.defaults,
  });

  final List<CalendarLayerView> layers;
  final CalendarRowHeights heights;

  CalendarLayerView? layerByUuid(String uuid) {
    for (final l in layers) {
      if (l.uuid == uuid) return l;
    }
    return null;
  }

  /// Слои задачи: в порядке из настроек задачи (верхний первым).
  /// Отсутствующие (удалённые) и не отмеченные просто не попадают.
  List<CalendarLayerView> pickLayers(List<String> uuids) {
    final out = <CalendarLayerView>[];
    for (final id in uuids) {
      final layer = layerByUuid(id);
      if (layer != null) out.add(layer);
    }
    return out;
  }

  CalendarData copyWith({
    List<CalendarLayerView>? layers,
    CalendarRowHeights? heights,
  }) {
    return CalendarData(
      layers: layers ?? this.layers,
      heights: heights ?? this.heights,
    );
  }
}

final calendarDataProvider =
    AsyncNotifierProvider<CalendarDataNotifier, CalendarData>(
      CalendarDataNotifier.new,
    );

class CalendarDataNotifier extends AsyncNotifier<CalendarData> {
  CalendarStore get _store => ref.read(calendarStoreProvider);

  @override
  Future<CalendarData> build() => _load();

  Future<CalendarData> _load() async {
    final layers = await _store.loadLayerViews();
    final heights = await _store.loadHeights();
    return CalendarData(layers: layers, heights: heights);
  }

  /// Перечитать после правки слоёв.
  Future<void> reload() async {
    state = await AsyncValue.guard(_load);
  }

  // ── Слои: действия экранов настроек ──────────────────────────────────

  /// Создать слой. Возвращает uuid, чтобы сразу открыть его экран.
  Future<String> createLayer(String name) async {
    final layer = await _store.createLayer(name);
    await reload();
    return layer.uuid;
  }

  Future<void> renameLayer(String uuid, String name) async {
    await _store.renameLayer(uuid, name);
    await reload();
  }

  Future<void> setBold(String uuid, bool value) async {
    await _store.setBold(uuid, value);
    await reload();
  }

  Future<void> setTextColor(String uuid, String? hex) async {
    await _store.setTextColor(uuid, hex);
    await reload();
  }

  Future<void> setBackgroundColor(String uuid, String? hex) async {
    await _store.setBackgroundColor(uuid, hex);
    await reload();
  }

  Future<void> setShowAsBadge(String uuid, bool value) async {
    await _store.setShowAsBadge(uuid, value);
    await reload();
  }

  Future<void> setIcon(String uuid, String iconCode) async {
    await _store.setIcon(uuid, iconCode);
    await reload();
  }

  Future<void> deleteLayer(String uuid) async {
    await _store.deleteLayer(uuid);
    await reload();
  }

  Future<void> moveLayer(String uuid, int delta) async {
    await _store.moveLayer(uuid, delta);
    await reload();
  }

  // ── Записи слоя ──────────────────────────────────────────────────────

  Future<List<CalendarEntry>> entriesOf(String uuid) => _store.entriesOf(uuid);

  Future<void> replaceRange({
    required String layerUuid,
    required String from,
    required String to,
    required List<CalendarEntry> entries,
  }) async {
    await _store.replaceRange(
      layerUuid: layerUuid,
      from: from,
      to: to,
      entries: entries,
    );
    await reload();
  }

  /// «Очистить диапазон»: удаляет записи слоя только внутри диапазона.
  Future<int> clearRange({
    required String layerUuid,
    required String from,
    required String to,
  }) async {
    final removed = await _store.clearRange(
      layerUuid: layerUuid,
      from: from,
      to: to,
    );
    await reload();
    return removed;
  }

  Future<bool> toggleDate(String uuid, String dateKey) async {
    final nowOn = await _store.toggleDate(uuid, dateKey);
    await reload();
    return nowOn;
  }

  // ── Высоты строки списка ─────────────────────────────────────────────

  Future<void> setWeeklyHeight(int px) async {
    await _store.setWeeklyHeight(px);
    await reload(); // высота сохраняется с клампом — читаем её из базы
  }

  Future<void> setMonthlyHeight(int px) async {
    await _store.setMonthlyHeight(px);
    await reload();
  }
}
