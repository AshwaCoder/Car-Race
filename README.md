<p align="center">
  <img src="assets/icon/app_icon.png" alt="Apex Circuit Icon" width="128" />
</p>

# Apex Circuit

A fast, offline top-down circuit car racing game built with **Flutter & Dart** — featuring spline-based Grand Prix tracks, arcade drift & nitro physics, smart AI opponents, synthesized sound effects, a car garage, championship mode, and local records.

## Features

- **4 Distinct Circuits**
  - **Sunstone Circuit** *(Easy)* — Sweeping Mediterranean coastal track
  - **Sahara Dunes GP** *(Medium)* — High-speed desert esses & long nitro straights
  - **Emerald Alps** *(Hard)* — Technical mountain switchbacks
  - **Harbor Night Run** *(Pro)* — Floodlit marina circuit with headlights & amber pools
- **5 Selectable & Unlockable Cars** (3 liveries each)
  - **Apex GT** *(Balanced)* — Unlocked from start
  - **Breeze RS** *(Nimble Grip)* — Unlocked from start
  - **Dune Viper** *(Top Speed)* — Finish on the podium (Top 3) once
  - **Alpine Evo** *(Drift Master)* — Win 2 races (1st place)
  - **Valkyrie X** *(Hyper Formula)* — Win a 4-race Championship
- **Arcade Drift & Nitro Physics**
  - Local forward/lateral velocity decomposition with smooth powerslides
  - Drifting charges nitro with orange/cyan sparks and tire skid marks
  - Surface physics for asphalt, FIA rumble curbs, off-track gravel/sand, and bouncy barriers
  - Car-to-car collisions with sparks and subtle camera shake
- **Modes**
  - **Quick Race**: Pick any track, laps (`2 / 3 / 5`), AI difficulty (`Rookie / Pro / Ace`), and grid size (`4 / 6`)
  - **Championship**: 4-race Grand Prix series with cumulative F1-style points (`25 / 18 / 15 / 12`)
- **Synthesized Audio**
  - Engine purr (pitch-modulated by speed & nitro), drift screech loop, nitro whoosh, bump thud, countdown tones, lap chime, and finish fanfare — all generated locally in `assets/sounds/` with mute toggle
- **Offline Records & Persistence**
  - Per-track best lap, best race time, wins, best finish, drift distance, unlocked cars, liveries, and control settings saved via `shared_preferences`
- **Multiple Control Schemes**
  - **Keyboard**: `W/A/S/D` or `Arrow Keys` to drive, `Shift` to drift, `Space` for nitro, `P`/`Esc` to pause, `R` to restart, `M` to mute
  - **Touch Buttons**: On-screen multi-touch steering, gas, brake/drift, and nitro pads
  - **Tilt Steering**: Optional landscape accelerometer steering with calibration & sensitivity slider

## Project Structure

```text
lib/
├── main.dart                  # App entry point, landscape orientation & theme
├── theme/app_theme.dart       # Motorsport palette & Material 3 theme
├── models/                    # CarSpec, TrackSpec, GameState, ProgressData
├── game/                      # TrackGeometry, RaceCar, Particles, AiDriver, RaceEngine
├── services/                  # StorageService, AudioService, TiltService
├── rendering/                 # CarPainter, TrackRenderer, MinimapPainter
└── screens/                   # Home, RaceSetup, Garage, Records, Championship, Race
assets/sounds/                 # Synthesized WAV SFX assets
test/race_engine_test.dart     # Unit tests for tracks, physics, AI, and persistence
```

## Build & Run

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

GitHub Actions (`.github/workflows/build_apk.yml`) automatically runs `flutter analyze`, `flutter test`, builds the release Android APK, and publishes it to the `latest` GitHub Release.
