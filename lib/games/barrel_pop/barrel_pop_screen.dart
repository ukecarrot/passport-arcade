import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../hub/services/app_l10n.dart';
import '../../hub/theme/hub_theme.dart';
import '../../hub/widgets/game_shell.dart';
import '../../hub_sdk/hub_sdk.dart';
import 'barrel_pop_engine.dart';

class BarrelPopScreen extends StatefulWidget {
  const BarrelPopScreen({super.key, required this.host});

  final GameHostBridge host;

  @override
  State<BarrelPopScreen> createState() => _BarrelPopScreenState();
}

class _BarrelPopScreenState extends State<BarrelPopScreen> {
  final BarrelPopEngine _engine = BarrelPopEngine();
  BarrelMode _lobbyMode = BarrelMode.solo;
  int _lobbyPlayers = 3;
  bool _isPaused = false;
  bool _isNewBest = false;
  String? _statusMessage;

  void _startSelectedMode() {
    widget.host.playSfx(GameSfx.tap);
    widget.host.triggerHaptic(GameHaptic.medium);
    widget.host.recordSessionStarted();
    setState(() {
      _engine.startGame(selectedMode: _lobbyMode, players: _lobbyPlayers);
      _isPaused = false;
      _isNewBest = false;
      _statusMessage = null;
    });
  }

  Future<void> _onSlotTap(int index) async {
    if (_isPaused || !_engine.isStarted) return;
    final outcome = _engine.stabSlot(index);
    if (outcome == BarrelStabOutcome.ignored) return;

    switch (outcome) {
      case BarrelStabOutcome.safe:
        widget.host.playSfx(GameSfx.stamp);
        widget.host.triggerHaptic(GameHaptic.light);
        _statusMessage = _engine.mode == BarrelMode.solo
            ? AppL10n.t(
                '찰칵! 안전 통과! (남은 홈 ${_engine.remainingSlots}개)',
                'CLICK! Safe sword! (${_engine.remainingSlots} left)',
                'KLIK! Ligtas! (${_engine.remainingSlots} natira)',
              )
            : AppL10n.t(
                '안전! 다음은 P${_engine.currentPlayer + 1} 차례!',
                'SAFE! Next up: P${_engine.currentPlayer + 1}!',
                'LIGTAS! Susunod: P${_engine.currentPlayer + 1}!',
              );
        if (_engine.safeStabsThisRound >= 8 &&
            !widget.host.isStampUnlocked('barrel_safe_8')) {
          widget.host.unlockStamp('barrel_safe_8');
        }
      case BarrelStabOutcome.jackpot:
        widget.host.playSfx(GameSfx.achievement);
        widget.host.triggerHaptic(GameHaptic.heavy);
        _statusMessage = AppL10n.t(
          '🏴‍☠️ 보물 통 완벽 정복! +200 JACKPOT!',
          '🏴‍☠️ BARREL MASTER! +200 JACKPOT!',
          '🏴‍☠️ PANALO! +200 JACKPOT!',
        );
        if (!widget.host.isStampUnlocked('barrel_jackpot')) {
          widget.host.unlockStamp('barrel_jackpot');
        }
        if (_engine.mode == BarrelMode.solo) {
          final isNew = await widget.host.submitScore(_engine.bankedScore);
          if (mounted && isNew) _isNewBest = true;
        }
      case BarrelStabOutcome.pop:
        widget.host.playSfx(GameSfx.gameOver);
        widget.host.triggerHaptic(GameHaptic.heavy);
        if (_engine.mode == BarrelMode.solo) {
          _statusMessage = AppL10n.t(
            '💥 펑!! 통아저씨가 발사됐어요!',
            '💥 POP!! The Pirate launched!',
            '💥 POP!! Lumipad si Kapitan!',
          );
          final isNew = await widget.host.submitScore(_engine.bankedScore);
          if (mounted) _isNewBest = isNew;
        } else {
          final pNum = (_engine.poppedPlayer ?? 0) + 1;
          _statusMessage = AppL10n.t(
            '💥 펑!! P$pNum 통아저씨 당첨!',
            '💥 POP!! Player $pNum triggered the pirate!',
            '💥 POP!! Taya si Player $pNum!',
          );
          if (!widget.host.isStampUnlocked('barrel_party_king')) {
            widget.host.unlockStamp('barrel_party_king');
          }
        }
      case BarrelStabOutcome.ignored:
        return;
    }

    if (mounted) setState(() {});
  }

  Future<void> _onCashOut() async {
    final gained = _engine.cashOutAndNextRound();
    if (gained <= 0) return;
    widget.host.playSfx(GameSfx.combo);
    widget.host.triggerHaptic(GameHaptic.medium);
    final isNew = await widget.host.submitScore(_engine.bankedScore);
    setState(() {
      if (isNew) _isNewBest = true;
      _statusMessage = AppL10n.t(
        '💰 +$gained점 챙김! ROUND ${_engine.roundNumber} 새 통 준비',
        '💰 Claimed +$gained pts! Fresh Barrel Round ${_engine.roundNumber}',
        '💰 Nakuha +$gained pts! Bagong Bariles Round ${_engine.roundNumber}',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final isSolo = _engine.mode == BarrelMode.solo;
    final scoreUnit = AppL10n.t('점', ' pts', ' pts');
    final dangerRatio =
        (1.0 / math.max(1, _engine.remainingSlots)).clamp(0.0, 1.0);
    final activeColor = Color(_engine.currentSwordColor);

    return Stack(
      children: [
        // Starry pirate ship deck night backdrop
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: _engine.isPopped
                  ? const [
                      Color(0xFF2B180B),
                      Color(0xFF1F1629),
                      Color(0xFF0E131D),
                    ]
                  : const [
                      Color(0xFF0A1428),
                      Color(0xFF14213D),
                      Color(0xFF1B1612),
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
                  if (_engine.isStarted) {
                    widget.host.playSfx(GameSfx.tap);
                    setState(() => _isPaused = !_isPaused);
                  } else {
                    widget.host.exitToHub();
                  }
                },
                leadingTitle: AppL10n.t(
                  '통아저씨 룰렛',
                  'Pirate Barrel Pop',
                  'Pirate Barrel Pop',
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
                      color: isSolo
                          ? HubTheme.gold.withValues(alpha: 0.6)
                          : activeColor,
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
                              isSolo
                                  ? 'ROUND ${_engine.roundNumber} · ${AppL10n.t('솔로 챌린지', 'SOLO', 'SOLO')}'
                                  : '${AppL10n.t('파티 룰렛', 'PARTY', 'PARTY')} (${_engine.partyPlayers}P)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                color: isSolo ? HubTheme.gold : activeColor,
                              ),
                            ),
                            Text(
                              isSolo
                                  ? '${_engine.totalDisplayScore}$scoreUnit'
                                  : 'P${_engine.currentPlayer + 1} ${AppL10n.t('차례', 'TURN', 'TURN')}',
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
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: (dangerRatio > 0.25
                                  ? HubTheme.coral
                                  : HubTheme.gold)
                              .withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${AppL10n.t('발사확률', 'POP', 'POP')} ${(dangerRatio * 100).round()}%',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: dangerRatio > 0.25
                                ? HubTheme.coral
                                : HubTheme.gold,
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
                    border: Border.all(color: HubTheme.cabinBorder),
                  ),
                  child: Column(
                    children: [
                      Text(
                        AppL10n.t('남은 홈', 'SLOTS', 'NATIRA'),
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: HubTheme.mist,
                        ),
                      ),
                      Text(
                        '${_engine.remainingSlots}/16',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: HubTheme.gold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              // Status Toast Line
              SizedBox(
                height: 24,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Center(
                    child: Text(
                      _statusMessage ??
                          AppL10n.t(
                            '나무 통의 빈 홈을 눌러 단검을 꽂아보세요!',
                            'Tap an open barrel slot to stab a sword!',
                            'Pindutin ang butas ng bariles para isaksak ang espada!',
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color:
                            _engine.isPopped ? HubTheme.coral : HubTheme.gold,
                      ),
                    ),
                  ),
                ),
              ),
              // Party Player Turn Chips
              if (_engine.isStarted && !isSolo)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: List<Widget>.generate(_engine.partyPlayers, (p) {
                      final isTurn =
                          !_engine.isPopped && _engine.currentPlayer == p;
                      final isPoppedP = _engine.poppedPlayer == p;
                      final c = Color(BarrelPopEngine.swordColors[p]);
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isPoppedP
                              ? HubTheme.danger
                              : (isTurn ? c : HubTheme.cabinSurface),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isPoppedP
                                ? HubTheme.danger
                                : (isTurn ? c : HubTheme.cabinBorder),
                          ),
                        ),
                        child: Text(
                          isPoppedP ? 'P${p + 1} 💥' : 'P${p + 1}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: (isTurn || isPoppedP)
                                ? HubTheme.cabinBg
                                : HubTheme.mist,
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              // Center Interactive Pirate Barrel & Spring Captain!
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 4,
                    ),
                    child: _PirateBarrelStage(
                      engine: _engine,
                      onSlotTap: _onSlotTap,
                    ),
                  ),
                ),
              ),
              // Bottom Action Controls
              if (_engine.isStarted)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                  child: _buildBottomControls(isSolo, scoreUnit),
                ),
            ],
          ),
        ),
        // Start Lobby Overlay
        if (!_engine.isStarted) _buildLobbyOverlay(),
        // Pause Overlay
        if (_isPaused && _engine.isStarted)
          Positioned.fill(
            child: GamePauseOverlay(
              gameTitle: AppL10n.t(
                '통아저씨 룰렛',
                'Pirate Barrel Pop',
                'Pirate Barrel Pop',
              ),
              onResume: () {
                widget.host.playSfx(GameSfx.tap);
                setState(() => _isPaused = false);
              },
              onRestart: _startSelectedMode,
              onExit: widget.host.exitToHub,
            ),
          ),
      ],
    );
  }

  Widget _buildBottomControls(bool isSolo, String scoreUnit) {
    if (_engine.isJackpotRound) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          key: const ValueKey('barrel_next_round_btn'),
          onPressed: () {
            widget.host.playSfx(GameSfx.tap);
            setState(() {
              _engine.advanceAfterJackpot();
              _statusMessage = null;
            });
          },
          style: FilledButton.styleFrom(
            backgroundColor: HubTheme.gold,
            foregroundColor: HubTheme.cabinBg,
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          icon: const Icon(Icons.arrow_forward_rounded),
          label: Text(
            AppL10n.t('다음 통 도전!', 'Next Barrel!', 'Susunod na Bariles!'),
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
          ),
        ),
      );
    }

    if (_engine.isPopped) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => setState(() => _engine.isStarted = false),
              style: OutlinedButton.styleFrom(
                foregroundColor: HubTheme.cream,
                side: const BorderSide(color: HubTheme.cabinBorder),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                AppL10n.t('모드 변경', 'Mode', 'Mode'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: FilledButton.icon(
              key: const ValueKey('barrel_retry_btn'),
              onPressed: () {
                widget.host.playSfx(GameSfx.tap);
                setState(() {
                  if (isSolo) {
                    _engine.startGame(selectedMode: BarrelMode.solo);
                  } else {
                    _engine.startNewRound();
                  }
                  _statusMessage = null;
                });
              },
              style: FilledButton.styleFrom(
                backgroundColor: HubTheme.coral,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.replay_rounded),
              label: Text(
                isSolo
                    ? AppL10n.t(
                        '다시 도전 (최고 ${widget.host.bestScore}$scoreUnit)',
                        'Play Again (Best ${widget.host.bestScore})',
                        'Ulitin (Best ${widget.host.bestScore})',
                      )
                    : AppL10n.t('해적 다시 넣기!', 'Reset Pirate!', 'Bagong Round!'),
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      );
    }

    if (isSolo) {
      return Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(
                color: HubTheme.cabinCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: HubTheme.cabinBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppL10n.t('현재 보물 Pot', 'Treasure Pot', 'Kayamanan'),
                    style: const TextStyle(fontSize: 10, color: HubTheme.mist),
                  ),
                  Text(
                    '+${_engine.roundPot}$scoreUnit',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: HubTheme.gold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: FilledButton.icon(
              key: const ValueKey('barrel_cashout_btn'),
              onPressed: _engine.roundPot > 0 ? _onCashOut : null,
              style: FilledButton.styleFrom(
                backgroundColor: HubTheme.gold,
                foregroundColor: HubTheme.cabinBg,
                disabledBackgroundColor: HubTheme.cabinSurface,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.savings_rounded, size: 20),
              label: Text(
                AppL10n.t('보물 챙기기 (확정)', 'Cash Out & Next', 'Kunin Puntos'),
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      );
    }

    return Text(
      _isNewBest
          ? '★ NEW BEST!'
          : AppL10n.t(
              'P${_engine.currentPlayer + 1} 차례! 칼을 꽂을 홈을 선택하세요',
              'Player ${_engine.currentPlayer + 1}\'s turn! Pick a barrel slot',
              'Turn ni Player ${_engine.currentPlayer + 1}! Pumili ng butas',
            ),
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: HubTheme.mist,
      ),
    );
  }

  Widget _buildLobbyOverlay() {
    return Positioned.fill(
      child: ColoredBox(
        color: HubTheme.cabinBg.withValues(alpha: 0.88),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Container(
                width: 340,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: HubTheme.cabinCard,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: HubTheme.gold.withValues(alpha: 0.65),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('🏴‍☠️', style: TextStyle(fontSize: 46)),
                    const SizedBox(height: 4),
                    Text(
                      AppL10n.t(
                        '통아저씨 룰렛',
                        'Pirate Barrel Pop',
                        'Pirate Barrel Pop',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: HubTheme.cream,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppL10n.t(
                        '나무 통 16개 홈 중 해적이 튀어나오는 함정을 피해 칼을 꽂아보세요!',
                        'Stab swords into the 16 barrel slots without popping the pirate!',
                        'Isaksak ang espada sa 16 butas nang hindi lumilipad ang pirata!',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12.5, color: HubTheme.mist),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _BarrelModeBtn(
                            key: const ValueKey('barrel_mode_solo'),
                            selected: _lobbyMode == BarrelMode.solo,
                            icon: Icons.person_rounded,
                            label: AppL10n.t('솔로 챌린지', 'Solo Risk', 'Solo'),
                            accent: HubTheme.gold,
                            onTap: () =>
                                setState(() => _lobbyMode = BarrelMode.solo),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _BarrelModeBtn(
                            key: const ValueKey('barrel_mode_party'),
                            selected: _lobbyMode == BarrelMode.party,
                            icon: Icons.groups_rounded,
                            label: AppL10n.t('파티 복불복', 'Party 2–6P', 'Party 2–6P'),
                            accent: HubTheme.coral,
                            onTap: () =>
                                setState(() => _lobbyMode = BarrelMode.party),
                          ),
                        ),
                      ],
                    ),
                    if (_lobbyMode == BarrelMode.party) ...[
                      const SizedBox(height: 14),
                      Text(
                        AppL10n.t('참가 인원 선택', 'Select Players', 'Bilang ng Manlalaro'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: HubTheme.mist,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var n = 2; n <= 6; n++)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: InkWell(
                                key: ValueKey('barrel_players_$n'),
                                onTap: () => setState(() => _lobbyPlayers = n),
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  width: 42,
                                  height: 36,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: _lobbyPlayers == n
                                        ? HubTheme.coral
                                        : HubTheme.cabinSurface,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: _lobbyPlayers == n
                                          ? HubTheme.coral
                                          : HubTheme.cabinBorder,
                                    ),
                                  ),
                                  child: Text(
                                    '${n}P',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                      color: _lobbyPlayers == n
                                          ? Colors.white
                                          : HubTheme.cream,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const ValueKey('barrel_start_btn'),
                        onPressed: _startSelectedMode,
                        style: FilledButton.styleFrom(
                          backgroundColor: HubTheme.gold,
                          foregroundColor: HubTheme.cabinBg,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          AppL10n.t('게임 시작하기!', 'Start Barrel Pop!', 'Simulan Na!'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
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
}

class _BarrelModeBtn extends StatelessWidget {
  const _BarrelModeBtn({
    super.key,
    required this.selected,
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.18) : HubTheme.cabinSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? accent : HubTheme.cabinBorder,
            width: selected ? 1.8 : 1.0,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, color: selected ? accent : HubTheme.mist, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                color: selected ? accent : HubTheme.cream,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PirateBarrelStage extends StatelessWidget {
  const _PirateBarrelStage({
    required this.engine,
    required this.onSlotTap,
  });

  final BarrelPopEngine engine;
  final ValueChanged<int> onSlotTap;

  @override
  Widget build(BuildContext context) {
    final popped = engine.isPopped;
    final nervous = engine.remainingSlots <= 5 && !popped;

    return Container(
      constraints: const BoxConstraints(maxWidth: 344),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Pirate Captain Peeking / Launching Out of Barrel!
          SizedBox(
            height: 112,
            child: Stack(
              alignment: Alignment.bottomCenter,
              clipBehavior: Clip.none,
              children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 340),
                  curve: Curves.elasticOut,
                  bottom: popped ? 36 : -6,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (popped)
                        Container(
                          margin: const EdgeInsets.only(bottom: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: HubTheme.coral,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'POP!! 💥',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                      // Pirate Hat + Cartoon Captain Head
                      Container(
                        width: 82,
                        height: 74,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFFDE68A), Color(0xFFD97706)],
                          ),
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(
                            color: popped ? HubTheme.gold : const Color(0xFF92400E),
                            width: 2.5,
                          ),
                          boxShadow: [
                            if (popped)
                              BoxShadow(
                                color: HubTheme.gold.withValues(alpha: 0.55),
                                blurRadius: 18,
                              ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('🏴‍☠️', style: TextStyle(fontSize: 22)),
                            Text(
                              popped ? '😱' : (nervous ? '😰' : '😄'),
                              style: const TextStyle(fontSize: 24),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Oak Barrel Rim + Brass Hoops + 16 Sword Slots (4x4)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xFF5C3317),
                  Color(0xFF8B5A2B),
                  Color(0xFFA06B38),
                  Color(0xFF7B4A21),
                  Color(0xFF4E2A12),
                ],
              ),
              borderRadius: BorderRadius.circular(34),
              border: Border.all(
                color: popped ? HubTheme.coral : const Color(0xFFD4AF37),
                width: 3,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top Iron/Brass Hoop
                Container(
                  height: 8,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF927125),
                        Color(0xFFFDE68A),
                        Color(0xFF927125),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                // 4x4 Interactive Barrel Sword Slots
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.25,
                  ),
                  itemCount: BarrelPopEngine.totalSlots,
                  itemBuilder: (context, idx) {
                    final swordColorVal = engine.slotSwordColor[idx];
                    final isTrapReveal = popped && engine.trapSlotIndex == idx;
                    return _BarrelSlotTile(
                      key: ValueKey('barrel_slot_$idx'),
                      slotNumber: idx + 1,
                      swordColor:
                          swordColorVal != null ? Color(swordColorVal) : null,
                      isTrapReveal: isTrapReveal,
                      onTap: () => onSlotTap(idx),
                    );
                  },
                ),
                // Bottom Iron/Brass Hoop
                Container(
                  height: 8,
                  margin: const EdgeInsets.only(top: 12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF927125),
                        Color(0xFFFDE68A),
                        Color(0xFF927125),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(999),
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

class _BarrelSlotTile extends StatelessWidget {
  const _BarrelSlotTile({
    super.key,
    required this.slotNumber,
    required this.swordColor,
    required this.isTrapReveal,
    required this.onTap,
  });

  final int slotNumber;
  final Color? swordColor;
  final bool isTrapReveal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = swordColor;
    final stabbed = color != null;
    return GestureDetector(
      onTap: stabbed ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: isTrapReveal
              ? HubTheme.danger
              : (stabbed
                  ? color.withValues(alpha: 0.92)
                  : const Color(0xFF231309)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isTrapReveal
                ? Colors.white
                : (stabbed ? Colors.white70 : const Color(0xFFD4AF37)),
            width: stabbed ? 2.0 : 1.4,
          ),
          boxShadow: stabbed
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.45),
                    blurRadius: 8,
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: stabbed
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isTrapReveal
                        ? Icons.whatshot_rounded
                        : Icons.hardware_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    isTrapReveal ? 'POP' : '$slotNumber',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ],
              )
            : Text(
                '$slotNumber',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFFE7D3A3),
                ),
              ),
      ),
    );
  }
}
