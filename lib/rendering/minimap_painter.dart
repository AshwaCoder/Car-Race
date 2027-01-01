import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/race_car.dart';
import '../game/track_geometry.dart';

/// Crisp track minimap painter for both Track Setup preview cards and live race HUD.
class MinimapPainter extends CustomPainter {
  final TrackGeometry track;
  final List<RaceCar>? cars;
  final Color roadColor;
  final Color outlineColor;
  final bool showBackground;

  MinimapPainter({
    required this.track,
    this.cars,
    this.roadColor = const Color(0xFFE2E8F0),
    this.outlineColor = const Color(0xFF0F172A),
    this.showBackground = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (track.samples.isEmpty) return;

    if (showBackground) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
        Paint()..color = const Color(0xFF0F172A).withValues(alpha: 0.72),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }

    double minX = double.infinity;
    double maxX = -double.infinity;
    double minY = double.infinity;
    double maxY = -double.infinity;
    for (final s in track.samples) {
      if (s.position.dx < minX) minX = s.position.dx;
      if (s.position.dx > maxX) maxX = s.position.dx;
      if (s.position.dy < minY) minY = s.position.dy;
      if (s.position.dy > maxY) maxY = s.position.dy;
    }

    const pad = 12.0;
    final w = math.max(1.0, maxX - minX);
    final h = math.max(1.0, maxY - minY);
    final scale = math.min((size.width - pad * 2) / w, (size.height - pad * 2) / h);
    final ox = (size.width - w * scale) * 0.5 - minX * scale;
    final oy = (size.height - h * scale) * 0.5 - minY * scale;

    Offset toMap(Offset p) => Offset(p.dx * scale + ox, p.dy * scale + oy);

    final path = Path();
    final first = toMap(track.samples.first.position);
    path.moveTo(first.dx, first.dy);
    for (int i = 1; i < track.samples.length; i += 2) {
      final pt = toMap(track.samples[i].position);
      path.lineTo(pt.dx, pt.dy);
    }
    path.close();

    canvas.drawPath(
      path,
      Paint()
        ..color = outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.0
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = roadColor.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.8
        ..strokeJoin = StrokeJoin.round,
    );

    // Start/finish marker dot.
    canvas.drawCircle(first, 3.6, Paint()..color = const Color(0xFFE53935));

    // Car position markers.
    if (cars != null) {
      for (final car in cars!) {
        final mp = toMap(car.position);
        if (car.isPlayer) {
          canvas.save();
          canvas.translate(mp.dx, mp.dy);
          canvas.rotate(car.heading);
          final arrow = Path()
            ..moveTo(7.5, 0)
            ..lineTo(-5.0, -5.0)
            ..lineTo(-2.6, 0)
            ..lineTo(-5.0, 5.0)
            ..close();
          canvas.drawPath(
            arrow,
            Paint()
              ..color = Colors.white
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.4
              ..strokeJoin = StrokeJoin.round,
          );
          canvas.drawPath(arrow, Paint()..color = const Color(0xFFE53935));
          canvas.restore();
        } else {
          canvas.drawCircle(mp, 3.4, Paint()..color = car.livery.primary);
          canvas.drawCircle(
            mp,
            3.4,
            Paint()
              ..color = Colors.white.withValues(alpha: 0.8)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.8,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant MinimapPainter oldDelegate) => true;
}
