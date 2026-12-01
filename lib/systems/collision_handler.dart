import '../data/obstacle_defs.dart';
import '../entities/collectible.dart';
import '../entities/obstacle.dart';
import '../entities/player.dart';
import '../shared/constants.dart';
import 'power_up_manager.dart';

/// Callback invoked when a fatal or grazing collision occurs.
typedef ObstacleCollisionCallback = void Function(ObstacleEntity obstacle);

/// Callback invoked when a BinBin shield absorbs a hit and destroys [obstacle].
typedef ShieldAbsorbCallback = void Function(ObstacleEntity obstacle);

/// Callback invoked when a collectible is picked up.
typedef CollectiblePickupCallback = void Function(CollectibleEntity item);

/// Callback invoked when the player jumps cleanly over a LOW_JUMP obstacle.
typedef ObstacleJumpOverCallback = void Function(ObstacleEntity obstacle);

/// Evaluates collisions purely in logical (z, lane, height) space,
/// completely independent of sprite sizes.
///
/// Separates [onDirectHit] and [onSideGraze]. In Phase 3, also supports
/// BinBin shield absorption, collectible pickups, and LOW_JUMP jump-over tracking.
class CollisionHandler {
  CollisionHandler({
    required this.onDirectHitCallback,
    this.onShieldAbsorbCallback,
    this.onCollectiblePickupCallback,
    this.onObstacleJumpOverCallback,
  });

  final ObstacleCollisionCallback onDirectHitCallback;
  final ShieldAbsorbCallback? onShieldAbsorbCallback;
  final CollectiblePickupCallback? onCollectiblePickupCallback;
  final ObstacleJumpOverCallback? onObstacleJumpOverCallback;

  /// Checks [player] against all active [obstacles] and dispatches either
  /// shield absorption or fatal collision. Also counts clean LOW_JUMP jump-overs.
  ///
  /// Returns true if a fatal collision occurred.
  bool checkCollisions({
    required PlayerEntity player,
    required List<ObstacleEntity> obstacles,
    PowerUpManager? powerUps,
  }) {
    // Track clean jump-overs on LOW_JUMP obstacles (at most once per obstacle).
    if (onObstacleJumpOverCallback != null) {
      for (final obstacle in obstacles) {
        if (obstacle.jumpedOverCounted ||
            obstacle.def.heightType != ObstacleHeightType.lowJump) {
          continue;
        }
        final passedPlayer = obstacle.z < player.z &&
            obstacle.z > player.z - obstacle.def.depth - 4.0;
        final sameLane = _overlapsLane(player, obstacle);
        final airborneClear = player.isJumping &&
            player.jumpHeight >=
                obstacle.def.height - GameConstants.jumpClearanceForgiveness;

        if (passedPlayer && sameLane && airborneClear) {
          obstacle.jumpedOverCounted = true;
          onObstacleJumpOverCallback!(obstacle);
        }
      }
    }

    // Check obstacle hits.
    for (var i = 0; i < obstacles.length; i++) {
      final obstacle = obstacles[i];
      if (!_overlapsZ(player, obstacle)) {
        continue;
      }
      if (!_overlapsLane(player, obstacle)) {
        continue;
      }
      if (!_overlapsHeight(player, obstacle)) {
        continue;
      }

      if (powerUps != null && powerUps.isInvulnerable) {
        continue;
      }

      if (powerUps != null && powerUps.consumeBinbinShield()) {
        obstacles.removeAt(i);
        onShieldAbsorbCallback?.call(obstacle);
        return false;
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

  /// Checks [player] against active [collectibles] in logical (z, lane, height) space.
  void checkCollectibles({
    required PlayerEntity player,
    required List<CollectibleEntity> collectibles,
  }) {
    for (final item in collectibles) {
      if (item.collected) {
        continue;
      }
      final zOverlap =
          (item.z - player.z).abs() <= GameConstants.collectiblePickupDepth;
      if (!zOverlap) {
        continue;
      }
      final laneOverlap = (player.lane - item.lane).abs() <=
          GameConstants.collectiblePickupLaneThreshold;
      if (!laneOverlap) {
        continue;
      }
      final playerCenterY = player.jumpHeight + player.effectiveHeight * 0.5;
      final itemCenterY = item.jumpHeight + 24.0;
      final heightOverlap = (playerCenterY - itemCenterY).abs() <=
          GameConstants.collectiblePickupHeightTolerance;
      if (!heightOverlap) {
        continue;
      }

      item.collected = true;
      onCollectiblePickupCallback?.call(item);
    }
  }

  /// Handles a direct frontal impact with [obstacle].
  void onDirectHit(ObstacleEntity obstacle) {
    onDirectHitCallback(obstacle);
  }

  /// Handles a lateral graze while switching lanes into [obstacle].
  /// Currently forwards directly to [onDirectHit].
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
        // Taller than the jump apex, so from the road this always hits; only
        // a player already up on a roof can be above it.
        final topY =
            obstacle.def.height - GameConstants.jumpClearanceForgiveness;
        return player.jumpHeight < topY;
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
    final frontThreshold =
        obstacle.def.depth * GameConstants.sideGrazeFrontRatio;
    return obstacle.z < frontThreshold;
  }
}
