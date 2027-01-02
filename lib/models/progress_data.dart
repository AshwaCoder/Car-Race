import 'car_spec.dart';
import 'game_state.dart';

/// Per-track local record entry.
class TrackRecord {
  final double? bestLap;
  final double? bestRaceTime;
  final int racesPlayed;
  final int wins;
  final int? bestPosition;

  const TrackRecord({
    this.bestLap,
    this.bestRaceTime,
    this.racesPlayed = 0,
    this.wins = 0,
    this.bestPosition,
  });

  TrackRecord copyWith({
    double? bestLap,
    double? bestRaceTime,
    int? racesPlayed,
    int? wins,
    int? bestPosition,
  }) {
    return TrackRecord(
      bestLap: bestLap ?? this.bestLap,
      bestRaceTime: bestRaceTime ?? this.bestRaceTime,
      racesPlayed: racesPlayed ?? this.racesPlayed,
      wins: wins ?? this.wins,
      bestPosition: bestPosition ?? this.bestPosition,
    );
  }

  Map<String, dynamic> toJson() => {
        'bestLap': bestLap,
        'bestRaceTime': bestRaceTime,
        'racesPlayed': racesPlayed,
        'wins': wins,
        'bestPosition': bestPosition,
      };

  factory TrackRecord.fromJson(Map<String, dynamic> json) {
    return TrackRecord(
      bestLap: (json['bestLap'] as num?)?.toDouble(),
      bestRaceTime: (json['bestRaceTime'] as num?)?.toDouble(),
      racesPlayed: (json['racesPlayed'] as num?)?.toInt() ?? 0,
      wins: (json['wins'] as num?)?.toInt() ?? 0,
      bestPosition: (json['bestPosition'] as num?)?.toInt(),
    );
  }
}

/// Complete offline progress, records, unlocks, and user preferences.
class ProgressData {
  final String selectedCarId;
  final Map<String, int> carLiveries;
  final Set<String> unlockedCarIds;
  final Map<String, TrackRecord> trackRecords;
  final int totalRaces;
  final int totalWins;
  final int totalPodiums;
  final int championshipWins;
  final Set<String> wonChampionshipIds;
  final double totalDriftMeters;
  final bool soundMuted;
  final ControlMode controlMode;
  final CameraMode cameraMode;
  final double tiltSensitivity;

  const ProgressData({
    this.selectedCarId = 'apex_gt',
    this.carLiveries = const {},
    this.unlockedCarIds = CarCatalog.starterIds,
    this.trackRecords = const {},
    this.totalRaces = 0,
    this.totalWins = 0,
    this.totalPodiums = 0,
    this.championshipWins = 0,
    this.wonChampionshipIds = const {},
    this.totalDriftMeters = 0,
    this.soundMuted = false,
    this.controlMode = ControlMode.touch,
    this.cameraMode = CameraMode.chaseUp,
    this.tiltSensitivity = 1.0,
  });

  int liveryFor(String carId) => carLiveries[carId] ?? 0;

  bool isUnlocked(String carId) =>
      CarCatalog.starterIds.contains(carId) || unlockedCarIds.contains(carId);

  TrackRecord recordFor(String trackId) =>
      trackRecords[trackId] ?? const TrackRecord();

  ProgressData copyWith({
    String? selectedCarId,
    Map<String, int>? carLiveries,
    Set<String>? unlockedCarIds,
    Map<String, TrackRecord>? trackRecords,
    int? totalRaces,
    int? totalWins,
    int? totalPodiums,
    int? championshipWins,
    Set<String>? wonChampionshipIds,
    double? totalDriftMeters,
    bool? soundMuted,
    ControlMode? controlMode,
    CameraMode? cameraMode,
    double? tiltSensitivity,
  }) {
    return ProgressData(
      selectedCarId: selectedCarId ?? this.selectedCarId,
      carLiveries: carLiveries ?? this.carLiveries,
      unlockedCarIds: unlockedCarIds ?? this.unlockedCarIds,
      trackRecords: trackRecords ?? this.trackRecords,
      totalRaces: totalRaces ?? this.totalRaces,
      totalWins: totalWins ?? this.totalWins,
      totalPodiums: totalPodiums ?? this.totalPodiums,
      championshipWins: championshipWins ?? this.championshipWins,
      wonChampionshipIds: wonChampionshipIds ?? this.wonChampionshipIds,
      totalDriftMeters: totalDriftMeters ?? this.totalDriftMeters,
      soundMuted: soundMuted ?? this.soundMuted,
      controlMode: controlMode ?? this.controlMode,
      cameraMode: cameraMode ?? this.cameraMode,
      tiltSensitivity: tiltSensitivity ?? this.tiltSensitivity,
    );
  }

  Map<String, dynamic> toJson() => {
        'selectedCarId': selectedCarId,
        'carLiveries': carLiveries,
        'unlockedCarIds': unlockedCarIds.toList(),
        'trackRecords': trackRecords.map((k, v) => MapEntry(k, v.toJson())),
        'totalRaces': totalRaces,
        'totalWins': totalWins,
        'totalPodiums': totalPodiums,
        'championshipWins': championshipWins,
        'wonChampionshipIds': wonChampionshipIds.toList(),
        'totalDriftMeters': totalDriftMeters,
        'soundMuted': soundMuted,
        'controlMode': controlMode.name,
        'cameraMode': cameraMode.name,
        'tiltSensitivity': tiltSensitivity,
      };

  factory ProgressData.fromJson(Map<String, dynamic> json) {
    final unlockedRaw = (json['unlockedCarIds'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toSet() ??
        <String>{};
    unlockedRaw.addAll(CarCatalog.starterIds);

    final wonChampRaw = (json['wonChampionshipIds'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toSet() ??
        <String>{};

    final liveriesRaw = (json['carLiveries'] as Map<String, dynamic>?)?.map(
          (k, v) => MapEntry(k, (v as num).toInt()),
        ) ??
        <String, int>{};

    final recordsRaw = (json['trackRecords'] as Map<String, dynamic>?)?.map(
          (k, v) => MapEntry(
            k,
            TrackRecord.fromJson(v as Map<String, dynamic>),
          ),
        ) ??
        <String, TrackRecord>{};

    final controlName = json['controlMode'] as String?;
    final control = ControlMode.values.firstWhere(
      (c) => c.name == controlName,
      orElse: () => ControlMode.touch,
    );

    final cameraName = json['cameraMode'] as String?;
    final camera = CameraMode.values.firstWhere(
      (c) => c.name == cameraName,
      orElse: () => CameraMode.chaseUp,
    );

    return ProgressData(
      selectedCarId: (json['selectedCarId'] as String?) ?? 'apex_gt',
      carLiveries: liveriesRaw,
      unlockedCarIds: unlockedRaw,
      trackRecords: recordsRaw,
      totalRaces: (json['totalRaces'] as num?)?.toInt() ?? 0,
      totalWins: (json['totalWins'] as num?)?.toInt() ?? 0,
      totalPodiums: (json['totalPodiums'] as num?)?.toInt() ?? 0,
      championshipWins: (json['championshipWins'] as num?)?.toInt() ?? 0,
      wonChampionshipIds: wonChampRaw,
      totalDriftMeters: (json['totalDriftMeters'] as num?)?.toDouble() ?? 0,
      soundMuted: (json['soundMuted'] as bool?) ?? false,
      controlMode: control,
      cameraMode: camera,
      tiltSensitivity: (json['tiltSensitivity'] as num?)?.toDouble() ?? 1.0,
    );
  }
}
