// Виджет-тесты MediaSettingsSection.
//
// Проверяем:
//   • поля cols/rows/height/galleryCols отрисованы и показывают
//     текущие значения;
//   • ввод в поле cols → mediaSettingsProvider.listPreviewCols
//     меняется (и кламп в 6); пустое поле cols — «без ограничения»
//     (null), у остальных полей пустое значение настройку не затирает;
//   • переключение showInListDefault сохраняется;
//   • режим запуска видео: три чипа, тап сохраняет выбранный;
//   • «Очистить» открывает диалог; «Отмена» — кэш не стирается,
//     «Очистить» — стирается (totalSize=0).
//
// Никакого диска: mediaCacheProvider → _NoopCache с «фейковым»
// totalSize (переопределяем в наследнике).
// Провайдер настроек — реальный, поверх NativeDatabase.memory.

import 'dart:io' show Directory;
import 'dart:typed_data' show Uint8List;

import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart' show AppDatabase;
import 'package:py_tasks2/core/media/media_cache.dart';
import 'package:py_tasks2/core/media/media_types.dart' show MediaKind;
import 'package:py_tasks2/core/media/media_video_start.dart'
    show MediaVideoStartMode;
import 'package:py_tasks2/state/app_state.dart' show appDatabaseProvider;
import 'package:py_tasks2/state/media_providers.dart' show mediaCacheProvider;
import 'package:py_tasks2/state/media_settings.dart' show mediaSettingsProvider;
import 'package:py_tasks2/ui/media/media_settings_section.dart';

/// Кэш-заглушка с управляемым totalSize/clear.
class _FakeCache extends MediaCache {
  _FakeCache({this.size = 12345}) : super(root: Directory('.'));
  int size;
  int clearCalls = 0;

  @override
  Future<Uint8List?> read({
    required String alias,
    required String relPath,
    required int size,
    required int mtimeMs,
    required MediaKind kind,
    required int bucket,
  }) async => null;

  @override
  Future<void> save({
    required String alias,
    required String relPath,
    required int size,
    required int mtimeMs,
    required MediaKind kind,
    required int bucket,
    required Uint8List bytes,
  }) async {}

  @override
  Future<int> totalSize() async => size;

  @override
  Future<int> enforceLimit() async => 0;

  @override
  Future<void> clear() async {
    clearCalls++;
    size = 0;
  }
}

void main() {
  late AppDatabase db;
  late _FakeCache cache;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    cache = _FakeCache();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        mediaCacheProvider.overrideWith((ref) async => cache),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> pumpSection(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: MediaSettingsSection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('поля показывают текущие значения', (tester) async {
    await pumpSection(tester);
    // Дефолты: колонок — пусто (без ограничения), строк 1, высота 60,
    // галерея 3, лимит кэша 1024.
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(5));
    expect(
      tester.widget<TextField>(fields.at(0)).controller!.text,
      isEmpty,
    );
    expect(find.text('1'), findsOneWidget); // rows
    expect(find.text('60'), findsOneWidget); // height
    expect(find.text('3'), findsOneWidget); // galleryCols
    expect(find.text('1024'), findsOneWidget); // лимит кэша
  });

  testWidgets('смена cols сохраняется в provider', (tester) async {
    await pumpSection(tester);
    // Первое числовое поле — cols.
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '4');
    await tester.pumpAndSettle();
    expect(container.read(mediaSettingsProvider).listPreviewCols, 4);
  });

  testWidgets('кламп: 999 → 6 в провайдере', (tester) async {
    await pumpSection(tester);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '999');
    await tester.pumpAndSettle();
    expect(container.read(mediaSettingsProvider).listPreviewCols, 6);
  });

  testWidgets('пустое поле колонок — без ограничения (null)', (tester) async {
    await pumpSection(tester);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '3');
    await tester.pumpAndSettle();
    expect(container.read(mediaSettingsProvider).listPreviewCols, 3);

    await tester.enterText(fields.at(0), '');
    await tester.pumpAndSettle();
    expect(container.read(mediaSettingsProvider).listPreviewCols, isNull);
  });

  testWidgets('свитч showInListDefault переключается', (tester) async {
    await pumpSection(tester);
    expect(container.read(mediaSettingsProvider).showInListDefault, isTrue);
    // Тапаем по всей строке «Показывать превью...».
    await tester.tap(find.textContaining('Показывать превью'));
    await tester.pumpAndSettle();
    expect(container.read(mediaSettingsProvider).showInListDefault, isFalse);
  });

  testWidgets('«Очистить» → «Отмена» не стирает кэш', (tester) async {
    await pumpSection(tester);
    await tester.tap(find.text('Очистить'));
    await tester.pumpAndSettle();
    expect(find.text('Очистить кэш тумбнейлов?'), findsOneWidget);
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(cache.clearCalls, 0);
  });

  testWidgets('«Очистить» → «Очистить» стирает кэш', (tester) async {
    await pumpSection(tester);
    await tester.tap(find.text('Очистить'));
    await tester.pumpAndSettle();
    // Кнопка «Очистить» в диалоге — единственная, кроме той, что в
    // секции (по подписи совпадают). Ищем по иерархии: диалог — это
    // AlertDialog, кнопки там на одном уровне.
    final dialogClear = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Очистить'),
    );
    await tester.tap(dialogClear);
    await tester.pumpAndSettle();
    expect(cache.clearCalls, 1);
  });

  // ── Как запускать видео ─────────────────────────────────────────────
  testWidgets('режим запуска: три чипа, тап сохраняет выбор', (tester) async {
    await pumpSection(tester);
    expect(find.text('По умолчанию'), findsOneWidget);
    expect(find.text('В окне'), findsOneWidget);
    expect(find.text('На весь экран'), findsOneWidget);
    expect(
      container.read(mediaSettingsProvider).videoStartMode,
      MediaVideoStartMode.byDefault,
    );

    await tester.tap(find.text('На весь экран'));
    await tester.pumpAndSettle();
    expect(
      container.read(mediaSettingsProvider).videoStartMode,
      MediaVideoStartMode.fullscreen,
    );

    await tester.tap(find.text('В окне'));
    await tester.pumpAndSettle();
    expect(
      container.read(mediaSettingsProvider).videoStartMode,
      MediaVideoStartMode.windowed,
    );

    await tester.tap(find.text('По умолчанию'));
    await tester.pumpAndSettle();
    expect(
      container.read(mediaSettingsProvider).videoStartMode,
      MediaVideoStartMode.byDefault,
    );
  });

  // ── Лимит кэша (фаза 2) ─────────────────────────────────────────────
  testWidgets('поле лимита показывает дефолт 1024 МБ', (tester) async {
    await pumpSection(tester);
    expect(find.text('1024'), findsOneWidget);
  });

  testWidgets('ввод лимита: настройка и живой кэш обновляются',
      (tester) async {
    await pumpSection(tester);
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(5));
    await tester.enterText(fields.at(4), '256'); // последнее — лимит
    await tester.pumpAndSettle();
    expect(container.read(mediaSettingsProvider).cacheLimitMb, 256);
    expect(cache.maxBytes, 256 * 1024 * 1024);
  });

  testWidgets('лимит клампится в провайдере (1 → 64)', (tester) async {
    await pumpSection(tester);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(4), '1');
    await tester.pumpAndSettle();
    expect(container.read(mediaSettingsProvider).cacheLimitMb, 64);
  });
}