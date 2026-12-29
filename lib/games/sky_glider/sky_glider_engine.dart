import 'dart:math' as math;

enum SkyObstacleKind { storm, balloon }

enum SkyPickupKind { mile, shield, magnet, boost }

enum SkyEventKind {
  milePickup,
  powerupPickup,
  slipstream,
  boostStart,
  shieldBreak,
  cloudSmash,
  crash,
}

class SkyObstacle {
  SkyObstacle({
    required this.x,
    required this.y,
    required this.radius,
    required this.speedFactor,
    required this.kind,
    this.swayPhase = 0,
    this.swayAmp = 0,
    this.seed = 0,
  });

  double x;
  double y;
  final double radius;
  final double speedFactor;
  final SkyObstacleKind kind;
  double swayPhase;
  final double swayAmp;
  final int seed;
  bool slipstreamAwarded = false;
  bool destroyed = false;
}

class SkyPickup {
  SkyPickup({
    required this.x,
    required this.y,
    required this.kind,
  });

  double x;
  double y;
  final SkyPickupKind kind;
  bool collected = false;
}

class SkyParticle {
  SkyParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.maxLife,
    required this.size,
    required this.colorValue,
  });

  double x;
  double y;
  double vx;
  double vy;
  double life;
  final double maxLife;
  final double size;
  final int colorValue;
}

class SkyFloatingText {
  SkyFloatingText({
    required this.x,
    required this.y,
    required this.text,
    required this.colorValue,
    this.life = 0.9,
  });

  double x;
  double y;
  final String text;
  final int colorValue;
  double life;
}

class SkyCloudLayer {
  SkyCloudLayer({
    required this.x,
    required this.y,
    required this.scale,
    required this.speed,
    required this.opacity,
  });

  double x;
  double y;
  final double scale;
  final double speed;
  final double opacity;
}

/// Pure Dart physics, spawner, combo & scoring engine for Sky Glider.
///
/// Normalized coordinate space: X in [0.0, 1.0], Y in [0.0, 1.0] (top -> bottom).
class SkyGliderEngine {
  SkyGliderEngine({int? seed}) : _rng = math.Random(seed) {
    _initBackdrop();
  }

  final math.Random _rng;

  static const double planeY = 0.76;
  static const double planeHitRadius = 0.032;

  double planeX = 0.5;
  double targetPlaneX = 0.5;
  double planeVx = 0.0;
  double planeTilt = 0.0;

  bool isStarted = false;
  bool isGameOver = false;

  double altitudeMeters = 0.0;
  int bonusScore = 0;
  int milesCollected = 0;
  int slipstreamCount = 0;
  int combo = 1;
  int maxCombo = 1;
  double comboTimer = 0.0;

  bool hasShield = false;
  double magnetTimer = 0.0;
  double boostTimer = 0.0;
  double invulnTimer = 0.0;
  double boostGauge = 0.0; // 0..1, fills on slipstream & miles
  double shakeTimer = 0.0;
  double elapsedTime = 0.0;

  double _obstacleSpawnTimer = 0.4;
  double _mileArcTimer = 0.8;
  double _powerupTimer = 7.5;
  double _trailTimer = 0.0;

  final List<SkyObstacle> obstacles = [];
  final List<SkyPickup> pickups = [];
  final List<SkyParticle> particles = [];
  final List<SkyFloatingText> floatingTexts = [];
  final List<SkyCloudLayer> bgClouds = [];
  final List<(double x, double y)> contrailLeft = [];
  final List<(double x, double y)> contrailRight = [];

  int get totalScore => altitudeMeters.floor() + bonusScore;

  /// Current sky phase index (0..3) based on altitude.
  int get skyPhaseIndex => (altitudeMeters ~/ 600) % 4;

  double get skyPhaseProgress => (altitudeMeters % 600) / 600.0;

  String get skyZoneName => switch (skyPhaseIndex) {
        0 => 'SEOUL DAWN',
        1 => 'GOLDEN CLOUDS',
        2 => 'CORAL SUNSET',
        _ => 'STRATOSPHERE',
      };

  double get currentScrollSpeed {
    final base = 0.36 + (altitudeMeters / 3600.0).clamp(0.0, 0.38);
    return boostTimer > 0 ? base * 1.85 : base;
  }

  void _initBackdrop() {
    bgClouds.clear();
    for (var i = 0; i < 12; i++) {
      bgClouds.add(
        SkyCloudLayer(
          x: _rng.nextDouble(),
          y: _rng.nextDouble(),
          scale: 0.6 + _rng.nextDouble() * 1.1,
          speed: 0.06 + _rng.nextDouble() * 0.12,
          opacity: 0.12 + _rng.nextDouble() * 0.18,
        ),
      );
    }
  }

  void reset() {
    planeX = 0.5;
    targetPlaneX = 0.5;
    planeVx = 0.0;
    planeTilt = 0.0;
    isStarted = true;
    isGameOver = false;
    altitudeMeters = 0.0;
    bonusScore = 0;
    milesCollected = 0;
    slipstreamCount = 0;
    combo = 1;
    maxCombo = 1;
    comboTimer = 0.0;
    hasShield = false;
    magnetTimer = 0.0;
    boostTimer = 0.0;
    invulnTimer = 0.0;
    boostGauge = 0.0;
    shakeTimer = 0.0;
    elapsedTime = 0.0;
    _obstacleSpawnTimer = 0.5;
    _mileArcTimer = 0.7;
    _powerupTimer = 7.0;
    _trailTimer = 0.0;
    obstacles.clear();
    pickups.clear();
    particles.clear();
    floatingTexts.clear();
    contrailLeft.clear();
    contrailRight.clear();
    _initBackdrop();
  }

  void steerByNormalizedDelta(double dx) {
    if (isGameOver) return;
    if (!isStarted) isStarted = true;
    targetPlaneX = (targetPlaneX + dx).clamp(0.08, 0.92);
  }

  void steerToNormalizedX(double x) {
    if (isGameOver) return;
    if (!isStarted) isStarted = true;
    targetPlaneX = x.clamp(0.08, 0.92);
  }

  /// Advances the game simulation by [dt] seconds and returns events triggered.
  List<SkyEventKind> step(double rawDt) {
    final dt = rawDt.clamp(0.0, 0.05);
    final events = <SkyEventKind>[];
    elapsedTime += dt;

    // Always animate parallax clouds gently even on title screen
    final bgFactor = isStarted && !isGameOver ? (boostTimer > 0 ? 2.4 : 1.0) : 0.35;
    for (final c in bgClouds) {
      c.y += c.speed * bgFactor * dt;
      if (c.y > 1.2) {
        c.y = -0.2;
        c.x = _rng.nextDouble();
      }
    }

    if (!isStarted || isGameOver) {
      _updateParticles(dt);
      _updateFloatingTexts(dt);
      return events;
    }

    // Smooth plane movement & wing banking
    final prevX = planeX;
    final lerpFactor = (dt * 15.0).clamp(0.0, 1.0);
    planeX += (targetPlaneX - planeX) * lerpFactor;
    planeVx = dt > 0 ? (planeX - prevX) / dt : 0.0;
    planeTilt = (planeVx * 0.42).clamp(-0.48, 0.48);

    // Timers
    if (magnetTimer > 0) magnetTimer = math.max(0.0, magnetTimer - dt);
    if (boostTimer > 0) boostTimer = math.max(0.0, boostTimer - dt);
    if (invulnTimer > 0) invulnTimer = math.max(0.0, invulnTimer - dt);
    if (shakeTimer > 0) shakeTimer = math.max(0.0, shakeTimer - dt);
    if (comboTimer > 0) {
      comboTimer -= dt;
      if (comboTimer <= 0) {
        combo = 1;
      }
    }

    // Altitude climb
    final speed = currentScrollSpeed;
    altitudeMeters += speed * 190.0 * dt;

    // Contrails
    _trailTimer += dt;
    if (_trailTimer >= 0.025) {
      _trailTimer = 0.0;
      contrailLeft.add((planeX - 0.042, planeY + 0.018));
      contrailRight.add((planeX + 0.042, planeY + 0.018));
      if (contrailLeft.length > 22) contrailLeft.removeAt(0);
      if (contrailRight.length > 22) contrailRight.removeAt(0);
    }
    for (var i = 0; i < contrailLeft.length; i++) {
      contrailLeft[i] = (contrailLeft[i].$1, contrailLeft[i].$2 + speed * dt * 0.9);
      contrailRight[i] = (contrailRight[i].$1, contrailRight[i].$2 + speed * dt * 0.9);
    }

    // Spawners
    _obstacleSpawnTimer -= dt;
    if (_obstacleSpawnTimer <= 0) {
      _spawnObstacle();
      final difficulty = (altitudeMeters / 3000.0).clamp(0.0, 1.0);
      _obstacleSpawnTimer = (0.95 - difficulty * 0.44) + _rng.nextDouble() * 0.25;
    }

    _mileArcTimer -= dt;
    if (_mileArcTimer <= 0) {
      _spawnMileArc();
      _mileArcTimer = 1.6 + _rng.nextDouble() * 0.9;
    }

    _powerupTimer -= dt;
    if (_powerupTimer <= 0) {
      _spawnPowerup();
      _powerupTimer = 9.5 + _rng.nextDouble() * 4.5;
    }

    // Update obstacles & check collisions / slipstream
    for (final obs in obstacles) {
      if (obs.destroyed) continue;
      obs.y += speed * obs.speedFactor * dt;
      if (obs.kind == SkyObstacleKind.balloon) {
        obs.swayPhase += dt * 1.9;
        obs.x = (obs.x + math.sin(obs.swayPhase) * obs.swayAmp * dt)
            .clamp(0.10, 0.90);
      }

      final dx = obs.x - planeX;
      final dy = (obs.y - planeY) * 1.45; // aspect-balanced vertical check
      final dist = math.sqrt(dx * dx + dy * dy);
      final hitDist = obs.radius + planeHitRadius;

      if (dist < hitDist) {
        if (boostTimer > 0) {
          obs.destroyed = true;
          bonusScore += 40;
          _spawnBurst(obs.x, obs.y, 0xFFF2B84B, 14);
          floatingTexts.add(
            SkyFloatingText(
              x: obs.x,
              y: obs.y,
              text: '+40 SMASH!',
              colorValue: 0xFFF2B84B,
            ),
          );
          events.add(SkyEventKind.cloudSmash);
        } else if (invulnTimer > 0) {
          continue;
        } else if (hasShield) {
          hasShield = false;
          obs.destroyed = true;
          invulnTimer = 1.2;
          shakeTimer = 0.25;
          _spawnBurst(planeX, planeY, 0xFF2EC4B6, 18);
          floatingTexts.add(
            SkyFloatingText(
              x: planeX,
              y: planeY - 0.06,
              text: 'SHIELD SAVED!',
              colorValue: 0xFF2EC4B6,
            ),
          );
          events.add(SkyEventKind.shieldBreak);
        } else {
          isGameOver = true;
          shakeTimer = 0.35;
          _spawnBurst(planeX, planeY, 0xFFF06449, 26);
          events.add(SkyEventKind.crash);
          return events;
        }
      } else if (!obs.slipstreamAwarded &&
          obs.y > planeY - 0.01 &&
          dist < hitDist + 0.095) {
        obs.slipstreamAwarded = true;
        slipstreamCount++;
        combo = math.min(8, combo + 1);
        if (combo > maxCombo) maxCombo = combo;
        comboTimer = 4.2;
        final pts = 50 * combo;
        bonusScore += pts;
        boostGauge = (boostGauge + 0.24).clamp(0.0, 1.0);
        _spawnBurst(planeX, planeY, 0xFFF2B84B, 10);
        floatingTexts.add(
          SkyFloatingText(
            x: planeX,
            y: planeY - 0.07,
            text: 'SLIPSTREAM +$pts',
            colorValue: 0xFFF2B84B,
          ),
        );
        events.add(SkyEventKind.slipstream);
        if (boostGauge >= 1.0 && boostTimer <= 0) {
          _activateBoost(events);
        }
      }
    }
    obstacles.removeWhere((o) => o.destroyed || o.y > 1.2);

    // Update pickups
    for (final p in pickups) {
      if (p.collected) continue;
      p.y += speed * 0.92 * dt;

      if (magnetTimer > 0 && p.kind == SkyPickupKind.mile) {
        final dx = planeX - p.x;
        final dy = planeY - p.y;
        final dist = math.sqrt(dx * dx + dy * dy);
        if (dist < 0.38 && dist > 0.001) {
          p.x += (dx / dist) * dt * 1.15;
          p.y += (dy / dist) * dt * 1.15;
        }
      }

      final dx = p.x - planeX;
      final dy = (p.y - planeY) * 1.35;
      if (dx * dx + dy * dy < 0.068 * 0.068) {
        p.collected = true;
        switch (p.kind) {
          case SkyPickupKind.mile:
            milesCollected++;
            final pts = 25 * combo;
            bonusScore += pts;
            comboTimer = math.max(comboTimer, 2.8);
            boostGauge = (boostGauge + 0.045).clamp(0.0, 1.0);
            _spawnBurst(p.x, p.y, 0xFFFFD166, 7);
            events.add(SkyEventKind.milePickup);
            if (boostGauge >= 1.0 && boostTimer <= 0) {
              _activateBoost(events);
            }
          case SkyPickupKind.shield:
            hasShield = true;
            _spawnBurst(p.x, p.y, 0xFF2EC4B6, 12);
            floatingTexts.add(
              SkyFloatingText(
                x: planeX,
                y: planeY - 0.06,
                text: 'WIND SHIELD',
                colorValue: 0xFF2EC4B6,
              ),
            );
            events.add(SkyEventKind.powerupPickup);
          case SkyPickupKind.magnet:
            magnetTimer = 6.5;
            _spawnBurst(p.x, p.y, 0xFFA78BFA, 12);
            floatingTexts.add(
              SkyFloatingText(
                x: planeX,
                y: planeY - 0.06,
                text: 'MILE MAGNET',
                colorValue: 0xFFA78BFA,
              ),
            );
            events.add(SkyEventKind.powerupPickup);
          case SkyPickupKind.boost:
            _activateBoost(events);
        }
      }
    }
    pickups.removeWhere((p) => p.collected || p.y > 1.15);

    _updateParticles(dt);
    _updateFloatingTexts(dt);
    return events;
  }

  void _activateBoost(List<SkyEventKind> events) {
    boostGauge = 0.0;
    boostTimer = 3.0;
    _spawnBurst(planeX, planeY, 0xFFF2B84B, 18);
    floatingTexts.add(
      SkyFloatingText(
        x: planeX,
        y: planeY - 0.08,
        text: 'JETSTREAM BOOST!',
        colorValue: 0xFFF2B84B,
      ),
    );
    events.add(SkyEventKind.boostStart);
  }

  void _spawnObstacle() {
    final isBalloon = _rng.nextDouble() < 0.34;
    final x = 0.12 + _rng.nextDouble() * 0.76;
    obstacles.add(
      SkyObstacle(
        x: x,
        y: -0.10,
        radius: isBalloon ? 0.052 : (0.062 + _rng.nextDouble() * 0.022),
        speedFactor: isBalloon ? 0.85 : (1.0 + _rng.nextDouble() * 0.25),
        kind: isBalloon ? SkyObstacleKind.balloon : SkyObstacleKind.storm,
        swayPhase: _rng.nextDouble() * math.pi * 2,
        swayAmp: isBalloon ? (0.08 + _rng.nextDouble() * 0.07) : 0.0,
        seed: _rng.nextInt(999),
      ),
    );
  }

  void _spawnMileArc() {
    final centerX = 0.22 + _rng.nextDouble() * 0.56;
    final curveAmp = (_rng.nextBool() ? 1 : -1) * (0.08 + _rng.nextDouble() * 0.09);
    const count = 5;
    for (var i = 0; i < count; i++) {
      final t = i / (count - 1);
      final x = (centerX + math.sin(t * math.pi) * curveAmp).clamp(0.10, 0.90);
      pickups.add(
        SkyPickup(
          x: x,
          y: -0.08 - i * 0.068,
          kind: SkyPickupKind.mile,
        ),
      );
    }
  }

  void _spawnPowerup() {
    final roll = _rng.nextDouble();
    final kind = roll < 0.42
        ? SkyPickupKind.shield
        : (roll < 0.76 ? SkyPickupKind.magnet : SkyPickupKind.boost);
    pickups.add(
      SkyPickup(
        x: 0.16 + _rng.nextDouble() * 0.68,
        y: -0.10,
        kind: kind,
      ),
    );
  }

  void _spawnBurst(double x, double y, int colorValue, int count) {
    for (var i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * math.pi * 2;
      final spd = 0.14 + _rng.nextDouble() * 0.34;
      final life = 0.32 + _rng.nextDouble() * 0.35;
      particles.add(
        SkyParticle(
          x: x,
          y: y,
          vx: math.cos(angle) * spd,
          vy: math.sin(angle) * spd,
          life: life,
          maxLife: life,
          size: 2.5 + _rng.nextDouble() * 4.0,
          colorValue: colorValue,
        ),
      );
    }
  }

  void _updateParticles(double dt) {
    for (final p in particles) {
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.life -= dt;
    }
    particles.removeWhere((p) => p.life <= 0);
  }

  void _updateFloatingTexts(double dt) {
    for (final t in floatingTexts) {
      t.y -= 0.09 * dt;
      t.life -= dt;
    }
    floatingTexts.removeWhere((t) => t.life <= 0);
  }
}
