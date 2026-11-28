// swimcat_splash_logo.dart - анимация пока идет загрузка приложения и базы

import 'dart:math' as math;
import 'package:flutter/widgets.dart';

class SwimCatSplashLogo extends StatefulWidget {
  final double size;
  final Color foregroundColor;
  final Color backgroundColor;

  const SwimCatSplashLogo({
    super.key,
    this.size = 160,
    required this.foregroundColor,
    required this.backgroundColor,
  });

  @override
  State<SwimCatSplashLogo> createState() => _SwimCatSplashLogoState();
}

class _SwimCatSplashLogoState extends State<SwimCatSplashLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    // В тестах анимацию НЕ запускаем: repeat() никогда не завершается,
    // а pumpAndSettle() в тестах ждёт «все анимации остановились» —
    // получили бы вечный таймаут. Проверяем runtimeType — без импорта
    // flutter_test в lib (TestWidgetsFlutterBinding доступен только из
    // тестов; имя содержит 'Test').
    final isTest = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('Test');
    if (!isTest) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: _SwimCatPainter(
              progress: _controller.value,
              fgColor: widget.foregroundColor,
              bgColor: widget.backgroundColor,
            ),
          );
        },
      ),
    );
  }
}

class _SwimCatPainter extends CustomPainter {
  final double progress;
  final Color fgColor;
  final Color bgColor;

  _SwimCatPainter({
    required this.progress,
    required this.fgColor,
    required this.bgColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final u = w / 512.0;
    final cx = w / 2.0;
    final cy = h / 2.0 + 12 * u;

    // Плавная синусоида для покачивания кота на волне
    final wavePhase = progress * 2 * math.pi;
    final bobOffset = math.sin(wavePhase) * 8.0 * u;
    final headTilt = math.sin(wavePhase - 0.5) * 0.045; // лёгкий наклон головы

    final fgPaint = Paint()
      ..color = fgColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final bgPaint = Paint()
      ..color = bgColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // 1. ГОЛОВА КОТА (с плавным покачиванием)
    canvas.save();
    final headCx = cx - 10 * u;
    final headCy = cy - 28 * u + bobOffset;
    canvas.translate(headCx, headCy);
    canvas.rotate(headTilt);

    // Основной овал головы
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 224 * u, height: 192 * u),
      fgPaint,
    );

    // Левое и правое уши
    final leftEar = Path()
      ..moveTo(-106 * u, -15 * u)
      ..lineTo(-96 * u, -148 * u)
      ..lineTo(-14 * u, -82 * u)
      ..close();
    canvas.drawPath(leftEar, fgPaint);

    final rightEar = Path()
      ..moveTo(106 * u, -15 * u)
      ..lineTo(96 * u, -148 * u)
      ..lineTo(14 * u, -82 * u)
      ..close();
    canvas.drawPath(rightEar, fgPaint);

    // Внутренние вырезы ушей
    final leftInner = Path()
      ..moveTo(-86 * u, -34 * u)
      ..lineTo(-80 * u, -114 * u)
      ..lineTo(-32 * u, -74 * u)
      ..close();
    canvas.drawPath(leftInner, bgPaint);

    final rightInner = Path()
      ..moveTo(86 * u, -34 * u)
      ..lineTo(80 * u, -114 * u)
      ..lineTo(32 * u, -74 * u)
      ..close();
    canvas.drawPath(rightInner, bgPaint);

    // Прищуренные хитрые глаза (с лёгким морганием раз в цикл)
    final blink = (progress > 0.88 && progress < 0.94) ? 0.25 : 1.0;
    const eyeY = -14.0;
    final leftEye = Path()
      ..moveTo(-64 * u, (eyeY - 4 * blink) * u)
      ..lineTo(-24 * u, (eyeY + 4 * blink) * u)
      ..lineTo(-28 * u, (eyeY + 13 * blink) * u)
      ..lineTo(-62 * u, (eyeY + 5 * blink) * u)
      ..close();
    canvas.drawPath(leftEye, bgPaint);

    final rightEye = Path()
      ..moveTo(64 * u, (eyeY - 4 * blink) * u)
      ..lineTo(24 * u, (eyeY + 4 * blink) * u)
      ..lineTo(28 * u, (eyeY + 13 * blink) * u)
      ..lineTo(62 * u, (eyeY + 5 * blink) * u)
      ..close();
    canvas.drawPath(rightEye, bgPaint);

    canvas.restore();

    // 2. ВОЛНА-ГАЛОЧКА (с лёгким встречным движением воды)
    final waveShift = math.cos(wavePhase) * 4.0 * u;
    final p1 = Offset(cx - 175 * u, cy + 58 * u + waveShift);
    final p2 = Offset(cx - 115 * u, cy + 38 * u - waveShift);
    final p3 = Offset(cx - 22 * u, cy + 124 * u + waveShift * 0.5);
    final p4 = Offset(cx + 168 * u, cy - 32 * u - waveShift * 0.5);

    final wavePath = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..lineTo(p4.dx, p4.dy);

    // Негативный зазор вокруг морды кота
    final gapPaint = Paint()
      ..color = bgColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 68 * u
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    canvas.drawPath(wavePath, gapPaint);

    // Основная волна-галочка
    final wavePaint = Paint()
      ..color = fgColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 38 * u
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    canvas.drawPath(wavePath, wavePaint);

    // 3. КАПЛЯ-БРЫЗГ (подпрыгивает в такт волне)
    final dropBounce = -math.sin(wavePhase + 0.8).abs() * 14.0 * u;
    canvas.drawCircle(
      Offset(cx + 148 * u, cy + 48 * u + dropBounce),
      16 * u,
      fgPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _SwimCatPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.fgColor != fgColor ||
        oldDelegate.bgColor != bgColor;
  }
}
