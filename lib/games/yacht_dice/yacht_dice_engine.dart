import 'dart:math' as math;

enum YachtCategory {
  ones('에이스 (1)', true),
  twos('듀스 (2)', true),
  threes('트레이 (3)', true),
  fours('포스 (4)', true),
  fives('파이브 (5)', true),
  sixes('식스 (6)', true),
  choice('초이스', false),
  fourOfKind('포카드', false),
  fullHouse('풀하우스', false),
  smallStraight('S.스트레이트', false),
  largeStraight('L.스트레이트', false),
  yacht('야추!', false);

  const YachtCategory(this.koreanName, this.isUpper);

  final String koreanName;
  final bool isUpper;
}

class YachtScorecard {
  final Map<YachtCategory, int> scores = {};

  bool isFilled(YachtCategory cat) => scores.containsKey(cat);
  bool get isComplete => scores.length == YachtCategory.values.length;

  int get upperSum {
    var sum = 0;
    for (final cat in YachtCategory.values) {
      if (cat.isUpper) sum += scores[cat] ?? 0;
    }
    return sum;
  }

  bool get hasUpperBonus => upperSum >= 63;
  int get upperBonus => hasUpperBonus ? 35 : 0;

  int get lowerSum {
    var sum = 0;
    for (final cat in YachtCategory.values) {
      if (!cat.isUpper) sum += scores[cat] ?? 0;
    }
    return sum;
  }

  int get total => upperSum + upperBonus + lowerSum;

  Map<String, dynamic> toJson() => {
        for (final e in scores.entries) e.key.name: e.value,
      };

  void loadFromJson(Map<String, dynamic> json) {
    scores.clear();
    for (final cat in YachtCategory.values) {
      final v = json[cat.name];
      if (v is num) scores[cat] = v.toInt();
    }
  }
}

/// Pure Dart Yacht Dice engine with authentic 12-category scoring,
/// Solo High-Score mode, and offline tactical Captain AI opponent.
class YachtDiceEngine {
  YachtDiceEngine({int? seed}) : _rng = math.Random(seed) {
    reset(vsAi: false);
  }

  final math.Random _rng;

  bool vsAiMode = false;
  final YachtScorecard playerCard = YachtScorecard();
  final YachtScorecard aiCard = YachtScorecard();

  List<int> dice = [1, 2, 3, 4, 5];
  List<bool> held = [false, false, false, false, false];
  int rollsLeft = 3;
  bool hasRolledThisTurn = false;
  bool isGameOver = false;
  String? lastHighlightBanner;
  String? lastAiSummary;

  static int evaluateCategory(YachtCategory cat, List<int> dice) {
    final counts = <int, int>{};
    var sum = 0;
    for (final d in dice) {
      counts[d] = (counts[d] ?? 0) + 1;
      sum += d;
    }
    final freqs = counts.values.toList()..sort((a, b) => b.compareTo(a));
    final unique = counts.keys.toSet();

    switch (cat) {
      case YachtCategory.ones:
        return (counts[1] ?? 0) * 1;
      case YachtCategory.twos:
        return (counts[2] ?? 0) * 2;
      case YachtCategory.threes:
        return (counts[3] ?? 0) * 3;
      case YachtCategory.fours:
        return (counts[4] ?? 0) * 4;
      case YachtCategory.fives:
        return (counts[5] ?? 0) * 5;
      case YachtCategory.sixes:
        return (counts[6] ?? 0) * 6;
      case YachtCategory.choice:
        return sum;
      case YachtCategory.fourOfKind:
        return freqs.isNotEmpty && freqs.first >= 4 ? sum : 0;
      case YachtCategory.fullHouse:
        if (freqs.length == 1 && freqs.first == 5) return sum;
        if (freqs.length == 2 && freqs[0] == 3 && freqs[1] == 2) return sum;
        return 0;
      case YachtCategory.smallStraight:
        final has1234 = unique.containsAll([1, 2, 3, 4]);
        final has2345 = unique.containsAll([2, 3, 4, 5]);
        final has3456 = unique.containsAll([3, 4, 5, 6]);
        return (has1234 || has2345 || has3456) ? 15 : 0;
      case YachtCategory.largeStraight:
        final has1to5 = unique.containsAll([1, 2, 3, 4, 5]);
        final has2to6 = unique.containsAll([2, 3, 4, 5, 6]);
        return (has1to5 || has2to6) ? 30 : 0;
      case YachtCategory.yacht:
        return freqs.isNotEmpty && freqs.first == 5 ? 50 : 0;
    }
  }

  void reset({required bool vsAi}) {
    vsAiMode = vsAi;
    playerCard.scores.clear();
    aiCard.scores.clear();
    dice = [1, 2, 3, 4, 5];
    held = [false, false, false, false, false];
    rollsLeft = 3;
    hasRolledThisTurn = false;
    isGameOver = false;
    lastHighlightBanner = null;
    lastAiSummary = null;
  }

  bool rollDice() {
    if (isGameOver || rollsLeft <= 0) return false;
    for (var i = 0; i < 5; i++) {
      if (!held[i] || !hasRolledThisTurn) {
        dice[i] = 1 + _rng.nextInt(6);
      }
    }
    hasRolledThisTurn = true;
    rollsLeft--;
    lastHighlightBanner = _detectRolledComboBanner(dice);
    return true;
  }

  void toggleHold(int index) {
    if (!hasRolledThisTurn || isGameOver || index < 0 || index >= 5) return;
    held[index] = !held[index];
  }

  int previewScore(YachtCategory cat) {
    if (!hasRolledThisTurn || playerCard.isFilled(cat)) return 0;
    return evaluateCategory(cat, dice);
  }

  /// Commits [cat] for the player, optionally executes the Captain AI turn,
  /// and prepares the next turn. Returns the scored points or null if invalid.
  int? selectCategory(YachtCategory cat) {
    if (!hasRolledThisTurn || isGameOver || playerCard.isFilled(cat)) {
      return null;
    }
    final pts = evaluateCategory(cat, dice);
    playerCard.scores[cat] = pts;

    if (vsAiMode && !aiCard.isComplete) {
      _playAiTurn();
    }

    if (playerCard.isComplete && (!vsAiMode || aiCard.isComplete)) {
      isGameOver = true;
    } else {
      rollsLeft = 3;
      hasRolledThisTurn = false;
      held = [false, false, false, false, false];
      lastHighlightBanner = null;
    }
    return pts;
  }

  void _playAiTurn() {
    final aiDice = List<int>.generate(5, (_) => 1 + _rng.nextInt(6));
    // Two smart rerolls aiming for most frequent face or straight
    for (var r = 0; r < 2; r++) {
      if (evaluateCategory(YachtCategory.yacht, aiDice) == 50 ||
          evaluateCategory(YachtCategory.largeStraight, aiDice) == 30) {
        break;
      }
      final counts = <int, int>{};
      for (final d in aiDice) {
        counts[d] = (counts[d] ?? 0) + 1;
      }
      var bestFace = 6;
      var bestCnt = 0;
      counts.forEach((face, cnt) {
        if (cnt > bestCnt || (cnt == bestCnt && face > bestFace)) {
          bestCnt = cnt;
          bestFace = face;
        }
      });
      for (var i = 0; i < 5; i++) {
        if (aiDice[i] != bestFace) {
          aiDice[i] = 1 + _rng.nextInt(6);
        }
      }
    }

    YachtCategory? bestCat;
    var bestUtility = -1000.0;
    var bestPts = 0;

    for (final cat in YachtCategory.values) {
      if (aiCard.isFilled(cat)) continue;
      final pts = evaluateCategory(cat, aiDice);
      var utility = pts.toDouble();
      // Slightly prefer saving choice / prioritizing high combos & upper bonus
      if (cat == YachtCategory.choice && pts < 22) utility -= 8;
      if (cat == YachtCategory.yacht && pts == 0) utility -= 20;
      if (cat.isUpper && pts >= (cat.index + 1) * 3) utility += 7;
      if (utility > bestUtility) {
        bestUtility = utility;
        bestCat = cat;
        bestPts = pts;
      }
    }
    if (bestCat != null) {
      aiCard.scores[bestCat] = bestPts;
      lastAiSummary = '기장 AI: ${bestCat.koreanName} +$bestPts점';
    }
  }

  String? _detectRolledComboBanner(List<int> d) {
    if (evaluateCategory(YachtCategory.yacht, d) == 50) return '★ YACHT! 50점 찬스 ★';
    if (evaluateCategory(YachtCategory.largeStraight, d) == 30) {
      return '라지 스트레이트! (30점)';
    }
    if (evaluateCategory(YachtCategory.fullHouse, d) > 0) {
      return '풀하우스 완성!';
    }
    if (evaluateCategory(YachtCategory.fourOfKind, d) > 0) {
      return '포카드 완성!';
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'vsAiMode': vsAiMode,
        'player': playerCard.toJson(),
        'ai': aiCard.toJson(),
        'dice': dice,
        'held': held,
        'rollsLeft': rollsLeft,
        'hasRolled': hasRolledThisTurn,
      };

  bool loadFromJson(Map<String, dynamic> json) {
    try {
      vsAiMode = json['vsAiMode'] == true;
      playerCard.loadFromJson(
        Map<String, dynamic>.from(json['player'] as Map),
      );
      aiCard.loadFromJson(
        Map<String, dynamic>.from(json['ai'] as Map),
      );
      final rawDice = (json['dice'] as List<dynamic>).map((e) => (e as num).toInt()).toList();
      final rawHeld = (json['held'] as List<dynamic>).map((e) => e == true).toList();
      if (rawDice.length == 5 && rawHeld.length == 5) {
        dice = rawDice;
        held = rawHeld;
      }
      rollsLeft = (json['rollsLeft'] as num?)?.toInt() ?? 3;
      hasRolledThisTurn = json['hasRolled'] == true;
      isGameOver = playerCard.isComplete && (!vsAiMode || aiCard.isComplete);
      return !isGameOver && playerCard.scores.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}
