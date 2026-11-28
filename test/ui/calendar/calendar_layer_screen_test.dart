// Проверки экрана слоя календаря: вставка из буфера сама проверяет текст
// и применяет его (или показывает ошибки диалогом), копирование — в буфер,
// превью заполняет ряд месяцами по ширине.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/calendar/calendar_layout.dart';
import 'package:py_tasks2/core/calendar/date_key.dart';
import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/db/calendar_store.dart';
import 'package:py_tasks2/state/app_state.dart' show appDatabaseProvider;
import 'package:py_tasks2/ui/appearance.dart';
import 'package:py_tasks2/ui/calendar/calendar_layer_screen.dart';

final RegExp _monthTitlePattern = RegExp(
  '^(${monthFullRu.map((String name) => name[0].toUpperCase() + name.substring(1)).join('|')}) \\d{4}\$',
);

Finder _monthTitles() => find.byWidgetPredicate(
  (Widget w) => w is Text && _monthTitlePattern.hasMatch(w.data ?? ''),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late ProviderContainer container;
  late String layerUuid;
  String? clipboardText;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    layerUuid = (await CalendarStore(db).createLayer('Слой')).uuid;
    clipboardText = null;

    // Буфер обмена в тестах — заглушка системного канала.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (
          MethodCall call,
        ) async {
          if (call.method == 'Clipboard.getData') {
            final String? text = clipboardText;
            return text == null ? null : <String, dynamic>{'text': text};
          }
          if (call.method == 'Clipboard.setData') {
            final Map<Object?, Object?> args =
                call.arguments as Map<Object?, Object?>;
            clipboardText = args['text'] as String?;
          }
          return null;
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    container.dispose();
    await db.close();
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    // Экран длинный: вьюпорт по умолчанию 800×600 не строит низ списка.
    tester.view.physicalSize = const Size(1000, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: CalendarLayerScreen(layerUuid: layerUuid)),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Диапазон по умолчанию — текущий год; для проверок ставим свой.
  Future<void> setRange(
    WidgetTester tester,
    String from,
    String to,
  ) async {
    await tester.enterText(find.byType(TextField).at(1), from);
    await tester.enterText(find.byType(TextField).at(2), to);
    await tester.pump();
  }

  Future<void> tapPaste(WidgetTester tester) async {
    await tester.tap(find.text('Вставить из буфера'));
    await tester.pump();
    await tester.pumpAndSettle();
  }

  /// Дать временному хинту уйти, чтобы не оставлять таймер в конце теста.
  Future<void> hideHint(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  testWidgets('нет поля ввода текста и кнопок «Проверить»/«Применить»', (
    tester,
  ) async {
    await pumpScreen(tester);

    expect(find.text('Проверить'), findsNothing);
    expect(find.text('Применить'), findsNothing);
    expect(find.text('Экспорт'), findsNothing);
    expect(find.text('01.01.2026 Новый год'), findsNothing);
    // Остались только три поля: имя слоя, «С даты», «До даты».
    expect(find.byType(TextField), findsNWidgets(3));

    expect(find.text('Вставить из буфера'), findsOneWidget);
    expect(find.text('Скопировать в буфер обмена'), findsOneWidget);
  });

  testWidgets('пустой буфер — хинт, записи не меняются', (tester) async {
    await pumpScreen(tester);
    clipboardText = '';

    await tapPaste(tester);

    expect(find.text('Буфер обмена пуст'), findsOneWidget);
    expect(await CalendarStore(db).entriesOf(layerUuid), isEmpty);
    await hideHint(tester);
  });

  testWidgets('ошибки вставки — диалог, записи не меняются', (tester) async {
    await pumpScreen(tester);
    await setRange(tester, '01.01.2026', '31.12.2026');
    clipboardText = 'мусор\n05.05.2026 Праздник';

    await tapPaste(tester);

    expect(find.text('Ошибки импорта'), findsOneWidget);
    expect(find.textContaining('мусор в начале строки'), findsOneWidget);
    expect(await CalendarStore(db).entriesOf(layerUuid), isEmpty);

    await tester.tap(find.text('Закрыть'));
    await tester.pumpAndSettle();
    expect(find.text('Ошибки импорта'), findsNothing);
    expect(find.textContaining('Импорт прошёл успешно'), findsNothing);
  });

  testWidgets('дата вне диапазона — диалог об ошибке', (tester) async {
    await pumpScreen(tester);
    await setRange(tester, '01.01.2026', '31.01.2026');
    clipboardText = '05.05.2026 Праздник';

    await tapPaste(tester);

    expect(find.text('Ошибки импорта'), findsOneWidget);
    expect(find.textContaining('дата вне диапазона'), findsOneWidget);
    expect(await CalendarStore(db).entriesOf(layerUuid), isEmpty);

    await tester.tap(find.text('Закрыть'));
    await tester.pumpAndSettle();
  });

  testWidgets('без ошибок — применяет и показывает успешный хинт', (
    tester,
  ) async {
    await pumpScreen(tester);
    await setRange(tester, '01.01.2026', '31.12.2026');
    clipboardText = '05.05.2026 Праздник\n06.05.2026';

    await tapPaste(tester);

    expect(find.text('Импорт прошёл успешно: записей — 2'), findsOneWidget);
    expect(find.text('Ошибки импорта'), findsNothing);
    expect(await CalendarStore(db).entriesOf(layerUuid), [
      (date: '2026-05-05', title: 'Праздник'),
      (date: '2026-05-06', title: null),
    ]);
    await hideHint(tester);
  });

  testWidgets('«Скопировать в буфер обмена» кладёт текст слоя в буфер', (
    tester,
  ) async {
    await CalendarStore(db).replaceRange(
      layerUuid: layerUuid,
      from: '2026-01-01',
      to: '2026-12-31',
      entries: [
        (date: '2026-05-06', title: null),
        (date: '2026-05-05', title: 'Праздник'),
      ],
    );
    await pumpScreen(tester);

    await tester.tap(find.text('Скопировать в буфер обмена'));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(clipboardText, '05.05.2026 Праздник\n06.05.2026');
    expect(find.text('Скопировано записей: 2'), findsOneWidget);
    await hideHint(tester);
  });

  testWidgets('превью — столько месяцев, сколько влезает в ряд по ширине', (
    tester,
  ) async {
    await pumpScreen(tester);

    // 1000 — ширина окна, 16 — горизонтальные отступы ListView (8+8).
    final int expected = monthColumnsFit(
      width: 1000 - 16 - AppAppearance.calendarNavWidth,
      minBlockWidth: AppAppearance.calendarMonthBlockMinWidth,
      gap: AppAppearance.calendarMonthGap,
    );
    expect(expected, greaterThan(1));
    expect(_monthTitles(), findsNWidgets(expected));
  });
}
