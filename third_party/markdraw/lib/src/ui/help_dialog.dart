library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

/// Shows the keyboard shortcuts help dialog.
void showHelpDialog(BuildContext context) {
  final isMac = Theme.of(context).platform == TargetPlatform.macOS || kIsWeb;
  final mod = isMac ? 'Cmd' : 'Ctrl';
  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 600),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 8, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Горячие клавиши',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            const Divider(),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _helpSection(context, 'Инструменты', [
                      _shortcutRow(context, 'Рука', 'H'),
                      _shortcutRow(context, 'Выбор', '1 / V'),
                      _shortcutRow(context, 'Прямоугольник', '2 / R'),
                      _shortcutRow(context, 'Ромб', '3 / D'),
                      _shortcutRow(context, 'Эллипс', '4 / O'),
                      _shortcutRow(context, 'Стрелка', '5 / A'),
                      _shortcutRow(context, 'Линия', '6 / L'),
                      _shortcutRow(context, 'Рисование от руки', '7 / P'),
                      _shortcutRow(context, 'Текст', '8 / T'),
                      _shortcutRow(context, 'Импорт изображения', '9'),
                      _shortcutRow(context, 'Ластик', '0 / E'),
                      _shortcutRow(context, 'Рамка', 'F'),
                      _shortcutRow(context, 'Лазерная указка', 'K'),
                      _shortcutRow(context, 'Закрепить инструмент', 'Q'),
                    ]),
                    const SizedBox(height: 16),
                    _helpSection(context, 'Вид', [
                      _shortcutRow(context, 'Увеличить', '$mod + +'),
                      _shortcutRow(context, 'Уменьшить', '$mod + \u2212'),
                      _shortcutRow(context, 'Сбросить масштаб', '$mod + 0'),
                      _shortcutRow(context, 'Вписать всё', 'Shift + 1'),
                      _shortcutRow(context, 'Вписать выделенное', 'Shift + 2'),
                      _shortcutRow(context, 'Страница вниз / вверх', 'PgDn / PgUp'),
                      _shortcutRow(
                        context,
                        'Страница влево / вправо',
                        'Shift + PgDn / PgUp',
                      ),
                      _shortcutRow(context, 'Показать/скрыть сетку', "$mod + '"),
                      _shortcutRow(context, 'Дзен-режим', 'Alt + Z'),
                      _shortcutRow(context, 'Режим просмотра', 'Alt + R'),
                      _shortcutRow(context, 'Сменить тему', 'Alt + Shift + D'),
                    ]),
                    const SizedBox(height: 16),
                    _helpSection(context, 'Редактор', [
                      _shortcutRow(context, 'Отменить', '$mod + Z'),
                      _shortcutRow(
                        context,
                        'Повторить',
                        '$mod + Shift + Z / $mod + Y',
                      ),
                      _shortcutRow(context, 'Копировать', '$mod + C'),
                      _shortcutRow(context, 'Вставить', '$mod + V'),
                      _shortcutRow(context, 'Вырезать', '$mod + X'),
                      _shortcutRow(context, 'Дублировать', '$mod + D'),
                      _shortcutRow(context, 'Выбрать всё', '$mod + A'),
                      _shortcutRow(context, 'Удалить', 'Del / Backspace'),
                      _shortcutRow(context, 'Сгруппировать', '$mod + G'),
                      _shortcutRow(context, 'Разгруппировать', '$mod + Shift + G'),
                      _shortcutRow(
                        context,
                        'Заблокировать / разблокировать',
                        '$mod + Shift + L',
                      ),
                      _shortcutRow(context, 'На слой вперёд', '$mod + ]'),
                      _shortcutRow(
                        context,
                        'На передний план',
                        '$mod + Shift + ]',
                      ),
                      _shortcutRow(context, 'На слой назад', '$mod + ['),
                      _shortcutRow(context, 'На задний план', '$mod + Shift + ['),
                      _shortcutRow(context, 'Сдвиг', 'Arrows'),
                      _shortcutRow(context, 'Сдвиг на 10px', 'Shift + Arrows'),
                      _shortcutRow(
                        context,
                        'Выровнять по левому / правому краю',
                        '$mod + Shift + \u2190 / \u2192',
                      ),
                      _shortcutRow(
                        context,
                        'Выровнять по верху / низу',
                        '$mod + Shift + \u2191 / \u2193',
                      ),
                      _shortcutRow(
                        context,
                        'Увеличить шрифт',
                        '$mod + Shift + >',
                      ),
                      _shortcutRow(
                        context,
                        'Уменьшить шрифт',
                        '$mod + Shift + <',
                      ),
                      _shortcutRow(context, 'Цвет обводки', 'S'),
                      _shortcutRow(context, 'Цвет фона', 'G'),
                      _shortcutRow(context, 'Выбор шрифта', 'Shift + F'),
                      _shortcutRow(context, 'Отразить по горизонтали', 'Shift + H'),
                      _shortcutRow(context, 'Отразить по вертикали', 'Shift + V'),
                      _shortcutRow(context, 'Сменить форму', 'Tab'),
                      _shortcutRow(context, 'Копировать как PNG', 'Shift + Alt + C'),
                      _shortcutRow(context, 'Копировать стиль', '$mod + Alt + C'),
                      _shortcutRow(context, 'Вставить стиль', '$mod + Alt + V'),
                      _shortcutRow(
                        context,
                        'Вставить как текст',
                        '$mod + Shift + V',
                      ),
                      _shortcutRow(context, 'Очистить холст', '$mod + Del'),
                      _shortcutRow(context, 'Изменить ссылку', '$mod + K'),
                      _shortcutRow(context, 'Завершить линию', 'Enter'),
                      _shortcutRow(context, 'Создать блок-схему', '$mod + Arrow'),
                      _shortcutRow(
                        context,
                        'Навигация по блок-схеме',
                        'Alt + Arrow',
                      ),
                      _shortcutRow(context, 'Найти на холсте', '$mod + F'),
                      _shortcutRow(context, 'Снять выделение', 'Escape'),
                    ]),
                    const SizedBox(height: 16),
                    _helpSection(context, 'Файл', [
                      _shortcutRow(context, 'Открыть', '$mod + O'),
                      _shortcutRow(context, 'Сохранить', '$mod + S'),
                      _shortcutRow(context, 'Сохранить как', '$mod + Shift + S'),
                      _shortcutRow(context, 'Экспорт PNG', '$mod + Shift + E'),
                    ]),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _helpSection(BuildContext context, String title, List<Widget> rows) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      ...rows,
    ],
  );
}

Widget _shortcutRow(BuildContext context, String description, String shortcut) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(description, style: const TextStyle(fontSize: 13)),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            shortcut,
            style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
          ),
        ),
      ],
    ),
  );
}
