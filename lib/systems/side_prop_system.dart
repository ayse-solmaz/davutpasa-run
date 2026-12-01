import 'dart:math' as math;

import '../data/zone_defs.dart';
import '../entities/environment_prop.dart';
import '../shared/constants.dart';

/// Owns the roadside decoration props (left/right sidewalk pairs) and the
/// zone transition gates that scroll toward the player.
class SidePropSystem {
  SidePropSystem({math.Random? random}) : _random = random ?? math.Random();

  final math.Random _random;
  final List<EnvironmentPropEntity> _props = [];
  double _distanceUntilNextPair = 0.0;

  /// Live props, read by the renderer for depth sorting.
  List<EnvironmentPropEntity> get props => _props;

  /// Clears all props and fills the visible road with pairs for [zone].
  void seed(ZoneDef zone) {
    _props.clear();
    for (var z = GameConstants.sidePropSpacingZ;
        z <= GameConstants.sidePropSpawnZ;
        z += GameConstants.sidePropSpacingZ) {
      _spawnPairAt(zone, z);
    }
    _distanceUntilNextPair = GameConstants.sidePropSpacingZ;
  }

  /// Adds [zone]'s transition gate in the road center at depth [z].
  void addTransitionGate(ZoneDef zone, {required double z}) {
    _props.add(
      EnvironmentPropEntity(def: zone.transitionGate, lane: 0.0, z: z),
    );
  }

  /// Scrolls props, despawns passed ones, and spawns new pairs for [zone].
  void update({
    required double dt,
    required double worldSpeed,
    required double deltaDistance,
    required ZoneDef zone,
  }) {
    for (final prop in _props) {
      prop.update(dt, worldSpeed);
    }
    _props.removeWhere((p) => p.z < GameConstants.sidePropDespawnZ);

    _distanceUntilNextPair -= deltaDistance;
    if (_distanceUntilNextPair <= 0.0) {
      _spawnPairAt(zone, GameConstants.sidePropSpawnZ);
      _distanceUntilNextPair += GameConstants.sidePropSpacingZ;
    }
  }

  void _spawnPairAt(ZoneDef zone, double z) {
    final defs = zone.sideProps;
    if (defs.isEmpty) {
      return;
    }
    final leftDef = defs[_random.nextInt(defs.length)];
    final rightDef = defs[_random.nextInt(defs.length)];
    _props
      ..add(
        EnvironmentPropEntity(
          def: leftDef,
          lane: GameConstants.sidePropLeftLane,
          z: z,
        ),
      )
      ..add(
        EnvironmentPropEntity(
          def: rightDef,
          lane: GameConstants.sidePropRightLane,
          z: z,
        ),
      );
  }
}
