import 'dart:convert';
import 'dart:io';

import 'package:davutpasa_run/data/character_defs.dart';
import 'package:davutpasa_run/services/audio_system.dart';
import 'package:davutpasa_run/services/save_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('SaveSystem Phase 4 settings round-trip', () {
    test('persists selectedCharacterId and soundEnabled across save/load', () async {
      SharedPreferences.setMockInitialValues({});
      final saveSystem = SaveSystem();

      // Defaults on first launch.
      final initial = await saveSystem.load();
      expect(initial.selectedCharacterId, CharacterDefs.defaultId);
      expect(initial.soundEnabled, isTrue);

      const updated = SaveData(
        walletLogos: 42,
        highScore: 9500,
        permanentMultiplier: 2,
        binbinInventory: 3,
        activeMissions: [],
        selectedCharacterId: 'char_03',
        soundEnabled: false,
      );

      await saveSystem.save(updated);
      final loaded = await saveSystem.load();

      expect(loaded.selectedCharacterId, 'char_03');
      expect(loaded.soundEnabled, isFalse);
      expect(loaded.walletLogos, 42);
      expect(loaded.highScore, 9500);
    });
  });

  group('Character animations in assets/manifest.json', () {
    test('all 3 characters define run, jump, slide, hit, binbin animations and portrait in manifest', () {
      final manifestFile = File('assets/manifest.json');
      expect(manifestFile.existsSync(), isTrue);

      final decoded =
          jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
      final animations = decoded['animations'] as Map<String, dynamic>;
      final assets = (decoded['assets'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final assetKeys = assets.map((e) => e['key'] as String).toSet();

      for (final character in CharacterDefs.all) {
        expect(
          assetKeys.contains(character.portraitKey),
          isTrue,
          reason: 'Missing portrait key ${character.portraitKey}',
        );

        for (final animKey in character.allAnimationKeys) {
          expect(
            animations.containsKey(animKey),
            isTrue,
            reason: 'Missing animation $animKey in manifest.json',
          );
          final animEntry = animations[animKey] as Map<String, dynamic>;
          final frames = (animEntry['frames'] as List<dynamic>).cast<String>();
          expect(frames, isNotEmpty);
          for (final frameKey in frames) {
            expect(
              assetKeys.contains(frameKey),
              isTrue,
              reason: 'Missing frame $frameKey for animation $animKey',
            );
          }
        }
      }
    });
  });

  group('AudioSystem lifecycle & mute behavior', () {
    test('toggles mute and respects background pause/resume without crashing', () async {
      final audio = AudioSystem();
      expect(audio.isEnabled, isTrue);
      expect(audio.isBackgrounded, isFalse);

      expect(audio.toggleEnabled(), isFalse);
      expect(audio.isEnabled, isFalse);
      await audio.play(SfxType.collectLogo);

      audio.onAppPaused();
      expect(audio.isBackgrounded, isTrue);
      await audio.play(SfxType.jump);

      audio.onAppResumed();
      expect(audio.isBackgrounded, isFalse);
    });
  });
}
