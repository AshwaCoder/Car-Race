import 'package:flutter/material.dart';

import '../models/game_state.dart';
import '../models/progress_data.dart';
import '../models/track_spec.dart';
import '../rendering/minimap_painter.dart';
import '../theme/app_theme.dart';

class RecordsScreen extends StatelessWidget {
  final ProgressData progress;

  const RecordsScreen({super.key, required this.progress});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isPortrait = size.height >= size.width;
    final tiles = [
      _CareerTile(
        icon: Icons.flag_rounded,
        label: 'RACES',
        value: '${progress.totalRaces}',
        color: AppTheme.accentSky,
      ),
      _CareerTile(
        icon: Icons.looks_one_rounded,
        label: 'WINS',
        value: '${progress.totalWins}',
        color: AppTheme.accentEmerald,
      ),
      _CareerTile(
        icon: Icons.workspace_premium_rounded,
        label: 'PODIUMS',
        value: '${progress.totalPodiums}',
        color: AppTheme.accentAmber,
      ),
      _CareerTile(
        icon: Icons.emoji_events_rounded,
        label: 'CHAMPS',
        value: '${progress.championshipWins}',
        color: AppTheme.accentRed,
      ),
      _CareerTile(
        icon: Icons.air_rounded,
        label: 'DRIFT',
        value: '${progress.totalDriftMeters.round()}m',
        color: const Color(0xFF94A3B8),
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('RECORDS & TROPHIES')),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(isPortrait ? 14 : 20, 6, isPortrait ? 14 : 20, 14),
          child: Column(
            children: [
              // Career overview strip.
              if (isPortrait)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: tiles
                      .map((t) => SizedBox(
                            width: (size.width - 28 - 16) / 3,
                            child: t,
                          ))
                      .toList(),
                )
              else
                Row(
                  children: [
                    for (int i = 0; i < tiles.length; i++) ...[
                      Expanded(child: tiles[i]),
                      if (i < tiles.length - 1) const SizedBox(width: 10),
                    ],
                  ],
                ),
              const SizedBox(height: 14),
              // Per-track records grid.
              Expanded(
                child: GridView.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: isPortrait ? 1 : 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: isPortrait ? 2.75 : 2.35,
                  ),
                  itemCount: TrackCatalog.all.length,
                  itemBuilder: (context, idx) {
                    final spec = TrackCatalog.all[idx];
                    final rec = progress.recordFor(spec.id);
                    final geom = TrackCatalog.geometryFor(spec.id);
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 92,
                            height: double.infinity,
                            child: CustomPaint(
                              painter: MinimapPainter(
                                track: geom,
                                roadColor: spec.theme.curbA,
                                outlineColor: AppTheme.bgDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  spec.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 14,
                                  runSpacing: 4,
                                  children: [
                                    _RecVal('BEST LAP', formatRaceTime(rec.bestLap)),
                                    _RecVal('BEST RACE', formatRaceTime(rec.bestRaceTime)),
                                    _RecVal('BEST FIN', rec.bestPosition == null ? '--' : ordinal(rec.bestPosition!)),
                                    _RecVal('WINS', '${rec.wins} / ${rec.racesPlayed}'),
                                  ],
                                ),
                              ],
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
    );
  }
}

class _CareerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _CareerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
  }
}

class _RecVal extends StatelessWidget {
  final String label;
  final String value;

  const _RecVal(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
