import 'dart:math' as math;

/// A travel-themed polyomino item that fits inside the 8x8 carry-on suitcase.
class TravelItemPiece {
  const TravelItemPiece({
    required this.typeId,
    required this.koreanName,
    required this.colorValue,
    required this.cells,
  });

  final int typeId;
  final String koreanName;
  final int colorValue;

  /// Relative `(row, col)` coordinates anchored at (0, 0).
  final List<(int r, int c)> cells;

  int get rows => cells.fold(0, (m, p) => math.max(m, p.$1 + 1));
  int get cols => cells.fold(0, (m, p) => math.max(m, p.$2 + 1));
}

class PackerPlacementResult {
  const PackerPlacementResult({
    required this.placed,
    this.pointsGained = 0,
    this.clearedRows = const [],
    this.clearedCols = const [],
    this.streak = 0,
    this.earnedReroll = false,
    this.isGameOver = false,
  });

  final bool placed;
  final int pointsGained;
  final List<int> clearedRows;
  final List<int> clearedCols;
  final int streak;
  final bool earnedReroll;
  final bool isGameOver;

  int get totalLinesCleared => clearedRows.length + clearedCols.length;
}

/// Pure Dart engine for Carry-On Packer (8x8 spatial travel luggage puzzle).
class CarryOnPackerEngine {
  CarryOnPackerEngine({int? seed}) : _rng = math.Random(seed) {
    reset();
  }

  static const int boardSize = 8;
  final math.Random _rng;

  static const List<TravelItemPiece> catalog = [
    TravelItemPiece(
      typeId: 1,
      koreanName: '여권',
      colorValue: 0xFFE5594B,
      cells: [(0, 0)],
    ),
    TravelItemPiece(
      typeId: 2,
      koreanName: '보조배터리',
      colorValue: 0xFF2EC4B6,
      cells: [(0, 0), (0, 1)],
    ),
    TravelItemPiece(
      typeId: 3,
      koreanName: '텀블러',
      colorValue: 0xFF38BDF8,
      cells: [(0, 0), (1, 0)],
    ),
    TravelItemPiece(
      typeId: 4,
      koreanName: '카메라',
      colorValue: 0xFFF2B84B,
      cells: [(0, 0), (0, 1), (1, 0), (1, 1)],
    ),
    TravelItemPiece(
      typeId: 5,
      koreanName: '삼각대',
      colorValue: 0xFFA78BFA,
      cells: [(0, 0), (0, 1), (0, 2)],
    ),
    TravelItemPiece(
      typeId: 6,
      koreanName: '우산',
      colorValue: 0xFF60A5FA,
      cells: [(0, 0), (1, 0), (2, 0)],
    ),
    TravelItemPiece(
      typeId: 7,
      koreanName: '목베개',
      colorValue: 0xFFFBBF24,
      cells: [(0, 0), (1, 0), (1, 1)],
    ),
    TravelItemPiece(
      typeId: 8,
      koreanName: '슬리퍼',
      colorValue: 0xFFFB7185,
      cells: [(0, 0), (0, 1), (1, 0)],
    ),
    TravelItemPiece(
      typeId: 9,
      koreanName: '헤드폰',
      colorValue: 0xFF34D399,
      cells: [(0, 0), (0, 1), (0, 2), (1, 1)],
    ),
    TravelItemPiece(
      typeId: 10,
      koreanName: '운동화',
      colorValue: 0xFFF97316,
      cells: [(0, 0), (1, 0), (2, 0), (2, 1)],
    ),
    TravelItemPiece(
      typeId: 11,
      koreanName: '여행 파우치',
      colorValue: 0xFF22D3EE,
      cells: [(0, 0), (0, 1), (0, 2), (0, 3)],
    ),
    TravelItemPiece(
      typeId: 12,
      koreanName: '어댑터',
      colorValue: 0xFFC084FC,
      cells: [(0, 0), (0, 1), (1, 1), (1, 2)],
    ),
    TravelItemPiece(
      typeId: 13,
      koreanName: '면세 박스',
      colorValue: 0xFFE879F9,
      cells: [(0, 0), (0, 1), (0, 2), (1, 0), (1, 1), (1, 2)],
    ),
    TravelItemPiece(
      typeId: 14,
      koreanName: '기념품함',
      colorValue: 0xFFF59E0B,
      cells: [(0, 0), (0, 1), (1, 0), (1, 1), (2, 0), (2, 1)],
    ),
  ];

  static TravelItemPiece pieceById(int typeId) {
    return catalog.firstWhere(
      (p) => p.typeId == typeId,
      orElse: () => catalog.first,
    );
  }

  /// 8x8 suitcase grid storing `0` (empty) or `piece.typeId`.
  late List<List<int>> board;

  /// Up to 3 active items in the tray; null means already placed this round.
  List<TravelItemPiece?> tray = [null, null, null];

  int score = 0;
  int linesClearedTotal = 0;
  int streak = 0;
  int maxMultiClear = 0;
  int rerollTokens = 1;
  int _nextRerollMilestone = 500;
  bool isGameOver = false;

  void reset() {
    board = List.generate(boardSize, (_) => List.filled(boardSize, 0));
    score = 0;
    linesClearedTotal = 0;
    streak = 0;
    maxMultiClear = 0;
    rerollTokens = 1;
    _nextRerollMilestone = 500;
    isGameOver = false;
    _refillTray();
  }

  bool canPlace(TravelItemPiece piece, int row, int col) {
    for (final (dr, dc) in piece.cells) {
      final r = row + dr;
      final c = col + dc;
      if (r < 0 || r >= boardSize || c < 0 || c >= boardSize) return false;
      if (board[r][c] != 0) return false;
    }
    return true;
  }

  bool canPlaceAnywhere(TravelItemPiece piece) {
    for (var r = 0; r < boardSize; r++) {
      for (var c = 0; c < boardSize; c++) {
        if (canPlace(piece, r, c)) return true;
      }
    }
    return false;
  }

  /// Previews which rows & columns would be completed if [piece] is placed at `(row, col)`.
  ({List<int> rows, List<int> cols}) previewClears(
    TravelItemPiece piece,
    int row,
    int col,
  ) {
    if (!canPlace(piece, row, col)) {
      return (rows: const [], cols: const []);
    }
    final placedCells = <(int, int)>{
      for (final (dr, dc) in piece.cells) (row + dr, col + dc),
    };
    final fullRows = <int>[];
    final fullCols = <int>[];

    for (var r = 0; r < boardSize; r++) {
      var full = true;
      for (var c = 0; c < boardSize; c++) {
        if (board[r][c] == 0 && !placedCells.contains((r, c))) {
          full = false;
          break;
        }
      }
      if (full) fullRows.add(r);
    }

    for (var c = 0; c < boardSize; c++) {
      var full = true;
      for (var r = 0; r < boardSize; r++) {
        if (board[r][c] == 0 && !placedCells.contains((r, c))) {
          full = false;
          break;
        }
      }
      if (full) fullCols.add(c);
    }

    return (rows: fullRows, cols: fullCols);
  }

  /// Places tray item at [trayIndex] onto `(row, col)` and resolves line clears.
  PackerPlacementResult placeFromTray(int trayIndex, int row, int col) {
    if (isGameOver || trayIndex < 0 || trayIndex >= tray.length) {
      return const PackerPlacementResult(placed: false);
    }
    final piece = tray[trayIndex];
    if (piece == null || !canPlace(piece, row, col)) {
      return const PackerPlacementResult(placed: false);
    }

    for (final (dr, dc) in piece.cells) {
      board[row + dr][col + dc] = piece.typeId;
    }
    tray[trayIndex] = null;

    // Detect completed rows & columns
    final clearedRows = <int>[];
    final clearedCols = <int>[];
    for (var r = 0; r < boardSize; r++) {
      if (board[r].every((v) => v != 0)) clearedRows.add(r);
    }
    for (var c = 0; c < boardSize; c++) {
      var full = true;
      for (var r = 0; r < boardSize; r++) {
        if (board[r][c] == 0) {
          full = false;
          break;
        }
      }
      if (full) clearedCols.add(c);
    }

    // Clear lines simultaneously
    for (final r in clearedRows) {
      for (var c = 0; c < boardSize; c++) {
        board[r][c] = 0;
      }
    }
    for (final c in clearedCols) {
      for (var r = 0; r < boardSize; r++) {
        board[r][c] = 0;
      }
    }

    final totalLines = clearedRows.length + clearedCols.length;
    var points = piece.cells.length * 10;
    if (totalLines > 0) {
      streak++;
      linesClearedTotal += totalLines;
      if (totalLines > maxMultiClear) maxMultiClear = totalLines;
      final baseLinePts = switch (totalLines) {
        1 => 100,
        2 => 280,
        3 => 520,
        _ => 900,
      };
      final streakMultiplier = 1.0 + (streak - 1) * 0.35;
      points += (baseLinePts * streakMultiplier).round();
    } else {
      streak = 0;
    }

    score += points;

    var earnedReroll = false;
    while (score >= _nextRerollMilestone) {
      _nextRerollMilestone += 500;
      if (rerollTokens < 3) {
        rerollTokens++;
        earnedReroll = true;
      }
    }

    // Refill tray if all 3 items placed
    if (tray.every((item) => item == null)) {
      _refillTray();
    }

    // Check deadlock (can any remaining piece fit?)
    isGameOver = !_hasAnyValidMove();

    return PackerPlacementResult(
      placed: true,
      pointsGained: points,
      clearedRows: clearedRows,
      clearedCols: clearedCols,
      streak: streak,
      earnedReroll: earnedReroll,
      isGameOver: isGameOver,
    );
  }

  /// Uses 1 Reroll Token to swap all remaining items in the tray.
  bool useRerollToken() {
    if (isGameOver || rerollTokens <= 0) return false;
    rerollTokens--;
    for (var i = 0; i < tray.length; i++) {
      if (tray[i] != null) {
        tray[i] = _pickRandomPiece(preferSmall: i == 0);
      }
    }
    isGameOver = !_hasAnyValidMove();
    return true;
  }

  bool _hasAnyValidMove() {
    for (final p in tray) {
      if (p != null && canPlaceAnywhere(p)) return true;
    }
    return false;
  }

  void _refillTray() {
    // Pick 3 pieces, ensuring at least 1 can fit on the board if possible.
    final next = <TravelItemPiece?>[
      _pickRandomPiece(),
      _pickRandomPiece(),
      _pickRandomPiece(),
    ];
    final anyFits = next.any((p) => p != null && canPlaceAnywhere(p));
    if (!anyFits) {
      final fittable = catalog.where(canPlaceAnywhere).toList();
      if (fittable.isNotEmpty) {
        next[0] = fittable[_rng.nextInt(fittable.length)];
      }
    }
    tray = next;
  }

  TravelItemPiece _pickRandomPiece({bool preferSmall = false}) {
    if (preferSmall) {
      final smalls = catalog.where((p) => p.cells.length <= 3).toList();
      return smalls[_rng.nextInt(smalls.length)];
    }
    // Slightly weight smaller/medium pieces early for smooth flow
    final roll = _rng.nextDouble();
    if (roll < 0.72) {
      final pool = catalog.where((p) => p.cells.length <= 4).toList();
      return pool[_rng.nextInt(pool.length)];
    }
    return catalog[_rng.nextInt(catalog.length)];
  }

  Map<String, dynamic> toJson() => {
        'board': board,
        'tray': tray.map((p) => p?.typeId).toList(),
        'score': score,
        'lines': linesClearedTotal,
        'streak': streak,
        'maxMultiClear': maxMultiClear,
        'rerollTokens': rerollTokens,
        'nextReroll': _nextRerollMilestone,
      };

  bool loadFromJson(Map<String, dynamic> json) {
    try {
      final rawBoard = json['board'] as List<dynamic>;
      if (rawBoard.length != boardSize) return false;
      final parsedBoard = <List<int>>[];
      for (final row in rawBoard) {
        final list = (row as List<dynamic>).map((e) => (e as num).toInt()).toList();
        if (list.length != boardSize) return false;
        parsedBoard.add(list);
      }
      final rawTray = json['tray'] as List<dynamic>;
      if (rawTray.length != 3) return false;
      final parsedTray = rawTray
          .map((e) => e == null ? null : pieceById((e as num).toInt()))
          .toList();

      board = parsedBoard;
      tray = parsedTray;
      score = (json['score'] as num?)?.toInt() ?? 0;
      linesClearedTotal = (json['lines'] as num?)?.toInt() ?? 0;
      streak = (json['streak'] as num?)?.toInt() ?? 0;
      maxMultiClear = (json['maxMultiClear'] as num?)?.toInt() ?? 0;
      rerollTokens = (json['rerollTokens'] as num?)?.toInt() ?? 1;
      _nextRerollMilestone = (json['nextReroll'] as num?)?.toInt() ?? 500;
      isGameOver = !_hasAnyValidMove();
      return !isGameOver;
    } catch (_) {
      return false;
    }
  }
}
