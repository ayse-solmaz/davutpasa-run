import 'dart:math' as math;

import 'package:davutpasa_run/data/zone_defs.dart';
import 'package:davutpasa_run/shared/constants.dart';
import 'package:davutpasa_run/systems/side_prop_system.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final zone = ZoneDefs.orderedZones.first;

  group('SidePropSystem', () {
    test('seed fills the road with left/right pairs up to spawn depth', () {
      final system = SidePropSystem(random: math.Random(1))..seed(zone);
      final pairCount = (GameConstants.sidePropSpawnZ /
              GameConstants.sidePropSpacingZ)
          .floor();

      expect(system.props.length, pairCount * 2);
      expect(
        system.props.where((p) => p.lane == GameConstants.sidePropLeftLane),
        hasLength(pairCount),
      );
      expect(
        system.props.every((p) => p.z <= GameConstants.sidePropSpawnZ),
        isTrue,
      );
    });

    test('update spawns a new pair after travelling one spacing', () {
      final system = SidePropSystem(random: math.Random(1))..seed(zone);
      final before = system.props.length;

      // worldSpeed 0 keeps existing props in place, so only the spawn counter
      // advances: exactly one new pair must appear at the spawn depth.
      system.update(
        dt: 0.0,
        worldSpeed: 0.0,
        deltaDistance: GameConstants.sidePropSpacingZ,
        zone: zone,
      );

      expect(system.props.length, before + 2);
      expect(
        system.props.where((p) => p.z == GameConstants.sidePropSpawnZ),
        hasLength(greaterThanOrEqualTo(2)),
      );
    });

    test('addTransitionGate places the zone gate in the center lane', () {
      final system = SidePropSystem()..addTransitionGate(zone, z: 62.0);

      expect(system.props, hasLength(1));
      expect(system.props.single.lane, 0.0);
      expect(system.props.single.z, 62.0);
      expect(system.props.single.def, same(zone.transitionGate));
    });
  });
}
