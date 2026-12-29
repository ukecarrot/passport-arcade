import 'dart:math' as math;

enum CabinMenuItem {
  bibimbap('비빔밥', 28, true, 0xFFF06449),
  steak('스테이크', 38, true, 0xFFE67E22),
  pasta('파스타', 32, true, 0xFFF2B84B),
  coffee('커피', 12, false, 0xFFC5965F),
  juice('주스', 12, false, 0xFF38BDF8),
  croissant('크루아상', 16, false, 0xFF34D399);

  const CabinMenuItem(
    this.koreanName,
    this.basePrice,
    this.requiresOven,
    this.colorValue,
  );

  final String koreanName;
  final int basePrice;
  final bool requiresOven;
  final int colorValue;
}

class OrderEntry {
  OrderEntry(this.item, {this.served = false});

  final CabinMenuItem item;
  bool served;
}

class CabinPassenger {
  CabinPassenger({
    required this.seatCode,
    required this.isVip,
    required this.items,
    required this.maxPatience,
  }) : patience = maxPatience;

  final String seatCode;
  final bool isVip;
  final List<OrderEntry> items;
  final double maxPatience;
  double patience;

  double get patienceRatio => (patience / maxPatience).clamp(0.0, 1.0);
  bool get isCompleted => items.every((e) => e.served);

  bool needsItem(CabinMenuItem item) =>
      items.any((e) => !e.served && e.item == item);
}

class OvenSlot {
  CabinMenuItem? item;
  double progress = 0.0; // 0..1

  bool get isEmpty => item == null;
  bool get isReady => item != null && progress >= 1.0;
}

enum TycoonEvent {
  cookStart,
  ovenReady,
  itemServed,
  passengerCompleted,
  passengerLeft,
  flightFinished,
  invalidAction,
}

enum GalleyUpgradeKind {
  ovenSpeed('터보 오븐', '오븐 조리 속도 +25%', 4, 120),
  ovenCount('오븐 슬롯 증설', '동시 조리 오븐 +1구', 3, 180),
  premiumMenu('프리미엄 식재료', '기내식 매출·팁 +25%', 4, 150),
  cabinCrew('친절 승무원', '승객 인내심 +20%', 3, 130);

  const GalleyUpgradeKind(
    this.title,
    this.description,
    this.maxLevel,
    this.baseCost,
  );

  final String title;
  final String description;
  final int maxLevel;
  final int baseCost;
}

/// Pure Dart engine for In-Flight Diner (60s flight legs + permanent galley upgrades).
class InFlightTycoonEngine {
  InFlightTycoonEngine({int? seed}) : _rng = math.Random(seed) {
    _syncOvenSlots();
  }

  static const double flightDurationSeconds = 60.0;
  static const List<String> routeNames = [
    '서울(ICN) → 도쿄(NRT)',
    '도쿄(NRT) → 싱가포르(SIN)',
    '싱가포르(SIN) → 파리(CDG)',
    '파리(CDG) → 뉴욕(JFK)',
    '뉴욕(JFK) → 시드니(SYD)',
  ];
  static const List<String> _seatCodes = [
    '1A',
    '2C',
    '4F',
    '12A',
    '14C',
    '16D',
    '18F',
    '21B',
  ];

  final math.Random _rng;

  // Persistent career state
  int legNumber = 1;
  int walletCash = 0;
  int bestFlightRevenue = 0;
  int totalUpgradesBought = 0;
  int ovenSpeedLevel = 1;
  int ovenCountLevel = 1; // 1->2 ovens, 2->3 ovens, 3->4 ovens
  int premiumMenuLevel = 1;
  int cabinCrewLevel = 1;

  // Live flight leg state
  bool isFlightActive = false;
  bool isFlightSummary = false;
  double timeLeft = flightDurationSeconds;
  int flightRevenue = 0;
  int passengersServed = 0;
  int passengersMissed = 0;
  int streak = 0;
  int maxStreak = 0;
  String lastToast = '';

  final List<CabinPassenger?> seats = [null, null, null];
  final List<double> _seatRespawnTimers = [0.0, 0.0, 0.0];
  final List<OvenSlot> ovens = [];

  String get currentRouteName =>
      routeNames[(legNumber - 1) % routeNames.length];

  int get ovenCapacity => ovenCountLevel + 1; // 2..4 ovens

  double get cookDurationSeconds =>
      2.2 / (1.0 + (ovenSpeedLevel - 1) * 0.28);

  double get revenueMultiplier => 1.0 + (premiumMenuLevel - 1) * 0.25;

  double get patienceMultiplier => 1.0 + (cabinCrewLevel - 1) * 0.22;

  int upgradeLevel(GalleyUpgradeKind kind) => switch (kind) {
        GalleyUpgradeKind.ovenSpeed => ovenSpeedLevel,
        GalleyUpgradeKind.ovenCount => ovenCountLevel,
        GalleyUpgradeKind.premiumMenu => premiumMenuLevel,
        GalleyUpgradeKind.cabinCrew => cabinCrewLevel,
      };

  int upgradeCost(GalleyUpgradeKind kind) {
    final lv = upgradeLevel(kind);
    return (kind.baseCost * math.pow(1.55, lv - 1)).round();
  }

  bool canBuyUpgrade(GalleyUpgradeKind kind) {
    final lv = upgradeLevel(kind);
    return lv < kind.maxLevel && walletCash >= upgradeCost(kind);
  }

  bool buyUpgrade(GalleyUpgradeKind kind) {
    if (!canBuyUpgrade(kind)) return false;
    walletCash -= upgradeCost(kind);
    totalUpgradesBought++;
    switch (kind) {
      case GalleyUpgradeKind.ovenSpeed:
        ovenSpeedLevel++;
      case GalleyUpgradeKind.ovenCount:
        ovenCountLevel++;
        _syncOvenSlots();
      case GalleyUpgradeKind.premiumMenu:
        premiumMenuLevel++;
      case GalleyUpgradeKind.cabinCrew:
        cabinCrewLevel++;
    }
    return true;
  }

  void _syncOvenSlots() {
    while (ovens.length < ovenCapacity) {
      ovens.add(OvenSlot());
    }
    while (ovens.length > ovenCapacity) {
      ovens.removeLast();
    }
  }

  void startFlightLeg() {
    _syncOvenSlots();
    for (final oven in ovens) {
      oven.item = null;
      oven.progress = 0.0;
    }
    isFlightActive = true;
    isFlightSummary = false;
    timeLeft = flightDurationSeconds;
    flightRevenue = 0;
    passengersServed = 0;
    passengersMissed = 0;
    streak = 0;
    maxStreak = 0;
    lastToast = '$currentRouteName 기내식 서빙 시작!';

    for (var i = 0; i < seats.length; i++) {
      seats[i] = _spawnPassenger(i);
      _seatRespawnTimers[i] = 0.0;
    }
  }

  void advanceToNextLeg() {
    legNumber++;
    startFlightLeg();
  }

  List<TycoonEvent> step(double rawDt) {
    final dt = rawDt.clamp(0.0, 0.08);
    final events = <TycoonEvent>[];
    if (!isFlightActive) return events;

    timeLeft = math.max(0.0, timeLeft - dt);
    if (timeLeft <= 0) {
      isFlightActive = false;
      isFlightSummary = true;
      walletCash += flightRevenue;
      if (flightRevenue > bestFlightRevenue) {
        bestFlightRevenue = flightRevenue;
      }
      events.add(TycoonEvent.flightFinished);
      return events;
    }

    // Advance ovens
    final cookRate = 1.0 / cookDurationSeconds;
    for (final oven in ovens) {
      if (oven.item != null && oven.progress < 1.0) {
        oven.progress = math.min(1.0, oven.progress + cookRate * dt);
        if (oven.progress >= 1.0) {
          events.add(TycoonEvent.ovenReady);
        }
      }
    }

    // Update passengers patience & respawn empty seats
    for (var i = 0; i < seats.length; i++) {
      final p = seats[i];
      if (p == null) {
        _seatRespawnTimers[i] -= dt;
        if (_seatRespawnTimers[i] <= 0) {
          seats[i] = _spawnPassenger(i);
        }
      } else {
        p.patience -= dt;
        if (p.patience <= 0) {
          seats[i] = null;
          _seatRespawnTimers[i] = 1.2;
          passengersMissed++;
          streak = 0;
          lastToast = '${p.seatCode} 승객 대기 초과!';
          events.add(TycoonEvent.passengerLeft);
        }
      }
    }
    return events;
  }

  /// Starts cooking a hot main dish in the first available empty oven.
  TycoonEvent startCooking(CabinMenuItem item) {
    if (!isFlightActive || !item.requiresOven) return TycoonEvent.invalidAction;
    for (final oven in ovens) {
      if (oven.isEmpty) {
        oven.item = item;
        oven.progress = 0.0;
        return TycoonEvent.cookStart;
      }
    }
    lastToast = '오븐이 모두 사용 중입니다!';
    return TycoonEvent.invalidAction;
  }

  /// Serves a ready oven dish directly to the most impatient passenger needing it.
  TycoonEvent serveFromOven(int ovenIndex) {
    if (!isFlightActive || ovenIndex < 0 || ovenIndex >= ovens.length) {
      return TycoonEvent.invalidAction;
    }
    final oven = ovens[ovenIndex];
    if (!oven.isReady || oven.item == null) return TycoonEvent.invalidAction;

    final servedEvent = _deliverItemToMostUrgent(oven.item!);
    if (servedEvent != TycoonEvent.invalidAction) {
      oven.item = null;
      oven.progress = 0.0;
    } else {
      lastToast = '${oven.item!.koreanName}을 주문한 승객이 없습니다';
    }
    return servedEvent;
  }

  void discardOven(int ovenIndex) {
    if (ovenIndex < 0 || ovenIndex >= ovens.length) return;
    ovens[ovenIndex].item = null;
    ovens[ovenIndex].progress = 0.0;
  }

  /// Serves an instant drink/bakery item directly to the most urgent passenger needing it.
  TycoonEvent serveInstantItem(CabinMenuItem item) {
    if (!isFlightActive || item.requiresOven) return TycoonEvent.invalidAction;
    final ev = _deliverItemToMostUrgent(item);
    if (ev == TycoonEvent.invalidAction) {
      lastToast = '${item.koreanName} 주문 승객이 없습니다';
    }
    return ev;
  }

  /// Tapping a passenger seat delivers any ready oven dish matching their order.
  TycoonEvent servePassengerDirectly(int seatIndex) {
    if (!isFlightActive || seatIndex < 0 || seatIndex >= seats.length) {
      return TycoonEvent.invalidAction;
    }
    final p = seats[seatIndex];
    if (p == null) return TycoonEvent.invalidAction;

    for (final oven in ovens) {
      if (oven.isReady && oven.item != null && p.needsItem(oven.item!)) {
        final delivered = _deliverToSeat(seatIndex, oven.item!);
        oven.item = null;
        oven.progress = 0.0;
        return delivered;
      }
    }
    return TycoonEvent.invalidAction;
  }

  TycoonEvent _deliverItemToMostUrgent(CabinMenuItem item) {
    int? targetSeat;
    var lowestPatience = double.infinity;
    for (var i = 0; i < seats.length; i++) {
      final p = seats[i];
      if (p != null && p.needsItem(item) && p.patienceRatio < lowestPatience) {
        lowestPatience = p.patienceRatio;
        targetSeat = i;
      }
    }
    if (targetSeat == null) return TycoonEvent.invalidAction;
    return _deliverToSeat(targetSeat, item);
  }

  TycoonEvent _deliverToSeat(int seatIndex, CabinMenuItem item) {
    final p = seats[seatIndex]!;
    final entry = p.items.firstWhere((e) => !e.served && e.item == item);
    entry.served = true;
    // Slight patience refresh when partial item arrives
    p.patience = math.min(p.maxPatience, p.patience + 2.5);

    if (p.isCompleted) {
      passengersServed++;
      streak++;
      if (streak > maxStreak) maxStreak = streak;

      final baseSum = p.items.fold<int>(0, (s, e) => s + e.item.basePrice);
      final vipBonus = p.isVip ? 1.55 : 1.0;
      final speedTip = (p.patienceRatio * 18).round();
      final comboBonus = math.min(streak - 1, 5) * 6;
      final earned = ((baseSum + speedTip + comboBonus) *
              vipBonus *
              revenueMultiplier)
          .round();
      flightRevenue += earned;
      lastToast = '${p.seatCode} 서빙 완료! +\$$earned';
      seats[seatIndex] = null;
      _seatRespawnTimers[seatIndex] = 0.9;
      return TycoonEvent.passengerCompleted;
    }

    lastToast = '${p.seatCode}에 ${item.koreanName} 전달!';
    return TycoonEvent.itemServed;
  }

  CabinPassenger _spawnPassenger(int seatSlot) {
    final isVip = _rng.nextDouble() < (0.18 + math.min(0.22, legNumber * 0.04));
    final mains = [
      CabinMenuItem.bibimbap,
      CabinMenuItem.steak,
      CabinMenuItem.pasta,
    ];
    final drinks = [
      CabinMenuItem.coffee,
      CabinMenuItem.juice,
      CabinMenuItem.croissant,
    ];

    final entries = <OrderEntry>[];
    // Always 1 hot main + 1..2 sides/drinks depending on leg difficulty
    entries.add(OrderEntry(mains[_rng.nextInt(mains.length)]));
    entries.add(OrderEntry(drinks[_rng.nextInt(drinks.length)]));
    if (isVip || (legNumber >= 2 && _rng.nextDouble() < 0.45)) {
      entries.add(OrderEntry(drinks[_rng.nextInt(drinks.length)]));
    }

    final basePatience =
        (isVip ? 19.0 : 23.0) - math.min(4.5, (legNumber - 1) * 0.9);
    final code = _seatCodes[(seatSlot * 2 + _rng.nextInt(2)) % _seatCodes.length];

    return CabinPassenger(
      seatCode: code,
      isVip: isVip,
      items: entries,
      maxPatience: math.max(13.0, basePatience) * patienceMultiplier,
    );
  }

  Map<String, dynamic> toJson() => {
        'legNumber': legNumber,
        'walletCash': walletCash,
        'bestFlightRevenue': bestFlightRevenue,
        'totalUpgradesBought': totalUpgradesBought,
        'ovenSpeedLevel': ovenSpeedLevel,
        'ovenCountLevel': ovenCountLevel,
        'premiumMenuLevel': premiumMenuLevel,
        'cabinCrewLevel': cabinCrewLevel,
      };

  void loadFromJson(Map<String, dynamic> json) {
    legNumber = (json['legNumber'] as num?)?.toInt() ?? 1;
    walletCash = (json['walletCash'] as num?)?.toInt() ?? 0;
    bestFlightRevenue = (json['bestFlightRevenue'] as num?)?.toInt() ?? 0;
    totalUpgradesBought = (json['totalUpgradesBought'] as num?)?.toInt() ?? 0;
    ovenSpeedLevel = (json['ovenSpeedLevel'] as num?)?.toInt() ?? 1;
    ovenCountLevel = (json['ovenCountLevel'] as num?)?.toInt() ?? 1;
    premiumMenuLevel = (json['premiumMenuLevel'] as num?)?.toInt() ?? 1;
    cabinCrewLevel = (json['cabinCrewLevel'] as num?)?.toInt() ?? 1;
    _syncOvenSlots();
  }
}
