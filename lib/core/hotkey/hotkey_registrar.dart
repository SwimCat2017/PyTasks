// ─────────────────────────────────────────────────────────────────────────
// hotkey_registrar.dart — регистратор глобальной горячей клавиши
//
// Три сущности:
//   • HotkeyRegistrar — интерфейс: владение ОДНОЙ системной горячей клавишей
//     (bind/unbind, текущая комбинация);
//   • IoHotkeyRegistrar — реальный, поверх hotkey_manager 0.2.3
//     (HotKeyManager.instance, метод-каналы плагина);
//   • FakeHotkeyRegistrar — память, для тестов (тот же контракт; прецедент —
//     FakeFolderGateway живёт в lib рядом с интерфейсом).
//
// Мост в модель пакета — hotKeyFromBinding: HotkeyBinding (наш, логический
// keyId) → HotKey (пакетный). Клавиша передаётся ЛОГИЧЕСКАЯ — как хранится в
// HotKeyBinding: пакетный HotKey принимает любой KeyboardKey, а перевод в
// физическую (нужную ОС) пакет делает сам (геттер HotKey.physicalKey умеет
// ветку `key is LogicalKeyboardKey`). Геттер .physicalKey у LogicalKeyboardKey
// снаружи недоступен — расширение живёт в транзитивной зависимости пакета
// (uni_platform) и через hotkey_manager не экспортируется. Клавиша БЕЗ
// физического counterparts уронит `!` ВНУТРИ пакета при bind — выйдет
// TypeError как обычная ошибка регистрации, откатит вызывающий (шаг 4);
// проверять на пороге сами не можем, выдумывать таблицу соответствий не будем.
//
// Ограничение пина (в ARCHITECTURE зашагом 9, обходить не выдумываем):
// Windows-плагин 0.2.3 НЕ проверяет результат RegisterHotKey — если комбинация
// уже занята другой программой, исключения НЕ будет: хоткей молча не сработает.
// «Ошибкой регистрации» здесь считается только реально брошенное исключение
// из каналов плагина.
//
// Riverpod-провайдер появится позже (в app_state.dart, вместе с контроллером) —
// сам файл про Riverpod не знает.
// ─────────────────────────────────────────────────────────────────────────

import 'package:hotkey_manager/hotkey_manager.dart';

import 'hotkey_binding.dart';

/// Владелец регистрации ОДНОЙ глобальной (системной) горячей клавиши.
///
/// Контракт:
///  • [bind] регистрирует комбинацию на уровне ОС (работает и когда окно не в
///    фокусе) и запоминает `onTriggered`: ОС зовёт его при нажатии (keyDown).
///    Новый bind ЗАМЕНЯЕТ прежнюю регистрацию (сначала unbind, потом регистрация).
///  • Невалидная комбинация ([HotkeyBinding.isValid] == false) → ArgumentError
///    на пороге; ТЕКУЩАЯ регистрация при этом не трогается.
///  • Ошибка bind (сбой каналов плагина; на фейке — failNextBind) оставляет
///    регистратора БЕЗ регистрации: прежняя уже снята, новая не встала.
///    Откат (перебind старой комбинации) — забота вызывателя
///    (BatchCreateHotkeyController.rebind, шаг 4).
///  • [unbind] снимает регистрацию; нечего снимать — no-op, не бросает.
///  • [current] / [isBound] — что зарегистрировано сейчас (null/false — «ничего»).
abstract class HotkeyRegistrar {
  /// Зарегистрированная сейчас комбинация (наша модель). null — «не привязан».
  HotkeyBinding? get current;

  /// Зарегистрирована ли горячая клавиша прямо сейчас.
  bool get isBound;

  /// Зарегистрировать [binding] системно; нажатие клавиши → [onTriggered].
  Future<void> bind(HotkeyBinding binding, void Function() onTriggered);

  /// Снять регистрацию. Нечего снимать — no-op, не бросает.
  Future<void> unbind();
}

/// Мост в модель пакета: HotkeyBinding → HotKey (системный scope).
///
/// Бросает ArgumentError, если комбинация невалидна (нет модификатора /
/// клавиша-модификатор / Alt+F4) — на пороге, до пакета.
///
/// Клавиша уходит ЛОГИЧЕСКОЙ, перевод в физическую — внутри пакета
/// (см. шапку файла). Ключ без физического counterparts упадёт на bind
/// TypeError'ом изнутри пакета — это «ошибка регистрации», ловит вызывающий.
HotKey hotKeyFromBinding(HotkeyBinding binding) {
  // Валидация — на пороге: невалидное не должно даже дойти до пакета.
  if (!binding.isValid) {
    throw ArgumentError('Невалидная комбинация: ${binding.label}');
  }
  // Клавишу отдаём ЛОГИЧЕСКОЙ (как в HotKeyBinding): HotKey хранит KeyboardKey,
  // перевод в физическую пакет делает сам — геттер HotKey.physicalKey умеет
  // ветку `key is LogicalKeyboardKey`, а мост к ОС
  // (MethodChannelHotKeyManager.register) берёт hotKey.physicalKey.keyCode.
  return HotKey(
    key: binding.key,
    // Порядок фиксированный (ctrl → alt → shift → meta) — удобно для тестов.
    modifiers: [
      if (binding.ctrl) HotKeyModifier.control,
      if (binding.alt) HotKeyModifier.alt,
      if (binding.shift) HotKeyModifier.shift,
      if (binding.meta) HotKeyModifier.meta,
    ],
    // Явно: системный (ОС-уровень), не inapp — глобальность и есть суть фичи.
    scope: HotKeyScope.system,
  );
}

/// Реальный регистратор: поверх плагина hotkey_manager (0.2.3).
///
/// Под капотом HotKeyManager.instance.register/unregister (метод-каналы).
/// Каждый bind создаёт НОВЫЙ HotKey (пакет генерирует свежий uuid-identifier);
/// объект храним — unbind идёт по нему (менеджер снимает по identifier).
///
/// Ограничение пина: результат RegisterHotKey не проверяется (см. шапку файла)
/// — конфликт с чужой программой НЕ бросает, хоткей молча не сработает.
class IoHotkeyRegistrar implements HotkeyRegistrar {
  HotKey? _hotKey; // пакетный объект — нужен для снятия по identifier
  HotkeyBinding? _binding; // наша модель того же

  @override
  HotkeyBinding? get current => _binding;

  @override
  bool get isBound => _binding != null;

  @override
  Future<void> bind(HotkeyBinding binding, void Function() onTriggered) async {
    // Невалидная комбинация — на пороге, текущую регистрацию не трогаем.
    if (!binding.isValid) {
      throw ArgumentError('Невалидная комбинация: ${binding.label}');
    }
    // Сначала снять прежнюю: bind = «эта становится текущей».
    await unbind();
    // Мост в пакет: невалидное уже отброшено выше; клавиша без физического
    // counterparts (редкость) упадёт TypeError'ом изнутри пакета — выйдет
    // как ошибка bind, откатит вызывающий (контроллер, шаг 4).
    final hotKey = hotKeyFromBinding(binding);
    // Только keyDown: Windows-плагин шлёт WM_HOTKEY (нажатие); на отпускание
    // реакции не нужно.
    await HotKeyManager.instance.register(
      hotKey,
      keyDownHandler: (_) => onTriggered(),
    );
    _hotKey = hotKey;
    _binding = binding;
  }

  @override
  Future<void> unbind() async {
    final hotKey = _hotKey;
    if (hotKey == null) return; // нечего снимать — no-op
    // Состояние чистим ДО канала: даже если снятие бросит, наше состояние
    // будет соответствовать замыслу («не привязан»).
    _hotKey = null;
    _binding = null;
    await HotKeyManager.instance.unregister(hotKey);
  }
}

/// Памятный регистратор для тестов: контракт [HotkeyRegistrar] без ОС и каналов.
///
/// Дополнительные тестовые ручки:
///  • [simulatePress] — «клавишу нажали»: зовёт колбэк текущей регистрации
///    (для тестов контроллера, шаг 4);
///  • [failNextBinds] — очередь сбоев: столько следующих bind бросят
///    StateError (имитация сбоя каналов); каждый сбой списывает единицу —
///    можно уронить и bind, и откат за ним (нужно тестам контроллера, шаг 4).
class FakeHotkeyRegistrar implements HotkeyRegistrar {
  HotkeyBinding? _binding;
  void Function()? _onTriggered;

  /// Сколько СЛЕДУЮЩИХ bind бросят StateError (симуляция сбоя регистрации).
  /// Каждый сбой списывает единицу; 0 — сбоев нет.
  int failNextBinds = 0;

  @override
  HotkeyBinding? get current => _binding;

  @override
  bool get isBound => _binding != null;

  @override
  Future<void> bind(HotkeyBinding binding, void Function() onTriggered) async {
    // Тот же контракт, что у реального: невалидное — на пороге,
    // текущая регистрация не трогается.
    if (!binding.isValid) {
      throw ArgumentError('Невалидная комбинация: ${binding.label}');
    }
    // Реальный bind сначала снимает прежнюю — тоже (это важно для тестов
    // отката: провалившийся bind оставляет регистратора БЕЗ регистрации).
    await unbind();
    if (failNextBinds > 0) {
      failNextBinds--; // сбой списан: очередь может уронить и следующий bind
      throw StateError(
        'Не удалось зарегистрировать горячую клавишу (failNextBinds)',
      );
    }
    _binding = binding;
    _onTriggered = onTriggered;
  }

  @override
  Future<void> unbind() async {
    _binding = null;
    _onTriggered = null;
  }

  /// «Горячую клавишу нажали»: позвать колбэк текущей регистрации.
  /// Ничего не привязано — безопасный no-op.
  void simulatePress() => _onTriggered?.call();
}