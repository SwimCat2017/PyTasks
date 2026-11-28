// ─────────────────────────────────────────────────────────────────────────
// timer_sound.dart — системный звук завершения таймера
//
// Windows/десктоп: SystemSoundType.alert — штатный сигнал платформы.
// Android: alert там не поддержан (документация Flutter), а звук нужен,
// поэтому крошечный platform channel в MainActivity.kt играет системный
// звук уведомления (RingtoneManager). Новых пакетов нет.
//
// Ошибка звука НЕ ломает завершение отсчёта: всё в try/catch.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:io' show Platform;

import 'package:flutter/services.dart'
    show MethodChannel, SystemSound, SystemSoundType;

/// Канал должен совпадать с именем в MainActivity.kt.
const MethodChannel _timerAlertChannel = MethodChannel('py_tasks2/timer_alert');

/// Один раз проиграть стандартный системный сигнал.
Future<void> playTaskTimerAlert() async {
  try {
    if (Platform.isAndroid) {
      await _timerAlertChannel.invokeMethod<void>('play');
      return;
    }
    await SystemSound.play(SystemSoundType.alert);
  } catch (_) {
    // Нет канала/звука — молча: завершение таймера важнее звука.
  }
}
