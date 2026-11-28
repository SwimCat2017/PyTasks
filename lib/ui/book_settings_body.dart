// ─────────────────────────────────────────────────────────────────────────
// book_settings_body.dart — единый набор настроек книги
//
// Одна форма, два места использования:
//   • экран «Настройки → Вид» (settings_screen.dart): под заголовком
//     «Читалка»;
//   • диалог настроек в читалке (reader_screen.dart): содержимое диалога.
//
// Единый вид и единые отступы (согласовано 2026-11-18): строки как у
// _switchTile и _readerFontRow в settings_screen (12/1/12/2).
//
// Заголовки секций НЕ рисуем: вызывающий сам решает, нужен ли ему
// _section('Читалка'). В диалоге заголовок «Настройки чтения» уже
// есть — дублировать не надо.
//
// Данные — ReaderSettingsNotifier (settings, ключи reader.*). Реактивно:
// любое изменение перерисовывает и диалог, и экран, и читалку за ними.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/reader/reader_settings.dart'
    show ReaderOrientation, ReaderSettings;
import '../state/reader_settings.dart' show readerSettingsProvider;
import 'appearance.dart';
import 'common_controls.dart';

class BookSettingsBody extends ConsumerWidget {
  const BookSettingsBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(readerSettingsProvider);
    final notifier = ref.read(readerSettingsProvider.notifier);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Размер шрифта ────────────────────────────────────────────────
        _row(
          title: 'Размер шрифта',
          trailing: CompactDropdown<int>(
            value: settings.fontSize.round(),
            items: AppAppearance.readerFontSizePresets,
            text: (v) => v.toString(),
            onChanged: (v) => notifier.setFontSize(v.toDouble()),
          ),
        ),
        // ── Ориентация экрана при чтении ────────────────────────────────
        // Два чипа: портрет / ландшафт. Фиксация действует только на
        // время чтения (Android), см. ReaderScreen._applyOrientation.
        _row(
          title: 'Ориентация',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final o in ReaderOrientation.values)
                SegmentChip(
                  text: o.label,
                  active: settings.orientation == o,
                  onTap: () => notifier.setOrientation(o),
                ),
            ],
          ),
        ),
        // ── Расстояние между абзацами: слайдер ──────────────────────────
        // Пустой зазор между абзацами; 0 — абзацы вплотную (как раньше).
        // Отступы — как у остальных ползунков (12/0/12/1).
        _label('Расстояние между абзацами', enabled: true),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 1),
          child: Row(
            children: [
              Expanded(
                child: Slider(
                  value: settings.paragraphSpacing,
                  min: AppAppearance.readerParagraphSpacingMin,
                  max: AppAppearance.readerParagraphSpacingMax,
                  divisions: ((AppAppearance.readerParagraphSpacingMax -
                              AppAppearance.readerParagraphSpacingMin) /
                          AppAppearance.readerParagraphSpacingStep)
                      .round(),
                  activeColor: AppAppearance.accent,
                  inactiveColor: AppAppearance.readerSwatchIdleBorder,
                  onChanged: (v) => notifier.setParagraphSpacing(v),
                ),
              ),
              SizedBox(
                width: 44,
                child: Text(
                  '${settings.paragraphSpacing.round()} px',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: AppAppearance.titleFontSize,
                    color: AppAppearance.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        // ── Бионика: свитч ───────────────────────────────────────────────
        // Тап по всей строке (как _switchTile), свитч — только картинка.
        InkWell(
          onTap: () => notifier.setBionicEnabled(!settings.bionicEnabled),
          child: _row(
            title: 'Бионическое чтение',
            trailing: _MiniSwitch(value: settings.bionicEnabled),
          ),
        ),
        // ── Сила бионики: слайдер ────────────────────────────────────────
        // Неактивен при выключенной бионике, но значение сохраняется —
        // вернул свитч, та же сила применится. Отступы вокруг
        // минимальные — как у строк-свитчей (12/1/12/2), согласовано
        // 2026-11-18.
        _label('Сила бионики', enabled: settings.bionicEnabled),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 1),
          child: Row(
            children: [
              Expanded(
                child: Slider(
                  value: settings.bionicFactor.toDouble(),
                  min: AppAppearance.readerBionicFactorMin.toDouble(),
                  max: AppAppearance.readerBionicFactorMax.toDouble(),
                  divisions: (AppAppearance.readerBionicFactorMax -
                          AppAppearance.readerBionicFactorMin) ~/
                      AppAppearance.readerBionicFactorStep,
                  activeColor: AppAppearance.accent,
                  inactiveColor: AppAppearance.readerSwatchIdleBorder,
                  onChanged: settings.bionicEnabled
                      ? (v) => notifier.setBionicFactor(
                            (v / AppAppearance.readerBionicFactorStep)
                                    .round() *
                                AppAppearance.readerBionicFactorStep,
                          )
                      : null,
                ),
              ),
              SizedBox(
                width: 44,
                child: Text(
                  '${settings.bionicFactor}%',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: AppAppearance.titleFontSize,
                    color: settings.bionicEnabled
                        ? AppAppearance.textPrimary
                        : AppAppearance.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
        // ── Цвет фона: свотчи ────────────────────────────────────────────
        _label('Цвет фона', enabled: true),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: Row(
            children: [
              for (final hex in AppAppearance.readerBackgroundPresets)
                Padding(
                  padding: const EdgeInsets.only(
                    right: AppAppearance.readerSwatchGap,
                  ),
                  child: _ColorSwatch(
                    hex: hex,
                    isSelected: settings.backgroundColor.toUpperCase() ==
                        hex.toUpperCase(),
                    onTap: () => notifier.setBackgroundColor(hex),
                  ),
                ),
            ],
          ),
        ),
        // ── Яркость: слайдер ─────────────────────────────────────────────
        // Отступы — как у предыдущего слайдера (12/0/12/1), без воздуха.
        _label('Яркость', enabled: true),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 1),
          child: Row(
            children: [
              Expanded(
                child: Slider(
                  value: settings.brightness.toDouble(),
                  min: AppAppearance.readerBrightnessMin.toDouble(),
                  max: AppAppearance.readerBrightnessMax.toDouble(),
                  divisions: AppAppearance.readerBrightnessMax -
                      AppAppearance.readerBrightnessMin,
                  activeColor: AppAppearance.accent,
                  inactiveColor: AppAppearance.readerSwatchIdleBorder,
                  onChanged: (v) => notifier.setBrightness(v.round()),
                ),
              ),
              SizedBox(
                width: 44,
                child: Text(
                  '${settings.brightness}%',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: AppAppearance.titleFontSize,
                    color: AppAppearance.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Строка с подписью слева и контролом справа (как _switchTile и
  /// _readerFontRow в settings_screen). Отступы — те же (12/1/12/2).
  Widget _row({required String title, required Widget trailing}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 1, 12, 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: AppAppearance.titleFontSize),
            ),
          ),
          trailing,
        ],
      ),
    );
  }

  /// Подпись над слайдером/свотчами — тем же шрифтом, что и в строках.
  /// enabled=false — серый (ползунок бионики при выключенной бионике).
  /// Отступ сверху — 1, как у _switchTile: в секции настроек строки
  /// идут плотно, «воздух» только у заголовков секций (settings_screen).
  Widget _label(String text, {required bool enabled}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 1, 12, 0),
      child: Text(
        text,
        style: TextStyle(
          fontSize: AppAppearance.titleFontSize,
          color: enabled
              ? AppAppearance.textPrimary
              : AppAppearance.textSecondary,
        ),
      ),
    );
  }
}

/// Мини-переключатель — тот же, что в settings_screen (_MiniSwitch).
/// Копия сделана намеренно: settings_screen приватный, а вытащить
/// класс в общий файл — это правка settings_screen, которую ещё надо
/// согласовать. Если в будущем _MiniSwitch переедет в common_controls,
/// эту копию удалим. Сейчас — две идентичные реализации (одна в
/// settings_screen, одна здесь).
class _MiniSwitch extends StatelessWidget {
  const _MiniSwitch({required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    final w = AppAppearance.miniSwitchWidth;
    final h = AppAppearance.miniSwitchHeight;
    final r = AppAppearance.miniSwitchThumb;
    final bw = AppAppearance.miniSwitchBorderWidth;

    return SizedBox(
      width: w,
      height: h,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: value ? AppAppearance.accent : AppAppearance.background,
          border: Border.all(color: AppAppearance.accent, width: bw),
          borderRadius: BorderRadius.circular(h / 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(1),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 120),
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: r * 2,
              height: r * 2,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: value ? AppAppearance.background : AppAppearance.accent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Свотч цвета (тот же, что в диалоге читалки). Переношу сюда, чтобы
/// _ReaderSettingsDialog мог не держать свою копию — диалог теперь
/// использует BookSettingsBody.
class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    required this.hex,
    required this.isSelected,
    required this.onTap,
  });

  final String hex;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = ReaderSettings.parseHexOrNull(hex);
    final fill = color ?? AppAppearance.background;
    return InkWell(
      onTap: onTap,
      borderRadius:
          BorderRadius.circular(AppAppearance.readerSwatchRadius),
      child: Container(
        width: AppAppearance.readerSwatchSize,
        height: AppAppearance.readerSwatchSize,
        decoration: BoxDecoration(
          color: fill,
          border: Border.all(
            color: isSelected
                ? AppAppearance.textPrimary
                : AppAppearance.readerSwatchIdleBorder,
            width: isSelected
                ? AppAppearance.readerSwatchSelectedBorderWidth
                : AppAppearance.readerSwatchIdleBorderWidth,
          ),
          borderRadius:
              BorderRadius.circular(AppAppearance.readerSwatchRadius),
        ),
      ),
    );
  }
}