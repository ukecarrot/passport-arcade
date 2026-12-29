import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import '../../hub/services/app_l10n.dart';
import '../../hub/theme/hub_theme.dart';
import '../../hub/widgets/game_shell.dart';
import '../../hub_sdk/hub_sdk.dart';
import 'picross_catalog.dart';
import 'picross_engine.dart';

class PocketPicrossScreen extends StatefulWidget {
  const PocketPicrossScreen({
    super.key,
    required this.host,
    this.exitLabel,
    this.enableBgm = true,
  });

  final GameHostBridge host;
  final String? exitLabel;
  final bool enableBgm;

  @override
  State<PocketPicrossScreen> createState() => _PocketPicrossScreenState();
}

class _PocketPicrossScreenState extends State<PocketPicrossScreen>
    with WidgetsBindingObserver {
  final PocketPicrossEngine _engine = PocketPicrossEngine();
  AudioPlayer? _bgmPlayer;
  bool _isPaused = false;
  bool _showRevealBanner = false;

  // Per-stroke drag state so one wrong swipe doesn't drain multiple hearts.
  bool _dragEraseCross = false;
  bool _dragHitMistake = false;
  final Set<int> _dragVisited = <int>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final saved = widget.host.loadGameState();
    if (saved != null) {
      _engine.loadFromJson(saved);
      _showRevealBanner = _engine.isSolved;
    }
    widget.host.recordSessionStarted();
    _syncBgmPlayback();
  }

  @override
  void didUpdateWidget(covariant PocketPicrossScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enableBgm != widget.enableBgm) {
      _syncBgmPlayback();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _pauseBgm();
    } else if (state == AppLifecycleState.resumed && !_isPaused) {
      _resumeOrStartBgm();
    }
  }

  Future<void> _syncBgmPlayback() async {
    final assetPath = _engine.bgmTrack.assetPath;
    if (!widget.enableBgm || assetPath == null) {
      await _stopBgm();
      return;
    }
    try {
      _bgmPlayer ??= AudioPlayer();
      await _bgmPlayer!.setReleaseMode(ReleaseMode.loop);
      await _bgmPlayer!.stop();
      await _bgmPlayer!.play(AssetSource(assetPath), volume: 0.40);
      if (_isPaused) {
        await _bgmPlayer!.pause();
      }
    } catch (_) {
      // Safely ignore in headless test environments or before first web gesture.
    }
  }

  Future<void> _pauseBgm() async {
    try {
      await _bgmPlayer?.pause();
    } catch (_) {}
  }

  Future<void> _resumeOrStartBgm() async {
    if (!widget.enableBgm || _engine.bgmTrack.assetPath == null) return;
    try {
      if (_bgmPlayer != null) {
        await _bgmPlayer!.resume();
      } else {
        await _syncBgmPlayback();
      }
    } catch (_) {}
  }

  Future<void> _stopBgm() async {
    try {
      await _bgmPlayer?.stop();
    } catch (_) {}
  }

  void _cycleBgmTrack() {
    widget.host.playSfx(GameSfx.tap);
    widget.host.triggerHaptic(GameHaptic.selection);
    setState(() {
      _engine.cycleBgmTrack();
    });
    _persistProgress();
    _syncBgmPlayback();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final player = _bgmPlayer;
    _bgmPlayer = null;
    if (player != null) {
      player.stop().catchError((_) {});
      player.dispose().catchError((_) {});
    }
    super.dispose();
  }

  Future<void> _persistProgress() async {
    await widget.host.saveGameState(_engine.toJson());
  }

  Future<void> _onPuzzleSolved() async {
    _showRevealBanner = true;
    widget.host.playSfx(GameSfx.achievement);
    widget.host.triggerHaptic(GameHaptic.heavy);
    await widget.host.submitScore(_engine.totalScore);
    await _persistProgress();

    if (_engine.caughtMonsters.isNotEmpty &&
        !widget.host.isStampUnlocked('picross_first_catch')) {
      widget.host.unlockStamp('picross_first_catch');
    }
    if (_engine.caughtMonsters.length >= 5 &&
        !widget.host.isStampUnlocked('picross_dex_5')) {
      widget.host.unlockStamp('picross_dex_5');
    }
    if (_engine.caughtMonsters.length >= 15 &&
        !widget.host.isStampUnlocked('picross_dex_15')) {
      widget.host.unlockStamp('picross_dex_15');
    }
  }

  void _handleCellInteraction(int row, int col, {required bool isStart}) {
    if (_isPaused || _engine.isSolved || _engine.isFailed) return;
    final key = row * _engine.size + col;
    if (isStart) {
      _dragVisited.clear();
      _dragHitMistake = false;
      final current = _engine.markAt(row, col);
      _dragEraseCross = !_engine.fillMode && current == PicrossCellMark.crossed;
    } else {
      if (_dragHitMistake) return;
      if (_dragVisited.contains(key)) return;
    }
    _dragVisited.add(key);

    final result = _engine.applyCell(
      row,
      col,
      asFill: _engine.fillMode,
      eraseCross: _dragEraseCross,
    );

    switch (result) {
      case 'filled':
        widget.host.playSfx(GameSfx.pickup);
        widget.host.triggerHaptic(GameHaptic.light);
      case 'line_complete':
        widget.host.playSfx(GameSfx.combo);
        widget.host.triggerHaptic(GameHaptic.medium);
      case 'crossed':
      case 'erased':
        widget.host.playSfx(GameSfx.tap);
        widget.host.triggerHaptic(GameHaptic.selection);
      case 'mistake':
        _dragHitMistake = true;
        widget.host.playSfx(GameSfx.error);
        widget.host.triggerHaptic(GameHaptic.heavy);
      case 'failed':
        _dragHitMistake = true;
        widget.host.playSfx(GameSfx.gameOver);
        widget.host.triggerHaptic(GameHaptic.heavy);
      case 'solved':
        _onPuzzleSolved();
      default:
        return;
    }

    _persistProgress();
    setState(() {});
  }

  void _onHint() {
    final res = _engine.applyHint();
    if (res == 'noop') return;
    if (res == 'solved') {
      _onPuzzleSolved();
    } else {
      widget.host.playSfx(GameSfx.combo);
      widget.host.triggerHaptic(GameHaptic.medium);
      _persistProgress();
    }
    setState(() {});
  }

  void _selectMonster(int index) {
    widget.host.playSfx(GameSfx.tap);
    widget.host.triggerHaptic(GameHaptic.selection);
    setState(() {
      _engine.loadMonster(index);
      _isPaused = false;
      _showRevealBanner = false;
    });
    _persistProgress();
  }

  void _openMonsterDex() {
    widget.host.playSfx(GameSfx.tap);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: HubTheme.cabinSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          builder: (context, scrollController) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: HubTheme.cabinBorder,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(
                        Icons.catching_pokemon_rounded,
                        color: HubTheme.coral,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          AppL10n.t(
                            '몬스터 도감 (${PicrossCatalog.monsters.length}종)',
                            'Monster Dex (${PicrossCatalog.monsters.length})',
                            'Listahan (${PicrossCatalog.monsters.length})',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: HubTheme.cream,
                          ),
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
                          border: Border.all(
                            color: HubTheme.emerald.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          '${AppL10n.t('포획', 'Caught', 'Nahuli')} ${_engine.caughtMonsters.length}/${PicrossCatalog.monsters.length}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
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
                            crossAxisCount: 3,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                            childAspectRatio: 0.84,
                          ),
                      itemCount: PicrossCatalog.monsters.length,
                      itemBuilder: (context, idx) {
                        final mon = PicrossCatalog.monsters[idx];
                        final caught = _engine.caughtMonsters.contains(idx);
                        final isCurrent = idx == _engine.monsterIndex;
                        return InkWell(
                          key: ValueKey<String>('picross_dex_$idx'),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            _selectMonster(idx);
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isCurrent
                                  ? HubTheme.gold.withValues(alpha: 0.16)
                                  : caught
                                  ? HubTheme.cabinCard
                                  : HubTheme.cabinBg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isCurrent
                                    ? HubTheme.gold
                                    : caught
                                    ? mon.typeColor.withValues(alpha: 0.55)
                                    : HubTheme.cabinBorder,
                                width: isCurrent ? 1.8 : 1,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      mon.dexCode,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: caught
                                            ? HubTheme.gold
                                            : HubTheme.mist,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: mon.tier.color.withValues(
                                          alpha: 0.18,
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        mon.tier.shortLabel,
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          color: mon.tier.color,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Expanded(
                                  child: Center(
                                    child: AspectRatio(
                                      aspectRatio: 1,
                                      child: _PixelSpritePreview(
                                        monster: mon,
                                        revealed: caught,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  caught ? mon.koreanName : '???',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: caught
                                        ? HubTheme.cream
                                        : HubTheme.mist,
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
    final mon = _engine.monster;
    final caught =
        _engine.isSolved || _engine.caughtMonsters.contains(_engine.monsterIndex);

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
              GameHudBar(
                onPause: () {
                  widget.host.playSfx(GameSfx.tap);
                  setState(() => _isPaused = !_isPaused);
                  if (_isPaused) {
                    _pauseBgm();
                  } else {
                    _resumeOrStartBgm();
                  }
                },
                leadingTitle: AppL10n.t(
                  '몬스터 피크로스',
                  'Monster Picross',
                  'Monster Picross',
                ),
                centerWidget: _buildDexChip(mon, caught),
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
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        AppL10n.t('도감', 'DEX', 'DEX'),
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: HubTheme.mist,
                        ),
                      ),
                      Text(
                        '${_engine.caughtMonsters.length}/${PicrossCatalog.monsters.length}',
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
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
                  child: Column(
                    children: [
                      _buildStatusStrip(mon, caught),
                      const SizedBox(height: 6),
                      Expanded(
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: _PicrossBoard(
                              engine: _engine,
                              onCellTouch: _handleCellInteraction,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _buildToolBar(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_isPaused)
          Positioned.fill(
            child: GamePauseOverlay(
              gameTitle: AppL10n.t(
                '몬스터 피크로스',
                'Monster Picross',
                'Monster Picross',
              ),
              exitLabel: widget.exitLabel,
              onResume: () {
                setState(() => _isPaused = false);
                _resumeOrStartBgm();
              },
              onRestart: () {
                widget.host.playSfx(GameSfx.tap);
                setState(() {
                  _engine.restartCurrent();
                  _isPaused = false;
                  _showRevealBanner = false;
                });
                _persistProgress();
                _resumeOrStartBgm();
              },
              onExit: () {
                _stopBgm();
                widget.host.exitToHub();
              },
            ),
          ),
        if (_engine.isFailed) Positioned.fill(child: _buildFailOverlay()),
        if (_engine.isSolved && _showRevealBanner)
          Positioned.fill(child: _buildRevealOverlay(mon)),
      ],
    );
  }

  Widget _buildDexChip(PicrossMonster mon, bool caught) {
    return InkWell(
      key: const ValueKey<String>('picross_dex_picker_btn'),
      onTap: _openMonsterDex,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: HubTheme.cabinCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: mon.tier.color.withValues(alpha: 0.6)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${AppL10n.t('몬스터 피크로스', 'Monster Picross', 'Monster Picross')} · ${mon.tier.shortLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      color: mon.tier.color,
                      letterSpacing: 0.5,
                    ),
                  ),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${mon.dexCode} ${caught ? mon.koreanName : "???"}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: HubTheme.cream,
                            height: 1.15,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.arrow_drop_down_rounded,
                        size: 20,
                        color: HubTheme.gold,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusStrip(PicrossMonster mon, bool caught) {
    final bgmOn = widget.enableBgm && _engine.bgmTrack != PicrossBgmTrack.off;
    final bgmColor = switch (_engine.bgmTrack) {
      PicrossBgmTrack.town => HubTheme.emerald,
      PicrossBgmTrack.route => HubTheme.gold,
      PicrossBgmTrack.off => HubTheme.mist,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: HubTheme.cabinSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: HubTheme.cabinBorder),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: mon.tier.color.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              mon.tier.shortLabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: mon.tier.color,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List<Widget>.generate(
                PocketPicrossEngine.maxHearts,
                (i) => Padding(
                  padding: const EdgeInsets.only(right: 1.5),
                  child: Icon(
                    i < _engine.remainingHearts
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 15,
                    color: i < _engine.remainingHearts
                        ? HubTheme.coral
                        : HubTheme.mist.withValues(alpha: 0.4),
                  ),
                ),
              ),
            ),
          ),
          Text(
            '${_engine.filledCorrectCount}/${_engine.totalTargetCells}',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: HubTheme.teal,
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            key: const ValueKey<String>('picross_bgm_btn'),
            onTap: _cycleBgmTrack,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: bgmOn
                    ? bgmColor.withValues(alpha: 0.16)
                    : HubTheme.cabinBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: bgmOn
                      ? bgmColor.withValues(alpha: 0.55)
                      : HubTheme.cabinBorder,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    bgmOn
                        ? Icons.music_note_rounded
                        : Icons.music_off_rounded,
                    size: 13,
                    color: bgmOn ? bgmColor : HubTheme.mist,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    bgmOn ? _engine.bgmTrack.localizedLabel : 'BGM OFF',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: bgmOn ? bgmColor : HubTheme.mist,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolBar() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              flex: 5,
              child: _ModeTogglePill(
                isFillMode: _engine.fillMode,
                onChanged: (fill) {
                  widget.host.playSfx(GameSfx.tap);
                  widget.host.triggerHaptic(GameHaptic.selection);
                  setState(() => _engine.fillMode = fill);
                  _persistProgress();
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: _SmallActionButton(
                key: const ValueKey<String>('picross_hint_btn'),
                icon: Icons.lightbulb_rounded,
                label: AppL10n.t('힌트', 'Hint', 'Tulong'),
                color: HubTheme.gold,
                onTap: _onHint,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: _SmallActionButton(
                key: const ValueKey<String>('picross_dex_btn'),
                icon: Icons.catching_pokemon_rounded,
                label: AppL10n.t('도감', 'Dex', 'Listahan'),
                color: HubTheme.coral,
                onTap: _openMonsterDex,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          AppL10n.t(
            '숫자 힌트를 보고 칸을 드래그해 칠하세요 · 완성하면 컬러 픽셀 몬스터가 공개됩니다!',
            'Drag cells using number clues · Complete to reveal the full-color pixel monster!',
            'I-drag ang mga kahon gamit ang pahiwatig · Tapusin para makita ang pixel monster!',
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, color: HubTheme.mist),
        ),
      ],
    );
  }

  Widget _buildFailOverlay() {
    return Container(
      color: HubTheme.cabinBg.withValues(alpha: 0.9),
      child: Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 28),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: HubTheme.cabinCard,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: HubTheme.coral.withValues(alpha: 0.6)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.heart_broken_rounded,
                color: HubTheme.coral,
                size: 48,
              ),
              const SizedBox(height: 10),
              Text(
                AppL10n.t(
                  '몬스터가 도망쳤어요!',
                  'The Monster Fled!',
                  'Nakatakas ang Monster!',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: HubTheme.cream,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                AppL10n.t(
                  '하트 5개를 모두 사용했습니다. X 표시 모드를 활용해 다시 도전해 보세요!',
                  'All 5 hearts used. Try Cross (X) mode to mark empty cells!',
                  'Ubos na ang 5 puso. Gamitin ang Ekis (X) mode at subukan muli!',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: HubTheme.mist),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _openMonsterDex,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: HubTheme.cream,
                        side: const BorderSide(color: HubTheme.cabinBorder),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      child: Text(
                        AppL10n.t('도감 열기', 'Open Dex', 'Listahan'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        setState(() {
                          _engine.restartCurrent();
                          _showRevealBanner = false;
                        });
                        _persistProgress();
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: HubTheme.coral,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      child: Text(
                        AppL10n.t('다시 도전', 'Retry', 'Subukan Ulit'),
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRevealOverlay(PicrossMonster mon) {
    final hasNext = _engine.monsterIndex < PicrossCatalog.monsters.length - 1;
    return Container(
      color: HubTheme.cabinBg.withValues(alpha: 0.88),
      child: Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: HubTheme.cabinCard,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: mon.typeColor.withValues(alpha: 0.8),
              width: 1.8,
            ),
            boxShadow: [
              BoxShadow(
                color: mon.typeColor.withValues(alpha: 0.25),
                blurRadius: 28,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: mon.typeColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: mon.typeColor.withValues(alpha: 0.5),
                  ),
                ),
                child: Text(
                  '${mon.dexCode} ${AppL10n.t('도감 등록 완료!', 'Registered!', 'Nahuli Na!')} · ${mon.typeLabel}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: mon.typeColor,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                width: 136,
                height: 136,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: HubTheme.cabinBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: HubTheme.cabinBorder),
                ),
                child: _PixelSpritePreview(monster: mon, revealed: true),
              ),
              const SizedBox(height: 12),
              Text(
                mon.koreanName,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: HubTheme.cream,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                mon.flavorText,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: HubTheme.mist,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _MiniStatChip(
                    label: AppL10n.t('도감', 'Dex', 'Listahan'),
                    value:
                        '${_engine.caughtMonsters.length}/${PicrossCatalog.monsters.length}',
                    color: HubTheme.emerald,
                  ),
                  const SizedBox(width: 8),
                  _MiniStatChip(
                    label: AppL10n.t('실수', 'Miss', 'Mali'),
                    value: '${_engine.mistakes}',
                    color: _engine.mistakes == 0
                        ? HubTheme.gold
                        : HubTheme.coral,
                  ),
                  const SizedBox(width: 8),
                  _MiniStatChip(
                    label: AppL10n.t('누적점수', 'Score', 'Puntos'),
                    value: '${_engine.totalScore}',
                    color: HubTheme.teal,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () =>
                          setState(() => _showRevealBanner = false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: HubTheme.cream,
                        side: const BorderSide(color: HubTheme.cabinBorder),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      child: Text(
                        AppL10n.t('작품 감상', 'View Art', 'Tingnan'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey<String>('picross_next_monster_btn'),
                      onPressed: () {
                        if (hasNext) {
                          _selectMonster(_engine.monsterIndex + 1);
                        } else {
                          _openMonsterDex();
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: HubTheme.gold,
                        foregroundColor: HubTheme.cabinBg,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      child: Text(
                        hasNext
                            ? AppL10n.t('다음 몬스터 →', 'Next →', 'Susunod →')
                            : AppL10n.t('도감 전체 보기', 'View Dex', 'Listahan'),
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeTogglePill extends StatelessWidget {
  const _ModeTogglePill({required this.isFillMode, required this.onChanged});

  final bool isFillMode;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: HubTheme.cabinSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HubTheme.cabinBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              key: const ValueKey<String>('picross_mode_fill'),
              onTap: () => onChanged(true),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                decoration: BoxDecoration(
                  color: isFillMode ? HubTheme.teal : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.square_rounded,
                      size: 16,
                      color: isFillMode ? HubTheme.cabinBg : HubTheme.mist,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        AppL10n.t('칠하기', 'Fill', 'Kulay'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: isFillMode ? HubTheme.cabinBg : HubTheme.mist,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: InkWell(
              key: const ValueKey<String>('picross_mode_cross'),
              onTap: () => onChanged(false),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                decoration: BoxDecoration(
                  color: !isFillMode ? HubTheme.coral : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: !isFillMode ? Colors.white : HubTheme.mist,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        AppL10n.t('X 표시', 'Cross', 'Ekis'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: !isFillMode ? Colors.white : HubTheme.mist,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallActionButton extends StatelessWidget {
  const _SmallActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: HubTheme.cabinSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 1),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStatChip extends StatelessWidget {
  const _MiniStatChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: HubTheme.cabinBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: HubTheme.cabinBorder),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: HubTheme.mist),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive Nonogram board rendered on Canvas for buttery drag-painting.
class _PicrossBoard extends StatelessWidget {
  const _PicrossBoard({
    required this.engine,
    required this.onCellTouch,
  });

  final PocketPicrossEngine engine;
  final void Function(int row, int col, {required bool isStart}) onCellTouch;

  static double _clueRatioForSize(int n) {
    if (n <= 5) return 0.24;
    if (n <= 10) return 0.27;
    if (n <= 12) return 0.26;
    return 0.25;
  }

  void _hitTest(Offset localPos, Size boxSize, {required bool isStart}) {
    final boardSide = math.min(boxSize.width, boxSize.height);
    final clueExtent = boardSide * _clueRatioForSize(engine.size);
    final gridExtent = boardSide - clueExtent;
    final dx = localPos.dx - clueExtent;
    final dy = localPos.dy - clueExtent;
    if (dx < 0 || dy < 0 || dx >= gridExtent || dy >= gridExtent) return;

    final cellSize = gridExtent / engine.size;
    final col = (dx / cellSize).floor().clamp(0, engine.size - 1);
    final row = (dy / cellSize).floor().clamp(0, engine.size - 1);
    onCellTouch(row, col, isStart: isStart);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(constraints.maxWidth, constraints.maxHeight);
        final boardSize = Size(side, side);
        return GestureDetector(
          key: const ValueKey<String>('picross_board_canvas'),
          behavior: HitTestBehavior.opaque,
          onPanDown: (details) =>
              _hitTest(details.localPosition, boardSize, isStart: true),
          onPanUpdate: (details) =>
              _hitTest(details.localPosition, boardSize, isStart: false),
          child: CustomPaint(
            size: boardSize,
            painter: _PicrossBoardPainter(
              engine: engine,
              clueRatio: _clueRatioForSize(engine.size),
            ),
          ),
        );
      },
    );
  }
}

class _PicrossBoardPainter extends CustomPainter {
  const _PicrossBoardPainter({
    required this.engine,
    required this.clueRatio,
  });

  final PocketPicrossEngine engine;
  final double clueRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final n = engine.size;
    final side = math.min(size.width, size.height);
    final clueExtent = side * clueRatio;
    final gridExtent = side - clueExtent;
    final cellSize = gridExtent / n;

    // Outer container card
    final outerRect = Rect.fromLTWH(0, 0, side, side);
    final outerRRect = RRect.fromRectAndRadius(
      outerRect,
      const Radius.circular(18),
    );
    canvas.drawRRect(
      outerRRect,
      Paint()..color = HubTheme.cabinSurface,
    );
    canvas.drawRRect(
      outerRRect,
      Paint()
        ..color = HubTheme.cabinBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Top-left corner badge (progress / mode indicator)
    final cornerRect = Rect.fromLTWH(4, 4, clueExtent - 8, clueExtent - 8);
    canvas.drawRRect(
      RRect.fromRectAndRadius(cornerRect, const Radius.circular(12)),
      Paint()..color = HubTheme.cabinBg,
    );
    final pct = (engine.completionRatio * 100).round();
    final cornerPainter = TextPainter(
      text: TextSpan(
        text: '${engine.monster.dexCode}\n$pct%',
        style: TextStyle(
          color: engine.isSolved ? HubTheme.emerald : HubTheme.gold,
          fontSize: (clueExtent * 0.17).clamp(9.5, 14.0),
          fontWeight: FontWeight.w900,
          height: 1.2,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: cornerRect.width - 4);
    cornerPainter.paint(
      canvas,
      Offset(
        cornerRect.center.dx - cornerPainter.width / 2,
        cornerRect.center.dy - cornerPainter.height / 2,
      ),
    );

    // Alternating clue strips & crosshair highlight
    for (int i = 0; i < n; i++) {
      final isRowHi = engine.lastHighlightRow == i && !engine.isSolved;
      final isColHi = engine.lastHighlightCol == i && !engine.isSolved;

      // Row clue background
      final rowClueRect = Rect.fromLTWH(
        4,
        clueExtent + i * cellSize,
        clueExtent - 6,
        cellSize,
      );
      if (isRowHi || i.isEven) {
        canvas.drawRect(
          rowClueRect,
          Paint()
            ..color = isRowHi
                ? HubTheme.gold.withValues(alpha: 0.16)
                : HubTheme.cabinBg.withValues(alpha: 0.42),
        );
      }

      // Col clue background
      final colClueRect = Rect.fromLTWH(
        clueExtent + i * cellSize,
        4,
        cellSize,
        clueExtent - 6,
      );
      if (isColHi || i.isEven) {
        canvas.drawRect(
          colClueRect,
          Paint()
            ..color = isColHi
                ? HubTheme.gold.withValues(alpha: 0.16)
                : HubTheme.cabinBg.withValues(alpha: 0.42),
        );
      }
    }

    // Draw row clues (right-aligned)
    final clueFontSize = (cellSize * 0.46).clamp(8.5, 14.0);
    for (int r = 0; r < n; r++) {
      final clues = engine.rowClues[r];
      final done = engine.isRowComplete(r);
      final text = clues.join(' ');
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: done
                ? HubTheme.emerald.withValues(alpha: 0.55)
                : (engine.lastHighlightRow == r
                    ? HubTheme.gold
                    : HubTheme.cream),
            fontSize: clueFontSize,
            fontWeight: FontWeight.w800,
            letterSpacing: clues.length >= 4 ? -0.5 : 0.2,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final maxW = clueExtent - 10;
      canvas.save();
      if (tp.width > maxW && maxW > 0) {
        final scale = maxW / tp.width;
        final cy = clueExtent + r * cellSize + cellSize / 2;
        canvas.translate(clueExtent - 5, cy);
        canvas.scale(scale, scale);
        tp.paint(canvas, Offset(-tp.width, -tp.height / 2));
      } else {
        tp.paint(
          canvas,
          Offset(
            clueExtent - 6 - tp.width,
            clueExtent + r * cellSize + (cellSize - tp.height) / 2,
          ),
        );
      }
      canvas.restore();
    }

    // Draw column clues (bottom-aligned stacked vertically)
    for (int c = 0; c < n; c++) {
      final clues = engine.colClues[c];
      final done = engine.isColComplete(c);
      final maxH = clueExtent - 10;
      final lineH = (clueFontSize * 1.05).clamp(8.5, 15.0);
      final totalH = clues.length * lineH;
      final scale = totalH > maxH && totalH > 0 ? maxH / totalH : 1.0;

      canvas.save();
      final cx = clueExtent + c * cellSize + cellSize / 2;
      canvas.translate(cx, clueExtent - 4);
      if (scale < 1.0) {
        canvas.scale(scale, scale);
      }
      for (int idx = 0; idx < clues.length; idx++) {
        final val = clues[clues.length - 1 - idx];
        final tp = TextPainter(
          text: TextSpan(
            text: '$val',
            style: TextStyle(
              color: done
                  ? HubTheme.emerald.withValues(alpha: 0.55)
                  : (engine.lastHighlightCol == c
                      ? HubTheme.gold
                      : HubTheme.cream),
              fontSize: clueFontSize,
              fontWeight: FontWeight.w800,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(-tp.width / 2, -(idx + 1) * lineH + (lineH - tp.height) / 2),
        );
      }
      canvas.restore();
    }

    // Draw grid background
    final gridRect = Rect.fromLTWH(
      clueExtent,
      clueExtent,
      gridExtent,
      gridExtent,
    );
    canvas.drawRect(gridRect, Paint()..color = HubTheme.cabinBg);

    // Draw cells
    final pad = (cellSize * 0.08).clamp(0.8, 2.2);
    for (int r = 0; r < n; r++) {
      for (int c = 0; c < n; c++) {
        final rect = Rect.fromLTWH(
          clueExtent + c * cellSize,
          clueExtent + r * cellSize,
          cellSize,
          cellSize,
        );
        final mark = engine.markAt(r, c);
        final isCrosshair =
            !engine.isSolved &&
            (engine.lastHighlightRow == r || engine.lastHighlightCol == c);

        if (isCrosshair && mark == PicrossCellMark.unknown) {
          canvas.drawRect(
            rect,
            Paint()..color = HubTheme.gold.withValues(alpha: 0.07),
          );
        }

        if (mark == PicrossCellMark.filled) {
          final inner = rect.deflate(engine.isSolved ? 0.4 : pad);
          final fillColor = engine.isSolved
              ? (engine.monster.colorAt(r, c) ?? HubTheme.teal)
              : HubTheme.teal;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              inner,
              Radius.circular(engine.isSolved ? 1.5 : 3.5),
            ),
            Paint()..color = fillColor,
          );
          if (!engine.isSolved) {
            // Subtle glossy top highlight
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(
                  inner.left + 1.5,
                  inner.top + 1.5,
                  inner.width - 3,
                  math.max(2, inner.height * 0.25),
                ),
                const Radius.circular(2),
              ),
              Paint()..color = Colors.white.withValues(alpha: 0.24),
            );
          }
        } else if (mark == PicrossCellMark.crossed && !engine.isSolved) {
          final p = Paint()
            ..color = HubTheme.coral.withValues(alpha: 0.65)
            ..strokeWidth = (cellSize * 0.1).clamp(1.2, 2.4)
            ..strokeCap = StrokeCap.round;
          final inset = cellSize * 0.28;
          canvas.drawLine(
            Offset(rect.left + inset, rect.top + inset),
            Offset(rect.right - inset, rect.bottom - inset),
            p,
          );
          canvas.drawLine(
            Offset(rect.right - inset, rect.top + inset),
            Offset(rect.left + inset, rect.bottom - inset),
            p,
          );
        }
      }
    }

    // Draw grid lines (minor + 5×5 major gold dividers)
    if (!engine.isSolved) {
      final minorPaint = Paint()
        ..color = HubTheme.cabinBorder.withValues(alpha: 0.65)
        ..strokeWidth = 0.8;
      final majorPaint = Paint()
        ..color = HubTheme.gold.withValues(alpha: 0.72)
        ..strokeWidth = 1.8;

      for (int i = 0; i <= n; i++) {
        final isMajor = i == 0 || i == n || (n >= 10 && i % 5 == 0);
        final paint = isMajor ? majorPaint : minorPaint;
        final x = clueExtent + i * cellSize;
        final y = clueExtent + i * cellSize;
        canvas.drawLine(
          Offset(x, clueExtent),
          Offset(x, clueExtent + gridExtent),
          paint,
        );
        canvas.drawLine(
          Offset(clueExtent, y),
          Offset(clueExtent + gridExtent, y),
          paint,
        );
      }
    } else {
      canvas.drawRect(
        gridRect,
        Paint()
          ..color = engine.monster.typeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PicrossBoardPainter oldDelegate) => true;
}

/// Renders a crisp full-color (or silhouette) pixel-art monster preview.
class _PixelSpritePreview extends StatelessWidget {
  const _PixelSpritePreview({
    required this.monster,
    required this.revealed,
  });

  final PicrossMonster monster;
  final bool revealed;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _PixelSpritePainter(monster: monster, revealed: revealed),
    );
  }
}

class _PixelSpritePainter extends CustomPainter {
  const _PixelSpritePainter({
    required this.monster,
    required this.revealed,
  });

  final PicrossMonster monster;
  final bool revealed;

  @override
  void paint(Canvas canvas, Size size) {
    final n = monster.size;
    final side = math.min(size.width, size.height);
    final cell = side / n;
    final ox = (size.width - side) / 2;
    final oy = (size.height - side) / 2;

    for (int r = 0; r < n; r++) {
      for (int c = 0; c < n; c++) {
        if (!monster.isFilled(r, c)) continue;
        final color = revealed
            ? (monster.colorAt(r, c) ?? HubTheme.gold)
            : HubTheme.cabinBorder.withValues(alpha: 0.72);
        canvas.drawRect(
          Rect.fromLTWH(ox + c * cell, oy + r * cell, cell + 0.35, cell + 0.35),
          Paint()..color = color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PixelSpritePainter oldDelegate) =>
      oldDelegate.monster.id != monster.id || oldDelegate.revealed != revealed;
}
