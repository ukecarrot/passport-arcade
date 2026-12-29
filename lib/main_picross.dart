import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'games/pocket_picross/picross_catalog.dart';
import 'games/pocket_picross/picross_engine.dart';
import 'games/pocket_picross/picross_screen.dart';
import 'games/pocket_picross/pocket_picross_module.dart';
import 'hub/services/offline_storage.dart';
import 'hub/services/sound_manager.dart';
import 'hub/theme/hub_theme.dart';
import 'hub_sdk/hub_sdk.dart';

/// Standalone entrypoint for the dedicated **몬스터 피크로스** Android APK
/// (`com.voyagearcade.monster_picross`).
///
/// Installs side-by-side with Passport Arcade, launches directly into the
/// Monster Picross experience with Pokemon-style 8-bit chiptune BGM,
/// 20 handcrafted full-color pixel-art monsters, and 100% offline auto-save.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: HubTheme.cabinBg,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final storage = await OfflineStorage.init();
  runApp(
    MonsterPicrossStandaloneApp(
      storage: storage,
      soundManager: SoundManager(enabled: storage.soundEnabled),
    ),
  );
}

class MonsterPicrossStandaloneApp extends StatelessWidget {
  const MonsterPicrossStandaloneApp({
    super.key,
    required this.storage,
    required this.soundManager,
    this.enableBgm = true,
  });

  final OfflineStorage storage;
  final SoundManager soundManager;
  final bool enableBgm;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '몬스터 피크로스',
      debugShowCheckedModeBanner: false,
      theme: HubTheme.build(),
      home: MonsterPicrossStandaloneHome(
        storage: storage,
        soundManager: soundManager,
        enableBgm: enableBgm,
      ),
    );
  }
}

class MonsterPicrossStandaloneHome extends StatefulWidget {
  const MonsterPicrossStandaloneHome({
    super.key,
    required this.storage,
    required this.soundManager,
    this.enableBgm = true,
  });

  final OfflineStorage storage;
  final SoundManager soundManager;
  final bool enableBgm;

  @override
  State<MonsterPicrossStandaloneHome> createState() =>
      _MonsterPicrossStandaloneHomeState();
}

class _MonsterPicrossStandaloneHomeState
    extends State<MonsterPicrossStandaloneHome> {
  static const String _gameId = 'pocket_picross';

  bool _inGame = false;
  late bool _soundOn;
  late bool _hapticOn;
  StampDefinition? _activeToast;
  Timer? _toastTimer;

  @override
  void initState() {
    super.initState();
    _soundOn = widget.storage.soundEnabled;
    _hapticOn = widget.storage.hapticsEnabled;
    widget.soundManager.enabled = _soundOn;
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }

  void _showAchievementToast(StampDefinition stamp) {
    _toastTimer?.cancel();
    setState(() => _activeToast = stamp);
    _toastTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _activeToast = null);
      }
    });
  }

  Future<void> _toggleSound() async {
    final next = !_soundOn;
    await widget.storage.setSoundEnabled(next);
    widget.soundManager.enabled = next;
    if (next) {
      widget.soundManager.play(GameSfx.tap);
    }
    setState(() => _soundOn = next);
  }

  Future<void> _toggleHaptic() async {
    final next = !_hapticOn;
    await widget.storage.setHapticsEnabled(next);
    if (next) {
      HapticFeedback.selectionClick();
    }
    setState(() => _hapticOn = next);
  }

  PocketPicrossEngine _loadProgressSnapshot() {
    final engine = PocketPicrossEngine();
    final saved = widget.storage.loadGameState(_gameId);
    if (saved != null) {
      engine.loadFromJson(saved);
    }
    return engine;
  }

  GameHostBridge _createBridge() {
    return _StandalonePicrossBridge(
      storage: widget.storage,
      soundManager: widget.soundManager,
      isHapticEnabled: () => _hapticOn,
      onStampUnlocked: _showAchievementToast,
      onExitToTitle: () {
        if (mounted) {
          setState(() => _inGame = false);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_inGame) {
      return Scaffold(
        backgroundColor: HubTheme.cabinBg,
        body: Stack(
          children: [
            PocketPicrossScreen(
              host: _createBridge(),
              exitLabel: '타이틀 화면',
              enableBgm: widget.enableBgm && _soundOn,
            ),
            if (_activeToast != null)
              Positioned(
                top: MediaQuery.of(context).padding.top + 8,
                left: 16,
                right: 16,
                child: _buildToastBanner(_activeToast!),
              ),
          ],
        ),
      );
    }

    final snapshot = _loadProgressSnapshot();
    final caughtCount = snapshot.caughtMonsters.length;
    final totalCount = PicrossCatalog.monsters.length;
    final bestScore = widget.storage.getBestScore(_gameId);
    final hasSave = widget.storage.loadGameState(_gameId) != null;

    return Scaffold(
      backgroundColor: HubTheme.cabinBg,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0A1120), Color(0xFF13203A), Color(0xFF0A1120)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 22),
            child: Column(
              children: [
                // Top settings row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFACC15).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFFFACC15).withValues(alpha: 0.4),
                          ),
                        ),
                        child: const Text(
                          'OFFLINE EDITION · v1.0.0',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFFACC15),
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _MiniToggleIcon(
                          key: const ValueKey<String>(
                            'standalone_sound_toggle',
                          ),
                          icon: _soundOn
                              ? Icons.volume_up_rounded
                              : Icons.volume_off_rounded,
                          active: _soundOn,
                          tooltip: '사운드 & BGM',
                          onTap: _toggleSound,
                        ),
                        const SizedBox(width: 8),
                        _MiniToggleIcon(
                          key: const ValueKey<String>(
                            'standalone_haptic_toggle',
                          ),
                          icon: _hapticOn
                              ? Icons.vibration_rounded
                              : Icons.mobile_off_rounded,
                          active: _hapticOn,
                          tooltip: '진동',
                          onTap: _toggleHaptic,
                        ),
                      ],
                    ),
                  ],
                ),
                const Spacer(),
                // Hero icon emblem
                Container(
                  width: 148,
                  height: 148,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(34),
                    border: Border.all(
                      color: const Color(0xFFFACC15).withValues(alpha: 0.75),
                      width: 2.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFF06449).withValues(alpha: 0.28),
                        blurRadius: 34,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    'assets/images/monster_picross_icon.png',
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: HubTheme.cabinCard,
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.catching_pokemon_rounded,
                        size: 72,
                        color: HubTheme.coral,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  '몬스터 피크로스',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    color: HubTheme.cream,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  '숫자 힌트로 숨겨진 포켓몬 스타일 픽셀 몬스터 20종을 포획하세요!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: HubTheme.mist,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: HubTheme.emerald.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: HubTheme.emerald.withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.music_note_rounded,
                        size: 14,
                        color: HubTheme.emerald,
                      ),
                      SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          '8-bit 레트로 포켓몬 감성 BGM 2곡 내장 (오프라인)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: HubTheme.emerald,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                // Progress card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: HubTheme.cabinCard,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: HubTheme.cabinBorder),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _StatBlock(
                              label: '몬스터 도감',
                              value: '$caughtCount / $totalCount',
                              color: HubTheme.gold,
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 34,
                            color: HubTheme.cabinBorder,
                          ),
                          Expanded(
                            child: _StatBlock(
                              label: '최고 점수',
                              value: '$bestScore점',
                              color: HubTheme.teal,
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 34,
                            color: HubTheme.cabinBorder,
                          ),
                          Expanded(
                            child: _StatBlock(
                              label: 'BGM',
                              value: _soundOn
                                  ? snapshot.bgmTrack.label
                                  : '음소거',
                              color: HubTheme.emerald,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: totalCount == 0
                              ? 0
                              : caughtCount / totalCount,
                          minHeight: 7,
                          backgroundColor: HubTheme.cabinBg,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFFFACC15),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                // Primary Play CTA
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const ValueKey<String>(
                      'standalone_picross_start_btn',
                    ),
                    onPressed: () {
                      widget.soundManager.play(GameSfx.tap);
                      if (_hapticOn) HapticFeedback.mediumImpact();
                      setState(() => _inGame = true);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFACC15),
                      foregroundColor: HubTheme.cabinBg,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 26),
                    label: Text(
                      hasSave ? '이어서 플레이하기' : '모험 시작하기',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  '5×5 입문 · 10×10 클래식 · 12×12 베테랑 · 15×15 마스터 · 100% 오프라인',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: HubTheme.mist),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToastBanner(StampDefinition stamp) {
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: HubTheme.cabinCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: stamp.inkColor, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 14,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: stamp.inkColor.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(stamp.icon, color: stamp.inkColor, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '도감 업적 달성 · ${stamp.cityCode}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: stamp.inkColor,
                    ),
                  ),
                  Text(
                    stamp.title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: HubTheme.cream,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniToggleIcon extends StatelessWidget {
  const _MiniToggleIcon({
    super.key,
    required this.icon,
    required this.active,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final bool active;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: HubTheme.cabinCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active
                  ? HubTheme.gold.withValues(alpha: 0.6)
                  : HubTheme.cabinBorder,
            ),
          ),
          child: Icon(
            icon,
            size: 19,
            color: active ? HubTheme.gold : HubTheme.mist,
          ),
        ),
      ),
    );
  }
}

class _StatBlock extends StatelessWidget {
  const _StatBlock({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: HubTheme.mist),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _StandalonePicrossBridge implements GameHostBridge {
  _StandalonePicrossBridge({
    required this.storage,
    required this.soundManager,
    required this.isHapticEnabled,
    required this.onStampUnlocked,
    required this.onExitToTitle,
  });

  static const String _gameId = 'pocket_picross';
  final OfflineStorage storage;
  final SoundManager soundManager;
  final bool Function() isHapticEnabled;
  final ValueChanged<StampDefinition> onStampUnlocked;
  final VoidCallback onExitToTitle;

  @override
  int get bestScore => storage.getBestScore(_gameId);

  @override
  bool isStampUnlocked(String stampId) => storage.isStampUnlocked(stampId);

  @override
  Future<bool> submitScore(int score) => storage.submitScore(_gameId, score);

  @override
  Future<void> recordSessionStarted() => storage.incrementPlayCount(_gameId);

  @override
  Future<bool> unlockStamp(String stampId) async {
    final newly = await storage.unlockStamp(stampId);
    if (newly) {
      const module = PocketPicrossModule();
      for (final s in module.metadata.stamps) {
        if (s.id == stampId) {
          onStampUnlocked(s);
          break;
        }
      }
    }
    return newly;
  }

  @override
  Future<void> saveGameState(Map<String, dynamic>? state) =>
      storage.saveGameState(_gameId, state);

  @override
  Map<String, dynamic>? loadGameState() => storage.loadGameState(_gameId);

  @override
  void playSfx(GameSfx sfx) {
    soundManager.play(sfx);
  }

  @override
  void triggerHaptic(GameHaptic haptic) {
    if (!isHapticEnabled()) return;
    switch (haptic) {
      case GameHaptic.selection:
        HapticFeedback.selectionClick();
      case GameHaptic.light:
        HapticFeedback.lightImpact();
      case GameHaptic.medium:
        HapticFeedback.mediumImpact();
      case GameHaptic.heavy:
        HapticFeedback.heavyImpact();
    }
  }

  @override
  void exitToHub() {
    onExitToTitle();
  }
}
