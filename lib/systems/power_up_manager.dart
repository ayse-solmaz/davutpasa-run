import '../shared/constants.dart';

/// Active power-up types supported in Phase 3.
enum PowerUpType {
  binbin,
  coffee21co,
}

/// Runtime timer state for an active power-up.
class ActivePowerUp {
  ActivePowerUp({
    required this.type,
    required this.totalDuration,
    double? remaining,
  }) : remaining = remaining ?? totalDuration;

  final PowerUpType type;
  final double totalDuration;
  double remaining;

  double get progress =>
      totalDuration > 0 ? (remaining / totalDuration).clamp(0.0, 1.0) : 0.0;

  bool get isExpired => remaining <= 0.0;

  void refresh() {
    remaining = totalDuration;
  }
}

/// Manages multiple concurrent power-ups, BinBin inventory, and brief shield
/// invulnerability windows. Re-activating an active power-up refreshes its timer
/// rather than stacking durations.
class PowerUpManager {
  PowerUpManager({
    int initialBinbinInventory = GameConstants.binbinStartingInventory,
  }) : _binbinInventory = initialBinbinInventory;

  final Map<PowerUpType, ActivePowerUp> _active = {};
  int _binbinInventory;
  int _binbinUpgradeLevel = 1;
  int _coffeeUpgradeLevel = 1;
  double _invulnerabilityRemaining = 0.0;

  int get binbinInventory => _binbinInventory;
  int get binbinUpgradeLevel => _binbinUpgradeLevel;
  int get coffeeUpgradeLevel => _coffeeUpgradeLevel;

  double get effectiveBinbinDuration =>
      GameConstants.binbinDurationSeconds +
      (_binbinUpgradeLevel - 1) * GameConstants.binbinUpgradeSecondsPerLevel;

  double get effectiveCoffeeDuration =>
      GameConstants.coffeeDurationSeconds +
      (_coffeeUpgradeLevel - 1) * GameConstants.coffeeUpgradeSecondsPerLevel;

  void setUpgradeLevels({
    required int binbinLevel,
    required int coffeeLevel,
  }) {
    _binbinUpgradeLevel =
        binbinLevel.clamp(1, GameConstants.shopMaxUpgradeLevel);
    _coffeeUpgradeLevel =
        coffeeLevel.clamp(1, GameConstants.shopMaxUpgradeLevel);
  }

  bool get isBinbinActive => _active.containsKey(PowerUpType.binbin);
  bool get isCoffeeActive => _active.containsKey(PowerUpType.coffee21co);
  bool get isInvulnerable => _invulnerabilityRemaining > 0.0;

  double get binbinRemaining => _active[PowerUpType.binbin]?.remaining ?? 0.0;
  double get binbinProgress => _active[PowerUpType.binbin]?.progress ?? 0.0;

  double get coffeeRemaining =>
      _active[PowerUpType.coffee21co]?.remaining ?? 0.0;
  double get coffeeProgress => _active[PowerUpType.coffee21co]?.progress ?? 0.0;

  /// Forward speed multiplier contributed by active power-ups.
  double get speedMultiplier =>
      isCoffeeActive ? GameConstants.coffeeSpeedMultiplier : 1.0;

  /// Score multiplier contributed by active power-ups.
  int get scoreMultiplier =>
      isCoffeeActive ? GameConstants.coffeeScoreMultiplier : 1;

  /// Sets the persisted BinBin inventory count.
  void setBinbinInventory(int count) {
    _binbinInventory = count < 0 ? 0 : count;
  }

  /// Adds one BinBin scooter to the player's inventory.
  void addBinbinToInventory([int count = 1]) {
    _binbinInventory += count;
  }

  /// Consumes 1 BinBin from inventory and activates (or refreshes) the 10s shield.
  /// Grants brief activation invulnerability (~0.8s). Returns true if activated.
  bool activateBinbin() {
    if (_binbinInventory <= 0) {
      return false;
    }
    _binbinInventory -= 1;

    final existing = _active[PowerUpType.binbin];
    final duration = effectiveBinbinDuration;
    if (existing != null && existing.totalDuration == duration) {
      existing.refresh();
    } else {
      _active[PowerUpType.binbin] = ActivePowerUp(
        type: PowerUpType.binbin,
        totalDuration: duration,
      );
    }

    if (_invulnerabilityRemaining <
        GameConstants.binbinActivationInvulnerabilitySeconds) {
      _invulnerabilityRemaining =
          GameConstants.binbinActivationInvulnerabilitySeconds;
    }
    return true;
  }

  /// Activates or refreshes 21co Coffee (speed boost + 2x score).
  void activateCoffee() {
    final existing = _active[PowerUpType.coffee21co];
    final duration = effectiveCoffeeDuration;
    if (existing != null && existing.totalDuration == duration) {
      existing.refresh();
    } else {
      _active[PowerUpType.coffee21co] = ActivePowerUp(
        type: PowerUpType.coffee21co,
        totalDuration: duration,
      );
    }
  }

  /// Consumes the active BinBin shield on obstacle collision, ending BinBin
  /// immediately and granting post-break invulnerability (~1s) so the player
  /// does not immediately die to the same or adjacent obstacle.
  bool consumeBinbinShield() {
    if (!isBinbinActive) {
      return false;
    }
    _active.remove(PowerUpType.binbin);
    _invulnerabilityRemaining =
        GameConstants.binbinPostBreakInvulnerabilitySeconds;
    return true;
  }

  /// Advances active timers and invulnerability countdown.
  void update(double dt) {
    if (_invulnerabilityRemaining > 0.0) {
      _invulnerabilityRemaining =
          (_invulnerabilityRemaining - dt).clamp(0.0, 10.0);
    }

    final expired = <PowerUpType>[];
    for (final entry in _active.entries) {
      entry.value.remaining -= dt;
      if (entry.value.isExpired) {
        expired.add(entry.key);
      }
    }
    for (final type in expired) {
      _active.remove(type);
    }
  }

  /// Clears active run timers while preserving BinBin inventory.
  void resetRunTimers() {
    _active.clear();
    _invulnerabilityRemaining = 0.0;
  }
}
