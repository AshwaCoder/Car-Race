<p align="center">
  <img src="assets/icon/app_icon.png" alt="Apex Circuit Icon" width="128" />
</p>

# Apex Circuit

A fast, offline top-down circuit car racing game built with **Flutter & Dart** — featuring 11 spline-based Grand Prix circuits, 5 championships, 12 selectable & unlockable cars, arcade drift & nitro physics, smart AI opponents, synthesized sound effects, a car garage, and local records.

## Features

- **11 Distinct Circuits**
  - **Sunstone Circuit** *(Easy)* — Sweeping Mediterranean coastal track
  - **Coastal Bay** *(Easy)* — Breezy lagoon circuit with wide high-speed bends
  - **Sakura Park** *(Easy, Night)* — Lantern-lit Kyoto blossom loop
  - **Redline Speedway** *(Easy)* — Blistering tri-oval built for 10-car pack slipstreaming
  - **Sahara Dunes GP** *(Medium)* — High-speed desert esses & long nitro straights
  - **Canyon Ridge** *(Medium)* — Terracotta mesa shelves and downhill arcs
  - **Emerald Alps** *(Hard)* — Technical mountain switchbacks
  - **Frost Peak** *(Hard)* — Snow-ringed Nordic glacier switchbacks
  - **Harbor Night Run** *(Pro, Night)* — Floodlit marina circuit with headlights & amber pools
  - **Metro Grand Prix** *(Pro, Night)* — Midnight downtown street circuit with fast chicanes
  - **Neon Docks** *(Pro, Night)* — High-speed cargo pier under cyan & amber floodlights
- **12 Selectable & Unlockable Cars** (3 liveries each)
  - **Apex GT** *(Balanced)* — Unlocked from start
  - **Breeze RS** *(Nimble Grip)* — Unlocked from start
  - **Nova Coupe** *(Street Racer)* — Unlocked from start
  - **Tempo S** *(Agile Touring)* — Unlocked from start
  - **Dune Viper** *(Top Speed)* — Finish on the podium (Top 3) once
  - **Canyon GT4** *(Endurance GT)* — Complete 3 races
  - **Sakura RX** *(Drift Twin)* — Drift 250m total
  - **Alpine Evo** *(Drift Master)* — Win 2 races (1st place)
  - **Frost LM** *(Prototype)* — Finish 5 races on the podium
  - **Harbor RSR** *(Aero Turbo)* — Win 4 races (1st place)
  - **Stratos F2** *(Open Wheel)* — Win any Championship
  - **Valkyrie X** *(Hyper Formula)* — Win 2 Championships or the Apex World Championship
- **5 Championship Series**
  - **Rookie Cup** — 3 rounds (`2` laps, default `6` cars)
  - **Desert & Dust** — 4 rounds (`3` laps, default `8` cars)
  - **Night Lights Tour** — 4 floodlit night rounds (`3` laps, default `8` cars)
  - **Technical Masters** — 5 technical rounds (`3` laps, default `10` cars)
  - **Apex World Championship** — All 11 circuits (`3` laps, full `10`-car grid)
- **Arcade Drift & Nitro Physics**
  - Local forward/lateral velocity decomposition with smooth powerslides and drift mini-turbo boosts
  - Slipstream drafting behind rival cars for extra top-end pull
  - Surface physics for asphalt, FIA rumble curbs, off-track gravel/sand, and bouncy barriers
  - Car-to-car collisions with sparks and subtle camera shake
- **Modes**
  - **Quick Race**: Pick any of 11 circuits, laps (`2 / 3 / 5`), AI difficulty (`Rookie / Pro / Ace`), and grid size (`4 / 6 / 8 / 10`)
  - **Championship**: Pick any of 5 series with configurable difficulty, grid size (`6 / 8 / 10`), and cumulative F1-style points (`25 / 18 / 15 / 12 / 10 / 8 / 6 / 4 / 2 / 1`)
- **Portrait-First Chase Camera & Synthesized Audio**
  - Vertical heading-up Chase Cam (default) or Fixed Map toggle
  - Engine purr, drift screech loop, nitro whoosh, bump thud, countdown tones, lap chime, and finish fanfare generated locally in `assets/sounds/`
- **Offline Records & Persistence**
  - Per-track best lap, best race time, wins, best finish, drift distance, unlocked cars, won championship trophies, liveries, and control settings saved via `shared_preferences`
- **Multiple Control Schemes**
  - **Keyboard**: `W/A/S/D` or `Arrow Keys` to drive, `Shift` to drift, `Space` for nitro, `P`/`Esc` to pause, `R` to restart, `M` to mute
  - **Touch Buttons**: On-screen multi-touch steering, gas, brake/drift, and nitro pads
  - **Tilt Steering**: Optional accelerometer steering with calibration & sensitivity slider

## Project Structure

```text
lib/
├── main.dart                  # App entry point, portrait orientation & theme
├── theme/app_theme.dart       # Motorsport palette & Material 3 theme
├── models/                    # CarSpec, TrackSpec, ChampionshipSpec, GameState, ProgressData
├── game/                      # TrackGeometry, RaceCar, Particles, AiDriver, RaceEngine
├── services/                  # StorageService, AudioService, TiltService
├── rendering/                 # CarPainter, TrackRenderer, MinimapPainter
└── screens/                   # Home, RaceSetup, Garage, Records, Championship, Race
assets/sounds/                 # Synthesized WAV SFX assets
test/race_engine_test.dart     # Unit tests for tracks, physics, AI, grids, and persistence
```

## Build & Run

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

GitHub Actions (`.github/workflows/build_apk.yml`) automatically runs `flutter analyze`, `flutter test`, builds the release Android APK, and publishes it to the `latest` GitHub Release.
