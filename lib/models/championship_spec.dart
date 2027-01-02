import 'package:flutter/material.dart';

/// Definition of a multi-race championship series.
class ChampionshipSpec {
  final String id;
  final String name;
  final String subtitle;
  final List<String> trackIds;
  final int lapsPerRace;
  final int defaultGridSize;
  final Color accent;
  final String trophyLabel;

  const ChampionshipSpec({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.trackIds,
    required this.lapsPerRace,
    required this.defaultGridSize,
    required this.accent,
    required this.trophyLabel,
  });

  int get rounds => trackIds.length;
}

class ChampionshipCatalog {
  static const List<ChampionshipSpec> all = [
    ChampionshipSpec(
      id: 'rookie_cup',
      name: 'Rookie Cup',
      subtitle: '3 fast, flowing opener circuits for clean overtaking.',
      trackIds: ['sunstone', 'coastal_bay', 'sakura_park'],
      lapsPerRace: 2,
      defaultGridSize: 6,
      accent: Color(0xFF10B981),
      trophyLabel: 'Bronze Cup',
    ),
    ChampionshipSpec(
      id: 'desert_dust',
      name: 'Desert & Dust',
      subtitle: '4 high-speed sand, canyon, and stadium sprint tracks.',
      trackIds: ['sahara', 'canyon_ridge', 'redline_oval', 'sunstone'],
      lapsPerRace: 3,
      defaultGridSize: 8,
      accent: Color(0xFFF59E0B),
      trophyLabel: 'Dune Cup',
    ),
    ChampionshipSpec(
      id: 'night_lights',
      name: 'Night Lights Tour',
      subtitle: '4 floodlit twilight circuits under harbor and city lights.',
      trackIds: ['harbor', 'neon_docks', 'metro_circuit', 'sakura_park'],
      lapsPerRace: 3,
      defaultGridSize: 8,
      accent: Color(0xFF38BDF8),
      trophyLabel: 'Midnight Cup',
    ),
    ChampionshipSpec(
      id: 'technical_masters',
      name: 'Technical Masters',
      subtitle: '5 demanding hairpin, alpine, and street-wall circuits.',
      trackIds: ['alps', 'frost_peak', 'canyon_ridge', 'metro_circuit', 'harbor'],
      lapsPerRace: 3,
      defaultGridSize: 10,
      accent: Color(0xFFE11D48),
      trophyLabel: 'Apex Cup',
    ),
    ChampionshipSpec(
      id: 'world_tour',
      name: 'Apex World Championship',
      subtitle: 'All 11 Grand Prix circuits. Full 10-car grid. Ultimate crown.',
      trackIds: [
        'sunstone',
        'coastal_bay',
        'sahara',
        'canyon_ridge',
        'sakura_park',
        'redline_oval',
        'alps',
        'frost_peak',
        'harbor',
        'metro_circuit',
        'neon_docks',
      ],
      lapsPerRace: 3,
      defaultGridSize: 10,
      accent: Color(0xFFE53935),
      trophyLabel: 'World Crown',
    ),
  ];

  static ChampionshipSpec byId(String id) {
    return all.firstWhere((c) => c.id == id, orElse: () => all.first);
  }
}
