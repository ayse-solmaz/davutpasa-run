import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import 'core/game.dart';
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
  Offset _panStart = Offset.zero;
  bool _swipeConsumed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _game = DavutpasaRunGame();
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

  void _onPanStart(DragStartDetails details) {
    _panStart = details.localPosition;
    _swipeConsumed = false;
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_swipeConsumed) {
      return;
    }
    final delta = details.localPosition - _panStart;
    if (delta.distance >= GameConstants.minSwipeDistance) {
      _game.handleSwipeDelta(delta);
      _swipeConsumed = true;
    }
  }

  void _onPanEnd(DragEndDetails details) {
    _swipeConsumed = false;
  }

  void _onDoubleTap() {
    _game.activateBinbin();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GameConstants.skyTopColor,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onDoubleTap: _onDoubleTap,
        onPanStart: _onPanStart,
        onPanUpdate: _onPanUpdate,
        onPanEnd: _onPanEnd,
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
