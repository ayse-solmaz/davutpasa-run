import 'package:flutter/material.dart';

import '../shared/constants.dart';
import 'obstacle_defs.dart';

/// Identifiers for the four Davutpasa Campus zones.
enum ZoneId {
  campusRoadMetro,
  ortaBahce,
  tasBina,
  library,
}

/// Color palette for a zone's sky, ground, road, sidewalk, fog, and color grade.
class ZonePalette {
  const ZonePalette({
    required this.skyTop,
    required this.skyBottom,
    required this.ground,
    required this.road,
    required this.shoulder,
    required this.sidewalk,
    required this.curb,
    required this.laneLine,
    required this.accent,
    required this.fogColor,
    required this.colorGradeOverlay,
  });

  final Color skyTop;
  final Color skyBottom;
  final Color ground;
  final Color road;
  final Color shoulder;
  final Color sidewalk;
  final Color curb;
  final Color laneLine;
  final Color accent;
  final Color fogColor;
  final Color colorGradeOverlay;

  /// Smoothly interpolates between two [ZonePalette] instances.
  static ZonePalette lerp(ZonePalette a, ZonePalette b, double t) {
    final clamped = t.clamp(0.0, 1.0);
    return ZonePalette(
      skyTop: Color.lerp(a.skyTop, b.skyTop, clamped) ?? b.skyTop,
      skyBottom: Color.lerp(a.skyBottom, b.skyBottom, clamped) ?? b.skyBottom,
      ground: Color.lerp(a.ground, b.ground, clamped) ?? b.ground,
      road: Color.lerp(a.road, b.road, clamped) ?? b.road,
      shoulder: Color.lerp(a.shoulder, b.shoulder, clamped) ?? b.shoulder,
      sidewalk: Color.lerp(a.sidewalk, b.sidewalk, clamped) ?? b.sidewalk,
      curb: Color.lerp(a.curb, b.curb, clamped) ?? b.curb,
      laneLine: Color.lerp(a.laneLine, b.laneLine, clamped) ?? b.laneLine,
      accent: Color.lerp(a.accent, b.accent, clamped) ?? b.accent,
      fogColor: Color.lerp(a.fogColor, b.fogColor, clamped) ?? b.fogColor,
      colorGradeOverlay:
          Color.lerp(a.colorGradeOverlay, b.colorGradeOverlay, clamped) ??
              b.colorGradeOverlay,
    );
  }
}

/// Decorative roadside or overhead-gate environment prop definition (non-collidable).
/// Contract: roadside props strictly use `deco_*` keys (never `env_*` obstacle keys),
/// except `env_stone_arch` which is used exclusively as an overhead road archway gate.
class EnvironmentPropDef {
  const EnvironmentPropDef({
    required this.id,
    required this.assetKey,
    required this.label,
    required this.width,
    required this.height,
    required this.placeholderColor,
    required this.borderColor,
    this.spriteWidth = GameConstants.envStandardSpriteBaseSize,
    this.spriteHeight = GameConstants.envStandardSpriteBaseSize,
    this.isOverheadGate = false,
    this.preferSpriteGate = false,
  });

  final String id;
  final String assetKey;
  final String label;
  final double width;
  final double height;
  final double spriteWidth;
  final double spriteHeight;
  final Color placeholderColor;
  final Color borderColor;

  /// True for wide overhead archways/porticos that span across the road at zone transitions.
  final bool isOverheadGate;

  /// When true on an overhead gate, renders [assetKey] sprite directly (e.g. `env_stone_arch`)
  /// instead of the procedural pillar-and-beam gate, falling back if sprite is missing.
  final bool preferSpriteGate;
}

/// Full data definition for a single campus zone.
class ZoneDef {
  const ZoneDef({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.groundAssetKey,
    required this.skyAssetKey,
    required this.skylineAssetKey,
    required this.sidewalkAssetKey,
    required this.palette,
    required this.zoneObstacles,
    required this.commonObstacles,
    required this.sideProps,
    this.midProps = const [],
    this.outerProps = const [],
    this.outerPropSpacingZ = GameConstants.sidePropOuterSpacingZ,
    this.fenceProp,
    this.fenceSpacingZ = GameConstants.sidePropFenceSpacingZ,
    required this.transitionGate,
    this.crowdDensityMultiplier = 1.0,
    this.parkedBusDefs = const [],
  });

  final ZoneId id;
  final String name;
  final String subtitle;
  final String groundAssetKey;
  final String skyAssetKey;
  final String skylineAssetKey;
  final String sidewalkAssetKey;
  final ZonePalette palette;
  final List<ObstacleDef> zoneObstacles;
  final List<ObstacleDef> commonObstacles;

  /// Layer 1 inner sidewalk props (`±2.25..2.60`, strictly `deco_*`).
  final List<EnvironmentPropDef> sideProps;

  /// Layer 2 mid-landscape props (`±3.5..4.3`: trees, pergolas, sitting grass crowd).
  final List<EnvironmentPropDef> midProps;

  /// Layer 3 outer backdrop props (`±5.2..7.0`: facades, stone colonnades, library walls).
  final List<EnvironmentPropDef> outerProps;

  /// Longitudinal Z spacing for Layer 3 outer props (denser for Taş Bina & Kütüphane).
  final double outerPropSpacingZ;

  /// Optional continuous/dense border fence along the outer sidewalk edge (e.g. Zone 1).
  final EnvironmentPropDef? fenceProp;

  /// Longitudinal Z spacing for [fenceProp].
  final double fenceSpacingZ;

  final EnvironmentPropDef transitionGate;

  /// Relative sidewalk student crowd density for this zone (densest in Zones 2 & 4).
  final double crowdDensityMultiplier;

  /// Parked vehicles with walkable roofs that can form chains in this zone.
  /// Empty means the zone never spawns parked chains.
  final List<ObstacleDef> parkedBusDefs;
}

/// Ordered Davutpasa Campus zone definitions with dedicated `deco_*` roadside catalogs.
abstract final class ZoneDefs {
  // Shared 4-variation decorative campus trees (`deco_tree_01..04`)
  static const EnvironmentPropDef _decoTree01 = EnvironmentPropDef(
    id: 'deco_tree_01',
    assetKey: 'deco_tree_01',
    label: 'Ağaç',
    width: 96.0,
    height: 172.0,
    spriteWidth: GameConstants.envTallSpriteBaseWidth,
    spriteHeight: GameConstants.envTallSpriteBaseHeight,
    placeholderColor: Color(0xFF15803D),
    borderColor: Color(0xFFBBF7D0),
  );
  static const EnvironmentPropDef _decoTree02 = EnvironmentPropDef(
    id: 'deco_tree_02',
    assetKey: 'deco_tree_02',
    label: 'Çınar',
    width: 102.0,
    height: 184.0,
    spriteWidth: GameConstants.envTallSpriteBaseWidth,
    spriteHeight: GameConstants.envTallSpriteBaseHeight,
    placeholderColor: Color(0xFF16A34A),
    borderColor: Color(0xFFDCFCE7),
  );
  static const EnvironmentPropDef _decoTree03 = EnvironmentPropDef(
    id: 'deco_tree_03',
    assetKey: 'deco_tree_03',
    label: 'Çam',
    width: 92.0,
    height: 178.0,
    spriteWidth: GameConstants.envTallSpriteBaseWidth,
    spriteHeight: GameConstants.envTallSpriteBaseHeight,
    placeholderColor: Color(0xFF166534),
    borderColor: Color(0xFF86EFAC),
  );
  static const EnvironmentPropDef _decoTree04 = EnvironmentPropDef(
    id: 'deco_tree_04',
    assetKey: 'deco_tree_04',
    label: 'Akçaağaç',
    width: 98.0,
    height: 168.0,
    spriteWidth: GameConstants.envTallSpriteBaseWidth,
    spriteHeight: GameConstants.envTallSpriteBaseHeight,
    placeholderColor: Color(0xFF65A30D),
    borderColor: Color(0xFFECFCCB),
  );

  static const EnvironmentPropDef _decoBench = EnvironmentPropDef(
    id: 'deco_bench_01',
    assetKey: 'deco_bench_01',
    label: 'Bank',
    width: 82.0,
    height: 58.0,
    spriteWidth: GameConstants.envStandardSpriteBaseSize,
    spriteHeight: GameConstants.envStandardSpriteBaseSize,
    placeholderColor: Color(0xFF92400E),
    borderColor: Color(0xFFFDE68A),
  );

  static const EnvironmentPropDef _decoStreetlamp = EnvironmentPropDef(
    id: 'deco_streetlamp_01',
    assetKey: 'deco_streetlamp_01',
    label: 'Lamba',
    width: 44.0,
    height: 178.0,
    spriteWidth: 74.0,
    spriteHeight: 196.0,
    placeholderColor: Color(0xFF475569),
    borderColor: Color(0xFFE2E8F0),
  );

  static const EnvironmentPropDef _decoLampWarm = EnvironmentPropDef(
    id: 'deco_lamp_warm_01',
    assetKey: 'deco_lamp_warm_01',
    label: 'Sarı Lamba',
    width: 46.0,
    height: 174.0,
    spriteWidth: 74.0,
    spriteHeight: 192.0,
    placeholderColor: Color(0xFFB45309),
    borderColor: Color(0xFFFEF08A),
  );

  static const EnvironmentPropDef _decoFaculty = EnvironmentPropDef(
    id: 'deco_faculty_01',
    assetKey: 'deco_faculty_01',
    label: 'Fakülte',
    width: 144.0,
    height: 224.0,
    spriteWidth: 168.0,
    spriteHeight: 248.0,
    placeholderColor: Color(0xFF64748B),
    borderColor: Color(0xFFF1F5F9),
  );

  static const EnvironmentPropDef _decoPergola = EnvironmentPropDef(
    id: 'deco_pergola_01',
    assetKey: 'deco_pergola_01',
    label: 'Pergola',
    width: 112.0,
    height: 152.0,
    spriteWidth: 132.0,
    spriteHeight: 162.0,
    placeholderColor: Color(0xFF78350F),
    borderColor: Color(0xFFFCD34D),
  );

  static const EnvironmentPropDef _decoStoneWall = EnvironmentPropDef(
    id: 'deco_stone_wall_01',
    assetKey: 'deco_stone_wall_01',
    label: 'Taş Duvar',
    width: 120.0,
    height: 186.0,
    spriteWidth: 136.0,
    spriteHeight: 206.0,
    placeholderColor: Color(0xFF9A8B7A),
    borderColor: Color(0xFFF5F0E6),
  );

  static const EnvironmentPropDef _decoColumn = EnvironmentPropDef(
    id: 'deco_column_01',
    assetKey: 'deco_column_01',
    label: 'Sütun',
    width: 62.0,
    height: 192.0,
    spriteWidth: 84.0,
    spriteHeight: 214.0,
    placeholderColor: Color(0xFFA89984),
    borderColor: Color(0xFFFDF6E3),
  );

  static const EnvironmentPropDef _decoLibraryFacade = EnvironmentPropDef(
    id: 'deco_library_facade_01',
    assetKey: 'deco_library_facade_01',
    label: 'Kütüphane',
    width: 132.0,
    height: 204.0,
    spriteWidth: 150.0,
    spriteHeight: 224.0,
    placeholderColor: Color(0xFF4338CA),
    borderColor: Color(0xFFC7D2FE),
  );

  static const EnvironmentPropDef _decoCampusFence = EnvironmentPropDef(
    id: 'deco_campus_fence_01',
    assetKey: 'deco_campus_fence_01',
    label: 'Çit',
    width: 96.0,
    height: 76.0,
    spriteWidth: 112.0,
    spriteHeight: 96.0,
    placeholderColor: Color(0xFF475569),
    borderColor: Color(0xFFCBD5E1),
  );

  static const EnvironmentPropDef _decoBusStop = EnvironmentPropDef(
    id: 'deco_bus_stop_01',
    assetKey: 'deco_bus_stop_01',
    label: 'Durak',
    width: 110.0,
    height: 172.0,
    spriteWidth: 124.0,
    spriteHeight: 196.0,
    placeholderColor: Color(0xFF1D4ED8),
    borderColor: Color(0xFFBFDBFE),
  );

  static const EnvironmentPropDef _decoDirectionSign = EnvironmentPropDef(
    id: 'deco_direction_sign_01',
    assetKey: 'deco_direction_sign_01',
    label: 'Yön Tabelası',
    width: 78.0,
    height: 174.0,
    spriteWidth: 96.0,
    spriteHeight: 196.0,
    placeholderColor: Color(0xFF0F766E),
    borderColor: Color(0xFFCCFBF1),
  );

  static const EnvironmentPropDef _crowdSit01 = EnvironmentPropDef(
    id: 'crowd_sit_01_prop',
    assetKey: 'crowd_sit_01',
    label: '',
    width: 58.0,
    height: 76.0,
    spriteWidth: 64.0,
    spriteHeight: 92.0,
    placeholderColor: Color(0xFF2563EB),
    borderColor: Color(0xFFE2E8F0),
  );

  static const EnvironmentPropDef _crowdSit02 = EnvironmentPropDef(
    id: 'crowd_sit_02_prop',
    assetKey: 'crowd_sit_02',
    label: '',
    width: 58.0,
    height: 76.0,
    spriteWidth: 64.0,
    spriteHeight: 92.0,
    placeholderColor: Color(0xFF16A34A),
    borderColor: Color(0xFFE2E8F0),
  );

  static const ZoneDef campusRoadMetro = ZoneDef(
    id: ZoneId.campusRoadMetro,
    name: 'Kampüs Yolu & Metro',
    subtitle: 'M1A Davutpaşa Metro Çıkışı',
    groundAssetKey: 'ground_zone1',
    skyAssetKey: 'sky_zone1',
    skylineAssetKey: 'skyline_zone1',
    sidewalkAssetKey: 'sidewalk_zone1',
    palette: ZonePalette(
      skyTop: Color(0xFF1D4ED8),
      skyBottom: Color(0xFF93C5FD),
      ground: Color(0xFF2D6A4F),
      road: Color(0xFF3A3F4B),
      shoulder: Color(0xFF64748B),
      sidewalk: Color(0xFF94A3B8),
      curb: Color(0xFFE2E8F0),
      laneLine: Color(0xFFF1F5F9),
      accent: Color(0xFF38BDF8),
      fogColor: Color(0xFF8AB8E6),
      colorGradeOverlay: Color(0x00000000),
    ),
    zoneObstacles: [
      ObstacleDefs.bus41AT,
      ObstacleDefs.campusRing,
      ObstacleDefs.metroM1A,
    ],
    commonObstacles: ObstacleDefs.commonObstacles,
    parkedBusDefs: [
      ObstacleDefs.parkedBus41AT,
      ObstacleDefs.parkedRing,
    ],
    sideProps: [
      EnvironmentPropDef(
        id: 'deco_metro_sign_01',
        assetKey: 'deco_metro_sign_01',
        label: 'M1A Tabela',
        width: 82.0,
        height: 152.0,
        spriteWidth: 98.0,
        spriteHeight: 170.0,
        placeholderColor: Color(0xFFB91C1C),
        borderColor: Color(0xFFFECACA),
      ),
      EnvironmentPropDef(
        id: 'deco_turnstile_01',
        assetKey: 'deco_turnstile_01',
        label: 'Turnike',
        width: 84.0,
        height: 82.0,
        spriteWidth: 96.0,
        spriteHeight: 96.0,
        placeholderColor: Color(0xFF334155),
        borderColor: Color(0xFFCBD5E1),
      ),
      _decoStreetlamp,
      _decoBench,
      _decoDirectionSign,
      _decoBusStop,
    ],
    midProps: [
      _decoTree01,
      _decoTree02,
      _decoTree03,
      _decoTree04,
      _decoBusStop,
      _decoDirectionSign,
      _crowdSit01,
      _crowdSit02,
    ],
    outerProps: [
      _decoFaculty,
      _decoTree01,
      _decoTree02,
      _decoStoneWall,
    ],
    fenceProp: _decoCampusFence,
    fenceSpacingZ: GameConstants.sidePropFenceSpacingZ,
    transitionGate: EnvironmentPropDef(
      id: 'gate_metro_exit',
      assetKey: 'deco_metro_sign_01',
      label: 'M1A Davutpaşa',
      width: 390.0,
      height: 230.0,
      spriteWidth: 390.0,
      spriteHeight: 230.0,
      placeholderColor: Color(0xFFB91C1C),
      borderColor: Color(0xFFFCA5A5),
      isOverheadGate: true,
    ),
  );

  static const ZoneDef ortaBahce = ZoneDef(
    id: ZoneId.ortaBahce,
    name: 'Orta Bahçe',
    subtitle: 'YTÜ Orta Bahçe',
    groundAssetKey: 'ground_zone2',
    skyAssetKey: 'sky_zone2',
    skylineAssetKey: 'skyline_zone2',
    sidewalkAssetKey: 'sidewalk_zone2',
    palette: ZonePalette(
      skyTop: Color(0xFF0284C7),
      skyBottom: Color(0xFFBAE6FD),
      ground: Color(0xFF15803D),
      road: Color(0xFF57534E),
      shoulder: Color(0xFF78716C),
      sidewalk: Color(0xFFA8A29E),
      curb: Color(0xFFE7E5E4),
      laneLine: Color(0xFFFEF3C7),
      accent: Color(0xFF4ADE80),
      fogColor: Color(0xFF9ED5B9),
      colorGradeOverlay: Color(0x00000000),
    ),
    zoneObstacles: [
      ObstacleDefs.gardenTree,
      ObstacleDefs.gardenGazebo,
      ObstacleDefs.campusCat,
    ],
    commonObstacles: ObstacleDefs.commonObstacles,
    sideProps: [
      _decoTree01,
      _decoTree02,
      _decoTree03,
      _decoTree04,
      EnvironmentPropDef(
        id: 'deco_pergola_01',
        assetKey: 'deco_pergola_01',
        label: 'Pergola',
        width: 112.0,
        height: 152.0,
        spriteWidth: 132.0,
        spriteHeight: 162.0,
        placeholderColor: Color(0xFF78350F),
        borderColor: Color(0xFFFCD34D),
      ),
      EnvironmentPropDef(
        id: 'deco_fountain_01',
        assetKey: 'deco_fountain_01',
        label: 'Çeşme',
        width: 96.0,
        height: 98.0,
        spriteWidth: 112.0,
        spriteHeight: 112.0,
        placeholderColor: Color(0xFF0284C7),
        borderColor: Color(0xFFBAE6FD),
      ),
      EnvironmentPropDef(
        id: 'deco_faculty_01',
        assetKey: 'deco_faculty_01',
        label: 'Fakülte',
        width: 126.0,
        height: 196.0,
        spriteWidth: 140.0,
        spriteHeight: 215.0,
        placeholderColor: Color(0xFF64748B),
        borderColor: Color(0xFFF1F5F9),
      ),
      _decoBench,
    ],
    midProps: [
      _decoTree01,
      _decoTree02,
      _decoTree03,
      _decoTree04,
      _decoPergola,
      _crowdSit01,
      _crowdSit02,
    ],
    outerProps: [
      _decoFaculty,
      _decoTree01,
      _decoTree02,
      _decoTree03,
      _decoPergola,
    ],
    transitionGate: EnvironmentPropDef(
      id: 'gate_orta_bahce',
      assetKey: 'deco_pergola_01',
      label: 'Orta Bahçe',
      width: 390.0,
      height: 230.0,
      spriteWidth: 390.0,
      spriteHeight: 230.0,
      placeholderColor: Color(0xFF15803D),
      borderColor: Color(0xFF86EFAC),
      isOverheadGate: true,
    ),
    crowdDensityMultiplier: 1.45,
  );

  static const ZoneDef tasBina = ZoneDef(
    id: ZoneId.tasBina,
    name: 'Taş Bina',
    subtitle: 'Tarihi Taş Bina Koridoru',
    groundAssetKey: 'ground_zone3',
    skyAssetKey: 'sky_zone3',
    skylineAssetKey: 'skyline_zone3',
    sidewalkAssetKey: 'sidewalk_zone3',
    palette: ZonePalette(
      skyTop: Color(0xFF9A3412),
      skyBottom: Color(0xFFFCD34D),
      ground: Color(0xFF8C7E6A),
      road: Color(0xFF574C3F),
      shoulder: Color(0xFFA89984),
      sidewalk: Color(0xFFCBBBA0),
      curb: Color(0xFFF5EBD6),
      laneLine: Color(0xFFFEF08A),
      accent: Color(0xFFFBBF24),
      fogColor: Color(0xFFE6B97A),
      colorGradeOverlay: Color(0x1CF59E0B), // Subtle warm golden-hour grade
    ),
    zoneObstacles: [
      ObstacleDefs.vendingMachine,
      ObstacleDefs.stairRailing,
      ObstacleDefs.classroomDesk,
    ],
    commonObstacles: ObstacleDefs.commonObstacles,
    sideProps: [
      EnvironmentPropDef(
        id: 'deco_stone_wall_01',
        assetKey: 'deco_stone_wall_01',
        label: 'Taş Duvar',
        width: 112.0,
        height: 178.0,
        spriteWidth: 124.0,
        spriteHeight: 196.0,
        placeholderColor: Color(0xFF9A8B7A),
        borderColor: Color(0xFFF5F0E6),
      ),
      EnvironmentPropDef(
        id: 'deco_column_01',
        assetKey: 'deco_column_01',
        label: 'Sütun',
        width: 58.0,
        height: 184.0,
        spriteWidth: 78.0,
        spriteHeight: 204.0,
        placeholderColor: Color(0xFFA89984),
        borderColor: Color(0xFFFDF6E3),
      ),
      _decoLampWarm,
    ],
    midProps: [
      _decoColumn,
      _decoTree01,
      _decoTree04,
      _crowdSit01,
      _crowdSit02,
    ],
    outerProps: [
      _decoStoneWall,
      _decoColumn,
      _decoStoneWall,
      _decoFaculty,
    ],
    outerPropSpacingZ: GameConstants.sidePropTasBinaOuterSpacingZ,
    transitionGate: EnvironmentPropDef(
      id: 'gate_stone_arch',
      assetKey: 'env_stone_arch',
      label: 'Taş Bina Kemeri',
      width: 410.0,
      height: 300.0,
      spriteWidth: 410.0,
      spriteHeight: 300.0,
      placeholderColor: Color(0xFF9A8B7A),
      borderColor: Color(0xFFF5F0E6),
      isOverheadGate: true,
      preferSpriteGate: true,
    ),
  );

  static const ZoneDef library = ZoneDef(
    id: ZoneId.library,
    name: 'Kütüphane',
    subtitle: 'YTÜ Merkez Kütüphane',
    groundAssetKey: 'ground_zone4',
    skyAssetKey: 'sky_zone4',
    skylineAssetKey: 'skyline_zone4',
    sidewalkAssetKey: 'sidewalk_zone4',
    // Indoor palette for the library reading hall: dark exposed ceiling,
    // light laminate floor, orange study-desk accents, soft daylight haze.
    palette: ZonePalette(
      skyTop: Color(0xFF1F2227),
      skyBottom: Color(0xFF4B5058),
      ground: Color(0xFF7A6E60),
      road: Color(0xFFB8A68C),
      shoulder: Color(0xFF968672),
      sidewalk: Color(0xFFA8987F),
      curb: Color(0xFF40424A),
      laneLine: Color(0xFFF1F5F9),
      accent: Color(0xFFF97316),
      fogColor: Color(0xFFC9CDD2),
      colorGradeOverlay: Color(0x00000000),
    ),
    zoneObstacles: [
      ObstacleDefs.tallBookshelf,
      ObstacleDefs.studyDeskLow,
      ObstacleDefs.studyDeskHigh,
    ],
    commonObstacles: ObstacleDefs.commonObstacles,
    // Inside the reading hall: columns instead of outdoor facades.
    sideProps: [
      EnvironmentPropDef(
        id: 'deco_column_01',
        assetKey: 'deco_column_01',
        label: 'Sütun',
        width: 58.0,
        height: 184.0,
        spriteWidth: 78.0,
        spriteHeight: 204.0,
        placeholderColor: Color(0xFFA89984),
        borderColor: Color(0xFFFDF6E3),
      ),
      _decoBench,
      _decoLampWarm,
    ],
    midProps: [
      _decoColumn,
      _decoBench,
      _crowdSit01,
      _crowdSit02,
    ],
    outerProps: [
      _decoLibraryFacade,
      _decoLibraryFacade,
      _decoColumn,
    ],
    outerPropSpacingZ: GameConstants.sidePropLibraryOuterSpacingZ,
    transitionGate: EnvironmentPropDef(
      id: 'gate_library',
      assetKey: 'deco_library_facade_01',
      label: 'Merkez Kütüphane',
      width: 400.0,
      height: 240.0,
      spriteWidth: 400.0,
      spriteHeight: 240.0,
      placeholderColor: Color(0xFF3730A3),
      borderColor: Color(0xFFC7D2FE),
      isOverheadGate: true,
    ),
    crowdDensityMultiplier: 1.35,
  );

  /// The 4 zones in progression order before looping back to index 0.
  static const List<ZoneDef> orderedZones = [
    campusRoadMetro,
    ortaBahce,
    tasBina,
    library,
  ];
}
