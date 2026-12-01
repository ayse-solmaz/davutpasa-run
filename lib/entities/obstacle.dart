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

  /// Renders the obstacle (and support legs for [ObstacleHeightType.highDuck],
  /// or front windshield/headlights for oncoming vehicles).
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
    final width = def.width * s;
    final height = def.height * s;
    final clearance = def.clearanceY * s;

    // Ground shadow for depth readability.
    final shadowRect = Rect.fromCenter(
      center: Offset(basePoint.screenX, basePoint.screenY),
      width: width * 0.95,
      height: (12.0 * s).clamp(2.0, 14.0),
    );
    canvas.drawOval(
      shadowRect,
      Paint()..color = const Color(0x4D000000),
    );

    // For elevated duck obstacles, draw side support pillars down to the ground.
    if (def.heightType == ObstacleHeightType.highDuck && clearance > 1.0) {
      final postWidth = (width * 0.12).clamp(2.0, 12.0);
      final postPaint = Paint()..color = def.borderColor.withValues(alpha: 0.85);
      final leftPost = Rect.fromLTWH(
        basePoint.screenX - width * 0.5,
        basePoint.screenY - clearance,
        postWidth,
        clearance,
      );
      final rightPost = Rect.fromLTWH(
        basePoint.screenX + width * 0.5 - postWidth,
        basePoint.screenY - clearance,
        postWidth,
        clearance,
      );
      canvas.drawRect(leftPost, postPaint);
      canvas.drawRect(rightPost, postPaint);
    }

    final bodyBottomY = basePoint.screenY - clearance;
    final bounds = Rect.fromLTWH(
      basePoint.screenX - width * 0.5,
      bodyBottomY - height,
      width,
      height,
    );

    assets.renderEntity(
      canvas: canvas,
      assetKey: def.assetKey,
      bounds: bounds,
      placeholderColor: def.placeholderColor,
      borderColor: def.borderColor,
      label: def.label,
      scale: s,
      cornerRadius: def.isMovingVehicle ? 10.0 : 6.0,
    );

    // Procedural front windshield & headlight accents on oncoming vehicles.
    if (def.isMovingVehicle && !assets.hasSprite(def.assetKey) && width >= 18.0) {
      final windshieldRect = Rect.fromLTWH(
        bounds.left + width * 0.12,
        bounds.top + height * 0.12,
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
      final lightY = bounds.bottom - height * 0.14;
      final lightPaint = Paint()..color = const Color(0xFFFEF08A);
      canvas.drawCircle(
        Offset(bounds.left + width * 0.22, lightY),
        lightRadius,
        lightPaint,
      );
      canvas.drawCircle(
        Offset(bounds.right - width * 0.22, lightY),
        lightRadius,
        lightPaint,
      );
    }
  }
}
