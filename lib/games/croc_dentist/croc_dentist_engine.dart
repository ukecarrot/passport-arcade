import 'dart:math' as math;

enum CrocMode { solo, party }

enum CrocPressOutcome {
  ignored,
  safe,
  perfectClear,
  chomp,
}

/// Pure Dart engine for Croc Dentist Roulette (Solo Survival + 2~6P Local Party).
class CrocDentistEngine {
  CrocDentistEngine({int? seed}) : _rng = math.Random(seed) {
    startNewRound();
  }

  static const int totalTeeth = 14; // 7 upper + 7 lower
  static const List<int> playerColors = [
    0xFFF06449, // P1 Coral
    0xFFF2B84B, // P2 Gold
    0xFF2EC4B6, // P3 Teal
    0xFFA78BFA, // P4 Violet
    0xFF38BDF8, // P5 Sky
    0xFFF472B6, // P6 Pink
  ];

  final math.Random _rng;

  CrocMode mode = CrocMode.solo;
  int partyPlayers = 3; // 2..6
  int currentPlayer = 0; // 0..partyPlayers-1
  int? chompedPlayer;

  final List<bool> pressed = List<bool>.filled(totalTeeth, false);
  int soreToothIndex = 0;

  bool isStarted = false;
  bool isChomped = false;
  bool isPerfectRound = false;
  int? lastPressedTooth;

  int roundNumber = 1;
  int bankedScore = 0;
  int roundPot = 0;
  int safeStreak = 0;
  int maxSafeStreak = 0;
  int roundsCleared = 0;
  int partyRoundsPlayed = 0;

  int get pressedCount => pressed.where((p) => p).length;
  int get remainingTeeth => totalTeeth - pressedCount;
  int get nextSafePoints => 20 + pressedCount * 10;
  int get totalDisplayScore => bankedScore + roundPot;

  void startGame({required CrocMode selectedMode, int players = 3}) {
    mode = selectedMode;
    partyPlayers = players.clamp(2, 6);
    isStarted = true;
    roundNumber = 1;
    bankedScore = 0;
    roundPot = 0;
    safeStreak = 0;
    maxSafeStreak = 0;
    roundsCleared = 0;
    currentPlayer = 0;
    startNewRound();
  }

  void startNewRound({int? forceSoreTooth}) {
    for (var i = 0; i < totalTeeth; i++) {
      pressed[i] = false;
    }
    soreToothIndex = (forceSoreTooth ?? _rng.nextInt(totalTeeth))
        .clamp(0, totalTeeth - 1);
    isChomped = false;
    isPerfectRound = false;
    chompedPlayer = null;
    lastPressedTooth = null;
    roundPot = 0;
  }

  CrocPressOutcome pressTooth(int index) {
    if (!isStarted || isChomped || isPerfectRound) {
      return CrocPressOutcome.ignored;
    }
    if (index < 0 || index >= totalTeeth || pressed[index]) {
      return CrocPressOutcome.ignored;
    }

    pressed[index] = true;
    lastPressedTooth = index;

    if (index == soreToothIndex) {
      isChomped = true;
      safeStreak = 0;
      roundPot = 0;
      if (mode == CrocMode.party) {
        chompedPlayer = currentPlayer;
        partyRoundsPlayed++;
      }
      return CrocPressOutcome.chomp;
    }

    // Safe tooth!
    safeStreak++;
    if (safeStreak > maxSafeStreak) maxSafeStreak = safeStreak;

    if (mode == CrocMode.solo) {
      roundPot += 20 + (pressedCount - 1) * 10;
      // If all 13 safe teeth are pressed -> Perfect Clear Jackpot!
      if (pressedCount >= totalTeeth - 1) {
        isPerfectRound = true;
        bankedScore += roundPot + 150;
        roundPot = 0;
        roundsCleared++;
        return CrocPressOutcome.perfectClear;
      }
    } else {
      // Party mode rotates turn
      currentPlayer = (currentPlayer + 1) % partyPlayers;
      if (pressedCount >= totalTeeth - 1) {
        // Only sore tooth left — next player is trapped automatically or round wraps
        isPerfectRound = true;
        partyRoundsPlayed++;
        return CrocPressOutcome.perfectClear;
      }
    }

    return CrocPressOutcome.safe;
  }

  /// Banks current solo pot and starts the next round safely.
  int cashOutAndNextRound() {
    if (mode != CrocMode.solo || roundPot <= 0 || isChomped) return 0;
    final gained = roundPot;
    bankedScore += gained;
    roundPot = 0;
    roundsCleared++;
    roundNumber++;
    startNewRound();
    return gained;
  }

  void advanceAfterPerfect() {
    roundNumber++;
    if (mode == CrocMode.party) {
      currentPlayer = 0;
    }
    startNewRound();
  }
}
