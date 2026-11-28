// Проверки базы данных: что таблицы создаются, справочник заполнен,
// номер устройства стабилен, заметки и дневник принимают записи.

import 'package:drift/drift.dart';
import 'package:drift/native.dart'; // NativeDatabase — база в памяти
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/id/id_codec.dart';
import 'package:py_tasks2/core/view/view_elements.dart' show ViewFieldCodes;

void main() {
  late AppDatabase db; // late = «заполнится в setUp, до проверок»

  setUp(() {
    db = AppDatabase(NativeDatabase.memory()); // свежая база в памяти
  });

  tearDown(() async {
    await db.close(); // освобождаем базу после каждой проверки
  });

  group('Первичная настройка базы', () {
    test('справочник кодов полей заполнен', () async {
      final rows = await db.select(db.fieldDictionary).get();
      expect(rows.length, greaterThanOrEqualTo(3)); // цвет, иконка, срок, прочие

      // Находим по коду и проверяем имя.
      final color = await (db.select(
        db.fieldDictionary,
      )..where((t) => t.code.equals(FieldCodes.color))).getSingle();
      expect(color.name, 'Цвет');

      // Код скрепки рисунка засевается и в старые базы (beforeOpen).
      final drawingPinned = await (db.select(
        db.fieldDictionary,
      )..where((t) => t.code.equals(FieldCodes.drawingPinned))).getSingle();
      expect(drawingPinned.name, 'Рисунок закреплён');
      expect(drawingPinned.valueType, 'bool');

      // Разделы задачи (блок «Вид») засеваются тем же справочником.
      final showTimer = await (db.select(
        db.fieldDictionary,
      )..where((t) => t.code.equals(ViewFieldCodes.showTimer))).getSingle();
      expect(showTimer.name, 'Вид: таймер');
      expect(showTimer.valueType, 'bool');
    });

    test('номер устройства создаётся и дальше не меняется', () async {
      final first = await db.deviceId();
      final second = await db.deviceId();
      expect(first, second); // тот же номер при повторном чтении
      expect(first.length, 26); // 26 знаков base32
    });

    test('у разных баз — разные номера устройств', () async {
      // Drift бдителен: два экземпляра базы с ОДНИМ хранилищем — это
      // гонка данных и порча базы. Мы же открываем две РАЗНЫЕ базы в
      // памяти, опасности нет. Отключаем предупреждение на время
      // проверки и включаем обратно после.
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final other = AppDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await other.close();
        driftRuntimeOptions.dontWarnAboutMultipleDatabases = false;
      });
      expect(await other.deviceId(), isNot(await db.deviceId()));
    });
  });

  group('Таблица заметок', () {
    test('заметку можно сохранить и прочитать обратно', () async {
      final uuid = newIdBytes();
      // Фиксированная дата без миллисекунд — чтобы сравнение было точным.
      final dt = DateTime.utc(2024, 1, 15, 10, 30);

      final id = await db
          .into(db.notes)
          .insert(
            NotesCompanion.insert(uuid: uuid, createdAt: dt, updatedAt: dt),
          );

      final row = await db.select(db.notes).getSingle();
      expect(row.id, id);
      expect(row.uuid, uuid); // те же 16 байт туда и обратно
      expect(row.title, ''); // сработало значение по умолчанию
      expect(row.version, 1); // и здесь тоже
      // Дату сравниваем по «моменту», а не по объекту: Drift читает даты
      // в местной зоне, и объекты выходят «разными» при одном моменте
      // времени. Миллисекунды с 1970 года — честная проверка.
      expect(row.createdAt.millisecondsSinceEpoch, dt.millisecondsSinceEpoch);
    });

    test('два одинаковых uuid база не примет', () async {
      final uuid = newIdBytes();
      final dt = DateTime.utc(2024, 1, 15, 10, 30);

      await db
          .into(db.notes)
          .insert(
            NotesCompanion.insert(uuid: uuid, createdAt: dt, updatedAt: dt),
          );

      // Вторая вставка с тем же uuid обязана закончиться ошибкой.
      // expectLater проверяет, что Future завершится ошибкой.
      await expectLater(
        db
            .into(db.notes)
            .insert(
              NotesCompanion.insert(uuid: uuid, createdAt: dt, updatedAt: dt),
            ),
        throwsA(anything),
      );
    });
  });

  group('Дневник операций', () {
    test('действие записывается и получает порядковый номер', () async {
      final devId = base32ToBytes(await db.deviceId()); // base32 → 16 байт
      final entity = newIdBytes();
      final dt = DateTime.utc(2024, 1, 15, 10, 30);

      await db
          .into(db.opJournal)
          .insert(
            OpJournalCompanion.insert(
              deviceId: devId,
              opType: OpTypes.create,
              entityUuid: entity,
              txId: 'tx-1',
              createdAt: dt,
            ),
          );

      final ops = await db.select(db.opJournal).get();
      expect(ops.length, 1);
      expect(ops.first.seq, 1); // счётчик сработал: первая строка дневника
      expect(ops.first.payload, '{}'); // сработало значение по умолчанию
      expect(ops.first.entityUuid, entity);
    });
  });
}
