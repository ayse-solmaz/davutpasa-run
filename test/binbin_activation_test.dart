import 'package:davutpasa_run/systems/power_up_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BinBin activation', () {
    test('activating while the shield is up does not spend another BinBin',
        () {
      final powerUps = PowerUpManager(initialBinbinInventory: 2);

      expect(powerUps.activateBinbin(), isTrue);
      powerUps.update(3.0);
      final remaining = powerUps.binbinRemaining;

      // A double tap or a second button press while riding must be ignored.
      expect(powerUps.activateBinbin(), isFalse);
      expect(powerUps.binbinInventory, 1);
      expect(powerUps.binbinRemaining, remaining);
    });

    test('a new BinBin can be used once the shield has ended', () {
      final powerUps = PowerUpManager(initialBinbinInventory: 2);

      expect(powerUps.activateBinbin(), isTrue);
      powerUps.update(powerUps.effectiveBinbinDuration + 0.1);
      expect(powerUps.isBinbinActive, isFalse);

      expect(powerUps.activateBinbin(), isTrue);
      expect(powerUps.binbinInventory, 0);
    });
  });
}
