import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:py_tasks2/core/db/app_database.dart'
    show AppDatabase, SettingsCompanion;
import 'package:py_tasks2/core/media/media_video_start.dart'
    show MediaVideoStartMode;
import 'package:py_tasks2/state/app_state.dart' show appDatabaseProvider;
import 'package:py_tasks2/state/media_settings.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('build: дефолты без базы', () {
    final s = container.read(mediaSettingsProvider);
    // Колонок по умолчанию нет — без ограничения по количеству.
    expect(s.listPreviewCols, isNull);
    expect(s.listPreviewRows, 1);
    expect(s.listPreviewHeight, 60);
    expect(s.galleryCols, 3);
    expect(s.showInListDefault, true);
  });

  test('load: пустая база — дефолты', () async {
    await container.read(mediaSettingsProvider.notifier).load();
    expect(container.read(mediaSettingsProvider).listPreviewCols, isNull);
    expect(container.read(mediaSettingsProvider).listPreviewRows, 1);
  });

  test('set* → load: значения сохраняются и клампятся', () async {
    final n = container.read(mediaSettingsProvider.notifier);
    await n.setListPreviewCols(4);
    await n.setListPreviewRows(3);
    await n.setListPreviewHeight(120);
    await n.setGalleryCols(5);
    await n.setShowInListDefault(false);

    // сбросить state, перечитать из базы
    container.invalidate(mediaSettingsProvider);
    await container.read(mediaSettingsProvider.notifier).load();
    final s = container.read(mediaSettingsProvider);
    expect(s.listPreviewCols, 4);
    expect(s.listPreviewRows, 3);
    expect(s.listPreviewHeight, 120);
    expect(s.galleryCols, 5);
    expect(s.showInListDefault, false);
  });

  test('setListPreviewCols(null) — пусто, без ограничения; строка стёрта',
      () async {
    final n = container.read(mediaSettingsProvider.notifier);
    await n.setListPreviewCols(3);
    expect(container.read(mediaSettingsProvider).listPreviewCols, 3);

    await n.setListPreviewCols(null);
    expect(container.read(mediaSettingsProvider).listPreviewCols, isNull);

    // После перечитывания из базы — тоже null (строки настройки нет).
    container.invalidate(mediaSettingsProvider);
    await container.read(mediaSettingsProvider.notifier).load();
    expect(container.read(mediaSettingsProvider).listPreviewCols, isNull);
  });

  test('set*: кламп в границы', () async {
    final n = container.read(mediaSettingsProvider.notifier);
    await n.setListPreviewCols(100);
    expect(container.read(mediaSettingsProvider).listPreviewCols, 6);
    await n.setListPreviewHeight(5);
    expect(container.read(mediaSettingsProvider).listPreviewHeight, 30);
  });

  test('load: мусор в базе — дефолты (не падаем)', () async {
    final db2 = container.read(appDatabaseProvider);
    await db2.into(db2.settings).insertOnConflictUpdate(
      SettingsCompanion.insert(
        key: 'media.listPreviewCols',
        value: 'oops',
      ),
    );
    await container.read(mediaSettingsProvider.notifier).load();
    expect(container.read(mediaSettingsProvider).listPreviewCols, isNull);
  });

  test('asGlobalOverride: совпадает с полями', () {
    const s = MediaSettings(
      listPreviewCols: 3,
      listPreviewRows: 2,
      listPreviewHeight: 80,
      showInListDefault: false,
    );
    final o = s.asGlobalOverride();
    expect(o.cols, 3);
    expect(o.rows, 2);
    expect(o.height, 80);
    expect(o.showInList, false);
    // Без ограничения колонок override тоже пустой.
    expect(const MediaSettings().asGlobalOverride().cols, isNull);
  });

  // ── Лимит кэша тумбнейлов (фаза 2) ──────────────────────────────────
  test('cacheLimitMb: дефолт 1 ГБ', () {
    final s = container.read(mediaSettingsProvider);
    expect(s.cacheLimitMb, MediaSettings.defaultCacheLimitMb);
    expect(s.cacheLimitMb, 1024);
    expect(s.cacheLimitBytes, 1024 * 1024 * 1024);
  });

  test('cacheLimitMb: сеттер сохраняет и клампит', () async {
    final n = container.read(mediaSettingsProvider.notifier);
    await n.setCacheLimitMb(512);
    expect(container.read(mediaSettingsProvider).cacheLimitMb, 512);
    await n.setCacheLimitMb(1); // ниже минимума
    expect(container.read(mediaSettingsProvider).cacheLimitMb, 64);

    container.invalidate(mediaSettingsProvider);
    await container.read(mediaSettingsProvider.notifier).load();
    expect(container.read(mediaSettingsProvider).cacheLimitMb, 64);
  });

  // ── Режим запуска видео ──────────────────────────────────────────────
  test('videoStartMode: дефолт — «по умолчанию»', () {
    final s = container.read(mediaSettingsProvider);
    expect(s.videoStartMode, MediaVideoStartMode.byDefault);
    expect(
      s.videoStartMode,
      MediaSettings.defaultVideoStartMode,
    );
  });

  test('videoStartMode: сохраняется и читается из базы', () async {
    final n = container.read(mediaSettingsProvider.notifier);
    await n.setVideoStartMode(MediaVideoStartMode.fullscreen);

    container.invalidate(mediaSettingsProvider);
    await container.read(mediaSettingsProvider.notifier).load();
    expect(
      container.read(mediaSettingsProvider).videoStartMode,
      MediaVideoStartMode.fullscreen,
    );

    await container
        .read(mediaSettingsProvider.notifier)
        .setVideoStartMode(MediaVideoStartMode.byDefault);
    container.invalidate(mediaSettingsProvider);
    await container.read(mediaSettingsProvider.notifier).load();
    expect(
      container.read(mediaSettingsProvider).videoStartMode,
      MediaVideoStartMode.byDefault,
    );
  });

  test('videoStartMode: мусор в базе — «по умолчанию»', () async {
    final db2 = container.read(appDatabaseProvider);
    await db2.into(db2.settings).insertOnConflictUpdate(
      SettingsCompanion.insert(
        key: 'media.videoStartMode',
        value: 'oops',
      ),
    );
    await container.read(mediaSettingsProvider.notifier).load();
    expect(
      container.read(mediaSettingsProvider).videoStartMode,
      MediaVideoStartMode.byDefault,
    );
  });
}