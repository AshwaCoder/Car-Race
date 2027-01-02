import 'dart:math' as math;
import 'dart:ui';

import '../models/car_spec.dart';
import '../models/game_state.dart';
import '../models/track_spec.dart';
import 'ai_driver.dart';
import 'particles.dart';
import 'race_car.dart';
import 'track_geometry.dart';

enum RacePhase { countdown, racing, finished }

/// Optional callbacks fired by [RaceEngine] for audio/haptics without coupling plugins.
class RaceCallbacks {
  final void Function(int count)? onCountdownTick;
  final void Function()? onRaceGo;
  final void Function(int lap, bool isFinalLap)? onPlayerLap;
  final void Function()? onPlayerNitro;
  final void Function(int tier)? onPlayerMiniTurbo;
  final void Function(double intensity)? onPlayerBump;
  final void Function(int position)? onPlayerFinish;

  const RaceCallbacks({
    this.onCountdownTick,
    this.onRaceGo,
    this.onPlayerLap,
    this.onPlayerNitro,
    this.onPlayerMiniTurbo,
    this.onPlayerBump,
    this.onPlayerFinish,
  });
}

/// Self-contained fixed-timestep top-down circuit racing simulation engine.
class RaceEngine {
  final RaceConfig config;
  final TrackSpec trackSpec;
  final TrackGeometry track;
  final bool demoMode;
  final RaceCallbacks callbacks;

  final List<RaceCar> cars = [];
  final List<SkidMark> skidMarks = [];
  final List<Particle> particles = [];
  final math.Random _rng = math.Random();

  RacePhase phase = RacePhase.countdown;
  double countdownTimer = 3.2; // 3..2..1..GO!
  int _lastCountdownInt = 4;
  double raceTime = 0;
  double goBannerTimer = 0;
  double lapBannerTimer = 0;
  String? lapBannerText;
  double eventBannerTimer = 0;
  String? eventBannerText;
  Color eventBannerColor = const Color(0xFF38BDF8);
  int _lastPlayerRank = 1;
  double _overtakeCooldown = 0;
  double finishWaitTimer = 0;
  bool resultsReady = false;

  // Smooth camera state
  CameraMode cameraMode;
  Offset cameraPos = Offset.zero;
  double cameraHeading = 0;
  double cameraZoom = 1.0;
  double shakeIntensity = 0;

  static const int maxSkidMarks = 700;
  static const int maxParticles = 320;

  RaceEngine({
    required this.config,
    this.demoMode = false,
    this.cameraMode = CameraMode.chaseUp,
    this.callbacks = const RaceCallbacks(),
  })  : trackSpec = TrackCatalog.byId(config.trackId),
        track = TrackCatalog.geometryFor(config.trackId) {
    _spawnGrid();
  }

  RaceCar get playerCar => cars.firstWhere((c) => c.isPlayer, orElse: () => cars.first);

  void _spawnGrid() {
    cars.clear();
    skidMarks.clear();
    particles.clear();

    final count = config.totalRacers.clamp(2, 12);
    final playerSpec = CarCatalog.byId(config.playerCarId);

    // Place player near the middle-back of the grid so overtakes feel fun immediately.
    final playerGridSlot = (count * 0.65).floor().clamp(1, count - 1);
    final usedNames = <String>{};

    // Pick varied AI car specs.
    final aiPool = CarCatalog.all.where((c) => c.id != playerSpec.id).toList();
    int aiIndex = 0;

    for (int slot = 0; slot < count; slot++) {
      final isPlayer = !demoMode && slot == playerGridSlot;
      final row = slot ~/ 2;
      final col = slot.isEven ? -1.0 : 1.0;
      final gridS = track.wrapDistance(-72.0 - row * 68.0);
      final sp = track.sampleAtDistance(gridS);
      final lateral = col * 36.0;
      final pos = sp.position + sp.normal * lateral;
      final heading = math.atan2(sp.tangent.dy, sp.tangent.dx);

      final CarSpec spec;
      final int livery;
      final String name;
      if (isPlayer) {
        spec = playerSpec;
        livery = config.playerLiveryIndex;
        name = 'YOU';
      } else {
        spec = aiPool[aiIndex % aiPool.length];
        livery = aiIndex % spec.liveries.length;
        String candidate = AiDriver.driverNames[aiIndex % AiDriver.driverNames.length];
        if (usedNames.contains(candidate)) {
          candidate = '${candidate.split(' ').first} ${aiIndex + 1}';
        }
        usedNames.add(candidate);
        name = candidate;
        aiIndex++;
      }

      final proj = track.project(pos);
      final skillSpread = count > 1 ? (count - 1 - slot) / (count - 1) : 0.5;
      final car = RaceCar(
        id: isPlayer ? 'player' : 'ai_$slot',
        name: name,
        spec: spec,
        liveryIndex: livery,
        isPlayer: isPlayer,
        position: pos,
        heading: heading,
        carNumber: isPlayer ? 1 : ((slot * 7 + 12) % 88) + 4,
        aiPreferredOffset: -0.35 + (slot / math.max(1, count - 1)) * 0.70,
        aiSkillMultiplier: 0.93 + skillSpread * 0.12,
        aiAggression: 0.4 + _rng.nextDouble() * 0.4,
        aiOffsetPhase: slot * 1.4,
      )
        ..hintSampleIndex = proj.sampleIndex
        ..progressS = proj.distanceAlong
        ..lastProgressS = proj.distanceAlong
        ..positionRank = slot + 1
        // Start just behind the line so crossing it doesn't count as Lap 2.
        ..checkpointMask = 0;

      cars.add(car);
    }

    if (demoMode) {
      phase = RacePhase.racing;
      countdownTimer = 0;
    } else {
      phase = RacePhase.countdown;
      countdownTimer = 3.2;
      _lastCountdownInt = 4;
    }

    _lastPlayerRank = playerCar.positionRank;
    _overtakeCooldown = 0;
    cameraPos = playerCar.position;
    cameraHeading = playerCar.heading;
    cameraZoom = demoMode ? 0.72 : (cameraMode == CameraMode.chaseUp ? 0.90 : 0.95);
  }

  /// Advance simulation by [dt] seconds (clamped for stability).
  void step(double dt, CarInput playerInput) {
    final safeDt = dt.clamp(0.0, 0.05);
    if (safeDt <= 0) return;

    // Handle countdown sequence.
    if (phase == RacePhase.countdown) {
      countdownTimer -= safeDt;
      final cInt = countdownTimer.ceil();
      if (cInt >= 1 && cInt <= 3 && cInt < _lastCountdownInt) {
        _lastCountdownInt = cInt;
        callbacks.onCountdownTick?.call(cInt);
      }
      if (countdownTimer <= 0) {
        phase = RacePhase.racing;
        goBannerTimer = 1.05;
        callbacks.onRaceGo?.call();
      }
    } else if (phase == RacePhase.racing) {
      raceTime += safeDt;
      if (goBannerTimer > 0) goBannerTimer = math.max(0, goBannerTimer - safeDt);
      if (lapBannerTimer > 0) lapBannerTimer = math.max(0, lapBannerTimer - safeDt);
      if (eventBannerTimer > 0) eventBannerTimer = math.max(0, eventBannerTimer - safeDt);
      if (_overtakeCooldown > 0) _overtakeCooldown = math.max(0, _overtakeCooldown - safeDt);
    } else if (phase == RacePhase.finished) {
      raceTime += safeDt;
      finishWaitTimer += safeDt;
      if (finishWaitTimer >= 1.1) {
        resultsReady = true;
      }
      _spawnConfettiOccasionally();
    }

    // Update each car.
    final playerProg = playerCar.totalProgress(track.totalLength);
    for (final car in cars) {
      final CarInput input;
      if (phase == RacePhase.countdown) {
        input = CarInput.idle;
      } else if (car.isPlayer && !car.finished && !demoMode) {
        input = playerInput;
      } else {
        input = AiDriver.computeInput(
          car: car,
          track: track,
          allCars: cars,
          difficulty: config.difficulty,
          playerProgress: playerProg,
          raceTime: raceTime,
        );
      }
      _updateCar(car, input, safeDt);
    }

    // Resolve car-to-car collisions.
    _resolveCarCollisions();

    // Update standings order.
    _updateStandings();

    // Update particles.
    for (int i = particles.length - 1; i >= 0; i--) {
      final p = particles[i];
      p.update(safeDt);
      if (!p.isAlive) {
        particles.removeAt(i);
      }
    }

    // Update camera with smooth velocity look-ahead (fixed) or heading-up tracking (chaseUp).
    final focus = demoMode ? cars.first : playerCar;
    if (cameraMode == CameraMode.chaseUp) {
      final camLerp = 1.0 - math.exp(-safeDt * 12.0);
      cameraPos = Offset.lerp(cameraPos, focus.position, camLerp)!;

      double diff = focus.heading - cameraHeading;
      while (diff > math.pi) {
        diff -= 2 * math.pi;
      }
      while (diff < -math.pi) {
        diff += 2 * math.pi;
      }
      final headingLerp = 1.0 - math.exp(-safeDt * 9.0);
      cameraHeading += diff * headingLerp;
    } else {
      final lookAhead = focus.velocity * (demoMode ? 0.12 : 0.22);
      final desiredCam = focus.position + lookAhead;
      final camLerp = 1.0 - math.exp(-safeDt * 7.5);
      cameraPos = Offset.lerp(cameraPos, desiredCam, camLerp)!;
    }

    final speedFactor = (focus.speed / 560.0).clamp(0.0, 1.0);
    final baseZoom = cameraMode == CameraMode.chaseUp ? 0.92 : 1.02;
    final targetZoom = demoMode
        ? 0.72
        : (baseZoom - speedFactor * 0.20 - (focus.isNitroActive ? 0.04 : 0.0));
    cameraZoom += (targetZoom - cameraZoom) * (1.0 - math.exp(-safeDt * 4.0));

    if (shakeIntensity > 0) {
      shakeIntensity = math.max(0, shakeIntensity - safeDt * 18.0);
    }
  }

  void _updateCar(RaceCar car, CarInput input, double dt) {
    if (car.hitCooldown > 0) car.hitCooldown = math.max(0, car.hitCooldown - dt);
    if (car.hitFlash > 0) car.hitFlash = math.max(0, car.hitFlash - dt);

    // Project onto track to determine current surface & tangent.
    final proj = track.project(car.position, hintIndex: car.hintSampleIndex);
    car.hintSampleIndex = proj.sampleIndex;

    if (proj.absLateral <= track.roadHalfWidth) {
      car.surface = TrackSurface.asphalt;
    } else if (proj.absLateral <= track.roadHalfWidth + track.curbWidth) {
      car.surface = TrackSurface.curb;
    } else {
      car.surface = TrackSurface.offTrack;
    }

    // Local velocity decomposition.
    var fwdSpeed = car.forwardSpeed;
    var latSpeed = car.lateralSpeed;

    final surfaceSpeedMul = switch (car.surface) {
      TrackSurface.asphalt => 1.0,
      TrackSurface.curb => 0.94,
      TrackSurface.offTrack => 0.68,
    };

    // Detect slipstream drafting directly behind another car at race speed.
    car.isDrafting = false;
    if (phase == RacePhase.racing && fwdSpeed > 220 && car.surface == TrackSurface.asphalt) {
      for (final other in cars) {
        if (other.id == car.id) continue;
        final aheadDist = track.wrapDistance(other.progressS - car.progressS);
        if (aheadDist > 42 && aheadDist < 220) {
          final otherProj = track.project(other.position, hintIndex: other.hintSampleIndex);
          if ((otherProj.lateralOffset - proj.lateralOffset).abs() < 42) {
            car.isDrafting = true;
            break;
          }
        }
      }
    }

    // Trigger nitro boost if requested & enough charge.
    if (input.nitro && !car.isNitroActive && car.nitro >= 0.25 && phase == RacePhase.racing) {
      car.isNitroActive = true;
      car.nitroRemaining = car.spec.nitroDuration * car.nitro;
      if (car.isPlayer && !demoMode) {
        callbacks.onPlayerNitro?.call();
        shakeIntensity = math.max(shakeIntensity, 2.2);
      }
    }

    if (car.isNitroActive) {
      car.nitroRemaining -= dt;
      car.nitro = (car.nitroRemaining / car.spec.nitroDuration).clamp(0.0, 1.0);
      if (car.nitroRemaining <= 0) {
        car.isNitroActive = false;
        car.nitro = 0;
      }
    } else {
      // Slow passive trickle recharge so players always have nitro moments.
      car.nitro = (car.nitro + dt * 0.025).clamp(0.0, 1.0);
    }

    // Decay drift-release mini-turbo boost.
    if (car.miniTurboRemaining > 0) {
      car.miniTurboRemaining = math.max(0, car.miniTurboRemaining - dt);
      if (car.miniTurboRemaining == 0) {
        car.miniTurboPower = 1.0;
      }
    }

    final nitroMul = car.isNitroActive ? car.spec.nitroPower : 1.0;
    final miniMul = car.isNitroActive ? 1.0 : car.miniTurboPower;
    final draftMul = car.isDrafting ? 1.075 : 1.0;
    final topSpeed = car.spec.maxSpeed * surfaceSpeedMul * nitroMul * miniMul * draftMul;

    // Acceleration / braking / reverse.
    car.isBraking = input.brake > 0.15 && fwdSpeed > 20;
    if (input.throttle > 0) {
      final accelBoost = (car.isNitroActive ? 1.48 : 1.0) *
          (car.miniTurboRemaining > 0 ? 1.24 : 1.0) *
          (car.isDrafting ? 1.12 : 1.0);
      fwdSpeed += car.spec.acceleration * input.throttle * accelBoost * surfaceSpeedMul * dt;
    }
    if (input.brake > 0) {
      if (fwdSpeed > 25) {
        fwdSpeed -= car.spec.acceleration * 1.45 * input.brake * dt;
      } else {
        fwdSpeed -= car.spec.acceleration * 0.55 * input.brake * dt;
      }
    }

    // Aerodynamic / rolling drag.
    final dragRate = switch (car.surface) {
      TrackSurface.asphalt => (input.throttle > 0.05 ? 0.35 : 1.15),
      TrackSurface.curb => 0.9,
      TrackSurface.offTrack => 2.15,
    };
    fwdSpeed -= fwdSpeed * dragRate * dt;
    fwdSpeed = fwdSpeed.clamp(-140.0, topSpeed);

    // Steering response scales with speed so stationary cars don't spin in place.
    final speedFactor = (fwdSpeed.abs() / 165.0).clamp(0.0, 1.0);
    final dirSign = fwdSpeed >= -5 ? 1.0 : -1.0;
    final wantDrift = input.drift && fwdSpeed.abs() > 140;
    final steerRate = car.spec.handling * (wantDrift ? 1.24 : 1.0) * (0.35 + 0.65 * speedFactor);

    car.steerAngle = input.steer * 0.48;
    car.heading += input.steer * steerRate * dirSign * dt;

    // Lateral grip (drops smoothly while drifting for controllable powerslides!).
    final grip = switch (car.surface) {
      TrackSurface.asphalt => wantDrift ? 2.4 : 8.6,
      TrackSurface.curb => wantDrift ? 2.2 : 6.8,
      TrackSurface.offTrack => wantDrift ? 1.8 : 4.2,
    };
    latSpeed *= math.exp(-grip * dt);

    // Drift detection, nitro charge accumulation, and exit mini-turbo release.
    final isSliding = latSpeed.abs() > 52 && fwdSpeed > 120;
    car.isDrifting = isSliding;
    if (isSliding) {
      final slideDist = latSpeed.abs() * dt;
      car.driftDistance += slideDist * 0.1;
      car.driftCharge += dt;
      car.driftTier = car.driftCharge > 1.05 ? 2 : (car.driftCharge > 0.30 ? 1 : 0);
      if (!car.isNitroActive) {
        car.nitro = (car.nitro + car.spec.driftChargeRate * dt * 0.44).clamp(0.0, 1.0);
      }
    } else {
      if (car.driftTier >= 1 && car.surface != TrackSurface.offTrack) {
        // Release punchy mini-turbo burst + bonus nitro charge!
        final tier = car.driftTier;
        car.miniTurboRemaining = tier == 2 ? 0.62 : 0.38;
        car.miniTurboPower = tier == 2 ? 1.21 : 1.13;
        if (!car.isNitroActive) {
          car.nitro = (car.nitro + 0.08 * tier).clamp(0.0, 1.0);
        }
        if (car.isPlayer && !demoMode) {
          shakeIntensity = math.max(shakeIntensity, tier == 2 ? 2.6 : 1.5);
          callbacks.onPlayerMiniTurbo?.call(tier);
          _showEvent(
            tier == 2 ? 'SUPER TURBO!' : 'MINI-TURBO!',
            tier == 2 ? const Color(0xFF38BDF8) : const Color(0xFFF59E0B),
            0.95,
          );
        }
        car.driftCharge = 0;
        car.driftTier = 0;
      } else {
        car.driftCharge = math.max(0, car.driftCharge - dt * 3.0);
        car.driftTier = 0;
      }
    }

    // Reconstruct world velocity & integrate position.
    final fwd = car.forwardVector;
    final right = car.rightVector;
    car.velocity = fwd * fwdSpeed + right * latSpeed;
    car.position += car.velocity * dt;

    // Barrier collision keeping every car safely inside the circuit envelope.
    final postProj = track.project(car.position, hintIndex: car.hintSampleIndex);
    final maxLat = track.barrierHalfDistance - car.collisionRadius;
    if (postProj.absLateral > maxLat) {
      final sign = postProj.lateralOffset >= 0 ? 1.0 : -1.0;
      final push = postProj.absLateral - maxLat;
      car.position -= postProj.sample.normal * (sign * push);

      final vNorm = car.velocity.dx * postProj.sample.normal.dx +
          car.velocity.dy * postProj.sample.normal.dy;
      if (vNorm * sign > 0) {
        car.velocity -= postProj.sample.normal * (vNorm * 1.38);
        car.velocity *= 0.84;
        _spawnSparks(
          car.position + postProj.sample.normal * (sign * car.collisionRadius * 0.7),
          postProj.sample.normal * (-sign * 90),
          6,
          const Color(0xFFFCD34D),
        );
        if (car.hitCooldown <= 0 && vNorm.abs() > 80) {
          car.hitCooldown = 0.28;
          car.hitFlash = 0.16;
          if (car.isPlayer && !demoMode) {
            final intensity = (vNorm.abs() / 320.0).clamp(0.2, 1.0);
            shakeIntensity = math.max(shakeIntensity, 4.5 * intensity);
            callbacks.onPlayerBump?.call(intensity);
          }
        }
      }
    }

    // Wrong-way detection.
    if (car.speed > 60) {
      final dot = fwd.dx * postProj.sample.tangent.dx + fwd.dy * postProj.sample.tangent.dy;
      car.isWrongWay = dot < -0.35;
    } else {
      car.isWrongWay = false;
    }

    // Update skid marks and particles.
    _updateCarEffects(car, dt);

    // Keep tracking hint synced to the clamped post-barrier projection.
    car.hintSampleIndex = postProj.sampleIndex;

    // Update sequential sector checkpoints & lap counting.
    _updateLapProgress(car, postProj.distanceAlong, dt);
  }

  void _updateLapProgress(RaceCar car, double newS, double dt) {
    final totalLen = track.totalLength;
    car.lastProgressS = car.progressS;
    car.progressS = newS;

    if (phase != RacePhase.racing || car.finished) return;
    car.currentLapTime += dt;

    // Shortest signed arc-length delta around the closed loop.
    double deltaS = newS - car.lastProgressS;
    if (deltaS < -totalLen * 0.5) deltaS += totalLen;
    if (deltaS > totalLen * 0.5) deltaS -= totalLen;

    // Only accumulate plausible single-frame forward driving progress
    // (ignores grid roll-in glitches or projection jumps).
    final maxPlausibleStep = totalLen * 0.08;
    if (deltaS > 0 && deltaS < maxPlausibleStep) {
      // Only start counting Lap 1 distance once past the start/finish line.
      if (car.currentLap > 1 || car.checkpointMask > 0 || newS < totalLen * 0.22) {
        car.lapDistanceDriven += deltaS;
      }
    }

    final frac = newS / totalLen;
    if (frac >= 0.22 && frac < 0.45 && car.lapDistanceDriven >= totalLen * 0.12) {
      car.checkpointMask |= 1;
    } else if (frac >= 0.45 &&
        frac < 0.70 &&
        (car.checkpointMask & 1) != 0 &&
        car.lapDistanceDriven >= totalLen * 0.35) {
      car.checkpointMask |= 2;
    } else if (frac >= 0.70 &&
        frac < 0.94 &&
        (car.checkpointMask & 2) != 0 &&
        car.lapDistanceDriven >= totalLen * 0.60) {
      car.checkpointMask |= 4;
    }

    // Strict forward crossing of start/finish seam with full lap distance & time validation.
    final crossedFinish = car.lastProgressS > totalLen * 0.82 &&
        newS < totalLen * 0.18 &&
        deltaS > 0 &&
        deltaS < totalLen * 0.18;
    final validFullLap = car.checkpointMask == 7 &&
        car.lapDistanceDriven >= totalLen * 0.85 &&
        car.currentLapTime >= 4.0;

    if (crossedFinish && validFullLap) {
      final completedLapTime = car.currentLapTime;
      final isPersonalBest = car.bestLapTime <= 0 || completedLapTime < car.bestLapTime;
      final hadPreviousBest = car.bestLapTime > 0;
      car.lapTimes.add(completedLapTime);
      if (isPersonalBest) {
        car.bestLapTime = completedLapTime;
      }
      car.checkpointMask = 0;
      car.lapDistanceDriven = newS;

      if (!demoMode && car.currentLap >= config.laps) {
        car.finished = true;
        car.finishTime = raceTime;
        if (car.isPlayer) {
          phase = RacePhase.finished;
          finishWaitTimer = 0;
          _updateStandings();
          callbacks.onPlayerFinish?.call(car.positionRank);
        }
      } else {
        car.currentLap += 1;
        car.currentLapTime = 0;
        if (car.isPlayer && !demoMode) {
          final isFinal = car.currentLap == config.laps;
          lapBannerText = isFinal ? 'FINAL LAP!' : 'LAP ${car.currentLap} / ${config.laps}';
          lapBannerTimer = 1.6;
          if (isPersonalBest && hadPreviousBest) {
            _showEvent('NEW BEST LAP!', const Color(0xFF10B981), 1.6);
          }
          callbacks.onPlayerLap?.call(car.currentLap, isFinal);
        }
      }
    }
  }

  void _updateCarEffects(RaceCar car, double dt) {
    final (rl, rr) = car.rearTirePositions();

    // Skid marks while drifting, hard braking, or driving off-track.
    if ((car.isDrifting || (car.isBraking && car.speed > 130)) &&
        car.surface != TrackSurface.offTrack) {
      if (car.lastRearLeft != null && car.lastRearRight != null) {
        final dist = (rl - car.lastRearLeft!).distance;
        if (dist > 3 && dist < 45) {
          const color = Color(0xFF14161B);
          _addSkidMark(SkidMark(
            start: car.lastRearLeft!,
            end: rl,
            alpha: car.isDrifting ? 0.44 : 0.28,
            width: 3.4,
            color: color,
          ));
          _addSkidMark(SkidMark(
            start: car.lastRearRight!,
            end: rr,
            alpha: car.isDrifting ? 0.44 : 0.28,
            width: 3.4,
            color: color,
          ));
        }
      }
      car.lastRearLeft = rl;
      car.lastRearRight = rr;

      // Drift smoke + sparks.
      if (car.isDrifting && _rng.nextDouble() < 0.72) {
        for (final wheel in [rl, rr]) {
          _addParticle(Particle(
            position: wheel,
            velocity: Offset(
              (_rng.nextDouble() - 0.5) * 32,
              (_rng.nextDouble() - 0.5) * 32,
            ),
            radius: 4.5 + _rng.nextDouble() * 3.0,
            growth: 18,
            maxLife: 0.42 + _rng.nextDouble() * 0.22,
            color: const Color(0xFFE2E8F0),
          ));
        }
        if (car.driftTier >= 1) {
          final sparkColor = car.driftTier == 2
              ? const Color(0xFF38BDF8)
              : const Color(0xFFF59E0B);
          _spawnSparks(
            (rl + rr) * 0.5,
            -car.forwardVector * 75,
            1,
            sparkColor,
          );
        }
      }
    } else if (car.surface == TrackSurface.offTrack && car.speed > 70) {
      car.lastRearLeft = null;
      car.lastRearRight = null;
      if (_rng.nextDouble() < 0.65) {
        final dustPos = _rng.nextBool() ? rl : rr;
        _addParticle(Particle(
          position: dustPos,
          velocity: -car.velocity * 0.15 +
              Offset((_rng.nextDouble() - 0.5) * 38, (_rng.nextDouble() - 0.5) * 38),
          radius: 4.0 + _rng.nextDouble() * 3.5,
          growth: 16,
          maxLife: 0.45,
          color: trackSpec.theme.runoffColor,
        ));
      }
    } else {
      car.lastRearLeft = null;
      car.lastRearRight = null;
    }

    // Slipstream drafting air-streak particles.
    if (car.isDrafting && _rng.nextDouble() < 0.45) {
      final side = _rng.nextBool() ? 1.0 : -1.0;
      final p = car.position +
          car.forwardVector * (car.spec.length * 0.55) +
          car.rightVector * (side * car.spec.width * 0.65);
      _addParticle(Particle(
        position: p,
        velocity: -car.forwardVector * 200,
        radius: 2.0,
        growth: -2,
        maxLife: 0.22,
        color: const Color(0xFFE0F2FE),
      ));
    }

    // Nitro / mini-turbo exhaust flames.
    if (car.isNitroActive || car.miniTurboRemaining > 0) {
      final (exL, exR) = car.exhaustPositions();
      final isSuper = car.isNitroActive || car.miniTurboPower >= 1.18;
      for (final ex in [exL, exR]) {
        _addParticle(Particle(
          position: ex,
          velocity: -car.forwardVector * (140 + _rng.nextDouble() * 70) +
              Offset((_rng.nextDouble() - 0.5) * 28, (_rng.nextDouble() - 0.5) * 28),
          radius: (car.isNitroActive ? 5.2 : 4.2) + _rng.nextDouble() * 2.2,
          growth: -12,
          maxLife: 0.16,
          color: isSuper
              ? (_rng.nextBool() ? const Color(0xFF38BDF8) : const Color(0xFFFDE047))
              : const Color(0xFFF59E0B),
        ));
      }
    }
  }

  void _resolveCarCollisions() {
    for (int i = 0; i < cars.length; i++) {
      for (int j = i + 1; j < cars.length; j++) {
        final a = cars[i];
        final b = cars[j];
        final diff = b.position - a.position;
        final dist = diff.distance;
        final minDist = a.collisionRadius + b.collisionRadius;
        if (dist > 0.001 && dist < minDist) {
          final n = diff / dist;
          final overlap = (minDist - dist) * 0.52;
          a.position -= n * overlap;
          b.position += n * overlap;

          final relVel = b.velocity - a.velocity;
          final vn = relVel.dx * n.dx + relVel.dy * n.dy;
          if (vn < 0) {
            final impulse = -vn * 0.65;
            a.velocity -= n * impulse;
            b.velocity += n * impulse;

            final mid = (a.position + b.position) * 0.5;
            _spawnSparks(mid, Offset.zero, 5, const Color(0xFFFDE047));

            if ((a.isPlayer || b.isPlayer) && !demoMode) {
              final player = a.isPlayer ? a : b;
              if (player.hitCooldown <= 0 && vn.abs() > 45) {
                player.hitCooldown = 0.28;
                player.hitFlash = 0.16;
                final intensity = (vn.abs() / 260.0).clamp(0.2, 1.0);
                shakeIntensity = math.max(shakeIntensity, 4.0 * intensity);
                callbacks.onPlayerBump?.call(intensity);
              }
            }
          }
        }
      }
    }
  }

  void _updateStandings() {
    final sorted = List<RaceCar>.from(cars)
      ..sort((a, b) =>
          b.totalProgress(track.totalLength).compareTo(a.totalProgress(track.totalLength)));
    for (int i = 0; i < sorted.length; i++) {
      sorted[i].positionRank = i + 1;
    }

    if (!demoMode && phase == RacePhase.racing && raceTime > 2.2) {
      final newRank = playerCar.positionRank;
      if (newRank < _lastPlayerRank && _overtakeCooldown <= 0) {
        _overtakeCooldown = 1.8;
        _showEvent(
          newRank == 1 ? 'P1 LEAD!' : 'OVERTAKE! P$newRank',
          newRank == 1 ? const Color(0xFFF59E0B) : const Color(0xFF10B981),
          1.15,
        );
      }
      _lastPlayerRank = newRank;
    }
  }

  void _showEvent(String text, Color color, double duration) {
    eventBannerText = text;
    eventBannerColor = color;
    eventBannerTimer = duration;
  }

  List<RaceCar> get sortedStandings {
    final list = List<RaceCar>.from(cars);
    list.sort((a, b) => a.positionRank.compareTo(b.positionRank));
    return list;
  }

  /// Build final standings list when race finishes (estimating time for unfinished AI).
  List<RacerStanding> buildStandingsSnapshot() {
    final sorted = sortedStandings;
    final player = playerCar;
    final playerTime = player.finishTime > 0 ? player.finishTime : raceTime;

    return sorted.map((car) {
      double time = car.finishTime;
      if (!car.finished) {
        final remaining = math.max(
          0.0,
          (config.laps * track.totalLength) - car.totalProgress(track.totalLength),
        );
        final avgSpeed = math.max(240.0, car.spec.maxSpeed * 0.72);
        time = math.max(playerTime + 0.35 * car.positionRank, raceTime + remaining / avgSpeed);
      }

      return RacerStanding(
        id: car.id,
        name: car.name,
        carId: car.spec.id,
        liveryIndex: car.liveryIndex,
        isPlayer: car.isPlayer,
        finished: car.finished,
        position: car.positionRank,
        totalTime: time,
        bestLap: car.bestLapTime,
        lapTimes: List.unmodifiable(car.lapTimes),
        driftDistance: car.driftDistance,
        pointsAwarded: pointsForPosition(car.positionRank),
      );
    }).toList();
  }

  void _spawnSparks(Offset origin, Offset baseVel, int count, Color color) {
    for (int i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * math.pi * 2;
      final mag = 45 + _rng.nextDouble() * 120;
      _addParticle(Particle(
        position: origin,
        velocity: baseVel + Offset(math.cos(angle) * mag, math.sin(angle) * mag),
        radius: 2.2 + _rng.nextDouble() * 1.4,
        maxLife: 0.22 + _rng.nextDouble() * 0.14,
        color: color,
      ));
    }
  }

  void _spawnConfettiOccasionally() {
    if (_rng.nextDouble() > 0.35) return;
    final colors = [
      const Color(0xFFE53935),
      const Color(0xFFF59E0B),
      const Color(0xFF10B981),
      const Color(0xFF38BDF8),
      const Color(0xFFF8FAFC),
    ];
    final p = playerCar.position +
        Offset((_rng.nextDouble() - 0.5) * 260, (_rng.nextDouble() - 0.5) * 180);
    _addParticle(Particle(
      position: p,
      velocity: Offset((_rng.nextDouble() - 0.5) * 110, -80 - _rng.nextDouble() * 80),
      radius: 4.0 + _rng.nextDouble() * 2.5,
      maxLife: 1.1,
      color: colors[_rng.nextInt(colors.length)],
      isRect: true,
      rotation: _rng.nextDouble() * math.pi,
      angularVelocity: (_rng.nextDouble() - 0.5) * 10,
    ));
  }

  void _addSkidMark(SkidMark mark) {
    if (skidMarks.length >= maxSkidMarks) {
      skidMarks.removeAt(0);
    }
    skidMarks.add(mark);
  }

  void _addParticle(Particle p) {
    if (particles.length >= maxParticles) {
      particles.removeAt(0);
    }
    particles.add(p);
  }

  void restart() {
    raceTime = 0;
    goBannerTimer = 0;
    lapBannerTimer = 0;
    lapBannerText = null;
    eventBannerTimer = 0;
    eventBannerText = null;
    _overtakeCooldown = 0;
    finishWaitTimer = 0;
    resultsReady = false;
    shakeIntensity = 0;
    _spawnGrid();
  }
}
