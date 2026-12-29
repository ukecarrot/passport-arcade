import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../hub/theme/hub_theme.dart';
import '../../hub/widgets/game_shell.dart';
import '../../hub_sdk/hub_sdk.dart';
import 'sky_glider_engine.dart';
import 'sky_glider_painter.dart';

class SkyGliderScreen extends StatefulWidget {
  const SkyGliderScreen({super.key, required this.host});

  final GameHostBridge host;

  @override
  State<SkyGliderScreen> createState() => _SkyGliderScreenState();
}

class _SkyGliderScreenState extends State<SkyGliderScreen>
    with SingleTickerProviderStateMixin {
  final SkyGliderEngine _engine = SkyGliderEngine();
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;

  bool _isPaused = false;
  bool _isNewBest = false;
  bool _scoreSubmitted = false;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _startNewRun() {
    widget.host.playSfx(GameSfx.tap);
    widget.host.triggerHaptic(GameHaptic.medium);
    widget.host.recordSessionStarted();
    setState(() {
      _engine.reset();
      _isPaused = false;
      _isNewBest = false;
      _scoreSubmitted = false;
    });
  }

  void _onTick(Duration elapsed) {
    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;

    if (_isPaused) return;

    final events = _engine.step(dt);
    for (final e in events) {
      switch (e) {
        case SkyEventKind.milePickup:
          widget.host.playSfx(GameSfx.pickup);
          widget.host.triggerHaptic(GameHaptic.selection);
        case SkyEventKind.powerupPickup:
          widget.host.playSfx(GameSfx.combo);
          widget.host.triggerHaptic(GameHaptic.medium);
        case SkyEventKind.slipstream:
          widget.host.playSfx(GameSfx.combo);
          widget.host.triggerHaptic(GameHaptic.light);
        case SkyEventKind.boostStart:
          widget.host.playSfx(GameSfx.boost);
          widget.host.triggerHaptic(GameHaptic.heavy);
        case SkyEventKind.shieldBreak:
          widget.host.playSfx(GameSfx.error);
          widget.host.triggerHaptic(GameHaptic.heavy);
        case SkyEventKind.cloudSmash:
          widget.host.playSfx(GameSfx.clear);
          widget.host.triggerHaptic(GameHaptic.light);
        case SkyEventKind.crash:
          widget.host.playSfx(GameSfx.gameOver);
          widget.host.triggerHaptic(GameHaptic.heavy);
          _handleGameOver();
      }
    }

    // Check Passport Stamps live during flight
    if (_engine.isStarted && !_engine.isGameOver) {
      if (_engine.altitudeMeters >= 500 &&
          !widget.host.isStampUnlocked('sky_first_flight')) {
        widget.host.unlockStamp('sky_first_flight');
      }
      if (_engine.maxCombo >= 5 &&
          !widget.host.isStampUnlocked('sky_slipstream_ace')) {
        widget.host.unlockStamp('sky_slipstream_ace');
      }
      if (_engine.altitudeMeters >= 2000 &&
          !widget.host.isStampUnlocked('sky_stratosphere')) {
        widget.host.unlockStamp('sky_stratosphere');
      }
    }

    if (mounted) setState(() {});
  }

  Future<void> _handleGameOver() async {
    if (_scoreSubmitted) return;
    _scoreSubmitted = true;
    final isNew = await widget.host.submitScore(_engine.totalScore);
    if (mounted) {
      setState(() => _isNewBest = isNew);
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: (event) {
        if (event is KeyDownEvent || event is KeyRepeatEvent) {
          if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
              event.logicalKey == LogicalKeyboardKey.keyA) {
            if (!_engine.isStarted) _startNewRun();
            _engine.steerByNormalizedDelta(-0.075);
          } else if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
              event.logicalKey == LogicalKeyboardKey.keyD) {
            if (!_engine.isStarted) _startNewRun();
            _engine.steerByNormalizedDelta(0.075);
          }
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.clamp(1.0, 2000.0);
          return Stack(
            children: [
              // Interactive Flight Canvas
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (_) {
                    if (!_engine.isStarted && !_engine.isGameOver) {
                      _startNewRun();
                    }
                  },
                  onPanUpdate: (details) {
                    if (_isPaused || _engine.isGameOver) return;
                    _engine.steerByNormalizedDelta(
                      (details.delta.dx / width) * 1.25,
                    );
                  },
                  onTapDown: (details) {
                    if (_isPaused || _engine.isGameOver) return;
                    if (!_engine.isStarted) {
                      _startNewRun();
                      return;
                    }
                    _engine.steerToNormalizedX(details.localPosition.dx / width);
                  },
                  child: CustomPaint(
                    painter: SkyGliderPainter(engine: _engine),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              // Top HUD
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
                      leadingTitle: '스카이 글라이더',
                      centerWidget: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: HubTheme.cabinCard.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: HubTheme.cabinBorder),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _engine.skyZoneName,
                                  style: const TextStyle(
                                    fontSize: 9,
                                    letterSpacing: 1.4,
                                    fontWeight: FontWeight.w800,
                                    color: HubTheme.gold,
                                  ),
                                ),
                                Text(
                                  '${_engine.totalScore} m',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: HubTheme.cream,
                                    height: 1.1,
                                  ),
                                ),
                              ],
                            ),
                            if (_engine.combo > 1)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: HubTheme.coral,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'x${_engine.combo}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    color: HubTheme.cream,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      trailingWidget: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: HubTheme.cabinCard.withValues(alpha: 0.78),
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
                              '${widget.host.bestScore}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: HubTheme.gold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Jetstream Boost Gauge Bar
                    if (_engine.isStarted && !_engine.isGameOver)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.bolt_rounded,
                              size: 16,
                              color: HubTheme.gold,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: _engine.boostTimer > 0
                                      ? (_engine.boostTimer / 3.0).clamp(0.0, 1.0)
                                      : _engine.boostGauge,
                                  minHeight: 6,
                                  backgroundColor:
                                      HubTheme.cabinBg.withValues(alpha: 0.55),
                                  color: _engine.boostTimer > 0
                                      ? HubTheme.coral
                                      : HubTheme.gold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (_engine.hasShield)
                              const _MiniStatusChip(
                                label: 'SHIELD',
                                color: HubTheme.teal,
                              ),
                            if (_engine.magnetTimer > 0)
                              const Padding(
                                padding: EdgeInsets.only(left: 4),
                                child: _MiniStatusChip(
                                  label: 'MAGNET',
                                  color: Color(0xFFA78BFA),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              // Start Prompt Overlay
              if (!_engine.isStarted && !_engine.isGameOver)
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: false,
                    child: Center(
                      child: Container(
                        width: 296,
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: HubTheme.cabinCard.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: HubTheme.gold.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.flight_takeoff_rounded,
                              color: HubTheme.gold,
                              size: 40,
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              '스카이 글라이더',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: HubTheme.cream,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              '화면을 좌우로 드래그해 먹구름을 피하고\n아슬아슬 스쳐 지나가 슬립스트림 콤보를 쌓으세요!',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.45,
                                color: HubTheme.mist,
                              ),
                            ),
                            const SizedBox(height: 18),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                key: const ValueKey('sky_start_btn'),
                                onPressed: _startNewRun,
                                style: FilledButton.styleFrom(
                                  backgroundColor: HubTheme.coral,
                                  foregroundColor: HubTheme.cream,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: const Text(
                                  '이륙하기',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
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
                    gameTitle: '스카이 글라이더',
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
                    headline: '비행 완료',
                    scoreValue: '${_engine.totalScore} m',
                    bestValue: '${widget.host.bestScore} m',
                    isNewBest: _isNewBest,
                    accentColor: HubTheme.coral,
                    stats: [
                      ('마일리지', '${_engine.milesCollected}'),
                      ('슬립스트림', '${_engine.slipstreamCount}회'),
                      ('최대 콤보', 'x${_engine.maxCombo}'),
                    ],
                    onRetry: _startNewRun,
                    onExit: widget.host.exitToHub,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _MiniStatusChip extends StatelessWidget {
  const _MiniStatusChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color, width: 1),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w900,
          color: color,
        ),
      ),
    );
  }
}
