import 'package:material_ui/material_ui.dart';

import '../../hub/theme/hub_theme.dart';
import '../../hub/widgets/game_shell.dart';
import '../../hub_sdk/hub_sdk.dart';
import 'sudoku_engine.dart';

class SkySudokuScreen extends StatefulWidget {
  const SkySudokuScreen({super.key, required this.host});

  final GameHostBridge host;

  @override
  State<SkySudokuScreen> createState() => _SkySudokuScreenState();
}

class _SkySudokuScreenState extends State<SkySudokuScreen> {
  final SkySudokuEngine _engine = SkySudokuEngine();
  bool _isPaused = false;

  @override
  void initState() {
    super.initState();
    final saved = widget.host.loadGameState();
    if (saved != null) {
      _engine.loadFromJson(saved);
    }
    widget.host.recordSessionStarted();
  }

  Future<void> _persistProgress() async {
    await widget.host.saveGameState(_engine.toJson());
  }

  Future<void> _onStageCleared() async {
    widget.host.playSfx(GameSfx.achievement);
    widget.host.triggerHaptic(GameHaptic.heavy);
    await widget.host.submitScore(_engine.totalScore);
    await _persistProgress();

    if (_engine.clearedStages.length >= 5 &&
        !widget.host.isStampUnlocked('sudoku_economy_clear')) {
      widget.host.unlockStamp('sudoku_economy_clear');
    }
    if (_engine.flawlessStages.isNotEmpty &&
        !widget.host.isStampUnlocked('sudoku_no_mistake')) {
      widget.host.unlockStamp('sudoku_no_mistake');
    }
    if (_engine.clearedStages.length >= 30 &&
        !widget.host.isStampUnlocked('sudoku_master_30')) {
      widget.host.unlockStamp('sudoku_master_30');
    }
  }

  void _onNumberPressed(int digit) {
    final result = _engine.inputDigit(digit);
    switch (result) {
      case 'note':
        widget.host.playSfx(GameSfx.tap);
        widget.host.triggerHaptic(GameHaptic.selection);
      case 'correct':
        widget.host.playSfx(GameSfx.pickup);
        widget.host.triggerHaptic(GameHaptic.light);
      case 'wrong':
        widget.host.playSfx(GameSfx.error);
        widget.host.triggerHaptic(GameHaptic.heavy);
      case 'failed':
        widget.host.playSfx(GameSfx.gameOver);
        widget.host.triggerHaptic(GameHaptic.heavy);
      case 'cleared':
        _onStageCleared();
      default:
        return;
    }
    _persistProgress();
    setState(() {});
  }

  void _onHint() {
    final res = _engine.applyHint();
    if (res == 'noop') return;
    if (res == 'cleared') {
      _onStageCleared();
    } else {
      widget.host.playSfx(GameSfx.combo);
      widget.host.triggerHaptic(GameHaptic.medium);
      _persistProgress();
    }
    setState(() {});
  }

  void _selectStage(int index) {
    widget.host.playSfx(GameSfx.tap);
    widget.host.triggerHaptic(GameHaptic.selection);
    setState(() {
      _engine.loadStage(index);
      _isPaused = false;
    });
    _persistProgress();
  }

  void _showStageSelectorSheet() {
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
          expand: false,
          initialChildSize: 0.72,
          maxChildSize: 0.9,
          minChildSize: 0.45,
          builder: (ctx, scrollCtrl) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                child: Column(
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: HubTheme.cabinBorder,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '60 스테이지 선택',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: HubTheme.cream,
                          ),
                        ),
                        Text(
                          '클리어 ${_engine.clearedStages.length} / 60',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: HubTheme.gold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView(
                        controller: scrollCtrl,
                        children: [
                          for (var t = 0; t < SudokuTier.values.length; t++) ...[
                            _buildTierSection(
                              ctx,
                              SudokuTier.values[t],
                              t * 15,
                              (t + 1) * 15,
                            ),
                            const SizedBox(height: 16),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildTierSection(
    BuildContext ctx,
    SudokuTier tier,
    int startIdx,
    int endIdx,
  ) {
    final c = Color(tier.colorValue);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Text(
              '${tier.koreanName} (${tier.englishLabel}) · Stage ${startIdx + 1}–$endIdx',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: c,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: endIdx - startIdx,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 5,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 1.25,
          ),
          itemBuilder: (_, offset) {
            final idx = startIdx + offset;
            final isCurrent = idx == _engine.currentStageIndex;
            final isCleared = _engine.clearedStages.contains(idx);
            return InkWell(
              key: ValueKey('sudoku_pick_stage_$idx'),
              onTap: () {
                Navigator.of(ctx).pop();
                _selectStage(idx);
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isCurrent
                      ? c
                      : (isCleared
                          ? c.withValues(alpha: 0.18)
                          : HubTheme.cabinSurface),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isCurrent || isCleared ? c : HubTheme.cabinBorder,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${idx + 1}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: isCurrent ? HubTheme.cabinBg : HubTheme.cream,
                      ),
                    ),
                    if (isCleared && !isCurrent) ...[
                      const SizedBox(width: 2),
                      Icon(Icons.check_rounded, size: 13, color: c),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tier = _engine.spec.tier;
    final tierColor = Color(tier.colorValue);
    final sel = _engine.selectedCell;
    final selRow = sel != null ? sel ~/ 9 : -1;
    final selCol = sel != null ? sel % 9 : -1;
    final selBox = sel != null ? (selRow ~/ 3) * 3 + (selCol ~/ 3) : -1;
    final selDigit = sel != null ? _engine.board[sel] : 0;

    return Stack(
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0A1120), Color(0xFF131E35), Color(0xFF0A1120)],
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
                leadingTitle: '스카이 스도쿠 60',
                centerWidget: InkWell(
                  key: const ValueKey('sudoku_stage_picker_btn'),
                  onTap: _showStageSelectorSheet,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: HubTheme.cabinCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: tierColor.withValues(alpha: 0.6),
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
                                '${tier.koreanName} · ${tier.englishLabel}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                  color: tierColor,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      'STAGE ${_engine.currentStageIndex + 1} / 60',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w900,
                                        color: HubTheme.cream,
                                        height: 1.15,
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.arrow_drop_down_rounded,
                                    color: HubTheme.gold,
                                    size: 18,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${_engine.clearedStages.length}/60',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: HubTheme.gold,
                          ),
                        ),
                      ],
                    ),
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
                      color: _engine.mistakes >= 2
                          ? HubTheme.danger
                          : HubTheme.cabinBorder,
                    ),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        '실수',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: HubTheme.mist,
                        ),
                      ),
                      Text(
                        '${_engine.mistakes}/${SkySudokuEngine.maxMistakes}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: _engine.mistakes >= 2
                              ? HubTheme.danger
                              : HubTheme.cream,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              // 9x9 Sudoku Grid Board
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: AspectRatio(
                      aspectRatio: 1.0,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0E1729),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(0xFFC5965F),
                            width: 2.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.45),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            for (var r = 0; r < 9; r++)
                              Expanded(
                                child: Row(
                                  children: [
                                    for (var c = 0; c < 9; c++)
                                      Expanded(
                                        child: _buildCell(
                                          r,
                                          c,
                                          selRow,
                                          selCol,
                                          selBox,
                                          selDigit,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Tool Action Bar: Undo / Erase / Notes / Hint
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    _ToolBtn(
                      key: const ValueKey('sudoku_undo_btn'),
                      icon: Icons.undo_rounded,
                      label: '되돌리기',
                      active: false,
                      onTap: () {
                        if (_engine.undo()) {
                          widget.host.playSfx(GameSfx.tap);
                          _persistProgress();
                          setState(() {});
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    _ToolBtn(
                      key: const ValueKey('sudoku_erase_btn'),
                      icon: Icons.backspace_outlined,
                      label: '지우기',
                      active: false,
                      onTap: () {
                        if (_engine.eraseSelected()) {
                          widget.host.playSfx(GameSfx.tap);
                          _persistProgress();
                          setState(() {});
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    _ToolBtn(
                      key: const ValueKey('sudoku_notes_btn'),
                      icon: Icons.edit_note_rounded,
                      label: _engine.notesMode ? '메모 ON' : '메모 OFF',
                      active: _engine.notesMode,
                      onTap: () {
                        widget.host.playSfx(GameSfx.tap);
                        widget.host.triggerHaptic(GameHaptic.selection);
                        setState(() => _engine.notesMode = !_engine.notesMode);
                      },
                    ),
                    const SizedBox(width: 8),
                    _ToolBtn(
                      key: const ValueKey('sudoku_hint_btn'),
                      icon: Icons.lightbulb_outline_rounded,
                      label: '힌트',
                      active: false,
                      onTap: _onHint,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // 1..9 Number Pad
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                child: Row(
                  children: [
                    for (var d = 1; d <= 9; d++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2.5),
                          child: _buildDigitKey(d),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // Stage Cleared Overlay
        if (_engine.isStageCleared)
          Positioned.fill(
            child: ColoredBox(
              color: HubTheme.cabinBg.withValues(alpha: 0.84),
              child: Center(
                child: Container(
                  width: 312,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: HubTheme.cabinCard,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: HubTheme.gold, width: 1.6),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.workspace_premium_rounded,
                        color: HubTheme.gold,
                        size: 48,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'STAGE ${_engine.currentStageIndex + 1} 클리어!',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: HubTheme.cream,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _engine.mistakes == 0
                            ? '★ 무실수 퍼펙트 클리어! (+50 보너스)'
                            : '${tier.koreanName} 난이도를 완료했습니다!',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: HubTheme.mist,
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          key: const ValueKey('sudoku_next_stage_btn'),
                          onPressed: () {
                            final next = (_engine.currentStageIndex + 1) %
                                SkySudokuEngine.totalStages;
                            _selectStage(next);
                          },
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
                            'STAGE ${((_engine.currentStageIndex + 1) % 60) + 1} 도전하기',
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: widget.host.exitToHub,
                        child: const Text(
                          '허브로 돌아가기',
                          style: TextStyle(color: HubTheme.mist),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        // Mistake Limit Overlay
        if (_engine.isStageFailed)
          Positioned.fill(
            child: GameResultOverlay(
              headline: '실수 3회 초과',
              scoreValue: 'STAGE ${_engine.currentStageIndex + 1}',
              bestValue: '${_engine.clearedStages.length}/60 클리어',
              isNewBest: false,
              accentColor: HubTheme.coral,
              stats: [
                ('난이도', tier.koreanName),
                ('누적 점수', '${_engine.totalScore}점'),
              ],
              onRetry: () => _selectStage(_engine.currentStageIndex),
              onExit: widget.host.exitToHub,
            ),
          ),
        // Pause Overlay
        if (_isPaused && !_engine.isStageCleared && !_engine.isStageFailed)
          Positioned.fill(
            child: GamePauseOverlay(
              gameTitle: '스카이 스도쿠 60',
              onResume: () {
                widget.host.playSfx(GameSfx.tap);
                setState(() => _isPaused = false);
              },
              onRestart: () => _selectStage(_engine.currentStageIndex),
              onExit: widget.host.exitToHub,
            ),
          ),
      ],
    );
  }

  Widget _buildCell(
    int r,
    int c,
    int selRow,
    int selCol,
    int selBox,
    int selDigit,
  ) {
    final idx = r * 9 + c;
    final val = _engine.board[idx];
    final given = _engine.isGiven(idx);
    final wrong = _engine.isCellWrong(idx);
    final box = (r ~/ 3) * 3 + (c ~/ 3);
    final isSelected = idx == _engine.selectedCell;
    final isPeer = !isSelected &&
        _engine.selectedCell != null &&
        (r == selRow || c == selCol || box == selBox);
    final isSameNum =
        !isSelected && selDigit != 0 && val == selDigit && !wrong;

    Color bg = const Color(0xFF131F36);
    if (isPeer) bg = const Color(0xFF1B2B4B);
    if (isSameNum) bg = HubTheme.gold.withValues(alpha: 0.24);
    if (isSelected) bg = HubTheme.gold.withValues(alpha: 0.36);
    if (wrong) bg = HubTheme.danger.withValues(alpha: 0.32);

    return GestureDetector(
      key: ValueKey('sudoku_cell_$idx'),
      onTap: () {
        widget.host.triggerHaptic(GameHaptic.selection);
        setState(() => _engine.selectCell(idx));
      },
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          border: Border(
            right: BorderSide(
              color: (c == 2 || c == 5)
                  ? const Color(0xFFC5965F)
                  : const Color(0xFF243452),
              width: (c == 2 || c == 5) ? 1.8 : 0.6,
            ),
            bottom: BorderSide(
              color: (r == 2 || r == 5)
                  ? const Color(0xFFC5965F)
                  : const Color(0xFF243452),
              width: (r == 2 || r == 5) ? 1.8 : 0.6,
            ),
          ),
        ),
        child: val != 0
            ? Center(
                child: Text(
                  '$val',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: given ? FontWeight.w900 : FontWeight.w700,
                    color: wrong
                        ? const Color(0xFFFF8A80)
                        : (given ? HubTheme.cream : const Color(0xFF5EEAD4)),
                  ),
                ),
              )
            : _engine.notesMasks[idx] != 0
                ? Padding(
                    padding: const EdgeInsets.all(2),
                    child: GridView.count(
                      crossAxisCount: 3,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        for (var n = 1; n <= 9; n++)
                          Center(
                            child: Text(
                              _engine.hasNote(idx, n) ? '$n' : '',
                              style: const TextStyle(
                                fontSize: 8,
                                fontWeight: FontWeight.w700,
                                color: HubTheme.mist,
                              ),
                            ),
                          ),
                      ],
                    ),
                  )
                : null,
      ),
    );
  }

  Widget _buildDigitKey(int digit) {
    final remaining = _engine.remainingCountForDigit(digit);
    final done = remaining == 0;
    return Material(
      color: done ? HubTheme.cabinSurface.withValues(alpha: 0.4) : HubTheme.cabinCard,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: ValueKey('sudoku_key_$digit'),
        onTap: done ? null : () => _onNumberPressed(digit),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: done
                  ? HubTheme.cabinBorder.withValues(alpha: 0.4)
                  : HubTheme.gold.withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$digit',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: done
                      ? HubTheme.mist.withValues(alpha: 0.3)
                      : HubTheme.cream,
                ),
              ),
              Text(
                '$remaining',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: done
                      ? Colors.transparent
                      : HubTheme.gold.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolBtn extends StatelessWidget {
  const _ToolBtn({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: active ? HubTheme.gold : HubTheme.cabinCard,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: active ? HubTheme.gold : HubTheme.cabinBorder,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: active ? HubTheme.cabinBg : HubTheme.cream,
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: active ? HubTheme.cabinBg : HubTheme.mist,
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
