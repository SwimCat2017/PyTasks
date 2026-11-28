// Проверки экрана «Алиасы»: пустое состояние, добавление, ручной ввод
// пути, пометка недоступности, удаление. file_picker не зовём — путь
// вводим руками: тест не зависит от системного диалога выбора папки.

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/db/folder_alias_repository.dart';
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/ui/aliases_screen.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late FolderAliasRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    repo = FolderAliasRepository(db);
    addTearDown(container.dispose);
    addTearDown(db.close);
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: AliasesScreen()),
      ),
    );
    await tester.pumpAndSettle(); // initState → _reload
  }

  testWidgets('пусто: подсказка и строка добавления', (tester) async {
    await pumpScreen(tester);
    expect(find.text('добавить алиас'), findsOneWidget);
    expect(
      find.text('Алиас — короткое имя папки на диске: «project» вместо '
          'длинного пути. Задачи смогут ссылаться на папки по имени.'),
      findsOneWidget,
    );
    expect(find.text('путь не выбран'), findsNothing);
  });

  testWidgets('добавление: имя → строка с «путь не выбран»', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.text('добавить алиас'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'project');
    await tester.tap(find.text('создать'));
    await tester.pumpAndSettle();

    expect(find.text('project'), findsOneWidget);
    expect(find.text('путь не выбран'), findsOneWidget);
  });

  testWidgets('плохое имя: ошибка в диалоге, алиас не создаётся',
      (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.text('добавить алиас'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'my books');
    await tester.tap(find.text('создать'));
    await tester.pumpAndSettle();

    expect(
      find.text('имя: буквы, цифры, «_», «-»; без пробелов, точек и слэшей'),
      findsOneWidget,
    );

    await tester.tap(find.text('отмена'));
    await tester.pumpAndSettle();
    expect(find.text('путь не выбран'), findsNothing);
  });

  testWidgets('дубликат без учёта регистра: ошибка', (tester) async {
    await repo.create('project');
    await pumpScreen(tester);

    await tester.tap(find.text('добавить алиас'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Project');
    await tester.tap(find.text('создать'));
    await tester.pumpAndSettle();

    expect(find.text('такой алиас уже есть'), findsOneWidget);
  });

  testWidgets('путь вручную: недоступная папка помечается', (tester) async {
    await repo.create('project');
    await pumpScreen(tester);

    await tester.tap(find.text('project'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'C:\\НетТакойПапки');
    await tester.tap(find.text('сохранить'));
    await tester.pumpAndSettle();

    expect(find.text('C:\\НетТакойПапки'), findsOneWidget);
    expect(find.text('папка недоступна'), findsOneWidget);
  });

  testWidgets('путь существует: пометки недоступности нет', (tester) async {
    // Каталог, который УЖЕ существует на машине тестов, — системный
    // временный. Создавать свой нельзя: настоящий асинхронный
    // ввод-вывод (createTemp) внутри testWidgets не выполняется —
    // тест живёт в ускоренном времени, события реального диска до
    // него не доходят, и await висит вечно. Синхронные проверки
    // (existsSync в строке списка) — работают, поэтому берём путь,
    // который уже есть, вместо создания своего.
    final dir = Directory.systemTemp;
    
    await repo.create('project');
    await pumpScreen(tester);

    await tester.tap(find.text('project'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), dir.path);
    await tester.tap(find.text('сохранить'));
    await tester.pumpAndSettle();

    expect(find.text(dir.path), findsOneWidget);
    expect(find.text('папка недоступна'), findsNothing);
  });

  testWidgets('очистка пути: пустое поле = «не выбран»', (tester) async {
    await repo.create('project');
    await repo.setPath('project', 'C:\\Projects');
    await pumpScreen(tester);

    await tester.tap(find.text('project'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('сохранить'));
    await tester.pumpAndSettle();

    expect(find.text('путь не выбран'), findsOneWidget);
    expect(find.text('C:\\Projects'), findsNothing);
  });

  testWidgets('удаление с подтверждением', (tester) async {
    await repo.create('project');
    await pumpScreen(tester);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    expect(find.text('Удалить алиас «project»?'), findsOneWidget);

    await tester.tap(find.text('удалить'));
    await tester.pumpAndSettle();

    expect(find.text('project'), findsNothing);
    expect(find.text('путь не выбран'), findsNothing);
  });
}