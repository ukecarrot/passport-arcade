import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import '../services/app_l10n.dart';
import '../theme/hub_theme.dart';

/// Vintage aviation ink-stamp badge shown inside the Travel Passport tab.
class PassportStampBadge extends StatelessWidget {
  const PassportStampBadge({
    super.key,
    required this.stamp,
    required this.unlocked,
    this.unlockedAt,
  });

  final StampDefinition stamp;
  final bool unlocked;
  final DateTime? unlockedAt;

  @override
  Widget build(BuildContext context) {
    final tilt = ((stamp.id.hashCode % 13) - 6) * 0.018;
    final color = unlocked ? stamp.inkColor : HubTheme.mist.withValues(alpha: 0.35);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: unlocked
            ? stamp.inkColor.withValues(alpha: 0.09)
            : HubTheme.cabinSurface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: unlocked
              ? stamp.inkColor.withValues(alpha: 0.45)
              : HubTheme.cabinBorder,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Transform.rotate(
            angle: unlocked ? tilt : 0,
            child: SizedBox(
              width: 72,
              height: 72,
              child: CustomPaint(
                painter: _StampRingPainter(color: color, unlocked: unlocked),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      unlocked ? stamp.icon : Icons.lock_outline_rounded,
                      size: 22,
                      color: color,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      stamp.cityCode,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            AppL10n.stampTitle(stamp),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: unlocked ? HubTheme.cream : HubTheme.mist,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            AppL10n.stampDesc(stamp),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              height: 1.3,
              color: HubTheme.mist.withValues(alpha: unlocked ? 0.9 : 0.65),
            ),
          ),
        ],
      ),
    );
  }
}

class _StampRingPainter extends CustomPainter {
  _StampRingPainter({required this.color, required this.unlocked});

  final Color color;
  final bool unlocked;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.width / 2 - 2;
    final innerR = outerR - 6;

    if (unlocked) {
      final outer = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4;
      final inner = Paint()
        ..color = color.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawCircle(center, outerR, outer);
      canvas.drawCircle(center, innerR, inner);

      // Subtle notch ticks around the stamp rim
      for (var i = 0; i < 16; i++) {
        final angle = i * (2 * math.pi / 16);
        final p1 = Offset(
          center.dx + math.cos(angle) * (innerR + 1),
          center.dy + math.sin(angle) * (innerR + 1),
        );
        final p2 = Offset(
          center.dx + math.cos(angle) * (outerR - 1),
          center.dy + math.sin(angle) * (outerR - 1),
        );
        canvas.drawLine(p1, p2, inner);
      }
    } else {
      final dashed = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      const segments = 14;
      const sweep = (2 * math.pi / segments) * 0.55;
      for (var i = 0; i < segments; i++) {
        final start = i * (2 * math.pi / segments);
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: outerR),
          start,
          sweep,
          false,
          dashed,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _StampRingPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.unlocked != unlocked;
}
