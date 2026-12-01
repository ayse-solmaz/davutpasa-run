import 'dart:math' as math;

import '../data/obstacle_defs.dart';
import '../shared/constants.dart';

/// Computes gradual forward speed progression based on distance and zone loops,
/// plus balanced approach speeds for oncoming vehicles.
class DifficultyCurve {
  const DifficultyCurve({
    this.baseSpeed = GameConstants.baseSpeed,
    this.maxSpeed = GameConstants.maxSpeed,
    this.speedIncreasePerMeter = GameConstants.speedIncreasePerMeter,
  });

  final double baseSpeed;
  final double maxSpeed;
  final double speedIncreasePerMeter;

  /// Returns the current forward speed (world Z units/sec) for [distanceMeters]
  /// and [loopSpeedMultiplier] (1.0 on loop 1, increases after each 4-zone cycle).
  double speedForDistance(
    double distanceMeters, {
    double loopSpeedMultiplier = 1.0,
  }) {
    final safeDistance = math.max(0.0, distanceMeters);
    final rawSpeed =
        (baseSpeed + safeDistance * speedIncreasePerMeter) * loopSpeedMultiplier;
    return math.min(maxSpeed, rawSpeed);
  }

  /// Returns the effective Z approach speed for [def] at [worldSpeed].
  /// Oncoming vehicles (41AT, Ring, M1A) approach faster than static obstacles
  /// while remaining capped for fair reaction times.
  double obstacleApproachSpeed({
    required double worldSpeed,
    required ObstacleDef def,
  }) {
    if (!def.isMovingVehicle) {
      return worldSpeed;
    }
    return math.min(
      GameConstants.maxVehicleEffectiveSpeed,
      worldSpeed * def.approachSpeedMultiplier,
    );
  }
}
