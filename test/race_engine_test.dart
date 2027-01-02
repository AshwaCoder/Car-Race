import 'package:apex_circuit/game/ai_driver.dart';
import 'package:apex_circuit/game/race_car.dart';
import 'package:apex_circuit/game/race_engine.dart';
import 'package:apex_circuit/models/car_spec.dart';
import 'package:apex_circuit/models/championship_spec.dart';
import 'package:apex_circuit/models/game_state.dart';
import 'package:apex_circuit/models/progress_data.dart';
import 'package:apex_circuit/models/track_spec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TrackGeometry', () {
    test('all 11 tracks build valid closed splines with props clear of road', () {
      for (final spec in TrackCatalog.all) {
        final geom = TrackCatalog.geometryFor(spec.id);
        expect(geom.samples.length, greaterThanOrEqualTo(200));
        expect(geom.totalLength, greaterThan(3000));
        expect(geom.bounds.width, greaterThan(1000));
        expect(geom.bounds.height, greaterThan(1000));

        // Every non-light scenery prop should stay outside the road + curb + barrier margin.
        final minDist = geom.roadHalfWidth + geom.curbWidth + geom.barrierMargin;
        for (final prop in geom.props) {
          final proj = geom.project(prop.position);
          expect(proj.absLateral, greaterThanOrEqualTo(minDist - 1.0),
              reason: 'Prop on ${spec.id} too close to centerline');
        }
      }
    });

    test('distance wrapping and projection behave seamlessly across start/finish', () {
      final geom = TrackCatalog.geometryFor('sunstone');
      expect(geom.wrapDistance(-10), closeTo(geom.totalLength - 10, 1e-6));
      expect(geom.wrapDistance(geom.totalLength + 25), closeTo(25, 1e-6));

      final sample = geom.sampleAtDistance(120);
      final offsetPt = sample.position + sample.normal * 25;
      final proj = geom.project(offsetPt);
      expect(proj.lateralOffset, closeTo(25, 4.0));
      expect(proj.distanceAlong, closeTo(120, 12.0));
    });
  });

  group('RaceEngine simulation', () {
    test('countdown transitions cleanly into racing phase', () {
      int ticks = 0;
      bool went = false;
      final engine = RaceEngine(
        config: const RaceConfig(trackId: 'sunstone', playerCarId: 'apex_gt', laps: 2),
        callbacks: RaceCallbacks(
          onCountdownTick: (_) => ticks++,
          onRaceGo: () => went = true,
        ),
      );
      expect(engine.phase, RacePhase.countdown);
      for (int i = 0; i < 250; i++) {
        engine.step(0.016, CarInput.idle);
      }
      expect(ticks, 3);
      expect(went, isTrue);
      expect(engine.phase, RacePhase.racing);
    });

    test('player car accelerates, drifts, builds nitro, and activates boost', () {
      final engine = RaceEngine(
        config: const RaceConfig(trackId: 'sunstone', playerCarId: 'apex_gt', laps: 2),
      );
      // Skip countdown and clear AI ahead on the main straight.
      engine.phase = RacePhase.racing;
      engine.countdownTimer = 0;
      final startSample = engine.track.sampleAtDistance(0);
      engine.cars.removeWhere((c) => !c.isPlayer);
      engine.playerCar
        ..position = startSample.position
        ..heading = startSample.tangent.direction
        ..velocity = Offset.zero;

      // Accelerate straight for 0.8s (stays cleanly on asphalt).
      for (int i = 0; i < 50; i++) {
        engine.step(0.016, const CarInput(throttle: 1.0));
      }
      final baseSpeed = engine.playerCar.speed;
      expect(baseSpeed, greaterThan(180));

      // Trigger nitro and verify boost accelerates significantly faster.
      final savedPos = engine.playerCar.position;
      final savedVel = engine.playerCar.velocity;
      final savedHeading = engine.playerCar.heading;

      // Baseline: 0.5s more without nitro.
      for (int i = 0; i < 30; i++) {
        engine.step(0.016, const CarInput(throttle: 1.0));
      }
      final noNitroSpeed = engine.playerCar.speed;

      // Nitro run: same starting state with nitro active.
      engine.playerCar
        ..position = savedPos
        ..velocity = savedVel
        ..heading = savedHeading
        ..nitro = 0.85
        ..isNitroActive = false;
      engine.step(0.016, const CarInput(throttle: 1.0, nitro: true));
      expect(engine.playerCar.isNitroActive, isTrue);
      for (int i = 0; i < 30; i++) {
        engine.step(0.016, const CarInput(throttle: 1.0));
      }
      expect(engine.playerCar.speed, greaterThan(noNitroSpeed));

      // Hard steer + drift keeps car inside barrier boundary.
      for (int i = 0; i < 100; i++) {
        engine.step(0.016, const CarInput(throttle: 1.0, steer: 1.0, drift: true));
      }
      final proj = engine.track.project(engine.playerCar.position);
      expect(proj.absLateral, lessThanOrEqualTo(engine.track.barrierHalfDistance + 2.0));
    });

    test('demo AI cars race smoothly and advance progress', () {
      final engine = RaceEngine(
        config: const RaceConfig(
          trackId: 'harbor',
          playerCarId: 'breeze_rs',
          totalRacers: 4,
          laps: 3,
        ),
        demoMode: true,
      );
      final initialProg = engine.cars.first.progressS;
      for (int i = 0; i < 300; i++) {
        engine.step(0.016, CarInput.idle);
      }
      expect(engine.cars.first.speed, greaterThan(100));
      expect(engine.cars.first.progressS, isNot(equals(initialProg)));
    });

    test('drift release triggers mini-turbo boost and event banner', () {
      int turboTier = 0;
      final engine = RaceEngine(
        config: const RaceConfig(trackId: 'sunstone', playerCarId: 'alpine_evo', laps: 2),
        callbacks: RaceCallbacks(
          onPlayerMiniTurbo: (tier) => turboTier = tier,
        ),
      );
      engine.phase = RacePhase.racing;
      engine.countdownTimer = 0;
      final sp = engine.track.sampleAtDistance(400);
      engine.cars.removeWhere((c) => !c.isPlayer);
      engine.playerCar
        ..position = sp.position
        ..heading = sp.tangent.direction
        ..velocity = sp.tangent * 340
        ..driftCharge = 0.65
        ..driftTier = 1
        ..isDrifting = false;

      // One frame straightened out on asphalt releases the mini-turbo.
      engine.step(0.016, const CarInput(throttle: 1.0));
      expect(turboTier, 1);
      expect(engine.playerCar.miniTurboRemaining, greaterThan(0.3));
      expect(engine.eventBannerText, 'MINI-TURBO!');
    });

    test('slipstream drafting activates when tucked behind a rival car', () {
      final engine = RaceEngine(
        config: const RaceConfig(trackId: 'sunstone', playerCarId: 'apex_gt', totalRacers: 2),
      );
      engine.phase = RacePhase.racing;
      engine.countdownTimer = 0;
      final pSample = engine.track.sampleAtDistance(200);
      final leadSample = engine.track.sampleAtDistance(310);

      final ai = engine.cars.firstWhere((c) => !c.isPlayer);
      ai
        ..position = leadSample.position
        ..heading = leadSample.tangent.direction
        ..velocity = leadSample.tangent * 320
        ..progressS = 310;
      engine.playerCar
        ..position = pSample.position
        ..heading = pSample.tangent.direction
        ..velocity = pSample.tangent * 320
        ..progressS = 200;

      engine.step(0.016, const CarInput(throttle: 1.0));
      expect(engine.playerCar.isDrafting, isTrue);
    });

    test('cannot complete a lap without hitting all three sequential sectors', () {
      final engine = RaceEngine(
        config: const RaceConfig(trackId: 'sunstone', playerCarId: 'apex_gt', laps: 2),
      );
      engine.phase = RacePhase.racing;
      engine.countdownTimer = 0;
      engine.cars.removeWhere((c) => !c.isPlayer);

      final before = engine.track.sampleAtDistance(engine.track.totalLength - 20);
      final after = engine.track.sampleAtDistance(25);
      engine.playerCar
        ..position = before.position
        ..heading = before.tangent.direction
        ..progressS = engine.track.totalLength - 20
        ..checkpointMask = 0;

      // Cross start/finish line without hitting sectors 1, 2, 3.
      engine.playerCar
        ..position = after.position
        ..velocity = after.tangent * 300;
      engine.step(0.016, const CarInput(throttle: 1.0));
      expect(engine.playerCar.currentLap, 1);

      // Even with checkpointMask == 7, insufficient distance/time blocks lap increment.
      engine.playerCar
        ..checkpointMask = 7
        ..lapDistanceDriven = engine.track.totalLength * 0.4
        ..currentLapTime = 1.5
        ..progressS = engine.track.totalLength - 15
        ..position = after.position
        ..velocity = after.tangent * 300;
      engine.step(0.016, const CarInput(throttle: 1.0));
      expect(engine.playerCar.currentLap, 1);

      // Now hit all 3 sectors with full driven distance and valid lap time -> Lap 2.
      engine.playerCar
        ..checkpointMask = 7
        ..lapDistanceDriven = engine.track.totalLength * 0.92
        ..currentLapTime = 12.0
        ..progressS = engine.track.totalLength - 15
        ..position = after.position
        ..velocity = after.tangent * 300;
      engine.step(0.016, const CarInput(throttle: 1.0));
      expect(engine.playerCar.currentLap, 2);
      expect(engine.playerCar.lapTimes.length, 1);
    });

    test('5-lap Sunstone race completes only after 5 full laps with 5 valid splits', () {
      final engine = RaceEngine(
        config: const RaceConfig(
          trackId: 'sunstone',
          playerCarId: 'apex_gt',
          laps: 5,
          totalRacers: 4,
          difficulty: Difficulty.pro,
        ),
      );
      engine.phase = RacePhase.racing;
      engine.countdownTimer = 0;

      // Drive the player car with AI steering until race finishes.
      int steps = 0;
      while (engine.phase != RacePhase.finished && steps < 10000) {
        final input = AiDriver.computeInput(
          car: engine.playerCar,
          track: engine.track,
          allCars: engine.cars,
          difficulty: Difficulty.pro,
          playerProgress: engine.playerCar.totalProgress(engine.track.totalLength),
          raceTime: engine.raceTime,
        );
        engine.step(0.016, input);
        steps++;
      }

      expect(engine.phase, RacePhase.finished);
      expect(engine.playerCar.currentLap, 5);
      expect(engine.playerCar.lapTimes.length, 5);
      for (final split in engine.playerCar.lapTimes) {
        expect(split, greaterThan(8.0));
      }
      final sumSplits = engine.playerCar.lapTimes.fold<double>(0, (a, b) => a + b);
      expect(engine.playerCar.finishTime, closeTo(sumSplits, 0.25));
    });

    test('chaseUp camera smoothly tracks heading across +/-pi seam', () {
      final engine = RaceEngine(
        config: const RaceConfig(trackId: 'sunstone', playerCarId: 'apex_gt', laps: 2),
        cameraMode: CameraMode.chaseUp,
      );
      engine.phase = RacePhase.racing;
      engine.countdownTimer = 0;
      engine.cameraHeading = 3.05; // near +pi
      engine.playerCar.heading = -3.05; // wrapped past -pi

      engine.step(0.016, CarInput.idle);
      // Should advance across +pi (not spin backward through 0).
      expect(engine.cameraHeading, greaterThan(3.05));
    });
  });

  group('Models & Persistence', () {
    test('ProgressData JSON round-trip preserves records and unlocks', () {
      const original = ProgressData(
        selectedCarId: 'alpine_evo',
        carLiveries: {'alpine_evo': 2},
        unlockedCarIds: {'apex_gt', 'breeze_rs', 'dune_viper', 'alpine_evo'},
        trackRecords: {
          'sunstone': TrackRecord(
            bestLap: 24.51,
            bestRaceTime: 74.12,
            racesPlayed: 5,
            wins: 2,
            bestPosition: 1,
          ),
        },
        totalRaces: 5,
        totalWins: 2,
        totalPodiums: 4,
        championshipWins: 1,
        wonChampionshipIds: {'rookie_cup'},
        totalDriftMeters: 312.5,
        soundMuted: true,
        controlMode: ControlMode.tilt,
        cameraMode: CameraMode.fixed,
        tiltSensitivity: 1.35,
      );

      final restored = ProgressData.fromJson(original.toJson());
      expect(restored.selectedCarId, 'alpine_evo');
      expect(restored.liveryFor('alpine_evo'), 2);
      expect(restored.isUnlocked('dune_viper'), isTrue);
      expect(restored.isUnlocked('nova_coupe'), isTrue);
      expect(restored.isUnlocked('tempo_s'), isTrue);
      expect(restored.isUnlocked('valkyrie_x'), isFalse);
      expect(restored.wonChampionshipIds, contains('rookie_cup'));
      expect(restored.recordFor('sunstone').bestLap, closeTo(24.51, 1e-6));
      expect(restored.soundMuted, isTrue);
      expect(restored.controlMode, ControlMode.tilt);
      expect(restored.cameraMode, CameraMode.fixed);
      expect(restored.tiltSensitivity, closeTo(1.35, 1e-6));

      // Backward compatibility when older JSON omits wonChampionshipIds.
      final legacy = original.toJson()..remove('wonChampionshipIds');
      expect(ProgressData.fromJson(legacy).wonChampionshipIds, isEmpty);
    });

    test('catalogs expose 10+ tracks, 10+ cars, 5 championships, and valid 10-car points', () {
      expect(TrackCatalog.all.length, greaterThanOrEqualTo(10));
      expect(CarCatalog.all.length, greaterThanOrEqualTo(10));
      expect(ChampionshipCatalog.all.length, greaterThanOrEqualTo(5));

      final trackIds = TrackCatalog.all.map((t) => t.id).toSet();
      expect(trackIds.length, TrackCatalog.all.length);
      expect(CarCatalog.all.map((c) => c.id).toSet().length, CarCatalog.all.length);

      for (final series in ChampionshipCatalog.all) {
        expect(series.rounds, greaterThanOrEqualTo(3));
        for (final tid in series.trackIds) {
          expect(trackIds, contains(tid),
              reason: 'Championship ${series.id} references unknown track $tid');
        }
      }

      expect(
        [for (int p = 1; p <= 10; p++) pointsForPosition(p)],
        equals([25, 18, 15, 12, 10, 8, 6, 4, 2, 1]),
      );
    });

    test('10-car grid race spawns unique racers and produces complete 1..10 ranks', () {
      final engine = RaceEngine(
        config: const RaceConfig(
          trackId: 'redline_oval',
          playerCarId: 'apex_gt',
          laps: 2,
          totalRacers: 10,
          difficulty: Difficulty.pro,
        ),
      );
      expect(engine.cars.length, 10);
      expect(engine.cars.map((c) => c.id).toSet().length, 10);
      expect(engine.cars.map((c) => c.name).toSet().length, 10);

      engine.phase = RacePhase.racing;
      engine.countdownTimer = 0;
      for (int i = 0; i < 60; i++) {
        engine.step(0.016, const CarInput(throttle: 1.0));
      }
      final ranks = engine.cars.map((c) => c.positionRank).toSet();
      expect(ranks, equals({1, 2, 3, 4, 5, 6, 7, 8, 9, 10}));
    });

    test('time and ordinal formatting helpers', () {
      expect(formatRaceTime(74.32), '01:14.32');
      expect(formatRaceTime(null), '--:--.--');
      expect(ordinal(1), '1st');
      expect(ordinal(2), '2nd');
      expect(ordinal(3), '3rd');
      expect(ordinal(4), '4th');
      expect(ordinal(11), '11th');
    });
  });
}
