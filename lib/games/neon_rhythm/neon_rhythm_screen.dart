import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../hub/services/app_l10n.dart';
import '../../hub/theme/hub_theme.dart';
import '../../hub/widgets/game_shell.dart';
import '../../hub_sdk/hub_sdk.dart';
import 'neon_rhythm_engine.dart';
import 'neon_rhythm_painter.dart';

class NeonRhythmScreen extends StatefulWidget {
  const NeonRhythmScreen({super.key, required this.host});

  final GameHostBridge host;

  @override
  State<NeonRhythmScreen> createState() => _NeonRhythmScreenState();
}

class _NeonRhythmScreenState extends State<NeonRhythmScreen>
    with SingleTickerProviderStateMixin {
  final NeonRhythmEngine _engine = NeonRhythmEngine();
  late final Ticker _ticker;
  AudioPlayer? _musicPlayer;
  Duration _lastElapsed = Duration.zero;
  double _syncAccum = 0.0;
  bool _isPaused = false;
  bool _isNewBest = false;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    final saved = widget.host.loadGameState();
    if (saved != null) {
      _engine.loadFromJson(saved);
    }
    _ticker = createTicker(_onTick)..start();
  }

  Future<void> _startMusic() async {
    try {
      if (_musicPlayer == null) {
        _musicPlayer = AudioPlayer();
        await _musicPlayer!.setAudioContext(
          AudioContext(
            android: const AudioContextAndroid(
              isSpeakerphoneOn: false,
              stayAwake: true,
              contentType: AndroidContentType.music,
              usageType: AndroidUsageType.game,
              audioFocus: AndroidAudioFocus.gain,
            ),
          ),
        );
      }
      await _musicPlayer!.stop();
      await _musicPlayer!.setReleaseMode(ReleaseMode.stop);
      await _musicPlayer!.play(
        AssetSource(_engine.track.assetPath),
        volume: 0.9,
      );
    } catch (_) {
      // Runs smoothly on Ticker clock even in headless test or muted web contexts.
    }
  }

  Future<void> _pauseMusic() async {
    try {
      await _musicPlayer?.pause();
    } catch (_) {}
  }

  Future<void> _resumeMusic() async {
    try {
      await _musicPlayer?.resume();
    } catch (_) {}
  }

  Future<void> _stopMusic() async {
    try {
      await _musicPlayer?.stop();
    } catch (_) {}
  }

  void _startTrack() {
    widget.host.playSfx(GameSfx.tap);
    widget.host.triggerHaptic(GameHaptic.medium);
    widget.host.recordSessionStarted();
    setState(() {
      _engine.startSong();
      _isPaused = false;
      _isNewBest = false;
      _syncAccum = 0.0;
    });
    _startMusic();
  }

  void _onTick(Duration elapsed) {
    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;

    if (_isPaused || !_engine.isPlaying) return;

    // Periodically reconcile visual clock ONLY when hardware audio is actively playing
    _syncAccum += dt;
    if (_syncAccum >= 0.25 &&
        _musicPlayer != null &&
        _musicPlayer!.state == PlayerState.playing) {
      _syncAccum = 0.0;
      _musicPlayer!.getCurrentPosition().then((pos) {
        if (mounted &&
            pos != null &&
            _engine.isPlaying &&
            !_isPaused &&
            _musicPlayer?.state == PlayerState.playing) {
          _engine.syncAudioPosition(pos.inMicroseconds / 1e6);
        }
      }).catchError((_) {});
    }

    final res = _engine.step(dt);
    if (res.finished) {
      _stopMusic();
      _onSongFinished();
    }
    if (mounted) setState(() {});
  }

  Future<void> _onSongFinished() async {
    widget.host.playSfx(GameSfx.achievement);
    widget.host.triggerHaptic(GameHaptic.heavy);
    final isNew = await widget.host.submitScore(_engine.score);
    await widget.host.saveGameState(_engine.toJson());

    if (_engine.currentRank != 'C' &&
        !widget.host.isStampUnlocked('rhythm_first_gig')) {
      widget.host.unlockStamp('rhythm_first_gig');
    }
    if ((_engine.currentRank == 'S' ||
            _engine.currentRank == 'S+' ||
            _engine.isFullCombo) &&
        !widget.host.isStampUnlocked('rhythm_rank_s')) {
      widget.host.unlockStamp('rhythm_rank_s');
    }

    if (mounted) {
      setState(() => _isNewBest = isNew);
    }
  }

  void _onLaneTap(int lane) {
    if (_isPaused || !_engine.isPlaying) return;
    final judgment = _engine.tapLane(lane);
    if (judgment != null) {
      widget.host.triggerHaptic(
        judgment == HitJudgment.perfect ? GameHaptic.light : GameHaptic.selection,
      );
      if (_engine.maxCombo >= 50 &&
          !widget.host.isStampUnlocked('rhythm_combo_50')) {
        widget.host.unlockStamp('rhythm_combo_50');
      }
    } else {
      widget.host.triggerHaptic(GameHaptic.selection);
    }
    setState(() {});
  }

  void _returnToTrackSelect() {
    _stopMusic();
    widget.host.playSfx(GameSfx.tap);
    setState(() {
      _engine.isPlaying = false;
      _engine.isFinished = false;
      _isPaused = false;
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _stopMusic();
    _musicPlayer?.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_engine.songTime / _engine.track.durationSeconds)
        .clamp(0.0, 1.0);
    final scoreUnit = AppL10n.t('점', ' pts', ' pts');

    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: (event) {
        if (event is KeyDownEvent) {
          if (event.logicalKey == LogicalKeyboardKey.keyD) _onLaneTap(0);
          if (event.logicalKey == LogicalKeyboardKey.keyF) _onLaneTap(1);
          if (event.logicalKey == LogicalKeyboardKey.keyJ) _onLaneTap(2);
          if (event.logicalKey == LogicalKeyboardKey.keyK) _onLaneTap(3);
        }
      },
      child: Stack(
        children: [
          // 60fps Runway Canvas
          Positioned.fill(
            child: CustomPaint(
              painter: NeonRhythmPainter(engine: _engine),
              child: const SizedBox.expand(),
            ),
          ),
          // 4-Lane Zero-Latency Multi-Touch Input Layer (Listener bypasses gesture arena!)
          if (_engine.isPlaying && !_isPaused)
            Positioned.fill(
              child: Row(
                children: [
                  for (var lane = 0; lane < NeonRhythmEngine.laneCount; lane++)
                    Expanded(
                      child: Listener(
                        key: ValueKey('rhythm_lane_$lane'),
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: (_) => _onLaneTap(lane),
                        child: Align(
                          alignment: const Alignment(0, 0.91),
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            height: 46,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Color(NeonRhythmEngine.laneColors[lane])
                                  .withValues(
                                alpha:
                                    0.14 + 0.35 * _engine.lanePressGlow[lane],
                              ),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: Color(NeonRhythmEngine.laneColors[lane])
                                    .withValues(alpha: 0.65),
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              ['D', 'F', 'J', 'K'][lane],
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: Color(NeonRhythmEngine.laneColors[lane])
                                    .withValues(alpha: 0.85),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          // Center Live Combo & Judgment Feedback Overlay
          if (_engine.isPlaying && !_isPaused)
            IgnorePointer(
              child: Align(
                alignment: const Alignment(0, -0.32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_engine.combo >= 2) ...[
                      Text(
                        '${_engine.combo}',
                        style: TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.w900,
                          color: _engine.isMaxFever
                              ? HubTheme.gold
                              : HubTheme.cream,
                          height: 1.0,
                          shadows: const [
                            Shadow(color: Colors.black87, blurRadius: 12),
                          ],
                        ),
                      ),
                      Text(
                        _engine.feverMultiplier > 1
                            ? 'COMBO · FEVER x${_engine.feverMultiplier}'
                            : 'COMBO',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.8,
                          fontWeight: FontWeight.w900,
                          color: _engine.feverMultiplier > 1
                              ? HubTheme.gold
                              : HubTheme.mist,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    if (_engine.lastJudgment != null &&
                        _engine.lastJudgmentTimer > 0)
                      Text(
                        _engine.lastJudgment!.label,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.6,
                          color: Color(_engine.lastJudgment!.colorValue),
                          shadows: const [
                            Shadow(color: Colors.black87, blurRadius: 10),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          // Top HUD (bounded strictly to top bar so playfield below is 100% touchable)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GameHudBar(
                    onPause: () {
                      if (_engine.isPlaying) {
                        widget.host.playSfx(GameSfx.tap);
                        _pauseMusic();
                        setState(() => _isPaused = true);
                      } else {
                        widget.host.exitToHub();
                      }
                    },
                    leadingTitle: AppL10n.t(
                      '네온 런웨이 비트',
                      'Neon Runway Beat',
                      'Neon Runway Beat',
                    ),
                    centerWidget: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: HubTheme.cabinCard.withValues(alpha: 0.84),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: HubTheme.cabinBorder),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${_engine.track.title} · ${_engine.track.bpm.round()} BPM',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                    color: Color(_engine.track.accentColorValue),
                                  ),
                                ),
                                Text(
                                  '${_engine.score}',
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w900,
                                    color: HubTheme.cream,
                                    height: 1.05,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                AppL10n.t('정확도', 'ACC', 'TAMA'),
                                style: const TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: HubTheme.mist,
                                ),
                              ),
                              Text(
                                '${_engine.accuracyPercent.toStringAsFixed(1)}%',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  color: HubTheme.gold,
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
                        color: HubTheme.cabinCard.withValues(alpha: 0.84),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: HubTheme.cabinBorder),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'RANK',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: HubTheme.mist,
                            ),
                          ),
                          Text(
                            _engine.currentRank,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: HubTheme.gold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_engine.isPlaying)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 5,
                          backgroundColor: HubTheme.cabinSurface,
                          color: Color(_engine.track.accentColorValue),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          // Track Selection Lobby
          if (!_engine.isPlaying && !_engine.isFinished) _buildTrackLobby(),
          // Pause Overlay
          if (_isPaused && _engine.isPlaying)
            Positioned.fill(
              child: GamePauseOverlay(
                gameTitle: _engine.track.title,
                onResume: () {
                  widget.host.playSfx(GameSfx.tap);
                  _resumeMusic();
                  setState(() => _isPaused = false);
                },
                onRestart: _startTrack,
                onExit: () {
                  _stopMusic();
                  widget.host.exitToHub();
                },
              ),
            ),
          // End-of-Track Result Overlay
          if (_engine.isFinished)
            Positioned.fill(
              child: GameResultOverlay(
                headline: _engine.isFullCombo
                    ? '★ FULL COMBO! (${_engine.currentRank})'
                    : '${_engine.track.title} · RANK ${_engine.currentRank}',
                scoreValue: '${_engine.score}$scoreUnit',
                bestValue: '${widget.host.bestScore}$scoreUnit',
                isNewBest: _isNewBest,
                accentColor: Color(_engine.track.accentColorValue),
                stats: [
                  (
                    AppL10n.t('정확도', 'Accuracy', 'Katumpakan'),
                    '${_engine.accuracyPercent.toStringAsFixed(1)}%',
                  ),
                  (
                    AppL10n.t('최대 콤보', 'Max Combo', 'Max Combo'),
                    '${_engine.maxCombo}',
                  ),
                  ('PERFECT', '${_engine.perfectCount}'),
                ],
                onRetry: _startTrack,
                onExit: _returnToTrackSelect,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTrackLobby() {
    final flowIndices = <int>[];
    final originalIndices = <int>[];
    for (var i = 0; i < NeonRhythmEngine.tracks.length; i++) {
      if (NeonRhythmEngine.tracks[i].isFlowMusic) {
        flowIndices.add(i);
      } else {
        originalIndices.add(i);
      }
    }

    return Positioned.fill(
      child: ColoredBox(
        color: HubTheme.cabinBg.withValues(alpha: 0.90),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              child: Container(
                width: 368,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: HubTheme.cabinCard,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: const Color(0xFF2EC4B6).withValues(alpha: 0.6),
                    width: 1.4,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.graphic_eq_rounded,
                      color: Color(0xFF2EC4B6),
                      size: 36,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppL10n.t(
                        '네온 런웨이 비트',
                        'Neon Runway Beat',
                        'Neon Runway Beat',
                      ),
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        color: HubTheme.cream,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppL10n.t(
                        'Google Flow Music 5곡 + 오리지널 3곡을 오프라인으로 플레이하세요',
                        'Play 5 Google Flow Music tracks + 3 Originals 100% offline',
                        'Maglaro ng 5 Google Flow Music + 3 Original tracks offline',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11.5, color: HubTheme.mist),
                    ),
                    const SizedBox(height: 12),
                    // Section 1: Google Flow Music Collection
                    _buildSectionHeader(
                      icon: Icons.auto_awesome_rounded,
                      label: AppL10n.t(
                        'GOOGLE FLOW MUSIC (${flowIndices.length}곡)',
                        'GOOGLE FLOW MUSIC (${flowIndices.length})',
                        'GOOGLE FLOW MUSIC (${flowIndices.length})',
                      ),
                      color: HubTheme.gold,
                    ),
                    const SizedBox(height: 6),
                    for (final i in flowIndices) _buildTrackTile(i),
                    const SizedBox(height: 6),
                    // Section 2: Arcade Originals
                    _buildSectionHeader(
                      icon: Icons.music_note_rounded,
                      label: AppL10n.t(
                        '오리지널 신스 트랙 (${originalIndices.length}곡)',
                        'ARCADE ORIGINALS (${originalIndices.length})',
                        'MGA ORIHINAL (${originalIndices.length})',
                      ),
                      color: HubTheme.teal,
                    ),
                    const SizedBox(height: 6),
                    for (final i in originalIndices) _buildTrackTile(i),
                    const SizedBox(height: 8),
                    // Note Speed Selector
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            AppL10n.t(
                              '노트 낙하 속도 (Hi-Speed)',
                              'Note Speed (Hi-Speed)',
                              'Bilis ng Nota (Hi-Speed)',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: HubTheme.mist,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          key: const ValueKey('rhythm_speed_btn'),
                          onPressed: () {
                            widget.host.playSfx(GameSfx.tap);
                            setState(() => _engine.cycleNoteSpeed());
                            widget.host.saveGameState(_engine.toJson());
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: HubTheme.gold,
                            side: BorderSide(
                              color: HubTheme.gold.withValues(alpha: 0.6),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            minimumSize: const Size(70, 32),
                          ),
                          child: Text(
                            '${_engine.noteSpeedMultiplier.toStringAsFixed(1)}x',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const ValueKey('rhythm_start_btn'),
                        onPressed: _startTrack,
                        style: FilledButton.styleFrom(
                          backgroundColor:
                              Color(_engine.track.accentColorValue),
                          foregroundColor: HubTheme.cabinBg,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          AppL10n.t(
                            '트랙 플레이 시작!',
                            'Start Track!',
                            'Simulan ang Kanta!',
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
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

  Widget _buildSectionHeader({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.0,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTrackTile(int index) {
    final t = NeonRhythmEngine.tracks[index];
    final selected = index == _engine.selectedTrackIndex;
    final rec = _engine.recordFor(t.id);
    final accent = Color(t.accentColorValue);

    return GestureDetector(
      key: ValueKey('rhythm_track_$index'),
      onTap: () {
        widget.host.playSfx(GameSfx.tap);
        widget.host.triggerHaptic(GameHaptic.selection);
        setState(() => _engine.selectTrack(index));
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        margin: const EdgeInsets.only(bottom: 7),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.16)
              : HubTheme.cabinSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? accent : HubTheme.cabinBorder,
            width: selected ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Text(
                t.cityCode,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                  color: accent,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: HubTheme.cream,
                          ),
                        ),
                      ),
                      if (t.isFlowMusic) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: HubTheme.gold.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: HubTheme.gold.withValues(alpha: 0.6),
                            ),
                          ),
                          child: const Text(
                            'FLOW',
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w900,
                              color: HubTheme.gold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        t.difficulty.stars,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: Color(t.difficulty.colorValue),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          '${t.difficulty.label} · ${t.bpm.round()} BPM · ${t.formattedDuration}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: HubTheme.mist,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  rec.bestRank == '-' ? 'NEW' : 'RANK ${rec.bestRank}',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    color: rec.bestRank == '-' ? HubTheme.mist : HubTheme.gold,
                  ),
                ),
                if (rec.bestScore > 0)
                  Text(
                    '${rec.bestScore}',
                    style: const TextStyle(fontSize: 10, color: HubTheme.mist),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
