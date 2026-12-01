import 'package:flutter/material.dart';

/// Centralized game constants for Davutpasa Run.
/// No magic numbers should be scattered across game logic.
abstract final class GameConstants {
  // Perspective projection constants
  static const double focal = 18.0;
  static const double horizonYRatio = 0.28;
  static const double groundYRatio = 0.84;
  static const double defaultHorizonY = 220.0;
  static const double defaultGroundY = 680.0;
  static const double laneSpacing = 112.0;
  static const double maxLaneWidthFraction = 0.27;
  static const double minProjectionDenominator = 0.001;

  // World depth bounds (in world Z units; 1 unit = 1 meter)
  static const double playerZ = 0.0;
  static const double spawnZ = 140.0;
  static const double despawnZ = -12.0;
  static const double roadHorizonZ = 155.0;

  // Lane configuration (-1: left, 0: center, 1: right)
  static const int minLane = -1;
  static const int centerLane = 0;
  static const int maxLane = 1;
  static const int laneCount = 3;
  static const double laneSwitchDuration = 0.14;

  // Player physics & dimensions (at z = 0, scale = 1)
  static const double playerWidth = 64.0;
  static const double playerStandHeight = 112.0;
  static const double playerSlideHeight = 48.0;
  static const double playerDepth = 2.4;
  static const double jumpVelocity = 760.0;
  static const double gravity = 2300.0;
  static const double fastFallVelocity = -1350.0;
  static const double slideDuration = 0.65;

  // Speed & difficulty progression (units/sec)
  static const double baseSpeed = 28.0;
  static const double maxSpeed = 64.0;
  static const double speedIncreasePerMeter = 0.018;
  static const double scorePerMeter = 10.0;

  // Spawner & fairness constants
  static const double initialSpawnDelayZ = 42.0;
  static const double minRowSpacingZ = 22.0;
  static const double maxRowSpacingZ = 34.0;
  static const double reactionBufferSeconds = 0.28;
  static const double twoObstacleRowChance = 0.55;
  static const double threeObstacleRowChance = 0.20;

  // Collision thresholds (logical coordinates)
  static const double collisionLaneThreshold = 0.42;
  static const double sideGrazeFrontRatio = 0.35;
  static const double jumpClearanceForgiveness = 8.0;

  // Touch / swipe input thresholds
  static const double minSwipeDistance = 28.0;
  static const double swipeAxisBias = 1.15;

  // Ground visual constants
  static const double groundStripeIntervalZ = 8.0;
  static const double groundStripeLengthZ = 3.2;
  static const double roadHalfWidthLanes = 1.65;
  static const double shoulderWidthLanes = 0.35;

  // Placeholder visual colors
  static const Color skyTopColor = Color(0xFF1A2A4A);
  static const Color skyBottomColor = Color(0xFF4A78A8);
  static const Color grassColor = Color(0xFF2D5A3C);
  static const Color roadColor = Color(0xFF3A3F4B);
  static const Color shoulderColor = Color(0xFF565E6E);
  static const Color laneLineColor = Color(0xFFDCE2EC);
  static const Color playerColor = Color(0xFF2563EB);
  static const Color playerSlideColor = Color(0xFF1D4ED8);
  static const Color playerBorderColor = Color(0xFFDBEAFE);

  // User-facing Turkish strings (Phase 1)
  static const String appTitle = 'Davutpaşa Run';
  static const String playerLabel = 'Öğrenci';
  static const String hudScoreLabel = 'SKOR';
  static const String hudDistanceLabel = 'MESAFE';
  static const String hudSpeedLabel = 'HIZ';
  static const String hudControlsHint =
      'Kaydır veya A/D • W/↑ Zıpla • S/↓ Kay';
  static const String gameOverTitle = 'Oyun Bitti';
  static const String gameOverScoreLabel = 'Toplam Skor';
  static const String gameOverDistanceLabel = 'Kat Edilen Mesafe';
  static const String gameOverPlayAgain = 'Tekrar Oyna';
}
