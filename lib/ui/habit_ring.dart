// ─────────────────────────────────────────────────────────────────────────
// habit_ring.dart — кольцо силы привычки (дуга = сила 0..1)
//
// Чёрное на белом (согласовано: цвет — потом, со схемами). Полный
// круг = сила 1. Размер задаёт хозяин. Тап по кольцу ничего не делает
// (согласовано).
// ─────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'appearance.dart';

class HabitRing extends StatelessWidget {
  const HabitRing({super.key, required this.strength, required this.size});

  final double strength; // 0..1
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(strength: strength.clamp(0.0, 1.0)),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.strength});

  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2 - 1;
    const stroke = 2.0;

    // Фон: тонкое серое кольцо — видно, что здесь кольцо.
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AppAppearance.textSecondary;
    canvas.drawCircle(center, radius, bg);

    if (strength <= 0) return;

    // Дуга силы: от 12 часов по часовой.
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = AppAppearance.textPrimary;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * strength, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.strength != strength;
}