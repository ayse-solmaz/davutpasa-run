import 'dart:math' as math;
import 'dart:ui';

import '../data/obstacle_defs.dart';
import '../services/asset_registry.dart';
import '../shared/constants.dart';
import '../shared/perspective_projector.dart';
import 'parked_vehicle_painter.dart';

/// Active obstacle instance moving toward the player as [z] decreases.
class ObstacleEntity {
  ObstacleEntity({
    required this.def,
    required this.lane,
    required this.z,
    this._approachRatio,
    this.rampDepth = 0.0,
  }) : preferredAssetKey = preferredAssetKeyForLane(def: def, lane: lane);

  final ObstacleDef def;
  final int lane;
  double z;

  /// Approach speed as a fixed multiple of world speed, chosen at spawn.
  ///
  /// When set, the obstacle keeps the same speed relative to the world even
  /// if the world speeds up or slows down (21co coffee), so it arrives at the
  /// player together with the row it was spawned in.
  final double? _approachRatio;

  /// Depth of the boarding ramp in front of a walkable parked vehicle
  /// (0 = no ramp). The ramp rises from the road to the roof.
  final double rampDepth;

  /// Near (player-facing) end of the obstacle body.
  double get nearZ => z - def.depth * 0.5;

  /// Far end of the obstacle body.
  double get farZ => z + def.depth * 0.5;

  /// Depth used to order drawing. Long walkable vehicles sort by their far end
  /// so the player and logos on the roof are drawn on top of the roof.
  double get sortZ => def.walkableRoof ? farZ : z;

  /// Lane-specific asset key chosen once at spawn time and kept fixed for the
  /// obstacle's lifetime (never changes when the player switches lanes).
  final String preferredAssetKey;

  /// Tracks whether jumping over this LOW_JUMP obstacle has already been counted.
  bool jumpedOverCounted = false;

  /// Tracks whether sliding under this HIGH_DUCK obstacle has already been counted.
  bool duckedUnderCounted = false;

  /// Computes the preferred directional asset key for a vehicle spawned in [lane].
  static String preferredAssetKeyForLane({
    required ObstacleDef def,
    required int lane,
  }) {
    if (!def.isMovingVehicle || !def.assetKey.endsWith('_front')) {
      return def.assetKey;
    }
    if (lane < 0) {
      return '${def.assetKey}_left';
    }
    if (lane > 0) {
      return '${def.assetKey}_right';
    }
    return def.assetKey;
  }

  /// Resolves the effective asset key using [assets]: tries [preferredAssetKey],
  /// falls back to [def.assetKey] (`*_front`), and finally primitive placeholder.
  String resolveAssetKey(AssetRegistry assets) {
    if (assets.hasSprite(preferredAssetKey)) {
      return preferredAssetKey;
    }
    return def.assetKey;
  }

  /// Effective approach speed toward the player for this obstacle.
  double approachSpeedFor(double worldSpeed) {
    final ratio = _approachRatio;
    if (ratio != null) {
      return worldSpeed * ratio;
    }
    if (!def.isMovingVehicle) {
      return worldSpeed;
    }
    return math.min(
      GameConstants.maxVehicleEffectiveSpeed,
      worldSpeed * def.approachSpeedMultiplier,
    );
  }

  /// Moves the obstacle closer to the player based on forward world speed.
  void update(double dt, double worldSpeed) {
    z -= approachSpeedFor(worldSpeed) * dt;
  }

  /// Renders the ground telegraph, soft contact shadow, and anchored obstacle.
  void render(
    Canvas canvas,
    PerspectiveProjector projector,
    AssetRegistry assets, {
    double opacity = 1.0,
    Color? fogColor,
    double fogFactor = 0.0,
  }) {
    if (opacity <= 0.01) {
      return;
    }

    if (def.walkableRoof) {
      ParkedVehiclePainter(
        canvas: canvas,
        projector: projector,
        assets: assets,
        obstacle: this,
        opacity: opacity,
        fogColor: fogColor,
        fogFactor: fogFactor,
      ).paint();
      return;
    }

    // 1. Ground telegraph (red/white hazard stripes for HIGH_BLOCK, yellow arrows for LOW_JUMP).
    _renderGroundTelegraph(canvas, projector, opacity: opacity);

    final basePoint = projector.project(
      lane: lane.toDouble(),
      z: z,
      jumpHeight: 0.0,
    );
    final s = basePoint.scale;
    final activeAssetKey = resolveAssetKey(assets);
    final hasSprite = assets.hasSprite(activeAssetKey);

    // Resolve sprite dimensions dynamically from manifest width/height.
    final minHighBlockHeight = def.heightType == ObstacleHeightType.highBlock
        ? GameConstants.playerStandHeight *
              GameConstants.highBlockMinVisualHeightRatio
        : null;
    final spriteSize = assets.resolveSpriteSize(
      assetKey: activeAssetKey,
      fallbackWidth: def.spriteWidth,
      fallbackHeight: def.spriteHeight,
      minHeight: minHighBlockHeight,
      maxWidth: def.isMovingVehicle
          ? GameConstants.vehicleSpriteBaseSize
          : 118.0,
    );

    final shadowBaseWidth = hasSprite
        ? spriteSize.width * 0.78
        : def.width * 0.95;
    final clearance = def.clearanceY * s;

    // 2. Soft contact blob shadow.
    AssetRegistry.drawBlobShadow(
      canvas: canvas,
      center: Offset(basePoint.screenX, basePoint.screenY),
      width: shadowBaseWidth * s,
      height: (16.0 * s).clamp(2.5, 18.0),
      maxAlpha: 0.44 * opacity * (1.0 - fogFactor * 0.6),
    );

    final assetMeta = assets.getMeta(activeAssetKey);
    // Tall HIGH_DUCK sprites (e.g. 256x512 overhead gantry with built-in side legs
    // and open bottom clearance) anchor on the ground; compact beam-only sprites or
    // procedural fallbacks are elevated by clearanceY with side support posts.
    final isFullHeightDuckSprite =
        hasSprite &&
        def.heightType == ObstacleHeightType.highDuck &&
        assetMeta != null &&
        assetMeta.height > assetMeta.width;

    // For elevated duck obstacles without built-in ground legs, draw side support pillars.
    if (def.heightType == ObstacleHeightType.highDuck &&
        clearance > 1.0 &&
        !isFullHeightDuckSprite) {
      final bodyW = (hasSprite ? spriteSize.width * 0.66 : def.width) * s;
      final postWidth = (bodyW * 0.10).clamp(2.0, 9.0);
      final postPaint = Paint()
        ..color =
            (hasSprite
                    ? const Color(0xCC475569)
                    : def.borderColor.withValues(alpha: 0.85))
                .withValues(alpha: 0.85 * opacity);
      final leftPost = Rect.fromLTWH(
        basePoint.screenX - bodyW * 0.5,
        basePoint.screenY - clearance,
        postWidth,
        clearance,
      );
      final rightPost = Rect.fromLTWH(
        basePoint.screenX + bodyW * 0.5 - postWidth,
        basePoint.screenY - clearance,
        postWidth,
        clearance,
      );
      canvas.drawRect(leftPost, postPaint);
      canvas.drawRect(rightPost, postPaint);
    }

    final anchorY = isFullHeightDuckSprite
        ? basePoint.screenY
        : basePoint.screenY - clearance;
    final renderedBounds = assets.renderAnchoredEntity(
      canvas: canvas,
      assetKey: activeAssetKey,
      anchorX: basePoint.screenX,
      anchorY: anchorY,
      spriteWidth: spriteSize.width,
      spriteHeight: spriteSize.height,
      placeholderWidth: def.width,
      placeholderHeight: def.height,
      placeholderColor: def.placeholderColor,
      borderColor: def.borderColor,
      label: def.label,
      scale: s,
      cornerRadius: def.isMovingVehicle ? 10.0 : 6.0,
      opacity: opacity,
      fogColor: fogColor,
      fogFactor: fogFactor,
    );

    // Stamp perspective-warped vehicle destination label ("41AT", "RİNG", "M1A").
    if (hasSprite && def.vehicleSlotLabel != null) {
      assets.renderVehicleLabelSlot(
        canvas: canvas,
        assetKey: activeAssetKey,
        renderedBounds: renderedBounds,
        labelText: def.vehicleSlotLabel!,
        scale: s,
        opacity: opacity,
      );
    }

    // Procedural front windshield & headlight accents when vehicle sprite is missing.
    if (def.isMovingVehicle && !hasSprite && renderedBounds.width >= 18.0) {
      final width = renderedBounds.width;
      final height = renderedBounds.height;
      final windshieldRect = Rect.fromLTWH(
        renderedBounds.left + width * 0.12,
        renderedBounds.top + height * 0.12,
        width * 0.76,
        height * 0.24,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          windshieldRect,
          Radius.circular((4.0 * s).clamp(1.0, 6.0)),
        ),
        Paint()
          ..color = const Color(0x990F172A).withValues(alpha: 0.6 * opacity),
      );

      final lightRadius = (4.5 * s).clamp(1.2, 6.0);
      final lightY = renderedBounds.bottom - height * 0.14;
      final lightPaint = Paint()
        ..color = const Color(0xFFFEF08A).withValues(alpha: opacity);
      canvas.drawCircle(
        Offset(renderedBounds.left + width * 0.22, lightY),
        lightRadius,
        lightPaint,
      );
      canvas.drawCircle(
        Offset(renderedBounds.right - width * 0.22, lightY),
        lightRadius,
        lightPaint,
      );
    }
  }

  /// Projects a lane-wide ground warning patch directly ahead of this obstacle.
  /// Faint at large Z, crisp and bold as the obstacle nears the player.
  void _renderGroundTelegraph(
    Canvas canvas,
    PerspectiveProjector projector, {
    required double opacity,
  }) {
    if (z <= -2.0 || z > GameConstants.telegraphFadeStartZ) {
      return;
    }

    final proximity =
        ((GameConstants.telegraphFadeStartZ - z) /
                (GameConstants.telegraphFadeStartZ -
                    GameConstants.telegraphFullVisibleZ))
            .clamp(0.0, 1.0);
    final alpha = (0.12 + proximity * 0.62) * opacity;
    if (alpha <= 0.02) {
      return;
    }

    final nearZ = math.max(-1.0, z - GameConstants.telegraphLengthZ);
    final farZ = math.max(nearZ + 0.5, z);
    final leftLane = lane - 0.44;
    final rightLane = lane + 0.44;

    final nl = projector.project(lane: leftLane, z: nearZ);
    final nr = projector.project(lane: rightLane, z: nearZ);
    final fr = projector.project(lane: rightLane, z: farZ);
    final fl = projector.project(lane: leftLane, z: farZ);

    final quad = Path()
      ..moveTo(nl.screenX, nl.screenY)
      ..lineTo(nr.screenX, nr.screenY)
      ..lineTo(fr.screenX, fr.screenY)
      ..lineTo(fl.screenX, fl.screenY)
      ..close();

    switch (def.heightType) {
      case ObstacleHeightType.highBlock:
        // Red base warning zone + diagonal white hazard bars.
        canvas.drawPath(
          quad,
          Paint()
            ..color = const Color(0xFFEF4444).withValues(alpha: alpha * 0.55),
        );
        canvas.save();
        canvas.clipPath(quad);
        final stripePaint = Paint()
          ..color = const Color(0xFFFFFFFF).withValues(alpha: alpha * 0.65)
          ..strokeWidth = (5.0 * nl.scale).clamp(1.2, 6.0);
        for (var i = -1; i <= 3; i++) {
          final t0 = i * 0.35;
          final t1 = t0 + 0.25;
          final pA = Offset.lerp(nl.offset, nr.offset, t0.clamp(0.0, 1.0))!;
          final pB = Offset.lerp(fl.offset, fr.offset, t1.clamp(0.0, 1.0))!;
          canvas.drawLine(pA, pB, stripePaint);
        }
        canvas.restore();
        canvas.drawPath(
          quad,
          Paint()
            ..color = const Color(0xFFFCA5A5).withValues(alpha: alpha * 0.7)
            ..style = PaintingStyle.stroke
            ..strokeWidth = (2.0 * nl.scale).clamp(0.8, 2.5),
        );

      case ObstacleHeightType.lowJump:
        // Amber/yellow ground highlight + upward jump chevron arrow.
        canvas.drawPath(
          quad,
          Paint()
            ..color = const Color(0xFFFACC15).withValues(alpha: alpha * 0.42),
        );
        final midZ = (nearZ + farZ) * 0.5;
        final tip = projector.project(lane: lane.toDouble(), z: farZ - 0.8);
        final leftWing = projector.project(lane: lane - 0.26, z: midZ - 0.6);
        final rightWing = projector.project(lane: lane + 0.26, z: midZ - 0.6);
        final arrowPath = Path()
          ..moveTo(leftWing.screenX, leftWing.screenY)
          ..lineTo(tip.screenX, tip.screenY)
          ..lineTo(rightWing.screenX, rightWing.screenY);
        canvas.drawPath(
          arrowPath,
          Paint()
            ..color = const Color(0xFFFEF08A).withValues(alpha: alpha * 0.95)
            ..style = PaintingStyle.stroke
            ..strokeWidth = (4.5 * nl.scale).clamp(1.5, 5.5)
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );

      case ObstacleHeightType.highDuck:
        // Violet/cyan ground highlight + downward duck chevron.
        canvas.drawPath(
          quad,
          Paint()
            ..color = const Color(0xFF8B5CF6).withValues(alpha: alpha * 0.42),
        );
        final midZ = (nearZ + farZ) * 0.5;
        final tip = projector.project(lane: lane.toDouble(), z: nearZ + 0.8);
        final leftWing = projector.project(lane: lane - 0.26, z: midZ + 0.6);
        final rightWing = projector.project(lane: lane + 0.26, z: midZ + 0.6);
        final arrowPath = Path()
          ..moveTo(leftWing.screenX, leftWing.screenY)
          ..lineTo(tip.screenX, tip.screenY)
          ..lineTo(rightWing.screenX, rightWing.screenY);
        canvas.drawPath(
          arrowPath,
          Paint()
            ..color = const Color(0xFFC4B5FD).withValues(alpha: alpha * 0.95)
            ..style = PaintingStyle.stroke
            ..strokeWidth = (4.0 * nl.scale).clamp(1.4, 5.0)
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
    }
  }
}
