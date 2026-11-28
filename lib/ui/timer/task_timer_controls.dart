// ─────────────────────────────────────────────────────────────────────────
// task_timer_controls.dart — общие части таймера/секундомера задачи
//
// Табло (HH:MM:SS + мигание по завершении) и кнопки пуска/сброса. Один
// и тот же вид в настройках задачи и в строке списка — «работает так же,
// как в настройках» (ТЗ); разница только в том, что поля ввода целевого
// значения бывают лишь в настройках.
//
// Шрифт табло — свой RobotoMono (assets/fonts): системные моноширинные у
// Windows и Android разные, из-за чего табло выглядело по-разному. Размер
// зафиксирован 20 sp на всех платформах — системный масштаб шрифта
// Android табло не увеличивает.
//
// Кнопки — иконками без текста (согласовано): 26×26, подсказки «Старт»,
// «Пауза», «Сброс».
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../../core/timer/task_timer.dart';
import '../appearance.dart';
import '../common_controls.dart';

/// Табло времени: строго `HH:MM:SS`, моноширинный, чёрный, 20 sp,
/// прозрачный фон. [blinking] — плавное затухание/появление
/// (полный цикл 500 мс = 2 мерцания в секунду; см. `_startBlink`).
class TimerTimeText extends StatefulWidget {
  const TimerTimeText({
    super.key,
    required this.seconds,
    this.blinking = false,
  });

  /// Секунды для показа (уже в нужном направлении: идёт или осталось).
  final int seconds;

  /// Мигание: обратный отсчёт дошёл до 00:00:00 и ещё не сброшен.
  final bool blinking;

  @override
  State<TimerTimeText> createState() => _TimerTimeTextState();
}

class _TimerTimeTextState extends State<TimerTimeText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    // Один ПОЛНЫЙ цикл мигания (затухание + появление) — 500 мс, значит
    // 2 мерцания в секунду. Контроллер с repeat(reverse: true) проходит
    // полупериод за 250 мс: 250 мс вниз + 250 мс вверх.
    _controller = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: AppAppearance.timerBlinkPeriod.inMilliseconds ~/ 2,
      ),
    );
    _opacity = Tween<double>(begin: 1, end: 0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeInOut,
        reverseCurve: Curves.easeInOut,
      ),
    );
    if (widget.blinking) _startBlink();
  }

  @override
  void didUpdateWidget(TimerTimeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.blinking && !oldWidget.blinking) {
      _startBlink();
    } else if (!widget.blinking && oldWidget.blinking) {
      _stopBlink();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _startBlink() {
    _controller
      ..value = 0
      ..repeat(reverse: true);
  }

  /// Мигание кончилось (сброс/новый пуск) — непрозрачность ровно 1.0.
  void _stopBlink() {
    _controller
      ..stop()
      ..value = 0;
  }

  @override
  Widget build(BuildContext context) {
    // Размер зафиксирован: min = max = 1 — табло ровно 20 sp и на Windows,
    // и на Android, независимо от системного масштаба шрифта.
    return MediaQuery.withClampedTextScaling(
      minScaleFactor: 1,
      maxScaleFactor: 1,
      child: FadeTransition(
        opacity: widget.blinking
            ? _opacity
            : const AlwaysStoppedAnimation<double>(1),
        child: Text(
          formatTaskTimer(widget.seconds),
          maxLines: 1,
          softWrap: false,
          style: AppAppearance.timerTextStyle(),
        ),
      ),
    );
  }
}

/// Кнопки управления отсчётом: одна кнопка «Старт ⇄ Пауза» (видна
/// всегда, меняет иконку) и «Сброс» — только когда отсчёт начат
/// (идёт, пауза или завершён).
class TimerButtons extends StatelessWidget {
  const TimerButtons({
    super.key,
    required this.running,
    required this.canReset,
    required this.onStartPause,
    required this.onReset,
  });

  final bool running;

  /// Отсчёт уже начат: «Сброс» показываем.
  final bool canReset;

  final VoidCallback onStartPause;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SmallIconButton(
          tooltip: running ? 'Пауза' : 'Старт',
          icon: running ? Icons.pause : Icons.play_arrow,
          onPressed: onStartPause,
        ),
        if (canReset)
          SmallIconButton(
            tooltip: 'Сброс',
            icon: Icons.restart_alt,
            onPressed: onReset,
          ),
      ],
    );
  }
}
