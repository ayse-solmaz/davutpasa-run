import 'dart:convert';

import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../core/constants.dart';

/// Metadata parsed from a single asset record in `assets/manifest.json`.
class ManifestAssetMeta {
  const ManifestAssetMeta({
    required this.key,
    required this.path,
    required this.type,
    required this.category,
    required this.width,
    required this.height,
    this.labelSlot,
  });

  final String key;
  final String path;
  final String type;
  final String category;
  final double width;
  final double height;

  /// Optional destination sign rectangle in source image pixel coordinates.
  final Rect? labelSlot;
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
          // Skip Phase 3+ binbin animations during Phase 2.
          if (value['animation'] == 'binbin') {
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
          final slotMap = item['label_slot'];
          if (slotMap is Map<String, dynamic>) {
            final sx = (slotMap['x'] as num?)?.toDouble();
            final sy = (slotMap['y'] as num?)?.toDouble();
            final sw = (slotMap['w'] as num?)?.toDouble();
            final sh = (slotMap['h'] as num?)?.toDouble();
            if (sx != null && sy != null && sw != null && sh != null) {
              labelSlot = Rect.fromLTWH(sx, sy, sw, sh);
            }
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
            labelSlot: labelSlot,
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
  }

  /// Registers a sprite manually under [key].
  void register(String key, Sprite sprite) {
    _sprites[key] = sprite;
  }

  /// Returns the loaded sprite for [key], or null if unavailable.
  Sprite? getSprite(String key) => _sprites[key];

  /// Returns manifest metadata for [key], or null if unavailable.
  ManifestAssetMeta? getMeta(String key) => _assetMeta[key];

  /// Returns true if a sprite has been loaded for [key].
  bool hasSprite(String key) => _sprites.containsKey(key);

  /// Creates a [SpriteAnimation] from manifest frames, fps, and loop settings.
  /// Returns null if the animation or any of its frame sprites are missing.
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
  /// Returns the screen-space [Rect] where the sprite or placeholder was drawn.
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
  }) {
    final sprite = overrideSprite ?? _sprites[assetKey];
    if (sprite != null) {
      final drawW = spriteWidth * scale;
      final drawH = spriteHeight * scale;
      sprite.render(
        canvas,
        position: Vector2(anchorX, anchorY),
        size: Vector2(drawW, drawH),
        anchor: Anchor.bottomCenter,
      );
      return Rect.fromLTWH(
        anchorX - drawW * 0.5,
        anchorY - drawH,
        drawW,
        drawH,
      );
    }

    final drawW = placeholderWidth * scale;
    final drawH = placeholderHeight * scale;
    final bounds = Rect.fromLTWH(
      anchorX - drawW * 0.5,
      anchorY - drawH,
      drawW,
      drawH,
    );
    _renderPlaceholder(
      canvas: canvas,
      bounds: bounds,
      placeholderColor: placeholderColor,
      borderColor: borderColor,
      label: label,
      scale: scale,
      cornerRadius: cornerRadius,
    );
    return bounds;
  }

  /// Renders a vehicle destination label ("41AT", "RİNG", "M1A") inside the
  /// manifest-defined `label_slot` scaled to [renderedBounds].
  void renderVehicleLabelSlot({
    required Canvas canvas,
    required String assetKey,
    required Rect renderedBounds,
    required String labelText,
    required double scale,
  }) {
    final meta = _assetMeta[assetKey];
    final slot = meta?.labelSlot;
    if (meta == null || slot == null || meta.width <= 0 || meta.height <= 0) {
      return;
    }

    final scaleX = renderedBounds.width / meta.width;
    final scaleY = renderedBounds.height / meta.height;
    final slotRect = Rect.fromLTWH(
      renderedBounds.left + slot.left * scaleX,
      renderedBounds.top + slot.top * scaleY,
      slot.width * scaleX,
      slot.height * scaleY,
    );

    if (slotRect.width < 10.0 || slotRect.height < 3.5) {
      return;
    }

    // Dark LED sign backing ensures high contrast on both light (41AT) and dark vehicles.
    final pillRadius = Radius.circular((3.0 * scale).clamp(1.0, 5.0));
    canvas.drawRRect(
      RRect.fromRectAndRadius(slotRect, pillRadius),
      Paint()..color = const Color(0xD90F172A),
    );

    final fontSize = (slotRect.height * 0.78).clamp(5.0, 22.0);
    final textPainter = TextPainter(
      text: TextSpan(
        text: labelText,
        style: TextStyle(
          color: const Color(0xFFFEF08A),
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

    if (bounds.width >= 26.0 && bounds.height >= 16.0) {
      final fontSize = (12.0 * scale).clamp(7.0, 14.0);
      final textPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: const Color(0xFFFFFFFF),
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            shadows: const [
              Shadow(
                color: Color(0xAA000000),
                offset: Offset(0, 1),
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
