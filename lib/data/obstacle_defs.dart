import 'package:flutter/material.dart';

import '../shared/constants.dart';

/// Collision height categories that define how an obstacle can be avoided.
enum ObstacleHeightType {
  /// Cannot be jumped over or ducked under; must change lane.
  /// Contract: visible and logical height >= 1.5H (H = player height = 112).
  highBlock,

  /// Low obstacle that can be jumped over or avoided by changing lane.
  /// Contract: logical height in 0.25H..0.45H (28..50.4).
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
    this.spriteWidth = GameConstants.envStandardSpriteBaseSize,
    this.spriteHeight = GameConstants.envStandardSpriteBaseSize,
    this.isMovingVehicle = false,
    this.approachSpeedMultiplier = 1.0,
    this.vehicleSlotLabel,
    this.walkableRoof = false,
  });

  final String id;
  final String assetKey;
  final String label;
  final ObstacleHeightType heightType;

  /// Logical width at z = 0 (used for placeholder & reference).
  final double width;

  /// Logical collision height at z = 0 (must agree with visual readability contract).
  final double height;

  /// Logical bottom clearance height above ground at z = 0 (non-zero for [ObstacleHeightType.highDuck]).
  final double clearanceY;

  /// Logical depth in world Z units used for collision checks.
  final double depth;

  /// Fallback sprite display dimensions at z = 0 when manifest width/height is absent.
  final double spriteWidth;
  final double spriteHeight;

  final Color placeholderColor;
  final Color borderColor;

  /// True for oncoming vehicles (41AT, Ring, M1A) that approach faster than static obstacles.
  final bool isMovingVehicle;

  /// Multiplier applied to world speed when computing obstacle approach speed.
  final double approachSpeedMultiplier;

  /// Optional short text stamped onto a vehicle sprite's `label_slot`.
  final String? vehicleSlotLabel;

  /// True for parked vehicles whose roof (at [height]) can be walked on.
  ///
  /// The roof is taller than the jump apex, so it is reached by a ramp or by
  /// jumping across from another roof. Hitting the front or side from below
  /// still ends the run like any HIGH_BLOCK.
  final bool walkableRoof;
}

/// Obstacle catalog adhering strictly to the visual-logical contract:
/// - All HIGH_BLOCK obstacles: logical height >= 170 (>= 1.5H > jumpApex 125.6).
/// - All LOW_JUMP obstacles: logical height in 36..48 (0.25H..0.45H).
/// - `env_barrier_01` is strictly HIGH_BLOCK only.
/// - Low common obstacles use `env_low_barrier_01` and `env_cone_row_01`.
abstract final class ObstacleDefs {
  // --- Common Obstacles (HIGH_BLOCK & LOW_JUMP balanced) ---
  static const ObstacleDef highBlockBarrier = ObstacleDef(
    id: 'high_block_barrier',
    assetKey: 'env_barrier_01',
    label: 'Yüksek Bariyer',
    heightType: ObstacleHeightType.highBlock,
    width: 92.0,
    height: 176.0,
    clearanceY: 0.0,
    depth: 3.4,
    spriteWidth: GameConstants.envTallSpriteBaseWidth,
    spriteHeight: 180.0,
    placeholderColor: Color(0xFFDC2626),
    borderColor: Color(0xFFFECACA),
  );

  static const ObstacleDef lowBarrier = ObstacleDef(
    id: 'low_barrier',
    assetKey: 'env_low_barrier_01',
    label: 'Alçak Bariyer',
    heightType: ObstacleHeightType.lowJump,
    width: 82.0,
    height: 44.0,
    clearanceY: 0.0,
    depth: 2.8,
    spriteWidth: GameConstants.envLowSpriteBaseSize,
    spriteHeight: 54.0,
    placeholderColor: Color(0xFFEAB308),
    borderColor: Color(0xFFFEF9C3),
  );

  /// Alias kept for backward compatibility with Phase 1–3 tests.
  static const ObstacleDef lowJumpHurdle = lowBarrier;

  static const ObstacleDef coneRow = ObstacleDef(
    id: 'cone_row',
    assetKey: 'env_cone_row_01',
    label: 'Koni Sırası',
    heightType: ObstacleHeightType.lowJump,
    width: 84.0,
    height: 40.0,
    clearanceY: 0.0,
    depth: 2.6,
    spriteWidth: GameConstants.envLowSpriteBaseSize,
    spriteHeight: 48.0,
    placeholderColor: Color(0xFFF97316),
    borderColor: Color(0xFFFFEDD5),
  );

  static const ObstacleDef highDuckBeam = ObstacleDef(
    id: 'high_duck_beam',
    assetKey: 'env_overhead_beam_01',
    label: 'Üst Geçit',
    heightType: ObstacleHeightType.highDuck,
    width: 92.0,
    height: 62.0,
    clearanceY: 64.0,
    depth: 3.0,
    spriteWidth: GameConstants.envStandardSpriteBaseSize,
    spriteHeight: GameConstants.envLowSpriteBaseSize,
    placeholderColor: Color(0xFF7C3AED),
    borderColor: Color(0xFFEDE9FE),
  );

  static const List<ObstacleDef> phaseOnePool = [
    highBlockBarrier,
    lowBarrier,
    highDuckBeam,
  ];

  // --- Zone 1: Kampüs Yolu & Metro (oncoming vehicles) ---
  static const ObstacleDef bus41AT = ObstacleDef(
    id: 'vehicle_41at',
    assetKey: 'veh_bus_41at_front',
    label: '41AT',
    vehicleSlotLabel: '41AT',
    heightType: ObstacleHeightType.highBlock,
    width: 96.0,
    height: 184.0,
    clearanceY: 0.0,
    depth: 7.2,
    spriteWidth: GameConstants.vehicleSpriteBaseSize,
    spriteHeight: GameConstants.vehicleSpriteBaseSize,
    placeholderColor: Color(0xFFEAB308),
    borderColor: Color(0xFFFEF9C3),
    isMovingVehicle: true,
    approachSpeedMultiplier: 1.0 + GameConstants.vehicleRelativeSpeedFactor,
  );

  static const ObstacleDef campusRing = ObstacleDef(
    id: 'vehicle_ring',
    assetKey: 'veh_bus_ring_front',
    label: 'Kampüs İçi Ring',
    vehicleSlotLabel: 'RİNG',
    heightType: ObstacleHeightType.highBlock,
    width: 94.0,
    height: 180.0,
    clearanceY: 0.0,
    depth: 6.6,
    spriteWidth: GameConstants.vehicleSpriteBaseSize,
    spriteHeight: GameConstants.vehicleSpriteBaseSize,
    placeholderColor: Color(0xFF1D4ED8),
    borderColor: Color(0xFFBFDBFE),
    isMovingVehicle: true,
    approachSpeedMultiplier: 1.0 + GameConstants.vehicleRelativeSpeedFactor * 0.9,
  );

  static const ObstacleDef metroM1A = ObstacleDef(
    id: 'vehicle_m1a',
    assetKey: 'veh_metro_m1a_front',
    label: 'M1A Metro',
    vehicleSlotLabel: 'M1A',
    heightType: ObstacleHeightType.highBlock,
    width: 98.0,
    height: 188.0,
    clearanceY: 0.0,
    depth: 8.4,
    spriteWidth: GameConstants.vehicleSpriteBaseSize,
    spriteHeight: GameConstants.vehicleSpriteBaseSize,
    placeholderColor: Color(0xFFB91C1C),
    borderColor: Color(0xFFE2E8F0),
    isMovingVehicle: true,
    approachSpeedMultiplier: 1.0 + GameConstants.vehicleRelativeSpeedFactor * 1.15,
  );

  // --- Zone 1: parked buses with walkable roofs (chained, optional ramp) ---
  static const ObstacleDef parkedBus41AT = ObstacleDef(
    id: 'parked_bus_41at',
    assetKey: 'veh_parked_bus_41at',
    label: '41AT',
    vehicleSlotLabel: '41AT',
    heightType: ObstacleHeightType.highBlock,
    width: 96.0,
    height: 184.0,
    clearanceY: 0.0,
    depth: GameConstants.parkedBusDepth,
    spriteWidth: GameConstants.vehicleSpriteBaseSize,
    spriteHeight: GameConstants.vehicleSpriteBaseSize,
    placeholderColor: Color(0xFFEAB308),
    borderColor: Color(0xFFFEF9C3),
    walkableRoof: true,
  );

  static const ObstacleDef parkedRing = ObstacleDef(
    id: 'parked_ring',
    assetKey: 'veh_parked_ring',
    label: 'Kampüs İçi Ring',
    vehicleSlotLabel: 'RİNG',
    heightType: ObstacleHeightType.highBlock,
    width: 96.0,
    height: 184.0,
    clearanceY: 0.0,
    depth: GameConstants.parkedBusDepth,
    spriteWidth: GameConstants.vehicleSpriteBaseSize,
    spriteHeight: GameConstants.vehicleSpriteBaseSize,
    placeholderColor: Color(0xFF1D4ED8),
    borderColor: Color(0xFFBFDBFE),
    walkableRoof: true,
  );

  // --- Zone 2: Orta Bahçe ---
  static const ObstacleDef gardenTree = ObstacleDef(
    id: 'garden_tree',
    assetKey: 'env_tree_01',
    label: 'Ağaç',
    heightType: ObstacleHeightType.highBlock,
    width: 88.0,
    height: 196.0,
    clearanceY: 0.0,
    depth: 3.6,
    spriteWidth: GameConstants.envTallSpriteBaseWidth,
    spriteHeight: GameConstants.envTallSpriteBaseHeight,
    placeholderColor: Color(0xFF15803D),
    borderColor: Color(0xFFBBF7D0),
  );

  static const ObstacleDef gardenGazebo = ObstacleDef(
    id: 'garden_gazebo',
    assetKey: 'env_gazebo_01',
    label: 'Çardak',
    heightType: ObstacleHeightType.highBlock,
    width: 94.0,
    height: 178.0,
    clearanceY: 0.0,
    depth: 4.4,
    spriteWidth: GameConstants.envTallSpriteBaseWidth,
    spriteHeight: 184.0,
    placeholderColor: Color(0xFF92400E),
    borderColor: Color(0xFFFDE68A),
  );

  static const ObstacleDef campusCat = ObstacleDef(
    id: 'campus_cat',
    assetKey: 'env_cat_01',
    label: 'Kampüs Kedisi',
    heightType: ObstacleHeightType.lowJump,
    width: 68.0,
    height: 40.0,
    clearanceY: 0.0,
    depth: 2.4,
    spriteWidth: GameConstants.envLowSpriteBaseSize * 1.45,
    spriteHeight: GameConstants.envLowSpriteBaseSize * 1.45,
    placeholderColor: Color(0xFFF97316),
    borderColor: Color(0xFFFFEDD5),
  );

  // --- Zone 3: Taş Bina ---
  static const ObstacleDef vendingMachine = ObstacleDef(
    id: 'vending_machine',
    assetKey: 'env_vending_01',
    label: 'Otomat',
    heightType: ObstacleHeightType.highBlock,
    width: 84.0,
    height: 178.0,
    clearanceY: 0.0,
    depth: 3.6,
    spriteWidth: GameConstants.envTallSpriteBaseWidth,
    spriteHeight: 184.0,
    placeholderColor: Color(0xFF0E7490),
    borderColor: Color(0xFFCFFAFE),
  );

  static const ObstacleDef stairRailing = ObstacleDef(
    id: 'stair_railing',
    assetKey: 'env_railing_01',
    label: 'Merdiven Korkuluğu',
    heightType: ObstacleHeightType.highBlock,
    width: 88.0,
    height: 172.0,
    clearanceY: 0.0,
    depth: 4.0,
    spriteWidth: GameConstants.envTallSpriteBaseWidth,
    spriteHeight: 176.0,
    placeholderColor: Color(0xFF57534E),
    borderColor: Color(0xFFE7E5E4),
  );

  static const ObstacleDef classroomDesk = ObstacleDef(
    id: 'classroom_desk',
    assetKey: 'env_desk_row_01',
    label: 'Sıra',
    heightType: ObstacleHeightType.lowJump,
    width: 84.0,
    height: 46.0,
    clearanceY: 0.0,
    depth: 2.8,
    spriteWidth: GameConstants.envLowSpriteBaseSize,
    spriteHeight: GameConstants.envLowSpriteBaseSize,
    placeholderColor: Color(0xFFB45309),
    borderColor: Color(0xFFFEF3C7),
  );

  // --- Zone 4: Kütüphane ---
  static const ObstacleDef tallBookshelf = ObstacleDef(
    id: 'tall_bookshelf',
    assetKey: 'env_bookshelf_01',
    label: 'Yüksek Kitaplık',
    heightType: ObstacleHeightType.highBlock,
    width: 90.0,
    height: 204.0,
    clearanceY: 0.0,
    depth: 4.0,
    spriteWidth: GameConstants.envTallSpriteBaseWidth,
    spriteHeight: GameConstants.envTallSpriteBaseHeight,
    placeholderColor: Color(0xFF7C2D12),
    borderColor: Color(0xFFFED7AA),
  );

  static const ObstacleDef studyDeskLow = ObstacleDef(
    id: 'study_desk_low',
    assetKey: 'env_study_desk_01',
    label: 'Çalışma Masası',
    heightType: ObstacleHeightType.lowJump,
    width: 86.0,
    height: 46.0,
    clearanceY: 0.0,
    depth: 3.0,
    spriteWidth: GameConstants.envLowSpriteBaseSize,
    spriteHeight: GameConstants.envLowSpriteBaseSize,
    placeholderColor: Color(0xFFA16207),
    borderColor: Color(0xFFFEF08A),
  );

  static const ObstacleDef studyDeskHigh = ObstacleDef(
    id: 'study_desk_high',
    assetKey: 'env_overhead_beam_01',
    label: 'Çalışma Kemeri',
    heightType: ObstacleHeightType.highDuck,
    width: 92.0,
    height: 60.0,
    clearanceY: 64.0,
    depth: 3.0,
    spriteWidth: GameConstants.envStandardSpriteBaseSize,
    spriteHeight: GameConstants.envLowSpriteBaseSize,
    placeholderColor: Color(0xFF4F46E5),
    borderColor: Color(0xFFE0E7FF),
  );

  // --- Common Crowd Obstacles ---
  static const ObstacleDef studentCrowd = ObstacleDef(
    id: 'student_crowd',
    assetKey: 'env_crowd_01',
    label: 'Öğrenci Grubu',
    heightType: ObstacleHeightType.highBlock,
    width: 90.0,
    height: 172.0,
    clearanceY: 0.0,
    depth: 3.6,
    spriteWidth: GameConstants.envTallSpriteBaseWidth,
    spriteHeight: 174.0,
    placeholderColor: Color(0xFF0F766E),
    borderColor: Color(0xFFCCFBF1),
  );

  static const ObstacleDef studentCrowdLarge = ObstacleDef(
    id: 'student_crowd_large',
    assetKey: 'env_crowd_large_01',
    label: 'Öğrenci Kalabalığı',
    heightType: ObstacleHeightType.highBlock,
    width: 96.0,
    height: 178.0,
    clearanceY: 0.0,
    depth: 4.2,
    spriteWidth: GameConstants.envTallSpriteBaseWidth,
    spriteHeight: 182.0,
    placeholderColor: Color(0xFF0D9488),
    borderColor: Color(0xFF99F6E4),
  );

  /// Balanced common obstacle pool with higher weight for campus student crowds.
  ///
  /// Includes the overhead beam (twice, for weight) so every zone has
  /// obstacles to slide under, not only to jump over or dodge.
  static const List<ObstacleDef> commonObstacles = [
    highBlockBarrier,
    lowBarrier,
    coneRow,
    highDuckBeam,
    highDuckBeam,
    studentCrowd,
    studentCrowdLarge,
    studentCrowdLarge,
  ];

  /// Complete catalog of all obstacle definitions for contract verification tests.
  static const List<ObstacleDef> allDefs = [
    highBlockBarrier,
    lowBarrier,
    coneRow,
    highDuckBeam,
    bus41AT,
    campusRing,
    metroM1A,
    parkedBus41AT,
    parkedRing,
    gardenTree,
    gardenGazebo,
    campusCat,
    vendingMachine,
    stairRailing,
    classroomDesk,
    tallBookshelf,
    studyDeskLow,
    studyDeskHigh,
    studentCrowd,
    studentCrowdLarge,
  ];
}
