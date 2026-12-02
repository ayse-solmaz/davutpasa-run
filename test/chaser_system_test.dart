import 'package:davutpasa_run/shared/constants.dart';
import 'package:davutpasa_run/systems/chaser_system.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ChaserSystem.zForProgress', () {
    test('maps progress 1 to near, 0 to exit, linear in between', () {
      expect(ChaserSystem.zForProgress(1.0), GameConstants.chaserNearZ);
      expect(ChaserSystem.zForProgress(0.0), GameConstants.chaserExitZ);
      expect(
        ChaserSystem.zForProgress(0.5),
        closeTo((GameConstants.chaserNearZ + GameConstants.chaserExitZ) / 2,
            1e-9),
      );
    });

    test('clamps progress outside 0..1', () {
      expect(ChaserSystem.zForProgress(2.0), GameConstants.chaserNearZ);
      expect(ChaserSystem.zForProgress(-1.0), GameConstants.chaserExitZ);
    });
  });

  test('intro retreats and hides after chaserIntroSeconds', () {
    final chaser = ChaserSystem()..startIntro(playerLane: 0);
    expect(chaser.mode, ChaserMode.intro);
    expect(chaser.isVisible, isTrue);
    expect(chaser.z, GameConstants.chaserNearZ);

    chaser.update(2.0, playerLane: 0, stumbleRecoveryRemaining: 0);
    expect(chaser.mode, ChaserMode.intro);
    expect(chaser.z, lessThan(GameConstants.chaserNearZ));
    expect(chaser.z, greaterThan(GameConstants.chaserExitZ));

    chaser.update(GameConstants.chaserIntroSeconds - 2.0,
        playerLane: 0, stumbleRecoveryRemaining: 0);
    expect(chaser.mode, ChaserMode.hidden);
    expect(chaser.isVisible, isFalse);
  });

  test('chase tracks stumble recovery and hides when it ends', () {
    final chaser = ChaserSystem()..startChase(playerLane: 1);
    expect(chaser.isChasing, isTrue);

    chaser.update(0.016, playerLane: 1, stumbleRecoveryRemaining: 3.0);
    expect(chaser.z, closeTo(ChaserSystem.zForProgress(0.5), 1e-9));

    chaser.update(0.016, playerLane: 1, stumbleRecoveryRemaining: 0.0);
    expect(chaser.mode, ChaserMode.hidden);
  });

  test('stumble during intro switches to chasing on the 6s window', () {
    final chaser = ChaserSystem()..startIntro(playerLane: 0);
    chaser.update(1.0, playerLane: 0, stumbleRecoveryRemaining: 0);
    chaser.startChase(playerLane: 0);
    expect(chaser.mode, ChaserMode.chasing);

    chaser.update(0.016,
        playerLane: 0,
        stumbleRecoveryRemaining: GameConstants.stumbleRecoverySeconds);
    expect(chaser.z, closeTo(GameConstants.chaserNearZ, 1e-9));
  });

  test('lane follows player with lag', () {
    final chaser = ChaserSystem()..startChase(playerLane: 0);
    chaser.update(0.016, playerLane: 1, stumbleRecoveryRemaining: 6);
    expect(chaser.lane, greaterThan(0));
    expect(chaser.lane, lessThan(1));

    for (var i = 0; i < 4; i++) {
      chaser.update(0.25, playerLane: 1, stumbleRecoveryRemaining: 5);
    }
    expect(chaser.lane, closeTo(1, 1e-3));
  });

  test('catchPlayer jumps onto the player and stays caught', () {
    final chaser = ChaserSystem()..startChase(playerLane: 0);
    chaser.catchPlayer(playerLane: -1);
    expect(chaser.mode, ChaserMode.caught);
    expect(chaser.z, GameConstants.chaserCatchZ);
    expect(chaser.lane, -1);

    chaser.update(1.0, playerLane: 1, stumbleRecoveryRemaining: 0);
    expect(chaser.mode, ChaserMode.caught);
    expect(chaser.z, GameConstants.chaserCatchZ);
    expect(chaser.lane, -1);
  });

  test('caught pose leaps clearly onto the player', () {
    final chaser = ChaserSystem()..startChase(playerLane: 0);
    expect(chaser.jumpHeight, 0.0);

    chaser.catchPlayer(playerLane: 0);
    expect(chaser.jumpHeight, GameConstants.chaserCatchJumpHeight);
    expect(GameConstants.chaserCatchJumpHeight, greaterThan(0));
    // The catch must move visibly forward from the closest chase position.
    expect(GameConstants.chaserCatchZ - GameConstants.chaserNearZ,
        greaterThanOrEqualTo(0.5));
    expect(GameConstants.chaserCatchZ, lessThan(0));
  });

  test('reset hides the dog from any mode', () {
    for (final start in <void Function(ChaserSystem)>[
      (c) => c.startIntro(playerLane: 0),
      (c) => c.startChase(playerLane: 0),
      (c) => c.catchPlayer(playerLane: 0),
    ]) {
      final chaser = ChaserSystem();
      start(chaser);
      chaser.reset();
      expect(chaser.mode, ChaserMode.hidden);
      expect(chaser.isVisible, isFalse);
    }
  });
}
