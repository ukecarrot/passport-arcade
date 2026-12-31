import 'dart:math' as math;

enum BarrelMode { solo, party }

enum BarrelStabOutcome {
  ignored,
  safe,
  jackpot,
  pop,
}

/// Pure Dart engine for Pirate Barrel Pop (Solo Treasure Run + 2~6P Party Roulette).
class BarrelPopEngine {
  BarrelPopEngine({int? seed}) : _rng = math.Random(seed) {
    startNewRound();
  }

  static const int totalSlots = 16; // 4x4 slots around oak barrel
  static const List<int> swordColors = [
    0xFFF06449, // Coral
    0xFFF2B84B, // Gold
    0xFF2EC4B6, // Teal
    0xFFA78BFA, // Violet
    0xFF38BDF8, // Sky
    0xFFF472B6, // Pink
  ];

  final math.Random _rng;

  BarrelMode mode = BarrelMode.solo;
  int partyPlayers = 3; // 2..6
  int currentPlayer = 0;
  int? poppedPlayer;

  /// `null` if empty, otherwise the sword color int value inserted into that slot.
  final List<int?> slotSwordColor = List<int?>.filled(totalSlots, null);
  int trapSlotIndex = 0;

  bool isStarted = false;
  bool isPopped = false;
  bool isJackpotRound = false;
  int? lastSlotIndex;

  int roundNumber = 1;
  int bankedScore = 0;
  int roundPot = 0;
  int safeStabsThisRound = 0;
  int totalSafeStreak = 0;
  int maxSafeStreak = 0;
  int partyRoundsPlayed = 0;

  int get stabbedCount => slotSwordColor.where((c) => c != null).length;
  int get remainingSlots => totalSlots - stabbedCount;
  int get totalDisplayScore => bankedScore + roundPot;

  int get currentSwordColor =>
      swordColors[(mode == BarrelMode.party ? currentPlayer : stabbedCount) %
          swordColors.length];

  void startGame({required BarrelMode selectedMode, int players = 3}) {
    mode = selectedMode;
    partyPlayers = players.clamp(2, 6);
    isStarted = true;
    roundNumber = 1;
    bankedScore = 0;
    roundPot = 0;
    totalSafeStreak = 0;
    maxSafeStreak = 0;
    currentPlayer = 0;
    startNewRound();
  }

  void startNewRound({int? forceTrapSlot}) {
    for (var i = 0; i < totalSlots; i++) {
      slotSwordColor[i] = null;
    }
    trapSlotIndex =
        (forceTrapSlot ?? _rng.nextInt(totalSlots)).clamp(0, totalSlots - 1);
    isPopped = false;
    isJackpotRound = false;
    poppedPlayer = null;
    lastSlotIndex = null;
    roundPot = 0;
    safeStabsThisRound = 0;
  }

  BarrelStabOutcome stabSlot(int index) {
    if (!isStarted || isPopped || isJackpotRound) {
      return BarrelStabOutcome.ignored;
    }
    if (index < 0 || index >= totalSlots || slotSwordColor[index] != null) {
      return BarrelStabOutcome.ignored;
    }

    final color = currentSwordColor;
    slotSwordColor[index] = color;
    lastSlotIndex = index;

    if (index == trapSlotIndex) {
      isPopped = true;
      totalSafeStreak = 0;
      roundPot = 0;
      if (mode == BarrelMode.party) {
        poppedPlayer = currentPlayer;
        partyRoundsPlayed++;
      }
      return BarrelStabOutcome.pop;
    }

    // Safe stab!
    safeStabsThisRound++;
    totalSafeStreak++;
    if (totalSafeStreak > maxSafeStreak) maxSafeStreak = totalSafeStreak;

    if (mode == BarrelMode.solo) {
      roundPot += 25 + (safeStabsThisRound - 1) * 10;
      if (stabbedCount >= totalSlots - 1) {
        isJackpotRound = true;
        bankedScore += roundPot + 200;
        roundPot = 0;
        return BarrelStabOutcome.jackpot;
      }
    } else {
      currentPlayer = (currentPlayer + 1) % partyPlayers;
      if (stabbedCount >= totalSlots - 1) {
        isJackpotRound = true;
        partyRoundsPlayed++;
        return BarrelStabOutcome.jackpot;
      }
    }

    return BarrelStabOutcome.safe;
  }

  int cashOutAndNextRound() {
    if (mode != BarrelMode.solo || roundPot <= 0 || isPopped) return 0;
    final gained = roundPot;
    bankedScore += gained;
    roundPot = 0;
    roundNumber++;
    startNewRound();
    return gained;
  }

  void advanceAfterJackpot() {
    roundNumber++;
    if (mode == BarrelMode.party) {
      currentPlayer = 0;
    }
    startNewRound();
  }
}
