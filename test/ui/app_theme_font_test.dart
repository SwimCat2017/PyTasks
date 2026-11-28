// Проверки: шрифт темы приложения берётся из настройки «Шрифт программы»
// и меняется без перезапуска. Проверяем сам MaterialApp (тема — его
// свойство), а не отдельный виджет.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/appearance/app_font.dart';
import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/main.dart';
import 'package:py_tasks2/state/app_font_settings.dart';
import 'package:py_tasks2/state/app_state.dart';

void main() {
  testWidgets('тема берёт шрифт из настройки и меняется без перезапуска',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: PyTasksApp(navigatorKey: GlobalKey<NavigatorState>()),
      ),
    );
    // Даём базе инициализироваться и пройти минимуму сплэша (600 мс):
    // после этого SplashGate грузит настройку шрифта (пустая база —
    // дефолт TikTok Sans).
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    String? themeFont() =>
        tester.widget<MaterialApp>(find.byType(MaterialApp))
            .theme
            ?.textTheme
            .bodyMedium
            ?.fontFamily;

    // Дефолт — TikTok Sans.
    expect(themeFont(), AppFont.tiktokSans.family);

    // Смена настройки перестраивает тему: перезапуск не нужен.
    await container
        .read(appFontSettingsProvider.notifier)
        .setFont(AppFont.golosText);
    await tester.pumpAndSettle();
    expect(themeFont(), AppFont.golosText.family);

    // И обратно на шрифт по умолчанию.
    await container
        .read(appFontSettingsProvider.notifier)
        .setFont(AppFont.tiktokSans);
    await tester.pumpAndSettle();
    expect(themeFont(), AppFont.tiktokSans.family);
  });

  testWidgets('сохранённый шрифт читается при старте', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: AppFontSettingsNotifier.fontKey,
            value: AppFont.golosText.code,
          ),
        );
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: PyTasksApp(navigatorKey: GlobalKey<NavigatorState>()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    // SplashGate прочитал настройку — тема сразу на Golos Text.
    expect(container.read(appFontSettingsProvider), AppFont.golosText);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp))
          .theme
          ?.textTheme
          .bodyMedium
          ?.fontFamily,
      AppFont.golosText.family,
    );
  });
}
