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

/// Callback invoked when the player slides cleanly under a HIGH_DUCK obstacle.
typedef ObstacleDuckUnderCallback = void Function(ObstacleEntity obstacle);

/// Callback invoked when a lateral graze triggers a non-fatal stumble.
typedef StumbleCallback = void Function(ObstacleEntity obstacle);

/// Evaluates collisions purely in logical (z, lane, height) space,
/// completely independent of sprite sizes.
///
/// Separates [onDirectHit] and [onSideGraze] (which grants 1 stumble
/// forgiveness with a 6s recovery window before a second graze becomes fatal).
class CollisionHandler {
  CollisionHandler({
    required this.onDirectHitCallback,
    this.onShieldAbsorbCallback,
    this.onCollectiblePickupCallback,
    this.onObstacleJumpOverCallback,
    this.onObstacleDuckUnderCallback,
    this.onStumbleCallback,
  });

  final ObstacleCollisionCallback onDirectHitCallback;
  final ShieldAbsorbCallback? onShieldAbsorbCallback;
  final CollectiblePickupCallback? onCollectiblePickupCallback;
  final ObstacleJumpOverCallback? onObstacleJumpOverCallback;
  final ObstacleDuckUnderCallback? onObstacleDuckUnderCallback;
  final StumbleCallback? onStumbleCallback;

  double _stumbleRecoveryRemaining = 0.0;
  double _stumbleInvulnerabilityRemaining = 0.0;

  /// True while the player has used their stumble forgiveness and must run
  /// cleanly until [stumbleRecoveryRemaining] reaches 0 to recover it.
  bool get isStumbling => _stumbleRecoveryRemaining > 0.0;

  double get stumbleRecoveryRemaining => _stumbleRecoveryRemaining;

  /// Advances stumble recovery and post-stumble graze immunity timers.
  void update(double dt) {
    if (_stumbleRecoveryRemaining > 0.0) {
      _stumbleRecoveryRemaining = (_stumbleRecoveryRemaining - dt).clamp(
        0.0,
        GameConstants.stumbleRecoverySeconds,
      );
    }
    if (_stumbleInvulnerabilityRemaining > 0.0) {
      _stumbleInvulnerabilityRemaining =
          (_stumbleInvulnerabilityRemaining - dt).clamp(0.0, 2.0);
    }
  }

  /// Resets stumble state on run restart or menu return.
  void reset() {
    _stumbleRecoveryRemaining = 0.0;
    _stumbleInvulnerabilityRemaining = 0.0;
  }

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

    // Track clean slide/duck-unders on HIGH_DUCK obstacles (at most once per obstacle).
    if (onObstacleDuckUnderCallback != null) {
      for (final obstacle in obstacles) {
        if (obstacle.duckedUnderCounted ||
            obstacle.def.heightType != ObstacleHeightType.highDuck) {
          continue;
        }
        final passedPlayer = obstacle.z < player.z &&
            obstacle.z > player.z - obstacle.def.depth - 4.0;
        final sameLane = _overlapsLane(player, obstacle);
        final playerTopY = player.jumpHeight + player.effectiveHeight;
        final duckedClear = player.isSliding &&
            playerTopY <= obstacle.def.clearanceY;

        if (passedPlayer && sameLane && duckedClear) {
          obstacle.duckedUnderCounted = true;
          onObstacleDuckUnderCallback!(obstacle);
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

      if ((powerUps != null && powerUps.isInvulnerable) ||
          _stumbleInvulnerabilityRemaining > 0.0) {
        continue;
      }

      if (powerUps != null && powerUps.consumeBinbinShield()) {
        obstacles.removeAt(i);
        onShieldAbsorbCallback?.call(obstacle);
        return false;
      }

      if (_isSideGraze(player, obstacle)) {
        return onSideGraze(obstacle);
      } else {
        onDirectHit(obstacle);
        return true;
      }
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
  ///
  /// First graze grants a non-fatal stumble with a [GameConstants.stumbleRecoverySeconds]
  /// recovery window. A second graze before recovery completes is fatal.
  /// Returns true if the graze was fatal.
  bool onSideGraze(ObstacleEntity obstacle) {
    if (_stumbleRecoveryRemaining > 0.0) {
      onDirectHit(obstacle);
      return true;
    }
    _stumbleRecoveryRemaining = GameConstants.stumbleRecoverySeconds;
    _stumbleInvulnerabilityRemaining = 0.45;
    onStumbleCallback?.call(obstacle);
    return false;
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
