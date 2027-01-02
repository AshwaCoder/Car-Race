import 'package:flutter/material.dart';

import '../models/car_spec.dart';
import '../models/championship_spec.dart';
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
  String _selectedSeriesId = ChampionshipCatalog.all.first.id;
  bool _inSeries = false;
  int _round = 0;
  Difficulty _difficulty = Difficulty.pro;
  int _gridSize = ChampionshipCatalog.all.first.defaultGridSize;
  bool _completed = false;
  List<String> _finalUnlockNames = const [];
  late ProgressData _data;
  final Map<String, int> _points = {};
  final Map<String, bool> _isPlayerMap = {};

  ChampionshipSpec get _series => ChampionshipCatalog.byId(_selectedSeriesId);

  @override
  void initState() {
    super.initState();
    _data = widget.progress;
  }

  void _selectSeries(ChampionshipSpec spec) {
    setState(() {
      _selectedSeriesId = spec.id;
      _gridSize = spec.defaultGridSize;
      _round = 0;
      _completed = false;
      _finalUnlockNames = const [];
      _points.clear();
      _isPlayerMap.clear();
    });
  }

  void _startSeries() {
    setState(() {
      _inSeries = true;
      _round = 0;
      _completed = false;
      _finalUnlockNames = const [];
      _points.clear();
      _isPlayerMap.clear();
    });
  }

  Future<void> _launchRound() async {
    final series = _series;
    final track = TrackCatalog.byId(series.trackIds[_round]);
    final isFinalRound = _round == series.trackIds.length - 1;
    final config = RaceConfig(
      trackId: track.id,
      playerCarId: _data.selectedCarId,
      playerLiveryIndex: _data.liveryFor(_data.selectedCarId),
      laps: series.lapsPerRace,
      totalRacers: _gridSize,
      difficulty: _difficulty,
      mode: GameMode.championship,
      championshipId: series.id,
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
        _finalUnlockNames = result.newlyUnlockedCars
            .map((id) => CarCatalog.byId(id).name)
            .toList();
      } else {
        _round += 1;
      }
    });
  }

  void _resetSeries() {
    setState(() {
      _round = 0;
      _completed = false;
      _finalUnlockNames = const [];
      _points.clear();
      _isPlayerMap.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isPortrait = size.height >= size.width;

    if (!_inSeries) {
      return _buildSeriesPicker(isPortrait);
    }
    return _buildActiveSeries(isPortrait);
  }

  Widget _buildSeriesPicker(bool isPortrait) {
    final series = _series;
    final seriesList = ListView.separated(
      itemCount: ChampionshipCatalog.all.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, idx) {
        final spec = ChampionshipCatalog.all[idx];
        final selected = spec.id == _selectedSeriesId;
        final won = _data.wonChampionshipIds.contains(spec.id);
        return Material(
          color: selected ? AppTheme.surfaceRaised : AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: () => _selectSeries(spec),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selected ? spec.accent : AppTheme.border,
                  width: selected ? 2.0 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: spec.accent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: spec.accent.withValues(alpha: 0.6)),
                    ),
                    child: Icon(
                      won ? Icons.emoji_events_rounded : Icons.flag_rounded,
                      color: spec.accent,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                spec.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            if (won)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.accentEmerald.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'WON',
                                  style: TextStyle(
                                    color: AppTheme.accentEmerald,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          spec.subtitle,
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 11.5,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _InfoPill('${spec.rounds} Rounds', spec.accent),
                            _InfoPill('${spec.lapsPerRace} Laps', AppTheme.textSecondary),
                            _InfoPill('${spec.defaultGridSize} Cars', AppTheme.textSecondary),
                            _InfoPill(spec.trophyLabel, AppTheme.accentAmber),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    final launchPanel = Container(
      padding: EdgeInsets.all(isPortrait ? 14 : 18),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: series.accent.withValues(alpha: 0.6)),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              series.name.toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${series.rounds} circuits  •  ${series.lapsPerRace} laps/race  •  ${series.trophyLabel}',
              style: TextStyle(color: series.accent, fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final tid in series.trackIds)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.bgDark,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Text(
                      TrackCatalog.byId(tid).name,
                      style: const TextStyle(
                        color: Color(0xFFCBD5E1),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const Divider(height: 18, color: AppTheme.border),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const SizedBox(
                  width: 72,
                  child: Text(
                    'AI LEVEL',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
                for (final d in Difficulty.values)
                  ChoiceChip(
                    label: Text(d.label),
                    selected: _difficulty == d,
                    onSelected: (_) => setState(() => _difficulty = d),
                    selectedColor: AppTheme.accentAmber,
                    backgroundColor: AppTheme.bgDark,
                    labelStyle: TextStyle(
                      color: _difficulty == d ? AppTheme.bgDark : AppTheme.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const SizedBox(
                  width: 72,
                  child: Text(
                    'GRID SIZE',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
                for (final g in const [6, 8, 10])
                  ChoiceChip(
                    label: Text('$g Cars'),
                    selected: _gridSize == g,
                    onSelected: (_) => setState(() => _gridSize = g),
                    selectedColor: series.accent,
                    backgroundColor: AppTheme.bgDark,
                    labelStyle: TextStyle(
                      color: _gridSize == g ? Colors.white : AppTheme.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _startSeries,
              icon: const Icon(Icons.emoji_events_rounded, size: 22),
              label: const Text(
                'ENTER CHAMPIONSHIP',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: series.accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('CHAMPIONSHIPS'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
              child: Text(
                '${_data.wonChampionshipIds.length}/${ChampionshipCatalog.all.length} WON',
                style: const TextStyle(
                  color: AppTheme.accentAmber,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.0,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(isPortrait ? 14 : 20, 6, isPortrait ? 14 : 20, 14),
          child: isPortrait
              ? Column(
                  children: [
                    Expanded(flex: 5, child: seriesList),
                    const SizedBox(height: 12),
                    launchPanel,
                  ],
                )
              : Row(
                  children: [
                    Expanded(flex: 5, child: seriesList),
                    const SizedBox(width: 18),
                    Expanded(flex: 4, child: launchPanel),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildActiveSeries(bool isPortrait) {
    final series = _series;
    final sorted = _points.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final currentTrack = TrackCatalog.byId(series.trackIds[_round]);
    final playerRank = sorted.indexWhere((e) => _isPlayerMap[e.key] == true) + 1;

    final calendarPanel = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            _InfoPill('${series.rounds} Rounds', series.accent),
            _InfoPill('${series.lapsPerRace} Laps', AppTheme.textSecondary),
            _InfoPill('$_gridSize Cars', AppTheme.textSecondary),
            _InfoPill(_difficulty.label, AppTheme.accentAmber),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: ListView.separated(
            itemCount: series.trackIds.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, idx) {
              final spec = TrackCatalog.byId(series.trackIds[idx]);
              final done = _completed || idx < _round;
              final active = !_completed && idx == _round;
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: active ? AppTheme.surfaceRaised : AppTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: active
                        ? series.accent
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
                          : (active ? series.accent : AppTheme.bgDark),
                      child: done
                          ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                          : Text(
                              '${idx + 1}',
                              style: TextStyle(
                                color: active ? Colors.white : AppTheme.textSecondary,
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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            '${spec.location}  •  ${series.lapsPerRace} Laps',
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (active)
                      Text(
                        'NEXT',
                        style: TextStyle(
                          color: series.accent,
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
        const SizedBox(height: 10),
        ElevatedButton.icon(
          onPressed: _completed ? _resetSeries : _launchRound,
          icon: Icon(_completed ? Icons.refresh_rounded : Icons.play_arrow_rounded),
          label: Text(
            _completed
                ? 'RACE AGAIN'
                : 'ROUND ${_round + 1}/${series.rounds}: ${currentTrack.name.toUpperCase()}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.0),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: _completed ? AppTheme.accentAmber : series.accent,
            foregroundColor: _completed ? AppTheme.bgDark : Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 13),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ],
    );

    final standingsPanel = Container(
      padding: EdgeInsets.all(isPortrait ? 14 : 18),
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
          const SizedBox(height: 10),
          if (_completed)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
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
                    size: 26,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      playerRank == 1
                          ? (_finalUnlockNames.isNotEmpty
                              ? 'CHAMPION! Unlocked ${_finalUnlockNames.join(", ")}!'
                              : 'CHAMPION! ${series.trophyLabel} Earned!')
                          : 'Series Complete — Finished ${ordinal(playerRank)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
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
                  'Finish Round 1 to score points.\n25 • 18 • 15 • 12 • 10 • 8 • 6 • 4 • 2 • 1',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 12, height: 1.5),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                itemCount: sorted.length,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (context, i) {
                  final entry = sorted[i];
                  final isYou = _isPlayerMap[entry.key] == true;
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                          width: 26,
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
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(series.name.toUpperCase()),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => setState(() => _inSeries = false),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(isPortrait ? 14 : 20, 6, isPortrait ? 14 : 20, 14),
          child: isPortrait
              ? Column(
                  children: [
                    Expanded(flex: 6, child: calendarPanel),
                    const SizedBox(height: 12),
                    Expanded(flex: 4, child: standingsPanel),
                  ],
                )
              : Row(
                  children: [
                    Expanded(flex: 5, child: calendarPanel),
                    const SizedBox(width: 20),
                    Expanded(flex: 4, child: standingsPanel),
                  ],
                ),
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final String text;
  final Color color;

  const _InfoPill(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}
