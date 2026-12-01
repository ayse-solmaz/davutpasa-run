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
  duckUnderBeam,
  busRoofDistance,
  reachLoop,
  runScore,
  runDistance,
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

/// Expanded Davutpasa Run mission pool (21 missions) with explicit single-run
/// vs cumulative scope separation.
abstract final class MissionPool {
  // --- Original 5 core missions ---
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

  // --- Faz B: 16 additional varied missions (total 21) ---
  static const MissionDef busRoof60mRun = MissionDef(
    id: 'bus_roof_60m_run',
    title: 'Tek koşuda otobüs tavanında 60 m koş',
    eventType: MissionEventType.busRoofDistance,
    target: 60,
    scope: MissionScope.singleRun,
  );

  static const MissionDef busRoof250mTotal = MissionDef(
    id: 'bus_roof_250m_total',
    title: 'Toplam 250 m otobüs tavanında koş',
    eventType: MissionEventType.busRoofDistance,
    target: 250,
    scope: MissionScope.cumulative,
  );

  static const MissionDef duckUnderBeam3Run = MissionDef(
    id: 'duck_beam_3_run',
    title: 'Tek koşuda 3 üst geçidin altından kay',
    eventType: MissionEventType.duckUnderBeam,
    target: 3,
    scope: MissionScope.singleRun,
  );

  static const MissionDef duckUnderBeam12Total = MissionDef(
    id: 'duck_beam_12_total',
    title: 'Toplam 12 üst geçidin altından kay',
    eventType: MissionEventType.duckUnderBeam,
    target: 12,
    scope: MissionScope.cumulative,
  );

  static const MissionDef reachOrtaBahce = MissionDef(
    id: 'reach_orta_bahce_run',
    title: 'Orta Bahçe bölgesine ulaş',
    eventType: MissionEventType.reachZone,
    target: 1,
    scope: MissionScope.singleRun,
    targetZoneId: ZoneId.ortaBahce,
  );

  static const MissionDef reachLibrary = MissionDef(
    id: 'reach_library_run',
    title: 'Kütüphane bölgesine ulaş',
    eventType: MissionEventType.reachZone,
    target: 1,
    scope: MissionScope.singleRun,
    targetZoneId: ZoneId.library,
  );

  static const MissionDef reachLoop2 = MissionDef(
    id: 'reach_loop_2_run',
    title: '2. tura geç (1600 m)',
    eventType: MissionEventType.reachLoop,
    target: 1,
    scope: MissionScope.singleRun,
  );

  static const MissionDef score5000Run = MissionDef(
    id: 'score_5000_run',
    title: 'Tek koşuda 5.000 puana ulaş',
    eventType: MissionEventType.runScore,
    target: 5000,
    scope: MissionScope.singleRun,
  );

  static const MissionDef score15000Run = MissionDef(
    id: 'score_15000_run',
    title: 'Tek koşuda 15.000 puana ulaş',
    eventType: MissionEventType.runScore,
    target: 15000,
    scope: MissionScope.singleRun,
  );

  static const MissionDef score30000Run = MissionDef(
    id: 'score_30000_run',
    title: 'Tek koşuda 30.000 puana ulaş',
    eventType: MissionEventType.runScore,
    target: 30000,
    scope: MissionScope.singleRun,
  );

  static const MissionDef jumpOver6Run = MissionDef(
    id: 'jump_6_obstacles_run',
    title: 'Tek koşuda 6 engelin üzerinden zıpla',
    eventType: MissionEventType.jumpOverObstacles,
    target: 6,
    scope: MissionScope.singleRun,
  );

  static const MissionDef jumpOver25Total = MissionDef(
    id: 'jump_25_obstacles_total',
    title: 'Toplam 25 engelin üzerinden zıpla',
    eventType: MissionEventType.jumpOverObstacles,
    target: 25,
    scope: MissionScope.cumulative,
  );

  static const MissionDef collect100LogosRun = MissionDef(
    id: 'collect_100_logos_run',
    title: 'Tek koşuda 100 Kulüp Logosu topla',
    eventType: MissionEventType.collectLogos,
    target: 100,
    scope: MissionScope.singleRun,
  );

  static const MissionDef collect250LogosTotal = MissionDef(
    id: 'collect_250_logos_total',
    title: 'Toplam 250 Kulüp Logosu topla',
    eventType: MissionEventType.collectLogos,
    target: 250,
    scope: MissionScope.cumulative,
  );

  static const MissionDef distance600mRun = MissionDef(
    id: 'distance_600m_run',
    title: 'Tek koşuda 600 m koş',
    eventType: MissionEventType.runDistance,
    target: 600,
    scope: MissionScope.singleRun,
  );

  static const MissionDef distance2500mTotal = MissionDef(
    id: 'distance_2500m_total',
    title: 'Toplam 2.500 m kampüs koşusu yap',
    eventType: MissionEventType.runDistance,
    target: 2500,
    scope: MissionScope.cumulative,
  );

  static const List<MissionDef> all = [
    collect50LogosSingleRun,
    useBinbin3Times,
    collect5Coffee21co,
    reachTasBina,
    jumpOver10Obstacles,
    busRoof60mRun,
    busRoof250mTotal,
    duckUnderBeam3Run,
    duckUnderBeam12Total,
    reachOrtaBahce,
    reachLibrary,
    reachLoop2,
    score5000Run,
    score15000Run,
    score30000Run,
    jumpOver6Run,
    jumpOver25Total,
    collect100LogosRun,
    collect250LogosTotal,
    distance600mRun,
    distance2500mTotal,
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
