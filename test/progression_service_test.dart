import 'package:davutpasa_run/core/game_state.dart';
import 'package:davutpasa_run/core/progression_service.dart';
import 'package:davutpasa_run/services/audio_system.dart';
import 'package:davutpasa_run/services/save_system.dart';
import 'package:davutpasa_run/systems/mission_system.dart';
import 'package:davutpasa_run/systems/power_up_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SilentAudioSystem extends AudioSystem {
  @override
  Future<void> initialize() async {}

  @override
  Future<void> play(SfxType sfx, {double volume = 0.85}) async {}
}

ProgressionService _service(GameState state, AudioSystem audio) =>
    ProgressionService(
      saveSystem: SaveSystem(),
      missions: MissionSystem(),
      powerUps: PowerUpManager(),
      audio: audio,
      gameState: state,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('persist then load restores settings into GameState and audio',
      () async {
    SharedPreferences.setMockInitialValues({});
    final state = GameState()
      ..setSelectedCharacter('char_02')
      ..setSoundEnabled(false);
    _service(state, _SilentAudioSystem()).persist();
    await pumpEventQueue();

    final restoredState = GameState();
    final restoredAudio = _SilentAudioSystem();
    await _service(restoredState, restoredAudio).load();

    expect(restoredState.selectedCharacterId, 'char_02');
    expect(restoredState.soundEnabled, isFalse);
    expect(restoredAudio.isEnabled, isFalse);
  });

  test('syncToState publishes the active multiplier to GameState', () {
    final missions = MissionSystem();
    final powerUps = PowerUpManager();
    final state = GameState();
    final service = ProgressionService(
      saveSystem: SaveSystem(),
      missions: missions,
      powerUps: powerUps,
      audio: _SilentAudioSystem(),
      gameState: state,
    );

    final baseline = service.activeMultiplier;
    powerUps.activateCoffee();
    service.syncToState();

    expect(service.activeMultiplier, greaterThan(baseline));
    expect(state.activeMultiplier, service.activeMultiplier);
    expect(state.isCoffeeActive, isTrue);
  });
}
