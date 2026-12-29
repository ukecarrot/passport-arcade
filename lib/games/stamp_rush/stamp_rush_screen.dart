import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';

import '../../hub/services/app_l10n.dart';
import '../../hub/theme/hub_theme.dart';
import '../../hub/widgets/game_shell.dart';
import '../../hub_sdk/hub_sdk.dart';
import 'stamp_rush_engine.dart';

class StampRushScreen extends StatefulWidget {
  const StampRushScreen({super.key, required this.host});

  final GameHostBridge host;

  @override
  State<StampRushScreen> createState() => _StampRushScreenState();
}

class _StampRushScreenState extends State<StampRushScreen>
    with SingleTickerProviderStateMixin {
  final StampRushEngine _engine = StampRushEngine();
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;

  bool _isPaused = false;
  bool _isNewBest = false;
  bool _scoreSubmitted = false;

  double _dragOffsetX = 0.0;
  String? _stampFlashLabel;
  Color _stampFlashColor = HubTheme.emerald;
  String? _feedbackToast;
  bool _feedbackPositive = true;
  Timer? _feedbackTimer;

  bool _ruleAlertActive = false;
  int _ruleChangeEpoch = 0;
  Timer? _ruleAlertTimer;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _startNewRun() {
    widget.host.playSfx(GameSfx.tap);
    widget.host.triggerHaptic(GameHaptic.medium);
    widget.host.recordSessionStarted();
    _ruleAlertTimer?.cancel();
    setState(() {
      _engine.reset(startImmediately: true);
      _isPaused = false;
      _isNewBest = false;
      _scoreSubmitted = false;
      _dragOffsetX = 0.0;
      _stampFlashLabel = null;
      _feedbackToast = null;
      _ruleAlertActive = false;
      _ruleChangeEpoch = 0;
    });
  }

  void _onTick(Duration elapsed) {
    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;

    if (_isPaused || !_engine.isStarted || _engine.isGameOver) return;

    _engine.tick(dt);
    if (_engine.isGameOver) {
      widget.host.playSfx(GameSfx.gameOver);
      widget.host.triggerHaptic(GameHaptic.heavy);
      _submitFinalScore();
    }
    if (mounted) setState(() {});
  }

  Future<void> _submitFinalScore() async {
    if (_scoreSubmitted) return;
    _scoreSubmitted = true;
    final isNew = await widget.host.submitScore(_engine.score);
    if (mounted) setState(() => _isNewBest = isNew);
  }

  void _triggerRuleChangeAlert() {
    _ruleAlertTimer?.cancel();
    _ruleAlertActive = true;
    _ruleChangeEpoch++;
    widget.host.playSfx(GameSfx.combo);
    widget.host.triggerHaptic(GameHaptic.heavy);
    _ruleAlertTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) {
        setState(() => _ruleAlertActive = false);
      }
    });
  }

  void _handleDecision({required bool approved}) {
    if (_isPaused || _engine.isGameOver) return;
    if (!_engine.isStarted) {
      widget.host.recordSessionStarted();
    }

    final outcome = _engine.inspect(approved: approved);
    _feedbackTimer?.cancel();

    if (outcome.correct) {
      widget.host.playSfx(
        outcome.timeBonusAdded > 0 || outcome.ruleChanged
            ? GameSfx.combo
            : GameSfx.stamp,
      );
      widget.host.triggerHaptic(
        outcome.timeBonusAdded > 0 || outcome.ruleChanged
            ? GameHaptic.heavy
            : GameHaptic.medium,
      );
      _stampFlashLabel = approved ? 'APPROVED' : 'HOLD';
      _stampFlashColor = approved ? HubTheme.emerald : HubTheme.coral;
      _feedbackPositive = true;
      _feedbackToast = outcome.ruleChanged
          ? AppL10n.t(
              '🚨 심사 규정 변경! 아래 새 조건을 확인하세요!',
              '🚨 Rule Changed! Check the new rule below!',
              '🚨 Nagbago ang Patakaran! Tingnan sa ibaba!',
            )
          : (outcome.timeBonusAdded > 0
              ? AppL10n.t(
                  '+${outcome.pointsDelta}점  ·  피버 보너스 +${outcome.timeBonusAdded.toInt()}초!',
                  '+${outcome.pointsDelta} pts  ·  Fever +${outcome.timeBonusAdded.toInt()}s!',
                  '+${outcome.pointsDelta} pts  ·  Fever +${outcome.timeBonusAdded.toInt()}s!',
                )
              : '+${outcome.pointsDelta} (${outcome.reasonHint})');
    } else {
      widget.host.playSfx(GameSfx.error);
      widget.host.triggerHaptic(GameHaptic.heavy);
      _stampFlashLabel = 'MISS -3s';
      _stampFlashColor = HubTheme.danger;
      _feedbackPositive = false;
      _feedbackToast = AppL10n.t(
        '오심! (${outcome.reasonHint})  -3초',
        'Miss! (${outcome.reasonHint})  -3s',
        'Mali! (${outcome.reasonHint})  -3s',
      );
    }

    if (outcome.ruleChanged) {
      _triggerRuleChangeAlert();
    }

    // Check Passport Stamps
    if (_engine.correctCount >= 15 &&
        !widget.host.isStampUnlocked('stamp_speed_officer')) {
      widget.host.unlockStamp('stamp_speed_officer');
    }
    if (_engine.maxStreak >= 10 &&
        !widget.host.isStampUnlocked('stamp_perfect_streak')) {
      widget.host.unlockStamp('stamp_perfect_streak');
    }
    if (_engine.score >= 1500 &&
        !widget.host.isStampUnlocked('stamp_terminal_chief')) {
      widget.host.unlockStamp('stamp_terminal_chief');
    }

    if (_engine.isGameOver) {
      widget.host.playSfx(GameSfx.gameOver);
      _submitFinalScore();
    }

    setState(() => _dragOffsetX = 0.0);

    _feedbackTimer = Timer(const Duration(milliseconds: 520), () {
      if (mounted) {
        setState(() => _stampFlashLabel = null);
      }
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _feedbackTimer?.cancel();
    _ruleAlertTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pass = _engine.currentPass;
    final rule = _engine.currentRule;
    final timeRatio =
        (_engine.timeLeft / StampRushEngine.initialTimeSeconds).clamp(0.0, 1.0);
    final scoreUnit = AppL10n.t('점', ' pts', ' pts');

    return Stack(
      children: [
        // Warm airport terminal desk backdrop
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0E1728), Color(0xFF1A2438), Color(0xFF231C1A)],
            ),
          ),
        ),
        SafeArea(
          child: Column(
            children: [
              // HUD
              GameHudBar(
                onPause: () {
                  if (!_engine.isGameOver) {
                    widget.host.playSfx(GameSfx.tap);
                    setState(() => _isPaused = !_isPaused);
                  }
                },
                leadingTitle: AppL10n.t('스탬프 러시', 'Stamp Rush', 'Stamp Rush'),
                centerWidget: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: HubTheme.cabinCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _engine.isFever
                          ? HubTheme.gold
                          : HubTheme.cabinBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _engine.isFever
                                ? 'FEVER x${_engine.multiplier}'
                                : 'SCORE',
                            style: TextStyle(
                              fontSize: 9,
                              letterSpacing: 1.4,
                              fontWeight: FontWeight.w800,
                              color: _engine.isFever
                                  ? HubTheme.gold
                                  : HubTheme.teal,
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
                            size: 18,
                            color: _engine.timeLeft <= 10
                                ? HubTheme.danger
                                : HubTheme.gold,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${_engine.timeLeft.ceil()}s',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: _engine.timeLeft <= 10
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
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: HubTheme.cabinCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: HubTheme.cabinBorder),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'STREAK',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: HubTheme.mist,
                        ),
                      ),
                      Text(
                        '${_engine.streak}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: HubTheme.teal,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Time progress bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: timeRatio,
                    minHeight: 6,
                    backgroundColor: HubTheme.cabinSurface,
                    color: _engine.timeLeft <= 10
                        ? HubTheme.danger
                        : (_engine.isFever ? HubTheme.gold : HubTheme.teal),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              // Feedback toast slot
              SizedBox(
                height: 26,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Center(
                    child: _feedbackToast != null
                        ? Text(
                            _feedbackToast!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: _ruleAlertActive
                                  ? HubTheme.gold
                                  : (_feedbackPositive
                                      ? HubTheme.emerald
                                      : HubTheme.danger),
                            ),
                          )
                        : Text(
                            AppL10n.t(
                              '보딩패스를 좌/우로 스와이프하거나 아래 도장을 누르세요',
                              'Swipe pass left/right or tap HOLD / PASS below',
                              'I-swipe pakaliwa/pakanan o pindutin ang HOLD / PASS',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: HubTheme.mist,
                            ),
                          ),
                  ),
                ),
              ),
              // Swipeable Boarding Pass Inspection Desk (NOW ON TOP for instant eye scan!)
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: GestureDetector(
                      key: const ValueKey('stamp_boarding_pass_card'),
                      onHorizontalDragUpdate: (details) {
                        if (!_engine.isStarted ||
                            _isPaused ||
                            _engine.isGameOver) {
                          return;
                        }
                        setState(() {
                          _dragOffsetX =
                              (_dragOffsetX + details.delta.dx).clamp(-150, 150);
                        });
                      },
                      onHorizontalDragEnd: (details) {
                        if (!_engine.isStarted ||
                            _isPaused ||
                            _engine.isGameOver) {
                          return;
                        }
                        if (_dragOffsetX > 60) {
                          _handleDecision(approved: true);
                        } else if (_dragOffsetX < -60) {
                          _handleDecision(approved: false);
                        } else {
                          setState(() => _dragOffsetX = 0.0);
                        }
                      },
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Transform.translate(
                            offset: Offset(_dragOffsetX, 0),
                            child: Transform.rotate(
                              angle: _dragOffsetX * 0.0018,
                              child: _BoardingPassDeskCard(
                                pass: pass,
                                dragX: _dragOffsetX,
                              ),
                            ),
                          ),
                          // Rubber Ink Stamp Slam Flash
                          if (_stampFlashLabel != null)
                            IgnorePointer(
                              child: Transform.rotate(
                                angle: -0.18,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 22,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _stampFlashColor
                                        .withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: _stampFlashColor,
                                      width: 3.5,
                                    ),
                                  ),
                                  child: Text(
                                    _stampFlashLabel!,
                                    style: TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 2.0,
                                      color: _stampFlashColor,
                                    ),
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
              const SizedBox(height: 8),
              // Active Gate LED Departure Rule Board (NOW RIGHT BELOW BOARDING PASS & ABOVE STAMP BUTTONS!)
              TweenAnimationBuilder<double>(
                key: ValueKey('stamp_rule_pop_$_ruleChangeEpoch'),
                tween: Tween<double>(
                  begin: _ruleChangeEpoch > 0 ? 1.08 : 1.0,
                  end: 1.0,
                ),
                duration: const Duration(milliseconds: 380),
                curve: Curves.elasticOut,
                builder: (context, scale, child) {
                  return Transform.scale(scale: scale, child: child);
                },
                child: AnimatedContainer(
                  key: const ValueKey('stamp_rule_card'),
                  duration: const Duration(milliseconds: 260),
                  width: double.infinity,
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: _ruleAlertActive
                        ? const Color(0xFF2D1E09)
                        : const Color(0xFF0E182B),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: _ruleAlertActive
                          ? HubTheme.coral
                          : HubTheme.gold.withValues(alpha: 0.85),
                      width: _ruleAlertActive ? 2.8 : 1.8,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (_ruleAlertActive
                                ? HubTheme.coral
                                : HubTheme.gold)
                            .withValues(alpha: _ruleAlertActive ? 0.45 : 0.16),
                        blurRadius: _ruleAlertActive ? 20 : 10,
                        spreadRadius: _ruleAlertActive ? 2 : 0,
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _ruleAlertActive
                                  ? HubTheme.coral
                                  : HubTheme.gold.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _ruleAlertActive
                                      ? Icons.notifications_active_rounded
                                      : Icons.gavel_rounded,
                                  size: 13,
                                  color: _ruleAlertActive
                                      ? Colors.white
                                      : HubTheme.gold,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  _ruleAlertActive
                                      ? AppL10n.t(
                                          'NEW! 심사 규정 변경됨',
                                          'NEW! RULE CHANGED',
                                          'BAGO! NAGBAGO ANG RULE',
                                        )
                                      : AppL10n.t(
                                          '현재 입국심사 조건',
                                          'ACTIVE CUSTOMS RULE',
                                          'KASALUKUYANG PATAKARAN',
                                        ),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.6,
                                    color: _ruleAlertActive
                                        ? Colors.white
                                        : HubTheme.gold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        rule.headline,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w900,
                          color: _ruleAlertActive
                              ? const Color(0xFFFFF7D6)
                              : HubTheme.cream,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        rule.subtext,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _ruleAlertActive
                              ? const Color(0xFFFDE68A)
                              : HubTheme.mist,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              // Dual Rubber Stamp Buttons
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 2, 18, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        key: const ValueKey('stamp_hold_btn'),
                        onPressed: () => _handleDecision(approved: false),
                        style: FilledButton.styleFrom(
                          backgroundColor: HubTheme.coral,
                          foregroundColor: HubTheme.cream,
                          padding: const EdgeInsets.symmetric(vertical: 17),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        icon: const Icon(Icons.block_rounded, size: 22),
                        label: Text(
                          AppL10n.t('보류 (HOLD)', 'HOLD', 'I-HOLD'),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: FilledButton.icon(
                        key: const ValueKey('stamp_approve_btn'),
                        onPressed: () => _handleDecision(approved: true),
                        style: FilledButton.styleFrom(
                          backgroundColor: HubTheme.emerald,
                          foregroundColor: HubTheme.cabinBg,
                          padding: const EdgeInsets.symmetric(vertical: 17),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        icon: const Icon(Icons.verified_rounded, size: 22),
                        label: Text(
                          AppL10n.t('승인 (PASS)', 'PASS', 'APRUBADO'),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // Start Overlay
        if (!_engine.isStarted && !_engine.isGameOver)
          Positioned.fill(
            child: ColoredBox(
              color: HubTheme.cabinBg.withValues(alpha: 0.78),
              child: Center(
                child: Container(
                  width: 300,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: HubTheme.cabinCard,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: HubTheme.teal.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.approval_rounded,
                        color: HubTheme.teal,
                        size: 44,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        AppL10n.t(
                          '입국심사 스탬프 러시',
                          'Stamp Rush Customs',
                          'Stamp Rush Customs',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          color: HubTheme.cream,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppL10n.t(
                          '60초 동안 탑승권 아래 심사 조건에 맞춰 승인/보류를 판별하세요!\n조건이 바뀌면 강조 알림이 반짝입니다.',
                          'Check each boarding pass against the rule card below for 60s!\nWatch for glowing alerts when rules change.',
                          'Suriin ang boarding pass ayon sa patakaran sa ibaba sa loob ng 60s!\nAbangan ang ilaw kapag nagbago ang patakaran.',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: HubTheme.mist,
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          key: const ValueKey('stamp_start_btn'),
                          onPressed: _startNewRun,
                          style: FilledButton.styleFrom(
                            backgroundColor: HubTheme.teal,
                            foregroundColor: HubTheme.cabinBg,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(
                            AppL10n.t(
                              '심사 시작하기',
                              'Start Inspection',
                              'Simulan ang Pagsusuri',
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
                '입국심사 스탬프 러시',
                'Stamp Rush Customs',
                'Stamp Rush Customs',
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
                '심사 교대 완료!',
                'Shift Complete!',
                'Tapos na ang Shift!',
              ),
              scoreValue: '${_engine.score}$scoreUnit',
              bestValue: '${widget.host.bestScore}$scoreUnit',
              isNewBest: _isNewBest,
              accentColor: HubTheme.teal,
              stats: [
                (
                  AppL10n.t('정확 심사', 'Correct', 'Tama'),
                  '${_engine.correctCount}',
                ),
                (
                  AppL10n.t('최대 연속', 'Max Streak', 'Sunod-sunod'),
                  '${_engine.maxStreak}',
                ),
                (
                  AppL10n.t('정확도', 'Accuracy', 'Katumpakan'),
                  _engine.processedCount == 0
                      ? '0%'
                      : '${((_engine.correctCount / _engine.processedCount) * 100).round()}%'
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

class _BoardingPassDeskCard extends StatelessWidget {
  const _BoardingPassDeskCard({
    required this.pass,
    required this.dragX,
  });

  final BoardingPassCard pass;
  final double dragX;

  @override
  Widget build(BuildContext context) {
    final borderTint = dragX > 30
        ? HubTheme.emerald
        : (dragX < -30 ? HubTheme.coral : const Color(0xFFD8CCB8));

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 340),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F1E5),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderTint, width: 2.6),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 22,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top airline strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            color: pass.isVip
                ? const Color(0xFFD49A2A)
                : const Color(0xFF15284A),
            child: Row(
              children: [
                Icon(
                  pass.isVip
                      ? Icons.workspace_premium_rounded
                      : Icons.flight_rounded,
                  color: pass.isVip ? const Color(0xFF1A1405) : HubTheme.gold,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    pass.isVip ? 'VIP GOLD PASS' : 'BOARDING PASS',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.1,
                      color:
                          pass.isVip ? const Color(0xFF1A1405) : HubTheme.cream,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'GATE ${pass.gate}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: pass.isVip ? const Color(0xFF1A1405) : HubTheme.gold,
                  ),
                ),
              ],
            ),
          ),
          // Pass details
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Route ICN -> DEST
                Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'FROM',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF6B7280),
                          ),
                        ),
                        const Text(
                          'ICN',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF111827),
                            height: 1.1,
                          ),
                        ),
                        Text(
                          AppL10n.t('서울/인천', 'Seoul/ICN', 'Seoul/ICN'),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF4B5563),
                          ),
                        ),
                      ],
                    ),
                    const Expanded(
                      child: Column(
                        children: [
                          Icon(
                            Icons.airplanemode_active_rounded,
                            color: Color(0xFF1E3A5F),
                            size: 24,
                          ),
                          Text(
                            '• • • • •',
                            style: TextStyle(
                              color: Color(0xFF9CA3AF),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'TO',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF6B7280),
                          ),
                        ),
                        Text(
                          pass.destination.code,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF0F294A),
                            height: 1.1,
                          ),
                        ),
                        Text(
                          '${pass.destination.displayName} (${pass.destination.flagLabel})',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF374151),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(color: Color(0xFFD6CEC0), height: 24),
                // Passenger & Baggage
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'PASSENGER',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF6B7280),
                            ),
                          ),
                          Text(
                            pass.passengerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF111827),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: pass.baggageKg > 20
                            ? const Color(0xFFFEE2E2)
                            : const Color(0xFFE5EDF7),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.luggage_rounded,
                            size: 16,
                            color: pass.baggageKg > 20
                                ? const Color(0xFFB91C1C)
                                : const Color(0xFF1E3A5F),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${pass.baggageKg}kg',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: pass.baggageKg > 20
                                  ? const Color(0xFFB91C1C)
                                  : const Color(0xFF1E3A5F),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Visa Validity Stamp Box
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: pass.visaValid
                        ? const Color(0xFFDCFCE7)
                        : const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: pass.visaValid
                          ? const Color(0xFF16A34A)
                          : const Color(0xFFDC2626),
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        pass.visaValid
                            ? Icons.verified_user_rounded
                            : Icons.gpp_bad_rounded,
                        size: 20,
                        color: pass.visaValid
                            ? const Color(0xFF15803D)
                            : const Color(0xFFB91C1C),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            pass.visaValid
                                ? AppL10n.t(
                                    'VISA: VALID (유효)',
                                    'VISA: VALID',
                                    'VISA: VALID (BALIDO)',
                                  )
                                : AppL10n.t(
                                    'VISA: EXPIRED (만료)',
                                    'VISA: EXPIRED',
                                    'VISA: EXPIRED (PASO)',
                                  ),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.4,
                              color: pass.visaValid
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFFB91C1C),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
