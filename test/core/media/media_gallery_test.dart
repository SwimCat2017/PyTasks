import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/db/app_database.dart' show FieldCodes;
import 'package:py_tasks2/core/media/media_attachments.dart';
import 'package:py_tasks2/core/media/media_gallery.dart';

void main() {
  test('isGalleryTask: только "1" — true', () {
    expect(isGalleryTask({}), isFalse);
    expect(isGalleryTask({FieldCodes.mediaGallery: '0'}), isFalse);
    expect(isGalleryTask({FieldCodes.mediaGallery: '1'}), isTrue);
    expect(isGalleryTask({FieldCodes.mediaGallery: 'x'}), isFalse);
  });

  test('attachmentsOf: пусто/мусор — пусто, валидный JSON — список', () {
    expect(attachmentsOf({}), isEmpty);
    expect(attachmentsOf({FieldCodes.mediaAttachments: 'x'}), isEmpty);
    final r = attachmentsOf({
      FieldCodes.mediaAttachments:
          '[{"alias":"a","relPath":"b.jpg"}]',
    });
    expect(r, const [MediaAttachment(alias: 'a', relPath: 'b.jpg')]);
  });

  test('previewOverrideOf: пусто/мусор — пусто', () {
    expect(previewOverrideOf({}).isEmpty, isTrue);
    expect(previewOverrideOf({FieldCodes.mediaPreview: '{bad'}).isEmpty, isTrue);
  });

  test('hasAnyMedia', () {
    expect(hasAnyMedia({}), isFalse);
    expect(hasAnyMedia({FieldCodes.mediaGallery: '1'}), isTrue);
    expect(
      hasAnyMedia({
        FieldCodes.mediaAttachments: '[{"alias":"a","relPath":"b"}]',
      }),
      isTrue,
    );
    // атрибут есть, но список пустой — медиа нет
    expect(
      hasAnyMedia({FieldCodes.mediaAttachments: '[]'}),
      isFalse,
    );
  });

  group('Первый закреплённый: чем открывать', () {
    Map<int, String> pinned(String relPath) => {
      FieldCodes.mediaAttachments: '[{"alias":"a","relPath":"$relPath"}]',
    };

    test('нет закреплённых и нет галереи — нечего открывать', () {
      expect(firstPinnedOpenOf({}), FirstPinnedOpen.none);
      expect(
        firstPinnedOpenOf({FieldCodes.mediaGallery: '0'}),
        FirstPinnedOpen.none,
      );
      expect(
        firstPinnedOpenOf({FieldCodes.mediaAttachments: '[]'}),
        FirstPinnedOpen.none,
      );
    });

    test('медиа первым — полноэкранный просмотр', () {
      for (final name in ['a.jpg', 'b.mp4', 'c.mp3', 'd.pdf']) {
        expect(
          firstPinnedOpenOf(pinned(name)),
          FirstPinnedOpen.media,
          reason: name,
        );
      }
    });

    test('txt — читалка (расширение без учёта регистра)', () {
      expect(firstPinnedOpenOf(pinned('book.txt')), FirstPinnedOpen.reader);
      expect(firstPinnedOpenOf(pinned('книга.TXT')), FirstPinnedOpen.reader);
      expect(
        firstPinnedOpenOf(pinned('books/война и мир.txt')),
        FirstPinnedOpen.reader,
      );
    });

    test('прочий не-медиа — не открываем', () {
      expect(firstPinnedOpenOf(pinned('doc.docx')), FirstPinnedOpen.none);
      expect(firstPinnedOpenOf(pinned('archive.zip')), FirstPinnedOpen.none);
    });

    test('тип решает ПЕРВЫЙ закреплённый, а не первый подходящий', () {
      expect(
        firstPinnedOpenOf({
          FieldCodes.mediaAttachments:
              '[{"alias":"a","relPath":"doc.docx"},'
              '{"alias":"a","relPath":"pic.jpg"}]',
        }),
        FirstPinnedOpen.none,
      );
    });

    test('закреплённых нет — открываем медиа галереи', () {
      expect(
        firstPinnedOpenOf({FieldCodes.mediaGallery: '1'}),
        FirstPinnedOpen.media,
      );
    });
  });
}