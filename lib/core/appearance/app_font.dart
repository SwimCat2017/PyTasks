// ─────────────────────────────────────────────────────────────────────────
// app_font.dart — выбор основного шрифта программы
//
// Три варианта: TikTok Sans (по умолчанию), Literata и Golos Text. Все
// подключены в pubspec семействами AppAppearance.*FontFamily. В базе
// хранится код (settings, ключ 'appearance.font'), поэтому разбор кода
// живёт здесь: поведение проверяется без UI и без Flutter-темы.
// ─────────────────────────────────────────────────────────────────────────

import '../../ui/appearance.dart' show AppAppearance;

/// Основной шрифт интерфейса (настройка «Шрифт программы»).
enum AppFont {
  /// TikTok Sans — шрифт программы по умолчанию.
  tiktokSans('tiktok', 'TikTok Sans', AppAppearance.tiktokSansFontFamily),

  /// Literata — прежний шрифт программы по умолчанию.
  literata('literata', 'Literata', AppAppearance.literataFontFamily),

  /// Golos Text — самый ранний шрифт программы.
  golosText('golos', 'Golos Text', AppAppearance.golosTextFontFamily);

  const AppFont(this.code, this.label, this.family);

  /// Код в settings (ключ 'appearance.font').
  final String code;

  /// Подпись в настройках.
  final String label;

  /// Имя семейства шрифта — как объявлено в pubspec.
  final String family;
}

/// Шрифт по сохранённому коду: нет строки, мусор или неизвестный код —
/// TikTok Sans (дефолт).
AppFont appFontFromCode(String? code) {
  for (final font in AppFont.values) {
    if (font.code == code) return font;
  }
  return AppFont.tiktokSans;
}
