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

  /// Renders the prop shadow and sprite/placeholder via [PerspectiveProjector].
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
    final width = def.width * s;
    final height = def.height * s;

    final shadowRect = Rect.fromCenter(
      center: Offset(basePoint.screenX, basePoint.screenY),
      width: width * 0.9,
      height: (10.0 * s).clamp(2.0, 12.0),
    );
    canvas.drawOval(
      shadowRect,
      Paint()..color = const Color(0x38000000),
    );

    final bounds = Rect.fromLTWH(
      basePoint.screenX - width * 0.5,
      basePoint.screenY - height,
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
      cornerRadius: 8.0,
    );
  }
}
