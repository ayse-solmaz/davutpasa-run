import 'package:flutter/material.dart';

import '../data/character_defs.dart';
import '../data/zone_defs.dart';
import '../shared/constants.dart';
import '../systems/mission_system.dart';

/// Current lifecycle phase of the application / active run.
enum GamePhase {
  menu,
  playing,
  paused,
  gameOver,
}

/// Observable runtime state for the active run, menus, and HUD/overlays.
class GameState extends ChangeNotifier {
  GamePhase _phase = GamePhase.menu;
  double _distance = 0.0;
  double _accumulatedScore = 0.0;
  double _speed = GameConstants.baseSpeed;
  String? _lastHitObstacleLabel;
  bool _wasCaughtByDog = false;

  int _runLogos = 0;
  int _walletLogos = 0;
  int _highScore = 0;
  int _permanentMultiplier = GameConstants.initialPermanentMultiplier;
  int _activeMultiplier = GameConstants.initialPermanentMultiplier;
  int _multiplierGainedThisRun = 0;

  String _selectedCharacterId = CharacterDefs.defaultId;
  bool _soundEnabled = true;

  int _binbinUpgradeLevel = 1;
  int _coffeeUpgradeLevel = 1;
  final Set<String> _unlockedCharacterIds = {CharacterDefs.defaultId};

  double _stumbleWarningRemaining = 0.0;
  double _stumbleRecoveryRemaining = 0.0;

  int _binbinInventory = GameConstants.binbinStartingInventory;
  bool _isBinbinActive = false;
  double _binbinProgress = 0.0;
  double _binbinRemaining = 0.0;
  bool _isCoffeeActive = false;
  double _coffeeProgress = 0.0;
  double _coffeeRemaining = 0.0;

  double _startMissionsRemaining = GameConstants.startMissionPanelDuration;
  List<MissionProgress> _activeMissions = const [];

  String? _missionToastSubtitle;
  double _missionToastRemaining = 0.0;
  double _resumeCountdownRemaining = 0.0;

  String _currentZoneName = ZoneDefs.orderedZones.first.name;
  String _currentZoneSubtitle = ZoneDefs.orderedZones.first.subtitle;
  Color _currentZoneAccent = ZoneDefs.orderedZones.first.palette.accent;
  int _loopCount = 0;

  String _bannerTitle = ZoneDefs.orderedZones.first.name;
  String _bannerSubtitle = ZoneDefs.orderedZones.first.subtitle;
  double _bannerOpacity = 0.0;

  GamePhase get phase => _phase;
  bool get isInMenu => _phase == GamePhase.menu;
  bool get isPlaying => _phase == GamePhase.playing;
  bool get isPaused => _phase == GamePhase.paused;
  bool get isGameOver => _phase == GamePhase.gameOver;

  double get distance => _distance;
  int get distanceMeters => _distance.floor();
  int get score => _accumulatedScore.floor();
  double get speed => _speed;
  String? get lastHitObstacleLabel => _lastHitObstacleLabel;

  /// True when the run ended inside the stumble window, i.e. the campus dog
  /// caught the player.
  bool get wasCaughtByDog => _wasCaughtByDog;

  int get runLogos => _runLogos;
  int get walletLogos => _walletLogos;
  int get highScore => _highScore;
  int get permanentMultiplier => _permanentMultiplier;
  int get activeMultiplier => _activeMultiplier;
  int get multiplierGainedThisRun => _multiplierGainedThisRun;

  String get selectedCharacterId => _selectedCharacterId;
  CharacterDef get selectedCharacter => CharacterDefs.byId(_selectedCharacterId);
  bool get soundEnabled => _soundEnabled;

  int get binbinUpgradeLevel => _binbinUpgradeLevel;
  int get coffeeUpgradeLevel => _coffeeUpgradeLevel;
  Set<String> get unlockedCharacterIds => Set.unmodifiable(_unlockedCharacterIds);

  bool isCharacterUnlocked(String characterId) =>
      CharacterDefs.byId(characterId).isFree ||
      _unlockedCharacterIds.contains(characterId);

  int upgradePriceForLevel(int currentLevel) =>
      GameConstants.shopUpgradeBasePrice +
      (currentLevel - 1) * GameConstants.shopUpgradePriceStep;

  double get binbinEffectiveDuration =>
      GameConstants.binbinDurationSeconds +
      (_binbinUpgradeLevel - 1) * GameConstants.binbinUpgradeSecondsPerLevel;

  double get coffeeEffectiveDuration =>
      GameConstants.coffeeDurationSeconds +
      (_coffeeUpgradeLevel - 1) * GameConstants.coffeeUpgradeSecondsPerLevel;

  bool get isStumbleWarningVisible =>
      _stumbleWarningRemaining > 0.0 && isPlaying;
  double get stumbleWarningOpacity => (_stumbleWarningRemaining /
          GameConstants.stumbleWarningFlashSeconds)
      .clamp(0.0, 1.0);
  bool get isStumbleActive => _stumbleRecoveryRemaining > 0.0 && isPlaying;

  int get binbinInventory => _binbinInventory;
  bool get isBinbinActive => _isBinbinActive;
  double get binbinProgress => _binbinProgress;
  double get binbinRemaining => _binbinRemaining;
  bool get isCoffeeActive => _isCoffeeActive;
  double get coffeeProgress => _coffeeProgress;
  double get coffeeRemaining => _coffeeRemaining;

  bool get showStartMissions => _startMissionsRemaining > 0.0 && isPlaying;
  List<MissionProgress> get activeMissions => _activeMissions;

  bool get isMissionToastVisible => _missionToastRemaining > 0.0 && isPlaying;
  String get missionToastSubtitle => _missionToastSubtitle ?? '';

  bool get isResumingCountdown => _resumeCountdownRemaining > 0.0 && isPlaying;
  int get resumeCountdownStep => (_resumeCountdownRemaining /
          GameConstants.resumeCountdownStepDuration)
      .ceil()
      .clamp(1, 3);

  String get currentZoneName => _currentZoneName;
  String get currentZoneSubtitle => _currentZoneSubtitle;
  Color get currentZoneAccent => _currentZoneAccent;
  int get loopCount => _loopCount;

  String get bannerTitle => _bannerTitle;
  String get bannerSubtitle => _bannerSubtitle;
  double get bannerOpacity => _bannerOpacity;
  bool get isBannerVisible => _bannerOpacity > 0.0;

  /// Applies persisted save values on startup.
  void applyLoadedSave({
    required int walletLogos,
    required int highScore,
    required int permanentMultiplier,
    required int binbinInventory,
    required String selectedCharacterId,
    required bool soundEnabled,
    required List<MissionProgress> missions,
    int binbinUpgradeLevel = 1,
    int coffeeUpgradeLevel = 1,
    Set<String> unlockedCharacterIds = const {CharacterDefs.defaultId},
  }) {
    _walletLogos = walletLogos;
    _highScore = highScore;
    _permanentMultiplier = permanentMultiplier;
    _activeMultiplier = permanentMultiplier;
    _binbinInventory = binbinInventory;
    _binbinUpgradeLevel =
        binbinUpgradeLevel.clamp(1, GameConstants.shopMaxUpgradeLevel);
    _coffeeUpgradeLevel =
        coffeeUpgradeLevel.clamp(1, GameConstants.shopMaxUpgradeLevel);
    _unlockedCharacterIds
      ..clear()
      ..add(CharacterDefs.defaultId)
      ..addAll(unlockedCharacterIds);
    final resolvedChar = CharacterDefs.byId(selectedCharacterId).id;
    _selectedCharacterId = isCharacterUnlocked(resolvedChar)
        ? resolvedChar
        : CharacterDefs.defaultId;
    _soundEnabled = soundEnabled;
    _activeMissions = List<MissionProgress>.of(missions);
    notifyListeners();
  }

  /// Spends [amount] Club Logos from the persistent wallet if sufficient.
  bool spendWalletLogos(int amount) {
    if (amount <= 0 || _walletLogos < amount) {
      return false;
    }
    _walletLogos -= amount;
    notifyListeners();
    return true;
  }

  /// Sets the permanent BinBin and 21co Coffee upgrade levels (1..5).
  void setUpgradeLevels({
    int? binbinLevel,
    int? coffeeLevel,
  }) {
    if (binbinLevel != null) {
      _binbinUpgradeLevel =
          binbinLevel.clamp(1, GameConstants.shopMaxUpgradeLevel);
    }
    if (coffeeLevel != null) {
      _coffeeUpgradeLevel =
          coffeeLevel.clamp(1, GameConstants.shopMaxUpgradeLevel);
    }
    notifyListeners();
  }

  /// Unlocks [characterId] permanently.
  void unlockCharacter(String characterId) {
    _unlockedCharacterIds.add(CharacterDefs.byId(characterId).id);
    notifyListeners();
  }

  /// Triggers the red stumble warning border & recovery window.
  void triggerStumbleWarning({required double recoverySeconds}) {
    _stumbleWarningRemaining = GameConstants.stumbleWarningFlashSeconds;
    _stumbleRecoveryRemaining = recoverySeconds;
    notifyListeners();
  }

  /// Syncs the remaining stumble recovery window from [CollisionHandler].
  void syncStumbleRecovery(double remainingSeconds) {
    _stumbleRecoveryRemaining = remainingSeconds < 0.0 ? 0.0 : remainingSeconds;
  }

  /// Updates the active selected character id.
  void setSelectedCharacter(String characterId) {
    _selectedCharacterId = CharacterDefs.byId(characterId).id;
    notifyListeners();
  }

  /// Updates the sound enabled toggle state.
  void setSoundEnabled(bool enabled) {
    _soundEnabled = enabled;
    notifyListeners();
  }

  /// Adds bonus score (e.g. from collecting Club Logos) multiplied by active multiplier.
  void addBonusScore(int basePoints) {
    if (!isPlaying || basePoints <= 0) {
      return;
    }
    _accumulatedScore += basePoints * _activeMultiplier;
    if (score > _highScore) {
      _highScore = score;
    }
    notifyListeners();
  }

  /// Records a collected club logo in both session counter and persistent wallet.
  void recordLogoPickup() {
    _runLogos += 1;
    _walletLogos += 1;
    addBonusScore(GameConstants.clubLogoBaseScore);
  }

  /// Syncs mission, multiplier, and power-up HUD snapshot.
  void syncProgression({
    required int permanentMultiplier,
    required int activeMultiplier,
    required int multiplierGainedThisRun,
    required int binbinInventory,
    required bool isBinbinActive,
    required double binbinProgress,
    required double binbinRemaining,
    required bool isCoffeeActive,
    required double coffeeProgress,
    required double coffeeRemaining,
    required List<MissionProgress> missions,
  }) {
    _permanentMultiplier = permanentMultiplier;
    _activeMultiplier = activeMultiplier;
    _multiplierGainedThisRun = multiplierGainedThisRun;
    _binbinInventory = binbinInventory;
    _isBinbinActive = isBinbinActive;
    _binbinProgress = binbinProgress;
    _binbinRemaining = binbinRemaining;
    _isCoffeeActive = isCoffeeActive;
    _coffeeProgress = coffeeProgress;
    _coffeeRemaining = coffeeRemaining;
    _activeMissions = List<MissionProgress>.of(missions);
    notifyListeners();
  }

  /// Advances distance, weighted score, speed, and zone HUD/banner snapshot.
  void advance({
    required double deltaDistance,
    required double dt,
    required double currentSpeed,
    required int activeMultiplier,
    required String zoneName,
    required String zoneSubtitle,
    required Color zoneAccent,
    required int loopCount,
    required String bannerTitle,
    required String bannerSubtitle,
    required double bannerOpacity,
  }) {
    if (!isPlaying) {
      return;
    }
    _distance += deltaDistance;
    _activeMultiplier = activeMultiplier;
    _accumulatedScore +=
        deltaDistance * GameConstants.scorePerMeter * _activeMultiplier;
    if (score > _highScore) {
      _highScore = score;
    }
    _speed = currentSpeed;
    _currentZoneName = zoneName;
    _currentZoneSubtitle = zoneSubtitle;
    _currentZoneAccent = zoneAccent;
    _loopCount = loopCount;
    _bannerTitle = bannerTitle;
    _bannerSubtitle = bannerSubtitle;
    _bannerOpacity = bannerOpacity;
    if (_startMissionsRemaining > 0.0) {
      _startMissionsRemaining = (_startMissionsRemaining - dt).clamp(
        0.0,
        GameConstants.startMissionPanelDuration,
      );
    }
    if (_missionToastRemaining > 0.0) {
      _missionToastRemaining = (_missionToastRemaining - dt).clamp(
        0.0,
        GameConstants.missionToastDuration,
      );
      if (_missionToastRemaining <= 0.0) {
        _missionToastSubtitle = null;
      }
    }
    if (_stumbleWarningRemaining > 0.0) {
      _stumbleWarningRemaining = (_stumbleWarningRemaining - dt).clamp(
        0.0,
        GameConstants.stumbleWarningFlashSeconds,
      );
    }
    notifyListeners();
  }

  /// Displays a temporary top toast when a mission completes mid-run.
  void showMissionToast(String missionTitle) {
    _missionToastSubtitle = missionTitle;
    _missionToastRemaining = GameConstants.missionToastDuration;
    notifyListeners();
  }

  /// Transitions from paused back to playing with a quick 3-2-1 countdown.
  void startResumeCountdown() {
    if (!isPaused) {
      return;
    }
    _phase = GamePhase.playing;
    _resumeCountdownRemaining = GameConstants.resumeCountdownDuration;
    notifyListeners();
  }

  /// Advances the 3-2-1 resume countdown timer.
  void tickResumeCountdown(double dt) {
    if (_resumeCountdownRemaining <= 0.0) {
      return;
    }
    _resumeCountdownRemaining = (_resumeCountdownRemaining - dt).clamp(
      0.0,
      GameConstants.resumeCountdownDuration,
    );
    notifyListeners();
  }

  /// Transitions back to the main menu.
  void enterMenu() {
    _phase = GamePhase.menu;
    _bannerOpacity = 0.0;
    _startMissionsRemaining = 0.0;
    _missionToastRemaining = 0.0;
    _missionToastSubtitle = null;
    _resumeCountdownRemaining = 0.0;
    notifyListeners();
  }

  /// Pauses an active run.
  void pause() {
    if (!isPlaying) {
      return;
    }
    _phase = GamePhase.paused;
    notifyListeners();
  }

  /// Resumes a paused run.
  void resume() {
    if (!isPaused) {
      return;
    }
    _phase = GamePhase.playing;
    notifyListeners();
  }

  /// Transitions the run into the game over state.
  void triggerGameOver({String? hitObstacleLabel, bool caughtByDog = false}) {
    if (isGameOver) {
      return;
    }
    _phase = GamePhase.gameOver;
    _lastHitObstacleLabel = hitObstacleLabel;
    _wasCaughtByDog = caughtByDog;
    _bannerOpacity = 0.0;
    _startMissionsRemaining = 0.0;
    _missionToastRemaining = 0.0;
    _missionToastSubtitle = null;
    _resumeCountdownRemaining = 0.0;
    if (score > _highScore) {
      _highScore = score;
    }
    notifyListeners();
  }

  /// Resets run-scoped metrics and enters [GamePhase.playing].
  void resetRun({
    required int permanentMultiplier,
    required int binbinInventory,
    required List<MissionProgress> missions,
  }) {
    _phase = GamePhase.playing;
    _distance = 0.0;
    _accumulatedScore = 0.0;
    _speed = GameConstants.baseSpeed;
    _lastHitObstacleLabel = null;
    _wasCaughtByDog = false;
    _runLogos = 0;
    _permanentMultiplier = permanentMultiplier;
    _activeMultiplier = permanentMultiplier;
    _multiplierGainedThisRun = 0;
    _binbinInventory = binbinInventory;
    _isBinbinActive = false;
    _binbinProgress = 0.0;
    _binbinRemaining = 0.0;
    _isCoffeeActive = false;
    _coffeeProgress = 0.0;
    _coffeeRemaining = 0.0;
    _startMissionsRemaining = GameConstants.startMissionPanelDuration;
    _missionToastRemaining = 0.0;
    _missionToastSubtitle = null;
    _resumeCountdownRemaining = 0.0;
    _stumbleWarningRemaining = 0.0;
    _stumbleRecoveryRemaining = 0.0;
    _activeMissions = List<MissionProgress>.of(missions);

    final startZone = ZoneDefs.orderedZones.first;
    _currentZoneName = startZone.name;
    _currentZoneSubtitle = startZone.subtitle;
    _currentZoneAccent = startZone.palette.accent;
    _loopCount = 0;
    _bannerTitle = startZone.name;
    _bannerSubtitle = startZone.subtitle;
    _bannerOpacity = 1.0;
    notifyListeners();
  }
}
