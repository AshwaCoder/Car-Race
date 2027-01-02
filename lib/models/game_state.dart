enum Difficulty {
  rookie('Rookie', 0.86, 0.25),
  pro('Pro', 0.96, 0.40),
  ace('Ace', 1.04, 0.55);

  final String label;
  final double aiSpeedScale;
  final double rubberBandStrength;

  const Difficulty(this.label, this.aiSpeedScale, this.rubberBandStrength);
}

enum GameMode {
  quickRace,
  championship,
}

enum ControlMode {
  touch('Touch Buttons'),
  tilt('Tilt Steering');

  final String label;
  const ControlMode(this.label);
}

enum CameraMode {
  chaseUp('Chase Cam'),
  fixed('Fixed Map');

  final String label;
  const CameraMode(this.label);
}

/// Configuration for launching a race.
class RaceConfig {
  final String trackId;
  final String playerCarId;
  final int playerLiveryIndex;
  final int laps;
  final int totalRacers;
  final Difficulty difficulty;
  final GameMode mode;
  final String? championshipId;
  final int championshipRound;

  const RaceConfig({
    required this.trackId,
    required this.playerCarId,
    this.playerLiveryIndex = 0,
    this.laps = 3,
    this.totalRacers = 4,
    this.difficulty = Difficulty.pro,
    this.mode = GameMode.quickRace,
    this.championshipId,
    this.championshipRound = 0,
  });
}

/// Final standings entry for one car after a race ends.
class RacerStanding {
  final String id;
  final String name;
  final String carId;
  final int liveryIndex;
  final bool isPlayer;
  final bool finished;
  final int position;
  final double totalTime;
  final double bestLap;
  final List<double> lapTimes;
  final double driftDistance;
  final int pointsAwarded;

  const RacerStanding({
    required this.id,
    required this.name,
    required this.carId,
    required this.liveryIndex,
    required this.isPlayer,
    required this.finished,
    required this.position,
    required this.totalTime,
    required this.bestLap,
    this.lapTimes = const [],
    required this.driftDistance,
    required this.pointsAwarded,
  });
}

/// Outcome returned when a race completes.
class RaceResult {
  final RaceConfig config;
  final List<RacerStanding> standings;
  final bool isNewBestLap;
  final bool isNewBestRace;
  final List<String> newlyUnlockedCars;
  final bool championshipWon;

  const RaceResult({
    required this.config,
    required this.standings,
    this.isNewBestLap = false,
    this.isNewBestRace = false,
    this.newlyUnlockedCars = const [],
    this.championshipWon = false,
  });

  RacerStanding get playerStanding =>
      standings.firstWhere((s) => s.isPlayer, orElse: () => standings.first);
}

/// Points awarded per finishing position (F1-inspired).
int pointsForPosition(int position) {
  switch (position) {
    case 1:
      return 25;
    case 2:
      return 18;
    case 3:
      return 15;
    case 4:
      return 12;
    case 5:
      return 10;
    case 6:
      return 8;
    case 7:
      return 6;
    case 8:
      return 4;
    case 9:
      return 2;
    case 10:
      return 1;
    default:
      return 1;
  }
}

/// Format seconds as mm:ss.cc (e.g., 01:14.32).
String formatRaceTime(double? seconds) {
  if (seconds == null || seconds <= 0 || !seconds.isFinite) return '--:--.--';
  final totalHundredths = (seconds * 100).round();
  final hundredths = totalHundredths % 100;
  final totalSeconds = totalHundredths ~/ 100;
  final secs = totalSeconds % 60;
  final mins = totalSeconds ~/ 60;
  return '${mins.toString().padLeft(2, '0')}:'
      '${secs.toString().padLeft(2, '0')}.'
      '${hundredths.toString().padLeft(2, '0')}';
}

String ordinal(int n) {
  if (n % 100 >= 11 && n % 100 <= 13) return '${n}th';
  switch (n % 10) {
    case 1:
      return '${n}st';
    case 2:
      return '${n}nd';
    case 3:
      return '${n}rd';
    default:
      return '${n}th';
  }
}
