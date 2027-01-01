import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../game/race_car.dart';
import '../game/race_engine.dart';
import '../models/car_spec.dart';
import '../models/game_state.dart';
import '../models/progress_data.dart';
import '../rendering/car_painter.dart';
import '../rendering/track_renderer.dart';
import '../services/audio_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import 'championship_screen.dart';
import 'garage_screen.dart';
import 'race_setup_screen.dart';
import 'records_screen.dart';

class HomeScreen extends StatefulWidget {
  final ProgressData progress;
  final StorageService storage;
  final AudioService audio;
  final ValueChanged<ProgressData> onProgressChanged;

  const HomeScreen({
    super.key,
    required this.progress,
    required this.storage,
    required this.audio,
    required this.onProgressChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final RaceEngine _demoEngine;
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  double _tick = 0;

  @override
  void initState() {
    super.initState();
    _demoEngine = RaceEngine(
      config: RaceConfig(
        trackId: 'sunstone',
        playerCarId: widget.progress.selectedCarId,
        playerLiveryIndex: widget.progress.liveryFor(widget.progress.selectedCarId),
        laps: 99,
        totalRacers: 5,
        difficulty: Difficulty.pro,
      ),
      demoMode: true,
    );
    _ticker = createTicker((elapsed) {
      final dt = _lastElapsed == Duration.zero
          ? 0.016
          : (elapsed - _lastElapsed).inMicroseconds / 1e6;
      _lastElapsed = elapsed;
      _demoEngine.step(dt, CarInput.idle);
      if (mounted) {
        setState(() {
          _tick += dt;
        });
      }
    });
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _toggleMute() {
    final next = widget.progress.copyWith(soundMuted: !widget.progress.soundMuted);
    widget.audio.setMuted(next.soundMuted);
    widget.storage.save(next);
    widget.onProgressChanged(next);
  }

  void _toggleControlMode() {
    final nextMode = widget.progress.controlMode == ControlMode.touch
        ? ControlMode.tilt
        : ControlMode.touch;
    final next = widget.progress.copyWith(controlMode: nextMode);
    widget.storage.save(next);
    widget.onProgressChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final car = CarCatalog.byId(widget.progress.selectedCarId);
    final liveryIndex = widget.progress.liveryFor(car.id);

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Live AI demo race running in the background.
          CustomPaint(
            painter: TrackRenderer(engine: _demoEngine, repaintTick: _tick),
          ),
          // Crisp directional dark scrim for high legibility without hiding the track.
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  AppTheme.bgDark.withValues(alpha: 0.90),
                  AppTheme.bgDark.withValues(alpha: 0.65),
                  AppTheme.bgDark.withValues(alpha: 0.25),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
              child: Row(
                children: [
                  // Left command column.
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 5,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppTheme.accentRed,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'APEX CIRCUIT',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 34,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 3.0,
                                    height: 1.0,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'TOP-DOWN GRAND PRIX',
                                  style: TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 2.8,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        SizedBox(
                          width: 280,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _MenuButton(
                                label: 'QUICK RACE',
                                icon: Icons.flag_rounded,
                                primary: true,
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => RaceSetupScreen(
                                      progress: widget.progress,
                                      storage: widget.storage,
                                      audio: widget.audio,
                                      onProgressChanged: widget.onProgressChanged,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              _MenuButton(
                                label: 'CHAMPIONSHIP',
                                icon: Icons.emoji_events_rounded,
                                accent: AppTheme.accentAmber,
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => ChampionshipScreen(
                                      progress: widget.progress,
                                      storage: widget.storage,
                                      audio: widget.audio,
                                      onProgressChanged: widget.onProgressChanged,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: _MenuButton(
                                      label: 'GARAGE',
                                      icon: Icons.directions_car_filled_rounded,
                                      compact: true,
                                      onTap: () => Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => GarageScreen(
                                            progress: widget.progress,
                                            storage: widget.storage,
                                            onProgressChanged: widget.onProgressChanged,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _MenuButton(
                                      label: 'RECORDS',
                                      icon: Icons.leaderboard_rounded,
                                      compact: true,
                                      onTap: () => Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => RecordsScreen(
                                            progress: widget.progress,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            _QuickToggleChip(
                              icon: widget.progress.soundMuted
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                              label: widget.progress.soundMuted ? 'Muted' : 'Sound On',
                              onTap: _toggleMute,
                            ),
                            _QuickToggleChip(
                              icon: widget.progress.controlMode == ControlMode.tilt
                                  ? Icons.screen_rotation_rounded
                                  : Icons.gamepad_rounded,
                              label: widget.progress.controlMode.label,
                              onTap: _toggleControlMode,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Right active-car showcase badge on wide screens.
                  Expanded(
                    flex: 4,
                    child: Align(
                      alignment: Alignment.bottomRight,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.surface.withValues(alpha: 0.82),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 104,
                              height: 64,
                              child: CarPreviewWidget(
                                spec: car,
                                liveryIndex: liveryIndex,
                                scale: 1.55,
                                angle: -0.22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'ACTIVE CAR',
                                  style: TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.6,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  car.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${car.archetype}  •  ${widget.progress.totalWins} Wins',
                                  style: const TextStyle(
                                    color: AppTheme.accentAmber,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool primary;
  final bool compact;
  final Color? accent;
  final VoidCallback onTap;

  const _MenuButton({
    required this.label,
    required this.icon,
    this.primary = false,
    this.compact = false,
    this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = primary
        ? AppTheme.accentRed
        : AppTheme.surface.withValues(alpha: 0.9);
    final borderColor = primary
        ? AppTheme.accentRed
        : (accent ?? Colors.white.withValues(alpha: 0.16));

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 18,
            vertical: compact ? 12 : 15,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor, width: primary ? 0 : 1.1),
          ),
          child: Row(
            mainAxisAlignment:
                compact ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              Icon(
                icon,
                color: primary ? Colors.white : (accent ?? AppTheme.textPrimary),
                size: compact ? 18 : 22,
              ),
              SizedBox(width: compact ? 6 : 12),
              Text(
                label,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: compact ? 13 : 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickToggleChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickToggleChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surface.withValues(alpha: 0.8),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: AppTheme.textSecondary),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
