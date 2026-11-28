// Виджет-тесты секции «Внешнее открытие»: текстовый блок (1…5 строк),
// подсказки формата рядом, сохранение сырого текста, разбор строк/«;» и
// комментариев «-» и очистка строки настройки при пустом тексте.

import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart' show AppDatabase;
import 'package:py_tasks2/core/external/external_open_settings.dart'
    show externalOpenExtensionsKey;
import 'package:py_tasks2/state/app_state.dart' show appDatabaseProvider;
import 'package:py_tasks2/state/external_open_settings.dart'
    show externalOpenSettingsProvider;
import 'package:py_tasks2/ui/external_open_settings_section.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<String?> storedValue() async {
    final query = db.select(db.settings)
      ..where((s) => s.key.equals(externalOpenExtensionsKey));
    return (await query.getSingleOrNull())?.value;
  }

  Future<void> pumpSection(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ExternalOpenSettingsSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('текстовый блок: 1…5 строк и подсказки формата рядом',
      (tester) async {
    await pumpSection(tester);

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.minLines, 1);
    expect(field.maxLines, 5);
    expect(field.keyboardType, TextInputType.multiline);

    expect(find.text('Каждое расширение — с новой строки или через «;».'),
        findsOneWidget);
    expect(find.textContaining('начинающаяся с «-»'), findsOneWidget);
    expect(find.text('Например: .docx; .pdf'), findsOneWidget);
  });

  testWidgets('ввод через «;» сохраняет сырой текст и разбирает расширения',
      (tester) async {
    await pumpSection(tester);
    await tester.enterText(find.byType(TextField), '.docx; .pdf');
    await tester.pumpAndSettle();

    expect(await storedValue(), '.docx; .pdf');
    expect(
      container.read(externalOpenSettingsProvider).extensions,
      ['.docx', '.pdf'],
    );
  });

  testWidgets('ввод по строкам и комментарий «-» не учитывается',
      (tester) async {
    await pumpSection(tester);
    const text = '.docx\n- .txt\n.pdf; .exe';
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle();

    expect(await storedValue(), text);
    expect(
      container.read(externalOpenSettingsProvider).extensions,
      ['.docx', '.pdf', '.exe'],
    );
  });

  testWidgets('пустой текст стирает строку настройки', (tester) async {
    await pumpSection(tester);
    await tester.enterText(find.byType(TextField), '.txt');
    await tester.pumpAndSettle();
    expect(await storedValue(), '.txt');

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(await storedValue(), isNull);
  });

  testWidgets('текст из настроек подставляется в блок при открытии',
      (tester) async {
    await container
        .read(externalOpenSettingsProvider.notifier)
        .setText('.txt\n- .pdf');
    await pumpSection(tester);

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '.txt\n- .pdf',
    );
  });
}
