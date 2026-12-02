import 'dart:math' as math;
import 'dart:ui';

import '../shared/constants.dart';
import '../shared/perspective_projector.dart';

enum _ParticleKind {
  dust,
  sparkle,
}

class _Particle {
  bool active = false;
  _ParticleKind kind = _ParticleKind.dust;
  double lane = 0.0;
  double z = 0.0;
  double jumpHeight = 0.0;
  double velLane = 0.0;
  double velZ = 0.0;
  double velHeight = 0.0;
  double age = 0.0;
  double lifetime = 0.4;
  double baseRadius = 6.0;
  Color color = const Color(0xFFFFFFFF);
}

/// Fixed-capacity pooled particle system for foot dust and collectible sparkles.
/// Zero per-frame heap allocations during gameplay.
class ParticleSystem {
  ParticleSystem({
    int capacity = GameConstants.maxPooledParticles,
    math.Random? random,
  })  : _pool = List<_Particle>.generate(capacity, (_) => _Particle()),
        _random = random ?? math.Random();

  final List<_Particle> _pool;
  final math.Random _random;
  double _dustCooldown = 0.0;

  /// Emits periodic light foot-dust puffs while the player is running on ground.
  void emitFootDust({
    required double dt,
    required double lane,
    required double z,
    required bool isGrounded,
    required bool isSliding,
    double baseHeight = 0.0,
  }) {
    if (!isGrounded) {
      return;
    }
    _dustCooldown -= dt;
    if (_dustCooldown > 0.0) {
      return;
    }
    _dustCooldown = isSliding ? 0.045 : 0.085;

    final p = _acquire();
    if (p == null) {
      return;
    }
    p
      ..active = true
      ..kind = _ParticleKind.dust
      ..lane = lane + (_random.nextDouble() - 0.5) * 0.22
      ..z = z - 0.4
      ..jumpHeight = baseHeight + 4.0 + _random.nextDouble() * 6.0
      ..velLane = (_random.nextDouble() - 0.5) * 0.6
      ..velZ = -8.0 - _random.nextDouble() * 6.0
      ..velHeight = 24.0 + _random.nextDouble() * 24.0
      ..age = 0.0
      ..lifetime = 0.34 + _random.nextDouble() * 0.16
      ..baseRadius = isSliding ? 9.0 : 6.5
      ..color = const Color(0xFFE2E8F0);
  }

  /// Emits a crisp burst of sparkles when collecting a Club Logo, BinBin, or 21co.
  void emitPickupBurst({
    required double lane,
    required double z,
    required double jumpHeight,
    required Color color,
    int count = 8,
  }) {
    for (var i = 0; i < count; i++) {
      final p = _acquire();
      if (p == null) {
        return;
      }
      final angle = (i / count) * math.pi * 2.0 + _random.nextDouble() * 0.4;
      final speed = 1.2 + _random.nextDouble() * 1.4;
      p
        ..active = true
        ..kind = _ParticleKind.sparkle
        ..lane = lane
        ..z = z
        ..jumpHeight = jumpHeight + 36.0
        ..velLane = math.cos(angle) * speed
        ..velZ = (_random.nextDouble() - 0.5) * 6.0
        ..velHeight = 70.0 + math.sin(angle) * 90.0
        ..age = 0.0
        ..lifetime = 0.32 + _random.nextDouble() * 0.18
        ..baseRadius = 5.5 + _random.nextDouble() * 3.0
        ..color = color;
    }
  }

  /// Emits a high-energy spark/debris burst on collision or BinBin shield shatter.
  void emitImpactSparks({
    required double lane,
    required double z,
    required double jumpHeight,
    required Color primaryColor,
    Color secondaryColor = const Color(0xFFFFFFFF),
    int count = 16,
  }) {
    for (var i = 0; i < count; i++) {
      final p = _acquire();
      if (p == null) {
        return;
      }
      final angle = (i / count) * math.pi * 2.0 + _random.nextDouble() * 0.35;
      final speed = 1.8 + _random.nextDouble() * 2.2;
      p
        ..active = true
        ..kind = _ParticleKind.sparkle
        ..lane = lane + (_random.nextDouble() - 0.5) * 0.18
        ..z = z + (_random.nextDouble() - 0.5) * 0.8
        ..jumpHeight = jumpHeight + 44.0 + _random.nextDouble() * 24.0
        ..velLane = math.cos(angle) * speed
        ..velZ = -4.0 + (_random.nextDouble() - 0.5) * 10.0
        ..velHeight = 110.0 + math.sin(angle) * 130.0
        ..age = 0.0
        ..lifetime = 0.36 + _random.nextDouble() * 0.24
        ..baseRadius = 6.0 + _random.nextDouble() * 4.5
        ..color = i.isEven ? primaryColor : secondaryColor;
    }
  }

  _Particle? _acquire() {
    for (final p in _pool) {
      if (!p.active) {
        return p;
      }
    }
    return null;
  }

  /// Advances all active particles.
  void update(double dt) {
    for (final p in _pool) {
      if (!p.active) {
        continue;
      }
      p.age += dt;
      if (p.age >= p.lifetime) {
        p.active = false;
        continue;
      }
      p.lane += p.velLane * dt;
      p.z += p.velZ * dt;
      p.jumpHeight = math.max(0.0, p.jumpHeight + p.velHeight * dt);
      if (p.kind == _ParticleKind.sparkle) {
        p.velHeight -= 260.0 * dt;
      }
    }
  }

  /// Renders all active particles using [PerspectiveProjector].
  void render(Canvas canvas, PerspectiveProjector projector) {
    for (final p in _pool) {
      if (!p.active) {
        continue;
      }
      final t = (p.age / p.lifetime).clamp(0.0, 1.0);
      final alpha = (1.0 - t) * (p.kind == _ParticleKind.dust ? 0.48 : 0.92);
      final pt = projector.project(
        lane: p.lane,
        z: p.z,
        jumpHeight: p.jumpHeight,
      );
      final radius = (p.baseRadius *
              pt.scale *
              (p.kind == _ParticleKind.dust ? (1.0 + t * 0.8) : (1.0 - t * 0.5)))
          .clamp(1.0, 16.0);

      final paint = Paint()..color = p.color.withValues(alpha: alpha);
      if (p.kind == _ParticleKind.sparkle) {
        // Diamond sparkle shape for crisp pickup feedback.
        final cx = pt.screenX;
        final cy = pt.screenY;
        final path = Path()
          ..moveTo(cx, cy - radius * 1.3)
          ..lineTo(cx + radius, cy)
          ..lineTo(cx, cy + radius * 1.3)
          ..lineTo(cx - radius, cy)
          ..close();
        canvas.drawPath(path, paint);
      } else {
        canvas.drawCircle(pt.offset, radius, paint);
      }
    }
  }

  /// Clears all active particles on run reset.
  void reset() {
    _dustCooldown = 0.0;
    for (final p in _pool) {
      p.active = false;
    }
  }
}
