import 'dart:ui';

import 'package:flame/sprite.dart';

import '../data/character_defs.dart';
import '../services/asset_registry.dart';
import '../shared/constants.dart';
import '../shared/perspective_projector.dart';
import 'lane_system.dart';

/// Visual animation state of the player.
enum PlayerAnimState {
  run,
  jump,
  slide,
  hit,
  binbin,
}

/// Player entity operating in logical (lane, z = 0, jumpHeight) coordinates.
/// Collision uses logical dimensions ([effectiveHeight], [GameConstants.playerDepth]),
/// completely independent of sprite canvas dimensions.
class PlayerEntity {
  PlayerEntity({
    required this.laneSystem,
  });

  static const String assetKey = 'char_01_run_00';

  final LaneSystem laneSystem;

  CharacterDef _character = CharacterDefs.engineer;
  double _jumpHeight = 0.0;
  double _verticalVelocity = 0.0;
  // Height of the road, ramp or roof under the player, and the height before
  // the last physics step (used to tell a landing from passing below a roof).
  double _surfaceHeight = 0.0;
  double _heightBeforeStep = 0.0;
  bool _isGrounded = true;
  bool _isSliding = false;
  double _slideRemaining = 0.0;
  bool _pendingSlideOnLanding = false;
  bool _isHit = false;
  bool _isBinbinActive = false;

  PlayerAnimState _animState = PlayerAnimState.run;
  final Map<PlayerAnimState, SpriteAnimationTicker> _animTickers = {};

  double get lane => laneSystem.currentLane;
  int get targetLane => laneSystem.targetLane;
  double get z => GameConstants.playerZ;
  double get jumpHeight => _jumpHeight;
  bool get isGrounded => _isGrounded;

  /// Height of the surface the player is above (0 = road; roof or ramp otherwise).
  double get surfaceHeight => _surfaceHeight;
  bool get isJumping => !_isGrounded;
  bool get isSliding => _isSliding;
  bool get isHit => _isHit;
  bool get isBinbinActive => _isBinbinActive;
  PlayerAnimState get animState => _animState;

  double get effectiveHeight => _isSliding
      ? GameConstants.playerSlideHeight
      : GameConstants.playerStandHeight;

  /// Binds run, jump, slide, hit, and binbin [SpriteAnimation]s for [character].
  void bindAnimations(
    AssetRegistry assets, {
    CharacterDef? character,
  }) {
    if (character != null) {
      _character = character;
    }
    _animTickers.clear();
    final mapping = <PlayerAnimState, String>{
      PlayerAnimState.run: _character.runAnimKey,
      PlayerAnimState.jump: _character.jumpAnimKey,
      PlayerAnimState.slide: _character.slideAnimKey,
      PlayerAnimState.hit: _character.hitAnimKey,
      PlayerAnimState.binbin: _character.binbinAnimKey,
    };

    for (final entry in mapping.entries) {
      final animation = assets.createAnimation(entry.value);
      if (animation != null) {
        _animTickers[entry.key] = animation.createTicker();
      }
    }
  }

  /// Syncs whether the BinBin scooter power-up is currently active.
  void setBinbinActive(bool active) {
    _isBinbinActive = active;
  }

  /// Moves one lane left.
  void moveLeft() => laneSystem.shiftLane(-1);

  /// Moves one lane right.
  void moveRight() => laneSystem.shiftLane(1);

  /// Triggers a jump when grounded (canceling any active slide).
  void jump() {
    if (!_isGrounded || _isHit) {
      return;
    }
    _isSliding = false;
    _slideRemaining = 0.0;
    _pendingSlideOnLanding = false;
    _isGrounded = false;
    _verticalVelocity = GameConstants.jumpVelocity;
    _setAnimState(PlayerAnimState.jump);
  }

  /// Triggers a slide when grounded, or a fast-fall into slide when airborne.
  void slide() {
    if (_isHit) {
      return;
    }
    if (_isGrounded) {
      _startSlide();
    } else {
      if (_verticalVelocity > GameConstants.fastFallVelocity) {
        _verticalVelocity = GameConstants.fastFallVelocity;
      }
      _pendingSlideOnLanding = true;
    }
  }

  /// Switches the player into the collision hit animation state.
  void triggerHit() {
    _isHit = true;
    _setAnimState(PlayerAnimState.hit);
  }

  void _startSlide() {
    _isSliding = true;
    _slideRemaining = GameConstants.slideDuration;
    _pendingSlideOnLanding = false;
    _setAnimState(PlayerAnimState.slide);
  }

  void _setAnimState(PlayerAnimState next) {
    if (_animState == next) {
      return;
    }
    _animState = next;
    _animTickers[next]?.reset();
  }

  /// Updates lane tween, jump arc, slide timer, and active animation ticker.
  void update(double dt) {
    laneSystem.update(dt);
    _heightBeforeStep = _jumpHeight;

    if (!_isGrounded) {
      _jumpHeight += _verticalVelocity * dt;
      _verticalVelocity -= GameConstants.gravity * dt;

      if (_jumpHeight <= 0.0) {
        _landAt(0.0);
      }
    }

    if (_isSliding) {
      _slideRemaining -= dt;
      if (_slideRemaining <= 0.0) {
        _isSliding = false;
        _slideRemaining = 0.0;
      }
    }

    if (_isHit) {
      _setAnimState(PlayerAnimState.hit);
    } else if (!_isGrounded) {
      _setAnimState(PlayerAnimState.jump);
    } else if (_isSliding) {
      _setAnimState(PlayerAnimState.slide);
    } else if (_isBinbinActive) {
      _setAnimState(PlayerAnimState.binbin);
    } else {
      _setAnimState(PlayerAnimState.run);
    }

    _animTickers[_animState]?.update(dt);
  }

  /// Applies the walkable surface under the player after obstacles moved.
  ///
  /// Ramps carry the player up from any lower height. A roof is landed on only
  /// when coming down from above it; running into it from the road is left to
  /// collision checks. Leaving a roof or ramp starts a fall.
  void applySurface(double height, {bool isRamp = false}) {
    if (_isHit) {
      return;
    }
    _surfaceHeight = height;

    if (isRamp && _jumpHeight < height) {
      if (_isGrounded || _verticalVelocity <= 0.0) {
        _landAt(height);
      } else {
        _jumpHeight = height;
      }
      return;
    }

    if (_isGrounded) {
      if (height > _jumpHeight &&
          height - _jumpHeight <= GameConstants.surfaceStepUpTolerance) {
        _jumpHeight = height;
      } else if (height < _jumpHeight) {
        // Ran off the end of a roof or ramp.
        _isGrounded = false;
        _verticalVelocity = 0.0;
      }
      return;
    }

    final cameDownOntoSurface =
        _verticalVelocity <= 0.0 &&
        _jumpHeight <= height &&
        _heightBeforeStep >= height - GameConstants.roofLandingTolerance;
    if (height > 0.0 && cameDownOntoSurface) {
      _landAt(height);
    }
  }

  void _landAt(double height) {
    _jumpHeight = height;
    _verticalVelocity = 0.0;
    _isGrounded = true;
    if (_pendingSlideOnLanding) {
      _startSlide();
    }
  }

  /// Advances only the hit animation while the game is in Game Over.
  void updateHitAnimation(double dt) {
    if (_isHit) {
      _animTickers[PlayerAnimState.hit]?.update(dt);
    }
  }

  /// Renders soft contact blob shadow, optional BinBin aura, and lane-tilted sprite.
  void render(
    Canvas canvas,
    PerspectiveProjector projector,
    AssetRegistry assets,
  ) {
    final groundPoint = projector.project(
      lane: lane,
      z: z,
      jumpHeight: _surfaceHeight,
    );
    final bodyPoint = projector.project(
      lane: lane,
      z: z,
      jumpHeight: _jumpHeight,
    );

    // Soft contact blob shadow stays on the surface below (road or roof) and
    // shrinks/fades with height above it.
    final jumpRatio =
        ((_jumpHeight - _surfaceHeight) / GameConstants.playerJumpApexHeight)
            .clamp(0.0, 1.0);
    final shadowWidth =
        GameConstants.playerWidth * 1.15 * groundPoint.scale * (1.0 - jumpRatio * 0.45);
    final shadowHeight =
        18.0 * groundPoint.scale * (1.0 - jumpRatio * 0.42);
    AssetRegistry.drawBlobShadow(
      canvas: canvas,
      center: Offset(groundPoint.screenX, groundPoint.screenY),
      width: shadowWidth,
      height: shadowHeight,
      maxAlpha: 0.48 * (1.0 - jumpRatio * 0.55),
    );

    // Subtle banking tilt while switching lanes.
    final laneDelta = (targetLane - lane).clamp(-1.0, 1.0);
    final tiltRadians = laneDelta * GameConstants.playerLaneTiltMaxRadians;

    canvas.save();
    if (tiltRadians.abs() > 0.002) {
      canvas.translate(bodyPoint.screenX, bodyPoint.screenY);
      canvas.rotate(tiltRadians);
      canvas.translate(-bodyPoint.screenX, -bodyPoint.screenY);
    }

    // Subtle green shield ring while BinBin is active.
    if (_isBinbinActive) {
      final auraRect = Rect.fromCenter(
        center: Offset(
          bodyPoint.screenX,
          bodyPoint.screenY - effectiveHeight * 0.5 * bodyPoint.scale,
        ),
        width: GameConstants.playerSpriteBaseSize * 0.85 * bodyPoint.scale,
        height: GameConstants.playerSpriteBaseSize * 0.92 * bodyPoint.scale,
      );
      canvas.drawOval(
        auraRect,
        Paint()
          ..color = const Color(0x3310B981)
          ..style = PaintingStyle.fill,
      );
      canvas.drawOval(
        auraRect,
        Paint()
          ..color = const Color(0xCC34D399)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * bodyPoint.scale,
      );
    }

    final activeSprite = _animTickers[_animState]?.getSprite();

    assets.renderAnchoredEntity(
      canvas: canvas,
      assetKey: _character.defaultSpriteKey,
      anchorX: bodyPoint.screenX,
      anchorY: bodyPoint.screenY,
      spriteWidth: GameConstants.playerSpriteBaseSize,
      spriteHeight: GameConstants.playerSpriteBaseSize,
      placeholderWidth: GameConstants.playerWidth,
      placeholderHeight: effectiveHeight,
      placeholderColor: _isBinbinActive
          ? GameConstants.playerBinbinColor
          : (_isSliding
              ? GameConstants.playerSlideColor
              : GameConstants.playerColor),
      borderColor: GameConstants.playerBorderColor,
      label: GameConstants.playerLabel,
      scale: bodyPoint.scale,
      cornerRadius: _isSliding ? 12.0 : 10.0,
      overrideSprite: activeSprite,
    );
    canvas.restore();
  }

  /// Resets player position, motion states, and animation tickers.
  void reset() {
    laneSystem.reset();
    _jumpHeight = 0.0;
    _verticalVelocity = 0.0;
    _surfaceHeight = 0.0;
    _heightBeforeStep = 0.0;
    _isGrounded = true;
    _isSliding = false;
    _slideRemaining = 0.0;
    _pendingSlideOnLanding = false;
    _isHit = false;
    _isBinbinActive = false;
    _animState = PlayerAnimState.run;
    for (final ticker in _animTickers.values) {
      ticker.reset();
    }
  }
}
