import 'dart:math' as math;

import 'package:davutpasa_run/data/obstacle_defs.dart';
import 'package:davutpasa_run/data/zone_defs.dart';
import 'package:davutpasa_run/entities/collectible.dart';
import 'package:davutpasa_run/shared/constants.dart';
import 'package:davutpasa_run/systems/difficulty_curve.dart';
import 'package:davutpasa_run/systems/spawner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'FairSpawner produces >= 10,000 rows across all 4 zones with >= 1 passable lane, '
    'physically reachable transitions, and non-overlapping collectible formations',
    () {
      const targetRows = 10000;
      const dt = 0.05;
      const curve = DifficultyCurve();
      final spawner = FairSpawner(random: math.Random(2026));

      var rowsGenerated = 0;
      var totalLogosSpawned = 0;
      var distance = 0.0;
      var distanceSinceLastRow = GameConstants.initialSpawnDelayZ;
      Set<int> previousPassableLanes = {
        GameConstants.minLane,
        GameConstants.centerLane,
        GameConstants.maxLane,
      };

      while (rowsGenerated < targetRows) {
        final zoneIndex =
            (distance / GameConstants.zoneLengthMeters).floor() %
                ZoneDefs.orderedZones.length;
        final loopCount =
            (distance /
                    (GameConstants.zoneLengthMeters *
                        ZoneDefs.orderedZones.length))
                .floor();
        final zone = ZoneDefs.orderedZones[zoneIndex];
        final speed = curve.speedForDistance(
          distance,
          loopSpeedMultiplier:
              1.0 + loopCount * GameConstants.zoneLoopSpeedMultiplierStep,
        );
        final deltaDistance = speed * dt;
        distance += deltaDistance;
        distanceSinceLastRow += deltaDistance;

        final batch = spawner.updateBatch(
          deltaDistance: deltaDistance,
          currentSpeed: speed,
          zone: zone,
        );
        if (batch.obstacles.isEmpty) {
          continue;
        }

        final row = batch.obstacles;
        rowsGenerated++;

        // 1. Verify no row blocks all 3 lanes with HIGH_BLOCK.
        //    Lanes still covered by a parked bus chain are blocked on the road.
        final blockedLanes = <int>{...spawner.occupiedLanes};
        final obstacleByLane = <int, ObstacleHeightType>{};
        final walkableLanes = <int>{};
        for (final obstacle in row) {
          obstacleByLane[obstacle.lane] = obstacle.def.heightType;
          if (obstacle.def.heightType == ObstacleHeightType.highBlock) {
            blockedLanes.add(obstacle.lane);
          }
          if (obstacle.def.walkableRoof) {
            walkableLanes.add(obstacle.lane);
          }
        }
        final passableLanes = {
          GameConstants.minLane,
          GameConstants.centerLane,
          GameConstants.maxLane,
        }.difference(blockedLanes);

        expect(
          passableLanes,
          isNotEmpty,
          reason:
              'Row $rowsGenerated in ${zone.name} blocked all 3 lanes at speed $speed',
        );

        // 2. Verify at least one transition from previousPassableLanes to
        //    passableLanes is physically reachable within distanceSinceLastRow.
        final availableTime = distanceSinceLastRow / speed;
        var hasReachableTransition = false;
        for (final prev in previousPassableLanes) {
          for (final next in passableLanes) {
            final laneSteps = (next - prev).abs();
            final requiredTime =
                laneSteps * GameConstants.laneSwitchDuration +
                    GameConstants.reactionBufferSeconds;
            if (availableTime >= requiredTime) {
              hasReachableTransition = true;
              break;
            }
          }
          if (hasReachableTransition) {
            break;
          }
        }

        expect(
          hasReachableTransition,
          isTrue,
          reason:
              'Unreachable transition at row $rowsGenerated (${zone.name}): '
              'prev=$previousPassableLanes -> next=$passableLanes, '
              'spacing=${distanceSinceLastRow.toStringAsFixed(2)}m, '
              'speed=${speed.toStringAsFixed(2)}m/s',
        );

        // 3. Verify collectibles never overlap HIGH_BLOCK or HIGH_DUCK obstacles,
        //    and ground collectibles never overlap any obstacle in the same row.
        for (final item in batch.collectibles) {
          if (item.type == CollectibleType.clubLogo) {
            totalLogosSpawned++;
          }
          if (walkableLanes.contains(item.lane) && item.jumpHeight > 0.0) {
            // Logos up the ramp and along the roofs of a parked chain.
            continue;
          }
          final laneObstacle = obstacleByLane[item.lane];
          expect(
            laneObstacle,
            isNot(ObstacleHeightType.highBlock),
            reason: 'Collectible overlapped HIGH_BLOCK on row $rowsGenerated',
          );
          expect(
            laneObstacle,
            isNot(ObstacleHeightType.highDuck),
            reason: 'Collectible overlapped HIGH_DUCK on row $rowsGenerated',
          );
          if (laneObstacle == ObstacleHeightType.lowJump) {
            // Only Club Logo jump arcs are allowed on a LOW_JUMP lane, and the
            // center logo at spawnZ must sit cleanly above the obstacle.
            expect(item.type, CollectibleType.clubLogo);
            if ((item.z - GameConstants.spawnZ).abs() < 0.1) {
              expect(item.jumpHeight, greaterThan(55.0));
            }
          }
        }

        previousPassableLanes = passableLanes;
        distanceSinceLastRow = 0.0;
      }

      expect(rowsGenerated, greaterThanOrEqualTo(targetRows));
      expect(totalLogosSpawned, greaterThan(10000));
    },
  );
}
