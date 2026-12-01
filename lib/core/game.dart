import 'dart:math' as math;

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../assets/asset_registry.dart';
import '../entities/environment_prop.dart';
import '../entities/obstacle.dart';
import '../entities/player.dart';
import '../systems/collision_handler.dart';
import '../systems/difficulty_curve.dart';
import '../systems/lane_system.dart';
import '../systems/spawner.dart';
import '../systems/zone_manager.dart';
import 'constants.dart';
import 'game_state.dart';
import 'perspective_projector.dart';

/// Core Flame game loop for Davutpasa Run (Phase 1 + Phase 2 + Asset Integration).
class DavutpasaRunGame extends FlameGame with KeyboardEvents {
  DavutpasaRunGame() {
    _laneSystem = LaneSystem();
    _player = PlayerEntity(laneSystem: _laneSystem);
    _collisionHandler = CollisionHandler(
      onDirectHitCallback: _handleFatalCollision,
    );
  }

  static const String hudOverlayId = 'hud';
  static const String zoneBannerOverlayId = 'zone_banner';
  static const String gameOverOverlayId = 'game_over';

  final GameState gameState = GameState();
  final PerspectiveProjector projector = PerspectiveProjector();
  final AssetRegistry assetRegistry = AssetRegistry();
  final DifficultyCurve _difficultyCurve = const DifficultyCurve();
  final FairSpawner _spawner = FairSpawner();
  final ZoneManager _zoneManager = ZoneManager();
  final math.Random _propRandom = math.Random();

  late final LaneSystem _laneSystem;
  late final PlayerEntity _player;
  late final CollisionHandler _collisionHandler;

  final List<ObstacleEntity> _obstacles = [];
  final List<EnvironmentPropEntity> _sideProps = [];
  double _groundScrollOffset = 0.0;
  double _groundTileScrollOffset = 0.0;
  double _distanceUntilNextSideProp = 0.0;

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
    _player.bindAnimations(assetRegistry);
    _seedInitialSideProps();
    overlays.add(hudOverlayId);
    overlays.add(zoneBannerOverlayId);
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

    if (!gameState.isPlaying) {
      _player.updateHitAnimation(clampedDt);
      return;
    }

    final currentSpeed = _difficultyCurve.speedForDistance(
      gameState.distance,
      loopSpeedMultiplier: _zoneManager.loopSpeedMultiplier,
    );
    final deltaDistance = currentSpeed * clampedDt;
    final nextDistance = gameState.distance + deltaDistance;

    _zoneManager.update(distanceMeters: nextDistance, dt: clampedDt);

    final activeZone = _zoneManager.currentZone;
    gameState.advance(
      deltaDistance: deltaDistance,
      currentSpeed: currentSpeed,
      zoneName: activeZone.name,
      zoneSubtitle: activeZone.subtitle,
      zoneAccent: activeZone.palette.accent,
      loopCount: _zoneManager.loopCount,
      bannerTitle: _zoneManager.bannerTitle,
      bannerSubtitle: _zoneManager.bannerSubtitle,
      bannerOpacity: _zoneManager.bannerOpacity,
    );

    _groundScrollOffset = (_groundScrollOffset + deltaDistance) %
        GameConstants.groundStripeIntervalZ;
    _groundTileScrollOffset = (_groundTileScrollOffset + deltaDistance) %
        GameConstants.groundTileDepthZ;

    _player.update(clampedDt);

    for (final prop in _sideProps) {
      prop.update(clampedDt, currentSpeed);
    }
    _sideProps.removeWhere((p) => p.z < GameConstants.sidePropDespawnZ);

    _distanceUntilNextSideProp -= deltaDistance;
    if (_distanceUntilNextSideProp <= 0.0) {
      _spawnSidePropPairAt(GameConstants.sidePropSpawnZ);
      _distanceUntilNextSideProp += GameConstants.sidePropSpacingZ;
    }

    for (final obstacle in _obstacles) {
      obstacle.update(clampedDt, currentSpeed);
    }
    _obstacles.removeWhere((o) => o.z < GameConstants.despawnZ);

    final newObstacles = _spawner.update(
      deltaDistance: deltaDistance,
      currentSpeed: currentSpeed,
      zone: activeZone,
    );
    if (newObstacles.isNotEmpty) {
      _obstacles.addAll(newObstacles);
    }

    _collisionHandler.checkCollisions(
      player: _player,
      obstacles: _obstacles,
    );
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    _renderBackdropAndRoad(canvas);
    _renderDepthSortedEntities(canvas);
  }

  void _renderBackdropAndRoad(Canvas canvas) {
    final width = projector.viewportWidth;
    final height = projector.viewportHeight;
    final horizonY = projector.horizonY;
    final palette = _zoneManager.displayPalette;

    // Sky gradient above the horizon.
    final skyRect = Rect.fromLTWH(0, 0, width, horizonY);
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [palette.skyTop, palette.skyBottom],
      ).createShader(skyRect);
    canvas.drawRect(skyRect, skyPaint);

    // Zone ground below the horizon.
    final groundRect = Rect.fromLTWH(0, horizonY, width, height - horizonY);
    canvas.drawRect(groundRect, Paint()..color = palette.ground);

    // Perspective road shoulder and road surface projected from near to horizon.
    const nearZ = GameConstants.despawnZ * 0.5;
    const farZ = GameConstants.roadHorizonZ;

    _drawProjectedQuad(
      canvas: canvas,
      leftLane: -(GameConstants.roadHalfWidthLanes +
          GameConstants.shoulderWidthLanes),
      rightLane:
          GameConstants.roadHalfWidthLanes + GameConstants.shoulderWidthLanes,
      nearZ: nearZ,
      farZ: farZ,
      color: palette.shoulder,
    );

    _drawProjectedQuad(
      canvas: canvas,
      leftLane: -GameConstants.roadHalfWidthLanes,
      rightLane: GameConstants.roadHalfWidthLanes,
      nearZ: nearZ,
      farZ: farZ,
      color: palette.road,
    );

    // Tiled perspective ground texture (ground_zone1..4) blended with palette.
    _renderPerspectiveGroundTiles(
      canvas: canvas,
      nearZ: nearZ,
      farZ: farZ,
      tintColor: palette.road,
    );

    // Scrolling dashed lane dividers between (-1 | 0) and (0 | 1).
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
      ..color = palette.laneLine.withValues(alpha: 0.75)
      ..strokeWidth = 2.0;
    for (final edgeLane in [
      -GameConstants.roadHalfWidthLanes,
      GameConstants.roadHalfWidthLanes,
    ]) {
      final pNear = projector.project(lane: edgeLane, z: nearZ);
      final pFar = projector.project(lane: edgeLane, z: farZ);
      canvas.drawLine(pNear.offset, pFar.offset, edgePaint);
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

      // Tile horizontally across the 3-lane width so ground_zone1..4 repeats cleanly.
      final tileWidth = stripWidth / GameConstants.laneCount;
      for (var tileIndex = 0; tileIndex < GameConstants.laneCount; tileIndex++) {
        groundSprite.render(
          canvas,
          position: Vector2(nl.screenX + tileIndex * tileWidth, fl.screenY),
          size: Vector2(tileWidth + 1.0, stripHeight + 1.0),
        );
      }

      // Subtle palette tint keeps zone palette transitions smooth and cohesive.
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
    // Combine side props, obstacles, and player into a single far-to-near pass.
    final drawItems = <_DepthDrawItem>[
      for (final prop in _sideProps)
        _DepthDrawItem(
          z: prop.z,
          draw: () => prop.render(canvas, projector, assetRegistry),
        ),
      for (final obstacle in _obstacles)
        _DepthDrawItem(
          z: obstacle.z,
          draw: () => obstacle.render(canvas, projector, assetRegistry),
        ),
      _DepthDrawItem(
        z: _player.z,
        draw: () => _player.render(canvas, projector, assetRegistry),
      ),
    ]..sort((a, b) => b.z.compareTo(a.z));

    for (final item in drawItems) {
      item.draw();
    }
  }

  void _handleFatalCollision(ObstacleEntity obstacle) {
    _player.triggerHit();
    gameState.triggerGameOver(hitObstacleLabel: obstacle.def.label);
    if (!overlays.isActive(gameOverOverlayId)) {
      overlays.add(gameOverOverlayId);
    }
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
    _spawner.reset();
    _seedInitialSideProps();

    final activeZone = _zoneManager.currentZone;
    final currentSpeed = _difficultyCurve.speedForDistance(
      nextDistance,
      loopSpeedMultiplier: _zoneManager.loopSpeedMultiplier,
    );
    gameState.advance(
      deltaDistance: skipMeters,
      currentSpeed: currentSpeed,
      zoneName: activeZone.name,
      zoneSubtitle: activeZone.subtitle,
      zoneAccent: activeZone.palette.accent,
      loopCount: _zoneManager.loopCount,
      bannerTitle: _zoneManager.bannerTitle,
      bannerSubtitle: _zoneManager.bannerSubtitle,
      bannerOpacity: _zoneManager.bannerOpacity,
    );
  }

  /// Restarts the run from the initial state (M1A Davutpaşa Metro Çıkışı).
  void restartGame() {
    _obstacles.clear();
    _groundScrollOffset = 0.0;
    _groundTileScrollOffset = 0.0;
    _player.reset();
    _spawner.reset();
    _zoneManager.reset();
    _seedInitialSideProps();
    gameState.reset();
    overlays.remove(gameOverOverlayId);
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
      _player.jump();
    }
  }

  void slide() {
    if (gameState.isPlaying) {
      _player.slide();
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
    if (gameState.isGameOver) {
      if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
        restartGame();
        return KeyEventResult.handled;
      }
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
    if (kDebugMode && key == LogicalKeyboardKey.keyN) {
      debugSkipToNextZone();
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
