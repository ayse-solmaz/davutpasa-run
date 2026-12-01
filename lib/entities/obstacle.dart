import 'dart:math' as math;
import 'dart:ui';

import '../assets/asset_registry.dart';
import '../core/constants.dart';
import '../core/perspective_projector.dart';
import '../data/obstacle_defs.dart';

/// Active obstacle instance moving toward the player as [z] decreases.
class ObstacleEntity {
  ObstacleEntity({
    required this.def,
    required this.lane,
    required this.z,
  });

  final ObstacleDef def;
  final int lane;
  double z;

  /// Tracks whether jumping over this LOW_JUMP obstacle has already been counted.
  bool jumpedOverCounted = false;

  /// Effective approach speed toward the player for this obstacle.
  double approachSpeedFor(double worldSpeed) {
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

  /// Renders the obstacle anchored at [Anchor.bottomCenter] via [PerspectiveProjector].
  void render(
    Canvas canvas,
    PerspectiveProjector projector,
    AssetRegistry assets,
  ) {
    final basePoint = projector.project(
      lane: lane.toDouble(),
      z: z,
      jumpHeight: 0.0,
    );
    final s = basePoint.scale;
    final hasSprite = assets.hasSprite(def.assetKey);
    final shadowBaseWidth = hasSprite ? def.spriteWidth * 0.72 : def.width * 0.95;
    final clearance = def.clearanceY * s;

    // Ground shadow for depth readability.
    final shadowRect = Rect.fromCenter(
      center: Offset(basePoint.screenX, basePoint.screenY),
      width: shadowBaseWidth * s,
      height: (12.0 * s).clamp(2.0, 14.0),
    );
    canvas.drawOval(
      shadowRect,
      Paint()..color = const Color(0x4D000000),
    );

    // For elevated duck obstacles, draw side support pillars down to the ground.
    if (def.heightType == ObstacleHeightType.highDuck && clearance > 1.0) {
      final bodyW = (hasSprite ? def.spriteWidth * 0.66 : def.width) * s;
      final postWidth = (bodyW * 0.10).clamp(2.0, 9.0);
      final postPaint = Paint()
        ..color = hasSprite
            ? const Color(0xCC475569)
            : def.borderColor.withValues(alpha: 0.85);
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

    final anchorY = basePoint.screenY - clearance;
    final renderedBounds = assets.renderAnchoredEntity(
      canvas: canvas,
      assetKey: def.assetKey,
      anchorX: basePoint.screenX,
      anchorY: anchorY,
      spriteWidth: def.spriteWidth,
      spriteHeight: def.spriteHeight,
      placeholderWidth: def.width,
      placeholderHeight: def.height,
      placeholderColor: def.placeholderColor,
      borderColor: def.borderColor,
      label: def.label,
      scale: s,
      cornerRadius: def.isMovingVehicle ? 10.0 : 6.0,
    );

    // Stamp vehicle destination label ("41AT", "RİNG", "M1A") into manifest label_slot.
    if (hasSprite && def.vehicleSlotLabel != null) {
      assets.renderVehicleLabelSlot(
        canvas: canvas,
        assetKey: def.assetKey,
        renderedBounds: renderedBounds,
        labelText: def.vehicleSlotLabel!,
        scale: s,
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
        Paint()..color = const Color(0x990F172A),
      );

      final lightRadius = (4.5 * s).clamp(1.2, 6.0);
      final lightY = renderedBounds.bottom - height * 0.14;
      final lightPaint = Paint()..color = const Color(0xFFFEF08A);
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
}
