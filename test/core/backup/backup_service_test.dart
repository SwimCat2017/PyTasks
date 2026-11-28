// ─────────────────────────────────────────────────────────────────────────
// backup_service_test.dart — сервис резервных копий
//
// Проверки:
//   • parseBackupFileName: разбор ГГММДД_тип.zip, отсев мусора;
//   • ротация: лимиты и каскад «срез времени»;
//   • dueTypes: пропуск периодов (сегодня/неделя/месяц/год);
//   • создание/восстановление — интеграционно (нужна реальная БД).
//
// Без БД: работаем с временной папкой через Directory.systemTemp.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/backup/backup_service.dart';

void main() {
  group('parseBackupFileName', () {
    final dir = Directory.systemTemp;

    File f(String name) => File('${dir.path}${Platform.pathSeparator}$name');

    test('валидные имена', () {
      expect(parseBackupFileName(f('20261118_daily.zip'))?.type,
          BackupType.daily);
      expect(parseBackupFileName(f('20261118_weekly.zip'))?.type,
          BackupType.weekly);
      expect(parseBackupFileName(f('20261118_monthly.zip'))?.type,
          BackupType.monthly);
      expect(parseBackupFileName(f('20261118_yearly.zip'))?.type,
          BackupType.yearly);
      final e = parseBackupFileName(f('20261118_daily.zip'))!;
      expect(e.date, DateTime(2026, 11, 18));
    });

    test('мусор — null', () {
      expect(parseBackupFileName(f('notes.txt')), isNull);
      expect(parseBackupFileName(f('20261118.zip')), isNull);
      expect(parseBackupFileName(f('2026111_daily.zip')), isNull);
      expect(parseBackupFileName(f('20261318_daily.zip')), isNull); // 13 мес
      expect(parseBackupFileName(f('20260231_daily.zip')), isNull); // 31 фев
    });
  });

  group('ротация', () {
    late Directory tmp;
    late BackupService svc;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('bak_rotate_');
      svc = BackupService();
    });

    tearDown(() async {
      try {
        await tmp.delete(recursive: true);
      } catch (_) {}
    });

    /// Создать пустые файлы с именами бэкапов.
    Future<void> make(List<String> names) async {
      for (final n in names) {
        final f = File('${tmp.path}${Platform.pathSeparator}$n');
        await f.writeAsBytes([0]);
      }
    }

    /// Оставшиеся имена (без .before-restore и мусора).
    Future<Set<String>> remaining() async {
      final out = <String>{};
      await for (final e in tmp.list()) {
        if (e is! File) continue;
        final parsed = parseBackupFileName(e);
        if (parsed != null) out.add(parsed.fileName);
      }
      return out;
    }

    test('daily: оставить 7 свежих', () async {
      await make([
        for (var d = 1; d <= 10; d++) '202611${d.toString().padLeft(2, '0')}_daily.zip',
      ]);
      await svc.rotate(tmp);
      final left = await remaining();
      expect(left.length, 7);
      expect(left.contains('20261101_daily.zip'), isFalse);
      expect(left.contains('20261110_daily.zip'), isTrue);
    });

    test('каскад: свежий weekly убивает старые daily', () async {
      await make([
        '20261101_daily.zip',
        '20261102_daily.zip',
        '20261103_daily.zip',
        '20261104_daily.zip',
        '20261110_weekly.zip', // после 04
        '20261111_daily.zip', // после weekly — остаётся
      ]);
      await svc.rotate(tmp);
      final left = await remaining();
      expect(left.contains('20261110_weekly.zip'), isTrue);
      expect(left.contains('20261111_daily.zip'), isTrue);
      expect(left.contains('20261104_daily.zip'), isFalse);
      expect(left.contains('20261101_daily.zip'), isFalse);
    });

    test('каскад: свежий monthly убивает старые weekly', () async {
      await make([
        '20261001_weekly.zip',
        '20261008_weekly.zip',
        '20261015_weekly.zip',
        '20261020_monthly.zip',
        '20261025_weekly.zip',
      ]);
      await svc.rotate(tmp);
      final left = await remaining();
      expect(left.contains('20261020_monthly.zip'), isTrue);
      expect(left.contains('20261025_weekly.zip'), isTrue);
      expect(left.contains('20261015_weekly.zip'), isFalse);
      expect(left.contains('20261001_weekly.zip'), isFalse);
    });

    test('каскад: yearly убивает ≤ себя, monthly — daily/weekly ≤ себя',
        () async {
      await make([
        '20260101_daily.zip',
        '20260201_weekly.zip',
        '20260301_monthly.zip',
        '20260401_yearly.zip',
        '20260501_daily.zip',
        '20260601_weekly.zip',
        '20260701_monthly.zip',
      ]);
      await svc.rotate(tmp);
      final left = await remaining();

      // Yearly-каскад: всё не-yearly ≤ 20260401 — удалено.
      expect(left.contains('20260101_daily.zip'), isFalse);
      expect(left.contains('20260201_weekly.zip'), isFalse);
      expect(left.contains('20260301_monthly.zip'), isFalse);
      expect(left.contains('20260401_yearly.zip'), isTrue);

      // Monthly-каскад: 20260701 — самый свежий monthly (после yearly),
      // он делает ненужными daily/weekly СТАРШЕ себя. Поэтому
      // 20260501_daily и 20260601_weekly тоже удалены — они ≤ 20260701.
      expect(left.contains('20260501_daily.zip'), isFalse);
      expect(left.contains('20260601_weekly.zip'), isFalse);

      // Сам monthly — остаётся (после yearly, свежее его).
      expect(left.contains('20260701_monthly.zip'), isTrue);
    });
  });

  group('dueTypes', () {
    late Directory tmp;
    late BackupService svc;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('bak_due_');
      svc = BackupService();
    });

    tearDown(() async {
      try {
        await tmp.delete(recursive: true);
      } catch (_) {}
    });

    Future<void> make(String name) async {
      await File('${tmp.path}${Platform.pathSeparator}$name').writeAsBytes([0]);
    }

    test('пустая папка — все четыре типа нужны', () async {
      final due = await svc.dueTypes(folder: tmp, now: DateTime(2026, 11, 18));
      expect(due.toSet(),
          {BackupType.daily, BackupType.weekly, BackupType.monthly, BackupType.yearly});
    });

    test('сегодняшний daily — daily уже не нужен', () async {
      await make('20261118_daily.zip');
      final due = await svc.dueTypes(folder: tmp, now: DateTime(2026, 11, 18));
      expect(due.contains(BackupType.daily), isFalse);
      expect(due.contains(BackupType.weekly), isTrue);
      expect(due.contains(BackupType.monthly), isTrue);
      expect(due.contains(BackupType.yearly), isTrue);
    });

    test('daily вчера — daily снова нужен', () async {
      await make('20261117_daily.zip');
      final due = await svc.dueTypes(folder: tmp, now: DateTime(2026, 11, 18));
      expect(due.contains(BackupType.daily), isTrue);
    });

    test('weekly за эту же неделю — weekly не нужен (пропуск)', () async {
      // 2026-11-16 — понедельник. Сегодня 11-18 (среда) — та же неделя.
      await make('20261116_weekly.zip');
      final due = await svc.dueTypes(folder: tmp, now: DateTime(2026, 11, 18));
      expect(due.contains(BackupType.weekly), isFalse);
    });

    test('weekly за прошлую неделю — weekly нужен', () async {
      await make('20261108_weekly.zip'); // прошлое воскресенье
      final due = await svc.dueTypes(folder: tmp, now: DateTime(2026, 11, 18));
      expect(due.contains(BackupType.weekly), isTrue);
    });

    test('monthly за этот месяц — не нужен', () async {
      await make('20261101_monthly.zip');
      final due = await svc.dueTypes(folder: tmp, now: DateTime(2026, 11, 18));
      expect(due.contains(BackupType.monthly), isFalse);
    });

    test('yearly за этот год — не нужен', () async {
      await make('20260101_yearly.zip');
      final due = await svc.dueTypes(folder: tmp, now: DateTime(2026, 11, 18));
      expect(due.contains(BackupType.yearly), isFalse);
    });
  });
}