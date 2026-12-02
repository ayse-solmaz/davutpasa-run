import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/character_defs.dart';
import '../shared/constants.dart';

/// Immutable snapshot of all locally persisted player progression and settings.
class SaveData {
  const SaveData({
    required this.walletLogos,
    required this.highScore,
    required this.permanentMultiplier,
    required this.binbinInventory,
    required this.activeMissions,
    this.selectedCharacterId = CharacterDefs.defaultId,
    this.soundEnabled = true,
    this.binbinUpgradeLevel = 1,
    this.coffeeUpgradeLevel = 1,
    this.unlockedCharacterIds = const {CharacterDefs.defaultId},
  });

  factory SaveData.initial() => const SaveData(
        walletLogos: 0,
        highScore: 0,
        permanentMultiplier: GameConstants.initialPermanentMultiplier,
        binbinInventory: GameConstants.binbinStartingInventory,
        activeMissions: [],
        selectedCharacterId: CharacterDefs.defaultId,
        soundEnabled: true,
        binbinUpgradeLevel: 1,
        coffeeUpgradeLevel: 1,
        unlockedCharacterIds: {CharacterDefs.defaultId},
      );

  final int walletLogos;
  final int highScore;
  final int permanentMultiplier;
  final int binbinInventory;
  final List<Map<String, dynamic>> activeMissions;
  final String selectedCharacterId;
  final bool soundEnabled;
  final int binbinUpgradeLevel;
  final int coffeeUpgradeLevel;
  final Set<String> unlockedCharacterIds;
}

/// Persists wallet, high score, permanent multiplier, active missions,
/// BinBin inventory, upgrade levels, unlocked characters, selected character,
/// and sound setting via [SharedPreferences].
class SaveSystem {
  SaveSystem({SharedPreferences? preferences}) {
    _preferences = preferences;
  }

  static const String _keyWalletLogos = 'davutpasa_wallet_logos';
  static const String _keyHighScore = 'davutpasa_high_score';
  static const String _keyPermanentMultiplier = 'davutpasa_permanent_multiplier';
  static const String _keyBinbinInventory = 'davutpasa_binbin_inventory';
  static const String _keyActiveMissions = 'davutpasa_active_missions';
  static const String _keySelectedCharacter = 'davutpasa_selected_character';
  static const String _keySoundEnabled = 'davutpasa_sound_enabled';
  static const String _keyBinbinUpgradeLevel = 'davutpasa_binbin_upgrade_level';
  static const String _keyCoffeeUpgradeLevel = 'davutpasa_coffee_upgrade_level';
  static const String _keyUnlockedCharacters = 'davutpasa_unlocked_characters';

  SharedPreferences? _preferences;

  Future<SharedPreferences> _getPrefs() async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  /// Loads saved progression data, returning defaults on first launch.
  Future<SaveData> load() async {
    final prefs = await _getPrefs();
    final walletLogos = prefs.getInt(_keyWalletLogos) ?? 0;
    final highScore = prefs.getInt(_keyHighScore) ?? 0;
    final permanentMultiplier = prefs.getInt(_keyPermanentMultiplier) ??
        GameConstants.initialPermanentMultiplier;
    final binbinInventory = prefs.getInt(_keyBinbinInventory) ??
        GameConstants.binbinStartingInventory;
    final selectedCharacterId =
        CharacterDefs.byId(prefs.getString(_keySelectedCharacter) ?? CharacterDefs.defaultId).id;
    final soundEnabled = prefs.getBool(_keySoundEnabled) ?? true;
    final binbinUpgradeLevel = (prefs.getInt(_keyBinbinUpgradeLevel) ?? 1)
        .clamp(1, GameConstants.shopMaxUpgradeLevel);
    final coffeeUpgradeLevel = (prefs.getInt(_keyCoffeeUpgradeLevel) ?? 1)
        .clamp(1, GameConstants.shopMaxUpgradeLevel);
    final savedUnlocked = prefs.getStringList(_keyUnlockedCharacters);
    final unlockedCharacterIds = <String>{
      CharacterDefs.defaultId,
      if (savedUnlocked != null)
        ...savedUnlocked.map((id) => CharacterDefs.byId(id).id)
      else
        selectedCharacterId,
    };
    final effectiveSelectedCharacter =
        unlockedCharacterIds.contains(selectedCharacterId)
            ? selectedCharacterId
            : CharacterDefs.defaultId;

    final rawMissions = prefs.getString(_keyActiveMissions);
    final missions = <Map<String, dynamic>>[];
    if (rawMissions != null && rawMissions.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawMissions);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map<String, dynamic>) {
              missions.add(item);
            }
          }
        }
      } catch (_) {
        // Corrupt mission JSON falls back cleanly to a fresh mission set.
      }
    }

    return SaveData(
      walletLogos: walletLogos < 0 ? 0 : walletLogos,
      highScore: highScore < 0 ? 0 : highScore,
      permanentMultiplier: permanentMultiplier < 1 ? 1 : permanentMultiplier,
      binbinInventory: binbinInventory < 0 ? 0 : binbinInventory,
      activeMissions: missions,
      selectedCharacterId: effectiveSelectedCharacter,
      soundEnabled: soundEnabled,
      binbinUpgradeLevel: binbinUpgradeLevel,
      coffeeUpgradeLevel: coffeeUpgradeLevel,
      unlockedCharacterIds: unlockedCharacterIds,
    );
  }

  /// Saves all progression and setting fields to [SharedPreferences].
  Future<void> save(SaveData data) async {
    final prefs = await _getPrefs();
    final unlocked = <String>{
      CharacterDefs.defaultId,
      ...data.unlockedCharacterIds,
      if (data.selectedCharacterId != CharacterDefs.defaultId)
        CharacterDefs.byId(data.selectedCharacterId).id,
    }.toList()
      ..sort();
    await Future.wait([
      prefs.setInt(_keyWalletLogos, data.walletLogos),
      prefs.setInt(_keyHighScore, data.highScore),
      prefs.setInt(_keyPermanentMultiplier, data.permanentMultiplier),
      prefs.setInt(_keyBinbinInventory, data.binbinInventory),
      prefs.setString(_keyActiveMissions, jsonEncode(data.activeMissions)),
      prefs.setString(_keySelectedCharacter, data.selectedCharacterId),
      prefs.setBool(_keySoundEnabled, data.soundEnabled),
      prefs.setInt(_keyBinbinUpgradeLevel, data.binbinUpgradeLevel),
      prefs.setInt(_keyCoffeeUpgradeLevel, data.coffeeUpgradeLevel),
      prefs.setStringList(_keyUnlockedCharacters, unlocked),
    ]);
  }
}
