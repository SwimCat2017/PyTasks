// ─────────────────────────────────────────────────────────────────────────
// hotkey_capture_dialog.dart — диалог назначения глобальной горячей клавиши
//
// Оболочка над ядром hotkey_capture.dart: ловит KeyDownEvent, снимает
// модификаторы с HardwareKeyboard (нажаты В МОМЕНТ нажатия основной
// клавиши) и зовёт captureHotkey. Валидная комбинация → диалог закрывается
// с ней (это будущая настройка); невалидная → русская подсказка в строке
// статуса, диалог ждёт дальше.
//
// Выход без результата — только кнопка «Отмена»: барьер не закрывает
// (случайный тап мимо не должен терять ввод), Esc без модификатора
// лишь показывает подсказку «добавьте модификатор».
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show HardwareKeyboard, KeyDownEvent, KeyEventResult;

import '../core/hotkey/hotkey_binding.dart';
import '../core/hotkey/hotkey_capture.dart';
import 'appearance.dart';
import 'common_controls.dart';

/// Показать диалог захвата комбинации.
/// Возвращает выбранную [HotkeyBinding] или null (отмена).
Future<HotkeyBinding?> showHotkeyCaptureDialog(BuildContext context) {
  return showDialog<HotkeyBinding>(
    context: context,
    // Барьер НЕ закрывает: случайный тап мимо не должен сбрасывать ввод.
    barrierDismissible: false,
    builder: (_) => const _HotkeyCaptureDialog(),
  );
}

class _HotkeyCaptureDialog extends StatefulWidget {
  const _HotkeyCaptureDialog();

  @override
  State<_HotkeyCaptureDialog> createState() => _HotkeyCaptureDialogState();
}

class _HotkeyCaptureDialogState extends State<_HotkeyCaptureDialog> {
  /// Подсказка по последней попытке; null — ждём первого нажатия.
  String? _status;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(12),
        // Клавиатурный фокус — здесь: события клавиш не должны уходить
        // в экран под диалогом (список настроек, его кнопки).
        child: Focus(
          autofocus: true,
          onKeyEvent: _onKeyEvent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionLabel('Нажмите комбинацию'),
              const SizedBox(height: 6),
              // Строка статуса: фиксированная минимальная высота —
              // подсказки разной длины не прыгают по вертикали.
              Container(
                constraints: const BoxConstraints(minHeight: 30),
                alignment: Alignment.centerLeft,
                child: Text(
                  _status ?? 'например: Ctrl + 5',
                  style: const TextStyle(
                    fontSize: AppAppearance.previewFontSize,
                    color: AppAppearance.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: DialogButton(
                  label: 'Отмена',
                  onTap: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Нажатие клавиши: распознать комбинацию. Валидная — закрыть диалог
  /// с результатом; невалидная — подсказка в статусе.
  ///
  /// KeyRepeatEvent — наследник KeyDownEvent, попадает сюда же: статус
  /// от повтора не меняется, вреда нет. KeyUp — не наше.
  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final outcome = captureHotkey(
      event.logicalKey,
      ctrl: HardwareKeyboard.instance.isControlPressed,
      alt: HardwareKeyboard.instance.isAltPressed,
      shift: HardwareKeyboard.instance.isShiftPressed,
      meta: HardwareKeyboard.instance.isMetaPressed,
    );
    final binding = outcome.binding;
    if (binding != null) {
      // Валидная комбинация — она и есть ответ диалога.
      Navigator.of(context).pop(binding);
    } else {
      setState(() => _status = hotkeyCaptureIssueText(outcome.issue!));
    }
    return KeyEventResult.handled;
  }
}