import 'dart:math' as math;

import '../data/mission_pool.dart';
import '../data/zone_defs.dart';
import '../shared/constants.dart';

/// Mutable progress record for one active mission.
class MissionProgress {
  MissionProgress({
    required this.def,
    this.progress = 0,
  });

  final MissionDef def;
  int progress;

  bool get isCompleted => progress >= def.target;

  double get ratio =>
      def.target > 0 ? (progress / def.target).clamp(0.0, 1.0) : 1.0;

  Map<String, dynamic> toJson() => {
        'id': def.id,
        'progress': progress,
      };
}

/// Manages 3 active missions, single-run vs cumulative progress scopes,
/// permanent score multiplier upgrades (1x -> 2x -> 3x ...), and mission rotation.
class MissionSystem {
  MissionSystem({
    math.Random? random,
    List<MissionDef>? pool,
    int initialPermanentMultiplier = GameConstants.initialPermanentMultiplier,
  })  : _random = random ?? math.Random(),
        _pool = pool ?? MissionPool.all,
        _permanentMultiplier = initialPermanentMultiplier {
    _assignFreshMissions(previousIds: const {});
  }

  final math.Random _random;
  final List<MissionDef> _pool;
  final List<MissionProgress> _activeMissions = [];
  final List<String> _recentlyCompletedTitles = [];

  int _permanentMultiplier;
  int _multiplierGainedThisRun = 0;

  List<MissionProgress> get activeMissions =>
      List.unmodifiable(_activeMissions);
  int get permanentMultiplier => _permanentMultiplier;
  int get multiplierGainedThisRun => _multiplierGainedThisRun;

  /// Returns and clears titles of missions completed since the last call.
  List<String> consumeCompletedTitles() {
    if (_recentlyCompletedTitles.isEmpty) {
      return const [];
    }
    final drained = List<String>.of(_recentlyCompletedTitles);
    _recentlyCompletedTitles.clear();
    return drained;
  }

  /// Resets single-run mission counters while preserving cumulative mission progress.
  void onRunStart() {
    _multiplierGainedThisRun = 0;
    for (final mission in _activeMissions) {
      if (mission.def.scope == MissionScope.singleRun && !mission.isCompleted) {
        mission.progress = 0;
      }
    }
  }

  /// Records collected club logos. Returns true if the permanent multiplier increased.
  bool recordLogoCollected([int count = 1]) {
    return _recordEvent(MissionEventType.collectLogos, amount: count);
  }

  /// Records a BinBin scooter activation. Returns true if the permanent multiplier increased.
  bool recordBinbinUsed() {
    return _recordEvent(MissionEventType.useBinbin, amount: 1);
  }

  /// Records a 21co coffee pickup. Returns true if the permanent multiplier increased.
  bool recordCoffeeCollected() {
    return _recordEvent(MissionEventType.collectCoffee, amount: 1);
  }

  /// Records reaching a zone. Returns true if the permanent multiplier increased.
  bool recordZoneReached(ZoneId zoneId) {
    return _recordEvent(
      MissionEventType.reachZone,
      amount: 1,
      zoneId: zoneId,
    );
  }

  /// Records jumping over a LOW_JUMP obstacle. Returns true if the permanent multiplier increased.
  bool recordObstacleJumpedOver() {
    return _recordEvent(MissionEventType.jumpOverObstacles, amount: 1);
  }

  /// Records sliding/ducking cleanly under a HIGH_DUCK beam.
  bool recordDuckUnderBeam() {
    return _recordEvent(MissionEventType.duckUnderBeam, amount: 1);
  }

  /// Records whole meters run on top of parked bus roofs.
  bool recordBusRoofDistance(int meters) {
    return _recordEvent(MissionEventType.busRoofDistance, amount: meters);
  }

  /// Records reaching loop index [loopCount] (1 = 2nd lap at 1600 m).
  bool recordLoopReached(int loopCount) {
    if (loopCount <= 0) {
      return false;
    }
    return _recordThresholdEvent(MissionEventType.reachLoop, value: loopCount);
  }

  /// Records current single-run score for score-target missions.
  bool recordRunScore(int currentScore) {
    if (currentScore <= 0) {
      return false;
    }
    return _recordThresholdEvent(MissionEventType.runScore, value: currentScore);
  }

  /// Records whole meters travelled during the run.
  bool recordDistanceTravelled(int meters) {
    return _recordEvent(MissionEventType.runDistance, amount: meters);
  }

  bool _recordThresholdEvent(
    MissionEventType eventType, {
    required int value,
  }) {
    var changed = false;
    for (final mission in _activeMissions) {
      if (mission.isCompleted || mission.def.eventType != eventType) {
        continue;
      }
      final clamped = value.clamp(0, mission.def.target);
      if (clamped > mission.progress) {
        mission.progress = clamped;
        if (mission.isCompleted) {
          _recentlyCompletedTitles.add(mission.def.title);
        }
        changed = true;
      }
    }
    if (!changed) {
      return false;
    }
    return _checkMultiplierLevelUp();
  }

  bool _recordEvent(
    MissionEventType eventType, {
    required int amount,
    ZoneId? zoneId,
  }) {
    if (amount <= 0) {
      return false;
    }
    var changed = false;
    for (final mission in _activeMissions) {
      if (mission.isCompleted || mission.def.eventType != eventType) {
        continue;
      }
      if (eventType == MissionEventType.reachZone &&
          mission.def.targetZoneId != zoneId) {
        continue;
      }
      mission.progress =
          (mission.progress + amount).clamp(0, mission.def.target);
      if (mission.isCompleted) {
        _recentlyCompletedTitles.add(mission.def.title);
      }
      changed = true;
    }

    if (!changed) {
      return false;
    }

    return _checkMultiplierLevelUp();
  }

  bool _checkMultiplierLevelUp() {
    if (_activeMissions.length == GameConstants.activeMissionCount &&
        _activeMissions.every((m) => m.isCompleted)) {
      _permanentMultiplier += 1;
      _multiplierGainedThisRun += 1;
      final prevIds = _activeMissions.map((m) => m.def.id).toSet();
      _assignFreshMissions(previousIds: prevIds);
      return true;
    }
    return false;
  }

  void _assignFreshMissions({required Set<String> previousIds}) {
    _activeMissions.clear();
    final unseen = _pool.where((d) => !previousIds.contains(d.id)).toList()
      ..shuffle(_random);
    final seen = _pool.where((d) => previousIds.contains(d.id)).toList()
      ..shuffle(_random);

    final ordered = [...unseen, ...seen];
    final count = math.min(GameConstants.activeMissionCount, ordered.length);
    for (var i = 0; i < count; i++) {
      _activeMissions.add(MissionProgress(def: ordered[i]));
    }
  }

  /// Serializes active missions and their current progress for [SaveSystem].
  List<Map<String, dynamic>> serializeMissions() {
    return _activeMissions.map((m) => m.toJson()).toList();
  }

  /// Restores persisted multiplier and active missions from [SaveSystem].
  void restore({
    required int permanentMultiplier,
    required List<Map<String, dynamic>> savedMissions,
  }) {
    _permanentMultiplier =
        permanentMultiplier < 1 ? 1 : permanentMultiplier;
    _multiplierGainedThisRun = 0;

    final restored = <MissionProgress>[];
    final usedIds = <String>{};
    for (final entry in savedMissions) {
      final id = entry['id'] as String?;
      final progress = (entry['progress'] as num?)?.toInt() ?? 0;
      if (id == null || usedIds.contains(id)) {
        continue;
      }
      final def = MissionPool.byId(id);
      if (def == null) {
        continue;
      }
      usedIds.add(id);
      restored.add(
        MissionProgress(
          def: def,
          progress: progress.clamp(0, def.target),
        ),
      );
    }

    if (restored.length == GameConstants.activeMissionCount) {
      _activeMissions
        ..clear()
        ..addAll(restored);
    } else {
      _assignFreshMissions(previousIds: const {});
    }
  }
}
