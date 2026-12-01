import 'package:flame_audio/flame_audio.dart';

/// Sound effect identifiers mapped to files under `assets/audio/`.
enum SfxType {
  collectLogo('sfx_collect_logo.ogg', pooled: true, maxPlayers: 5),
  jump('sfx_jump.ogg', pooled: true, maxPlayers: 3),
  slide('sfx_slide.ogg', pooled: true, maxPlayers: 3),
  hit('sfx_hit.ogg', pooled: false, maxPlayers: 1),
  binbinOn('sfx_binbin_on.ogg', pooled: false, maxPlayers: 1),
  binbinBreak('sfx_binbin_break.ogg', pooled: false, maxPlayers: 1),
  coffee('sfx_coffee.ogg', pooled: false, maxPlayers: 1),
  zone('sfx_zone.ogg', pooled: false, maxPlayers: 1),
  uiClick('sfx_ui_click.ogg', pooled: true, maxPlayers: 3);

  const SfxType(
    this.fileName, {
    required this.pooled,
    required this.maxPlayers,
  });

  final String fileName;
  final bool pooled;
  final int maxPlayers;
}

/// Manages SFX playback via `flame_audio` (no background music).
///
/// Uses [AudioPool] for frequent sounds (e.g. logo pickups, jump, slide) to avoid
/// latency and overlap glitches, silences playback when the app is backgrounded,
/// and silently skips any missing/unreadable audio files without crashing.
class AudioSystem {
  final Map<SfxType, AudioPool> _pools = {};
  final List<AudioPlayer> _activePlayers = [];

  bool _enabled = true;
  bool _isBackgrounded = false;
  bool _isInitialized = false;

  bool get isEnabled => _enabled;
  bool get isBackgrounded => _isBackgrounded;

  /// Updates the user's persisted mute/unmute preference.
  void setEnabled(bool enabled) {
    _enabled = enabled;
    if (!_enabled) {
      stopAll();
    }
  }

  /// Toggles sound on/off and returns the new enabled state.
  bool toggleEnabled() {
    setEnabled(!_enabled);
    return _enabled;
  }

  /// Preloads audio files and creates pools for frequently triggered effects.
  /// Any missing or unreadable file is silently skipped.
  Future<void> initialize() async {
    if (_isInitialized) {
      return;
    }
    _isInitialized = true;

    for (final sfx in SfxType.values) {
      try {
        if (sfx.pooled) {
          final pool = await FlameAudio.createPool(
            sfx.fileName,
            maxPlayers: sfx.maxPlayers,
          );
          _pools[sfx] = pool;
        } else {
          await FlameAudio.audioCache.load(sfx.fileName);
        }
      } catch (_) {
        // Missing or unsupported audio asset is safely ignored.
      }
    }
  }

  /// Plays a single sound effect if sound is enabled and the app is foregrounded.
  Future<void> play(SfxType sfx, {double volume = 0.85}) async {
    if (!_enabled || _isBackgrounded) {
      return;
    }
    try {
      final pool = _pools[sfx];
      if (pool != null) {
        await pool.start(volume: volume);
        return;
      }
      final player = await FlameAudio.play(sfx.fileName, volume: volume);
      _activePlayers.add(player);
      player.onPlayerComplete.first.then((_) {
        _activePlayers.remove(player);
      }).catchError((_) {});
    } catch (_) {
      // Never crash if audio playback fails or asset is missing.
    }
  }

  /// Stops all active one-shot audio players immediately (e.g. on mute or background).
  void stopAll() {
    final players = List<AudioPlayer>.of(_activePlayers);
    _activePlayers.clear();
    for (final player in players) {
      try {
        player.stop();
      } catch (_) {}
    }
  }

  /// Called when the app transitions to background/inactive lifecycle state.
  void onAppPaused() {
    _isBackgrounded = true;
    stopAll();
  }

  /// Called when the app returns to foreground.
  void onAppResumed() {
    _isBackgrounded = false;
  }

  /// Releases pooled audio resources.
  Future<void> dispose() async {
    stopAll();
    for (final pool in _pools.values) {
      try {
        await pool.dispose();
      } catch (_) {}
    }
    _pools.clear();
  }
}
