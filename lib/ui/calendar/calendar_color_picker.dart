// ─────────────────────────────────────────────────────────────────────────
// calendar_color_picker.dart — выбор цвета слоя календаря
//
// СВОЙ виджет: выбор цвета из читалки (book_settings_body) не
// переиспользуем — у него свои цвета и своё хранение.
//
// Палитр ДВЕ (AppAppearance):
//   • [CalendarColorRole.text] — цвет числа: тёмные тона
//     (calendarTextColorPresets), чтобы читались на светлом фоне;
//   • [CalendarColorRole.background] — цвет фона ячейки: светлые тона
//     (calendarBackgroundColorPresets), на них читается любой текст.
// Пары подобраны по номеру: фон №1 — текст №1 и т.д. Произвольных hex нет.
//
// СЛЕВА перед цветами — свотч «без цвета» (белый фон, чёрная диагональ):
// выбор означает, что слой НЕ задаёт этот цвет (null) и менять его не
// надо — действует значение слоя ниже (согласовано).
//
// Оформление — по аналогии с фоном книг: сторона 22, рамка 0.5 у
// обычного свотча и 2 у выбранного, серый = полупрозрачный чёрный.
// Все цвета — только из AppAppearance.
//
// [allowClear] — повторный тап по выбранному свотчу возвращает null
// (то же, что «без цвета»): привычка из прежней версии.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../appearance.dart';

/// Что слой красит этим цветом — от этого зависит палитра.
enum CalendarColorRole {
  /// Цвет числа дня.
  text,

  /// Цвет заливки ячейки дня.
  background,
}

class CalendarColorPicker extends StatelessWidget {
  const CalendarColorPicker({
    super.key,
    required this.selected,
    required this.role,
    required this.onChanged,
    this.allowClear = false,
  });

  /// Текущий выбранный hex ('#RRGGBB') или null — «без цвета».
  final String? selected;

  /// Что красим: число или фон — выбирает палитру.
  final CalendarColorRole role;

  /// Выбор цвета; null — «без цвета» (слой не задаёт цвет).
  final ValueChanged<String?> onChanged;

  /// Разрешить снятие выбора повторным тапом.
  final bool allowClear;

  /// Пресеты и их подписи для роли.
  List<String> get _presets => role == CalendarColorRole.background
      ? AppAppearance.calendarBackgroundColorPresets
      : AppAppearance.calendarTextColorPresets;

  List<String> get _names => role == CalendarColorRole.background
      ? AppAppearance.calendarBackgroundColorNames
      : AppAppearance.calendarTextColorNames;

  @override
  Widget build(BuildContext context) {
    final presets = _presets;
    final names = _names;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            right: AppAppearance.calendarSwatchGap,
          ),
          child: _noneSwatch(isSelected: selected == null),
        ),
        for (var i = 0; i < presets.length; i++)
          Padding(
            padding: const EdgeInsets.only(
              right: AppAppearance.calendarSwatchGap,
            ),
            child: _swatch(
              hex: presets[i],
              name: i < names.length ? names[i] : presets[i],
              isSelected: _isSelected(presets[i]),
            ),
          ),
      ],
    );
  }

  bool _isSelected(String hex) {
    final current = selected;
    if (current == null) return false;
    return current.toUpperCase() == hex.toUpperCase();
  }

  /// Свотч «без цвета»: белый фон, чёрная диагональная линия.
  Widget _noneSwatch({required bool isSelected}) {
    return Tooltip(
      message: AppAppearance.calendarColorNoneName,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppAppearance.calendarSwatchRadius),
        onTap: () => onChanged(null),
        child: Container(
          width: AppAppearance.calendarSwatchSize,
          height: AppAppearance.calendarSwatchSize,
          decoration: BoxDecoration(
            color: AppAppearance.background,
            border: Border.all(
              color: isSelected
                  ? AppAppearance.textPrimary
                  : AppAppearance.calendarSwatchIdleBorder,
              width: isSelected
                  ? AppAppearance.calendarSwatchSelectedBorderWidth
                  : AppAppearance.calendarSwatchIdleBorderWidth,
            ),
            borderRadius:
                BorderRadius.circular(AppAppearance.calendarSwatchRadius),
          ),
          child: CustomPaint(
            painter: const _DiagonalLinePainter(
              color: AppAppearance.textPrimary,
              strokeWidth: AppAppearance.calendarSwatchNoneStrokeWidth,
            ),
          ),
        ),
      ),
    );
  }

  Widget _swatch({
    required String hex,
    required String name,
    required bool isSelected,
  }) {
    final color = AppAppearance.calendarColorOf(hex) ?? AppAppearance.background;
    return Tooltip(
      message: name,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppAppearance.calendarSwatchRadius),
        onTap: () {
          // Повторный тап по выбранному — «не задаёт цвет».
          if (isSelected && allowClear) {
            onChanged(null);
            return;
          }
          onChanged(hex);
        },
        child: Container(
          width: AppAppearance.calendarSwatchSize,
          height: AppAppearance.calendarSwatchSize,
          decoration: BoxDecoration(
            color: color,
            border: Border.all(
              color: isSelected
                  ? AppAppearance.textPrimary
                  : AppAppearance.calendarSwatchIdleBorder,
              width: isSelected
                  ? AppAppearance.calendarSwatchSelectedBorderWidth
                  : AppAppearance.calendarSwatchIdleBorderWidth,
            ),
            borderRadius:
                BorderRadius.circular(AppAppearance.calendarSwatchRadius),
          ),
        ),
      ),
    );
  }
}

/// Диагональ из левого верхнего угла в правый нижний — знак «без цвета».
class _DiagonalLinePainter extends CustomPainter {
  const _DiagonalLinePainter({
    required this.color,
    required this.strokeWidth,
  });

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    // Линия внутри свотча: не залезает на его рамку.
    final double inset = strokeWidth / 2;
    canvas.drawLine(
      Offset(inset, inset),
      Offset(size.width - inset, size.height - inset),
      paint,
    );
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) =>
      oldDelegate is! _DiagonalLinePainter ||
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth;
}
