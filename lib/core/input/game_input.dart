import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../shared/constants.dart';
import '../game.dart';

/// Maps raw keyboard events and swipe gestures to [DavutpasaRunGame] commands.
///
/// Holds no state and calls only the game's public API, so key bindings can
/// change without touching the game loop.
class GameInputHandler {
  GameInputHandler(this.game);

  final DavutpasaRunGame game;

  /// Interprets a completed or threshold-crossing swipe delta vector.
  void handleSwipeDelta(Offset delta) {
    if (!game.gameState.isPlaying) {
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
        game.moveRight();
      } else {
        game.moveLeft();
      }
    } else if (absDy > absDx * GameConstants.swipeAxisBias) {
      if (dy < 0) {
        game.jump();
      } else {
        game.slide();
      }
    }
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
