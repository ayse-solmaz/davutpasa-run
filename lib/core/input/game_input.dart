import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../shared/constants.dart';
import '../game.dart';

/// Player action a swipe stands for.
enum SwipeAction { left, right, jump, slide }

/// Decides which action a swipe of [delta] (from where the finger landed)
/// stands for, or null when it is too short or not decided yet.
///
/// While the finger is still moving, a direction must dominate the other axis
/// by [GameConstants.swipeAxisBias]; an unclear diagonal waits for more
/// movement instead of being dropped. On release ([released]) the dominant
/// axis wins, so a short diagonal flick is not lost.
SwipeAction? classifySwipe(Offset delta, {bool released = false}) {
  final absDx = delta.dx.abs();
  final absDy = delta.dy.abs();
  if (absDx < GameConstants.minSwipeDistance &&
      absDy < GameConstants.minSwipeDistance) {
    return null;
  }

  final bias = released ? 1.0 : GameConstants.swipeAxisBias;
  if (absDx > absDy * bias || (released && absDx == absDy)) {
    return delta.dx > 0 ? SwipeAction.right : SwipeAction.left;
  }
  if (absDy > absDx * bias) {
    return delta.dy < 0 ? SwipeAction.jump : SwipeAction.slide;
  }
  return null;
}

/// Maps raw keyboard events and swipe gestures to [DavutpasaRunGame] commands.
///
/// Holds no state and calls only the game's public API, so key bindings can
/// change without touching the game loop.
class GameInputHandler {
  GameInputHandler(this.game);

  final DavutpasaRunGame game;

  /// Applies the swipe [delta] (see [classifySwipe]). Returns true when the
  /// swipe was used, so the touch does not trigger a second action.
  bool handleSwipeDelta(Offset delta, {bool released = false}) {
    if (!game.gameState.isPlaying) {
      return false;
    }
    final action = classifySwipe(delta, released: released);
    switch (action) {
      case SwipeAction.left:
        game.moveLeft();
      case SwipeAction.right:
        game.moveRight();
      case SwipeAction.jump:
        game.jump();
      case SwipeAction.slide:
        game.slide();
      case null:
        return false;
    }
    return true;
  }

  KeyEventResult handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.handled;
    }

    final key = event.logicalKey;
    final state = game.gameState;

    // Debug character switch shortcuts (1, 2, 3) available in debug builds only.
    if (kDebugMode) {
      if (key == LogicalKeyboardKey.digit1) {
        game.selectCharacter('char_01');
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.digit2) {
        game.selectCharacter('char_02');
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.digit3) {
        game.selectCharacter('char_03');
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyC && state.isInMenu) {
        if (game.overlays.isActive(DavutpasaRunGame.characterSelectOverlayId)) {
          game.closeCharacterSelect();
        } else {
          game.openCharacterSelect();
        }
        return KeyEventResult.handled;
      }
    }

    if (state.isInMenu) {
      if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
        game.startNewRunFromMenu();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (state.isGameOver) {
      if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
        game.restartGame();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.keyP) {
      if (state.isPaused) {
        game.resumeGame();
      } else {
        game.pauseGame();
      }
      return KeyEventResult.handled;
    }

    if (!state.isPlaying) {
      return KeyEventResult.ignored;
    }

    if (key == LogicalKeyboardKey.keyA ||
        key == LogicalKeyboardKey.arrowLeft) {
      game.moveLeft();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyD ||
        key == LogicalKeyboardKey.arrowRight) {
      game.moveRight();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyW || key == LogicalKeyboardKey.arrowUp) {
      game.jump();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyS ||
        key == LogicalKeyboardKey.arrowDown) {
      game.slide();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.keyE) {
      game.activateBinbin();
      return KeyEventResult.handled;
    }
    if (kDebugMode && key == LogicalKeyboardKey.keyN) {
      game.debugSkipToNextZone();
      return KeyEventResult.handled;
    }
    if (kDebugMode && key == LogicalKeyboardKey.keyG) {
      game.debugActivateAllPowerUps();
      return KeyEventResult.handled;
    }
    if (kDebugMode && key == LogicalKeyboardKey.keyV) {
      game.debugCycleVehicleShowcase();
      return KeyEventResult.handled;
    }
    if (kDebugMode && key == LogicalKeyboardKey.keyB) {
      game.debugSpawnParkedBusShowcase();
      return KeyEventResult.handled;
    }
    if (kDebugMode && key == LogicalKeyboardKey.keyO) {
      game.debugShowObstacleShowcase();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }
}
