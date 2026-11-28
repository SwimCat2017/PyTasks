// «Доступ ко всем файлам» (Android): строка-предупреждение на экране
// «Алиасы», разовый диалог при запуске, маркер «в этой версии
// спрашивали» и сброс закэшленных листингов после выдачи права.
// Платформенные вызовы (permission_handler / package_info_plus)
// перекрыты фейком; маркер и логика версии — настоящие, база в памяти.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/external/all_files_access.dart';
import 'package:py_tasks2/core/external/external_gateway.dart'
    show ExternalEntry, FakeFolderGateway;
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/ui/aliases_screen.dart';
import 'package:py_tasks2/ui/home_screen.dart';

/// Фейк доступа: платформенные вызовы перекрыты («пользователь
/// щёлкнул тумблер» — request сразу выдаёт право), маркер версии и
/// логика «спросили» — настоящие (пишутся в тестовую базу).
class _FakeAccess extends AllFilesAccess {
  _FakeAccess(super.db, {this.granted = false});

  bool granted;
  bool requested = false;
  String version = '1.0.0';

  @override
  Future<bool> checkGranted() async => granted;

  @override
  Future<bool> request() async {
    requested = true;
    granted = true; // «щёлкнул тумблер и вернулся»
    return granted;
  }

  @override
  Future<String> appVersion() async => version;
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
  });

  ProviderContainer containerOf(_FakeAccess fake) {
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        allFilesAccessProvider.overrideWithValue(fake),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<void> pumpAliases(WidgetTester tester, ProviderContainer c) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: const MaterialApp(home: AliasesScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpHome(WidgetTester tester, ProviderContainer c) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'алиасы: без права — строка-предупреждение, после выдачи исчезает',
    (tester) async {
      final fake = _FakeAccess(db, granted: false);
      final container = containerOf(fake);
      await pumpAliases(tester, container);

      expect(
        find.text('Нет доступа ко всем файлам: внешние папки будут '
            'показываться пустыми.'),
        findsOneWidget,
      );

      await tester.tap(find.text('выдать…'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Нет доступа ко всем файлам'),
        findsNothing,
      );
      expect(fake.requested, isTrue);
    },
  );

  testWidgets('алиасы: право есть — строки-предупреждения нет', (tester) async {
    final fake = _FakeAccess(db, granted: true);
    final container = containerOf(fake);
    await pumpAliases(tester, container);

    expect(find.textContaining('Нет доступа ко всем файлам'), findsNothing);
  });

  testWidgets('не-Android (хост): настоящая обёртка молчит', (tester) async {
    // Без подмены: checkGranted на не-Android всегда true — строки нет.
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await pumpAliases(tester, container);

    expect(find.textContaining('Нет доступа ко всем файлам'), findsNothing);
    expect(find.text('добавить алиас'), findsOneWidget);
  });

  testWidgets('запуск: без права — диалог, «выдать доступ» вызывает запрос',
      (tester) async {
    final fake = _FakeAccess(db, granted: false);
    final container = containerOf(fake);
    await pumpHome(tester, container);

    expect(find.text('Доступ к файлам'), findsOneWidget);

    await tester.tap(find.text('выдать доступ'));
    await tester.pumpAndSettle();

    expect(find.text('Доступ к файлам'), findsNothing);
    expect(fake.requested, isTrue);
  });

  testWidgets('запуск: «позже» — повторный запуск молчит', (tester) async {
    final fake = _FakeAccess(db, granted: false);
    final container = containerOf(fake);
    await pumpHome(tester, container);

    await tester.tap(find.text('позже'));
    await tester.pumpAndSettle();
    expect(fake.requested, isFalse);

    // «Перезапуск»: промежуточный кадр убивает состояние экрана.
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SizedBox.shrink()),
      ),
    );
    await pumpHome(tester, container);

    expect(find.text('Доступ к файлам'), findsNothing);
  });

  test('маркер версии: та же молчит, смена спрашивает, право главнее',
      () async {
    final fake = _FakeAccess(db, granted: false);

    expect(await fake.shouldAskOnStartup(), isTrue); // ещё не спрашивали

    await fake.markAsked();
    expect(await fake.shouldAskOnStartup(), isFalse); // та же версия

    fake.version = '2.0.0';
    expect(await fake.shouldAskOnStartup(), isTrue); // «обновились»

    fake.granted = true;
    expect(await fake.shouldAskOnStartup(), isFalse); // право есть
  });

  testWidgets('выдача права из «Алиасов» сбрасывает закэшленные листинги',
      (tester) async {
    final fake = _FakeAccess(db, granted: false);
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        allFilesAccessProvider.overrideWithValue(fake),
        externalGatewayProvider.overrideWithValue(
          FakeFolderGateway(folders: {'/books': const <ExternalEntry>[]}),
        ),
      ],
    );
    addTearDown(container.dispose);

    // Пустой листинг закэшлся (права не было).
    await container.read(externalTreeProvider.notifier).ensure('/books');
    expect(
      container.read(externalTreeProvider).listings.containsKey('/books'),
      isTrue,
    );

    await pumpAliases(tester, container);
    await tester.tap(find.text('выдать…'));
    await tester.pumpAndSettle();

    expect(fake.requested, isTrue);
    expect(container.read(externalTreeProvider).listings, isEmpty);
    expect(container.read(externalTreeProvider).expanded, isEmpty);
  });
}