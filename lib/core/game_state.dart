import 'package:flutter/foundation.dart';

import 'constants.dart';

/// Current lifecycle phase of a run.
enum GamePhase {
  playing,
  gameOver,
}

/// Observable runtime state for the active run.
class GameState extends ChangeNotifier {
  GamePhase _phase = GamePhase.playing;
  double _distance = 0.0;
  double _speed = GameConstants.baseSpeed;
  String? _lastHitObstacleLabel;

  GamePhase get phase => _phase;
  bool get isPlaying => _phase == GamePhase.playing;
  bool get isGameOver => _phase == GamePhase.gameOver;

  double get distance => _distance;
  int get distanceMeters => _distance.floor();
  int get score => (_distance * GameConstants.scorePerMeter).floor();
  double get speed => _speed;
  String? get lastHitObstacleLabel => _lastHitObstacleLabel;

  /// Advances distance and speed during an active run.
  void advance({required double deltaDistance, required double currentSpeed}) {
    if (!isPlaying) {
      return;
    }
    _distance += deltaDistance;
    _speed = currentSpeed;
    notifyListeners();
  }

  /// Transitions the run into the game over state.
  void triggerGameOver({String? hitObstacleLabel}) {
    if (isGameOver) {
      return;
    }
    _phase = GamePhase.gameOver;
    _lastHitObstacleLabel = hitObstacleLabel;
    notifyListeners();
  }

  /// Resets all run metrics for a fresh run.
  void reset() {
    _phase = GamePhase.playing;
    _distance = 0.0;
    _speed = GameConstants.baseSpeed;
    _lastHitObstacleLabel = null;
    notifyListeners();
  }
}
