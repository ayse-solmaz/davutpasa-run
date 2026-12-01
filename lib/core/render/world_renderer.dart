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
  }

  void render(
    Canvas canvas, {
    required PlayerEntity player,
    required double distance,
    required List<EnvironmentPropEntity> sideProps,
    required List<CollectibleEntity> collectibles,
    required List<ObstacleEntity> obstacles,
    required AmbientCrowdSystem ambientCrowd,
    required ParticleSystem particles,
  }) {
    _renderBackdropAndRoad(canvas, playerLane: player.lane, distance: distance);
    _renderDepthSortedEntities(
      canvas,
      player: player,
      sideProps: sideProps,
      collectibles: collectibles,
      obstacles: obstacles,
      ambientCrowd: ambientCrowd,
    );
    particles.render(canvas, projector);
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
    final grade = zoneManager.displayPalette.colorGradeOverlay;
    if (grade.a <= 0.004) {
      return;
    }
    canvas.drawRect(
      Rect.fromLTWH(0, 0, projector.viewportWidth, projector.viewportHeight),
      Paint()..color = grade,
    );
  }

  void _renderBackdropAndRoad(
    Canvas canvas, {
    required double playerLane,
    required double distance,
  }) {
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
      playerLane: playerLane,
      distance: distance,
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
    required double playerLane,
    required double distance,
  }) {
    final skylineH = projector.viewportHeight * GameConstants.skylineHeightRatio;
    final parallaxShift =
        (-playerLane * 18.0 - distance * GameConstants.skylineParallaxFactor);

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
      final offset = ((parallaxShift % tileW) + tileW) % tileW;

      void drawTiled(Sprite sprite, double alpha) {
        final paint = alpha < 0.99
            ? (Paint()..color = Color.fromRGBO(255, 255, 255, alpha))
            : null;
        for (var x = -offset; x < width; x += tileW) {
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

  void _renderDepthSortedEntities(
    Canvas canvas, {
    required PlayerEntity player,
    required List<EnvironmentPropEntity> sideProps,
    required List<CollectibleEntity> collectibles,
    required List<ObstacleEntity> obstacles,
    required AmbientCrowdSystem ambientCrowd,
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
}

class _DepthDrawItem {
  const _DepthDrawItem({
    required this.z,
    required this.draw,
  });

  final double z;
  final VoidCallback draw;
}
