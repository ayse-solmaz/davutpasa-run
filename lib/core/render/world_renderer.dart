import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/widgets.dart';

import '../../data/zone_defs.dart';
import '../../entities/collectible.dart';
import '../../entities/environment_prop.dart';
import '../../entities/obstacle.dart';
import '../../entities/player.dart';
import '../../services/asset_registry.dart';
import '../../shared/constants.dart';
import '../../shared/perspective_projector.dart';
import '../../systems/ambient_crowd_system.dart';
import '../../systems/chaser_system.dart';
import '../../systems/particle_system.dart';
import '../../systems/zone_manager.dart';

/// Draws the pseudo-3D world each frame: sky, parallax skyline, sidewalks,
/// road, lane markings, horizon fog, depth-sorted entities, particles and the
/// zone color grade.
///
/// Owns only the road scroll offsets; everything else is read from the
/// systems passed in, so it holds no gameplay state.
class WorldRenderer {
  WorldRenderer({
    required this.projector,
    required this.assets,
    required this.zoneManager,
  });

  final PerspectiveProjector projector;
  final AssetRegistry assets;
  final ZoneManager zoneManager;

  double _groundScrollOffset = 0.0;
  double _groundTileScrollOffset = 0.0;

  double _shakeRemaining = 0.0;
  double _shakeDuration = 0.0;
  double _shakeIntensity = 0.0;
  double _shakePhase = 0.0;

  double _speedLineAlpha = 0.0;
  double _speedLineClock = 0.0;

  /// Triggers a short damped camera shake (e.g. crash or BinBin shield shatter).
  void triggerScreenShake({
    required double intensity,
    required double duration,
  }) {
    if (duration <= 0.0 || intensity <= 0.0) {
      return;
    }
    _shakeIntensity = math.max(_shakeIntensity, intensity);
    _shakeDuration = math.max(_shakeDuration, duration);
    _shakeRemaining = math.max(_shakeRemaining, duration);
  }

  /// Advances screen-shake decay and 21co speed-line animation timers.
  void updateEffects(double dt, {required bool isCoffeeActive}) {
    if (_shakeRemaining > 0.0) {
      _shakeRemaining = math.max(0.0, _shakeRemaining - dt);
      _shakePhase += dt * 62.0;
      if (_shakeRemaining <= 0.0) {
        _shakeIntensity = 0.0;
        _shakeDuration = 0.0;
      }
    }

    final targetAlpha = isCoffeeActive ? 1.0 : 0.0;
    final fadeRate = isCoffeeActive ? 5.0 : 3.5;
    if (_speedLineAlpha < targetAlpha) {
      _speedLineAlpha = math.min(targetAlpha, _speedLineAlpha + dt * fadeRate);
    } else if (_speedLineAlpha > targetAlpha) {
      _speedLineAlpha = math.max(targetAlpha, _speedLineAlpha - dt * fadeRate);
    }
    if (_speedLineAlpha > 0.01) {
      _speedLineClock += dt;
    }
  }

  /// Scrolls lane stripes and ground tiles by the distance travelled this frame.
  void advanceScroll(double deltaDistance) {
    _groundScrollOffset = (_groundScrollOffset + deltaDistance) %
        GameConstants.groundStripeIntervalZ;
    _groundTileScrollOffset = (_groundTileScrollOffset + deltaDistance) %
        GameConstants.groundTileDepthZ;
  }

  void resetScroll() {
    _groundScrollOffset = 0.0;
    _groundTileScrollOffset = 0.0;
    _shakeRemaining = 0.0;
    _shakeDuration = 0.0;
    _shakeIntensity = 0.0;
    _speedLineAlpha = 0.0;
    _speedLineClock = 0.0;
  }

  void render(
    Canvas canvas, {
    required PlayerEntity player,
    required List<EnvironmentPropEntity> sideProps,
    required List<CollectibleEntity> collectibles,
    required List<ObstacleEntity> obstacles,
    required AmbientCrowdSystem ambientCrowd,
    required ParticleSystem particles,
    required ChaserSystem chaser,
  }) {
    final isShaking = _shakeRemaining > 0.0 && _shakeDuration > 0.0;
    if (isShaking) {
      final decay = (_shakeRemaining / _shakeDuration).clamp(0.0, 1.0);
      final amp = _shakeIntensity * decay * decay;
      final dx = math.sin(_shakePhase * 1.37) * amp;
      final dy = math.cos(_shakePhase * 1.91) * amp * 0.65;
      canvas.save();
      canvas.translate(dx, dy);
    }

    _renderBackdropAndRoad(canvas);
    _renderDepthSortedEntities(
      canvas,
      player: player,
      sideProps: sideProps,
      collectibles: collectibles,
      obstacles: obstacles,
      ambientCrowd: ambientCrowd,
      chaser: chaser,
    );
    particles.render(canvas, projector);
    _renderColorGradeOverlay(canvas);
    if (_speedLineAlpha > 0.01) {
      _renderSpeedLines(canvas);
    }

    if (isShaking) {
      canvas.restore();
    }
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
    final grade = zoneManager.displayPalette.colorGradeOverlay;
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
    final palette = zoneManager.displayPalette;
    final transitionT = zoneManager.transitionProgress;

    // 1. Sky layer (sky_zoneN sprite with cross-fade, or palette gradient fallback).
    final skyRect = Rect.fromLTWH(0, 0, width, horizonY + 2.0);
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [palette.skyTop, palette.skyBottom],
      ).createShader(skyRect);
    canvas.drawRect(skyRect, skyPaint);

    final prevSky = assets.getSprite(zoneManager.previousZone.skyAssetKey);
    final currSky = assets.getSprite(zoneManager.currentZone.skyAssetKey);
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

    // 3. Campus outer ground below the horizon: vertical depth gradient
    //    (fog-tinted near horizon -> richer darker tone near player) plus
    //    scrolling perspective grass/stone bands and outer grass borders.
    final groundRect = Rect.fromLTWH(0, horizonY, width, height - horizonY);
    final groundFarColor =
        Color.lerp(palette.ground, palette.fogColor, 0.42) ?? palette.ground;
    final groundNearColor =
        Color.lerp(palette.ground, const Color(0xFF000000), 0.24) ??
            palette.ground;
    canvas.drawRect(
      groundRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [groundFarColor, palette.ground, groundNearColor],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(groundRect),
    );

    const nearZ = GameConstants.despawnZ * 0.5;
    const farZ = GameConstants.roadHorizonZ;

    // 4. Left & right sidewalks (sidewalk_zoneN tiled or procedural paved band) + raised curbs.
    const roadEdge = GameConstants.roadHalfWidthLanes;
    const curbOuter = roadEdge + GameConstants.curbWidthLanes;
    const sidewalkOuter = curbOuter + GameConstants.sidewalkWidthLanes;
    const grassBorderOuter =
        sidewalkOuter + GameConstants.outerGrassBorderWidthLanes;

    // Perspective scrolling outer ground bands synced with road tile scroll.
    _renderOuterGroundBands(
      canvas: canvas,
      sidewalkOuter: sidewalkOuter,
      nearZ: nearZ,
      farZ: farZ,
      palette: palette,
    );

    // Grass verge / border strip right outside both sidewalks.
    final vergeColor =
        Color.lerp(palette.ground, palette.curb, 0.22) ?? palette.ground;
    _drawProjectedQuad(
      canvas: canvas,
      leftLane: -grassBorderOuter,
      rightLane: -sidewalkOuter,
      nearZ: nearZ,
      farZ: farZ,
      color: vergeColor,
    );
    _drawProjectedQuad(
      canvas: canvas,
      leftLane: sidewalkOuter,
      rightLane: grassBorderOuter,
      nearZ: nearZ,
      farZ: farZ,
      color: vergeColor,
    );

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
    // The camera never moves sideways, so the horizon stays put: it must not
    // follow the player's lane or drift with distance (landmarks such as the
    // campus gate stay centred).
    final skylineH = projector.viewportHeight * GameConstants.skylineHeightRatio;

    final currSkyline =
        assets.getSprite(zoneManager.currentZone.skylineAssetKey);
    final prevSkyline =
        assets.getSprite(zoneManager.previousZone.skylineAssetKey);

    if (currSkyline != null || prevSkyline != null) {
      // Keep the skyline art's aspect ratio (landmarks such as the Davutpaşa
      // barracks must not look squashed): fill the width, grow the height.
      final reference = (currSkyline ?? prevSkyline)!.srcSize;
      final aspect = reference.x / reference.y;
      final tileW = math.max(width, skylineH * aspect);
      final tileH = tileW / aspect;
      final topY = horizonY - tileH;
      // One tile centred on screen, repeated outwards to fill the width.
      var firstX = (width - tileW) * 0.5;
      while (firstX > 0.0) {
        firstX -= tileW;
      }

      void drawTiled(Sprite sprite, double alpha) {
        final paint = alpha < 0.99
            ? (Paint()..color = Color.fromRGBO(255, 255, 255, alpha))
            : null;
        for (var x = firstX; x < width; x += tileW) {
          sprite.render(
            canvas,
            position: Vector2(x, topY),
            size: Vector2(tileW + 1.0, tileH + 2.0),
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
    const heights = [0.42, 0.72, 0.55, 0.88, 0.48, 0.64];
    for (var i = -2; i < (width / segmentW).ceil() + 3; i++) {
      final idx = ((i % heights.length) + heights.length) % heights.length;
      final h = skylineH * heights[idx];
      final x = i * segmentW;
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
    final sprite = assets.getSprite(zoneManager.currentZone.sidewalkAssetKey);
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
        assets.getSprite(zoneManager.currentZone.groundAssetKey);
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

  /// Renders subtle alternating perspective bands on the outer campus ground
  /// synced with [_groundTileScrollOffset] for speed sensation and texture.
  void _renderOuterGroundBands({
    required Canvas canvas,
    required double sidewalkOuter,
    required double nearZ,
    required double farZ,
    required ZonePalette palette,
  }) {
    final outerLimit = math.max(
      GameConstants.outerGroundExtentLanes,
      projector.viewportWidthInLanes * 1.4,
    );
    final bandLight = (Color.lerp(palette.ground, const Color(0xFFFFFFFF), 0.08) ??
            palette.ground)
        .withValues(alpha: 0.32);
    final bandDark = (Color.lerp(palette.ground, const Color(0xFF000000), 0.12) ??
            palette.ground)
        .withValues(alpha: 0.26);

    var bandIndex = 0;
    for (var baseZ = farZ + GameConstants.groundTileDepthZ;
        baseZ > nearZ;
        baseZ -= GameConstants.groundTileDepthZ) {
      final stripFarZ = baseZ - _groundTileScrollOffset;
      final stripNearZ = stripFarZ - GameConstants.groundTileDepthZ;
      bandIndex++;
      if (stripFarZ <= nearZ || stripNearZ >= farZ) {
        continue;
      }
      final clampedNear = stripNearZ < nearZ ? nearZ : stripNearZ;
      final clampedFar = stripFarZ > farZ ? farZ : stripFarZ;
      final color = bandIndex.isEven ? bandLight : bandDark;

      _drawProjectedQuad(
        canvas: canvas,
        leftLane: -outerLimit,
        rightLane: -sidewalkOuter,
        nearZ: clampedNear,
        farZ: clampedFar,
        color: color,
      );
      _drawProjectedQuad(
        canvas: canvas,
        leftLane: sidewalkOuter,
        rightLane: outerLimit,
        nearZ: clampedNear,
        farZ: clampedFar,
        color: color,
      );
    }
  }

  /// Renders animated anime-style edge speed lines while 21co Coffee is active.
  void _renderSpeedLines(Canvas canvas) {
    final width = projector.viewportWidth;
    final height = projector.viewportHeight;
    final edgeBandW = (width * 0.14).clamp(28.0, 140.0);
    const lineCountPerSide = 8;

    for (var side = 0; side < 2; side++) {
      final isLeft = side == 0;
      for (var i = 0; i < lineCountPerSide; i++) {
        final seed = i * 1.73 + side * 3.1;
        final phase = (_speedLineClock * (3.6 + (i % 3) * 0.9) + seed) % 1.0;
        final y = height * (0.12 + ((i + 0.5) / lineCountPerSide) * 0.78);
        final lineLen = (26.0 + (i % 3) * 18.0) * (0.7 + phase * 0.6);
        final xStart = isLeft
            ? edgeBandW * (1.0 - phase)
            : width - edgeBandW * (1.0 - phase);
        final xEnd = isLeft ? xStart - lineLen : xStart + lineLen;
        final yTilt = (y - projector.horizonY) * 0.08 * (lineLen / 60.0);
        final alpha = ((1.0 - (phase - 0.5).abs() * 1.8).clamp(0.0, 1.0)) *
            0.55 *
            _speedLineAlpha;
        if (alpha <= 0.02) {
          continue;
        }
        final paint = Paint()
          ..color = (i.isEven
                  ? const Color(0xFFFEF08A)
                  : const Color(0xFFFFFFFF))
              .withValues(alpha: alpha)
          ..strokeWidth = (1.6 + (i % 2) * 1.2)
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(xStart, y),
          Offset(xEnd, y + yTilt),
          paint,
        );
      }
    }
  }

  void _renderDepthSortedEntities(
    Canvas canvas, {
    required PlayerEntity player,
    required List<EnvironmentPropEntity> sideProps,
    required List<CollectibleEntity> collectibles,
    required List<ObstacleEntity> obstacles,
    required AmbientCrowdSystem ambientCrowd,
    required ChaserSystem chaser,
  }) {
    final fogColor = zoneManager.displayPalette.fogColor;
    final drawItems = <_DepthDrawItem>[
      for (final prop in sideProps)
        _DepthDrawItem(
          z: prop.z,
          draw: () => prop.render(
            canvas,
            projector,
            assets,
            opacity: _spawnOpacityForZ(prop.z),
            fogColor: fogColor,
            fogFactor: _fogFactorForZ(prop.z),
          ),
        ),
      for (final item in collectibles)
        if (!item.collected)
          _DepthDrawItem(
            z: item.z,
            draw: () => item.render(
              canvas,
              projector,
              assets,
              opacity: _spawnOpacityForZ(item.z),
              fogColor: fogColor,
              fogFactor: _fogFactorForZ(item.z),
            ),
          ),
      for (final obstacle in obstacles)
        _DepthDrawItem(
          z: obstacle.sortZ,
          draw: () => obstacle.render(
            canvas,
            projector,
            assets,
            opacity: _spawnOpacityForZ(obstacle.z),
            fogColor: fogColor,
            fogFactor: _fogFactorForZ(obstacle.z),
          ),
        ),
      _DepthDrawItem(
        z: player.z,
        draw: () => player.render(canvas, projector, assets),
      ),
      if (chaser.isVisible)
        _DepthDrawItem(
          z: chaser.z,
          draw: () => _renderChaser(canvas, chaser),
        ),
    ];

    ambientCrowd.collectDrawEntries(
      addItem: (z, draw) => drawItems.add(_DepthDrawItem(z: z, draw: draw)),
      canvas: canvas,
      projector: projector,
      assets: assets,
      opacityForZ: _spawnOpacityForZ,
      fogColor: fogColor,
      fogFactorForZ: _fogFactorForZ,
    );

    drawItems.sort((a, b) => b.z.compareTo(a.z));

    for (final item in drawItems) {
      item.draw();
    }
  }

  static const List<String> _chaserFrameKeys = [
    'env_dog_run_00',
    'env_dog_run_01',
  ];

  /// Draws the campus dog behind the player with a 2-frame run cycle.
  void _renderChaser(Canvas canvas, ChaserSystem chaser) {
    final point = projector.project(
      lane: chaser.lane,
      z: chaser.z,
      jumpHeight: chaser.jumpHeight,
    );
    final frameIndex = (chaser.animTime * GameConstants.chaserRunFps).floor() %
        _chaserFrameKeys.length;
    assets.renderAnchoredEntity(
      canvas: canvas,
      assetKey: _chaserFrameKeys.first,
      overrideSprite: assets.getSprite(_chaserFrameKeys[frameIndex]),
      anchorX: point.screenX,
      anchorY: point.screenY,
      spriteWidth: GameConstants.chaserSpriteBaseSize,
      spriteHeight: GameConstants.chaserSpriteBaseSize,
      placeholderWidth: 60.0,
      placeholderHeight: 50.0,
      placeholderColor: const Color(0xFFD97706),
      borderColor: const Color(0xFFFEF3C7),
      label: 'Köpek',
      scale: point.scale,
    );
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
