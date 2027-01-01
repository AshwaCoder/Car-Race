import 'package:flutter/material.dart';

import '../game/track_geometry.dart';

/// Color palette and biome styling for each circuit.
class TrackTheme {
  final Color groundBase;
  final Color groundAccent;
  final Color runoffColor;
  final Color roadColor;
  final Color roadEdgeLine;
  final Color curbA;
  final Color curbB;
  final Color barrierColor;
  final Color barrierAccent;
  final Color propPrimary;
  final Color propSecondary;
  final bool isNight;

  const TrackTheme({
    required this.groundBase,
    required this.groundAccent,
    required this.runoffColor,
    required this.roadColor,
    required this.roadEdgeLine,
    required this.curbA,
    required this.curbB,
    required this.barrierColor,
    required this.barrierAccent,
    required this.propPrimary,
    required this.propSecondary,
    this.isNight = false,
  });
}

/// Static specification of a racing circuit.
class TrackSpec {
  final String id;
  final String name;
  final String location;
  final String difficultyLabel;
  final String description;
  final int cornerCount;
  final double roadHalfWidth;
  final TrackTheme theme;
  final List<Offset> controlPoints;
  final int propSeed;
  final TrackPropKind primaryProp;
  final TrackPropKind secondaryProp;

  const TrackSpec({
    required this.id,
    required this.name,
    required this.location,
    required this.difficultyLabel,
    required this.description,
    required this.cornerCount,
    required this.roadHalfWidth,
    required this.theme,
    required this.controlPoints,
    required this.propSeed,
    required this.primaryProp,
    required this.secondaryProp,
  });

  TrackGeometry buildGeometry() {
    return TrackGeometry.fromControlPoints(
      controlPoints: controlPoints,
      roadHalfWidth: roadHalfWidth,
      curbWidth: 14,
      barrierMargin: 82,
      targetSampleCount: 280,
      seed: propSeed,
      primaryProp: primaryProp,
      secondaryProp: secondaryProp,
      hasLights: theme.isNight,
    );
  }
}

class TrackCatalog {
  static final Map<String, TrackGeometry> _cache = {};

  static const List<TrackSpec> all = [
    TrackSpec(
      id: 'sunstone',
      name: 'Sunstone Circuit',
      location: 'Mediterranean Coast',
      difficultyLabel: 'Easy',
      description: 'Wide sweeping corners and a fast main straight ideal for learning clean apex drifts.',
      cornerCount: 8,
      roadHalfWidth: 94,
      propSeed: 101,
      primaryProp: TrackPropKind.treeRound,
      secondaryProp: TrackPropKind.rock,
      theme: TrackTheme(
        groundBase: Color(0xFF4F7D43),
        groundAccent: Color(0xFF446E39),
        runoffColor: Color(0xFFC2A87E),
        roadColor: Color(0xFF333942),
        roadEdgeLine: Color(0xFFE2E8F0),
        curbA: Color(0xFFE53935),
        curbB: Color(0xFFF8FAFC),
        barrierColor: Color(0xFFCBD5E1),
        barrierAccent: Color(0xFFE53935),
        propPrimary: Color(0xFF2E5A28),
        propSecondary: Color(0xFF7B7F85),
      ),
      controlPoints: [
        Offset(-700, 520),
        Offset(100, 520),
        Offset(820, 520),
        Offset(1180, 340),
        Offset(1160, -140),
        Offset(840, -520),
        Offset(320, -480),
        Offset(40, -180),
        Offset(-340, -240),
        Offset(-580, -540),
        Offset(-1080, -440),
        Offset(-1220, 40),
        Offset(-1060, 420),
      ],
    ),
    TrackSpec(
      id: 'sahara',
      name: 'Sahara Dunes GP',
      location: 'Desert Oasis',
      difficultyLabel: 'Medium',
      description: 'High-speed sand-swept esses with long nitro straights and wide desert gravel traps.',
      cornerCount: 10,
      roadHalfWidth: 92,
      propSeed: 202,
      primaryProp: TrackPropKind.palm,
      secondaryProp: TrackPropKind.rock,
      theme: TrackTheme(
        groundBase: Color(0xFFD4AD73),
        groundAccent: Color(0xFFC39A60),
        runoffColor: Color(0xFFB5894E),
        roadColor: Color(0xFF3A3634),
        roadEdgeLine: Color(0xFFFDE68A),
        curbA: Color(0xFFD97706),
        curbB: Color(0xFFFFFBEB),
        barrierColor: Color(0xFFE7E0D3),
        barrierAccent: Color(0xFFD97706),
        propPrimary: Color(0xFF3F7A3E),
        propSecondary: Color(0xFF8C6B43),
      ),
      controlPoints: [
        Offset(-780, 620),
        Offset(160, 620),
        Offset(1020, 580),
        Offset(1320, 260),
        Offset(1020, 20),
        Offset(560, 120),
        Offset(420, -220),
        Offset(920, -440),
        Offset(780, -760),
        Offset(120, -720),
        Offset(-340, -420),
        Offset(-820, -680),
        Offset(-1280, -380),
        Offset(-1140, 120),
        Offset(-1260, 460),
      ],
    ),
    TrackSpec(
      id: 'alps',
      name: 'Emerald Alps',
      location: 'Highland Pass',
      difficultyLabel: 'Hard',
      description: 'Technical mountain switchbacks demanding sharp braking, early turn-in, and drift mastery.',
      cornerCount: 12,
      roadHalfWidth: 84,
      propSeed: 303,
      primaryProp: TrackPropKind.treePine,
      secondaryProp: TrackPropKind.rock,
      theme: TrackTheme(
        groundBase: Color(0xFF3D6950),
        groundAccent: Color(0xFF335943),
        runoffColor: Color(0xFF8E99A2),
        roadColor: Color(0xFF2B313B),
        roadEdgeLine: Color(0xFFE2E8F0),
        curbA: Color(0xFF0284C7),
        curbB: Color(0xFFF8FAFC),
        barrierColor: Color(0xFF94A3B8),
        barrierAccent: Color(0xFF0284C7),
        propPrimary: Color(0xFF1F4733),
        propSecondary: Color(0xFF64748B),
      ),
      controlPoints: [
        Offset(-680, 680),
        Offset(180, 680),
        Offset(880, 640),
        Offset(1220, 320),
        Offset(820, 160),
        Offset(440, 260),
        Offset(280, -60),
        Offset(920, -180),
        Offset(1180, -560),
        Offset(640, -760),
        Offset(80, -520),
        Offset(-380, -720),
        Offset(-960, -560),
        Offset(-660, -180),
        Offset(-1140, 80),
        Offset(-1080, 500),
      ],
    ),
    TrackSpec(
      id: 'harbor',
      name: 'Harbor Night Run',
      location: 'Dockside Marina',
      difficultyLabel: 'Pro',
      description: 'Floodlit twilight circuit around the marina with crisp concrete walls and fast chicanes.',
      cornerCount: 11,
      roadHalfWidth: 88,
      propSeed: 404,
      primaryProp: TrackPropKind.treeRound,
      secondaryProp: TrackPropKind.rock,
      theme: TrackTheme(
        groundBase: Color(0xFF1E3246),
        groundAccent: Color(0xFF192B3D),
        runoffColor: Color(0xFF334155),
        roadColor: Color(0xFF232830),
        roadEdgeLine: Color(0xFFF1F5F9),
        curbA: Color(0xFFF59E0B),
        curbB: Color(0xFF1E293B),
        barrierColor: Color(0xFF64748B),
        barrierAccent: Color(0xFFF59E0B),
        propPrimary: Color(0xFF264D3E),
        propSecondary: Color(0xFF475569),
        isNight: true,
      ),
      controlPoints: [
        Offset(-820, 560),
        Offset(140, 560),
        Offset(980, 560),
        Offset(1280, 220),
        Offset(920, -60),
        Offset(1260, -420),
        Offset(840, -680),
        Offset(160, -620),
        Offset(-220, -340),
        Offset(-680, -620),
        Offset(-1240, -420),
        Offset(-1020, 20),
        Offset(-1240, 380),
      ],
    ),
  ];

  static TrackSpec byId(String id) {
    return all.firstWhere((t) => t.id == id, orElse: () => all.first);
  }

  static TrackGeometry geometryFor(String id) {
    return _cache.putIfAbsent(id, () => byId(id).buildGeometry());
  }
}
