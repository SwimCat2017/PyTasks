// Проверки накопления атрибутов ячейки и значков:
//   • атрибуты (жирность, цвет числа, фон) собираются с разных слоёв;
//   • конфликт одного атрибута решает верхний слой;
//   • badge-слой в атрибутах оформления не участвует;
//   • значки идут слева-направо по приоритету, по одному на слой в день.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/calendar/calendar_layer.dart';
import 'package:py_tasks2/core/calendar/layer_resolver.dart';

const String _day = '2026-05-01';

CalendarLayerView _view({
  required String uuid,
  String? name,
  bool bold = false,
  String? textColor,
  String? backgroundColor,
  bool showAsBadge = false,
  String icon = CalendarLayer.defaultIcon,
  List<String> dates = const <String>[_day],
}) {
  return CalendarLayerView(
    layer: CalendarLayer(
      uuid: uuid,
      name: name ?? uuid,
      sortKey: 'V',
      bold: bold,
      textColor: textColor,
      backgroundColor: backgroundColor,
      showAsBadge: showAsBadge,
      icon: icon,
    ),
    entryCountByDate: <String, int>{for (final d in dates) d: 1},
  );
}

void main() {
  group('Накопление атрибутов', () {
    test('три слоя — три атрибута действуют вместе', () {
      // A задаёт цвет числа, B — жирность, C — фон.
      final style = resolveCellStyle(
        layers: [
          _view(uuid: 'A', textColor: '#1565C0'),
          _view(uuid: 'B', bold: true),
          _view(uuid: 'C', backgroundColor: '#C8C8C8'),
        ],
        dateKey: _day,
      );
      expect(style.textColor, '#1565C0');
      expect(style.bold, isTrue);
      expect(style.backgroundColor, '#C8C8C8');
    });

    test('конфликт одного атрибута — побеждает верхний слой', () {
      final style = resolveCellStyle(
        layers: [
          _view(uuid: 'верх', textColor: '#D32F2F'),
          _view(uuid: 'низ', textColor: '#2E7D32'),
        ],
        dateKey: _day,
      );
      expect(style.textColor, '#D32F2F');
    });

    test('фон тоже по приоритету', () {
      final style = resolveCellStyle(
        layers: [
          _view(uuid: 'верх', backgroundColor: '#000000'),
          _view(uuid: 'низ', backgroundColor: '#C8C8C8'),
        ],
        dateKey: _day,
      );
      expect(style.backgroundColor, '#000000');
    });

    test('слой без даты ничего не задаёт', () {
      final style = resolveCellStyle(
        layers: [
          _view(uuid: 'A', textColor: '#D32F2F', dates: ['2026-05-02']),
        ],
        dateKey: _day,
      );
      expect(style.isEmpty, isTrue);
    });

    test('пустой набор слоёв — пустой стиль', () {
      final style = resolveCellStyle(layers: const [], dateKey: _day);
      expect(style.bold, isFalse);
      expect(style.textColor, isNull);
      expect(style.backgroundColor, isNull);
      expect(style.badges, isEmpty);
    });
  });

  group('Значки', () {
    test('badge-слой не участвует в атрибутах оформления', () {
      final style = resolveCellStyle(
        layers: [
          _view(
            uuid: 'badge',
            showAsBadge: true,
            bold: true,
            textColor: '#D32F2F',
            backgroundColor: '#000000',
            icon: 'star',
          ),
          _view(uuid: 'style', textColor: '#1565C0'),
        ],
        dateKey: _day,
      );
      // Жирность и фон от badge-слоя не взялись.
      expect(style.bold, isFalse);
      expect(style.backgroundColor, isNull);
      expect(style.textColor, '#1565C0');
      // Зато значок на месте, цвет значка — цвет текста слоя.
      expect(style.badges.length, 1);
      expect(style.badges.first.layerUuid, 'badge');
      expect(style.badges.first.icon, 'star');
      expect(style.badges.first.colorHex, '#D32F2F');
    });

    test('значки разных слоёв накапливаются по приоритету', () {
      final style = resolveCellStyle(
        layers: [
          _view(uuid: 'top', showAsBadge: true, icon: 'star'),
          _view(uuid: 'style', textColor: '#000000'),
          _view(uuid: 'bottom', showAsBadge: true, icon: 'flag'),
        ],
        dateKey: _day,
      );
      expect(
        style.badges.map((b) => b.icon).toList(),
        <String>['star', 'flag'],
      );
      expect(
        style.badges.map((b) => b.layerUuid).toList(),
        <String>['top', 'bottom'],
      );
    });

    test('один слой — один значок на день, сколько бы записей ни было', () {
      final layer = CalendarLayerView(
        layer: const CalendarLayer(
          uuid: 'A',
          name: 'A',
          sortKey: 'V',
          showAsBadge: true,
          icon: 'gift',
        ),
        // Два праздника в один день — по-прежнему одна отметка слоя.
        entryCountByDate: const <String, int>{_day: 2},
      );
      final style = resolveCellStyle(layers: [layer], dateKey: _day);
      expect(style.badges.length, 1);
    });

    test('badge-слой без даты значок не рисует', () {
      final style = resolveCellStyle(
        layers: [
          _view(uuid: 'A', showAsBadge: true, dates: ['2026-05-02']),
        ],
        dateKey: _day,
      );
      expect(style.badges, isEmpty);
    });
  });
}
