import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:davutpasa_run/services/asset_registry.dart';
import 'package:davutpasa_run/shared/constants.dart';
import 'package:flutter_test/flutter_test.dart';

/// `drawDecorShadow` stamps a pre-rendered texture instead of building a
/// gradient shader for each roadside prop. It must look like
/// `drawBlobShadow`, and skip shadows too small to see.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const size = 64;
  const background = Color(0xFFB0B8A8);

  Future<Uint8List> paint(
    WidgetTester tester,
    void Function(Canvas canvas) draw,
  ) async {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawRect(
        Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
        Paint()..color = background,
      );
    draw(canvas);
    final picture = recorder.endRecording();
    final bytes = await tester.runAsync(() async {
      final image = await picture.toImage(size, size);
      final data = await image.toByteData();
      return data!.buffer.asUint8List();
    });
    return bytes!;
  }

  int maxChannelDiff(Uint8List a, Uint8List b) {
    var maxDiff = 0;
    for (var i = 0; i < a.length; i++) {
      maxDiff = math.max(maxDiff, (a[i] - b[i]).abs());
    }
    return maxDiff;
  }

  testWidgets('decor shadow looks like the gradient blob shadow', (
    tester,
  ) async {
    final assets = AssetRegistry();
    await tester.runAsync(() => assets.loadFromManifest());

    // Wide (roadside prop) and narrow (thin pole) shadows, both strengths.
    for (final (width, height, alpha) in const [
      (48.0, 14.0, 0.34),
      (10.0, 30.0, 0.34),
      (40.0, 40.0, 0.85),
    ]) {
      const center = Offset(32, 32);
      final reference = await paint(
        tester,
        (canvas) => AssetRegistry.drawBlobShadow(
          canvas: canvas,
          center: center,
          width: width,
          height: height,
          maxAlpha: alpha,
        ),
      );
      final stamped = await paint(
        tester,
        (canvas) => assets.drawDecorShadow(
          canvas: canvas,
          center: center,
          width: width,
          height: height,
          maxAlpha: alpha,
        ),
      );
      final plain = await paint(tester, (_) {});

      expect(
        maxChannelDiff(reference, plain),
        greaterThan(20),
        reason:
            'the reference shadow must be visible for the check to mean something',
      );
      expect(
        maxChannelDiff(stamped, reference),
        lessThanOrEqualTo(6),
        reason: 'shadow ${width}x$height differs visibly from drawBlobShadow',
      );
    }
  });

  testWidgets('decor shadows below the minimum diameter are skipped', (
    tester,
  ) async {
    final assets = AssetRegistry();
    await tester.runAsync(() => assets.loadFromManifest());
    const tiny = GameConstants.decorShadowMinDiameter - 0.5;

    final skipped = await paint(
      tester,
      (canvas) => assets.drawDecorShadow(
        canvas: canvas,
        center: const Offset(32, 32),
        width: 30,
        height: tiny,
        maxAlpha: 0.8,
      ),
    );
    expect(maxChannelDiff(skipped, await paint(tester, (_) {})), 0);
  });

  testWidgets('without a loaded texture the gradient shadow is drawn', (
    tester,
  ) async {
    final assets = AssetRegistry(); // never loaded
    void draw(Canvas canvas, {required bool decor}) {
      const args = (center: Offset(32, 32), width: 40.0, height: 2.5);
      if (decor) {
        assets.drawDecorShadow(
          canvas: canvas,
          center: args.center,
          width: args.width,
          height: args.height,
        );
      } else {
        AssetRegistry.drawBlobShadow(
          canvas: canvas,
          center: args.center,
          width: args.width,
          height: args.height,
        );
      }
    }

    expect(
      maxChannelDiff(
        await paint(tester, (c) => draw(c, decor: true)),
        await paint(tester, (c) => draw(c, decor: false)),
      ),
      0,
    );
  });
}
