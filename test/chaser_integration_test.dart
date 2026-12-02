import 'package:davutpasa_run/core/game.dart';
import 'package:davutpasa_run/core/game_state.dart';
import 'package:davutpasa_run/services/audio_system.dart';
import 'package:davutpasa_run/services/save_system.dart';
import 'package:davutpasa_run/shared/constants.dart';
import 'package:davutpasa_run/systems/chaser_system.dart';
import 'package:flame/components.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SilentAudio extends AudioSystem {
  @override
  Future<void> initialize() async {}

  @override
  Future<void> play(SfxType sfx, {double volume = 0.85}) async {}
}

Future<DavutpasaRunGame> _loadGame() async {
  SharedPreferences.setMockInitialValues({});
  final game = DavutpasaRunGame(
    saveSystem: SaveSystem(),
    audioSystem: _SilentAudio(),
  );
  for (final id in const [
    DavutpasaRunGame.mainMenuOverlayId,
    DavutpasaRunGame.characterSelectOverlayId,
    DavutpasaRunGame.shopOverlayId,
    DavutpasaRunGame.hudOverlayId,
    DavutpasaRunGame.zoneBannerOverlayId,
    DavutpasaRunGame.pauseMenuOverlayId,
    DavutpasaRunGame.gameOverOverlayId,
  ]) {
    game.overlays.addEntry(id, (_, _) => const SizedBox.shrink());
  }
  game.onGameResize(Vector2(400, 800));
  await game.onLoad();
  return game;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('run start shows the dog intro, which cannot catch the player',
      () async {
    final game = await _loadGame();
    expect(game.chaser.mode, ChaserMode.hidden);

    game.startNewRunFromMenu();
    expect(game.chaser.mode, ChaserMode.intro);
    expect(game.chaser.isChasing, isFalse);

    game.update(1 / 60);
    expect(game.chaser.z, lessThan(GameConstants.chaserNearZ + 1e-9));
  });

  test('pause freezes the dog', () async {
    final game = await _loadGame();
    game.startNewRunFromMenu();
    game.update(1 / 60);
    game.pauseGame(playClickSfx: false);
    final z = game.chaser.z;
    for (var i = 0; i < 60; i++) {
      game.update(1 / 60);
    }
    expect(game.chaser.z, z);
    expect(game.chaser.mode, ChaserMode.intro);
  });

  test('restart replays the intro and the menu hides the dog', () async {
    final game = await _loadGame();
    game.startNewRunFromMenu();
    for (var i = 0; i < 30; i++) {
      game.update(1 / 60);
    }
    game.restartGame(playClickSfx: false);
    expect(game.chaser.mode, ChaserMode.intro);

    game.returnToMainMenu();
    expect(game.chaser.mode, ChaserMode.hidden);
  });

  test('GameState tracks whether the dog caught the player', () {
    final state = GameState();
    void reset() => state.resetRun(
          permanentMultiplier: 1,
          binbinInventory: 0,
          missions: const [],
        );

    reset();
    state.triggerGameOver(hitObstacleLabel: 'x', caughtByDog: true);
    expect(state.wasCaughtByDog, isTrue);

    reset();
    expect(state.wasCaughtByDog, isFalse);
    state.triggerGameOver(hitObstacleLabel: 'x');
    expect(state.wasCaughtByDog, isFalse);
  });
}
