import 'dart:math' as math;

import '../data/zone_defs.dart';
import '../entities/environment_prop.dart';
import '../shared/constants.dart';

/// Owns the multi-layer roadside decoration props (inner sidewalk, mid
/// landscape, outer facades, and wide-viewport outer bands) plus zone
/// transition gates that scroll toward the player.
class SidePropSystem {
  SidePropSystem({math.Random? random}) : _random = random ?? math.Random();

  final math.Random _random;
  final List<EnvironmentPropEntity> _props = [];

  double _viewportWidthInLanes = 4.0;
  double _innerDist = 0.0;
  double _fenceDist = 0.0;
  double _midDist = 0.0;
  double _outerDist = 0.0;
  double _wideBand1Dist = 0.0;
  double _wideBand2Dist = 0.0;

  /// Live props, read by the renderer for depth sorting.
  List<EnvironmentPropEntity> get props => _props;

  /// Current viewport width measured in logical lane widths.
  double get viewportWidthInLanes => _viewportWidthInLanes;

  /// Updates the viewport width ratio (`viewportWidth / laneSpacing`) so wide
  /// screens automatically populate extra outer backdrop bands (`±5.5`, `±7.2`).
  void setViewportWidthInLanes(double lanes, {ZoneDef? zone}) {
    final normalized = lanes.clamp(2.0, 24.0);
    final prevWide1 = _needsWideBand1(_viewportWidthInLanes);
    final prevWide2 = _needsWideBand2(_viewportWidthInLanes);
    _viewportWidthInLanes = normalized;

    if (zone != null) {
      if (!prevWide1 && _needsWideBand1(_viewportWidthInLanes)) {
        _seedBand(
          defs: _outerCatalog(zone),
          laneMin: GameConstants.sidePropWideBand1Lane - 0.25,
          laneMax: GameConstants.sidePropWideBand1Lane + 0.35,
          spacing: zone.outerPropSpacingZ,
          zPhaseOffset: zone.outerPropSpacingZ * 0.35,
        );
      }
      if (!prevWide2 && _needsWideBand2(_viewportWidthInLanes)) {
        _seedBand(
          defs: _outerCatalog(zone),
          laneMin: GameConstants.sidePropWideBand2Lane - 0.35,
          laneMax: GameConstants.sidePropWideBand2Lane + 0.45,
          spacing: zone.outerPropSpacingZ * 1.15,
          zPhaseOffset: zone.outerPropSpacingZ * 0.65,
        );
      }
    }
  }

  bool _needsWideBand1(double widthInLanes) =>
      widthInLanes > GameConstants.wideViewportExtraLayer1ThresholdLanes;

  bool _needsWideBand2(double widthInLanes) =>
      widthInLanes > GameConstants.wideViewportExtraLayer2ThresholdLanes;

  List<EnvironmentPropDef> _midCatalog(ZoneDef zone) =>
      zone.midProps.isNotEmpty ? zone.midProps : zone.sideProps;

  List<EnvironmentPropDef> _outerCatalog(ZoneDef zone) =>
      zone.outerProps.isNotEmpty ? zone.outerProps : _midCatalog(zone);

  /// Clears all props and fills the visible road across all active depth layers.
  void seed(ZoneDef zone, {double? viewportWidthInLanes}) {
    if (viewportWidthInLanes != null) {
      _viewportWidthInLanes = viewportWidthInLanes.clamp(2.0, 24.0);
    }
    _props.clear();

    // Layer 1: Inner sidewalk (`±2.25..2.60`, spacing 7.5 m)
    _seedBand(
      defs: zone.sideProps,
      laneMin: GameConstants.sidePropInnerLaneMin,
      laneMax: GameConstants.sidePropInnerLaneMax,
      spacing: GameConstants.sidePropSpacingZ,
      zPhaseOffset: 0.0,
    );

    // Optional continuous border fence (e.g. Zone 1 `deco_campus_fence_01`)
    final fence = zone.fenceProp;
    if (fence != null && zone.fenceSpacingZ > 0.0) {
      for (var z = zone.fenceSpacingZ;
          z <= GameConstants.sidePropSpawnZ;
          z += zone.fenceSpacingZ) {
        _spawnFencePair(fence, z);
      }
    }

    // Layer 2: Mid landscape (`±3.50..4.30`, spacing 10.0 m)
    _seedBand(
      defs: _midCatalog(zone),
      laneMin: GameConstants.sidePropMidLaneMin,
      laneMax: GameConstants.sidePropMidLaneMax,
      spacing: GameConstants.sidePropMidSpacingZ,
      zPhaseOffset: GameConstants.sidePropMidSpacingZ * 0.25,
    );

    // Layer 3: Outer facades / colonnades / library walls (`±5.20..6.20`)
    _seedBand(
      defs: _outerCatalog(zone),
      laneMin: GameConstants.sidePropOuterLaneMin,
      laneMax: GameConstants.sidePropOuterLaneMax,
      spacing: zone.outerPropSpacingZ,
      zPhaseOffset: zone.outerPropSpacingZ * 0.15,
    );

    // Extra wide-viewport outer bands (`±5.5`, `±7.2`) for landscape / desktop
    if (_needsWideBand1(_viewportWidthInLanes)) {
      _seedBand(
        defs: _outerCatalog(zone),
        laneMin: GameConstants.sidePropWideBand1Lane - 0.25,
        laneMax: GameConstants.sidePropWideBand1Lane + 0.35,
        spacing: zone.outerPropSpacingZ,
        zPhaseOffset: zone.outerPropSpacingZ * 0.35,
      );
    }
    if (_needsWideBand2(_viewportWidthInLanes)) {
      _seedBand(
        defs: _outerCatalog(zone),
        laneMin: GameConstants.sidePropWideBand2Lane - 0.35,
        laneMax: GameConstants.sidePropWideBand2Lane + 0.45,
        spacing: zone.outerPropSpacingZ * 1.15,
        zPhaseOffset: zone.outerPropSpacingZ * 0.65,
      );
    }

    _innerDist = GameConstants.sidePropSpacingZ;
    _fenceDist = zone.fenceSpacingZ;
    _midDist = GameConstants.sidePropMidSpacingZ;
    _outerDist = zone.outerPropSpacingZ;
    _wideBand1Dist = zone.outerPropSpacingZ;
    _wideBand2Dist = zone.outerPropSpacingZ * 1.15;
  }

  /// Adds [zone]'s transition gate in the road center at depth [z].
  void addTransitionGate(ZoneDef zone, {required double z}) {
    _props.add(
      EnvironmentPropEntity(def: zone.transitionGate, lane: 0.0, z: z),
    );
  }

  /// Scrolls props, despawns passed ones, and spawns new staggered pairs across
  /// all active layers for [zone].
  void update({
    required double dt,
    required double worldSpeed,
    required double deltaDistance,
    required ZoneDef zone,
  }) {
    for (final prop in _props) {
      prop.update(dt, worldSpeed);
    }
    _props.removeWhere((p) => p.z < GameConstants.sidePropDespawnZ);

    // Layer 1 (inner)
    _innerDist -= deltaDistance;
    while (_innerDist <= 0.0) {
      _spawnStaggeredPair(
        defs: zone.sideProps,
        laneMin: GameConstants.sidePropInnerLaneMin,
        laneMax: GameConstants.sidePropInnerLaneMax,
        z: GameConstants.sidePropSpawnZ,
        halfStepZ: GameConstants.sidePropSpacingZ * 0.5,
      );
      _innerDist += GameConstants.sidePropSpacingZ;
    }

    // Continuous outer-sidewalk fence (e.g. Zone 1 `deco_campus_fence_01`)
    final fence = zone.fenceProp;
    if (fence != null && zone.fenceSpacingZ > 0.0) {
      _fenceDist -= deltaDistance;
      while (_fenceDist <= 0.0) {
        _spawnFencePair(fence, GameConstants.sidePropSpawnZ);
        _fenceDist += zone.fenceSpacingZ;
      }
    }

    // Layer 2 (mid)
    _midDist -= deltaDistance;
    while (_midDist <= 0.0) {
      _spawnStaggeredPair(
        defs: _midCatalog(zone),
        laneMin: GameConstants.sidePropMidLaneMin,
        laneMax: GameConstants.sidePropMidLaneMax,
        z: GameConstants.sidePropSpawnZ,
        halfStepZ: GameConstants.sidePropMidSpacingZ * 0.5,
      );
      _midDist += GameConstants.sidePropMidSpacingZ;
    }

    // Layer 3 (outer)
    final outerSpacing = zone.outerPropSpacingZ;
    _outerDist -= deltaDistance;
    while (_outerDist <= 0.0) {
      _spawnStaggeredPair(
        defs: _outerCatalog(zone),
        laneMin: GameConstants.sidePropOuterLaneMin,
        laneMax: GameConstants.sidePropOuterLaneMax,
        z: GameConstants.sidePropSpawnZ,
        halfStepZ: outerSpacing * 0.5,
      );
      _outerDist += outerSpacing;
    }

    // Wide-viewport extra band 1 (`±5.5`)
    if (_needsWideBand1(_viewportWidthInLanes)) {
      _wideBand1Dist -= deltaDistance;
      while (_wideBand1Dist <= 0.0) {
        _spawnStaggeredPair(
          defs: _outerCatalog(zone),
          laneMin: GameConstants.sidePropWideBand1Lane - 0.25,
          laneMax: GameConstants.sidePropWideBand1Lane + 0.35,
          z: GameConstants.sidePropSpawnZ,
          halfStepZ: outerSpacing * 0.5,
        );
        _wideBand1Dist += outerSpacing;
      }
    }

    // Wide-viewport extra band 2 (`±7.2`)
    if (_needsWideBand2(_viewportWidthInLanes)) {
      final wide2Spacing = outerSpacing * 1.15;
      _wideBand2Dist -= deltaDistance;
      while (_wideBand2Dist <= 0.0) {
        _spawnStaggeredPair(
          defs: _outerCatalog(zone),
          laneMin: GameConstants.sidePropWideBand2Lane - 0.35,
          laneMax: GameConstants.sidePropWideBand2Lane + 0.45,
          z: GameConstants.sidePropSpawnZ,
          halfStepZ: wide2Spacing * 0.5,
        );
        _wideBand2Dist += wide2Spacing;
      }
    }
  }

  void _seedBand({
    required List<EnvironmentPropDef> defs,
    required double laneMin,
    required double laneMax,
    required double spacing,
    required double zPhaseOffset,
  }) {
    if (defs.isEmpty || spacing <= 0.0) {
      return;
    }
    final halfStep = spacing * 0.5;
    for (var z = spacing + zPhaseOffset;
        z <= GameConstants.sidePropSpawnZ;
        z += spacing) {
      _spawnStaggeredPair(
        defs: defs,
        laneMin: laneMin,
        laneMax: laneMax,
        z: z,
        halfStepZ: halfStep,
      );
    }
  }

  /// Spawns a left/right prop pair with the right prop staggered by [halfStepZ]
  /// to break left-right visual symmetry.
  void _spawnStaggeredPair({
    required List<EnvironmentPropDef> defs,
    required double laneMin,
    required double laneMax,
    required double z,
    required double halfStepZ,
  }) {
    if (defs.isEmpty) {
      return;
    }
    final leftDef = defs[_random.nextInt(defs.length)];
    final rightDef = defs[_random.nextInt(defs.length)];
    final leftLane = -(laneMin + _random.nextDouble() * (laneMax - laneMin));
    final rightLane = laneMin + _random.nextDouble() * (laneMax - laneMin);
    final rightZ = (z - halfStepZ).clamp(
      GameConstants.sidePropDespawnZ + 2.0,
      GameConstants.sidePropSpawnZ,
    );

    _props
      ..add(EnvironmentPropEntity(def: leftDef, lane: leftLane, z: z))
      ..add(EnvironmentPropEntity(def: rightDef, lane: rightLane, z: rightZ));
  }

  void _spawnFencePair(EnvironmentPropDef fence, double z) {
    _props
      ..add(
        EnvironmentPropEntity(
          def: fence,
          lane: -GameConstants.sidePropFenceLane,
          z: z,
        ),
      )
      ..add(
        EnvironmentPropEntity(
          def: fence,
          lane: GameConstants.sidePropFenceLane,
          z: z,
        ),
      );
  }
}
