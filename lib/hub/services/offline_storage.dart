import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// 100% offline persistent storage for Passport Arcade.
///
/// Stores per-game best scores, session counts, unlocked passport stamps,
/// serialized mid-game resume states, and audio/haptic preferences.
class OfflineStorage {
  OfflineStorage(this._prefs);

  final SharedPreferences _prefs;

  static const _kSoundEnabled = 'hub_sound_enabled';
  static const _kHapticsEnabled = 'hub_haptics_enabled';
  static const _kUnlockedStamps = 'hub_unlocked_stamps';
  static const _kLanguageCode = 'hub_language_code';

  static Future<OfflineStorage> init() async {
    final prefs = await SharedPreferences.getInstance();
    return OfflineStorage(prefs);
  }

  bool get soundEnabled => _prefs.getBool(_kSoundEnabled) ?? true;
  Future<void> setSoundEnabled(bool value) =>
      _prefs.setBool(_kSoundEnabled, value);

  bool get hapticsEnabled => _prefs.getBool(_kHapticsEnabled) ?? true;
  Future<void> setHapticsEnabled(bool value) =>
      _prefs.setBool(_kHapticsEnabled, value);

  String get languageCode => _prefs.getString(_kLanguageCode) ?? 'ko';
  Future<void> setLanguageCode(String code) =>
      _prefs.setString(_kLanguageCode, code);

  int getBestScore(String gameId) => _prefs.getInt('best_$gameId') ?? 0;

  Future<bool> submitScore(String gameId, int score) async {
    final current = getBestScore(gameId);
    if (score > current) {
      await _prefs.setInt('best_$gameId', score);
      return true;
    }
    return false;
  }

  int getPlayCount(String gameId) => _prefs.getInt('plays_$gameId') ?? 0;

  Future<int> incrementPlayCount(String gameId) async {
    final next = getPlayCount(gameId) + 1;
    await _prefs.setInt('plays_$gameId', next);
    return next;
  }

  int getTotalPlayCount(Iterable<String> gameIds) {
    var total = 0;
    for (final id in gameIds) {
      total += getPlayCount(id);
    }
    return total;
  }

  Set<String> get unlockedStamps =>
      (_prefs.getStringList(_kUnlockedStamps) ?? const <String>[]).toSet();

  bool isStampUnlocked(String stampId) => unlockedStamps.contains(stampId);

  Future<bool> unlockStamp(String stampId) async {
    final stamps = unlockedStamps;
    if (stamps.contains(stampId)) return false;
    stamps.add(stampId);
    await _prefs.setStringList(_kUnlockedStamps, stamps.toList());
    await _prefs.setString(
      'stamp_date_$stampId',
      DateTime.now().toIso8601String(),
    );
    return true;
  }

  DateTime? getStampUnlockedDate(String stampId) {
    final raw = _prefs.getString('stamp_date_$stampId');
    return raw == null ? null : DateTime.tryParse(raw);
  }

  Future<void> saveGameState(String gameId, Map<String, dynamic>? state) async {
    final key = 'state_$gameId';
    if (state == null) {
      await _prefs.remove(key);
    } else {
      await _prefs.setString(key, jsonEncode(state));
    }
  }

  Map<String, dynamic>? loadGameState(String gameId) {
    final raw = _prefs.getString('state_$gameId');
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<void> resetAllProgress(Iterable<String> gameIds) async {
    for (final id in gameIds) {
      await _prefs.remove('best_$id');
      await _prefs.remove('plays_$id');
      await _prefs.remove('state_$id');
    }
    for (final stamp in unlockedStamps) {
      await _prefs.remove('stamp_date_$stamp');
    }
    await _prefs.remove(_kUnlockedStamps);
  }
}
