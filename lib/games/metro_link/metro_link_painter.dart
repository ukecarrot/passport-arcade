import 'package:material_ui/material_ui.dart';

import 'metro_link_engine.dart';

/// Crisp dark-blueprint subway map CustomPainter for Metro Link.
class MetroLinkPainter extends CustomPainter {
  MetroLinkPainter({required this.engine});

  final MetroLinkEngine engine;

  @override
  void paint(Canvas canvas, Size size) {
    final n = engine.stage.gridSize;
    final cellSize = size.width / n;

    // 1. Subtle blueprint tile backgrounds & colored path glow fill
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final rect = Rect.fromLTWH(
          c * cellSize + 2,
          r * cellSize + 2,
          cellSize - 4,
          cellSize - 4,
        );
        final owner = engine.pathOwnerAt(MetroCell(r, c));
        Color bg = const Color(0xFF10192C);
        if (owner != null) {
          final spec = engine.stage.lines.firstWhere((l) => l.lineId == owner);
          bg = Color(spec.colorValue).withValues(alpha: 0.16);
        }
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(8)),
          Paint()..color = bg,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(8)),
          Paint()
            ..color = const Color(0xFF233558)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
      }
    }

    // 2. Subway Track Pipes
    for (final spec in engine.stage.lines) {
      final pathCells = engine.paths[spec.lineId];
      if (pathCells == null || pathCells.length < 2) continue;
      final color = Color(spec.colorValue);
      final path = Path();
      for (var i = 0; i < pathCells.length; i++) {
        final center = _cellCenter(pathCells[i], cellSize);
        if (i == 0) {
          path.moveTo(center.dx, center.dy);
        } else {
          path.lineTo(center.dx, center.dy);
        }
      }
      // Outer subtle glow
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = cellSize * 0.42
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      // Core track pipe
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = cellSize * 0.28
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      // Inner highlight rail
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = cellSize * 0.06
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // 3. Terminal Stations with Line Numbers
    for (final spec in engine.stage.lines) {
      final color = Color(spec.colorValue);
      final isDone = engine.isLineConnected(spec.lineId);
      final isActive = engine.activeDragLineId == spec.lineId;
      for (final station in [spec.start, spec.end]) {
        final center = _cellCenter(station, cellSize);
        final r = cellSize * 0.34;

        if (isActive || isDone) {
          canvas.drawCircle(
            center,
            r * 1.24,
            Paint()..color = color.withValues(alpha: isActive ? 0.35 : 0.22),
          );
        }
        canvas.drawCircle(center, r, Paint()..color = color);
        canvas.drawCircle(
          center,
          r * 0.82,
          Paint()
            ..color = const Color(0xFFF6F2E9)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );

        final tp = TextPainter(
          text: TextSpan(
            text: spec.label,
            style: TextStyle(
              color: const Color(0xFF0A1120),
              fontSize: cellSize * 0.28,
              fontWeight: FontWeight.w900,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
      }
    }
  }

  Offset _cellCenter(MetroCell cell, double cellSize) =>
      Offset((cell.c + 0.5) * cellSize, (cell.r + 0.5) * cellSize);

  @override
  bool shouldRepaint(covariant MetroLinkPainter oldDelegate) => true;
}
