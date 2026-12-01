import 'dart:math' as math;

import 'package:davutpasa_run/core/game.dart';
import 'package:davutpasa_run/data/character_defs.dart';
import 'package:davutpasa_run/data/mission_pool.dart';
import 'package:davutpasa_run/data/obstacle_defs.dart';
import 'package:davutpasa_run/data/zone_defs.dart';
import 'package:davutpasa_run/entities/obstacle.dart';
import 'package:davutpasa_run/services/audio_system.dart';
import 'package:davutpasa_run/services/save_system.dart';
import 'package:davutpasa_run/shared/constants.dart';
import 'package:davutpasa_run/systems/collision_handler.dart';
import 'package:davutpasa_run/systems/mission_system.dart';
import 'package:davutpasa_run/systems/power_up_manager.dart';
import 'package:davutpasa_run/systems/side_prop_system.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SilentAudio extends AudioSystem {
  @override
  Future<void> initialize() async {}

  @override
  Future<void> play(SfxType sfx, {double volume = 0.85}) async {}
}

void main() {
  group('Faz B: Zone 1 decor integration', () {
    test('Zone 1 spawns continuous deco_campus_fence_01 and includes bus stop & direction sign', () {
      final zone1 = ZoneDefs.campusRoadMetro;
      expect(zone1.fenceProp?.assetKey, 'deco_campus_fence_01');
      expect(
        zone1.sideProps.any((p) => p.assetKey == 'deco_bus_stop_01'),
        isTrue,
      );
      expect(
        zone1.sideProps.any((p) => p.assetKey == 'deco_direction_sign_01'),
        isTrue,
      );

      final sideProps = SidePropSystem(random: math.Random(7))..seed(zone1);
      final fences = sideProps.props
          .where((p) => p.def.assetKey == 'deco_campus_fence_01')
          .toList();
      expect(fences.length, greaterThanOrEqualTo(40));
    });
  });

  group('Faz B: Campus Shop, upgrades & character unlocks', () {
    test('SaveSystem persists upgrade levels and unlocked characters', () async {
      SharedPreferences.setMockInitialValues({});
      final save = SaveSystem();

      await save.save(
        const SaveData(
          walletLogos: 350,
          highScore: 12000,
          permanentMultiplier: 2,
          binbinInventory: 4,
          activeMissions: [],
          selectedCharacterId: 'char_02',
          soundEnabled: true,
          binbinUpgradeLevel: 3,
          coffeeUpgradeLevel: 4,
          unlockedCharacterIds: {'char_01', 'char_02'},
        ),
      );

      final loaded = await save.load();
      expect(loaded.binbinUpgradeLevel, 3);
      expect(loaded.coffeeUpgradeLevel, 4);
      expect(loaded.unlockedCharacterIds, containsAll(['char_01', 'char_02']));
      expect(loaded.selectedCharacterId, 'char_02');
    });

    test('PowerUpManager applies upgrade levels 1..5 to BinBin and 21co durations', () {
      final manager = PowerUpManager(initialBinbinInventory: 2);
      expect(manager.effectiveBinbinDuration, GameConstants.binbinDurationSeconds);
      expect(manager.effectiveCoffeeDuration, GameConstants.coffeeDurationSeconds);

      manager.setUpgradeLevels(binbinLevel: 5, coffeeLevel: 5);
      expect(
        manager.effectiveBinbinDuration,
        GameConstants.binbinDurationSeconds +
            4 * GameConstants.binbinUpgradeSecondsPerLevel,
      );
      expect(
        manager.effectiveCoffeeDuration,
        GameConstants.coffeeDurationSeconds +
            4 * GameConstants.coffeeUpgradeSecondsPerLevel,
      );

      expect(manager.activateBinbin(), isTrue);
      expect(manager.binbinRemaining, closeTo(manager.effectiveBinbinDuration, 0.01));

      manager.activateCoffee();
      expect(manager.coffeeRemaining, closeTo(manager.effectiveCoffeeDuration, 0.01));
    });

    test('Campus Shop buys BinBin stock, upgrades durations, and unlocks char_02/char_03', () {
      SharedPreferences.setMockInitialValues({});
      final game = DavutpasaRunGame(
        saveSystem: SaveSystem(),
        audioSystem: _SilentAudio(),
      );
      for (final id in const [
        DavutpasaRunGame.mainMenuOverlayId,
        DavutpasaRunGame.characterSelectOverlayId,
        DavutpasaRunGame.shopOverlayId,
        DavutpasaRunGame.hudOverlayId,
        DavutpasaRunGame.zoneBannerOverlayId,
        DavutpasaRunGame.pauseMenuOverlayId,
        DavutpasaRunGame.gameOverOverlayId,
      ]) {
        game.overlays.addEntry(id, (_, _) => const SizedBox.shrink());
      }

      game.gameState.applyLoadedSave(
        walletLogos: 1000,
        highScore: 0,
        permanentMultiplier: 1,
        binbinInventory: 1,
        selectedCharacterId: CharacterDefs.defaultId,
        soundEnabled: true,
        missions: const [],
      );

      // char_01 unlocked by default, char_02 & char_03 locked
      expect(game.gameState.isCharacterUnlocked('char_01'), isTrue);
      expect(game.gameState.isCharacterUnlocked('char_02'), isFalse);
      expect(game.gameState.isCharacterUnlocked('char_03'), isFalse);

      // Buy +1 BinBin stock
      expect(game.buyBinbinStock(), isTrue);
      expect(game.gameState.binbinInventory, 2);
      expect(
        game.gameState.walletLogos,
        1000 - GameConstants.shopBinbinStockPrice,
      );

      // Upgrade BinBin & 21co durations
      expect(game.upgradeBinbinDuration(), isTrue);
      expect(game.gameState.binbinUpgradeLevel, 2);
      expect(game.upgradeCoffeeDuration(), isTrue);
      expect(game.gameState.coffeeUpgradeLevel, 2);

      // Unlock char_02 and select it
      expect(game.unlockCharacter('char_02'), isTrue);
      expect(game.gameState.isCharacterUnlocked('char_02'), isTrue);
      game.selectCharacter('char_02');
      expect(game.gameState.selectedCharacterId, 'char_02');
    });
  });

  group('Faz B: Expanded mission pool (20+)', () {
    test('MissionPool has >= 20 unique missions and new event types advance cleanly', () {
      expect(MissionPool.all.length, greaterThanOrEqualTo(20));
      final ids = MissionPool.all.map((m) => m.id).toSet();
      expect(ids.length, MissionPool.all.length);

      final system = MissionSystem(
        pool: const [
          MissionPool.busRoof60mRun,
          MissionPool.duckUnderBeam3Run,
          MissionPool.score5000Run,
        ],
      );

      system.recordBusRoofDistance(60);
      system.recordDuckUnderBeam();
      system.recordDuckUnderBeam();
      system.recordDuckUnderBeam();
      final leveledUp = system.recordRunScore(5000);

      expect(leveledUp, isTrue);
      expect(system.permanentMultiplier, 2);
      expect(system.consumeCompletedTitles().length, 3);
    });
  });

  group('Faz B: Stumble forgiveness & 6s recovery', () {
    test('stumble recovers after 6 seconds of clean running', () {
      var hits = 0;
      var stumbles = 0;
      final handler = CollisionHandler(
        onDirectHitCallback: (_) => hits++,
        onStumbleCallback: (_) => stumbles++,
      );
      final obs = ObstacleEntity(
        def: ObstacleDefs.highBlockBarrier,
        lane: 1,
        z: 0,
      );

      // 1st graze -> stumble
      expect(handler.onSideGraze(obs), isFalse);
      expect(stumbles, 1);
      expect(hits, 0);
      expect(handler.isStumbling, isTrue);

      // Run cleanly for 6 seconds -> stumble resets
      handler.update(GameConstants.stumbleRecoverySeconds);
      expect(handler.isStumbling, isFalse);

      // Next graze is non-fatal again
      expect(handler.onSideGraze(obs), isFalse);
      expect(stumbles, 2);
      expect(hits, 0);

      // Immediate 2nd graze -> fatal
      expect(handler.onSideGraze(obs), isTrue);
      expect(hits, 1);
    });
  });
}
