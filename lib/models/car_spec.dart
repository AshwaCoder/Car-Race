import 'package:flutter/material.dart';

/// Visual paint scheme / livery option for a car.
class CarLivery {
  final String name;
  final Color primary;
  final Color secondary;
  final Color stripe;

  const CarLivery({
    required this.name,
    required this.primary,
    required this.secondary,
    required this.stripe,
  });
}

/// Static specification for each playable/unlockable race car.
class CarSpec {
  final String id;
  final String name;
  final String archetype;
  final String unlockHint;

  /// Physics tuning values (world units/sec and radians/sec).
  final double maxSpeed;
  final double acceleration;
  final double handling;
  final double driftChargeRate;
  final double nitroPower;
  final double nitroDuration;

  /// Normalized 0..1 ratings for Garage stat bars.
  final double speedRating;
  final double accelRating;
  final double handlingRating;
  final double driftRating;

  /// Body silhouette tweaks.
  final double length;
  final double width;
  final bool hasLargeWing;
  final bool isOpenWheel;

  final List<CarLivery> liveries;

  const CarSpec({
    required this.id,
    required this.name,
    required this.archetype,
    required this.unlockHint,
    required this.maxSpeed,
    required this.acceleration,
    required this.handling,
    required this.driftChargeRate,
    required this.nitroPower,
    required this.nitroDuration,
    required this.speedRating,
    required this.accelRating,
    required this.handlingRating,
    required this.driftRating,
    required this.length,
    required this.width,
    required this.hasLargeWing,
    required this.isOpenWheel,
    required this.liveries,
  });

  CarLivery liveryAt(int index) {
    if (index < 0 || index >= liveries.length) return liveries.first;
    return liveries[index];
  }
}

class CarCatalog {
  static const List<CarSpec> all = [
    CarSpec(
      id: 'apex_gt',
      name: 'Apex GT',
      archetype: 'Balanced',
      unlockHint: 'Unlocked from start',
      maxSpeed: 520,
      acceleration: 355,
      handling: 3.15,
      driftChargeRate: 0.42,
      nitroPower: 1.38,
      nitroDuration: 1.9,
      speedRating: 0.72,
      accelRating: 0.74,
      handlingRating: 0.76,
      driftRating: 0.72,
      length: 48,
      width: 24,
      hasLargeWing: true,
      isOpenWheel: false,
      liveries: [
        CarLivery(
          name: 'Rosso Corsa',
          primary: Color(0xFFD92B2B),
          secondary: Color(0xFF991B1B),
          stripe: Color(0xFFF8FAFC),
        ),
        CarLivery(
          name: 'Tarmac Slate',
          primary: Color(0xFF475569),
          secondary: Color(0xFF1E293B),
          stripe: Color(0xFFF59E0B),
        ),
        CarLivery(
          name: 'Ivory Track',
          primary: Color(0xFFF1F5F9),
          secondary: Color(0xFFCBD5E1),
          stripe: Color(0xFFE53935),
        ),
      ],
    ),
    CarSpec(
      id: 'breeze_rs',
      name: 'Breeze RS',
      archetype: 'Nimble Grip',
      unlockHint: 'Unlocked from start',
      maxSpeed: 505,
      acceleration: 380,
      handling: 3.48,
      driftChargeRate: 0.46,
      nitroPower: 1.36,
      nitroDuration: 2.0,
      speedRating: 0.65,
      accelRating: 0.84,
      handlingRating: 0.90,
      driftRating: 0.78,
      length: 45,
      width: 23,
      hasLargeWing: false,
      isOpenWheel: false,
      liveries: [
        CarLivery(
          name: 'Cobalt Sprint',
          primary: Color(0xFF2563EB),
          secondary: Color(0xFF1E3A8A),
          stripe: Color(0xFFE0F2FE),
        ),
        CarLivery(
          name: 'Lagoon Teal',
          primary: Color(0xFF0D9488),
          secondary: Color(0xFF115E59),
          stripe: Color(0xFFFEF08A),
        ),
        CarLivery(
          name: 'Sunset Orange',
          primary: Color(0xFFEA580C),
          secondary: Color(0xFF9A3412),
          stripe: Color(0xFF1E293B),
        ),
      ],
    ),
    CarSpec(
      id: 'dune_viper',
      name: 'Dune Viper',
      archetype: 'Top Speed',
      unlockHint: 'Finish on the podium (Top 3) once',
      maxSpeed: 555,
      acceleration: 365,
      handling: 2.98,
      driftChargeRate: 0.44,
      nitroPower: 1.44,
      nitroDuration: 2.25,
      speedRating: 0.90,
      accelRating: 0.76,
      handlingRating: 0.68,
      driftRating: 0.80,
      length: 50,
      width: 25,
      hasLargeWing: true,
      isOpenWheel: false,
      liveries: [
        CarLivery(
          name: 'Desert Gold',
          primary: Color(0xFFD97706),
          secondary: Color(0xFF92400E),
          stripe: Color(0xFF1C1917),
        ),
        CarLivery(
          name: 'Crimson Fang',
          primary: Color(0xFFB91C1C),
          secondary: Color(0xFF450A0A),
          stripe: Color(0xFFFDE047),
        ),
        CarLivery(
          name: 'Gunmetal',
          primary: Color(0xFF334155),
          secondary: Color(0xFF0F172A),
          stripe: Color(0xFF38BDF8),
        ),
      ],
    ),
    CarSpec(
      id: 'alpine_evo',
      name: 'Alpine Evo',
      archetype: 'Drift Master',
      unlockHint: 'Win 2 races (1st place)',
      maxSpeed: 535,
      acceleration: 405,
      handling: 3.35,
      driftChargeRate: 0.62,
      nitroPower: 1.42,
      nitroDuration: 2.15,
      speedRating: 0.80,
      accelRating: 0.92,
      handlingRating: 0.86,
      driftRating: 0.96,
      length: 47,
      width: 24,
      hasLargeWing: true,
      isOpenWheel: false,
      liveries: [
        CarLivery(
          name: 'Racing Green',
          primary: Color(0xFF15803D),
          secondary: Color(0xFF14532D),
          stripe: Color(0xFFFACC15),
        ),
        CarLivery(
          name: 'Glacier Blue',
          primary: Color(0xFF0284C7),
          secondary: Color(0xFF0C4A6E),
          stripe: Color(0xFFFFFFFF),
        ),
        CarLivery(
          name: 'Signal Yellow',
          primary: Color(0xFFEAB308),
          secondary: Color(0xFF854D0E),
          stripe: Color(0xFF111827),
        ),
      ],
    ),
    CarSpec(
      id: 'valkyrie_x',
      name: 'Valkyrie X',
      archetype: 'Hyper Formula',
      unlockHint: 'Win a 4-race Championship',
      maxSpeed: 585,
      acceleration: 430,
      handling: 3.60,
      driftChargeRate: 0.56,
      nitroPower: 1.46,
      nitroDuration: 2.35,
      speedRating: 0.98,
      accelRating: 0.97,
      handlingRating: 0.95,
      driftRating: 0.90,
      length: 52,
      width: 25,
      hasLargeWing: true,
      isOpenWheel: true,
      liveries: [
        CarLivery(
          name: 'Pearl Works',
          primary: Color(0xFFF1F5F9),
          secondary: Color(0xFF94A3B8),
          stripe: Color(0xFFE53935),
        ),
        CarLivery(
          name: 'Papaya GP',
          primary: Color(0xFFF97316),
          secondary: Color(0xFF9A3412),
          stripe: Color(0xFF0284C7),
        ),
        CarLivery(
          name: 'Carbon Silver',
          primary: Color(0xFF64748B),
          secondary: Color(0xFF1E293B),
          stripe: Color(0xFF10B981),
        ),
      ],
    ),
  ];

  static const Set<String> starterIds = {'apex_gt', 'breeze_rs'};

  static CarSpec byId(String id) {
    return all.firstWhere((c) => c.id == id, orElse: () => all.first);
  }
}
