import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import 'core/game.dart';
import 'core/input/touch_gesture_tracker.dart';
import 'shared/constants.dart';
import 'ui/character_select.dart';
import 'ui/game_over.dart';
import 'ui/hud/hud_overlay.dart';
import 'ui/main_menu.dart';
import 'ui/pause_menu.dart';
import 'ui/shop_overlay.dart';
import 'ui/zone_banner.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DavutpasaRunApp());
}

/// Root Flutter widget hosting the Flame [DavutpasaRunGame] and UI overlays.
class DavutpasaRunApp extends StatelessWidget {
  const DavutpasaRunApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: GameConstants.appTitle,
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: const _GameScreen(),
    );
  }
}

class _GameScreen extends StatefulWidget {
  const _GameScreen();

  @override
  State<_GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<_GameScreen> with WidgetsBindingObserver {
  late final DavutpasaRunGame _game;
  late final TouchGestureTracker _touch;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _game = DavutpasaRunGame();
    _touch = TouchGestureTracker(
      onSwipe: _game.handleSwipeDelta,
      onDoubleTap: _game.activateBinbin,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _game.onAppPaused();
    } else if (state == AppLifecycleState.resumed) {
      _game.onAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GameConstants.skyTopColor,
      // A Listener (not a GestureDetector) so swipe and double-tap (BinBin)
      // detection never delays taps on HUD and menu buttons.
      body: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) =>
            _touch.pointerDown(e.pointer, e.localPosition, e.timeStamp),
        onPointerMove: (e) => _touch.pointerMove(e.pointer, e.localPosition),
        onPointerUp: (e) =>
            _touch.pointerUp(e.pointer, e.localPosition, e.timeStamp),
        onPointerCancel: (e) => _touch.pointerCancel(e.pointer),
        child: GameWidget<DavutpasaRunGame>(
          game: _game,
          overlayBuilderMap: {
            DavutpasaRunGame.mainMenuOverlayId: (context, game) =>
                MainMenuOverlay(game: game),
            DavutpasaRunGame.characterSelectOverlayId: (context, game) =>
                CharacterSelectOverlay(game: game),
            DavutpasaRunGame.shopOverlayId: (context, game) =>
                ShopOverlay(game: game),
            DavutpasaRunGame.hudOverlayId: (context, game) =>
                HudOverlay(game: game),
            DavutpasaRunGame.zoneBannerOverlayId: (context, game) =>
                ZoneBannerOverlay(game: game),
            DavutpasaRunGame.pauseMenuOverlayId: (context, game) =>
                PauseMenuOverlay(game: game),
            DavutpasaRunGame.gameOverOverlayId: (context, game) =>
                GameOverOverlay(game: game),
          },
        ),
      ),
    );
  }
}
