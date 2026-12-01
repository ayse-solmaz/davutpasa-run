import '../core/constants.dart';
import '../data/obstacle_defs.dart';
import '../entities/obstacle.dart';
import '../entities/player.dart';

/// Callback invoked when a fatal or grazing collision occurs.
typedef ObstacleCollisionCallback = void Function(ObstacleEntity obstacle);

/// Evaluates collisions purely in logical (z, lane, height) space.
///
/// Separates [onDirectHit] and [onSideGraze] to prepare for Phase 2 stumble
/// mechanics. In Phase 1, [onSideGraze] delegates directly to [onDirectHit].
class CollisionHandler {
  CollisionHandler({
    required this.onDirectHitCallback,
  });

  final ObstacleCollisionCallback onDirectHitCallback;

  /// Checks [player] against all active [obstacles] and dispatches the first
  /// detected collision. Returns true if a collision occurred.
  bool checkCollisions({
    required PlayerEntity player,
    required List<ObstacleEntity> obstacles,
  }) {
    for (final obstacle in obstacles) {
      if (!_overlapsZ(player, obstacle)) {
        continue;
      }
      if (!_overlapsLane(player, obstacle)) {
        continue;
      }
      if (!_overlapsHeight(player, obstacle)) {
        continue;
      }

      if (_isSideGraze(player, obstacle)) {
        onSideGraze(obstacle);
      } else {
        onDirectHit(obstacle);
      }
      return true;
    }
    return false;
  }

  /// Handles a direct frontal impact with [obstacle].
  void onDirectHit(ObstacleEntity obstacle) {
    onDirectHitCallback(obstacle);
  }

  /// Handles a lateral graze while switching lanes into [obstacle].
  /// Phase 1 behavior: forwards directly to [onDirectHit].
  void onSideGraze(ObstacleEntity obstacle) {
    onDirectHit(obstacle);
  }

  bool _overlapsZ(PlayerEntity player, ObstacleEntity obstacle) {
    final combinedHalfDepth =
        (GameConstants.playerDepth + obstacle.def.depth) * 0.5;
    return (obstacle.z - player.z).abs() <= combinedHalfDepth;
  }

  bool _overlapsLane(PlayerEntity player, ObstacleEntity obstacle) {
    return (player.lane - obstacle.lane).abs() <
        GameConstants.collisionLaneThreshold;
  }

  bool _overlapsHeight(PlayerEntity player, ObstacleEntity obstacle) {
    switch (obstacle.def.heightType) {
      case ObstacleHeightType.highBlock:
        return true;
      case ObstacleHeightType.lowJump:
        final clearedHeight =
            obstacle.def.height - GameConstants.jumpClearanceForgiveness;
        return player.jumpHeight < clearedHeight;
      case ObstacleHeightType.highDuck:
        final playerTopY = player.jumpHeight + player.effectiveHeight;
        return playerTopY > obstacle.def.clearanceY;
    }
  }

  bool _isSideGraze(PlayerEntity player, ObstacleEntity obstacle) {
    if (!player.laneSystem.isSwitching) {
      return false;
    }
    // If the obstacle's front edge has already passed into the player's Z band
    // while the player moves laterally into it, classify it as a side graze.
    final frontThreshold =
        obstacle.def.depth * GameConstants.sideGrazeFrontRatio;
    return obstacle.z < frontThreshold;
  }
}
