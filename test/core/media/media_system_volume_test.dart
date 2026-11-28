// ─────────────────────────────────────────────────────────────────────────
// media_system_volume_test.dart — сеанс системной громкости плеера
//
// Проверяем чистую логику: запоминание исходного уровня, «последний побеждает»
// при частых запросах жеста и возврат уровня при выходе.
//
// Плагин подменён фейком: volume_controller в тестовом хосте не поднять.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:py_tasks2/core/media/media_system_volume.dart';

/// Фейк системной громкости: помнит выставленные уровни и умеет задерживать
/// вызов платформы, чтобы проверить схлопывание запросов.
class _FakeVolume implements MediaSystemVolume {
  _FakeVolume({this.initial = 1.0});

  /// Уровень, который вернёт current().
  final double initial;

  /// Что просили выставить (по порядку).
  final List<double> sets = <double>[];

  /// Задержка очередного set().
  Completer<void>? gate;

  /// Отвечает ли current() (false — платформа не умеет читать громкость).
  bool currentWorks = true;

  @override
  Future<double> current() async {
    if (!currentWorks) throw StateError('нет плагина');
    return initial;
  }

  @override
  Future<void> set(double level) async {
    sets.add(level);
    final pending = gate;
    if (pending != null) {
      gate = null;
      await pending.future;
    }
  }
}

void main() {
  test('load запоминает исходный уровень, level — база жеста', () async {
    final volume = _FakeVolume(initial: 0.4);
    final session = MediaSystemVolumeSession(volume);

    await session.load();

    expect(session.level, 0.4);
    expect(session.touched, isFalse);
    expect(volume.sets, isEmpty);

    // Повторный load не перечитывает и не сбрасывает выставленное.
    session.request(0.7);
    await session.settled;
    await session.load();
    expect(session.level, 0.7);
  });

  test('request прижимает уровень, NaN игнорируется', () async {
    final volume = _FakeVolume(initial: 0.5);
    final session = MediaSystemVolumeSession(volume);
    await session.load();

    session.request(1.7);
    await session.settled;
    expect(session.level, 1.0);

    session.request(-2);
    await session.settled;
    expect(session.level, 0.0);

    session.request(double.nan);
    await session.settled;
    expect(session.level, 0.0);
    expect(volume.sets, [1.0, 0.0]);
  });

  test('частые запросы: в платформу уходит только последний', () async {
    final volume = _FakeVolume(initial: 0.5);
    final session = MediaSystemVolumeSession(volume);
    await session.load();

    final gate = Completer<void>();
    volume.gate = gate;
    session.request(0.2);
    // Первый вызов уже в платформе и ждёт её ответа.
    expect(volume.sets, [0.2]);

    session.request(0.4);
    session.request(0.6);
    // Пока идёт первый вызов, новых не отправляем.
    expect(volume.sets, [0.2]);

    gate.complete();
    await session.settled;

    expect(volume.sets, [0.2, 0.6], reason: '0.4 перекрыт, промежуточный не нужен');
    expect(session.level, 0.6);
    expect(session.touched, isTrue);
  });

  test('restore возвращает исходный уровень ровно один раз', () async {
    final volume = _FakeVolume(initial: 0.5);
    final session = MediaSystemVolumeSession(volume);
    await session.load();
    session.request(0.9);
    await session.settled;

    await session.restore();

    expect(volume.sets, [0.9, 0.5]);
    expect(session.touched, isFalse);

    await session.restore();
    expect(volume.sets, [0.9, 0.5], reason: 'повторный выход ничего не шлёт');
  });

  test('restore не трогает платформу, если громкость не меняли', () async {
    final volume = _FakeVolume(initial: 0.3);
    final session = MediaSystemVolumeSession(volume);
    await session.load();

    await session.restore();

    expect(volume.sets, isEmpty);
  });

  test('restore ждёт незакончённый запрос, чтобы тот не вернул уровень '
      'после сброса', () async {
    final volume = _FakeVolume(initial: 0.5);
    final session = MediaSystemVolumeSession(volume);
    await session.load();

    final gate = Completer<void>();
    volume.gate = gate;
    session.request(0.8);
    final restored = session.restore();
    expect(volume.sets, [0.8]);

    gate.complete();
    await restored;

    expect(volume.sets, [0.8, 0.5]);
  });

  test('платформа не отдала уровень — база и возврат безопасные', () async {
    final volume = _FakeVolume(initial: 0.5)..currentWorks = false;
    final session = MediaSystemVolumeSession(volume);
    await session.load();

    expect(session.level, 1.0);
    session.request(0.6);
    await session.settled;
    await session.restore();

    // Исходного уровня нет — возвращать нечего.
    expect(volume.sets, [0.6]);
  });

  test('после restore новые запросы игнорируются', () async {
    final volume = _FakeVolume(initial: 0.5);
    final session = MediaSystemVolumeSession(volume);
    await session.load();
    session.request(0.7);
    await session.settled;

    await session.restore();
    session.request(0.1);
    await session.settled;

    expect(volume.sets, [0.7, 0.5]);
  });
}
