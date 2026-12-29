import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../hub_sdk/hub_sdk.dart';
import 'offline_storage.dart';
import 'sound_manager.dart';
import 'update_service.dart';

/// Central state controller for the Passport Arcade Hub.
class HubController extends ChangeNotifier {
  HubController({
    required this.storage,
    required this.modules,
    SoundManager? soundManager,
    UpdateService? updateService,
    this.autoCheckUpdates = true,
  })  : soundManager = soundManager ?? SoundManager(enabled: storage.soundEnabled),
        updateService = updateService ?? UpdateService();

  final OfflineStorage storage;
  final List<MiniGameModule> modules;
  final SoundManager soundManager;
  final UpdateService updateService;
  final bool autoCheckUpdates;

  GameGenre? _selectedGenre;
  bool _onlyOneHand = false;

  GameGenre? get selectedGenre => _selectedGenre;
  bool get onlyOneHand => _onlyOneHand;
  bool get soundEnabled => storage.soundEnabled;
  bool get hapticsEnabled => storage.hapticsEnabled;

  List<MiniGameModule> get filteredModules {
    return modules.where((m) {
      if (_selectedGenre != null && m.metadata.genre != _selectedGenre) {
        return false;
      }
      if (_onlyOneHand && !m.metadata.oneHandFriendly) {
        return false;
      }
      return true;
    }).toList();
  }

  List<StampDefinition> get allStamps => [
        for (final m in modules) ...m.metadata.stamps,
      ];

  int get unlockedStampCount {
    final unlocked = storage.unlockedStamps;
    return allStamps.where((s) => unlocked.contains(s.id)).length;
  }

  int get totalPlays =>
      storage.getTotalPlayCount(modules.map((m) => m.metadata.id));

  String get travelerRankTitle {
    final count = unlockedStampCount;
    if (count >= 8) return '월드 노마드 캡틴';
    if (count >= 5) return '퍼스트 클래스 여행자';
    if (count >= 2) return '단골 비즈니스 승객';
    if (count >= 1) return '첫 여권 개시 여행자';
    return '신규 탑승객';
  }

  void setGenreFilter(GameGenre? genre) {
    _selectedGenre = genre;
    triggerHaptic(GameHaptic.selection);
    playSfx(GameSfx.tap);
    notifyListeners();
  }

  void toggleOneHandFilter() {
    _onlyOneHand = !_onlyOneHand;
    triggerHaptic(GameHaptic.selection);
    playSfx(GameSfx.tap);
    notifyListeners();
  }

  Future<void> toggleSound() async {
    final next = !storage.soundEnabled;
    await storage.setSoundEnabled(next);
    soundManager.enabled = next;
    if (next) playSfx(GameSfx.tap);
    notifyListeners();
  }

  Future<void> toggleHaptics() async {
    final next = !storage.hapticsEnabled;
    await storage.setHapticsEnabled(next);
    if (next) triggerHaptic(GameHaptic.light);
    notifyListeners();
  }

  void playSfx(GameSfx sfx) {
    soundManager.play(sfx);
  }

  void triggerHaptic(GameHaptic haptic) {
    if (!storage.hapticsEnabled) return;
    switch (haptic) {
      case GameHaptic.light:
        HapticFeedback.lightImpact();
      case GameHaptic.medium:
        HapticFeedback.mediumImpact();
      case GameHaptic.heavy:
        HapticFeedback.heavyImpact();
      case GameHaptic.selection:
        HapticFeedback.selectionClick();
    }
  }

  Future<bool> submitScore(String gameId, int score) async {
    final isNewBest = await storage.submitScore(gameId, score);
    notifyListeners();
    return isNewBest;
  }

  Future<void> recordSessionStarted(String gameId) async {
    await storage.incrementPlayCount(gameId);
    notifyListeners();
  }

  Future<bool> unlockStamp(String stampId) async {
    final unlocked = await storage.unlockStamp(stampId);
    if (unlocked) {
      playSfx(GameSfx.achievement);
      triggerHaptic(GameHaptic.heavy);
      notifyListeners();
    }
    return unlocked;
  }

  Future<void> resetProgress() async {
    await storage.resetAllProgress(modules.map((m) => m.metadata.id));
    notifyListeners();
  }

  StampDefinition? findStampById(String stampId) {
    for (final s in allStamps) {
      if (s.id == stampId) return s;
    }
    return null;
  }

  @override
  void dispose() {
    soundManager.dispose();
    updateService.dispose();
    super.dispose();
  }
}
