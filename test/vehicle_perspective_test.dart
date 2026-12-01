import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:davutpasa_run/services/asset_registry.dart';
import 'package:davutpasa_run/data/obstacle_defs.dart';
import 'package:davutpasa_run/entities/obstacle.dart';
import 'package:flutter_test/flutter_test.dart';

Offset _applyHomography(Float64List m, Offset pt) {
  final x = pt.dx;
  final y = pt.dy;
  final rx = m[0] * x + m[4] * y + m[12];
  final ry = m[1] * x + m[5] * y + m[13];
  final rw = m[3] * x + m[7] * y + m[15];
  return Offset(rx / rw, ry / rw);
}

void main() {
  group('Lane-based vehicle sprite selection', () {
    test('selects _front_left, _front, and _front_right by spawn lane', () {
      for (final def in [
        ObstacleDefs.bus41AT,
        ObstacleDefs.campusRing,
        ObstacleDefs.metroM1A,
      ]) {
        final left = ObstacleEntity(def: def, lane: -1, z: 50);
        final center = ObstacleEntity(def: def, lane: 0, z: 50);
        final right = ObstacleEntity(def: def, lane: 1, z: 50);

        expect(left.preferredAssetKey, '${def.assetKey}_left');
        expect(center.preferredAssetKey, def.assetKey);
        expect(right.preferredAssetKey, '${def.assetKey}_right');
      }
    });

    test('falls back to *_front when lane-specific sprite is missing from registry', () {
      final registry = AssetRegistry();
      final leftBus = ObstacleEntity(def: ObstacleDefs.bus41AT, lane: -1, z: 50);

      // Neither _front_left nor _front loaded -> resolves to base *_front key (which falls back to primitive).
      expect(leftBus.resolveAssetKey(registry), ObstacleDefs.bus41AT.assetKey);
    });
  });

  group('Perspective label_slot.corners homography & fallback', () {
    test('computeQuadHomography maps all 4 source corners onto target quad', () {
      const srcW = 200.0;
      const srcH = 48.0;
      const dst = [
        Offset(85, 214), // TL
        Offset(283, 230), // TR
        Offset(283, 271), // BR
        Offset(87, 252), // BL
      ];

      final m = AssetRegistry.computeQuadHomography(
        srcWidth: srcW,
        srcHeight: srcH,
        dstCorners: dst,
      );
      expect(m, isNotNull);

      final mappedTL = _applyHomography(m!, const Offset(0, 0));
      final mappedTR = _applyHomography(m, const Offset(srcW, 0));
      final mappedBR = _applyHomography(m, const Offset(srcW, srcH));
      final mappedBL = _applyHomography(m, const Offset(0, srcH));

      expect(mappedTL.dx, closeTo(dst[0].dx, 0.01));
      expect(mappedTL.dy, closeTo(dst[0].dy, 0.01));
      expect(mappedTR.dx, closeTo(dst[1].dx, 0.01));
      expect(mappedTR.dy, closeTo(dst[1].dy, 0.01));
      expect(mappedBR.dx, closeTo(dst[2].dx, 0.01));
      expect(mappedBR.dy, closeTo(dst[2].dy, 0.01));
      expect(mappedBL.dx, closeTo(dst[3].dx, 0.01));
      expect(mappedBL.dy, closeTo(dst[3].dy, 0.01));
    });

    test('manifest corners for all 3 vehicles have nearer edge larger on front_left and front_right', () {
      final manifestFile = File('assets/manifest.json');
      expect(manifestFile.existsSync(), isTrue);

      final decoded =
          jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
      final assets = (decoded['assets'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final byKey = {
        for (final a in assets) a['key'] as String: a,
      };

      for (final base in ['veh_bus_41at', 'veh_bus_ring', 'veh_metro_m1a']) {
        final leftEntry = byKey['${base}_front_left']!;
        final leftCorners = AssetRegistry.parseLabelSlotCorners(
          (leftEntry['label_slot'] as Map<String, dynamic>)['corners'],
        )!;
        final leftFarHeight = (leftCorners[3] - leftCorners[0]).distance;
        final leftNearHeight = (leftCorners[2] - leftCorners[1]).distance;
        expect(
          leftNearHeight,
          greaterThan(leftFarHeight),
          reason: '${base}_front_left right (nearer) edge must be taller than left (farther) edge',
        );

        final rightEntry = byKey['${base}_front_right']!;
        final rightCorners = AssetRegistry.parseLabelSlotCorners(
          (rightEntry['label_slot'] as Map<String, dynamic>)['corners'],
        )!;
        final rightNearHeight = (rightCorners[3] - rightCorners[0]).distance;
        final rightFarHeight = (rightCorners[2] - rightCorners[1]).distance;
        expect(
          rightNearHeight,
          greaterThan(rightFarHeight),
          reason: '${base}_front_right left (nearer) edge must be taller than right (farther) edge',
        );
      }
    });

    test('renderVehicleLabelSlot falls back cleanly to flat x,y,w,h when corners are absent', () {
      final registry = AssetRegistry();
      registry.registerMeta(
        const ManifestAssetMeta(
          key: 'veh_legacy_front',
          path: 'assets/images/vehicles/veh_legacy_front.png',
          type: 'image',
          category: 'vehicles',
          width: 512,
          height: 512,
          labelSlot: Rect.fromLTWH(150, 200, 200, 44),
          labelSlotCorners: null,
        ),
      );

      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      expect(
        () => registry.renderVehicleLabelSlot(
          canvas: canvas,
          assetKey: 'veh_legacy_front',
          renderedBounds: const Rect.fromLTWH(100, 100, 160, 160),
          labelText: '41AT',
          scale: 1.0,
        ),
        returnsNormally,
      );
      recorder.endRecording().dispose();
    });
  });
}
