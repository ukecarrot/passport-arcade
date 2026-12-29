import 'package:material_ui/material_ui.dart';

import '../../hub/theme/hub_theme.dart';
import '../../hub/widgets/game_shell.dart';
import '../../hub_sdk/hub_sdk.dart';
import 'metro_link_engine.dart';
import 'metro_link_painter.dart';

class MetroLinkScreen extends StatefulWidget {
  const MetroLinkScreen({super.key, required this.host});

  final GameHostBridge host;

  @override
  State<MetroLinkScreen> createState() => _MetroLinkScreenState();
}

class _MetroLinkScreenState extends State<MetroLinkScreen> {
  final MetroLinkEngine _engine = MetroLinkEngine();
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

  MetroCell? _offsetToCell(Offset localPos, double boardWidth) {
    final n = _engine.stage.gridSize;
    final cellSize = boardWidth / n;
    final c = (localPos.dx / cellSize).floor();
    final r = (localPos.dy / cellSize).floor();
    if (r < 0 || r >= n || c < 0 || c >= n) return null;
    return MetroCell(r, c);
  }

  Future<void> _onStageCleared() async {
    widget.host.playSfx(GameSfx.clear);
    widget.host.triggerHaptic(GameHaptic.heavy);
    await widget.host.submitScore(_engine.totalScore);
    await widget.host.saveGameState(_engine.toJson());

    if (_engine.clearedStages.length >= 3 &&
        !widget.host.isStampUnlocked('metro_first_line')) {
      widget.host.unlockStamp('metro_first_line');
    }
    if (_engine.perfectStages.length >= 3 &&
        !widget.host.isStampUnlocked('metro_perfect_grid')) {
      widget.host.unlockStamp('metro_perfect_grid');
    }
    if (_engine.clearedStages.length >= 10 &&
        !widget.host.isStampUnlocked('metro_world_tour')) {
      widget.host.unlockStamp('metro_world_tour');
    }
  }

  void _selectStage(int index) {
    widget.host.playSfx(GameSfx.tap);
    widget.host.triggerHaptic(GameHaptic.selection);
    setState(() {
      _engine.loadStage(index);
      _isPaused = false;
    });
    widget.host.saveGameState(_engine.toJson());
  }

  void _useHint() {
    if (_engine.applyHint()) {
      widget.host.playSfx(GameSfx.pickup);
      widget.host.triggerHaptic(GameHaptic.medium);
      if (_engine.stageCleared) {
        _onStageCleared();
      }
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = _engine.stage;
    final coveragePct =
        ((_engine.filledCells / _engine.totalCells) * 100).round();

    return Stack(
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF09111F), Color(0xFF101C32), Color(0xFF0A1120)],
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
                leadingTitle: '메트로 노선 퍼즐',
                centerWidget: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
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
                            'STAGE ${st.index + 1}/${MetroLinkEngine.stages.length} · ${st.cityCode}',
                            style: const TextStyle(
                              fontSize: 9,
                              letterSpacing: 1.2,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF38BDF8),
                            ),
                          ),
                          Text(
                            '${st.cityKorean} 메트로 (${st.gridSize}×${st.gridSize})',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              color: HubTheme.cream,
                              height: 1.15,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${_engine.totalScore}점',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: HubTheme.gold,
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
                    color: HubTheme.cabinCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: HubTheme.cabinBorder),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        '개통률',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: HubTheme.mist,
                        ),
                      ),
                      Text(
                        '$coveragePct%',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: coveragePct == 100
                              ? HubTheme.emerald
                              : HubTheme.gold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // City Stage Selector Strip
              SizedBox(
                height: 36,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: MetroLinkEngine.stages.length,
                  itemBuilder: (context, idx) {
                    final s = MetroLinkEngine.stages[idx];
                    final isCurrent = idx == _engine.currentStageIndex;
                    final isDone = _engine.clearedStages.contains(idx);
                    final isPerfect = _engine.perfectStages.contains(idx);
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        key: ValueKey('metro_stage_$idx'),
                        onTap: () => _selectStage(idx),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? const Color(0xFF38BDF8)
                                : (isDone
                                    ? HubTheme.emerald.withValues(alpha: 0.16)
                                    : HubTheme.cabinSurface),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isCurrent
                                  ? const Color(0xFF38BDF8)
                                  : (isDone
                                      ? HubTheme.emerald.withValues(alpha: 0.6)
                                      : HubTheme.cabinBorder),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isPerfect)
                                const Padding(
                                  padding: EdgeInsets.only(right: 4),
                                  child: Icon(
                                    Icons.star_rounded,
                                    size: 13,
                                    color: HubTheme.gold,
                                  ),
                                ),
                              Text(
                                '${idx + 1}. ${s.cityKorean}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: isCurrent
                                      ? HubTheme.cabinBg
                                      : HubTheme.cream,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              // Line Progress Indicator
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '연결 노선 ${_engine.connectedLineCount}/${st.lines.length}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: HubTheme.mist,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Flexible(
                      child: Text(
                        '같은 번호 역을 드래그해 선로 연결',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: HubTheme.mist),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Interactive Subway Grid Board
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: AspectRatio(
                      aspectRatio: 1.0,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final boardW = constraints.maxWidth;
                          return Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: HubTheme.cabinCard,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: const Color(0xFF38BDF8)
                                    .withValues(alpha: 0.45),
                                width: 2.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  blurRadius: 20,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: GestureDetector(
                              key: const ValueKey('metro_board'),
                              behavior: HitTestBehavior.opaque,
                              onPanStart: (details) {
                                final innerW = boardW - 20;
                                final cell =
                                    _offsetToCell(details.localPosition, innerW);
                                if (cell != null && _engine.beginDrag(cell)) {
                                  widget.host
                                      .triggerHaptic(GameHaptic.selection);
                                  setState(() {});
                                }
                              },
                              onPanUpdate: (details) {
                                final innerW = boardW - 20;
                                final cell =
                                    _offsetToCell(details.localPosition, innerW);
                                if (cell != null) {
                                  final res = _engine.extendDrag(cell);
                                  if (res.changed) {
                                    if (res.stageCompleted) {
                                      _onStageCleared();
                                    } else if (res.lineCompleted) {
                                      widget.host.playSfx(GameSfx.pickup);
                                      widget.host
                                          .triggerHaptic(GameHaptic.medium);
                                    } else {
                                      widget.host
                                          .triggerHaptic(GameHaptic.selection);
                                    }
                                    setState(() {});
                                  }
                                }
                              },
                              onPanEnd: (_) {
                                _engine.endDrag();
                                setState(() {});
                              },
                              onPanCancel: () {
                                _engine.endDrag();
                                setState(() {});
                              },
                              child: CustomPaint(
                                painter: MetroLinkPainter(engine: _engine),
                                child: const SizedBox.expand(),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
              // Bottom Action Controls
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('metro_reset_btn'),
                        onPressed: () {
                          widget.host.playSfx(GameSfx.tap);
                          setState(() => _engine.clearStageBoard());
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: HubTheme.cream,
                          side: const BorderSide(color: HubTheme.cabinBorder),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: const Icon(Icons.refresh_rounded, size: 19),
                        label: const Text(
                          '선로 비우기',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        key: const ValueKey('metro_hint_btn'),
                        onPressed: _engine.stageCleared ? null : _useHint,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF38BDF8),
                          foregroundColor: HubTheme.cabinBg,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: const Icon(Icons.lightbulb_rounded, size: 19),
                        label: const Text(
                          '노선 힌트',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // Stage Clear Banner Modal
        if (_engine.stageCleared)
          Positioned.fill(
            child: ColoredBox(
              color: HubTheme.cabinBg.withValues(alpha: 0.82),
              child: Center(
                child: Container(
                  width: 310,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: HubTheme.cabinCard,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: _engine.lastClearWasPerfect
                          ? HubTheme.gold
                          : const Color(0xFF38BDF8),
                      width: 1.6,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _engine.lastClearWasPerfect
                            ? Icons.stars_rounded
                            : Icons.subway_rounded,
                        size: 48,
                        color: _engine.lastClearWasPerfect
                            ? HubTheme.gold
                            : const Color(0xFF38BDF8),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${st.cityKorean} 노선 개통 완료!',
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          color: HubTheme.cream,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _engine.lastClearWasPerfect
                            ? '★ 100% 모든 칸을 빈틈없이 연결했습니다! (+100 보너스)'
                            : '노선 연결 완료! 모든 칸을 채우면 ★완벽 개통 보너스를 얻어요.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: HubTheme.mist,
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          key: const ValueKey('metro_next_btn'),
                          onPressed: () {
                            final next = (_engine.currentStageIndex + 1) %
                                MetroLinkEngine.stages.length;
                            _selectStage(next);
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF38BDF8),
                            foregroundColor: HubTheme.cabinBg,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.arrow_forward_rounded),
                          label: Text(
                            _engine.currentStageIndex + 1 <
                                    MetroLinkEngine.stages.length
                                ? '다음 도시로 이동'
                                : '첫 도시부터 다시 도전',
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
        // Pause Overlay
        if (_isPaused && !_engine.stageCleared)
          Positioned.fill(
            child: GamePauseOverlay(
              gameTitle: '메트로 노선 퍼즐',
              onResume: () {
                widget.host.playSfx(GameSfx.tap);
                setState(() => _isPaused = false);
              },
              onRestart: () {
                widget.host.playSfx(GameSfx.tap);
                setState(() {
                  _engine.clearStageBoard();
                  _isPaused = false;
                });
              },
              onExit: widget.host.exitToHub,
            ),
          ),
      ],
    );
  }
}
