import '../entities/obstacle.dart';
import '../shared/constants.dart';

/// Height of whatever the player would stand on at one spot of the road.
class SurfaceSample {
  const SurfaceSample(this.height, {this.isRamp = false});

  /// Plain road.
  static const SurfaceSample ground = SurfaceSample(0.0);

  /// Height above the road in logical units (0 = road).
  final double height;

  /// True on a boarding ramp, which carries the player up from any height
  /// below it (running or landing onto it).
  final bool isRamp;
}

/// Finds the walkable surface (road, ramp or parked vehicle roof) under a
/// point, so the player can run up ramps and along roofs.
abstract final class WalkableSurface {
  /// Highest surface under ([lane], [z]) among [obstacles].
  static SurfaceSample sampleAt({
    required double lane,
    required double z,
    required Iterable<ObstacleEntity> obstacles,
  }) {
    var best = SurfaceSample.ground;
    for (final obstacle in obstacles) {
      if (!obstacle.def.walkableRoof ||
          (lane - obstacle.lane).abs() >= GameConstants.walkableLaneThreshold) {
        continue;
      }
      final sample = _sampleObstacle(obstacle, z);
      if (sample != null && sample.height > best.height) {
        best = sample;
      }
    }
    return best;
  }

  static const double _rampTopOffsetZ = GameConstants.playerDepth * 0.5 + 0.3;

  static SurfaceSample? _sampleObstacle(ObstacleEntity obstacle, double z) {
    const tolerance = GameConstants.walkableEdgeToleranceZ;
    final roof = obstacle.def.height;
    final near = obstacle.nearZ;
    if (z >= near - tolerance && z <= obstacle.farZ + tolerance) {
      // Only the strip where the ramp meets the roof counts as ramp; running
      // into the side of the bus further back must not lift the player.
      return SurfaceSample(roof, isRamp: obstacle.rampDepth > 0.0 && z < near);
    }
    final rampStart = near - obstacle.rampDepth;
    if (obstacle.rampDepth > 0.0 && z >= rampStart && z < near) {
      // The ramp tops out before the bus front reaches the player's
      // collision depth, so the climb never clips the front of the bus.
      final rampTop = near - _rampTopOffsetZ;
      final t = (z - rampStart) / (rampTop - rampStart);
      return SurfaceSample(roof * t.clamp(0.0, 1.0), isRamp: true);
    }
    return null;
  }
}
