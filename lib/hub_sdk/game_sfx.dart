/// Standardized sound effects provided by the Passport Arcade Hub.
///
/// Mini-games play SFX through [GameHostBridge.playSfx] so global mute settings
/// and offline asset loading are managed consistently by the Hub.
enum GameSfx {
  tap('sfx/tap.wav'),
  pickup('sfx/pickup.wav'),
  combo('sfx/combo.wav'),
  clear('sfx/clear.wav'),
  stamp('sfx/stamp.wav'),
  boost('sfx/boost.wav'),
  error('sfx/error.wav'),
  gameOver('sfx/gameover.wav'),
  achievement('sfx/achievement.wav');

  const GameSfx(this.assetPath);
  final String assetPath;
}

/// Standardized tactile feedback strengths routed through the Hub.
enum GameHaptic {
  light,
  medium,
  heavy,
  selection,
}
