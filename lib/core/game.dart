import 'dart:async';

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../assets/asset_registry.dart';
import '../data/character_defs.dart';
import '../data/obstacle_defs.dart';
import '../data/zone_defs.dart';
import '../entities/collectible.dart';
import '../entities/obstacle.dart';
import '../entities/player.dart';
import '../entities/powerup.dart';
import '../systems/ambient_crowd_system.dart';
import '../systems/audio_system.dart';
import '../systems/collision_handler.dart';
import '../systems/difficulty_curve.dart';
import '../systems/lane_system.dart';
import '../systems/mission_system.dart';
import '../systems/particle_system.dart';
import '../systems/save_system.dart';
import '../systems/side_prop_system.dart';
import '../systems/spawner.dart';
import '../systems/zone_manager.dart';
import 'constants.dart';
import 'game_state.dart';
import 'input/game_input.dart';
import 'perspective_projector.dart';
import 'render/world_renderer.dart';

part 'debug/game_debug.dart';

/// Core Flame game loop for Davutpasa Run.
///
/// This class only coordinates; the work lives in collaborators:
/// - `render/world_renderer.dart`  draws the world (road, sky, entities, fog)
/// - `input/game_input.dart`       maps keyboard/swipe to the commands below
/// - `debug/game_debug.dart`       debug-only shortcuts (part of this library)
/// - `../systems/*`                spawning, collisions, zones, missions, audio, saving
class DavutpasaRunGame extends FlameGame with KeyboardEvents {
  DavutpasaRunGame({
    SaveSystem? saveSystem,
    AudioSystem? audioSystem,
  })  : _saveSystem = saveSystem ?? SaveSystem(),
        _audio = audioSystem ?? AudioSystem() {
    _laneSystem = LaneSystem();
    _player = PlayerEntity(laneSystem: _laneSystem);
    _collisionHandler = CollisionHandler(
      onDirectHitCallback: _handleFatalCollision,
      onShieldAbsorbCallback: _handleShieldAbsorb,
      onCollectiblePickupCallback: _handleCollectiblePickup,
      onObstacleJumpOverCallback: _handleObstacleJumpOver,
    );
    _renderer = WorldRenderer(
      projector: projector,
      assets: assetRegistry,
      zoneManager: _zoneManager,
    );
    _input = GameInputHandler(this);
  }

  static const String mainMenuOverlayId = 'main_menu';
  static const String characterSelectOverlayId = 'character_select';
  static const String hudOverlayId = 'hud';
  static const String zoneBannerOverlayId = 'zone_banner';
  static const String pauseMenuOverlayId = 'pause_menu';
  static const String gameOverOverlayId = 'game_over';

  final GameState gameState = GameState();
  final PerspectiveProjector projector = PerspectiveProjector();
  final AssetRegistry assetRegistry = AssetRegistry();
  final DifficultyCurve _difficultyCurve = const DifficultyCurve();
  final FairSpawner _spawner = FairSpawner();
  final ZoneManager _zoneManager = ZoneManager();
  final PowerUpManager _powerUps = PowerUpManager();
  final MissionSystem _missions = MissionSystem();
  final ParticleSystem _particles = ParticleSystem();
  final AmbientCrowdSystem _ambientCrowd = AmbientCrowdSystem();
  final SidePropSystem _sideProps = SidePropSystem();
  final SaveSystem _saveSystem;
  final AudioSystem _audio;

  late final LaneSystem _laneSystem;
  late final PlayerEntity _player;
  late final CollisionHandler _collisionHandler;
  late final WorldRenderer _renderer;
  late final GameInputHandler _input;

  final List<ObstacleEntity> _obstacles = [];
  final List<CollectibleEntity> _collectibles = [];
  ZoneId _lastRecordedZoneId = ZoneDefs.orderedZones.first.id;
  int _debugVehicleShowcaseIndex = -1;

  AudioSystem get audioSystem => _audio;

  int get _activeMultiplier =>
      _missions.permanentMultiplier * _powerUps.scoreMultiplier;

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    projector.updateViewport(Size(size.x, size.y));
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    projector.updateViewport(Size(size.x, size.y));
    await assetRegistry.loadFromManifest();
    await _loadPersistedProgress();
    _player.bindAnimations(
      assetRegistry,
      character: gameState.selectedCharacter,
    );
    unawaited(_audio.initialize());
    _sideProps.seed(_zoneManager.currentZone);
    _ambientCrowd.seedInitial(_zoneManager.currentZone);

    // Launch directly into the Main Menu unless a run was already started.
    if (gameState.isInMenu) {
      overlays.add(mainMenuOverlayId);
    }
  }

  @override
  void onRemove() {
    unawaited(_audio.dispose());
    super.onRemove();
  }

  /// Stops audio and pauses any active run when the app goes to background.
  void onAppPaused() {
    _audio.onAppPaused();
    if (gameState.isPlaying) {
      pauseGame(playClickSfx: false);
    }
  }

  /// Re-enables audio when the app returns to foreground.
  void onAppResumed() {
    _audio.onAppResumed();
  }

  // --- Persistence ---

  Future<void> _loadPersistedProgress() async {
    try {
      final saved = await _saveSystem.load();
      _missions.restore(
        permanentMultiplier: saved.permanentMultiplier,
        savedMissions: saved.activeMissions,
      );
      _powerUps.setBinbinInventory(saved.binbinInventory);
      _audio.setEnabled(saved.soundEnabled);
      gameState.applyLoadedSave(
        walletLogos: saved.walletLogos,
        highScore: saved.highScore,
        permanentMultiplier: _missions.permanentMultiplier,
        binbinInventory: _powerUps.binbinInventory,
        selectedCharacterId: saved.selectedCharacterId,
        soundEnabled: saved.soundEnabled,
        missions: _missions.activeMissions,
      );
    } catch (_) {
      _syncProgressionToState();
    }
  }

  void _persistProgress() {
    final data = SaveData(
      walletLogos: gameState.walletLogos,
      highScore: gameState.highScore,
      permanentMultiplier: _missions.permanentMultiplier,
      binbinInventory: _powerUps.binbinInventory,
      activeMissions: _missions.serializeMissions(),
      selectedCharacterId: gameState.selectedCharacterId,
      soundEnabled: gameState.soundEnabled,
    );
    unawaited(_saveSystem.save(data));
  }

  void _syncProgressionToState() {
    gameState.syncProgression(
      permanentMultiplier: _missions.permanentMultiplier,
      activeMultiplier: _activeMultiplier,
      multiplierGainedThisRun: _missions.multiplierGainedThisRun,
      binbinInventory: _powerUps.binbinInventory,
      isBinbinActive: _powerUps.isBinbinActive,
      binbinProgress: _powerUps.binbinProgress,
      binbinRemaining: _powerUps.binbinRemaining,
      isCoffeeActive: _powerUps.isCoffeeActive,
      coffeeProgress: _powerUps.coffeeProgress,
      coffeeRemaining: _powerUps.coffeeRemaining,
      missions: _missions.activeMissions,
    );
  }

  // --- Game loop ---

  @override
  void update(double dt) {
    super.update(dt);
    final clampedDt = dt.clamp(0.0, 0.05);

    if (gameState.isInMenu || gameState.isPaused) {
      return;
    }

    if (kDebugMode && _debugVehicleShowcaseIndex >= 0) {
      _updatePlayerAndParticles(clampedDt);
      return;
    }

    if (gameState.isGameOver) {
      _player.updateHitAnimation(clampedDt);
      return;
    }

    _powerUps.update(clampedDt);
    _player.setBinbinActive(_powerUps.isBinbinActive);

    final baseWorldSpeed = _difficultyCurve.speedForDistance(
      gameState.distance,
      loopSpeedMultiplier: _zoneManager.loopSpeedMultiplier,
    );
    final currentSpeed = baseWorldSpeed * _powerUps.speedMultiplier;
    final deltaDistance = currentSpeed * clampedDt;
    final nextDistance = gameState.distance + deltaDistance;

    _zoneManager.update(distanceMeters: nextDistance, dt: clampedDt);

    final activeZone = _zoneManager.currentZone;
    if (activeZone.id != _lastRecordedZoneId) {
      _lastRecordedZoneId = activeZone.id;
      _sideProps.addTransitionGate(activeZone, z: GameConstants.spawnZ);
      unawaited(_audio.play(SfxType.zone));
      final leveledUp = _missions.recordZoneReached(activeZone.id);
      if (leveledUp) {
        _persistProgress();
      }
    }

    gameState.advance(
      deltaDistance: deltaDistance,
      dt: clampedDt,
      currentSpeed: currentSpeed,
      activeMultiplier: _activeMultiplier,
      zoneName: activeZone.name,
      zoneSubtitle: activeZone.subtitle,
      zoneAccent: activeZone.palette.accent,
      loopCount: _zoneManager.loopCount,
      bannerTitle: _zoneManager.bannerTitle,
      bannerSubtitle: _zoneManager.bannerSubtitle,
      bannerOpacity: _zoneManager.bannerOpacity,
    );
    _syncProgressionToState();

    _renderer.advanceScroll(deltaDistance);
    _updatePlayerAndParticles(clampedDt);

    _sideProps.update(
      dt: clampedDt,
      worldSpeed: currentSpeed,
      deltaDistance: deltaDistance,
      zone: activeZone,
    );

    _ambientCrowd.update(
      dt: clampedDt,
      worldSpeed: currentSpeed,
      deltaDistance: deltaDistance,
      zone: activeZone,
    );

    for (final obstacle in _obstacles) {
      obstacle.update(clampedDt, currentSpeed);
    }
    _obstacles.removeWhere((o) => o.z < GameConstants.despawnZ);

    for (final item in _collectibles) {
      item.update(clampedDt, currentSpeed);
    }
    _collectibles.removeWhere((c) => c.collected || c.z < GameConstants.despawnZ);

    final batch = _spawner.updateBatch(
      deltaDistance: deltaDistance,
      currentSpeed: currentSpeed,
      zone: activeZone,
    );
    if (batch.obstacles.isNotEmpty) {
      _obstacles.addAll(batch.obstacles);
    }
    if (batch.collectibles.isNotEmpty) {
      _collectibles.addAll(batch.collectibles);
    }

    _collisionHandler.checkCollectibles(
      player: _player,
      collectibles: _collectibles,
    );
    _collisionHandler.checkCollisions(
      player: _player,
      obstacles: _obstacles,
      powerUps: _powerUps,
    );
  }

  void _updatePlayerAndParticles(double dt) {
    _player.update(dt);
    _particles.emitFootDust(
      dt: dt,
      lane: _player.lane,
      z: _player.z,
      isGrounded: _player.isGrounded,
      isSliding: _player.isSliding,
    );
    _particles.update(dt);
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    _renderer.render(
      canvas,
      player: _player,
      distance: gameState.distance,
      sideProps: _sideProps.props,
      collectibles: _collectibles,
      obstacles: _obstacles,
      ambientCrowd: _ambientCrowd,
      particles: _particles,
    );
  }

  // --- Collision callbacks ---

  void _handleCollectiblePickup(CollectibleEntity item) {
    _particles.emitPickupBurst(
      lane: item.lane.toDouble(),
      z: item.z,
      jumpHeight: item.jumpHeight,
      color: item.glowColor,
    );
    switch (item.type) {
      case CollectibleType.clubLogo:
        unawaited(_audio.play(SfxType.collectLogo));
        gameState.recordLogoPickup();
        _missions.recordLogoCollected();
      case CollectibleType.binbin:
        unawaited(_audio.play(SfxType.collectLogo));
        _powerUps.addBinbinToInventory();
      case CollectibleType.coffee21co:
        unawaited(_audio.play(SfxType.coffee));
        _powerUps.activateCoffee();
        _missions.recordCoffeeCollected();
    }
    _syncProgressionToState();
    _persistProgress();
  }

  void _handleObstacleJumpOver(ObstacleEntity obstacle) {
    _missions.recordObstacleJumpedOver();
    _syncProgressionToState();
    _persistProgress();
  }

  void _handleShieldAbsorb(ObstacleEntity obstacle) {
    unawaited(_audio.play(SfxType.binbinBreak));
    _player.setBinbinActive(false);
    _syncProgressionToState();
  }

  void _handleFatalCollision(ObstacleEntity obstacle) {
    unawaited(_audio.play(SfxType.hit));
    _player.triggerHit();
    gameState.triggerGameOver(hitObstacleLabel: obstacle.def.label);
    _syncProgressionToState();
    _persistProgress();
    if (!overlays.isActive(gameOverOverlayId)) {
      overlays.add(gameOverOverlayId);
    }
  }

  // --- Menu, Character Select & Audio actions ---

  /// Starts a fresh run from the Main Menu.
  void startNewRunFromMenu() {
    unawaited(_audio.play(SfxType.uiClick));
    overlays.remove(mainMenuOverlayId);
    overlays.remove(characterSelectOverlayId);
    restartGame(playClickSfx: false);
  }

  /// Opens the Character Select screen from the Main Menu.
  void openCharacterSelect() {
    unawaited(_audio.play(SfxType.uiClick));
    overlays.remove(mainMenuOverlayId);
    if (!overlays.isActive(characterSelectOverlayId)) {
      overlays.add(characterSelectOverlayId);
    }
  }

  /// Closes Character Select and returns to the Main Menu.
  void closeCharacterSelect() {
    unawaited(_audio.play(SfxType.uiClick));
    overlays.remove(characterSelectOverlayId);
    if (!overlays.isActive(mainMenuOverlayId)) {
      overlays.add(mainMenuOverlayId);
    }
  }

  /// Selects a character (`char_01..03`), rebinds player animations, and persists.
  void selectCharacter(String characterId) {
    unawaited(_audio.play(SfxType.uiClick));
    final character = CharacterDefs.byId(characterId);
    gameState.setSelectedCharacter(character.id);
    _player.bindAnimations(assetRegistry, character: character);
    _persistProgress();
  }

  /// Toggles SFX on/off and persists the setting.
  void toggleSound() {
    final enabled = _audio.toggleEnabled();
    gameState.setSoundEnabled(enabled);
    if (enabled) {
      unawaited(_audio.play(SfxType.uiClick));
    }
    _persistProgress();
  }

  /// Returns to the Main Menu from Pause or Game Over.
  void returnToMainMenu() {
    unawaited(_audio.play(SfxType.uiClick));
    _obstacles.clear();
    _collectibles.clear();
    _particles.reset();
    _powerUps.resetRunTimers();
    _player.reset();
    _zoneManager.reset();
    _sideProps.seed(_zoneManager.currentZone);
    _ambientCrowd.seedInitial(_zoneManager.currentZone);
    gameState.enterMenu();
    overlays.remove(pauseMenuOverlayId);
    overlays.remove(gameOverOverlayId);
    overlays.remove(hudOverlayId);
    overlays.remove(zoneBannerOverlayId);
    if (!overlays.isActive(mainMenuOverlayId)) {
      overlays.add(mainMenuOverlayId);
    }
  }

  /// Activates a BinBin scooter from inventory (double-tap / Space / E / HUD button).
  void activateBinbin() {
    if (!gameState.isPlaying) {
      return;
    }
    if (_powerUps.activateBinbin()) {
      unawaited(_audio.play(SfxType.binbinOn));
      _player.setBinbinActive(true);
      _missions.recordBinbinUsed();
      _syncProgressionToState();
      _persistProgress();
    }
  }

  /// Pauses the run and opens the pause menu overlay.
  void pauseGame({bool playClickSfx = true}) {
    if (!gameState.isPlaying) {
      return;
    }
    if (playClickSfx) {
      unawaited(_audio.play(SfxType.uiClick));
    }
    gameState.pause();
    if (!overlays.isActive(pauseMenuOverlayId)) {
      overlays.add(pauseMenuOverlayId);
    }
  }

  /// Resumes a paused run and closes the pause menu overlay.
  void resumeGame() {
    if (!gameState.isPaused) {
      return;
    }
    unawaited(_audio.play(SfxType.uiClick));
    overlays.remove(pauseMenuOverlayId);
    gameState.resume();
  }

  /// Restarts directly into a fresh run (used by Tekrar Oyna and Play).
  void restartGame({bool playClickSfx = true}) {
    _debugVehicleShowcaseIndex = -1;
    if (playClickSfx) {
      unawaited(_audio.play(SfxType.uiClick));
    }
    _obstacles.clear();
    _collectibles.clear();
    _particles.reset();
    _renderer.resetScroll();
    _player.reset();
    _player.bindAnimations(
      assetRegistry,
      character: gameState.selectedCharacter,
    );
    _spawner.reset();
    _zoneManager.reset();
    _powerUps.resetRunTimers();
    _missions.onRunStart();
    _lastRecordedZoneId = _zoneManager.currentZone.id;
    _sideProps.seed(_zoneManager.currentZone);
    _ambientCrowd.seedInitial(_zoneManager.currentZone);
    gameState.resetRun(
      permanentMultiplier: _missions.permanentMultiplier,
      binbinInventory: _powerUps.binbinInventory,
      missions: _missions.activeMissions,
    );
    _persistProgress();
    overlays.remove(mainMenuOverlayId);
    overlays.remove(characterSelectOverlayId);
    overlays.remove(gameOverOverlayId);
    overlays.remove(pauseMenuOverlayId);
    if (!overlays.isActive(hudOverlayId)) {
      overlays.add(hudOverlayId);
    }
    if (!overlays.isActive(zoneBannerOverlayId)) {
      overlays.add(zoneBannerOverlayId);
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
      final wasGrounded = _player.isGrounded;
      _player.jump();
      if (wasGrounded) {
        unawaited(_audio.play(SfxType.jump));
      }
    }
  }

  void slide() {
    if (gameState.isPlaying) {
      _player.slide();
      unawaited(_audio.play(SfxType.slide));
    }
  }

  /// Interprets a completed or threshold-crossing swipe delta vector.
  void handleSwipeDelta(Offset delta) => _input.handleSwipeDelta(delta);

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) =>
      _input.handleKeyEvent(event);
}
