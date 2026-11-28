// Проверки вида блока «Прогноз»: в верхней части «Срок» и дата стоят
// левее текста в одну строку, в нижней — «Сделано, N %» левее текста.
// В виде для чтения после даты и после «%» стоит точка, в правке — нет.
// При многострочном тексте подпись и значение остаются в левом верхнем
// углу части. В правке у даты нет своей заливки: фон у всех элементов
// блока общий (серый фон выделения).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/review/review_forecast.dart' show ReviewForecast;
import 'package:py_tasks2/ui/appearance.dart';
import 'package:py_tasks2/ui/review_forecast_block.dart';

const String dueText = '31.12.2026';
// В виде для чтения после даты стоит точка (в правке подпись без неё).
const String dueViewText = '31.12.2026.';
// Многострочный текст задан явными переносами: так проверка не зависит от
// метрик шрифта в тестовом окружении.
const String longTop = 'первая строка\nвторая строка\nтретья строка\n'
    'четвёртая строка';
const String longBottom = 'первая строка\nвторая строка\nтретья строка\n'
    'четвёртая строка';

void main() {
  Widget wrap(Widget child, {double width = 300}) => MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  );

  ReviewForecast forecast({
    String top = 'верхний',
    String bottom = 'нижний',
    int? percent = 40,
  }) => ReviewForecast(
    topText: top,
    dueKey: '2026-12-31',
    bottomText: bottom,
    percent: percent,
  );

  Future<void> pumpEditor(
    WidgetTester tester, {
    String top = 'верхний',
    String bottom = 'нижний',
    String percent = '40',
    double width = 300,
  }) async {
    final topController = TextEditingController(text: top);
    final bottomController = TextEditingController(text: bottom);
    final percentController = TextEditingController(text: percent);
    final topFocusNode = FocusNode();
    final bottomFocusNode = FocusNode();
    final percentFocusNode = FocusNode();
    addTearDown(topController.dispose);
    addTearDown(bottomController.dispose);
    addTearDown(percentController.dispose);
    addTearDown(topFocusNode.dispose);
    addTearDown(bottomFocusNode.dispose);
    addTearDown(percentFocusNode.dispose);

    await tester.pumpWidget(
      wrap(
        ReviewForecastEditor(
          topController: topController,
          bottomController: bottomController,
          percentController: percentController,
          topFocusNode: topFocusNode,
          bottomFocusNode: bottomFocusNode,
          percentFocusNode: percentFocusNode,
          due: DateTime(2026, 12, 31),
          onPickDue: () {},
        ),
        width: width,
      ),
    );
  }

  group('вид вне правки', () {
    testWidgets('верх: «Срок» и дата — левее текста, в одной строке',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          ReviewForecastView(
            forecast: forecast(),
            today: DateTime(2026, 11, 28),
          ),
        ),
      );

      final label = tester.getRect(find.text('Срок'));
      final date = tester.getRect(find.text(dueViewText));
      final text = tester.getRect(find.text('верхний'));

      // «Срок» и дата — последовательно друг за другом.
      expect(label.left, lessThan(date.left));
      expect(label.top, moreOrLessEquals(date.top));
      // Текст — уже после них и по тому же верху.
      expect(date.right, lessThanOrEqualTo(text.left));
      expect(label.top, moreOrLessEquals(text.top));
    });

    testWidgets('низ: «Сделано, N %» — левее текста, в одной строке',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          ReviewForecastView(
            forecast: forecast(),
            today: DateTime(2026, 11, 28),
          ),
        ),
      );

      final made = tester.getRect(find.text('Сделано, 40 %.'));
      final text = tester.getRect(find.text('нижний'));

      expect(made.right, lessThanOrEqualTo(text.left));
      expect(made.top, moreOrLessEquals(text.top));
    });

    testWidgets('многострочный текст: «Срок» и дата — в левом верхнем углу',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          ReviewForecastView(
            forecast: forecast(top: longTop, bottom: longBottom),
            today: DateTime(2026, 11, 28),
          ),
        ),
      );

      final label = tester.getRect(find.text('Срок'));
      final date = tester.getRect(find.text(dueViewText));
      final topText = tester.getRect(find.text(longTop));
      final made = tester.getRect(find.text('Сделано, 40 %.'));
      final bottomText = tester.getRect(find.text(longBottom));

      // Текст действительно многострочный.
      expect(topText.height, greaterThan(label.height * 3));
      expect(bottomText.height, greaterThan(made.height * 3));

      // Подпись и значение — сверху и левее текста, а не по центру/низу.
      expect(label.top, moreOrLessEquals(topText.top));
      expect(date.top, moreOrLessEquals(topText.top));
      expect(date.right, lessThanOrEqualTo(topText.left));
      expect(made.top, moreOrLessEquals(bottomText.top));
      expect(made.right, lessThanOrEqualTo(bottomText.left));
    });

    testWidgets('«Срок» — 13 px и чёрный, как остальные элементы блока',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          ReviewForecastView(
            forecast: forecast(),
            today: DateTime(2026, 11, 28),
          ),
        ),
      );

      final label = tester.widget<Text>(find.text('Срок'));
      final date = tester.widget<Text>(find.text(dueViewText));

      expect(label.style?.fontSize, AppAppearance.titleFontSize);
      expect(label.style?.color, AppAppearance.textPrimary);
      expect(date.style?.fontSize, AppAppearance.titleFontSize);
      expect(date.style?.color, AppAppearance.textPrimary);
    });

    testWidgets('после даты и после «%» — точка, перед текстом',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          ReviewForecastView(
            forecast: forecast(),
            today: DateTime(2026, 11, 28),
          ),
        ),
      );

      final date = tester.getRect(find.text(dueViewText));
      final topText = tester.getRect(find.text('верхний'));
      final made = tester.getRect(find.text('Сделано, 40 %.'));
      final bottomText = tester.getRect(find.text('нижний'));

      // Точка входит в значение, а текст идёт уже после неё.
      expect(date.right, lessThanOrEqualTo(topText.left));
      expect(made.right, lessThanOrEqualTo(bottomText.left));
    });

    testWidgets('пустой срок точки не получает, пустой процент — получает',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          const ReviewForecastView(
            forecast: ReviewForecast(topText: 'верхний', bottomText: 'нижний'),
          ),
        ),
      );

      // Даты нет — нет и «Срок .»: отдельной точки в блоке не остаётся.
      expect(find.text('.'), findsNothing);
      expect(find.text('Срок'), findsOneWidget);
      // «%» показан всегда — точка после него тоже.
      expect(find.text('Сделано, %.'), findsOneWidget);
      expect(find.text('верхний'), findsOneWidget);
      expect(find.text('нижний'), findsOneWidget);
    });
  });

  group('правка', () {
    testWidgets('срок и дата — левее полей, «Сделано,» — левее нижнего текста',
        (tester) async {
      await pumpEditor(tester);

      final label = tester.getRect(find.text('Срок'));
      final date = tester.getRect(find.text(dueText));
      final topField = tester.getRect(find.byType(TextField).at(0));
      final made = tester.getRect(find.text('Сделано,'));
      final percentField = tester.getRect(find.byType(TextField).at(1));
      final bottomField = tester.getRect(find.byType(TextField).at(2));

      // Верх: «Срок», дата, затем поле верхнего текста — в одной строке.
      expect(label.left, lessThan(date.left));
      expect((label.top - date.top).abs(), lessThan(3));
      expect(date.right, lessThanOrEqualTo(topField.left));
      expect((label.top - topField.top).abs(), lessThan(3));

      // Низ: «Сделано,», поле процента и «%» — левее нижнего текста.
      expect(made.left, lessThan(percentField.left));
      expect(percentField.right, lessThanOrEqualTo(bottomField.left));
      expect((made.top - percentField.top).abs(), lessThan(3));
    });

    testWidgets('многострочный текст: срок и дата — сверху, у даты тот же '
        'шрифт', (tester) async {
      await pumpEditor(tester, top: longTop, bottom: longBottom);

      final label = tester.getRect(find.text('Срок'));
      final date = tester.getRect(find.text(dueText));
      final topField = tester.getRect(find.byType(TextField).at(0));

      expect(topField.height, greaterThan(40));
      expect(label.top, lessThan(topField.center.dy));
      expect((date.top - topField.top).abs(), lessThan(4));

      final labelStyle = tester.widget<Text>(find.text('Срок')).style;
      final dateStyle = tester.widget<Text>(find.text(dueText)).style;
      expect(labelStyle?.fontSize, AppAppearance.titleFontSize);
      expect(labelStyle?.color, AppAppearance.textPrimary);
      expect(dateStyle?.fontSize, AppAppearance.titleFontSize);
      expect(dateStyle?.color, AppAppearance.textPrimary);
    });

    testWidgets('у даты нет своей заливки: фон общий, как у полей',
        (tester) async {
      await pumpEditor(tester);

      // Кнопка-дата красит только рамку, заливку даёт выделенный блок.
      final inkWell = find.ancestor(
        of: find.text(dueText),
        matching: find.byType(InkWell),
      );
      expect(inkWell, findsOneWidget);
      final dueBox = find.descendant(
        of: inkWell,
        matching: find.byType(Container),
      );
      expect(dueBox, findsOneWidget);
      final decoration =
          tester.widget<Container>(dueBox).decoration! as BoxDecoration;
      expect(decoration.color, isNull);

      // Поля ввода тоже без своей заливки — фон у всех элементов один.
      for (final field in tester.widgetList<TextField>(
        find.byType(TextField),
      )) {
        expect(field.decoration?.filled, isNot(true));
        expect(field.decoration?.fillColor, isNull);
      }
    });
  });
}
