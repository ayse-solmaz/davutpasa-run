import 'dart:convert';
import 'dart:io';

import 'package:davutpasa_run/data/obstacle_defs.dart';
import 'package:davutpasa_run/data/zone_defs.dart';
import 'package:davutpasa_run/entities/lane_system.dart';
import 'package:davutpasa_run/entities/obstacle.dart';
import 'package:davutpasa_run/entities/player.dart';
import 'package:davutpasa_run/services/asset_registry.dart';
import 'package:davutpasa_run/shared/constants.dart';
import 'package:davutpasa_run/systems/collision_handler.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Stage 1 Visual & Logical Obstacle Contract', () {
    test('every HIGH_BLOCK obstacle is strictly taller than player jump apex (>= 1.5H)', () {
      const jumpApex = GameConstants.playerJumpApexHeight;
      const minHighBlockHeight = GameConstants.playerStandHeight *
          GameConstants.highBlockMinVisualHeightRatio;

      for (final def in ObstacleDefs.allDefs) {
        if (def.heightType == ObstacleHeightType.highBlock) {
          expect(
            def.height,
            greaterThan(jumpApex),
            reason:
                '${def.id} (${def.assetKey}) logical height ${def.height} must exceed jump apex ${jumpApex.toStringAsFixed(1)}',
          );
          expect(
            def.height,
            greaterThanOrEqualTo(minHighBlockHeight),
            reason:
                '${def.id} logical height ${def.height} must be >= 1.5H ($minHighBlockHeight)',
          );
        }
      }
    });

    test('env_barrier_01 is strictly HIGH_BLOCK and never used for LOW_JUMP', () {
      for (final def in ObstacleDefs.allDefs) {
        if (def.assetKey == 'env_barrier_01') {
          expect(def.heightType, ObstacleHeightType.highBlock);
        }
      }
      expect(ObstacleDefs.lowBarrier.assetKey, 'env_low_barrier_01');
      expect(ObstacleDefs.coneRow.assetKey, 'env_cone_row_01');
    });

    test('every LOW_JUMP obstacle is clearable by a normal jump and within 0.25H..0.45H', () {
      const minLow = GameConstants.playerStandHeight * 0.25;
      const maxLow = GameConstants.playerStandHeight * 0.45;

      for (final def in ObstacleDefs.allDefs) {
        if (def.heightType != ObstacleHeightType.lowJump) {
          continue;
        }
        expect(
          def.height,
          inInclusiveRange(minLow, maxLow),
          reason: '${def.id} height ${def.height} should be in $minLow..$maxLow',
        );

        var hits = 0;
        final player = PlayerEntity(laneSystem: LaneSystem());
        final handler = CollisionHandler(onDirectHitCallback: (_) => hits++);
        final obstacle = ObstacleEntity(def: def, lane: 0, z: 0.0);

        player.jump();
        // Step near jump apex (~0.32s)
        player.update(0.32);

        final collided = handler.checkCollisions(
          player: player,
          obstacles: [obstacle],
        );
        expect(
          collided,
          isFalse,
          reason: 'Player jump failed to clear LOW_JUMP obstacle ${def.id}',
        );
        expect(hits, 0);
      }
    });

    test('manifest hazard_class agrees with ObstacleDef.heightType whenever present', () {
      final manifestFile = File('assets/manifest.json');
      expect(manifestFile.existsSync(), isTrue);

      final decoded =
          jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
      final assets = (decoded['assets'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final byKey = {
        for (final entry in assets) entry['key'] as String: entry,
      };

      for (final def in ObstacleDefs.allDefs) {
        final entry = byKey[def.assetKey];
        if (entry == null) {
          continue;
        }
        final hazardClass = entry['hazard_class'] as String?;
        if (hazardClass == null) {
          continue;
        }
        final expectedClass = switch (def.heightType) {
          ObstacleHeightType.highBlock => 'HIGH_BLOCK',
          ObstacleHeightType.lowJump => 'LOW_JUMP',
          ObstacleHeightType.highDuck => 'HIGH_DUCK',
        };
        expect(
          hazardClass,
          expectedClass,
          reason:
              'manifest hazard_class mismatch for ${def.id} (${def.assetKey}): '
              'manifest=$hazardClass, def=$expectedClass',
        );
      }
    });

    test('roadside decor strictly uses deco_* keys and obstacles never use deco_* keys', () {
      for (final def in ObstacleDefs.allDefs) {
        expect(
          def.assetKey.startsWith('deco_'),
          isFalse,
          reason: 'Obstacle ${def.id} must never use a deco_* key',
        );
      }
      for (final zone in ZoneDefs.orderedZones) {
        for (final prop in zone.sideProps) {
          expect(
            prop.assetKey.startsWith('deco_'),
            isTrue,
            reason: 'Roadside prop ${prop.id} in ${zone.name} must use a deco_* key',
          );
        }
      }
    });

    test('HIGH_DUCK obstacles use env_overhead_beam_01 and are clearable by sliding', () {
      for (final def in [ObstacleDefs.highDuckBeam, ObstacleDefs.studyDeskHigh]) {
        expect(def.assetKey, 'env_overhead_beam_01');
        expect(def.heightType, ObstacleHeightType.highDuck);

        // Standing player hits the overhead beam.
        var standHits = 0;
        final standingPlayer = PlayerEntity(laneSystem: LaneSystem());
        final standHandler = CollisionHandler(onDirectHitCallback: (_) => standHits++);
        final obsStand = ObstacleEntity(def: def, lane: 0, z: 0.0);
        expect(
          standHandler.checkCollisions(player: standingPlayer, obstacles: [obsStand]),
          isTrue,
        );
        expect(standHits, 1);

        // Sliding/ducking player clears underneath cleanly.
        var slideHits = 0;
        final slidingPlayer = PlayerEntity(laneSystem: LaneSystem());
        slidingPlayer.slide();
        final slideHandler = CollisionHandler(onDirectHitCallback: (_) => slideHits++);
        final obsSlide = ObstacleEntity(def: def, lane: 0, z: 0.0);
        expect(
          slideHandler.checkCollisions(player: slidingPlayer, obstacles: [obsSlide]),
          isFalse,
        );
        expect(slideHits, 0);
      }
    });

    test('Zone 3 transition gate uses env_stone_arch sprite; other zones keep procedural gate', () {
      expect(ZoneDefs.tasBina.transitionGate.isOverheadGate, isTrue);
      expect(ZoneDefs.tasBina.transitionGate.assetKey, 'env_stone_arch');
      expect(ZoneDefs.tasBina.transitionGate.preferSpriteGate, isTrue);

      for (final zone in [
        ZoneDefs.campusRoadMetro,
        ZoneDefs.ortaBahce,
        ZoneDefs.library,
      ]) {
        expect(zone.transitionGate.isOverheadGate, isTrue);
        expect(zone.transitionGate.preferSpriteGate, isFalse);
      }
    });

    test('env_crowd_01 resolves cleanly from updated 256x512 manifest dimensions', () {
      final manifestFile = File('assets/manifest.json');
      final decoded =
          jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
      final assets = (decoded['assets'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final crowdEntry = assets.firstWhere((e) => e['key'] == 'env_crowd_01');

      final registry = AssetRegistry();
      registry.registerMeta(
        ManifestAssetMeta(
          key: 'env_crowd_01',
          path: crowdEntry['path'] as String,
          type: crowdEntry['type'] as String? ?? 'image',
          category: crowdEntry['category'] as String? ?? 'environment',
          width: (crowdEntry['width'] as num).toDouble(),
          height: (crowdEntry['height'] as num).toDouble(),
          visibleWidth: (crowdEntry['visible_w'] as num?)?.toDouble(),
          visibleHeight: (crowdEntry['visible_h'] as num?)?.toDouble(),
          hazardClass: crowdEntry['hazard_class'] as String?,
        ),
      );

      const minHigh = GameConstants.playerStandHeight *
          GameConstants.highBlockMinVisualHeightRatio;
      final size = registry.resolveSpriteSize(
        assetKey: 'env_crowd_01',
        fallbackWidth: ObstacleDefs.studentCrowd.spriteWidth,
        fallbackHeight: ObstacleDefs.studentCrowd.spriteHeight,
        minHeight: minHigh,
        maxWidth: 118.0,
      );

      expect(size.height, greaterThanOrEqualTo(minHigh));
      expect(size.width, lessThanOrEqualTo(118.0));
      expect(size.width, greaterThan(0.0));
    });
  });
}
