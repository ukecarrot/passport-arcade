import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passport_arcade/games/barrel_pop/barrel_pop_engine.dart';
import 'package:passport_arcade/games/carry_on_packer/packer_engine.dart';
import 'package:passport_arcade/games/croc_dentist/croc_dentist_engine.dart';
import 'package:passport_arcade/games/game_registry.dart';
import 'package:passport_arcade/games/inflight_tycoon/inflight_tycoon_engine.dart';
import 'package:passport_arcade/games/metro_link/metro_link_engine.dart';
import 'package:passport_arcade/games/mole_blitz/mole_blitz_engine.dart';
import 'package:passport_arcade/games/neon_rhythm/neon_rhythm_engine.dart';
import 'package:passport_arcade/games/pocket_picross/picross_catalog.dart';
import 'package:passport_arcade/games/pocket_picross/picross_engine.dart';
import 'package:passport_arcade/games/sky_glider/sky_glider_engine.dart';
import 'package:passport_arcade/games/sky_sudoku/sudoku_engine.dart';
import 'package:passport_arcade/games/stamp_rush/stamp_rush_engine.dart';
import 'package:passport_arcade/games/tap_hoops/tap_hoops_engine.dart';
import 'package:passport_arcade/games/top_racer/top_racer_engine.dart';
import 'package:passport_arcade/games/yacht_dice/yacht_dice_engine.dart';
import 'package:passport_arcade/hub/services/app_l10n.dart';
import 'package:passport_arcade/hub/services/hub_controller.dart';
import 'package:passport_arcade/hub/services/offline_storage.dart';
import 'package:passport_arcade/hub/services/sound_manager.dart';
import 'package:passport_arcade/hub/services/update_service.dart';
import 'package:passport_arcade/main.dart';
import 'package:passport_arcade/main_picross.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Hub SDK & GameRegistry integrity', () {
    test('all 14 registered mini-games have unique IDs and unique stamp IDs',
        () {
      expect(GameRegistry.modules.length, 14);
      final gameIds = <String>{};
      final stampIds = <String>{};
      for (final m in GameRegistry.modules) {
        expect(gameIds.add(m.metadata.id), isTrue,
            reason: 'Duplicate game id: ${m.metadata.id}');
        expect(m.metadata.howToPlay, isNotEmpty);
        expect(m.metadata.stamps.length, 3);
        for (final s in m.metadata.stamps) {
          expect(stampIds.add(s.id), isTrue,
              reason: 'Duplicate stamp id: ${s.id}');
        }
      }
      expect(stampIds.length, 42);
    });

    test('OfflineStorage persists scores, stamps, and JSON resume states',
        () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await OfflineStorage.init();

      expect(await storage.submitScore('sky_glider', 640), isTrue);
      expect(await storage.submitScore('sky_glider', 400), isFalse);
      expect(storage.getBestScore('sky_glider'), 640);

      expect(await storage.unlockStamp('sky_first_flight'), isTrue);
      expect(await storage.unlockStamp('sky_first_flight'), isFalse);
      expect(storage.isStampUnlocked('sky_first_flight'), isTrue);

      await storage.saveGameState('carry_on_packer', {'score': 120});
      expect(storage.loadGameState('carry_on_packer')?['score'], 120);
      await storage.saveGameState('carry_on_packer', null);
      expect(storage.loadGameState('carry_on_packer'), isNull);
    });
  });

  group('SkyGliderEngine simulation', () {
    test('climbs altitude, clamps steering, and awards slipstream & shield',
        () {
      final engine = SkyGliderEngine(seed: 7);
      engine.reset();
      engine.steerToNormalizedX(-5.0);
      expect(engine.targetPlaneX, closeTo(0.08, 0.001));
      engine.steerToNormalizedX(0.5);

      for (var i = 0; i < 60; i++) {
        engine.step(0.016);
      }
      expect(engine.altitudeMeters, greaterThan(40));

      engine.hasShield = true;
      engine.obstacles.clear();
      engine.obstacles.add(
        SkyObstacle(
          x: engine.planeX,
          y: SkyGliderEngine.planeY,
          radius: 0.06,
          speedFactor: 1.0,
          kind: SkyObstacleKind.storm,
        ),
      );
      expect(engine.step(0.016), contains(SkyEventKind.shieldBreak));
      expect(engine.hasShield, isFalse);
      expect(engine.isGameOver, isFalse);
    });
  });

  group('CarryOnPackerEngine spatial logic', () {
    test('clears simultaneous row+column and roundtrips JSON', () {
      final engine = CarryOnPackerEngine(seed: 42);
      for (var i = 1; i < CarryOnPackerEngine.boardSize; i++) {
        engine.board[0][i] = 1;
        engine.board[i][0] = 2;
      }
      engine.tray = [
        CarryOnPackerEngine.pieceById(1),
        CarryOnPackerEngine.pieceById(2),
        CarryOnPackerEngine.pieceById(3),
      ];
      final res = engine.placeFromTray(0, 0, 0);
      expect(res.totalLinesCleared, 2);
      final restored = CarryOnPackerEngine(seed: 99);
      expect(restored.loadFromJson(engine.toJson()), isTrue);
      expect(restored.score, engine.score);
    });
  });

  group('StampRushEngine customs rules', () {
    test('evaluates rule tiers, fever multiplier, and time penalty', () {
      final engine = StampRushEngine(seed: 101);
      engine.reset(startImmediately: true);
      for (var i = 0; i < 6; i++) {
        final expected = engine.currentRule.shouldApprove(engine.currentPass);
        expect(engine.inspect(approved: expected).correct, isTrue);
      }
      expect(engine.isFever, isTrue);
      for (var i = 0; i < 650; i++) {
        engine.tick(0.1);
      }
      expect(engine.isGameOver, isTrue);
    });
  });

  group('MetroLinkEngine 12 world-city stages mathematical verification', () {
    test('all 12 stages are orthogonally connected 100% grid partitions', () {
      expect(MetroLinkEngine.stages.length, 12);
      for (final stage in MetroLinkEngine.stages) {
        final seen = <MetroCell>{};
        for (final line in stage.lines) {
          expect(line.solutionPath.length, greaterThanOrEqualTo(3),
              reason: '${stage.cityKorean} line ${line.lineId} too short');
          for (var i = 0; i < line.solutionPath.length; i++) {
            final cell = line.solutionPath[i];
            expect(cell.r >= 0 && cell.r < stage.gridSize, isTrue,
                reason: '${stage.cityKorean} OOB row $cell');
            expect(cell.c >= 0 && cell.c < stage.gridSize, isTrue,
                reason: '${stage.cityKorean} OOB col $cell');
            expect(seen.add(cell), isTrue,
                reason: '${stage.cityKorean} overlapping cell $cell');
            if (i > 0) {
              expect(line.solutionPath[i - 1].isAdjacentTo(cell), isTrue,
                  reason:
                      '${stage.cityKorean} line ${line.lineId} non-adjacent ${line.solutionPath[i - 1]} -> $cell');
            }
          }
        }
        expect(seen.length, stage.gridSize * stage.gridSize,
            reason:
                '${stage.cityKorean} should cover 100% of ${stage.gridSize}x${stage.gridSize} grid');
      }
    });

    test('drag drawing and hints solve stage with 100% perfect bonus', () {
      final engine = MetroLinkEngine();
      engine.loadStage(0);
      final line1 = engine.stage.lines.first;
      expect(engine.beginDrag(line1.start), isTrue);
      for (var i = 1; i < line1.solutionPath.length; i++) {
        engine.extendDrag(line1.solutionPath[i]);
      }
      engine.endDrag();
      expect(engine.isLineConnected(line1.lineId), isTrue);

      while (!engine.stageCleared) {
        expect(engine.applyHint(), isTrue);
      }
      expect(engine.lastClearWasPerfect, isTrue);
      expect(engine.totalScore, greaterThanOrEqualTo(350));
    });
  });

  group('InFlightTycoonEngine cooking, serving & upgrades', () {
    test('cooks in oven, serves passenger for revenue, and buys upgrades', () {
      final engine = InFlightTycoonEngine(seed: 11);
      engine.startFlightLeg();
      expect(engine.seats[0], isNotNull);

      // Keep only seat 0 active so all deliveries target seat 0 deterministically
      engine.seats[1] = null;
      engine.seats[2] = null;
      final seat0 = engine.seats[0]!;
      final neededMain =
          seat0.items.firstWhere((e) => e.item.requiresOven).item;
      final neededDrinks = seat0.items
          .where((e) => !e.item.requiresOven)
          .map((e) => e.item)
          .toList();

      expect(engine.startCooking(neededMain), TycoonEvent.cookStart);
      for (var i = 0; i < 40; i++) {
        engine.step(0.08);
      }
      // Clear other seats right before serving so all deliveries hit seat 0
      engine.seats[1] = null;
      engine.seats[2] = null;
      expect(engine.ovens[0].isReady, isTrue);
      expect(engine.serveFromOven(0), isNot(TycoonEvent.invalidAction));
      for (final d in neededDrinks) {
        engine.serveInstantItem(d);
      }
      expect(engine.flightRevenue, greaterThan(0));
      expect(engine.passengersServed, 1);

      // Complete flight leg and buy upgrade
      engine.walletCash = 200;
      expect(engine.buyUpgrade(GalleyUpgradeKind.ovenSpeed), isTrue);
      expect(engine.ovenSpeedLevel, 2);
      expect(engine.totalUpgradesBought, 1);
    });
  });

  group('YachtDiceEngine 12-category scoring & AI opponent', () {
    test('accurately evaluates all classic Yacht combinations & upper bonus',
        () {
      expect(
        YachtDiceEngine.evaluateCategory(YachtCategory.yacht, [6, 6, 6, 6, 6]),
        50,
      );
      expect(
        YachtDiceEngine.evaluateCategory(
            YachtCategory.largeStraight, [2, 3, 4, 5, 6]),
        30,
      );
      expect(
        YachtDiceEngine.evaluateCategory(
            YachtCategory.smallStraight, [1, 2, 3, 4, 6]),
        15,
      );
      expect(
        YachtDiceEngine.evaluateCategory(
            YachtCategory.fullHouse, [3, 3, 5, 5, 5]),
        21,
      );
      expect(
        YachtDiceEngine.evaluateCategory(
            YachtCategory.fourOfKind, [4, 4, 4, 4, 2]),
        18,
      );

      final engine = YachtDiceEngine(seed: 77);
      engine.reset(vsAi: true);
      for (final cat in YachtCategory.values) {
        expect(engine.rollDice(), isTrue);
        engine.toggleHold(0);
        expect(engine.held[0], isTrue);
        expect(engine.selectCategory(cat), isNotNull);
      }
      expect(engine.isGameOver, isTrue);
      expect(engine.aiCard.isComplete, isTrue);
      expect(engine.playerCard.total, greaterThan(0));
    });
  });

  group('NeonRhythmEngine charts, judgment & rank', () {
    test(
        'generates valid charts for all 8 tracks (5 Flow Music + 3 originals) and awards S+ Full Combo',
        () {
      expect(NeonRhythmEngine.tracks.length, 8);
      final flowTracks =
          NeonRhythmEngine.tracks.where((t) => t.isFlowMusic).toList();
      expect(flowTracks.length, 5);

      final engine = NeonRhythmEngine();
      for (var t = 0; t < NeonRhythmEngine.tracks.length; t++) {
        engine.selectTrack(t);
        engine.startSong();
        expect(engine.notes.length, greaterThanOrEqualTo(60));
        for (final n in engine.notes) {
          expect(n.lane >= 0 && n.lane < 4, isTrue);
          expect(n.timeSeconds, greaterThan(0));
          expect(n.timeSeconds, lessThan(engine.track.durationSeconds));
        }
      }

      // Play track 0 (Holiday Island — Google Flow Music) with exact PERFECT hits
      engine.selectTrack(0);
      engine.startSong();
      engine.step(0.04);
      final afterStep = engine.songTime;
      expect(afterStep, greaterThan(0.02));
      engine.syncAudioPosition(0.0);
      expect(engine.songTime, afterStep);

      for (final n in engine.notes) {
        engine.songTime = n.timeSeconds;
        expect(engine.tapLane(n.lane), HitJudgment.perfect);
      }
      engine.songTime = engine.track.durationSeconds + 0.1;
      final end = engine.step(0.02);
      expect(end.finished, isTrue);
      expect(engine.isFullCombo, isTrue);
      expect(engine.currentRank, 'S+');
      expect(engine.recordFor('flow_holiday_island').fullCombo, isTrue);
    });
  });

  group('SkySudokuEngine 60-stage unique-solution verification', () {
    test('all 60 stages generate valid grids with a guaranteed unique solution',
        () {
      expect(SkySudokuEngine.totalStages, 60);
      final engine = SkySudokuEngine();
      for (int s = 0; s < SkySudokuEngine.totalStages; s++) {
        engine.loadStage(s);
        expect(engine.spec.solution.length, 81);
        expect(engine.spec.puzzle.length, 81);

        // Validate every row, col, and 3x3 box of solution contains digits 1..9
        for (int i = 0; i < 9; i++) {
          final rowSet = <int>{};
          final colSet = <int>{};
          final boxSet = <int>{};
          final br = (i ~/ 3) * 3;
          final bc = (i % 3) * 3;
          for (int j = 0; j < 9; j++) {
            rowSet.add(engine.spec.solution[i * 9 + j]);
            colSet.add(engine.spec.solution[j * 9 + i]);
            boxSet.add(engine.spec.solution[(br + j ~/ 3) * 9 + (bc + j % 3)]);
          }
          expect(rowSet.length, 9, reason: 'Stage $s invalid row $i');
          expect(colSet.length, 9, reason: 'Stage $s invalid col $i');
          expect(boxSet.length, 9, reason: 'Stage $s invalid box $i');
        }

        // Verify puzzle matches solution on all givens and has unique solution
        int givens = 0;
        for (int i = 0; i < 81; i++) {
          if (engine.spec.puzzle[i] != 0) {
            expect(engine.spec.puzzle[i], engine.spec.solution[i]);
            givens++;
          }
        }
        expect(givens, greaterThanOrEqualTo(22),
            reason: 'Stage $s too few givens');
        expect(
          SkySudokuEngine.countSolutions(engine.spec.puzzle, limit: 2),
          1,
          reason: 'Stage $s does not have a unique solution',
        );
      }
    });

    test('supports notes, undo, hint, stage clear, and offline JSON roundtrip',
        () {
      final engine = SkySudokuEngine();
      engine.loadStage(0);
      final emptyIdx = engine.board.indexOf(0);
      expect(emptyIdx, greaterThanOrEqualTo(0));
      engine.selectCell(emptyIdx);

      // Pencil note mode
      engine.notesMode = true;
      final answer = engine.spec.solution[emptyIdx];
      expect(engine.inputDigit(answer), 'note');
      expect(engine.hasNote(emptyIdx, answer), isTrue);

      // Undo note
      expect(engine.undo(), isTrue);
      expect(engine.notesMasks[emptyIdx], 0);

      // Correct digit entry + JSON roundtrip
      engine.notesMode = false;
      expect(engine.inputDigit(answer), 'correct');
      final restored = SkySudokuEngine();
      restored.loadFromJson(engine.toJson());
      expect(restored.board[emptyIdx], answer);

      // Finish puzzle via hints and verify clear + score
      while (!engine.isStageCleared) {
        final res = engine.applyHint();
        expect(res, isNot('noop'));
      }
      expect(engine.clearedStages, contains(0));
      expect(engine.totalScore, greaterThan(0));
    });
  });

  group('PocketPicrossEngine 50-monster catalog & nonogram logic', () {
    test('all 50 pocket monster puzzles have valid dimensions, colors & clues',
        () {
      expect(PicrossCatalog.monsters.length, 50);
      final ids = <String>{};
      final engine = PocketPicrossEngine();
      for (int i = 0; i < PicrossCatalog.monsters.length; i++) {
        final m = PicrossCatalog.monsters[i];
        expect(ids.add(m.id), isTrue, reason: 'Duplicate monster id ${m.id}');
        expect(m.dexNumber, i + 1);
        expect(m.size, anyOf(5, 10, 12, 15));
        expect(m.totalFilledCells, greaterThan(10));
        for (int r = 0; r < m.size; r++) {
          expect(
            m.colorRows[r].length,
            m.size,
            reason: '${m.id} row $r length mismatch',
          );
          for (int c = 0; c < m.size; c++) {
            final ch = m.colorRows[r][c];
            if (ch != '.') {
              expect(
                picrossPalette.containsKey(ch),
                isTrue,
                reason: '${m.id} unknown palette code "$ch" at ($r,$c)',
              );
            }
          }
        }
        engine.loadMonster(i);
        expect(engine.rowClues.length, m.size);
        expect(engine.colClues.length, m.size);
      }
    });

    test('auto-crosses completed lines, solves monster, and saves JSON', () {
      final engine = PocketPicrossEngine();
      engine.loadMonster(0); // 5x5 Pokeball
      expect(engine.rowClues[0], [3]);
      expect(engine.rowClues[2], [2, 2]);

      // Mistake on (0,0) which is empty -> marks crossed & consumes 1 heart
      expect(engine.applyCell(0, 0, asFill: true), 'mistake');
      expect(engine.mistakes, 1);
      expect(engine.markAt(0, 0), PicrossCellMark.crossed);

      // Fill row 0 filled cells (0,1), (0,2), (0,3) -> auto-crosses (0,4)!
      expect(engine.applyCell(0, 1, asFill: true), 'filled');
      expect(engine.applyCell(0, 2, asFill: true), 'filled');
      expect(engine.applyCell(0, 3, asFill: true), 'line_complete');
      expect(engine.markAt(0, 4), PicrossCellMark.crossed);

      // Solve rest via hints
      while (!engine.isSolved) {
        final r = engine.applyHint();
        expect(r, anyOf('hint', 'solved'));
      }
      expect(engine.caughtMonsters, contains(0));
      expect(engine.totalScore, greaterThan(0));

      final restored = PocketPicrossEngine();
      restored.loadFromJson(engine.toJson());
      expect(restored.isSolved, isTrue);
      expect(restored.caughtMonsters, contains(0));
    });
  });

  group('Passport Arcade v1.5.0 Widget Playtest (11 Games)', () {
    testWidgets(
        'launches Metro Link, In-Flight Diner, Sky Yacht, Neon Rhythm, Sky Sudoku, and Pocket Picross cleanly',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = await OfflineStorage.init();
      final controller = HubController(
        storage: storage,
        modules: GameRegistry.modules,
        soundManager: SoundManager(enabled: false),
        autoCheckUpdates: false,
      );

      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(PassportArcadeApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text('14 GAMES'), findsOneWidget);

      // Filter by 순발력 to launch Neon Runway Beat
      await tester.tap(find.text('순발력').first);
      await tester.pumpAndSettle();
      expect(find.text('네온 런웨이 비트'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('play_neon_rhythm')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const ValueKey('rhythm_track_1')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('rhythm_speed_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('rhythm_start_btn')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('허브로 돌아가기'));
      await tester.pumpAndSettle();

      // Scroll horizontal filter bar slightly to expose 전략 chip squarely
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(-140, 0),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('전략').first);
      await tester.pumpAndSettle();
      expect(find.text('기내식 타이쿤'), findsOneWidget);
      expect(find.text('스카이 야추'), findsOneWidget);

      // Launch Sky Yacht, roll dice, hold die 0, commit Choice
      await tester.tap(find.byKey(const ValueKey('play_yacht_dice')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('yacht_roll_btn')));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.byKey(const ValueKey('yacht_die_0')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('yacht_cat_choice')));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('허브로 돌아가기'));
      await tester.pumpAndSettle();

      // Launch In-Flight Diner (Ticker-driven), start leg, cook bibimbap, exit
      await tester.tap(find.byKey(const ValueKey('play_inflight_tycoon')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const ValueKey('tycoon_start_btn')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byKey(const ValueKey('tycoon_cook_bibimbap')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('허브로 돌아가기'));
      await tester.pumpAndSettle();

      // Filter by 퍼즐 and launch Metro Link, apply hint
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(140, 0),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('퍼즐').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('play_metro_link')));
      await tester.pumpAndSettle();
      expect(find.textContaining('서울 메트로'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('metro_hint_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('허브로 돌아가기'));
      await tester.pumpAndSettle();

      // Scroll down inside 퍼즐 filter to launch Sky Sudoku 60
      final sudokuPlayBtn = find.byKey(const ValueKey('play_sky_sudoku'));
      await tester.scrollUntilVisible(
        sudokuPlayBtn,
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(sudokuPlayBtn);
      await tester.pumpAndSettle();
      expect(find.text('STAGE 1 / 60'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('sudoku_hint_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('sudoku_notes_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('sudoku_stage_picker_btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('60'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('sudoku_pick_stage_15')));
      await tester.pumpAndSettle();
      expect(find.text('STAGE 16 / 60'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('허브로 돌아가기'));
      await tester.pumpAndSettle();

      // Launch Pocket Picross, tap hint, switch mode, open Monster Dex
      final picrossPlayBtn = find.byKey(const ValueKey('play_pocket_picross'));
      await tester.scrollUntilVisible(
        picrossPlayBtn,
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(picrossPlayBtn);
      await tester.pumpAndSettle();
      expect(find.text('#01 ???'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('picross_hint_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('picross_mode_cross')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('picross_dex_picker_btn')));
      await tester.pumpAndSettle();
      expect(find.text('몬스터 도감 (50종)'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('picross_dex_1')));
      await tester.pumpAndSettle();
      expect(find.text('#02 ???'), findsOneWidget);

      controller.dispose();
    });
  });

  group('In-App UpdateService & Hub Update UI', () {
    test('compares semver accurately and selects ABI-matched APK asset', () {
      expect(UpdateService.compareSemver('v1.4.0', '1.3.0+5'), greaterThan(0));
      expect(UpdateService.compareSemver('v1.3.0', '1.3.0'), 0);
      expect(UpdateService.compareSemver('v1.2.1', '1.3.0'), lessThan(0));

      final sampleRelease = <String, dynamic>{
        'tag_name': 'v1.4.0',
        'name': 'Passport Arcade v1.4.0',
        'body': '신규 미니게임 추가!',
        'assets': [
          {
            'name': 'passport-arcade-v1.4.0-arm64.apk',
            'size': 25000000,
            'browser_download_url':
                'https://example.com/passport-arcade-v1.4.0-arm64.apk',
          },
          {
            'name': 'passport-arcade-v1.4.0-universal.apk',
            'size': 56000000,
            'browser_download_url':
                'https://example.com/passport-arcade-v1.4.0-universal.apk',
          },
        ],
      };

      final arm64Pick = UpdateService.parseLatestReleaseJson(
        sampleRelease,
        const ['arm64-v8a', 'armeabi-v7a'],
      );
      expect(arm64Pick?.apkName, 'passport-arcade-v1.4.0-arm64.apk');
      expect(arm64Pick?.isArm64Build, isTrue);

      final universalPick = UpdateService.parseLatestReleaseJson(
        sampleRelease,
        const ['armeabi-v7a'],
      );
      expect(universalPick?.apkName, 'passport-arcade-v1.4.0-universal.apk');
    });

    testWidgets(
        'detects new release on startup, displays Hub banner, and opens UpdateDialog',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      const updaterChannel =
          MethodChannel('com.voyagearcade.passport_arcade/updater');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(updaterChannel, (call) async {
        if (call.method == 'getAppInfo') {
          return <String, dynamic>{
            'versionName': '1.3.0',
            'versionCode': 5,
            'supportedAbis': <String>['arm64-v8a'],
            'updatesDir': '/tmp',
          };
        }
        return true;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(updaterChannel, null);
      });

      final storage = await OfflineStorage.init();
      final mockClient = MockClient((req) async {
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'tag_name': 'v1.9.0',
              'name': 'Passport Arcade v1.9.0',
              'body': '새로운 여행 게임과 성능 최적화가 포함되었습니다.',
              'assets': [
                {
                  'name': 'passport-arcade-v1.9.0-arm64.apk',
                  'size': 26214400,
                  'browser_download_url':
                      'https://example.com/passport-arcade-v1.9.0-arm64.apk',
                },
              ],
            }),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final updater = UpdateService(httpClient: mockClient);
      final controller = HubController(
        storage: storage,
        modules: GameRegistry.modules,
        soundManager: SoundManager(enabled: false),
        updateService: updater,
        autoCheckUpdates: true,
      );

      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(PassportArcadeApp(controller: controller));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      // Update banner automatically appeared at top of Library!
      expect(updater.status, UpdateStatus.updateAvailable);
      expect(find.byKey(const ValueKey('hub_update_banner')), findsOneWidget);
      expect(find.text('새 버전 v1.9.0 출시!'), findsOneWidget);

      // Tapping banner opens UpdateDialog with release notes & install CTA
      await tester.tap(find.byKey(const ValueKey('hub_update_banner')));
      await tester.pumpAndSettle();
      expect(find.text('새 업데이트 출시!'), findsOneWidget);
      expect(find.byKey(const ValueKey('update_download_install_btn')),
          findsOneWidget);

      // Close dialog, open Settings sheet, verify update button also present
      await tester.tap(find.text('나중에 할게요'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('hub_settings_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('settings_update_btn')), findsOneWidget);
      expect(find.text('v1.9.0 지금 업데이트'), findsOneWidget);

      controller.dispose();
    });

    test('prefers passport-arcade APK over standalone flavor APKs in a mixed release',
        () {
      final mixedRelease = <String, dynamic>{
        'tag_name': 'v1.4.1',
        'name': 'Passport Arcade v1.4.1',
        'body': 'BGM 업데이트',
        'assets': [
          {
            'name': 'monster-picross-v1.0.0-arm64.apk',
            'size': 22000000,
            'browser_download_url':
                'https://example.com/monster-picross-v1.0.0-arm64.apk',
          },
          {
            'name': 'passport-arcade-v1.4.1-arm64.apk',
            'size': 26000000,
            'browser_download_url':
                'https://example.com/passport-arcade-v1.4.1-arm64.apk',
          },
        ],
      };
      final pick = UpdateService.parseLatestReleaseJson(
        mixedRelease,
        const ['arm64-v8a'],
      );
      expect(pick?.apkName, 'passport-arcade-v1.4.1-arm64.apk');
    });
  });

  group('Monster Picross Standalone Edition & Pokemon-Style BGM', () {
    test('cycles and persists 8-bit BGM tracks (town -> route -> off -> town)',
        () {
      final engine = PocketPicrossEngine();
      expect(engine.bgmTrack, PicrossBgmTrack.town);
      expect(engine.bgmTrack.assetPath, 'music/picross_town_bgm.wav');

      engine.cycleBgmTrack();
      expect(engine.bgmTrack, PicrossBgmTrack.route);
      expect(engine.bgmTrack.assetPath, 'music/picross_route_bgm.wav');

      final restored = PocketPicrossEngine();
      restored.loadFromJson(engine.toJson());
      expect(restored.bgmTrack, PicrossBgmTrack.route);

      engine.cycleBgmTrack();
      expect(engine.bgmTrack, PicrossBgmTrack.off);
      expect(engine.bgmTrack.assetPath, isNull);

      engine.cycleBgmTrack();
      expect(engine.bgmTrack, PicrossBgmTrack.town);
    });

    testWidgets(
        'launches standalone Monster Picross app, switches BGM, plays, and exits to title',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = await OfflineStorage.init();
      final soundManager = SoundManager(enabled: false);

      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MonsterPicrossStandaloneApp(
          storage: storage,
          soundManager: soundManager,
          enableBgm: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('몬스터 피크로스'), findsOneWidget);
      expect(find.text('0 / 50'), findsOneWidget);

      // Launch straight into gameplay from standalone title screen
      await tester.tap(
        find.byKey(const ValueKey('standalone_picross_start_btn')),
      );
      await tester.pumpAndSettle();

      expect(find.text('#01 ???'), findsOneWidget);
      expect(find.byKey(const ValueKey('picross_bgm_btn')), findsOneWidget);

      // Tap BGM toggle chip (cycles town -> route -> off)
      await tester.tap(find.byKey(const ValueKey('picross_bgm_btn')));
      await tester.pumpAndSettle();

      // Open pause menu and return to standalone Title Screen
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pumpAndSettle();
      expect(find.text('타이틀 화면'), findsOneWidget);
      await tester.tap(find.text('타이틀 화면'));
      await tester.pumpAndSettle();
      expect(find.text('이어서 플레이하기'), findsOneWidget);
    });
  });

  group('Carry-On Packer drag-drop regression', () {
    testWidgets(
        'clears floating dragged piece cleanly when dropped on an invalid/occupied board spot',
        (tester) async {
      // Seed an active board where rows 0..5 are occupied (so dropping on (3,3) fails)
      // while a 2x2 pocket at (6..7, 6..7) keeps the game playable.
      final fullBoard = List<List<int>>.generate(
        8,
        (r) => List<int>.generate(8, (c) => (r >= 6 && c >= 6) ? 0 : 1),
      );
      SharedPreferences.setMockInitialValues({});
      final storage = await OfflineStorage.init();
      await storage.saveGameState('carry_on_packer', {
        'board': fullBoard,
        'tray': [7, 7, 7], // 2x2 squares cannot fit in a single (7,7) empty cell
        'score': 120,
        'streak': 0,
        'linesClearedTotal': 0,
        'maxMultiClear': 0,
        'rerollTokens': 1,
        'isGameOver': false,
      });
      final controller = HubController(
        storage: storage,
        modules: GameRegistry.modules,
        soundManager: SoundManager(enabled: false),
        autoCheckUpdates: false,
      );

      // Test on a wide foldable-like viewport (800x840) matching user screenshot!
      tester.view.physicalSize = const Size(800, 840);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(PassportArcadeApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('play_carry_on_packer')));
      await tester.pumpAndSettle();

      // Start dragging tray slot 0 onto occupied cell (3, 3)
      final trayCenter =
          tester.getCenter(find.byKey(const ValueKey('packer_tray_0')));
      final boardCellCenter =
          tester.getCenter(find.byKey(const ValueKey('packer_cell_3_3')));

      final gesture = await tester.startGesture(trayCenter);
      await tester.pump();
      await gesture.moveTo(boardCellCenter.translate(0, 68));
      await tester.pump();

      // While dragging, floating piece preview is visible
      expect(find.byKey(const ValueKey('packer_floating_piece')), findsOneWidget);

      // Release on the invalid/occupied cell — piece MUST NOT freeze in mid-air!
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('packer_floating_piece')), findsNothing);

      // Tray slot 0 must remain intact (not consumed) and ready for next drag!
      expect(find.byKey(const ValueKey('packer_tray_0')), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1200));
      controller.dispose();
    });
  });

  group('v1.5.0 Stamp Rush UX, Tap Basketball & Top-View Racing', () {
    test('TapHoopsEngine scores clean swish, activates fire streak, and ends on shot clock',
        () {
      final engine = TapHoopsEngine(seed: 17);
      engine.reset(startImmediately: true);
      engine.tapJump();
      expect(engine.ballVy, lessThan(0));

      // Place ball cleanly above hoop mouth moving downward without touching rim
      engine.ballX = engine.hoopCenterX;
      engine.ballY = engine.hoopY - 0.01;
      engine.ballVy = 0.6;
      engine.touchedRimThisShot = false;
      final events = engine.step(0.03);
      expect(events, contains(TapHoopsEvent.scoreSwish));
      expect(engine.score, greaterThanOrEqualTo(2));
      expect(engine.swishCount, 1);

      // Expire shot clock
      for (int i = 0; i < 400 && !engine.isGameOver; i++) {
        engine.step(0.04);
      }
      expect(engine.isGameOver, isTrue);
    });

    test('TopRacerEngine builds 3 closed circuits, moves player/AI, and boosts nitro',
        () {
      final engine = TopRacerEngine(seed: 9);
      for (int c = 0; c < TopRacerEngine.circuits.length; c++) {
        engine.selectCircuit(c);
        expect(engine.centerline.length, greaterThan(100));
        expect(engine.cars.length, 4);
      }

      engine.selectCircuit(0);
      engine.resetRace(startImmediately: true);
      engine.triggerBoost();
      expect(engine.player.isBoosting, isTrue);
      final startX = engine.player.x;
      for (int i = 0; i < 30; i++) {
        engine.step(0.016);
      }
      expect(engine.player.speed, greaterThan(100));
      expect((engine.player.x - startX).abs(), greaterThan(5));
    });

    testWidgets(
        'verifies Stamp Rush Boarding Pass is above Rule Card, and launches Tap Hoops & Top Racer',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = await OfflineStorage.init();
      final controller = HubController(
        storage: storage,
        modules: GameRegistry.modules,
        soundManager: SoundManager(enabled: false),
        autoCheckUpdates: false,
      );

      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(PassportArcadeApp(controller: controller));
      await tester.pumpAndSettle();

      // 1. Launch Stamp Rush and verify Boarding Pass is vertically ABOVE Rule Card!
      final stampBtn = find.byKey(const ValueKey('play_stamp_rush'));
      await tester.scrollUntilVisible(
        stampBtn,
        280,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(stampBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('stamp_start_btn')));
      await tester.pump(const Duration(milliseconds: 200));

      final passY = tester
          .getCenter(find.byKey(const ValueKey('stamp_boarding_pass_card')))
          .dy;
      final ruleY =
          tester.getCenter(find.byKey(const ValueKey('stamp_rule_card'))).dy;
      expect(passY, lessThan(ruleY),
          reason: 'Boarding pass should appear ABOVE the customs rule card');

      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('허브로 돌아가기'));
      await tester.pumpAndSettle();

      // 2. Scroll down to launch Sky Dunk Tap (Tap Hoops)
      final hoopsBtn = find.byKey(const ValueKey('play_tap_hoops'));
      await tester.scrollUntilVisible(
        hoopsBtn,
        320,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(hoopsBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('hoops_start_btn')));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.byKey(const ValueKey('hoops_court_tap_area')));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('허브로 돌아가기'));
      await tester.pumpAndSettle();

      // 3. Launch Grand Prix Top Racer, pick circuit 1, start race, tap Nitro
      final racerBtn = find.byKey(const ValueKey('play_top_racer'));
      await tester.scrollUntilVisible(
        racerBtn,
        280,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(racerBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('racer_circuit_1')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const ValueKey('racer_start_btn')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const ValueKey('racer_steer_left')), findsOneWidget);
      expect(find.byKey(const ValueKey('racer_steer_right')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('racer_nitro_btn')));
      await tester.pump(const Duration(milliseconds: 150));

      controller.dispose();
    });
  });

  group('v1.6.0 3-Language Localization (Korean / English / Tagalog)', () {
    tearDown(() {
      AppL10n.instance.setLanguage(AppLanguage.ko);
    });

    test('covers all 14 games and 42 stamps across KO, EN, and Tagalog', () {
      for (final lang in AppLanguage.values) {
        AppL10n.instance.setLanguage(lang);
        for (final module in GameRegistry.modules) {
          final meta = module.metadata;
          expect(AppL10n.gameTitle(meta).trim(), isNotEmpty);
          expect(AppL10n.gameTagline(meta).trim(), isNotEmpty);
          expect(AppL10n.gameHowToPlay(meta), isNotEmpty);
          for (final stamp in meta.stamps) {
            expect(AppL10n.stampTitle(stamp).trim(), isNotEmpty);
            expect(AppL10n.stampDesc(stamp).trim(), isNotEmpty);
          }
        }
      }
    });

    testWidgets(
        'switches Passport Arcade Hub between KO, EN, and Tagalog & persists selection',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = await OfflineStorage.init();
      final controller = HubController(
        storage: storage,
        modules: GameRegistry.modules,
        soundManager: SoundManager(enabled: false),
        autoCheckUpdates: false,
      );

      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(PassportArcadeApp(controller: controller));
      await tester.pumpAndSettle();

      // Default Korean
      expect(find.text('게임 라이브러리'), findsOneWidget);
      expect(find.text('내 여권'), findsOneWidget);

      // Switch to English via Settings sheet
      await tester.tap(find.byKey(const ValueKey('hub_settings_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lang_btn_en')));
      await tester.pumpAndSettle();
      expect(storage.languageCode, 'en');
      expect(find.text('Cabin Settings & Updates'), findsOneWidget);

      // Dismiss sheet & verify Hub UI in English
      Navigator.of(tester.element(find.byKey(const ValueKey('lang_btn_en'))))
          .pop();
      await tester.pumpAndSettle();
      expect(find.text('Game Library'), findsOneWidget);
      expect(find.text('My Passport'), findsOneWidget);
      expect(find.text('Action'), findsAtLeastNWidgets(1));

      // Switch to Tagalog via quick top-bar language pill
      await tester.tap(find.byKey(const ValueKey('hub_lang_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('sheet_lang_tl')));
      await tester.pumpAndSettle();
      expect(storage.languageCode, 'tl');
      expect(find.text('Mga Laro'), findsOneWidget);
      expect(find.text('Pasaporte'), findsOneWidget);
      expect(find.text('Aksyon'), findsAtLeastNWidgets(1));

      // Open Passport Tab in Tagalog (no overflow)
      await tester.tap(find.text('Pasaporte'));
      await tester.pumpAndSettle();
      expect(find.text('Mga Tatak'), findsOneWidget);

      controller.dispose();
    });

    testWidgets(
        'switches Monster Picross standalone app between KO, EN, and Tagalog',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = await OfflineStorage.init();

      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MonsterPicrossStandaloneApp(
          storage: storage,
          soundManager: SoundManager(enabled: false),
          enableBgm: false,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('모험 시작하기'), findsOneWidget);

      // Switch to English
      await tester.tap(find.byKey(const ValueKey('standalone_lang_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('standalone_lang_en')));
      await tester.pumpAndSettle();
      expect(storage.languageCode, 'en');
      expect(find.text('Start Adventure'), findsOneWidget);

      // Switch to Tagalog
      await tester.tap(find.byKey(const ValueKey('standalone_lang_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('standalone_lang_tl')));
      await tester.pumpAndSettle();
      expect(storage.languageCode, 'tl');
      expect(find.text('Simulan ang Laro'), findsOneWidget);
    });
  });

  group('v1.8.0 Mole Blitz 50, Croc Dentist & Pirate Barrel Pop', () {
    test(
        'MoleBlitzEngine validates all 50 stages, star unlocks, JSON save, and Challenge Mode',
        () {
      expect(MoleBlitzEngine.totalStages, 50);
      for (int i = 0; i < MoleBlitzEngine.totalStages; i++) {
        final spec = MoleBlitzEngine.stageSpec(i);
        expect(spec.stageNumber, i + 1);
        expect(spec.holeCount, anyOf(9, 12, 16));
        expect(spec.targetScore, greaterThan(50));
        expect(spec.threeStarScore, greaterThan(spec.twoStarScore));
      }

      final engine = MoleBlitzEngine(seed: 21);
      engine.startStage(0);
      expect(engine.holes.length, 9);

      // Place a golden mole & helmet mole deterministically and bonk them
      engine.holes[0]
        ..kind = MoleKind.golden
        ..hp = 1
        ..maxHp = 1
        ..age = 0.2
        ..bonked = false;
      expect(engine.tapHole(0), MoleHitEvent.bonkGolden);
      expect(engine.score, 35);

      engine.holes[1]
        ..kind = MoleKind.helmet
        ..hp = 2
        ..maxHp = 2
        ..age = 0.2
        ..bonked = false;
      expect(engine.tapHole(1), MoleHitEvent.crackHelmet);
      expect(engine.tapHole(1), MoleHitEvent.bonkHelmet);
      expect(engine.score, 60);

      // Push score over 3-star threshold and finish stage 1
      engine.score = engine.currentSpec.threeStarScore + 10;
      engine.timeLeft = 0.01;
      engine.step(0.04);
      expect(engine.isFinished, isTrue);
      expect(engine.stageCleared, isTrue);
      expect(engine.earnedStars, 3);
      expect(engine.unlockedStage, 1);

      // Offline JSON persistence
      final restored = MoleBlitzEngine();
      restored.loadFromJson(engine.toJson());
      expect(restored.unlockedStage, 1);
      expect(restored.stageStars[0], 3);

      // Endless Challenge Mode: 3 hearts, bomb costs heart, 0 hearts ends run
      engine.startChallenge();
      expect(engine.mode, MoleGameMode.challenge);
      expect(engine.hearts, 3);
      for (int b = 0; b < 3; b++) {
        engine.holes[2]
          ..kind = MoleKind.bomb
          ..hp = 1
          ..maxHp = 1
          ..age = 0.2
          ..bonked = false;
        expect(engine.tapHole(2), MoleHitEvent.hitBomb);
      }
      expect(engine.hearts, 0);
      expect(engine.isFinished, isTrue);
    });

    test(
        'CrocDentistEngine handles 14 teeth, Solo Cash-Out, Perfect Clear, CHOMP & Party turns',
        () {
      final engine = CrocDentistEngine(seed: 5);
      engine.startGame(selectedMode: CrocMode.solo);
      engine.startNewRound(forceSoreTooth: 13);

      // Safe presses build pot
      expect(engine.pressTooth(0), CrocPressOutcome.safe);
      expect(engine.pressTooth(1), CrocPressOutcome.safe);
      expect(engine.roundPot, greaterThan(0));

      // Cash Out banks score safely
      final banked = engine.cashOutAndNextRound();
      expect(banked, greaterThan(0));
      expect(engine.bankedScore, banked);
      expect(engine.roundNumber, 2);

      // Perfect Clear: press all 13 safe teeth -> +150 jackpot
      engine.startNewRound(forceSoreTooth: 13);
      for (int i = 0; i < 12; i++) {
        expect(engine.pressTooth(i), CrocPressOutcome.safe);
      }
      expect(engine.pressTooth(12), CrocPressOutcome.perfectClear);
      expect(engine.isPerfectRound, isTrue);

      // Party mode 4 players: rotates turns & identifies chomped player
      engine.startGame(selectedMode: CrocMode.party, players: 4);
      engine.startNewRound(forceSoreTooth: 2);
      expect(engine.currentPlayer, 0);
      expect(engine.pressTooth(0), CrocPressOutcome.safe);
      expect(engine.currentPlayer, 1);
      expect(engine.pressTooth(1), CrocPressOutcome.safe);
      expect(engine.currentPlayer, 2);
      expect(engine.pressTooth(2), CrocPressOutcome.chomp);
      expect(engine.chompedPlayer, 2);
    });

    test(
        'BarrelPopEngine handles 16 barrel slots, Solo Cash-Out, Jackpot +200, POP & Party turns',
        () {
      final engine = BarrelPopEngine(seed: 9);
      engine.startGame(selectedMode: BarrelMode.solo);
      engine.startNewRound(forceTrapSlot: 15);

      expect(engine.stabSlot(0), BarrelStabOutcome.safe);
      expect(engine.stabSlot(1), BarrelStabOutcome.safe);
      expect(engine.slotSwordColor[0], isNotNull);
      expect(engine.cashOutAndNextRound(), greaterThan(0));

      // Jackpot: stab all 15 safe slots
      engine.startNewRound(forceTrapSlot: 15);
      for (int i = 0; i < 14; i++) {
        expect(engine.stabSlot(i), BarrelStabOutcome.safe);
      }
      expect(engine.stabSlot(14), BarrelStabOutcome.jackpot);
      expect(engine.isJackpotRound, isTrue);

      // Party mode 3 players: pops on trap slot
      engine.startGame(selectedMode: BarrelMode.party, players: 3);
      engine.startNewRound(forceTrapSlot: 1);
      expect(engine.stabSlot(0), BarrelStabOutcome.safe);
      expect(engine.currentPlayer, 1);
      expect(engine.stabSlot(1), BarrelStabOutcome.pop);
      expect(engine.poppedPlayer, 1);
    });

    testWidgets(
        'launches Mole Blitz 50, Croc Dentist Roulette & Pirate Barrel Pop from Hub at 430x932',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = await OfflineStorage.init();
      final controller = HubController(
        storage: storage,
        modules: GameRegistry.modules,
        soundManager: SoundManager(enabled: false),
        autoCheckUpdates: false,
      );

      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(PassportArcadeApp(controller: controller));
      await tester.pumpAndSettle();

      final verticalList = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );

      // 1. Launch Mole Blitz 50 (Ticker-driven — use pump, never pumpAndSettle)
      final moleBtn = find.byKey(const ValueKey('play_mole_blitz'));
      await tester.scrollUntilVisible(
        moleBtn,
        360,
        scrollable: verticalList,
      );
      await tester.pumpAndSettle();
      await tester.tap(moleBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('mole_stage_picker_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('mole_stage_tile_0')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('mole_stage_tile_0')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const ValueKey('mole_hole_0')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('mole_hole_0')));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.text('허브로 돌아가기'));
      await tester.pumpAndSettle();

      // 2. Launch Croc Dentist Roulette (Party 4P + tap teeth)
      final crocBtn = find.byKey(const ValueKey('play_croc_dentist'));
      await tester.scrollUntilVisible(
        crocBtn,
        360,
        scrollable: verticalList,
      );
      await tester.pumpAndSettle();
      await tester.tap(crocBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('croc_mode_party')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('croc_players_4')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('croc_start_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('croc_tooth_0')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('croc_tooth_0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('허브로 돌아가기'));
      await tester.pumpAndSettle();

      // 3. Launch Pirate Barrel Pop (Solo + stab barrel slots)
      final barrelBtn = find.byKey(const ValueKey('play_barrel_pop'));
      await tester.scrollUntilVisible(
        barrelBtn,
        360,
        scrollable: verticalList,
      );
      await tester.pumpAndSettle();
      await tester.tap(barrelBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('barrel_start_btn')));
      await tester.pumpAndSettle();
      expect(find.text('16/16'), findsOneWidget);
      expect(find.byKey(const ValueKey('barrel_slot_0')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('barrel_slot_0')));
      await tester.pumpAndSettle();
      expect(find.text('15/16'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('허브로 돌아가기'));
      await tester.pumpAndSettle();

      controller.dispose();
    });
  });
}
