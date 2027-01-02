import 'dart:math' as math;

import '../models/game_state.dart';
import 'race_car.dart';
import 'track_geometry.dart';

/// Pure-pursuit spline AI driver with racing-line variation, curvature braking,
/// overtake avoidance, light rubber-banding, and straight-line nitro usage.
class AiDriver {
  static const List<String> driverNames = [
    'M. Rossi',
    'K. Tanaka',
    'L. Vance',
    'S. Lindqvist',
    'A. Mehta',
    'C. Moreau',
    'D. Kowalski',
    'R. Silva',
    'H. Becker',
    'N. Alverez',
    'T. Sato',
    'E. Petrov',
    'J. Okafor',
    'F. Conti',
  ];

  static CarInput computeInput({
    required RaceCar car,
    required TrackGeometry track,
    required List<RaceCar> allCars,
    required Difficulty difficulty,
    required double playerProgress,
    required double raceTime,
  }) {
    final speed = car.speed;
    final lookAhead = (115 + speed * 0.42).clamp(110.0, 290.0);
    final farAhead = (220 + speed * 0.65).clamp(210.0, 460.0);

    final targetSample = track.sampleAtDistance(car.progressS + lookAhead);
    final farSample = track.sampleAtDistance(car.progressS + farAhead);

    // Subtle weaving offset so cars take different apex lines.
    final dynamicShift = math.sin(raceTime * 0.45 + car.aiOffsetPhase) * 0.16;
    var laneOffset = (car.aiPreferredOffset + dynamicShift).clamp(-0.62, 0.62);

    // Simple obstacle avoidance for slower cars directly ahead.
    for (final other in allCars) {
      if (other.id == car.id) continue;
      final relS = track.wrapDistance(other.progressS - car.progressS);
      if (relS > 12 && relS < 130) {
        final otherProj = track.project(other.position, hintIndex: other.hintSampleIndex);
        final myProj = track.project(car.position, hintIndex: car.hintSampleIndex);
        final latDiff = otherProj.lateralOffset - myProj.lateralOffset;
        if (latDiff.abs() < 42) {
          laneOffset += latDiff >= 0 ? -0.45 : 0.45;
          laneOffset = laneOffset.clamp(-0.68, 0.68);
        }
      }
    }

    final targetPoint = targetSample.position +
        targetSample.normal * (laneOffset * track.roadHalfWidth * 0.85);
    final toTarget = targetPoint - car.position;
    final desiredHeading = math.atan2(toTarget.dy, toTarget.dx);
    final headingError = _wrapAngle(desiredHeading - car.heading);

    final steer = (headingError / 0.58).clamp(-1.0, 1.0);

    // Curvature-based speed target.
    final maxCurv = math.max(
      targetSample.curvature.abs(),
      farSample.curvature.abs(),
    );
    double desiredSpeed = car.spec.maxSpeed * difficulty.aiSpeedScale * car.aiSkillMultiplier;

    // Gentle rubber-banding keeps packs competitive without feeling unfair.
    if (!car.finished) {
      final myProg = car.totalProgress(track.totalLength);
      final gap = playerProgress - myProg; // >0 means AI is behind player
      final rb = (gap / 900.0).clamp(-0.12, 0.14) * difficulty.rubberBandStrength;
      desiredSpeed *= (1.0 + rb);
    }

    // Slow down proportionally for upcoming sharp turns.
    if (maxCurv > 0.0022) {
      final cornerFactor = (1.0 - (maxCurv - 0.0022) * 140.0).clamp(0.42, 0.96);
      desiredSpeed *= cornerFactor;
    }

    double throttle = 1.0;
    double brake = 0.0;
    bool drift = false;

    if (speed > desiredSpeed + 35) {
      throttle = 0.15;
      brake = ((speed - desiredSpeed) / 160.0).clamp(0.15, 0.85);
    } else if (speed > desiredSpeed) {
      throttle = 0.62;
    }

    // Engage stylish drift on tight fast corners.
    if (speed > 260 && headingError.abs() > 0.42 && maxCurv > 0.0032) {
      drift = true;
    }

    // Trigger nitro on straightaways when charged.
    final straightAhead = maxCurv < 0.0014 && headingError.abs() < 0.14;
    final useNitro = straightAhead &&
        car.nitro >= 0.48 &&
        !car.isNitroActive &&
        speed > 210;

    return CarInput(
      throttle: throttle,
      brake: brake,
      steer: steer,
      drift: drift,
      nitro: useNitro,
    );
  }

  static double _wrapAngle(double a) {
    while (a > math.pi) {
      a -= 2 * math.pi;
    }
    while (a < -math.pi) {
      a += 2 * math.pi;
    }
    return a;
  }
}
