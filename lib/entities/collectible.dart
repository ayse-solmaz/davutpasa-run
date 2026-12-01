import 'dart:math' as math;
import 'dart:ui';

import '../assets/asset_registry.dart';
import '../core/constants.dart';
import '../core/perspective_projector.dart';

/// Types of collectible items placed along the track.
enum CollectibleType {
  clubLogo,
  binbin,
  coffee21co,
}

/// Active collectible entity in logical (lane, z, jumpHeight) coordinates.
class CollectibleEntity {
  CollectibleEntity({
    required this.type,
    required this.lane,
    required this.z,
    this.jumpHeight = 0.0,
  });

  final CollectibleType type;
  final int lane;
  double z;
  final double jumpHeight;
  bool collected = false;
  double _bobPhase = 0.0;

  String get assetKey {
    switch (type) {
      case CollectibleType.clubLogo:
        return GameConstants.collectibleLogoKey;
      case CollectibleType.binbin:
        return GameConstants.collectibleBinbinKey;
      case CollectibleType.coffee21co:
        return GameConstants.collectibleCoffeeKey;
    }
  }

  String get placeholderLabel {
    switch (type) {
      case CollectibleType.clubLogo:
        return 'SKY/MOB';
      case CollectibleType.binbin:
        return 'BinBin';
      case CollectibleType.coffee21co:
        return '21co';
    }
  }

  Color get placeholderColor {
    switch (type) {
      case CollectibleType.clubLogo:
        return const Color(0xFFF59E0B);
      case CollectibleType.binbin:
        return const Color(0xFF10B981);
      case CollectibleType.coffee21co:
        return const Color(0xFF92400E);
    }
  }

  Color get borderColor {
    switch (type) {
      case CollectibleType.clubLogo:
        return const Color(0xFFFEF3C7);
      case CollectibleType.binbin:
        return const Color(0xFFD1FAE5);
      case CollectibleType.coffee21co:
        return const Color(0xFFFDE68A);
    }
  }

  /// Moves the collectible toward the player and updates subtle float bobbing.
  void update(double dt, double worldSpeed) {
    z -= worldSpeed * dt;
    _bobPhase += dt * 5.0;
  }

  /// Renders the collectible shadow and bottom-center anchored sprite/placeholder.
  void render(
    Canvas canvas,
    PerspectiveProjector projector,
    AssetRegistry assets,
  ) {
    if (collected) {
      return;
    }

    final bobOffset = math.sin(_bobPhase) * 6.0;
    final groundPoint = projector.project(
      lane: lane.toDouble(),
      z: z,
      jumpHeight: 0.0,
    );
    final itemPoint = projector.project(
      lane: lane.toDouble(),
      z: z,
      jumpHeight: jumpHeight + 10.0 + bobOffset,
    );
    final s = itemPoint.scale;

    final shadowRect = Rect.fromCenter(
      center: Offset(groundPoint.screenX, groundPoint.screenY),
      width: 34.0 * groundPoint.scale,
      height: (8.0 * groundPoint.scale).clamp(2.0, 10.0),
    );
    canvas.drawOval(
      shadowRect,
      Paint()..color = const Color(0x40000000),
    );

    final size = type == CollectibleType.clubLogo
        ? GameConstants.collectibleSpriteBaseSize * 0.85
        : GameConstants.collectibleSpriteBaseSize;

    assets.renderAnchoredEntity(
      canvas: canvas,
      assetKey: assetKey,
      anchorX: itemPoint.screenX,
      anchorY: itemPoint.screenY,
      spriteWidth: size,
      spriteHeight: size,
      placeholderWidth: size * 0.8,
      placeholderHeight: size * 0.8,
      placeholderColor: placeholderColor,
      borderColor: borderColor,
      label: placeholderLabel,
      scale: s,
      cornerRadius: size * 0.4,
    );
  }
}
