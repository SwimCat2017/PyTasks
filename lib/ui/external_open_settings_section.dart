// ─────────────────────────────────────────────────────────────────────────
// external_open_settings_section.dart — секция «Внешнее открытие»
//
// Текстовый блок расширений: файлы с этими расширениями открываются
// программой системы по умолчанию (а не встроенным просмотрщиком).
// Живёт в settings_screen.dart сразу после «Внешних папок».
//
// Блок растёт по мере ввода до 5 строк; расширения — по одному на строку
// или через «;», строка с «-» в начале — комментарий (см.
// core/external/external_open_settings.dart). Справа — короткие
// подсказки, как это писать. Журнала отмены нет: настройка вида.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/external_open_settings.dart' show externalOpenSettingsProvider;
import 'appearance.dart';
import 'common_controls.dart';

class ExternalOpenSettingsSection extends ConsumerStatefulWidget {
  const ExternalOpenSettingsSection({super.key});

  @override
  ConsumerState<ExternalOpenSettingsSection> createState() =>
      _ExternalOpenSettingsSectionState();
}

class _ExternalOpenSettingsSectionState
    extends ConsumerState<ExternalOpenSettingsSection> {
  final TextEditingController _ctrl = TextEditingController();

  /// Текст из настроек подставляется один раз: дальше источник правды —
  /// сам контроллер (каждое изменение сразу уходит в настройку).
  bool _inited = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(externalOpenSettingsProvider);
    if (!_inited) {
      _inited = true;
      _ctrl.text = settings.text;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: Text(
            'Файлы этих расширений открываются программой, назначенной в '
            'системе по умолчанию, — даже если у файла есть встроенный '
            'просмотр. Остальные расширения внешней программой не '
            'открываются.',
            style: TextStyle(
              fontSize: AppAppearance.previewFontSize,
              color: AppAppearance.textSecondary,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 1, 12, 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _ctrl,
                  // Растёт по вводу до 5 строк; дальше — прокрутка внутри.
                  minLines: 1,
                  maxLines: 5,
                  keyboardType: TextInputType.multiline,
                  style: const TextStyle(
                    fontSize: AppAppearance.titleFontSize,
                    color: AppAppearance.textPrimary,
                  ),
                  decoration: thinFieldDecoration().copyWith(
                    hintText: '.docx; .pdf',
                    hintStyle: const TextStyle(
                      fontSize: AppAppearance.previewFontSize,
                      color: AppAppearance.textSecondary,
                    ),
                  ),
                  onChanged: (value) => ref
                      .read(externalOpenSettingsProvider.notifier)
                      .setText(value),
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(flex: 2, child: _FormatHints()),
            ],
          ),
        ),
      ],
    );
  }
}

/// Подсказки формата — рядом с блоком, чтобы не гадать, что писать.
class _FormatHints extends StatelessWidget {
  const _FormatHints();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _HintLine('Каждое расширение — с новой строки или через «;».'),
        SizedBox(height: 2),
        _HintLine(
          'Строка, начинающаяся с «-», — комментарий: её расширения не '
          'учитываются.',
        ),
        SizedBox(height: 2),
        _HintLine('Например: .docx; .pdf'),
      ],
    );
  }
}

class _HintLine extends StatelessWidget {
  const _HintLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: AppAppearance.previewFontSize,
        color: AppAppearance.textSecondary,
      ),
    );
  }
}
