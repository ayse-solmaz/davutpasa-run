import 'dart:ui';

import '../assets/asset_registry.dart';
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

  /// Moves the obstacle closer to the player based on forward world speed.
  void update(double dt, double worldSpeed) {
    z -= worldSpeed * dt;
  }

  /// Renders the obstacle (and support legs for [ObstacleHeightType.highDuck]).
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
      cornerRadius: 6.0,
    );
  }
}
