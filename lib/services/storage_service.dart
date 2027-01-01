import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/car_spec.dart';
import '../models/game_state.dart';
import '../models/progress_data.dart';

/// Persists offline records, car unlocks, liveries, and control settings locally.
class StorageService {
  static const String _storageKey = 'apex_circuit_progress_v1';

  Future<ProgressData> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return const ProgressData();
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return ProgressData.fromJson(map);
    } catch (_) {
      return const ProgressData();
    }
  }

  Future<void> save(ProgressData data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(data.toJson()));
    } catch (_) {
      // Ignore storage failures in restricted test/sandbox environments.
    }
  }

  /// Apply a finished race outcome to [current] and evaluate new records & unlocks.
  Future<(ProgressData, RaceResult)> recordRaceOutcome({
    required ProgressData current,
    required RaceConfig config,
    required List<RacerStanding> standings,
    bool wonChampionship = false,
  }) async {
    final player = standings.firstWhere(
      (s) => s.isPlayer,
      orElse: () => standings.first,
    );

    final prevRec = current.recordFor(config.trackId);
    final isNewBestLap = player.bestLap > 0 &&
        (prevRec.bestLap == null || player.bestLap < prevRec.bestLap!);
    final isNewBestRace = player.finished &&
        player.totalTime > 0 &&
        (prevRec.bestRaceTime == null || player.totalTime < prevRec.bestRaceTime!);

    final updatedRec = TrackRecord(
      bestLap: isNewBestLap ? player.bestLap : prevRec.bestLap,
      bestRaceTime: isNewBestRace ? player.totalTime : prevRec.bestRaceTime,
      racesPlayed: prevRec.racesPlayed + 1,
      wins: prevRec.wins + (player.position == 1 ? 1 : 0),
      bestPosition: prevRec.bestPosition == null
          ? player.position
          : (player.position < prevRec.bestPosition!
              ? player.position
              : prevRec.bestPosition),
    );

    final records = Map<String, TrackRecord>.from(current.trackRecords);
    records[config.trackId] = updatedRec;

    final totalWins = current.totalWins + (player.position == 1 ? 1 : 0);
    final totalPodiums = current.totalPodiums + (player.position <= 3 ? 1 : 0);
    final championshipWins = current.championshipWins + (wonChampionship ? 1 : 0);

    final unlocked = Set<String>.from(current.unlockedCarIds)
      ..addAll(CarCatalog.starterIds);
    final newlyUnlocked = <String>[];

    if (totalPodiums >= 1 && unlocked.add('dune_viper')) {
      newlyUnlocked.add('dune_viper');
    }
    if (totalWins >= 2 && unlocked.add('alpine_evo')) {
      newlyUnlocked.add('alpine_evo');
    }
    if (championshipWins >= 1 && unlocked.add('valkyrie_x')) {
      newlyUnlocked.add('valkyrie_x');
    }

    final nextData = current.copyWith(
      trackRecords: records,
      unlockedCarIds: unlocked,
      totalRaces: current.totalRaces + 1,
      totalWins: totalWins,
      totalPodiums: totalPodiums,
      championshipWins: championshipWins,
      totalDriftMeters: current.totalDriftMeters + player.driftDistance,
    );

    await save(nextData);

    final result = RaceResult(
      config: config,
      standings: standings,
      isNewBestLap: isNewBestLap,
      isNewBestRace: isNewBestRace,
      newlyUnlockedCars: newlyUnlocked,
      championshipWon: wonChampionship,
    );
    return (nextData, result);
  }
}
