import 'game_sfx.dart';

/// Services injected by the Hub into every running [MiniGameModule].
///
/// Keeps every mini-game decoupled from storage implementation, audio plugins,
/// navigation, and global settings so games remain modular and unit-testable.
abstract class GameHostBridge {
  /// Returns the player's current offline personal best score for this game.
  int get bestScore;

  /// Returns true if the given stamp ID has already been unlocked.
  bool isStampUnlocked(String stampId);

  /// Records a completed (or live) score. Returns `true` if a new personal best was set.
  Future<bool> submitScore(int score);

  /// Increments the play-session counter for this game (call once per new run).
  Future<void> recordSessionStarted();

  /// Unlocks a Passport Stamp by ID. Returns `true` if newly unlocked (shows toast banner).
  Future<bool> unlockStamp(String stampId);

  /// Persists arbitrary JSON state for this game (e.g. mid-game offline auto-save).
  Future<void> saveGameState(Map<String, dynamic>? state);

  /// Loads previously persisted JSON state for this game, or null if none exists.
  Map<String, dynamic>? loadGameState();

  /// Plays a Hub-bundled offline sound effect (respecting global sound toggle).
  void playSfx(GameSfx sfx);

  /// Triggers native Android haptic feedback (respecting global haptic toggle).
  void triggerHaptic(GameHaptic haptic);

  /// Exits back to the Passport Arcade Hub library.
  void exitToHub();
}
