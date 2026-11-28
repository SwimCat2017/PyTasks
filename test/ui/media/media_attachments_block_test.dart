// Виджет-тесты MediaAttachmentsBlock («Закреплено»). Никакого диска:
// кэш-заглушка, шлюз-фейк.
//
// Покрываем:
//   • пустой список — ни ячеек, ни кнопки «+» (её больше нет);
//   • initialItems непустой — ячейки MediaThumb есть;
//   • «×» на ячейке убирает её и шлёт onChanged с меньшим списком.

import 'dart:io' show Directory;
import 'dart:typed_data' show Uint8List;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart'
    show AppDatabase, FilesStatesCompanion;
import 'package:py_tasks2/core/external/external_gateway.dart'
    show FakeFolderGateway;
import 'package:py_tasks2/core/media/media_attachments.dart'
    show MediaAttachment;
import 'package:py_tasks2/core/media/media_cache.dart';
import 'package:py_tasks2/core/media/media_types.dart' show MediaKind;
import 'package:py_tasks2/state/app_state.dart'
    show appDatabaseProvider, externalGatewayProvider;
import 'package:py_tasks2/state/media_providers.dart'
    show aliasPathResolverProvider, mediaCacheProvider;
import 'package:py_tasks2/ui/appearance.dart' show AppAppearance;
import 'package:py_tasks2/ui/media/media_attachments_block.dart';
import 'package:py_tasks2/ui/media/media_thumb.dart';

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

void main() {
  late AppDatabase db;
  late FakeFolderGateway gateway;
  late MediaCache cache;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    gateway = FakeFolderGateway();
    cache = _NoopCache();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        mediaCacheProvider.overrideWith((ref) async => cache),
        externalGatewayProvider.overrideWithValue(gateway),
        aliasPathResolverProvider.overrideWithValue(
          (aliasOrRef) async => '/abs/$aliasOrRef',
        ),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> pumpBlock(
    WidgetTester tester, {
    required List<MediaAttachment> items,
    required ValueChanged<List<MediaAttachment>> onChanged,
  }) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: MediaAttachmentsBlock(
              initialItems: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('пусто — ни ячеек, ни кнопки «+»', (tester) async {
    await pumpBlock(tester, items: const [], onChanged: (_) {});
    // Ячеек нет.
    expect(find.byType(MediaThumb), findsNothing);
    // Кнопки добавления больше нет: закрепляют из менеджера/галереи.
    expect(find.byIcon(Icons.add), findsNothing);
    // Заголовок секции — «Закреплено».
    expect(find.text('Закреплено'), findsOneWidget);
  });

  testWidgets('с закреплёнными — ячейки есть', (tester) async {
    await pumpBlock(
      tester,
      items: const [
        MediaAttachment(alias: 'a', relPath: 'x.jpg'),
        MediaAttachment(alias: 'a', relPath: 'y.png'),
      ],
      onChanged: (_) {},
    );
    expect(find.byType(MediaThumb), findsNWidgets(2));
    // Крестик «Убрать» один на кнопку: тень — заблюренная копия того же
    // глифа внутри самого Icon (shadows), а не второй виджет и не плашка.
    final closes = tester.widgetList<Icon>(find.byIcon(Icons.close)).toList();
    expect(closes.length, 2);
    for (final close in closes) {
      expect(close.color, AppAppearance.mediaOverlayIcon);
      expect(close.shadows?.single.color, AppAppearance.mediaOverlayShadow);
      expect(
        close.shadows?.single.blurRadius,
        AppAppearance.mediaOverlayShadowBlur,
      );
    }
  });

  testWidgets('«×» убирает ячейку и шлёт onChanged', (tester) async {
    List<MediaAttachment>? last;
    await pumpBlock(
      tester,
      items: const [
        MediaAttachment(alias: 'a', relPath: 'x.jpg'),
        MediaAttachment(alias: 'a', relPath: 'y.png'),
      ],
      onChanged: (v) => last = v,
    );
    // Тапаем по первому «×».
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    expect(last, isNotNull);
    expect(last!.length, 1);
    expect(last!.first.relPath, 'y.png');
    // После setState ячеек одна.
    expect(find.byType(MediaThumb), findsOneWidget);
  });

  testWidgets('txt без превью — имя файла и иконка книги', (tester) async {
    await pumpBlock(
      tester,
      items: const [MediaAttachment(alias: 'a', relPath: 'readme.txt')],
      onChanged: (_) {},
    );
    expect(find.byType(MediaThumb), findsOneWidget);
    expect(find.text('readme.txt'), findsOneWidget);
    final iconFinder = find.byIcon(Icons.menu_book);
    expect(iconFinder, findsOneWidget);
    // Иконка чёрная и в левом верхнем углу ячейки, название — под ней.
    final cell = tester.getTopLeft(find.byType(MediaThumb));
    final icon = tester.widget<Icon>(iconFinder);
    expect(icon.color, AppAppearance.accent);
    expect(
      tester.getTopLeft(iconFinder).dx - cell.dx,
      moreOrLessEquals(
        AppAppearance.mediaThumbFallbackLabelInset,
        epsilon: 0.01,
      ),
    );
    expect(
      tester.getTopLeft(find.text('readme.txt')).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(iconFinder).dy),
    );
    // Ячейка блока 80×80 → кегль по формуле AppAppearance.
    final text = tester.widget<Text>(find.text('readme.txt'));
    expect(
      text.style?.fontSize,
      moreOrLessEquals(
        AppAppearance.mediaThumbFallbackLabelFontSizeFor(80),
        epsilon: 0.01,
      ),
    );
  });

  testWidgets('непустое название из свойств важнее имени файла',
      (tester) async {
    final now = DateTime.now();
    await db.into(db.filesStates).insert(
          FilesStatesCompanion.insert(
            fileKey: 'a/readme.txt',
            fileHash: '',
            title: const Value('Моя книга'),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await pumpBlock(
      tester,
      items: const [MediaAttachment(alias: 'a', relPath: 'readme.txt')],
      onChanged: (_) {},
    );
    // Название приезжает из базы отдельным шагом — даём кадр.
    await tester.pumpAndSettle();
    expect(find.text('Моя книга'), findsOneWidget);
    expect(find.text('readme.txt'), findsNothing);
  });
}