import 'dart:math' as math;

import 'package:davutpasa_run/data/obstacle_defs.dart';
import 'package:davutpasa_run/data/zone_defs.dart';
import 'package:davutpasa_run/systems/spawner.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every zone must mix all three ways of passing an obstacle: dodge
/// (HIGH_BLOCK), jump (LOW_JUMP) and slide under (HIGH_DUCK).
void main() {
  test('every zone spawns obstacles to slide under', () {
    for (final zone in ZoneDefs.orderedZones) {
      final spawner = FairSpawner(random: math.Random(77));
      final counts = <ObstacleHeightType, int>{};
      var total = 0;
      for (var i = 0; i < 20000; i++) {
        final batch = spawner.updateBatch(
          deltaDistance: 0.5,
          currentSpeed: 32.0,
          zone: zone,
        );
        for (final o in batch.obstacles) {
          counts[o.def.heightType] = (counts[o.def.heightType] ?? 0) + 1;
          total++;
        }
      }
      final duckShare = (counts[ObstacleHeightType.highDuck] ?? 0) / total;
      expect(
        duckShare,
        greaterThan(0.04),
        reason:
            '${zone.name}: only ${(duckShare * 100).toStringAsFixed(1)}% '
            'of obstacles can be slid under ($counts)',
      );
    }
  });
}
