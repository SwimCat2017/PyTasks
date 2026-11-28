// ─────────────────────────────────────────────────────────────────────────
// screen_chrome.dart — общие панели главных экранов
//
// Шапка и нижняя панель у «Списка задач» и «Обзора» одинаковы по
// устройству: та же высота, тот же фон, те же отступы и разделители.
// Кнопки у экранов РАЗНЫЕ и живут в самих экранах — сюда передаётся
// только содержимое ряда. Так панели не копируются и не расходятся
// по размеру при будущих правках.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/gestures.dart' show LongPressGestureRecognizer;
import 'package:flutter/material.dart';

import 'appearance.dart';

/// Верхняя панель: непрозрачный фон (иначе при прокрутке строки
/// «просвечивают» за кнопками), высота [AppAppearance.appHeaderHeight],
/// тот же боковой отступ, что у нижней панели.
class ScreenHeaderBar extends StatelessWidget {
  const ScreenHeaderBar({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppAppearance.background,
      child: SizedBox(
        height: AppAppearance.appHeaderHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: children),
        ),
      ),
    );
  }
}

/// Тонкая полоска между панелью и содержимым — тот же цвет, что у
/// разделителей в приложении.
class ScreenDivider extends StatelessWidget {
  const ScreenDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(height: 0.5, color: AppAppearance.textSecondary);
  }
}

/// Нижняя панель: те же отступы, что у панели списка задач.
class ScreenBottomBar extends StatelessWidget {
  const ScreenBottomBar({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
      child: Row(children: children),
    );
  }
}

/// Пустое место нижней панели (между кнопками), на котором удержание
/// ровно 1 секунда прячет обзоры: экран переходит к списку задач.
/// Включить обзоры обратно можно только удержанием в калькуляторе —
/// калькулятор и его настройка при этом не меняются.
/// Зона растягивается на всё свободное место.
///
/// Обычный тап зона не перехватывает: здесь только распознаватель
/// долгого нажатия, поэтому тап по пустому месту доходит до фона экрана
/// (снятие выделения), как и раньше.
class ScreenBottomBarHoldArea extends StatelessWidget {
  const ScreenBottomBarHoldArea({super.key, required this.onHold});

  /// Что сделать по удержанию (ставить режим и уходить на список задач
  /// решает сам экран: ему виднее, что сохранить перед уходом).
  final VoidCallback onHold;

  /// Ровно 1 секунда (ТЗ). Обычное долгое нажатие Flutter — 500 мс,
  /// поэтому распознаватель создаётся со своим сроком.
  static const Duration holdDuration = Duration(seconds: 1);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      // Высота — как у кнопок панели: без этого зона без ребёнка получает
      // нулевую высоту и тапы по ней не ловятся.
      child: SizedBox(
        height: AppAppearance.iconButtonSize,
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: <Type, GestureRecognizerFactory>{
            LongPressGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                  () => LongPressGestureRecognizer(duration: holdDuration),
                  (recognizer) => recognizer.onLongPress = onHold,
                ),
          },
        ),
      ),
    );
  }
}
