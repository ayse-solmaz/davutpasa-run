import 'dart:math' as math;

import '../shared/constants.dart';

/// What the campus dog is doing right now.
enum ChaserMode {
  /// Not on screen.
  hidden,

  /// Short visual intro at run start; cannot catch the player.
  intro,

  /// Following the stumble recovery window; a death now means "caught".
  chasing,

  /// Jumped onto the player at game over.
  caught,
}

/// Logical state of the campus dog that chases the player.
///
/// The dog has no hitbox: it only mirrors how close the player is to being
/// caught. Its distance follows a progress value (1 = right behind the player,
/// 0 = off the bottom of the screen) that comes from either the intro timer or
/// the stumble recovery timer.
class ChaserSystem {
  ChaserMode _mode = ChaserMode.hidden;
  double _lane = 0.0;
  double _z = GameConstants.chaserExitZ;
  double _animTime = 0.0;
  double _introRemaining = 0.0;

  ChaserMode get mode => _mode;
  bool get isVisible => _mode != ChaserMode.hidden;
  bool get isChasing => _mode == ChaserMode.chasing;
  double get lane => _lane;
  double get z => _z;
  double get animTime => _animTime;

  /// Height above the road: the dog leaps onto the player when caught.
  double get jumpHeight =>
      _mode == ChaserMode.caught ? GameConstants.chaserCatchJumpHeight : 0.0;

  /// Depth for a pursuit [progress]: 1 = [GameConstants.chaserNearZ],
  /// 0 = [GameConstants.chaserExitZ] (off screen), linear in between.
  static double zForProgress(double progress) {
    final p = progress.clamp(0.0, 1.0);
    return GameConstants.chaserNearZ * p + GameConstants.chaserExitZ * (1 - p);
  }

  /// Shows the dog right behind the player at run start; it then falls back
  /// over [GameConstants.chaserIntroSeconds].
  void startIntro({required double playerLane}) {
    _mode = ChaserMode.intro;
    _introRemaining = GameConstants.chaserIntroSeconds;
    _lane = playerLane;
    _z = GameConstants.chaserNearZ;
    _animTime = 0.0;
  }

  /// Starts (or restarts) the pursuit after a stumble.
  void startChase({required double playerLane}) {
    if (!isVisible) {
      _lane = playerLane;
      _animTime = 0.0;
    }
    _mode = ChaserMode.chasing;
    _introRemaining = 0.0;
    _z = GameConstants.chaserNearZ;
  }

  /// Puts the dog onto the player for the game-over pose.
  void catchPlayer({required double playerLane}) {
    _mode = ChaserMode.caught;
    _lane = playerLane;
    _z = GameConstants.chaserCatchZ;
  }

  void update(
    double dt, {
    required double playerLane,
    required double stumbleRecoveryRemaining,
  }) {
    if (_mode == ChaserMode.hidden) {
      return;
    }
    _animTime += dt;
    if (_mode == ChaserMode.caught) {
      return;
    }

    final double progress;
    if (_mode == ChaserMode.intro) {
      _introRemaining = math.max(0.0, _introRemaining - dt);
      progress = _introRemaining / GameConstants.chaserIntroSeconds;
    } else {
      progress =
          stumbleRecoveryRemaining / GameConstants.stumbleRecoverySeconds;
    }
    if (progress <= 0.0) {
      reset();
      return;
    }

    _z = zForProgress(progress);
    final follow = math.min(1.0, dt * GameConstants.chaserLaneFollowRate);
    _lane += (playerLane - _lane) * follow;
  }

  void reset() {
    _mode = ChaserMode.hidden;
    _lane = 0.0;
    _z = GameConstants.chaserExitZ;
    _animTime = 0.0;
    _introRemaining = 0.0;
  }
}
