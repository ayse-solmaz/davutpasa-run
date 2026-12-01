import 'dart:math' as math;

import 'package:davutpasa_run/data/zone_defs.dart';
import 'package:davutpasa_run/entities/collectible.dart';
import 'package:davutpasa_run/shared/constants.dart';
import 'package:davutpasa_run/systems/difficulty_curve.dart';
import 'package:davutpasa_run/systems/spawner.dart';
import 'package:flutter_test/flutter_test.dart';

class _ZoneStats {
  int logos = 0;
  int binbins = 0;
  int coffees = 0;
  int obstacleRows = 0;
  double totalTimeSeconds = 0.0;
  double sumIntervalSeconds = 0.0;
  int intervalCount = 0;
  double minIntervalSeconds = double.infinity;
}

void main() {
  test('Balance measurement simulation across first 4 zones and first loop', () {
    const curve = DifficultyCurve();
    const dt = 0.05;
    const seeds = 40;
    const totalZonesToMeasure = 8; // Zones 1..4 (Loop 1) + Zones 1..4 (Loop 2)
    final maxDistance = totalZonesToMeasure * GameConstants.zoneLengthMeters;

    final statsByStep = List<_ZoneStats>.generate(
      totalZonesToMeasure,
      (_) => _ZoneStats(),
    );

    for (var seed = 0; seed < seeds; seed++) {
      final spawner = FairSpawner(random: math.Random(1000 + seed));
      var distance = 0.0;
      var timeSinceLastRow = 0.0;
      var hasPreviousRow = false;

      while (distance < maxDistance) {
        final step = (distance / GameConstants.zoneLengthMeters)
            .floor()
            .clamp(0, totalZonesToMeasure - 1);
        final zoneIndex = step % ZoneDefs.orderedZones.length;
        final loopCount = step ~/ ZoneDefs.orderedZones.length;
        final zone = ZoneDefs.orderedZones[zoneIndex];

        final speed = curve.speedForDistance(
          distance,
          loopSpeedMultiplier:
              1.0 + loopCount * GameConstants.zoneLoopSpeedMultiplierStep,
        );
        final deltaDistance = speed * dt;
        distance += deltaDistance;
        timeSinceLastRow += dt;
        statsByStep[step].totalTimeSeconds += dt;

        final batch = spawner.updateBatch(
          deltaDistance: deltaDistance,
          currentSpeed: speed,
          zone: zone,
        );
        if (batch.obstacles.isEmpty) {
          continue;
        }

        final s = statsByStep[step];
        s.obstacleRows += 1;
        if (hasPreviousRow) {
          s.sumIntervalSeconds += timeSinceLastRow;
          s.intervalCount += 1;
          if (timeSinceLastRow < s.minIntervalSeconds) {
            s.minIntervalSeconds = timeSinceLastRow;
          }
        }
        hasPreviousRow = true;
        timeSinceLastRow = 0.0;

        for (final item in batch.collectibles) {
          switch (item.type) {
            case CollectibleType.clubLogo:
              s.logos += 1;
            case CollectibleType.binbin:
              s.binbins += 1;
            case CollectibleType.coffee21co:
              s.coffees += 1;
          }
        }
      }
    }

    // Print markdown-ready balance report for the developer summary.
    final buffer = StringBuffer()
      ..writeln('BALANCE_TABLE_START')
      ..writeln(
        '| Tur / Bölge | Logo / 100m | Logo / dk | BinBin / 400m | 21co / 400m | Engel Satırı / 400m | Ort. Satır Arası (sn) | Min. Satır Arası (sn) |',
      )
      ..writeln('|---|---:|---:|---:|---:|---:|---:|---:|');

    for (var step = 0; step < totalZonesToMeasure; step++) {
      final zone = ZoneDefs.orderedZones[step % ZoneDefs.orderedZones.length];
      final loop = (step ~/ ZoneDefs.orderedZones.length) + 1;
      final s = statsByStep[step];
      final logosPer100m = (s.logos / seeds) / (GameConstants.zoneLengthMeters / 100.0);
      final avgZoneMinutes = (s.totalTimeSeconds / seeds) / 60.0;
      final logosPerMin = (s.logos / seeds) / avgZoneMinutes;
      final binbinPerZone = s.binbins / seeds;
      final coffeePerZone = s.coffees / seeds;
      final rowsPerZone = s.obstacleRows / seeds;
      final avgIntervalSec =
          s.intervalCount > 0 ? s.sumIntervalSeconds / s.intervalCount : 0.0;
      final minIntervalSec =
          s.minIntervalSeconds.isFinite ? s.minIntervalSeconds : 0.0;

      buffer.writeln(
        '| Tur $loop • ${zone.name} | '
        '${logosPer100m.toStringAsFixed(1)} | '
        '${logosPerMin.toStringAsFixed(1)} | '
        '${binbinPerZone.toStringAsFixed(2)} | '
        '${coffeePerZone.toStringAsFixed(2)} | '
        '${rowsPerZone.toStringAsFixed(1)} | '
        '${avgIntervalSec.toStringAsFixed(2)} | '
        '${minIntervalSec.toStringAsFixed(2)} |',
      );
    }
    buffer.writeln('BALANCE_TABLE_END');
    // ignore: avoid_print
    print(buffer.toString());

    expect(statsByStep.every((s) => s.obstacleRows > 0), isTrue);
  });
}
