import 'dart:ui';

import 'package:davutpasa_run/core/game.dart';
import 'package:davutpasa_run/services/audio_system.dart';
import 'package:davutpasa_run/services/save_system.dart';
import 'package:flame/components.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Skips all platform audio so the game can run headless.
class _SilentAudioSystem extends AudioSystem {
  @override
  Future<void> initialize() async {}

  @override
  Future<void> play(SfxType sfx, {double volume = 0.85}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('game loads, runs, renders, and restarts without throwing', () async {
    SharedPreferences.setMockInitialValues({});
    final game = DavutpasaRunGame(
      saveSystem: SaveSystem(),
      audioSystem: _SilentAudioSystem(),
    );
    // GameWidget normally registers these; the test has no widget tree.
    for (final id in const [
      DavutpasaRunGame.mainMenuOverlayId,
      DavutpasaRunGame.characterSelectOverlayId,
      DavutpasaRunGame.hudOverlayId,
      DavutpasaRunGame.zoneBannerOverlayId,
      DavutpasaRunGame.pauseMenuOverlayId,
      DavutpasaRunGame.gameOverOverlayId,
    ]) {
      game.overlays.addEntry(id, (_, _) => const SizedBox.shrink());
    }
    game.onGameResize(Vector2(400, 800));
    await game.onLoad();
    expect(game.gameState.isInMenu, isTrue);

    void renderFrame() {
      final recorder = PictureRecorder();
      game.render(Canvas(recorder));
      recorder.endRecording().dispose();
    }

    // Menu frame renders the idle world.
    game.update(1 / 60);
    renderFrame();

    game.startNewRunFromMenu();
    expect(game.gameState.isPlaying, isTrue);

    // ~10 seconds of play with swipes, rendering every 10th frame.
    for (var frame = 0; frame < 600 && game.gameState.isPlaying; frame++) {
      if (frame % 90 == 0) {
        game.handleSwipeDelta(const Offset(0, -200)); // jump
      }
      game.update(1 / 60);
      if (frame % 10 == 0) {
        renderFrame();
      }
    }
    expect(game.gameState.distance, greaterThan(0));

    // Zone skip (debug) must change the zone and still render.
    game.restartGame(playClickSfx: false);
    final zoneBefore = game.gameState.currentZoneName;
    game.debugSkipToNextZone();
    expect(game.gameState.currentZoneName, isNot(zoneBefore));
    game.update(1 / 60);
    renderFrame();

    // Showcases and return to menu.
    game.debugCycleVehicleShowcase();
    game.update(1 / 60);
    renderFrame();
    game.debugShowObstacleShowcase();
    game.update(1 / 60);
    renderFrame();
    game.returnToMainMenu();
    expect(game.gameState.isInMenu, isTrue);
    renderFrame();

    // Menu -> new run starts from zero and the world moves again
    // (showcase mode must not survive the round trip).
    game.startNewRunFromMenu();
    expect(game.gameState.distance, 0);
    for (var frame = 0; frame < 30; frame++) {
      game.update(1 / 60);
    }
    expect(game.gameState.distance, greaterThan(0));
    renderFrame();
  });
}
