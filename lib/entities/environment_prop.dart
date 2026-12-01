import 'dart:ui';

import '../assets/asset_registry.dart';
import '../core/perspective_projector.dart';
import '../data/zone_defs.dart';

/// Decorative roadside environment object (trees, benches, buildings, etc.)
/// rendered with [PerspectiveProjector] on the sides of the road. Non-collidable.
class EnvironmentPropEntity {
  EnvironmentPropEntity({
    required this.def,
    required this.lane,
    required this.z,
  });

  final EnvironmentPropDef def;
  final double lane;
  double z;

  /// Scrolls the roadside decoration toward the camera at world speed.
  void update(double dt, double worldSpeed) {
    z -= worldSpeed * dt;
  }

  /// Renders the prop shadow and bottom-center anchored sprite/placeholder.
  void render(
    Canvas canvas,
    PerspectiveProjector projector,
    AssetRegistry assets,
  ) {
    final basePoint = projector.project(
      lane: lane,
      z: z,
      jumpHeight: 0.0,
    );
    final s = basePoint.scale;
    final hasSprite = assets.hasSprite(def.assetKey);
    final shadowW = (hasSprite ? def.spriteWidth * 0.7 : def.width * 0.9) * s;

    final shadowRect = Rect.fromCenter(
      center: Offset(basePoint.screenX, basePoint.screenY),
      width: shadowW,
      height: (10.0 * s).clamp(2.0, 12.0),
    );
    canvas.drawOval(
      shadowRect,
      Paint()..color = const Color(0x38000000),
    );

    assets.renderAnchoredEntity(
      canvas: canvas,
      assetKey: def.assetKey,
      anchorX: basePoint.screenX,
      anchorY: basePoint.screenY,
      spriteWidth: def.spriteWidth,
      spriteHeight: def.spriteHeight,
      placeholderWidth: def.width,
      placeholderHeight: def.height,
      placeholderColor: def.placeholderColor,
      borderColor: def.borderColor,
      label: def.label,
      scale: s,
      cornerRadius: 8.0,
    );
  }
}
