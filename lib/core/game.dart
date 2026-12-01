import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../assets/asset_registry.dart';
import '../entities/obstacle.dart';
import '../entities/player.dart';
import '../systems/collision_handler.dart';
import '../systems/difficulty_curve.dart';
import '../systems/lane_system.dart';
import '../systems/spawner.dart';
import 'constants.dart';
import 'game_state.dart';
import 'perspective_projector.dart';

/// Core Flame game loop for Davutpasa Run (Phase 1).
class DavutpasaRunGame extends FlameGame with KeyboardEvents {
  DavutpasaRunGame() {
    _laneSystem = LaneSystem();
    _player = PlayerEntity(laneSystem: _laneSystem);
    _collisionHandler = CollisionHandler(
      onDirectHitCallback: _handleFatalCollision,
    );
  }

  static const String hudOverlayId = 'hud';
  static const String gameOverOverlayId = 'game_over';

  final GameState gameState = GameState();
  final PerspectiveProjector projector = PerspectiveProjector();
  final AssetRegistry assetRegistry = AssetRegistry();
  final DifficultyCurve _difficultyCurve = const DifficultyCurve();
  final FairSpawner _spawner = FairSpawner();

  late final LaneSystem _laneSystem;
  late final PlayerEntity _player;
  late final CollisionHandler _collisionHandler;

  final List<ObstacleEntity> _obstacles = [];
  double _groundScrollOffset = 0.0;

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    projector.updateViewport(Size(size.x, size.y));
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    projector.updateViewport(Size(size.x, size.y));
    overlays.add(hudOverlayId);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!gameState.isPlaying) {
      return;
    }

    // Clamp large frame spikes (e.g. app resume) to keep physics stable.
    final clampedDt = dt.clamp(0.0, 0.05);
    final currentSpeed = _difficultyCurve.speedForDistance(gameState.distance);
    final deltaDistance = currentSpeed * clampedDt;

    gameState.advance(
      deltaDistance: deltaDistance,
      currentSpeed: currentSpeed,
    );

    _groundScrollOffset = (_groundScrollOffset + deltaDistance) %
        GameConstants.groundStripeIntervalZ;

    _player.update(clampedDt);

    for (final obstacle in _obstacles) {
      obstacle.update(clampedDt, currentSpeed);
    }
    _obstacles.removeWhere((o) => o.z < GameConstants.despawnZ);

    final newObstacles = _spawner.update(
      deltaDistance: deltaDistance,
      currentSpeed: currentSpeed,
    );
    if (newObstacles.isNotEmpty) {
      _obstacles.addAll(newObstacles);
    }

    _collisionHandler.checkCollisions(
      player: _player,
      obstacles: _obstacles,
    );
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    _renderBackdropAndRoad(canvas);
    _renderDepthSortedEntities(canvas);
  }

  void _renderBackdropAndRoad(Canvas canvas) {
    final width = projector.viewportWidth;
    final height = projector.viewportHeight;
    final horizonY = projector.horizonY;

    // Sky gradient above the horizon.
    final skyRect = Rect.fromLTWH(0, 0, width, horizonY);
    final skyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [GameConstants.skyTopColor, GameConstants.skyBottomColor],
      ).createShader(skyRect);
    canvas.drawRect(skyRect, skyPaint);

    // Campus grass ground below the horizon.
    final groundRect = Rect.fromLTWH(0, horizonY, width, height - horizonY);
    canvas.drawRect(groundRect, Paint()..color = GameConstants.grassColor);

    // Perspective road shoulder and asphalt trapezoid projected from near to horizon.
    const nearZ = GameConstants.despawnZ * 0.5;
    const farZ = GameConstants.roadHorizonZ;

    _drawProjectedQuad(
      canvas: canvas,
      leftLane: -(GameConstants.roadHalfWidthLanes + GameConstants.shoulderWidthLanes),
      rightLane: GameConstants.roadHalfWidthLanes + GameConstants.shoulderWidthLanes,
      nearZ: nearZ,
      farZ: farZ,
      color: GameConstants.shoulderColor,
    );

    _drawProjectedQuad(
      canvas: canvas,
      leftLane: -GameConstants.roadHalfWidthLanes,
      rightLane: GameConstants.roadHalfWidthLanes,
      nearZ: nearZ,
      farZ: farZ,
      color: GameConstants.roadColor,
    );

    // Scrolling dashed lane dividers between (-1 | 0) and (0 | 1).
    const dividerLanes = [-0.5, 0.5];
    final stripePaint = Paint()
      ..color = GameConstants.laneLineColor
      ..strokeCap = StrokeCap.round;

    for (var baseZ = GameConstants.roadHorizonZ;
        baseZ > nearZ;
        baseZ -= GameConstants.groundStripeIntervalZ) {
      final zFar = baseZ - _groundScrollOffset;
      final zNear = zFar - GameConstants.groundStripeLengthZ;
      if (zFar <= nearZ || zNear >= GameConstants.roadHorizonZ) {
        continue;
      }
      final clampedNear = zNear < nearZ ? nearZ : zNear;
      final clampedFar = zFar > GameConstants.roadHorizonZ
          ? GameConstants.roadHorizonZ
          : zFar;

      for (final dividerLane in dividerLanes) {
        final pNear = projector.project(lane: dividerLane, z: clampedNear);
        final pFar = projector.project(lane: dividerLane, z: clampedFar);
        stripePaint.strokeWidth = (4.0 * pNear.scale).clamp(1.0, 5.0);
        canvas.drawLine(pNear.offset, pFar.offset, stripePaint);
      }
    }

    // Solid outer road border lines converging at the horizon.
    final edgePaint = Paint()
      ..color = GameConstants.laneLineColor.withValues(alpha: 0.75)
      ..strokeWidth = 2.0;
    for (final edgeLane in [
      -GameConstants.roadHalfWidthLanes,
      GameConstants.roadHalfWidthLanes,
    ]) {
      final pNear = projector.project(lane: edgeLane, z: nearZ);
      final pFar = projector.project(lane: edgeLane, z: farZ);
      canvas.drawLine(pNear.offset, pFar.offset, edgePaint);
    }
  }

  void _drawProjectedQuad({
    required Canvas canvas,
    required double leftLane,
    required double rightLane,
    required double nearZ,
    required double farZ,
    required Color color,
  }) {
    final nearLeft = projector.project(lane: leftLane, z: nearZ);
    final nearRight = projector.project(lane: rightLane, z: nearZ);
    final farRight = projector.project(lane: rightLane, z: farZ);
    final farLeft = projector.project(lane: leftLane, z: farZ);

    final path = Path()
      ..moveTo(nearLeft.screenX, nearLeft.screenY)
      ..lineTo(nearRight.screenX, nearRight.screenY)
      ..lineTo(farRight.screenX, farRight.screenY)
      ..lineTo(farLeft.screenX, farLeft.screenY)
      ..close();

    canvas.drawPath(path, Paint()..color = color);
  }

  void _renderDepthSortedEntities(Canvas canvas) {
    // Sort obstacles far-to-near (descending Z) so closer objects occlude farther ones.
    final sortedObstacles = List<ObstacleEntity>.of(_obstacles)
      ..sort((a, b) => b.z.compareTo(a.z));

    var playerRendered = false;
    for (final obstacle in sortedObstacles) {
      if (!playerRendered && obstacle.z < _player.z) {
        _player.render(canvas, projector, assetRegistry);
        playerRendered = true;
      }
      obstacle.render(canvas, projector, assetRegistry);
    }

    if (!playerRendered) {
      _player.render(canvas, projector, assetRegistry);
    }
  }

  void _handleFatalCollision(ObstacleEntity obstacle) {
    gameState.triggerGameOver(hitObstacleLabel: obstacle.def.label);
    if (!overlays.isActive(gameOverOverlayId)) {
      overlays.add(gameOverOverlayId);
    }
  }

  /// Restarts the run from the initial state.
  void restartGame() {
    _obstacles.clear();
    _groundScrollOffset = 0.0;
    _player.reset();
    _spawner.reset();
    gameState.reset();
    overlays.remove(gameOverOverlayId);
    if (!overlays.isActive(hudOverlayId)) {
      overlays.add(hudOverlayId);
    }
  }

  // --- Player action entry points (shared by keyboard and swipe controls) ---

  void moveLeft() {
    if (gameState.isPlaying) {
      _player.moveLeft();
    }
  }

  void moveRight() {
    if (gameState.isPlaying) {
      _player.moveRight();
    }
  }

  void jump() {
    if (gameState.isPlaying) {
      _player.jump();
    }
  }

  void slide() {
    if (gameState.isPlaying) {
      _player.slide();
    }
  }

  /// Interprets a completed or threshold-crossing swipe delta vector.
  void handleSwipeDelta(Offset delta) {
    if (!gameState.isPlaying) {
      return;
    }
    final dx = delta.dx;
    final dy = delta.dy;
    final absDx = dx.abs();
    final absDy = dy.abs();

    if (absDx < GameConstants.minSwipeDistance &&
        absDy < GameConstants.minSwipeDistance) {
      return;
    }

    if (absDx > absDy * GameConstants.swipeAxisBias) {
      if (dx > 0) {
        moveRight();
      } else {
        moveLeft();
      }
    } else if (absDy > absDx * GameConstants.swipeAxisBias) {
      if (dy < 0) {
        jump();
      } else {
        slide();
      }
    }
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.handled;
    }

    final key = event.logicalKey;
    if (gameState.isGameOver) {
      if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
        restartGame();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (key == LogicalKeyboardKey.keyA ||
        key == LogicalKeyboardKey.arrowLeft) {
      moveLeft();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyD ||
        key == LogicalKeyboardKey.arrowRight) {
      moveRight();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyW || key == LogicalKeyboardKey.arrowUp) {
      jump();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyS ||
        key == LogicalKeyboardKey.arrowDown) {
      slide();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }
}
