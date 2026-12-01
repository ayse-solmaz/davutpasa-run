import 'dart:math' as math;

import 'package:davutpasa_run/data/mission_pool.dart';
import 'package:davutpasa_run/data/obstacle_defs.dart';
import 'package:davutpasa_run/data/zone_defs.dart';
import 'package:davutpasa_run/entities/lane_system.dart';
import 'package:davutpasa_run/entities/obstacle.dart';
import 'package:davutpasa_run/entities/player.dart';
import 'package:davutpasa_run/services/save_system.dart';
import 'package:davutpasa_run/shared/constants.dart';
import 'package:davutpasa_run/systems/collision_handler.dart';
import 'package:davutpasa_run/systems/mission_system.dart';
import 'package:davutpasa_run/systems/power_up_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('MissionSystem', () {
    test('completing 3 active missions increments multiplier and assigns 3 new missions', () {
      final missions = MissionSystem(
        random: math.Random(7),
        pool: MissionPool.all,
      );
      expect(missions.permanentMultiplier, 1);
      expect(missions.activeMissions.length, 3);

      final initialIds = missions.activeMissions.map((m) => m.def.id).toSet();

      // Complete all 3 active missions regardless of which 3 were picked.
      for (final active in List<MissionProgress>.of(missions.activeMissions)) {
        switch (active.def.eventType) {
          case MissionEventType.collectLogos:
            missions.recordLogoCollected(active.def.target);
          case MissionEventType.useBinbin:
            for (var i = 0; i < active.def.target; i++) {
              missions.recordBinbinUsed();
            }
          case MissionEventType.collectCoffee:
            for (var i = 0; i < active.def.target; i++) {
              missions.recordCoffeeCollected();
            }
          case MissionEventType.reachZone:
            missions.recordZoneReached(active.def.targetZoneId ?? ZoneId.tasBina);
          case MissionEventType.jumpOverObstacles:
            for (var i = 0; i < active.def.target; i++) {
              missions.recordObstacleJumpedOver();
            }
          case MissionEventType.duckUnderBeam:
            for (var i = 0; i < active.def.target; i++) {
              missions.recordDuckUnderBeam();
            }
          case MissionEventType.busRoofDistance:
            missions.recordBusRoofDistance(active.def.target);
          case MissionEventType.reachLoop:
            missions.recordLoopReached(active.def.target);
          case MissionEventType.runScore:
            missions.recordRunScore(active.def.target);
          case MissionEventType.runDistance:
            missions.recordDistanceTravelled(active.def.target);
        }
      }

      expect(missions.permanentMultiplier, 2);
      expect(missions.multiplierGainedThisRun, 1);
      expect(missions.activeMissions.length, 3);
      expect(missions.activeMissions.every((m) => m.progress == 0), isTrue);

      final nextIds = missions.activeMissions.map((m) => m.def.id).toSet();
      // Pool has 5 missions, so at least 2 of the new 3 must differ from previous 3.
      expect(nextIds.difference(initialIds).length, greaterThanOrEqualTo(2));
    });

    test('single-run missions reset on new run while cumulative missions persist', () {
      final missions = MissionSystem(
        random: math.Random(1),
        pool: [
          MissionPool.collect50LogosSingleRun,
          MissionPool.useBinbin3Times,
          MissionPool.jumpOver10Obstacles,
        ],
      );

      missions.recordLogoCollected(20);
      missions.recordBinbinUsed();
      missions.recordObstacleJumpedOver();

      // Start a new run: singleRun resets to 0, cumulative stays intact.
      missions.onRunStart();

      final byId = {
        for (final m in missions.activeMissions) m.def.id: m.progress,
      };
      expect(byId[MissionPool.collect50LogosSingleRun.id], 0);
      expect(byId[MissionPool.useBinbin3Times.id], 1);
      expect(byId[MissionPool.jumpOver10Obstacles.id], 1);
    });
  });

  group('BinBin Shield Power-Up', () {
    test('absorbs one hit, destroys obstacle, grants brief invulnerability, and is single-use', () {
      var fatalHits = 0;
      var shieldAbsorbs = 0;
      final player = PlayerEntity(laneSystem: LaneSystem());
      final powerUps = PowerUpManager(initialBinbinInventory: 1);
      final handler = CollisionHandler(
        onDirectHitCallback: (_) => fatalHits++,
        onShieldAbsorbCallback: (_) => shieldAbsorbs++,
      );

      expect(powerUps.activateBinbin(), isTrue);
      expect(powerUps.binbinInventory, 0);
      expect(powerUps.isBinbinActive, isTrue);

      // Advance past initial activation grace so shield absorbs directly.
      powerUps.update(GameConstants.binbinActivationInvulnerabilitySeconds + 0.1);

      final obstacles = [
        ObstacleEntity(def: ObstacleDefs.bus41AT, lane: 0, z: 0.0),
      ];

      final fatal = handler.checkCollisions(
        player: player,
        obstacles: obstacles,
        powerUps: powerUps,
      );

      expect(fatal, isFalse);
      expect(fatalHits, 0);
      expect(shieldAbsorbs, 1);
      expect(obstacles, isEmpty); // Hit obstacle was destroyed.
      expect(powerUps.isBinbinActive, isFalse); // Single-use shield ended.
      expect(powerUps.isInvulnerable, isTrue); // Brief post-break invulnerability.

      // After post-break invulnerability expires, next hit is fatal.
      powerUps.update(GameConstants.binbinPostBreakInvulnerabilitySeconds + 0.1);
      expect(powerUps.isInvulnerable, isFalse);

      final secondObstacles = [
        ObstacleEntity(def: ObstacleDefs.bus41AT, lane: 0, z: 0.0),
      ];
      final secondFatal = handler.checkCollisions(
        player: player,
        obstacles: secondObstacles,
        powerUps: powerUps,
      );
      expect(secondFatal, isTrue);
      expect(fatalHits, 1);
    });
  });

  group('21co Coffee Power-Up & Concurrent Power-Ups', () {
    test('applies 2x score and speed boost, refreshes on re-pickup, and reverts on expiry', () {
      final powerUps = PowerUpManager(initialBinbinInventory: 2);

      expect(powerUps.scoreMultiplier, 1);
      expect(powerUps.speedMultiplier, 1.0);

      powerUps.activateCoffee();
      expect(powerUps.isCoffeeActive, isTrue);
      expect(powerUps.scoreMultiplier, GameConstants.coffeeScoreMultiplier);
      expect(powerUps.speedMultiplier, GameConstants.coffeeSpeedMultiplier);

      // Concurrent BinBin + 21co both active simultaneously with independent timers.
      expect(powerUps.activateBinbin(), isTrue);
      expect(powerUps.isBinbinActive, isTrue);
      expect(powerUps.isCoffeeActive, isTrue);

      // Advance 4 seconds, then pick up another 21co -> refreshes to full duration (does not stack).
      powerUps.update(4.0);
      expect(powerUps.coffeeRemaining, closeTo(GameConstants.coffeeDurationSeconds - 4.0, 0.01));
      powerUps.activateCoffee();
      expect(powerUps.coffeeRemaining, closeTo(GameConstants.coffeeDurationSeconds, 0.01));

      // Expire coffee completely -> multipliers return to normal.
      powerUps.update(GameConstants.coffeeDurationSeconds + 0.1);
      expect(powerUps.isCoffeeActive, isFalse);
      expect(powerUps.scoreMultiplier, 1);
      expect(powerUps.speedMultiplier, 1.0);
    });
  });

  group('SaveSystem round-trip', () {
    test('saves and loads wallet, highScore, permanentMultiplier, binbinInventory, and missions', () async {
      SharedPreferences.setMockInitialValues({});
      final saveSystem = SaveSystem();

      const original = SaveData(
        walletLogos: 137,
        highScore: 24850,
        permanentMultiplier: 3,
        binbinInventory: 4,
        activeMissions: [
          {'id': 'collect_50_logos_run', 'progress': 12},
          {'id': 'use_binbin_3_total', 'progress': 2},
          {'id': 'collect_21co_5_total', 'progress': 4},
        ],
      );

      await saveSystem.save(original);
      final loaded = await saveSystem.load();

      expect(loaded.walletLogos, original.walletLogos);
      expect(loaded.highScore, original.highScore);
      expect(loaded.permanentMultiplier, original.permanentMultiplier);
      expect(loaded.binbinInventory, original.binbinInventory);
      expect(loaded.activeMissions.length, 3);
      expect(loaded.activeMissions[1]['id'], 'use_binbin_3_total');
      expect(loaded.activeMissions[1]['progress'], 2);
    });
  });

  group('LOW_JUMP Jump-Over Counter', () {
    test('counts jumping over a LOW_JUMP obstacle at most once per obstacle', () {
      var jumpOvers = 0;
      final player = PlayerEntity(laneSystem: LaneSystem());
      final handler = CollisionHandler(
        onDirectHitCallback: (_) {},
        onObstacleJumpOverCallback: (_) => jumpOvers++,
      );
      final hurdle = ObstacleEntity(
        def: ObstacleDefs.campusCat,
        lane: 0,
        z: -1.0,
      );

      player.jump();
      player.update(0.2); // Airborne above hurdle height

      handler.checkCollisions(player: player, obstacles: [hurdle]);
      handler.checkCollisions(player: player, obstacles: [hurdle]);

      expect(jumpOvers, 1);
    });
  });
}
