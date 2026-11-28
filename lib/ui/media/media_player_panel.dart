// ─────────────────────────────────────────────────────────────────────────
// media_player_panel.dart — общие части панели плеера: время, полоса, кнопки
//
// Панель одинаковая у видеоплеера (media_video_screen.dart, этапы 3–4) и у
// аудиоплеера (media_audio_screen.dart, этап 5), поэтому её части живут
// здесь, а не в одном из экранов: иначе полосы и кнопки двух экранов
// разъехались бы по стилю и поведению.
//
// ПОЛОСА (п. 2.1 ТЗ): просмотренное — голубое непрозрачное, остаток —
// серый полупрозрачный, текущая позиция — голубой кружок. Поддерживает
// клик и перетаскивание; как реагировать на перемотку (показ кадра,
// восстановление воспроизведения), решает экран.
//
// КНОПКА-ЗНАЧОК может нести тень (`withShadow`): у видеоплеера панель без
// плашки, и заблюренная чёрная копия под белым значком держит читаемость
// на любом кадре; у аудио и PDF плашка осталась, тень не нужна.
//
// ПОДПИСЬ ВРЕМЕНИ — «мм:сс» с точностью до секунд, один формат на все
// места панели. Длиннее часа минуты не переполняются в часы: узкая
// колонка времени не должна прыгать.
//
// Все цвета и размеры — из AppAppearance.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../appearance.dart';

/// Подпись времени плеера «мм:сс» (точность до секунд). Минуты не
/// переполняются в часы: слева и справа от полосы должен быть один формат,
/// а «01:30:00» в узкой колонке не помещается.
String mediaPlayerTimeLabel(Duration value) {
  final ms = value.inMilliseconds;
  final total = ms <= 0 ? 0 : ms ~/ 1000;
  final minutes = (total ~/ 60).toString().padLeft(2, '0');
  final seconds = (total % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

/// Доля позиции в длительности (0..1). Длительность ещё нулевая (файл не
/// открыт) — показываем начало.
double mediaPlayerFractionOf(Duration position, Duration duration) {
  final total = duration.inMilliseconds;
  if (total <= 0) return 0;
  final value = position.inMilliseconds / total;
  if (value.isNaN) return 0;
  return value.clamp(0.0, 1.0).toDouble();
}

/// Позиция внутри файла по доле полосы.
Duration mediaPlayerPositionAt(double fraction, Duration duration) {
  final total = duration.inMilliseconds;
  if (total <= 0) return Duration.zero;
  final value = (total * fraction).round();
  return Duration(milliseconds: value < 0 ? 0 : value);
}

/// Кнопка-значок панели плеера: белая, недоступная — приглушённая.
class MediaPlayerIconButton extends StatelessWidget {
  const MediaPlayerIconButton({
    super.key,
    required this.icon,
    required this.iconSize,
    required this.tapSize,
    required this.tooltip,
    required this.onPressed,
    this.withShadow = false,
  });

  final IconData icon;
  final double iconSize;

  /// Зона нажатия: значок не должен быть единственной мишенью для пальца.
  final double tapSize;
  final String tooltip;

  /// null — кнопка недоступна (в начале или в конце плейлиста).
  final VoidCallback? onPressed;

  /// Тень под значком (заблюренная чёрная копия) — для панели без плашки.
  final bool withShadow;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: tapSize,
      height: tapSize,
      child: IconButton(
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
        tooltip: tooltip,
        iconSize: iconSize,
        onPressed: onPressed,
        icon: Icon(
          icon,
          size: iconSize,
          color: onPressed == null
              ? AppAppearance.mediaViewerIconIdle
              : AppAppearance.mediaViewerIcon,
          shadows: withShadow
              ? [
                  Shadow(
                    color: AppAppearance.mediaPlayerIconShadow,
                    blurRadius: AppAppearance.mediaPlayerIconShadowBlur,
                  ),
                ]
              : null,
        ),
      ),
    );
  }
}

/// Полоса прогресса с кликом и перетаскиванием. Пока полоса в руке, её
/// значение рисует экран (доля перетаскивания), а не стрим позиции — иначе
/// кружок «дрожал» бы, догоняя плеер.
class MediaPlayerProgressBar extends StatelessWidget {
  const MediaPlayerProgressBar({
    super.key,
    required this.fraction,
    required this.onStart,
    required this.onChanged,
    required this.onEnd,
  });

  /// Доля 0..1 (уже прижата к границам).
  final double fraction;
  final ValueChanged<double> onStart;
  final ValueChanged<double> onChanged;
  final VoidCallback onEnd;

  /// Доля по координате нажатия: полоса ужата на радиус кружка с боков —
  /// кружок не вылезает за торцы.
  double _fractionAt(double dx, double width) {
    final pad = AppAppearance.mediaPlayerProgressThumbRadius;
    final usable = width - pad * 2;
    if (usable <= 0) return 0;
    return ((dx - pad) / usable).clamp(0.0, 1.0).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) => onStart(
            _fractionAt(details.localPosition.dx, width),
          ),
          // Конец жеста: onTapUp для тапа, dragEnd — для перетаскивания.
          // onTapCancel не обрабатываем: он приходит и при выигрыше
          // горизонтального драга, а обрывать показ кадра на его старте
          // нельзя (видео мигнуло бы «играет»).
          onTapUp: (_) => onEnd(),
          onHorizontalDragStart: (details) => onStart(
            _fractionAt(details.localPosition.dx, width),
          ),
          onHorizontalDragUpdate: (details) => onChanged(
            _fractionAt(details.localPosition.dx, width),
          ),
          onHorizontalDragEnd: (_) => onEnd(),
          onHorizontalDragCancel: onEnd,
          child: SizedBox(
            height: AppAppearance.mediaPlayerProgressHitHeight,
            child: CustomPaint(
              painter: _MediaProgressPainter(fraction: fraction),
            ),
          ),
        );
      },
    );
  }
}

/// Отрисовка полосы: серый полупрозрачный остаток, голубая просмотренная
/// часть, голубой кружок текущей позиции.
class _MediaProgressPainter extends CustomPainter {
  const _MediaProgressPainter({required this.fraction});

  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final barHeight = AppAppearance.mediaPlayerProgressHeight;
    final radius = AppAppearance.mediaPlayerProgressThumbRadius;
    final top = (size.height - barHeight) / 2;
    final barRadius = Radius.circular(barHeight / 2);
    final played = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0);
    final playedWidth = size.width * played;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, top, size.width, barHeight),
        barRadius,
      ),
      Paint()..color = AppAppearance.mediaPlayerProgressTrack,
    );
    if (playedWidth > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, top, playedWidth, barHeight),
          barRadius,
        ),
        Paint()..color = AppAppearance.mediaPlayerProgressPlayed,
      );
    }
    // Кружок позиции не вылезает за торцы полосы.
    final centerX = size.width <= radius * 2
        ? size.width / 2
        : playedWidth.clamp(radius, size.width - radius).toDouble();
    canvas.drawCircle(
      Offset(centerX, size.height / 2),
      radius,
      Paint()..color = AppAppearance.mediaPlayerProgressThumb,
    );
  }

  @override
  bool shouldRepaint(covariant _MediaProgressPainter oldDelegate) =>
      oldDelegate.fraction != fraction;
}
