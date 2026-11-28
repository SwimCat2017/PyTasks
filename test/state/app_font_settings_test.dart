// Проверки настройки «Шрифт программы»: дефолт TikTok Sans, сохранение
// выбора в settings, мусор в базе — дефолт (не падаем).

import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/appearance/app_font.dart';
import 'package:py_tasks2/core/db/app_database.dart'
    show AppDatabase, SettingsCompanion;
import 'package:py_tasks2/state/app_font_settings.dart';
import 'package:py_tasks2/state/app_state.dart' show appDatabaseProvider;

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

  test('build: без базы — TikTok Sans', () {
    expect(
      container.read(appFontSettingsProvider),
      AppFont.tiktokSans,
    );
  });

  test('load: пустая база — TikTok Sans', () async {
    await container.read(appFontSettingsProvider.notifier).load();
    expect(
      container.read(appFontSettingsProvider),
      AppFont.tiktokSans,
    );
  });

  test('setFont → load: выбор сохраняется и читается', () async {
    final n = container.read(appFontSettingsProvider.notifier);

    // Каждый вариант переживает перечитывание из базы.
    const fonts = [
      AppFont.golosText,
      AppFont.literata,
      AppFont.tiktokSans,
    ];
    for (final font in fonts) {
      await n.setFont(font);
      expect(container.read(appFontSettingsProvider), font);

      container.invalidate(appFontSettingsProvider);
      await container.read(appFontSettingsProvider.notifier).load();
      expect(
        container.read(appFontSettingsProvider),
        font,
        reason: 'шрифт ${font.code} должен читаться из settings',
      );
    }
  });

  test('load: мусор в базе — TikTok Sans', () async {
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: AppFontSettingsNotifier.fontKey,
            value: 'oops',
          ),
        );
    await container.read(appFontSettingsProvider.notifier).load();
    expect(
      container.read(appFontSettingsProvider),
      AppFont.tiktokSans,
    );
  });
}
