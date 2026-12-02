import 'dart:async';

import '../services/audio_system.dart';
import '../services/save_system.dart';
import '../systems/mission_system.dart';
import '../systems/power_up_manager.dart';
import 'game_state.dart';

/// Bridges long-lived progression (missions, multipliers, BinBin inventory,
/// sound and character settings) between the gameplay systems, the
/// observable [GameState], and disk via [SaveSystem].
///
/// Boundary:
/// - [GameState] is what the UI watches this frame; it never touches disk.
/// - [SaveSystem] only reads/writes [SaveData]; it knows nothing about the run.
/// - This service is the only place that copies data between them.
class ProgressionService {
  ProgressionService({
    required this._saveSystem,
    required this._missions,
    required this._powerUps,
    required this._audio,
    required this._gameState,
  });

  final SaveSystem _saveSystem;
  final MissionSystem _missions;
  final PowerUpManager _powerUps;
  final AudioSystem _audio;
  final GameState _gameState;

  /// Score multiplier in effect right now (missions x active power-ups).
  int get activeMultiplier =>
      _missions.permanentMultiplier * _powerUps.scoreMultiplier;

  /// Restores saved progress into the systems and [GameState].
  /// On any load failure, falls back to the systems' defaults.
  Future<void> load() async {
    try {
      final saved = await _saveSystem.load();
      _missions.restore(
        permanentMultiplier: saved.permanentMultiplier,
        savedMissions: saved.activeMissions,
      );
      _powerUps.setBinbinInventory(saved.binbinInventory);
      _powerUps.setUpgradeLevels(
        binbinLevel: saved.binbinUpgradeLevel,
        coffeeLevel: saved.coffeeUpgradeLevel,
      );
      _audio.setEnabled(saved.soundEnabled);
      _gameState.applyLoadedSave(
        walletLogos: saved.walletLogos,
        highScore: saved.highScore,
        permanentMultiplier: _missions.permanentMultiplier,
        binbinInventory: _powerUps.binbinInventory,
        selectedCharacterId: saved.selectedCharacterId,
        soundEnabled: saved.soundEnabled,
        missions: _missions.activeMissions,
        binbinUpgradeLevel: saved.binbinUpgradeLevel,
        coffeeUpgradeLevel: saved.coffeeUpgradeLevel,
        unlockedCharacterIds: saved.unlockedCharacterIds,
      );
    } catch (_) {
      syncToState();
    }
  }

  /// Writes current progress to disk without blocking the frame.
  void persist() {
    final data = SaveData(
      walletLogos: _gameState.walletLogos,
      highScore: _gameState.highScore,
      permanentMultiplier: _missions.permanentMultiplier,
      binbinInventory: _powerUps.binbinInventory,
      activeMissions: _missions.serializeMissions(),
      selectedCharacterId: _gameState.selectedCharacterId,
      soundEnabled: _gameState.soundEnabled,
      binbinUpgradeLevel: _gameState.binbinUpgradeLevel,
      coffeeUpgradeLevel: _gameState.coffeeUpgradeLevel,
      unlockedCharacterIds: _gameState.unlockedCharacterIds,
    );
    unawaited(_saveSystem.save(data));
  }

  /// Copies mission and power-up progress into [GameState] for the HUD.
  void syncToState() {
    _gameState.syncProgression(
      permanentMultiplier: _missions.permanentMultiplier,
      activeMultiplier: activeMultiplier,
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
}
