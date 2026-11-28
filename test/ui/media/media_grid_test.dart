import 'dart:io' show Directory;
import 'dart:typed_data' show Uint8List;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/media/media_cache.dart';
import 'package:py_tasks2/core/media/media_thumb_source.dart';
import 'package:py_tasks2/core/media/media_types.dart';
import 'package:py_tasks2/ui/media/media_grid.dart';
import 'package:py_tasks2/ui/media/media_thumb.dart';

/// Кэш-заглушка (как в media_thumb_test): read → null, save → no-op.
/// Нужен, чтобы testWidgets не упирался в реальный I/O в FakeAsync.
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
  late MediaCache cache;

  setUp(() {
    cache = _NoopCache();
  });

  MediaThumbSpec _spec(String rel, {MediaKind kind = MediaKind.video}) =>
      MediaThumbSpec(
        alias: 'a',
        relPath: rel,
        kind: kind,
        name: rel,
        size: 0,
        mtimeMs: 0,
      );

  testWidgets('пустой список — пустой SizedBox', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: MediaGrid(
        specs: const [],
        cache: cache,
        cols: 2,
        rows: 1,
        height: 50,
        pathFor: (_) => '/nonexistent',
      ),
    ));
    expect(find.byType(MediaThumb), findsNothing);
  });

  testWidgets('cols=2, rows=1, 4 spec — рисует 2', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SizedBox(
        width: 200,
        child: MediaGrid(
          specs: [
            _spec('a.mp4'), _spec('b.mp4'),
            _spec('c.mp4'), _spec('d.mp4'),
          ],
          cache: cache,
          cols: 2,
          rows: 1,
          height: 50,
          pathFor: (_) => '/nonexistent',
        ),
      ),
    ));
    await tester.pump();
    expect(find.byType(MediaThumb), findsNWidgets(2));
  });

  testWidgets('cols=3, rows=2, 5 spec — рисует 5', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SizedBox(
        width: 300,
        child: MediaGrid(
          specs: [
            _spec('a.mp4'), _spec('b.mp4'), _spec('c.mp4'),
            _spec('d.mp4'), _spec('e.mp4'),
          ],
          cache: cache,
          cols: 3,
          rows: 2,
          height: 50,
          pathFor: (_) => '/nonexistent',
        ),
      ),
    ));
    await tester.pump();
    expect(find.byType(MediaThumb), findsNWidgets(5));
  });

  testWidgets('onTapAt получает правильный индекс', (tester) async {
    var tapped = -1;
    await tester.pumpWidget(MaterialApp(
      home: SizedBox(
        width: 300,
        child: MediaGrid(
          specs: [_spec('a.mp4'), _spec('b.mp4')],
          cache: cache,
          cols: 2,
          rows: 1,
          height: 50,
          pathFor: (_) => '/nonexistent',
          onTapAt: (i) => tapped = i,
        ),
      ),
    ));
    await tester.pump();
    await tester.tap(find.byType(MediaThumb).at(1));
    expect(tapped, 1);
  });
}