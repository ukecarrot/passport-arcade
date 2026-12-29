import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passport_arcade/games/carry_on_packer/packer_engine.dart';
import 'package:passport_arcade/games/game_registry.dart';
import 'package:passport_arcade/games/sky_glider/sky_glider_engine.dart';
import 'package:passport_arcade/games/stamp_rush/stamp_rush_engine.dart';
import 'package:passport_arcade/hub/services/hub_controller.dart';
import 'package:passport_arcade/hub/services/offline_storage.dart';
import 'package:passport_arcade/hub/services/sound_manager.dart';
import 'package:passport_arcade/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Hub SDK & GameRegistry integrity', () {
    test('all registered mini-games have unique IDs and unique stamp IDs', () {
      expect(GameRegistry.modules.length, greaterThanOrEqualTo(3));
      final gameIds = <String>{};
      final stampIds = <String>{};
      for (final m in GameRegistry.modules) {
        expect(gameIds.add(m.metadata.id), isTrue,
            reason: 'Duplicate game id: ${m.metadata.id}');
        expect(m.metadata.howToPlay, isNotEmpty);
        expect(m.metadata.stamps, isNotEmpty);
        for (final s in m.metadata.stamps) {
          expect(stampIds.add(s.id), isTrue,
              reason: 'Duplicate stamp id: ${s.id}');
        }
      }
    });

    test('OfflineStorage persists scores, stamps, and JSON resume states',
        () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await OfflineStorage.init();

      expect(storage.getBestScore('sky_glider'), 0);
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
    test('climbs altitude, clamps steering, and awards slipstream & shield save',
        () {
      final engine = SkyGliderEngine(seed: 7);
      engine.reset();
      engine.steerToNormalizedX(-5.0);
      expect(engine.targetPlaneX, closeTo(0.08, 0.001));
      engine.steerToNormalizedX(5.0);
      expect(engine.targetPlaneX, closeTo(0.92, 0.001));
      engine.steerToNormalizedX(0.5);

      for (var i = 0; i < 60; i++) {
        engine.step(0.016);
      }
      expect(engine.altitudeMeters, greaterThan(40));

      // Test shield absorption on direct collision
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
      final shieldEvents = engine.step(0.016);
      expect(shieldEvents, contains(SkyEventKind.shieldBreak));
      expect(engine.hasShield, isFalse);
      expect(engine.isGameOver, isFalse);

      // Test near-miss slipstream
      engine.invulnTimer = 0;
      engine.obstacles.clear();
      engine.obstacles.add(
        SkyObstacle(
          x: engine.planeX + 0.12,
          y: SkyGliderEngine.planeY + 0.005,
          radius: 0.05,
          speedFactor: 0.1,
          kind: SkyObstacleKind.balloon,
        ),
      );
      final slipEvents = engine.step(0.016);
      expect(slipEvents, contains(SkyEventKind.slipstream));
      expect(engine.slipstreamCount, 1);
      expect(engine.combo, 2);
    });
  });

  group('CarryOnPackerEngine spatial logic', () {
    test('clears simultaneous row+column, tracks score, and roundtrips JSON',
        () {
      final engine = CarryOnPackerEngine(seed: 42);
      // Fill row 0 except (0,0) and col 0 except (0,0)
      for (var i = 1; i < CarryOnPackerEngine.boardSize; i++) {
        engine.board[0][i] = 1;
        engine.board[i][0] = 2;
      }
      engine.tray = [
        CarryOnPackerEngine.pieceById(1), // 1x1 passport
        CarryOnPackerEngine.pieceById(2),
        CarryOnPackerEngine.pieceById(3),
      ];

      final preview = engine.previewClears(engine.tray[0]!, 0, 0);
      expect(preview.rows, [0]);
      expect(preview.cols, [0]);

      final result = engine.placeFromTray(0, 0, 0);
      expect(result.placed, isTrue);
      expect(result.totalLinesCleared, 2);
      expect(result.pointsGained, greaterThanOrEqualTo(290));
      expect(engine.board[0].every((v) => v == 0), isTrue);

      // JSON save/resume
      final saved = engine.toJson();
      final restored = CarryOnPackerEngine(seed: 99);
      expect(restored.loadFromJson(saved), isTrue);
      expect(restored.score, engine.score);
      expect(restored.linesClearedTotal, 2);
    });

    test('reroll token refreshes remaining tray items', () {
      final engine = CarryOnPackerEngine(seed: 12);
      expect(engine.rerollTokens, 1);
      expect(engine.useRerollToken(), isTrue);
      expect(engine.rerollTokens, 0);
      expect(engine.useRerollToken(), isFalse);
    });
  });

  group('StampRushEngine customs rules', () {
    test('evaluates all rule tiers, fever multiplier, and time penalty', () {
      final engine = StampRushEngine(seed: 101);
      engine.reset(startImmediately: true);

      // Answer 6 cards correctly according to active rule
      for (var i = 0; i < 6; i++) {
        final expected = engine.currentRule.shouldApprove(engine.currentPass);
        final out = engine.inspect(approved: expected);
        expect(out.correct, isTrue);
      }
      expect(engine.correctCount, 6);
      expect(engine.isFever, isTrue);
      expect(engine.multiplier, 2);
      expect(engine.score, greaterThan(360));

      // Deliberate mistake deducts 3 seconds and resets streak
      final beforeTime = engine.timeLeft;
      final wrongChoice = !engine.currentRule.shouldApprove(engine.currentPass);
      final wrongOut = engine.inspect(approved: wrongChoice);
      expect(wrongOut.correct, isFalse);
      expect(engine.streak, 0);
      expect(engine.timeLeft, closeTo(beforeTime - 3.0, 0.01));

      // Timer expiry triggers game over across frame ticks
      for (var i = 0; i < 650; i++) {
        engine.tick(0.1);
      }
      expect(engine.timeLeft, 0.0);
      expect(engine.isGameOver, isTrue);
    });
  });

  group('Passport Arcade UI & Playtest Integration', () {
    testWidgets('renders Hub library, filters, Passport tab, and launches games',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = await OfflineStorage.init();
      final controller = HubController(
        storage: storage,
        modules: GameRegistry.modules,
        soundManager: SoundManager(enabled: false),
      );

      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(PassportArcadeApp(controller: controller));
      await tester.pumpAndSettle();

      // Hub Library shows brand & games
      expect(find.text('PASSPORT ARCADE'), findsOneWidget);
      expect(find.text('스카이 글라이더'), findsOneWidget);
      expect(find.text('기내 수하물 패커'), findsOneWidget);

      // Switch to Passport tab
      await tester.tap(find.text('내 여권'));
      await tester.pumpAndSettle();
      expect(find.text('TRAVELER PASSPORT'), findsOneWidget);

      // Return to Library tab and launch Carry-On Packer
      await tester.tap(find.text('게임 라이브러리'));
      await tester.pumpAndSettle();

      final verticalScroll = find.byType(Scrollable).first;

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('play_carry_on_packer')),
        200,
        scrollable: verticalScroll,
      );
      await tester.tap(find.byKey(const ValueKey('play_carry_on_packer')));
      await tester.pumpAndSettle();

      // Select tray piece 0 and place it on the board via tap fallback
      expect(find.text('PACK SCORE'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('packer_tray_0')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('packer_cell_3_3')));
      await tester.pumpAndSettle();

      // Open pause menu and exit back to Hub
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pumpAndSettle();
      expect(find.text('일시정지'), findsOneWidget);
      await tester.tap(find.text('허브로 돌아가기'));
      await tester.pumpAndSettle();

      // Launch Stamp Rush and inspect a boarding pass
      await tester.drag(verticalScroll, const Offset(0, -520));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('play_stamp_rush')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const ValueKey('stamp_start_btn')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const ValueKey('stamp_approve_btn')));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('현재 입국심사 규정'), findsOneWidget);

      // Exit Stamp Rush back to Hub
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('허브로 돌아가기'));
      await tester.pumpAndSettle();

      // Launch Sky Glider and take off
      await tester.drag(verticalScroll, const Offset(0, 600));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('play_sky_glider')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const ValueKey('sky_start_btn')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('SEOUL DAWN'), findsOneWidget);

      controller.dispose();
    });
  });
}
