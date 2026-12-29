import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../hub/theme/hub_theme.dart';
import '../../hub/widgets/game_shell.dart';
import '../../hub_sdk/hub_sdk.dart';
import 'packer_engine.dart';

class CarryOnPackerScreen extends StatefulWidget {
  const CarryOnPackerScreen({super.key, required this.host});

  final GameHostBridge host;

  @override
  State<CarryOnPackerScreen> createState() => _CarryOnPackerScreenState();
}

class _CarryOnPackerScreenState extends State<CarryOnPackerScreen> {
  final CarryOnPackerEngine _engine = CarryOnPackerEngine();
  final GlobalKey _boardKey = GlobalKey();

  int? _selectedTrayIndex;
  int? _draggingTrayIndex;
  Offset? _dragGlobalPos;
  (int row, int col)? _hoverAnchor;

  Set<int> _flashRows = {};
  Set<int> _flashCols = {};
  String? _bannerText;
  Timer? _flashTimer;

  bool _isPaused = false;
  bool _isNewBest = false;

  @override
  void initState() {
    super.initState();
    final saved = widget.host.loadGameState();
    if (saved != null && _engine.loadFromJson(saved)) {
      _bannerText = '이전 수하물을 이어서 정리합니다!';
      _clearBannerSoon();
    } else {
      widget.host.recordSessionStarted();
    }
  }

  void _clearBannerSoon() {
    _flashTimer?.cancel();
    _flashTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) {
        setState(() {
          _flashRows = {};
          _flashCols = {};
          _bannerText = null;
        });
      }
    });
  }

  void _restart() {
    widget.host.playSfx(GameSfx.tap);
    widget.host.triggerHaptic(GameHaptic.medium);
    widget.host.recordSessionStarted();
    widget.host.saveGameState(null);
    setState(() {
      _engine.reset();
      _selectedTrayIndex = null;
      _draggingTrayIndex = null;
      _dragGlobalPos = null;
      _hoverAnchor = null;
      _flashRows = {};
      _flashCols = {};
      _bannerText = null;
      _isPaused = false;
      _isNewBest = false;
    });
  }

  double _boardCellSize() {
    final renderBox =
        _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || renderBox.size.width <= 0) return 34.0;
    return (renderBox.size.width / CarryOnPackerEngine.boardSize)
        .clamp(24.0, 64.0);
  }

  (int row, int col)? _globalOffsetToBoardAnchor(
    Offset globalPos,
    TravelItemPiece piece,
  ) {
    final renderBox =
        _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return null;
    // Lift preview slightly above finger so thumb never obscures cells
    final local = renderBox.globalToLocal(globalPos.translate(0, -68));
    final cellSize = renderBox.size.width / CarryOnPackerEngine.boardSize;
    if (local.dx < -cellSize ||
        local.dy < -cellSize ||
        local.dx > renderBox.size.width + cellSize ||
        local.dy > renderBox.size.height + cellSize) {
      return null;
    }
    final exactCol = (local.dx / cellSize) - (piece.cols / 2.0);
    final exactRow = (local.dy / cellSize) - (piece.rows / 2.0);
    final roundRow = exactRow.round();
    final roundCol = exactCol.round();

    if (_engine.canPlace(piece, roundRow, roundCol)) {
      return (roundRow, roundCol);
    }

    // Smart magnetic snap: if slightly misaligned near a valid slot (<= 0.78 cells),
    // snap smoothly to the closest legal cell so tight gaps feel effortless.
    (int, int)? bestSnap;
    double bestDistSq = 0.78 * 0.78;
    for (int dr = -1; dr <= 1; dr++) {
      for (int dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final candR = roundRow + dr;
        final candC = roundCol + dc;
        if (!_engine.canPlace(piece, candR, candC)) continue;
        final dR = candR - exactRow;
        final dC = candC - exactCol;
        final distSq = dR * dR + dC * dC;
        if (distSq <= bestDistSq) {
          bestDistSq = distSq;
          bestSnap = (candR, candC);
        }
      }
    }
    return bestSnap ?? (roundRow, roundCol);
  }

  void _clearDragState() {
    _draggingTrayIndex = null;
    _dragGlobalPos = null;
    _hoverAnchor = null;
  }

  Future<void> _commitPlacement(int trayIndex, int row, int col) async {
    final result = _engine.placeFromTray(trayIndex, row, col);
    if (!result.placed) {
      widget.host.playSfx(GameSfx.error);
      widget.host.triggerHaptic(GameHaptic.light);
      if (mounted) {
        setState(_clearDragState);
      }
      return;
    }

    if (result.totalLinesCleared > 0) {
      widget.host.playSfx(
        result.totalLinesCleared >= 2 ? GameSfx.combo : GameSfx.clear,
      );
      widget.host.triggerHaptic(GameHaptic.heavy);
      _flashRows = result.clearedRows.toSet();
      _flashCols = result.clearedCols.toSet();
      _bannerText = result.totalLinesCleared >= 2
          ? '${result.totalLinesCleared}줄 동시 정리! +${result.pointsGained}'
          : (result.streak >= 2
              ? '연속 정리 x${result.streak}! +${result.pointsGained}'
              : '수하물 정리 완료! +${result.pointsGained}');
      _clearBannerSoon();
    } else {
      widget.host.playSfx(GameSfx.tap);
      widget.host.triggerHaptic(GameHaptic.light);
    }

    // Check Passport Stamps
    if (_engine.score >= 500 &&
        !widget.host.isStampUnlocked('pack_tidy_traveler')) {
      widget.host.unlockStamp('pack_tidy_traveler');
    }
    if (result.totalLinesCleared >= 2 &&
        !widget.host.isStampUnlocked('pack_double_zip')) {
      widget.host.unlockStamp('pack_double_zip');
    }
    if (_engine.score >= 2000 &&
        !widget.host.isStampUnlocked('pack_master_packer')) {
      widget.host.unlockStamp('pack_master_packer');
    }

    final isNew = await widget.host.submitScore(_engine.score);
    if (isNew) _isNewBest = true;

    if (result.isGameOver) {
      widget.host.playSfx(GameSfx.gameOver);
      widget.host.triggerHaptic(GameHaptic.heavy);
      await widget.host.saveGameState(null);
    } else {
      await widget.host.saveGameState(_engine.toJson());
    }

    if (mounted) {
      setState(() {
        _selectedTrayIndex = null;
        _clearDragState();
      });
    }
  }

  void _onUseReroll() {
    if (_engine.useRerollToken()) {
      widget.host.playSfx(GameSfx.pickup);
      widget.host.triggerHaptic(GameHaptic.medium);
      widget.host.saveGameState(_engine.toJson());
      setState(() {
        _selectedTrayIndex = null;
        _clearDragState();
        _bannerText = '새 여행 짐으로 재배치했습니다!';
      });
      _clearBannerSoon();
    } else {
      widget.host.playSfx(GameSfx.error);
    }
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activePiece = _draggingTrayIndex != null
        ? _engine.tray[_draggingTrayIndex!]
        : null;
    final previewCells = <(int, int)>{};
    final previewClearRows = <int>{};
    final previewClearCols = <int>{};

    if (activePiece != null && _hoverAnchor != null) {
      final (ar, ac) = _hoverAnchor!;
      if (_engine.canPlace(activePiece, ar, ac)) {
        for (final (dr, dc) in activePiece.cells) {
          previewCells.add((ar + dr, ac + dc));
        }
        final clears = _engine.previewClears(activePiece, ar, ac);
        previewClearRows.addAll(clears.rows);
        previewClearCols.addAll(clears.cols);
      }
    }

    return Stack(
      children: [
        // Cozy airport lounge wood-navy backdrop
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0E1729), Color(0xFF1A2236), Color(0xFF0C1220)],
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
                leadingTitle: '기내 수하물 패커',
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
                          const Text(
                            'PACK SCORE',
                            style: TextStyle(
                              fontSize: 9,
                              letterSpacing: 1.4,
                              fontWeight: FontWeight.w800,
                              color: HubTheme.gold,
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
                      if (_engine.streak >= 2)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: HubTheme.teal,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'STREAK x${_engine.streak}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: HubTheme.cabinBg,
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
                    color: HubTheme.cabinCard,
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
              // Status banner slot
              SizedBox(
                height: 28,
                child: Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: _bannerText != null
                        ? Container(
                            key: ValueKey(_bannerText),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: HubTheme.gold.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: HubTheme.gold.withValues(alpha: 0.6),
                              ),
                            ),
                            child: Text(
                              _bannerText!,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: HubTheme.gold,
                              ),
                            ),
                          )
                        : Text(
                            _selectedTrayIndex != null
                                ? '캐리어 칸을 탭해서 배치하세요'
                                : '짐을 드래그하거나 탭해 8×8 캐리어에 채우세요',
                            style: const TextStyle(
                              fontSize: 12,
                              color: HubTheme.mist,
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              // Carry-On Suitcase 8x8 Board
              Expanded(
                flex: 6,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: AspectRatio(
                      aspectRatio: 1.0,
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1F2D49),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: const Color(0xFFC5965F),
                            width: 3.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.45),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: GridView.builder(
                          key: _boardKey,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: CarryOnPackerEngine.boardSize *
                              CarryOnPackerEngine.boardSize,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: CarryOnPackerEngine.boardSize,
                            crossAxisSpacing: 4,
                            mainAxisSpacing: 4,
                          ),
                          itemBuilder: (context, index) {
                            final r = index ~/ CarryOnPackerEngine.boardSize;
                            final c = index % CarryOnPackerEngine.boardSize;
                            final cellVal = _engine.board[r][c];
                            final isPreview = previewCells.contains((r, c));
                            final willClear = previewClearRows.contains(r) ||
                                previewClearCols.contains(c);
                            final isFlashing = _flashRows.contains(r) ||
                                _flashCols.contains(c);

                            Color tileColor = const Color(0xFF111A2E);
                            Color borderColor = const Color(0xFF283A5E);

                            if (cellVal != 0) {
                              final p = CarryOnPackerEngine.pieceById(cellVal);
                              tileColor = Color(p.colorValue);
                              borderColor =
                                  Colors.white.withValues(alpha: 0.28);
                            }
                            if (isPreview && activePiece != null) {
                              tileColor = Color(activePiece.colorValue)
                                  .withValues(alpha: 0.72);
                              borderColor = HubTheme.cream;
                            }
                            if (willClear) {
                              borderColor = HubTheme.gold;
                            }
                            if (isFlashing) {
                              tileColor = HubTheme.gold;
                              borderColor = HubTheme.cream;
                            }

                            return GestureDetector(
                              key: ValueKey('packer_cell_${r}_$c'),
                              onTap: () {
                                if (_selectedTrayIndex != null) {
                                  _commitPlacement(_selectedTrayIndex!, r, c);
                                }
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 110),
                                decoration: BoxDecoration(
                                  color: tileColor,
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(
                                    color: borderColor,
                                    width: willClear ? 2.0 : 1.0,
                                  ),
                                  boxShadow: cellVal != 0 || isPreview
                                      ? [
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.25),
                                            blurRadius: 3,
                                            offset: const Offset(0, 2),
                                          ),
                                        ]
                                      : null,
                                ),
                                child: cellVal != 0
                                    ? Center(
                                        child: Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.22),
                                            borderRadius:
                                                BorderRadius.circular(2),
                                          ),
                                        ),
                                      )
                                    : null,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Tray + Reroll Action Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '정리한 줄: ${_engine.linesClearedTotal}줄',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: HubTheme.mist,
                      ),
                    ),
                    OutlinedButton.icon(
                      key: const ValueKey('packer_reroll_btn'),
                      onPressed:
                          _engine.rerollTokens > 0 ? _onUseReroll : null,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: HubTheme.gold,
                        side: BorderSide(
                          color: _engine.rerollTokens > 0
                              ? HubTheme.gold.withValues(alpha: 0.6)
                              : HubTheme.cabinBorder,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      icon: const Icon(Icons.shuffle_rounded, size: 16),
                      label: Text(
                        '짐 재배치 (${_engine.rerollTokens})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // 3-Slot Travel Item Tray
              Container(
                height: 128,
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                decoration: BoxDecoration(
                  color: HubTheme.cabinCard,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: HubTheme.cabinBorder),
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < 3; i++)
                      Expanded(child: _buildTraySlot(i)),
                  ],
                ),
              ),
            ],
          ),
        ),
        // Floating Dragged Piece visual (lifted above thumb, matched to board cell scale)
        if (_draggingTrayIndex != null &&
            _dragGlobalPos != null &&
            _engine.tray[_draggingTrayIndex!] != null)
          Positioned(
            key: const ValueKey('packer_floating_piece'),
            left: _dragGlobalPos!.dx -
                (_engine.tray[_draggingTrayIndex!]!.cols *
                        (_boardCellSize() * 0.86).clamp(24.0, 56.0)) /
                    2,
            top: _dragGlobalPos!.dy -
                68 -
                (_engine.tray[_draggingTrayIndex!]!.rows *
                        (_boardCellSize() * 0.86).clamp(24.0, 56.0)) /
                    2,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.9,
                child: _PieceMiniPreview(
                  piece: _engine.tray[_draggingTrayIndex!]!,
                  cellSize: (_boardCellSize() * 0.86).clamp(24.0, 56.0),
                ),
              ),
            ),
          ),
        // Pause Overlay
        if (_isPaused && !_engine.isGameOver)
          Positioned.fill(
            child: GamePauseOverlay(
              gameTitle: '기내 수하물 패커',
              onResume: () {
                widget.host.playSfx(GameSfx.tap);
                setState(() => _isPaused = false);
              },
              onRestart: _restart,
              onExit: widget.host.exitToHub,
            ),
          ),
        // Game Over Overlay
        if (_engine.isGameOver)
          Positioned.fill(
            child: GameResultOverlay(
              headline: '캐리어 공간 가득!',
              scoreValue: '${_engine.score}점',
              bestValue: '${widget.host.bestScore}점',
              isNewBest: _isNewBest,
              accentColor: HubTheme.gold,
              stats: [
                ('정리한 줄', '${_engine.linesClearedTotal}줄'),
                ('최대 동시정리', '${_engine.maxMultiClear}줄'),
              ],
              onRetry: _restart,
              onExit: widget.host.exitToHub,
            ),
          ),
      ],
    );
  }

  Widget _buildTraySlot(int index) {
    final piece = _engine.tray[index];
    if (piece == null) {
      return const Center(
        child: Icon(
          Icons.check_circle_outline_rounded,
          color: HubTheme.cabinBorder,
          size: 24,
        ),
      );
    }

    final isSelected = _selectedTrayIndex == index;
    final isDragging = _draggingTrayIndex == index;
    final canFit = _engine.canPlaceAnywhere(piece);

    return GestureDetector(
      key: ValueKey('packer_tray_$index'),
      behavior: HitTestBehavior.opaque,
      onTap: () {
        widget.host.playSfx(GameSfx.tap);
        widget.host.triggerHaptic(GameHaptic.selection);
        setState(() {
          _clearDragState();
          _selectedTrayIndex = isSelected ? null : index;
        });
      },
      onPanStart: (details) {
        widget.host.triggerHaptic(GameHaptic.light);
        setState(() {
          _selectedTrayIndex = null;
          _draggingTrayIndex = index;
          _dragGlobalPos = details.globalPosition;
          _hoverAnchor =
              _globalOffsetToBoardAnchor(details.globalPosition, piece);
        });
      },
      onPanUpdate: (details) {
        if (_draggingTrayIndex != index) return;
        setState(() {
          _dragGlobalPos = details.globalPosition;
          _hoverAnchor =
              _globalOffsetToBoardAnchor(details.globalPosition, piece);
        });
      },
      onPanEnd: (_) {
        final anchor = _hoverAnchor;
        setState(_clearDragState);
        if (anchor != null) {
          _commitPlacement(index, anchor.$1, anchor.$2);
        }
      },
      onPanCancel: () {
        setState(_clearDragState);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? Color(piece.colorValue).withValues(alpha: 0.16)
              : HubTheme.cabinSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? Color(piece.colorValue) : HubTheme.cabinBorder,
            width: isSelected ? 1.8 : 1.0,
          ),
        ),
        child: Opacity(
          opacity: isDragging ? 0.25 : (canFit ? 1.0 : 0.4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Center(
                  child: _PieceMiniPreview(
                    piece: piece,
                    cellSize: piece.cols >= 4 || piece.rows >= 3 ? 16 : 20,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                piece.koreanName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: HubTheme.mist,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PieceMiniPreview extends StatelessWidget {
  const _PieceMiniPreview({required this.piece, required this.cellSize});

  final TravelItemPiece piece;
  final double cellSize;

  @override
  Widget build(BuildContext context) {
    final width = piece.cols * cellSize;
    final height = piece.rows * cellSize;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          for (final (r, c) in piece.cells)
            Positioned(
              left: c * cellSize + 1.5,
              top: r * cellSize + 1.5,
              width: cellSize - 3,
              height: cellSize - 3,
              child: Container(
                decoration: BoxDecoration(
                  color: Color(piece.colorValue),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.35),
                    width: 1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
