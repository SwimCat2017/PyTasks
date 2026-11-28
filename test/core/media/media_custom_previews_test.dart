// ─────────────────────────────────────────────────────────────────────────
// media_custom_previews_test.dart — обложки видео, выбранные человеком
//
// Покрываем:
//   • сохранение и чтение обложки по тому же пути;
//   • разные записи одного пути (регистр/разделители) — та же обложка;
//   • нет обложки/файла — null (тумбнейл останется автоматическим);
//   • пустые байты и пустой путь — не пишем;
//   • сохранение уведомляет подписчиков и помнит ключ последнего файла.
//
// Хранилище — на настоящем каталоге (Directory.systemTemp): логика у него
// дисковая, а БД и плагинов в ней нет.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:io' show Directory, Platform;
import 'dart:typed_data' show Uint8List;

import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/media/media_custom_previews.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('media_custom_previews_test_');
  });

  tearDown(() async {
    try {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    } catch (_) {}
  });

  Uint8List jpeg(int n) => Uint8List.fromList(List<int>.generate(n, (i) => i));

  test('save → read: тот же путь, те же байты', () async {
    final store = MediaCustomPreviews(root: tmp);
    const path = r'C:\media\film.mp4';
    expect(await store.saveFor(path, jpeg(6)), isTrue);
    expect(await store.readFor(path), jpeg(6));
  });

  test('нет обложки — null', () async {
    final store = MediaCustomPreviews(root: tmp);
    expect(await store.readFor(r'C:\media\none.mp4'), isNull);
  });

  test('папка не задана — обложек нет и ничего не пишется', () async {
    // Так хранилище ведёт себя до старта приложения (и в тестах виджетов):
    // ни платформенных вызовов, ни диска.
    final store = MediaCustomPreviews();
    var notified = 0;
    store.addListener(() => notified++);

    expect(await store.readFor(r'C:\media\film.mp4'), isNull);
    expect(await store.saveFor(r'C:\media\film.mp4', jpeg(3)), isFalse);
    expect(store.lastChangedKey, isNull);
    expect(notified, 0);
  });

  test('путь в другом регистре и с другими разделителями — та же обложка',
      () async {
    final store = MediaCustomPreviews(root: tmp);
    const saved = r'C:\Media\Film.mp4';
    await store.saveFor(saved, jpeg(3));

    // Один и тот же файл приходит из разных мест по-разному: на Windows
    // регистр пути не различается, разделители приводятся к одному виду.
    expect(await store.readFor('C:/Media/Film.mp4'), jpeg(3));
    expect(await store.readFor(r'c:\media\film.MP4'), jpeg(3));
  }, skip: !Platform.isWindows);

  test('пустой путь или пустые байты — не пишем', () async {
    final store = MediaCustomPreviews(root: tmp);
    expect(await store.saveFor('', jpeg(3)), isFalse);
    expect(await store.saveFor(r'C:\media\film.mp4', Uint8List(0)), isFalse);
    expect(await store.readFor(''), isNull);
  });

  test('сохранение уведомляет и помнит ключ последнего файла', () async {
    final store = MediaCustomPreviews(root: tmp);
    var notified = 0;
    store.addListener(() => notified++);
    expect(store.lastChangedKey, isNull);

    const path = r'C:\media\film.mp4';
    await store.saveFor(path, jpeg(3));

    expect(notified, 1);
    expect(store.lastChangedKey, MediaCustomPreviews.keyOf(path));
    // Чужой файл — свой ключ: ячейки превью обновятся только у него.
    const other = r'C:\media\other.mp4';
    await store.saveFor(other, jpeg(3));
    expect(store.lastChangedKey, MediaCustomPreviews.keyOf(other));
  });

  test('вторая обложка заменяет первую', () async {
    final store = MediaCustomPreviews(root: tmp);
    const path = r'C:\media\film.mp4';
    await store.saveFor(path, jpeg(4));
    await store.saveFor(path, jpeg(9));
    expect(await store.readFor(path), jpeg(9));
  });
}
