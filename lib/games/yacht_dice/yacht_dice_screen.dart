import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../hub/theme/hub_theme.dart';
import '../../hub/widgets/game_shell.dart';
import '../../hub_sdk/hub_sdk.dart';
import 'yacht_dice_engine.dart';

class YachtDiceScreen extends StatefulWidget {
  const YachtDiceScreen({super.key, required this.host});

  final GameHostBridge host;

  @override
  State<YachtDiceScreen> createState() => _YachtDiceScreenState();
}

class _YachtDiceScreenState extends State<YachtDiceScreen> {
  final YachtDiceEngine _engine = YachtDiceEngine();
  bool _isPaused = false;
  bool _isNewBest = false;
  bool _isRollingAnim = false;
  Timer? _rollAnimTimer;

  @override
  void initState() {
    super.initState();
    final saved = widget.host.loadGameState();
    if (saved == null || !_engine.loadFromJson(saved)) {
      widget.host.recordSessionStarted();
    }
  }

  void _startNewGame({required bool vsAi}) {
    widget.host.playSfx(GameSfx.tap);
    widget.host.triggerHaptic(GameHaptic.medium);
    widget.host.recordSessionStarted();
    widget.host.saveGameState(null);
    setState(() {
      _engine.reset(vsAi: vsAi);
      _isPaused = false;
      _isNewBest = false;
    });
  }

  void _onRoll() {
    if (_isRollingAnim || _engine.rollsLeft <= 0 || _engine.isGameOver) return;
    widget.host.playSfx(GameSfx.stamp);
    widget.host.triggerHaptic(GameHaptic.medium);
    setState(() {
      _isRollingAnim = true;
      _engine.rollDice();
    });

    if (_engine.lastHighlightBanner != null) {
      widget.host.playSfx(GameSfx.combo);
      widget.host.triggerHaptic(GameHaptic.heavy);
    }

    _rollAnimTimer?.cancel();
    _rollAnimTimer = Timer(const Duration(milliseconds: 180), () {
      if (mounted) {
        setState(() => _isRollingAnim = false);
      }
    });
  }

  Future<void> _onPickCategory(YachtCategory cat) async {
    final pts = _engine.selectCategory(cat);
    if (pts == null) return;

    if (cat == YachtCategory.yacht && pts == 50) {
      widget.host.playSfx(GameSfx.achievement);
      widget.host.triggerHaptic(GameHaptic.heavy);
      if (!widget.host.isStampUnlocked('yacht_five_of_kind')) {
        widget.host.unlockStamp('yacht_five_of_kind');
      }
    } else if (pts >= 15) {
      widget.host.playSfx(GameSfx.clear);
      widget.host.triggerHaptic(GameHaptic.medium);
    } else {
      widget.host.playSfx(GameSfx.tap);
      widget.host.triggerHaptic(GameHaptic.light);
    }

    if ((cat == YachtCategory.fullHouse ||
            cat == YachtCategory.smallStraight ||
            cat == YachtCategory.largeStraight) &&
        pts > 0 &&
        !widget.host.isStampUnlocked('yacht_full_house')) {
      widget.host.unlockStamp('yacht_full_house');
    }

    if ((_engine.playerCard.total >= 200 || _engine.playerCard.hasUpperBonus) &&
        !widget.host.isStampUnlocked('yacht_high_roller')) {
      widget.host.unlockStamp('yacht_high_roller');
    }

    if (_engine.isGameOver) {
      final isNew = await widget.host.submitScore(_engine.playerCard.total);
      await widget.host.saveGameState(null);
      widget.host.playSfx(GameSfx.achievement);
      if (mounted) setState(() => _isNewBest = isNew);
    } else {
      await widget.host.saveGameState(_engine.toJson());
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    _rollAnimTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final upperCats =
        YachtCategory.values.where((c) => c.isUpper).toList(growable: false);
    final lowerCats =
        YachtCategory.values.where((c) => !c.isUpper).toList(growable: false);
    final pCard = _engine.playerCard;
    final aCard = _engine.aiCard;

    return Stack(
      children: [
        // Luxury velvet midnight cabin table backdrop
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0A1222), Color(0xFF131F38), Color(0xFF0A101E)],
            ),
          ),
        ),
        SafeArea(
          child: Column(
            children: [
              // HUD
              GameHudBar(
                onPause: () {
                  widget.host.playSfx(GameSfx.tap);
                  setState(() => _isPaused = !_isPaused);
                },
                leadingTitle: '스카이 야추',
                centerWidget: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: HubTheme.cabinCard,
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
                            _engine.vsAiMode ? '내 점수' : 'TOTAL SCORE',
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: HubTheme.gold,
                              letterSpacing: 0.8,
                            ),
                          ),
                          Text(
                            '${pCard.total}점',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: HubTheme.cream,
                              height: 1.05,
                            ),
                          ),
                        ],
                      ),
                      if (_engine.vsAiMode)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text(
                              '기장 AI',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: HubTheme.teal,
                              ),
                            ),
                            Text(
                              '${aCard.total}점',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: HubTheme.teal,
                                height: 1.05,
                              ),
                            ),
                          ],
                        )
                      else
                        Text(
                          '${pCard.scores.length}/12 턴',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: HubTheme.mist,
                          ),
                        ),
                    ],
                  ),
                ),
                trailingWidget: InkWell(
                  key: const ValueKey('yacht_mode_toggle'),
                  onTap: () => _startNewGame(vsAi: !_engine.vsAiMode),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: HubTheme.cabinCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _engine.vsAiMode
                            ? HubTheme.teal
                            : HubTheme.gold.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          _engine.vsAiMode ? 'VS AI' : 'SOLO',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: _engine.vsAiMode
                                ? HubTheme.teal
                                : HubTheme.gold,
                          ),
                        ),
                        const Text(
                          '모드전환',
                          style: TextStyle(fontSize: 9, color: HubTheme.mist),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Upper Bonus Progress Strip
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: HubTheme.cabinSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: pCard.hasUpperBonus
                          ? HubTheme.gold
                          : HubTheme.cabinBorder,
                    ),
                  ),
                  child: Row(
                    children: [
                      Text(
                        pCard.hasUpperBonus
                            ? '★ 상단 보너스 +35점 획득!'
                            : '상단 보너스 (+35점): ${pCard.upperSum} / 63',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: pCard.hasUpperBonus
                              ? HubTheme.gold
                              : HubTheme.cream,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: (pCard.upperSum / 63.0).clamp(0.0, 1.0),
                            minHeight: 6,
                            backgroundColor: HubTheme.cabinBg,
                            color: pCard.hasUpperBonus
                                ? HubTheme.emerald
                                : HubTheme.gold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              // Compact 2-Column 12-Category Scorecard (fits on 1 screen without scrolling!)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            for (final cat in upperCats)
                              Expanded(child: _buildCategoryTile(cat)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          children: [
                            for (final cat in lowerCats)
                              Expanded(child: _buildCategoryTile(cat)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Highlight / AI Status Strip
              SizedBox(
                height: 24,
                child: Center(
                  child: Text(
                    _engine.lastHighlightBanner ??
                        _engine.lastAiSummary ??
                        (_engine.hasRolledThisTurn
                            ? '주사위를 탭해 고정(HOLD)하거나 위 족보에 기록하세요'
                            : '주사위를 굴려 새 턴을 시작하세요'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _engine.lastHighlightBanner != null
                          ? HubTheme.gold
                          : HubTheme.mist,
                    ),
                  ),
                ),
              ),
              // Velvet Dice Tray (5 Tactile Dice)
              Container(
                margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF101C33),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: HubTheme.gold.withValues(alpha: 0.45),
                    width: 1.4,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (var i = 0; i < 5; i++)
                      _YachtDieWidget(
                        key: ValueKey('yacht_die_$i'),
                        value: _engine.dice[i],
                        isHeld: _engine.held[i],
                        isDimmed: !_engine.hasRolledThisTurn,
                        isTumbling: _isRollingAnim && !_engine.held[i],
                        onTap: () {
                          if (_engine.hasRolledThisTurn) {
                            widget.host.playSfx(GameSfx.tap);
                            widget.host.triggerHaptic(GameHaptic.selection);
                            setState(() => _engine.toggleHold(i));
                          }
                        },
                      ),
                  ],
                ),
              ),
              // Primary Roll Button
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const ValueKey('yacht_roll_btn'),
                    onPressed: _engine.rollsLeft > 0 ? _onRoll : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: HubTheme.gold,
                      foregroundColor: HubTheme.cabinBg,
                      disabledBackgroundColor: HubTheme.cabinSurface,
                      disabledForegroundColor: HubTheme.mist,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.casino_rounded, size: 22),
                    label: Text(
                      _engine.rollsLeft > 0
                          ? '주사위 굴리기 (남은 기회 ${_engine.rollsLeft}회)'
                          : '위 족보에서 점수를 선택해 기록하세요',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Pause Overlay
        if (_isPaused && !_engine.isGameOver)
          Positioned.fill(
            child: GamePauseOverlay(
              gameTitle: '스카이 야추',
              onResume: () {
                widget.host.playSfx(GameSfx.tap);
                setState(() => _isPaused = false);
              },
              onRestart: () => _startNewGame(vsAi: _engine.vsAiMode),
              onExit: widget.host.exitToHub,
            ),
          ),
        // Final Game Over Overlay
        if (_engine.isGameOver)
          Positioned.fill(
            child: GameResultOverlay(
              headline: _engine.vsAiMode
                  ? (pCard.total > aCard.total
                      ? '기장 AI에게 승리!'
                      : (pCard.total == aCard.total ? '아슬아슬 무승부!' : '기장 AI 승리!'))
                  : '12턴 야추 완료!',
              scoreValue: '${pCard.total}점',
              bestValue: '${widget.host.bestScore}점',
              isNewBest: _isNewBest,
              accentColor: HubTheme.gold,
              stats: [
                ('상단 보너스', pCard.hasUpperBonus ? '+35점' : '미달성'),
                if (_engine.vsAiMode) ('기장 AI', '${aCard.total}점'),
                ('야추', '${pCard.scores[YachtCategory.yacht] ?? 0}점'),
              ],
              onRetry: () => _startNewGame(vsAi: _engine.vsAiMode),
              onExit: widget.host.exitToHub,
            ),
          ),
      ],
    );
  }

  Widget _buildCategoryTile(YachtCategory cat) {
    final filled = _engine.playerCard.isFilled(cat);
    final committed = _engine.playerCard.scores[cat];
    final aiVal = _engine.aiCard.scores[cat];
    final preview = _engine.previewScore(cat);
    final canPick = _engine.hasRolledThisTurn && !filled && !_engine.isGameOver;
    final isHotPreview = canPick && preview >= 15;

    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Material(
        color: filled
            ? HubTheme.cabinSurface.withValues(alpha: 0.72)
            : (isHotPreview
                ? HubTheme.gold.withValues(alpha: 0.16)
                : HubTheme.cabinCard),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: ValueKey('yacht_cat_${cat.name}'),
          onTap: canPick ? () => _onPickCategory(cat) : null,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: filled
                    ? HubTheme.cabinBorder
                    : (isHotPreview
                        ? HubTheme.gold
                        : (canPick
                            ? HubTheme.cabinBorder
                            : HubTheme.cabinBorder.withValues(alpha: 0.5))),
                width: isHotPreview ? 1.4 : 1.0,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    cat.koreanName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: filled ? HubTheme.mist : HubTheme.cream,
                    ),
                  ),
                ),
                if (_engine.vsAiMode && aiVal != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      'AI $aiVal',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: HubTheme.teal,
                      ),
                    ),
                  ),
                Text(
                  filled
                      ? '$committed'
                      : (_engine.hasRolledThisTurn ? '+$preview' : '-'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: filled
                        ? HubTheme.cream
                        : (isHotPreview
                            ? HubTheme.gold
                            : (preview > 0
                                ? HubTheme.emerald
                                : HubTheme.mist.withValues(alpha: 0.55))),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _YachtDieWidget extends StatelessWidget {
  const _YachtDieWidget({
    super.key,
    required this.value,
    required this.isHeld,
    required this.isDimmed,
    required this.isTumbling,
    required this.onTap,
  });

  final int value;
  final bool isHeld;
  final bool isDimmed;
  final bool isTumbling;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            transform: Matrix4.identity()
              ..translateByDouble(0.0, isHeld ? -5.0 : 0.0, 0.0, 1.0)
              ..rotateZ(isTumbling ? 0.24 : 0.0),
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: isDimmed
                  ? const Color(0xFF283550)
                  : const Color(0xFFF6F1E5),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: isHeld ? HubTheme.gold : const Color(0xFFD2C5AD),
                width: isHeld ? 2.8 : 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: isHeld
                      ? HubTheme.gold.withValues(alpha: 0.35)
                      : Colors.black.withValues(alpha: 0.35),
                  blurRadius: isHeld ? 10 : 6,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: CustomPaint(
              painter: _DiePipsPainter(
                value: value,
                dimmed: isDimmed,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            isHeld ? 'HOLD' : ' ',
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
              color: HubTheme.gold,
            ),
          ),
        ],
      ),
    );
  }
}

class _DiePipsPainter extends CustomPainter {
  _DiePipsPainter({required this.value, required this.dimmed});

  final int value;
  final bool dimmed;

  static const Map<int, List<Offset>> _layouts = {
    1: [Offset(0.5, 0.5)],
    2: [Offset(0.28, 0.28), Offset(0.72, 0.72)],
    3: [Offset(0.26, 0.26), Offset(0.5, 0.5), Offset(0.74, 0.74)],
    4: [
      Offset(0.28, 0.28),
      Offset(0.72, 0.28),
      Offset(0.28, 0.72),
      Offset(0.72, 0.72),
    ],
    5: [
      Offset(0.26, 0.26),
      Offset(0.74, 0.26),
      Offset(0.5, 0.5),
      Offset(0.26, 0.74),
      Offset(0.74, 0.74),
    ],
    6: [
      Offset(0.28, 0.24),
      Offset(0.72, 0.24),
      Offset(0.28, 0.5),
      Offset(0.72, 0.5),
      Offset(0.28, 0.76),
      Offset(0.72, 0.76),
    ],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final pips = _layouts[value] ?? _layouts[1]!;
    final color = dimmed
        ? const Color(0xFF6B7B9C)
        : (value == 1 ? const Color(0xFFD94A32) : const Color(0xFF14213D));
    final radius = value == 1 ? size.width * 0.125 : size.width * 0.095;
    final paint = Paint()..color = color;

    for (final p in pips) {
      canvas.drawCircle(
        Offset(p.dx * size.width, p.dy * size.height),
        radius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DiePipsPainter oldDelegate) =>
      oldDelegate.value != value || oldDelegate.dimmed != dimmed;
}
