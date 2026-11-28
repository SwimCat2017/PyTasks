// ─────────────────────────────────────────────────────────────────────────
// media_settings.dart — глобальные настройки медиа
//
// Хранение — settings ключами 'media.<name>'. Нет строки — дефолт из
// кода (как у настроек вида и читалки). Провайдер — NotifierProvider:
// в этой версии Riverpod StateProvider в legacy-импорте, не тянем
// его ради одной настройки.
//
// Журнала отмены здесь нет: настройки вида — не действие пользователя
// над данными, а «как смотреть». Аналогично readerSettingsProvider.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart' show SettingsCompanion;
import '../core/media/media_preview.dart' show MediaPreviewOverride;
import '../core/media/media_video_start.dart'
    show MediaVideoStartMode, mediaVideoStartModeFromCode;
import 'app_state.dart' show appDatabaseProvider;

/// Immutable-снимок настроек. Все поля — числа/булевы/режимы; в базе
/// хранятся строками (settings.value text).
class MediaSettings {
  const MediaSettings({
    this.listPreviewCols,
    this.listPreviewRows = 1,
    this.listPreviewHeight = 60,
    this.galleryCols = 3,
    this.showInListDefault = true,
    this.cacheLimitMb = 1024,
    this.videoStartMode = defaultVideoStartMode,
  });

  /// Дефолты — константами класса: их читают и тесты, и код, и UI.
  /// Колонок по умолчанию нет (null) — в строке помещается столько
  /// картинок, сколько влезает по ширине.
  static const int? defaultListPreviewCols = null;
  static const int defaultListPreviewRows = 1;
  static const int defaultListPreviewHeight = 60;
  static const int defaultGalleryCols = 3;
  static const bool defaultShowInList = true;
  static const int defaultCacheLimitMb = 1024; // 1 ГБ
  // «По умолчанию»: Android — сразу полный экран, Windows — окно.
  static const MediaVideoStartMode defaultVideoStartMode =
      MediaVideoStartMode.byDefault;

  /// Максимум картинок в строке превью. null — без ограничения
  /// (по ширине помещается сколько поместится).
  final int? listPreviewCols; // 1..6 или null
  final int listPreviewRows; // 1..4
  final int listPreviewHeight; // 30..200
  final int galleryCols; // 2..8 — колонок в сетке галереи внутри задачи
  final bool showInListDefault; // показывать превью в списке по умолчанию

  /// Максимальный размер дискового кэша тумбнейлов, МБ (по умолчанию
  /// 1 ГБ). Больше — авто-LRU сносит самые давно читанные тумбнейлы.
  final int cacheLimitMb; // 64..102400

  /// Как запускать видео при открытии плеера (см. media_video_start.dart).
  final MediaVideoStartMode videoStartMode;

  /// Размер кэша в байтах — для MediaCache.maxBytes.
  int get cacheLimitBytes => cacheLimitMb * 1024 * 1024;

  /// Снимок как «глобальное переопределение» — чтобы merge работал
  /// одинаково и для настроек, и для per-task оверрайдов.
  MediaPreviewOverride asGlobalOverride() => MediaPreviewOverride(
    cols: listPreviewCols,
    rows: listPreviewRows,
    height: listPreviewHeight,
    showInList: showInListDefault,
  );

  /// Копия с заменой отдельных полей. null-поля не перекрываются:
  /// сбросить [listPreviewCols] в null («без ограничения») через copyWith
  /// нельзя — это делает setListPreviewCols(null).
  MediaSettings copyWith({
    int? listPreviewCols,
    int? listPreviewRows,
    int? listPreviewHeight,
    int? galleryCols,
    bool? showInListDefault,
    int? cacheLimitMb,
    MediaVideoStartMode? videoStartMode,
  }) {
    return MediaSettings(
      listPreviewCols: listPreviewCols ?? this.listPreviewCols,
      listPreviewRows: listPreviewRows ?? this.listPreviewRows,
      listPreviewHeight: listPreviewHeight ?? this.listPreviewHeight,
      galleryCols: galleryCols ?? this.galleryCols,
      showInListDefault: showInListDefault ?? this.showInListDefault,
      cacheLimitMb: cacheLimitMb ?? this.cacheLimitMb,
      videoStartMode: videoStartMode ?? this.videoStartMode,
    );
  }
}

/// Notifier глобальных настроек. load() — при старте (splash_gate.dart
/// после базы) и лениво из mediaCacheProvider. set* методы пишут в базу и
/// меняют state.
class MediaSettingsNotifier extends Notifier<MediaSettings> {
  static const String _keyCols = 'media.listPreviewCols';
  static const String _keyRows = 'media.listPreviewRows';
  static const String _keyHeight = 'media.listPreviewHeight';
  static const String _keyGalleryCols = 'media.galleryCols';
  static const String _keyShowInList = 'media.showInListDefault';
  static const String _keyCacheLimitMb = 'media.cacheLimitMb';
  static const String _keyVideoStartMode = 'media.videoStartMode';

  @override
  MediaSettings build() => const MediaSettings();

  /// Прочитать всё из базы (один проход). Отсутствующая строка —
  /// дефолт. Значения клампятся в диапазон, как в MediaPreviewOverride.
  Future<void> load() async {
    final db = ref.read(appDatabaseProvider);
    final rows = await db.select(db.settings).get();
    final map = <String, String>{for (final r in rows) r.key: r.value};

    final s = MediaSettings(
      // Колонок может не быть (null = без ограничения): строка в базе
      // либо отсутствует, либо хранит число.
      listPreviewCols: _clampNullable(_asInt(map[_keyCols]), 1, 6),
      listPreviewRows: _clampInt(
        _asInt(map[_keyRows]) ?? MediaSettings.defaultListPreviewRows,
        1, 4,
      ),
      listPreviewHeight: _clampInt(
        _asInt(map[_keyHeight]) ?? MediaSettings.defaultListPreviewHeight,
        30, 200,
      ),
      galleryCols: _clampInt(
        _asInt(map[_keyGalleryCols]) ?? MediaSettings.defaultGalleryCols,
        2, 8,
      ),
      showInListDefault: _asBool(map[_keyShowInList]) ??
          MediaSettings.defaultShowInList,
      cacheLimitMb: _clampInt(
        _asInt(map[_keyCacheLimitMb]) ?? MediaSettings.defaultCacheLimitMb,
        64, 102400,
      ),
      videoStartMode: mediaVideoStartModeFromCode(map[_keyVideoStartMode]),
    );
    if (state != s) state = s;
  }

  /// Максимум картинок в строке превью. null — без ограничения
  /// (пустое поле в настройках): строка заполняется по ширине.
  Future<void> setListPreviewCols(int? v) async {
    final c = v == null ? null : _clampInt(v, 1, 6);
    if (state.listPreviewCols == c) return;
    if (c == null) {
      await _delete(_keyCols);
    } else {
      await _write(_keyCols, c.toString());
    }
    // copyWith здесь не годится: null для него — «не менять».
    state = MediaSettings(
      listPreviewCols: c,
      listPreviewRows: state.listPreviewRows,
      listPreviewHeight: state.listPreviewHeight,
      galleryCols: state.galleryCols,
      showInListDefault: state.showInListDefault,
      cacheLimitMb: state.cacheLimitMb,
      videoStartMode: state.videoStartMode,
    );
  }

  Future<void> setListPreviewRows(int v) async {
    final c = _clampInt(v, 1, 4);
    if (state.listPreviewRows == c) return;
    await _write(_keyRows, c.toString());
    state = state.copyWith(listPreviewRows: c);
  }

  Future<void> setListPreviewHeight(int v) async {
    final c = _clampInt(v, 30, 200);
    if (state.listPreviewHeight == c) return;
    await _write(_keyHeight, c.toString());
    state = state.copyWith(listPreviewHeight: c);
  }

  Future<void> setGalleryCols(int v) async {
    final c = _clampInt(v, 2, 8);
    if (state.galleryCols == c) return;
    await _write(_keyGalleryCols, c.toString());
    state = state.copyWith(galleryCols: c);
  }

  Future<void> setShowInListDefault(bool v) async {
    if (state.showInListDefault == v) return;
    await _write(_keyShowInList, v ? '1' : '0');
    state = state.copyWith(showInListDefault: v);
  }

  /// Лимит дискового кэша тумбнейлов, МБ. Кламп: 64 МБ … 100 ГБ.
  Future<void> setCacheLimitMb(int v) async {
    final c = _clampInt(v, 64, 102400);
    if (state.cacheLimitMb == c) return;
    await _write(_keyCacheLimitMb, c.toString());
    state = state.copyWith(cacheLimitMb: c);
  }

  /// Как запускать видео при открытии плеера.
  Future<void> setVideoStartMode(MediaVideoStartMode v) async {
    if (state.videoStartMode == v) return;
    await _write(_keyVideoStartMode, v.code);
    state = state.copyWith(videoStartMode: v);
  }

  // ── Внутреннее ─────────────────────────────────────────────────────────

  Future<void> _write(String key, String value) async {
    final db = ref.read(appDatabaseProvider);
    await db.into(db.settings).insertOnConflictUpdate(
      SettingsCompanion.insert(key: key, value: value),
    );
  }

  /// Стереть строку настройки: «значение не задано» (для колонок —
  /// без ограничения).
  Future<void> _delete(String key) async {
    final db = ref.read(appDatabaseProvider);
    await (db.delete(db.settings)..where((t) => t.key.equals(key))).go();
  }

  static int? _asInt(String? s) => s == null ? null : int.tryParse(s);
  static bool? _asBool(String? s) {
    if (s == null) return null;
    if (s == '1') return true;
    if (s == '0') return false;
    return null;
  }

  static int _clampInt(int v, int lo, int hi) {
    if (v < lo) return lo;
    if (v > hi) return hi;
    return v;
  }

  /// Кламп только для заданного значения: null остаётся null.
  static int? _clampNullable(int? v, int lo, int hi) =>
      v == null ? null : _clampInt(v, lo, hi);
}

final mediaSettingsProvider =
    NotifierProvider<MediaSettingsNotifier, MediaSettings>(
      MediaSettingsNotifier.new,
    );