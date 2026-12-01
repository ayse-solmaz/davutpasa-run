import 'package:flutter/animation.dart';

import '../shared/constants.dart';

/// Manages the player's discrete target lane (-1, 0, 1) and smooth visual tween.
class LaneSystem {
  LaneSystem({
    this.switchDuration = GameConstants.laneSwitchDuration,
  });

  final double switchDuration;

  int _targetLane = GameConstants.centerLane;
  double _startLane = GameConstants.centerLane.toDouble();
  double _currentLane = GameConstants.centerLane.toDouble();
  double _elapsed = 0.0;
  bool _isSwitching = false;

  int get targetLane => _targetLane;
  double get currentLane => _currentLane;
  bool get isSwitching => _isSwitching;

  /// Requests a single-lane shift (-1 for left, +1 for right).
  /// Returns true if the target lane changed.
  bool shiftLane(int delta) {
    final nextLane = (_targetLane + delta).clamp(
      GameConstants.minLane,
      GameConstants.maxLane,
    );
    if (nextLane == _targetLane) {
      return false;
    }
    _startLane = _currentLane;
    _targetLane = nextLane;
    _elapsed = 0.0;
    _isSwitching = true;
    return true;
  }

  /// Advances the lane tween interpolation.
  void update(double dt) {
    if (!_isSwitching) {
      return;
    }
    _elapsed += dt;
    final t = (_elapsed / switchDuration).clamp(0.0, 1.0);
    final curvedT = Curves.easeOutCubic.transform(t);
    _currentLane = _startLane + (_targetLane - _startLane) * curvedT;
    if (t >= 1.0) {
      _currentLane = _targetLane.toDouble();
      _isSwitching = false;
    }
  }

  /// Resets the player back to the center lane.
  void reset() {
    _targetLane = GameConstants.centerLane;
    _startLane = GameConstants.centerLane.toDouble();
    _currentLane = GameConstants.centerLane.toDouble();
    _elapsed = 0.0;
    _isSwitching = false;
  }
}
