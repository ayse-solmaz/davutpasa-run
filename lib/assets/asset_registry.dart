import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

/// Maps logical asset keys to loaded Flame [Sprite]s, falling back to
/// labeled colored primitives when no sprite asset is registered yet.
class AssetRegistry {
  final Map<String, Sprite> _sprites = {};

  /// Registers a loaded sprite under [key].
  void register(String key, Sprite sprite) {
    _sprites[key] = sprite;
  }

  /// Returns the sprite for [key], or null when placeholder rendering is used.
  Sprite? getSprite(String key) => _sprites[key];

  /// Returns true if a sprite has been loaded for [key].
  bool hasSprite(String key) => _sprites.containsKey(key);

  /// Renders either the registered sprite or a labeled primitive placeholder.
  void renderEntity({
    required Canvas canvas,
    required String assetKey,
    required Rect bounds,
    required Color placeholderColor,
    required Color borderColor,
    required String label,
    required double scale,
    double cornerRadius = 8.0,
  }) {
    final sprite = _sprites[assetKey];
    if (sprite != null) {
      sprite.render(
        canvas,
        position: Vector2(bounds.left, bounds.top),
        size: Vector2(bounds.width, bounds.height),
      );
      return;
    }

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

    // Draw readable label when the entity is close enough on screen.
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
