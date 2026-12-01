import 'package:flutter/material.dart';

import '../data/zone_defs.dart';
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

  String _currentZoneName = ZoneDefs.orderedZones.first.name;
  String _currentZoneSubtitle = ZoneDefs.orderedZones.first.subtitle;
  Color _currentZoneAccent = ZoneDefs.orderedZones.first.palette.accent;
  int _loopCount = 0;

  String _bannerTitle = ZoneDefs.orderedZones.first.name;
  String _bannerSubtitle = ZoneDefs.orderedZones.first.subtitle;
  double _bannerOpacity = 1.0;

  GamePhase get phase => _phase;
  bool get isPlaying => _phase == GamePhase.playing;
  bool get isGameOver => _phase == GamePhase.gameOver;

  double get distance => _distance;
  int get distanceMeters => _distance.floor();
  int get score => (_distance * GameConstants.scorePerMeter).floor();
  double get speed => _speed;
  String? get lastHitObstacleLabel => _lastHitObstacleLabel;

  String get currentZoneName => _currentZoneName;
  String get currentZoneSubtitle => _currentZoneSubtitle;
  Color get currentZoneAccent => _currentZoneAccent;
  int get loopCount => _loopCount;

  String get bannerTitle => _bannerTitle;
  String get bannerSubtitle => _bannerSubtitle;
  double get bannerOpacity => _bannerOpacity;
  bool get isBannerVisible => _bannerOpacity > 0.0;

  /// Advances distance, speed, and zone HUD/banner snapshot during an active run.
  void advance({
    required double deltaDistance,
    required double currentSpeed,
    required String zoneName,
    required String zoneSubtitle,
    required Color zoneAccent,
    required int loopCount,
    required String bannerTitle,
    required String bannerSubtitle,
    required double bannerOpacity,
  }) {
    if (!isPlaying) {
      return;
    }
    _distance += deltaDistance;
    _speed = currentSpeed;
    _currentZoneName = zoneName;
    _currentZoneSubtitle = zoneSubtitle;
    _currentZoneAccent = zoneAccent;
    _loopCount = loopCount;
    _bannerTitle = bannerTitle;
    _bannerSubtitle = bannerSubtitle;
    _bannerOpacity = bannerOpacity;
    notifyListeners();
  }

  /// Transitions the run into the game over state.
  void triggerGameOver({String? hitObstacleLabel}) {
    if (isGameOver) {
      return;
    }
    _phase = GamePhase.gameOver;
    _lastHitObstacleLabel = hitObstacleLabel;
    _bannerOpacity = 0.0;
    notifyListeners();
  }

  /// Resets all run metrics for a fresh run.
  void reset() {
    _phase = GamePhase.playing;
    _distance = 0.0;
    _speed = GameConstants.baseSpeed;
    _lastHitObstacleLabel = null;
    final startZone = ZoneDefs.orderedZones.first;
    _currentZoneName = startZone.name;
    _currentZoneSubtitle = startZone.subtitle;
    _currentZoneAccent = startZone.palette.accent;
    _loopCount = 0;
    _bannerTitle = startZone.name;
    _bannerSubtitle = startZone.subtitle;
    _bannerOpacity = 1.0;
    notifyListeners();
  }
}
