import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'sky_glider_engine.dart';

/// Rich 60fps Canvas painter for Sky Glider with dynamic sky phases,
/// parallax clouds, twinkling stratosphere stars, contrails, and custom-drawn
/// vintage propeller aircraft.
class SkyGliderPainter extends CustomPainter {
  SkyGliderPainter({required this.engine});

  final SkyGliderEngine engine;

  static const _phaseTopColors = [
    Color(0xFF0E1B3A),
    Color(0xFF1A3B6E),
    Color(0xFF1D1E4E),
    Color(0xFF050A18),
  ];

  static const _phaseBottomColors = [
    Color(0xFF3E5278),
    Color(0xFFD68B49),
    Color(0xFFC85B4F),
    Color(0xFF15495C),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();

    // Screen shake on collision / shield shatter
    if (engine.shakeTimer > 0) {
      final mag = engine.shakeTimer * 24;
      final dx = math.sin(engine.elapsedTime * 60) * mag;
      final dy = math.cos(engine.elapsedTime * 53) * mag * 0.6;
      canvas.translate(dx, dy);
    }

    // 1. Dynamic Sky Gradient
    final idx = engine.skyPhaseIndex;
    final nextIdx = (idx + 1) % _phaseTopColors.length;
    final blend = ((engine.skyPhaseProgress - 0.72) / 0.28).clamp(0.0, 1.0);
    final topColor =
        Color.lerp(_phaseTopColors[idx], _phaseTopColors[nextIdx], blend)!;
    final bottomColor = Color.lerp(
      _phaseBottomColors[idx],
      _phaseBottomColors[nextIdx],
      blend,
    )!;

    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [topColor, bottomColor],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, skyPaint);

    // 2. Twinkling stars + Crescent Moon
    _drawCelestials(canvas, size);

    // 3. Background Parallax Clouds
    for (final c in engine.bgClouds) {
      final cx = c.x * size.width;
      final cy = c.y * size.height;
      final r = 28.0 * c.scale;
      final p = Paint()..color = Colors.white.withValues(alpha: c.opacity);
      canvas.drawCircle(Offset(cx, cy), r, p);
      canvas.drawCircle(Offset(cx - r * 0.72, cy + r * 0.22), r * 0.72, p);
      canvas.drawCircle(Offset(cx + r * 0.76, cy + r * 0.20), r * 0.68, p);
    }

    // 4. Jetstream Speed Lines when boosting
    if (engine.boostTimer > 0) {
      final linePaint = Paint()
        ..color = const Color(0xFFF2B84B).withValues(alpha: 0.26)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 14; i++) {
        final lx = ((i * 73.0) % size.width);
        final ly = ((engine.elapsedTime * 900 + i * 110) % (size.height + 100)) -
            60;
        canvas.drawLine(Offset(lx, ly), Offset(lx, ly + 46), linePaint);
      }
    }

    // 5. Pickups (Golden Miles & Powerups)
    for (final p in engine.pickups) {
      _drawPickup(canvas, size, p);
    }

    // 6. Wingtip Contrails
    _drawContrail(canvas, size, engine.contrailLeft);
    _drawContrail(canvas, size, engine.contrailRight);

    // 7. Obstacles (Thunderclouds & Hot-air Balloons)
    for (final obs in engine.obstacles) {
      _drawObstacle(canvas, size, obs);
    }

    // 8. Player Glider Plane
    if (!engine.isGameOver) {
      _drawPlane(canvas, size);
    }

    // 9. Particles
    for (final pt in engine.particles) {
      final alpha = (pt.life / pt.maxLife).clamp(0.0, 1.0);
      final paint = Paint()
        ..color = Color(pt.colorValue).withValues(alpha: alpha);
      canvas.drawCircle(
        Offset(pt.x * size.width, pt.y * size.height),
        pt.size * alpha,
        paint,
      );
    }

    // 10. Floating Score Popups
    for (final ft in engine.floatingTexts) {
      final alpha = (ft.life / 0.9).clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: ft.text,
          style: TextStyle(
            color: Color(ft.colorValue).withValues(alpha: alpha),
            fontSize: 14,
            fontWeight: FontWeight.w900,
            shadows: const [
              Shadow(color: Colors.black54, blurRadius: 4, offset: Offset(0, 1)),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(ft.x * size.width - tp.width / 2, ft.y * size.height),
      );
    }

    canvas.restore();
  }

  void _drawCelestials(Canvas canvas, Size size) {
    // Twinkling stars
    final starPaint = Paint()..color = Colors.white;
    for (var i = 0; i < 24; i++) {
      final sx = ((i * 97 + 23) % 100) / 100.0 * size.width;
      final sy = ((i * 41 + 11) % 55) / 100.0 * size.height;
      final twinkle = 0.2 + 0.5 * (0.5 + 0.5 * math.sin(engine.elapsedTime * 2.5 + i));
      starPaint.color = const Color(0xFFFFF4D6).withValues(alpha: twinkle);
      canvas.drawCircle(Offset(sx, sy), (i % 3 == 0) ? 1.8 : 1.1, starPaint);
    }

    // Warm crescent moon in upper right
    final moonPos = Offset(size.width * 0.82, size.height * 0.16);
    canvas.drawCircle(
      moonPos,
      26,
      Paint()..color = const Color(0xFFFFF0C2).withValues(alpha: 0.14),
    );
    canvas.drawCircle(
      moonPos,
      16,
      Paint()..color = const Color(0xFFFFF3CC).withValues(alpha: 0.82),
    );
    canvas.drawCircle(
      moonPos.translate(6, -4),
      14,
      Paint()..color = _phaseTopColors[engine.skyPhaseIndex].withValues(alpha: 0.92),
    );
  }

  void _drawContrail(
    Canvas canvas,
    Size size,
    List<(double x, double y)> points,
  ) {
    if (points.length < 2) return;
    final isBoost = engine.boostTimer > 0;
    for (var i = 1; i < points.length; i++) {
      final t = i / points.length;
      final p1 = Offset(points[i - 1].$1 * size.width, points[i - 1].$2 * size.height);
      final p2 = Offset(points[i].$1 * size.width, points[i].$2 * size.height);
      final paint = Paint()
        ..color = (isBoost ? const Color(0xFFF2B84B) : Colors.white)
            .withValues(alpha: t * (isBoost ? 0.65 : 0.35))
        ..strokeWidth = (isBoost ? 4.2 : 2.6) * t
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(p1, p2, paint);
    }
  }

  void _drawPickup(Canvas canvas, Size size, SkyPickup p) {
    final pos = Offset(p.x * size.width, p.y * size.height);
    final pulse = 1.0 + 0.1 * math.sin(engine.elapsedTime * 7 + p.y * 10);

    switch (p.kind) {
      case SkyPickupKind.mile:
        canvas.drawCircle(
          pos,
          14 * pulse,
          Paint()..color = const Color(0xFFF2B84B).withValues(alpha: 0.22),
        );
        canvas.drawCircle(
          pos,
          9.5 * pulse,
          Paint()
            ..color = const Color(0xFFFFD166)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.0,
        );
        canvas.drawCircle(
          pos,
          4.0,
          Paint()..color = const Color(0xFFFFF6D6),
        );
      case SkyPickupKind.shield:
        _drawPowerOrb(canvas, pos, const Color(0xFF2EC4B6), 'S', pulse);
      case SkyPickupKind.magnet:
        _drawPowerOrb(canvas, pos, const Color(0xFFA78BFA), 'M', pulse);
      case SkyPickupKind.boost:
        _drawPowerOrb(canvas, pos, const Color(0xFFF06449), '⚡', pulse);
    }
  }

  void _drawPowerOrb(
    Canvas canvas,
    Offset pos,
    Color color,
    String symbol,
    double pulse,
  ) {
    canvas.drawCircle(
      pos,
      20 * pulse,
      Paint()..color = color.withValues(alpha: 0.25),
    );
    canvas.drawCircle(
      pos,
      14.5 * pulse,
      Paint()..color = color,
    );
    canvas.drawCircle(
      pos,
      14.5 * pulse,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: symbol,
        style: const TextStyle(
          color: Color(0xFF0A1120),
          fontSize: 13,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
  }

  void _drawObstacle(Canvas canvas, Size size, SkyObstacle obs) {
    final pos = Offset(obs.x * size.width, obs.y * size.height);
    final r = obs.radius * size.width;

    if (obs.kind == SkyObstacleKind.storm) {
      // Dark thundercloud cluster with subtle lightning spark
      final glow = Paint()..color = const Color(0xFF4C3575).withValues(alpha: 0.32);
      canvas.drawCircle(pos, r * 1.18, glow);

      final darkCloud = Paint()..color = const Color(0xFF232B45);
      final highlight = Paint()..color = const Color(0xFF39466E);
      canvas.drawCircle(pos.translate(-r * 0.52, r * 0.12), r * 0.65, darkCloud);
      canvas.drawCircle(pos.translate(r * 0.54, r * 0.14), r * 0.62, darkCloud);
      canvas.drawCircle(pos.translate(0, -r * 0.12), r * 0.78, highlight);
      canvas.drawCircle(pos, r * 0.68, darkCloud);

      // Pulsing electric warning bolt
      if (((engine.elapsedTime * 5 + obs.seed).floor() % 3) == 0) {
        final bolt = Path()
          ..moveTo(pos.dx + 2, pos.dy - r * 0.22)
          ..lineTo(pos.dx - 6, pos.dy + r * 0.06)
          ..lineTo(pos.dx + 2, pos.dy + r * 0.06)
          ..lineTo(pos.dx - 4, pos.dy + r * 0.36);
        canvas.drawPath(
          bolt,
          Paint()
            ..color = const Color(0xFFFFE066)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }
    } else {
      // Vintage striped Hot-Air Balloon
      final basketPos = pos.translate(0, r * 1.18);
      final ropePaint = Paint()
        ..color = const Color(0xFFD7C2A3)
        ..strokeWidth = 1.4;
      canvas.drawLine(
        pos.translate(-r * 0.35, r * 0.72),
        basketPos.translate(-5, -3),
        ropePaint,
      );
      canvas.drawLine(
        pos.translate(r * 0.35, r * 0.72),
        basketPos.translate(5, -3),
        ropePaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: basketPos, width: 14, height: 10),
          const Radius.circular(3),
        ),
        Paint()..color = const Color(0xFF8C5A3C),
      );

      final envelopeColor = obs.seed.isEven
          ? const Color(0xFFF06449)
          : const Color(0xFF2EC4B6);
      canvas.drawCircle(pos, r * 0.86, Paint()..color = envelopeColor);
      canvas.drawOval(
        Rect.fromCenter(center: pos, width: r * 0.85, height: r * 1.66),
        Paint()..color = const Color(0xFFF6F2E9).withValues(alpha: 0.85),
      );
      canvas.drawOval(
        Rect.fromCenter(center: pos, width: r * 0.38, height: r * 1.66),
        Paint()..color = const Color(0xFFF2B84B),
      );
    }
  }

  void _drawPlane(Canvas canvas, Size size) {
    final pos = Offset(engine.planeX * size.width, SkyGliderEngine.planeY * size.height);
    final blink = engine.invulnTimer > 0 && ((engine.elapsedTime * 16).floor().isEven);
    if (blink) return;

    canvas.save();
    canvas.translate(pos.dx, pos.dy);

    // Active aura rings (Magnet / Shield / Boost)
    if (engine.magnetTimer > 0) {
      canvas.drawCircle(
        Offset.zero,
        38 + math.sin(engine.elapsedTime * 8) * 3,
        Paint()
          ..color = const Color(0xFFA78BFA).withValues(alpha: 0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }
    if (engine.hasShield) {
      canvas.drawCircle(
        Offset.zero,
        32,
        Paint()..color = const Color(0xFF2EC4B6).withValues(alpha: 0.18),
      );
      canvas.drawCircle(
        Offset.zero,
        32,
        Paint()
          ..color = const Color(0xFF2EC4B6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
    }
    if (engine.boostTimer > 0) {
      canvas.drawCircle(
        Offset.zero,
        35,
        Paint()..color = const Color(0xFFF2B84B).withValues(alpha: 0.24),
      );
    }

    canvas.rotate(engine.planeTilt);

    // Subtle drop shadow
    final shadowPaint = Paint()..color = Colors.black.withValues(alpha: 0.26);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(4, 14), width: 42, height: 14),
      shadowPaint,
    );

    // Main swept wings (Coral red + ivory tips)
    final wingPath = Path()
      ..moveTo(0, -10)
      ..lineTo(-27, 6)
      ..lineTo(-24, 12)
      ..lineTo(0, 5)
      ..lineTo(24, 12)
      ..lineTo(27, 6)
      ..close();
    canvas.drawPath(wingPath, Paint()..color = const Color(0xFFF06449));

    // Tail wings
    final tailPath = Path()
      ..moveTo(0, 14)
      ..lineTo(-11, 22)
      ..lineTo(-10, 25)
      ..lineTo(0, 21)
      ..lineTo(10, 25)
      ..lineTo(11, 22)
      ..close();
    canvas.drawPath(tailPath, Paint()..color = const Color(0xFFD94A32));

    // Fuselage body (Ivory cream)
    final bodyPath = Path()
      ..moveTo(0, -24)
      ..quadraticBezierTo(6.5, -8, 5, 16)
      ..lineTo(0, 25)
      ..lineTo(-5, 16)
      ..quadraticBezierTo(-6.5, -8, 0, -24)
      ..close();
    canvas.drawPath(bodyPath, Paint()..color = const Color(0xFFF6F2E9));

    // Cockpit glass
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, -6), width: 6, height: 11),
      Paint()..color = const Color(0xFF1F3B63),
    );

    // Spinning propeller blur
    final propW = 10 + 4 * math.sin(engine.elapsedTime * 50).abs();
    canvas.drawLine(
      Offset(-propW, -25),
      Offset(propW, -25),
      Paint()
        ..color = const Color(0xFFF2B84B).withValues(alpha: 0.85)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SkyGliderPainter oldDelegate) => true;
}
