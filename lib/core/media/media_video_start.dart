// ─────────────────────────────────────────────────────────────────────────
// media_video_start.dart — режим запуска видео (настройка media.videoStartMode)
//
// Три варианта:
//   • «По умолчанию» — правило платформы: Android открывает видео сразу на
//     весь экран, остальные (Windows) — в окне;
//   • «В окне» — всегда без полного экрана;
//   • «На весь экран» — всегда полный экран.
//
// В базе режим лежит строкой (settings.value text), поэтому код и разбор
// живут здесь же. Функции чистые: поведение проверяется без платформы и
// без плеера — сам экран подставляет Platform.isAndroid.
// ─────────────────────────────────────────────────────────────────────────

/// Как запускать видео при открытии плеера.
enum MediaVideoStartMode {
  /// Правило платформы: Android — полный экран, остальные — окно.
  byDefault('default', 'По умолчанию'),

  /// Всегда в окне (на Android — свободная ориентация без immersive).
  windowed('windowed', 'В окне'),

  /// Всегда на весь экран.
  fullscreen('fullscreen', 'На весь экран');

  const MediaVideoStartMode(this.code, this.label);

  /// Код в settings (media.videoStartMode).
  final String code;

  /// Подпись для настроек и переключателя.
  final String label;
}

/// Режим по сохранённому коду: пустая строка, мусор, неизвестный код —
/// «по умолчанию» (как у остальных настроек медиа).
MediaVideoStartMode mediaVideoStartModeFromCode(String? code) {
  for (final mode in MediaVideoStartMode.values) {
    if (mode.code == code) return mode;
  }
  return MediaVideoStartMode.byDefault;
}

/// Открывать ли видео сразу на весь экран.
///
/// [android] — платформа: у «по умолчанию» дефолт разный (Android — полный
/// экран, Windows — окно).
bool mediaVideoStartsFullscreen(
  MediaVideoStartMode mode, {
  required bool android,
}) {
  switch (mode) {
    case MediaVideoStartMode.byDefault:
      return android;
    case MediaVideoStartMode.windowed:
      return false;
    case MediaVideoStartMode.fullscreen:
      return true;
  }
}
