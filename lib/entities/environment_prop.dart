import 'dart:ui';

import '../assets/asset_registry.dart';
import '../core/perspective_projector.dart';
import '../data/zone_defs.dart';

/// Decorative roadside environment object (trees, benches, buildings, arches)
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

  /// Renders soft contact blob shadow and bottom-center anchored sprite/placeholder.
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

    final basePoint = projector.project(
      lane: lane,
      z: z,
      jumpHeight: 0.0,
    );
    final s = basePoint.scale;
    final hasSprite = assets.hasSprite(def.assetKey);
    final spriteSize = assets.resolveSpriteSize(
      assetKey: def.assetKey,
      fallbackWidth: def.spriteWidth,
      fallbackHeight: def.spriteHeight,
    );

    final shadowW = (hasSprite ? spriteSize.width * 0.72 : def.width * 0.9) * s;
    AssetRegistry.drawBlobShadow(
      canvas: canvas,
      center: Offset(basePoint.screenX, basePoint.screenY),
      width: shadowW,
      height: (14.0 * s).clamp(2.0, 15.0),
      maxAlpha: 0.34 * opacity * (1.0 - fogFactor * 0.6),
    );

    assets.renderAnchoredEntity(
      canvas: canvas,
      assetKey: def.assetKey,
      anchorX: basePoint.screenX,
      anchorY: basePoint.screenY,
      spriteWidth: spriteSize.width,
      spriteHeight: spriteSize.height,
      placeholderWidth: def.width,
      placeholderHeight: def.height,
      placeholderColor: def.placeholderColor,
      borderColor: def.borderColor,
      label: def.label,
      scale: s,
      cornerRadius: 8.0,
      opacity: opacity,
      fogColor: fogColor,
      fogFactor: fogFactor,
    );
  }
}
