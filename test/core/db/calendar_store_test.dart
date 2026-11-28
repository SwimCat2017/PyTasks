// Проверки хранилища слоёв календаря: создание, порядок, стиль,
// диапазонная замена («Применить»), очистка диапазона, toggle дня,
// удаление слоя вместе с записями, высоты строки списка.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/calendar/import_parser.dart';
import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/db/calendar_store.dart';
import 'package:py_tasks2/ui/appearance.dart';

void main() {
  late AppDatabase db;
  late CalendarStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = CalendarStore(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('Слои', () {
    test('новый слой: имя, стиль по умолчанию, круг', () async {
      final layer = await store.createLayer('Производственный календарь');
      expect(layer.uuid, isNotEmpty);
      expect(layer.name, 'Производственный календарь');
      expect(layer.bold, isFalse);
      expect(layer.showAsBadge, isFalse);
      expect(layer.icon, 'circle');
      // Цвет не задан: новый слой ничего не меняет (согласовано).
      expect(layer.textColor, isNull);
      expect(layer.backgroundColor, isNull); // заливки нет
    });

    test('порядок — как создавали; moveLayer двигает', () async {
      final a = await store.createLayer('A');
      final b = await store.createLayer('B');
      expect(
        (await store.loadLayers()).map((l) => l.name).toList(),
        <String>['A', 'B'],
      );

      await store.moveLayer(b.uuid, -1);
      expect(
        (await store.loadLayers()).map((l) => l.name).toList(),
        <String>['B', 'A'],
      );

      // За пределы списка — ничего не меняется.
      await store.moveLayer(b.uuid, -1);
      expect(
        (await store.loadLayers()).map((l) => l.name).toList(),
        <String>['B', 'A'],
      );

      await store.moveLayer(a.uuid, 1); // A уже ниже — тоже некуда
      expect(
        (await store.loadLayers()).map((l) => l.name).toList(),
        <String>['B', 'A'],
      );
    });

    test('стиль правится точечно', () async {
      final layer = await store.createLayer('Стиль');
      await store.setBold(layer.uuid, true);
      await store.setTextColor(layer.uuid, '#D32F2F');
      await store.setBackgroundColor(layer.uuid, '#C8C8C8');
      await store.setShowAsBadge(layer.uuid, true);
      await store.setIcon(layer.uuid, 'star');

      final loaded = (await store.loadLayers()).single;
      expect(loaded.bold, isTrue);
      expect(loaded.textColor, '#D32F2F');
      expect(loaded.backgroundColor, '#C8C8C8');
      expect(loaded.showAsBadge, isTrue);
      expect(loaded.icon, 'star');

      // Заливку можно снять — «слой не задаёт атрибут».
      await store.setBackgroundColor(layer.uuid, null);
      expect((await store.loadLayers()).single.backgroundColor, isNull);
    });

    test('переименование', () async {
      final layer = await store.createLayer('Старое');
      await store.renameLayer(layer.uuid, 'Новое');
      expect((await store.loadLayers()).single.name, 'Новое');
    });

    test('удаление слоя уносит его записи, соседей не трогает', () async {
      final keep = await store.createLayer('Оставить');
      final drop = await store.createLayer('Удалить');
      await store.replaceRange(
        layerUuid: keep.uuid,
        from: '2026-01-01',
        to: '2026-12-31',
        entries: [(date: '2026-01-01', title: null)],
      );
      await store.replaceRange(
        layerUuid: drop.uuid,
        from: '2026-01-01',
        to: '2026-12-31',
        entries: [(date: '2026-02-02', title: 'X')],
      );

      await store.deleteLayer(drop.uuid);

      final layers = await store.loadLayers();
      expect(layers.map((l) => l.name).toList(), <String>['Оставить']);
      expect(await store.entryCountOf(drop.uuid), 0);
      expect(await store.entryCountOf(keep.uuid), 1);
    });
  });

  group('Записи слоя', () {
    late String layerUuid;

    setUp(() async {
      layerUuid = (await store.createLayer('Слой')).uuid;
    });

    test('вставка, чтение, названия и дубли дат', () async {
      final entries = <CalendarEntry>[
        (date: '2026-01-01', title: 'Новый год'),
        (date: '2026-01-01', title: 'День отдыха'),
        (date: '2026-05-01', title: null),
      ];
      await store.replaceRange(
        layerUuid: layerUuid,
        from: '2026-01-01',
        to: '2026-12-31',
        entries: entries,
      );

      final loaded = await store.entriesOf(layerUuid);
      expect(loaded.length, 3);
      expect(loaded.map((e) => e.date).toList(), <String>[
        '2026-01-01',
        '2026-01-01',
        '2026-05-01',
      ]);
      expect(loaded[0].title, 'Новый год');
      expect(loaded[1].title, 'День отдыха');
      expect(loaded[2].title, isNull);
      expect(await store.entryCountOf(layerUuid), 3);
    });

    test('«Применить» заменяет только внутри диапазона', () async {
      await store.replaceRange(
        layerUuid: layerUuid,
        from: '2026-01-01',
        to: '2026-12-31',
        entries: [
          (date: '2026-01-01', title: 'старый январь'),
          (date: '2026-02-01', title: 'февраль'),
          (date: '2026-06-01', title: 'июнь'),
        ],
      );

      // Заменяем только январь.
      await store.replaceRange(
        layerUuid: layerUuid,
        from: '2026-01-01',
        to: '2026-01-31',
        entries: [(date: '2026-01-15', title: 'новый январь')],
      );

      final loaded = await store.entriesOf(layerUuid);
      expect(
        loaded.map((e) => e.title).toList(),
        <String>['новый январь', 'февраль', 'июнь'],
      );
    });

    test('замена убирает записи диапазона, которых нет в импорте', () async {
      await store.replaceRange(
        layerUuid: layerUuid,
        from: '2026-01-01',
        to: '2026-12-31',
        entries: [
          (date: '2026-01-01', title: 'A'),
          (date: '2026-01-02', title: 'B'),
        ],
      );
      await store.replaceRange(
        layerUuid: layerUuid,
        from: '2026-01-01',
        to: '2026-01-02',
        entries: [(date: '2026-01-02', title: 'B')],
      );
      final loaded = await store.entriesOf(layerUuid);
      expect(loaded.length, 1);
      expect(loaded.single.date, '2026-01-02');
    });

    test('границы диапазона включительно', () async {
      await store.replaceRange(
        layerUuid: layerUuid,
        from: '2026-01-01',
        to: '2026-12-31',
        entries: [
          (date: '2025-12-31', title: 'до'),
          (date: '2026-01-01', title: 'начало'),
          (date: '2026-01-31', title: 'конец'),
          (date: '2026-02-01', title: 'после'),
        ],
      );
      await store.replaceRange(
        layerUuid: layerUuid,
        from: '2026-01-01',
        to: '2026-01-31',
        entries: const [],
      );
      final loaded = await store.entriesOf(layerUuid);
      expect(loaded.map((e) => e.date).toList(), <String>[
        '2025-12-31',
        '2026-02-01',
      ]);
    });

    test('быстрые выходные: только сб/вс в диапазоне', () async {
      final entries = weekendEntries(from: '2026-01-01', to: '2026-01-31');
      await store.replaceRange(
        layerUuid: layerUuid,
        from: '2026-01-01',
        to: '2026-01-31',
        entries: entries,
      );
      final loaded = await store.entriesOf(layerUuid);
      expect(loaded.length, entries.length);
      for (final e in loaded) {
        final day = DateTime.parse(e.date);
        expect(
          day.weekday == DateTime.saturday || day.weekday == DateTime.sunday,
          isTrue,
        );
        expect(e.title, isNull);
      }
    });

    test('«Очистить диапазон» удаляет только записи диапазона', () async {
      await store.replaceRange(
        layerUuid: layerUuid,
        from: '2025-01-01',
        to: '2027-12-31',
        entries: [
          (date: '2025-12-31', title: 'до'),
          (date: '2026-01-01', title: 'начало'),
          (date: '2026-12-01', title: 'конец'),
          (date: '2026-12-02', title: 'после'),
          (date: '2027-01-05', title: 'далеко'),
        ],
      );

      final removed = await store.clearRange(
        layerUuid: layerUuid,
        from: '2026-01-01',
        to: '2026-12-01',
      );
      expect(removed, 2);
      expect(
        (await store.entriesOf(layerUuid)).map((e) => e.date).toList(),
        <String>['2025-12-31', '2026-12-02', '2027-01-05'],
      );
    });

    test('toggle дня: поставить, снять, дубли снимаются сразу', () async {
      expect(await store.toggleDate(layerUuid, '2026-03-08'), isTrue);
      expect(await store.entryCountOf(layerUuid), 1);

      expect(await store.toggleDate(layerUuid, '2026-03-08'), isFalse);
      expect(await store.entryCountOf(layerUuid), 0);

      // Два праздника в день — toggle снимает оба.
      await store.replaceRange(
        layerUuid: layerUuid,
        from: '2026-03-08',
        to: '2026-03-08',
        entries: [
          (date: '2026-03-08', title: 'A'),
          (date: '2026-03-08', title: 'B'),
        ],
      );
      expect(await store.toggleDate(layerUuid, '2026-03-08'), isFalse);
      expect(await store.entryCountOf(layerUuid), 0);
    });

    test('индекс для рендера: дата → сколько записей', () async {
      await store.replaceRange(
        layerUuid: layerUuid,
        from: '2026-01-01',
        to: '2026-12-31',
        entries: [
          (date: '2026-01-01', title: 'A'),
          (date: '2026-01-01', title: 'B'),
        ],
      );
      final views = await store.loadLayerViews();
      final view = views.single;
      expect(view.countOn('2026-01-01'), 2);
      expect(view.countOn('2026-01-02'), 0);
      expect(view.entryCount, 2);
    });
  });

  group('Высоты строки списка', () {
    test('по умолчанию — значения AppAppearance', () async {
      final heights = await store.loadHeights();
      expect(heights.weekly, AppAppearance.calendarRowHeightWeeklyDefault);
      expect(heights.monthly, AppAppearance.calendarRowHeightMonthlyDefault);
    });

    test('сохраняются и клампятся в пределы', () async {
      await store.setWeeklyHeight(32);
      await store.setMonthlyHeight(150);
      var heights = await store.loadHeights();
      expect(heights.weekly, 32);
      expect(heights.monthly, 150);

      await store.setWeeklyHeight(1); // меньше минимума
      await store.setMonthlyHeight(99999); // больше максимума
      heights = await store.loadHeights();
      expect(heights.weekly, AppAppearance.calendarRowHeightMin);
      expect(heights.monthly, AppAppearance.calendarRowHeightMax);
    });
  });
}
