import 'dart:math' as math;

import '../../hub/services/app_l10n.dart';
import 'picross_catalog.dart';

/// State of a single cell on the player's nonogram board.
enum PicrossCellMark {
  unknown(0),
  filled(1),
  crossed(2);

  const PicrossCellMark(this.code);
  final int code;

  static PicrossCellMark fromCode(int code) {
    return switch (code) {
      1 => PicrossCellMark.filled,
      2 => PicrossCellMark.crossed,
      _ => PicrossCellMark.unknown,
    };
  }
}

/// Selectable Pokemon-style 8-bit chiptune BGM tracks for Pocket Picross.
enum PicrossBgmTrack {
  town(
    id: 'town',
    label: '마을 BGM',
    assetPath: 'music/picross_town_bgm.wav',
  ),
  route(
    id: 'route',
    label: '모험 BGM',
    assetPath: 'music/picross_route_bgm.wav',
  ),
  off(
    id: 'off',
    label: 'BGM OFF',
    assetPath: null,
  );

  const PicrossBgmTrack({
    required this.id,
    required this.label,
    required this.assetPath,
  });

  final String id;
  final String label;
  final String? assetPath;

  String get localizedLabel {
    return switch (this) {
      PicrossBgmTrack.town => AppL10n.t('마을 BGM', 'Town BGM', 'Bayan BGM'),
      PicrossBgmTrack.route => AppL10n.t('모험 BGM', 'Route BGM', 'Biyahe BGM'),
      PicrossBgmTrack.off => 'BGM OFF',
    };
  }

  static PicrossBgmTrack fromId(String? id) {
    for (final t in values) {
      if (t.id == id) return t;
    }
    return PicrossBgmTrack.town;
  }

  PicrossBgmTrack get next {
    return switch (this) {
      PicrossBgmTrack.town => PicrossBgmTrack.route,
      PicrossBgmTrack.route => PicrossBgmTrack.off,
      PicrossBgmTrack.off => PicrossBgmTrack.town,
    };
  }
}

/// Core Nonogram (Picross) engine for Pocket Picross.
///
/// Supports:
/// - Exact run-length row & column clue calculation.
/// - Mistake-assisted fill mode (wrong fills auto-cross & notify player).
/// - Automatic crossing of completed rows & columns.
/// - Hint reveal, board reset, flawless bonus tracking, BGM track choice, and offline JSON save.
class PocketPicrossEngine {
  PocketPicrossEngine() {
    loadMonster(0);
  }

  static const int maxHearts = 5;

  int monsterIndex = 0;
  late PicrossMonster monster;
  late List<List<int>> rowClues;
  late List<List<int>> colClues;
  late List<PicrossCellMark> board;

  int mistakes = 0;
  int hintsUsed = 0;
  bool isSolved = false;
  bool isFailed = false;
  bool fillMode = true; // true = ■ fill, false = × cross
  PicrossBgmTrack bgmTrack = PicrossBgmTrack.town;

  int? lastHighlightRow;
  int? lastHighlightCol;

  final Set<int> caughtMonsters = <int>{};
  final Set<int> flawlessMonsters = <int>{};
  int totalScore = 0;

  void cycleBgmTrack() {
    bgmTrack = bgmTrack.next;
  }

  int get size => monster.size;
  int get remainingHearts => math.max(0, maxHearts - mistakes);

  int get filledCorrectCount {
    int count = 0;
    for (int i = 0; i < board.length; i++) {
      if (board[i] == PicrossCellMark.filled) count++;
    }
    return count;
  }

  int get totalTargetCells => monster.totalFilledCells;

  double get completionRatio {
    final total = totalTargetCells;
    if (total == 0) return 1.0;
    return (filledCorrectCount / total).clamp(0.0, 1.0);
  }

  /// Compute run-length clues for a boolean line; returns `[0]` if all false.
  static List<int> computeClues(List<bool> line) {
    final clues = <int>[];
    int run = 0;
    for (final cell in line) {
      if (cell) {
        run++;
      } else if (run > 0) {
        clues.add(run);
        run = 0;
      }
    }
    if (run > 0) clues.add(run);
    if (clues.isEmpty) clues.add(0);
    return clues;
  }

  void loadMonster(int index) {
    monsterIndex = index.clamp(0, PicrossCatalog.monsters.length - 1);
    monster = PicrossCatalog.monsters[monsterIndex];
    final n = monster.size;

    rowClues = List<List<int>>.generate(
      n,
      (r) => computeClues(
        List<bool>.generate(n, (c) => monster.isFilled(r, c)),
      ),
    );
    colClues = List<List<int>>.generate(
      n,
      (c) => computeClues(
        List<bool>.generate(n, (r) => monster.isFilled(r, c)),
      ),
    );

    board = List<PicrossCellMark>.filled(n * n, PicrossCellMark.unknown);
    mistakes = 0;
    hintsUsed = 0;
    isSolved = false;
    isFailed = false;
    lastHighlightRow = null;
    lastHighlightCol = null;
  }

  PicrossCellMark markAt(int row, int col) => board[row * size + col];

  bool isRowComplete(int row) {
    for (int c = 0; c < size; c++) {
      if (monster.isFilled(row, c) &&
          markAt(row, c) != PicrossCellMark.filled) {
        return false;
      }
    }
    return true;
  }

  bool isColComplete(int col) {
    for (int r = 0; r < size; r++) {
      if (monster.isFilled(r, col) &&
          markAt(r, col) != PicrossCellMark.filled) {
        return false;
      }
    }
    return true;
  }

  void _autoCrossCompletedLines(int row, int col) {
    if (isRowComplete(row)) {
      for (int c = 0; c < size; c++) {
        final idx = row * size + c;
        if (board[idx] == PicrossCellMark.unknown) {
          board[idx] = PicrossCellMark.crossed;
        }
      }
    }
    if (isColComplete(col)) {
      for (int r = 0; r < size; r++) {
        final idx = r * size + col;
        if (board[idx] == PicrossCellMark.unknown) {
          board[idx] = PicrossCellMark.crossed;
        }
      }
    }
  }

  bool _checkSolved() {
    for (int r = 0; r < size; r++) {
      for (int c = 0; c < size; c++) {
        if (monster.isFilled(r, c) &&
            markAt(r, c) != PicrossCellMark.filled) {
          return false;
        }
      }
    }
    return true;
  }

  void _completePuzzle() {
    isSolved = true;
    // Mark all remaining empty cells crossed for crisp finish.
    for (int r = 0; r < size; r++) {
      for (int c = 0; c < size; c++) {
        final idx = r * size + c;
        if (!monster.isFilled(r, c)) {
          board[idx] = PicrossCellMark.crossed;
        }
      }
    }
    final isFirstCatch = caughtMonsters.add(monsterIndex);
    final isFlawless = mistakes == 0 && hintsUsed == 0;
    if (isFlawless) {
      flawlessMonsters.add(monsterIndex);
    }
    final bonus = (isFlawless ? 250 : 0) + (isFirstCatch ? 150 : 0);
    final earned = math.max(
      100,
      monster.tier.baseScore + bonus - mistakes * 50 - hintsUsed * 40,
    );
    totalScore += earned;
  }

  /// Apply an action at `(row, col)`.
  ///
  /// [eraseCross] is used when a drag gesture starts on an existing `×` cell
  /// in cross mode so the player can smoothly erase crosses.
  ///
  /// Returns one of: `'noop'`, `'filled'`, `'line_complete'`, `'crossed'`,
  /// `'erased'`, `'mistake'`, `'failed'`, `'solved'`.
  String applyCell(
    int row,
    int col, {
    required bool asFill,
    bool eraseCross = false,
  }) {
    if (isSolved || isFailed) return 'noop';
    if (row < 0 || row >= size || col < 0 || col >= size) return 'noop';

    lastHighlightRow = row;
    lastHighlightCol = col;

    final idx = row * size + col;
    final current = board[idx];

    if (asFill) {
      if (current != PicrossCellMark.unknown) return 'noop';
      if (monster.isFilled(row, col)) {
        final rowWasDone = isRowComplete(row);
        final colWasDone = isColComplete(col);
        board[idx] = PicrossCellMark.filled;
        _autoCrossCompletedLines(row, col);
        if (_checkSolved()) {
          _completePuzzle();
          return 'solved';
        }
        final lineCompleted =
            (!rowWasDone && isRowComplete(row)) ||
            (!colWasDone && isColComplete(col));
        return lineCompleted ? 'line_complete' : 'filled';
      } else {
        // Wrong cell! Auto-mark as × so the player learns immediately.
        board[idx] = PicrossCellMark.crossed;
        mistakes++;
        if (mistakes >= maxHearts) {
          isFailed = true;
          return 'failed';
        }
        return 'mistake';
      }
    } else {
      if (current == PicrossCellMark.filled) return 'noop';
      if (eraseCross) {
        if (current == PicrossCellMark.crossed) {
          board[idx] = PicrossCellMark.unknown;
          return 'erased';
        }
        return 'noop';
      } else {
        if (current == PicrossCellMark.unknown) {
          board[idx] = PicrossCellMark.crossed;
          return 'crossed';
        }
        return 'noop';
      }
    }
  }

  /// Reveal one unrevealed filled cell (prefers the most nearly completed line).
  String applyHint() {
    if (isSolved || isFailed) return 'noop';

    int? bestRow;
    int? bestCol;
    int bestRemaining = 1 << 30;

    for (int r = 0; r < size; r++) {
      int rem = 0;
      int? firstCol;
      for (int c = 0; c < size; c++) {
        if (monster.isFilled(r, c) &&
            markAt(r, c) != PicrossCellMark.filled) {
          rem++;
          firstCol ??= c;
        }
      }
      if (rem > 0 && rem < bestRemaining && firstCol != null) {
        bestRemaining = rem;
        bestRow = r;
        bestCol = firstCol;
      }
    }

    if (bestRow == null || bestCol == null) return 'noop';

    hintsUsed++;
    lastHighlightRow = bestRow;
    lastHighlightCol = bestCol;
    board[bestRow * size + bestCol] = PicrossCellMark.filled;
    _autoCrossCompletedLines(bestRow, bestCol);

    if (_checkSolved()) {
      _completePuzzle();
      return 'solved';
    }
    return 'hint';
  }

  void restartCurrent() {
    loadMonster(monsterIndex);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'monsterIndex': monsterIndex,
    'board': board.map((m) => m.code).toList(growable: false),
    'mistakes': mistakes,
    'hintsUsed': hintsUsed,
    'isSolved': isSolved,
    'isFailed': isFailed,
    'fillMode': fillMode,
    'bgmTrack': bgmTrack.id,
    'caught': caughtMonsters.toList(growable: false),
    'flawless': flawlessMonsters.toList(growable: false),
    'totalScore': totalScore,
  };

  void loadFromJson(Map<String, dynamic> json) {
    final idx = (json['monsterIndex'] as num?)?.toInt() ?? 0;
    loadMonster(idx);

    final caught = json['caught'];
    if (caught is List) {
      caughtMonsters
        ..clear()
        ..addAll(caught.whereType<num>().map((e) => e.toInt()));
    }
    final flawless = json['flawless'];
    if (flawless is List) {
      flawlessMonsters
        ..clear()
        ..addAll(flawless.whereType<num>().map((e) => e.toInt()));
    }
    totalScore = (json['totalScore'] as num?)?.toInt() ?? 0;

    final savedBoard = json['board'];
    if (savedBoard is List && savedBoard.length == size * size) {
      board = savedBoard
          .map((e) => PicrossCellMark.fromCode((e as num).toInt()))
          .toList(growable: false);
    }
    mistakes = (json['mistakes'] as num?)?.toInt() ?? 0;
    hintsUsed = (json['hintsUsed'] as num?)?.toInt() ?? 0;
    isSolved = json['isSolved'] == true;
    isFailed = json['isFailed'] == true;
    fillMode = json['fillMode'] != false;
    bgmTrack = PicrossBgmTrack.fromId(json['bgmTrack'] as String?);
  }
}
