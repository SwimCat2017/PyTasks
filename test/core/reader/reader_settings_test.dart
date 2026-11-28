// ─────────────────────────────────────────────────────────────────────────
// reader_settings_test.dart — модель настроек читалки (чистые данные)
//
// Проверяем:
//   • дефолты соответствуют AppAppearance;
//   • parseHexOrNull: валидный/невалидный hex, с решёткой и без;
//   • canonicalHex: приведение к '#RRGGBB' (заглавные, с решёткой);
//   • dimOpacity: границы 0..0.475, монотонность;
//   • backgroundAsColor: невалидный hex в поле → дефолт, не падение;
//   • == и hashCode игнорируют регистр backgroundColor.
//
// Базы и провайдеров нет — это unit-тесты модели. Notifier тестируется
// отдельно в test/state/reader_settings_test.dart (нужна in-memory БД).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/reader/reader_settings.dart';
import 'package:py_tasks2/ui/appearance.dart' show AppAppearance;

void main() {
  group('ReaderSettings.defaults', () {
    test('фон — первый пресет, яркость — дефолт', () {
      expect(
        ReaderSettings.defaults.backgroundColor,
        AppAppearance.readerBackgroundDefault,
      );
      expect(
        ReaderSettings.defaults.brightness,
        AppAppearance.readerBrightnessDefault,
      );
    });

    test('бионика по умолчанию ВКЛЮЧЕНА, сила — 40', () {
      expect(ReaderSettings.defaults.bionicEnabled, isTrue);
      expect(
        ReaderSettings.defaults.bionicFactor,
        AppAppearance.readerBionicFactorDefault,
      );
    });

    test('размер шрифта — дефолт', () {
      expect(
        ReaderSettings.defaults.fontSize,
        AppAppearance.readerFontSizeDefault,
      );
    });

    test('ориентация — портрет, зазор абзацев — дефолт', () {
      expect(
        ReaderSettings.defaults.orientation,
        ReaderOrientation.portrait,
      );
      expect(
        ReaderSettings.defaults.paragraphSpacing,
        AppAppearance.readerParagraphSpacingDefault,
      );
    });
  });

  group('readerOrientationFromCode', () {
    test('известные коды', () {
      expect(
        readerOrientationFromCode('portrait'),
        ReaderOrientation.portrait,
      );
      expect(
        readerOrientationFromCode('landscape'),
        ReaderOrientation.landscape,
      );
    });

    test('пусто/мусор/неизвестный код — портрет', () {
      expect(readerOrientationFromCode(null), ReaderOrientation.portrait);
      expect(readerOrientationFromCode(''), ReaderOrientation.portrait);
      expect(readerOrientationFromCode('sideways'), ReaderOrientation.portrait);
    });

    test('подписи для настроек', () {
      expect(ReaderOrientation.portrait.label, 'Портрет');
      expect(ReaderOrientation.landscape.label, 'Ландшафт');
    });
  });

  group('parseHexOrNull', () {
    test('валидный с решёткой', () {
      expect(
        ReaderSettings.parseHexOrNull('#F0EFEA'),
        const Color(0xFFF0EFEA),
      );
    });

    test('валидный без решётки', () {
      expect(
        ReaderSettings.parseHexOrNull('ffffff'),
        const Color(0xFFFFFFFF),
      );
    });

    test('нижний регистр тоже валиден', () {
      expect(
        ReaderSettings.parseHexOrNull('#f4ecd8'),
        const Color(0xFFF4ECD8),
      );
    });

    test('невалидный — null', () {
      expect(ReaderSettings.parseHexOrNull(''), isNull);
      expect(ReaderSettings.parseHexOrNull('#12345'), isNull);
      expect(ReaderSettings.parseHexOrNull('#1234567'), isNull);
      expect(ReaderSettings.parseHexOrNull('#zzzzzz'), isNull);
    });
  });

  group('canonicalHex', () {
    test('приводит к #RRGGBB заглавными', () {
      expect(ReaderSettings.canonicalHex('#f0efea'), '#F0EFEA');
      expect(ReaderSettings.canonicalHex('f0efea'), '#F0EFEA');
      expect(ReaderSettings.canonicalHex('#FFFFFF'), '#FFFFFF');
    });

    test('невалидный — null', () {
      expect(ReaderSettings.canonicalHex(''), isNull);
      expect(ReaderSettings.canonicalHex('#zzz'), isNull);
    });
  });

  group('backgroundAsColor', () {
    test('валидный hex — Color с полной непрозрачностью', () {
      const s = ReaderSettings(
        backgroundColor: '#F4ECD8',
        brightness: 90,
      );
      expect(s.backgroundAsColor, const Color(0xFFF4ECD8));
    });

    test('битый hex в поле — дефолт, не падение', () {
      const s = ReaderSettings(backgroundColor: 'мусор', brightness: 90);
      expect(
        s.backgroundAsColor,
        ReaderSettings.parseHexOrNull(
          AppAppearance.readerBackgroundDefault,
        ),
      );
    });
  });

  group('dimOpacity', () {
    test('яркость 100 → 0 затемнения', () {
      const s = ReaderSettings(backgroundColor: '#FFFFFF', brightness: 100);
      expect(s.dimOpacity, 0.0);
    });

    test('яркость 5 → 0.475 (максимум)', () {
      const s = ReaderSettings(backgroundColor: '#FFFFFF', brightness: 5);
      // (100 - 5) / 100 * 0.5 = 0.475
      expect(s.dimOpacity, closeTo(0.475, 1e-9));
    });

    test('яркость 50 → 0.25 (середина)', () {
      const s = ReaderSettings(backgroundColor: '#FFFFFF', brightness: 50);
      expect(s.dimOpacity, closeTo(0.25, 1e-9));
    });

    test('яркость 90 (дефолт) → 0.05', () {
      const s = ReaderSettings(backgroundColor: '#FFFFFF', brightness: 90);
      expect(s.dimOpacity, closeTo(0.05, 1e-9));
    });
  });

  group('== и hashCode', () {
    test('одинаковые — равны', () {
      const a = ReaderSettings(backgroundColor: '#F0EFEA', brightness: 90);
      const b = ReaderSettings(backgroundColor: '#F0EFEA', brightness: 90);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('регистр hex не влияет', () {
      const a = ReaderSettings(backgroundColor: '#F0EFEA', brightness: 90);
      const b = ReaderSettings(backgroundColor: '#f0efea', brightness: 90);
      expect(a, b);
    });

    test('разная яркость — не равны', () {
      const a = ReaderSettings(backgroundColor: '#F0EFEA', brightness: 90);
      const b = ReaderSettings(backgroundColor: '#F0EFEA', brightness: 80);
      expect(a, isNot(b));
    });

    test('разный bionicEnabled — не равны', () {
      const a = ReaderSettings(
        backgroundColor: '#F0EFEA',
        brightness: 90,
        bionicEnabled: false,
      );
      const b = ReaderSettings(backgroundColor: '#F0EFEA', brightness: 90);
      expect(a, isNot(b));
    });

    test('разный fontSize — не равны', () {
      const a = ReaderSettings(
        backgroundColor: '#F0EFEA',
        brightness: 90,
        fontSize: 16,
      );
      const b = ReaderSettings(
        backgroundColor: '#F0EFEA',
        brightness: 90,
        fontSize: 20,
      );
      expect(a, isNot(b));
    });

    test('разный bionicFactor — не равны', () {
      const a = ReaderSettings(
        backgroundColor: '#F0EFEA',
        brightness: 90,
        bionicFactor: 40,
      );
      const b = ReaderSettings(
        backgroundColor: '#F0EFEA',
        brightness: 90,
        bionicFactor: 60,
      );
      expect(a, isNot(b));
    });

    test('разная ориентация — не равны', () {
      const a = ReaderSettings(
        backgroundColor: '#F0EFEA',
        brightness: 90,
        orientation: ReaderOrientation.landscape,
      );
      const b = ReaderSettings(backgroundColor: '#F0EFEA', brightness: 90);
      expect(a, isNot(b));
    });

    test('разный зазор абзацев — не равны', () {
      const a = ReaderSettings(
        backgroundColor: '#F0EFEA',
        brightness: 90,
        paragraphSpacing: 0,
      );
      const b = ReaderSettings(
        backgroundColor: '#F0EFEA',
        brightness: 90,
        paragraphSpacing: 20,
      );
      expect(a, isNot(b));
    });
  });

  group('copyWith', () {
    test('меняет только переданное', () {
      const s = ReaderSettings.defaults;
      final t = s.copyWith(bionicFactor: 55);
      expect(t.bionicFactor, 55);
      expect(t.backgroundColor, s.backgroundColor);
      expect(t.brightness, s.brightness);
      expect(t.bionicEnabled, s.bionicEnabled);
    });

    test('bionicEnabled меняется независимо', () {
      const s = ReaderSettings.defaults;
      final t = s.copyWith(bionicEnabled: false);
      expect(t.bionicEnabled, isFalse);
      expect(t.bionicFactor, s.bionicFactor);
    });

    test('fontSize меняется независимо', () {
      const s = ReaderSettings.defaults;
      final t = s.copyWith(fontSize: 22);
      expect(t.fontSize, 22);
      expect(t.bionicEnabled, s.bionicEnabled);
      expect(t.bionicFactor, s.bionicFactor);
      expect(t.backgroundColor, s.backgroundColor);
    });

    test('ориентация и зазор абзацев меняются независимо', () {
      const s = ReaderSettings.defaults;
      final t = s.copyWith(
        orientation: ReaderOrientation.landscape,
        paragraphSpacing: 16,
      );
      expect(t.orientation, ReaderOrientation.landscape);
      expect(t.paragraphSpacing, 16);
      expect(t.fontSize, s.fontSize);
      expect(t.bionicFactor, s.bionicFactor);
      expect(t.orientation, isNot(s.orientation));
    });
  });
}