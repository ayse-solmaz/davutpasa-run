import 'dart:typed_data';
import 'dart:ui';

import 'package:davutpasa_run/core/game.dart';
import 'package:davutpasa_run/services/audio_system.dart';
import 'package:davutpasa_run/services/save_system.dart';
import 'package:davutpasa_run/shared/constants.dart';
import 'package:flame/components.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SilentAudioSystem extends AudioSystem {
  @override
  Future<void> initialize() async {}

  @override
  Future<void> play(SfxType sfx, {double volume = 0.85}) async {}
}

/// The camera never moves sideways, so the sky and skyline must not follow
/// the player's lane (or drift with distance). Renders the band above the
/// horizon before and after a lane change and expects identical pixels.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('skyline stays put when the player changes lane', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final game = DavutpasaRunGame(
      saveSystem: SaveSystem(),
      audioSystem: _SilentAudioSystem(),
    );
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
    const width = 640;
    const height = 900;
    game.onGameResize(Vector2(width.toDouble(), height.toDouble()));
    await tester.runAsync(() => game.onLoad());

    // Only the sky/skyline band, well above the horizon fog and the road.
    final bandBottom = (height * GameConstants.horizonYRatio - 40).floor();

    Future<Uint8List> renderBand() async {
      final recorder = PictureRecorder();
      game.render(Canvas(recorder));
      final picture = recorder.endRecording();
      final bytes = await tester.runAsync(() async {
        final image = await picture.toImage(width, bandBottom);
        final data = await image.toByteData();
        return data!.buffer.asUint8List();
      });
      return bytes!;
    }

    game.startNewRunFromMenu();
    for (var i = 0; i < 30; i++) {
      game.update(1 / 60);
    }
    final before = await renderBand();

    game.handleSwipeDelta(const Offset(200, 0)); // move right
    for (var i = 0; i < 30; i++) {
      game.update(1 / 60);
    }
    final after = await renderBand();

    var differing = 0;
    for (var i = 0; i < before.length; i++) {
      if (before[i] != after[i]) {
        differing++;
      }
    }
    expect(differing, 0, reason: '$differing bytes of the skyline band moved');
  });
}
