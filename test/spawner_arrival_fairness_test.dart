import 'dart:collection';
import 'dart:math' as math;

import 'package:davutpasa_run/data/obstacle_defs.dart';
import 'package:davutpasa_run/data/zone_defs.dart';
import 'package:davutpasa_run/entities/obstacle.dart';
import 'package:davutpasa_run/shared/constants.dart';
import 'package:davutpasa_run/systems/difficulty_curve.dart';
import 'package:davutpasa_run/systems/spawner.dart';
import 'package:flutter_test/flutter_test.dart';

/// Simulates obstacles moving in real time (vehicles approach faster than
/// static obstacles) and checks what actually reaches the player, not just
/// each row at spawn time. Rows that are fair when spawned could still close
/// all three lanes once a fast vehicle caught up with the row ahead of it.
void main() {
  const allLanes = {
    GameConstants.minLane,
    GameConstants.centerLane,
    GameConstants.maxLane,
  };

  /// Lanes where a HIGH_BLOCK currently overlaps the player's collision depth.
  Set<int> blockedLanesAtPlayer(List<ObstacleEntity> obstacles) {
    final blocked = <int>{};
    for (final o in obstacles) {
      if (o.def.heightType != ObstacleHeightType.highBlock) {
        continue;
      }
      final halfDepth = (GameConstants.playerDepth + o.def.depth) * 0.5;
      if (o.z.abs() <= halfDepth) {
        blocked.add(o.lane);
      }
    }
    return blocked;
  }

  void runSimulation({
    required int seed,
    required double seconds,
    required double Function(double time) speedBoostAt,
  }) {
    const dt = 1.0 / 60.0;
    const curve = DifficultyCurve();
    final spawner = FairSpawner(random: math.Random(seed));
    final obstacles = <ObstacleEntity>[];
    // Blocked-lane sets seen within the last lane-switch duration: a lane
    // closed that recently cannot be escaped from in time.
    final recent = Queue<(double, Set<int>)>();

    var distance = 0.0;
    for (var time = 0.0; time < seconds; time += dt) {
      final zoneIndex =
          (distance / GameConstants.zoneLengthMeters).floor() %
          ZoneDefs.orderedZones.length;
      final loopCount =
          (distance /
                  (GameConstants.zoneLengthMeters *
                      ZoneDefs.orderedZones.length))
              .floor();
      final zone = ZoneDefs.orderedZones[zoneIndex];
      final speed =
          curve.speedForDistance(
            distance,
            loopSpeedMultiplier:
                1.0 + loopCount * GameConstants.zoneLoopSpeedMultiplierStep,
          ) *
          speedBoostAt(time);
      final deltaDistance = speed * dt;
      distance += deltaDistance;

      for (final o in obstacles) {
        o.update(dt, speed);
      }
      obstacles.removeWhere((o) => o.z < GameConstants.despawnZ);
      obstacles.addAll(
        spawner
            .updateBatch(
              deltaDistance: deltaDistance,
              currentSpeed: speed,
              zone: zone,
            )
            .obstacles,
      );

      recent.addLast((time, blockedLanesAtPlayer(obstacles)));
      while (recent.first.$1 < time - GameConstants.laneSwitchDuration) {
        recent.removeFirst();
      }
      final closed = recent.expand((entry) => entry.$2).toSet();
      expect(
        closed.containsAll(allLanes),
        isFalse,
        reason:
            'All 3 lanes closed at t=${time.toStringAsFixed(2)}s, '
            'distance=${distance.toStringAsFixed(1)}m (${zone.name}), '
            'speed=${speed.toStringAsFixed(1)}: '
            '${obstacles.where((o) => o.z.abs() < 8).map((o) => '${o.def.id}@lane${o.lane} z=${o.z.toStringAsFixed(1)}').join(', ')}',
      );
    }
  }

  test('obstacles reaching the player never close all 3 lanes at once', () {
    for (final seed in [1, 7, 2026, 4242]) {
      runSimulation(seed: seed, seconds: 240, speedBoostAt: (_) => 1.0);
    }
  });

  test('lanes stay open while 21co coffee toggles the world speed', () {
    // Coffee speeds the world up for a while, then drops back; vehicles that
    // were placed for one speed must still not trap the player.
    double boost(double t) =>
        (t % 14.0) < 6.0 ? GameConstants.coffeeSpeedMultiplier : 1.0;
    for (final seed in [3, 99]) {
      runSimulation(seed: seed, seconds: 240, speedBoostAt: boost);
    }
  });
}
