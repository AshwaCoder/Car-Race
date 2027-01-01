import 'package:audioplayers/audioplayers.dart';

/// Synthesized WAV sound controller with pitch-modulated engine & drift loops.
/// Fails silently on unsupported platforms or headless tests.
class AudioService {
  final AudioPlayer _enginePlayer = AudioPlayer();
  final AudioPlayer _driftPlayer = AudioPlayer();
  final AudioPlayer _sfxPlayer = AudioPlayer();

  bool _muted = false;
  bool _engineRunning = false;
  bool _driftRunning = false;
  bool _initialized = false;

  bool get isMuted => _muted;

  void setMuted(bool muted) {
    _muted = muted;
    if (_muted) {
      stopLoops();
    }
  }

  Future<void> init({required bool muted}) async {
    _muted = muted;
    if (_initialized) return;
    _initialized = true;
    try {
      await _enginePlayer.setReleaseMode(ReleaseMode.loop);
      await _driftPlayer.setReleaseMode(ReleaseMode.loop);
      await _sfxPlayer.setReleaseMode(ReleaseMode.stop);
    } catch (_) {
      // Ignore on unsupported platforms / headless tests.
    }
  }

  Future<void> updateLoops({
    required bool active,
    required double normalizedSpeed,
    required bool drifting,
    required bool nitroActive,
  }) async {
    if (_muted || !active) {
      await stopLoops();
      return;
    }

    try {
      if (!_engineRunning) {
        _engineRunning = true;
        await _enginePlayer.setVolume(0.22);
        await _enginePlayer.play(AssetSource('sounds/engine_loop.wav'));
      }
      final rate = (0.75 + normalizedSpeed * 1.15 + (nitroActive ? 0.28 : 0.0))
          .clamp(0.7, 2.2);
      final vol = (0.14 + normalizedSpeed * 0.16 + (nitroActive ? 0.08 : 0.0))
          .clamp(0.08, 0.42);
      await _enginePlayer.setPlaybackRate(rate);
      await _enginePlayer.setVolume(vol);

      if (drifting && !_driftRunning) {
        _driftRunning = true;
        await _driftPlayer.setVolume(0.22);
        await _driftPlayer.play(AssetSource('sounds/drift_loop.wav'));
      } else if (!drifting && _driftRunning) {
        _driftRunning = false;
        await _driftPlayer.stop();
      }
    } catch (_) {
      // Ignore audio plugin errors safely.
    }
  }

  Future<void> stopLoops() async {
    try {
      if (_engineRunning) {
        _engineRunning = false;
        await _enginePlayer.stop();
      }
      if (_driftRunning) {
        _driftRunning = false;
        await _driftPlayer.stop();
      }
    } catch (_) {}
  }

  Future<void> playCountdownBeep() => _playOneShot('sounds/countdown_beep.wav', 0.55);
  Future<void> playCountdownGo() => _playOneShot('sounds/countdown_go.wav', 0.65);
  Future<void> playNitro() => _playOneShot('sounds/nitro.wav', 0.55);
  Future<void> playLap() => _playOneShot('sounds/lap.wav', 0.55);
  Future<void> playFinish() => _playOneShot('sounds/finish.wav', 0.65);

  Future<void> playBump(double intensity) =>
      _playOneShot('sounds/bump.wav', (0.25 + intensity * 0.45).clamp(0.2, 0.7));

  Future<void> _playOneShot(String assetPath, double volume) async {
    if (_muted) return;
    try {
      await _sfxPlayer.stop();
      await _sfxPlayer.setVolume(volume);
      await _sfxPlayer.play(AssetSource(assetPath));
    } catch (_) {}
  }

  Future<void> dispose() async {
    await stopLoops();
    try {
      await _enginePlayer.dispose();
      await _driftPlayer.dispose();
      await _sfxPlayer.dispose();
    } catch (_) {}
  }
}
