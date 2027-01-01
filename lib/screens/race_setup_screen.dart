import 'package:flutter/material.dart';

import '../models/game_state.dart';
import '../models/progress_data.dart';
import '../models/track_spec.dart';
import '../rendering/minimap_painter.dart';
import '../services/audio_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import 'race_screen.dart';

class RaceSetupScreen extends StatefulWidget {
  final ProgressData progress;
  final StorageService storage;
  final AudioService audio;
  final ValueChanged<ProgressData> onProgressChanged;

  const RaceSetupScreen({
    super.key,
    required this.progress,
    required this.storage,
    required this.audio,
    required this.onProgressChanged,
  });

  @override
  State<RaceSetupScreen> createState() => _RaceSetupScreenState();
}

class _RaceSetupScreenState extends State<RaceSetupScreen> {
  String _selectedTrackId = TrackCatalog.all.first.id;
  int _laps = 3;
  Difficulty _difficulty = Difficulty.pro;
  int _totalRacers = 4;

  void _startRace() {
    final config = RaceConfig(
      trackId: _selectedTrackId,
      playerCarId: widget.progress.selectedCarId,
      playerLiveryIndex: widget.progress.liveryFor(widget.progress.selectedCarId),
      laps: _laps,
      totalRacers: _totalRacers,
      difficulty: _difficulty,
      mode: GameMode.quickRace,
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RaceScreen(
          config: config,
          progress: widget.progress,
          storage: widget.storage,
          audio: widget.audio,
          onProgressChanged: widget.onProgressChanged,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedSpec = TrackCatalog.byId(_selectedTrackId);
    final selectedRecord = widget.progress.recordFor(_selectedTrackId);

    return Scaffold(
      appBar: AppBar(title: const Text('SELECT CIRCUIT')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
          child: Row(
            children: [
              // Track grid.
              Expanded(
                flex: 6,
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.55,
                  ),
                  itemCount: TrackCatalog.all.length,
                  itemBuilder: (context, index) {
                    final spec = TrackCatalog.all[index];
                    final selected = spec.id == _selectedTrackId;
                    final rec = widget.progress.recordFor(spec.id);
                    return _TrackCard(
                      spec: spec,
                      record: rec,
                      selected: selected,
                      onTap: () => setState(() => _selectedTrackId = spec.id),
                    );
                  },
                ),
              ),
              const SizedBox(width: 18),
              // Race options panel.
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
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        selectedSpec.name.toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${selectedSpec.location}  •  ${selectedSpec.cornerCount} corners',
                        style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        selectedSpec.description,
                        style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 12.5, height: 1.35),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _MiniStat(label: 'BEST LAP', value: formatRaceTime(selectedRecord.bestLap)),
                          const SizedBox(width: 12),
                          _MiniStat(label: 'BEST RACE', value: formatRaceTime(selectedRecord.bestRaceTime)),
                        ],
                      ),
                      const Divider(height: 22, color: AppTheme.border),
                      _OptionRow<int>(
                        label: 'LAPS',
                        values: const [2, 3, 5],
                        selected: _laps,
                        labelOf: (v) => '$v',
                        onChanged: (v) => setState(() => _laps = v),
                      ),
                      const SizedBox(height: 10),
                      _OptionRow<Difficulty>(
                        label: 'AI LEVEL',
                        values: Difficulty.values,
                        selected: _difficulty,
                        labelOf: (v) => v.label,
                        onChanged: (v) => setState(() => _difficulty = v),
                      ),
                      const SizedBox(height: 10),
                      _OptionRow<int>(
                        label: 'GRID SIZE',
                        values: const [4, 6],
                        selected: _totalRacers,
                        labelOf: (v) => '$v Cars',
                        onChanged: (v) => setState(() => _totalRacers = v),
                      ),
                      const Spacer(),
                      ElevatedButton.icon(
                        onPressed: _startRace,
                        icon: const Icon(Icons.play_arrow_rounded, size: 24),
                        label: const Text(
                          'START RACE',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.6,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.accentRed,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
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

class _TrackCard extends StatelessWidget {
  final TrackSpec spec;
  final TrackRecord record;
  final bool selected;
  final VoidCallback onTap;

  const _TrackCard({
    required this.spec,
    required this.record,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final geom = TrackCatalog.geometryFor(spec.id);
    return Material(
      color: selected ? AppTheme.surfaceRaised : AppTheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppTheme.accentRed : AppTheme.border,
              width: selected ? 2.0 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 5,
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
                    const SizedBox(height: 2),
                    Text(
                      spec.location,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: spec.theme.curbA.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            spec.difficultyLabel.toUpperCase(),
                            style: TextStyle(
                              color: spec.theme.curbA,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (record.wins > 0) ...[
                          const SizedBox(width: 6),
                          const Icon(Icons.emoji_events_rounded, size: 13, color: AppTheme.accentAmber),
                          const SizedBox(width: 2),
                          Text(
                            '${record.wins}',
                            style: const TextStyle(
                              color: AppTheme.accentAmber,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 4,
                child: CustomPaint(
                  painter: MinimapPainter(
                    track: geom,
                    roadColor: spec.theme.curbB,
                    outlineColor: spec.theme.groundBase,
                    showBackground: true,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;

  const _MiniStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.bgDark,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0,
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
        ),
      ),
    );
  }
}

class _OptionRow<T> extends StatelessWidget {
  final String label;
  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;

  const _OptionRow({
    required this.label,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
        ),
        Expanded(
          child: Wrap(
            spacing: 6,
            children: values.map((v) {
              final active = v == selected;
              return ChoiceChip(
                label: Text(labelOf(v)),
                selected: active,
                onSelected: (_) => onChanged(v),
                selectedColor: AppTheme.accentRed,
                backgroundColor: AppTheme.bgDark,
                side: BorderSide(color: active ? AppTheme.accentRed : AppTheme.border),
                labelStyle: TextStyle(
                  color: active ? Colors.white : AppTheme.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
                visualDensity: VisualDensity.compact,
                showCheckmark: false,
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}
