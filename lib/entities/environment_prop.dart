import 'package:flutter/painting.dart';

import '../data/zone_defs.dart';
import '../services/asset_registry.dart';
import '../shared/perspective_projector.dart';

/// Decorative roadside or overhead-gate environment object rendered with
/// [PerspectiveProjector]. Strictly non-collidable.
class EnvironmentPropEntity {
  EnvironmentPropEntity({
    required this.def,
    required this.lane,
    required this.z,
  });

  final EnvironmentPropDef def;
  final double lane;
  double z;

  /// Scrolls the decoration toward the camera at world speed.
  void update(double dt, double worldSpeed) {
    z -= worldSpeed * dt;
  }

  /// Renders either an overhead zone transition gate or a roadside prop with
  /// soft contact blob shadow, depth fog, and spawn fade-in.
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

    if (def.isOverheadGate) {
      _renderOverheadGate(
        canvas: canvas,
        basePoint: basePoint,
        assets: assets,
        opacity: opacity,
        fogColor: fogColor,
        fogFactor: fogFactor,
      );
      return;
    }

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

  void _renderOverheadGate({
    required Canvas canvas,
    required ProjectedPoint basePoint,
    required AssetRegistry assets,
    required double opacity,
    required Color? fogColor,
    required double fogFactor,
  }) {
    final s = basePoint.scale;
    final gateW = def.width * s;
    final gateH = def.height * s;
    final pillarW = (gateW * 0.13).clamp(4.0, 46.0);
    final beamH = (gateH * 0.24).clamp(6.0, 56.0);

    final leftX = basePoint.screenX - gateW * 0.5;
    final rightX = basePoint.screenX + gateW * 0.5 - pillarW;
    final topY = basePoint.screenY - gateH;

    // Contact shadows under both gate pillars.
    AssetRegistry.drawBlobShadow(
      canvas: canvas,
      center: Offset(leftX + pillarW * 0.5, basePoint.screenY),
      width: pillarW * 1.4,
      height: (14.0 * s).clamp(2.0, 14.0),
      maxAlpha: 0.36 * opacity * (1.0 - fogFactor * 0.6),
    );
    AssetRegistry.drawBlobShadow(
      canvas: canvas,
      center: Offset(rightX + pillarW * 0.5, basePoint.screenY),
      width: pillarW * 1.4,
      height: (14.0 * s).clamp(2.0, 14.0),
      maxAlpha: 0.36 * opacity * (1.0 - fogFactor * 0.6),
    );

    // Zone 3 (`env_stone_arch`) renders the actual archway sprite anchored across
    // the road; other zones keep the procedural overhead transition gate.
    if (def.preferSpriteGate && assets.hasSprite(def.assetKey)) {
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
        opacity: opacity,
        fogColor: fogColor,
        fogFactor: fogFactor,
      );
      return;
    }

    final fillColor = (fogColor != null && fogFactor > 0.01)
        ? (Color.lerp(def.placeholderColor, fogColor, fogFactor * 0.7) ??
            def.placeholderColor)
        : def.placeholderColor;
    final borderColor = (fogColor != null && fogFactor > 0.01)
        ? (Color.lerp(def.borderColor, fogColor, fogFactor * 0.7) ??
            def.borderColor)
        : def.borderColor;

    final fillPaint = Paint()..color = fillColor.withValues(alpha: 0.92 * opacity);
    final strokePaint = Paint()
      ..color = borderColor.withValues(alpha: 0.9 * opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (2.2 * s).clamp(0.8, 3.0);

    final leftPillar = Rect.fromLTWH(leftX, topY, pillarW, gateH);
    final rightPillar = Rect.fromLTWH(rightX, topY, pillarW, gateH);
    final topBeam = Rect.fromLTWH(leftX, topY, gateW, beamH);

    canvas.drawRect(leftPillar, fillPaint);
    canvas.drawRect(rightPillar, fillPaint);
    canvas.drawRect(topBeam, fillPaint);
    canvas.drawRect(leftPillar, strokePaint);
    canvas.drawRect(rightPillar, strokePaint);
    canvas.drawRect(topBeam, strokePaint);

    // Gate title banner centered on overhead beam.
    if (gateW >= 70.0 && beamH >= 12.0 && opacity > 0.15) {
      final tp = TextPainter(
        text: TextSpan(
          text: def.label,
          style: TextStyle(
            color: Color.fromRGBO(255, 255, 255, opacity),
            fontSize: (beamH * 0.48).clamp(7.0, 20.0),
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: gateW - pillarW * 2);
      tp.paint(
        canvas,
        Offset(
          basePoint.screenX - tp.width * 0.5,
          topY + (beamH - tp.height) * 0.5,
        ),
      );
    }
  }
}
