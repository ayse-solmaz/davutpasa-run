import 'package:flutter/material.dart';

import '../core/constants.dart';
import 'obstacle_defs.dart';

/// Identifiers for the four Davutpasa Campus zones.
enum ZoneId {
  campusRoadMetro,
  ortaBahce,
  tasBina,
  library,
}

/// Color palette for a zone's sky, ground, road, and lane markings.
class ZonePalette {
  const ZonePalette({
    required this.skyTop,
    required this.skyBottom,
    required this.ground,
    required this.road,
    required this.shoulder,
    required this.laneLine,
    required this.accent,
  });

  final Color skyTop;
  final Color skyBottom;
  final Color ground;
  final Color road;
  final Color shoulder;
  final Color laneLine;
  final Color accent;

  /// Smoothly interpolates between two [ZonePalette] instances.
  static ZonePalette lerp(ZonePalette a, ZonePalette b, double t) {
    final clamped = t.clamp(0.0, 1.0);
    return ZonePalette(
      skyTop: Color.lerp(a.skyTop, b.skyTop, clamped) ?? b.skyTop,
      skyBottom: Color.lerp(a.skyBottom, b.skyBottom, clamped) ?? b.skyBottom,
      ground: Color.lerp(a.ground, b.ground, clamped) ?? b.ground,
      road: Color.lerp(a.road, b.road, clamped) ?? b.road,
      shoulder: Color.lerp(a.shoulder, b.shoulder, clamped) ?? b.shoulder,
      laneLine: Color.lerp(a.laneLine, b.laneLine, clamped) ?? b.laneLine,
      accent: Color.lerp(a.accent, b.accent, clamped) ?? b.accent,
    );
  }
}

/// Decorative roadside environment prop definition (no collision).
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
}

/// Full data definition for a single campus zone.
class ZoneDef {
  const ZoneDef({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.groundAssetKey,
    required this.palette,
    required this.zoneObstacles,
    required this.commonObstacles,
    required this.sideProps,
  });

  final ZoneId id;
  final String name;
  final String subtitle;
  final String groundAssetKey;
  final ZonePalette palette;
  final List<ObstacleDef> zoneObstacles;
  final List<ObstacleDef> commonObstacles;
  final List<EnvironmentPropDef> sideProps;
}

/// Ordered Davutpasa Campus zone definitions.
abstract final class ZoneDefs {
  static const ZoneDef campusRoadMetro = ZoneDef(
    id: ZoneId.campusRoadMetro,
    name: 'Kampüs Yolu & Metro',
    subtitle: 'M1A Davutpaşa Metro Çıkışı',
    groundAssetKey: 'ground_zone1',
    palette: ZonePalette(
      skyTop: Color(0xFF1A2A4A),
      skyBottom: Color(0xFF4A78A8),
      ground: Color(0xFF2D5A3C),
      road: Color(0xFF3A3F4B),
      shoulder: Color(0xFF565E6E),
      laneLine: Color(0xFFDCE2EC),
      accent: Color(0xFF38BDF8),
    ),
    zoneObstacles: [
      ObstacleDefs.bus41AT,
      ObstacleDefs.campusRing,
      ObstacleDefs.metroM1A,
    ],
    commonObstacles: ObstacleDefs.commonObstacles,
    sideProps: [
      EnvironmentPropDef(
        id: 'prop_road_tree',
        assetKey: 'env_tree_01',
        label: 'Ağaç',
        width: 96.0,
        height: 164.0,
        spriteWidth: GameConstants.envTallSpriteBaseWidth,
        spriteHeight: GameConstants.envTallSpriteBaseHeight,
        placeholderColor: Color(0xFF16A34A),
        borderColor: Color(0xFFBBF7D0),
      ),
      EnvironmentPropDef(
        id: 'prop_road_bench',
        assetKey: 'env_bench_01',
        label: 'Bank',
        width: 82.0,
        height: 58.0,
        spriteWidth: GameConstants.envStandardSpriteBaseSize,
        spriteHeight: GameConstants.envStandardSpriteBaseSize,
        placeholderColor: Color(0xFF1E40AF),
        borderColor: Color(0xFF93C5FD),
      ),
      EnvironmentPropDef(
        id: 'prop_metro_exit',
        assetKey: 'env_metro_exit',
        label: 'M1A Çıkış',
        width: 96.0,
        height: 132.0,
        placeholderColor: Color(0xFF991B1B),
        borderColor: Color(0xFFFCA5A5),
      ),
    ],
  );

  static const ZoneDef ortaBahce = ZoneDef(
    id: ZoneId.ortaBahce,
    name: 'Orta Bahçe',
    subtitle: 'YTÜ Orta Bahçe',
    groundAssetKey: 'ground_zone2',
    palette: ZonePalette(
      skyTop: Color(0xFF1D4ED8),
      skyBottom: Color(0xFF7DD3FC),
      ground: Color(0xFF166534),
      road: Color(0xFF57534E),
      shoulder: Color(0xFF78716C),
      laneLine: Color(0xFFFEF3C7),
      accent: Color(0xFF4ADE80),
    ),
    zoneObstacles: [
      ObstacleDefs.gardenTree,
      ObstacleDefs.gardenGazebo,
      ObstacleDefs.campusCat,
    ],
    commonObstacles: ObstacleDefs.commonObstacles,
    sideProps: [
      EnvironmentPropDef(
        id: 'prop_park_tree',
        assetKey: 'env_tree_01',
        label: 'Ağaç',
        width: 96.0,
        height: 164.0,
        spriteWidth: GameConstants.envTallSpriteBaseWidth,
        spriteHeight: GameConstants.envTallSpriteBaseHeight,
        placeholderColor: Color(0xFF16A34A),
        borderColor: Color(0xFFBBF7D0),
      ),
      EnvironmentPropDef(
        id: 'prop_bench',
        assetKey: 'env_bench_01',
        label: 'Bank',
        width: 82.0,
        height: 58.0,
        spriteWidth: GameConstants.envStandardSpriteBaseSize,
        spriteHeight: GameConstants.envStandardSpriteBaseSize,
        placeholderColor: Color(0xFF92400E),
        borderColor: Color(0xFFFDE68A),
      ),
      EnvironmentPropDef(
        id: 'prop_side_gazebo',
        assetKey: 'env_gazebo_01',
        label: 'Çardak',
        width: 108.0,
        height: 146.0,
        spriteWidth: GameConstants.envStandardSpriteBaseSize * 1.15,
        spriteHeight: GameConstants.envStandardSpriteBaseSize * 1.15,
        placeholderColor: Color(0xFF78350F),
        borderColor: Color(0xFFFCD34D),
      ),
    ],
  );

  static const ZoneDef tasBina = ZoneDef(
    id: ZoneId.tasBina,
    name: 'Taş Bina',
    subtitle: 'Tarihi Taş Bina Koridoru',
    groundAssetKey: 'ground_zone3',
    palette: ZonePalette(
      skyTop: Color(0xFF7C2D12),
      skyBottom: Color(0xFFF59E0B),
      ground: Color(0xFF78716C),
      road: Color(0xFF44403C),
      shoulder: Color(0xFFA8A29E),
      laneLine: Color(0xFFFDE68A),
      accent: Color(0xFFFBBF24),
    ),
    zoneObstacles: [
      ObstacleDefs.vendingMachine,
      ObstacleDefs.stairRailing,
      ObstacleDefs.classroomDesk,
    ],
    commonObstacles: ObstacleDefs.commonObstacles,
    sideProps: [
      EnvironmentPropDef(
        id: 'prop_vending_side',
        assetKey: 'env_vending_01',
        label: 'Otomat',
        width: 84.0,
        height: 142.0,
        spriteWidth: GameConstants.envStandardSpriteBaseSize,
        spriteHeight: GameConstants.envStandardSpriteBaseSize,
        placeholderColor: Color(0xFF0E7490),
        borderColor: Color(0xFFCFFAFE),
      ),
      EnvironmentPropDef(
        id: 'prop_railing_side',
        assetKey: 'env_railing_01',
        label: 'Korkuluk',
        width: 88.0,
        height: 126.0,
        spriteWidth: GameConstants.envStandardSpriteBaseSize,
        spriteHeight: GameConstants.envStandardSpriteBaseSize,
        placeholderColor: Color(0xFF78716C),
        borderColor: Color(0xFFE7E5E4),
      ),
      EnvironmentPropDef(
        id: 'prop_stone_arch',
        assetKey: 'env_stone_arch',
        label: 'Taş Bina',
        width: 110.0,
        height: 175.0,
        placeholderColor: Color(0xFF9A8B7A),
        borderColor: Color(0xFFF5F0E6),
      ),
    ],
  );

  static const ZoneDef library = ZoneDef(
    id: ZoneId.library,
    name: 'Kütüphane',
    subtitle: 'YTÜ Merkez Kütüphane',
    groundAssetKey: 'ground_zone4',
    palette: ZonePalette(
      skyTop: Color(0xFF1E1B4B),
      skyBottom: Color(0xFF4338CA),
      ground: Color(0xFF312E81),
      road: Color(0xFF3F2E21),
      shoulder: Color(0xFF6B4F3B),
      laneLine: Color(0xFFE0E7FF),
      accent: Color(0xFFA78BFA),
    ),
    zoneObstacles: [
      ObstacleDefs.tallBookshelf,
      ObstacleDefs.studyDeskLow,
      ObstacleDefs.studyDeskHigh,
    ],
    commonObstacles: ObstacleDefs.commonObstacles,
    sideProps: [
      EnvironmentPropDef(
        id: 'prop_library_shelf',
        assetKey: 'env_bookshelf_01',
        label: 'Kitaplık',
        width: 98.0,
        height: 172.0,
        spriteWidth: GameConstants.envTallSpriteBaseWidth,
        spriteHeight: GameConstants.envTallSpriteBaseHeight,
        placeholderColor: Color(0xFF78350F),
        borderColor: Color(0xFFFED7AA),
      ),
      EnvironmentPropDef(
        id: 'prop_study_desk_side',
        assetKey: 'env_study_desk_01',
        label: 'Çalışma Masası',
        width: 92.0,
        height: 112.0,
        spriteWidth: GameConstants.envStandardSpriteBaseSize,
        spriteHeight: GameConstants.envStandardSpriteBaseSize,
        placeholderColor: Color(0xFF3730A3),
        borderColor: Color(0xFFC7D2FE),
      ),
      EnvironmentPropDef(
        id: 'prop_bench_library',
        assetKey: 'env_bench_01',
        label: 'Bank',
        width: 82.0,
        height: 58.0,
        spriteWidth: GameConstants.envStandardSpriteBaseSize,
        spriteHeight: GameConstants.envStandardSpriteBaseSize,
        placeholderColor: Color(0xFF065F46),
        borderColor: Color(0xFFA7F3D0),
      ),
    ],
  );

  /// The 4 zones in progression order before looping back to index 0.
  static const List<ZoneDef> orderedZones = [
    campusRoadMetro,
    ortaBahce,
    tasBina,
    library,
  ];
}
