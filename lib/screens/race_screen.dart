import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../game/race_car.dart';
import '../game/race_engine.dart';
import '../models/car_spec.dart';
import '../models/game_state.dart';
import '../models/progress_data.dart';
import '../rendering/minimap_painter.dart';
import '../rendering/track_renderer.dart';
import '../services/audio_service.dart';
import '../services/storage_service.dart';
import '../services/tilt_service.dart';
import '../theme/app_theme.dart';

class RaceScreen extends StatefulWidget {
  final RaceConfig config;
  final ProgressData progress;
  final StorageService storage;
  final AudioService audio;
  final ValueChanged<ProgressData> onProgressChanged;
  final bool isChampionshipFinalRound;
  final bool Function(List<RacerStanding> standings)? checkChampionshipWin;

  const RaceScreen({
    super.key,
    required this.config,
    required this.progress,
    required this.storage,
    required this.audio,
    required this.onProgressChanged,
    this.isChampionshipFinalRound = false,
    this.checkChampionshipWin,
  });

  @override
  State<RaceScreen> createState() => _RaceScreenState();
}

class _RaceScreenState extends State<RaceScreen>
    with SingleTickerProviderStateMixin {
  late final RaceEngine _engine;
  late final Ticker _ticker;
  final TiltService _tilt = TiltService();
  final FocusNode _focusNode = FocusNode();

  Duration _lastElapsed = Duration.zero;
  double _tick = 0;
  bool _paused = false;
  bool _outcomeSaved = false;
  RaceResult? _raceResult;
  late ProgressData _data;

  // Keyboard inputs.
  final Set<LogicalKeyboardKey> _pressedKeys = {};

  // Multi-touch control flags.
  bool _touchLeft = false;
  bool _touchRight = false;
  bool _touchGas = false;
  bool _touchBrake = false;
  bool _touchDrift = false;
  bool _touchNitro = false;

  bool get _isMobileTouchPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    _data = widget.progress;
    _engine = RaceEngine(
      config: widget.config,
      cameraMode: _data.cameraMode,
      callbacks: RaceCallbacks(
        onCountdownTick: (_) {
          HapticFeedback.selectionClick();
          widget.audio.playCountdownBeep();
        },
        onRaceGo: () {
          HapticFeedback.mediumImpact();
          widget.audio.playCountdownGo();
        },
        onPlayerLap: (_, __) {
          HapticFeedback.lightImpact();
          widget.audio.playLap();
        },
        onPlayerNitro: () {
          HapticFeedback.mediumImpact();
          widget.audio.playNitro();
        },
        onPlayerMiniTurbo: (tier) {
          if (tier >= 2) {
            HapticFeedback.mediumImpact();
          } else {
            HapticFeedback.lightImpact();
          }
        },
        onPlayerBump: (intensity) {
          if (intensity > 0.5) {
            HapticFeedback.heavyImpact();
          } else {
            HapticFeedback.lightImpact();
          }
          widget.audio.playBump(intensity);
        },
        onPlayerFinish: (_) {
          HapticFeedback.heavyImpact();
          widget.audio.playFinish();
          _saveRaceOutcome();
        },
      ),
    );

    if (_data.controlMode == ControlMode.tilt && _isMobileTouchPlatform) {
      _tilt.start(sensitivity: _data.tiltSensitivity);
    }

    _ticker = createTicker((elapsed) {
      final dt = _lastElapsed == Duration.zero
          ? 0.016
          : (elapsed - _lastElapsed).inMicroseconds / 1e6;
      _lastElapsed = elapsed;
      if (_paused) return;

      _engine.step(dt, _readInput());

      final p = _engine.playerCar;
      widget.audio.updateLoops(
        active: _engine.phase == RacePhase.racing && !p.finished,
        normalizedSpeed: (p.speed / p.spec.maxSpeed).clamp(0.0, 1.3),
        drifting: p.isDrifting,
        nitroActive: p.isNitroActive,
      );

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
    _tilt.stop();
    widget.audio.stopLoops();
    _focusNode.dispose();
    super.dispose();
  }

  CarInput _readInput() {
    final keyGas = _pressedKeys.contains(LogicalKeyboardKey.arrowUp) ||
        _pressedKeys.contains(LogicalKeyboardKey.keyW);
    final keyBrake = _pressedKeys.contains(LogicalKeyboardKey.arrowDown) ||
        _pressedKeys.contains(LogicalKeyboardKey.keyS);
    final keyLeft = _pressedKeys.contains(LogicalKeyboardKey.arrowLeft) ||
        _pressedKeys.contains(LogicalKeyboardKey.keyA);
    final keyRight = _pressedKeys.contains(LogicalKeyboardKey.arrowRight) ||
        _pressedKeys.contains(LogicalKeyboardKey.keyD);
    final keyDrift = _pressedKeys.contains(LogicalKeyboardKey.shiftLeft) ||
        _pressedKeys.contains(LogicalKeyboardKey.shiftRight);
    final keyNitro = _pressedKeys.contains(LogicalKeyboardKey.space);

    double steer = 0;
    if (keyLeft || _touchLeft) steer -= 1;
    if (keyRight || _touchRight) steer += 1;
    if (steer == 0 && _data.controlMode == ControlMode.tilt && _tilt.isRunning) {
      steer = _tilt.steerValue;
    }

    final gas = (keyGas || _touchGas) ? 1.0 : 0.0;
    final brake = (keyBrake || _touchBrake) ? 1.0 : 0.0;
    final drift = keyDrift || _touchDrift || (brake > 0 && _engine.playerCar.speed > 210);
    final nitro = keyNitro || _touchNitro;

    return CarInput(
      throttle: gas,
      brake: brake,
      steer: steer.clamp(-1.0, 1.0),
      drift: drift,
      nitro: nitro,
    );
  }

  Future<void> _saveRaceOutcome() async {
    if (_outcomeSaved) return;
    _outcomeSaved = true;
    final standings = _engine.buildStandingsSnapshot();
    final wonChamp = widget.config.mode == GameMode.championship &&
        widget.isChampionshipFinalRound &&
        (widget.checkChampionshipWin?.call(standings) ?? false);

    final (nextData, result) = await widget.storage.recordRaceOutcome(
      current: _data,
      config: widget.config,
      standings: standings,
      wonChampionship: wonChamp,
    );
    _data = nextData;
    widget.onProgressChanged(nextData);
    if (mounted) {
      setState(() => _raceResult = result);
    }
  }

  void _togglePause() {
    if (_engine.resultsReady) return;
    setState(() => _paused = !_paused);
    if (_paused) {
      widget.audio.stopLoops();
    }
  }

  void _toggleMute() {
    final next = _data.copyWith(soundMuted: !_data.soundMuted);
    widget.audio.setMuted(next.soundMuted);
    widget.storage.save(next);
    setState(() => _data = next);
    widget.onProgressChanged(next);
  }

  void _toggleControlMode() {
    final nextMode = _data.controlMode == ControlMode.touch
        ? ControlMode.tilt
        : ControlMode.touch;
    final next = _data.copyWith(controlMode: nextMode);
    if (nextMode == ControlMode.tilt && _isMobileTouchPlatform) {
      _tilt.start(sensitivity: next.tiltSensitivity);
    } else {
      _tilt.stop();
    }
    widget.storage.save(next);
    setState(() => _data = next);
    widget.onProgressChanged(next);
  }

  void _toggleCameraMode() {
    final nextMode = _data.cameraMode == CameraMode.chaseUp
        ? CameraMode.fixed
        : CameraMode.chaseUp;
    _engine.cameraMode = nextMode;
    if (nextMode == CameraMode.chaseUp) {
      _engine.cameraHeading = _engine.playerCar.heading;
    }
    final next = _data.copyWith(cameraMode: nextMode);
    widget.storage.save(next);
    setState(() => _data = next);
    widget.onProgressChanged(next);
  }

  void _restartRace() {
    setState(() {
      _paused = false;
      _outcomeSaved = false;
      _raceResult = null;
      _touchLeft = _touchRight = _touchGas = _touchBrake = _touchDrift = _touchNitro = false;
      _engine.restart();
    });
  }

  void _handleKeyEvent(KeyEvent event) {
    final key = event.logicalKey;
    if (event is KeyDownEvent) {
      _pressedKeys.add(key);
      if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.keyP) {
        _togglePause();
      } else if (key == LogicalKeyboardKey.keyR && !_engine.resultsReady) {
        _restartRace();
      } else if (key == LogicalKeyboardKey.keyM) {
        _toggleMute();
      }
    } else if (event is KeyUpEvent) {
      _pressedKeys.remove(key);
    }
  }

  @override
  Widget build(BuildContext context) {
    final player = _engine.playerCar;
    final showTouchControls = _isMobileTouchPlatform ||
        MediaQuery.of(context).size.width < 920;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_engine.resultsReady) {
          Navigator.of(context).pop(_raceResult);
        } else {
          _togglePause();
        }
      },
      child: KeyboardListener(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _handleKeyEvent,
        child: Scaffold(
          backgroundColor: AppTheme.bgDark,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // Live world canvas.
              RepaintBoundary(
                child: CustomPaint(
                  painter: TrackRenderer(engine: _engine, repaintTick: _tick),
                ),
              ),

              // Top HUD bar.
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Column(
                    children: [
                      // Top HUD bar (compact on portrait phones to avoid overflow).
                      Builder(builder: (context) {
                        final narrow = MediaQuery.of(context).size.width < 480;
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Position & Lap block.
                            Flexible(
                              child: _HudCard(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'POS',
                                          style: TextStyle(
                                            color: AppTheme.textSecondary,
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 1.0,
                                          ),
                                        ),
                                        RichText(
                                          text: TextSpan(
                                            children: [
                                              TextSpan(
                                                text: ordinal(player.positionRank),
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: narrow ? 18 : 22,
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                              TextSpan(
                                                text: '/${_engine.cars.length}',
                                                style: TextStyle(
                                                  color: AppTheme.textSecondary,
                                                  fontSize: narrow ? 11 : 13,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(width: narrow ? 10 : 16),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'LAP',
                                          style: TextStyle(
                                            color: AppTheme.textSecondary,
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 1.0,
                                          ),
                                        ),
                                        Text(
                                          '${player.currentLap.clamp(1, widget.config.laps)}/${widget.config.laps}',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: narrow ? 17 : 20,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            for (final bit in const [1, 2, 4])
                                              Container(
                                                margin: const EdgeInsets.only(right: 2.5),
                                                width: narrow ? 8 : 10,
                                                height: 3.5,
                                                decoration: BoxDecoration(
                                                  borderRadius: BorderRadius.circular(2),
                                                  color: (player.checkpointMask & bit) != 0
                                                      ? AppTheme.accentEmerald
                                                      : Colors.white.withValues(alpha: 0.2),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    SizedBox(width: narrow ? 10 : 16),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'TIME',
                                          style: TextStyle(
                                            color: AppTheme.textSecondary,
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 1.0,
                                          ),
                                        ),
                                        Text(
                                          formatRaceTime(_engine.raceTime),
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: narrow ? 13 : 15,
                                            fontWeight: FontWeight.w800,
                                            fontFeatures: const [FontFeature.tabularFigures()],
                                          ),
                                        ),
                                        if (player.bestLapTime > 0)
                                          Text(
                                            'B ${formatRaceTime(player.bestLapTime)}',
                                            style: const TextStyle(
                                              color: AppTheme.accentEmerald,
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                              fontFeatures: [FontFeature.tabularFigures()],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Minimap + quick actions.
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: narrow ? 78 : 112,
                                  height: narrow ? 56 : 74,
                                  child: CustomPaint(
                                    painter: MinimapPainter(
                                      track: _engine.track,
                                      cars: _engine.cars,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Column(
                                  children: [
                                    _HudIconButton(
                                      icon: _data.soundMuted
                                          ? Icons.volume_off_rounded
                                          : Icons.volume_up_rounded,
                                      onTap: _toggleMute,
                                    ),
                                    const SizedBox(height: 6),
                                    _HudIconButton(
                                      icon: Icons.pause_rounded,
                                      onTap: _togglePause,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        );
                      }),

                      // Wrong-way warning.
                      if (player.isWrongWay && _engine.phase == RacePhase.racing)
                        Container(
                          margin: const EdgeInsets.only(top: 10),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppTheme.accentRed,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.u_turn_left_rounded, color: Colors.white, size: 18),
                              SizedBox(width: 6),
                              Text(
                                'WRONG WAY',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),

                      const Spacer(),

                      // Bottom telemetry + controls (stacked on portrait so thumbs never overlap HUD).
                      Builder(builder: (context) {
                        final isPortrait =
                            MediaQuery.of(context).size.height >= MediaQuery.of(context).size.width;

                        final steeringWidget = (_data.controlMode == ControlMode.tilt &&
                                _isMobileTouchPlatform)
                            ? _HudCard(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.screen_rotation_rounded,
                                        size: 18, color: AppTheme.accentAmber),
                                    const SizedBox(width: 6),
                                    const Text(
                                      'TILT',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                                    ),
                                    const SizedBox(width: 8),
                                    InkWell(
                                      onTap: _tilt.calibrate,
                                      child: const Text(
                                        'ZERO',
                                        style: TextStyle(
                                          color: AppTheme.accentSky,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : (showTouchControls
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _DrivePad(
                                        icon: Icons.chevron_left_rounded,
                                        size: isPortrait ? 68 : 64,
                                        active: _touchLeft,
                                        onChanged: (v) => setState(() => _touchLeft = v),
                                      ),
                                      const SizedBox(width: 10),
                                      _DrivePad(
                                        icon: Icons.chevron_right_rounded,
                                        size: isPortrait ? 68 : 64,
                                        active: _touchRight,
                                        onChanged: (v) => setState(() => _touchRight = v),
                                      ),
                                    ],
                                  )
                                : const _HudCard(
                                    child: Text(
                                      'WASD / Arrows  •  Shift Drift  •  Space Nitro',
                                      style: TextStyle(
                                        color: AppTheme.textSecondary,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ));

                        final telemetryCard = _HudCard(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 68,
                                height: 44,
                                child: CustomPaint(
                                  painter: _SpeedArcPainter(
                                    ratio: (player.speed / (player.spec.maxSpeed * 1.15))
                                        .clamp(0.0, 1.0),
                                    isBoost:
                                        player.isNitroActive || player.miniTurboRemaining > 0,
                                  ),
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Padding(
                                      padding: const EdgeInsets.only(bottom: 1),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '${player.speedKmh.toInt()}',
                                            style: TextStyle(
                                              color: player.isNitroActive
                                                  ? AppTheme.accentSky
                                                  : (player.miniTurboRemaining > 0
                                                      ? AppTheme.accentAmber
                                                      : Colors.white),
                                              fontSize: 21,
                                              fontWeight: FontWeight.w900,
                                              height: 1.0,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures()
                                              ],
                                            ),
                                          ),
                                          const Text(
                                            'KM/H',
                                            style: TextStyle(
                                              color: AppTheme.textSecondary,
                                              fontSize: 8,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 1.0,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        player.isNitroActive ? 'NITRO!' : 'NITRO',
                                        style: TextStyle(
                                          color: player.nitro >= 0.25
                                              ? AppTheme.accentSky
                                              : AppTheme.textSecondary,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 1.1,
                                        ),
                                      ),
                                      if (player.isDrafting) ...[
                                        const SizedBox(width: 6),
                                        const Text(
                                          'DRAFT',
                                          style: TextStyle(
                                            color: AppTheme.accentAmber,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ] else if (player.isDrifting) ...[
                                        const SizedBox(width: 6),
                                        Text(
                                          player.driftTier >= 2 ? 'DRIFT II' : 'DRIFT',
                                          style: TextStyle(
                                            color: player.driftTier >= 2
                                                ? AppTheme.accentSky
                                                : AppTheme.accentAmber,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  SizedBox(
                                    width: 90,
                                    height: 10,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(5),
                                      child: LinearProgressIndicator(
                                        value: player.nitro,
                                        backgroundColor: Colors.black38,
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          player.isNitroActive
                                              ? const Color(0xFFFDE047)
                                              : AppTheme.accentSky,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );

                        final pedalsWidget = showTouchControls
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _DrivePad(
                                    icon: Icons.bolt_rounded,
                                    label: 'NOS',
                                    color: AppTheme.accentSky,
                                    size: isPortrait ? 52 : 56,
                                    active: _touchNitro,
                                    onChanged: (v) => setState(() => _touchNitro = v),
                                  ),
                                  const SizedBox(width: 7),
                                  _DrivePad(
                                    icon: Icons.stop_rounded,
                                    label: 'DRF',
                                    color: AppTheme.accentAmber,
                                    size: isPortrait ? 52 : 56,
                                    active: _touchBrake || _touchDrift,
                                    onChanged: (v) => setState(() {
                                      _touchBrake = v;
                                      _touchDrift = v;
                                    }),
                                  ),
                                  const SizedBox(width: 7),
                                  _DrivePad(
                                    icon: Icons.arrow_upward_rounded,
                                    label: 'GAS',
                                    color: AppTheme.accentEmerald,
                                    size: isPortrait ? 64 : 66,
                                    active: _touchGas,
                                    onChanged: (v) => setState(() => _touchGas = v),
                                  ),
                                ],
                              )
                            : null;

                        if (isPortrait) {
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              telemetryCard,
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  steeringWidget,
                                  if (pedalsWidget != null) pedalsWidget,
                                ],
                              ),
                            ],
                          );
                        }

                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            steeringWidget,
                            const Spacer(),
                            telemetryCard,
                            if (pedalsWidget != null) ...[
                              const SizedBox(width: 12),
                              pedalsWidget,
                            ],
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              ),

              // Countdown lights banner.
              if (_engine.phase == RacePhase.countdown)
                Center(child: _CountdownGantry(secondsLeft: _engine.countdownTimer)),

              // GO! / Lap banner.
              if (_engine.goBannerTimer > 0)
                const Center(
                  child: _BannerText(
                    text: 'GO!',
                    color: AppTheme.accentEmerald,
                    fontSize: 64,
                  ),
                )
              else if (_engine.lapBannerTimer > 0 && _engine.lapBannerText != null)
                Align(
                  alignment: const Alignment(0, -0.35),
                  child: _BannerText(
                    text: _engine.lapBannerText!,
                    color: AppTheme.accentAmber,
                    fontSize: 34,
                  ),
                ),

              // Event toast (mini-turbo, overtake, personal best lap).
              if (_engine.eventBannerTimer > 0 && _engine.eventBannerText != null)
                Align(
                  alignment: const Alignment(0, -0.62),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: _engine.eventBannerColor, width: 1.5),
                    ),
                    child: Text(
                      _engine.eventBannerText!,
                      style: TextStyle(
                        color: _engine.eventBannerColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ),
                ),

              // Pause overlay.
              if (_paused) _buildPauseOverlay(),

              // Post-race Results overlay.
              if (_engine.resultsReady && _raceResult != null)
                _buildResultsOverlay(_raceResult!),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPauseOverlay() {
    final screenW = MediaQuery.of(context).size.width;
    return Container(
      color: Colors.black.withValues(alpha: 0.65),
      child: Center(
        child: Container(
          width: math.min(340, screenW - 32),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'PAUSED',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2.0,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Camera', style: TextStyle(fontWeight: FontWeight.w700)),
                  TextButton.icon(
                    onPressed: _toggleCameraMode,
                    icon: Icon(
                      _data.cameraMode == CameraMode.chaseUp
                          ? Icons.navigation_rounded
                          : Icons.map_rounded,
                      size: 18,
                    ),
                    label: Text(_data.cameraMode.label),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Controls', style: TextStyle(fontWeight: FontWeight.w700)),
                  TextButton.icon(
                    onPressed: _toggleControlMode,
                    icon: Icon(
                      _data.controlMode == ControlMode.tilt
                          ? Icons.screen_rotation_rounded
                          : Icons.gamepad_rounded,
                      size: 18,
                    ),
                    label: Text(_data.controlMode.label),
                  ),
                ],
              ),
              if (_data.controlMode == ControlMode.tilt)
                Row(
                  children: [
                    const Text('Sensitivity', style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                    Expanded(
                      child: Slider(
                        min: 0.6,
                        max: 1.8,
                        value: _data.tiltSensitivity.clamp(0.6, 1.8),
                        onChanged: (v) {
                          final next = _data.copyWith(tiltSensitivity: v);
                          _tilt.setSensitivity(v);
                          widget.storage.save(next);
                          setState(() => _data = next);
                          widget.onProgressChanged(next);
                        },
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: _togglePause,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentRed,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: const Text('RESUME', style: TextStyle(fontWeight: FontWeight.w900)),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _restartRace,
                child: const Text('RESTART RACE'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(context).pop(null),
                child: const Text('EXIT TO MENU', style: TextStyle(color: AppTheme.textSecondary)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResultsOverlay(RaceResult result) {
    final screen = MediaQuery.of(context).size;
    final p = result.playerStanding;
    final accent = p.position == 1
        ? AppTheme.accentAmber
        : (p.position <= 3 ? AppTheme.accentEmerald : AppTheme.accentSky);

    return Container(
      color: Colors.black.withValues(alpha: 0.72),
      child: Center(
        child: Container(
          width: math.min(480.0, screen.width - 24),
          constraints: BoxConstraints(maxHeight: screen.height - 40),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: accent, width: 1.5),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      p.position == 1 ? Icons.emoji_events_rounded : Icons.flag_rounded,
                      color: accent,
                      size: 32,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${ordinal(p.position).toUpperCase()} PLACE',
                            style: TextStyle(
                              color: accent,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.4,
                            ),
                          ),
                          Text(
                            'Race Time ${formatRaceTime(p.totalTime)}  •  Best Lap ${formatRaceTime(p.bestLap)}',
                            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              if (result.isNewBestLap || result.isNewBestRace || result.newlyUnlockedCars.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (result.isNewBestLap)
                      const _ResultBadge('NEW BEST LAP', AppTheme.accentEmerald),
                    if (result.isNewBestRace)
                      const _ResultBadge('NEW BEST RACE', AppTheme.accentSky),
                    for (final id in result.newlyUnlockedCars)
                      _ResultBadge(
                        'UNLOCKED: ${CarCatalog.byId(id).name.toUpperCase()}',
                        AppTheme.accentAmber,
                      ),
                  ],
                ),
              ],
              if (p.lapTimes.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (int i = 0; i < p.lapTimes.length; i++)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppTheme.bgDark,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: (p.bestLap > 0 && (p.lapTimes[i] - p.bestLap).abs() < 0.005)
                                ? AppTheme.accentEmerald
                                : AppTheme.border,
                          ),
                        ),
                        child: Text(
                          'L${i + 1} ${formatRaceTime(p.lapTimes[i])}',
                          style: TextStyle(
                            color: (p.bestLap > 0 && (p.lapTimes[i] - p.bestLap).abs() < 0.005)
                                ? AppTheme.accentEmerald
                                : AppTheme.textSecondary,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              // Standings rows.
              for (final s in result.standings)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: s.isPlayer
                        ? AppTheme.accentRed.withValues(alpha: 0.2)
                        : AppTheme.bgDark,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: s.isPlayer ? AppTheme.accentRed : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text(
                          ordinal(s.position),
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          s.name,
                          style: TextStyle(
                            color: s.isPlayer ? Colors.white : const Color(0xFFCBD5E1),
                            fontWeight: s.isPlayer ? FontWeight.w900 : FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        formatRaceTime(s.totalTime),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (widget.config.mode == GameMode.championship) ...[
                        const SizedBox(width: 12),
                        Text(
                          '+${s.pointsAwarded}',
                          style: const TextStyle(
                            color: AppTheme.accentAmber,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (widget.config.mode == GameMode.quickRace) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _restartRace,
                        child: const Text('RACE AGAIN'),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(result),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentRed,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(
                        widget.config.mode == GameMode.championship
                            ? 'CONTINUE'
                            : 'DONE',
                        style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }
}

class _HudCard extends StatelessWidget {
  final Widget child;
  const _HudCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: child,
    );
  }
}

class _HudIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _HudIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF0F172A).withValues(alpha: 0.78),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Icon(icon, size: 18, color: Colors.white),
        ),
      ),
    );
  }
}

class _DrivePad extends StatelessWidget {
  final IconData icon;
  final String? label;
  final Color color;
  final double size;
  final bool active;
  final ValueChanged<bool> onChanged;

  const _DrivePad({
    required this.icon,
    this.label,
    this.color = Colors.white,
    this.size = 64,
    required this.active,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => onChanged(true),
      onPointerUp: (_) => onChanged(false),
      onPointerCancel: (_) => onChanged(false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 70),
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: (active ? color : const Color(0xFF0F172A))
              .withValues(alpha: active ? 0.55 : 0.62),
          shape: BoxShape.circle,
          border: Border.all(
            color: color.withValues(alpha: active ? 0.95 : 0.45),
            width: 2.0,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: label == null ? 30 : 24),
            if (label != null)
              Text(
                label!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CountdownGantry extends StatelessWidget {
  final double secondsLeft;
  const _CountdownGantry({required this.secondsLeft});

  @override
  Widget build(BuildContext context) {
    final c = secondsLeft.ceil().clamp(1, 3);
    final litCount = 4 - c;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (i) {
              final lit = i < litCount;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 8),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: lit ? AppTheme.accentRed : const Color(0xFF334155),
                  boxShadow: lit
                      ? [
                          BoxShadow(
                            color: AppTheme.accentRed.withValues(alpha: 0.75),
                            blurRadius: 12,
                          ),
                        ]
                      : null,
                ),
              );
            }),
          ),
          const SizedBox(height: 6),
          Text(
            '$c',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 40,
              fontWeight: FontWeight.w900,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

class _BannerText extends StatelessWidget {
  final String text;
  final Color color;
  final double fontSize;

  const _BannerText({
    required this.text,
    required this.color,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: color,
        fontSize: fontSize,
        fontWeight: FontWeight.w900,
        letterSpacing: 2.5,
        shadows: const [
          Shadow(color: Colors.black, blurRadius: 12, offset: Offset(0, 3)),
        ],
      ),
    );
  }
}

class _ResultBadge extends StatelessWidget {
  final String text;
  final Color color;
  const _ResultBadge(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _SpeedArcPainter extends CustomPainter {
  final double ratio;
  final bool isBoost;

  const _SpeedArcPainter({
    required this.ratio,
    required this.isBoost,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(4, 2, size.width - 8, size.height * 1.45);
    const start = math.pi;
    const sweep = math.pi;

    canvas.drawArc(
      rect,
      start,
      sweep,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round,
    );

    final color = isBoost
        ? AppTheme.accentSky
        : (ratio > 0.84
            ? AppTheme.accentRed
            : (ratio > 0.62 ? AppTheme.accentAmber : AppTheme.accentEmerald));
    canvas.drawArc(
      rect,
      start,
      sweep * ratio.clamp(0.0, 1.0),
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SpeedArcPainter old) =>
      old.ratio != ratio || old.isBoost != isBoost;
}
