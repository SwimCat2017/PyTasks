// Проверки модели «избранного» задачи: разбор, сериализация,
// добавление/удаление/переключение. UI не трогаем — только чистые
// функции, как в media_attachments_test.dart.

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/files/favorites.dart';
import 'package:py_tasks2/core/media/media_attachments.dart'
    show MediaAttachment;

void main() {
  group('parseFavorites / encodeFavorites', () {
    test('null и пустая строка — пусто', () {
      expect(parseFavorites(null), isEmpty);
      expect(parseFavorites(''), isEmpty);
    });

    test('encode → parse: обратная совместимость', () {
      final items = const [
        MediaAttachment(alias: 'books', relPath: 'a.txt'),
        MediaAttachment(alias: 'photos', relPath: '2026/01.jpg'),
      ];
      expect(parseFavorites(encodeFavorites(items)), items);
    });

    test('формат совпадает с media_attachments (миграция не нужна)', () {
      // Одна и та же строка читается и как «вложения», и как «избранное».
      const json = '[{"alias":"p","relPath":"x.jpg"}]';
      expect(parseFavorites(json), const [
        MediaAttachment(alias: 'p', relPath: 'x.jpg'),
      ]);
    });

    test('битый JSON — пусто, не падаем', () {
      expect(parseFavorites('{not json'), isEmpty);
      expect(parseFavorites('42'), isEmpty);
    });

    test('дубликаты схлопываются, порядок первого вхождения сохранён', () {
      const json = '[{"alias":"p","relPath":"a"},'
          '{"alias":"p","relPath":"b"},'
          '{"alias":"p","relPath":"a"}]';
      expect(parseFavorites(json), const [
        MediaAttachment(alias: 'p', relPath: 'a'),
        MediaAttachment(alias: 'p', relPath: 'b'),
      ]);
    });

    test('папка и файл не различаются на уровне модели', () {
      // relPath папки — такая же строка, как у файла: различит UI.
      const json = '[{"alias":"books","relPath":"shelf1"},'
          '{"alias":"books","relPath":"shelf1/a.txt"}]';
      final r = parseFavorites(json);
      expect(r.length, 2);
      expect(r[0].relPath, 'shelf1');
      expect(r[1].relPath, 'shelf1/a.txt');
    });
  });

  group('isFavorite / addFavorite / removeFavorite', () {
    const a = MediaAttachment(alias: 'p', relPath: 'a.txt');
    const b = MediaAttachment(alias: 'p', relPath: 'b.txt');
    const items = [a];

    test('isFavorite', () {
      expect(isFavorite(items, a), isTrue);
      expect(isFavorite(items, b), isFalse);
    });

    test('addFavorite: нет — добавит в конец', () {
      final r = addFavorite(items, b);
      expect(r, [a, b]);
    });

    test('addFavorite: уже есть — вернёт тот же список', () {
      final r = addFavorite(items, a);
      expect(identical(r, items), isTrue, reason: 'без лишнего копирования');
    });

    test('removeFavorite: есть — уберёт', () {
      final r = removeFavorite(items, a);
      expect(r, isEmpty);
    });

    test('removeFavorite: нет — вернёт тот же список', () {
      final r = removeFavorite(items, b);
      expect(identical(r, items), isTrue);
    });

    test('порядок добавления сохраняется', () {
      var list = const <MediaAttachment>[];
      list = addFavorite(list, b);
      list = addFavorite(list, a);
      expect(list, [b, a]);
    });
  });

  group('toggleFavorite', () {
    const a = MediaAttachment(alias: 'p', relPath: 'a.txt');
    test('нет — добавит; есть — уберёт', () {
      var list = const <MediaAttachment>[];
      list = toggleFavorite(list, a);
      expect(list, [a]);
      list = toggleFavorite(list, a);
      expect(list, isEmpty);
    });
  });

  group('favoriteFromKey', () {
    test('обычный случай', () {
      final f = favoriteFromKey('books', 'a.txt');
      expect(f, const MediaAttachment(alias: 'books', relPath: 'a.txt'));
    });

    test('слэши нормализуются, ведущий мусор убирается', () {
      final f = favoriteFromKey('books', '\\shelf\\a.txt');
      expect(f!.relPath, 'shelf/a.txt');
    });

    test('пустой алиас / пустой путь — null', () {
      expect(favoriteFromKey(null, 'a.txt'), isNull);
      expect(favoriteFromKey('', 'a.txt'), isNull);
      expect(favoriteFromKey('books', null), isNull);
      expect(favoriteFromKey('books', ''), isNull);
      expect(favoriteFromKey('books', '/'), isNull);
    });

    test('папка тоже допустима', () {
      final f = favoriteFromKey('books', 'shelf1');
      expect(f, const MediaAttachment(alias: 'books', relPath: 'shelf1'));
    });
  });
}