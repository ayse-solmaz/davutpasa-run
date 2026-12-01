import 'package:flutter/material.dart';

/// Collision height categories that define how an obstacle can be avoided.
enum ObstacleHeightType {
  /// Cannot be jumped over or ducked under; must change lane.
  highBlock,

  /// Low obstacle that can be jumped over or avoided by changing lane.
  lowJump,

  /// Elevated obstacle with bottom clearance; duck/slide under or change lane.
  highDuck,
}

/// Static definition for an obstacle archetype.
class ObstacleDef {
  const ObstacleDef({
    required this.id,
    required this.assetKey,
    required this.label,
    required this.heightType,
    required this.width,
    required this.height,
    required this.clearanceY,
    required this.depth,
    required this.placeholderColor,
    required this.borderColor,
  });

  final String id;
  final String assetKey;
  final String label;
  final ObstacleHeightType heightType;

  /// Visual width at z = 0 (scale = 1.0).
  final double width;

  /// Visual height at z = 0 (scale = 1.0).
  final double height;

  /// Bottom clearance height above ground at z = 0 (non-zero for [ObstacleHeightType.highDuck]).
  final double clearanceY;

  /// Logical depth in world Z units used for collision checks.
  final double depth;

  final Color placeholderColor;
  final Color borderColor;
}

/// Phase 1 obstacle catalog covering all three height categories.
abstract final class ObstacleDefs {
  static const ObstacleDef highBlockBarrier = ObstacleDef(
    id: 'high_block_barrier',
    assetKey: 'obstacle_high_block',
    label: 'Yüksek Bariyer',
    heightType: ObstacleHeightType.highBlock,
    width: 86.0,
    height: 132.0,
    clearanceY: 0.0,
    depth: 3.6,
    placeholderColor: Color(0xFFDC2626),
    borderColor: Color(0xFFFECACA),
  );

  static const ObstacleDef lowJumpHurdle = ObstacleDef(
    id: 'low_jump_hurdle',
    assetKey: 'obstacle_low_jump',
    label: 'Alçak Engel',
    heightType: ObstacleHeightType.lowJump,
    width: 82.0,
    height: 54.0,
    clearanceY: 0.0,
    depth: 2.8,
    placeholderColor: Color(0xFFD97706),
    borderColor: Color(0xFFFEF3C7),
  );

  static const ObstacleDef highDuckBeam = ObstacleDef(
    id: 'high_duck_beam',
    assetKey: 'obstacle_high_duck',
    label: 'Üst Geçit',
    heightType: ObstacleHeightType.highDuck,
    width: 92.0,
    height: 62.0,
    clearanceY: 64.0,
    depth: 3.0,
    placeholderColor: Color(0xFF7C3AED),
    borderColor: Color(0xFFEDE9FE),
  );

  static const List<ObstacleDef> phaseOnePool = [
    highBlockBarrier,
    lowJumpHurdle,
    highDuckBeam,
  ];
}
