import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/extensions.dart' show Vector2;
import 'package:flame/sprite.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../services/asset_registry.dart';
import '../shared/constants.dart';
import '../shared/perspective_projector.dart';
import 'obstacle.dart';

/// Draws a parked vehicle with a walkable roof as a real 3D box in the
/// pseudo-3D road: road-side face, roof, rear face toward the player and an
/// optional boarding ramp.
///
/// Each face uses a texture from the asset manifest when present
/// (`<assetKey>_side`, `_roof`, `_rear`, and `env_bus_ramp_top` / `_side`),
/// mapped in perspective. Without textures it falls back to a detailed
/// procedural bus so a missing asset never breaks the scene.
class ParkedVehiclePainter {
  ParkedVehiclePainter({
    required this.canvas,
    required this.projector,
    required this.assets,
    required this.obstacle,
    required this.opacity,
    required this.fogColor,
    required this.fogFactor,
  });

  final Canvas canvas;
  final PerspectiveProjector projector;
  final AssetRegistry assets;
  final ObstacleEntity obstacle;
  final double opacity;
  final Color? fogColor;
  final double fogFactor;

  /// Faces nearer than this are behind the camera plane and are clipped.
  static const double _minVisibleZ = -10.0;
  static const double _halfWidth = GameConstants.parkedBusHalfWidthLanes;

  static const Color _glass = Color(0xFF1E293B);
  static const Color _glassHighlight = Color(0xFF475569);
  static const Color _rubber = Color(0xFF111827);
  static const Color _roofBase = Color(0xFFE5E7EB);
  static const Color _steel = Color(0xFF64748B);
  static const Color _hazardYellow = Color(0xFFFACC15);

  double get _lane => obstacle.lane.toDouble();
  double get _height => obstacle.def.height;
  Color get _body => obstacle.def.placeholderColor;

  /// Lane-x of the side face the camera can see (null for the center lane,
  /// where both sides run parallel to the view).
  double? get _visibleSideX {
    if (obstacle.lane < 0) {
      return _lane + _halfWidth;
    }
    if (obstacle.lane > 0) {
      return _lane - _halfWidth;
    }
    return null;
  }

  void paint() {
    final near = math.max(obstacle.nearZ, _minVisibleZ);
    final far = obstacle.farZ;
    if (far <= _minVisibleZ) {
      return;
    }

    _paintShadow(near, far);
    final sideX = _visibleSideX;
    if (sideX != null) {
      _paintSide(sideX, near, far);
    }
    _paintRoof(near, far);
    if (obstacle.nearZ >= _minVisibleZ) {
      _paintRear();
    } else {
      // The bus passes the camera plane: close the cut with a plain section
      // so buses further down the chain do not show through it.
      _paintSection(near);
    }
    if (obstacle.rampDepth > 0.0) {
      _paintRamp(sideX);
    }
  }

  // --- Geometry helpers ---

  Offset _p(double laneX, double z, double h) =>
      projector.project(lane: laneX, z: z, jumpHeight: h).offset;

  Color _c(Color base, {double shade = 0.0, double alpha = 1.0}) {
    var color = shade > 0.0
        ? Color.lerp(base, const Color(0xFF000000), shade)!
        : (shade < 0.0
              ? Color.lerp(base, const Color(0xFFFFFFFF), -shade)!
              : base);
    if (fogColor != null && fogFactor > 0.0) {
      color = Color.lerp(color, fogColor, fogFactor)!;
    }
    return color.withValues(alpha: color.a * alpha * opacity);
  }

  Paint _fill(Color color) => Paint()
    ..color = color
    ..isAntiAlias = true;

  Path _quad(Offset a, Offset b, Offset c, Offset d) => Path()
    ..moveTo(a.dx, a.dy)
    ..lineTo(b.dx, b.dy)
    ..lineTo(c.dx, c.dy)
    ..lineTo(d.dx, d.dy)
    ..close();

  /// Quad on the side plane x = [x] spanning [z0]..[z1] and [h0]..[h1].
  Path _sideQuad(double x, double z0, double z1, double h0, double h1) =>
      _quad(_p(x, z0, h0), _p(x, z1, h0), _p(x, z1, h1), _p(x, z0, h1));

  /// Quad on the horizontal plane at height [h].
  Path _flatQuad(double l0, double l1, double z0, double z1, double h) =>
      _quad(_p(l0, z0, h), _p(l1, z0, h), _p(l1, z1, h), _p(l0, z1, h));

  // --- Faces ---

  void _paintShadow(double near, double far) {
    final shadow = _flatQuad(
      _lane - _halfWidth - 0.06,
      _lane + _halfWidth + 0.06,
      near - 0.4,
      far + 0.4,
      0.0,
    );
    canvas.drawPath(
      shadow,
      _fill(const Color(0xFF000000).withValues(alpha: 0.28 * opacity)),
    );
  }

  void _paintSide(double x, double near, double far) {
    final texture = assets.getSprite('${obstacle.def.assetKey}_side');
    if (texture != null) {
      _drawTexturedFace(
        texture,
        (u, v) => _p(
          x,
          obstacle.nearZ + (obstacle.farZ - obstacle.nearZ) * u,
          _height * (1.0 - v),
        ),
        uFrom: (near - obstacle.nearZ) / (obstacle.farZ - obstacle.nearZ),
        shade: 0.12,
      );
      return;
    }

    final h = _height;
    canvas.drawPath(
      _sideQuad(x, near, far, 0.0, h),
      _fill(_c(_body, shade: 0.16)),
    );
    // Lower skirt and rubbing strip.
    canvas.drawPath(
      _sideQuad(x, near, far, 0.0, h * 0.13),
      _fill(_c(_rubber, alpha: 0.85)),
    );
    canvas.drawPath(
      _sideQuad(x, near, far, h * 0.40, h * 0.45),
      _fill(_c(const Color(0xFFFFFFFF), alpha: 0.75)),
    );
    // Window band with pillars between the panes.
    canvas.drawPath(
      _sideQuad(x, near, far, h * 0.52, h * 0.86),
      _fill(_c(_glass)),
    );
    const paneDepth = 1.7;
    for (var z = obstacle.nearZ + 0.5; z < far - 0.6; z += paneDepth) {
      if (z + paneDepth * 0.5 < near) {
        continue;
      }
      final z0 = math.max(z, near);
      final z1 = math.min(z + paneDepth - 0.25, far - 0.3);
      if (z1 <= z0) {
        continue;
      }
      canvas.drawPath(
        _sideQuad(x, z0, z1, h * 0.70, h * 0.83),
        _fill(_c(_glassHighlight, alpha: 0.55)),
      );
    }
    // Wheels as true ellipses in the side plane.
    for (final zc in [obstacle.nearZ + 1.7, obstacle.farZ - 1.9]) {
      if (zc < near + 0.4) {
        continue;
      }
      _paintWheel(x, zc, h * 0.12);
    }
    // Roof edge highlight.
    final edge = Paint()
      ..color = _c(_body, shade: -0.35)
      ..strokeWidth = (2.0 * projector.scaleAt(near)).clamp(0.6, 2.5)
      ..style = PaintingStyle.stroke;
    canvas.drawLine(_p(x, near, h), _p(x, far, h), edge);
  }

  void _paintWheel(double x, double zc, double radiusH) {
    const radiusZ = 0.85;
    final path = Path();
    for (var i = 0; i <= 16; i++) {
      final a = i / 16.0 * math.pi * 2.0;
      final point = _p(
        x,
        zc + math.cos(a) * radiusZ,
        radiusH + math.sin(a) * radiusH,
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, _fill(_c(_rubber)));
  }

  void _paintRoof(double near, double far) {
    final h = _height;
    final texture = assets.getSprite('${obstacle.def.assetKey}_roof');
    if (texture != null) {
      _drawTexturedFace(
        texture,
        (u, v) => _p(
          _lane - _halfWidth + 2.0 * _halfWidth * u,
          obstacle.farZ - (obstacle.farZ - obstacle.nearZ) * v,
          h,
        ),
        vTo: (obstacle.farZ - near) / (obstacle.farZ - obstacle.nearZ),
        shade: -0.05,
      );
      return;
    }

    final l0 = _lane - _halfWidth;
    final l1 = _lane + _halfWidth;
    canvas.drawPath(
      _flatQuad(l0, l1, near, far, h),
      _fill(_c(Color.lerp(_roofBase, _body, 0.18)!)),
    );
    // Raised air-conditioning unit in the middle of the roof.
    final mid = (obstacle.nearZ + obstacle.farZ) * 0.5;
    final unitNear = math.max(mid - 1.6, near);
    final unitFar = mid + 1.6;
    if (unitFar > unitNear) {
      final unitTop = h + 9.0;
      canvas.drawPath(
        _quad(
          _p(_lane - 0.22, unitNear, h),
          _p(_lane + 0.22, unitNear, h),
          _p(_lane + 0.22, unitNear, unitTop),
          _p(_lane - 0.22, unitNear, unitTop),
        ),
        _fill(_c(_steel, shade: 0.1)),
      );
      canvas.drawPath(
        _flatQuad(_lane - 0.22, _lane + 0.22, unitNear, unitFar, unitTop),
        _fill(_c(const Color(0xFFCBD5E1))),
      );
    }
    // Roof rim so neighbouring buses read as separate vehicles.
    final rim = Paint()
      ..color = _c(_body, shade: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (2.2 * projector.scaleAt(near)).clamp(0.6, 2.8);
    canvas.drawPath(_flatQuad(l0, l1, near, far, h), rim);
  }

  void _paintSection(double z) {
    final rect = Rect.fromPoints(
      _p(_lane - _halfWidth, z, _height),
      _p(_lane + _halfWidth, z, 0.0),
    );
    canvas.drawRect(rect, _fill(_c(_body, shade: 0.22)));
  }

  void _paintRear() {
    final z = obstacle.nearZ;
    final h = _height;
    final l0 = _lane - _halfWidth;
    final l1 = _lane + _halfWidth;
    final s = projector.scaleAt(z);
    final topLeft = _p(l0, z, h);
    final bottomRight = _p(l1, z, 0.0);
    final rect = Rect.fromPoints(topLeft, bottomRight);

    final texture = assets.getSprite('${obstacle.def.assetKey}_rear');
    if (texture != null) {
      texture.render(
        canvas,
        position: Vector2(rect.left, rect.top),
        size: Vector2(rect.width, rect.height),
        overridePaint: Paint()
          ..color = const Color(0xFFFFFFFF).withValues(alpha: opacity),
      );
      return;
    }

    Rect band(double v0, double v1, {double inset = 0.0}) => Rect.fromLTRB(
      rect.left + rect.width * inset,
      rect.bottom - rect.height * v1,
      rect.right - rect.width * inset,
      rect.bottom - rect.height * v0,
    );
    final radius = Radius.circular((10.0 * s).clamp(1.0, 12.0));

    canvas.drawRRect(
      RRect.fromRectAndCorners(rect, topLeft: radius, topRight: radius),
      _fill(_c(_body)),
    );
    canvas.drawRect(band(0.0, 0.10), _fill(_c(_rubber, alpha: 0.9)));
    canvas.drawRRect(
      RRect.fromRectAndRadius(band(0.50, 0.84, inset: 0.08), radius * 0.5),
      _fill(_c(_glass)),
    );
    canvas.drawRect(
      band(0.40, 0.45),
      _fill(_c(const Color(0xFFFFFFFF), alpha: 0.75)),
    );
    // Tail lights and plate.
    final lightPaint = _fill(_c(const Color(0xFFDC2626)));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          rect.left + rect.width * 0.06,
          rect.bottom - rect.height * 0.32,
          rect.left + rect.width * 0.18,
          rect.bottom - rect.height * 0.16,
        ),
        radius * 0.4,
      ),
      lightPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          rect.right - rect.width * 0.18,
          rect.bottom - rect.height * 0.32,
          rect.right - rect.width * 0.06,
          rect.bottom - rect.height * 0.16,
        ),
        radius * 0.4,
      ),
      lightPaint,
    );
    canvas.drawRect(
      band(0.12, 0.18, inset: 0.36),
      _fill(_c(const Color(0xFFF8FAFC))),
    );

    // Route display at the top of the rear (LED amber on black).
    final display = band(0.87, 0.97, inset: 0.18);
    canvas.drawRect(display, _fill(_c(_rubber)));
    final label = obstacle.def.vehicleSlotLabel;
    if (label != null && display.height >= 6.0) {
      final painter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: _c(const Color(0xFFFBBF24)),
            fontSize: display.height * 0.8,
            fontWeight: FontWeight.w800,
            height: 1.0,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: display.width);
      painter.paint(
        canvas,
        Offset(
          display.center.dx - painter.width * 0.5,
          display.center.dy - painter.height * 0.5,
        ),
      );
    }
  }

  void _paintRamp(double? sideX) {
    final h = _height;
    final foot = obstacle.nearZ - obstacle.rampDepth;
    if (foot + obstacle.rampDepth <= _minVisibleZ) {
      return;
    }
    // Matches WalkableSurface: the slope tops out just before the bus.
    final top = obstacle.nearZ - (GameConstants.playerDepth * 0.5 + 0.3);
    final footZ = math.max(foot, _minVisibleZ);
    final footH = foot >= _minVisibleZ
        ? 0.0
        : h * ((_minVisibleZ - foot) / (top - foot)).clamp(0.0, 1.0);
    final l0 = _lane - _halfWidth * 0.96;
    final l1 = _lane + _halfWidth * 0.96;

    if (sideX != null) {
      final x = obstacle.lane < 0 ? _lane + _halfWidth * 0.96 : l0;
      final side = Path()
        ..moveTo(_p(x, footZ, 0.0).dx, _p(x, footZ, 0.0).dy)
        ..lineTo(_p(x, footZ, footH).dx, _p(x, footZ, footH).dy)
        ..lineTo(_p(x, top, h).dx, _p(x, top, h).dy)
        ..lineTo(_p(x, obstacle.nearZ, h).dx, _p(x, obstacle.nearZ, h).dy)
        ..lineTo(_p(x, obstacle.nearZ, 0.0).dx, _p(x, obstacle.nearZ, 0.0).dy)
        ..close();
      canvas.drawPath(side, _fill(_c(_steel, shade: 0.3)));
    }

    final topTexture = assets.getSprite('env_bus_ramp_top');
    final slope = _quad(
      _p(l0, footZ, footH),
      _p(l1, footZ, footH),
      _p(l1, top, h),
      _p(l0, top, h),
    );
    if (topTexture != null) {
      _drawTexturedFace(topTexture, (u, v) {
        final z = top - (top - foot) * v;
        final hh = h * ((z - foot) / (top - foot)).clamp(0.0, 1.0);
        return _p(l0 + (l1 - l0) * u, z, hh);
      }, vTo: (top - footZ) / (top - foot));
    } else {
      canvas.drawPath(slope, _fill(_c(_steel, shade: -0.25)));
      // Cross slats for grip.
      final slat = Paint()
        ..color = _c(_steel, shade: 0.2)
        ..strokeWidth = (1.6 * projector.scaleAt(footZ)).clamp(0.5, 2.0);
      for (var t = 0.08; t < 1.0; t += 0.12) {
        final z = foot + (top - foot) * t;
        if (z < footZ) {
          continue;
        }
        final hh = h * t;
        canvas.drawLine(_p(l0, z, hh), _p(l1, z, hh), slat);
      }
      // Hazard edges.
      final edge = Paint()
        ..color = _c(_hazardYellow)
        ..strokeWidth = (4.0 * projector.scaleAt(footZ)).clamp(1.0, 5.0)
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(_p(l0, footZ, footH), _p(l0, top, h), edge);
      canvas.drawLine(_p(l1, footZ, footH), _p(l1, top, h), edge);
    }
    // Short flat lip from the slope onto the roof.
    canvas.drawPath(
      _flatQuad(l0, l1, top, obstacle.nearZ, h),
      _fill(_c(_steel, shade: -0.1)),
    );
  }

  /// Maps [sprite] onto a face given by [at] (u, v in 0..1 → screen point),
  /// split into strips so the texture follows the perspective. [uFrom] /
  /// [vTo] crop the part of the face that is clipped at the camera.
  void _drawTexturedFace(
    Sprite sprite,
    Offset Function(double u, double v) at, {
    double uFrom = 0.0,
    double vTo = 1.0,
    double shade = 0.0,
  }) {
    const strips = 10;
    final src = sprite.src;
    final positions = <Offset>[];
    final texCoords = <Offset>[];
    void add(double u, double v) {
      positions.add(at(u, v));
      texCoords.add(Offset(src.left + src.width * u, src.top + src.height * v));
    }

    final u0 = uFrom.clamp(0.0, 1.0);
    final v1 = vTo.clamp(0.0, 1.0);
    for (var i = 0; i < strips; i++) {
      final ua = u0 + (1.0 - u0) * i / strips;
      final ub = u0 + (1.0 - u0) * (i + 1) / strips;
      for (var j = 0; j < strips; j++) {
        final va = v1 * j / strips;
        final vb = v1 * (j + 1) / strips;
        add(ua, va);
        add(ub, va);
        add(ub, vb);
        add(ua, va);
        add(ub, vb);
        add(ua, vb);
      }
    }

    final vertices = Vertices(
      VertexMode.triangles,
      positions,
      textureCoordinates: texCoords,
    );
    final paint = Paint()
      ..shader = ImageShader(
        sprite.image,
        TileMode.clamp,
        TileMode.clamp,
        Float64List.fromList(const [
          1, 0, 0, 0, //
          0, 1, 0, 0, //
          0, 0, 1, 0, //
          0, 0, 0, 1, //
        ]),
      )
      ..color = const Color(0xFFFFFFFF).withValues(alpha: opacity);
    canvas.drawVertices(vertices, BlendMode.srcOver, paint);

    // Shade and fog over the texture with one tinted pass.
    final tint = fogColor != null && fogFactor > 0.0
        ? fogColor!.withValues(alpha: fogFactor * opacity)
        : (shade > 0.0
              ? const Color(0xFF000000).withValues(alpha: shade * opacity)
              : null);
    if (tint != null) {
      final outline = Path()
        ..moveTo(at(u0, 0).dx, at(u0, 0).dy)
        ..lineTo(at(1, 0).dx, at(1, 0).dy)
        ..lineTo(at(1, v1).dx, at(1, v1).dy)
        ..lineTo(at(u0, v1).dx, at(u0, v1).dy)
        ..close();
      canvas.drawPath(outline, _fill(tint));
    }
  }
}
