import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../hub/services/app_l10n.dart';
import '../../hub/theme/hub_theme.dart';
import '../../hub/widgets/game_shell.dart';
import '../../hub_sdk/hub_sdk.dart';
import 'top_racer_engine.dart';

class TopRacerScreen extends StatefulWidget {
  const TopRacerScreen({super.key, required this.host});

  final GameHostBridge host;

  @override
  State<TopRacerScreen> createState() => _TopRacerScreenState();
}

class _TopRacerScreenState extends State<TopRacerScreen>
    with SingleTickerProviderStateMixin {
  final TopRacerEngine _engine = TopRacerEngine();
  late final Ticker _ticker;
  final FocusNode _focusNode = FocusNode();
  Duration _lastElapsed = Duration.zero;

  bool _isPaused = false;
  bool _isNewBest = false;
  bool _scoreSubmitted = false;
  bool _leftPressed = false;
  bool _rightPressed = false;

  @override
  void initState() {
    super.initState();
    final saved = widget.host.loadGameState();
    if (saved != null) {
      _engine.loadFromJson(saved);
    }
    _ticker = createTicker(_onTick)..start();
  }

  void _startRace() {
    widget.host.playSfx(GameSfx.combo);
    widget.host.triggerHaptic(GameHaptic.medium);
    widget.host.recordSessionStarted();
    setState(() {
      _engine.resetRace(startImmediately: true);
      _isPaused = false;
      _isNewBest = false;
      _scoreSubmitted = false;
      _leftPressed = false;
      _rightPressed = false;
    });
  }

  void _selectCircuit(int idx) {
    widget.host.playSfx(GameSfx.tap);
    widget.host.triggerHaptic(GameHaptic.selection);
    setState(() {
      _engine.selectCircuit(idx);
      _isPaused = false;
      _isNewBest = false;
      _scoreSubmitted = false;
    });
    widget.host.saveGameState(_engine.toJson());
  }

  void _syncSteer() {
    if (_leftPressed && !_rightPressed) {
      _engine.steerInput = -1.0;
    } else if (_rightPressed && !_leftPressed) {
      _engine.steerInput = 1.0;
    } else {
      _engine.steerInput = 0.0;
    }
  }

  void _onTick(Duration elapsed) {
    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;

    if (_isPaused || !_engine.isStarted || _engine.isFinished) return;

    _syncSteer();
    final events = _engine.step(dt);
    for (final e in events) {
      switch (e) {
        case TopRacerEvent.lapComplete:
          widget.host.playSfx(GameSfx.pickup);
          widget.host.triggerHaptic(GameHaptic.medium);
        case TopRacerEvent.boostActivated:
          widget.host.playSfx(GameSfx.combo);
          widget.host.triggerHaptic(GameHaptic.medium);
        case TopRacerEvent.carBump:
          widget.host.triggerHaptic(GameHaptic.light);
        case TopRacerEvent.raceFinished:
          widget.host.playSfx(GameSfx.achievement);
          widget.host.triggerHaptic(GameHaptic.heavy);
          _onRaceFinished();
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _onRaceFinished() async {
    if (_scoreSubmitted) return;
    _scoreSubmitted = true;
    await widget.host.saveGameState(_engine.toJson());
    final isNew = await widget.host.submitScore(_engine.finalScore);

    if (!widget.host.isStampUnlocked('racer_first_finish')) {
      widget.host.unlockStamp('racer_first_finish');
    }
    if (_engine.finishRank == 1 &&
        !widget.host.isStampUnlocked('racer_podium_win')) {
      widget.host.unlockStamp('racer_podium_win');
    }
    if (_engine.completedCircuits.length >= TopRacerEngine.circuits.length &&
        !widget.host.isStampUnlocked('racer_circuit_master')) {
      widget.host.unlockStamp('racer_circuit_master');
    }

    if (mounted) setState(() => _isNewBest = isNew);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = Color(_engine.circuit.themeColorValue);
    final rankLabel = switch (_engine.playerRank) {
      1 => '1ST',
      2 => '2ND',
      3 => '3RD',
      _ => '4TH',
    };

    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: (event) {
        final isDown = event is KeyDownEvent || event is KeyRepeatEvent;
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
            event.logicalKey == LogicalKeyboardKey.keyA) {
          _leftPressed = isDown;
        } else if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
            event.logicalKey == LogicalKeyboardKey.keyD) {
          _rightPressed = isDown;
        } else if (event.logicalKey == LogicalKeyboardKey.space && isDown) {
          _engine.triggerBoost();
        }
      },
      child: Stack(
        children: [
          // Full-bleed Top-Down Racing Canvas
          Positioned.fill(
            child: CustomPaint(
              painter: _TopRacerPainter(engine: _engine),
              child: const SizedBox.expand(),
            ),
          ),
          // Top HUD Bar
          SafeArea(
            child: Column(
              children: [
                GameHudBar(
                  onPause: () {
                    if (!_engine.isFinished) {
                      widget.host.playSfx(GameSfx.tap);
                      setState(() => _isPaused = !_isPaused);
                    }
                  },
                  leadingTitle: '그랑프리 탑 레이서',
                  centerWidget: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: HubTheme.cabinCard.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: accent.withValues(alpha: 0.65)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'LAP ${_engine.player.lap}/${TopRacerEngine.totalLaps}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: accent,
                                letterSpacing: 0.8,
                              ),
                            ),
                            Text(
                              '${_engine.raceTime.toStringAsFixed(1)}s',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: HubTheme.cream,
                                height: 1.1,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text(
                              'SPEED',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: HubTheme.mist,
                              ),
                            ),
                            Text(
                              '${_engine.playerSpeedKmh} km/h',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w900,
                                color: _engine.player.isBoosting
                                    ? const Color(0xFFFACC15)
                                    : HubTheme.cream,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  trailingWidget: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: HubTheme.cabinCard.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _engine.playerRank == 1
                            ? HubTheme.gold
                            : HubTheme.cabinBorder,
                      ),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'POS',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: HubTheme.mist,
                          ),
                        ),
                        Text(
                          rankLabel,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: _engine.playerRank == 1
                                ? HubTheme.gold
                                : HubTheme.cream,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                // Bottom Racing Controls (Left / Nitro / Right) while racing
                if (_engine.isStarted && !_engine.isFinished && !_isPaused)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: _SteerPadButton(
                            key: const ValueKey('racer_steer_left'),
                            icon: Icons.turn_left_rounded,
                            label: AppL10n.t('좌회전', 'LEFT', 'KALIWA'),
                            pressed: _leftPressed,
                            accent: accent,
                            onPressChanged: (down) {
                              setState(() => _leftPressed = down);
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 3,
                          child: _NitroButton(
                            key: const ValueKey('racer_nitro_btn'),
                            nitro: _engine.player.nitro,
                            isBoosting: _engine.player.isBoosting,
                            onTap: () {
                              setState(() {
                                _engine.triggerBoost();
                              });
                              if (_engine.player.isBoosting) {
                                widget.host.playSfx(GameSfx.combo);
                                widget.host.triggerHaptic(GameHaptic.medium);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 3,
                          child: _SteerPadButton(
                            key: const ValueKey('racer_steer_right'),
                            icon: Icons.turn_right_rounded,
                            label: AppL10n.t('우회전', 'RIGHT', 'KANAN'),
                            pressed: _rightPressed,
                            accent: accent,
                            onPressChanged: (down) {
                              setState(() => _rightPressed = down);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          // Circuit Select & Start Lobby Overlay
          if (!_engine.isStarted && !_engine.isFinished)
            Positioned.fill(
              child: ColoredBox(
                color: HubTheme.cabinBg.withValues(alpha: 0.78),
                child: Center(
                  child: Container(
                    width: 332,
                    margin: const EdgeInsets.symmetric(horizontal: 18),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: HubTheme.cabinCard,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.7),
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.sports_motorsports_rounded,
                          color: accent,
                          size: 44,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AppL10n.t(
                            '그랑프리 탑 레이서',
                            'Grand Prix Top Racer',
                            'Grand Prix Top Racer',
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: HubTheme.cream,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          AppL10n.t(
                            '자동 가속 · 좌/우 스티어링 + 드리프트 니트로로 3랩 우승에 도전하세요!',
                            'Auto-accelerate · Steer left/right & fire Drift Nitro to win 3 laps!',
                            'Awtomatikong takbo · Lumiko at gamitin ang Drift Nitro para manalo ng 3 lap!',
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: HubTheme.mist,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 14),
                        for (int i = 0; i < TopRacerEngine.circuits.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _buildCircuitOption(i),
                          ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            key: const ValueKey('racer_start_btn'),
                            onPressed: _startRace,
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: HubTheme.cabinBg,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.flag_rounded),
                            label: Text(
                              AppL10n.t(
                                '레이스 출발!',
                                'Start Race!',
                                'Simulan ang Karera!',
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          // Pause Overlay
          if (_isPaused && !_engine.isFinished)
            Positioned.fill(
              child: GamePauseOverlay(
                gameTitle: '그랑프리 탑 레이서',
                onResume: () {
                  widget.host.playSfx(GameSfx.tap);
                  setState(() => _isPaused = false);
                },
                onRestart: _startRace,
                onExit: widget.host.exitToHub,
              ),
            ),
          // Race Finish Overlay
          if (_engine.isFinished)
            Positioned.fill(
              child: GameResultOverlay(
                headline: _engine.finishRank == 1
                    ? '🏆 그랑프리 1위 우승!'
                    : '${_engine.finishRank}위로 완주!',
                scoreValue: '${_engine.finalScore}점',
                bestValue: '${widget.host.bestScore}점',
                isNewBest: _isNewBest,
                accentColor: accent,
                stats: [
                  ('서킷', _engine.circuit.koreanName),
                  ('총 기록', '${_engine.raceTime.toStringAsFixed(1)}초'),
                  (
                    '베스트 랩',
                    _engine.bestLapTime > 0
                        ? '${_engine.bestLapTime.toStringAsFixed(1)}초'
                        : '-',
                  ),
                ],
                onRetry: _startRace,
                onExit: widget.host.exitToHub,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCircuitOption(int idx) {
    final spec = TopRacerEngine.circuits[idx];
    final selected = idx == _engine.circuitIndex;
    final cleared = _engine.completedCircuits.contains(spec.id);
    final c = Color(spec.themeColorValue);

    return InkWell(
      key: ValueKey('racer_circuit_$idx'),
      onTap: () => _selectCircuit(idx),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? c.withValues(alpha: 0.18) : HubTheme.cabinSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? c : HubTheme.cabinBorder,
            width: selected ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: c.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                spec.cityCode,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  color: c,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    spec.koreanName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: HubTheme.cream,
                    ),
                  ),
                  Text(
                    spec.difficultyLabel,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: c,
                    ),
                  ),
                ],
              ),
            ),
            if (cleared)
              const Icon(
                Icons.check_circle_rounded,
                color: HubTheme.emerald,
                size: 18,
              ),
          ],
        ),
      ),
    );
  }
}

class _SteerPadButton extends StatelessWidget {
  const _SteerPadButton({
    super.key,
    required this.icon,
    required this.label,
    required this.pressed,
    required this.accent,
    required this.onPressChanged,
  });

  final IconData icon;
  final String label;
  final bool pressed;
  final Color accent;
  final ValueChanged<bool> onPressChanged;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => onPressChanged(true),
      onPointerUp: (_) => onPressChanged(false),
      onPointerCancel: (_) => onPressChanged(false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        height: 70,
        decoration: BoxDecoration(
          color: pressed
              ? accent.withValues(alpha: 0.35)
              : HubTheme.cabinCard.withValues(alpha: 0.86),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: pressed ? accent : HubTheme.cabinBorder,
            width: pressed ? 2.2 : 1.2,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 28,
              color: pressed ? Colors.white : HubTheme.cream,
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: pressed ? Colors.white : HubTheme.mist,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NitroButton extends StatelessWidget {
  const _NitroButton({
    super.key,
    required this.nitro,
    required this.isBoosting,
    required this.onTap,
  });

  final double nitro;
  final bool isBoosting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ready = nitro >= 25.0 || isBoosting;
    final color = isBoosting
        ? const Color(0xFFF97316)
        : (ready ? HubTheme.gold : HubTheme.mist);

    return InkWell(
      onTap: ready ? onTap : null,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: 70,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isBoosting
              ? const Color(0xFFF97316).withValues(alpha: 0.28)
              : HubTheme.cabinCard.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: color.withValues(alpha: ready ? 0.9 : 0.35),
            width: ready ? 2.0 : 1.0,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.local_fire_department_rounded,
                  size: 18,
                  color: color,
                ),
                const SizedBox(width: 3),
                Text(
                  isBoosting ? 'TURBO!' : 'NITRO',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (nitro / 100.0).clamp(0.0, 1.0),
                minHeight: 7,
                backgroundColor: HubTheme.cabinBg,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopRacerPainter extends CustomPainter {
  const _TopRacerPainter({required this.engine});

  final TopRacerEngine engine;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final spec = engine.circuit;

    // 1. Overhead ground/ocean backdrop
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Color(spec.groundColorValue),
    );

    // Camera follows player with gentle forward look-ahead
    final p = engine.player;
    final zoom = (math.min(w, h) / 680.0).clamp(0.55, 1.05);
    final camX = p.x + math.cos(p.angle) * 70.0;
    final camY = p.y + math.sin(p.angle) * 70.0;

    canvas.save();
    canvas.translate(w / 2, h * 0.52);
    canvas.scale(zoom, zoom);
    canvas.translate(-camX, -camY);

    // Subtle world grid/water texture lines
    final gridPaint = Paint()
      ..color = Color(spec.groundAccentColorValue).withValues(alpha: 0.45)
      ..strokeWidth = 2.0;
    for (double gx = -1400; gx <= 1400; gx += 160) {
      canvas.drawLine(Offset(gx, -1100), Offset(gx, 1100), gridPaint);
    }
    for (double gy = -1100; gy <= 1100; gy += 160) {
      canvas.drawLine(Offset(-1400, gy), Offset(1400, gy), gridPaint);
    }

    // 2. Build closed track centerline path
    final trackPath = Path();
    final pts = engine.centerline;
    trackPath.moveTo(pts.first.x, pts.first.y);
    for (int i = 1; i < pts.length; i++) {
      trackPath.lineTo(pts[i].x, pts[i].y);
    }
    trackPath.close();

    // Gravel/curb runoff outer shoulder
    canvas.drawPath(
      trackPath,
      Paint()
        ..color = const Color(0xFFCBD5E1).withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = spec.trackHalfWidth * 2 + 44
        ..strokeJoin = StrokeJoin.round,
    );

    // Alternating red & white apex curb stripes along both borders
    for (int i = 0; i < pts.length; i++) {
      final p1 = pts[i];
      final p2 = pts[(i + 1) % pts.length];
      final n1 = engine.normals[i];
      final n2 = engine.normals[(i + 1) % pts.length];
      final curbColor = i.isEven ? const Color(0xFFEF4444) : Colors.white;
      final curbPaint = Paint()
        ..color = curbColor
        ..strokeWidth = 10.0
        ..strokeCap = StrokeCap.butt;
      final edge = spec.trackHalfWidth + 4.0;
      canvas.drawLine(
        Offset(p1.x + n1.x * edge, p1.y + n1.y * edge),
        Offset(p2.x + n2.x * edge, p2.y + n2.y * edge),
        curbPaint,
      );
      canvas.drawLine(
        Offset(p1.x - n1.x * edge, p1.y - n1.y * edge),
        Offset(p2.x - n2.x * edge, p2.y - n2.y * edge),
        curbPaint,
      );
    }

    // Main dark asphalt road surface
    canvas.drawPath(
      trackPath,
      Paint()
        ..color = const Color(0xFF1E293B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = spec.trackHalfWidth * 2
        ..strokeJoin = StrokeJoin.round,
    );

    // Dashed racing center line
    final dashPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 3.5;
    for (int i = 0; i < pts.length; i += 2) {
      final a = pts[i];
      final b = pts[(i + 1) % pts.length];
      canvas.drawLine(Offset(a.x, a.y), Offset(b.x, b.y), dashPaint);
    }

    // Checkered Start / Finish Line at waypoint 0
    _drawStartFinishLine(canvas, spec.trackHalfWidth);

    // Tire skid marks
    for (final s in engine.skidMarks) {
      canvas.drawLine(
        Offset(s.x1, s.y1),
        Offset(s.x2, s.y2),
        Paint()
          ..color = Colors.black.withValues(alpha: s.alpha)
          ..strokeWidth = 11.0
          ..strokeCap = StrokeCap.round,
      );
    }

    // 3. Draw all 4 top-down Formula cars (AI first, player on top)
    for (int i = engine.cars.length - 1; i >= 0; i--) {
      _drawTopDownCar(canvas, engine.cars[i]);
    }

    canvas.restore();

    // 4. Compact Circuit Mini-Map Radar (top-right below HUD)
    _drawMiniMap(canvas, size);
  }

  void _drawStartFinishLine(Canvas canvas, double halfW) {
    final p0 = engine.centerline[0];
    final p1 = engine.centerline[1];
    final ang = math.atan2(p1.y - p0.y, p1.x - p0.x);
    canvas.save();
    canvas.translate(p0.x, p0.y);
    canvas.rotate(ang);
    const cols = 2;
    const rows = 10;
    final cellH = (halfW * 2) / rows;
    const cellW = 14.0;
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        canvas.drawRect(
          Rect.fromLTWH(
            (c - 1) * cellW,
            -halfW + r * cellH,
            cellW,
            cellH,
          ),
          Paint()
            ..color = (r + c).isEven ? Colors.white : const Color(0xFF0F172A),
        );
      }
    }
    canvas.restore();
  }

  void _drawTopDownCar(Canvas canvas, RacerCar car) {
    canvas.save();
    canvas.translate(car.x, car.y);
    canvas.rotate(car.angle);

    // Drop shadow
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-20, -11, 44, 26),
        const Radius.circular(8),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );

    // Nitro exhaust flame
    if (car.isBoosting) {
      final flamePath = Path()
        ..moveTo(-22, -6)
        ..lineTo(-42, 0)
        ..lineTo(-22, 6)
        ..close();
      canvas.drawPath(flamePath, Paint()..color = const Color(0xFF38BDF8));
      final innerFlame = Path()
        ..moveTo(-22, -3)
        ..lineTo(-34, 0)
        ..lineTo(-22, 3)
        ..close();
      canvas.drawPath(innerFlame, Paint()..color = const Color(0xFFFACC15));
    }

    // 4 black racing slicks
    final tirePaint = Paint()..color = const Color(0xFF0F172A);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-18, -16, 12, 6),
        const Radius.circular(2),
      ),
      tirePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-18, 10, 12, 6),
        const Radius.circular(2),
      ),
      tirePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(8, -15, 11, 5.5),
        const Radius.circular(2),
      ),
      tirePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(8, 9.5, 11, 5.5),
        const Radius.circular(2),
      ),
      tirePaint,
    );

    // Rear wing
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-24, -14, 6, 28),
        const Radius.circular(2),
      ),
      Paint()..color = Color(car.accentColorValue),
    );

    // Sleek Formula chassis body
    final bodyPath = Path()
      ..moveTo(-20, -11)
      ..lineTo(8, -9)
      ..lineTo(25, -4)
      ..lineTo(25, 4)
      ..lineTo(8, 9)
      ..lineTo(-20, 11)
      ..close();
    canvas.drawPath(bodyPath, Paint()..color = Color(car.colorValue));
    canvas.drawPath(
      bodyPath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Center racing stripe
    canvas.drawRect(
      const Rect.fromLTWH(-14, -2.5, 34, 5),
      Paint()..color = Color(car.accentColorValue),
    );

    // Front wing
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(18, -14, 5.5, 28),
        const Radius.circular(2),
      ),
      Paint()..color = Color(car.accentColorValue),
    );

    // Driver cockpit & helmet
    canvas.drawCircle(
      const Offset(-3, 0),
      5.2,
      Paint()..color = const Color(0xFF0F172A),
    );
    canvas.drawCircle(
      const Offset(-2, 0),
      3.8,
      Paint()..color = car.isPlayer ? Colors.white : Color(car.accentColorValue),
    );

    canvas.restore();
  }

  void _drawMiniMap(Canvas canvas, Size size) {
    const mapW = 104.0;
    const mapH = 82.0;
    final left = size.width - mapW - 14;
    const top = 112.0;

    final box = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, mapW, mapH),
      const Radius.circular(14),
    );
    canvas.drawRRect(
      box,
      Paint()..color = HubTheme.cabinBg.withValues(alpha: 0.72),
    );
    canvas.drawRRect(
      box,
      Paint()
        ..color = HubTheme.cabinBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    double minX = double.infinity, maxX = -double.infinity;
    double minY = double.infinity, maxY = -double.infinity;
    for (final pt in engine.centerline) {
      if (pt.x < minX) minX = pt.x;
      if (pt.x > maxX) maxX = pt.x;
      if (pt.y < minY) minY = pt.y;
      if (pt.y > maxY) maxY = pt.y;
    }
    final spanX = math.max(1.0, maxX - minX);
    final spanY = math.max(1.0, maxY - minY);
    final s = math.min((mapW - 18) / spanX, (mapH - 18) / spanY);
    final ox = left + (mapW - spanX * s) / 2 - minX * s;
    final oy = top + (mapH - spanY * s) / 2 - minY * s;

    final path = Path();
    for (int i = 0; i < engine.centerline.length; i++) {
      final pt = engine.centerline[i];
      if (i == 0) {
        path.moveTo(ox + pt.x * s, oy + pt.y * s);
      } else {
        path.lineTo(ox + pt.x * s, oy + pt.y * s);
      }
    }
    path.close();
    canvas.save();
    canvas.clipRRect(box);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0,
    );

    for (int i = engine.cars.length - 1; i >= 0; i--) {
      final c = engine.cars[i];
      canvas.drawCircle(
        Offset(
          (ox + c.x * s).clamp(left + 6, left + mapW - 6),
          (oy + c.y * s).clamp(top + 6, top + mapH - 6),
        ),
        c.isPlayer ? 4.2 : 3.0,
        Paint()..color = c.isPlayer ? HubTheme.gold : Color(c.colorValue),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TopRacerPainter oldDelegate) => true;
}
