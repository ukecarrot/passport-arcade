import 'package:audioplayers/audioplayers.dart';

import '../../hub_sdk/game_sfx.dart';

/// Plays bundled offline WAV sound effects using a small pool of players
/// so rapid overlapping arcade hits sound crisp without clipping.
class SoundManager {
  SoundManager({this.enabled = true});

  bool enabled;
  final List<AudioPlayer> _pool = <AudioPlayer>[];
  int _cursor = 0;
  static const int _poolSize = 4;

  AudioPlayer? _nextPlayer() {
    try {
      if (_pool.length < _poolSize) {
        final player = AudioPlayer();
        player.setReleaseMode(ReleaseMode.stop);
        player.setAudioContext(
          AudioContext(
            android: const AudioContextAndroid(
              isSpeakerphoneOn: false,
              stayAwake: false,
              contentType: AndroidContentType.sonification,
              usageType: AndroidUsageType.game,
              audioFocus: AndroidAudioFocus.none,
            ),
          ),
        );
        _pool.add(player);
        return player;
      }
      final player = _pool[_cursor % _pool.length];
      _cursor = (_cursor + 1) % _pool.length;
      return player;
    } catch (_) {
      return null;
    }
  }

  Future<void> play(GameSfx sfx) async {
    if (!enabled) return;
    final player = _nextPlayer();
    if (player == null) return;
    try {
      await player.stop();
      await player.play(AssetSource(sfx.assetPath), volume: 0.72);
    } catch (_) {
      // Safely ignore in headless test environments or before first web gesture.
    }
  }

  Future<void> dispose() async {
    for (final p in _pool) {
      try {
        await p.dispose();
      } catch (_) {}
    }
    _pool.clear();
  }
}
