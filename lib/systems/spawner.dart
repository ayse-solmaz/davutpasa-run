import 'dart:math' as math;

import '../data/obstacle_defs.dart';
import '../data/zone_defs.dart';
import '../entities/collectible.dart';
import '../entities/obstacle.dart';
import '../shared/constants.dart';

/// Combined row output returned by [FairSpawner.updateBatch].
class SpawnBatch {
  const SpawnBatch({this.obstacles = const [], this.collectibles = const []});

  final List<ObstacleEntity> obstacles;
  final List<CollectibleEntity> collectibles;

  bool get isEmpty => obstacles.isEmpty && collectibles.isEmpty;
}

/// Spawns obstacle rows and non-overlapping collectible formations while strictly
/// guaranteeing playability:
/// 1. No row ever has all 3 lanes impassable (at least 1 passable lane).
/// 2. Transitions between consecutive rows' passable lanes are always
///    physically reachable given the current speed and lane-switch duration.
/// 3. Consecutive LOW_JUMP and HIGH_DUCK obstacles on the same lane never form
///    an impossible jump/slide combo within insufficient recovery distance.
/// 4. Faster oncoming vehicles receive extra spacing and never stack onto
///    slower static obstacles in the same lane.
/// 5. Club Logo straight lines and jump arcs, BinBin, and 21co collectibles
///    never overlap obstacles and are always physically reachable.
class FairSpawner {
  FairSpawner({math.Random? random, List<ObstacleDef>? pool})
    : _random = random ?? math.Random(),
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

  /// Backward-compatible API returning only newly spawned obstacles.
  List<ObstacleEntity> update({
    required double deltaDistance,
    required double currentSpeed,
    ZoneDef? zone,
  }) {
    return updateBatch(
      deltaDistance: deltaDistance,
      currentSpeed: currentSpeed,
      zone: zone,
    ).obstacles;
  }

  /// Advances spawn distance and returns newly spawned obstacles + collectibles.
  SpawnBatch updateBatch({
    required double deltaDistance,
    required double currentSpeed,
    ZoneDef? zone,
  }) {
    _distanceUntilNextSpawn -= deltaDistance;
    if (_distanceUntilNextSpawn > 0.0) {
      return const SpawnBatch();
    }

    final obstacles = _spawnRow(currentSpeed, zone);
    final nextSpacing = _computeNextRowSpacing(currentSpeed, obstacles);
    final collectibles = _spawnCollectiblesForRow(
      rowObstacles: obstacles,
      rowSpacingZ: nextSpacing,
    );

    _lastRowSpacingZ = nextSpacing;
    _distanceUntilNextSpawn = nextSpacing;
    return SpawnBatch(obstacles: obstacles, collectibles: collectibles);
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
      final safeDef = _pickSafeActionDef(
        lane: guaranteedSafeLane,
        zone: zone,
        allowOppositeCombo: _lastRowSpacingZ >= minActionRecoveryZ,
      );
      if (safeDef != null) {
        rowObstacles.add(
          _spawnObstacle(safeDef, guaranteedSafeLane, currentSpeed),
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
        rowObstacles.add(_spawnObstacle(def, lane, currentSpeed));
        nextLaneHeightType[lane] = def.heightType;
        nextLaneWasStatic[lane] = !def.isMovingVehicle;
        if (def.heightType != ObstacleHeightType.highBlock) {
          passableLanes.add(lane);
        }
      }
    } else {
      for (var i = 0; i < obstacleCount && i < otherLanes.length; i++) {
        final lane = otherLanes[i];
        final def = _pickDefForLane(
          lane: lane,
          zone: zone,
          allowOppositeCombo: _lastRowSpacingZ >= minActionRecoveryZ,
        );
        rowObstacles.add(_spawnObstacle(def, lane, currentSpeed));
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

  /// Creates [def] on [lane] so it reaches the player together with its row.
  ///
  /// Moving vehicles approach faster than the world scrolls. Spawned at
  /// [GameConstants.spawnZ] they would catch up with the rows ahead of them and
  /// could close every lane at once. Instead each vehicle keeps a fixed speed
  /// ratio to the world and starts that much further back (beyond the horizon,
  /// where it is not drawn yet), so it arrives exactly when its row does.
  ObstacleEntity _spawnObstacle(
    ObstacleDef def,
    int lane,
    double currentSpeed,
  ) {
    if (!def.isMovingVehicle || currentSpeed <= 0.0) {
      return ObstacleEntity(def: def, lane: lane, z: GameConstants.spawnZ);
    }
    final ratio =
        ObstacleEntity(
          def: def,
          lane: lane,
          z: GameConstants.spawnZ,
        ).approachSpeedFor(currentSpeed) /
        currentSpeed;
    return ObstacleEntity(
      def: def,
      lane: lane,
      z: GameConstants.spawnZ * ratio,
      approachRatio: ratio,
    );
  }

  /// Generates non-overlapping Club Logo lines/arcs and rare power-ups on
  /// guaranteed-safe lanes for [rowObstacles].
  List<CollectibleEntity> _spawnCollectiblesForRow({
    required List<ObstacleEntity> rowObstacles,
    required double rowSpacingZ,
  }) {
    final collectibles = <CollectibleEntity>[];
    final occupiedByLane = <int, ObstacleEntity>{
      for (final o in rowObstacles) o.lane: o,
    };
    final openLanes = _allLanes
        .where((lane) => !occupiedByLane.containsKey(lane))
        .toList();
    final lowJumpLanes = rowObstacles
        .where((o) => o.def.heightType == ObstacleHeightType.lowJump)
        .map((o) => o.lane)
        .toList();

    final usedCollectibleLanes = <int>{};

    // 1. Spawn Club Logo formation (jump arc over a LOW_JUMP lane, or straight line on an open lane).
    if (_random.nextDouble() < GameConstants.clubLogoSpawnChance) {
      final preferArc =
          _random.nextDouble() < GameConstants.clubLogoJumpArcChance;

      if (preferArc && lowJumpLanes.isNotEmpty) {
        final arcLane = lowJumpLanes[_random.nextInt(lowJumpLanes.length)];
        usedCollectibleLanes.add(arcLane);
        _addJumpArcLogos(
          out: collectibles,
          lane: arcLane,
          centerZ: GameConstants.spawnZ,
        );
      } else if (openLanes.isNotEmpty) {
        final lineLane = openLanes[_random.nextInt(openLanes.length)];
        usedCollectibleLanes.add(lineLane);
        if (preferArc) {
          _addJumpArcLogos(
            out: collectibles,
            lane: lineLane,
            centerZ: GameConstants.spawnZ,
          );
        } else {
          _addStraightLineLogos(
            out: collectibles,
            lane: lineLane,
            startZ: GameConstants.spawnZ - GameConstants.clubLogoSpacingZ,
            maxSpanZ: rowSpacingZ * 0.6,
          );
        }
      }
    }

    // 2. Spawn rare BinBin or 21co Coffee on a completely open, unused lane.
    final remainingOpenLanes = openLanes
        .where((lane) => !usedCollectibleLanes.contains(lane))
        .toList();
    if (remainingOpenLanes.isNotEmpty) {
      final powerupRoll = _random.nextDouble();
      if (powerupRoll < GameConstants.binbinMapSpawnChance) {
        final lane =
            remainingOpenLanes[_random.nextInt(remainingOpenLanes.length)];
        collectibles.add(
          CollectibleEntity(
            type: CollectibleType.binbin,
            lane: lane,
            z: GameConstants.spawnZ,
          ),
        );
      } else if (powerupRoll <
          GameConstants.binbinMapSpawnChance +
              GameConstants.coffeeMapSpawnChance) {
        final lane =
            remainingOpenLanes[_random.nextInt(remainingOpenLanes.length)];
        collectibles.add(
          CollectibleEntity(
            type: CollectibleType.coffee21co,
            lane: lane,
            z: GameConstants.spawnZ,
          ),
        );
      }
    }

    return collectibles;
  }

  void _addStraightLineLogos({
    required List<CollectibleEntity> out,
    required int lane,
    required double startZ,
    required double maxSpanZ,
  }) {
    final maxBySpace = (maxSpanZ / GameConstants.clubLogoSpacingZ)
        .floor()
        .clamp(
          GameConstants.clubLogoLineMinCount,
          GameConstants.clubLogoLineMaxCount,
        );
    final range = math.max(
      1,
      maxBySpace - GameConstants.clubLogoLineMinCount + 1,
    );
    final count = GameConstants.clubLogoLineMinCount + _random.nextInt(range);
    for (var i = 0; i < count; i++) {
      out.add(
        CollectibleEntity(
          type: CollectibleType.clubLogo,
          lane: lane,
          z: startZ + i * GameConstants.clubLogoSpacingZ,
          jumpHeight: 0.0,
        ),
      );
    }
  }

  void _addJumpArcLogos({
    required List<CollectibleEntity> out,
    required int lane,
    required double centerZ,
  }) {
    const count = GameConstants.clubLogoArcCount;
    const half = (count - 1) / 2.0;
    for (var i = 0; i < count; i++) {
      final normalized = (i - half) / half; // -1.0 .. 1.0
      final parabola = 1.0 - normalized * normalized; // 0 .. 1 .. 0
      final height = parabola * GameConstants.clubLogoArcPeakHeight;
      final zOffset = (i - half) * GameConstants.clubLogoSpacingZ;
      out.add(
        CollectibleEntity(
          type: CollectibleType.clubLogo,
          lane: lane,
          z: centerZ + zOffset,
          jumpHeight: height,
        ),
      );
    }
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
      if (!allowOppositeCombo &&
          _isOppositeVerticalAction(prevType, def.heightType)) {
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
    final minRequiredBySpeed =
        currentSpeed *
        (GameConstants.laneSwitchDuration +
            GameConstants.reactionBufferSeconds);
    var lowerBound = math.max(GameConstants.minRowSpacingZ, minRequiredBySpeed);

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
