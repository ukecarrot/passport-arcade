import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../hub/services/app_l10n.dart';
import '../../hub/theme/hub_theme.dart';
import '../../hub/widgets/game_shell.dart';
import '../../hub_sdk/hub_sdk.dart';
import 'croc_dentist_engine.dart';

class CrocDentistScreen extends StatefulWidget {
  const CrocDentistScreen({super.key, required this.host});

  final GameHostBridge host;

  @override
  State<CrocDentistScreen> createState() => _CrocDentistScreenState();
}

class _CrocDentistScreenState extends State<CrocDentistScreen> {
  final CrocDentistEngine _engine = CrocDentistEngine();
  CrocMode _lobbyMode = CrocMode.solo;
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

  Future<void> _onToothTap(int index) async {
    if (_isPaused || !_engine.isStarted) return;
    final outcome = _engine.pressTooth(index);
    if (outcome == CrocPressOutcome.ignored) return;

    switch (outcome) {
      case CrocPressOutcome.safe:
        widget.host.playSfx(GameSfx.stamp);
        widget.host.triggerHaptic(GameHaptic.light);
        _statusMessage = _engine.mode == CrocMode.solo
            ? AppL10n.t(
                '안전! +${20 + (_engine.pressedCount - 1) * 10}점 (남은 이빨 ${_engine.remainingTeeth}개)',
                'SAFE! +${20 + (_engine.pressedCount - 1) * 10} pts (${_engine.remainingTeeth} left)',
                'LIGTAS! +${20 + (_engine.pressedCount - 1) * 10} pts (${_engine.remainingTeeth} natira)',
              )
            : AppL10n.t(
                '휴~ 안전! 다음은 P${_engine.currentPlayer + 1} 차례!',
                'SAFE! Next up: P${_engine.currentPlayer + 1}!',
                'LIGTAS! Susunod: P${_engine.currentPlayer + 1}!',
              );
        if (_engine.maxSafeStreak >= 10 &&
            !widget.host.isStampUnlocked('croc_streak_10')) {
          widget.host.unlockStamp('croc_streak_10');
        }
      case CrocPressOutcome.perfectClear:
        widget.host.playSfx(GameSfx.achievement);
        widget.host.triggerHaptic(GameHaptic.heavy);
        _statusMessage = AppL10n.t(
          '✨ 완벽 치료! +150 보너스!',
          '✨ PERFECT CLEAR! +150 BONUS!',
          '✨ PERPEKTO! +150 BONUS!',
        );
        if (!widget.host.isStampUnlocked('croc_first_clear')) {
          widget.host.unlockStamp('croc_first_clear');
        }
        if (_engine.mode == CrocMode.solo) {
          final isNew = await widget.host.submitScore(_engine.bankedScore);
          if (mounted && isNew) _isNewBest = true;
        }
      case CrocPressOutcome.chomp:
        widget.host.playSfx(GameSfx.gameOver);
        widget.host.triggerHaptic(GameHaptic.heavy);
        if (_engine.mode == CrocMode.solo) {
          _statusMessage = AppL10n.t(
            '🐊 콰직!! 충치 이빨을 눌렀어요!',
            '🐊 CHOMP!! You hit the sore tooth!',
            '🐊 KAGAT!! Natamaan ang masakit na ngipin!',
          );
          final isNew = await widget.host.submitScore(_engine.bankedScore);
          if (mounted) _isNewBest = isNew;
        } else {
          final pNum = (_engine.chompedPlayer ?? 0) + 1;
          _statusMessage = AppL10n.t(
            '🐊 콰직!! P$pNum 당첨!',
            '🐊 CHOMP!! Player $pNum got bitten!',
            '🐊 KAGAT!! Taya si Player $pNum!',
          );
          if (!widget.host.isStampUnlocked('croc_party_round')) {
            widget.host.unlockStamp('croc_party_round');
          }
        }
      case CrocPressOutcome.ignored:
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
    if (!widget.host.isStampUnlocked('croc_first_clear')) {
      widget.host.unlockStamp('croc_first_clear');
    }
    setState(() {
      if (isNew) _isNewBest = true;
      _statusMessage = AppL10n.t(
        '💰 +$gained점 확정! ROUND ${_engine.roundNumber} 시작',
        '💰 Banked +$gained pts! Round ${_engine.roundNumber}',
        '💰 Nakolekta +$gained pts! Round ${_engine.roundNumber}',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final isSolo = _engine.mode == CrocMode.solo;
    final scoreUnit = AppL10n.t('점', ' pts', ' pts');
    final dangerRatio =
        (1.0 / math.max(1, _engine.remainingTeeth)).clamp(0.0, 1.0);
    final activePlayerColor = Color(
      CrocDentistEngine
          .playerColors[_engine.currentPlayer % CrocDentistEngine.playerColors.length],
    );

    return Stack(
      children: [
        // Tropical river twilight backdrop
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: _engine.isChomped
                  ? const [
                      Color(0xFF2B0E14),
                      Color(0xFF1F1220),
                      Color(0xFF0E131D),
                    ]
                  : const [
                      Color(0xFF0A1C1B),
                      Color(0xFF112925),
                      Color(0xFF0B1420),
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
                  '악어 이빨 룰렛',
                  'Croc Dentist',
                  'Croc Dentist',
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
                          ? HubTheme.emerald.withValues(alpha: 0.6)
                          : activePlayerColor,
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
                                color: isSolo
                                    ? HubTheme.emerald
                                    : activePlayerColor,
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
                          '${AppL10n.t('위험도', 'RISK', 'RISK')} ${(dangerRatio * 100).round()}%',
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
                        AppL10n.t('남은 이', 'LEFT', 'NATIRA'),
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: HubTheme.mist,
                        ),
                      ),
                      Text(
                        '${_engine.remainingTeeth}/14',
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
              const SizedBox(height: 6),
              // Status Toast Line
              SizedBox(
                height: 26,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Center(
                    child: Text(
                      _statusMessage ??
                          AppL10n.t(
                            '악어 이빨 중 하나를 조심스럽게 눌러보세요!',
                            'Carefully press one alligator tooth!',
                            'Maingat na pindutin ang isang ngipin ng buwaya!',
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: _engine.isChomped
                            ? HubTheme.coral
                            : HubTheme.gold,
                      ),
                    ),
                  ),
                ),
              ),
              // Party Player Strip (when in Party Mode)
              if (_engine.isStarted && !isSolo)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: List<Widget>.generate(_engine.partyPlayers, (p) {
                      final isTurn =
                          !_engine.isChomped && _engine.currentPlayer == p;
                      final isBitten = _engine.chompedPlayer == p;
                      final c = Color(CrocDentistEngine.playerColors[p]);
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isBitten
                              ? HubTheme.danger
                              : (isTurn
                                  ? c
                                  : HubTheme.cabinSurface),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isBitten
                                ? HubTheme.danger
                                : (isTurn ? c : HubTheme.cabinBorder),
                          ),
                        ),
                        child: Text(
                          isBitten ? 'P${p + 1} 🐊' : 'P${p + 1}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: (isTurn || isBitten)
                                ? HubTheme.cabinBg
                                : HubTheme.mist,
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              // Big Interactive Alligator Head & 14 Teeth
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: _CrocodileHeadWidget(
                      engine: _engine,
                      onToothTap: _onToothTap,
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
        // Lobby Overlay
        if (!_engine.isStarted) _buildLobbyOverlay(),
        // Pause Overlay
        if (_isPaused && _engine.isStarted)
          Positioned.fill(
            child: GamePauseOverlay(
              gameTitle: AppL10n.t(
                '악어 이빨 룰렛',
                'Croc Dentist Roulette',
                'Croc Dentist Roulette',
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
    if (_engine.isPerfectRound) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          key: const ValueKey('croc_next_round_btn'),
          onPressed: () {
            widget.host.playSfx(GameSfx.tap);
            setState(() {
              _engine.advanceAfterPerfect();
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
            AppL10n.t(
              '다음 라운드 도전!',
              'Next Round!',
              'Susunod na Round!',
            ),
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
          ),
        ),
      );
    }

    if (_engine.isChomped) {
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
              key: const ValueKey('croc_retry_btn'),
              onPressed: () {
                widget.host.playSfx(GameSfx.tap);
                setState(() {
                  if (isSolo) {
                    _engine.startGame(selectedMode: CrocMode.solo);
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
                    : AppL10n.t('새 라운드 시작!', 'New Party Round!', 'Bagong Round!'),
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
                    AppL10n.t('현재 누적 Pot', 'Round Pot', 'Pusta Ngayon'),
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
              key: const ValueKey('croc_cashout_btn'),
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
                AppL10n.t(
                  '여기서 멈추기 (확정)',
                  'Cash Out & Next',
                  'Kunin ang Puntos',
                ),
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
              '폰을 돌려가며 P${_engine.currentPlayer + 1}이(가) 이빨을 누르세요!',
              'Pass the phone — Player ${_engine.currentPlayer + 1}\'s turn!',
              'Ipasa ang phone — Turn ni Player ${_engine.currentPlayer + 1}!',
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
                    color: HubTheme.emerald.withValues(alpha: 0.65),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('🐊', style: TextStyle(fontSize: 46)),
                    const SizedBox(height: 4),
                    Text(
                      AppL10n.t(
                        '악어 이빨 룰렛',
                        'Croc Dentist Roulette',
                        'Croc Dentist Roulette',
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
                        '14개의 악어 이빨 중 단 1개의 충치를 피해 눌러보세요!',
                        'Press safe teeth and dodge the 1 sore tooth!',
                        'Pindutin ang ligtas na ngipin at iwasan ang masakit!',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12.5, color: HubTheme.mist),
                    ),
                    const SizedBox(height: 16),
                    // Solo vs Party Segmented Toggle
                    Row(
                      children: [
                        Expanded(
                          child: _ModeCardBtn(
                            key: const ValueKey('croc_mode_solo'),
                            selected: _lobbyMode == CrocMode.solo,
                            icon: Icons.person_rounded,
                            label: AppL10n.t('솔로 챌린지', 'Solo Risk', 'Solo'),
                            accent: HubTheme.emerald,
                            onTap: () =>
                                setState(() => _lobbyMode = CrocMode.solo),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ModeCardBtn(
                            key: const ValueKey('croc_mode_party'),
                            selected: _lobbyMode == CrocMode.party,
                            icon: Icons.groups_rounded,
                            label: AppL10n.t('파티 복불복', 'Party 2–6P', 'Party 2–6P'),
                            accent: HubTheme.gold,
                            onTap: () =>
                                setState(() => _lobbyMode = CrocMode.party),
                          ),
                        ),
                      ],
                    ),
                    if (_lobbyMode == CrocMode.party) ...[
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
                                key: ValueKey('croc_players_$n'),
                                onTap: () => setState(() => _lobbyPlayers = n),
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  width: 42,
                                  height: 36,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: _lobbyPlayers == n
                                        ? HubTheme.gold
                                        : HubTheme.cabinSurface,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: _lobbyPlayers == n
                                          ? HubTheme.gold
                                          : HubTheme.cabinBorder,
                                    ),
                                  ),
                                  child: Text(
                                    '${n}P',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                      color: _lobbyPlayers == n
                                          ? HubTheme.cabinBg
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
                        key: const ValueKey('croc_start_btn'),
                        onPressed: _startSelectedMode,
                        style: FilledButton.styleFrom(
                          backgroundColor: HubTheme.emerald,
                          foregroundColor: HubTheme.cabinBg,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          AppL10n.t('진료 시작하기!', 'Open Wide!', 'Simulan Na!'),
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

class _ModeCardBtn extends StatelessWidget {
  const _ModeCardBtn({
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

class _CrocodileHeadWidget extends StatelessWidget {
  const _CrocodileHeadWidget({
    required this.engine,
    required this.onToothTap,
  });

  final CrocDentistEngine engine;
  final ValueChanged<int> onToothTap;

  @override
  Widget build(BuildContext context) {
    final chomped = engine.isChomped;
    final suspense = engine.remainingTeeth <= 5 && !chomped;

    return Container(
      constraints: const BoxConstraints(maxWidth: 360, maxHeight: 420),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Upper Snout + Expressive Cartoon Eyes
          Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF22C55E), Color(0xFF15803D)],
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(44),
                bottom: Radius.circular(12),
              ),
              border: Border.all(color: const Color(0xFF86EFAC), width: 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 14,
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _CrocEye(angry: chomped, nervous: suspense),
                    Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Color(0xFF064E3B),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Color(0xFF064E3B),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    _CrocEye(angry: chomped, nervous: suspense),
                  ],
                ),
              ],
            ),
          ),
          // Jaw Cavity + 7 Upper Teeth + Tongue + 7 Lower Teeth
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutBack,
            padding: EdgeInsets.symmetric(
              horizontal: 14,
              vertical: chomped ? 6 : 16,
            ),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF7F1D1D),
                  Color(0xFF991B1B),
                  Color(0xFF5C1111),
                ],
              ),
              border: Border.symmetric(
                vertical: BorderSide(
                  color: chomped ? HubTheme.danger : const Color(0xFF16A34A),
                  width: 5,
                ),
              ),
            ),
            child: Column(
              children: [
                // Upper 7 Teeth (indices 0..6)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (var i = 0; i < 7; i++)
                      _CrocToothButton(
                        key: ValueKey('croc_tooth_$i'),
                        isUpper: true,
                        pressed: engine.pressed[i],
                        isSoreReveal: chomped && engine.soreToothIndex == i,
                        onTap: () => onToothTap(i),
                      ),
                  ],
                ),
                // Mouth center / Tongue / CHOMP flash
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: chomped ? 36 : 86,
                  alignment: Alignment.center,
                  child: chomped
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: HubTheme.danger,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'CHOMP!!',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2.0,
                              color: Colors.white,
                            ),
                          ),
                        )
                      : Container(
                          width: 150,
                          height: 40,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFB7185), Color(0xFFE11D48)],
                            ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                ),
                // Lower 7 Teeth (indices 7..13)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (var i = 7; i < 14; i++)
                      _CrocToothButton(
                        key: ValueKey('croc_tooth_$i'),
                        isUpper: false,
                        pressed: engine.pressed[i],
                        isSoreReveal: chomped && engine.soreToothIndex == i,
                        onTap: () => onToothTap(i),
                      ),
                  ],
                ),
              ],
            ),
          ),
          // Lower Scaly Jaw Rim
          Container(
            height: 38,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF16A34A), Color(0xFF14532D)],
              ),
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(36),
                top: Radius.circular(8),
              ),
              border: Border.all(color: const Color(0xFF86EFAC), width: 2),
            ),
          ),
        ],
      ),
    );
  }
}

class _CrocEye extends StatelessWidget {
  const _CrocEye({required this.angry, required this.nervous});

  final bool angry;
  final bool nervous;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF14532D), width: 3),
      ),
      alignment: nervous ? Alignment.bottomCenter : Alignment.center,
      child: Container(
        width: angry ? 12 : 18,
        height: angry ? 24 : 18,
        margin: EdgeInsets.only(bottom: nervous ? 6 : 0),
        decoration: BoxDecoration(
          color: angry ? HubTheme.danger : const Color(0xFF0F172A),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class _CrocToothButton extends StatelessWidget {
  const _CrocToothButton({
    super.key,
    required this.isUpper,
    required this.pressed,
    required this.isSoreReveal,
    required this.onTap,
  });

  final bool isUpper;
  final bool pressed;
  final bool isSoreReveal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: pressed ? null : onTap,
      child: SizedBox(
        width: 38,
        height: 52,
        child: Align(
          alignment: isUpper ? Alignment.topCenter : Alignment.bottomCenter,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 34,
            height: pressed ? 18 : 46,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isSoreReveal
                    ? const [Color(0xFFFCA5A5), Color(0xFFDC2626)]
                    : (pressed
                        ? const [Color(0xFF9CA3AF), Color(0xFF6B7280)]
                        : const [Color(0xFFFFFDF7), Color(0xFFE7DFC8)]),
              ),
              borderRadius: isUpper
                  ? const BorderRadius.vertical(
                      top: Radius.circular(6),
                      bottom: Radius.circular(14),
                    )
                  : const BorderRadius.vertical(
                      top: Radius.circular(14),
                      bottom: Radius.circular(6),
                    ),
              border: Border.all(
                color: isSoreReveal
                    ? Colors.white
                    : (pressed
                        ? const Color(0xFF4B5563)
                        : const Color(0xFFD4C5A1)),
                width: 1.6,
              ),
              boxShadow: pressed
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 4,
                        offset: Offset(0, isUpper ? 3 : -2),
                      ),
                    ],
            ),
            alignment: Alignment.center,
            child: isSoreReveal
                ? const Icon(Icons.bolt_rounded, color: Colors.white, size: 16)
                : null,
          ),
        ),
      ),
    );
  }
}
