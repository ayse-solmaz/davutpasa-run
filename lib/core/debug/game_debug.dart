part of '../game.dart';

/// Debug-only shortcuts (keyboard N/G/V/B/O and HUD debug chips).
/// Every method is a no-op in release builds or outside an active run.
extension DavutpasaRunGameDebug on DavutpasaRunGame {
  /// Advances 400m to the next zone.
  void debugSkipToNextZone() {
    if (!kDebugMode || !gameState.isPlaying) {
      return;
    }
    const skipMeters = GameConstants.debugZoneSkipMeters;
    final nextDistance = gameState.distance + skipMeters;
    _zoneManager.update(distanceMeters: nextDistance, dt: 0.016);
    _obstacles.clear();
    _collectibles.clear();
    _spawner.reset();
    _sideProps.seed(_zoneManager.currentZone);
    _ambientCrowd.seedInitial(_zoneManager.currentZone);

    final activeZone = _zoneManager.currentZone;
    if (activeZone.id != _lastRecordedZoneId) {
      _lastRecordedZoneId = activeZone.id;
      _sideProps.addTransitionGate(activeZone, z: 62.0);
      unawaited(_audio.play(SfxType.zone));
      _missions.recordZoneReached(activeZone.id);
    }

    final currentSpeed = _difficultyCurve.speedForDistance(
      nextDistance,
      loopSpeedMultiplier: _zoneManager.loopSpeedMultiplier,
    );
    gameState.advance(
      deltaDistance: skipMeters,
      dt: 0.016,
      currentSpeed: currentSpeed,
      activeMultiplier: _progression.activeMultiplier,
      zoneName: activeZone.name,
      zoneSubtitle: activeZone.subtitle,
      zoneAccent: activeZone.palette.accent,
      loopCount: _zoneManager.loopCount,
      bannerTitle: _zoneManager.bannerTitle,
      bannerSubtitle: _zoneManager.bannerSubtitle,
      bannerOpacity: _zoneManager.bannerOpacity,
    );
    _progression.syncToState();
  }

  /// Activates both BinBin and 21co simultaneously for HUD testing.
  void debugActivateAllPowerUps() {
    if (!kDebugMode || !gameState.isPlaying) {
      return;
    }
    if (_powerUps.binbinInventory == 0) {
      _powerUps.addBinbinToInventory();
    }
    _powerUps.activateBinbin();
    _powerUps.activateCoffee();
    _player.setBinbinActive(true);
    _progression.syncToState();
  }

  /// Places one vehicle archetype across all 3 lanes at clear viewing distance
  /// so all 3 directional sprites and labels can be inspected.
  void debugCycleVehicleShowcase() {
    if (!kDebugMode || !gameState.isPlaying) {
      return;
    }
    const showcaseVehicles = [
      ObstacleDefs.bus41AT,
      ObstacleDefs.campusRing,
      ObstacleDefs.metroM1A,
    ];
    _debugVehicleShowcaseIndex++;
    if (_debugVehicleShowcaseIndex >= showcaseVehicles.length) {
      _debugVehicleShowcaseIndex = -1;
      _obstacles.clear();
      return;
    }
    final vehicleDef = showcaseVehicles[_debugVehicleShowcaseIndex];
    _obstacles
      ..clear()
      ..addAll([
        ObstacleEntity(def: vehicleDef, lane: GameConstants.minLane, z: 16.0),
        ObstacleEntity(def: vehicleDef, lane: GameConstants.centerLane, z: 16.0),
        ObstacleEntity(def: vehicleDef, lane: GameConstants.maxLane, z: 16.0),
      ]);
    _collectibles.clear();
  }

  /// Parked bus showcase (KEYCODE_B): while the run keeps going, places a
  /// ramped chain in the player's lane and a chain without ramp next to it,
  /// to try climbing, running on roofs and hopping across.
  void debugSpawnParkedBusShowcase() {
    if (!kDebugMode || !gameState.isPlaying) {
      return;
    }
    final lane = _player.targetLane;
    final sideLane = lane == GameConstants.maxLane ? lane - 1 : lane + 1;
    const bus = ObstacleDefs.parkedBus41AT;
    const ring = ObstacleDefs.parkedRing;
    const gap = GameConstants.parkedBusCouplingGapZ;
    const ramp = GameConstants.parkedBusRampDepth;

    List<ObstacleEntity> chain(
      int chainLane,
      double nearZ,
      List<ObstacleDef> defs, {
      required double rampDepth,
    }) {
      var z = nearZ;
      return [
        for (var i = 0; i < defs.length; i++)
          () {
            final entity = ObstacleEntity(
              def: defs[i],
              lane: chainLane,
              z: z + defs[i].depth * 0.5,
              rampDepth: i == 0 ? rampDepth : 0.0,
            );
            z += defs[i].depth + gap;
            return entity;
          }(),
      ];
    }

    _obstacles
      ..clear()
      ..addAll(
        chain(lane, 40.0 + ramp, const [bus, ring, bus], rampDepth: ramp),
      )
      ..addAll(
        chain(sideLane, 62.0, const [ring, bus, ring, bus], rampDepth: 0.0),
      );
    _collectibles.clear();
    _spawner.reset();
  }

  /// Obstacle showcase (KEYCODE_O): places HIGH_BLOCK barrier, LOW_JUMP
  /// low barrier + cone row, large student crowd, and glowing collectibles in clear view.
  void debugShowObstacleShowcase() {
    if (!kDebugMode || !gameState.isPlaying) {
      return;
    }
    _debugVehicleShowcaseIndex = 99;
    _obstacles
      ..clear()
      ..addAll([
        ObstacleEntity(def: ObstacleDefs.highBlockBarrier, lane: -1, z: 16.0),
        ObstacleEntity(def: ObstacleDefs.lowBarrier, lane: 0, z: 18.0),
        ObstacleEntity(def: ObstacleDefs.coneRow, lane: 1, z: 16.0),
        ObstacleEntity(def: ObstacleDefs.studentCrowdLarge, lane: -1, z: 38.0),
      ]);
    _collectibles
      ..clear()
      ..addAll([
        CollectibleEntity(type: CollectibleType.clubLogo, lane: 0, z: 12.0, jumpHeight: 35.0),
        CollectibleEntity(type: CollectibleType.clubLogo, lane: 0, z: 18.0, jumpHeight: 92.0),
        CollectibleEntity(type: CollectibleType.coffee21co, lane: 1, z: 32.0),
      ]);
  }
}
