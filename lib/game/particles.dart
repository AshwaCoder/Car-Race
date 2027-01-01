import 'dart:ui';

/// Persistent rubber skid mark segment left behind during drifting/braking.
class SkidMark {
  final Offset start;
  final Offset end;
  final double alpha;
  final double width;
  final Color color;

  const SkidMark({
    required this.start,
    required this.end,
    required this.alpha,
    required this.width,
    required this.color,
  });
}

/// Ephemeral visual particle (drift smoke, gravel dust, sparks, nitro flame, confetti).
class Particle {
  Offset position;
  Offset velocity;
  double radius;
  double growth;
  double life;
  final double maxLife;
  final Color color;
  final bool isRect;
  double rotation;
  final double angularVelocity;

  Particle({
    required this.position,
    required this.velocity,
    required this.radius,
    required this.maxLife,
    required this.color,
    this.growth = 0,
    this.isRect = false,
    this.rotation = 0,
    this.angularVelocity = 0,
  }) : life = maxLife;

  bool get isAlive => life > 0;
  double get normalizedLife => (life / maxLife).clamp(0.0, 1.0);

  void update(double dt) {
    life -= dt;
    position += velocity * dt;
    velocity *= 0.94;
    radius += growth * dt;
    rotation += angularVelocity * dt;
  }
}
