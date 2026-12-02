import 'dart:async';

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../data/character_defs.dart';
import '../data/obstacle_defs.dart';
import '../data/zone_defs.dart';
import '../entities/collectible.dart';
import '../entities/lane_system.dart';
import '../entities/obstacle.dart';
import '../entities/player.dart';
import '../services/asset_registry.dart';
import '../services/audio_system.dart';
import '../services/save_system.dart';
import '../shared/constants.dart';
import '../shared/perspective_projector.dart';
import '../systems/ambient_crowd_system.dart';
import '../systems/chaser_system.dart';
import '../systems/collision_handler.dart';
import '../systems/difficulty_curve.dart';
import '../systems/mission_system.dart';
import '../systems/particle_system.dart';
import '../systems/power_up_manager.dart';
import '../systems/side_prop_system.dart';
import '../systems/spawner.dart';
import '../systems/walkable_surface.dart';
import '../systems/zone_manager.dart';
import 'game_state.dart';
import 'input/game_input.dart';
import 'progression_service.dart';
import 'render/world_renderer.dart';

part 'debug/game_debug.dart';

/// Core Flame game loop for Davutpasa Run.
///
/// This class only coordinates; the work lives in collaborators:
/// - `render/world_renderer.dart`  draws the world (road, sky, entities, fog)
/// - `input/game_input.dart`       maps keyboard/swipe to the commands below
/// - `debug/game_debug.dart`       debug-only shortcuts (part of this library)
/// - `progression_service.dart`    save <-> GameState progression bridge
/// - `../systems/*`                gameplay rules: spawning, collisions, zones, missions, power-ups
/// - `../services/*`               platform IO: asset loading, saving, audio
class DavutpasaRunGame extends FlameGame with KeyboardEvents {
  DavutpasaRunGame({
    SaveSystem? saveSystem,
    AudioSystem? audioSystem,
  }) : _audio = audioSystem ?? AudioSystem() {
    _progression = ProgressionService(
      saveSystem: saveSystem ?? SaveSystem(),
      missions: _missions,
      powerUps: _powerUps,
      audio: _audio,
      gameState: gameState,
    );
    _laneSystem = LaneSystem();
    _player = PlayerEntity(laneSystem: _laneSystem);
    _collisionHandler = CollisionHandler(
      onDirectHitCallback: _handleFatalCollision,
      onShieldAbsorbCallback: _handleShieldAbsorb,
      onCollectiblePickupCallback: _handleCollectiblePickup,
      onObstacleJumpOverCallback: _handleObstacleJumpOver,
      onObstacleDuckUnderCallback: _handleObstacleDuckUnder,
      onStumbleCallback: _handleStumble,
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
  static const String shopOverlayId = 'shop';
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
  final ChaserSystem _chaser = ChaserSystem();
  final AudioSystem _audio;

  late final ProgressionService _progression;
  late final LaneSystem _laneSystem;
  late final PlayerEntity _player;
  late final CollisionHandler _collisionHandler;
  late final WorldRenderer _renderer;
  late final GameInputHandler _input;

  final List<ObstacleEntity> _obstacles = [];
  final List<CollectibleEntity> _collectibles = [];
  ZoneId _lastRecordedZoneId = ZoneDefs.orderedZones.first.id;
  int _lastRecordedLoopCount = 0;
  int _lastRecordedDistanceMeters = 0;
  double _busRoofDistanceRemainder = 0.0;
  int _debugVehicleShowcaseIndex = -1;

  AudioSystem get audioSystem => _audio;

  @visibleForTesting
  ChaserSystem get chaser => _chaser;

  @visibleForTesting
  CollisionHandler get collisionHandler => _collisionHandler;

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    projector.updateViewport(Size(size.x, size.y));
    _sideProps.setViewportWidthInLanes(
      projector.viewportWidthInLanes,
      zone: _zoneManager.currentZone,
    );
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    projector.updateViewport(Size(size.x, size.y));
    await assetRegistry.loadFromManifest();
    await _progression.load();
    _player.bindAnimations(
      assetRegistry,
      character: gameState.selectedCharacter,
    );
    unawaited(_audio.initialize());
    _sideProps.seed(
      _zoneManager.currentZone,
      viewportWidthInLanes: projector.viewportWidthInLanes,
    );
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
      _chaser.update(
        clampedDt,
        playerLane: _player.lane,
        stumbleRecoveryRemaining: 0.0,
      );
      _renderer.updateEffects(clampedDt, isCoffeeActive: false);
      _particles.update(clampedDt);
      return;
    }

    if (gameState.isResumingCountdown) {
      gameState.tickResumeCountdown(clampedDt);
      return;
    }

    _powerUps.update(clampedDt);
    _collisionHandler.update(clampedDt);
    gameState.syncStumbleRecovery(_collisionHandler.stumbleRecoveryRemaining);
    _chaser.update(
      clampedDt,
      playerLane: _player.lane,
      stumbleRecoveryRemaining: _collisionHandler.stumbleRecoveryRemaining,
    );
    _player.setBinbinActive(_powerUps.isBinbinActive);
    _renderer.updateEffects(
      clampedDt,
      isCoffeeActive: _powerUps.isCoffeeActive,
    );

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
      _flushMissionToasts();
      if (leveledUp) {
        _progression.persist();
      }
    }

    gameState.advance(
      deltaDistance: deltaDistance,
      dt: clampedDt,
      currentSpeed: currentSpeed,
      activeMultiplier: _progression.activeMultiplier,
      zoneName: activeZone.name,
      zoneSubtitle: activeZone.subtitle,
      zoneAccent: activeZone.palette.accent,
      loopCount: _zoneManager.loopCount,
      bannerTitle: _zoneManager.bannerTitle,
      bannerSubtitle: _zoneManager.bannerSubtitle,
      bannerOpacity: _zoneManager.bannerOpacity,
    );

    // Advance distance, loop, score, and bus-roof missions.
    var missionLeveledUp = false;
    final currentMeters = gameState.distanceMeters;
    if (currentMeters > _lastRecordedDistanceMeters) {
      missionLeveledUp = _missions.recordDistanceTravelled(
            currentMeters - _lastRecordedDistanceMeters,
          ) ||
          missionLeveledUp;
      _lastRecordedDistanceMeters = currentMeters;
    }
    if (_zoneManager.loopCount > _lastRecordedLoopCount) {
      _lastRecordedLoopCount = _zoneManager.loopCount;
      missionLeveledUp =
          _missions.recordLoopReached(_zoneManager.loopCount) ||
              missionLeveledUp;
    }
    missionLeveledUp =
        _missions.recordRunScore(gameState.score) || missionLeveledUp;
    if (_player.surfaceHeight > 0.0 && _player.isGrounded) {
      _busRoofDistanceRemainder += deltaDistance;
      final wholeRoofMeters = _busRoofDistanceRemainder.floor();
      if (wholeRoofMeters > 0) {
        _busRoofDistanceRemainder -= wholeRoofMeters;
        missionLeveledUp =
            _missions.recordBusRoofDistance(wholeRoofMeters) ||
                missionLeveledUp;
      }
    }
    _flushMissionToasts();
    if (missionLeveledUp) {
      _progression.persist();
    }
    _progression.syncToState();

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

    final surface = WalkableSurface.sampleAt(
      lane: _player.lane,
      z: _player.z,
      obstacles: _obstacles,
    );
    _player.applySurface(surface.height, isRamp: surface.isRamp);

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
      baseHeight: _player.surfaceHeight,
    );
    _particles.update(dt);
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    _renderer.render(
      canvas,
      player: _player,
      sideProps: _sideProps.props,
      collectibles: _collectibles,
      obstacles: _obstacles,
      ambientCrowd: _ambientCrowd,
      particles: _particles,
      chaser: _chaser,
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
    _flushMissionToasts();
    _progression.syncToState();
    _progression.persist();
  }

  void _handleObstacleJumpOver(ObstacleEntity obstacle) {
    _missions.recordObstacleJumpedOver();
    _flushMissionToasts();
    _progression.syncToState();
    _progression.persist();
  }

  void _handleObstacleDuckUnder(ObstacleEntity obstacle) {
    _missions.recordDuckUnderBeam();
    _flushMissionToasts();
    _progression.syncToState();
    _progression.persist();
  }

  void _handleStumble(ObstacleEntity obstacle) {
    unawaited(_audio.play(SfxType.hit));
    _renderer.triggerScreenShake(
      intensity: GameConstants.stumbleShakeIntensity,
      duration: GameConstants.stumbleShakeDuration,
    );
    _particles.emitImpactSparks(
      lane: _player.lane,
      z: _player.z,
      jumpHeight: _player.jumpHeight,
      primaryColor: const Color(0xFFF97316),
      secondaryColor: const Color(0xFFFEF08A),
      count: 10,
    );
    gameState.triggerStumbleWarning(
      recoverySeconds: _collisionHandler.stumbleRecoveryRemaining,
    );
    _chaser.startChase(playerLane: _player.lane);
  }

  void _flushMissionToasts() {
    final completed = _missions.consumeCompletedTitles();
    if (completed.isNotEmpty) {
      gameState.showMissionToast(completed.last);
    }
  }

  void _handleShieldAbsorb(ObstacleEntity obstacle) {
    unawaited(_audio.play(SfxType.binbinBreak));
    _renderer.triggerScreenShake(
      intensity: GameConstants.shieldBreakShakeIntensity,
      duration: GameConstants.shieldBreakShakeDuration,
    );
    _particles.emitImpactSparks(
      lane: _player.lane,
      z: _player.z,
      jumpHeight: _player.jumpHeight,
      primaryColor: const Color(0xFF10B981),
      secondaryColor: const Color(0xFFA7F3D0),
      count: 18,
    );
    _player.setBinbinActive(false);
    _progression.syncToState();
  }

  void _handleFatalCollision(ObstacleEntity obstacle) {
    unawaited(_audio.play(SfxType.hit));
    _renderer.triggerScreenShake(
      intensity: GameConstants.hitShakeIntensity,
      duration: GameConstants.hitShakeDuration,
    );
    _particles.emitImpactSparks(
      lane: _player.lane,
      z: _player.z,
      jumpHeight: _player.jumpHeight,
      primaryColor: const Color(0xFFEF4444),
      secondaryColor: const Color(0xFFFDE047),
      count: 20,
    );
    _player.triggerHit();
    final caughtByDog = _chaser.isChasing;
    if (caughtByDog) {
      _chaser.catchPlayer(playerLane: _player.lane);
    }
    gameState.triggerGameOver(
      hitObstacleLabel: obstacle.def.label,
      caughtByDog: caughtByDog,
    );
    _progression.syncToState();
    _progression.persist();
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

  /// Opens the Campus Shop screen from the Main Menu.
  void openShop() {
    unawaited(_audio.play(SfxType.uiClick));
    overlays.remove(mainMenuOverlayId);
    if (!overlays.isActive(shopOverlayId)) {
      overlays.add(shopOverlayId);
    }
  }

  /// Closes the Campus Shop and returns to the Main Menu.
  void closeShop() {
    unawaited(_audio.play(SfxType.uiClick));
    overlays.remove(shopOverlayId);
    if (!overlays.isActive(mainMenuOverlayId)) {
      overlays.add(mainMenuOverlayId);
    }
  }

  /// Purchases +1 BinBin stock from the Campus Shop using Club Logos.
  bool buyBinbinStock() {
    if (!gameState.spendWalletLogos(GameConstants.shopBinbinStockPrice)) {
      return false;
    }
    unawaited(_audio.play(SfxType.uiClick));
    _powerUps.addBinbinToInventory(1);
    _progression.syncToState();
    _progression.persist();
    return true;
  }

  /// Permanently upgrades BinBin shield duration (Level 1 -> 5).
  bool upgradeBinbinDuration() {
    final current = gameState.binbinUpgradeLevel;
    if (current >= GameConstants.shopMaxUpgradeLevel) {
      return false;
    }
    final price = gameState.upgradePriceForLevel(current);
    if (!gameState.spendWalletLogos(price)) {
      return false;
    }
    unawaited(_audio.play(SfxType.uiClick));
    final nextLevel = current + 1;
    gameState.setUpgradeLevels(binbinLevel: nextLevel);
    _powerUps.setUpgradeLevels(
      binbinLevel: nextLevel,
      coffeeLevel: gameState.coffeeUpgradeLevel,
    );
    _progression.syncToState();
    _progression.persist();
    return true;
  }

  /// Permanently upgrades 21co Coffee duration (Level 1 -> 5).
  bool upgradeCoffeeDuration() {
    final current = gameState.coffeeUpgradeLevel;
    if (current >= GameConstants.shopMaxUpgradeLevel) {
      return false;
    }
    final price = gameState.upgradePriceForLevel(current);
    if (!gameState.spendWalletLogos(price)) {
      return false;
    }
    unawaited(_audio.play(SfxType.uiClick));
    final nextLevel = current + 1;
    gameState.setUpgradeLevels(coffeeLevel: nextLevel);
    _powerUps.setUpgradeLevels(
      binbinLevel: gameState.binbinUpgradeLevel,
      coffeeLevel: nextLevel,
    );
    _progression.syncToState();
    _progression.persist();
    return true;
  }

  /// Unlocks a locked character (`char_02` / `char_03`) using Club Logos.
  bool unlockCharacter(String characterId) {
    final character = CharacterDefs.byId(characterId);
    if (gameState.isCharacterUnlocked(character.id)) {
      return false;
    }
    if (!gameState.spendWalletLogos(character.unlockCost)) {
      return false;
    }
    unawaited(_audio.play(SfxType.uiClick));
    gameState.unlockCharacter(character.id);
    _progression.persist();
    return true;
  }

  /// Selects an unlocked character (`char_01..03`), rebinds animations, and persists.
  void selectCharacter(String characterId) {
    final character = CharacterDefs.byId(characterId);
    if (!gameState.isCharacterUnlocked(character.id)) {
      return;
    }
    unawaited(_audio.play(SfxType.uiClick));
    gameState.setSelectedCharacter(character.id);
    _player.bindAnimations(assetRegistry, character: character);
    _progression.persist();
  }

  /// Toggles SFX on/off and persists the setting.
  void toggleSound() {
    final enabled = _audio.toggleEnabled();
    gameState.setSoundEnabled(enabled);
    if (enabled) {
      unawaited(_audio.play(SfxType.uiClick));
    }
    _progression.persist();
  }

  /// Clears the road and puts every run system back at the start of the first
  /// zone. Shared by [restartGame] and [returnToMainMenu] so the two can't
  /// drift apart; progression (missions, wallet, inventory) is not touched.
  void _resetWorld() {
    _debugVehicleShowcaseIndex = -1;
    _obstacles.clear();
    _collectibles.clear();
    _particles.reset();
    _renderer.resetScroll();
    _player.reset();
    _spawner.reset();
    _zoneManager.reset();
    _powerUps.resetRunTimers();
    _collisionHandler.reset();
    _chaser.reset();
    _lastRecordedZoneId = _zoneManager.currentZone.id;
    _lastRecordedLoopCount = 0;
    _lastRecordedDistanceMeters = 0;
    _busRoofDistanceRemainder = 0.0;
    _sideProps.seed(
      _zoneManager.currentZone,
      viewportWidthInLanes: projector.viewportWidthInLanes,
    );
    _ambientCrowd.seedInitial(_zoneManager.currentZone);
  }

  /// Returns to the Main Menu from Pause or Game Over.
  void returnToMainMenu() {
    unawaited(_audio.play(SfxType.uiClick));
    _resetWorld();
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
    if (!gameState.isPlaying || gameState.isResumingCountdown) {
      return;
    }
    if (_powerUps.activateBinbin()) {
      unawaited(_audio.play(SfxType.binbinOn));
      _player.setBinbinActive(true);
      _missions.recordBinbinUsed();
      _flushMissionToasts();
      _progression.syncToState();
      _progression.persist();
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

  /// Resumes a paused run with a quick 3-2-1 countdown and closes the pause overlay.
  void resumeGame() {
    if (!gameState.isPaused) {
      return;
    }
    unawaited(_audio.play(SfxType.uiClick));
    overlays.remove(pauseMenuOverlayId);
    gameState.startResumeCountdown();
  }

  /// Restarts directly into a fresh run (used by Tekrar Oyna and Play).
  void restartGame({bool playClickSfx = true}) {
    if (playClickSfx) {
      unawaited(_audio.play(SfxType.uiClick));
    }
    _resetWorld();
    _chaser.startIntro(playerLane: _player.lane);
    _player.bindAnimations(
      assetRegistry,
      character: gameState.selectedCharacter,
    );
    _missions.onRunStart();
    gameState.resetRun(
      permanentMultiplier: _missions.permanentMultiplier,
      binbinInventory: _powerUps.binbinInventory,
      missions: _missions.activeMissions,
    );
    _progression.persist();
    overlays.remove(mainMenuOverlayId);
    overlays.remove(characterSelectOverlayId);
    overlays.remove(shopOverlayId);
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
    if (gameState.isPlaying && !gameState.isResumingCountdown) {
      _player.moveLeft();
    }
  }

  void moveRight() {
    if (gameState.isPlaying && !gameState.isResumingCountdown) {
      _player.moveRight();
    }
  }

  void jump() {
    if (gameState.isPlaying && !gameState.isResumingCountdown) {
      final wasGrounded = _player.isGrounded;
      _player.jump();
      if (wasGrounded) {
        unawaited(_audio.play(SfxType.jump));
      }
    }
  }

  void slide() {
    if (gameState.isPlaying && !gameState.isResumingCountdown) {
      _player.slide();
      unawaited(_audio.play(SfxType.slide));
    }
  }

  /// Applies a swipe of [delta] from where the finger landed; [released] is
  /// true when the finger has just lifted. Returns true when it was used.
  bool handleSwipeDelta(Offset delta, {bool released = false}) =>
      _input.handleSwipeDelta(delta, released: released);

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) =>
      _input.handleKeyEvent(event);
}
