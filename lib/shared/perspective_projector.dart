import 'dart:math' as math;
import 'dart:ui';

import 'constants.dart';

/// Projected 2D screen coordinates and scale factor for a world position.
class ProjectedPoint {
  const ProjectedPoint({
    required this.screenX,
    required this.screenY,
    required this.scale,
  });

  final double screenX;
  final double screenY;
  final double scale;

  Offset get offset => Offset(screenX, screenY);
}

/// Central fake-3D perspective projector used for all rendering.
///
/// Logical coordinates:
/// - [lane]: -1.0 (left), 0.0 (center), 1.0 (right), fractional during tween.
/// - [z]: depth in world units; z = 0 is the player plane (scale = 1.0),
///   larger z approaches the horizon (scale -> 0).
/// - [jumpHeight]: vertical height above the ground plane at z = 0.
class PerspectiveProjector {
  PerspectiveProjector({
    this.focal = GameConstants.focal,
    double? horizonY,
    double? groundY,
    double? laneSpacing,
    this.viewportWidth = 400.0,
    this.viewportHeight = 800.0,
  })  : _horizonY = horizonY ?? GameConstants.defaultHorizonY,
        _groundY = groundY ?? GameConstants.defaultGroundY,
        _laneSpacing = laneSpacing ?? GameConstants.laneSpacing;

  final double focal;
  double _horizonY;
  double _groundY;
  double _laneSpacing;
  double viewportWidth;
  double viewportHeight;

  double get horizonY => _horizonY;
  double get groundY => _groundY;
  double get laneSpacing => _laneSpacing;
  double get centerX => viewportWidth * 0.5;

  /// How many logical lane widths fit across the current viewport width.
  double get viewportWidthInLanes =>
      _laneSpacing > 0.0 ? viewportWidth / _laneSpacing : 4.0;

  /// Updates viewport-dependent projection metrics on resize.
  void updateViewport(Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }
    viewportWidth = size.width;
    viewportHeight = size.height;
    _horizonY = size.height * GameConstants.horizonYRatio;
    _groundY = size.height * GameConstants.groundYRatio;
    _laneSpacing = math.min(
      GameConstants.laneSpacing,
      size.width * GameConstants.maxLaneWidthFraction,
    );
  }

  /// Perspective scale factor: s = focal / (focal + z).
  double scaleAt(double z) {
    final denominator = math.max(
      GameConstants.minProjectionDenominator,
      focal + z,
    );
    return focal / denominator;
  }

  /// Projects a logical (lane, z, jumpHeight) position onto 2D screen space.
  ProjectedPoint project({
    required double lane,
    required double z,
    double jumpHeight = 0.0,
  }) {
    final s = scaleAt(z);
    final screenX = centerX + lane * _laneSpacing * s;
    final screenY = _horizonY + (_groundY - _horizonY) * s - jumpHeight * s;
    return ProjectedPoint(
      screenX: screenX,
      screenY: screenY,
      scale: s,
    );
  }
}
