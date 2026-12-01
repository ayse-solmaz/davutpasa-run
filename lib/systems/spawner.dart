import 'dart:math' as math;

import '../core/constants.dart';
import '../data/obstacle_defs.dart';
import '../data/zone_defs.dart';
import '../entities/obstacle.dart';

/// Spawns obstacle rows while strictly guaranteeing playability:
/// 1. No row ever has all 3 lanes impassable (at least 1 passable lane).
/// 2. Transitions between consecutive rows' passable lanes are always
///    physically reachable given the current speed and lane-switch duration.
/// 3. Consecutive LOW_JUMP and HIGH_DUCK obstacles on the same lane never form
///    an impossible jump/slide combo within insufficient recovery distance.
/// 4. Faster oncoming vehicles receive extra spacing and never stack onto
///    slower static obstacles in the same lane.
class FairSpawner {
  FairSpawner({
    math.Random? random,
    List<ObstacleDef>? pool,
  })  : _random = random ?? math.Random(),
        _fallbackPool = pool ?? ObstacleDefs.phaseOnePool;

  static const List<int> _allLanes = [
    GameConstants.minLane,
    GameConstants.centerLane,
    GameConstants.maxLane,
  ];

  final math.Random _random;
  final List<ObstacleDef> _fallbackPool;

  double _distanceUntilNextSpawn = GameConstants.initialSpawnDelayZ;
  double _lastRowSpacingZ = GameConstants.initialSpawnDelayZ;
  Set<int> _lastPassableLanes = {
    GameConstants.minLane,
    GameConstants.centerLane,
    GameConstants.maxLane,
  };
  final Map<int, ObstacleHeightType?> _lastLaneHeightType = {
    GameConstants.minLane: null,
    GameConstants.centerLane: null,
    GameConstants.maxLane: null,
  };
  final Map<int, bool> _lastLaneWasStaticObstacle = {
    GameConstants.minLane: false,
    GameConstants.centerLane: false,
    GameConstants.maxLane: false,
  };

  /// Advances spawn distance and returns newly spawned obstacles for this tick.
  List<ObstacleEntity> update({
    required double deltaDistance,
    required double currentSpeed,
    ZoneDef? zone,
  }) {
    _distanceUntilNextSpawn -= deltaDistance;
    if (_distanceUntilNextSpawn > 0.0) {
      return const [];
    }

    final spawned = _spawnRow(currentSpeed, zone);
    _lastRowSpacingZ = _computeNextRowSpacing(currentSpeed, spawned);
    _distanceUntilNextSpawn = _lastRowSpacingZ;
    return spawned;
  }

  List<ObstacleEntity> _spawnRow(double currentSpeed, ZoneDef? zone) {
    final maxReachableSteps = _maxReachableLaneSteps(currentSpeed);
    final minActionRecoveryZ = _minActionComboSpacingZ(currentSpeed);

    final reachableLanes = _allLanes.where((candidate) {
      return _lastPassableLanes.any(
        (prev) => (candidate - prev).abs() <= maxReachableSteps,
      );
    }).toList();

    final guaranteedSafeLane = reachableLanes.isNotEmpty
        ? reachableLanes[_random.nextInt(reachableLanes.length)]
        : _lastPassableLanes.first;

    final roll = _random.nextDouble();
    final int obstacleCount;
    if (roll < GameConstants.threeObstacleRowChance) {
      obstacleCount = 3;
    } else if (roll <
        GameConstants.threeObstacleRowChance +
            GameConstants.twoObstacleRowChance) {
      obstacleCount = 2;
    } else {
      obstacleCount = 1;
    }

    final otherLanes = _allLanes.where((l) => l != guaranteedSafeLane).toList()
      ..shuffle(_random);

    final rowObstacles = <ObstacleEntity>[];
    final passableLanes = <int>{guaranteedSafeLane};
    final nextLaneHeightType = <int, ObstacleHeightType?>{
      GameConstants.minLane: null,
      GameConstants.centerLane: null,
      GameConstants.maxLane: null,
    };
    final nextLaneWasStatic = <int, bool>{
      GameConstants.minLane: false,
      GameConstants.centerLane: false,
      GameConstants.maxLane: false,
    };

    if (obstacleCount == 3) {
      // guaranteedSafeLane may only receive a passable (lowJump/highDuck)
      // obstacle that does not conflict with the previous row's vertical action.
      final safeDef = _pickSafeActionDef(
        lane: guaranteedSafeLane,
        zone: zone,
        allowOppositeCombo: _lastRowSpacingZ >= minActionRecoveryZ,
      );
      if (safeDef != null) {
        rowObstacles.add(
          ObstacleEntity(
            def: safeDef,
            lane: guaranteedSafeLane,
            z: GameConstants.spawnZ,
          ),
        );
        nextLaneHeightType[guaranteedSafeLane] = safeDef.heightType;
        nextLaneWasStatic[guaranteedSafeLane] = !safeDef.isMovingVehicle;
      }

      for (final lane in otherLanes) {
        final def = _pickDefForLane(
          lane: lane,
          zone: zone,
          allowOppositeCombo: _lastRowSpacingZ >= minActionRecoveryZ,
        );
        rowObstacles.add(
          ObstacleEntity(def: def, lane: lane, z: GameConstants.spawnZ),
        );
        nextLaneHeightType[lane] = def.heightType;
        nextLaneWasStatic[lane] = !def.isMovingVehicle;
        if (def.heightType != ObstacleHeightType.highBlock) {
          passableLanes.add(lane);
        }
      }
    } else {
      // guaranteedSafeLane remains completely open.
      for (var i = 0; i < obstacleCount && i < otherLanes.length; i++) {
        final lane = otherLanes[i];
        final def = _pickDefForLane(
          lane: lane,
          zone: zone,
          allowOppositeCombo: _lastRowSpacingZ >= minActionRecoveryZ,
        );
        rowObstacles.add(
          ObstacleEntity(def: def, lane: lane, z: GameConstants.spawnZ),
        );
        nextLaneHeightType[lane] = def.heightType;
        nextLaneWasStatic[lane] = !def.isMovingVehicle;
        if (def.heightType != ObstacleHeightType.highBlock) {
          passableLanes.add(lane);
        }
      }
      for (var i = obstacleCount; i < otherLanes.length; i++) {
        passableLanes.add(otherLanes[i]);
      }
    }

    _lastPassableLanes = passableLanes;
    _lastLaneHeightType
      ..clear()
      ..addAll(nextLaneHeightType);
    _lastLaneWasStaticObstacle
      ..clear()
      ..addAll(nextLaneWasStatic);

    return rowObstacles;
  }

  List<ObstacleDef> _candidatePool(ZoneDef? zone) {
    if (zone == null) {
      return _fallbackPool;
    }
    final useZoneSpecific =
        _random.nextDouble() < GameConstants.zoneSpecificObstacleChance;
    if (useZoneSpecific && zone.zoneObstacles.isNotEmpty) {
      return zone.zoneObstacles;
    }
    return zone.commonObstacles.isNotEmpty
        ? zone.commonObstacles
        : zone.zoneObstacles;
  }

  List<ObstacleDef> _allZoneObstacles(ZoneDef? zone) {
    if (zone == null) {
      return _fallbackPool;
    }
    return [...zone.zoneObstacles, ...zone.commonObstacles];
  }

  ObstacleDef? _pickSafeActionDef({
    required int lane,
    required ZoneDef? zone,
    required bool allowOppositeCombo,
  }) {
    final prevType = _lastLaneHeightType[lane];
    final candidates = _allZoneObstacles(zone).where((def) {
      if (def.heightType == ObstacleHeightType.highBlock) {
        return false;
      }
      if (!allowOppositeCombo && _isOppositeVerticalAction(prevType, def.heightType)) {
        return false;
      }
      return true;
    }).toList();

    if (candidates.isEmpty) {
      return null;
    }
    return candidates[_random.nextInt(candidates.length)];
  }

  ObstacleDef _pickDefForLane({
    required int lane,
    required ZoneDef? zone,
    required bool allowOppositeCombo,
  }) {
    final prevType = _lastLaneHeightType[lane];
    final prevWasStatic = _lastLaneWasStaticObstacle[lane] ?? false;

    bool isAllowed(ObstacleDef def) {
      if (!allowOppositeCombo &&
          _isOppositeVerticalAction(prevType, def.heightType)) {
        return false;
      }
      // Prevent a faster moving vehicle from overtaking a slower static
      // obstacle spawned directly ahead in the same lane.
      if (def.isMovingVehicle && prevWasStatic) {
        return false;
      }
      return true;
    }

    final preferred = _candidatePool(zone).where(isAllowed).toList();
    if (preferred.isNotEmpty) {
      return preferred[_random.nextInt(preferred.length)];
    }

    final fallback = _allZoneObstacles(zone).where(isAllowed).toList();
    if (fallback.isNotEmpty) {
      return fallback[_random.nextInt(fallback.length)];
    }

    final pool = _allZoneObstacles(zone);
    return pool[_random.nextInt(pool.length)];
  }

  bool _isOppositeVerticalAction(
    ObstacleHeightType? previous,
    ObstacleHeightType next,
  ) {
    return (previous == ObstacleHeightType.lowJump &&
            next == ObstacleHeightType.highDuck) ||
        (previous == ObstacleHeightType.highDuck &&
            next == ObstacleHeightType.lowJump);
  }

  int _maxReachableLaneSteps(double currentSpeed) {
    final minSpacingTime = _lastRowSpacingZ / currentSpeed;
    final usableTime = minSpacingTime - GameConstants.reactionBufferSeconds;
    if (usableTime >= GameConstants.laneSwitchDuration * 2) {
      return 2;
    }
    return 1;
  }

  double _minActionComboSpacingZ(double currentSpeed) {
    final longestVerticalAction = math.max(
      GameConstants.estimatedJumpDuration,
      GameConstants.slideDuration,
    );
    return currentSpeed *
        (longestVerticalAction + GameConstants.actionComboBufferSeconds);
  }

  double _computeNextRowSpacing(
    double currentSpeed,
    List<ObstacleEntity> spawnedRow,
  ) {
    final minRequiredBySpeed = currentSpeed *
        (GameConstants.laneSwitchDuration +
            GameConstants.reactionBufferSeconds);
    var lowerBound = math.max(
      GameConstants.minRowSpacingZ,
      minRequiredBySpeed,
    );

    final hasMovingVehicle = spawnedRow.any((o) => o.def.isMovingVehicle);
    if (hasMovingVehicle) {
      lowerBound += GameConstants.vehicleExtraRowSpacingZ;
    }

    final hasVerticalAction = spawnedRow.any(
      (o) =>
          o.def.heightType == ObstacleHeightType.lowJump ||
          o.def.heightType == ObstacleHeightType.highDuck,
    );
    if (hasVerticalAction) {
      lowerBound = math.max(
        lowerBound,
        currentSpeed *
            (GameConstants.slideDuration * 0.65 +
                GameConstants.reactionBufferSeconds),
      );
    }

    final upperBound = math.max(
      lowerBound + 6.0,
      GameConstants.maxRowSpacingZ +
          (currentSpeed - GameConstants.baseSpeed) * 0.25 +
          (hasMovingVehicle ? GameConstants.vehicleExtraRowSpacingZ : 0.0),
    );
    return lowerBound + _random.nextDouble() * (upperBound - lowerBound);
  }

  /// Resets spawner state for a fresh run.
  void reset() {
    _distanceUntilNextSpawn = GameConstants.initialSpawnDelayZ;
    _lastRowSpacingZ = GameConstants.initialSpawnDelayZ;
    _lastPassableLanes = {
      GameConstants.minLane,
      GameConstants.centerLane,
      GameConstants.maxLane,
    };
    for (final lane in _allLanes) {
      _lastLaneHeightType[lane] = null;
      _lastLaneWasStaticObstacle[lane] = false;
    }
  }
}
