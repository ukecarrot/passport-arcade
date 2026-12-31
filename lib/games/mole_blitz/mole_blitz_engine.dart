import 'dart:math' as math;

import '../../hub/services/app_l10n.dart';

enum MoleGameMode { stage, challenge }

enum MoleKind {
  normal,
  golden,
  helmet,
  bomb,
  clock,
}

class MoleStageSpec {
  const MoleStageSpec({
    required this.stageIndex, // 0..49
    required this.worldIndex, // 0..4
    required this.rows,
    required this.cols,
    required this.timeLimitSeconds,
    required this.targetScore,
    required this.spawnInterval,
    required this.moleLifetime,
    required this.maxConcurrent,
    required this.goldenChance,
    required this.helmetChance,
    required this.bombChance,
    required this.clockChance,
  });

  final int stageIndex;
  final int worldIndex;
  final int rows;
  final int cols;
  final double timeLimitSeconds;
  final int targetScore;
  final double spawnInterval;
  final double moleLifetime;
  final int maxConcurrent;
  final double goldenChance;
  final double helmetChance;
  final double bombChance;
  final double clockChance;

  int get stageNumber => stageIndex + 1;
  int get holeCount => rows * cols;
  int get twoStarScore => (targetScore * 1.25).round();
  int get threeStarScore => (targetScore * 1.55).round();

  String get worldName {
    return switch (worldIndex) {
      0 => AppL10n.t('선셋 초원', 'Sunset Meadow', 'Parang ng Araw'),
      1 => AppL10n.t('트로피컬 비치', 'Tropical Beach', 'Dalampasigan'),
      2 => AppL10n.t('야시장 스트리트', 'Night Market', 'Pamilihang Gabi'),
      3 => AppL10n.t('화산 협곡', 'Volcano Canyon', 'Lambak ng Bulkan'),
      _ => AppL10n.t('네온 갤럭시', 'Neon Galaxy', 'Neon Galaxy'),
    };
  }

  int get worldAccentColor {
    return switch (worldIndex) {
      0 => 0xFF34D399,
      1 => 0xFF38BDF8,
      2 => 0xFFF2B84B,
      3 => 0xFFF06449,
      _ => 0xFFA78BFA,
    };
  }
}

class MoleHoleState {
  MoleHoleState(this.index);

  final int index;
  MoleKind? kind;
  int hp = 0;
  int maxHp = 1;
  double age = 0.0;
  double lifetime = 1.2;
  bool bonked = false;
  double bonkTimer = 0.0;
  String? popupText;
  int popupColor = 0xFFF2B84B;

  bool get isActive => kind != null && !bonked;

  /// Smooth 0..1 pop-up progress for burrow animation.
  double get popProgress {
    if (kind == null) return 0.0;
    if (bonked) {
      return (bonkTimer / 0.28).clamp(0.0, 1.0) * 0.55;
    }
    const rise = 0.14;
    const fall = 0.16;
    if (age < rise) return (age / rise).clamp(0.0, 1.0);
    if (age > lifetime - fall) {
      return ((lifetime - age) / fall).clamp(0.0, 1.0);
    }
    return 1.0;
  }

  void clear() {
    kind = null;
    hp = 0;
    maxHp = 1;
    age = 0.0;
    bonked = false;
    bonkTimer = 0.0;
    popupText = null;
  }
}

enum MoleHitEvent {
  none,
  bonkNormal,
  bonkGolden,
  crackHelmet,
  bonkHelmet,
  hitBomb,
  bonkClock,
}

/// Pure Dart engine for Mole Blitz 50 (50-Stage Campaign + Endless Challenge Mode).
class MoleBlitzEngine {
  MoleBlitzEngine({int? seed}) : _rng = math.Random(seed) {
    _initHoles(9);
  }

  static const int totalStages = 50;
  static const int challengeMaxHearts = 3;

  final math.Random _rng;

  // Persistent progression
  int unlockedStage = 0; // 0-based highest unlocked (0..49)
  final Map<int, int> stageStars = {}; // stageIndex -> 1..3
  int bestChallengeScore = 0;
  int totalBonks = 0;

  // Active run state
  MoleGameMode mode = MoleGameMode.stage;
  int currentStageIndex = 0;
  late MoleStageSpec currentSpec = stageSpec(0);
  final List<MoleHoleState> holes = [];

  bool isStarted = false;
  bool isFinished = false;
  bool stageCleared = false;
  int earnedStars = 0;

  double timeLeft = 22.0;
  double elapsedTime = 0.0;
  int hearts = challengeMaxHearts;
  int score = 0;
  int combo = 0;
  int maxCombo = 0;
  int bonksThisRun = 0;
  int bombsHit = 0;
  double _spawnAccum = 0.0;

  int get multiplier => 1 + (combo ~/ 6).clamp(0, 3);
  bool get isFever => combo >= 6;
  int get clearedStageCount => stageStars.length;

  int get challengeWave => 1 + (elapsedTime ~/ 12);

  static MoleStageSpec stageSpec(int index) {
    final i = index.clamp(0, totalStages - 1);
    final world = i ~/ 10; // 0..4
    final local = i % 10; // 0..9
    final progress = i / (totalStages - 1); // 0..1

    final (rows, cols) = switch (world) {
      0 || 1 => (3, 3),
      2 || 3 => (4, 3),
      _ => (4, 4),
    };

    final timeLimit = (22.0 + world * 2.5 + (local >= 5 ? 2.0 : 0.0))
        .clamp(22.0, 35.0);
    final spawnInterval = (0.76 - progress * 0.40).clamp(0.32, 0.78);
    final lifetime = (1.42 - progress * 0.64).clamp(0.72, 1.45);
    final maxConcurrent = switch (world) {
      0 => local < 5 ? 2 : 3,
      1 => 3,
      2 => 4,
      3 => 4,
      _ => 5,
    };

    // Achievable, fun progressive target scores across stages 1..50
    final targetScore = (75 + i * 14 + world * 15).round();

    final bombChance = i < 3 ? 0.0 : (0.10 + progress * 0.14).clamp(0.0, 0.24);
    final helmetChance =
        i < 10 ? 0.0 : (0.12 + (i - 10) / 40.0 * 0.16).clamp(0.0, 0.28);
    final goldenChance = (0.12 + progress * 0.08).clamp(0.12, 0.20);
    final clockChance = i < 8 ? 0.0 : 0.07;

    return MoleStageSpec(
      stageIndex: i,
      worldIndex: world,
      rows: rows,
      cols: cols,
      timeLimitSeconds: timeLimit,
      targetScore: targetScore,
      spawnInterval: spawnInterval,
      moleLifetime: lifetime,
      maxConcurrent: maxConcurrent,
      goldenChance: goldenChance,
      helmetChance: helmetChance,
      bombChance: bombChance,
      clockChance: clockChance,
    );
  }

  void _initHoles(int count) {
    holes
      ..clear()
      ..addAll(List<MoleHoleState>.generate(count, MoleHoleState.new));
  }

  void startStage(int stageIndex) {
    mode = MoleGameMode.stage;
    currentStageIndex = stageIndex.clamp(0, totalStages - 1);
    currentSpec = stageSpec(currentStageIndex);
    _initHoles(currentSpec.holeCount);
    isStarted = true;
    isFinished = false;
    stageCleared = false;
    earnedStars = 0;
    timeLeft = currentSpec.timeLimitSeconds;
    elapsedTime = 0.0;
    hearts = challengeMaxHearts;
    score = 0;
    combo = 0;
    maxCombo = 0;
    bonksThisRun = 0;
    bombsHit = 0;
    _spawnAccum = currentSpec.spawnInterval * 0.7;
    _spawnOneMole();
  }

  void startChallenge() {
    mode = MoleGameMode.challenge;
    currentSpec = const MoleStageSpec(
      stageIndex: 0,
      worldIndex: 4,
      rows: 4,
      cols: 3,
      timeLimitSeconds: 9999,
      targetScore: 500,
      spawnInterval: 0.68,
      moleLifetime: 1.32,
      maxConcurrent: 4,
      goldenChance: 0.16,
      helmetChance: 0.18,
      bombChance: 0.16,
      clockChance: 0.06,
    );
    _initHoles(currentSpec.holeCount);
    isStarted = true;
    isFinished = false;
    stageCleared = false;
    earnedStars = 0;
    timeLeft = 0.0;
    elapsedTime = 0.0;
    hearts = challengeMaxHearts;
    score = 0;
    combo = 0;
    maxCombo = 0;
    bonksThisRun = 0;
    bombsHit = 0;
    _spawnAccum = 0.45;
    _spawnOneMole();
  }

  /// Advances timers, spawns moles, and expires escaped moles.
  /// Returns true if a heart was lost due to an escaped mole in Challenge mode.
  bool step(double rawDt) {
    if (!isStarted || isFinished) return false;
    final dt = rawDt.clamp(0.0, 0.05);
    elapsedTime += dt;
    var lostHeart = false;

    if (mode == MoleGameMode.stage) {
      timeLeft = math.max(0.0, timeLeft - dt);
      if (timeLeft <= 0) {
        _finishStageRun();
        return false;
      }
    }

    // Update existing holes
    for (final h in holes) {
      if (h.kind == null) continue;
      if (h.bonked) {
        h.bonkTimer -= dt;
        if (h.bonkTimer <= 0) {
          h.clear();
        }
        continue;
      }
      h.age += dt;
      if (h.age >= h.lifetime) {
        final escapedKind = h.kind!;
        h.clear();
        // In Challenge Mode, letting a normal/golden/helmet mole escape costs 1 heart!
        if (mode == MoleGameMode.challenge &&
            escapedKind != MoleKind.bomb &&
            escapedKind != MoleKind.clock) {
          combo = 0;
          hearts = math.max(0, hearts - 1);
          lostHeart = true;
          if (hearts <= 0) {
            _finishChallengeRun();
            return true;
          }
        }
      }
    }

    // Dynamic spawn pacing
    final interval = mode == MoleGameMode.stage
        ? currentSpec.spawnInterval
        : (0.72 - (challengeWave - 1) * 0.045).clamp(0.28, 0.72);
    final maxActive = mode == MoleGameMode.stage
        ? currentSpec.maxConcurrent
        : (2 + (challengeWave ~/ 2)).clamp(2, 6);

    _spawnAccum += dt;
    if (_spawnAccum >= interval) {
      _spawnAccum = 0.0;
      final activeCount = holes.where((h) => h.kind != null).length;
      if (activeCount < maxActive) {
        _spawnOneMole();
      }
    }

    return lostHeart;
  }

  void _spawnOneMole() {
    final empty = holes.where((h) => h.kind == null).toList();
    if (empty.isEmpty) return;
    final hole = empty[_rng.nextInt(empty.length)];

    final r = _rng.nextDouble();
    final bombC = mode == MoleGameMode.stage
        ? currentSpec.bombChance
        : (0.14 + (challengeWave - 1) * 0.015).clamp(0.14, 0.25);
    final goldC = currentSpec.goldenChance;
    final helmC = currentSpec.helmetChance;
    final clockC = currentSpec.clockChance;

    MoleKind kind;
    if (r < bombC) {
      kind = MoleKind.bomb;
    } else if (r < bombC + goldC) {
      kind = MoleKind.golden;
    } else if (r < bombC + goldC + helmC) {
      kind = MoleKind.helmet;
    } else if (r < bombC + goldC + helmC + clockC) {
      kind = MoleKind.clock;
    } else {
      kind = MoleKind.normal;
    }

    final baseLife = mode == MoleGameMode.stage
        ? currentSpec.moleLifetime
        : (1.35 - (challengeWave - 1) * 0.07).clamp(0.68, 1.35);

    hole.kind = kind;
    hole.maxHp = kind == MoleKind.helmet ? 2 : 1;
    hole.hp = hole.maxHp;
    hole.age = 0.0;
    hole.bonked = false;
    hole.bonkTimer = 0.0;
    hole.popupText = null;
    hole.lifetime = switch (kind) {
      MoleKind.golden => baseLife * 0.82,
      MoleKind.helmet => baseLife * 1.28,
      MoleKind.bomb => baseLife * 1.05,
      MoleKind.clock => baseLife * 0.92,
      MoleKind.normal => baseLife,
    };
  }

  /// Handles tapping burrow [holeIndex].
  MoleHitEvent tapHole(int holeIndex) {
    if (!isStarted || isFinished || holeIndex < 0 || holeIndex >= holes.length) {
      return MoleHitEvent.none;
    }
    final hole = holes[holeIndex];
    if (!hole.isActive) return MoleHitEvent.none;

    final kind = hole.kind!;
    if (kind == MoleKind.bomb) {
      bombsHit++;
      combo = 0;
      score = math.max(0, score - 15);
      hole.bonked = true;
      hole.bonkTimer = 0.34;
      hole.popupText = 'BOOM! -15';
      hole.popupColor = 0xFFEF5350;
      if (mode == MoleGameMode.challenge) {
        hearts = math.max(0, hearts - 1);
        if (hearts <= 0) {
          _finishChallengeRun();
        }
      }
      return MoleHitEvent.hitBomb;
    }

    // Multi-hit Helmet Mole
    if (kind == MoleKind.helmet && hole.hp > 1) {
      hole.hp--;
      hole.age = math.max(0.0, hole.age - 0.35); // brief stagger
      hole.popupText = 'CRACK!';
      hole.popupColor = 0xFF38BDF8;
      return MoleHitEvent.crackHelmet;
    }

    // Successful bonk!
    combo++;
    if (combo > maxCombo) maxCombo = combo;
    bonksThisRun++;
    totalBonks++;
    hole.bonked = true;
    hole.bonkTimer = 0.28;

    switch (kind) {
      case MoleKind.golden:
        final pts = 35 * multiplier;
        score += pts;
        hole.popupText = '+$pts ★';
        hole.popupColor = 0xFFF2B84B;
        return MoleHitEvent.bonkGolden;
      case MoleKind.helmet:
        final pts = 25 * multiplier;
        score += pts;
        hole.popupText = '+$pts';
        hole.popupColor = 0xFF38BDF8;
        return MoleHitEvent.bonkHelmet;
      case MoleKind.clock:
        final pts = 15 * multiplier;
        score += pts;
        if (mode == MoleGameMode.stage) {
          timeLeft += 3.0;
          hole.popupText = '+3.0s!';
        } else {
          if (hearts < challengeMaxHearts) {
            hearts++;
            hole.popupText = '+1 ♥';
          } else {
            score += 20;
            hole.popupText = '+${pts + 20}';
          }
        }
        hole.popupColor = 0xFF34D399;
        return MoleHitEvent.bonkClock;
      case MoleKind.normal:
      case MoleKind.bomb:
        final pts = 10 * multiplier;
        score += pts;
        hole.popupText = '+$pts';
        hole.popupColor = 0xFFF6F2E9;
        return MoleHitEvent.bonkNormal;
    }
  }

  void _finishStageRun() {
    isFinished = true;
    stageCleared = score >= currentSpec.targetScore;
    if (stageCleared) {
      if (score >= currentSpec.threeStarScore) {
        earnedStars = 3;
      } else if (score >= currentSpec.twoStarScore) {
        earnedStars = 2;
      } else {
        earnedStars = 1;
      }
      final prev = stageStars[currentStageIndex] ?? 0;
      if (earnedStars > prev) {
        stageStars[currentStageIndex] = earnedStars;
      }
      if (currentStageIndex + 1 > unlockedStage &&
          currentStageIndex + 1 < totalStages) {
        unlockedStage = currentStageIndex + 1;
      }
    } else {
      earnedStars = 0;
    }
  }

  void _finishChallengeRun() {
    isFinished = true;
    stageCleared = false;
    if (score > bestChallengeScore) {
      bestChallengeScore = score;
    }
  }

  Map<String, dynamic> toJson() => {
        'unlockedStage': unlockedStage,
        'bestChallengeScore': bestChallengeScore,
        'totalBonks': totalBonks,
        'stageStars': {
          for (final e in stageStars.entries) '${e.key}': e.value,
        },
      };

  void loadFromJson(Map<String, dynamic> json) {
    unlockedStage =
        ((json['unlockedStage'] as num?)?.toInt() ?? 0).clamp(0, totalStages - 1);
    bestChallengeScore = (json['bestChallengeScore'] as num?)?.toInt() ?? 0;
    totalBonks = (json['totalBonks'] as num?)?.toInt() ?? 0;
    stageStars.clear();
    final rawStars = json['stageStars'];
    if (rawStars is Map) {
      rawStars.forEach((k, v) {
        final idx = int.tryParse(k.toString());
        final val = (v as num?)?.toInt();
        if (idx != null && val != null && idx >= 0 && idx < totalStages) {
          stageStars[idx] = val.clamp(1, 3);
        }
      });
    }
  }
}
