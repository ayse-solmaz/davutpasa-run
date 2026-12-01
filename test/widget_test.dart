import 'dart:math' as math;
import 'dart:ui';

import 'package:davutpasa_run/core/constants.dart';
import 'package:davutpasa_run/core/perspective_projector.dart';
import 'package:davutpasa_run/data/obstacle_defs.dart';
import 'package:davutpasa_run/entities/obstacle.dart';
import 'package:davutpasa_run/entities/player.dart';
import 'package:davutpasa_run/systems/collision_handler.dart';
import 'package:davutpasa_run/systems/lane_system.dart';
import 'package:davutpasa_run/systems/spawner.dart';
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

  group('FairSpawner', () {
    test('never spawns 3 impassable HIGH_BLOCK obstacles in a single row', () {
      final spawner = FairSpawner(random: math.Random(42));
      for (var i = 0; i < 1000; i++) {
        final spawned = spawner.update(
          deltaDistance: 50.0,
          currentSpeed: GameConstants.baseSpeed + (i % 30),
        );
        if (spawned.isEmpty) {
          continue;
        }
        final highBlockCount = spawned
            .where((o) => o.def.heightType == ObstacleHeightType.highBlock)
            .length;
        expect(highBlockCount, lessThan(3));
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
      player.update(0.2); // Near apex of jump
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
        def: ObstacleDefs.highDuckBeam,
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

    test('onSideGraze delegates to onDirectHit in Phase 1', () {
      var hitCount = 0;
      final handler = CollisionHandler(
        onDirectHitCallback: (_) => hitCount++,
      );
      handler.onSideGraze(
        ObstacleEntity(def: ObstacleDefs.highBlockBarrier, lane: 1, z: 0),
      );
      expect(hitCount, 1);
    });
  });
}
