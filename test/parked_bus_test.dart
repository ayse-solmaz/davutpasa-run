import 'dart:math' as math;

import 'package:davutpasa_run/data/obstacle_defs.dart';
import 'package:davutpasa_run/data/zone_defs.dart';
import 'package:davutpasa_run/entities/collectible.dart';
import 'package:davutpasa_run/entities/lane_system.dart';
import 'package:davutpasa_run/entities/obstacle.dart';
import 'package:davutpasa_run/entities/player.dart';
import 'package:davutpasa_run/shared/constants.dart';
import 'package:davutpasa_run/systems/collision_handler.dart';
import 'package:davutpasa_run/systems/spawner.dart';
import 'package:davutpasa_run/systems/walkable_surface.dart';
import 'package:flutter_test/flutter_test.dart';

const _bus = ObstacleDefs.parkedBus41AT;
const _roof = 184.0;

/// Builds a bumper-to-bumper chain the way the spawner does, starting with
/// the ramp foot (or the first bus front, without ramp) at [startZ].
List<ObstacleEntity> _chain({
  required int lane,
  required double startZ,
  required int count,
  bool withRamp = true,
}) {
  final rampDepth = withRamp ? GameConstants.parkedBusRampDepth : 0.0;
  var nearZ = startZ + rampDepth;
  return [
    for (var i = 0; i < count; i++)
      ObstacleEntity(
        def: _bus,
        lane: lane,
        z:
            (nearZ + i * (_bus.depth + GameConstants.parkedBusCouplingGapZ)) +
            _bus.depth * 0.5,
        rampDepth: i == 0 ? rampDepth : 0.0,
      ),
  ];
}

/// Minimal copy of the game loop order: player step, obstacles move, apply
/// the surface, then collisions.
class _World {
  _World(this.obstacles);

  final List<ObstacleEntity> obstacles;
  final player = PlayerEntity(laneSystem: LaneSystem());
  var hits = 0;
  late final collisions = CollisionHandler(onDirectHitCallback: (_) => hits++);

  static const speed = 30.0;
  static const dt = 1.0 / 60.0;

  void step() {
    player.update(dt);
    for (final o in obstacles) {
      o.update(dt, speed);
    }
    final surface = WalkableSurface.sampleAt(
      lane: player.lane,
      z: player.z,
      obstacles: obstacles,
    );
    player.applySurface(surface.height, isRamp: surface.isRamp);
    collisions.checkCollisions(player: player, obstacles: obstacles);
  }

  /// Steps until [condition] holds (or fails after [maxSeconds]).
  void runUntil(bool Function() condition, {double maxSeconds = 5.0}) {
    for (var t = 0.0; t < maxSeconds; t += dt) {
      if (condition()) {
        return;
      }
      step();
    }
    fail('condition not reached within ${maxSeconds}s');
  }
}

void main() {
  group('WalkableSurface', () {
    test('ramp rises from the road to the roof, roofs are flat', () {
      final chain = _chain(lane: 0, startZ: 0.0, count: 2);
      double heightAt(double z) =>
          WalkableSurface.sampleAt(lane: 0, z: z, obstacles: chain).height;

      expect(heightAt(-0.5), 0.0);
      expect(heightAt(0.0), closeTo(0.0, 0.01));
      expect(
        heightAt(GameConstants.parkedBusRampDepth * 0.5),
        inExclusiveRange(40.0, 140.0),
      );
      expect(heightAt(GameConstants.parkedBusRampDepth + 1.0), _roof);

      final firstFar = chain.first.farZ;
      expect(
        heightAt(firstFar + GameConstants.parkedBusCouplingGapZ * 0.5),
        _roof,
        reason: 'the coupling gap between buses must not drop the player',
      );
      expect(heightAt(chain.last.farZ + 2.0), 0.0);
    });

    test('only the bus lane is walkable', () {
      final chain = _chain(lane: -1, startZ: -10.0, count: 1);
      expect(
        WalkableSurface.sampleAt(lane: 0, z: 0, obstacles: chain).height,
        0.0,
      );
      expect(
        WalkableSurface.sampleAt(lane: -0.7, z: 0, obstacles: chain).height,
        _roof,
      );
    });
  });

  group('Player on parked buses', () {
    test('runs up the ramp, along the roofs and drops off the end', () {
      final world = _World(_chain(lane: 0, startZ: 6.0, count: 3));

      world.runUntil(() => world.player.jumpHeight >= _roof);
      expect(world.player.isGrounded, isTrue);
      expect(world.hits, 0);

      // Stays on the roof over every coupling gap.
      world.runUntil(() => world.obstacles.last.farZ < 2.0);
      expect(world.player.jumpHeight, _roof);
      expect(world.hits, 0);

      // Falls back to the road after the last bus.
      world.runUntil(
        () => world.player.jumpHeight == 0.0 && world.player.isGrounded,
      );
      expect(world.hits, 0);
    });

    test(
      'a jump from the road cannot reach the roof of a bus without ramp',
      () {
        final world = _World(
          _chain(lane: 0, startZ: 14.0, count: 1, withRamp: false),
        );
        world.runUntil(() => world.obstacles.first.nearZ < 9.0);
        world.player.jump();
        world.runUntil(() => world.hits > 0, maxSeconds: 2.0);
        expect(world.player.jumpHeight, lessThan(_roof));
      },
    );

    test('running into a bus without ramp ends the run', () {
      final world = _World(
        _chain(lane: 0, startZ: 5.0, count: 1, withRamp: false),
      );
      world.runUntil(() => world.hits > 0, maxSeconds: 2.0);
    });

    test('jumps across from one roof to a roof in the next lane', () {
      final world = _World([
        ..._chain(lane: 0, startZ: 4.0, count: 2),
        ..._chain(lane: -1, startZ: 14.0, count: 3, withRamp: false),
      ]);
      world.runUntil(() => world.player.jumpHeight >= _roof);

      world.player.jump();
      world.player.moveLeft();
      world.runUntil(
        () => world.player.isGrounded && world.player.lane == -1.0,
        maxSeconds: 2.0,
      );
      expect(
        world.player.jumpHeight,
        _roof,
        reason: 'landed on the other roof',
      );
      expect(world.hits, 0);
    });

    test('a jump from a roof keeps the normal jump height', () {
      final world = _World(_chain(lane: 0, startZ: 2.0, count: 4));
      world.runUntil(() => world.player.jumpHeight >= _roof);

      world.player.jump();
      var apex = 0.0;
      world.runUntil(() {
        apex = math.max(apex, world.player.jumpHeight);
        return world.player.isGrounded;
      });
      // Same apex as a jump from the road (Euler steps overshoot by ~v·dt/2).
      expect(apex - _roof, closeTo(GameConstants.playerJumpApexHeight, 8.0));
      expect(world.player.jumpHeight, _roof);
    });

    test('stepping sideways off a roof drops onto the road', () {
      final world = _World(_chain(lane: 0, startZ: 2.0, count: 4));
      world.runUntil(() => world.player.jumpHeight >= _roof);
      world.player.moveRight();
      world.runUntil(
        () => world.player.isGrounded && world.player.jumpHeight == 0.0,
      );
      expect(world.hits, 0);
    });
  });

  group('FairSpawner parked chains', () {
    test(
      'zone 1 spawns chains; nothing ever spawns inside one; at most 2 lanes',
      () {
        final zone = ZoneDefs.orderedZones.first;
        expect(zone.parkedBusDefs, isNotEmpty);

        final spawner = FairSpawner(random: math.Random(11));
        // Obstacles and logos are static relative to each other here (no
        // vehicles move differently from parked buses), so positions can be
        // compared by "distance at which they reach the player".
        final parked = <ObstacleEntity>[];
        final others = <(ObstacleEntity, double)>[];
        final groundItems = <(CollectibleEntity, double)>[];
        var distance = 0.0;
        var chains = 0;
        var rampChains = 0;
        var roofLogos = 0;

        for (var i = 0; i < 40000; i++) {
          const speed = 34.0;
          const delta = speed / 60.0;
          distance += delta;
          final batch = spawner.updateBatch(
            deltaDistance: delta,
            currentSpeed: speed,
            zone: zone,
          );
          expect(spawner.occupiedLanes.length, lessThanOrEqualTo(2));

          final chain = batch.obstacles
              .where((o) => o.def.walkableRoof)
              .toList();
          if (chain.isNotEmpty) {
            chains++;
            if (chain.first.rampDepth > 0) {
              rampChains++;
            }
            for (var j = 1; j < chain.length; j++) {
              expect(
                chain[j].nearZ - chain[j - 1].farZ,
                lessThanOrEqualTo(GameConstants.walkableEdgeToleranceZ * 2),
              );
            }
          }
          for (final o in batch.obstacles) {
            if (o.def.walkableRoof) {
              parked.add(
                ObstacleEntity(
                  def: o.def,
                  lane: o.lane,
                  z: o.z + distance,
                  rampDepth: o.rampDepth,
                ),
              );
            } else if (!o.def.isMovingVehicle) {
              others.add((o, o.z + distance));
            }
          }
          for (final c in batch.collectibles) {
            if (c.jumpHeight > 150) {
              roofLogos++;
            } else if (c.jumpHeight == 0.0) {
              groundItems.add((c, c.z + distance));
            }
          }
        }

        expect(chains, greaterThan(20));
        expect(rampChains, greaterThan(chains ~/ 2));
        expect(roofLogos, greaterThan(0));

        bool insideParked(int lane, double absZ) => parked.any(
          (p) =>
              p.lane == lane &&
              absZ >= p.nearZ - p.rampDepth - 1.0 &&
              absZ <= p.farZ + 1.0,
        );
        for (final (o, absZ) in others) {
          expect(
            insideParked(o.lane, absZ),
            isFalse,
            reason: '${o.def.id} inside a parked chain',
          );
        }
        for (final (c, absZ) in groundItems) {
          expect(
            insideParked(c.lane, absZ),
            isFalse,
            reason: 'ground logo inside a parked chain',
          );
        }
      },
    );

    test('other zones never spawn parked chains', () {
      for (final zone in ZoneDefs.orderedZones.skip(1)) {
        final spawner = FairSpawner(random: math.Random(5));
        for (var i = 0; i < 6000; i++) {
          final batch = spawner.updateBatch(
            deltaDistance: 0.5,
            currentSpeed: 30.0,
            zone: zone,
          );
          expect(batch.obstacles.any((o) => o.def.walkableRoof), isFalse);
        }
      }
    });
  });
}
