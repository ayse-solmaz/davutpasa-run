import 'package:flutter/animation.dart';

import '../data/zone_defs.dart';
import '../shared/constants.dart';

/// Manages Davutpasa Campus zone progression, smooth palette transitions,
/// loop speed-step increments, and short zone notification banners.
class ZoneManager {
  ZoneManager({
    List<ZoneDef>? zones,
    this.zoneLengthMeters = GameConstants.zoneLengthMeters,
    this.paletteTransitionDuration =
        GameConstants.zonePaletteTransitionDuration,
    this.bannerDuration = GameConstants.zoneBannerDuration,
  }) : _zones = zones ?? ZoneDefs.orderedZones {
    _previousPalette = _zones.first.palette;
    _displayPalette = _zones.first.palette;
    _triggerBanner(
      title: _zones.first.name,
      subtitle: _zones.first.subtitle,
    );
  }

  final List<ZoneDef> _zones;
  final double zoneLengthMeters;
  final double paletteTransitionDuration;
  final double bannerDuration;

  int _currentZoneIndex = 0;
  int _previousZoneIndex = 0;
  int _loopCount = 0;

  late ZonePalette _previousPalette;
  late ZonePalette _displayPalette;
  double _paletteTransitionElapsed = 0.0;
  bool _isTransitioningPalette = false;

  String _bannerTitle = '';
  String _bannerSubtitle = '';
  double _bannerRemaining = 0.0;

  ZoneDef get currentZone => _zones[_currentZoneIndex];
  ZoneDef get previousZone => _zones[_previousZoneIndex];
  int get currentZoneIndex => _currentZoneIndex;
  int get loopCount => _loopCount;

  /// Normalized 0..1 cross-fade progress between [previousZone] and [currentZone].
  double get transitionProgress => _isTransitioningPalette
      ? (_paletteTransitionElapsed / paletteTransitionDuration).clamp(0.0, 1.0)
      : 1.0;

  /// Speed multiplier granted by completed full 4-zone loops.
  double get loopSpeedMultiplier =>
      1.0 + _loopCount * GameConstants.zoneLoopSpeedMultiplierStep;

  /// Current blended palette used by the renderer.
  ZonePalette get displayPalette => _displayPalette;

  String get bannerTitle => _bannerTitle;
  String get bannerSubtitle => _bannerSubtitle;
  bool get isBannerVisible => _bannerRemaining > 0.0;

  /// Normalized banner opacity (0..1) with quick fade-in and fade-out.
  double get bannerOpacity {
    if (_bannerRemaining <= 0.0) {
      return 0.0;
    }
    final elapsed = bannerDuration - _bannerRemaining;
    const fadeEdge = 0.3;
    if (elapsed < fadeEdge) {
      return (elapsed / fadeEdge).clamp(0.0, 1.0);
    }
    if (_bannerRemaining < fadeEdge) {
      return (_bannerRemaining / fadeEdge).clamp(0.0, 1.0);
    }
    return 1.0;
  }

  /// Updates active zone from [distanceMeters] and advances visual transitions.
  void update({
    required double distanceMeters,
    required double dt,
  }) {
    final safeDistance = distanceMeters < 0.0 ? 0.0 : distanceMeters;
    final totalSteps = (safeDistance / zoneLengthMeters).floor();
    final targetZoneIndex = totalSteps % _zones.length;
    final targetLoopCount = totalSteps ~/ _zones.length;

    if (targetZoneIndex != _currentZoneIndex || targetLoopCount != _loopCount) {
      final wrappedNewLoop = targetLoopCount > _loopCount;
      _previousZoneIndex = _currentZoneIndex;
      _currentZoneIndex = targetZoneIndex;
      _loopCount = targetLoopCount;

      _previousPalette = _displayPalette;
      _paletteTransitionElapsed = 0.0;
      _isTransitioningPalette = true;

      final zone = currentZone;
      final subtitle = wrappedNewLoop
          ? '${GameConstants.zoneLoopNoticePrefix} ${_loopCount + 1} • ${GameConstants.zoneLoopSpeedUpSuffix}'
          : zone.subtitle;
      _triggerBanner(title: zone.name, subtitle: subtitle);
    }

    if (_isTransitioningPalette) {
      _paletteTransitionElapsed += dt;
      final rawT =
          (_paletteTransitionElapsed / paletteTransitionDuration).clamp(0.0, 1.0);
      final curvedT = Curves.easeInOut.transform(rawT);
      _displayPalette = ZonePalette.lerp(
        _previousPalette,
        currentZone.palette,
        curvedT,
      );
      if (rawT >= 1.0) {
        _displayPalette = currentZone.palette;
        _isTransitioningPalette = false;
      }
    }

    if (_bannerRemaining > 0.0) {
      _bannerRemaining = (_bannerRemaining - dt).clamp(0.0, bannerDuration);
    }
  }

  void _triggerBanner({
    required String title,
    required String subtitle,
  }) {
    _bannerTitle = title;
    _bannerSubtitle = subtitle;
    _bannerRemaining = bannerDuration;
  }

  /// Resets back to Zone 1 (M1A Davutpaşa Metro Çıkışı) for a new run.
  void reset() {
    _currentZoneIndex = 0;
    _previousZoneIndex = 0;
    _loopCount = 0;
    _previousPalette = _zones.first.palette;
    _displayPalette = _zones.first.palette;
    _paletteTransitionElapsed = 0.0;
    _isTransitioningPalette = false;
    _triggerBanner(
      title: _zones.first.name,
      subtitle: _zones.first.subtitle,
    );
  }
}
