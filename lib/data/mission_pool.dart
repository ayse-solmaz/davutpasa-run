import '../data/zone_defs.dart';

/// Defines whether a mission's counter resets each run or persists across runs.
enum MissionScope {
  /// Resets to 0 at the start of every new run unless already completed.
  singleRun,

  /// Accumulates persistently across multiple runs.
  cumulative,
}

/// Gameplay events that advance mission progress.
enum MissionEventType {
  collectLogos,
  useBinbin,
  collectCoffee,
  reachZone,
  jumpOverObstacles,
}

/// Static definition for a single mission in the pool.
class MissionDef {
  const MissionDef({
    required this.id,
    required this.title,
    required this.eventType,
    required this.target,
    required this.scope,
    this.targetZoneId,
  });

  final String id;
  final String title;
  final MissionEventType eventType;
  final int target;
  final MissionScope scope;
  final ZoneId? targetZoneId;
}

/// Phase 3 mission pool with explicit single-run vs cumulative scope separation.
abstract final class MissionPool {
  static const MissionDef collect50LogosSingleRun = MissionDef(
    id: 'collect_50_logos_run',
    title: 'Tek koşuda 50 Kulüp Logosu topla',
    eventType: MissionEventType.collectLogos,
    target: 50,
    scope: MissionScope.singleRun,
  );

  static const MissionDef useBinbin3Times = MissionDef(
    id: 'use_binbin_3_total',
    title: '3 kez BinBin kullan',
    eventType: MissionEventType.useBinbin,
    target: 3,
    scope: MissionScope.cumulative,
  );

  static const MissionDef collect5Coffee21co = MissionDef(
    id: 'collect_21co_5_total',
    title: '5 adet 21co Kahve al',
    eventType: MissionEventType.collectCoffee,
    target: 5,
    scope: MissionScope.cumulative,
  );

  static const MissionDef reachTasBina = MissionDef(
    id: 'reach_tas_bina_run',
    title: 'Taş Bina bölgesine ulaş',
    eventType: MissionEventType.reachZone,
    target: 1,
    scope: MissionScope.singleRun,
    targetZoneId: ZoneId.tasBina,
  );

  static const MissionDef jumpOver10Obstacles = MissionDef(
    id: 'jump_10_obstacles_total',
    title: '10 engelin üzerinden zıpla',
    eventType: MissionEventType.jumpOverObstacles,
    target: 10,
    scope: MissionScope.cumulative,
  );

  static const List<MissionDef> all = [
    collect50LogosSingleRun,
    useBinbin3Times,
    collect5Coffee21co,
    reachTasBina,
    jumpOver10Obstacles,
  ];

  static MissionDef? byId(String id) {
    for (final def in all) {
      if (def.id == id) {
        return def;
      }
    }
    return null;
  }
}
