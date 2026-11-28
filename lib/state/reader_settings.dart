// ─────────────────────────────────────────────────────────────────────────
// reader_settings.dart — Notifier и провайдер настроек читалки
//
// Провайдер appDatabaseProvider объявлен в этом же слое (state/), поэтому
// Notifier живёт здесь, а не в core/reader/ — иначе получился бы импорт
// core → state (некрасиво и запрещено структурой). Чистые данные и
// парсинг — в core/reader/reader_settings.dart (тестируются отдельно).
//
// Хранение — таблица settings (как visibility.*, batchCreate.location,
// hotkey.batchCreate). В журнал отмены (op_journal) НЕ пишем и
// _undo.run НЕ зовём: это настройка вида, а не действие с данными
// (как позиция чтения книги — см. CHAT_CONTEXT.md).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart' show SettingsCompanion;
import '../core/reader/reader_settings.dart'
    show ReaderOrientation, ReaderSettings, readerOrientationFromCode;
import '../ui/appearance.dart' show AppAppearance;
import 'app_state.dart' show appDatabaseProvider;

/// Провайдер настроек читалки. Один на приложение — как
/// batchCreateHotkeyProvider. Читалка подписывается через ref.watch,
/// меняет через ref.read(...notifier).setXxx.
final readerSettingsProvider =
    NotifierProvider<ReaderSettingsNotifier, ReaderSettings>(
  ReaderSettingsNotifier.new,
);

/// Хранение и применение настроек читалки. Пишет в settings одну
/// строку на поле. Запись в БД — ДО смены state: экран уже видит
/// сохранённое (порядок как в BatchCreateHotkey.set).
///
/// Невалидные значения в setXxx — ArgumentError на пороге (защита от
/// программных ошибок). Битый hex в load — тихо дефолт (защита от
/// порчи базы).
class ReaderSettingsNotifier extends Notifier<ReaderSettings> {
  static const String bgKey = 'reader.backgroundColor';
  static const String brightnessKey = 'reader.brightness';
  static const String bionicEnabledKey = 'reader.bionicEnabled';
  static const String bionicFactorKey = 'reader.bionicFactor';
  static const String fontSizeKey = 'reader.fontSize';
  static const String orientationKey = 'reader.orientation';
  static const String paragraphSpacingKey = 'reader.paragraphSpacing';

  @override
  ReaderSettings build() => ReaderSettings.defaults;

  /// Прочитать настройки из базы (старт читалки — ReaderScreen._load).
  /// Отсутствие строки/мусор — дефолт (как в AppState._loadVisibilitySettings).
  /// Состояние меняется только при отличии — лишних уведомлений нет.
  Future<void> load() async {
    final rawBg = await _readSetting(bgKey);
    final rawB = await _readSetting(brightnessKey);
    final rawBionic = await _readSetting(bionicEnabledKey);
    final rawFactor = await _readSetting(bionicFactorKey);
    final rawFont = await _readSetting(fontSizeKey);
    final rawOrientation = await _readSetting(orientationKey);
    final rawSpacing = await _readSetting(paragraphSpacingKey);
    final next = ReaderSettings(
      backgroundColor: _normalizeBg(rawBg),
      brightness: _normalizeBrightness(rawB),
      bionicEnabled: _normalizeBionicEnabled(rawBionic),
      bionicFactor: _normalizeBionicFactor(rawFactor),
      fontSize: _normalizeFontSize(rawFont),
      orientation: readerOrientationFromCode(rawOrientation),
      paragraphSpacing: _normalizeParagraphSpacing(rawSpacing),
    );
    if (state != next) state = next;
  }

  /// Установить цвет фона. Принимаем любой валидный hex (не только
  /// пресеты) — UI сейчас даёт только пресеты, но хранилище не
  /// ограничиваем (как canvasBackgroundColor в markdraw). Мусор —
  /// ArgumentError: это программная ошибка, пусть падает громко.
  Future<void> setBackgroundColor(String hex) async {
    final canonical = ReaderSettings.canonicalHex(hex);
    if (canonical == null) {
      throw ArgumentError('Невалидный hex цвета фона: "$hex"');
    }
    if (state.backgroundColor == canonical) return;
    await _writeSetting(bgKey, canonical);
    state = state.copyWith(backgroundColor: canonical);
  }

  /// Установить яркость. Вне 5..100 — ArgumentError (защита от
  /// опечаток при вызове из кода; UI уже ограничен min/max слайдера).
  Future<void> setBrightness(int value) async {
    if (value < AppAppearance.readerBrightnessMin ||
        value > AppAppearance.readerBrightnessMax) {
      throw ArgumentError(
        'Яркость вне диапазона [${AppAppearance.readerBrightnessMin}..'
        '${AppAppearance.readerBrightnessMax}]: $value',
      );
    }
    if (state.brightness == value) return;
    await _writeSetting(brightnessKey, value.toString());
    state = state.copyWith(brightness: value);
  }

  /// Размер шрифта книги, 8..48. Вне диапазона — ArgumentError.
  Future<void> setFontSize(double value) async {
    if (value < AppAppearance.readerFontSizeMin ||
        value > AppAppearance.readerFontSizeMax) {
      throw ArgumentError(
        'Размер шрифта вне диапазона [${AppAppearance.readerFontSizeMin}..'
        '${AppAppearance.readerFontSizeMax}]: $value',
      );
    }
    if (state.fontSize == value) return;
    await _writeSetting(fontSizeKey, value.toString());
    state = state.copyWith(fontSize: value);
  }

  /// Ориентация экрана при чтении. Фиксируется в читалке (Android),
  /// вне её на ориентацию не влияет — см. ReaderScreen._applyOrientation.
  Future<void> setOrientation(ReaderOrientation value) async {
    if (state.orientation == value) return;
    await _writeSetting(orientationKey, value.code);
    state = state.copyWith(orientation: value);
  }

  /// Расстояние между абзацами, 0..32 px, шаг 1. Вне диапазона/не
  /// кратно шагу — ArgumentError (UI ограничен слайдером).
  Future<void> setParagraphSpacing(double value) async {
    if (value < AppAppearance.readerParagraphSpacingMin ||
        value > AppAppearance.readerParagraphSpacingMax) {
      throw ArgumentError(
        'Расстояние между абзацами вне диапазона '
        '[${AppAppearance.readerParagraphSpacingMin}..'
        '${AppAppearance.readerParagraphSpacingMax}]: $value',
      );
    }
    final offset =
        (value - AppAppearance.readerParagraphSpacingMin) %
            AppAppearance.readerParagraphSpacingStep;
    if (offset.abs() > 1e-9) {
      throw ArgumentError(
        'Расстояние между абзацами должно быть кратно '
        '${AppAppearance.readerParagraphSpacingStep}: $value',
      );
    }
    if (state.paragraphSpacing == value) return;
    await _writeSetting(paragraphSpacingKey, value.toString());
    state = state.copyWith(paragraphSpacing: value);
  }

  /// Главный рубильник бионики. false — жирных префиксов нет, сила
  /// сохраняется (вернул true — сила снова применится).
  Future<void> setBionicEnabled(bool value) async {
    if (state.bionicEnabled == value) return;
    await _writeSetting(bionicEnabledKey, value ? '1' : '0');
    state = state.copyWith(bionicEnabled: value);
  }

  /// Сила бионики 0..90, кратна 5. Вне диапазона/не кратна шагу —
  /// ArgumentError (защита от программных ошибок; UI ограничен
  /// слайдером). 0 — первый символ всё равно жирным (согласовано
  /// 2026-11-18: ползунок не отключает бионику, это делает галочка).
  Future<void> setBionicFactor(int value) async {
    if (value < AppAppearance.readerBionicFactorMin ||
        value > AppAppearance.readerBionicFactorMax) {
      throw ArgumentError(
        'Сила бионики вне диапазона [${AppAppearance.readerBionicFactorMin}..'
        '${AppAppearance.readerBionicFactorMax}]: $value',
      );
    }
    if (value % AppAppearance.readerBionicFactorStep != 0) {
      throw ArgumentError(
        'Сила бионики должна быть кратна '
        '${AppAppearance.readerBionicFactorStep}: $value',
      );
    }
    if (state.bionicFactor == value) return;
    await _writeSetting(bionicFactorKey, value.toString());
    state = state.copyWith(bionicFactor: value);
  }

  /// (Удалён hasBionicEnabledSetting: миграция из старого prefs.bionic
  /// не нужна — согласовано 2026-11-18. Ключи reader.bionic/reader.font
  /// из старой версии больше не читаем.)

  // ── Приватные хелперы ─────────────────────────────────────────────────
  String _normalizeBg(String? raw) {
    if (raw == null || raw.isEmpty) {
      return AppAppearance.readerBackgroundDefault;
    }
    return ReaderSettings.canonicalHex(raw) ??
        AppAppearance.readerBackgroundDefault;
  }

  int _normalizeBrightness(String? raw) {
    if (raw == null) return AppAppearance.readerBrightnessDefault;
    final v = int.tryParse(raw);
    if (v == null) return AppAppearance.readerBrightnessDefault;
    if (v < AppAppearance.readerBrightnessMin ||
        v > AppAppearance.readerBrightnessMax) {
      return AppAppearance.readerBrightnessDefault;
    }
    return v;
  }

  /// Нет строки/мусор — дефолт (false). Явное '0' — выключено.
  bool _normalizeBionicEnabled(String? raw) {
    if (raw == null) return ReaderSettings.defaults.bionicEnabled;
    return raw == '1';
  }

  /// Нет строки/мусор/вне диапазона/не кратна шагу — дефолт.
  int _normalizeBionicFactor(String? raw) {
    if (raw == null) return AppAppearance.readerBionicFactorDefault;
    final v = int.tryParse(raw);
    if (v == null) return AppAppearance.readerBionicFactorDefault;
    if (v < AppAppearance.readerBionicFactorMin ||
        v > AppAppearance.readerBionicFactorMax) {
      return AppAppearance.readerBionicFactorDefault;
    }
    if (v % AppAppearance.readerBionicFactorStep != 0) {
      return AppAppearance.readerBionicFactorDefault;
    }
    return v;
  }

  /// Нет строки/мусор/вне диапазона — дефолт.
  double _normalizeFontSize(String? raw) {
    if (raw == null) return AppAppearance.readerFontSizeDefault;
    final v = double.tryParse(raw);
    if (v == null) return AppAppearance.readerFontSizeDefault;
    if (v < AppAppearance.readerFontSizeMin ||
        v > AppAppearance.readerFontSizeMax) {
      return AppAppearance.readerFontSizeDefault;
    }
    return v;
  }

  /// Нет строки/мусор/вне диапазона/не кратно шагу — дефолт.
  /// (Ориентация нормализуется readerOrientationFromCode в core:
  /// неизвестный код — портрет.)
  double _normalizeParagraphSpacing(String? raw) {
    if (raw == null) {
      return AppAppearance.readerParagraphSpacingDefault;
    }
    final v = double.tryParse(raw);
    if (v == null) return AppAppearance.readerParagraphSpacingDefault;
    if (v < AppAppearance.readerParagraphSpacingMin ||
        v > AppAppearance.readerParagraphSpacingMax) {
      return AppAppearance.readerParagraphSpacingDefault;
    }
    final offset =
        (v - AppAppearance.readerParagraphSpacingMin) %
            AppAppearance.readerParagraphSpacingStep;
    if (offset.abs() > 1e-9) {
      return AppAppearance.readerParagraphSpacingDefault;
    }
    return v;
  }

  // SQL настройки — свой: прецеденты (ViewStore, FilesStateStore,
  // BatchCreateHotkey) держат свой доступ к settings.

  Future<String?> _readSetting(String key) async {
    final db = ref.read(appDatabaseProvider);
    final q = db.select(db.settings)..where((s) => s.key.equals(key));
    return (await q.getSingleOrNull())?.value;
  }

  Future<void> _writeSetting(String key, String value) async {
    final db = ref.read(appDatabaseProvider);
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(key: key, value: value),
        );
  }
}