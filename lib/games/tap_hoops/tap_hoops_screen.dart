import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../hub/services/app_l10n.dart';
import '../../hub/theme/hub_theme.dart';
import '../../hub/widgets/game_shell.dart';
import '../../hub_sdk/hub_sdk.dart';
import 'tap_hoops_engine.dart';

class TapHoopsScreen extends StatefulWidget {
  const TapHoopsScreen({super.key, required this.host});

  final GameHostBridge host;

  @override
  State<TapHoopsScreen> createState() => _TapHoopsScreenState();
}

class _TapHoopsScreenState extends State<TapHoopsScreen>
    with SingleTickerProviderStateMixin {
  final TapHoopsEngine _engine = TapHoopsEngine();
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  bool _isPaused = false;
  bool _isNewBest = false;
  bool _scoreSubmitted = false;

  @override
  void initState() {
    super.initState();
    _engine.reset(startImmediately: false);
    _ticker = createTicker(_onTick)..start();
  }

  void _startNewRun() {
    widget.host.playSfx(GameSfx.tap);
    widget.host.triggerHaptic(GameHaptic.medium);
    widget.host.recordSessionStarted();
    setState(() {
      _engine.reset(startImmediately: true);
      _isPaused = false;
      _isNewBest = false;
      _scoreSubmitted = false;
    });
  }

  void _onTapCourt() {
    if (_isPaused || _engine.isGameOver) return;
    if (!_engine.isStarted) {
      widget.host.recordSessionStarted();
    }
    widget.host.playSfx(GameSfx.tap);
    widget.host.triggerHaptic(GameHaptic.selection);
    setState(() {
      _engine.tapJump();
    });
  }

  void _onTick(Duration elapsed) {
    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;

    if (_isPaused || !_engine.isStarted || _engine.isGameOver) return;

    final events = _engine.step(dt);
    for (final e in events) {
      switch (e) {
        case TapHoopsEvent.rimHit:
          widget.host.playSfx(GameSfx.tap);
          widget.host.triggerHaptic(GameHaptic.light);
        case TapHoopsEvent.scoreNormal:
          widget.host.playSfx(GameSfx.pickup);
          widget.host.triggerHaptic(GameHaptic.medium);
          _checkStamps();
        case TapHoopsEvent.scoreSwish:
          widget.host.playSfx(
            _engine.isOnFire ? GameSfx.combo : GameSfx.clear,
          );
          widget.host.triggerHaptic(GameHaptic.heavy);
          _checkStamps();
        case TapHoopsEvent.gameOver:
          widget.host.playSfx(GameSfx.gameOver);
          widget.host.triggerHaptic(GameHaptic.heavy);
          _submitFinalScore();
      }
    }
    if (mounted) setState(() {});
  }

  void _checkStamps() {
    if (_engine.swishCount >= 1 &&
        !widget.host.isStampUnlocked('hoops_first_swish')) {
      widget.host.unlockStamp('hoops_first_swish');
    }
    if (_engine.maxSwishStreak >= 3 &&
        !widget.host.isStampUnlocked('hoops_on_fire')) {
      widget.host.unlockStamp('hoops_on_fire');
    }
    if (_engine.score >= 30 &&
        !widget.host.isStampUnlocked('hoops_mvp_30')) {
      widget.host.unlockStamp('hoops_mvp_30');
    }
  }

  Future<void> _submitFinalScore() async {
    if (_scoreSubmitted) return;
    _scoreSubmitted = true;
    final isNew = await widget.host.submitScore(_engine.score);
    if (mounted) setState(() => _isNewBest = isNew);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Full-bleed midnight rooftop basketball court canvas
        Positioned.fill(
          child: GestureDetector(
            key: const ValueKey('hoops_court_tap_area'),
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => _onTapCourt(),
            child: CustomPaint(
              painter: _TapHoopsPainter(engine: _engine),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        // Top HUD + Shot Clock Bar
        SafeArea(
          child: Column(
            children: [
              GameHudBar(
                onPause: () {
                  if (!_engine.isGameOver) {
                    widget.host.playSfx(GameSfx.tap);
                    setState(() => _isPaused = !_isPaused);
                  }
                },
                leadingTitle: '스카이 덩크 탭',
                centerWidget: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: HubTheme.cabinCard.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _engine.isOnFire
                          ? const Color(0xFFF97316)
                          : HubTheme.cabinBorder,
                      width: _engine.isOnFire ? 1.8 : 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _engine.isOnFire
                                ? '🔥 ON FIRE x${math.min(4, _engine.swishStreak)}'
                                : 'SCORE',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.0,
                              color: _engine.isOnFire
                                  ? const Color(0xFFF97316)
                                  : HubTheme.gold,
                            ),
                          ),
                          Text(
                            '${_engine.score}',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: HubTheme.cream,
                              height: 1.05,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Icon(
                            Icons.timer_rounded,
                            size: 16,
                            color: _engine.shotClock <= 3.0
                                ? HubTheme.danger
                                : HubTheme.teal,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${_engine.shotClock.toStringAsFixed(1)}s',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: _engine.shotClock <= 3.0
                                  ? HubTheme.danger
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
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: HubTheme.cabinCard.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: HubTheme.cabinBorder),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'BEST',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: HubTheme.mist,
                        ),
                      ),
                      Text(
                        '${math.max(widget.host.bestScore, _engine.score)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: HubTheme.gold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: _engine.shotClockRatio,
                    minHeight: 6,
                    backgroundColor: HubTheme.cabinSurface,
                    color: _engine.shotClock <= 3.0
                        ? HubTheme.danger
                        : (_engine.isOnFire
                            ? const Color(0xFFF97316)
                            : HubTheme.gold),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Start Overlay
        if (!_engine.isStarted && !_engine.isGameOver)
          Positioned.fill(
            child: ColoredBox(
              color: HubTheme.cabinBg.withValues(alpha: 0.62),
              child: Center(
                child: Container(
                  width: 300,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: HubTheme.cabinCard,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: const Color(0xFFF97316).withValues(alpha: 0.7),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.sports_basketball_rounded,
                        color: Color(0xFFF97316),
                        size: 48,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        AppL10n.t(
                          '스카이 덩크 탭',
                          'Sky Dunk Tap',
                          'Sky Dunk Tap',
                        ),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: HubTheme.cream,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppL10n.t(
                          '화면을 탭해 농구공을 튀겨 림에 꽂아 넣으세요!\n림에 닿지 않는 클린샷(SWISH)을 연속 성공하면 불꽃 배율이 발동합니다.',
                          'Tap anywhere to bounce the ball into the hoop!\nChain clean SWISH shots to ignite the fire multiplier.',
                          'Pindutin ang screen para maipasok ang bola sa ring!\nSunod-sunod na SWISH para sa apoy na combo multiplier.',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: HubTheme.mist,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          key: const ValueKey('hoops_start_btn'),
                          onPressed: _startNewRun,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFF97316),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(
                            AppL10n.t(
                              '슛 시작하기',
                              'Start Shooting',
                              'Simulan ang Shoot',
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
        if (_isPaused && !_engine.isGameOver)
          Positioned.fill(
            child: GamePauseOverlay(
              gameTitle: AppL10n.t(
                '스카이 덩크 탭',
                'Sky Dunk Tap',
                'Sky Dunk Tap',
              ),
              onResume: () {
                widget.host.playSfx(GameSfx.tap);
                setState(() => _isPaused = false);
              },
              onRestart: _startNewRun,
              onExit: widget.host.exitToHub,
            ),
          ),
        // Game Over Overlay
        if (_engine.isGameOver)
          Positioned.fill(
            child: GameResultOverlay(
              headline: AppL10n.t(
                '샷클락 버저비터!',
                'Shot Clock Buzzer!',
                'Tapos na ang Oras!',
              ),
              scoreValue: '${_engine.score}${AppL10n.t('점', ' pts', ' pts')}',
              bestValue:
                  '${widget.host.bestScore}${AppL10n.t('점', ' pts', ' pts')}',
              isNewBest: _isNewBest,
              accentColor: const Color(0xFFF97316),
              stats: [
                (AppL10n.t('성공 슛', 'Baskets', 'Pasok'), '${_engine.basketsMade}'),
                (AppL10n.t('클린샷', 'Swish', 'Swish'), '${_engine.swishCount}'),
                (
                  AppL10n.t('최대 불꽃콤보', 'Fire Streak', 'Apoy Combo'),
                  '${_engine.maxSwishStreak}',
                ),
              ],
              onRetry: _startNewRun,
              onExit: widget.host.exitToHub,
            ),
          ),
      ],
    );
  }
}

class _TapHoopsPainter extends CustomPainter {
  const _TapHoopsPainter({required this.engine});

  final TapHoopsEngine engine;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Midnight rooftop dusk sky gradient
    final bgRect = Offset.zero & size;
    canvas.drawRect(
      bgRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF0A1124),
            Color(0xFF15203B),
            Color(0xFF1E2942),
            Color(0xFF141827),
          ],
          stops: [0.0, 0.45, 0.8, 1.0],
        ).createShader(bgRect),
    );

    // Subtle stars
    final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.45);
    for (int i = 0; i < 24; i++) {
      final sx = ((i * 97 + 19) % 100) / 100.0 * w;
      final sy = ((i * 53 + 11) % 45) / 100.0 * h;
      canvas.drawCircle(Offset(sx, sy), i.isEven ? 1.4 : 0.9, starPaint);
    }

    // Subtle city skyline silhouette above the court floor
    final floorPx = TapHoopsEngine.floorY * h;
    final skylinePaint = Paint()..color = const Color(0xFF0D1528);
    final buildingWidths = [0.12, 0.09, 0.14, 0.10, 0.15, 0.11, 0.16, 0.13];
    final buildingHeights = [0.16, 0.24, 0.19, 0.28, 0.15, 0.22, 0.18, 0.25];
    double bx = 0;
    for (int i = 0; i < buildingWidths.length; i++) {
      final bw = buildingWidths[i] * w;
      final bh = buildingHeights[i] * h;
      canvas.drawRect(
        Rect.fromLTWH(bx, floorPx - bh, bw - 3, bh),
        skylinePaint,
      );
      bx += bw;
    }

    // Hardwood / rooftop court floor
    canvas.drawRect(
      Rect.fromLTWH(0, floorPx, w, h - floorPx),
      Paint()..color = const Color(0xFF1C2740),
    );
    canvas.drawLine(
      Offset(0, floorPx),
      Offset(w, floorPx),
      Paint()
        ..color = HubTheme.gold.withValues(alpha: 0.55)
        ..strokeWidth = 2.5,
    );

    // Center court decorative circle arc
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.5),
      w * 0.22,
      Paint()
        ..color = HubTheme.gold.withValues(alpha: 0.06)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // 2. Backboard & Hoop Assembly (back half)
    final hoopY = engine.hoopY * h;
    final leftRimX = engine.leftRimX * w;
    final rightRimX = engine.rightRimX * w;
    final boardX = engine.backboardX * w;
    final boardTop = (engine.hoopY - 0.14) * h;
    final boardBottom = (engine.hoopY + 0.04) * h;

    // Backboard glowing pillar
    final boardRect = Rect.fromLTRB(
      engine.hoopOnRight ? boardX : boardX - 10,
      boardTop,
      engine.hoopOnRight ? boardX + 10 : boardX,
      boardBottom,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(boardRect, const Radius.circular(4)),
      Paint()..color = const Color(0xFFE2E8F0),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(boardRect, const Radius.circular(4)),
      Paint()
        ..color = HubTheme.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Support bracket connecting backboard to rim
    canvas.drawLine(
      Offset(engine.hoopOnRight ? rightRimX : leftRimX, hoopY),
      Offset(boardX, hoopY),
      Paint()
        ..color = const Color(0xFFF97316)
        ..strokeWidth = 5.0,
    );

    // Back rim line
    canvas.drawLine(
      Offset(leftRimX, hoopY),
      Offset(rightRimX, hoopY),
      Paint()
        ..color = const Color(0xFFEA580C)
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round,
    );

    // 3. Motion Trail behind basketball
    for (int i = 0; i < engine.trail.length; i++) {
      final (tx, ty) = engine.trail[i];
      final frac = (i + 1) / engine.trail.length;
      final r = TapHoopsEngine.ballRadius * w * (0.35 + frac * 0.55);
      canvas.drawCircle(
        Offset(tx * w, ty * h),
        r,
        Paint()
          ..color = (engine.isOnFire
                  ? const Color(0xFFF97316)
                  : const Color(0xFFF2B84B))
              .withValues(alpha: frac * (engine.isOnFire ? 0.36 : 0.18)),
      );
    }

    // 4. Basketball
    final ballCenter = Offset(engine.ballX * w, engine.ballY * h);
    final ballR = TapHoopsEngine.ballRadius * w;

    if (engine.isOnFire) {
      canvas.drawCircle(
        ballCenter,
        ballR * 1.42,
        Paint()
          ..color = const Color(0xFFF97316).withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
    }

    // Ball body gradient
    final ballPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.35),
        colors: engine.isOnFire
            ? const [Color(0xFFFEF08A), Color(0xFFF97316), Color(0xFFB91C1C)]
            : const [Color(0xFFFB923C), Color(0xFFEA580C), Color(0xFF9A3412)],
      ).createShader(Rect.fromCircle(center: ballCenter, radius: ballR));
    canvas.drawCircle(ballCenter, ballR, ballPaint);

    // Rotating basketball seams
    canvas.save();
    canvas.translate(ballCenter.dx, ballCenter.dy);
    canvas.rotate(engine.ballAngle);
    final seamPaint = Paint()
      ..color = const Color(0xFF2B1205).withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    canvas.drawLine(Offset(-ballR, 0), Offset(ballR, 0), seamPaint);
    canvas.drawLine(Offset(0, -ballR), Offset(0, ballR), seamPaint);
    canvas.drawArc(
      Rect.fromCircle(center: Offset(-ballR * 0.72, 0), radius: ballR * 0.85),
      -0.8,
      1.6,
      false,
      seamPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset(ballR * 0.72, 0), radius: ballR * 0.85),
      math.pi - 0.8,
      1.6,
      false,
      seamPaint,
    );
    canvas.restore();

    canvas.drawCircle(
      ballCenter,
      ballR,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // 5. Net & Front Rim (drawn in front of ball for crisp swish depth!)
    final netHeight = (rightRimX - leftRimX) * (0.72 + engine.netSwishAnim * 0.16);
    final sway = math.sin(engine.netSwishAnim * math.pi * 3) * 8.0 * engine.netSwishAnim;
    final netPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.84)
      ..strokeWidth = 1.8;
    const strands = 5;
    for (int i = 0; i <= strands; i++) {
      final t = i / strands;
      final topX = leftRimX + (rightRimX - leftRimX) * t;
      final botInset = (rightRimX - leftRimX) * 0.18;
      final botX = (leftRimX + botInset) +
          ((rightRimX - botInset) - (leftRimX + botInset)) * t +
          sway;
      canvas.drawLine(
        Offset(topX, hoopY),
        Offset(botX, hoopY + netHeight),
        netPaint,
      );
    }
    // Cross net diagonals
    canvas.drawLine(
      Offset(leftRimX + 4, hoopY + netHeight * 0.45),
      Offset(rightRimX - 4 + sway * 0.6, hoopY + netHeight * 0.45),
      netPaint,
    );
    canvas.drawLine(
      Offset(leftRimX + (rightRimX - leftRimX) * 0.14, hoopY + netHeight * 0.85),
      Offset(rightRimX - (rightRimX - leftRimX) * 0.14 + sway, hoopY + netHeight * 0.85),
      netPaint,
    );

    // Front bright gold/orange rim bar & pegs
    canvas.drawLine(
      Offset(leftRimX, hoopY),
      Offset(rightRimX, hoopY),
      Paint()
        ..color = const Color(0xFFF97316)
        ..strokeWidth = 6.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(leftRimX, hoopY),
      TapHoopsEngine.rimPegRadius * w * 0.85,
      Paint()..color = HubTheme.gold,
    );
    canvas.drawCircle(
      Offset(rightRimX, hoopY),
      TapHoopsEngine.rimPegRadius * w * 0.85,
      Paint()..color = HubTheme.gold,
    );

    // 6. Particles
    for (final p in engine.particles) {
      final alpha = (p.life / p.maxLife).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(p.x * w, p.y * h),
        p.size * alpha,
        Paint()..color = Color(p.colorValue).withValues(alpha: alpha),
      );
    }

    // 7. Floating Score Popups
    for (final ft in engine.floatingTexts) {
      final alpha = ft.life.clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: ft.text,
          style: TextStyle(
            color: Color(ft.colorValue).withValues(alpha: alpha),
            fontSize: 18,
            fontWeight: FontWeight.w900,
            shadows: const [
              Shadow(color: Colors.black87, blurRadius: 8),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(ft.x * w - tp.width / 2, ft.y * h - tp.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TapHoopsPainter oldDelegate) => true;
}
