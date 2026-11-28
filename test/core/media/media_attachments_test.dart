import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/media/media_attachments.dart';

void main() {
  test('encode → parse: обратная совместимость', () {
    const items = [
      MediaAttachment(alias: 'photos', relPath: 'a/b.jpg'),
      MediaAttachment(alias: 'clips', relPath: 'x.mp4'),
    ];
    final json = encodeAttachments(items);
    expect(parseAttachments(json), items);
  });

  test('parse: null и пустая строка — пусто', () {
    expect(parseAttachments(null), isEmpty);
    expect(parseAttachments(''), isEmpty);
  });

  test('parse: битый JSON — пусто, не падаем', () {
    expect(parseAttachments('{not json'), isEmpty);
    expect(parseAttachments('42'), isEmpty);
    expect(parseAttachments('"str"'), isEmpty);
  });

  test('parse: не-объекты в массиве пропускаются', () {
    final r = parseAttachments('[null, 42, "s", {"alias":"a","relPath":"b"}]');
    expect(r, const [MediaAttachment(alias: 'a', relPath: 'b')]);
  });

  test('parse: без обязательных полей пропускается', () {
    expect(parseAttachments('[{"alias":""},{"relPath":"x"}]'), isEmpty);
    expect(parseAttachments('[{"alias":"a"},{"relPath":""}]'), isEmpty);
  });

  test('encode: пустой список — "[]"', () {
    expect(encodeAttachments(const []), '[]');
  });

  test('== и hashCode', () {
    const a = MediaAttachment(alias: 'p', relPath: 'x.jpg');
    const b = MediaAttachment(alias: 'p', relPath: 'x.jpg');
    const c = MediaAttachment(alias: 'p', relPath: 'y.jpg');
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(c));
  });
}