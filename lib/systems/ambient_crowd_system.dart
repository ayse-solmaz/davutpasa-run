import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../data/zone_defs.dart';
import '../services/asset_registry.dart';
import '../shared/constants.dart';
import '../shared/perspective_projector.dart';

class _AmbientStudent {
  bool active = false;
  int variant = 1; // 1..5 for crowd_01..05, or 1..2 for crowd_sit_01..02
  bool isSitting = false;
  double lane = 0.0;
  double z = 0.0;
  double animOffset = 0.0;
}

/// Fixed-capacity pooled ambient student crowd lining both sidewalks.
/// Strictly decorative (non-collidable) with 2-frame 4 fps walk/idle animation
/// and graceful stylized fallback when `crowd_*` sprites are not yet present.
class AmbientCrowdSystem {
  AmbientCrowdSystem({
    int maxCount = GameConstants.maxAmbientCrowdCount,
    math.Random? random,
  })  : _pool = List<_AmbientStudent>.generate(maxCount, (_) => _AmbientStudent()),
        _random = random ?? math.Random();

  static const List<Color> _jacketPalette = [
    Color(0xFF2563EB),
    Color(0xFFDC2626),
    Color(0xFF16A34A),
    Color(0xFFD97706),
    Color(0xFF7C3AED),
  ];

  final List<_AmbientStudent> _pool;
  final math.Random _random;
  double _animClock = 0.0;
  double _distanceUntilNextGroup = 0.0;

  /// Populates initial sidewalk student groups across the visible road depth.
  void seedInitial(ZoneDef zone) {
    reset();
    final spacing = _spacingForZone(zone);
    for (var z = 14.0; z <= GameConstants.sidePropSpawnZ; z += spacing) {
      _spawnGroupPairAt(z: z, zone: zone);
    }
    _distanceUntilNextGroup = spacing;
  }

  /// Advances crowd positions, walk animation clock, and spawns new groups.
  void update({
    required double dt,
    required double worldSpeed,
    required double deltaDistance,
    required ZoneDef zone,
  }) {
    _animClock += dt;
    for (final student in _pool) {
      if (!student.active) {
        continue;
      }
      student.z -= worldSpeed * dt;
      if (student.z < GameConstants.sidePropDespawnZ) {
        student.active = false;
      }
    }

    _distanceUntilNextGroup -= deltaDistance;
    if (_distanceUntilNextGroup <= 0.0) {
      _spawnGroupPairAt(z: GameConstants.sidePropSpawnZ, zone: zone);
      _distanceUntilNextGroup = _spacingForZone(zone);
    }
  }

  double _spacingForZone(ZoneDef zone) {
    final effectiveDensity = (GameConstants.ambientCrowdDensity *
            zone.crowdDensityMultiplier)
        .clamp(0.35, 2.5);
    return (GameConstants.ambientCrowdBaseSpacingZ / effectiveDensity)
        .clamp(6.0, 28.0);
  }

  void _spawnGroupPairAt({
    required double z,
    required ZoneDef zone,
  }) {
    for (final side in const [-1.0, 1.0]) {
      final groupSize = 2 + _random.nextInt(2); // 2-3 students per group
      final baseSidewalkLane = side *
          (GameConstants.roadHalfWidthLanes +
              GameConstants.curbWidthLanes +
              0.42 +
              _random.nextDouble() * 0.48);
      final spawnSitting = _random.nextDouble() < 0.22;

      for (var i = 0; i < groupSize; i++) {
        final slot = _acquire();
        if (slot == null) {
          return;
        }
        final sitting = spawnSitting && i == 0;
        slot
          ..active = true
          ..isSitting = sitting
          ..variant = sitting ? (1 + _random.nextInt(2)) : (1 + _random.nextInt(5))
          ..lane = baseSidewalkLane + (_random.nextDouble() - 0.5) * 0.36
          ..z = z + (_random.nextDouble() - 0.5) * 3.4
          ..animOffset = _random.nextDouble() * 2.0;
      }
    }
  }

  _AmbientStudent? _acquire() {
    for (final s in _pool) {
      if (!s.active) {
        return s;
      }
    }
    return null;
  }

  /// Collects depth-sortable draw entries for all active ambient students.
  void collectDrawEntries({
    required void Function(double z, VoidCallback draw) addItem,
    required Canvas canvas,
    required PerspectiveProjector projector,
    required AssetRegistry assets,
    required double Function(double z) opacityForZ,
    required Color fogColor,
    required double Function(double z) fogFactorForZ,
  }) {
    for (final student in _pool) {
      if (!student.active) {
        continue;
      }
      final z = student.z;
      addItem(
        z,
        () => _renderStudent(
          student: student,
          canvas: canvas,
          projector: projector,
          assets: assets,
          opacity: opacityForZ(z),
          fogColor: fogColor,
          fogFactor: fogFactorForZ(z),
        ),
      );
    }
  }

  void _renderStudent({
    required _AmbientStudent student,
    required Canvas canvas,
    required PerspectiveProjector projector,
    required AssetRegistry assets,
    required double opacity,
    required Color fogColor,
    required double fogFactor,
  }) {
    if (opacity <= 0.01) {
      return;
    }

    final pt = projector.project(lane: student.lane, z: student.z);
    final s = pt.scale;
    final frameIndex = ((_animClock + student.animOffset) *
                GameConstants.ambientCrowdAnimFps)
            .floor() %
        2;

    final assetKey = student.isSitting
        ? 'crowd_sit_0${student.variant}'
        : 'crowd_0${student.variant}_walk_0$frameIndex';

    // Soft contact blob shadow on sidewalk.
    AssetRegistry.drawBlobShadow(
      canvas: canvas,
      center: Offset(pt.screenX, pt.screenY),
      width: 44.0 * s,
      height: (11.0 * s).clamp(2.0, 12.0),
      maxAlpha: 0.34 * opacity * (1.0 - fogFactor * 0.6),
    );

    if (assets.hasSprite(assetKey)) {
      final spriteSize = assets.resolveSpriteSize(
        assetKey: assetKey,
        fallbackWidth: GameConstants.ambientCrowdSpriteWidth,
        fallbackHeight: GameConstants.ambientCrowdSpriteHeight,
      );
      assets.renderAnchoredEntity(
        canvas: canvas,
        assetKey: assetKey,
        anchorX: pt.screenX,
        anchorY: pt.screenY,
        spriteWidth: spriteSize.width,
        spriteHeight: spriteSize.height,
        placeholderWidth: 42.0,
        placeholderHeight: 96.0,
        placeholderColor: _jacketPalette[(student.variant - 1) % _jacketPalette.length],
        borderColor: const Color(0xFFFFFFFF),
        label: '',
        scale: s,
        opacity: opacity,
        fogColor: fogColor,
        fogFactor: fogFactor,
      );
      return;
    }

    // Stylized mini-student silhouette fallback when `crowd_*` PNGs are not yet in manifest.
    final baseColor = _jacketPalette[(student.variant - 1) % _jacketPalette.length];
    final bodyColor = (Color.lerp(baseColor, fogColor, fogFactor * 0.8) ?? baseColor)
        .withValues(alpha: opacity);
    final skinColor = (Color.lerp(const Color(0xFFFDE68A), fogColor, fogFactor * 0.8) ??
            const Color(0xFFFDE68A))
        .withValues(alpha: opacity);
    final pantsColor = (Color.lerp(const Color(0xFF1E293B), fogColor, fogFactor * 0.8) ??
            const Color(0xFF1E293B))
        .withValues(alpha: opacity);

    final h = (student.isSitting ? 68.0 : 92.0) * s;
    final w = 34.0 * s;
    final bob = (!student.isSitting && frameIndex == 1) ? 3.5 * s : 0.0;
    final cx = pt.screenX;
    final footY = pt.screenY - bob;

    // Legs
    final legH = h * (student.isSitting ? 0.32 : 0.40);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - w * 0.34, footY - legH, w * 0.68, legH),
        Radius.circular(3.0 * s),
      ),
      Paint()..color = pantsColor,
    );

    // Torso / jacket
    final torsoH = h * 0.38;
    final torsoBottom = footY - legH + 2.0 * s;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - w * 0.44, torsoBottom - torsoH, w * 0.88, torsoH),
        Radius.circular(5.0 * s),
      ),
      Paint()..color = bodyColor,
    );

    // Head
    final headR = (w * 0.30).clamp(2.0, 14.0);
    canvas.drawCircle(
      Offset(cx, torsoBottom - torsoH - headR * 0.85),
      headR,
      Paint()..color = skinColor,
    );
  }

  /// Clears all active ambient students.
  void reset() {
    _animClock = 0.0;
    _distanceUntilNextGroup = 0.0;
    for (final s in _pool) {
      s.active = false;
    }
  }
}
