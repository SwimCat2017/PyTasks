// ─────────────────────────────────────────────────────────────────────────
// reader_settings_test.dart — Notifier настроек читалки (с базой)
//
// Проверяем:
//   • build() — дефолты (без обращения к базе);
//   • load() — пустая база → дефолты; валидные значения → берутся;
//     мусор в базе → дефолт (не падение);
//   • setBackgroundColor: сохранение + каноникализация + идемпотентность
//     + ArgumentError на мусор;
//   • setBrightness: сохранение + идемпотентность + ArgumentError
//     на выход за диапазон;
//   • ориентация чтения и расстояние между абзацами: сохранение,
//     загрузка, идемпотентность, ArgumentError на мусор/диапазон;
//   • запись в журнал (op_journal) НЕ идёт — это настройка вида
//     (проверяем через opJournal пустой).
//
// База — NativeDatabase.memory(); контейнер — ProviderContainer с
// override appDatabaseProvider.
// ─────────────────────────────────────────────────────────────────────────

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/reader/reader_settings.dart';
import 'package:py_tasks2/state/app_state.dart' show appDatabaseProvider;
import 'package:py_tasks2/state/reader_settings.dart';
import 'package:py_tasks2/ui/appearance.dart' show AppAppearance;

Future<(ProviderContainer, AppDatabase)> _make() async {
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  final c = ProviderContainer(
    overrides: [appDatabaseProvider.overrideWithValue(db)],
  );
  addTearDown(c.dispose);
  return (c, db);
}

void main() {
  test('build() — дефолты без обращения к базе', () async {
    final (c, _) = await _make();
    final s = c.read(readerSettingsProvider);
    expect(s.backgroundColor, AppAppearance.readerBackgroundDefault);
    expect(s.brightness, AppAppearance.readerBrightnessDefault);
    expect(s.bionicEnabled, isTrue); // дефолт ВКЛЮЧЁН (согласовано)
    expect(s.bionicFactor, AppAppearance.readerBionicFactorDefault);
    expect(s.fontSize, AppAppearance.readerFontSizeDefault);
    expect(s.orientation, ReaderOrientation.portrait);
    expect(
      s.paragraphSpacing,
      AppAppearance.readerParagraphSpacingDefault,
    );
  });

  test('load() на пустой базе — дефолты', () async {
    final (c, _) = await _make();
    await c.read(readerSettingsProvider.notifier).load();
    final s = c.read(readerSettingsProvider);
    expect(s.backgroundColor, AppAppearance.readerBackgroundDefault);
    expect(s.brightness, AppAppearance.readerBrightnessDefault);
    expect(s.bionicEnabled, isTrue);
    expect(s.bionicFactor, AppAppearance.readerBionicFactorDefault);
    expect(s.fontSize, AppAppearance.readerFontSizeDefault);
    expect(s.orientation, ReaderOrientation.portrait);
    expect(
      s.paragraphSpacing,
      AppAppearance.readerParagraphSpacingDefault,
    );
  });

  test('setBackgroundColor сохраняет и каноникализирует', () async {
    final (c, db) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    await n.setBackgroundColor('#f4ecd8');
    expect(c.read(readerSettingsProvider).backgroundColor, '#F4ECD8');
    // Строка в базе есть и в каноническом виде.
    final row = await (db.select(db.settings)
          ..where((s) => s.key.equals(ReaderSettingsNotifier.bgKey)))
        .getSingle();
    expect(row.value, '#F4ECD8');
  });

  test('setBackgroundColor идемпотентен', () async {
    final (c, _) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    await n.setBackgroundColor('#FFFFFF');
    final before = c.read(readerSettingsProvider);
    await n.setBackgroundColor('#FFFFFF');
    final after = c.read(readerSettingsProvider);
    // Тот же объект — без лишнего уведомления (Riverpod сравнивает ==,
    // а мы возвращаемся до присваивания — state тот же).
    expect(identical(before, after), isTrue);
  });

  test('setBackgroundColor с мусором — ArgumentError', () async {
    final (c, _) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    expect(
      () => n.setBackgroundColor('не hex'),
      throwsArgumentError,
    );
  });

  test('setBrightness сохраняет', () async {
    final (c, db) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    await n.setBrightness(50);
    expect(c.read(readerSettingsProvider).brightness, 50);
    final row = await (db.select(db.settings)
          ..where(
              (s) => s.key.equals(ReaderSettingsNotifier.brightnessKey)))
        .getSingle();
    expect(row.value, '50');
  });

  test('setBrightness за диапазоном — ArgumentError', () async {
    final (c, _) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    expect(() => n.setBrightness(0), throwsArgumentError);
    expect(() => n.setBrightness(4), throwsArgumentError);
    expect(() => n.setBrightness(101), throwsArgumentError);
  });

  test('load() с мусором в базе — дефолты', () async {
    final (c, db) = await _make();
    // Кладём битые строки напрямую.
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: ReaderSettingsNotifier.bgKey,
            value: 'совсем не hex',
          ),
        );
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: ReaderSettingsNotifier.brightnessKey,
            value: 'не число',
          ),
        );
    await c.read(readerSettingsProvider.notifier).load();
    final s = c.read(readerSettingsProvider);
    expect(s.backgroundColor, AppAppearance.readerBackgroundDefault);
    expect(s.brightness, AppAppearance.readerBrightnessDefault);
  });

  test('load() берёт валидные значения из базы', () async {
    final (c, db) = await _make();
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: ReaderSettingsNotifier.bgKey,
            value: '#F4ECD8',
          ),
        );
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: ReaderSettingsNotifier.brightnessKey,
            value: '42',
          ),
        );
    await c.read(readerSettingsProvider.notifier).load();
    final s = c.read(readerSettingsProvider);
    expect(s.backgroundColor, '#F4ECD8');
    expect(s.brightness, 42);
  });

  test('настройки читалки НЕ попадают в op_journal', () async {
    final (c, db) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    await n.setBackgroundColor('#E6E6E6');
    await n.setBrightness(30);
    await n.setOrientation(ReaderOrientation.landscape);
    await n.setParagraphSpacing(4);
    final journalCount = await db.select(db.opJournal).get();
    expect(journalCount, isEmpty);
  });

  // ── Бионика ─────────────────────────────────────────────────────────

  test('setBionicEnabled сохраняет (дефолт — true, ставим false)', () async {
    final (c, db) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    // Дефолт true (согласовано 2026-11-18): set(true) — не действие,
    // поэтому проверяем выключение.
    expect(c.read(readerSettingsProvider).bionicEnabled, isTrue);
    await n.setBionicEnabled(false);
    expect(c.read(readerSettingsProvider).bionicEnabled, isFalse);
    final row = await (db.select(db.settings)
          ..where((s) => s.key.equals(ReaderSettingsNotifier.bionicEnabledKey)))
        .getSingle();
    expect(row.value, '0');
  });

  test('setBionicEnabled идемпотентен', () async {
    final (c, _) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    await n.setBionicEnabled(false);
    final before = c.read(readerSettingsProvider);
    await n.setBionicEnabled(false);
    final after = c.read(readerSettingsProvider);
    expect(identical(before, after), isTrue);
  });

  test('setBionicFactor сохраняет', () async {
    final (c, db) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    await n.setBionicFactor(55);
    expect(c.read(readerSettingsProvider).bionicFactor, 55);
    final row = await (db.select(db.settings)
          ..where((s) => s.key.equals(ReaderSettingsNotifier.bionicFactorKey)))
        .getSingle();
    expect(row.value, '55');
  });

  test('setBionicFactor за диапазоном — ArgumentError', () async {
    final (c, _) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    expect(() => n.setBionicFactor(-5), throwsArgumentError);
    expect(() => n.setBionicFactor(95), throwsArgumentError);
  });

  test('setBionicFactor не кратен шагу — ArgumentError', () async {
    final (c, _) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    expect(() => n.setBionicFactor(43), throwsArgumentError);
  });

  test('setBionicFactor 0 валиден', () async {
    final (c, _) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    await n.setBionicFactor(0);
    expect(c.read(readerSettingsProvider).bionicFactor, 0);
  });

  test('load() с битым bionicFactor — дефолт', () async {
    final (c, db) = await _make();
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: ReaderSettingsNotifier.bionicFactorKey,
            value: '43', // не кратно 5
          ),
        );
    await c.read(readerSettingsProvider.notifier).load();
    expect(
      c.read(readerSettingsProvider).bionicFactor,
      AppAppearance.readerBionicFactorDefault,
    );
  });

  // ── Размер шрифта ───────────────────────────────────────────────────

  test('setFontSize сохраняет', () async {
    final (c, db) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    await n.setFontSize(20);
    expect(c.read(readerSettingsProvider).fontSize, 20);
    final row = await (db.select(db.settings)
          ..where((s) => s.key.equals(ReaderSettingsNotifier.fontSizeKey)))
        .getSingle();
    expect(row.value, '20.0');
  });

  test('setFontSize за диапазоном — ArgumentError', () async {
    final (c, _) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    expect(() => n.setFontSize(4), throwsArgumentError);
    expect(() => n.setFontSize(50), throwsArgumentError);
  });

  test('setFontSize идемпотентен', () async {
    final (c, _) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    await n.setFontSize(16);
    final before = c.read(readerSettingsProvider);
    await n.setFontSize(16);
    final after = c.read(readerSettingsProvider);
    expect(identical(before, after), isTrue);
  });

  test('load() с битым fontSize — дефолт', () async {
    final (c, db) = await _make();
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: ReaderSettingsNotifier.fontSizeKey,
            value: '99',
          ),
        );
    await c.read(readerSettingsProvider.notifier).load();
    expect(
      c.read(readerSettingsProvider).fontSize,
      AppAppearance.readerFontSizeDefault,
    );
  });

  // ── Ориентация ──────────────────────────────────────────────────────

  test('setOrientation сохраняет код в базе', () async {
    final (c, db) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    await n.setOrientation(ReaderOrientation.landscape);
    expect(c.read(readerSettingsProvider).orientation,
        ReaderOrientation.landscape);
    final row = await (db.select(db.settings)
          ..where((s) => s.key.equals(ReaderSettingsNotifier.orientationKey)))
        .getSingle();
    expect(row.value, 'landscape');
  });

  test('setOrientation идемпотентен', () async {
    final (c, _) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    await n.setOrientation(ReaderOrientation.portrait);
    final before = c.read(readerSettingsProvider);
    await n.setOrientation(ReaderOrientation.portrait);
    final after = c.read(readerSettingsProvider);
    expect(identical(before, after), isTrue);
  });

  test('load() берёт ориентацию из базы', () async {
    final (c, db) = await _make();
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: ReaderSettingsNotifier.orientationKey,
            value: 'landscape',
          ),
        );
    await c.read(readerSettingsProvider.notifier).load();
    expect(c.read(readerSettingsProvider).orientation,
        ReaderOrientation.landscape);
  });

  test('load() с мусором в ориентации — портрет', () async {
    final (c, db) = await _make();
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: ReaderSettingsNotifier.orientationKey,
            value: 'по часовой',
          ),
        );
    await c.read(readerSettingsProvider.notifier).load();
    expect(c.read(readerSettingsProvider).orientation,
        ReaderOrientation.portrait);
  });

  // ── Расстояние между абзацами ───────────────────────────────────────

  test('setParagraphSpacing сохраняет', () async {
    final (c, db) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    await n.setParagraphSpacing(14);
    expect(c.read(readerSettingsProvider).paragraphSpacing, 14);
    final row = await (db.select(db.settings)
          ..where(
              (s) => s.key.equals(ReaderSettingsNotifier.paragraphSpacingKey)))
        .getSingle();
    expect(row.value, '14.0');
  });

  test('setParagraphSpacing 0 валиден (абзацы вплотную)', () async {
    final (c, _) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    await n.setParagraphSpacing(0);
    expect(c.read(readerSettingsProvider).paragraphSpacing, 0);
  });

  test('setParagraphSpacing за диапазоном — ArgumentError', () async {
    final (c, _) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    expect(() => n.setParagraphSpacing(-1), throwsArgumentError);
    expect(
      () => n.setParagraphSpacing(
        AppAppearance.readerParagraphSpacingMax + 1,
      ),
      throwsArgumentError,
    );
  });

  test('setParagraphSpacing не кратен шагу — ArgumentError', () async {
    final (c, _) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    expect(() => n.setParagraphSpacing(7.5), throwsArgumentError);
  });

  test('setParagraphSpacing идемпотентен', () async {
    final (c, _) = await _make();
    final n = c.read(readerSettingsProvider.notifier);
    await n.setParagraphSpacing(8);
    final before = c.read(readerSettingsProvider);
    await n.setParagraphSpacing(8);
    final after = c.read(readerSettingsProvider);
    expect(identical(before, after), isTrue);
  });

  test('load() с битым paragraphSpacing — дефолт', () async {
    final (c, db) = await _make();
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: ReaderSettingsNotifier.paragraphSpacingKey,
            value: '99',
          ),
        );
    await c.read(readerSettingsProvider.notifier).load();
    expect(
      c.read(readerSettingsProvider).paragraphSpacing,
      AppAppearance.readerParagraphSpacingDefault,
    );
  });

}