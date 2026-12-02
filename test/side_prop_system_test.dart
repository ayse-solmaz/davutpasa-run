import 'dart:math' as math;

import 'package:davutpasa_run/data/zone_defs.dart';
import 'package:davutpasa_run/shared/constants.dart';
import 'package:davutpasa_run/systems/side_prop_system.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final zone = ZoneDefs.orderedZones.first;

  group('SidePropSystem (3-layer staggered + wide viewport)', () {
    test('seed fills inner, mid, and outer layers on both sides up to spawn depth', () {
      final system = SidePropSystem(random: math.Random(1))..seed(zone);

      final leftProps = system.props.where((p) => p.lane < 0).toList();
      final rightProps = system.props.where((p) => p.lane > 0).toList();
      expect(leftProps, isNotEmpty);
      expect(rightProps.length, leftProps.length);

      // All 3 depth layers are populated: inner (2.25..2.60), mid (3.5..4.3), outer (5.2..6.2).
      expect(
        system.props.any(
          (p) =>
              p.lane.abs() >= GameConstants.sidePropInnerLaneMin &&
              p.lane.abs() <= GameConstants.sidePropInnerLaneMax,
        ),
        isTrue,
      );
      expect(
        system.props.any(
          (p) =>
              p.lane.abs() >= GameConstants.sidePropMidLaneMin &&
              p.lane.abs() <= GameConstants.sidePropMidLaneMax,
        ),
        isTrue,
      );
      expect(
        system.props.any(
          (p) =>
              p.lane.abs() >= GameConstants.sidePropOuterLaneMin &&
              p.lane.abs() <= GameConstants.sidePropOuterLaneMax,
        ),
        isTrue,
      );
      expect(
        system.props.every((p) => p.z <= GameConstants.sidePropSpawnZ),
        isTrue,
      );
    });

    test('wide viewport automatically spawns extra outer backdrop bands', () {
      final narrow = SidePropSystem(random: math.Random(2))
        ..seed(zone, viewportWidthInLanes: 4.0);
      final wide = SidePropSystem(random: math.Random(2))
        ..seed(zone, viewportWidthInLanes: 11.5);

      expect(wide.props.length, greaterThan(narrow.props.length));
      expect(
        wide.props.any(
          (p) => p.lane.abs() >= GameConstants.sidePropWideBand2Lane - 0.5,
        ),
        isTrue,
      );
    });

    test('update spawns staggered pairs after travelling one inner spacing', () {
      final system = SidePropSystem(random: math.Random(1))..seed(zone);
      final before = system.props.length;

      system.update(
        dt: 0.0,
        worldSpeed: 0.0,
        deltaDistance: GameConstants.sidePropSpacingZ,
        zone: zone,
      );

      expect(system.props.length, greaterThanOrEqualTo(before + 2));
      expect(
        system.props.where((p) => p.z == GameConstants.sidePropSpawnZ),
        isNotEmpty,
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
