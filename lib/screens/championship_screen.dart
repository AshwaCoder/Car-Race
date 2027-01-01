import 'package:flutter/material.dart';

import '../models/game_state.dart';
import '../models/progress_data.dart';
import '../models/track_spec.dart';
import '../services/audio_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import 'race_screen.dart';

class ChampionshipScreen extends StatefulWidget {
  final ProgressData progress;
  final StorageService storage;
  final AudioService audio;
  final ValueChanged<ProgressData> onProgressChanged;

  const ChampionshipScreen({
    super.key,
    required this.progress,
    required this.storage,
    required this.audio,
    required this.onProgressChanged,
  });

  @override
  State<ChampionshipScreen> createState() => _ChampionshipScreenState();
}

class _ChampionshipScreenState extends State<ChampionshipScreen> {
  int _round = 0;
  Difficulty _difficulty = Difficulty.pro;
  bool _completed = false;
  late ProgressData _data;
  final Map<String, int> _points = {};
  final Map<String, bool> _isPlayerMap = {};

  @override
  void initState() {
    super.initState();
    _data = widget.progress;
  }

  Future<void> _launchRound() async {
    final track = TrackCatalog.all[_round];
    final isFinalRound = _round == TrackCatalog.all.length - 1;
    final config = RaceConfig(
      trackId: track.id,
      playerCarId: _data.selectedCarId,
      playerLiveryIndex: _data.liveryFor(_data.selectedCarId),
      laps: 3,
      totalRacers: 4,
      difficulty: _difficulty,
      mode: GameMode.championship,
      championshipRound: _round,
    );

    final RaceResult? result = await Navigator.of(context).push<RaceResult>(
      MaterialPageRoute(
        builder: (_) => RaceScreen(
          config: config,
          progress: _data,
          storage: widget.storage,
          audio: widget.audio,
          onProgressChanged: (next) {
            _data = next;
            widget.onProgressChanged(next);
          },
          isChampionshipFinalRound: isFinalRound,
          checkChampionshipWin: (standings) {
            final tempPoints = Map<String, int>.from(_points);
            for (final s in standings) {
              tempPoints[s.name] = (tempPoints[s.name] ?? 0) + s.pointsAwarded;
            }
            final playerPts = tempPoints['YOU'] ?? 0;
            final maxPts = tempPoints.values.fold<int>(0, (a, b) => a > b ? a : b);
            return playerPts == maxPts;
          },
        ),
      ),
    );

    if (result == null || !mounted) return;
    setState(() {
      for (final s in result.standings) {
        _points[s.name] = (_points[s.name] ?? 0) + s.pointsAwarded;
        _isPlayerMap[s.name] = s.isPlayer;
      }
      if (isFinalRound) {
        _completed = true;
      } else {
        _round += 1;
      }
    });
  }

  void _resetSeries() {
    setState(() {
      _round = 0;
      _completed = false;
      _points.clear();
      _isPlayerMap.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final sorted = _points.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final currentTrack = TrackCatalog.all[_round];
    final playerRank = sorted.indexWhere((e) => _isPlayerMap[e.key] == true) + 1;

    return Scaffold(
      appBar: AppBar(title: const Text('GRAND PRIX CHAMPIONSHIP')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
          child: Row(
            children: [
              // Calendar progression column.
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'DIFFICULTY',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(width: 12),
                        for (final d in Difficulty.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(d.label),
                              selected: _difficulty == d,
                              onSelected: _round == 0 && _points.isEmpty
                                  ? (_) => setState(() => _difficulty = d)
                                  : null,
                              selectedColor: AppTheme.accentAmber,
                              backgroundColor: AppTheme.surface,
                              labelStyle: TextStyle(
                                color: _difficulty == d ? AppTheme.bgDark : AppTheme.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                              showCheckmark: false,
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView.separated(
                        itemCount: TrackCatalog.all.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final spec = TrackCatalog.all[idx];
                          final done = _completed || idx < _round;
                          final active = !_completed && idx == _round;
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: active ? AppTheme.surfaceRaised : AppTheme.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: active
                                    ? AppTheme.accentAmber
                                    : (done ? AppTheme.accentEmerald.withValues(alpha: 0.5) : AppTheme.border),
                                width: active ? 1.8 : 1.0,
                              ),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 14,
                                  backgroundColor: done
                                      ? AppTheme.accentEmerald
                                      : (active ? AppTheme.accentAmber : AppTheme.bgDark),
                                  child: done
                                      ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                                      : Text(
                                          '${idx + 1}',
                                          style: TextStyle(
                                            color: active ? AppTheme.bgDark : AppTheme.textSecondary,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 12,
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        spec.name,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                      ),
                                      Text(
                                        '${spec.location}  •  3 Laps',
                                        style: const TextStyle(
                                          color: AppTheme.textSecondary,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (active)
                                  const Text(
                                    'NEXT',
                                    style: TextStyle(
                                      color: AppTheme.accentAmber,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _completed ? _resetSeries : _launchRound,
                      icon: Icon(_completed ? Icons.refresh_rounded : Icons.play_arrow_rounded),
                      label: Text(
                        _completed
                            ? 'NEW CHAMPIONSHIP'
                            : 'RACE ROUND ${_round + 1}: ${currentTrack.name.toUpperCase()}',
                        style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.1),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _completed ? AppTheme.accentAmber : AppTheme.accentRed,
                        foregroundColor: _completed ? AppTheme.bgDark : Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              // Standings leaderboard.
              Expanded(
                flex: 4,
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'SERIES STANDINGS',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_completed)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: (playerRank == 1 ? AppTheme.accentAmber : AppTheme.surfaceRaised)
                                .withValues(alpha: playerRank == 1 ? 0.18 : 1.0),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: playerRank == 1 ? AppTheme.accentAmber : AppTheme.border,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.emoji_events_rounded,
                                color: playerRank == 1 ? AppTheme.accentAmber : AppTheme.textSecondary,
                                size: 28,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  playerRank == 1
                                      ? 'CHAMPION! Valkyrie X Unlocked!'
                                      : 'Series Complete — Finished ${ordinal(playerRank)}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (sorted.isEmpty)
                        const Expanded(
                          child: Center(
                            child: Text(
                              'Finish Round 1 to score\nchampionship points.\n\n25 • 18 • 15 • 12',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppTheme.textSecondary, height: 1.5),
                            ),
                          ),
                        )
                      else
                        Expanded(
                          child: ListView.separated(
                            itemCount: sorted.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (context, i) {
                              final entry = sorted[i];
                              final isYou = _isPlayerMap[entry.key] == true;
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: isYou
                                      ? AppTheme.accentRed.withValues(alpha: 0.18)
                                      : AppTheme.bgDark,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isYou ? AppTheme.accentRed : Colors.transparent,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 28,
                                      child: Text(
                                        '${i + 1}',
                                        style: const TextStyle(
                                          color: AppTheme.textSecondary,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        entry.key,
                                        style: TextStyle(
                                          color: isYou ? Colors.white : const Color(0xFFCBD5E1),
                                          fontWeight: isYou ? FontWeight.w900 : FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${entry.value} pts',
                                      style: const TextStyle(
                                        color: AppTheme.accentAmber,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
