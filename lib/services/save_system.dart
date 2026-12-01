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
  });

  factory SaveData.initial() => const SaveData(
        walletLogos: 0,
        highScore: 0,
        permanentMultiplier: GameConstants.initialPermanentMultiplier,
        binbinInventory: GameConstants.binbinStartingInventory,
        activeMissions: [],
        selectedCharacterId: CharacterDefs.defaultId,
        soundEnabled: true,
      );

  final int walletLogos;
  final int highScore;
  final int permanentMultiplier;
  final int binbinInventory;
  final List<Map<String, dynamic>> activeMissions;
  final String selectedCharacterId;
  final bool soundEnabled;
}

/// Persists wallet, high score, permanent multiplier, active missions,
/// BinBin inventory, selected character, and sound setting via [SharedPreferences].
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
      selectedCharacterId: selectedCharacterId,
      soundEnabled: soundEnabled,
    );
  }

  /// Saves all progression and setting fields to [SharedPreferences].
  Future<void> save(SaveData data) async {
    final prefs = await _getPrefs();
    await Future.wait([
      prefs.setInt(_keyWalletLogos, data.walletLogos),
      prefs.setInt(_keyHighScore, data.highScore),
      prefs.setInt(_keyPermanentMultiplier, data.permanentMultiplier),
      prefs.setInt(_keyBinbinInventory, data.binbinInventory),
      prefs.setString(_keyActiveMissions, jsonEncode(data.activeMissions)),
      prefs.setString(_keySelectedCharacter, data.selectedCharacterId),
      prefs.setBool(_keySoundEnabled, data.soundEnabled),
    ]);
  }
}
