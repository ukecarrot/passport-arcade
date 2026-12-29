import 'dart:math' as math;

import 'flow_music_charts.dart';

enum RhythmDifficulty {
  easy('EASY', '★☆☆', 0xFF34D399),
  normal('NORMAL', '★★☆', 0xFFF2B84B),
  hard('HARD', '★★★', 0xFFF06449);

  const RhythmDifficulty(this.label, this.stars, this.colorValue);
  final String label;
  final String stars;
  final int colorValue;
}

enum HitJudgment {
  perfect('PERFECT', 300, 1.0, 0xFFF2B84B),
  great('GREAT', 180, 0.75, 0xFF34D399),
  good('GOOD', 80, 0.45, 0xFF38BDF8),
  miss('MISS', 0, 0.0, 0xFFEF5350);

  const HitJudgment(
    this.label,
    this.basePoints,
    this.accuracyWeight,
    this.colorValue,
  );
  final String label;
  final int basePoints;
  final double accuracyWeight;
  final int colorValue;
}

class RhythmNote {
  RhythmNote({
    required this.id,
    required this.lane,
    required this.beat,
    required this.timeSeconds,
    this.isChord = false,
  });

  final int id;
  final int lane; // 0..3
  final double beat;
  final double timeSeconds;
  final bool isChord;
  bool judged = false;
  HitJudgment? judgment;
}

class RhythmTrackSpec {
  const RhythmTrackSpec({
    required this.id,
    required this.title,
    required this.cityCode,
    required this.subtitle,
    required this.bpm,
    required this.totalBeats,
    required this.assetPath,
    required this.difficulty,
    required this.accentColorValue,
    this.exactDurationSeconds,
    this.isFlowMusic = false,
  });

  final String id;
  final String title;
  final String cityCode;
  final String subtitle;
  final double bpm;
  final int totalBeats;
  final String assetPath;
  final RhythmDifficulty difficulty;
  final int accentColorValue;
  final double? exactDurationSeconds;
  final bool isFlowMusic;

  double get secondsPerBeat => 60.0 / bpm;
  double get durationSeconds =>
      exactDurationSeconds ?? (totalBeats * secondsPerBeat);

  String get formattedDuration {
    final totalSec = durationSeconds.round();
    final mins = totalSec ~/ 60;
    final secs = (totalSec % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }
}

class TrackRecord {
  TrackRecord({
    this.bestScore = 0,
    this.bestRank = '-',
    this.fullCombo = false,
  });

  int bestScore;
  String bestRank;
  bool fullCombo;

  Map<String, dynamic> toJson() => {
        'bestScore': bestScore,
        'bestRank': bestRank,
        'fullCombo': fullCombo,
      };

  static TrackRecord fromJson(Map<String, dynamic> json) => TrackRecord(
        bestScore: (json['bestScore'] as num?)?.toInt() ?? 0,
        bestRank: (json['bestRank'] as String?) ?? '-',
        fullCombo: json['fullCombo'] == true,
      );
}

class RhythmHitBurst {
  RhythmHitBurst({
    required this.lane,
    required this.colorValue,
    this.life = 0.36,
  });

  final int lane;
  final int colorValue;
  double life;
}

/// Pure Dart rhythm game engine with real waveform-synced charts for
/// Google Flow Music tracks + BPM-locked original travel synth tracks,
/// precision hit windows, fever multiplier, accuracy/rank calculation, and offline records.
class NeonRhythmEngine {
  NeonRhythmEngine() {
    selectTrack(0);
  }

  static const int laneCount = 4;
  static const List<int> laneColors = [
    0xFFF06449, // Lane 0: Coral
    0xFFF2B84B, // Lane 1: Gold
    0xFF2EC4B6, // Lane 2: Teal
    0xFFA78BFA, // Lane 3: Violet
  ];

  static const double perfectWindow = 0.068;
  static const double greatWindow = 0.125;
  static const double goodWindow = 0.180;

  static const List<RhythmTrackSpec> tracks = [
    RhythmTrackSpec(
      id: 'flow_holiday_island',
      title: 'Holiday Island',
      cityCode: 'HNL',
      subtitle: 'FLOW MUSIC · 88 BPM',
      bpm: 87.6,
      totalBeats: 307,
      exactDurationSeconds: 210.20,
      assetPath: 'music/flow_holiday_island.mp3',
      difficulty: RhythmDifficulty.easy,
      accentColorValue: 0xFF34D399,
      isFlowMusic: true,
    ),
    RhythmTrackSpec(
      id: 'flow_summer_night_acoustic',
      title: 'Summer Night (Acoustic)',
      cityCode: 'SFO',
      subtitle: 'FLOW MUSIC · 110 BPM',
      bpm: 110.0,
      totalBeats: 298,
      exactDurationSeconds: 162.33,
      assetPath: 'music/flow_summer_night_acoustic.mp3',
      difficulty: RhythmDifficulty.easy,
      accentColorValue: 0xFF38BDF8,
      isFlowMusic: true,
    ),
    RhythmTrackSpec(
      id: 'flow_summer_night_original',
      title: 'Summer Night (Original)',
      cityCode: 'ICN',
      subtitle: 'FLOW MUSIC · 110 BPM',
      bpm: 110.0,
      totalBeats: 298,
      exactDurationSeconds: 162.31,
      assetPath: 'music/flow_summer_night_original.mp3',
      difficulty: RhythmDifficulty.normal,
      accentColorValue: 0xFFF2B84B,
      isFlowMusic: true,
    ),
    RhythmTrackSpec(
      id: 'flow_cloudy_skies_female',
      title: 'Cloudy Skies (Female)',
      cityCode: 'LDN',
      subtitle: 'FLOW MUSIC · 129 BPM',
      bpm: 129.0,
      totalBeats: 488,
      exactDurationSeconds: 226.85,
      assetPath: 'music/flow_cloudy_skies_female.mp3',
      difficulty: RhythmDifficulty.hard,
      accentColorValue: 0xFFA78BFA,
      isFlowMusic: true,
    ),
    RhythmTrackSpec(
      id: 'flow_cloudy_skies_male',
      title: 'Cloudy Skies (Male)',
      cityCode: 'NYC',
      subtitle: 'FLOW MUSIC · 129 BPM',
      bpm: 129.0,
      totalBeats: 489,
      exactDurationSeconds: 227.22,
      assetPath: 'music/flow_cloudy_skies_male.mp3',
      difficulty: RhythmDifficulty.hard,
      accentColorValue: 0xFFF06449,
      isFlowMusic: true,
    ),
    RhythmTrackSpec(
      id: 'seoul_lofi',
      title: '서울 로파이 라운지',
      cityCode: 'ICN',
      subtitle: 'SEOUL LO-FI LOUNGE · 104 BPM',
      bpm: 104.0,
      totalBeats: 80,
      assetPath: 'music/seoul_lofi.wav',
      difficulty: RhythmDifficulty.easy,
      accentColorValue: 0xFF34D399,
    ),
    RhythmTrackSpec(
      id: 'tokyo_neon',
      title: '도쿄 네온 익스프레스',
      cityCode: 'NRT',
      subtitle: 'TOKYO NEON EXPRESS · 124 BPM',
      bpm: 124.0,
      totalBeats: 96,
      assetPath: 'music/tokyo_neon.wav',
      difficulty: RhythmDifficulty.normal,
      accentColorValue: 0xFFF2B84B,
    ),
    RhythmTrackSpec(
      id: 'paris_aurora',
      title: '파리 오로라 플라이트',
      cityCode: 'CDG',
      subtitle: 'PARIS AURORA FLIGHT · 142 BPM',
      bpm: 142.0,
      totalBeats: 112,
      assetPath: 'music/paris_aurora.wav',
      difficulty: RhythmDifficulty.hard,
      accentColorValue: 0xFFF06449,
    ),
  ];

  int selectedTrackIndex = 0;
  late RhythmTrackSpec track;
  double noteSpeedMultiplier = 1.0; // 1.0, 1.3, 1.6

  final Map<String, TrackRecord> records = {};
  final List<RhythmNote> notes = [];
  final List<RhythmHitBurst> bursts = [];
  final List<double> lanePressGlow = [0.0, 0.0, 0.0, 0.0];

  bool isPlaying = false;
  bool isFinished = false;
  double songTime = 0.0;
  int score = 0;
  int combo = 0;
  int maxCombo = 0;
  int perfectCount = 0;
  int greatCount = 0;
  int goodCount = 0;
  int missCount = 0;

  HitJudgment? lastJudgment;
  double lastJudgmentTimer = 0.0;

  /// Approach time (seconds a note takes to fall from top horizon to judgment line).
  double get approachSeconds => 1.55 / noteSpeedMultiplier;

  int get feverMultiplier => 1 + (combo ~/ 10).clamp(0, 3);
  bool get isMaxFever => feverMultiplier >= 4;

  int get judgedCount => perfectCount + greatCount + goodCount + missCount;

  double get accuracyPercent {
    if (judgedCount == 0) return 100.0;
    final weighted = perfectCount * HitJudgment.perfect.accuracyWeight +
        greatCount * HitJudgment.great.accuracyWeight +
        goodCount * HitJudgment.good.accuracyWeight;
    return (weighted / judgedCount) * 100.0;
  }

  bool get isFullCombo =>
      notes.isNotEmpty && judgedCount == notes.length && missCount == 0;

  String get currentRank {
    final acc = accuracyPercent;
    if (acc >= 96.0 && missCount == 0) return 'S+';
    if (acc >= 92.0) return 'S';
    if (acc >= 82.0) return 'A';
    if (acc >= 70.0) return 'B';
    return 'C';
  }

  int get bestOverallScore {
    var best = score;
    for (final r in records.values) {
      if (r.bestScore > best) best = r.bestScore;
    }
    return best;
  }

  TrackRecord recordFor(String trackId) =>
      records.putIfAbsent(trackId, TrackRecord.new);

  void selectTrack(int index) {
    selectedTrackIndex = index.clamp(0, tracks.length - 1);
    track = tracks[selectedTrackIndex];
  }

  void cycleNoteSpeed() {
    if (noteSpeedMultiplier < 1.15) {
      noteSpeedMultiplier = 1.3;
    } else if (noteSpeedMultiplier < 1.45) {
      noteSpeedMultiplier = 1.6;
    } else {
      noteSpeedMultiplier = 1.0;
    }
  }

  double _lastSyncedAudioPos = 0.0;

  void startSong() {
    notes
      ..clear()
      ..addAll(buildChartForTrack(track));
    bursts.clear();
    for (var i = 0; i < laneCount; i++) {
      lanePressGlow[i] = 0.0;
    }
    isPlaying = true;
    isFinished = false;
    songTime = 0.0;
    _lastSyncedAudioPos = 0.0;
    score = 0;
    combo = 0;
    maxCombo = 0;
    perfectCount = 0;
    greatCount = 0;
    goodCount = 0;
    missCount = 0;
    lastJudgment = null;
    lastJudgmentTimer = 0.0;
  }

  /// Gently reconciles visual clock with actual advancing hardware audio playback.
  /// Never rewinds to 0 if audio failed to load or is muted/stalled.
  void syncAudioPosition(double audioSeconds) {
    if (!isPlaying || isFinished) return;
    if (audioSeconds <= 0.08 || audioSeconds <= _lastSyncedAudioPos + 0.01) {
      return;
    }
    _lastSyncedAudioPos = audioSeconds;
    final drift = (audioSeconds - songTime).abs();
    if (drift > 0.05 && drift < 1.5 && audioSeconds <= track.durationSeconds) {
      songTime = audioSeconds;
    }
  }

  /// Advances song clock, auto-misses overdue notes, updates visual bursts.
  /// Returns `(newlyMissedCount, songJustFinished)`.
  ({int missed, bool finished}) step(double rawDt) {
    final dt = rawDt.clamp(0.0, 0.05);
    if (!isPlaying || isFinished) {
      return (missed: 0, finished: false);
    }

    songTime += dt;
    if (lastJudgmentTimer > 0) {
      lastJudgmentTimer = math.max(0.0, lastJudgmentTimer - dt);
    }
    for (var i = 0; i < laneCount; i++) {
      if (lanePressGlow[i] > 0) {
        lanePressGlow[i] = math.max(0.0, lanePressGlow[i] - dt * 4.5);
      }
    }
    for (final b in bursts) {
      b.life -= dt;
    }
    bursts.removeWhere((b) => b.life <= 0);

    var missedNow = 0;
    for (final n in notes) {
      if (!n.judged && songTime - n.timeSeconds > goodWindow) {
        n.judged = true;
        n.judgment = HitJudgment.miss;
        missCount++;
        combo = 0;
        lastJudgment = HitJudgment.miss;
        lastJudgmentTimer = 0.55;
        missedNow++;
      }
    }

    final allNotesDone = notes.every((n) => n.judged);
    if (songTime >= track.durationSeconds ||
        (allNotesDone &&
            notes.isNotEmpty &&
            songTime >= notes.last.timeSeconds + 1.0)) {
      isPlaying = false;
      isFinished = true;
      _updateTrackRecord();
      return (missed: missedNow, finished: true);
    }

    return (missed: missedNow, finished: false);
  }

  /// Handles a tap on [lane] (0..3). Returns the [HitJudgment] if a note was hit,
  /// or null if the lane had no note inside the judgment window.
  HitJudgment? tapLane(int lane) {
    if (!isPlaying || isFinished || lane < 0 || lane >= laneCount) return null;
    lanePressGlow[lane] = 1.0;

    RhythmNote? closest;
    var bestAbsDelta = double.infinity;
    for (final n in notes) {
      if (n.judged || n.lane != lane) continue;
      final absDelta = (songTime - n.timeSeconds).abs();
      if (absDelta <= goodWindow && absDelta < bestAbsDelta) {
        bestAbsDelta = absDelta;
        closest = n;
      }
    }

    if (closest == null) return null;

    final HitJudgment j;
    if (bestAbsDelta <= perfectWindow) {
      j = HitJudgment.perfect;
      perfectCount++;
      combo++;
    } else if (bestAbsDelta <= greatWindow) {
      j = HitJudgment.great;
      greatCount++;
      combo++;
    } else {
      j = HitJudgment.good;
      goodCount++;
      combo++;
    }

    if (combo > maxCombo) maxCombo = combo;
    closest.judged = true;
    closest.judgment = j;
    score += j.basePoints * (j == HitJudgment.good ? 1 : feverMultiplier);
    lastJudgment = j;
    lastJudgmentTimer = 0.55;
    bursts.add(RhythmHitBurst(lane: lane, colorValue: laneColors[lane]));
    return j;
  }

  void _updateTrackRecord() {
    final rec = recordFor(track.id);
    if (score > rec.bestScore) {
      rec.bestScore = score;
      rec.bestRank = currentRank;
    }
    if (isFullCombo) {
      rec.fullCombo = true;
    }
  }

  /// Deterministic, musically authored charts: real waveform-onset synced charts
  /// for Google Flow Music tracks + BPM-locked charts for synthesized tracks.
  static List<RhythmNote> buildChartForTrack(RhythmTrackSpec spec) {
    final spb = spec.secondsPerBeat;
    final out = <RhythmNote>[];
    var id = 1;

    final packedFlow = FlowMusicCharts.packedCharts[spec.id];
    if (packedFlow != null && packedFlow.isNotEmpty) {
      for (final entry in packedFlow) {
        final ms = entry >> 4;
        final mask = entry & 0xF;
        final lanes = <int>[];
        for (var l = 0; l < laneCount; l++) {
          if ((mask & (1 << l)) != 0) lanes.add(l);
        }
        final isChord = lanes.length >= 2;
        final tSec = ms / 1000.0;
        final beat = tSec / spb;
        for (final lane in lanes) {
          out.add(
            RhythmNote(
              id: id++,
              lane: lane,
              beat: beat,
              timeSeconds: tSec,
              isChord: isChord,
            ),
          );
        }
      }
      out.sort((a, b) => a.timeSeconds.compareTo(b.timeSeconds));
      return out;
    }

    void addBeat(double beat, List<int> lanes) {
      final isChord = lanes.length >= 2;
      for (final lane in lanes) {
        out.add(
          RhythmNote(
            id: id++,
            lane: lane,
            beat: beat,
            timeSeconds: beat * spb,
            isChord: isChord,
          ),
        );
      }
    }

    if (spec.id == 'seoul_lofi') {
      // Relaxed 4-bar jazz-hop phrases matching seoul_lofi.wav melody (bars 1..18)
      const phrase = <(double, List<int>)>[
        (0.0, [0]),
        (1.0, [1]),
        (1.5, [2]),
        (2.5, [3]),
        (3.0, [2]),
        (4.0, [1]),
        (5.0, [0]),
        (5.5, [1]),
        (6.5, [2]),
        (7.0, [1]),
        (8.0, [0, 3]),
        (9.5, [2]),
        (10.5, [1]),
        (11.0, [0]),
        (12.0, [1]),
        (13.5, [2]),
        (14.5, [3]),
        (15.0, [0, 2]),
      ];
      for (var p = 0; p < 4; p++) {
        final base = 4.0 + p * 16.0;
        for (final (rel, lanes) in phrase) {
          final shifted = p.isOdd ? lanes.map((l) => 3 - l).toList() : lanes;
          addBeat(base + rel, shifted);
        }
      }
      addBeat(72.0, [0, 3]);
      addBeat(74.0, [1, 2]);
      addBeat(76.0, [0, 3]);
    } else if (spec.id == 'tokyo_neon') {
      // Upbeat city-pop grooves & arpeggio runs (bars 1..22)
      const barA = <(double, List<int>)>[
        (0.0, [0]),
        (0.5, [1]),
        (1.0, [2]),
        (1.5, [3]),
        (2.0, [2]),
        (2.5, [1]),
        (3.0, [0, 3]),
      ];
      const barB = <(double, List<int>)>[
        (0.0, [3]),
        (0.5, [2]),
        (1.0, [1]),
        (1.5, [0]),
        (2.0, [1, 2]),
        (3.0, [0]),
        (3.5, [3]),
      ];
      const barC = <(double, List<int>)>[
        (0.0, [0, 2]),
        (1.0, [1, 3]),
        (1.5, [2]),
        (2.0, [1]),
        (2.5, [0]),
        (3.0, [1, 2]),
        (3.5, [3]),
      ];
      for (var bar = 1; bar <= 21; bar++) {
        final base = bar * 4.0;
        final pat = switch (bar % 4) {
          1 => barA,
          2 => barB,
          3 => barA,
          _ => barC,
        };
        for (final (rel, lanes) in pat) {
          addBeat(base + rel, lanes);
        }
      }
      addBeat(88.0, [0, 3]);
      addBeat(90.0, [1, 2]);
      addBeat(92.0, [0, 3]);
    } else {
      // High-energy Paris Aurora synthwave stair-runs & chord drops (bars 1..26)
      const stairUp = <(double, List<int>)>[
        (0.0, [0]),
        (0.5, [1]),
        (1.0, [2]),
        (1.5, [3]),
        (2.0, [2]),
        (2.5, [1]),
        (3.0, [0, 2]),
        (3.5, [3]),
      ];
      const stairDown = <(double, List<int>)>[
        (0.0, [3]),
        (0.5, [2]),
        (1.0, [1]),
        (1.5, [0]),
        (2.0, [1, 3]),
        (2.5, [2]),
        (3.0, [0]),
        (3.5, [1]),
      ];
      const dropBar = <(double, List<int>)>[
        (0.0, [0, 3]),
        (0.5, [1]),
        (1.0, [1, 2]),
        (1.5, [3]),
        (2.0, [0, 2]),
        (2.5, [1]),
        (3.0, [1, 3]),
        (3.5, [0]),
      ];
      for (var bar = 1; bar <= 25; bar++) {
        final base = bar * 4.0;
        final pat = switch (bar % 4) {
          1 => stairUp,
          2 => stairDown,
          3 => bar >= 13 ? dropBar : stairUp,
          _ => dropBar,
        };
        for (final (rel, lanes) in pat) {
          addBeat(base + rel, lanes);
        }
      }
      addBeat(104.0, [0, 3]);
      addBeat(105.0, [1, 2]);
      addBeat(106.0, [0, 3]);
      addBeat(108.0, [1, 2]);
    }

    out.sort((a, b) => a.timeSeconds.compareTo(b.timeSeconds));
    return out;
  }

  Map<String, dynamic> toJson() => {
        'selectedTrack': selectedTrackIndex,
        'speed': noteSpeedMultiplier,
        'records': {
          for (final e in records.entries) e.key: e.value.toJson(),
        },
      };

  void loadFromJson(Map<String, dynamic> json) {
    final idx = (json['selectedTrack'] as num?)?.toInt() ?? 0;
    selectTrack(idx);
    final sp = (json['speed'] as num?)?.toDouble();
    if (sp != null && (sp == 1.0 || sp == 1.3 || sp == 1.6)) {
      noteSpeedMultiplier = sp;
    }
    final rawRecs = json['records'];
    if (rawRecs is Map) {
      records.clear();
      rawRecs.forEach((k, v) {
        if (k is String && v is Map) {
          records[k] = TrackRecord.fromJson(Map<String, dynamic>.from(v));
        }
      });
    }
  }
}
