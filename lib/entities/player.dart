import 'dart:ui';

import '../assets/asset_registry.dart';
import '../core/constants.dart';
import '../core/perspective_projector.dart';
import '../systems/lane_system.dart';

/// Player entity operating in logical (lane, z = 0, jumpHeight) coordinates.
class PlayerEntity {
  PlayerEntity({
    required this.laneSystem,
  });

  static const String assetKey = 'player_default';

  final LaneSystem laneSystem;

  double _jumpHeight = 0.0;
  double _verticalVelocity = 0.0;
  bool _isGrounded = true;
  bool _isSliding = false;
  double _slideRemaining = 0.0;
  bool _pendingSlideOnLanding = false;

  double get lane => laneSystem.currentLane;
  int get targetLane => laneSystem.targetLane;
  double get z => GameConstants.playerZ;
  double get jumpHeight => _jumpHeight;
  bool get isGrounded => _isGrounded;
  bool get isJumping => !_isGrounded;
  bool get isSliding => _isSliding;

  double get effectiveHeight => _isSliding
      ? GameConstants.playerSlideHeight
      : GameConstants.playerStandHeight;

  /// Moves one lane left.
  void moveLeft() => laneSystem.shiftLane(-1);

  /// Moves one lane right.
  void moveRight() => laneSystem.shiftLane(1);

  /// Triggers a jump when grounded (canceling any active slide).
  void jump() {
    if (!_isGrounded) {
      return;
    }
    _isSliding = false;
    _slideRemaining = 0.0;
    _pendingSlideOnLanding = false;
    _isGrounded = false;
    _verticalVelocity = GameConstants.jumpVelocity;
  }

  /// Triggers a slide when grounded, or a fast-fall into slide when airborne.
  void slide() {
    if (_isGrounded) {
      _startSlide();
    } else {
      if (_verticalVelocity > GameConstants.fastFallVelocity) {
        _verticalVelocity = GameConstants.fastFallVelocity;
      }
      _pendingSlideOnLanding = true;
    }
  }

  void _startSlide() {
    _isSliding = true;
    _slideRemaining = GameConstants.slideDuration;
    _pendingSlideOnLanding = false;
  }

  /// Updates lane tween, jump arc, and slide timer.
  void update(double dt) {
    laneSystem.update(dt);

    if (!_isGrounded) {
      _jumpHeight += _verticalVelocity * dt;
      _verticalVelocity -= GameConstants.gravity * dt;

      if (_jumpHeight <= 0.0) {
        _jumpHeight = 0.0;
        _verticalVelocity = 0.0;
        _isGrounded = true;
        if (_pendingSlideOnLanding) {
          _startSlide();
        }
      }
    }

    if (_isSliding) {
      _slideRemaining -= dt;
      if (_slideRemaining <= 0.0) {
        _isSliding = false;
        _slideRemaining = 0.0;
      }
    }
  }

  /// Renders the player shadow and sprite/placeholder via [PerspectiveProjector].
  void render(
    Canvas canvas,
    PerspectiveProjector projector,
    AssetRegistry assets,
  ) {
    final groundPoint = projector.project(
      lane: lane,
      z: z,
      jumpHeight: 0.0,
    );
    final bodyPoint = projector.project(
      lane: lane,
      z: z,
      jumpHeight: _jumpHeight,
    );

    // Draw ground shadow shrinking slightly as jump height increases.
    final jumpRatio = (_jumpHeight / 140.0).clamp(0.0, 0.55);
    final shadowWidth = GameConstants.playerWidth * groundPoint.scale * (1.0 - jumpRatio * 0.5);
    final shadowHeight = 14.0 * groundPoint.scale * (1.0 - jumpRatio * 0.4);
    final shadowRect = Rect.fromCenter(
      center: Offset(groundPoint.screenX, groundPoint.screenY),
      width: shadowWidth,
      height: shadowHeight,
    );
    canvas.drawOval(
      shadowRect,
      Paint()..color = const Color(0x66000000),
    );

    final width = GameConstants.playerWidth * bodyPoint.scale;
    final height = effectiveHeight * bodyPoint.scale;
    final bounds = Rect.fromLTWH(
      bodyPoint.screenX - width * 0.5,
      bodyPoint.screenY - height,
      width,
      height,
    );

    assets.renderEntity(
      canvas: canvas,
      assetKey: assetKey,
      bounds: bounds,
      placeholderColor:
          _isSliding ? GameConstants.playerSlideColor : GameConstants.playerColor,
      borderColor: GameConstants.playerBorderColor,
      label: GameConstants.playerLabel,
      scale: bodyPoint.scale,
      cornerRadius: _isSliding ? 12.0 : 10.0,
    );
  }

  /// Resets player position and motion states.
  void reset() {
    laneSystem.reset();
    _jumpHeight = 0.0;
    _verticalVelocity = 0.0;
    _isGrounded = true;
    _isSliding = false;
    _slideRemaining = 0.0;
    _pendingSlideOnLanding = false;
  }
}
