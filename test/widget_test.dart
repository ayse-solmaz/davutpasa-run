import 'dart:math' as math;
import 'dart:ui';

import 'package:davutpasa_run/data/obstacle_defs.dart';
import 'package:davutpasa_run/data/zone_defs.dart';
import 'package:davutpasa_run/entities/lane_system.dart';
import 'package:davutpasa_run/entities/obstacle.dart';
import 'package:davutpasa_run/entities/player.dart';
import 'package:davutpasa_run/services/asset_registry.dart';
import 'package:davutpasa_run/shared/constants.dart';
import 'package:davutpasa_run/shared/perspective_projector.dart';
import 'package:davutpasa_run/systems/collision_handler.dart';
import 'package:davutpasa_run/systems/difficulty_curve.dart';
import 'package:davutpasa_run/systems/spawner.dart';
import 'package:davutpasa_run/systems/zone_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PerspectiveProjector', () {
    test('scale is 1.0 at z = 0 and decreases toward horizon', () {
      final projector = PerspectiveProjector()
        ..updateViewport(const Size(400, 800));
      final p0 = projector.project(lane: 0, z: 0);
      final pFar = projector.project(lane: 0, z: 100);

      expect(p0.scale, closeTo(1.0, 0.0001));
      expect(p0.screenX, closeTo(200.0, 0.0001));
      expect(p0.screenY, closeTo(projector.groundY, 0.0001));
      expect(pFar.scale, lessThan(p0.scale));
      expect(pFar.screenY, lessThan(p0.screenY));
    });
  });

  group('ZoneManager', () {
    test('starts at M1A exit, cycles all 4 zones every 400m, and boosts speed on loop', () {
      final manager = ZoneManager();
      expect(manager.currentZone.id, ZoneId.campusRoadMetro);
      expect(manager.currentZone.subtitle, 'M1A Davutpaşa Metro Çıkışı');
      expect(manager.loopCount, 0);
      expect(manager.loopSpeedMultiplier, 1.0);

      manager.update(distanceMeters: 400, dt: 0.016);
      expect(manager.currentZone.id, ZoneId.ortaBahce);
      expect(manager.isBannerVisible, isTrue);

      manager.update(distanceMeters: 800, dt: 0.016);
      expect(manager.currentZone.id, ZoneId.tasBina);

      manager.update(distanceMeters: 1200, dt: 0.016);
      expect(manager.currentZone.id, ZoneId.library);

      manager.update(distanceMeters: 1600, dt: 0.016);
      expect(manager.currentZone.id, ZoneId.campusRoadMetro);
      expect(manager.loopCount, 1);
      expect(manager.loopSpeedMultiplier, greaterThan(1.0));
    });
  });

  group('DifficultyCurve & Moving Vehicles', () {
    test('oncoming vehicles approach faster than static obstacles and remain capped', () {
      const curve = DifficultyCurve();
      final worldSpeed = curve.speedForDistance(200);
      final busSpeed = curve.obstacleApproachSpeed(
        worldSpeed: worldSpeed,
        def: ObstacleDefs.bus41AT,
      );
      final catSpeed = curve.obstacleApproachSpeed(
        worldSpeed: worldSpeed,
        def: ObstacleDefs.campusCat,
      );

      expect(busSpeed, greaterThan(catSpeed));
      expect(busSpeed, lessThanOrEqualTo(GameConstants.maxVehicleEffectiveSpeed));
    });
  });

  group('FairSpawner', () {
    test('never spawns 3 impassable HIGH_BLOCK obstacles in any zone', () {
      final spawner = FairSpawner(random: math.Random(42));
      for (final zone in ZoneDefs.orderedZones) {
        for (var i = 0; i < 400; i++) {
          final spawned = spawner.update(
            deltaDistance: 50.0,
            currentSpeed: GameConstants.baseSpeed + (i % 30),
            zone: zone,
          );
          if (spawned.isEmpty) {
            continue;
          }
          // Count lanes, not obstacles: a parked chain puts several buses
          // in one lane. Lanes still covered by an earlier chain are blocked
          // on the road too.
          final blockedLanes = {
            for (final o in spawned)
              if (o.def.heightType == ObstacleHeightType.highBlock) o.lane,
            ...spawner.occupiedLanes,
          };
          expect(blockedLanes.length, lessThan(3));
        }
      }
    });
  });

  group('CollisionHandler', () {
    test('lowJump is cleared when jumping high enough', () {
      var hitCount = 0;
      final laneSystem = LaneSystem();
      final player = PlayerEntity(laneSystem: laneSystem);
      final handler = CollisionHandler(
        onDirectHitCallback: (_) => hitCount++,
      );
      final obstacle = ObstacleEntity(
        def: ObstacleDefs.lowJumpHurdle,
        lane: 0,
        z: 0,
      );

      player.jump();
      player.update(0.2);
      final collided = handler.checkCollisions(
        player: player,
        obstacles: [obstacle],
      );

      expect(collided, isFalse);
      expect(hitCount, 0);
    });

    test('highDuck is cleared while sliding and hits while standing', () {
      var hitCount = 0;
      final laneSystem = LaneSystem();
      final player = PlayerEntity(laneSystem: laneSystem);
      final handler = CollisionHandler(
        onDirectHitCallback: (_) => hitCount++,
      );
      final obstacle = ObstacleEntity(
        def: ObstacleDefs.studyDeskHigh,
        lane: 0,
        z: 0,
      );

      player.slide();
      expect(
        handler.checkCollisions(player: player, obstacles: [obstacle]),
        isFalse,
      );

      player.reset();
      expect(
        handler.checkCollisions(player: player, obstacles: [obstacle]),
        isTrue,
      );
      expect(hitCount, 1);
    });

    test('onSideGraze grants 1 stumble then fatal on 2nd graze within recovery', () {
      var hitCount = 0;
      var stumbleCount = 0;
      final handler = CollisionHandler(
        onDirectHitCallback: (_) => hitCount++,
        onStumbleCallback: (_) => stumbleCount++,
      );
      final obs = ObstacleEntity(
        def: ObstacleDefs.highBlockBarrier,
        lane: 1,
        z: 0,
      );

      // 1st graze -> non-fatal stumble
      expect(handler.onSideGraze(obs), isFalse);
      expect(stumbleCount, 1);
      expect(hitCount, 0);
      expect(handler.isStumbling, isTrue);

      // 2nd graze before recovery -> fatal hit
      expect(handler.onSideGraze(obs), isTrue);
      expect(hitCount, 1);
    });
  });

  group('AssetRegistry fallback', () {
    test('missing keys and animations return null without crashing', () {
      final registry = AssetRegistry();
      expect(registry.getSprite('non_existent_key'), isNull);
      expect(registry.createAnimation('non_existent_anim'), isNull);
      expect(registry.hasSprite('veh_bus_41at_front'), isFalse);
    });
  });
}
