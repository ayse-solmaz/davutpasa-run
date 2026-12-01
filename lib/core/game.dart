import 'dart:async';
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../assets/asset_registry.dart';
import '../data/character_defs.dart';
import '../data/obstacle_defs.dart';
import '../data/zone_defs.dart';
import '../entities/collectible.dart';
import '../entities/environment_prop.dart';
import '../entities/obstacle.dart';
import '../entities/player.dart';
import '../entities/powerup.dart';
import '../systems/ambient_crowd_system.dart';
import '../systems/audio_system.dart';
import '../systems/collision_handler.dart';
import '../systems/difficulty_curve.dart';
import '../systems/lane_system.dart';
import '../systems/mission_system.dart';
import '../systems/particle_system.dart';
import '../systems/save_system.dart';
import '../systems/spawner.dart';
import '../systems/zone_manager.dart';
import 'constants.dart';
import 'game_state.dart';
import 'perspective_projector.dart';

/// Core Flame game loop for Davutpasa Run (MVP Phases 1–4).
class DavutpasaRunGame extends FlameGame with KeyboardEvents {
  DavutpasaRunGame({
    SaveSystem? saveSystem,
    AudioSystem? audioSystem,
  })  : _saveSystem = saveSystem ?? SaveSystem(),
        _audio = audioSystem ?? AudioSystem() {
    _laneSystem = LaneSystem();
    _player = PlayerEntity(laneSystem: _laneSystem);
    _collisionHandler = CollisionHandler(
      onDirectHitCallback: _handleFatalCollision,
      onShieldAbsorbCallback: _handleShieldAbsorb,
      onCollectiblePickupCallback: _handleCollectiblePickup,
      onObstacleJumpOverCallback: _handleObstacleJumpOver,
    );
  }

  static const String mainMenuOverlayId = 'main_menu';
  static const String characterSelectOverlayId = 'character_select';
  static const String hudOverlayId = 'hud';
  static const String zoneBannerOverlayId = 'zone_banner';
  static const String pauseMenuOverlayId = 'pause_menu';
  static const String gameOverOverlayId = 'game_over';

  final GameState gameState = GameState();
  final PerspectiveProjector projector = PerspectiveProjector();
  final AssetRegistry assetRegistry = AssetRegistry();
  final DifficultyCurve _difficultyCurve = const DifficultyCurve();
  final FairSpawner _spawner = FairSpawner();
  final ZoneManager _zoneManager = ZoneManager();
  final PowerUpManager _powerUps = PowerUpManager();
  final MissionSystem _missions = MissionSystem();
  final ParticleSystem _particles = ParticleSystem();
  final AmbientCrowdSystem _ambientCrowd = AmbientCrowdSystem();
  final SaveSystem _saveSystem;
  final AudioSystem _audio;
  final math.Random _propRandom = math.Random();

  late final LaneSystem _laneSystem;
  late final PlayerEntity _player;
  late final CollisionHandler _collisionHandler;

  final List<ObstacleEntity> _obstacles = [];
  final List<CollectibleEntity> _collectibles = [];
  final List<EnvironmentPropEntity> _sideProps = [];
  double _groundScrollOffset = 0.0;
  double _groundTileScrollOffset = 0.0;
  double _distanceUntilNextSideProp = 0.0;
  ZoneId _lastRecordedZoneId = ZoneDefs.orderedZones.first.id;
  int _debugVehicleShowcaseIndex = -1;

  AudioSystem get audioSystem => _audio;

  int get _activeMultiplier =>
      _missions.permanentMultiplier * _powerUps.scoreMultiplier;

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    projector.updateViewport(Size(size.x, size.y));
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    projector.updateViewport(Size(size.x, size.y));
    await assetRegistry.loadFromManifest();
    await _loadPersistedProgress();
    _player.bindAnimations(
      assetRegistry,
      character: gameState.selectedCharacter,
    );
    unawaited(_audio.initialize());
    _seedInitialSideProps();
    _ambientCrowd.seedInitial(_zoneManager.currentZone);

    // Launch directly into the Main Menu unless a run was already started.
    if (gameState.isInMenu) {
      overlays.add(mainMenuOverlayId);
    }
  }

  @override
  void onRemove() {
    unawaited(_audio.dispose());
    super.onRemove();
  }

  /// Stops audio and pauses any active run when the app goes to background.
  void onAppPaused() {
    _audio.onAppPaused();
    if (gameState.isPlaying) {
      pauseGame(playClickSfx: false);
    }
  }

  /// Re-enables audio when the app returns to foreground.
  void onAppResumed() {
    _audio.onAppResumed();
  }

  Future<void> _loadPersistedProgress() async {
    try {
      final saved = await _saveSystem.load();
      _missions.restore(
        permanentMultiplier: saved.permanentMultiplier,
        savedMissions: saved.activeMissions,
      );
      _powerUps.setBinbinInventory(saved.binbinInventory);
      _audio.setEnabled(saved.soundEnabled);
      gameState.applyLoadedSave(
        walletLogos: saved.walletLogos,
        highScore: saved.highScore,
        permanentMultiplier: _missions.permanentMultiplier,
        binbinInventory: _powerUps.binbinInventory,
        selectedCharacterId: saved.selectedCharacterId,
        soundEnabled: saved.soundEnabled,
        missions: _missions.activeMissions,
      );
    } catch (_) {
      _syncProgressionToState();
    }
  }

  void _persistProgress() {
    final data = SaveData(
      walletLogos: gameState.walletLogos,
      highScore: gameState.highScore,
      permanentMultiplier: _missions.permanentMultiplier,
      binbinInventory: _powerUps.binbinInventory,
      activeMissions: _missions.serializeMissions(),
      selectedCharacterId: gameState.selectedCharacterId,
      soundEnabled: gameState.soundEnabled,
    );
    unawaited(_saveSystem.save(data));
  }

  void _syncProgressionToState() {
    gameState.syncProgression(
      permanentMultiplier: _missions.permanentMultiplier,
      activeMultiplier: _activeMultiplier,
      multiplierGainedThisRun: _missions.multiplierGainedThisRun,
      binbinInventory: _powerUps.binbinInventory,
      isBinbinActive: _powerUps.isBinbinActive,
      binbinProgress: _powerUps.binbinProgress,
      binbinRemaining: _powerUps.binbinRemaining,
      isCoffeeActive: _powerUps.isCoffeeActive,
      coffeeProgress: _powerUps.coffeeProgress,
      coffeeRemaining: _powerUps.coffeeRemaining,
      missions: _missions.activeMissions,
    );
  }

  void _seedInitialSideProps() {
    _sideProps.clear();
    for (var z = GameConstants.sidePropSpacingZ;
        z <= GameConstants.sidePropSpawnZ;
        z += GameConstants.sidePropSpacingZ) {
      _spawnSidePropPairAt(z);
    }
    _distanceUntilNextSideProp = GameConstants.sidePropSpacingZ;
  }

  void _spawnSidePropPairAt(double z) {
    final props = _zoneManager.currentZone.sideProps;
    if (props.isEmpty) {
      return;
    }
    final leftDef = props[_propRandom.nextInt(props.length)];
    final rightDef = props[_propRandom.nextInt(props.length)];
    _sideProps.add(
      EnvironmentPropEntity(
        def: leftDef,
        lane: GameConstants.sidePropLeftLane,
        z: z,
      ),
    );
    _sideProps.add(
      EnvironmentPropEntity(
        def: rightDef,
        lane: GameConstants.sidePropRightLane,
        z: z,
      ),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    final clampedDt = dt.clamp(0.0, 0.05);

    if (gameState.isInMenu || gameState.isPaused) {
      return;
    }

    if (kDebugMode && _debugVehicleShowcaseIndex >= 0) {
      _player.update(clampedDt);
    _particles.emitFootDust(
      dt: clampedDt,
      lane: _player.lane,
      z: _player.z,
      isGrounded: _player.isGrounded,
      isSliding: _player.isSliding,
    );
    _particles.update(clampedDt);
      return;
    }

    if (gameState.isGameOver) {
      _player.updateHitAnimation(clampedDt);
      return;
    }

    _powerUps.update(clampedDt);
    _player.setBinbinActive(_powerUps.isBinbinActive);

    final baseWorldSpeed = _difficultyCurve.speedForDistance(
      gameState.distance,
      loopSpeedMultiplier: _zoneManager.loopSpeedMultiplier,
    );
    final currentSpeed = baseWorldSpeed * _powerUps.speedMultiplier;
    final deltaDistance = currentSpeed * clampedDt;
    final nextDistance = gameState.distance + deltaDistance;

    _zoneManager.update(distanceMeters: nextDistance, dt: clampedDt);

    final activeZone = _zoneManager.currentZone;
    if (activeZone.id != _lastRecordedZoneId) {
      _lastRecordedZoneId = activeZone.id;
      _sideProps.add(
        EnvironmentPropEntity(
          def: activeZone.transitionGate,
          lane: 0.0,
          z: GameConstants.spawnZ,
        ),
      );
      unawaited(_audio.play(SfxType.zone));
      final leveledUp = _missions.recordZoneReached(activeZone.id);
      if (leveledUp) {
        _persistProgress();
      }
    }

    gameState.advance(
      deltaDistance: deltaDistance,
      dt: clampedDt,
      currentSpeed: currentSpeed,
      activeMultiplier: _activeMultiplier,
      zoneName: activeZone.name,
      zoneSubtitle: activeZone.subtitle,
      zoneAccent: activeZone.palette.accent,
      loopCount: _zoneManager.loopCount,
      bannerTitle: _zoneManager.bannerTitle,
      bannerSubtitle: _zoneManager.bannerSubtitle,
      bannerOpacity: _zoneManager.bannerOpacity,
    );
    _syncProgressionToState();

    _groundScrollOffset = (_groundScrollOffset + deltaDistance) %
        GameConstants.groundStripeIntervalZ;
    _groundTileScrollOffset = (_groundTileScrollOffset + deltaDistance) %
        GameConstants.groundTileDepthZ;

    _player.update(clampedDt);
    _particles.emitFootDust(
      dt: clampedDt,
      lane: _player.lane,
      z: _player.z,
      isGrounded: _player.isGrounded,
      isSliding: _player.isSliding,
    );
    _particles.update(clampedDt);

    for (final prop in _sideProps) {
      prop.update(clampedDt, currentSpeed);
    }
    _sideProps.removeWhere((p) => p.z < GameConstants.sidePropDespawnZ);

    _distanceUntilNextSideProp -= deltaDistance;
    if (_distanceUntilNextSideProp <= 0.0) {
      _spawnSidePropPairAt(GameConstants.sidePropSpawnZ);
      _distanceUntilNextSideProp += GameConstants.sidePropSpacingZ;
    }

    _ambientCrowd.update(
      dt: clampedDt,
      worldSpeed: currentSpeed,
      deltaDistance: deltaDistance,
      zone: activeZone,
    );

    for (final obstacle in _obstacles) {
      obstacle.update(clampedDt, currentSpeed);
    }
    _obstacles.removeWhere((o) => o.z < GameConstants.despawnZ);

    for (final item in _collectibles) {
      item.update(clampedDt, currentSpeed);
    }
    _collectibles.removeWhere((c) => c.collected || c.z < GameConstants.despawnZ);

    final batch = _spawner.updateBatch(
      deltaDistance: deltaDistance,
      currentSpeed: currentSpeed,
      zone: activeZone,
    );
    if (batch.obstacles.isNotEmpty) {
      _obstacles.addAll(batch.obstacles);
    }
    if (batch.collectibles.isNotEmpty) {
      _collectibles.addAll(batch.collectibles);
    }

    _collisionHandler.checkCollectibles(
      player: _player,
      collectibles: _collectibles,
    );
    _collisionHandler.checkCollisions(
      player: _player,
      obstacles: _obstacles,
      powerUps: _powerUps,
    );
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    _renderBackdropAndRoad(canvas);
    _renderDepthSortedEntities(canvas);
    _particles.render(canvas, projector);
    _renderColorGradeOverlay(canvas);
  }

  double _smoothstep(double edge0, double edge1, double x) {
    final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
  }

  double _fogFactorForZ(double z) {
    return _smoothstep(GameConstants.fogStartZ, GameConstants.fogEndZ, z) *
        GameConstants.maxEntityFogFactor;
  }

  double _spawnOpacityForZ(double z) {
    if (z <= GameConstants.spawnFadeFullZ) {
      return 1.0;
    }
    return 1.0 -
        _smoothstep(
          GameConstants.spawnFadeFullZ,
          GameConstants.spawnFadeStartZ,
          z,
        );
  }

  void _renderColorGradeOverlay(Canvas canvas) {
    final grade = _zoneManager.displayPalette.colorGradeOverlay;
    if (grade.a <= 0.004) {
      return;
    }
    canvas.drawRect(
      Rect.fromLTWH(0, 0, projector.viewportWidth, projector.viewportHeight),
      Paint()..color = grade,
    );
  }

  void _renderBackdropAndRoad(Canvas canvas) {
    final width = projector.viewportWidth;
    final height = projector.viewportHeight;
    final horizonY = projector.horizonY;
    final palette = _zoneManager.displayPalette;
    final transitionT = _zoneManager.transitionProgress;

    // 1. Sky layer (sky_zoneN sprite with cross-fade, or palette gradient fallback).
    final skyRect = Rect.fromLTWH(0, 0, width, horizonY + 2.0);
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [palette.skyTop, palette.skyBottom],
      ).createShader(skyRect);
    canvas.drawRect(skyRect, skyPaint);

    final prevSky = assetRegistry.getSprite(_zoneManager.previousZone.skyAssetKey);
    final currSky = assetRegistry.getSprite(_zoneManager.currentZone.skyAssetKey);
    if (prevSky != null && transitionT < 1.0) {
      prevSky.render(
        canvas,
        position: Vector2.zero(),
        size: Vector2(width, horizonY + 2.0),
        overridePaint: Paint()
          ..color = Color.fromRGBO(255, 255, 255, 1.0 - transitionT),
      );
    }
    if (currSky != null) {
      currSky.render(
        canvas,
        position: Vector2.zero(),
        size: Vector2(width, horizonY + 2.0),
        overridePaint: transitionT < 1.0
            ? (Paint()..color = Color.fromRGBO(255, 255, 255, transitionT))
            : null,
      );
    }

    // 2. Parallax skyline layer right above the horizon (skyline_zoneN or silhouette fallback).
    _renderSkylineLayer(
      canvas: canvas,
      width: width,
      horizonY: horizonY,
      palette: palette,
      transitionT: transitionT,
    );

    // 3. Campus outer ground below the horizon.
    final groundRect = Rect.fromLTWH(0, horizonY, width, height - horizonY);
    canvas.drawRect(groundRect, Paint()..color = palette.ground);

    const nearZ = GameConstants.despawnZ * 0.5;
    const farZ = GameConstants.roadHorizonZ;

    // 4. Left & right sidewalks (sidewalk_zoneN tiled or procedural paved band) + raised curbs.
    const roadEdge = GameConstants.roadHalfWidthLanes;
    const curbOuter = roadEdge + GameConstants.curbWidthLanes;
    const sidewalkOuter = curbOuter + GameConstants.sidewalkWidthLanes;

    _drawProjectedQuad(
      canvas: canvas,
      leftLane: -sidewalkOuter,
      rightLane: -curbOuter,
      nearZ: nearZ,
      farZ: farZ,
      color: palette.sidewalk,
    );
    _drawProjectedQuad(
      canvas: canvas,
      leftLane: curbOuter,
      rightLane: sidewalkOuter,
      nearZ: nearZ,
      farZ: farZ,
      color: palette.sidewalk,
    );

    _renderSidewalkTiles(
      canvas: canvas,
      leftLane: -sidewalkOuter,
      rightLane: -curbOuter,
      nearZ: nearZ,
      farZ: farZ,
    );
    _renderSidewalkTiles(
      canvas: canvas,
      leftLane: curbOuter,
      rightLane: sidewalkOuter,
      nearZ: nearZ,
      farZ: farZ,
    );

    // Curbs (bordür) separating sidewalks from the road.
    _drawProjectedQuad(
      canvas: canvas,
      leftLane: -curbOuter,
      rightLane: -roadEdge,
      nearZ: nearZ,
      farZ: farZ,
      color: palette.curb,
    );
    _drawProjectedQuad(
      canvas: canvas,
      leftLane: roadEdge,
      rightLane: curbOuter,
      nearZ: nearZ,
      farZ: farZ,
      color: palette.curb,
    );

    // 5. Road base + perspective ground_zone1..4 tiles.
    _drawProjectedQuad(
      canvas: canvas,
      leftLane: -roadEdge,
      rightLane: roadEdge,
      nearZ: nearZ,
      farZ: farZ,
      color: palette.road,
    );

    _renderPerspectiveGroundTiles(
      canvas: canvas,
      nearZ: nearZ,
      farZ: farZ,
      tintColor: palette.road,
    );

    // 6. Scrolling dashed lane dividers between (-1 | 0) and (0 | 1).
    const dividerLanes = [-0.5, 0.5];
    final stripePaint = Paint()
      ..color = palette.laneLine
      ..strokeCap = StrokeCap.round;

    for (var baseZ = GameConstants.roadHorizonZ;
        baseZ > nearZ;
        baseZ -= GameConstants.groundStripeIntervalZ) {
      final zFar = baseZ - _groundScrollOffset;
      final zNear = zFar - GameConstants.groundStripeLengthZ;
      if (zFar <= nearZ || zNear >= GameConstants.roadHorizonZ) {
        continue;
      }
      final clampedNear = zNear < nearZ ? nearZ : zNear;
      final clampedFar = zFar > GameConstants.roadHorizonZ
          ? GameConstants.roadHorizonZ
          : zFar;

      for (final dividerLane in dividerLanes) {
        final pNear = projector.project(lane: dividerLane, z: clampedNear);
        final pFar = projector.project(lane: dividerLane, z: clampedFar);
        stripePaint.strokeWidth = (4.0 * pNear.scale).clamp(1.0, 5.0);
        canvas.drawLine(pNear.offset, pFar.offset, stripePaint);
      }
    }

    // Solid outer road border lines converging at the horizon.
    final edgePaint = Paint()
      ..color = palette.laneLine.withValues(alpha: 0.78)
      ..strokeWidth = 2.0;
    for (final edgeLane in [-roadEdge, roadEdge]) {
      final pNear = projector.project(lane: edgeLane, z: nearZ);
      final pFar = projector.project(lane: edgeLane, z: farZ);
      canvas.drawLine(pNear.offset, pFar.offset, edgePaint);
    }

    // 7. Soft atmospheric horizon fog band blending distant road & skyline seamlessly.
    final fogBandRect = Rect.fromLTWH(0, horizonY - 26.0, width, 74.0);
    canvas.drawRect(
      fogBandRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette.fogColor.withValues(alpha: 0.0),
            palette.fogColor.withValues(alpha: 0.72),
            palette.fogColor.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.42, 1.0],
        ).createShader(fogBandRect),
    );
  }

  void _renderSkylineLayer({
    required Canvas canvas,
    required double width,
    required double horizonY,
    required ZonePalette palette,
    required double transitionT,
  }) {
    final skylineH = projector.viewportHeight * GameConstants.skylineHeightRatio;
    final topY = horizonY - skylineH;
    final parallaxShift =
        (-_player.lane * 18.0 - gameState.distance * GameConstants.skylineParallaxFactor);

    final currSkyline =
        assetRegistry.getSprite(_zoneManager.currentZone.skylineAssetKey);
    final prevSkyline =
        assetRegistry.getSprite(_zoneManager.previousZone.skylineAssetKey);

    if (currSkyline != null || prevSkyline != null) {
      final tileW = math.max(width, skylineH * 3.0);
      final offset = ((parallaxShift % tileW) + tileW) % tileW;

      void drawTiled(Sprite sprite, double alpha) {
        final paint = alpha < 0.99
            ? (Paint()..color = Color.fromRGBO(255, 255, 255, alpha))
            : null;
        for (var x = -offset; x < width; x += tileW) {
          sprite.render(
            canvas,
            position: Vector2(x, topY),
            size: Vector2(tileW + 1.0, skylineH + 2.0),
            overridePaint: paint,
          );
        }
      }

      if (prevSkyline != null && transitionT < 1.0) {
        drawTiled(prevSkyline, 1.0 - transitionT);
      }
      if (currSkyline != null) {
        drawTiled(currSkyline, transitionT);
      }
      return;
    }

    // Procedural campus skyline silhouette fallback (seamless horizontal repeat).
    final silhouetteColor =
        Color.lerp(palette.fogColor, palette.skyTop, 0.45) ?? palette.fogColor;
    final silhouettePaint = Paint()
      ..color = silhouetteColor.withValues(alpha: 0.65);
    const segmentW = 64.0;
    final shift = ((parallaxShift % (segmentW * 6)) + segmentW * 6) % (segmentW * 6);
    const heights = [0.42, 0.72, 0.55, 0.88, 0.48, 0.64];
    for (var i = -2; i < (width / segmentW).ceil() + 3; i++) {
      final idx = ((i % heights.length) + heights.length) % heights.length;
      final h = skylineH * heights[idx];
      final x = i * segmentW - (shift % segmentW);
      canvas.drawRect(
        Rect.fromLTWH(x, horizonY - h, segmentW - 4.0, h + 2.0),
        silhouettePaint,
      );
    }
  }

  void _renderSidewalkTiles({
    required Canvas canvas,
    required double leftLane,
    required double rightLane,
    required double nearZ,
    required double farZ,
  }) {
    final sprite =
        assetRegistry.getSprite(_zoneManager.currentZone.sidewalkAssetKey);
    if (sprite == null) {
      return;
    }
    for (var baseZ = farZ + GameConstants.groundTileDepthZ;
        baseZ > nearZ;
        baseZ -= GameConstants.groundTileDepthZ) {
      final stripFarZ = baseZ - _groundTileScrollOffset;
      final stripNearZ = stripFarZ - GameConstants.groundTileDepthZ;
      if (stripFarZ <= nearZ || stripNearZ >= farZ) {
        continue;
      }
      final clampedNear = stripNearZ < nearZ ? nearZ : stripNearZ;
      final clampedFar = stripFarZ > farZ ? farZ : stripFarZ;

      final nl = projector.project(lane: leftLane, z: clampedNear);
      final nr = projector.project(lane: rightLane, z: clampedNear);
      final fr = projector.project(lane: rightLane, z: clampedFar);
      final fl = projector.project(lane: leftLane, z: clampedFar);

      final stripH = (nl.screenY - fl.screenY).abs();
      final stripW = (nr.screenX - nl.screenX).abs();
      if (stripH < 1.0 || stripW < 2.0) {
        continue;
      }

      final clipPath = Path()
        ..moveTo(nl.screenX, nl.screenY)
        ..lineTo(nr.screenX, nr.screenY)
        ..lineTo(fr.screenX, fr.screenY)
        ..lineTo(fl.screenX, fl.screenY)
        ..close();

      canvas.save();
      canvas.clipPath(clipPath);
      sprite.render(
        canvas,
        position: Vector2(math.min(nl.screenX, fl.screenX), fl.screenY),
        size: Vector2(stripW + 4.0, stripH + 2.0),
      );
      canvas.restore();
    }
  }

  void _renderPerspectiveGroundTiles({
    required Canvas canvas,
    required double nearZ,
    required double farZ,
    required Color tintColor,
  }) {
    final groundSprite =
        assetRegistry.getSprite(_zoneManager.currentZone.groundAssetKey);
    if (groundSprite == null) {
      return;
    }

    const leftLane = -GameConstants.roadHalfWidthLanes;
    const rightLane = GameConstants.roadHalfWidthLanes;
    final tintPaint = Paint()
      ..color = tintColor.withValues(alpha: GameConstants.groundTileTintAlpha);

    for (var baseZ = farZ + GameConstants.groundTileDepthZ;
        baseZ > nearZ;
        baseZ -= GameConstants.groundTileDepthZ) {
      final stripFarZ = baseZ - _groundTileScrollOffset;
      final stripNearZ = stripFarZ - GameConstants.groundTileDepthZ;
      if (stripFarZ <= nearZ || stripNearZ >= farZ) {
        continue;
      }

      final clampedNear = stripNearZ < nearZ ? nearZ : stripNearZ;
      final clampedFar = stripFarZ > farZ ? farZ : stripFarZ;

      final nl = projector.project(lane: leftLane, z: clampedNear);
      final nr = projector.project(lane: rightLane, z: clampedNear);
      final fr = projector.project(lane: rightLane, z: clampedFar);
      final fl = projector.project(lane: leftLane, z: clampedFar);

      final stripHeight = (nl.screenY - fl.screenY).abs();
      final stripWidth = (nr.screenX - nl.screenX).abs();
      if (stripHeight < 1.0 || stripWidth < 2.0) {
        continue;
      }

      final clipPath = Path()
        ..moveTo(nl.screenX, nl.screenY)
        ..lineTo(nr.screenX, nr.screenY)
        ..lineTo(fr.screenX, fr.screenY)
        ..lineTo(fl.screenX, fl.screenY)
        ..close();

      canvas.save();
      canvas.clipPath(clipPath);

      final tileWidth = stripWidth / GameConstants.laneCount;
      for (var tileIndex = 0; tileIndex < GameConstants.laneCount; tileIndex++) {
        groundSprite.render(
          canvas,
          position: Vector2(nl.screenX + tileIndex * tileWidth, fl.screenY),
          size: Vector2(tileWidth + 1.0, stripHeight + 1.0),
        );
      }

      canvas.drawPath(clipPath, tintPaint);
      canvas.restore();
    }
  }

  void _drawProjectedQuad({
    required Canvas canvas,
    required double leftLane,
    required double rightLane,
    required double nearZ,
    required double farZ,
    required Color color,
  }) {
    final nearLeft = projector.project(lane: leftLane, z: nearZ);
    final nearRight = projector.project(lane: rightLane, z: nearZ);
    final farRight = projector.project(lane: rightLane, z: farZ);
    final farLeft = projector.project(lane: leftLane, z: farZ);

    final path = Path()
      ..moveTo(nearLeft.screenX, nearLeft.screenY)
      ..lineTo(nearRight.screenX, nearRight.screenY)
      ..lineTo(farRight.screenX, farRight.screenY)
      ..lineTo(farLeft.screenX, farLeft.screenY)
      ..close();

    canvas.drawPath(path, Paint()..color = color);
  }

  void _renderDepthSortedEntities(Canvas canvas) {
    final fogColor = _zoneManager.displayPalette.fogColor;
    final drawItems = <_DepthDrawItem>[
      for (final prop in _sideProps)
        _DepthDrawItem(
          z: prop.z,
          draw: () => prop.render(
            canvas,
            projector,
            assetRegistry,
            opacity: _spawnOpacityForZ(prop.z),
            fogColor: fogColor,
            fogFactor: _fogFactorForZ(prop.z),
          ),
        ),
      for (final item in _collectibles)
        if (!item.collected)
          _DepthDrawItem(
            z: item.z,
            draw: () => item.render(
              canvas,
              projector,
              assetRegistry,
              opacity: _spawnOpacityForZ(item.z),
              fogColor: fogColor,
              fogFactor: _fogFactorForZ(item.z),
            ),
          ),
      for (final obstacle in _obstacles)
        _DepthDrawItem(
          z: obstacle.z,
          draw: () => obstacle.render(
            canvas,
            projector,
            assetRegistry,
            opacity: _spawnOpacityForZ(obstacle.z),
            fogColor: fogColor,
            fogFactor: _fogFactorForZ(obstacle.z),
          ),
        ),
      _DepthDrawItem(
        z: _player.z,
        draw: () => _player.render(canvas, projector, assetRegistry),
      ),
    ];

    _ambientCrowd.collectDrawEntries(
      addItem: (z, draw) => drawItems.add(_DepthDrawItem(z: z, draw: draw)),
      canvas: canvas,
      projector: projector,
      assets: assetRegistry,
      opacityForZ: _spawnOpacityForZ,
      fogColor: fogColor,
      fogFactorForZ: _fogFactorForZ,
    );

    drawItems.sort((a, b) => b.z.compareTo(a.z));

    for (final item in drawItems) {
      item.draw();
    }
  }

  void _handleCollectiblePickup(CollectibleEntity item) {
    _particles.emitPickupBurst(
      lane: item.lane.toDouble(),
      z: item.z,
      jumpHeight: item.jumpHeight,
      color: item.glowColor,
    );
    switch (item.type) {
      case CollectibleType.clubLogo:
        unawaited(_audio.play(SfxType.collectLogo));
        gameState.recordLogoPickup();
        _missions.recordLogoCollected();
      case CollectibleType.binbin:
        unawaited(_audio.play(SfxType.collectLogo));
        _powerUps.addBinbinToInventory();
      case CollectibleType.coffee21co:
        unawaited(_audio.play(SfxType.coffee));
        _powerUps.activateCoffee();
        _missions.recordCoffeeCollected();
    }
    _syncProgressionToState();
    _persistProgress();
  }

  void _handleObstacleJumpOver(ObstacleEntity obstacle) {
    _missions.recordObstacleJumpedOver();
    _syncProgressionToState();
    _persistProgress();
  }

  void _handleShieldAbsorb(ObstacleEntity obstacle) {
    unawaited(_audio.play(SfxType.binbinBreak));
    _player.setBinbinActive(false);
    _syncProgressionToState();
  }

  void _handleFatalCollision(ObstacleEntity obstacle) {
    unawaited(_audio.play(SfxType.hit));
    _player.triggerHit();
    gameState.triggerGameOver(hitObstacleLabel: obstacle.def.label);
    _syncProgressionToState();
    _persistProgress();
    if (!overlays.isActive(gameOverOverlayId)) {
      overlays.add(gameOverOverlayId);
    }
  }

  // --- Menu, Character Select & Audio actions ---

  /// Starts a fresh run from the Main Menu.
  void startNewRunFromMenu() {
    unawaited(_audio.play(SfxType.uiClick));
    overlays.remove(mainMenuOverlayId);
    overlays.remove(characterSelectOverlayId);
    restartGame(playClickSfx: false);
  }

  /// Opens the Character Select screen from the Main Menu.
  void openCharacterSelect() {
    unawaited(_audio.play(SfxType.uiClick));
    overlays.remove(mainMenuOverlayId);
    if (!overlays.isActive(characterSelectOverlayId)) {
      overlays.add(characterSelectOverlayId);
    }
  }

  /// Closes Character Select and returns to the Main Menu.
  void closeCharacterSelect() {
    unawaited(_audio.play(SfxType.uiClick));
    overlays.remove(characterSelectOverlayId);
    if (!overlays.isActive(mainMenuOverlayId)) {
      overlays.add(mainMenuOverlayId);
    }
  }

  /// Selects a character (`char_01..03`), rebinds player animations, and persists.
  void selectCharacter(String characterId) {
    unawaited(_audio.play(SfxType.uiClick));
    final character = CharacterDefs.byId(characterId);
    gameState.setSelectedCharacter(character.id);
    _player.bindAnimations(assetRegistry, character: character);
    _persistProgress();
  }

  /// Toggles SFX on/off and persists the setting.
  void toggleSound() {
    final enabled = _audio.toggleEnabled();
    gameState.setSoundEnabled(enabled);
    if (enabled) {
      unawaited(_audio.play(SfxType.uiClick));
    }
    _persistProgress();
  }

  /// Returns to the Main Menu from Pause or Game Over.
  void returnToMainMenu() {
    unawaited(_audio.play(SfxType.uiClick));
    _obstacles.clear();
    _collectibles.clear();
    _particles.reset();
    _powerUps.resetRunTimers();
    _player.reset();
    _zoneManager.reset();
    _seedInitialSideProps();
    _ambientCrowd.seedInitial(_zoneManager.currentZone);
    gameState.enterMenu();
    overlays.remove(pauseMenuOverlayId);
    overlays.remove(gameOverOverlayId);
    overlays.remove(hudOverlayId);
    overlays.remove(zoneBannerOverlayId);
    if (!overlays.isActive(mainMenuOverlayId)) {
      overlays.add(mainMenuOverlayId);
    }
  }

  /// Activates a BinBin scooter from inventory (double-tap / Space / E / HUD button).
  void activateBinbin() {
    if (!gameState.isPlaying) {
      return;
    }
    if (_powerUps.activateBinbin()) {
      unawaited(_audio.play(SfxType.binbinOn));
      _player.setBinbinActive(true);
      _missions.recordBinbinUsed();
      _syncProgressionToState();
      _persistProgress();
    }
  }

  /// Pauses the run and opens the pause menu overlay.
  void pauseGame({bool playClickSfx = true}) {
    if (!gameState.isPlaying) {
      return;
    }
    if (playClickSfx) {
      unawaited(_audio.play(SfxType.uiClick));
    }
    gameState.pause();
    if (!overlays.isActive(pauseMenuOverlayId)) {
      overlays.add(pauseMenuOverlayId);
    }
  }

  /// Resumes a paused run and closes the pause menu overlay.
  void resumeGame() {
    if (!gameState.isPaused) {
      return;
    }
    unawaited(_audio.play(SfxType.uiClick));
    overlays.remove(pauseMenuOverlayId);
    gameState.resume();
  }

  /// Debug-only shortcut to advance 400m to the next zone. Disabled in release.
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
    _seedInitialSideProps();
    _ambientCrowd.seedInitial(_zoneManager.currentZone);

    final activeZone = _zoneManager.currentZone;
    if (activeZone.id != _lastRecordedZoneId) {
      _lastRecordedZoneId = activeZone.id;
      _sideProps.add(
        EnvironmentPropEntity(
          def: activeZone.transitionGate,
          lane: 0.0,
          z: 62.0,
        ),
      );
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
      activeMultiplier: _activeMultiplier,
      zoneName: activeZone.name,
      zoneSubtitle: activeZone.subtitle,
      zoneAccent: activeZone.palette.accent,
      loopCount: _zoneManager.loopCount,
      bannerTitle: _zoneManager.bannerTitle,
      bannerSubtitle: _zoneManager.bannerSubtitle,
      bannerOpacity: _zoneManager.bannerOpacity,
    );
    _syncProgressionToState();
  }

  /// Debug-only helper to activate both BinBin and 21co simultaneously for HUD testing.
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
    _syncProgressionToState();
  }

  /// Debug-only showcase placing one vehicle archetype across all 3 lanes at
  /// clear viewing distance so all 3 directional sprites and labels can be inspected.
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

  /// Debug-only obstacle showcase (KEYCODE_O): places HIGH_BLOCK barrier, LOW_JUMP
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

  /// Restarts directly into a fresh run (used by Tekrar Oyna and Play).
  void restartGame({bool playClickSfx = true}) {
    _debugVehicleShowcaseIndex = -1;
    if (playClickSfx) {
      unawaited(_audio.play(SfxType.uiClick));
    }
    _obstacles.clear();
    _collectibles.clear();
    _particles.reset();
    _groundScrollOffset = 0.0;
    _groundTileScrollOffset = 0.0;
    _player.reset();
    _player.bindAnimations(
      assetRegistry,
      character: gameState.selectedCharacter,
    );
    _spawner.reset();
    _zoneManager.reset();
    _powerUps.resetRunTimers();
    _missions.onRunStart();
    _lastRecordedZoneId = _zoneManager.currentZone.id;
    _seedInitialSideProps();
    _ambientCrowd.seedInitial(_zoneManager.currentZone);
    gameState.resetRun(
      permanentMultiplier: _missions.permanentMultiplier,
      binbinInventory: _powerUps.binbinInventory,
      missions: _missions.activeMissions,
    );
    _persistProgress();
    overlays.remove(mainMenuOverlayId);
    overlays.remove(characterSelectOverlayId);
    overlays.remove(gameOverOverlayId);
    overlays.remove(pauseMenuOverlayId);
    if (!overlays.isActive(hudOverlayId)) {
      overlays.add(hudOverlayId);
    }
    if (!overlays.isActive(zoneBannerOverlayId)) {
      overlays.add(zoneBannerOverlayId);
    }
  }

  // --- Player action entry points (shared by keyboard and swipe controls) ---

  void moveLeft() {
    if (gameState.isPlaying) {
      _player.moveLeft();
    }
  }

  void moveRight() {
    if (gameState.isPlaying) {
      _player.moveRight();
    }
  }

  void jump() {
    if (gameState.isPlaying) {
      final wasGrounded = _player.isGrounded;
      _player.jump();
      if (wasGrounded) {
        unawaited(_audio.play(SfxType.jump));
      }
    }
  }

  void slide() {
    if (gameState.isPlaying) {
      _player.slide();
      unawaited(_audio.play(SfxType.slide));
    }
  }

  /// Interprets a completed or threshold-crossing swipe delta vector.
  void handleSwipeDelta(Offset delta) {
    if (!gameState.isPlaying) {
      return;
    }
    final dx = delta.dx;
    final dy = delta.dy;
    final absDx = dx.abs();
    final absDy = dy.abs();

    if (absDx < GameConstants.minSwipeDistance &&
        absDy < GameConstants.minSwipeDistance) {
      return;
    }

    if (absDx > absDy * GameConstants.swipeAxisBias) {
      if (dx > 0) {
        moveRight();
      } else {
        moveLeft();
      }
    } else if (absDy > absDx * GameConstants.swipeAxisBias) {
      if (dy < 0) {
        jump();
      } else {
        slide();
      }
    }
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.handled;
    }

    final key = event.logicalKey;

    // Debug character switch shortcuts (1, 2, 3) available in debug builds only.
    if (kDebugMode) {
      if (key == LogicalKeyboardKey.digit1) {
        selectCharacter('char_01');
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.digit2) {
        selectCharacter('char_02');
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.digit3) {
        selectCharacter('char_03');
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyC && gameState.isInMenu) {
        if (overlays.isActive(characterSelectOverlayId)) {
          closeCharacterSelect();
        } else {
          openCharacterSelect();
        }
        return KeyEventResult.handled;
      }
    }

    if (gameState.isInMenu) {
      if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
        startNewRunFromMenu();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (gameState.isGameOver) {
      if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
        restartGame();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.keyP) {
      if (gameState.isPaused) {
        resumeGame();
      } else {
        pauseGame();
      }
      return KeyEventResult.handled;
    }

    if (!gameState.isPlaying) {
      return KeyEventResult.ignored;
    }

    if (key == LogicalKeyboardKey.keyA ||
        key == LogicalKeyboardKey.arrowLeft) {
      moveLeft();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyD ||
        key == LogicalKeyboardKey.arrowRight) {
      moveRight();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyW || key == LogicalKeyboardKey.arrowUp) {
      jump();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyS ||
        key == LogicalKeyboardKey.arrowDown) {
      slide();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.keyE) {
      activateBinbin();
      return KeyEventResult.handled;
    }
    if (kDebugMode && key == LogicalKeyboardKey.keyN) {
      debugSkipToNextZone();
      return KeyEventResult.handled;
    }
    if (kDebugMode && key == LogicalKeyboardKey.keyG) {
      debugActivateAllPowerUps();
      return KeyEventResult.handled;
    }
    if (kDebugMode && key == LogicalKeyboardKey.keyV) {
      debugCycleVehicleShowcase();
      return KeyEventResult.handled;
    }
    if (kDebugMode && key == LogicalKeyboardKey.keyO) {
      debugShowObstacleShowcase();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }
}

class _DepthDrawItem {
  const _DepthDrawItem({
    required this.z,
    required this.draw,
  });

  final double z;
  final VoidCallback draw;
}
