import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../services/asset_registry.dart';
import '../shared/constants.dart';
import '../shared/perspective_projector.dart';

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
  double _animPhase = 0.0;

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

  Color get glowColor {
    switch (type) {
      case CollectibleType.clubLogo:
        return const Color(0xFFFACC15);
      case CollectibleType.binbin:
        return const Color(0xFF34D399);
      case CollectibleType.coffee21co:
        return const Color(0xFFFB923C);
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

  /// Moves the collectible toward the player and updates bob/spin/pulse phase.
  void update(double dt, double worldSpeed) {
    z -= worldSpeed * dt;
    _animPhase += dt * 4.8;
  }

  /// Renders soft contact shadow, pulsing contrast glow, and spinning ×1.3 sprite.
  void render(
    Canvas canvas,
    PerspectiveProjector projector,
    AssetRegistry assets, {
    double opacity = 1.0,
    Color? fogColor,
    double fogFactor = 0.0,
  }) {
    if (collected || opacity <= 0.01) {
      return;
    }

    final bobOffset = math.sin(_animPhase) * 8.0;
    final spinScaleX = 0.70 + 0.30 * math.cos(_animPhase * 0.9);
    final pulse = 0.85 + 0.15 * math.sin(_animPhase * 1.6);

    final groundPoint = projector.project(
      lane: lane.toDouble(),
      z: z,
      jumpHeight: 0.0,
    );
    final itemPoint = projector.project(
      lane: lane.toDouble(),
      z: z,
      jumpHeight: jumpHeight + 12.0 + bobOffset,
    );
    final s = itemPoint.scale;

    // 1. Soft contact blob shadow on ground plane (shrinks if floating in jump arc).
    final heightFactor = (jumpHeight / 120.0).clamp(0.0, 0.55);
    AssetRegistry.drawBlobShadow(
      canvas: canvas,
      center: Offset(groundPoint.screenX, groundPoint.screenY),
      width: 44.0 * groundPoint.scale * (1.0 - heightFactor * 0.45),
      height: (11.0 * groundPoint.scale * (1.0 - heightFactor * 0.4))
          .clamp(2.0, 12.0),
      maxAlpha: 0.36 * opacity * (1.0 - heightFactor * 0.4),
    );

    final baseSize = (type == CollectibleType.clubLogo
            ? GameConstants.collectibleSpriteBaseSize * 0.88
            : GameConstants.collectibleSpriteBaseSize) *
        GameConstants.collectibleVisualScaleBoost;
    final screenSize = baseSize * s;

    // 2. Pulsing radial glow + subtle dark contrast halo (readable on light beige stone too).
    final glowCenter = Offset(
      itemPoint.screenX,
      itemPoint.screenY - screenSize * 0.5,
    );
    final glowRadius = (screenSize * 0.68 * pulse).clamp(4.0, 88.0);
    final glowRect = Rect.fromCircle(center: glowCenter, radius: glowRadius);
    canvas.drawCircle(
      glowCenter,
      glowRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            glowColor.withValues(alpha: 0.62 * opacity),
            glowColor.withValues(alpha: 0.24 * opacity),
            const Color(0x00000000),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(glowRect),
    );
    canvas.drawCircle(
      glowCenter,
      (screenSize * 0.42).clamp(3.0, 52.0),
      Paint()..color = const Color(0x3D0F172A).withValues(alpha: 0.32 * opacity),
    );

    // 3. Sprite / placeholder scaled ×1.3 with horizontal spin illusion.
    assets.renderAnchoredEntity(
      canvas: canvas,
      assetKey: assetKey,
      anchorX: itemPoint.screenX,
      anchorY: itemPoint.screenY,
      spriteWidth: baseSize,
      spriteHeight: baseSize,
      placeholderWidth: baseSize * 0.78,
      placeholderHeight: baseSize * 0.78,
      placeholderColor: placeholderColor,
      borderColor: borderColor,
      label: placeholderLabel,
      scale: s,
      cornerRadius: baseSize * 0.4,
      opacity: opacity,
      fogColor: fogColor,
      fogFactor: fogFactor * 0.5,
      horizontalScale: spinScaleX,
    );
  }
}
