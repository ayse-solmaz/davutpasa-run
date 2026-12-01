import 'dart:math' as math;

import 'package:davutpasa_run/core/constants.dart';
import 'package:davutpasa_run/data/obstacle_defs.dart';
import 'package:davutpasa_run/data/zone_defs.dart';
import 'package:davutpasa_run/systems/difficulty_curve.dart';
import 'package:davutpasa_run/systems/spawner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'FairSpawner produces >= 10,000 rows across all 4 zones with >= 1 passable lane '
    'and physically reachable transitions at every speed',
    () {
      const targetRows = 10000;
      const dt = 0.05;
      const curve = DifficultyCurve();
      final spawner = FairSpawner(random: math.Random(2026));

      var rowsGenerated = 0;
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

        final row = spawner.update(
          deltaDistance: deltaDistance,
          currentSpeed: speed,
          zone: zone,
        );
        if (row.isEmpty) {
          continue;
        }

        rowsGenerated++;

        // 1. Verify no row blocks all 3 lanes with HIGH_BLOCK.
        final blockedLanes = <int>{};
        for (final obstacle in row) {
          if (obstacle.def.heightType == ObstacleHeightType.highBlock) {
            blockedLanes.add(obstacle.lane);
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
              'speed=${speed.toStringAsFixed(2)}m/s, '
              'availableTime=${availableTime.toStringAsFixed(3)}s',
        );

        previousPassableLanes = passableLanes;
        distanceSinceLastRow = 0.0;
      }

      expect(rowsGenerated, greaterThanOrEqualTo(targetRows));
    },
  );
}
