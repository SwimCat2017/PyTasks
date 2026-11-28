// ─────────────────────────────────────────────────────────────────────────
// media_gallery.dart — хелперы-чтения кодов 23/24/25 из attrs задачи
//
// Никакой логики хранения: attrs — это Map<int, String>, который уже
// приходит в UiTask. Здесь только «прочитать по коду», «записать?»
// нет — запись через AppState, чтобы попасть в undo.run.
// ─────────────────────────────────────────────────────────────────────────

import '../db/app_database.dart' show FieldCodes;
import 'media_attachments.dart';
import 'media_preview.dart';
import 'media_types.dart' show MediaTypes;

/// Задача помечена как медиа-галерея? (код 23 = '1'). Папка галереи
/// берётся из кода 21 — отдельно.
bool isGalleryTask(Map<int, String> attrs) =>
    attrs[FieldCodes.mediaGallery] == '1';

/// Вложения обычной задачи (код 24). Пусто — вложений нет.
List<MediaAttachment> attachmentsOf(Map<int, String> attrs) =>
    parseAttachments(attrs[FieldCodes.mediaAttachments]);

/// Переопределения превью (код 25). Пусто — все поля наследуются.
MediaPreviewOverride previewOverrideOf(Map<int, String> attrs) =>
    parsePreviewOverride(attrs[FieldCodes.mediaPreview]);

/// У задачи есть ЛЮБОЕ медиа: либо она галерея, либо у неё есть
/// вложения. По этому признаку строка списка решает, показывать ли
/// превью вообще (до учёта showInList).
bool hasAnyMedia(Map<int, String> attrs) =>
    isGalleryTask(attrs) || attachmentsOf(attrs).isNotEmpty;

/// Что открывает кнопка быстрого действия «открыть первый закреплённый».
enum FirstPinnedOpen {
  /// Открывать нечего: файлов нет или тип не поддерживается.
  none,

  /// Читалка — закреплённый txt-файл (книга).
  reader,

  /// Полноэкранный просмотр: видео, аудио, картинка или PDF.
  media,
}

/// Первый файл общего списка «закреплено (24) + медиа галереи (23)» и его
/// просмотрщик. Закреплённые идут первыми (в порядке добавления) — тип
/// решает сам ПЕРВЫЙ файл; только если закреплённых нет, смотрим галерею
/// (её первый медиафайл). Не-медиа кроме txt не открываем: просмотрщика
/// для них нет.
FirstPinnedOpen firstPinnedOpenOf(Map<int, String> attrs) {
  final items = attachmentsOf(attrs);
  if (items.isNotEmpty) {
    final first = items.first;
    if (MediaTypes.kindOf(first.relPath) != null) {
      return FirstPinnedOpen.media;
    }
    return MediaTypes.extOf(first.relPath) == '.txt'
        ? FirstPinnedOpen.reader
        : FirstPinnedOpen.none;
  }
  return isGalleryTask(attrs) ? FirstPinnedOpen.media : FirstPinnedOpen.none;
}