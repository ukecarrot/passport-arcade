import 'dart:math' as math;

class MetroCell {
  const MetroCell(this.r, this.c);

  final int r;
  final int c;

  bool isAdjacentTo(MetroCell other) =>
      (r - other.r).abs() + (c - other.c).abs() == 1;

  @override
  bool operator ==(Object other) =>
      other is MetroCell && other.r == r && other.c == c;

  @override
  int get hashCode => r * 31 + c;

  @override
  String toString() => '($r,$c)';
}

class MetroLineSpec {
  const MetroLineSpec({
    required this.lineId,
    required this.label,
    required this.colorValue,
    required this.solutionPath,
  });

  final int lineId;
  final String label;
  final int colorValue;
  final List<MetroCell> solutionPath;

  MetroCell get start => solutionPath.first;
  MetroCell get end => solutionPath.last;
}

class MetroStage {
  const MetroStage({
    required this.index,
    required this.cityKorean,
    required this.cityCode,
    required this.gridSize,
    required this.lines,
  });

  final int index;
  final String cityKorean;
  final String cityCode;
  final int gridSize;
  final List<MetroLineSpec> lines;
}

/// Pure Dart engine for Metro Link (Flow-style subway network puzzle).
///
/// Includes 12 handcrafted/verified world-city stages (5x5 -> 7x7) whose
/// solution paths partition 100% of every grid cleanly, plus offline progress
/// serialization.
class MetroLinkEngine {
  MetroLinkEngine() {
    loadStage(0);
  }

  static const List<int> lineColors = [
    0xFFF06449, // Line 1 Coral
    0xFF2EC4B6, // Line 2 Teal
    0xFFF2B84B, // Line 3 Gold
    0xFF38BDF8, // Line 4 Sky
    0xFFA78BFA, // Line 5 Violet
    0xFF34D399, // Line 6 Emerald
    0xFFFB7185, // Line 7 Rose
  ];

  /// 12 verified full-coverage world city metro stages built from compact
  /// grid-solution maps (every cell belongs to exactly 1 orthogonally traced line).
  static final List<MetroStage> stages = _buildAllStages();

  static List<MetroStage> _buildAllStages() {
    // Each entry specifies (city, code, gridSize, list of paths as compact (r,c) lists).
    final rawDefs = <(String, String, int, List<List<(int, int)>>)>[
      (
        '서울',
        'SEL',
        5,
        [
          [(0, 4), (0, 3), (0, 2), (0, 1), (0, 0), (1, 0), (1, 1)],
          [(1, 2), (1, 3), (1, 4), (2, 4), (2, 3)],
          [(4, 4), (3, 4), (3, 3), (4, 3), (4, 2), (4, 1)],
          [(4, 0), (3, 0), (2, 0), (2, 1), (2, 2), (3, 2), (3, 1)],
        ],
      ),
      (
        '부산',
        'PUS',
        5,
        [
          [(0, 0), (1, 0), (2, 0), (3, 0), (4, 0), (4, 1)],
          [(4, 2), (4, 3), (4, 4), (3, 4)],
          [(3, 3), (3, 2), (3, 1), (2, 1), (2, 2)],
          [(1, 1), (0, 1), (0, 2), (1, 2), (1, 3)],
          [(0, 3), (0, 4), (1, 4), (2, 4), (2, 3)],
        ],
      ),
      (
        '도쿄',
        'TYO',
        5,
        [
          [(0, 4), (0, 3), (0, 2), (0, 1), (0, 0), (1, 0)],
          [(4, 4), (3, 4), (2, 4), (1, 4), (1, 3)],
          [(2, 3), (3, 3), (4, 3), (4, 2), (4, 1)],
          [(4, 0), (3, 0), (2, 0), (2, 1)],
          [(3, 1), (3, 2), (2, 2), (1, 2), (1, 1)],
        ],
      ),
      (
        '오사카',
        'OSA',
        5,
        [
          [(4, 0), (4, 1), (4, 2), (4, 3), (4, 4), (3, 4)],
          [(3, 0), (2, 0), (1, 0), (0, 0), (0, 1)],
          [(2, 4), (1, 4), (0, 4), (0, 3), (0, 2)],
          [(1, 1), (1, 2), (1, 3), (2, 3), (3, 3), (3, 2)],
          [(2, 2), (2, 1), (3, 1)],
        ],
      ),
      (
        '싱가포르',
        'SIN',
        6,
        [
          [(5, 5), (4, 5), (3, 5), (2, 5), (1, 5), (0, 5), (0, 4), (0, 3)],
          [(5, 4), (5, 3), (5, 2), (5, 1), (5, 0), (4, 0), (3, 0), (2, 0)],
          [(0, 0), (1, 0), (1, 1), (0, 1), (0, 2)],
          [(4, 4), (4, 3), (4, 2), (4, 1), (3, 1), (2, 1), (2, 2), (3, 2)],
          [(1, 2), (1, 3), (1, 4), (2, 4), (3, 4), (3, 3), (2, 3)],
        ],
      ),
      (
        '타이베이',
        'TPE',
        6,
        [
          [(0, 5), (0, 4), (0, 3), (0, 2), (0, 1), (0, 0), (1, 0)],
          [(5, 0), (4, 0), (3, 0), (2, 0), (2, 1), (1, 1)],
          [(5, 5), (4, 5), (3, 5), (2, 5), (1, 5), (1, 4)],
          [(1, 2), (1, 3), (2, 3), (2, 2), (3, 2), (3, 1)],
          [(2, 4), (3, 4), (3, 3), (4, 3)],
          [(4, 4), (5, 4), (5, 3), (5, 2), (4, 2), (4, 1), (5, 1)],
        ],
      ),
      (
        '파리',
        'PAR',
        6,
        [
          [(5, 0), (4, 0), (3, 0), (2, 0), (1, 0), (0, 0), (0, 1)],
          [(0, 2), (0, 3), (0, 4), (0, 5), (1, 5)],
          [(1, 4), (1, 3), (1, 2), (1, 1), (2, 1), (2, 2), (2, 3)],
          [(3, 1), (4, 1), (5, 1), (5, 2), (4, 2)],
          [(3, 2), (3, 3), (4, 3), (5, 3), (5, 4), (5, 5), (4, 5)],
          [(4, 4), (3, 4), (2, 4), (2, 5), (3, 5)],
        ],
      ),
      (
        '런던',
        'LON',
        6,
        [
          [(5, 0), (5, 1), (5, 2), (5, 3), (5, 4), (5, 5), (4, 5)],
          [(3, 5), (2, 5), (1, 5), (0, 5), (0, 4), (1, 4)],
          [(4, 4), (4, 3), (4, 2), (4, 1), (4, 0), (3, 0), (3, 1)],
          [(0, 0), (0, 1), (0, 2), (0, 3), (1, 3)],
          [(3, 2), (3, 3), (3, 4), (2, 4)],
          [(2, 3), (2, 2), (1, 2), (1, 1), (2, 1), (2, 0), (1, 0)],
        ],
      ),
      (
        '취리히',
        'ZRH',
        6,
        [
          [(5, 5), (4, 5), (3, 5), (2, 5), (1, 5), (0, 5), (0, 4)],
          [(5, 0), (5, 1), (5, 2), (5, 3), (5, 4), (4, 4), (4, 3)],
          [(1, 4), (2, 4), (3, 4), (3, 3), (2, 3)],
          [(1, 3), (0, 3), (0, 2), (1, 2), (2, 2), (3, 2)],
          [(4, 2), (4, 1), (4, 0), (3, 0)],
          [(3, 1), (2, 1), (2, 0), (1, 0), (1, 1), (0, 1), (0, 0)],
        ],
      ),
      (
        '로마',
        'ROM',
        7,
        [
          [(0, 6), (1, 6), (2, 6), (3, 6), (4, 6), (5, 6), (6, 6), (6, 5)],
          [(5, 5), (4, 5), (3, 5), (2, 5), (1, 5), (0, 5), (0, 4), (1, 4)],
          [(2, 4), (3, 4), (4, 4), (5, 4), (6, 4), (6, 3), (6, 2), (6, 1), (6, 0)],
          [(5, 3), (4, 3), (3, 3), (2, 3), (1, 3), (0, 3), (0, 2), (1, 2)],
          [(0, 0), (0, 1), (1, 1), (1, 0), (2, 0), (2, 1), (2, 2)],
          [(3, 0), (3, 1), (3, 2), (4, 2), (5, 2), (5, 1), (5, 0), (4, 0), (4, 1)],
        ],
      ),
      (
        '뉴욕',
        'NYC',
        7,
        [
          [(6, 0), (6, 1), (6, 2), (6, 3), (6, 4), (6, 5), (6, 6), (5, 6)],
          [(4, 6), (3, 6), (2, 6), (1, 6), (0, 6), (0, 5), (1, 5)],
          [(0, 4), (1, 4), (2, 4), (2, 5), (3, 5), (3, 4), (4, 4), (4, 5)],
          [(5, 5), (5, 4), (5, 3), (4, 3), (3, 3), (2, 3), (1, 3)],
          [(0, 3), (0, 2), (0, 1), (0, 0), (1, 0), (2, 0)],
          [(3, 0), (4, 0), (5, 0), (5, 1), (5, 2), (4, 2)],
          [(4, 1), (3, 1), (3, 2), (2, 2), (1, 2), (1, 1), (2, 1)],
        ],
      ),
      (
        '시드니',
        'SYD',
        7,
        [
          [(0, 0), (0, 1), (0, 2), (0, 3), (0, 4), (0, 5), (0, 6), (1, 6)],
          [(6, 6), (5, 6), (4, 6), (3, 6), (2, 6), (2, 5)],
          [(1, 5), (1, 4), (2, 4), (2, 3), (1, 3), (1, 2)],
          [(1, 0), (1, 1), (2, 1), (2, 2), (3, 2), (3, 1)],
          [(2, 0), (3, 0), (4, 0), (5, 0), (6, 0), (6, 1), (6, 2)],
          [(3, 5), (4, 5), (5, 5), (6, 5), (6, 4), (6, 3), (5, 3), (5, 4), (4, 4)],
          [(3, 4), (3, 3), (4, 3), (4, 2), (4, 1), (5, 1), (5, 2)],
        ],
      ),
    ];

    final out = <MetroStage>[];
    for (var idx = 0; idx < rawDefs.length; idx++) {
      final (city, code, size, rawLines) = rawDefs[idx];
      final specs = <MetroLineSpec>[];
      for (var l = 0; l < rawLines.length; l++) {
        specs.add(
          MetroLineSpec(
            lineId: l + 1,
            label: '${l + 1}',
            colorValue: lineColors[l % lineColors.length],
            solutionPath: [
              for (final (r, c) in rawLines[l]) MetroCell(r, c),
            ],
          ),
        );
      }
      out.add(
        MetroStage(
          index: idx,
          cityKorean: city,
          cityCode: code,
          gridSize: size,
          lines: specs,
        ),
      );
    }
    return out;
  }

  int currentStageIndex = 0;
  late MetroStage stage;

  /// Active drawn paths keyed by `lineId`.
  final Map<int, List<MetroCell>> paths = {};
  int? activeDragLineId;

  int totalScore = 0;
  int movesThisStage = 0;
  bool stageCleared = false;
  bool lastClearWasPerfect = false;
  final Set<int> clearedStages = {};
  final Set<int> perfectStages = {};

  int get totalCells => stage.gridSize * stage.gridSize;

  int get filledCells {
    final occupied = <MetroCell>{};
    for (final line in stage.lines) {
      occupied.add(line.start);
      occupied.add(line.end);
    }
    for (final p in paths.values) {
      occupied.addAll(p);
    }
    return occupied.length;
  }

  int get connectedLineCount {
    var count = 0;
    for (final line in stage.lines) {
      if (isLineConnected(line.lineId)) count++;
    }
    return count;
  }

  bool isLineConnected(int lineId) {
    final spec = stage.lines.firstWhere((l) => l.lineId == lineId);
    final p = paths[lineId];
    if (p == null || p.length < 2) return false;
    return (p.first == spec.start && p.last == spec.end) ||
        (p.first == spec.end && p.last == spec.start);
  }

  int? stationLineAt(MetroCell cell) {
    for (final line in stage.lines) {
      if (line.start == cell || line.end == cell) return line.lineId;
    }
    return null;
  }

  int? pathOwnerAt(MetroCell cell) {
    for (final entry in paths.entries) {
      if (entry.value.contains(cell)) return entry.key;
    }
    return null;
  }

  void loadStage(int index) {
    currentStageIndex = index.clamp(0, stages.length - 1);
    stage = stages[currentStageIndex];
    paths.clear();
    activeDragLineId = null;
    movesThisStage = 0;
    stageCleared = false;
    lastClearWasPerfect = false;
  }

  void clearStageBoard() {
    paths.clear();
    activeDragLineId = null;
    movesThisStage = 0;
    stageCleared = false;
    lastClearWasPerfect = false;
  }

  /// Starts dragging from [cell]. Returns `true` if a valid line drag began.
  bool beginDrag(MetroCell cell) {
    if (stageCleared || !_inBounds(cell)) return false;

    final stationId = stationLineAt(cell);
    if (stationId != null) {
      activeDragLineId = stationId;
      paths[stationId] = [cell];
      movesThisStage++;
      return true;
    }

    final existingOwner = pathOwnerAt(cell);
    if (existingOwner != null) {
      final list = paths[existingOwner]!;
      final idx = list.indexOf(cell);
      if (idx >= 0) {
        paths[existingOwner] = list.sublist(0, idx + 1);
        activeDragLineId = existingOwner;
        return true;
      }
    }
    return false;
  }

  /// Extends the active drag path to [cell].
  /// Returns `(changed, lineJustCompleted, stageJustCleared)`.
  ({bool changed, bool lineCompleted, bool stageCompleted}) extendDrag(
    MetroCell cell,
  ) {
    final lineId = activeDragLineId;
    if (lineId == null || stageCleared || !_inBounds(cell)) {
      return (changed: false, lineCompleted: false, stageCompleted: false);
    }

    final current = paths[lineId];
    if (current == null || current.isEmpty) {
      return (changed: false, lineCompleted: false, stageCompleted: false);
    }

    if (current.last == cell) {
      return (changed: false, lineCompleted: false, stageCompleted: false);
    }

    // Backtrack if dragging onto an earlier cell in our own path
    final selfIdx = current.indexOf(cell);
    if (selfIdx >= 0) {
      paths[lineId] = current.sublist(0, selfIdx + 1);
      return (changed: true, lineCompleted: false, stageCompleted: false);
    }

    // Must be orthogonal step (support fast drags by stepping 1 cell if L1==1)
    if (!current.last.isAdjacentTo(cell)) {
      return (changed: false, lineCompleted: false, stageCompleted: false);
    }

    // Don't continue past already-reached target terminal
    final spec = stage.lines.firstWhere((l) => l.lineId == lineId);
    final otherTerminal = current.first == spec.start ? spec.end : spec.start;
    if (current.length > 1 && current.last == otherTerminal) {
      return (changed: false, lineCompleted: false, stageCompleted: false);
    }

    // Cannot enter another line's station terminal
    final stationAtCell = stationLineAt(cell);
    if (stationAtCell != null && stationAtCell != lineId) {
      return (changed: false, lineCompleted: false, stageCompleted: false);
    }

    // If crossing another line's pipe, cleanly truncate the other line before that cell
    final otherOwner = pathOwnerAt(cell);
    if (otherOwner != null && otherOwner != lineId) {
      final otherPath = paths[otherOwner]!;
      final cutIdx = otherPath.indexOf(cell);
      if (cutIdx <= 0) {
        paths.remove(otherOwner);
      } else {
        paths[otherOwner] = otherPath.sublist(0, cutIdx);
      }
    }

    current.add(cell);
    final lineDone = isLineConnected(lineId);
    final allDone = _checkStageClear();
    return (changed: true, lineCompleted: lineDone, stageCompleted: allDone);
  }

  void endDrag() {
    activeDragLineId = null;
  }

  /// Auto-completes one uncompleted line using the stage's verified solution.
  bool applyHint() {
    if (stageCleared) return false;
    for (final spec in stage.lines) {
      if (!isLineConnected(spec.lineId)) {
        // Clear any other lines intersecting this verified solution path
        final solSet = spec.solutionPath.toSet();
        for (final otherId in paths.keys.toList()) {
          if (otherId == spec.lineId) continue;
          if (paths[otherId]!.any(solSet.contains)) {
            paths.remove(otherId);
          }
        }
        paths[spec.lineId] = List<MetroCell>.from(spec.solutionPath);
        _checkStageClear();
        return true;
      }
    }
    return false;
  }

  bool _checkStageClear() {
    if (connectedLineCount < stage.lines.length) return false;
    stageCleared = true;
    final isPerfect = filledCells >= totalCells;
    lastClearWasPerfect = isPerfect;

    final firstTimeClear = clearedStages.add(stage.index);
    final firstTimePerfect = isPerfect && perfectStages.add(stage.index);

    if (firstTimeClear) {
      totalScore += 150 + stage.gridSize * 20;
    } else {
      totalScore += 40;
    }
    if (firstTimePerfect) {
      totalScore += 100;
    }
    return true;
  }

  bool _inBounds(MetroCell cell) =>
      cell.r >= 0 &&
      cell.r < stage.gridSize &&
      cell.c >= 0 &&
      cell.c < stage.gridSize;

  Map<String, dynamic> toJson() => {
        'stageIndex': currentStageIndex,
        'totalScore': totalScore,
        'cleared': clearedStages.toList()..sort(),
        'perfect': perfectStages.toList()..sort(),
      };

  void loadFromJson(Map<String, dynamic> json) {
    totalScore = (json['totalScore'] as num?)?.toInt() ?? 0;
    clearedStages
      ..clear()
      ..addAll(
        ((json['cleared'] as List<dynamic>?) ?? const [])
            .map((e) => (e as num).toInt()),
      );
    perfectStages
      ..clear()
      ..addAll(
        ((json['perfect'] as List<dynamic>?) ?? const [])
            .map((e) => (e as num).toInt()),
      );
    final savedStage = (json['stageIndex'] as num?)?.toInt() ?? 0;
    loadStage(math.min(savedStage, stages.length - 1));
  }
}
