import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../hub/services/app_l10n.dart';
import '../../hub/theme/hub_theme.dart';
import '../../hub/widgets/game_shell.dart';
import '../../hub_sdk/hub_sdk.dart';
import 'mole_blitz_engine.dart';

class MoleBlitzScreen extends StatefulWidget {
  const MoleBlitzScreen({super.key, required this.host});

  final GameHostBridge host;

  @override
  State<MoleBlitzScreen> createState() => _MoleBlitzScreenState();
}

class _MoleBlitzScreenState extends State<MoleBlitzScreen>
    with SingleTickerProviderStateMixin {
  final MoleBlitzEngine _engine = MoleBlitzEngine();
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  bool _isPaused = false;
  bool _isNewBest = false;
  bool _runEndedHandled = false;

  @override
  void initState() {
    super.initState();
    final saved = widget.host.loadGameState();
    if (saved != null) {
      _engine.loadFromJson(saved);
    }
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _startStage(int stageIndex) {
    widget.host.playSfx(GameSfx.tap);
    widget.host.triggerHaptic(GameHaptic.medium);
    widget.host.recordSessionStarted();
    setState(() {
      _engine.startStage(stageIndex);
      _isPaused = false;
      _isNewBest = false;
      _runEndedHandled = false;
    });
  }

  void _startChallenge() {
    widget.host.playSfx(GameSfx.tap);
    widget.host.triggerHaptic(GameHaptic.medium);
    widget.host.recordSessionStarted();
    setState(() {
      _engine.startChallenge();
      _isPaused = false;
      _isNewBest = false;
      _runEndedHandled = false;
    });
  }

  void _onTick(Duration elapsed) {
    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;

    if (_isPaused || !_engine.isStarted || _engine.isFinished) return;

    final lostHeart = _engine.step(dt);
    if (lostHeart) {
      widget.host.playSfx(GameSfx.error);
      widget.host.triggerHaptic(GameHaptic.heavy);
    }
    if (_engine.isFinished && !_runEndedHandled) {
      _handleRunFinished();
    }
    if (mounted) setState(() {});
  }

  Future<void> _handleRunFinished() async {
    _runEndedHandled = true;
    await widget.host.saveGameState(_engine.toJson());
    final isNew = await widget.host.submitScore(_engine.score);

    if (_engine.mode == MoleGameMode.stage && _engine.stageCleared) {
      widget.host.playSfx(GameSfx.achievement);
      widget.host.triggerHaptic(GameHaptic.heavy);
    } else {
      widget.host.playSfx(GameSfx.gameOver);
      widget.host.triggerHaptic(GameHaptic.heavy);
    }

    // Check Passport Stamps
    if (_engine.clearedStageCount >= 10 &&
        !widget.host.isStampUnlocked('mole_stage_10')) {
      widget.host.unlockStamp('mole_stage_10');
    }
    if (_engine.clearedStageCount >= 50 &&
        !widget.host.isStampUnlocked('mole_stage_50')) {
      widget.host.unlockStamp('mole_stage_50');
    }
    if (_engine.mode == MoleGameMode.challenge &&
        _engine.score >= 500 &&
        !widget.host.isStampUnlocked('mole_challenge_500')) {
      widget.host.unlockStamp('mole_challenge_500');
    }

    if (mounted) {
      setState(() => _isNewBest = isNew);
    }
  }

  void _onHoleTap(int idx) {
    if (_isPaused || !_engine.isStarted || _engine.isFinished) return;
    final event = _engine.tapHole(idx);
    switch (event) {
      case MoleHitEvent.none:
        return;
      case MoleHitEvent.bonkNormal:
        widget.host.playSfx(GameSfx.stamp);
        widget.host.triggerHaptic(GameHaptic.light);
      case MoleHitEvent.bonkGolden:
      case MoleHitEvent.bonkClock:
        widget.host.playSfx(GameSfx.combo);
        widget.host.triggerHaptic(GameHaptic.medium);
      case MoleHitEvent.crackHelmet:
        widget.host.playSfx(GameSfx.tap);
        widget.host.triggerHaptic(GameHaptic.light);
      case MoleHitEvent.bonkHelmet:
        widget.host.playSfx(GameSfx.combo);
        widget.host.triggerHaptic(GameHaptic.medium);
      case MoleHitEvent.hitBomb:
        widget.host.playSfx(GameSfx.error);
        widget.host.triggerHaptic(GameHaptic.heavy);
    }
    if (_engine.isFinished && !_runEndedHandled) {
      _handleRunFinished();
    }
    setState(() {});
  }

  void _openStagePicker() {
    widget.host.playSfx(GameSfx.tap);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: HubTheme.cabinCard,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.48,
          maxChildSize: 0.90,
          expand: false,
          builder: (context, scrollController) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: HubTheme.cabinBorder,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppL10n.t(
                          '두더지 50 스테이지',
                          'Mole Blitz · 50 Stages',
                          'Mole Blitz · 50 Yugto',
                        ),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: HubTheme.cream,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: HubTheme.emerald.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${_engine.clearedStageCount} / 50',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: HubTheme.emerald,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: GridView.builder(
                      controller: scrollController,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 5,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                        childAspectRatio: 0.92,
                      ),
                      itemCount: MoleBlitzEngine.totalStages,
                      itemBuilder: (context, idx) {
                        final spec = MoleBlitzEngine.stageSpec(idx);
                        final stars = _engine.stageStars[idx] ?? 0;
                        final unlocked = idx <= _engine.unlockedStage;
                        final worldColor = Color(spec.worldAccentColor);
                        return InkWell(
                          key: ValueKey('mole_stage_tile_$idx'),
                          onTap: unlocked
                              ? () {
                                  Navigator.of(ctx).pop();
                                  _startStage(idx);
                                }
                              : null,
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            decoration: BoxDecoration(
                              color: unlocked
                                  ? (stars > 0
                                      ? worldColor.withValues(alpha: 0.18)
                                      : HubTheme.cabinSurface)
                                  : HubTheme.cabinBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: unlocked
                                    ? worldColor.withValues(
                                        alpha: stars > 0 ? 0.75 : 0.4,
                                      )
                                    : HubTheme.cabinBorder,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (!unlocked)
                                  const Icon(
                                    Icons.lock_rounded,
                                    size: 16,
                                    color: HubTheme.mist,
                                  )
                                else
                                  Text(
                                    '${idx + 1}',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      color: stars > 0
                                          ? worldColor
                                          : HubTheme.cream,
                                    ),
                                  ),
                                const SizedBox(height: 2),
                                if (unlocked)
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: List<Widget>.generate(
                                      3,
                                      (s) => Icon(
                                        s < stars
                                            ? Icons.star_rounded
                                            : Icons.star_border_rounded,
                                        size: 11,
                                        color: s < stars
                                            ? HubTheme.gold
                                            : HubTheme.mist
                                                .withValues(alpha: 0.4),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final spec = _engine.currentSpec;
    final accent = Color(spec.worldAccentColor);
    final isStage = _engine.mode == MoleGameMode.stage;
    final scoreUnit = AppL10n.t('점', ' pts', ' pts');

    return Stack(
      children: [
        // World-tinted meadow/night backdrop
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFF0B1424),
                Color.lerp(const Color(0xFF132238), accent, 0.14)!,
                const Color(0xFF0F1B14),
              ],
            ),
          ),
        ),
        SafeArea(
          child: Column(
            children: [
              // HUD
              GameHudBar(
                onPause: () {
                  if (_engine.isStarted && !_engine.isFinished) {
                    widget.host.playSfx(GameSfx.tap);
                    setState(() => _isPaused = !_isPaused);
                  } else {
                    widget.host.exitToHub();
                  }
                },
                leadingTitle: AppL10n.t(
                  '두더지 50',
                  'Mole Blitz 50',
                  'Mole Blitz 50',
                ),
                centerWidget: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: HubTheme.cabinCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _engine.isFever ? HubTheme.gold : accent,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isStage
                                  ? 'STAGE ${spec.stageNumber}/50 · ${spec.worldName}'
                                  : '${AppL10n.t('챌린지', 'CHALLENGE', 'CHALLENGE')} · WAVE ${_engine.challengeWave}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                color: accent,
                              ),
                            ),
                            Text(
                              isStage
                                  ? '${_engine.score} / ${spec.targetScore}'
                                  : '${_engine.score}$scoreUnit',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: HubTheme.cream,
                                height: 1.08,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (isStage)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.timer_rounded,
                              size: 16,
                              color: _engine.timeLeft <= 6
                                  ? HubTheme.danger
                                  : HubTheme.gold,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '${_engine.timeLeft.ceil()}s',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: _engine.timeLeft <= 6
                                    ? HubTheme.danger
                                    : HubTheme.cream,
                              ),
                            ),
                          ],
                        )
                      else
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List<Widget>.generate(
                            MoleBlitzEngine.challengeMaxHearts,
                            (i) => Icon(
                              i < _engine.hearts
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 18,
                              color: i < _engine.hearts
                                  ? HubTheme.coral
                                  : HubTheme.mist.withValues(alpha: 0.4),
                            ),
                          ),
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
                    color: HubTheme.cabinCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _engine.isFever
                          ? HubTheme.gold
                          : HubTheme.cabinBorder,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        _engine.isFever ? 'FEVER' : 'COMBO',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          color: _engine.isFever ? HubTheme.gold : HubTheme.mist,
                        ),
                      ),
                      Text(
                        '${_engine.combo}x${_engine.multiplier}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: _engine.isFever ? HubTheme.gold : HubTheme.teal,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Progress Bar (Target Score progress in Stage Mode)
              if (_engine.isStarted && isStage)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: (_engine.score / spec.targetScore).clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: HubTheme.cabinSurface,
                      color: _engine.score >= spec.targetScore
                          ? HubTheme.emerald
                          : HubTheme.gold,
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              // Compact Legend Strip
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _LegendPill('★ +35', const Color(0xFFF2B84B)),
                    const SizedBox(width: 6),
                    _LegendPill('🪖 ×2', const Color(0xFF38BDF8)),
                    const SizedBox(width: 6),
                    _LegendPill(
                      isStage ? '⏰ +3s' : '⏰ +♥',
                      const Color(0xFF34D399),
                    ),
                    const SizedBox(width: 6),
                    _LegendPill('💣 -15', const Color(0xFFEF5350)),
                  ],
                ),
              ),
              // Mole Burrow Grid Field
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: AspectRatio(
                      aspectRatio: spec.cols / spec.rows,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF15291E).withValues(alpha: 0.86),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: _engine.isFever
                                ? HubTheme.gold
                                : accent.withValues(alpha: 0.45),
                            width: _engine.isFever ? 2.4 : 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.45),
                              blurRadius: 20,
                            ),
                          ],
                        ),
                        child: GridView.builder(
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: spec.cols,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                          ),
                          itemCount: _engine.holes.length,
                          itemBuilder: (context, idx) {
                            return _MoleBurrowCell(
                              key: ValueKey('mole_hole_$idx'),
                              hole: _engine.holes[idx],
                              onTap: () => _onHoleTap(idx),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Bottom Quick Switcher Bar
              if (_engine.isStarted && !_engine.isFinished)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton.icon(
                        onPressed: () {
                          setState(() => _isPaused = true);
                          _openStagePicker();
                        },
                        icon: const Icon(
                          Icons.grid_view_rounded,
                          size: 16,
                          color: HubTheme.gold,
                        ),
                        label: Text(
                          AppL10n.t('스테이지 1~50', 'Stages 1-50', 'Yugto 1-50'),
                          style: const TextStyle(
                            color: HubTheme.cream,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Text(
                        '${AppL10n.t('잡은 수', 'Bonks', 'Huli')}: ${_engine.bonksThisRun}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: HubTheme.mist,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        // Start Mode Lobby Overlay
        if (!_engine.isStarted) _buildLobbyOverlay(),
        // Pause Overlay
        if (_isPaused && _engine.isStarted && !_engine.isFinished)
          Positioned.fill(
            child: GamePauseOverlay(
              gameTitle: AppL10n.t(
                '두더지 50 스테이지',
                'Mole Blitz 50',
                'Mole Blitz 50',
              ),
              onResume: () {
                widget.host.playSfx(GameSfx.tap);
                setState(() => _isPaused = false);
              },
              onRestart: () => _engine.mode == MoleGameMode.stage
                  ? _startStage(_engine.currentStageIndex)
                  : _startChallenge(),
              onExit: widget.host.exitToHub,
            ),
          ),
        // Result Overlay (Stage Clear / Stage Retry / Challenge Over)
        if (_engine.isFinished) _buildResultOverlay(),
      ],
    );
  }

  Widget _buildLobbyOverlay() {
    final nextStage = _engine.unlockedStage;
    return Positioned.fill(
      child: ColoredBox(
        color: HubTheme.cabinBg.withValues(alpha: 0.88),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Container(
                width: 344,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: HubTheme.cabinCard,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: HubTheme.emerald.withValues(alpha: 0.65),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.pest_control_rodent_rounded,
                      color: HubTheme.emerald,
                      size: 46,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppL10n.t(
                        '두더지 50 & 챌린지',
                        'Mole Blitz 50',
                        'Mole Blitz 50',
                      ),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: HubTheme.cream,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppL10n.t(
                        '5개 월드 50스테이지 정복 또는 하트 3개 무한 챌린지!',
                        'Conquer 50 stages across 5 worlds or survive Endless Challenge!',
                        'Tapusin ang 50 yugto o subukan ang Endless Challenge!',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: HubTheme.mist,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 18),
                    // 50-Stage Campaign CTA
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const ValueKey('mole_stage_start_btn'),
                        onPressed: () => _startStage(nextStage),
                        style: FilledButton.styleFrom(
                          backgroundColor: HubTheme.emerald,
                          foregroundColor: HubTheme.cabinBg,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.flag_rounded),
                        label: Text(
                          AppL10n.t(
                            '스테이지 ${nextStage + 1} 시작 (${_engine.clearedStageCount}/50)',
                            'Play Stage ${nextStage + 1} (${_engine.clearedStageCount}/50)',
                            'Laro Yugto ${nextStage + 1} (${_engine.clearedStageCount}/50)',
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Stage 1..50 Picker Button
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        key: const ValueKey('mole_stage_picker_btn'),
                        onPressed: _openStagePicker,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: HubTheme.cream,
                          side: const BorderSide(color: HubTheme.cabinBorder),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.grid_view_rounded, size: 18),
                        label: Text(
                          AppL10n.t(
                            '50 스테이지 맵 선택',
                            'Select Stage (1–50)',
                            'Piliin ang Yugto (1–50)',
                          ),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Endless Challenge Mode CTA
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const ValueKey('mole_challenge_start_btn'),
                        onPressed: _startChallenge,
                        style: FilledButton.styleFrom(
                          backgroundColor: HubTheme.coral,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.local_fire_department_rounded),
                        label: Text(
                          AppL10n.t(
                            '무한 챌린지 모드 (최고 ${_engine.bestChallengeScore}점)',
                            'Endless Challenge (Best ${_engine.bestChallengeScore})',
                            'Endless Challenge (Best ${_engine.bestChallengeScore})',
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: widget.host.exitToHub,
                      child: Text(
                        AppL10n.t('허브로 돌아가기', 'Back to Hub', 'Balik sa Hub'),
                        style: const TextStyle(color: HubTheme.mist),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultOverlay() {
    final isStage = _engine.mode == MoleGameMode.stage;
    final hasNextStage =
        isStage && _engine.stageCleared && _engine.currentStageIndex < 49;
    final scoreUnit = AppL10n.t('점', ' pts', ' pts');

    if (isStage) {
      final spec = _engine.currentSpec;
      return Positioned.fill(
        child: ColoredBox(
          color: HubTheme.cabinBg.withValues(alpha: 0.88),
          child: Center(
            child: Container(
              width: 320,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: HubTheme.cabinCard,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: _engine.stageCleared ? HubTheme.gold : HubTheme.coral,
                  width: 1.6,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List<Widget>.generate(
                      3,
                      (i) => Icon(
                        i < _engine.earnedStars
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        size: 36,
                        color: i < _engine.earnedStars
                            ? HubTheme.gold
                            : HubTheme.mist.withValues(alpha: 0.35),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _engine.stageCleared
                        ? AppL10n.t(
                            'STAGE ${spec.stageNumber} 클리어!',
                            'STAGE ${spec.stageNumber} CLEAR!',
                            'TAPOS ANG YUGTO ${spec.stageNumber}!',
                          )
                        : AppL10n.t(
                            'STAGE ${spec.stageNumber} 목표 미달',
                            'STAGE ${spec.stageNumber} FAILED',
                            'KULANG SA PUNTOS',
                          ),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: HubTheme.cream,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_engine.score}$scoreUnit / ${spec.targetScore}$scoreUnit',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: _engine.stageCleared
                          ? HubTheme.emerald
                          : HubTheme.coral,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (hasNextStage) ...[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const ValueKey('mole_next_stage_btn'),
                        onPressed: () =>
                            _startStage(_engine.currentStageIndex + 1),
                        style: FilledButton.styleFrom(
                          backgroundColor: HubTheme.gold,
                          foregroundColor: HubTheme.cabinBg,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.arrow_forward_rounded),
                        label: Text(
                          AppL10n.t(
                            '다음 스테이지 (${spec.stageNumber + 1})',
                            'Next Stage (${spec.stageNumber + 1})',
                            'Susunod (${spec.stageNumber + 1})',
                          ),
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _startStage(_engine.currentStageIndex),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: HubTheme.cream,
                        side: const BorderSide(color: HubTheme.cabinBorder),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.replay_rounded, size: 18),
                      label: Text(
                        AppL10n.t('다시 도전', 'Retry Stage', 'Subukan Ulit'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => setState(() {
                      _engine.isStarted = false;
                      _engine.isFinished = false;
                    }),
                    child: Text(
                      AppL10n.t('모드 선택으로', 'Mode Select', 'Pumili ng Mode'),
                      style: const TextStyle(color: HubTheme.mist),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Positioned.fill(
      child: GameResultOverlay(
        headline: AppL10n.t(
          '챌린지 종료!',
          'Challenge Over!',
          'Tapos na ang Challenge!',
        ),
        scoreValue: '${_engine.score}$scoreUnit',
        bestValue: '${_engine.bestChallengeScore}$scoreUnit',
        isNewBest: _isNewBest,
        accentColor: HubTheme.coral,
        stats: [
          ('WAVE', '${_engine.challengeWave}'),
          (AppL10n.t('잡은 수', 'Bonks', 'Huli'), '${_engine.bonksThisRun}'),
          (AppL10n.t('최대 콤보', 'Max Combo', 'Max Combo'), '${_engine.maxCombo}'),
        ],
        onRetry: _startChallenge,
        onExit: () => setState(() {
          _engine.isStarted = false;
          _engine.isFinished = false;
        }),
      ),
    );
  }
}

class _LegendPill extends StatelessWidget {
  const _LegendPill(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _MoleBurrowCell extends StatelessWidget {
  const _MoleBurrowCell({
    super.key,
    required this.hole,
    required this.onTap,
  });

  final MoleHoleState hole;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pop = hole.popProgress;
    final kind = hole.kind;

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => onTap(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          return Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              // Dirt mound & dark burrow pit
              Positioned(
                bottom: 2,
                left: 4,
                right: 4,
                height: h * 0.42,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A0F14),
                    borderRadius: BorderRadius.all(
                      Radius.elliptical(w * 0.5, h * 0.22),
                    ),
                    border: Border.all(
                      color: const Color(0xFF6B4C35),
                      width: 3,
                    ),
                  ),
                ),
              ),
              // Animated Mole Sprite rising from burrow
              if (kind != null && pop > 0.02)
                Positioned(
                  bottom: h * 0.16,
                  left: w * 0.12,
                  right: w * 0.12,
                  height: h * 0.72 * pop,
                  child: _MoleAvatar(
                    kind: kind,
                    cracked: kind == MoleKind.helmet && hole.hp == 1,
                    bonked: hole.bonked,
                  ),
                ),
              // Front grass rim lip for 3D depth
              Positioned(
                bottom: 0,
                left: 2,
                right: 2,
                height: h * 0.18,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF4A3525), Color(0xFF2D2016)],
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              // Floating hit popup text
              if (hole.popupText != null)
                Positioned(
                  top: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: HubTheme.cabinBg.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      hole.popupText!,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: Color(hole.popupColor),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _MoleAvatar extends StatelessWidget {
  const _MoleAvatar({
    required this.kind,
    required this.cracked,
    required this.bonked,
  });

  final MoleKind kind;
  final bool cracked;
  final bool bonked;

  @override
  Widget build(BuildContext context) {
    final (bodyColor, rimColor, badge) = switch (kind) {
      MoleKind.normal => (
          const Color(0xFF8D5B3C),
          const Color(0xFFD4A373),
          null,
        ),
      MoleKind.golden => (
          const Color(0xFFF59E0B),
          const Color(0xFFFEF08A),
          '👑',
        ),
      MoleKind.helmet => (
          const Color(0xFF64748B),
          const Color(0xFF38BDF8),
          cracked ? '💥' : '🪖',
        ),
      MoleKind.bomb => (
          const Color(0xFF1F2937),
          const Color(0xFFEF5350),
          '💣',
        ),
      MoleKind.clock => (
          const Color(0xFF059669),
          const Color(0xFF6EE7B7),
          '⏰',
        ),
    };

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            bonked ? HubTheme.gold : bodyColor,
            Color.lerp(bodyColor, Colors.black, 0.35)!,
          ],
        ),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(999),
          bottom: Radius.circular(14),
        ),
        border: Border.all(color: rimColor, width: 2.2),
        boxShadow: [
          if (kind == MoleKind.golden || kind == MoleKind.bomb)
            BoxShadow(
              color: rimColor.withValues(alpha: 0.45),
              blurRadius: 10,
            ),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (badge != null)
                Text(badge, style: const TextStyle(fontSize: 15)),
              if (kind != MoleKind.bomb) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      bonked ? '✕' : '●',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      bonked ? '✕' : '●',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Container(
                  width: 14,
                  height: 8,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFCA5A5),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
