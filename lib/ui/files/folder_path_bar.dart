// ─────────────────────────────────────────────────────────────────────────
// folder_path_bar.dart — строка пути «алиас / папка / …» со скрепкой
//
// Один и тот же путь в двух местах:
//   • шапка панели файлового менеджера (file_panel.dart);
//   • верх полноэкранной галереи (media_gallery_screen.dart).
// Поэтому логика живёт здесь, а не дублируется в двух виджетах.
//
// Что умеет:
//   • каждый сегмент кликабелен: тап по «алиас» ведёт к его корню
//     (0 — корень панели, список алиасов), тап по папке — в эту папку;
//     последний сегмент (текущая папка) тоже кликабелен (переход в себя —
//     не действие), чтобы не было исключений из правила;
//   • слева от сегмента, который И ЕСТЬ папка-«Галерея», — маленькая
//     скрепка, повёрнутая на 45° (признак закреплён);
//   • справа — кнопка-скрепка: поставить/снять признак «Галерея»
//     (действие делает хозяин: панель/галерея отдают (alias, folderRel)).
//   • ещё левее скрепки — необязательная кнопка «Обновить»: её
//     показывает только панель менеджера (галерея не передаёт onRefresh).
//
// Цвет текста задаёт вызывающий (в активной панели шапка затенена — там
// путь чёрный, в галерее — тоже чёрный, в неактивной панели — серый).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../appearance.dart';

class FolderPathBar extends StatelessWidget {
  const FolderPathBar({
    super.key,
    required this.alias,
    required this.segments,
    required this.anchor,
    required this.onSegmentTap,
    required this.onToggleAnchor,
    this.onRefresh,
    this.color = AppAppearance.textSecondary,
  });

  /// Алиас панели; пусто — корень (список алиасов).
  final String alias;

  /// Сегменты пути внутри алиаса ('' — корень алиаса).
  final List<String> segments;

  /// Папка-«Галерея» задачи («алиас[/путь]») или null — якоря нет.
  final String? anchor;

  /// Тап по сегменту: 0 — корень (список алиасов), i (1..n) — сегменты[0..i).
  final ValueChanged<int> onSegmentTap;

  /// Якорь справа: поставить/снять «Галерея». null — нажимать нечего
  /// (в корне, где папки нет) — кнопка приглушена.
  final VoidCallback? onToggleAnchor;

  /// Кнопка «Обновить» левее скрепки: перечитать имена файлов. null —
  /// кнопки нет (галерея); панель менеджера передаёт всегда.
  final VoidCallback? onRefresh;

  /// Цвет текста пути и скрепки в нём.
  final Color color;

  /// Значение текущего пути: «алиас[/путь]»; '' — корень.
  String get _value {
    if (alias.isEmpty) return '';
    return segments.isEmpty ? alias : '$alias/${segments.join('/')}';
  }

  bool get _anchored => anchor != null && anchor!.isNotEmpty && anchor == _value;

  Color get _anchorButtonColor {
    if (onToggleAnchor == null) return AppAppearance.pinIdle;
    return _anchored ? AppAppearance.accent : color;
  }

  @override
  Widget build(BuildContext context) {
    final crumbs = <({String label, String value})>[
      (label: alias.isEmpty ? 'алиасы' : alias, value: alias),
    ];
    var acc = alias;
    for (final s in segments) {
      acc = acc.isEmpty ? s : '$acc/$s';
      crumbs.add((label: s, value: acc));
    }

    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              for (var i = 0; i < crumbs.length; i++) ...[
                if (i > 0) _separator(),
                Flexible(
                  // Длинные имена делят место пропорционально длине:
                  // глубокая папка не вытесняет корень целиком.
                  flex: math.max(1, crumbs[i].label.length),
                  child: _crumb(
                    i,
                    crumbs[i],
                    isLast: i == crumbs.length - 1,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 4),
        // «Обновить» — левее скрепки: перечитать имена файлов папки.
        if (onRefresh != null) ...[
          IconButton(
            iconSize: AppAppearance.iconSize,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            tooltip: 'Обновить',
            onPressed: onRefresh,
            icon: Icon(Icons.refresh, color: color),
          ),
          const SizedBox(width: 2),
        ],
        // Скрепка справа: текущая папка → «Галерея» / снять признак.
        // Иконка — та же скрепка, что у файлов: свободная вертикальная,
        // закреплённая повёрнута на 45° по часовой.
        IconButton(
          iconSize: AppAppearance.iconSize,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          tooltip: _anchored ? 'Снять «Галерею»' : 'Сделать «Галереей»',
          onPressed: onToggleAnchor,
          icon: Transform.rotate(
            angle: _anchored ? AppAppearance.pinPinnedAngle : 0,
            child: Icon(Icons.attach_file, color: _anchorButtonColor),
          ),
        ),
      ],
    );
  }

  Widget _separator() {
    return Text(
      '/',
      style: TextStyle(
        fontSize: AppAppearance.titleFontSize,
        color: color,
      ),
    );
  }

  Widget _crumb(
    int index,
    ({String label, String value}) crumb, {
    required bool isLast,
  }) {
    final anchored = anchor != null &&
        anchor!.isNotEmpty &&
        crumb.value.isNotEmpty &&
        crumb.value == anchor;
    return InkWell(
      // Каждый сегмент ведёт в свою папку; последний — в себя же.
      onTap: () => onSegmentTap(index),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (anchored)
              Padding(
                padding: const EdgeInsets.only(right: 2),
                child: Transform.rotate(
                  // Папка-«Галерея» закреплена — скрепка под 45°,
                  // как у закреплённых файлов.
                  angle: AppAppearance.pinPinnedAngle,
                  child: Icon(
                    Icons.attach_file,
                    size: AppAppearance.anchorPathIconSize,
                    color: color,
                  ),
                ),
              ),
            Flexible(
              child: Text(
                crumb.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppAppearance.titleFontSize,
                  color: color,
                  fontWeight: isLast ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
