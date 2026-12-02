import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../shared/constants.dart';

/// Metadata parsed from a single asset record in `assets/manifest.json`.
class ManifestAssetMeta {
  const ManifestAssetMeta({
    required this.key,
    required this.path,
    required this.type,
    required this.category,
    required this.width,
    required this.height,
    this.visibleWidth,
    this.visibleHeight,
    this.hazardClass,
    this.labelSlot,
    this.labelSlotCorners,
  });

  final String key;
  final String path;
  final String type;
  final String category;
  final double width;
  final double height;
  final double? visibleWidth;
  final double? visibleHeight;

  /// Optional contract classification (`HIGH_BLOCK`, `LOW_JUMP`, `DECOR`).
  final String? hazardClass;

  /// Optional destination sign bounding rect in source image pixel coordinates.
  final Rect? labelSlot;

  /// Optional perspective quad corners `[TL, TR, BR, BL]` in source image pixels.
  final List<Offset>? labelSlotCorners;
}

/// Metadata parsed from an animation entry in `assets/manifest.json`.
class ManifestAnimationMeta {
  const ManifestAnimationMeta({
    required this.key,
    required this.frames,
    required this.fps,
    required this.loop,
  });

  final String key;
  final List<String> frames;
  final double fps;
  final bool loop;
}

/// Loads `assets/manifest.json`, caches Flame [Sprite]s and [SpriteAnimation]s,
/// and falls back cleanly to labeled colored primitives when any asset is absent.
class AssetRegistry {
  AssetRegistry({Images? images}) : _images = images ?? Images(prefix: '');

  final Images _images;
  final Map<String, Sprite> _sprites = {};
  final Map<String, ManifestAssetMeta> _assetMeta = {};
  final Map<String, ManifestAnimationMeta> _animationMeta = {};
  bool _isLoaded = false;

  ui.Image? _decorShadowImage;
  final Paint _decorShadowPaint = Paint()..filterQuality = FilterQuality.low;

  bool get isLoaded => _isLoaded;

  /// Loads `assets/manifest.json` and preloads all image sprites referenced by it.
  /// Any missing or unreadable file is skipped without throwing.
  Future<void> loadFromManifest({
    String manifestPath = GameConstants.assetManifestPath,
  }) async {
    try {
      final rawJson = await rootBundle.loadString(manifestPath);
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return;
      }

      final animationsMap = decoded['animations'];
      if (animationsMap is Map<String, dynamic>) {
        for (final entry in animationsMap.entries) {
          final value = entry.value;
          if (value is! Map<String, dynamic>) {
            continue;
          }
          final rawFrames = value['frames'];
          if (rawFrames is! List) {
            continue;
          }
          final frames = rawFrames.whereType<String>().toList();
          if (frames.isEmpty) {
            continue;
          }
          final fps = (value['fps'] as num?)?.toDouble() ?? 8.0;
          final loop = value['loop'] as bool? ?? true;
          _animationMeta[entry.key] = ManifestAnimationMeta(
            key: entry.key,
            frames: frames,
            fps: fps > 0 ? fps : 8.0,
            loop: loop,
          );
        }
      }

      final assetsList = decoded['assets'];
      if (assetsList is List) {
        for (final item in assetsList) {
          if (item is! Map<String, dynamic>) {
            continue;
          }
          final key = item['key'] as String?;
          final path = item['path'] as String?;
          final type = item['type'] as String? ?? 'image';
          if (key == null || path == null || type != 'image') {
            continue;
          }

          Rect? labelSlot;
          List<Offset>? labelSlotCorners;
          final slotMap = item['label_slot'];
          if (slotMap is Map<String, dynamic>) {
            final sx = (slotMap['x'] as num?)?.toDouble();
            final sy = (slotMap['y'] as num?)?.toDouble();
            final sw = (slotMap['w'] as num?)?.toDouble();
            final sh = (slotMap['h'] as num?)?.toDouble();
            if (sx != null && sy != null && sw != null && sh != null) {
              labelSlot = Rect.fromLTWH(sx, sy, sw, sh);
            }
            labelSlotCorners = parseLabelSlotCorners(slotMap['corners']);
          }

          final meta = ManifestAssetMeta(
            key: key,
            path: path,
            type: type,
            category: item['category'] as String? ?? '',
            width: (item['width'] as num?)?.toDouble() ??
                GameConstants.spriteRefCanvasSmall,
            height: (item['height'] as num?)?.toDouble() ??
                GameConstants.spriteRefCanvasSmall,
            visibleWidth: (item['visible_w'] as num?)?.toDouble(),
            visibleHeight: (item['visible_h'] as num?)?.toDouble(),
            hazardClass: item['hazard_class'] as String?,
            labelSlot: labelSlot,
            labelSlotCorners: labelSlotCorners,
          );
          _assetMeta[key] = meta;

          try {
            final image = await _images.load(path);
            _sprites[key] = Sprite(image);
          } catch (_) {
            // Missing or unreadable sprite falls back to primitive rendering.
          }
        }
      }
      _isLoaded = true;
    } catch (_) {
      // Missing or malformed manifest falls back cleanly to primitive rendering.
    }
    await _buildDecorShadowImage();
  }

  /// Renders the [drawBlobShadow] gradient once at full strength, so
  /// [drawDecorShadow] can stamp it instead of building a shader per call.
  Future<void> _buildDecorShadowImage() async {
    if (_decorShadowImage != null) {
      return;
    }
    try {
      const size = GameConstants.decorShadowTextureSize;
      final rect = Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble());
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(
        rect,
        Paint()
          ..shader = const RadialGradient(
            colors: [
              Color(0xFF000000),
              Color.fromRGBO(0, 0, 0, 0.45),
              Color(0x00000000),
            ],
            stops: [0.0, 0.58, 1.0],
          ).createShader(rect),
      );
      final picture = recorder.endRecording();
      _decorShadowImage = await picture.toImage(size, size);
      picture.dispose();
    } catch (_) {
      // Without the texture, decor shadows use the gradient shader instead.
    }
  }

  /// Draws a soft radial-gradient elliptical contact shadow ("blob shadow")
  /// directly on the ground plane.
  static void drawBlobShadow({
    required Canvas canvas,
    required Offset center,
    required double width,
    required double height,
    double maxAlpha = 0.42,
  }) {
    if (width < 2.0 || height < 1.0 || maxAlpha <= 0.01) {
      return;
    }
    final clampedAlpha = maxAlpha.clamp(0.0, 0.85);
    final rect = Rect.fromCenter(center: center, width: width, height: height);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          Color.fromRGBO(0, 0, 0, clampedAlpha),
          Color.fromRGBO(0, 0, 0, clampedAlpha * 0.45),
          const Color(0x00000000),
        ],
        stops: const [0.0, 0.58, 1.0],
      ).createShader(rect);
    canvas.drawOval(rect, paint);
  }

  /// Same look as [drawBlobShadow] for the many roadside decorations, at a
  /// fraction of the cost: stamps a pre-rendered gradient texture.
  ///
  /// [drawBlobShadow]'s gradient radius is half the rect's shortest side, so
  /// the visible shadow is a disc of that diameter; the stamp reproduces it.
  /// Shadows smaller than [GameConstants.decorShadowMinDiameter] are skipped.
  void drawDecorShadow({
    required Canvas canvas,
    required Offset center,
    required double width,
    required double height,
    double maxAlpha = 0.42,
  }) {
    final image = _decorShadowImage;
    if (image == null) {
      drawBlobShadow(
        canvas: canvas,
        center: center,
        width: width,
        height: height,
        maxAlpha: maxAlpha,
      );
      return;
    }
    if (width < 2.0 || height < 1.0 || maxAlpha <= 0.01) {
      return;
    }
    final diameter = math.min(width, height);
    if (diameter < GameConstants.decorShadowMinDiameter) {
      return;
    }
    const size = GameConstants.decorShadowTextureSize;
    _decorShadowPaint.color =
        Color.fromRGBO(0, 0, 0, maxAlpha.clamp(0.0, 0.85));
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
      Rect.fromCenter(center: center, width: diameter, height: diameter),
      _decorShadowPaint,
    );
  }

  /// Resolves world-space base draw dimensions from manifest `width`/`height`
  /// (so 256x256, 256x512, 128x256, 512x512 canvases adapt automatically without
  /// hardcoded assumptions), while honoring optional [minHeight] constraints.
  Size resolveSpriteSize({
    required String assetKey,
    required double fallbackWidth,
    required double fallbackHeight,
    double? minHeight,
    double? maxWidth,
  }) {
    final meta = _assetMeta[assetKey];
    if (meta == null || meta.width <= 0 || meta.height <= 0) {
      return Size(fallbackWidth, fallbackHeight);
    }

    // Vehicles (512x512) use their lane-fitted vehicle display size; other
    // environment/decor/crowd sprites scale directly from manifest width/height.
    double w;
    double h;
    if (meta.category == 'vehicles') {
      w = fallbackWidth;
      h = fallbackHeight;
    } else {
      w = meta.width * GameConstants.manifestWorldScaleFactor;
      h = meta.height * GameConstants.manifestWorldScaleFactor;
    }

    if (minHeight != null && h < minHeight) {
      final boost = minHeight / h;
      w *= boost;
      h = minHeight;
    }
    if (maxWidth != null && w > maxWidth) {
      final shrink = maxWidth / w;
      w = maxWidth;
      h *= shrink;
    }
    return Size(w, h);
  }

  /// Parses `label_slot.corners` (`[[x0,y0], [x1,y1], [x2,y2], [x3,y3]]`) into
  /// 4 [Offset] points ordered clockwise `[TL, TR, BR, BL]`. Returns null if invalid.
  static List<Offset>? parseLabelSlotCorners(Object? rawCorners) {
    if (rawCorners is! List || rawCorners.length != 4) {
      return null;
    }
    final parsed = <Offset>[];
    for (final pt in rawCorners) {
      if (pt is! List || pt.length < 2) {
        return null;
      }
      final x = (pt[0] as num?)?.toDouble();
      final y = (pt[1] as num?)?.toDouble();
      if (x == null || y == null) {
        return null;
      }
      parsed.add(Offset(x, y));
    }
    return parsed;
  }

  /// Computes a column-major 4x4 projective homography matrix mapping the
  /// rectangle `(0, 0) -> (srcWidth, 0) -> (srcWidth, srcHeight) -> (0, srcHeight)`
  /// onto the 4 screen-space quad corners `[TL, TR, BR, BL]`.
  static Float64List? computeQuadHomography({
    required double srcWidth,
    required double srcHeight,
    required List<Offset> dstCorners,
  }) {
    if (srcWidth <= 0.0 || srcHeight <= 0.0 || dstCorners.length != 4) {
      return null;
    }

    final x0 = dstCorners[0].dx;
    final y0 = dstCorners[0].dy;
    final x1 = dstCorners[1].dx;
    final y1 = dstCorners[1].dy;
    final x2 = dstCorners[2].dx;
    final y2 = dstCorners[2].dy;
    final x3 = dstCorners[3].dx;
    final y3 = dstCorners[3].dy;

    final dx1 = x1 - x2;
    final dy1 = y1 - y2;
    final dx2 = x3 - x2;
    final dy2 = y3 - y2;
    final dx3 = x0 - x1 + x2 - x3;
    final dy3 = y0 - y1 + y2 - y3;

    final det = dx1 * dy2 - dx2 * dy1;
    if (det.abs() < 1e-6) {
      return null;
    }

    final g = (dx3 * dy2 - dx2 * dy3) / det;
    final h = (dx1 * dy3 - dx3 * dy1) / det;
    final a = x1 - x0 + g * x1;
    final b = x3 - x0 + h * x3;
    final c = x0;
    final d = y1 - y0 + g * y1;
    final e = y3 - y0 + h * y3;
    final f = y0;

    return Float64List.fromList([
      a / srcWidth,
      d / srcWidth,
      0.0,
      g / srcWidth,
      b / srcHeight,
      e / srcHeight,
      0.0,
      h / srcHeight,
      0.0,
      0.0,
      1.0,
      0.0,
      c,
      f,
      0.0,
      1.0,
    ]);
  }

  /// Registers a sprite manually under [key].
  void register(String key, Sprite sprite) {
    _sprites[key] = sprite;
  }

  /// Registers asset metadata manually under [key] (useful for unit tests).
  void registerMeta(ManifestAssetMeta meta) {
    _assetMeta[meta.key] = meta;
  }

  /// Returns the loaded sprite for [key], or null if unavailable.
  Sprite? getSprite(String key) => _sprites[key];

  /// Returns manifest metadata for [key], or null if unavailable.
  ManifestAssetMeta? getMeta(String key) => _assetMeta[key];

  /// Returns true if a sprite has been loaded for [key].
  bool hasSprite(String key) => _sprites.containsKey(key);

  /// Creates a [SpriteAnimation] from manifest frames, fps, and loop settings.
  SpriteAnimation? createAnimation(String animationKey) {
    final meta = _animationMeta[animationKey];
    if (meta == null) {
      return null;
    }
    final frameSprites = <Sprite>[];
    for (final frameKey in meta.frames) {
      final sprite = _sprites[frameKey];
      if (sprite == null) {
        return null;
      }
      frameSprites.add(sprite);
    }
    if (frameSprites.isEmpty) {
      return null;
    }
    return SpriteAnimation.spriteList(
      frameSprites,
      stepTime: 1.0 / meta.fps,
      loop: meta.loop,
    );
  }

  /// Renders a loaded sprite with [Anchor.bottomCenter] at ([anchorX], [anchorY])
  /// scaled by perspective [scale], or falls back to a labeled colored primitive.
  ///
  /// Supports optional [opacity] (spawn fade-in), [fogColor]/[fogFactor] (depth fog),
  /// and [horizontalScale] (spin illusion for collectibles).
  Rect renderAnchoredEntity({
    required Canvas canvas,
    required String assetKey,
    required double anchorX,
    required double anchorY,
    required double spriteWidth,
    required double spriteHeight,
    required double placeholderWidth,
    required double placeholderHeight,
    required Color placeholderColor,
    required Color borderColor,
    required String label,
    required double scale,
    double cornerRadius = 8.0,
    Sprite? overrideSprite,
    double opacity = 1.0,
    Color? fogColor,
    double fogFactor = 0.0,
    double horizontalScale = 1.0,
  }) {
    final clampedOpacity = opacity.clamp(0.0, 1.0);
    if (clampedOpacity <= 0.01) {
      return Rect.fromLTWH(anchorX, anchorY, 0, 0);
    }

    final sprite = overrideSprite ?? _sprites[assetKey];
    if (sprite != null) {
      final drawW = spriteWidth * scale * horizontalScale;
      final drawH = spriteHeight * scale;
      Paint? overridePaint;
      if (clampedOpacity < 0.99 || (fogColor != null && fogFactor > 0.01)) {
        overridePaint = Paint()
          ..color = Color.fromRGBO(255, 255, 255, clampedOpacity);
        if (fogColor != null && fogFactor > 0.01) {
          overridePaint.colorFilter = ColorFilter.mode(
            fogColor.withValues(alpha: fogFactor.clamp(0.0, 0.85)),
            BlendMode.srcATop,
          );
        }
      }

      sprite.render(
        canvas,
        position: Vector2(anchorX, anchorY),
        size: Vector2(drawW, drawH),
        anchor: Anchor.bottomCenter,
        overridePaint: overridePaint,
      );
      return Rect.fromLTWH(
        anchorX - drawW * 0.5,
        anchorY - drawH,
        drawW,
        drawH,
      );
    }

    final drawW = placeholderWidth * scale * horizontalScale;
    final drawH = placeholderHeight * scale;
    final bounds = Rect.fromLTWH(
      anchorX - drawW * 0.5,
      anchorY - drawH,
      drawW,
      drawH,
    );

    final blendedFill = (fogColor != null && fogFactor > 0.01)
        ? (Color.lerp(placeholderColor, fogColor, fogFactor.clamp(0.0, 0.85)) ??
            placeholderColor)
        : placeholderColor;
    final blendedBorder = (fogColor != null && fogFactor > 0.01)
        ? (Color.lerp(borderColor, fogColor, fogFactor.clamp(0.0, 0.85)) ??
            borderColor)
        : borderColor;

    _renderPlaceholder(
      canvas: canvas,
      bounds: bounds,
      placeholderColor: blendedFill.withValues(alpha: clampedOpacity),
      borderColor: blendedBorder.withValues(alpha: clampedOpacity),
      label: label,
      scale: scale,
      cornerRadius: cornerRadius,
      textOpacity: clampedOpacity,
    );
    return bounds;
  }

  /// Renders a vehicle destination label ("41AT", "RİNG", "M1A") inside the
  /// manifest-defined perspective `label_slot.corners` quad using a projective
  /// homography, falling back to flat `x, y, w, h` rect when `corners` is absent.
  void renderVehicleLabelSlot({
    required Canvas canvas,
    required String assetKey,
    required Rect renderedBounds,
    required String labelText,
    required double scale,
    double opacity = 1.0,
  }) {
    final meta = _assetMeta[assetKey];
    if (meta == null || meta.width <= 0 || meta.height <= 0 || opacity <= 0.05) {
      return;
    }

    final scaleX = renderedBounds.width / meta.width;
    final scaleY = renderedBounds.height / meta.height;

    final rawCorners = meta.labelSlotCorners;
    if (rawCorners != null && rawCorners.length == 4) {
      final dstCorners = [
        for (final pt in rawCorners)
          Offset(
            renderedBounds.left + pt.dx * scaleX,
            renderedBounds.top + pt.dy * scaleY,
          ),
      ];

      final topWidth = (dstCorners[1] - dstCorners[0]).distance;
      final leftHeight = (dstCorners[3] - dstCorners[0]).distance;
      final rightHeight = (dstCorners[2] - dstCorners[1]).distance;
      final avgHeight = (leftHeight + rightHeight) * 0.5;

      if (topWidth < 10.0 || avgHeight < 3.5) {
        return;
      }

      const canonicalHeight = 48.0;
      final aspect = (topWidth / math.max(1.0, avgHeight)).clamp(1.2, 8.0);
      final canonicalWidth = canonicalHeight * aspect;

      final homography = computeQuadHomography(
        srcWidth: canonicalWidth,
        srcHeight: canonicalHeight,
        dstCorners: dstCorners,
      );
      if (homography != null) {
        canvas.save();
        canvas.transform(homography);

        final panelRect = Rect.fromLTWH(0, 0, canonicalWidth, canonicalHeight);
        canvas.drawRRect(
          RRect.fromRectAndRadius(panelRect, const Radius.circular(6.0)),
          Paint()..color = const Color(0xD90F172A).withValues(alpha: 0.85 * opacity),
        );

        final textPainter = TextPainter(
          text: TextSpan(
            text: labelText,
            style: TextStyle(
              color: const Color(0xFFFEF08A).withValues(alpha: opacity),
              fontSize: 32.0,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.4,
            ),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout(maxWidth: canonicalWidth - 8.0);

        final textOffset = Offset(
          (canonicalWidth - textPainter.width) * 0.5,
          (canonicalHeight - textPainter.height) * 0.5,
        );
        textPainter.paint(canvas, textOffset);
        canvas.restore();
        return;
      }
    }

    // Fallback: flat x, y, w, h bounding rectangle when corners are absent.
    final slot = meta.labelSlot;
    if (slot == null) {
      return;
    }
    final slotRect = Rect.fromLTWH(
      renderedBounds.left + slot.left * scaleX,
      renderedBounds.top + slot.top * scaleY,
      slot.width * scaleX,
      slot.height * scaleY,
    );
    if (slotRect.width < 10.0 || slotRect.height < 3.5) {
      return;
    }

    final pillRadius = Radius.circular((3.0 * scale).clamp(1.0, 5.0));
    canvas.drawRRect(
      RRect.fromRectAndRadius(slotRect, pillRadius),
      Paint()..color = const Color(0xD90F172A).withValues(alpha: 0.85 * opacity),
    );

    final fontSize = (slotRect.height * 0.78).clamp(5.0, 22.0);
    final textPainter = TextPainter(
      text: TextSpan(
        text: labelText,
        style: TextStyle(
          color: const Color(0xFFFEF08A).withValues(alpha: opacity),
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          letterSpacing: (0.8 * scale).clamp(0.2, 1.2),
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: slotRect.width);

    final textOffset = Offset(
      slotRect.center.dx - textPainter.width * 0.5,
      slotRect.center.dy - textPainter.height * 0.5,
    );
    textPainter.paint(canvas, textOffset);
  }

  void _renderPlaceholder({
    required Canvas canvas,
    required Rect bounds,
    required Color placeholderColor,
    required Color borderColor,
    required String label,
    required double scale,
    required double cornerRadius,
    required double textOpacity,
  }) {
    final radius = Radius.circular(cornerRadius * scale.clamp(0.25, 1.5));
    final rrect = RRect.fromRectAndRadius(bounds, radius);

    final fillPaint = Paint()
      ..color = placeholderColor
      ..style = PaintingStyle.fill;
    canvas.drawRRect(rrect, fillPaint);

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (2.0 * scale).clamp(0.8, 3.0);
    canvas.drawRRect(rrect, borderPaint);

    if (bounds.width >= 26.0 && bounds.height >= 16.0 && textOpacity > 0.15) {
      final fontSize = (12.0 * scale).clamp(7.0, 14.0);
      final textPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: Color.fromRGBO(255, 255, 255, textOpacity),
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            shadows: [
              Shadow(
                color: Color.fromRGBO(0, 0, 0, 0.65 * textOpacity),
                offset: const Offset(0, 1),
                blurRadius: 2,
              ),
            ],
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        maxLines: 2,
        ellipsis: '…',
      )..layout(maxWidth: (bounds.width - 6.0).clamp(16.0, 220.0));

      final textOffset = Offset(
        bounds.center.dx - textPainter.width * 0.5,
        bounds.center.dy - textPainter.height * 0.5,
      );
      textPainter.paint(canvas, textOffset);
    }
  }
}
