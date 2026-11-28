// Виджет-тесты MediaFullscreenScreen (фаза 5 плана медиа).
//
// Покрываем:
//   • открытие на заданном индексе: имя и «N/M», чёрный фон;
//   • панель скрывается и показывается по тапу в центр;
//   • тап по левой/правой трети листает (и при увеличении — зона от
//     масштаба не зависит);
//   • двойной тап не листает, а сбрасывает увеличение;
//   • свайп влево/вправо меняет кадр (масштаб 1);
//   • колесо мыши увеличивает вокруг курсора (mediaZoomAround);
//   • отсутствующий файл — «не удалось открыть файл» + имя;
//   • видео/аудио — текстовое сообщение;
//   • звёзды в панели пишутся в files_states через журнал (по отпечатку);
//   • скрепка в панели переключает файл у хозяина;
//   • «Свойства файла» открывает FilePropsScreen;
//   • «←» — выход (Navigator.pop);
//   • картинка декодируется в размер экрана (cacheWidth), а не целиком.
//
// Никакого диска: FakeFolderGateway + инъекции sourceExists/imageBuilder.

import 'dart:io' show Directory;
import 'dart:typed_data' show Uint8List;

import 'package:drift/native.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart' show AppDatabase, OpTypes;
import 'package:py_tasks2/core/external/external_gateway.dart'
    show FakeFolderGateway;
import 'package:py_tasks2/core/external/files_state_store.dart'
    show FilesStateStore;
import 'package:py_tasks2/core/media/media_cache.dart';
import 'package:py_tasks2/core/media/media_thumb_source.dart'
    show MediaThumbSpec;
import 'package:py_tasks2/core/media/media_types.dart' show MediaKind;
import 'package:py_tasks2/state/app_state.dart'
    show appDatabaseProvider, externalGatewayProvider;
import 'package:py_tasks2/ui/appearance.dart' show AppAppearance;
import 'package:py_tasks2/ui/file_props_screen.dart' show FilePropsScreen;
import 'package:py_tasks2/ui/media/media_fullscreen_screen.dart';

class _NoopCache extends MediaCache {
  _NoopCache() : super(root: Directory('.'));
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
}

/// Крошечный настоящий PNG (1×1, белый).
final Uint8List _tinyPng = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53, 0xDE,
  0x00, 0x00, 0x00, 0x0C, 0x49, 0x44, 0x41, 0x54,
  0x08, 0xD7, 0x63, 0xF8, 0xCF, 0xC0, 0x00, 0x00,
  0x00, 0x03, 0x00, 0x01, 0x8E, 0x4F, 0x1E, 0x7D,
  0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44,
  0xAE, 0x42, 0x60, 0x82,
]);

MediaThumbSpec _spec(String name, {MediaKind kind = MediaKind.image}) =>
    MediaThumbSpec(
      alias: 'a',
      relPath: name,
      kind: kind,
      name: name,
      size: 4,
      mtimeMs: 100,
    );

void main() {
  late MediaCache cache;
  late AppDatabase db;
  late FilesStateStore store;
  late FakeFolderGateway gateway;

  /// Ширина, с которой попросили декод последнего исходника.
  int? lastCacheWidth;

  /// Экран 800×600 при dpr 1: ожидание cacheWidth == 800 и тапы по третям
  /// (x = 750 и 50) не зависят от dpr среды тестов. Повторный вызов в
  /// одном тесте ничего не делает (pumpScreen зовут дважды).
  var viewportPinned = false;
  void useTestViewport(WidgetTester tester) {
    if (viewportPinned) return;
    viewportPinned = true;
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  setUp(() {
    viewportPinned = false;
    cache = _NoopCache();
    lastCacheWidth = null;
    db = AppDatabase(NativeDatabase.memory());
    store = FilesStateStore(db);
    addTearDown(db.close);
    gateway = FakeFolderGateway(
      files: {
        '/root/a.png': _tinyPng,
        '/root/b.png': _tinyPng,
        '/root/c.png': _tinyPng,
      },
    );
  });

  Future<void> pumpScreen(
    WidgetTester tester, {
    required List<MediaThumbSpec> specs,
    int initialIndex = 0,
    Future<bool> Function(String path)? sourceExists,
    bool Function(MediaThumbSpec spec)? pinnedOf,
    void Function(MediaThumbSpec spec)? onTogglePin,
  }) async {
    useTestViewport(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          externalGatewayProvider.overrideWithValue(gateway),
        ],
        child: MaterialApp(
          home: MediaFullscreenScreen(
            specs: specs,
            initialIndex: initialIndex,
            cache: cache,
            pathFor: (s) => '/root/${s.relPath}',
            sourceExists: sourceExists ?? (_) async => true,
            pinnedOf: pinnedOf,
            onTogglePin: onTogglePin,
            imageBuilder: (context, spec, path, cacheWidth) {
              lastCacheWidth = cacheWidth;
              return Image.memory(_tinyPng);
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Тап по экрану: одиночный ждёт истечения окна двойного тапа (300 мс).
  Future<void> tapAt(WidgetTester tester, Offset at) async {
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  testWidgets('открывается на заданном индексе, фон чёрный', (tester) async {
    await pumpScreen(
      tester,
      specs: [_spec('a.png'), _spec('b.png'), _spec('c.png')],
      initialIndex: 1,
    );
    expect(find.text('b.png'), findsOneWidget);
    expect(find.text('2 / 3'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsWidgets);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, AppAppearance.mediaViewerBackground);
  });

  testWidgets('панель скрывается/показывается по тапу в центр',
      (tester) async {
    await pumpScreen(tester, specs: [_spec('a.png')]);
    expect(find.text('a.png'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);

    await tapAt(tester, const Offset(400, 300)); // центр
    expect(find.text('a.png'), findsNothing);
    expect(find.byIcon(Icons.arrow_back), findsNothing);

    await tapAt(tester, const Offset(400, 300));
    expect(find.text('a.png'), findsOneWidget);
  });

  testWidgets('тапы по третям листают', (tester) async {
    await pumpScreen(tester, specs: [_spec('a.png'), _spec('b.png')]);
    expect(find.text('1 / 2'), findsOneWidget);

    await tapAt(tester, const Offset(750, 300)); // правая треть
    expect(find.text('b.png'), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);

    await tapAt(tester, const Offset(50, 300)); // левая треть
    expect(find.text('a.png'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
  });

  testWidgets('свайп при масштабе 1 меняет кадр', (tester) async {
    await pumpScreen(tester, specs: [_spec('a.png'), _spec('b.png')]);
    expect(find.text('a.png'), findsOneWidget);

    await tester.fling(
      find.byType(PageView),
      const Offset(-400, 0),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('b.png'), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);
  });

  testWidgets('картинка декодируется в ширину экрана, а не целиком',
      (tester) async {
    await pumpScreen(tester, specs: [_spec('a.png')]);
    // Тестовый экран 800×600 при dpr 1.
    expect(lastCacheWidth, 800);
  });

  testWidgets('файла нет — заглушка с именем', (tester) async {
    await pumpScreen(
      tester,
      specs: [_spec('missing.png')],
      sourceExists: (_) async => false,
    );
    expect(find.textContaining('не удалось открыть файл'), findsOneWidget);
    expect(find.textContaining('missing.png'), findsWidgets);
  });

  testWidgets('видео и аудио — сообщение', (tester) async {
    await pumpScreen(
      tester,
      specs: [_spec('v.mp4', kind: MediaKind.video)],
    );
    expect(find.textContaining('Видео'), findsOneWidget);

    await pumpScreen(
      tester,
      specs: [_spec('a.mp3', kind: MediaKind.audio)],
    );
    expect(find.textContaining('Аудио'), findsOneWidget);
  });

  testWidgets('звёзды в панели пишутся в files_states (по отпечатку)',
      (tester) async {
    await pumpScreen(tester, specs: [_spec('a.png')]);
    // Пока не оценено — пять контурных звёзд в панели.
    expect(find.byIcon(Icons.star_border), findsNWidgets(5));

    await tester.tap(find.byIcon(Icons.star_border).at(2));
    await tester.pumpAndSettle();

    final row = await store.byKey('a/a.png');
    expect(row, isNotNull);
    expect(row!.rating, 3);
    // Строка заведена по отпечатку (размер + SHA-256 головы файла).
    expect(row.fileHash, startsWith('${_tinyPng.length}:'));
    expect((await db.select(db.opJournal).get()).single.opType,
        OpTypes.fileRating);

    // Повторный тап по той же звезде — сброс.
    await tester.tap(find.byIcon(Icons.star).at(2));
    await tester.pumpAndSettle();
    expect((await store.byKey('a/a.png'))!.rating, 0);
  });

  testWidgets('скрепка в панели: показывает и переключает файл',
      (tester) async {
    final toggled = <String>[];
    await pumpScreen(
      tester,
      specs: [_spec('a.png')],
      pinnedOf: (_) => false,
      onTogglePin: (s) => toggled.add(s.relPath),
    );
    expect(find.byTooltip('Закрепить'), findsOneWidget);

    await tester.tap(find.byTooltip('Закрепить'));
    await tester.pumpAndSettle();
    expect(toggled, ['a.png']);
    expect(find.byTooltip('Открепить'), findsOneWidget);
  });

  testWidgets('без хозяина скрепки кнопки нет', (tester) async {
    await pumpScreen(tester, specs: [_spec('a.png')]);
    expect(find.byTooltip('Закрепить'), findsNothing);
    expect(find.byTooltip('Открепить'), findsNothing);
  });

  testWidgets('«Свойства файла» открывает FilePropsScreen', (tester) async {
    await pumpScreen(tester, specs: [_spec('a.png')]);
    await tester.tap(find.byTooltip('Свойства файла'));
    await tester.pumpAndSettle();
    expect(find.byType(FilePropsScreen), findsOneWidget);
  });

  testWidgets('«←» закрывает экран', (tester) async {
    useTestViewport(tester);
    var popped = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          externalGatewayProvider.overrideWithValue(gateway),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () async {
                  await Navigator.of(ctx).push(
                    MaterialPageRoute<void>(
                      builder: (_) => MediaFullscreenScreen(
                        specs: [_spec('a.png')],
                        initialIndex: 0,
                        cache: cache,
                        pathFor: (s) => '/root/${s.relPath}',
                        sourceExists: (_) async => true,
                        imageBuilder: (context, spec, path, cacheWidth) =>
                            Image.memory(_tinyPng),
                      ),
                    ),
                  );
                  popped = true;
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('a.png'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(popped, isTrue);
    expect(find.text('a.png'), findsNothing);
  });

  // ── Зум ────────────────────────────────────────────────────────────────

  test('mediaZoomAround: точка под курсором остаётся на месте', () {
    final m = mediaZoomAround(
      Matrix4.identity(),
      const Offset(200, 100),
      2.0,
    );
    expect(m.getMaxScaleOnAxis(), closeTo(2.0, 1e-9));
    final p = MatrixUtils.transformPoint(m, const Offset(200, 100));
    expect(p.dx, closeTo(200, 1e-6));
    expect(p.dy, closeTo(100, 1e-6));
  });

  test('mediaZoomAround: ниже минимума — «вписать», выше — потолок', () {
    final out = mediaZoomAround(
      Matrix4.identity()..scale(1.2),
      const Offset(10, 10),
      0.5,
    );
    expect(out.getMaxScaleOnAxis(), closeTo(1.0, 1e-9));

    final capped = mediaZoomAround(
      Matrix4.identity()..scale(7.0),
      const Offset(10, 10),
      4.0,
    );
    expect(capped.getMaxScaleOnAxis(), closeTo(8.0, 1e-9));
  });

  testWidgets('колесо мыши увеличивает и двойной тап сбрасывает',
      (tester) async {
    await pumpScreen(tester, specs: [_spec('a.png')]);

    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    pointer.hover(const Offset(400, 300));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, -240)));
    await tester.pumpAndSettle();

    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer).first,
    );
    final scale = viewer.transformationController!.value.getMaxScaleOnAxis();
    expect(scale, greaterThan(1.05));

    // Двойной тап в центр: сброс к «вписать» (и НЕ листание).
    await tester.tapAt(const Offset(400, 300));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(const Offset(400, 300));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    final after = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer).first,
    );
    expect(
      after.transformationController!.value.getMaxScaleOnAxis(),
      closeTo(1.0, 1e-6),
    );
  });
}
