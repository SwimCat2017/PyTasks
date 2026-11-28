// ─────────────────────────────────────────────────────────────────────────
// batch_create_hotkey_wiring_test.dart — тесты соединения настройки
// и регистрации глобальной клавиши (batch_create_hotkey_wiring.dart)
//
// Без базы и окна: контейнер с подменённым Notifier (set() без записи
// в settings — персистентность уже покрыта тестами шага 5) и
// FakeHotkeyRegistrar. Проверяется суть wiring: первичная регистрация,
// реакция на смену настройки, поведение при сбое (false игнорируется,
// настройка не откатывается — согласовано 2026-11-17).
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart'
    show GlobalKey, NavigatorState, SizedBox, WidgetBuilder;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:py_tasks2/core/hotkey/hotkey_binding.dart';
import 'package:py_tasks2/core/hotkey/hotkey_registrar.dart';
import 'package:py_tasks2/state/app_state.dart';
import 'package:py_tasks2/state/batch_create_hotkey_controller.dart';
import 'package:py_tasks2/state/batch_create_hotkey_wiring.dart';

/// Notifier без базы: set() меняет только состояние — тестам слушателя
/// запись в settings не нужна. Контракт тот же: та же комбинация —
/// не действие.
class _NoDbHotkey extends BatchCreateHotkey {
  @override
  Future<void> set(HotkeyBinding binding) async {
    if (state == binding) return;
    state = binding;
  }
}

/// Связка «контейнер + фейк + контроллер»: всё, что нужно wiring-тестам.
/// Навигатор и строитель диалога — пустышки: toggle() не вызывается,
/// от них нужна лишь исправная сигнатура контроллера.
(ProviderContainer, FakeHotkeyRegistrar, BatchCreateHotkeyController)
    _makeSut() {
  final fake = FakeHotkeyRegistrar();
  final container = ProviderContainer(
    overrides: [
      batchCreateHotkeyProvider.overrideWith(_NoDbHotkey.new),
    ],
  );
  final controller = BatchCreateHotkeyController(
    container: container,
    navigatorKey: GlobalKey<NavigatorState>(),
    registrar: fake,
    dialogBuilder: (context) => const SizedBox(),
  );
  return (container, fake, controller);
}

void main() {
  test('первичная регистрация: действует текущая настройка (дефолт Ctrl+5)',
      () async {
    final (container, fake, controller) = _makeSut();
    addTearDown(container.dispose);

    final ok = await wireBatchCreateHotkey(
      container: container,
      controller: controller,
    );

    expect(ok, isTrue);
    expect(fake.current, HotkeyBinding.defaultBinding);
  });

  test('смена настройки перерегистрирует клавишу в ОС', () async {
    final (container, fake, controller) = _makeSut();
    addTearDown(container.dispose);
    await wireBatchCreateHotkey(
      container: container,
      controller: controller,
    );

    final nuevo = const HotkeyBinding(key: LogicalKeyboardKey.f7, ctrl: true);
    await container.read(batchCreateHotkeyProvider.notifier).set(nuevo);
    // rebind из слушателя идёт мимо (unawaited) — даём циклу событий
    // закончить его (фейк не подвешивает реальных таймеров, одного
    // хода хватает).
    await Future<void>.delayed(Duration.zero);

    expect(container.read(batchCreateHotkeyProvider), nuevo);
    expect(fake.current, nuevo);
  });

  test('сбой первичной регистрации: false, клавиши нет — слушатель жив',
      () async {
    final (container, fake, controller) = _makeSut();
    addTearDown(container.dispose);
    fake.failNextBinds = 1; // уронит именно первичный bind

    final ok = await wireBatchCreateHotkey(
      container: container,
      controller: controller,
    );

    expect(ok, isFalse);
    expect(fake.isBound, isFalse); // прежней не было — откатываться не к чему

    // Слушатель стоит: следующая смена настройки пробует снова и встаёт.
    final nuevo = const HotkeyBinding(key: LogicalKeyboardKey.f7, ctrl: true);
    await container.read(batchCreateHotkeyProvider.notifier).set(nuevo);
    await Future<void>.delayed(Duration.zero);
    expect(fake.current, nuevo);
  });

  test('неудачная смена: настройка НЕ откатывается, в ОС — прежняя; слушатель жив',
      () async {
    final (container, fake, controller) = _makeSut();
    addTearDown(container.dispose);
    await wireBatchCreateHotkey(
      container: container,
      controller: controller,
    );

    // Смена упадёт в bind (failNextBinds=1): слушатель получит false и
    // пропустит; контроллер откатит РЕГИСТРАЦИЮ к прежней (Ctrl+5),
    // настройка останется новой (согласовано 2026-11-17).
    fake.failNextBinds = 1;
    final nuevo = const HotkeyBinding(key: LogicalKeyboardKey.f7, ctrl: true);
    await container.read(batchCreateHotkeyProvider.notifier).set(nuevo);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(batchCreateHotkeyProvider), nuevo); // настройка — новая
    expect(fake.current, HotkeyBinding.defaultBinding); // в ОС — прежняя (откат)

    // Слушатель жив: дальнейшая смена регистрируется нормально.
    final third = const HotkeyBinding(key: LogicalKeyboardKey.f9, ctrl: true);
    await container.read(batchCreateHotkeyProvider.notifier).set(third);
    await Future<void>.delayed(Duration.zero);
    expect(fake.current, third);
  });
}