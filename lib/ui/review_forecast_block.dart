// ─────────────────────────────────────────────────────────────────────────
// review_forecast_block.dart — блок обзора «Прогноз»: вид и правка
//
// Верхняя часть: слева в одну строку подпись «Срок» и дата, сразу за ними —
// текст. Нижняя часть: слева «Сделано, N %», сразу за ним — текст. Пары
// прижаты к верхнему краю части: при многострочном тексте подпись и
// значение остаются в левом верхнем углу. Части разделены тонкой серой
// линией.
//
// В виде для чтения (карточка и блок вне правки) после даты и после «%»
// стоит точка — конец предложения перед текстом: «Срок 31.12.2026. Текст»,
// «Сделано, 40 %. Текст». Пустой срок точки не получает (нет даты), «%» —
// получает всегда. В правке точек нет.
//
// Вне правки блок — простой текст (ReviewForecastView; его же берёт
// карточка списка). В правке (ReviewForecastEditor) доступны СРАЗУ все
// поля: оба текста, срок (кнопка-дата → календарь) и процент (целое
// 0–100, пусто разрешено). Цвета — только из AppAppearance.
//
// Своей заливки у полей и даты нет: в правке фон даёт выделенный блок,
// поэтому все элементы блока лежат на одном сером фоне выделения
// (белым дата больше не заливается).
//
// Просроченный срок (≤ сегодня) при пустом проценте — тёмно-коралловый:
// и в режиме чтения, и на кнопке-дате в правке (условие считается заново
// на каждый ввод процента).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show
        FilteringTextInputFormatter,
        LengthLimitingTextInputFormatter,
        TextEditingValue,
        TextInputFormatter;

import '../core/calendar/date_key.dart' show dateKeyOf;
import '../core/review/review_forecast.dart';
import 'appearance.dart';
import 'common_controls.dart';

/// Блок «Прогноз» без правки: общий вид для редактора и карточки списка.
class ReviewForecastView extends StatelessWidget {
  const ReviewForecastView({super.key, required this.forecast, this.today});

  final ReviewForecast forecast;

  /// День для проверки просрочки; null — сегодня (открыто тестам).
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final overdue = forecast.isOverdue(today ?? DateTime.now());
    final percent = forecast.percent;
    final dueText = forecast.dueText;
    final body = AppAppearance.reviewBodyStyle();
    final dueStyle = body.copyWith(
      color: overdue
          ? AppAppearance.reviewForecastOverdue
          : AppAppearance.textPrimary,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _part(
          lead: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Срок', style: body),
              const SizedBox(width: AppAppearance.reviewForecastLabelGap),
              Text(dueText.isEmpty ? dueText : '$dueText.', style: dueStyle),
            ],
          ),
          text: Text(forecast.topText, style: body),
        ),
        _divider(),
        _part(
          lead: Text(
            percent == null ? 'Сделано, %.' : 'Сделано, $percent %.',
            style: body,
          ),
          text: Text(forecast.bottomText, style: body),
        ),
      ],
    );
  }
}

/// Блок «Прогноз» в правке: оба текста, срок и процент — сразу.
class ReviewForecastEditor extends StatelessWidget {
  const ReviewForecastEditor({
    super.key,
    required this.topController,
    required this.bottomController,
    required this.percentController,
    required this.topFocusNode,
    required this.bottomFocusNode,
    required this.percentFocusNode,
    required this.due,
    required this.onPickDue,
  });

  final TextEditingController topController;
  final TextEditingController bottomController;
  final TextEditingController percentController;
  final FocusNode topFocusNode;
  final FocusNode bottomFocusNode;
  final FocusNode percentFocusNode;

  /// Выбранный срок; null — ещё не указан (тогда сохранение не пройдёт).
  final DateTime? due;

  /// Тап по сроку — открыть календарь (правка идёт одним шагом).
  final VoidCallback onPickDue;

  String get _dueKey => due == null ? '' : dateKeyOf(due!);

  @override
  Widget build(BuildContext context) {
    final body = AppAppearance.reviewBodyStyle();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _part(
          lead: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Срок', style: body),
              const SizedBox(width: AppAppearance.reviewForecastLabelGap),
              // Цвет срока зависит от процента: при вводе пересчитываем.
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: percentController,
                builder: (context, value, _) {
                  final overdue = ReviewForecast(
                    dueKey: _dueKey,
                    percent: int.tryParse(value.text.trim()),
                  ).isOverdue(DateTime.now());
                  final dueText = ReviewForecast(dueKey: _dueKey).dueText;
                  return _dueField(
                    label: dueText.isEmpty ? 'Указать' : dueText,
                    style: body,
                    overdue: overdue,
                  );
                },
              ),
            ],
          ),
          text: _textField(topController, topFocusNode, body),
        ),
        _divider(),
        _part(
          lead: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Сделано,', style: body),
              const SizedBox(width: AppAppearance.reviewForecastLabelGap),
              SizedBox(
                width: AppAppearance.reviewForecastPercentFieldWidth,
                child: TextField(
                  controller: percentController,
                  focusNode: percentFocusNode,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: body,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                    _PercentInputFormatter(),
                  ],
                  decoration: thinFieldDecoration(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 4,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppAppearance.reviewForecastLabelGap),
              Text('%', style: body),
            ],
          ),
          text: _textField(bottomController, bottomFocusNode, body),
        ),
      ],
    );
  }

  /// Кнопка-дата в правке: тонкая рамка как у полей, но БЕЗ своей заливки —
  /// фон даёт выделенный блок, поэтому дата лежит на том же сером фоне
  /// выделения, что и текстовые поля.
  Widget _dueField({
    required String label,
    required TextStyle style,
    required bool overdue,
  }) {
    return InkWell(
      onTap: onPickDue,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
          border: Border.all(color: AppAppearance.textSecondary, width: 0.5),
          borderRadius: BorderRadius.circular(
            AppAppearance.reviewForecastDueRadius,
          ),
        ),
        child: Text(
          label,
          style: style.copyWith(
            color: overdue
                ? AppAppearance.reviewForecastOverdue
                : AppAppearance.textPrimary,
          ),
        ),
      ),
    );
  }

  /// Поле текста. onTapOutside намеренно нет: все поля блока правятся
  /// одним заходом — тап из верхнего текста в нижний не должен закрывать
  /// правку. Выход — Ctrl+Enter, Esc или тап по другому блоку.
  Widget _textField(
    TextEditingController controller,
    FocusNode focusNode,
    TextStyle style,
  ) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      minLines: 1,
      maxLines: null,
      style: style,
      decoration: thinFieldDecoration(),
    );
  }
}

/// Часть блока: слева подпись со значением, сразу за ними — текст.
/// Выравнивание по верху: при многострочном тексте подпись и значение
/// остаются в левом верхнем углу своей части.
Widget _part({required Widget lead, required Widget text}) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      lead,
      const SizedBox(width: AppAppearance.reviewForecastTextGap),
      Expanded(child: text),
    ],
  );
}

/// Тонкая серая линия между верхней и нижней частью.
Widget _divider() {
  return Padding(
    padding: const EdgeInsets.symmetric(
      vertical: AppAppearance.reviewForecastPartGap,
    ),
    child: Container(
      height: AppAppearance.reviewForecastDividerWidth,
      color: AppAppearance.reviewForecastDivider,
    ),
  );
}

/// Процент «Сделано»: пропускает только пусто или целое 0–100.
/// Ведущий ноль не даём набрать, чтобы «0» не превращался в «05».
class _PercentInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.trim();
    if (text.isEmpty) return newValue;
    if (text.length > 1 && text.startsWith('0')) return oldValue;
    final value = int.tryParse(text);
    if (value == null ||
        value < reviewForecastPercentMin ||
        value > reviewForecastPercentMax) {
      return oldValue;
    }
    return newValue;
  }
}
