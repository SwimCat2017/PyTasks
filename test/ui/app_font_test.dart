// Проверки основного шрифта программы: три варианта (TikTok Sans по
// умолчанию, Literata и Golos Text) объявлены в pubspec, файлы лежат в
// assets, а явно заданные шрифты (табло, книга) остаются своими. Стили
// обзоров шрифт не задают — наследуют шрифт темы, чтобы смена основного
// шрифта действовала и на них.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/appearance/app_font.dart';
import 'package:py_tasks2/ui/appearance.dart';

void main() {
  test('шрифт программы по умолчанию — TikTok Sans', () {
    expect(AppAppearance.appFontFamily, 'TikTokSans');
    expect(AppAppearance.appFontFamily, AppAppearance.tiktokSansFontFamily);
    expect(AppFont.tiktokSans.family, AppAppearance.tiktokSansFontFamily);
    expect(AppFont.literata.family, AppAppearance.literataFontFamily);
    expect(AppFont.golosText.family, AppAppearance.golosTextFontFamily);
    expect(AppFont.tiktokSans.label, 'TikTok Sans');
    expect(AppFont.literata.label, 'Literata');
    expect(AppFont.golosText.label, 'Golos Text');
    // В списке настроек первым идёт шрифт по умолчанию.
    expect(AppFont.values.first, AppFont.tiktokSans);
  });

  test('разбор кода: известные коды, мусор — TikTok Sans', () {
    expect(appFontFromCode('tiktok'), AppFont.tiktokSans);
    expect(appFontFromCode('literata'), AppFont.literata);
    expect(appFontFromCode('golos'), AppFont.golosText);
    expect(appFontFromCode(null), AppFont.tiktokSans);
    expect(appFontFromCode(''), AppFont.tiktokSans);
    expect(appFontFromCode('Comic Sans'), AppFont.tiktokSans);
  });

  test('все шрифты объявлены в pubspec, файлы лежат в assets', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final font in AppFont.values) {
      expect(pubspec, contains('family: ${font.family}'));
    }
    expect(
      pubspec,
      contains(
        'asset: assets/fonts/TikTokSans-VariableFont_opsz,slnt,wdth,wght.ttf',
      ),
    );
    expect(
      pubspec,
      contains('asset: assets/fonts/Literata-VariableFont_opsz,wght.ttf'),
    );
    expect(
      pubspec,
      contains('asset: assets/fonts/GolosText-VariableFont_wght.ttf'),
    );
    expect(
      File(
        'assets/fonts/TikTokSans-VariableFont_opsz,slnt,wdth,wght.ttf',
      ).existsSync(),
      isTrue,
    );
    expect(
      File('assets/fonts/Literata-VariableFont_opsz,wght.ttf').existsSync(),
      isTrue,
    );
    expect(
      File('assets/fonts/GolosText-VariableFont_wght.ttf').existsSync(),
      isTrue,
    );
  });

  test('явно заданные шрифты остаются своими', () {
    expect(AppAppearance.timerFontFamily, 'RobotoMono');
    expect(AppAppearance.readerFontFamily, 'serif');
    expect(AppAppearance.appFontFamily, isNot(AppAppearance.timerFontFamily));
    expect(AppAppearance.appFontFamily, isNot(AppAppearance.readerFontFamily));
  });

  test('стили обзоров наследуют шрифт темы, а не задают чужой', () {
    expect(AppAppearance.reviewHeadingStyle().fontFamily, isNull);
    expect(AppAppearance.reviewBodyStyle().fontFamily, isNull);
    expect(AppAppearance.reviewCardTitleStyle().fontFamily, isNull);
    expect(AppAppearance.previewStyle.fontFamily, isNull);
  });
}
