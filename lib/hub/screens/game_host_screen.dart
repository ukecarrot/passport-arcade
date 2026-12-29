import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import '../services/app_l10n.dart';
import '../services/hub_controller.dart';
import '../theme/hub_theme.dart';

/// Dynamically mounts and runs any [MiniGameModule] inside the Hub,
/// injecting a [GameHostBridge] and displaying Passport Stamp unlock banners.
class GameHostScreen extends StatefulWidget {
  const GameHostScreen({
    super.key,
    required this.module,
    required this.controller,
  });

  final MiniGameModule module;
  final HubController controller;

  @override
  State<GameHostScreen> createState() => _GameHostScreenState();
}

class _GameHostScreenState extends State<GameHostScreen> {
  late final _HubGameBridge _bridge;
  StampDefinition? _activeStampToast;
  Timer? _toastTimer;

  @override
  void initState() {
    super.initState();
    _bridge = _HubGameBridge(
      gameId: widget.module.metadata.id,
      controller: widget.controller,
      onStampUnlocked: _showStampToast,
      onExit: () {
        if (mounted) Navigator.of(context).pop();
      },
    );
  }

  void _showStampToast(StampDefinition stamp) {
    if (!mounted) return;
    _toastTimer?.cancel();
    setState(() => _activeStampToast = stamp);
    _toastTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _activeStampToast = null);
    });
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HubTheme.cabinBg,
      body: Stack(
        children: [
          Positioned.fill(
            child: widget.module.buildGame(context, _bridge),
          ),
          // Animated Passport Stamp unlock toast banner
          AnimatedPositioned(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutBack,
            top: _activeStampToast != null
                ? MediaQuery.paddingOf(context).top + 12
                : -110,
            left: 18,
            right: 18,
            child: _activeStampToast == null
                ? const SizedBox.shrink()
                : _StampUnlockBanner(stamp: _activeStampToast!),
          ),
        ],
      ),
    );
  }
}

class _StampUnlockBanner extends StatelessWidget {
  const _StampUnlockBanner({required this.stamp});

  final StampDefinition stamp;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: HubTheme.cabinCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: stamp.inkColor, width: 1.6),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: stamp.inkColor.withValues(alpha: 0.2),
                border: Border.all(color: stamp.inkColor, width: 1.5),
              ),
              child: Icon(stamp.icon, color: stamp.inkColor, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${AppL10n.t('여권 스탬프 획득', 'Passport Stamp Unlocked', 'Bagong Tatak sa Pasaporte')} · ${stamp.cityCode}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: stamp.inkColor,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppL10n.stampTitle(stamp),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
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

class _HubGameBridge implements GameHostBridge {
  _HubGameBridge({
    required this.gameId,
    required this.controller,
    required this.onStampUnlocked,
    required this.onExit,
  });

  final String gameId;
  final HubController controller;
  final void Function(StampDefinition stamp) onStampUnlocked;
  final VoidCallback onExit;

  @override
  int get bestScore => controller.storage.getBestScore(gameId);

  @override
  bool isStampUnlocked(String stampId) =>
      controller.storage.isStampUnlocked(stampId);

  @override
  Future<bool> submitScore(int score) => controller.submitScore(gameId, score);

  @override
  Future<void> recordSessionStarted() =>
      controller.recordSessionStarted(gameId);

  @override
  Future<bool> unlockStamp(String stampId) async {
    final newlyUnlocked = await controller.unlockStamp(stampId);
    if (newlyUnlocked) {
      final stamp = controller.findStampById(stampId);
      if (stamp != null) onStampUnlocked(stamp);
    }
    return newlyUnlocked;
  }

  @override
  Future<void> saveGameState(Map<String, dynamic>? state) =>
      controller.storage.saveGameState(gameId, state);

  @override
  Map<String, dynamic>? loadGameState() =>
      controller.storage.loadGameState(gameId);

  @override
  void playSfx(GameSfx sfx) => controller.playSfx(sfx);

  @override
  void triggerHaptic(GameHaptic haptic) => controller.triggerHaptic(haptic);

  @override
  void exitToHub() {
    controller.playSfx(GameSfx.tap);
    onExit();
  }
}
