// ─────────────────────────────────────────────────────────────────────────
// common_controls.dart — общие мелкие элементы управления
//
// Единый визуальный язык программы в одном файле: сегменты, чипы,
// компактные выпадающие списки, трёхпозиция, тонкие рамки полей,
// кнопки-иконки, звёзды оценки. Всё чёрно-белое и компактное (рамки 0.5,
// высоты 20–30), цвета — ТОЛЬКО из AppAppearance: будущая цветовая схема
// поменяет всё разом.
//
// Правило помещения сюда: контрол переезжает, когда он нужен двум
// местам сразу. Пока нужен одному — живёт в своём файле (например,
// радиостроки повтора — в recurrence_block.dart).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import 'appearance.dart';

// ── Заголовок секции ───────────────────────────────────────────────────────

/// Заголовок секции блока: чёрный, 15, полужирный («Вид», «Повтор»).
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 15,
          color: AppAppearance.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ── Сегменты и чипы ────────────────────────────────────────────────────────

/// Сегмент-переключатель (тип повтора, месяцы): ширина по содержимому,
/// высота 22. Выбран — чёрная заливка и белый текст; не выбран —
/// серая рамка 0.5 и чёрный текст.
class SegmentChip extends StatelessWidget {
  const SegmentChip({
    super.key,
    required this.active,
    required this.text,
    required this.onTap,
  });

  final bool active;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      // IntrinsicWidth: ширина — по содержимому (текст + отступы),
      // НЕ по ширине родителя. Без него кто-то в цепочке сверху
      // (колонка/список) растягивал SizedBox на всю ширину —
      // «месяцы на весь экран».
      child: IntrinsicWidth(
        child: SizedBox(
          height: 22,
          child: InkWell(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color:
                    active ? AppAppearance.accent : AppAppearance.background,
                border: Border.all(
                  color: active
                      ? AppAppearance.accent
                      : AppAppearance.textSecondary,
                  width: 0.5,
                ),
              ),
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 10,
                  color: active
                      ? AppAppearance.background
                      : AppAppearance.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Чип (числа месяца, «+», «+ повтор»): скруглённый, высота 22.
/// dimmed — серая рамка (кнопки-действия), иначе чёрная.
class ValueChip extends StatelessWidget {
  const ValueChip({
    super.key,
    required this.label,
    required this.onTap,
    this.dimmed = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: IntrinsicWidth(
        child: SizedBox(
          height: 22,
          child: InkWell(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: dimmed
                    ? AppAppearance.background
                    : AppAppearance.selection,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: dimmed
                      ? AppAppearance.textSecondary
                      : AppAppearance.accent,
                  width: 0.5,
                ),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  color: AppAppearance.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Кнопки-иконки ──────────────────────────────────────────────────────────

/// Кнопка-иконка-переключатель (нижняя панель редактора: Срок,
/// Повтор, Вид): 30×30, чёрная заливка при включении.
class ToggleIconButton extends StatelessWidget {
  const ToggleIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.active,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: AppAppearance.iconButtonSize,
      height: AppAppearance.iconButtonSize,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onPressed,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? AppAppearance.accent : AppAppearance.background,
              border: Border.all(color: AppAppearance.accent),
            ),
            child: Icon(
              icon,
              size: AppAppearance.iconSize,
              color: active
                  ? AppAppearance.background
                  : AppAppearance.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Кнопка-иконка одноразового действия (шапки экранов): 30×30 с
/// рамкой — визуально как ToggleIconButton, но БЕЗ активного
/// состояния: только «нажал — сделал». Недоступна (onPressed == null) —
/// приглушённая рамка и иконка (undo/redo, когда нечего отменять).
class BorderedIconButton extends StatelessWidget {
  const BorderedIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return SizedBox(
      width: AppAppearance.iconButtonSize,
      height: AppAppearance.iconButtonSize,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onPressed,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppAppearance.background,
              border: Border.all(
                color: enabled
                    ? AppAppearance.accent
                    : AppAppearance.textSecondary,
              ),
            ),
            child: Icon(
              icon,
              size: AppAppearance.iconSize,
              color: enabled
                  ? AppAppearance.textPrimary
                  : AppAppearance.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Маленькая кнопка-иконка 26×26 (иконка 18) — шапки редактора
/// и мелкие действия в блоках.
class SmallIconButton extends StatelessWidget {
  const SmallIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.color,
    this.shadows,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  /// Цвет значка; null — как в теме (чёрный на белом). Нужен на чёрном
  /// экране просмотра медиа: там значки светлые (AppAppearance.mediaViewer*).
  final Color? color;

  /// Тень значка (заблюренная копия) — для кнопок поверх кадра без плашки.
  final List<Shadow>? shadows;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 26,
      height: 26,
      child: IconButton(
        iconSize: AppAppearance.iconSize,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: color, shadows: shadows),
      ),
    );
  }
}

/// Значок поверх тумбнейла: заблюренная копия ТОГО ЖЕ глифа чёрным под
/// чётким (тень/ореол) — читается и на белом, и на тёмном снимке без
/// плашки и слоёв-фильтров. Общая часть `MediaOverlayButton` (скрепка,
/// крестик) и метки папки на обложке.
class MediaOverlayGlyph extends StatelessWidget {
  const MediaOverlayGlyph({
    super.key,
    required this.icon,
    required this.color,
    this.rotation = 0,
  });

  final IconData icon;

  /// Цвет чёткого значка (AppAppearance.mediaOverlayIcon / …Idle).
  final Color color;

  /// Угол поворота значка в радианах (0 — как нарисована).
  final double rotation;

  @override
  Widget build(BuildContext context) {
    Widget glyph = Icon(
      icon,
      size: AppAppearance.iconSize,
      color: color,
      // Заблюренная копия того же глифа позади чёткого — «тень» значка,
      // а не размытие фотографии под ним.
      shadows: [
        Shadow(
          color: AppAppearance.mediaOverlayShadow,
          blurRadius: AppAppearance.mediaOverlayShadowBlur,
        ),
      ],
    );
    if (rotation != 0) {
      glyph = Transform.rotate(angle: rotation, child: glyph);
    }
    return glyph;
  }
}

/// Кнопка-иконка поверх картинки (скрепка в ячейке галереи, крестик
/// «Убрать» в «Закреплено»): чёткий значок с заблюренной копией-тенью
/// (`MediaOverlayGlyph`). Закреплённая скрепка повёрнута на 45° по
/// часовой — вместе со своей тенью.
class MediaOverlayButton extends StatelessWidget {
  const MediaOverlayButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.onPressed,
    this.rotation = 0,
  });

  final String tooltip;
  final IconData icon;

  /// Цвет чёткой иконки (обычно AppAppearance.mediaOverlayIcon / …Idle).
  final Color color;

  final VoidCallback? onPressed;

  /// Угол поворота значка в радианах (0 — как нарисована).
  final double rotation;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 26,
      height: 26,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onPressed,
          child: Center(
            child: MediaOverlayGlyph(
              icon: icon,
              color: color,
              rotation: rotation,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Трёхпозиция ────────────────────────────────────────────────────────────

/// Строка трёхпозиции: переключатели СЛЕВА, название сразу за ними
/// (не у правого края). Порядок: [—][да][нет] Название.
/// value: null — «как в программе (наследовать)».
class TriRow extends StatelessWidget {
  const TriRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool? value;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          _TriSegBtn(
            active: value == null,
            text: '—',
            tooltip: 'как в программе (наследовать)',
            onTap: () => onChanged(null),
          ),
          _TriSegBtn(
            active: value == true,
            text: 'да',
            tooltip: 'показывать',
            onTap: () => onChanged(true),
          ),
          _TriSegBtn(
            active: value == false,
            text: 'нет',
            tooltip: 'скрыть',
            onTap: () => onChanged(false),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(fontSize: AppAppearance.titleFontSize),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Кнопка трёхпозиции: 34×24, чёрная заливка при активности.
/// Приватная: наружу нужна только целиком строка TriRow.
class _TriSegBtn extends StatelessWidget {
  const _TriSegBtn({
    required this.active,
    required this.text,
    required this.tooltip,
    required this.onTap,
  });

  final bool active;
  final String text;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: SizedBox(
        width: 34,
        height: 24,
        child: Tooltip(
          message: tooltip,
          child: InkWell(
            onTap: onTap,
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color:
                    active ? AppAppearance.accent : AppAppearance.background,
                border: Border.all(color: AppAppearance.accent),
              ),
              child: Text(
                text,
                style: TextStyle(
                  fontSize: AppAppearance.previewFontSize,
                  color: active
                      ? AppAppearance.background
                      : AppAppearance.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Поля и выпадающие списки ───────────────────────────────────────────────

/// Рамка текстовых полей: неактивна — тонкая серая, активна — тонкая
/// чёрная (примечание редактора, числа в радиостроках повтора).
InputDecoration thinFieldDecoration({
  EdgeInsetsGeometry contentPadding = const EdgeInsets.symmetric(
    horizontal: 6,
    vertical: 6,
  ),
}) {
  return InputDecoration(
    isDense: true,
    border: _thinBorder(AppAppearance.textSecondary, 0.5),
    enabledBorder: _thinBorder(AppAppearance.textSecondary, 0.5),
    focusedBorder: _thinBorder(AppAppearance.textPrimary, 1),
    contentPadding: contentPadding,
  );
}

OutlineInputBorder _thinBorder(Color color, double width) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(3),
      borderSide: BorderSide(color: color, width: width),
    );

/// КОМПАКТНЫЙ выпадающий список: закрытая кнопка высотой 24 с рамкой
/// (текст + стрелка), меню — showMenu с пунктами 26px (стандартные
/// 48px Material нам велики — поэтому меню рисуем сами).
class CompactDropdown<T> extends StatelessWidget {
  const CompactDropdown({
    super.key,
    this.label = '',
    required this.value,
    required this.items,
    required this.text,
    required this.onChanged,
  });

  /// Необязательная подпись перед выбранным значением.
  final String label;
  final T value;
  final List<T> items;
  final String Function(T) text;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final buttonKey = GlobalKey();
    return SizedBox(
      height: 24,
      child: InkWell(
        onTap: () => _showCompactMenu<T>(
          context: context,
          items: items,
          text: text,
          onPick: onChanged,
          buttonKey: buttonKey,
        ),
        child: Container(
          key: buttonKey,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            border:
                Border.all(color: AppAppearance.textSecondary, width: 0.5),
            borderRadius: BorderRadius.circular(3),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label.isEmpty ? text(value) : '$label ${text(value)}',
                style: const TextStyle(
                  fontSize: AppAppearance.titleFontSize,
                  color: AppAppearance.textPrimary,
                ),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.arrow_drop_down,
                size: 16,
                color: AppAppearance.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _showCompactMenu<T>({
  required BuildContext context,
  required List<T> items,
  required String Function(T) text,
  required ValueChanged<T> onPick,
  required GlobalKey buttonKey,
}) async {
  final box = buttonKey.currentContext?.findRenderObject();
  if (box is! RenderBox || !box.attached) return;
  final pos = box.localToGlobal(Offset.zero);

  final selected = await showMenu<T>(
    context: context,
    // Позиция: под кнопкой, по левому краю.
    position: RelativeRect.fromLTRB(
      pos.dx,
      pos.dy + box.size.height,
      pos.dx + 200, // правая граница меню (не мешает)
      double.infinity,
    ),
    constraints: const BoxConstraints(minWidth: 130, maxWidth: 220),
    items: [
      for (final it in items)
        PopupMenuItem<T>(
          value: it,
          height: 26, // компактные пункты (согласовано)
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            text(it),
            style: const TextStyle(
              fontSize: AppAppearance.titleFontSize,
              color: AppAppearance.textPrimary,
            ),
          ),
        ),
    ],
  );
  if (selected != null) onPick(selected);
}

// ── Кнопка диалога ────────────────────────────────────────────────────────

/// Кнопка диалога: своя рамка и заливка — язык SegmentChip (активная —
/// чёрная с белым текстом), а не Material-кнопки с цветом темы.
/// Переехала из aliases_screen: нужна и проводнику внешней папки.
class DialogButton extends StatelessWidget {
  const DialogButton({
    super.key,
    required this.label,
    required this.onTap,
    this.emphasized = false,
    this.textColor,
  });

  final String label;
  final VoidCallback onTap;
  final bool emphasized;

  /// Цвет надписи; null — по состоянию кнопки. Нужен, когда текст несёт
  /// смысл помимо действия (просроченный срок «Прогноза» — коралловый).
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    return IntrinsicWidth(
      child: SizedBox(
        height: 26,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: emphasized
                  ? AppAppearance.accent
                  : AppAppearance.background,
              border: Border.all(
                color: emphasized
                    ? AppAppearance.accent
                    : AppAppearance.textSecondary,
                width: 0.5,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: AppAppearance.previewFontSize,
                color: textColor ??
                    (emphasized
                        ? AppAppearance.background
                        : AppAppearance.textPrimary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Звёзды оценки ──────────────────────────────────────────────────────────

/// Оценка звёздами 0–5 (книги в files_states). Два обличья, оба — как в
/// старом проекте:
///   • строка списка: showEmpty = false — ТОЛЬКО залитые, неоценённая
///     книга звёзд не показывает вовсе;
///   • панель читалки: showEmpty = true + onTap — пустые контурные,
///     тап по звезде ставит оценку; повторный тап по текущей — caller
///     трактует сам (читалка сбрасывает в 0, как в старом редакторе).
/// Цвета — параметрами из AppAppearance: на белом свои, на тёмной панели
/// свои (инверсные).
class StarRating extends StatelessWidget {
  const StarRating({
    super.key,
    required this.value,
    this.size = AppAppearance.starSizeRow,
    this.showEmpty = false,
    this.filledColor,
    this.emptyColor,
    this.onTap,
  });

  /// Текущая оценка 0–5.
  final int value;

  /// Размер звезды.
  final double size;

  /// Показывать ли пустые (контурные) звёзды до пятой.
  final bool showEmpty;

  /// Цвет залитой звезды (дефолт — на белом фоне).
  final Color? filledColor;

  /// Цвет контурной звезды (дефолт — на белом фоне).
  final Color? emptyColor;

  /// Тап по n-й звезде (нет — только показ).
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final filled = filledColor ?? AppAppearance.starFill;
    final empty = emptyColor ?? AppAppearance.starIdle;
    final cb = onTap;

    final children = <Widget>[];
    for (var star = 1; star <= 5; star++) {
      if (value >= star) {
        children.add(_star(Icons.star, filled, star, cb));
      } else if (showEmpty) {
        children.add(_star(Icons.star_border, empty, star, cb));
      }
    }
    if (children.isEmpty) return const SizedBox.shrink(); // не оценено
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < children.length; i++)
          Padding(
            // Зазор после каждой, кроме последней.
            padding: EdgeInsets.only(
              right: i == children.length - 1
                  ? 0
                  : AppAppearance.starSpacing,
            ),
            child: children[i],
          ),
      ],
    );
  }

  Widget _star(IconData icon, Color color, int star, ValueChanged<int>? cb) {
    return GestureDetector(
      // Зона щедрее картинки: мелкие звёзды иначе не попасть (принцип
      // «зона попадания ≠ визуальный размер», как у свитча и драга).
      behavior: HitTestBehavior.opaque,
      onTap: cb == null ? null : () => cb(star),
      child: Icon(icon, size: size, color: color),
    );
  }
}
