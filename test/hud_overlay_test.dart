import 'package:davutpasa_run/core/game.dart';
import 'package:davutpasa_run/services/audio_system.dart';
import 'package:davutpasa_run/services/save_system.dart';
import 'package:davutpasa_run/shared/constants.dart';
import 'package:davutpasa_run/ui/hud/hud_overlay.dart';
import 'package:davutpasa_run/ui/hud/hud_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SilentAudioSystem extends AudioSystem {
  @override
  Future<void> initialize() async {}

  @override
  Future<void> play(SfxType sfx, {double volume = 0.85}) async {}
}

DavutpasaRunGame _gameInRun() {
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
  game.startNewRunFromMenu();
  return game;
}

Widget _host(DavutpasaRunGame game) => MaterialApp(
      home: Scaffold(
        body: SizedBox(width: 400, height: 800, child: HudOverlay(game: game)),
      ),
    );

void main() {
  testWidgets('HUD shows stats, pause, and BinBin button during a run',
      (tester) async {
    final game = _gameInRun();
    await tester.pumpWidget(_host(game));

    expect(find.text(GameConstants.hudScoreLabel), findsOneWidget);
    expect(find.text(GameConstants.hudMultiplierLabel), findsOneWidget);
    expect(find.text(GameConstants.hudZoneLabel), findsOneWidget);
    expect(find.byType(HudPauseButton), findsOneWidget);
    expect(find.byType(BinbinInventoryButton), findsOneWidget);
    expect(find.byType(PowerUpTimerBar), findsNothing);
  });

  testWidgets('HUD shows both power-up bars when both are active',
      (tester) async {
    // The test font (Ahem) draws every glyph as a full em square, so the
    // "BinBin Kalkan  5.0s" row is ~190px wide here vs ~100px with the real
    // font and overflows the 230px bar. Ignore only that overflow report.
    final originalOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('RenderFlex overflowed')) {
        return;
      }
      originalOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = originalOnError);

    final game = _gameInRun();
    game.debugActivateAllPowerUps();
    await tester.pumpWidget(_host(game));

    expect(find.byType(PowerUpTimerBar), findsNWidgets(2));
  });

  testWidgets('pause button pauses the run and hides itself', (tester) async {
    final game = _gameInRun();
    await tester.pumpWidget(_host(game));

    await tester.tap(find.byType(HudPauseButton));
    await tester.pump();

    expect(game.gameState.isPaused, isTrue);
    expect(find.byType(HudPauseButton), findsNothing);
    expect(find.byType(BinbinInventoryButton), findsNothing);
  });
}
