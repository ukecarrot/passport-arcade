import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'neon_rhythm_engine.dart';

/// 60fps illuminated midnight airport runway Canvas painter for Neon Runway Beat.
class NeonRhythmPainter extends CustomPainter {
  NeonRhythmPainter({required this.engine});

  final NeonRhythmEngine engine;

  static const double judgeLineRatio = 0.83;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final laneW = w / NeonRhythmEngine.laneCount;
    final judgeY = h * judgeLineRatio;

    // 1. Deep starry twilight runway backdrop + subtle beat pulse
    final beatPhase = (engine.songTime / engine.track.secondsPerBeat) % 1.0;
    final beatPulse = math.pow(1.0 - beatPhase, 3.0).toDouble();
    final feverGlow = engine.isMaxFever ? 0.22 : (engine.feverMultiplier - 1) * 0.05;

    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color.lerp(
            const Color(0xFF070C18),
            Color(engine.track.accentColorValue),
            0.08 + beatPulse * 0.06 + feverGlow,
          )!,
          const Color(0xFF0B1325),
          const Color(0xFF10192E),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bgPaint);

    // 2. Lane vertical glow tracks & pressed beam illumination
    for (var i = 0; i < NeonRhythmEngine.laneCount; i++) {
      final left = i * laneW;
      final laneColor = Color(NeonRhythmEngine.laneColors[i]);
      final press = engine.lanePressGlow[i];

      if (press > 0.01) {
        final beamRect = Rect.fromLTWH(left + 2, 0, laneW - 4, judgeY);
        canvas.drawRect(
          beamRect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                laneColor.withValues(alpha: 0.0),
                laneColor.withValues(alpha: 0.28 * press),
              ],
            ).createShader(beamRect),
        );
      }

      // Subtle runway lane dividers
      if (i > 0) {
        canvas.drawLine(
          Offset(left, 0),
          Offset(left, h),
          Paint()
            ..color = const Color(0xFF223354)
            ..strokeWidth = 1.2,
        );
      }
    }

    // 3. Scrolling Beat-Grid Horizontal Measure Lines
    final spb = engine.track.secondsPerBeat;
    final approach = engine.approachSeconds;
    final startBeat = ((engine.songTime - 0.1) / spb).floor();
    final endBeat = ((engine.songTime + approach + 0.1) / spb).ceil();
    for (var b = startBeat; b <= endBeat; b++) {
      if (b < 0) continue;
      final t = b * spb;
      final progress = 1.0 - ((t - engine.songTime) / approach);
      final y = progress * judgeY;
      if (y < 0 || y > judgeY + 20) continue;
      final isMeasure = b % 4 == 0;
      canvas.drawLine(
        Offset(0, y),
        Offset(w, y),
        Paint()
          ..color = (isMeasure ? Colors.white : const Color(0xFF607BA8))
              .withValues(alpha: isMeasure ? 0.22 : 0.08)
          ..strokeWidth = isMeasure ? 1.6 : 0.9,
      );
    }

    // 4. Illuminated Landing-Strip Judgment Line
    canvas.drawRect(
      Rect.fromLTWH(0, judgeY - 12, w, 24),
      Paint()
        ..color = Color(engine.track.accentColorValue)
            .withValues(alpha: 0.10 + beatPulse * 0.12),
    );
    canvas.drawLine(
      Offset(0, judgeY),
      Offset(w, judgeY),
      Paint()
        ..color = const Color(0xFFF6F2E9).withValues(alpha: 0.85)
        ..strokeWidth = 2.6,
    );

    // 5. Target Receptor Pads on the Judgment Line
    for (var i = 0; i < NeonRhythmEngine.laneCount; i++) {
      final cx = (i + 0.5) * laneW;
      final c = Color(NeonRhythmEngine.laneColors[i]);
      final press = engine.lanePressGlow[i];
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, judgeY),
          width: laneW - 14,
          height: 22,
        ),
        const Radius.circular(11),
      );
      canvas.drawRRect(
        rect,
        Paint()..color = c.withValues(alpha: 0.16 + 0.45 * press),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..color = c.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 + press * 1.4,
      );
    }

    // 6. Falling Neon Runway Notes
    for (final note in engine.notes) {
      if (note.judged) continue;
      final dtToHit = note.timeSeconds - engine.songTime;
      if (dtToHit > approach + 0.08 || dtToHit < -0.22) continue;

      final progress = 1.0 - (dtToHit / approach);
      final y = progress * judgeY;
      final cx = (note.lane + 0.5) * laneW;
      final c = Color(NeonRhythmEngine.laneColors[note.lane]);

      final noteW = laneW - 16;
      const noteH = 22.0;

      // Soft neon bloom halo
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, y),
            width: noteW + 6,
            height: noteH + 6,
          ),
          const Radius.circular(12),
        ),
        Paint()..color = c.withValues(alpha: note.isChord ? 0.38 : 0.25),
      );

      // Core glossy note capsule
      final capsule = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, y), width: noteW, height: noteH),
        const Radius.circular(10),
      );
      canvas.drawRRect(capsule, Paint()..color = c);

      // Golden chord ring highlight for simultaneous dual-lane chord notes
      if (note.isChord) {
        canvas.drawRRect(
          capsule,
          Paint()
            ..color = const Color(0xFFFFF3C4)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4,
        );
      }

      // Inner bright core bar
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, y),
            width: noteW * 0.56,
            height: 6,
          ),
          const Radius.circular(3),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );
    }

    // 7. Hit Sparkle Bursts on Judgment Line
    for (final b in engine.bursts) {
      final t = (b.life / 0.36).clamp(0.0, 1.0);
      final cx = (b.lane + 0.5) * laneW;
      final r = (1.0 - t) * 44 + 14;
      canvas.drawCircle(
        Offset(cx, judgeY),
        r,
        Paint()
          ..color = Color(b.colorValue).withValues(alpha: t * 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5 * t,
      );
    }
  }

  @override
  bool shouldRepaint(covariant NeonRhythmPainter oldDelegate) => true;
}
