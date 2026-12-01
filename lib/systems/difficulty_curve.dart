import 'dart:math' as math;

import '../core/constants.dart';

/// Computes gradual forward speed progression based on distance traveled.
class DifficultyCurve {
  const DifficultyCurve({
    this.baseSpeed = GameConstants.baseSpeed,
    this.maxSpeed = GameConstants.maxSpeed,
    this.speedIncreasePerMeter = GameConstants.speedIncreasePerMeter,
  });

  final double baseSpeed;
  final double maxSpeed;
  final double speedIncreasePerMeter;

  /// Returns the current forward speed (world Z units/sec) for [distanceMeters].
  double speedForDistance(double distanceMeters) {
    final safeDistance = math.max(0.0, distanceMeters);
    return math.min(maxSpeed, baseSpeed + safeDistance * speedIncreasePerMeter);
  }
}
