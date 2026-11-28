// Проверки репозитория обзоров: засев типов, плоский список (дата сверху,
// внутри даты — порядок типов), уникальность «тип + дата», структурные
// блоки и общий с задачами стек отмены/повтора.

import 'dart:typed_data' show Uint8List;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/db/app_database.dart';
import 'package:py_tasks2/core/db/note_repository.dart';
import 'package:py_tasks2/core/db/review_repository.dart';
import 'package:py_tasks2/core/db/undo_manager.dart';
import 'package:py_tasks2/core/id/id_codec.dart';
import 'package:py_tasks2/core/review/review_filter.dart';
import 'package:py_tasks2/core/review/review_forecast.dart';

void main() {
  late AppDatabase db;
  late ReviewRepository repo;
  late List<ReviewType> types;

  Uint8List typeUuid(String name) =>
      types.firstWhere((t) => t.name == name).uuid;

  DateTime day(int month, int dayOfMonth) => DateTime(2026, month, dayOfMonth);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = ReviewRepository(db);
    types = await repo.reviewTypes();
  });

  tearDown(() async {
    await db.close();
  });

  group('Типы обзоров', () {
    test('засеяны в порядке настроек: Прогноз, День, Неделя, Месяц, Год', () {
      expect(
        types.map((t) => t.name).toList(),
        ['Прогноз', 'День', 'Неделя', 'Месяц', 'Год'],
      );
      // Ключи порядка — буквы по возрастанию, как у задач.
      for (var i = 1; i < types.length; i++) {
        expect(types[i].sortKey.compareTo(types[i - 1].sortKey), greaterThan(0));
      }
    });

    test('переименование сохраняется в базе', () async {
      await repo.renameReviewType(typeUuid('День'), '  Дневной  ');
      final again = await repo.reviewTypes();
      expect(again[1].name, 'Дневной');
    });

    test('пустое имя не сохраняется', () async {
      await repo.renameReviewType(typeUuid('День'), '   ');
      expect((await repo.reviewTypes())[1].name, 'День');
    });

    test('перестановка меняет порядок типов', () async {
      // «День» поднимаем на первое место.
      await repo.moveReviewType(typeUuid('День'), -1);
      expect(
        (await repo.reviewTypes()).map((t) => t.name).toList(),
        ['День', 'Прогноз', 'Неделя', 'Месяц', 'Год'],
      );

      // И опускаем обратно.
      await repo.moveReviewType(typeUuid('День'), 1);
      expect(
        (await repo.reviewTypes()).map((t) => t.name).toList(),
        ['Прогноз', 'День', 'Неделя', 'Месяц', 'Год'],
      );
    });

    test('за границами списка перестановка ничего не делает', () async {
      await repo.moveReviewType(typeUuid('Прогноз'), -1);
      await repo.moveReviewType(typeUuid('Год'), 1);
      expect(
        (await repo.reviewTypes()).map((t) => t.name).toList(),
        ['Прогноз', 'День', 'Неделя', 'Месяц', 'Год'],
      );
    });
  });

  group('Плоский список', () {
    test('свежие даты сверху, внутри даты — порядок типов', () async {
      await repo.createReview(typeUuid: typeUuid('Год'), date: day(11, 27));
      await repo.createReview(typeUuid: typeUuid('День'), date: day(11, 27));
      await repo.createReview(typeUuid: typeUuid('Неделя'), date: day(11, 26));

      final page = await repo.listReviews();
      expect(
        page.map((e) => e.review.date).toList(),
        ['2026-11-27', '2026-11-27', '2026-11-26'],
      );
      expect(
        page.map((e) => e.type!.name).toList(),
        ['День', 'Год', 'Неделя'],
      );
    });

    test('страницы читаются лениво: offset + limit, есть счётчик', () async {
      for (var d = 1; d <= 5; d++) {
        await repo.createReview(
          typeUuid: typeUuid('День'),
          date: day(11, d),
        );
      }
      expect(await repo.countReviews(), 5);

      final first = await repo.listReviews(limit: 2);
      expect(
        first.map((e) => e.review.date).toList(),
        ['2026-11-05', '2026-11-04'],
      );

      final second = await repo.listReviews(offset: 2, limit: 2);
      expect(
        second.map((e) => e.review.date).toList(),
        ['2026-11-03', '2026-11-02'],
      );

      final tail = await repo.listReviews(offset: 4, limit: 2);
      expect(tail.single.review.date, '2026-11-01');
    });

    test('страница приносит блоки обзоров по порядку', () async {
      final first = await repo.createReview(
        typeUuid: typeUuid('День'),
        date: day(11, 27),
        blocks: const [
          ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'а'),
          ReviewBlockInput(kind: ReviewBlockKinds.rating, value: '3'),
        ],
      );
      await repo.createReview(
        typeUuid: typeUuid('Год'),
        date: day(11, 27),
        blocks: const [
          ReviewBlockInput(
            kind: ReviewBlockKinds.text,
            value: 'б',
            selected: true,
          ),
        ],
      );

      final page = await repo.listReviews();
      final firstKey = bytesToUuid(first.uuid);
      final dayEntry = page.firstWhere(
        (e) => bytesToUuid(e.review.uuid) == firstKey,
      );
      expect(dayEntry.blocks.map((b) => b.value).toList(), ['а', '3']);

      final yearEntry = page.firstWhere(
        (e) => bytesToUuid(e.review.uuid) != firstKey,
      );
      expect(yearEntry.blocks.single.value, 'б');
      expect(yearEntry.blocks.single.selected, isTrue);
    });
  });

  group('Уникальность «тип + дата»', () {
    test('повтор типа и даты запрещён, время суток не спасает', () async {
      final type = typeUuid('День');
      await repo.createReview(typeUuid: type, date: day(11, 27));

      await expectLater(
        repo.createReview(typeUuid: type, date: day(11, 27)),
        throwsA(isA<DuplicateReviewException>()),
      );
      // Дата хранится без времени: 23:59 — тот же день.
      await expectLater(
        repo.createReview(typeUuid: type, date: DateTime(2026, 11, 27, 23, 59)),
        throwsA(isA<DuplicateReviewException>()),
      );
    });

    test('другие тип или дата — можно', () async {
      await repo.createReview(typeUuid: typeUuid('День'), date: day(11, 27));
      await repo.createReview(typeUuid: typeUuid('Год'), date: day(11, 27));
      await repo.createReview(typeUuid: typeUuid('День'), date: day(11, 26));
      expect(await repo.countReviews(), 3);
    });

    test('мягко удалённый обзор пару не занимает', () async {
      final type = typeUuid('День');
      final first = await repo.createReview(typeUuid: type, date: day(11, 27));
      await repo.deleteReview(first.uuid);

      // Пара свободна: новый обзор того же типа и даты разрешён.
      final second = await repo.createReview(typeUuid: type, date: day(11, 27));
      expect(bytesToUuid(second.uuid), isNot(bytesToUuid(first.uuid)));

      // А вернуть старый уже нельзя — пара занята живым.
      expect(await repo.restoreIfDeleted(first.uuid), isFalse);
    });

    test('сохранение на занятую пару запрещено', () async {
      await repo.createReview(typeUuid: typeUuid('День'), date: day(11, 27));
      final other = await repo.createReview(
        typeUuid: typeUuid('Год'),
        date: day(11, 26),
      );

      await expectLater(
        repo.saveReview(
          other.uuid,
          typeUuid: typeUuid('День'),
          date: day(11, 27),
          blocks: const [],
        ),
        throwsA(isA<DuplicateReviewException>()),
      );
    });

    test('сохранение самого себя на ту же пару — не конфликт', () async {
      final review = await repo.createReview(
        typeUuid: typeUuid('День'),
        date: day(11, 27),
      );
      await repo.saveReview(
        review.uuid,
        typeUuid: typeUuid('День'),
        date: day(11, 27),
        blocks: const [
          ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'Итог дня'),
        ],
      );
      expect(
        (await repo.blocksOf(review.uuid)).single.value,
        'Итог дня',
      );
    });

    test('проверка пары для подсказки в редакторе', () async {
      final type = typeUuid('День');
      final review = await repo.createReview(
        typeUuid: type,
        date: day(11, 27),
      );

      // Чужая комбинация занята.
      expect(
        await repo.isReviewDateTaken(typeUuid: type, date: day(11, 27)),
        isTrue,
      );
      // Свободная — нет.
      expect(
        await repo.isReviewDateTaken(typeUuid: type, date: day(11, 28)),
        isFalse,
      );
      expect(
        await repo.isReviewDateTaken(
          typeUuid: typeUuid('Год'),
          date: day(11, 27),
        ),
        isFalse,
      );
      // Сам редактируемый обзор своей паре не мешает.
      expect(
        await repo.isReviewDateTaken(
          typeUuid: type,
          date: day(11, 27),
          exceptUuid: review.uuid,
        ),
        isFalse,
      );
    });
  });

  group('Структурные блоки', () {
    test('текст и оценка хранятся по порядку, ключи возрастают', () async {
      final review = await repo.createReview(
        typeUuid: typeUuid('День'),
        date: day(11, 27),
        blocks: const [
          ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'Планы'),
          ReviewBlockInput(kind: ReviewBlockKinds.rating, value: '4'),
        ],
      );

      final blocks = await repo.blocksOf(review.uuid);
      expect(blocks.map((b) => b.kind).toList(), ['text', 'rating']);
      expect(blocks.map((b) => b.value).toList(), ['Планы', '4']);
      expect(blocks[0].sortKey.compareTo(blocks[1].sortKey), lessThan(0));
    });

    test('оценка — только целое 0..5', () async {
      final type = typeUuid('День');
      final review = await repo.createReview(
        typeUuid: type,
        date: day(11, 27),
      );

      for (final bad in ['6', '-1', 'три', '']) {
        await expectLater(
          repo.saveReview(
            review.uuid,
            typeUuid: type,
            date: day(11, 27),
            blocks: [
              ReviewBlockInput(kind: ReviewBlockKinds.rating, value: bad),
            ],
          ),
          throwsA(isA<ArgumentError>()),
        );
      }

      // Границы допустимы; 0 — «без звёзд».
      for (final value in ['0', '1', '5']) {
        await repo.saveReview(
          review.uuid,
          typeUuid: type,
          date: day(11, 27),
          blocks: [
            ReviewBlockInput(
              kind: ReviewBlockKinds.rating,
              value: value,
            ),
          ],
        );
      }
    });

    test('сохранение переиспользует блок по uuid и удаляет лишние', () async {
      final review = await repo.createReview(
        typeUuid: typeUuid('День'),
        date: day(11, 27),
        blocks: const [
          ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'Планы'),
          ReviewBlockInput(kind: ReviewBlockKinds.rating, value: '3'),
        ],
      );
      var blocks = await repo.blocksOf(review.uuid);
      final textUuid = bytesToUuid(blocks.first.uuid);
      final ratingUuid = bytesToUuid(blocks.last.uuid);

      await repo.saveReview(
        review.uuid,
        typeUuid: typeUuid('День'),
        date: day(11, 27),
        blocks: [
          ReviewBlockInput(
            uuid: ratingUuid,
            kind: ReviewBlockKinds.rating,
            value: '5',
          ),
          ReviewBlockInput(
            uuid: textUuid,
            kind: ReviewBlockKinds.text,
            value: 'Планы выполнены',
          ),
          const ReviewBlockInput(
            kind: ReviewBlockKinds.text,
            value: 'Заметка на завтра',
          ),
        ],
      );

      blocks = await repo.blocksOf(review.uuid);
      // Порядок — как передали; первый блок — старый rating (тот же uuid).
      expect(blocks.map((b) => b.value).toList(), [
        '5',
        'Планы выполнены',
        'Заметка на завтра',
      ]);
      expect(bytesToUuid(blocks.first.uuid), ratingUuid);
      expect(bytesToUuid(blocks[1].uuid), textUuid);
    });

    test('сохранение без изменений — не действие', () async {
      final type = typeUuid('День');
      final review = await repo.createReview(
        typeUuid: type,
        date: day(11, 27),
        blocks: const [
          ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'Планы'),
        ],
      );
      final journalBefore = await db.select(db.opJournal).get();
      final versionBefore = (await repo.findByUuid(review.uuid))!.version;
      final blockUuid = bytesToUuid(
        (await repo.blocksOf(review.uuid)).single.uuid,
      );

      await repo.saveReview(
        review.uuid,
        typeUuid: type,
        date: day(11, 27),
        blocks: [
          ReviewBlockInput(
            uuid: blockUuid,
            kind: ReviewBlockKinds.text,
            value: 'Планы',
          ),
        ],
      );

      expect((await db.select(db.opJournal).get()).length, journalBefore.length);
      expect((await repo.findByUuid(review.uuid))!.version, versionBefore);
    });

    test('тип и дата меняются сохранением', () async {
      final review = await repo.createReview(
        typeUuid: typeUuid('День'),
        date: day(11, 27),
      );
      await repo.saveReview(
        review.uuid,
        typeUuid: typeUuid('Неделя'),
        date: day(11, 30),
        blocks: const [],
      );
      final saved = await repo.findByUuid(review.uuid);
      expect(saved!.date, '2026-11-30');
      expect(
        (await repo.reviewTypeByUuid(saved.typeUuid))!.name,
        'Неделя',
      );
    });
  });

  group('Блок «Прогноз»', () {
    String valueOf({
      String top = '',
      String due = '2026-12-31',
      String bottom = '',
      int? percent,
    }) => ReviewForecast(
      topText: top,
      dueKey: due,
      bottomText: bottom,
      percent: percent,
    ).toValue();

    test('значение блока хранится и читается целиком', () async {
      final value = valueOf(
        top: 'Верхний текст',
        due: '2026-12-31',
        bottom: 'Нижний текст',
        percent: 40,
      );
      final review = await repo.createReview(
        typeUuid: typeUuid('День'),
        date: day(11, 27),
        blocks: [
          ReviewBlockInput(
            kind: ReviewBlockKinds.forecast,
            value: value,
            selected: true,
          ),
        ],
      );

      final block = (await repo.blocksOf(review.uuid)).single;
      expect(block.kind, ReviewBlockKinds.forecast);
      expect(block.selected, isTrue);
      final read = ReviewForecast.fromValue(block.value);
      expect(read.topText, 'Верхний текст');
      expect(read.dueKey, '2026-12-31');
      expect(read.bottomText, 'Нижний текст');
      expect(read.percent, 40);
    });

    test('сохранение без изменений — не действие (JSON читается обратно '
        'тем же значением)', () async {
      final value = valueOf(
        top: 'верх',
        due: '2026-12-31',
        bottom: 'низ',
        percent: 40,
      );
      final review = await repo.createReview(
        typeUuid: typeUuid('День'),
        date: day(11, 27),
        blocks: [
          ReviewBlockInput(
            kind: ReviewBlockKinds.forecast,
            value: value,
            selected: true,
          ),
        ],
      );
      final journalBefore = (await db.select(db.opJournal).get()).length;
      final block = (await repo.blocksOf(review.uuid)).single;

      await repo.saveReview(
        review.uuid,
        typeUuid: typeUuid('День'),
        date: day(11, 27),
        blocks: [
          ReviewBlockInput(
            uuid: bytesToUuid(block.uuid),
            kind: ReviewBlockKinds.forecast,
            value: value,
            selected: true,
          ),
        ],
      );

      expect((await db.select(db.opJournal).get()).length, journalBefore);
    });

    test('срок обязателен и должен существовать в календаре', () async {
      final type = typeUuid('День');
      final review = await repo.createReview(typeUuid: type, date: day(11, 27));

      for (final bad in [
        const ReviewForecast(topText: 'без срока').toValue(),
        '{"due":"2026-02-30"}',
        '', // пустое значение
      ]) {
        await expectLater(
          repo.saveReview(
            review.uuid,
            typeUuid: type,
            date: day(11, 27),
            blocks: [
              ReviewBlockInput(kind: ReviewBlockKinds.forecast, value: bad),
            ],
          ),
          throwsA(isA<ArgumentError>()),
        );
      }

      // Валидный срок проходит.
      await repo.saveReview(
        review.uuid,
        typeUuid: type,
        date: day(11, 27),
        blocks: [
          ReviewBlockInput(
            kind: ReviewBlockKinds.forecast,
            value: valueOf(),
          ),
        ],
      );
      expect((await repo.blocksOf(review.uuid)).single.kind, 'forecast');
    });

    test('процент — пусто или целое 0–100', () async {
      final type = typeUuid('День');
      final review = await repo.createReview(typeUuid: type, date: day(11, 27));

      for (final bad in ['-1', '101', 'много']) {
        await expectLater(
          repo.saveReview(
            review.uuid,
            typeUuid: type,
            date: day(11, 27),
            blocks: [
              ReviewBlockInput(
                kind: ReviewBlockKinds.forecast,
                value: '{"due":"2026-12-31","percent":"$bad"}',
              ),
            ],
          ),
          throwsA(isA<ArgumentError>()),
        );
      }

      for (final percent in [0, 40, 100]) {
        await repo.saveReview(
          review.uuid,
          typeUuid: type,
          date: day(11, 27),
          blocks: [
            ReviewBlockInput(
              kind: ReviewBlockKinds.forecast,
              value: valueOf(percent: percent),
            ),
          ],
        );
      }
      // Пустой процент тоже допустим.
      await repo.saveReview(
        review.uuid,
        typeUuid: type,
        date: day(11, 27),
        blocks: [
          ReviewBlockInput(
            kind: ReviewBlockKinds.forecast,
            value: valueOf(),
          ),
        ],
      );
    });
  });

  group('Признак выделения блока', () {
    test('по умолчанию false, сохраняется и снимается', () async {
      final reviews = await repo.createReview(
        typeUuid: typeUuid('День'),
        date: day(11, 27),
        blocks: const [
          ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'Планы'),
        ],
      );
      var state = (await repo.stateOf(reviews.uuid))!;
      expect(state.blocks.single.selected, isFalse);

      await repo.saveReview(
        reviews.uuid,
        typeUuid: typeUuid('День'),
        date: day(11, 27),
        blocks: [
          ReviewBlockInput(
            uuid: state.blocks.single.uuid,
            kind: ReviewBlockKinds.text,
            value: 'Планы',
            selected: true,
          ),
        ],
      );
      state = (await repo.stateOf(reviews.uuid))!;
      expect(state.blocks.single.selected, isTrue);

      await repo.saveReview(
        reviews.uuid,
        typeUuid: typeUuid('День'),
        date: day(11, 27),
        blocks: [
          ReviewBlockInput(
            uuid: state.blocks.single.uuid,
            kind: ReviewBlockKinds.text,
            value: 'Планы',
            selected: false,
          ),
        ],
      );
      expect(
        (await repo.stateOf(reviews.uuid))!.blocks.single.selected,
        isFalse,
      );
    });
  });

  group('Заголовки разделов', () {
    test('создаются в конце, переставляются и переименовываются', () async {
      expect(await repo.reviewHeadings(), isEmpty);

      final first = await repo.createReviewHeading('  Начало  ');
      final second = await repo.createReviewHeading('Конец');
      expect(
        (await repo.reviewHeadings()).map((h) => h.name).toList(),
        ['Начало', 'Конец'],
      );
      // Порядок — буквенные ключи, как у задач.
      expect(first.sortKey.compareTo(second.sortKey), lessThan(0));

      await repo.renameReviewHeading(first.uuid, '  Вступление ');
      expect((await repo.reviewHeadings()).first.name, 'Вступление');

      await repo.moveReviewHeading(second.uuid, -1);
      expect(
        (await repo.reviewHeadings()).map((h) => h.name).toList(),
        ['Конец', 'Вступление'],
      );

      // Пустое имя не сохраняется: остаётся прежнее.
      await repo.renameReviewHeading(first.uuid, '   ');
      expect((await repo.reviewHeadings()).last.name, 'Вступление');
    });

    test('пустое имя при создании — ошибка', () async {
      await expectLater(
        repo.createReviewHeading('  '),
        throwsArgumentError,
      );
    });

    test('названия читаются и для мягко удалённых заголовков', () async {
      final live = await repo.createReviewHeading('Живой');
      final removed = await repo.createReviewHeading('Убранный');
      await repo.deleteReviewHeading(removed.uuid);

      final names = await repo.reviewHeadingNames();
      expect(names[bytesToUuid(live.uuid)], 'Живой');
      // Карточка старого обзора должна показать раздел, даже если
      // заголовок убрали из настройки.
      expect(names[bytesToUuid(removed.uuid)], 'Убранный');
    });

    test('блок хранит uuid, а имя живёт в одном месте', () async {
      final heading = await repo.createReviewHeading('Итоги');
      final id = bytesToUuid(heading.uuid);
      final reviewA = await repo.createReview(
        typeUuid: typeUuid('День'),
        date: day(11, 27),
        blocks: [
          ReviewBlockInput(kind: ReviewBlockKinds.heading, value: id),
        ],
      );
      final reviewB = await repo.createReview(
        typeUuid: typeUuid('Год'),
        date: day(11, 27),
        blocks: [
          ReviewBlockInput(kind: ReviewBlockKinds.heading, value: id),
        ],
      );

      final stateA = (await repo.stateOf(reviewA.uuid))!;
      expect(stateA.blocks.single.kind, ReviewBlockKinds.heading);
      expect(stateA.blocks.single.value, id);

      // Переименование — одна строка таблицы, оба обзора ссылаются на неё.
      await repo.renameReviewHeading(heading.uuid, 'Выводы');
      expect((await repo.reviewHeadingByUuid(heading.uuid))!.name, 'Выводы');
      expect(
        (await repo.stateOf(reviewB.uuid))!.blocks.single.value,
        id,
      );
    });

    test('используемый заголовок удалить нельзя, свободный — можно', () async {
      final used = await repo.createReviewHeading('Используемый');
      final free = await repo.createReviewHeading('Свободный');
      await repo.createReview(
        typeUuid: typeUuid('День'),
        date: day(11, 27),
        blocks: [
          ReviewBlockInput(
            kind: ReviewBlockKinds.heading,
            value: bytesToUuid(used.uuid),
          ),
        ],
      );

      expect(await repo.isReviewHeadingUsed(used.uuid), isTrue);
      expect(await repo.isReviewHeadingUsed(free.uuid), isFalse);

      await expectLater(
        repo.deleteReviewHeading(used.uuid),
        throwsA(isA<ReviewHeadingInUseException>()),
      );
      await repo.deleteReviewHeading(free.uuid);
      expect(
        (await repo.reviewHeadings()).map((h) => h.name).toList(),
        ['Используемый'],
      );
    });

    test('один заголовок — не больше одного блока в обзоре', () async {
      final heading = await repo.createReviewHeading('Один');
      final id = bytesToUuid(heading.uuid);
      final review = await repo.createReview(
        typeUuid: typeUuid('День'),
        date: day(11, 27),
      );

      await expectLater(
        repo.saveReview(
          review.uuid,
          typeUuid: typeUuid('День'),
          date: day(11, 27),
          blocks: [
            ReviewBlockInput(kind: ReviewBlockKinds.heading, value: id),
            ReviewBlockInput(kind: ReviewBlockKinds.heading, value: id),
          ],
        ),
        throwsArgumentError,
      );
      await expectLater(
        repo.createReview(
          typeUuid: typeUuid('Год'),
          date: day(11, 27),
          blocks: [
            ReviewBlockInput(kind: ReviewBlockKinds.heading, value: id),
            ReviewBlockInput(kind: ReviewBlockKinds.heading, value: id),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('заголовок блока — непустой uuid', () async {
      final review = await repo.createReview(
        typeUuid: typeUuid('День'),
        date: day(11, 27),
      );
      for (final bad in ['', 'не-uuid']) {
        await expectLater(
          repo.saveReview(
            review.uuid,
            typeUuid: typeUuid('День'),
            date: day(11, 27),
            blocks: [
              ReviewBlockInput(kind: ReviewBlockKinds.heading, value: bad),
            ],
          ),
          throwsArgumentError,
        );
      }
    });
  });

  group('Удаление обзора', () {
    test('мягкое удаление скрывает обзор, блоки остаются', () async {
      final review = await repo.createReview(
        typeUuid: typeUuid('День'),
        date: day(11, 27),
        blocks: const [
          ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'Планы'),
        ],
      );

      await repo.deleteReview(review.uuid);

      expect(await repo.listReviews(), isEmpty);
      expect(await repo.countReviews(), 0);
      expect((await repo.findByUuid(review.uuid))!.deletedAt, isNotNull);
      // Блоки целы: восстановление вернёт обзор целиком.
      expect((await repo.blocksOf(review.uuid)).length, 1);

      await repo.restoreReview(review.uuid);
      expect(
        bytesToUuid((await repo.listReviews()).single.review.uuid),
        bytesToUuid(review.uuid),
      );
      expect((await repo.blocksOf(review.uuid)).single.value, 'Планы');
    });
  });

  group('Отмена и повтор (общий стек с задачами)', () {
    late NoteRepository notes;
    late UndoManager um;

    setUp(() async {
      notes = NoteRepository(db);
      um = UndoManager(notes, db);
      await um.init();
    });

    test('создание обзора отменяется и повторяется', () async {
      final review = await um.run(
        () => repo.createReview(
          typeUuid: typeUuid('День'),
          date: day(11, 27),
          blocks: const [
            ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'Планы'),
          ],
        ),
      );
      expect(um.undoDepth, 1);

      await um.undo();
      expect((await repo.findByUuid(review.uuid))!.deletedAt, isNotNull);
      expect(await repo.countReviews(), 0);

      await um.redo();
      expect((await repo.findByUuid(review.uuid))!.deletedAt, isNull);
      expect((await repo.blocksOf(review.uuid)).single.value, 'Планы');
    });

    test('одно сохранение = один шаг отмены, даже если изменилось всё', () async {
      final review = await um.run(
        () => repo.createReview(
          typeUuid: typeUuid('День'),
          date: day(11, 27),
          blocks: const [
            ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'Планы'),
            ReviewBlockInput(kind: ReviewBlockKinds.rating, value: '2'),
          ],
        ),
      );

      await um.run(
        () => repo.saveReview(
          review.uuid,
          typeUuid: typeUuid('Неделя'),
          date: day(11, 30),
          blocks: const [
            ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'Итог'),
            ReviewBlockInput(kind: ReviewBlockKinds.rating, value: '5'),
            ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'Вывод'),
          ],
        ),
      );
      expect(um.undoDepth, 2); // создание + ОДНО сохранение

      await um.undo();
      var state = (await repo.stateOf(review.uuid))!;
      expect(state.date, '2026-11-27');
      expect(
        bytesToUuid((await repo.findByUuid(review.uuid))!.typeUuid),
        bytesToUuid(typeUuid('День')),
      );
      expect(state.blocks.map((b) => b.value).toList(), ['Планы', '2']);

      await um.redo();
      state = (await repo.stateOf(review.uuid))!;
      expect(state.date, '2026-11-30');
      expect(
        bytesToUuid((await repo.findByUuid(review.uuid))!.typeUuid),
        bytesToUuid(typeUuid('Неделя')),
      );
      expect(
        state.blocks.map((b) => b.value).toList(),
        ['Итог', '5', 'Вывод'],
      );
    });

    test('два подряд сохранения не склеиваются', () async {
      final type = typeUuid('День');
      final review = await um.run(
        () => repo.createReview(typeUuid: type, date: day(11, 27)),
      );
      await um.run(
        () => repo.saveReview(
          review.uuid,
          typeUuid: type,
          date: day(11, 27),
          blocks: const [
            ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'Раз'),
          ],
        ),
      );
      await um.run(
        () => repo.saveReview(
          review.uuid,
          typeUuid: type,
          date: day(11, 27),
          blocks: const [
            ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'Два'),
          ],
        ),
      );

      expect(um.undoDepth, 3);
      await um.undo();
      expect(
        (await repo.blocksOf(review.uuid)).single.value,
        'Раз',
      );
    });

    test('удаление обзора отменяется вместе с блоками', () async {
      final review = await um.run(
        () => repo.createReview(
          typeUuid: typeUuid('День'),
          date: day(11, 27),
          blocks: const [
            ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'Планы'),
          ],
        ),
      );
      await um.run(() => repo.deleteReview(review.uuid));

      await um.undo();
      expect((await repo.findByUuid(review.uuid))!.deletedAt, isNull);
      expect((await repo.blocksOf(review.uuid)).single.value, 'Планы');

      await um.redo();
      expect((await repo.findByUuid(review.uuid))!.deletedAt, isNotNull);
    });

    test('стек общий: отмена идёт в обратном порядке', () async {
      final note = await um.run(() => notes.createNote(title: 'Задача'));
      final review = await um.run(
        () => repo.createReview(
          typeUuid: typeUuid('День'),
          date: day(11, 27),
        ),
      );
      expect(um.undoDepth, 2);

      await um.undo(); // последним создавали обзор
      expect((await repo.findByUuid(review.uuid))!.deletedAt, isNotNull);
      expect((await notes.findByUuid(note.uuid))!.deletedAt, isNull);

      await um.undo(); // теперь задача
      expect((await notes.findByUuid(note.uuid))!.deletedAt, isNotNull);

      await um.redo(); // задача обратно
      expect((await notes.findByUuid(note.uuid))!.deletedAt, isNull);
      await um.redo(); // и обзор
      expect((await repo.findByUuid(review.uuid))!.deletedAt, isNull);
    });

    test('признак выделения входит в шаг сохранения и отменяется', () async {
      final review = await um.run(
        () => repo.createReview(
          typeUuid: typeUuid('День'),
          date: day(11, 27),
          blocks: const [
            ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'Планы'),
          ],
        ),
      );
      final blockUuid = (await repo.stateOf(review.uuid))!.blocks.single.uuid;

      await um.run(
        () => repo.saveReview(
          review.uuid,
          typeUuid: typeUuid('День'),
          date: day(11, 27),
          blocks: [
            ReviewBlockInput(
              uuid: blockUuid,
              kind: ReviewBlockKinds.text,
              value: 'Планы',
              selected: true,
            ),
          ],
        ),
      );
      expect(um.undoDepth, 2);
      expect(
        (await repo.stateOf(review.uuid))!.blocks.single.selected,
        isTrue,
      );

      await um.undo();
      expect(
        (await repo.stateOf(review.uuid))!.blocks.single.selected,
        isFalse,
      );

      await um.redo();
      expect(
        (await repo.stateOf(review.uuid))!.blocks.single.selected,
        isTrue,
      );
    });
  });

  group('Источники для «Саммари»', () {
    test('даты включительно, только выбранные типы, старые сверху', () async {
      await repo.createReview(typeUuid: typeUuid('Год'), date: day(11, 27));
      await repo.createReview(typeUuid: typeUuid('День'), date: day(11, 27));
      await repo.createReview(typeUuid: typeUuid('День'), date: day(11, 26));
      await repo.createReview(typeUuid: typeUuid('День'), date: day(11, 25));
      await repo.createReview(typeUuid: typeUuid('Неделя'), date: day(11, 26));

      final entries = await repo.reviewsForSummary(
        dateFrom: '2026-11-26',
        dateTo: '2026-11-27',
        typeUuids: [typeUuid('День'), typeUuid('Год')],
      );

      // Границы включены, «Неделя» и 25-е отсеяны; внутри даты — порядок
      // типов из настроек (День раньше Года).
      expect(
        [for (final e in entries) '${e.review.date} ${e.type!.name}'],
        ['2026-11-26 День', '2026-11-27 День', '2026-11-27 Год'],
      );
    });

    test('текущий обзор и корзина в выборку не попадают', () async {
      final own = await repo.createReview(
        typeUuid: typeUuid('День'),
        date: day(11, 26),
      );
      final deleted = await repo.createReview(
        typeUuid: typeUuid('Неделя'),
        date: day(11, 26),
      );
      await repo.deleteReview(deleted.uuid);
      final other = await repo.createReview(
        typeUuid: typeUuid('Прогноз'),
        date: day(11, 26),
      );

      final entries = await repo.reviewsForSummary(
        dateFrom: '2026-11-26',
        dateTo: '2026-11-26',
        typeUuids: [
          typeUuid('День'),
          typeUuid('Неделя'),
          typeUuid('Прогноз'),
        ],
        exceptUuid: own.uuid,
      );

      expect(entries.map((e) => bytesToUuid(e.review.uuid)).toList(), [
        bytesToUuid(other.uuid),
      ]);
    });

    test('блоки приходят в порядке отображения', () async {
      final heading = await repo.createReviewHeading('Введение');
      final review = await repo.createReview(
        typeUuid: typeUuid('День'),
        date: day(11, 26),
        blocks: [
          ReviewBlockInput(
            kind: ReviewBlockKinds.heading,
            value: bytesToUuid(heading.uuid),
          ),
          const ReviewBlockInput(kind: ReviewBlockKinds.text, value: 'первый'),
          const ReviewBlockInput(kind: ReviewBlockKinds.rating, value: '4'),
        ],
      );

      final entries = await repo.reviewsForSummary(
        dateFrom: '2026-11-26',
        dateTo: '2026-11-26',
        typeUuids: [typeUuid('День')],
      );

      expect(
        bytesToUuid(entries.single.review.uuid),
        bytesToUuid(review.uuid),
      );
      expect(entries.single.blocks.map((b) => b.value).toList(), [
        bytesToUuid(heading.uuid),
        'первый',
        '4',
      ]);
    });

    test('без выбранных типов — пусто', () async {
      await repo.createReview(typeUuid: typeUuid('День'), date: day(11, 26));

      final entries = await repo.reviewsForSummary(
        dateFrom: '2026-11-01',
        dateTo: '2026-11-30',
        typeUuids: const [],
      );

      expect(entries, isEmpty);
    });
  });

  group('Фильтр списка', () {
    final today = DateTime(2026, 11, 28);

    test('по умолчанию выключен, отмечены все живые типы', () async {
      final f = await repo.reviewFilter();
      expect(f.enabled, isFalse);
      expect(f.week, isFalse);
      expect(f.month, isFalse);
      expect(f.year, isFalse);
      expect(f.daysBefore, 0);
      expect(f.daysAfter, 0);
      // Галочка «По сроку «Прогноз»» по умолчанию включена.
      expect(f.forecast, isTrue);
      expect(f.typeUuids, {for (final t in types) bytesToUuid(t.uuid)});
    });

    test('настройки сохраняются в settings и читаются заново', () async {
      final saved = ReviewFilter(
        enabled: true,
        typeUuids: {bytesToUuid(typeUuid('День'))},
        week: true,
        year: true,
        daysBefore: 2,
        daysAfter: 5,
      );
      await repo.saveReviewFilter(saved);

      final read = await repo.reviewFilter();
      expect(read.enabled, isTrue);
      expect(read.typeUuids, saved.typeUuids);
      expect(read.week, isTrue);
      expect(read.month, isFalse);
      expect(read.year, isTrue);
      expect(read.daysBefore, 2);
      expect(read.daysAfter, 5);

      // Переживает «перезапуск»: новый экземпляр читает то же из базы.
      final again = ReviewRepository(db);
      expect((await again.reviewFilter()).enabled, isTrue);
    });

    test('пустой набор типов не пополняется типами по умолчанию', () async {
      await repo.saveReviewFilter(const ReviewFilter(enabled: true));
      await repo.createReview(typeUuid: typeUuid('День'), date: day(11, 21));

      final read = await repo.reviewFilter();
      expect(read.typeUuids, isEmpty);
      expect(await repo.listReviews(filter: read, today: today), isEmpty);
      expect(await repo.countReviews(filter: read, today: today), 0);
    });

    test('испорченная строка настроек — значения по умолчанию', () async {
      await db
          .into(db.settings)
          .insertOnConflictUpdate(
            SettingsCompanion.insert(
              key: reviewFilterSettingKey,
              value: 'не json',
            ),
          );

      final read = await repo.reviewFilter();
      expect(read.enabled, isFalse);
      expect(read.typeUuids.length, types.length);
    });

    test('включённый фильтр режет по типам и датам', () async {
      // 21-е — ровно неделя от 28-го, 20-е — нет; «Год» отсекается типом.
      await repo.createReview(typeUuid: typeUuid('День'), date: day(11, 21));
      await repo.createReview(typeUuid: typeUuid('День'), date: day(11, 20));
      await repo.createReview(typeUuid: typeUuid('Год'), date: day(11, 21));

      final f = ReviewFilter(
        enabled: true,
        typeUuids: {bytesToUuid(typeUuid('День'))},
        week: true,
      );

      final entries = await repo.listReviews(filter: f, today: today);
      expect(entries.map((e) => e.review.date).toList(), ['2026-11-21']);
      expect(await repo.countReviews(filter: f, today: today), 1);
    });

    test('срок выделенного «Прогноза» — дополнительная дата фильтра',
        () async {
      final type = typeUuid('День');
      // Сам обзор от 20.11 не кратен неделе от 28.11, а срок блока
      // (21.11) — кратен: обзор попадает в фильтр по сроку.
      await repo.createReview(
        typeUuid: type,
        date: day(11, 20),
        blocks: [
          ReviewBlockInput(
            kind: ReviewBlockKinds.forecast,
            value: const ReviewForecast(dueKey: '2026-11-21').toValue(),
            selected: true,
          ),
        ],
      );

      final f = ReviewFilter(
        enabled: true,
        typeUuids: {bytesToUuid(type)},
        week: true,
      );

      final entries = await repo.listReviews(filter: f, today: today);
      expect(entries.map((e) => e.review.date).toList(), ['2026-11-20']);
      expect(await repo.countReviews(filter: f, today: today), 1);
      // Карточка получает блок со сроком.
      expect(entries.single.blocks.single.kind, ReviewBlockKinds.forecast);
    });

    test('невыделенный «Прогноз» фильтр не расширяет', () async {
      final type = typeUuid('День');
      await repo.createReview(
        typeUuid: type,
        date: day(11, 20),
        blocks: [
          ReviewBlockInput(
            kind: ReviewBlockKinds.forecast,
            value: const ReviewForecast(dueKey: '2026-11-21').toValue(),
          ),
        ],
      );

      final f = ReviewFilter(
        enabled: true,
        typeUuids: {bytesToUuid(type)},
        week: true,
      );

      expect(await repo.listReviews(filter: f, today: today), isEmpty);
      expect(await repo.countReviews(filter: f, today: today), 0);
    });

    test('снятая галочка «По сроку «Прогноз»» отключает отбор по сроку',
        () async {
      final type = typeUuid('День');
      await repo.createReview(
        typeUuid: type,
        date: day(11, 20),
        blocks: [
          ReviewBlockInput(
            kind: ReviewBlockKinds.forecast,
            value: const ReviewForecast(dueKey: '2026-11-21').toValue(),
            selected: true,
          ),
        ],
      );

      final f = ReviewFilter(
        enabled: true,
        typeUuids: {bytesToUuid(type)},
        week: true,
        forecast: false,
      );

      expect(await repo.listReviews(filter: f, today: today), isEmpty);
    });

    test('тип обзора важен и при отборе по сроку «Прогноза»', () async {
      // Обзор типа «Год» со сроком 21.11; фильтр — только «День».
      await repo.createReview(
        typeUuid: typeUuid('Год'),
        date: day(11, 20),
        blocks: [
          ReviewBlockInput(
            kind: ReviewBlockKinds.forecast,
            value: const ReviewForecast(dueKey: '2026-11-21').toValue(),
            selected: true,
          ),
        ],
      );

      final f = ReviewFilter(
        enabled: true,
        typeUuids: {bytesToUuid(typeUuid('День'))},
        week: true,
      );

      expect(await repo.listReviews(filter: f, today: today), isEmpty);
    });

    test('страница фильтра режется как обычная, с догрузкой', () async {
      await repo.createReview(typeUuid: typeUuid('День'), date: day(11, 21));
      await repo.createReview(typeUuid: typeUuid('День'), date: day(11, 14));
      await repo.createReview(typeUuid: typeUuid('День'), date: day(11, 7));

      final f = ReviewFilter(
        enabled: true,
        typeUuids: {bytesToUuid(typeUuid('День'))},
        week: true,
      );

      expect(await repo.countReviews(filter: f, today: today), 3);
      final first = await repo.listReviews(limit: 2, filter: f, today: today);
      expect(first.map((e) => e.review.date).toList(), [
        '2026-11-21',
        '2026-11-14',
      ]);
      final more = await repo.listReviews(
        offset: 2,
        limit: 2,
        filter: f,
        today: today,
      );
      expect(more.map((e) => e.review.date).toList(), ['2026-11-07']);
    });

    test('диапазон дней до/после включает соседние обзоры', () async {
      await repo.createReview(typeUuid: typeUuid('День'), date: day(11, 27));

      final f = ReviewFilter(
        enabled: true,
        typeUuids: {bytesToUuid(typeUuid('День'))},
        week: true,
        daysBefore: 1,
      );

      final entries = await repo.listReviews(filter: f, today: today);
      expect(entries.map((e) => e.review.date).toList(), ['2026-11-27']);
    });

    test('карточка фильтрованной строки содержит блоки', () async {
      await repo.createReview(
        typeUuid: typeUuid('День'),
        date: day(11, 21),
        blocks: [
          const ReviewBlockInput(
            kind: ReviewBlockKinds.text,
            value: 'выделенный',
            selected: true,
          ),
        ],
      );

      final f = ReviewFilter(
        enabled: true,
        typeUuids: {bytesToUuid(typeUuid('День'))},
        week: true,
      );

      final entries = await repo.listReviews(filter: f, today: today);
      expect(entries.single.blocks.single.value, 'выделенный');
    });

    test('выключенный фильтр список не режет', () async {
      await repo.createReview(typeUuid: typeUuid('День'), date: day(11, 20));

      const f = ReviewFilter(enabled: false, week: true);
      final entries = await repo.listReviews(filter: f, today: today);
      expect(entries.length, 1);
    });
  });
}
