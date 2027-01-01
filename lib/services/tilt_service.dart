import 'dart:async';

import 'package:sensors_plus/sensors_plus.dart';

/// Optional landscape accelerometer tilt steering service.
/// Gracefully becomes a no-op on desktop/web/emulators without sensors.
class TiltService {
  StreamSubscription<AccelerometerEvent>? _sub;
  double _filteredSteer = 0;
  double _sensitivity = 1.0;
  double _neutralY = 0.0;
  double _latestRawY = 0.0;
  bool _running = false;

  double get steerValue => _filteredSteer;
  bool get isRunning => _running;

  void start({double sensitivity = 1.0}) {
    _sensitivity = sensitivity;
    if (_running) return;
    _running = true;
    try {
      _sub = accelerometerEventStream(
        samplingPeriod: const Duration(milliseconds: 20),
      ).listen(
        (event) {
          // In sensorLandscape orientation, event.y maps to left/right tilt.
          _latestRawY = event.y;
          final adjusted = (event.y - _neutralY) / (4.2 / _sensitivity.clamp(0.5, 2.0));
          final clamped = adjusted.clamp(-1.0, 1.0);
          final deadzone = clamped.abs() < 0.08 ? 0.0 : clamped;
          _filteredSteer += (deadzone - _filteredSteer) * 0.28;
        },
        onError: (_) {
          _filteredSteer = 0;
        },
      );
    } catch (_) {
      _running = false;
    }
  }

  void setSensitivity(double value) {
    _sensitivity = value.clamp(0.5, 2.0);
  }

  void calibrate() {
    _neutralY = _latestRawY;
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
    _filteredSteer = 0;
    _running = false;
  }
}
