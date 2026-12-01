import 'dart:math' as math;

import '../core/constants.dart';
import '../data/obstacle_defs.dart';
import '../entities/obstacle.dart';

/// Spawns obstacle rows while strictly guaranteeing playability:
/// 1. No row ever has all 3 lanes impassable (at least 1 passable lane).
/// 2. Transitions between consecutive rows' passable lanes are always
///    physically reachable given the current speed and lane-switch duration.
class FairSpawner {
  FairSpawner({
    math.Random? random,
    List<ObstacleDef>? pool,
  })  : _random = random ?? math.Random(),
        _pool = pool ?? ObstacleDefs.phaseOnePool;

  static const List<int> _allLanes = [
    GameConstants.minLane,
    GameConstants.centerLane,
    GameConstants.maxLane,
  ];

  final math.Random _random;
  final List<ObstacleDef> _pool;

  double _distanceUntilNextSpawn = GameConstants.initialSpawnDelayZ;
  Set<int> _lastPassableLanes = {
    GameConstants.minLane,
    GameConstants.centerLane,
    GameConstants.maxLane,
  };

  /// Advances spawn distance and returns newly spawned obstacles for this tick.
  List<ObstacleEntity> update({
    required double deltaDistance,
    required double currentSpeed,
  }) {
    _distanceUntilNextSpawn -= deltaDistance;
    if (_distanceUntilNextSpawn > 0.0) {
      return const [];
    }

    final spawned = _spawnRow(currentSpeed);
    _distanceUntilNextSpawn = _computeNextRowSpacing(currentSpeed, spawned);
    return spawned;
  }

  List<ObstacleEntity> _spawnRow(double currentSpeed) {
    // Determine how many lane transitions are physically reachable in the
    // minimum spacing window at currentSpeed.
    final maxReachableSteps = _maxReachableLaneSteps(currentSpeed);

    // Pick at least one guaranteed open lane reachable from _lastPassableLanes.
    final reachableLanes = _allLanes.where((candidate) {
      return _lastPassableLanes.any(
        (prev) => (candidate - prev).abs() <= maxReachableSteps,
      );
    }).toList();

    final guaranteedSafeLane = reachableLanes.isNotEmpty
        ? reachableLanes[_random.nextInt(reachableLanes.length)]
        : _lastPassableLanes.first;

    // Decide how many obstacles to place in this row (1, 2, or 3).
    // Even in a 3-obstacle row, the guaranteedSafeLane can only receive a
    // passable obstacle (lowJump or highDuck), never highBlock.
    final roll = _random.nextDouble();
    final int obstacleCount;
    if (roll < GameConstants.threeObstacleRowChance) {
      obstacleCount = 3;
    } else if (roll < GameConstants.threeObstacleRowChance + GameConstants.twoObstacleRowChance) {
      obstacleCount = 2;
    } else {
      obstacleCount = 1;
    }

    final otherLanes = _allLanes.where((l) => l != guaranteedSafeLane).toList()
      ..shuffle(_random);

    final rowObstacles = <ObstacleEntity>[];
    final passableLanes = <int>{guaranteedSafeLane};

    if (obstacleCount == 3) {
      // Place a jumpable or duckable obstacle on guaranteedSafeLane so the lane
      // remains passable without blocking all 3 lanes.
      final passableDefs = _pool
          .where((def) => def.heightType != ObstacleHeightType.highBlock)
          .toList();
      if (passableDefs.isNotEmpty) {
        final safeDef = passableDefs[_random.nextInt(passableDefs.length)];
        rowObstacles.add(
          ObstacleEntity(
            def: safeDef,
            lane: guaranteedSafeLane,
            z: GameConstants.spawnZ,
          ),
        );
      }
      for (final lane in otherLanes) {
        final def = _pickRandomDef();
        rowObstacles.add(
          ObstacleEntity(def: def, lane: lane, z: GameConstants.spawnZ),
        );
        if (def.heightType != ObstacleHeightType.highBlock) {
          passableLanes.add(lane);
        }
      }
    } else {
      // guaranteedSafeLane stays completely open; populate 1 or 2 other lanes.
      for (var i = 0; i < obstacleCount && i < otherLanes.length; i++) {
        final lane = otherLanes[i];
        final def = _pickRandomDef();
        rowObstacles.add(
          ObstacleEntity(def: def, lane: lane, z: GameConstants.spawnZ),
        );
        if (def.heightType != ObstacleHeightType.highBlock) {
          passableLanes.add(lane);
        }
      }
      // Any remaining unpopulated lane is also completely open.
      for (var i = obstacleCount; i < otherLanes.length; i++) {
        passableLanes.add(otherLanes[i]);
      }
    }

    _lastPassableLanes = passableLanes;
    return rowObstacles;
  }

  ObstacleDef _pickRandomDef() {
    return _pool[_random.nextInt(_pool.length)];
  }

  int _maxReachableLaneSteps(double currentSpeed) {
    final minSpacingTime = GameConstants.minRowSpacingZ / currentSpeed;
    final usableTime = minSpacingTime - GameConstants.reactionBufferSeconds;
    if (usableTime >= GameConstants.laneSwitchDuration * 2) {
      return 2;
    }
    return 1;
  }

  double _computeNextRowSpacing(
    double currentSpeed,
    List<ObstacleEntity> spawnedRow,
  ) {
    // Ensure spacing scales gently with speed so reaction time stays fair.
    final minRequiredBySpeed = currentSpeed *
        (GameConstants.laneSwitchDuration +
            GameConstants.reactionBufferSeconds);
    final lowerBound = math.max(
      GameConstants.minRowSpacingZ,
      minRequiredBySpeed,
    );
    final upperBound = math.max(
      lowerBound + 6.0,
      GameConstants.maxRowSpacingZ + (currentSpeed - GameConstants.baseSpeed) * 0.25,
    );
    return lowerBound + _random.nextDouble() * (upperBound - lowerBound);
  }

  /// Resets spawner state for a fresh run.
  void reset() {
    _distanceUntilNextSpawn = GameConstants.initialSpawnDelayZ;
    _lastPassableLanes = {
      GameConstants.minLane,
      GameConstants.centerLane,
      GameConstants.maxLane,
    };
  }
}
