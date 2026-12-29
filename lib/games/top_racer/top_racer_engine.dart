import 'dart:math' as math;

enum TopRacerEvent {
  lapComplete,
  boostActivated,
  carBump,
  raceFinished,
}

class TrackPoint {
  const TrackPoint(this.x, this.y);
  final double x;
  final double y;
}

class CircuitSpec {
  const CircuitSpec({
    required this.id,
    required this.koreanName,
    required this.cityCode,
    required this.difficultyLabel,
    required this.themeColorValue,
    required this.groundColorValue,
    required this.groundAccentColorValue,
    required this.trackHalfWidth,
    required this.controlPoints,
  });

  final String id;
  final String koreanName;
  final String cityCode;
  final String difficultyLabel;
  final int themeColorValue;
  final int groundColorValue;
  final int groundAccentColorValue;
  final double trackHalfWidth;
  final List<TrackPoint> controlPoints;
}

class RacerCar {
  RacerCar({
    required this.name,
    required this.isPlayer,
    required this.colorValue,
    required this.accentColorValue,
    required this.x,
    required this.y,
    required this.angle,
    this.speed = 0.0,
    this.aiTargetSpeed = 350.0,
    this.aiLaneOffset = 0.0,
    this.lap = 1,
    this.waypointIndex = 0,
    this.passedHalfway = false,
    this.finished = false,
    this.finishTime = 0.0,
    this.nitro = 45.0,
    this.isBoosting = false,
    this.offTrack = false,
  });

  final String name;
  final bool isPlayer;
  final int colorValue;
  final int accentColorValue;

  double x;
  double y;
  double angle;
  double speed;
  final double aiTargetSpeed;
  final double aiLaneOffset;

  int lap;
  int waypointIndex;
  bool passedHalfway;
  bool finished;
  double finishTime;
  double nitro; // 0..100
  bool isBoosting;
  bool offTrack;

  double progressScore(int totalWaypoints) {
    if (finished) {
      return (lap + 10) * 10000.0 - finishTime;
    }
    return (lap - 1) * totalWaypoints.toDouble() + waypointIndex.toDouble();
  }
}

class SkidMark {
  SkidMark({
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    this.alpha = 0.48,
  });

  final double x1;
  final double y1;
  final double x2;
  final double y2;
  double alpha;
}

/// Pure Dart Top-View 2D Arcade Racing engine with 3 world Grand Prix circuits,
/// smooth Catmull-Rom closed splines, drift nitro charging, and 3 AI rivals.
class TopRacerEngine {
  TopRacerEngine({int? seed}) : _rng = math.Random(seed) {
    selectCircuit(0);
  }

  final math.Random _rng;

  static const int totalLaps = 3;
  static const int samplesPerSegment = 14;
  static const double playerMaxSpeed = 435.0;
  static const double playerBoostSpeed = 590.0;
  static const double playerAccel = 310.0;
  static const double carRadius = 17.0;

  static const List<CircuitSpec> circuits = <CircuitSpec>[
    CircuitSpec(
      id: 'monaco',
      koreanName: '모나코 해안 서킷',
      cityCode: 'MCO',
      difficultyLabel: 'EASY ★☆☆',
      themeColorValue: 0xFF38BDF8,
      groundColorValue: 0xFF0E4B63,
      groundAccentColorValue: 0xFF13607E,
      trackHalfWidth: 112.0,
      controlPoints: <TrackPoint>[
        TrackPoint(0, -480),
        TrackPoint(460, -480),
        TrackPoint(780, -300),
        TrackPoint(760, 120),
        TrackPoint(420, 320),
        TrackPoint(180, 150),
        TrackPoint(-60, 390),
        TrackPoint(-540, 440),
        TrackPoint(-780, 180),
        TrackPoint(-700, -240),
        TrackPoint(-420, -460),
      ],
    ),
    CircuitSpec(
      id: 'suzuka',
      koreanName: '스즈카 S자 서킷',
      cityCode: 'FSZ',
      difficultyLabel: 'NORMAL ★★☆',
      themeColorValue: 0xFF34D399,
      groundColorValue: 0xFF163D2A,
      groundAccentColorValue: 0xFF1D4D35,
      trackHalfWidth: 106.0,
      controlPoints: <TrackPoint>[
        TrackPoint(-100, -560),
        TrackPoint(480, -560),
        TrackPoint(840, -320),
        TrackPoint(620, -20),
        TrackPoint(860, 280),
        TrackPoint(540, 560),
        TrackPoint(40, 460),
        TrackPoint(-220, 180),
        TrackPoint(-560, 460),
        TrackPoint(-880, 220),
        TrackPoint(-780, -240),
        TrackPoint(-520, -520),
      ],
    ),
    CircuitSpec(
      id: 'monza',
      koreanName: '몬자 고속 서킷',
      cityCode: 'MXP',
      difficultyLabel: 'HARD ★★★',
      themeColorValue: 0xFFF06449,
      groundColorValue: 0xFF213C24,
      groundAccentColorValue: 0xFF2A4A2D,
      trackHalfWidth: 100.0,
      controlPoints: <TrackPoint>[
        TrackPoint(-220, -540),
        TrackPoint(520, -540),
        TrackPoint(920, -380),
        TrackPoint(900, 140),
        TrackPoint(560, 440),
        TrackPoint(160, 360),
        TrackPoint(-40, 560),
        TrackPoint(-540, 520),
        TrackPoint(-900, 260),
        TrackPoint(-620, 0),
        TrackPoint(-880, -320),
        TrackPoint(-580, -540),
      ],
    ),
  ];

  int circuitIndex = 0;
  late CircuitSpec circuit;
  late List<TrackPoint> centerline;
  late List<TrackPoint> normals;

  final List<RacerCar> cars = <RacerCar>[];
  final List<SkidMark> skidMarks = <SkidMark>[];

  bool isStarted = false;
  bool isFinished = false;
  double raceTime = 0.0;
  double currentLapStartTime = 0.0;
  double bestLapTime = 0.0;
  int finishRank = 1;
  int finalScore = 0;

  // Player controls
  double steerInput = 0.0; // -1 left .. +1 right
  bool boostRequested = false;

  // Completed circuits persistence
  final Set<String> completedCircuits = <String>{};

  RacerCar get player => cars.first;

  int get playerRank {
    final pScore = player.progressScore(centerline.length);
    int rank = 1;
    for (int i = 1; i < cars.length; i++) {
      if (cars[i].progressScore(centerline.length) > pScore) {
        rank++;
      }
    }
    return rank;
  }

  int get playerSpeedKmh => (player.speed * 0.62).round().clamp(0, 399);

  void selectCircuit(int idx) {
    circuitIndex = idx.clamp(0, circuits.length - 1);
    circuit = circuits[circuitIndex];
    _buildSpline();
    resetRace(startImmediately: false);
  }

  void _buildSpline() {
    final pts = circuit.controlPoints;
    final n = pts.length;
    final sampled = <TrackPoint>[];

    for (int i = 0; i < n; i++) {
      final p0 = pts[(i - 1 + n) % n];
      final p1 = pts[i];
      final p2 = pts[(i + 1) % n];
      final p3 = pts[(i + 2) % n];

      for (int s = 0; s < samplesPerSegment; s++) {
        final t = s / samplesPerSegment;
        final t2 = t * t;
        final t3 = t2 * t;
        final x = 0.5 *
            ((2 * p1.x) +
                (-p0.x + p2.x) * t +
                (2 * p0.x - 5 * p1.x + 4 * p2.x - p3.x) * t2 +
                (-p0.x + 3 * p1.x - 3 * p2.x + p3.x) * t3);
        final y = 0.5 *
            ((2 * p1.y) +
                (-p0.y + p2.y) * t +
                (2 * p0.y - 5 * p1.y + 4 * p2.y - p3.y) * t2 +
                (-p0.y + 3 * p1.y - 3 * p2.y + p3.y) * t3);
        sampled.add(TrackPoint(x, y));
      }
    }

    centerline = sampled;
    normals = List<TrackPoint>.generate(sampled.length, (i) {
      final prev = sampled[(i - 1 + sampled.length) % sampled.length];
      final next = sampled[(i + 1) % sampled.length];
      final dx = next.x - prev.x;
      final dy = next.y - prev.y;
      final len = math.max(1e-6, math.sqrt(dx * dx + dy * dy));
      return TrackPoint(-dy / len, dx / len);
    });
  }

  void resetRace({bool startImmediately = false}) {
    isStarted = startImmediately;
    isFinished = false;
    raceTime = 0.0;
    currentLapStartTime = 0.0;
    bestLapTime = 0.0;
    finishRank = 1;
    finalScore = 0;
    steerInput = 0.0;
    boostRequested = false;
    skidMarks.clear();
    cars.clear();

    final startTangentX = centerline[1].x - centerline[0].x;
    final startTangentY = centerline[1].y - centerline[0].y;
    final startAngle = math.atan2(startTangentY, startTangentX);

    final gridSpecs = [
      ('YOU', true, 0xFFEF4444, 0xFFFACC15, 0, -24.0, 0.0),
      ('RIO', false, 0xFF38BDF8, 0xFFFFFFFF, centerline.length - 2, 24.0, 368.0),
      ('KAI', false, 0xFFFACC15, 0xFF1A2233, centerline.length - 4, -26.0, 384.0),
      ('LUNA', false, 0xFFA855F7, 0xFFFDE68A, centerline.length - 6, 26.0, 354.0),
    ];

    for (final g in gridSpecs) {
      final wp = g.$5 % centerline.length;
      final cp = centerline[wp];
      final nm = normals[wp];
      final lat = g.$6;
      cars.add(
        RacerCar(
          name: g.$1,
          isPlayer: g.$2,
          colorValue: g.$3,
          accentColorValue: g.$4,
          x: cp.x + nm.x * lat,
          y: cp.y + nm.y * lat,
          angle: startAngle,
          aiTargetSpeed: g.$7 + circuitIndex * 14.0,
          aiLaneOffset: lat * 1.05,
          waypointIndex: 0,
        ),
      );
    }
  }

  void triggerBoost() {
    if (!isStarted || isFinished) return;
    if (player.nitro >= 25.0) {
      player.isBoosting = true;
    }
  }

  List<TopRacerEvent> step(double rawDt) {
    final dt = rawDt.clamp(0.001, 0.05);
    final events = <TopRacerEvent>[];
    if (!isStarted || isFinished) return events;

    raceTime += dt;

    // 1. Update player car
    _updatePlayer(dt, events);

    // 2. Update AI rivals
    for (int i = 1; i < cars.length; i++) {
      _updateAi(cars[i], dt);
    }

    // 3. Soft car-to-car bump collisions
    for (int i = 0; i < cars.length; i++) {
      for (int j = i + 1; j < cars.length; j++) {
        final a = cars[i];
        final b = cars[j];
        final dx = b.x - a.x;
        final dy = b.y - a.y;
        final minDist = carRadius * 2.0;
        final distSq = dx * dx + dy * dy;
        if (distSq > 0.01 && distSq < minDist * minDist) {
          final dist = math.sqrt(distSq);
          final overlap = (minDist - dist) * 0.52;
          final nx = dx / dist;
          final ny = dy / dist;
          a.x -= nx * overlap;
          a.y -= ny * overlap;
          b.x += nx * overlap;
          b.y += ny * overlap;
          if (a.isPlayer || b.isPlayer) {
            events.add(TopRacerEvent.carBump);
          }
        }
      }
    }

    // 4. Fade skid marks
    for (int i = skidMarks.length - 1; i >= 0; i--) {
      skidMarks[i].alpha -= dt * 0.09;
      if (skidMarks[i].alpha <= 0) {
        skidMarks.removeAt(i);
      }
    }

    return events;
  }

  void _updatePlayer(double dt, List<TopRacerEvent> events) {
    final p = player;
    final prevX = p.x;
    final prevY = p.y;

    // Handle nitro boost state
    if (boostRequested && p.nitro >= 25.0 && !p.isBoosting) {
      p.isBoosting = true;
      events.add(TopRacerEvent.boostActivated);
    }
    if (p.isBoosting) {
      p.nitro = math.max(0.0, p.nitro - 38.0 * dt);
      if (p.nitro <= 0.0) {
        p.isBoosting = false;
      }
    } else {
      // Passive recharge + drift cornering charge
      final cornerCharge = steerInput.abs() > 0.25 && p.speed > 260 ? 18.0 : 5.5;
      p.nitro = math.min(100.0, p.nitro + cornerCharge * dt);
    }

    // Steering responsiveness (snappy arcade grip)
    final turnRate = 2.85 * (0.55 + 0.45 * (p.speed / playerMaxSpeed).clamp(0.0, 1.0));
    p.angle += steerInput * turnRate * dt;

    // Auto-accelerate toward target speed (reduced off-track)
    final baseCap = p.isBoosting ? playerBoostSpeed : playerMaxSpeed;
    final targetSpeed = p.offTrack ? baseCap * 0.62 : baseCap;
    if (p.speed < targetSpeed) {
      p.speed = math.min(
        targetSpeed,
        p.speed + (p.isBoosting ? playerAccel * 2.1 : playerAccel) * dt,
      );
    } else {
      p.speed = math.max(targetSpeed, p.speed - playerAccel * 1.4 * dt);
    }

    p.x += math.cos(p.angle) * p.speed * dt;
    p.y += math.sin(p.angle) * p.speed * dt;

    // Leave tire skid marks during hard turns or off-road
    if ((steerInput.abs() > 0.45 && p.speed > 270) || p.offTrack) {
      skidMarks.add(
        SkidMark(x1: prevX, y1: prevY, x2: p.x, y2: p.y),
      );
      if (skidMarks.length > 140) skidMarks.removeAt(0);
    }

    _updateTrackProgressAndBounds(p, events);
  }

  void _updateAi(RacerCar ai, double dt) {
    final lookAheadIdx = (ai.waypointIndex + 5) % centerline.length;
    final wp = centerline[lookAheadIdx];
    final nm = normals[lookAheadIdx];
    final tx = wp.x + nm.x * ai.aiLaneOffset;
    final ty = wp.y + nm.y * ai.aiLaneOffset;

    final desiredAngle = math.atan2(ty - ai.y, tx - ai.x);
    final diff = _normalizeAngle(desiredAngle - ai.angle);
    ai.angle += diff.clamp(-3.4 * dt, 3.4 * dt);

    // Gentle competitive pacing so races feel exciting
    final cornerSlow = (1.0 - diff.abs().clamp(0.0, 0.9) * 0.28);
    final targetSpd = ai.aiTargetSpeed * cornerSlow * (0.97 + _rng.nextDouble() * 0.05);
    if (ai.speed < targetSpd) {
      ai.speed = math.min(targetSpd, ai.speed + 260.0 * dt);
    } else {
      ai.speed = math.max(targetSpd, ai.speed - 220.0 * dt);
    }

    ai.x += math.cos(ai.angle) * ai.speed * dt;
    ai.y += math.sin(ai.angle) * ai.speed * dt;

    _updateTrackProgressAndBounds(ai, null);
  }

  void _updateTrackProgressAndBounds(RacerCar car, List<TopRacerEvent>? events) {
    final n = centerline.length;
    // Search local window first for fast O(1) closest waypoint tracking
    int bestIdx = car.waypointIndex;
    double bestDistSq = double.infinity;

    for (int offset = -12; offset <= 18; offset++) {
      final idx = (car.waypointIndex + offset + n) % n;
      final pt = centerline[idx];
      final dx = car.x - pt.x;
      final dy = car.y - pt.y;
      final dSq = dx * dx + dy * dy;
      if (dSq < bestDistSq) {
        bestDistSq = dSq;
        bestIdx = idx;
      }
    }

    final dist = math.sqrt(bestDistSq);
    car.offTrack = dist > circuit.trackHalfWidth - 6;

    // Soft outer wall barrier keeps cars inside the circuit enclosure
    final maxAllowedDist = circuit.trackHalfWidth + 62.0;
    if (dist > maxAllowedDist) {
      final cp = centerline[bestIdx];
      final dx = car.x - cp.x;
      final dy = car.y - cp.y;
      final scale = maxAllowedDist / dist;
      car.x = cp.x + dx * scale;
      car.y = cp.y + dy * scale;
      car.speed *= 0.86;
    }

    final prevIdx = car.waypointIndex;
    car.waypointIndex = bestIdx;

    // Checkpoint halfway around circuit
    if (bestIdx > n * 0.4 && bestIdx < n * 0.65) {
      car.passedHalfway = true;
    }

    // Detect crossing start/finish line forward (from end of loop to beginning)
    if (car.passedHalfway && prevIdx > n * 0.78 && bestIdx < n * 0.22) {
      car.passedHalfway = false;
      if (car.isPlayer) {
        final lapTime = raceTime - currentLapStartTime;
        if (bestLapTime == 0.0 || lapTime < bestLapTime) {
          bestLapTime = lapTime;
        }
        currentLapStartTime = raceTime;
      }

      if (car.lap >= totalLaps) {
        if (!car.finished) {
          car.finished = true;
          car.finishTime = raceTime;
        }
        if (car.isPlayer && !isFinished) {
          isFinished = true;
          finishRank = playerRank;
          completedCircuits.add(circuit.id);
          final rankBonus = switch (finishRank) {
            1 => 1500,
            2 => 1000,
            3 => 650,
            _ => 350,
          };
          final timeBonus = math.max(0, (1200 - raceTime * 12).round());
          finalScore = rankBonus + timeBonus + circuitIndex * 200;
          events?.add(TopRacerEvent.raceFinished);
        }
      } else {
        car.lap++;
        if (car.isPlayer) {
          events?.add(TopRacerEvent.lapComplete);
        }
      }
    }
  }

  static double _normalizeAngle(double a) {
    var v = a;
    while (v > math.pi) {
      v -= math.pi * 2;
    }
    while (v < -math.pi) {
      v += math.pi * 2;
    }
    return v;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'circuitIndex': circuitIndex,
    'completedCircuits': completedCircuits.toList(growable: false),
  };

  void loadFromJson(Map<String, dynamic> json) {
    final comp = json['completedCircuits'];
    if (comp is List) {
      completedCircuits
        ..clear()
        ..addAll(comp.whereType<String>());
    }
    final idx = (json['circuitIndex'] as num?)?.toInt() ?? 0;
    selectCircuit(idx);
  }
}
