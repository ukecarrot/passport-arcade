import 'dart:math' as math;

enum SudokuTier {
  economy('이코노미', 'EASY', 40, 120, 0xFF34D399),
  premium('프리미엄', 'NORMAL', 34, 180, 0xFF38BDF8),
  business('비즈니스', 'HARD', 29, 260, 0xFFF2B84B),
  firstClass('퍼스트클래스', 'EXPERT', 25, 360, 0xFFF06449);

  const SudokuTier(
    this.koreanName,
    this.englishLabel,
    this.targetGivens,
    this.clearPoints,
    this.colorValue,
  );

  final String koreanName;
  final String englishLabel;
  final int targetGivens;
  final int clearPoints;
  final int colorValue;
}

class SudokuPuzzleSpec {
  const SudokuPuzzleSpec({
    required this.stageIndex,
    required this.tier,
    required this.puzzle,
    required this.solution,
  });

  final int stageIndex; // 0..59
  final SudokuTier tier;
  final List<int> puzzle; // length 81, 0 = blank
  final List<int> solution; // length 81, 1..9
}

class _SudokuUndoEntry {
  _SudokuUndoEntry({
    required this.cellIndex,
    required this.prevValue,
    required this.prevNotesMask,
  });

  final int cellIndex;
  final int prevValue;
  final int prevNotesMask;
}

/// Pure Dart 60-stage Sudoku engine with deterministic symmetry generation,
/// fast bitmask MRV unique-solution verification, pencil notes, undo, and offline save.
class SkySudokuEngine {
  SkySudokuEngine() {
    loadStage(0);
  }

  static const int totalStages = 60;
  static const int maxMistakes = 3;

  static const List<int> _baseSolution = [
    5, 3, 4, 6, 7, 8, 9, 1, 2,
    6, 7, 2, 1, 9, 5, 3, 4, 8,
    1, 9, 8, 3, 4, 2, 5, 6, 7,
    8, 5, 9, 7, 6, 1, 4, 2, 3,
    4, 2, 6, 8, 5, 3, 7, 9, 1,
    7, 1, 3, 9, 2, 4, 8, 5, 6,
    9, 6, 1, 5, 3, 7, 2, 8, 4,
    2, 8, 7, 4, 1, 9, 6, 3, 5,
    3, 4, 5, 2, 8, 6, 1, 7, 9,
  ];

  static final Map<int, SudokuPuzzleSpec> _cache = {};

  static SudokuTier tierForStage(int stageIndex) {
    if (stageIndex < 15) return SudokuTier.economy;
    if (stageIndex < 30) return SudokuTier.premium;
    if (stageIndex < 45) return SudokuTier.business;
    return SudokuTier.firstClass;
  }

  /// Deterministically generates and caches a verified unique-solution 9x9 stage (`0..59`).
  static SudokuPuzzleSpec generateStage(int rawIndex) {
    final idx = rawIndex.clamp(0, totalStages - 1);
    final cached = _cache[idx];
    if (cached != null) return cached;

    final tier = tierForStage(idx);
    final rng = math.Random((idx + 1) * 7919 + 4219);

    // 1. Permute digits 1..9
    final digitMap = [1, 2, 3, 4, 5, 6, 7, 8, 9]..shuffle(rng);

    // 2. Permute row bands & rows within each band
    final rowBands = [0, 1, 2]..shuffle(rng);
    final rowOrder = <int>[];
    for (final b in rowBands) {
      final local = [0, 1, 2]..shuffle(rng);
      for (final r in local) {
        rowOrder.add(b * 3 + r);
      }
    }

    // 3. Permute col stacks & cols within each stack
    final colStacks = [0, 1, 2]..shuffle(rng);
    final colOrder = <int>[];
    for (final s in colStacks) {
      final local = [0, 1, 2]..shuffle(rng);
      for (final c in local) {
        colOrder.add(s * 3 + c);
      }
    }

    final transpose = rng.nextBool();
    final solution = List<int>.filled(81, 0);
    for (var r = 0; r < 9; r++) {
      for (var c = 0; c < 9; c++) {
        final sr = rowOrder[r];
        final sc = colOrder[c];
        final val = digitMap[_baseSolution[sr * 9 + sc] - 1];
        if (transpose) {
          solution[c * 9 + r] = val;
        } else {
          solution[r * 9 + c] = val;
        }
      }
    }

    // 4. Deterministically carve cells while strictly preserving unique solution
    final puzzle = List<int>.from(solution);
    final indices = List<int>.generate(81, (i) => i)..shuffle(rng);
    var givens = 81;

    for (final pos in indices) {
      if (givens <= tier.targetGivens) break;
      final backup = puzzle[pos];
      puzzle[pos] = 0;
      if (countSolutions(puzzle, limit: 2) == 1) {
        givens--;
      } else {
        puzzle[pos] = backup;
      }
    }

    final spec = SudokuPuzzleSpec(
      stageIndex: idx,
      tier: tier,
      puzzle: List.unmodifiable(puzzle),
      solution: List.unmodifiable(solution),
    );
    _cache[idx] = spec;
    return spec;
  }

  /// Fast bitmask MRV backtracking solver returning solution count up to [limit].
  static int countSolutions(List<int> grid, {int limit = 2}) {
    final rowMask = List<int>.filled(9, 0);
    final colMask = List<int>.filled(9, 0);
    final boxMask = List<int>.filled(9, 0);
    final empties = <int>[];

    for (var i = 0; i < 81; i++) {
      final v = grid[i];
      if (v == 0) {
        empties.add(i);
      } else {
        final r = i ~/ 9;
        final c = i % 9;
        final b = (r ~/ 3) * 3 + (c ~/ 3);
        final bit = 1 << v;
        if ((rowMask[r] & bit) != 0 ||
            (colMask[c] & bit) != 0 ||
            (boxMask[b] & bit) != 0) {
          return 0;
        }
        rowMask[r] |= bit;
        colMask[c] |= bit;
        boxMask[b] |= bit;
      }
    }

    var found = 0;

    void dfs(int depth) {
      if (found >= limit) return;
      if (depth == empties.length) {
        found++;
        return;
      }

      // MRV: pick empty cell with fewest valid candidate bits
      var bestIdx = depth;
      var bestCands = 0;
      var minCount = 10;
      for (var i = depth; i < empties.length; i++) {
        final cell = empties[i];
        final r = cell ~/ 9;
        final c = cell % 9;
        final b = (r ~/ 3) * 3 + (c ~/ 3);
        final used = rowMask[r] | colMask[c] | boxMask[b];
        final cands = (~used) & 0x3FE; // bits 1..9
        if (cands == 0) return;
        final cnt = _bitCount(cands);
        if (cnt < minCount) {
          minCount = cnt;
          bestIdx = i;
          bestCands = cands;
          if (cnt == 1) break;
        }
      }

      // Swap chosen cell to current depth
      final cell = empties[bestIdx];
      empties[bestIdx] = empties[depth];
      empties[depth] = cell;

      final r = cell ~/ 9;
      final c = cell % 9;
      final b = (r ~/ 3) * 3 + (c ~/ 3);

      var mask = bestCands;
      while (mask != 0 && found < limit) {
        final bit = mask & -mask;
        mask ^= bit;
        rowMask[r] |= bit;
        colMask[c] |= bit;
        boxMask[b] |= bit;
        dfs(depth + 1);
        rowMask[r] ^= bit;
        colMask[c] ^= bit;
        boxMask[b] ^= bit;
      }

      // Restore swap
      empties[depth] = empties[bestIdx];
      empties[bestIdx] = cell;
    }

    dfs(0);
    return found;
  }

  static int _bitCount(int x) {
    var v = x;
    var c = 0;
    while (v != 0) {
      v &= v - 1;
      c++;
    }
    return c;
  }

  // Active gameplay state
  int currentStageIndex = 0;
  late SudokuPuzzleSpec spec;
  late List<int> board;
  late List<int> notesMasks; // bitmask of bits 1..9 per cell
  final List<_SudokuUndoEntry> _undoStack = [];

  int? selectedCell;
  bool notesMode = false;
  int mistakes = 0;
  int hintsUsed = 0;
  int totalScore = 0;
  bool isStageCleared = false;
  bool isStageFailed = false;
  final Set<int> clearedStages = {};
  final Set<int> flawlessStages = {};

  bool isGiven(int index) => spec.puzzle[index] != 0;

  bool isCellWrong(int index) {
    final v = board[index];
    return v != 0 && v != spec.solution[index];
  }

  bool hasNote(int index, int digit) => (notesMasks[index] & (1 << digit)) != 0;

  int remainingCountForDigit(int digit) {
    var placed = 0;
    for (var i = 0; i < 81; i++) {
      if (board[i] == digit && board[i] == spec.solution[i]) placed++;
    }
    return math.max(0, 9 - placed);
  }

  bool get canUndo => _undoStack.isNotEmpty && !isStageCleared && !isStageFailed;

  void loadStage(int stageIndex) {
    currentStageIndex = stageIndex.clamp(0, totalStages - 1);
    spec = generateStage(currentStageIndex);
    board = List<int>.from(spec.puzzle);
    notesMasks = List<int>.filled(81, 0);
    _undoStack.clear();
    selectedCell = null;
    notesMode = false;
    mistakes = 0;
    hintsUsed = 0;
    isStageCleared = false;
    isStageFailed = false;
  }

  void selectCell(int index) {
    if (index < 0 || index >= 81) return;
    selectedCell = index;
  }

  /// Inputs [digit] (`1..9`) into [selectedCell].
  /// Returns `'note'`, `'correct'`, `'wrong'`, `'cleared'`, `'failed'`, or `'noop'`.
  String inputDigit(int digit) {
    final idx = selectedCell;
    if (idx == null ||
        isStageCleared ||
        isStageFailed ||
        isGiven(idx) ||
        digit < 1 ||
        digit > 9) {
      return 'noop';
    }

    if (notesMode) {
      if (board[idx] != 0) return 'noop';
      _undoStack.add(
        _SudokuUndoEntry(
          cellIndex: idx,
          prevValue: board[idx],
          prevNotesMask: notesMasks[idx],
        ),
      );
      notesMasks[idx] ^= (1 << digit);
      return 'note';
    }

    if (board[idx] == digit) return 'noop';

    _undoStack.add(
      _SudokuUndoEntry(
        cellIndex: idx,
        prevValue: board[idx],
        prevNotesMask: notesMasks[idx],
      ),
    );

    board[idx] = digit;
    notesMasks[idx] = 0;

    if (digit != spec.solution[idx]) {
      mistakes++;
      if (mistakes >= maxMistakes) {
        isStageFailed = true;
        return 'failed';
      }
      return 'wrong';
    }

    // Auto-prune matching candidate notes in same row, column, and 3x3 box
    _pruneNotesAround(idx, digit);

    if (_checkSolved()) {
      return 'cleared';
    }
    return 'correct';
  }

  bool eraseSelected() {
    final idx = selectedCell;
    if (idx == null || isStageCleared || isStageFailed || isGiven(idx)) {
      return false;
    }
    if (board[idx] == 0 && notesMasks[idx] == 0) return false;
    _undoStack.add(
      _SudokuUndoEntry(
        cellIndex: idx,
        prevValue: board[idx],
        prevNotesMask: notesMasks[idx],
      ),
    );
    board[idx] = 0;
    notesMasks[idx] = 0;
    return true;
  }

  bool undo() {
    if (!canUndo) return false;
    final entry = _undoStack.removeLast();
    board[entry.cellIndex] = entry.prevValue;
    notesMasks[entry.cellIndex] = entry.prevNotesMask;
    selectedCell = entry.cellIndex;
    return true;
  }

  /// Reveals the correct digit for the selected empty/wrong cell (or first empty cell).
  String applyHint() {
    if (isStageCleared || isStageFailed) return 'noop';
    int? target = selectedCell;
    if (target == null || board[target] == spec.solution[target]) {
      target = null;
      for (var i = 0; i < 81; i++) {
        if (board[i] != spec.solution[i]) {
          target = i;
          break;
        }
      }
    }
    if (target == null) return 'noop';

    selectedCell = target;
    final answer = spec.solution[target];
    board[target] = answer;
    notesMasks[target] = 0;
    hintsUsed++;
    _pruneNotesAround(target, answer);
    if (_checkSolved()) return 'cleared';
    return 'hint';
  }

  void _pruneNotesAround(int cellIndex, int digit) {
    final bit = ~(1 << digit);
    final r = cellIndex ~/ 9;
    final c = cellIndex % 9;
    final br = (r ~/ 3) * 3;
    final bc = (c ~/ 3) * 3;
    for (var k = 0; k < 9; k++) {
      notesMasks[r * 9 + k] &= bit;
      notesMasks[k * 9 + c] &= bit;
      notesMasks[(br + k ~/ 3) * 9 + (bc + k % 3)] &= bit;
    }
  }

  bool _checkSolved() {
    for (var i = 0; i < 81; i++) {
      if (board[i] != spec.solution[i]) return false;
    }
    isStageCleared = true;
    final firstTime = clearedStages.add(currentStageIndex);
    if (mistakes == 0) {
      flawlessStages.add(currentStageIndex);
    }
    final base = firstTime ? spec.tier.clearPoints : 40;
    final flawlessBonus = mistakes == 0 ? 50 : 0;
    totalScore += base + flawlessBonus;
    return true;
  }

  Map<String, dynamic> toJson() => {
        'stageIndex': currentStageIndex,
        'board': board,
        'notes': notesMasks,
        'mistakes': mistakes,
        'hintsUsed': hintsUsed,
        'totalScore': totalScore,
        'cleared': clearedStages.toList()..sort(),
        'flawless': flawlessStages.toList()..sort(),
      };

  void loadFromJson(Map<String, dynamic> json) {
    totalScore = (json['totalScore'] as num?)?.toInt() ?? 0;
    clearedStages
      ..clear()
      ..addAll(
        ((json['cleared'] as List<dynamic>?) ?? const [])
            .map((e) => (e as num).toInt()),
      );
    flawlessStages
      ..clear()
      ..addAll(
        ((json['flawless'] as List<dynamic>?) ?? const [])
            .map((e) => (e as num).toInt()),
      );
    final savedStage = (json['stageIndex'] as num?)?.toInt() ?? 0;
    loadStage(savedStage);

    final rawBoard = json['board'];
    final rawNotes = json['notes'];
    if (rawBoard is List && rawBoard.length == 81) {
      final parsed = rawBoard.map((e) => (e as num).toInt()).toList();
      // Only restore if still in progress (not already solved)
      var alreadySolved = true;
      for (var i = 0; i < 81; i++) {
        if (parsed[i] != spec.solution[i]) {
          alreadySolved = false;
          break;
        }
      }
      if (!alreadySolved) {
        board = parsed;
        if (rawNotes is List && rawNotes.length == 81) {
          notesMasks = rawNotes.map((e) => (e as num).toInt()).toList();
        }
        mistakes = (json['mistakes'] as num?)?.toInt() ?? 0;
        hintsUsed = (json['hintsUsed'] as num?)?.toInt() ?? 0;
        isStageFailed = mistakes >= maxMistakes;
      }
    }
  }
}
