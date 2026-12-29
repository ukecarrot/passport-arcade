import 'dart:math' as math;

enum TapHoopsEvent {
  rimHit,
  scoreNormal,
  scoreSwish,
  gameOver,
}

class HoopsParticle {
  HoopsParticle({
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

class HoopsFloatingText {
  HoopsFloatingText({
    required this.text,
    required this.x,
    required this.y,
    required this.colorValue,
    this.life = 0.95,
  });

  final String text;
  final double x;
  double y;
  final int colorValue;
  double life;
}

/// Pure Dart physics engine for **스카이 덩크 탭 (Sky Dunk Tap)**.
///
/// World coordinates are normalized `x in [0, 1]`, `y in [0, 1]`.
/// Tapping applies an upward arcade hop while the ball arcs smoothly toward
/// alternating left/right hoops with authentic rim-peg collisions, swish fire
/// streaks, shot-clock tension, and moving late-game hoops.
class TapHoopsEngine {
  TapHoopsEngine({int? seed}) : _rng = math.Random(seed);

  final math.Random _rng;

  static const double ballRadius = 0.046;
  static const double gravity = 2.05;
  static const double tapJumpVy = -0.78;
  static const double baseVx = 0.34;
  static const double rimHalfWidth = 0.095;
  static const double rimPegRadius = 0.014;
  static const double floorY = 0.92;
  static const double ceilingY = 0.06;

  bool isStarted = false;
  bool isGameOver = false;

  // Ball state
  double ballX = 0.32;
  double ballY = 0.56;
  double ballVx = baseVx;
  double ballVy = 0.0;
  double ballAngle = 0.0;
  bool touchedRimThisShot = false;
  bool canScoreCurrentHoop = true;

  // Hoop state
  bool hoopOnRight = true;
  double hoopCenterX = 0.82;
  double hoopY = 0.44;
  double hoopBaseY = 0.44;
  double hoopOscPhase = 0.0;
  double hoopOscAmp = 0.0;
  double netSwishAnim = 0.0;

  // Scoring & shot clock
  int score = 0;
  int basketsMade = 0;
  int swishCount = 0;
  int swishStreak = 0;
  int maxSwishStreak = 0;
  double shotClock = 9.5;
  double shotClockMax = 9.5;
  double elapsedTime = 0.0;

  // Visual trails & particles
  final List<(double x, double y)> trail = <(double, double)>[];
  final List<HoopsParticle> particles = <HoopsParticle>[];
  final List<HoopsFloatingText> floatingTexts = <HoopsFloatingText>[];

  bool get isOnFire => swishStreak >= 2;
  double get shotClockRatio =>
      shotClockMax <= 0 ? 0.0 : (shotClock / shotClockMax).clamp(0.0, 1.0);

  double get leftRimX => hoopCenterX - rimHalfWidth;
  double get rightRimX => hoopCenterX + rimHalfWidth;
  double get backboardX => hoopOnRight ? 0.955 : 0.045;

  void reset({bool startImmediately = false}) {
    isStarted = startImmediately;
    isGameOver = false;
    score = 0;
    basketsMade = 0;
    swishCount = 0;
    swishStreak = 0;
    maxSwishStreak = 0;
    elapsedTime = 0.0;
    shotClockMax = 9.5;
    shotClock = shotClockMax;

    hoopOnRight = true;
    _spawnHoop(onRight: true, initial: true);

    ballX = 0.28;
    ballY = 0.56;
    ballVx = baseVx;
    ballVy = startImmediately ? tapJumpVy * 0.85 : 0.0;
    ballAngle = 0.0;
    touchedRimThisShot = false;
    canScoreCurrentHoop = true;
    netSwishAnim = 0.0;

    trail.clear();
    particles.clear();
    floatingTexts.clear();
  }

  void _spawnHoop({required bool onRight, bool initial = false}) {
    hoopOnRight = onRight;
    hoopCenterX = onRight ? 0.81 : 0.19;
    hoopBaseY = initial ? 0.42 : (0.28 + _rng.nextDouble() * 0.34);
    hoopY = hoopBaseY;
    hoopOscPhase = 0.0;
    hoopOscAmp = basketsMade >= 6
        ? math.min(0.095, 0.035 + (basketsMade - 6) * 0.008)
        : 0.0;
    canScoreCurrentHoop = true;
    touchedRimThisShot = false;
  }

  void tapJump() {
    if (isGameOver) return;
    if (!isStarted) {
      isStarted = true;
    }
    ballVy = tapJumpVy;
    // Slight horizontal boost toward active hoop if velocity drifted low
    final speed = (baseVx + math.min(0.11, basketsMade * 0.005));
    ballVx = hoopOnRight ? speed : -speed;

    // Subtle puff particles under ball
    for (int i = 0; i < 4; i++) {
      particles.add(
        HoopsParticle(
          x: ballX + (_rng.nextDouble() - 0.5) * 0.04,
          y: ballY + ballRadius * 0.7,
          vx: (_rng.nextDouble() - 0.5) * 0.18,
          vy: 0.15 + _rng.nextDouble() * 0.15,
          life: 0.28,
          maxLife: 0.28,
          size: 3.5 + _rng.nextDouble() * 2.5,
          colorValue: isOnFire ? 0xFFF97316 : 0xFFF2B84B,
        ),
      );
    }
  }

  List<TapHoopsEvent> step(double rawDt) {
    final dt = rawDt.clamp(0.001, 0.05);
    final events = <TapHoopsEvent>[];
    if (!isStarted || isGameOver) return events;

    elapsedTime += dt;
    if (netSwishAnim > 0) {
      netSwishAnim = math.max(0.0, netSwishAnim - dt * 2.4);
    }

    // Oscillate hoop gently at higher scores
    if (hoopOscAmp > 0) {
      hoopOscPhase += dt * (1.5 + math.min(1.2, basketsMade * 0.05));
      hoopY = (hoopBaseY + math.sin(hoopOscPhase) * hoopOscAmp)
          .clamp(0.24, 0.66);
    }

    // Shot clock countdown
    shotClock -= dt;
    if (shotClock <= 0) {
      shotClock = 0;
      isGameOver = true;
      events.add(TapHoopsEvent.gameOver);
      return events;
    }

    final prevY = ballY;

    // Integrate ball physics
    ballVy += gravity * dt;
    ballX += ballVx * dt;
    ballY += ballVy * dt;
    ballAngle += ballVx * dt * 11.0;

    // Seamless horizontal screen wrap so players can smoothly line up arcs
    if (ballX - ballRadius > 1.02 && ballVx > 0) {
      ballX = -ballRadius;
      trail.clear();
    } else if (ballX + ballRadius < -0.02 && ballVx < 0) {
      ballX = 1.0 + ballRadius;
      trail.clear();
    }

    // Ceiling clamp
    if (ballY - ballRadius < ceilingY) {
      ballY = ceilingY + ballRadius;
      if (ballVy < 0) ballVy = -ballVy * 0.35;
    }

    // Floor bounce (keeps rally alive until shot clock expires!)
    if (ballY + ballRadius > floorY) {
      ballY = floorY - ballRadius;
      ballVy = -math.max(0.42, ballVy.abs() * 0.62);
      touchedRimThisShot = true;
      events.add(TapHoopsEvent.rimHit);
    }

    // Backboard collision (near the hoop vertical span)
    final boardTop = hoopY - 0.14;
    final boardBottom = hoopY + 0.04;
    if (ballY >= boardTop && ballY <= boardBottom) {
      if (hoopOnRight &&
          ballX + ballRadius > backboardX &&
          ballX < backboardX + 0.03 &&
          ballVx > 0) {
        ballX = backboardX - ballRadius;
        ballVx = -ballVx.abs() * 0.65;
        touchedRimThisShot = true;
        events.add(TapHoopsEvent.rimHit);
      } else if (!hoopOnRight &&
          ballX - ballRadius < backboardX &&
          ballX > backboardX - 0.03 &&
          ballVx < 0) {
        ballX = backboardX + ballRadius;
        ballVx = ballVx.abs() * 0.65;
        touchedRimThisShot = true;
        events.add(TapHoopsEvent.rimHit);
      }
    }

    // Rim peg collisions (front & back rim rings)
    if (_collideRimPeg(leftRimX, hoopY) || _collideRimPeg(rightRimX, hoopY)) {
      touchedRimThisShot = true;
      events.add(TapHoopsEvent.rimHit);
    }

    // Check basket score! Ball must cross hoopY downward inside the rim mouth.
    if (canScoreCurrentHoop &&
        ballVy > 0 &&
        prevY <= hoopY &&
        ballY >= hoopY &&
        ballX > leftRimX + ballRadius * 0.2 &&
        ballX < rightRimX - ballRadius * 0.2) {
      canScoreCurrentHoop = false;
      basketsMade++;
      netSwishAnim = 1.0;

      final isSwish = !touchedRimThisShot;
      int gained;
      if (isSwish) {
        swishCount++;
        swishStreak++;
        if (swishStreak > maxSwishStreak) maxSwishStreak = swishStreak;
        final multiplier = math.min(4, swishStreak);
        gained = 2 + (multiplier - 1);
        events.add(TapHoopsEvent.scoreSwish);
      } else {
        swishStreak = 0;
        gained = 1;
        events.add(TapHoopsEvent.scoreNormal);
      }
      score += gained;

      // Celebration burst particles
      final burstColor = isSwish ? 0xFFFACC15 : 0xFF34D399;
      for (int i = 0; i < (isSwish ? 18 : 10); i++) {
        final ang = _rng.nextDouble() * math.pi * 2;
        final spd = 0.14 + _rng.nextDouble() * 0.34;
        particles.add(
          HoopsParticle(
            x: hoopCenterX,
            y: hoopY,
            vx: math.cos(ang) * spd,
            vy: math.sin(ang) * spd - 0.12,
            life: 0.55 + _rng.nextDouble() * 0.25,
            maxLife: 0.8,
            size: isSwish ? 5.0 : 3.5,
            colorValue: i.isEven ? burstColor : 0xFFF97316,
          ),
        );
      }

      floatingTexts.add(
        HoopsFloatingText(
          text: isSwish
              ? (swishStreak >= 2
                  ? '🔥 FIRE SWISH! +$gained'
                  : 'SWISH! +$gained')
              : '+$gained',
          x: hoopCenterX.clamp(0.24, 0.76),
          y: hoopY - 0.05,
          colorValue: isSwish ? 0xFFFACC15 : 0xFF34D399,
        ),
      );

      // Reset shot clock (gets brisker as score increases) & flip hoop side!
      shotClockMax = math.max(5.5, 9.5 - basketsMade * 0.14);
      shotClock = shotClockMax;
      final nextRight = !hoopOnRight;
      _spawnHoop(onRight: nextRight);
      final nextSpeed = baseVx + math.min(0.11, basketsMade * 0.005);
      ballVx = nextRight ? nextSpeed : -nextSpeed;
    }

    // Record motion trail
    trail.add((ballX, ballY));
    if (trail.length > (isOnFire ? 14 : 8)) {
      trail.removeAt(0);
    }

    // Fire trail embers when on fire
    if (isOnFire && _rng.nextDouble() < 0.65) {
      particles.add(
        HoopsParticle(
          x: ballX + (_rng.nextDouble() - 0.5) * 0.04,
          y: ballY + (_rng.nextDouble() - 0.5) * 0.04,
          vx: -ballVx * 0.25 + (_rng.nextDouble() - 0.5) * 0.08,
          vy: -0.14 - _rng.nextDouble() * 0.16,
          life: 0.34,
          maxLife: 0.34,
          size: 4.5,
          colorValue: _rng.nextBool() ? 0xFFFACC15 : 0xFFF97316,
        ),
      );
    }

    // Update particles & floating texts
    for (int i = particles.length - 1; i >= 0; i--) {
      final p = particles[i];
      p.life -= dt;
      if (p.life <= 0) {
        particles.removeAt(i);
        continue;
      }
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vy += 0.6 * dt;
    }

    for (int i = floatingTexts.length - 1; i >= 0; i--) {
      final ft = floatingTexts[i];
      ft.life -= dt;
      ft.y -= 0.14 * dt;
      if (ft.life <= 0) {
        floatingTexts.removeAt(i);
      }
    }

    return events;
  }

  bool _collideRimPeg(double pegX, double pegY) {
    final dx = ballX - pegX;
    final dy = ballY - pegY;
    final minDist = ballRadius + rimPegRadius;
    final distSq = dx * dx + dy * dy;
    if (distSq >= minDist * minDist || distSq < 1e-8) return false;

    final dist = math.sqrt(distSq);
    final nx = dx / dist;
    final ny = dy / dist;

    // Push ball outside rim peg
    ballX = pegX + nx * minDist;
    ballY = pegY + ny * minDist;

    final dot = ballVx * nx + ballVy * ny;
    if (dot < 0) {
      ballVx -= 1.65 * dot * nx;
      ballVy -= 1.65 * dot * ny;
      // Keep gentle horizontal momentum toward hoop
      ballVx = ballVx.clamp(-0.62, 0.62);
      ballVy = ballVy.clamp(-0.85, 0.85);
      return true;
    }
    return false;
  }
}
