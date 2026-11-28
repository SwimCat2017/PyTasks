// ─────────────────────────────────────────────────────────────────────────
// media_player_level_overlay.dart — оверлей громкости и яркости плеера
//
// Вид по ТЗ, п. 2.3: сверху белый процент, под ним вертикальная полоса,
// снизу белый значок (динамик — громкость, солнце — яркость). Полоса
// снизу голубая (текущий уровень), сверху серая непрозрачная (запас до
// максимума) — то же прочтение, что у полосы прогресса.
//
// Оверлей сам ничего не решает и ничего не ловит: положение (слева или
// справа), показ и скрытие задаёт видеоэкран. Белый текст и значок идут с
// тенью — иначе на светлом кадре их не видно.
// ─────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/media/media_player_gestures.dart' show mediaLevelPercent;
import '../appearance.dart';

/// Вертикальный индикатор уровня: процент, полоса, значок.
class MediaPlayerLevelOverlay extends StatelessWidget {
  const MediaPlayerLevelOverlay({
    super.key,
    required this.icon,
    required this.level,
  });

  /// Значок действия: динамик или солнце.
  final IconData icon;

  /// Текущий уровень 0..1 (уже прижат к границам вызывающим).
  final double level;

  @override
  Widget build(BuildContext context) {
    final value = level.isFinite ? level.clamp(0.0, 1.0).toDouble() : 0.0;
    final shadows = <Shadow>[
      Shadow(
        color: AppAppearance.mediaOverlayShadow,
        blurRadius: AppAppearance.mediaOverlayShadowBlur,
      ),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${mediaLevelPercent(value)}%',
          style: TextStyle(
            fontSize: AppAppearance.mediaPlayerOverlayPercentFontSize,
            color: AppAppearance.mediaViewerText,
            shadows: shadows,
          ),
        ),
        const SizedBox(height: AppAppearance.mediaPlayerOverlayGap),
        SizedBox(
          width: AppAppearance.mediaPlayerOverlayBarWidth,
          height: AppAppearance.mediaPlayerOverlayBarHeight,
          child: CustomPaint(painter: _LevelBarPainter(level: value)),
        ),
        const SizedBox(height: AppAppearance.mediaPlayerOverlayGap),
        Icon(
          icon,
          size: AppAppearance.mediaPlayerOverlayIconSize,
          color: AppAppearance.mediaViewerIcon,
          shadows: shadows,
        ),
      ],
    );
  }
}

/// Полоса уровня: серая непрозрачная дорожка и голубая заливка снизу.
class _LevelBarPainter extends CustomPainter {
  const _LevelBarPainter({required this.level});

  /// Уровень 0..1.
  final double level;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final outerRadius = Radius.circular(
      math.min(AppAppearance.mediaPlayerOverlayBarRadius, size.width / 2),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, outerRadius),
      Paint()..color = AppAppearance.mediaPlayerOverlayTrack,
    );
    final filled = size.height * level.clamp(0.0, 1.0).toDouble();
    if (filled <= 0) return;
    // Заливка растёт снизу вверх: низ полосы — текущий уровень.
    final fillRect = Rect.fromLTWH(0, size.height - filled, size.width, filled);
    final fillRadius = Radius.circular(
      math.min(
        AppAppearance.mediaPlayerOverlayBarRadius,
        math.min(size.width / 2, filled / 2),
      ),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(fillRect, fillRadius),
      Paint()..color = AppAppearance.mediaPlayerOverlayFill,
    );
  }

  @override
  bool shouldRepaint(covariant _LevelBarPainter oldDelegate) =>
      oldDelegate.level != level;
}
