// Провайдер настроек внешнего открытия: сырой текст сохраняется как есть
// (комментарии и переносы), расширения разбираются из текста, пустой
// текст стирает строку настройки.

import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:py_tasks2/core/db/app_database.dart'
    show AppDatabase, SettingsCompanion;
import 'package:py_tasks2/core/external/external_open_settings.dart'
    show externalOpenExtensionsKey;
import 'package:py_tasks2/state/app_state.dart' show appDatabaseProvider;
import 'package:py_tasks2/state/external_open_settings.dart';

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

  Future<String?> storedValue() async {
    final query = db.select(db.settings)
      ..where((s) => s.key.equals(externalOpenExtensionsKey));
    return (await query.getSingleOrNull())?.value;
  }

  test('build: по умолчанию текст пуст, расширений нет', () {
    final s = container.read(externalOpenSettingsProvider);
    expect(s.text, '');
    expect(s.extensions, isEmpty);
    expect(s.isExternal('book.txt'), isFalse);
  });

  test('load: пустая база — пустой текст', () async {
    await container.read(externalOpenSettingsProvider.notifier).load();
    final s = container.read(externalOpenSettingsProvider);
    expect(s.text, '');
    expect(s.extensions, isEmpty);
  });

  test('setText: текст с комментариями и переносами хранится как есть',
      () async {
    const text = '.docx; .pdf\n- .txt — не открывать\n.exe';
    await container.read(externalOpenSettingsProvider.notifier).setText(text);

    expect(container.read(externalOpenSettingsProvider).text, text);
    expect(
      container.read(externalOpenSettingsProvider).extensions,
      ['.docx', '.pdf', '.exe'],
    );
    expect(await storedValue(), text);

    // Перезапуск: текст и список восстанавливаются из базы.
    container.invalidate(externalOpenSettingsProvider);
    await container.read(externalOpenSettingsProvider.notifier).load();
    expect(container.read(externalOpenSettingsProvider).text, text);
    expect(
      container.read(externalOpenSettingsProvider).extensions,
      ['.docx', '.pdf', '.exe'],
    );
  });

  test('setText: только комментарии — текст сохраняется, расширений нет',
      () async {
    const text = '- .txt\n- .pdf';
    await container.read(externalOpenSettingsProvider.notifier).setText(text);

    expect(container.read(externalOpenSettingsProvider).extensions, isEmpty);
    expect(await storedValue(), text);
  });

  test('setText: пусто/пробелы стирают строку настройки', () async {
    final n = container.read(externalOpenSettingsProvider.notifier);
    await n.setText('.txt');
    expect(await storedValue(), '.txt');

    await n.setText('   ');
    expect(container.read(externalOpenSettingsProvider).text, '');
    expect(await storedValue(), isNull);
  });

  test('setText: тот же текст — без записи в базу', () async {
    final n = container.read(externalOpenSettingsProvider.notifier);
    await n.setText('.txt');
    await db.into(db.settings).insertOnConflictUpdate(
      SettingsCompanion.insert(
        key: externalOpenExtensionsKey,
        value: 'подмена',
      ),
    );
    await n.setText('.txt');
    // Значение в базе не перезаписано: состояние не менялось.
    expect(await storedValue(), 'подмена');
  });

  test('load: мусор в базе — текст есть, расширений нет', () async {
    await db.into(db.settings).insertOnConflictUpdate(
      SettingsCompanion.insert(
        key: externalOpenExtensionsKey,
        value: 'не расширение',
      ),
    );
    await container.read(externalOpenSettingsProvider.notifier).load();
    expect(container.read(externalOpenSettingsProvider).text, 'не расширение');
    expect(container.read(externalOpenSettingsProvider).extensions, isEmpty);
  });

  test('isExternal: по расширению, без учёта регистра', () async {
    await container
        .read(externalOpenSettingsProvider.notifier)
        .setText('.txt\n- .pdf');
    final s = container.read(externalOpenSettingsProvider);
    expect(s.isExternal('book.txt'), isTrue);
    expect(s.isExternal('BOOK.TXT'), isTrue);
    expect(s.isExternal('book.pdf'), isFalse); // закомментировано
    expect(s.isExternal('book'), isFalse);
    expect(s.isExternal('.gitignore'), isFalse);
  });
}
