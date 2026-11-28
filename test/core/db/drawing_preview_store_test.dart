// Проверки хранилища превьюшек рисунков: чтение пустоты, запись,
// перезапись (ключ — uuid, конфликт = обновление), удаление и
// «фоновость»: записи не оставляют строк в дневнике (op_journal).

import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/db/drawing_preview_store.dart';

void main() {
  late AppDatabase db;
  late DrawingPreviewStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = DrawingPreviewStore(db);
  });

  tearDown(() async {
    await db.close();
  });

  final uuid = Uint8List.fromList(List.filled(16, 7));

  test('превьюшки нет — null', () async {
    expect(await store.previewOf(uuid), isNull);
  });

  test('запись и чтение', () async {
    await store.savePreview(uuid, Uint8List.fromList([1, 2, 3]));
    final png = await store.previewOf(uuid);
    expect(png!.toList(), [1, 2, 3]);
  });

  test('перезапись: одна строка с новым PNG', () async {
    await store.savePreview(uuid, Uint8List.fromList([1, 2, 3]));
    await store.savePreview(uuid, Uint8List.fromList([9]));
    final rows = await db.select(db.drawingPreviews).get();
    expect(rows.length, 1);
    expect((await store.previewOf(uuid))!.toList(), [9]);
  });

  test('удаление', () async {
    await store.savePreview(uuid, Uint8List.fromList([1]));
    await store.removePreview(uuid);
    expect(await store.previewOf(uuid), isNull);
  });

  test('фоновая запись: дневник не трогается', () async {
    await store.savePreview(uuid, Uint8List.fromList([1, 2, 3]));
    await store.removePreview(uuid);
    final ops = await db.select(db.opJournal).get();
    expect(ops, isEmpty);
  });
}