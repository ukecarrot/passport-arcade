import 'dart:math' as math;

import '../../hub/services/app_l10n.dart';

class DestinationCity {
  const DestinationCity(
    this.code,
    this.koreanName,
    this.englishName,
    this.flagLabel,
  );

  final String code;
  final String koreanName;
  final String englishName;
  final String flagLabel;

  String get displayName =>
      AppL10n.t(koreanName, englishName, englishName);
}

class BoardingPassCard {
  const BoardingPassCard({
    required this.id,
    required this.passengerName,
    required this.destination,
    required this.gate,
    required this.baggageKg,
    required this.visaValid,
    required this.isVip,
  });

  final int id;
  final String passengerName;
  final DestinationCity destination;
  final String gate;
  final int baggageKg;
  final bool visaValid;
  final bool isVip;
}

enum InspectionRuleKind {
  visaOnly,
  destinationAndVisa,
  baggageAndVip,
}

class InspectionRule {
  const InspectionRule({
    required this.kind,
    required this.headline,
    required this.subtext,
    this.requiredCityCode,
    this.maxBaggageKg = 20,
  });

  final InspectionRuleKind kind;
  final String headline;
  final String subtext;
  final String? requiredCityCode;
  final int maxBaggageKg;

  bool shouldApprove(BoardingPassCard pass) {
    switch (kind) {
      case InspectionRuleKind.visaOnly:
        return pass.visaValid;
      case InspectionRuleKind.destinationAndVisa:
        return pass.visaValid && pass.destination.code == requiredCityCode;
      case InspectionRuleKind.baggageAndVip:
        if (!pass.visaValid) return false;
        if (pass.isVip) return true;
        return pass.baggageKg <= maxBaggageKg;
    }
  }
}

class StampDecisionOutcome {
  const StampDecisionOutcome({
    required this.correct,
    required this.pointsDelta,
    required this.timeBonusAdded,
    required this.ruleChanged,
    required this.reasonHint,
  });

  final bool correct;
  final int pointsDelta;
  final double timeBonusAdded;
  final bool ruleChanged;
  final String reasonHint;
}

/// Pure Dart game engine for Stamp Rush (60-second customs inspection blitz).
class StampRushEngine {
  StampRushEngine({int? seed}) : _rng = math.Random(seed) {
    reset();
  }

  static const double initialTimeSeconds = 60.0;
  final math.Random _rng;

  static const List<DestinationCity> cities = [
    DestinationCity('NRT', '도쿄', 'Tokyo', 'JP'),
    DestinationCity('CDG', '파리', 'Paris', 'FR'),
    DestinationCity('SIN', '싱가포르', 'Singapore', 'SG'),
    DestinationCity('FCO', '로마', 'Rome', 'IT'),
    DestinationCity('JFK', '뉴욕', 'New York', 'US'),
    DestinationCity('BKK', '방콕', 'Bangkok', 'TH'),
  ];

  static const List<String> _names = [
    'KIM MINJI',
    'LEE JUNHO',
    'PARK SOYEON',
    'CHOI DOHYUN',
    'JUNG HARIN',
    'KANG TAEWOO',
    'YOON SEOA',
    'HAN JIHOON',
    'LIM YUJIN',
    'SEO WOOBIN',
  ];

  bool isStarted = false;
  bool isGameOver = false;
  double timeLeft = initialTimeSeconds;
  int score = 0;
  int processedCount = 0;
  int correctCount = 0;
  int streak = 0;
  int maxStreak = 0;
  int _cardCounter = 0;
  int _ruleTier = 0;

  late InspectionRule currentRule;
  late BoardingPassCard currentPass;

  int get multiplier => streak >= 10 ? 3 : (streak >= 5 ? 2 : 1);
  bool get isFever => streak >= 5;

  void reset({bool startImmediately = false}) {
    isStarted = startImmediately;
    isGameOver = false;
    timeLeft = initialTimeSeconds;
    score = 0;
    processedCount = 0;
    correctCount = 0;
    streak = 0;
    maxStreak = 0;
    _cardCounter = 0;
    _ruleTier = 0;
    currentRule = _buildRuleForTier(0);
    currentPass = _generateBalancedPass(currentRule);
  }

  void tick(double dt) {
    if (!isStarted || isGameOver) return;
    timeLeft = math.max(0.0, timeLeft - dt.clamp(0.0, 0.1));
    if (timeLeft <= 0) {
      isGameOver = true;
    }
  }

  StampDecisionOutcome inspect({required bool approved}) {
    if (!isStarted) isStarted = true;
    if (isGameOver) {
      return const StampDecisionOutcome(
        correct: false,
        pointsDelta: 0,
        timeBonusAdded: 0,
        ruleChanged: false,
        reasonHint: '',
      );
    }

    final expected = currentRule.shouldApprove(currentPass);
    final isCorrect = approved == expected;
    final reason = _explainPass(currentPass, currentRule);
    processedCount++;

    var pointsDelta = 0;
    var timeBonus = 0.0;

    if (isCorrect) {
      correctCount++;
      streak++;
      if (streak > maxStreak) maxStreak = streak;
      final vipBonus = currentPass.isVip ? 30 : 0;
      pointsDelta = (60 + vipBonus) * multiplier;
      score += pointsDelta;
      if (streak % 5 == 0) {
        timeBonus = 2.0;
        timeLeft = math.min(initialTimeSeconds, timeLeft + timeBonus);
      }
    } else {
      streak = 0;
      timeLeft = math.max(0.0, timeLeft - 3.0);
      if (timeLeft <= 0) {
        isGameOver = true;
      }
    }

    // Escalate / rotate rule every 6 inspected passengers
    var ruleChanged = false;
    final nextTier = processedCount ~/ 6;
    if (nextTier != _ruleTier) {
      _ruleTier = nextTier;
      currentRule = _buildRuleForTier(_ruleTier);
      ruleChanged = true;
    }

    currentPass = _generateBalancedPass(currentRule);

    return StampDecisionOutcome(
      correct: isCorrect,
      pointsDelta: pointsDelta,
      timeBonusAdded: timeBonus,
      ruleChanged: ruleChanged,
      reasonHint: reason,
    );
  }

  InspectionRule _buildRuleForTier(int tier) {
    if (tier == 0) {
      return InspectionRule(
        kind: InspectionRuleKind.visaOnly,
        headline: AppL10n.t(
          '유효 비자(VALID) 탑승객만 승인',
          'Approve VALID Visa Only',
          'Aprubahan: VALID Visa Lamang',
        ),
        subtext: AppL10n.t(
          '만료(EXPIRED) 표시 여권은 보류하세요',
          'HOLD any passenger with an EXPIRED visa',
          'I-HOLD ang may EXPIRED na visa',
        ),
      );
    }
    if (tier % 2 == 1) {
      final city = cities[_rng.nextInt(cities.length)];
      return InspectionRule(
        kind: InspectionRuleKind.destinationAndVisa,
        headline: AppL10n.t(
          '${city.koreanName}(${city.code})행 + 유효 비자만 승인',
          '${city.englishName} (${city.code}) + VALID Visa Only',
          'Pa-${city.englishName} (${city.code}) + VALID Visa',
        ),
        subtext: AppL10n.t(
          '다른 도시이거나 비자 만료 시 보류!',
          'HOLD other destinations or expired visas!',
          'I-HOLD kung ibang lungsod o expired ang visa!',
        ),
        requiredCityCode: city.code,
      );
    }
    return InspectionRule(
      kind: InspectionRuleKind.baggageAndVip,
      headline: AppL10n.t(
        '수하물 20kg 이하 & 유효 비자 승인',
        'Baggage ≤ 20kg & VALID Visa',
        'Bagahe ≤ 20kg at VALID Visa',
      ),
      subtext: AppL10n.t(
        '단, VIP GOLD 패스는 무게 초과여도 승인!',
        'Exception: VIP GOLD passes skip weight limit!',
        'Maliban sa VIP GOLD: aprubado kahit lagpas!',
      ),
      maxBaggageKg: 20,
    );
  }

  BoardingPassCard _generateBalancedPass(InspectionRule rule) {
    _cardCounter++;
    final wantValid = _rng.nextBool();
    final name = _names[_rng.nextInt(_names.length)];
    final gate = '${['A', 'B', 'C'][_rng.nextInt(3)]}${1 + _rng.nextInt(9)}';

    switch (rule.kind) {
      case InspectionRuleKind.visaOnly:
        return BoardingPassCard(
          id: _cardCounter,
          passengerName: name,
          destination: cities[_rng.nextInt(cities.length)],
          gate: gate,
          baggageKg: 8 + _rng.nextInt(14),
          visaValid: wantValid,
          isVip: _rng.nextDouble() < 0.2,
        );
      case InspectionRuleKind.destinationAndVisa:
        final targetCity = cities.firstWhere(
          (c) => c.code == rule.requiredCityCode,
          orElse: () => cities.first,
        );
        if (wantValid) {
          return BoardingPassCard(
            id: _cardCounter,
            passengerName: name,
            destination: targetCity,
            gate: gate,
            baggageKg: 10 + _rng.nextInt(12),
            visaValid: true,
            isVip: _rng.nextDouble() < 0.2,
          );
        } else {
          // Make either wrong city or expired visa
          final wrongCity = _rng.nextDouble() < 0.65;
          final otherCities =
              cities.where((c) => c.code != targetCity.code).toList();
          return BoardingPassCard(
            id: _cardCounter,
            passengerName: name,
            destination: wrongCity
                ? otherCities[_rng.nextInt(otherCities.length)]
                : targetCity,
            gate: gate,
            baggageKg: 10 + _rng.nextInt(12),
            visaValid: wrongCity ? true : false,
            isVip: false,
          );
        }
      case InspectionRuleKind.baggageAndVip:
        if (wantValid) {
          final isVipOverweight = _rng.nextDouble() < 0.35;
          return BoardingPassCard(
            id: _cardCounter,
            passengerName: name,
            destination: cities[_rng.nextInt(cities.length)],
            gate: gate,
            baggageKg: isVipOverweight
                ? (22 + _rng.nextInt(8))
                : (8 + _rng.nextInt(13)),
            visaValid: true,
            isVip: isVipOverweight || _rng.nextDouble() < 0.2,
          );
        } else {
          final overweight = _rng.nextDouble() < 0.68;
          return BoardingPassCard(
            id: _cardCounter,
            passengerName: name,
            destination: cities[_rng.nextInt(cities.length)],
            gate: gate,
            baggageKg: overweight
                ? (22 + _rng.nextInt(9))
                : (9 + _rng.nextInt(10)),
            visaValid: overweight ? true : false,
            isVip: false,
          );
        }
    }
  }

  String _explainPass(BoardingPassCard pass, InspectionRule rule) {
    if (!pass.visaValid) {
      return AppL10n.t('비자 만료(EXPIRED)', 'Expired Visa', 'Expired na Visa');
    }
    if (rule.kind == InspectionRuleKind.destinationAndVisa &&
        pass.destination.code != rule.requiredCityCode) {
      return AppL10n.t(
        '목적지 불일치 (${pass.destination.code})',
        'Wrong Dest (${pass.destination.code})',
        'Maling Dest (${pass.destination.code})',
      );
    }
    if (rule.kind == InspectionRuleKind.baggageAndVip) {
      if (pass.isVip && pass.baggageKg > rule.maxBaggageKg) {
        return AppL10n.t(
          'VIP GOLD 무게 면제!',
          'VIP GOLD Exempt!',
          'VIP GOLD Libre!',
        );
      }
      if (pass.baggageKg > rule.maxBaggageKg) {
        return AppL10n.t(
          '수하물 초과 (${pass.baggageKg}kg)',
          'Overweight (${pass.baggageKg}kg)',
          'Sobra Timbang (${pass.baggageKg}kg)',
        );
      }
    }
    return AppL10n.t('정상 탑승권', 'Valid Pass', 'Tamang Pass');
  }
}
