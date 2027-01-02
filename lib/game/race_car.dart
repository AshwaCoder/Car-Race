import 'dart:math' as math;
import 'dart:ui';

import '../models/car_spec.dart';

enum TrackSurface { asphalt, curb, offTrack }

/// Real-time driver input vector normalized to [-1, 1] / [0, 1].
class CarInput {
  final double throttle; // 0..1
  final double brake; // 0..1
  final double steer; // -1 (left) .. +1 (right)
  final bool drift;
  final bool nitro;

  const CarInput({
    this.throttle = 0,
    this.brake = 0,
    this.steer = 0,
    this.drift = false,
    this.nitro = false,
  });

  static const CarInput idle = CarInput();
}

/// Mutable runtime state for a car racing on a circuit.
class RaceCar {
  final String id;
  final String name;
  final CarSpec spec;
  final int liveryIndex;
  final bool isPlayer;

  // Spatial kinematics
  Offset position;
  Offset velocity = Offset.zero;
  double heading; // radians; 0 = +X, pi/2 = +Y
  double steerAngle = 0; // visual front wheel angle

  // Drift & nitro state
  double nitro = 0.65; // 0..1
  bool isNitroActive = false;
  double nitroRemaining = 0;
  double miniTurboRemaining = 0;
  double miniTurboPower = 1.0;
  bool isDrafting = false;
  bool isDrifting = false;
  double driftCharge = 0; // accumulates during slide, boosts nitro
  int driftTier = 0; // 0 = none, 1 = orange, 2 = cyan
  double driftDistance = 0;

  // Surface & feedback state
  TrackSurface surface = TrackSurface.asphalt;
  bool isBraking = false;
  bool isWrongWay = false;
  double hitCooldown = 0;
  double hitFlash = 0;
  Offset? lastRearLeft;
  Offset? lastRearRight;
  final int carNumber;

  // Progress & lap tracking
  int hintSampleIndex = 0;
  double progressS = 0; // [0, totalLength)
  double lastProgressS = 0;
  int currentLap = 1; // 1-based while racing
  int checkpointMask = 0; // bits 0,1,2 for 25%, 50%, 75% sectors
  double currentLapTime = 0;
  double bestLapTime = 0;
  double lapDistanceDriven = 0;
  final List<double> lapTimes = [];
  double finishTime = 0;
  bool finished = false;
  int positionRank = 1;

  // AI parameters (unused for player)
  final double aiPreferredOffset; // normalized lateral preference (-0.55..0.55)
  final double aiSkillMultiplier;
  final double aiAggression;
  double aiOffsetPhase;

  RaceCar({
    required this.id,
    required this.name,
    required this.spec,
    required this.liveryIndex,
    required this.isPlayer,
    required this.position,
    required this.heading,
    this.carNumber = 1,
    this.aiPreferredOffset = 0,
    this.aiSkillMultiplier = 1.0,
    this.aiAggression = 0.5,
    this.aiOffsetPhase = 0,
  });

  CarLivery get livery => spec.liveryAt(liveryIndex);

  double get speed => velocity.distance;
  double get speedKmh => (speed * 0.42).roundToDouble();
  double get collisionRadius => spec.width * 0.62;

  Offset get forwardVector => Offset(math.cos(heading), math.sin(heading));
  Offset get rightVector => Offset(-math.sin(heading), math.cos(heading));

  /// Local forward speed (negative when reversing).
  double get forwardSpeed =>
      velocity.dx * math.cos(heading) + velocity.dy * math.sin(heading);

  /// Local lateral slip speed.
  double get lateralSpeed =>
      velocity.dx * (-math.sin(heading)) + velocity.dy * math.cos(heading);

  /// Monotonic race progress used for real-time ranking.
  double totalProgress(double totalLength) {
    if (finished) {
      // Completed racers always rank ahead of unfinished ones, ordered by time.
      return 1000 * totalLength - finishTime;
    }
    return (currentLap - 1) * totalLength + progressS;
  }

  /// World coordinates of rear tires for skid marks & smoke.
  (Offset, Offset) rearTirePositions() {
    final fwd = forwardVector;
    final right = rightVector;
    final back = position - fwd * (spec.length * 0.34);
    final halfTrack = spec.width * 0.44;
    return (back - right * halfTrack, back + right * halfTrack);
  }

  /// World coordinates of rear exhaust for nitro flames.
  (Offset, Offset) exhaustPositions() {
    final fwd = forwardVector;
    final right = rightVector;
    final back = position - fwd * (spec.length * 0.52);
    final offset = spec.isOpenWheel ? 3.5 : 5.5;
    return (back - right * offset, back + right * offset);
  }
}
