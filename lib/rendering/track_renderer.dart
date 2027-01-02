import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/race_engine.dart';
import '../game/track_geometry.dart';
import '../models/game_state.dart';
import 'car_painter.dart';

/// Full-world layered CustomPainter for the live racing circuit.
class TrackRenderer extends CustomPainter {
  final RaceEngine engine;
  final double repaintTick;

  TrackRenderer({
    required this.engine,
    required this.repaintTick,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final track = engine.track;
    final theme = engine.trackSpec.theme;

    // 1. Background terrain fill.
    canvas.drawRect(Offset.zero & size, Paint()..color = theme.groundBase);

    // 2. Transform world into camera viewport (+ impact shake).
    final rng = math.Random((repaintTick * 1000).toInt());
    final shakeX = engine.shakeIntensity > 0 ? (rng.nextDouble() - 0.5) * 2 * engine.shakeIntensity : 0.0;
    final shakeY = engine.shakeIntensity > 0 ? (rng.nextDouble() - 0.5) * 2 * engine.shakeIntensity : 0.0;
    final isChaseUp = engine.cameraMode == CameraMode.chaseUp;
    final camRotation = isChaseUp ? -(engine.cameraHeading + math.pi * 0.5) : 0.0;
    final anchorY = isChaseUp ? size.height * 0.66 : size.height * 0.5;

    canvas.save();
    canvas.translate(size.width * 0.5 + shakeX, anchorY + shakeY);
    canvas.scale(engine.cameraZoom);
    if (isChaseUp) {
      canvas.rotate(camRotation);
    }
    canvas.translate(-engine.cameraPos.dx, -engine.cameraPos.dy);

    // Subtle striped mowing/terrain texture across world bounds.
    _drawTerrainTexture(canvas, track, theme.groundAccent);

    // 3. Build closed centerline path once for layered road strokes.
    final path = _buildTrackPath(track);
    final roadWidth = track.roadHalfWidth * 2;
    final runoffWidth = track.barrierHalfDistance * 2;

    // Outer barrier shadow & concrete wall border.
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..strokeWidth = runoffWidth + 24,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = theme.barrierColor
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..strokeWidth = runoffWidth + 14,
    );

    // Runoff gravel / sand / dock surface.
    canvas.drawPath(
      path,
      Paint()
        ..color = theme.runoffColor
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..strokeWidth = runoffWidth,
    );

    // Curb base strip beneath asphalt edges.
    _drawCurbs(canvas, track, theme.curbA, theme.curbB);

    // Main asphalt road surface.
    canvas.drawPath(
      path,
      Paint()
        ..color = theme.roadColor
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..strokeWidth = roadWidth,
    );

    // Subtle inner racing groove (dark rubbered line).
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = roadWidth * 0.44,
    );

    // Crisp road edge white/gold lines.
    _drawEdgeLines(canvas, track, theme.roadEdgeLine);

    // Subtle center dashed line.
    _drawCenterDashes(canvas, track, theme.roadEdgeLine.withValues(alpha: 0.22));

    // Painted subtle sector split lines at 25%, 50%, 75%.
    _drawSectorLines(canvas, track, theme.roadEdgeLine);

    // Subtle directional chevrons on the start straight.
    _drawStartArrows(canvas, track, theme.roadEdgeLine.withValues(alpha: 0.24));

    // Lightweight deterministic asphalt grit speckles.
    _drawAsphaltTexture(canvas, track);

    // Starting grid boxes & checkered start/finish gantry.
    _drawStartFinish(canvas, track);

    // Outside corner warning chevron boards for instant apex readability.
    _drawApexChevrons(canvas, track, theme.barrierAccent);

    // Persistent tire skid marks.
    for (final s in engine.skidMarks) {
      canvas.drawLine(
        s.start,
        s.end,
        Paint()
          ..color = s.color.withValues(alpha: s.alpha)
          ..strokeWidth = s.width
          ..strokeCap = StrokeCap.round,
      );
    }

    // Trackside scenery props (trees, palms, rocks, grandstands, floodlights).
    _drawProps(canvas, track, theme.propPrimary, theme.propSecondary, theme.isNight);

    // Dust/smoke particles behind cars.
    for (final p in engine.particles) {
      final a = p.normalizedLife;
      final paint = Paint()..color = p.color.withValues(alpha: (a * 0.72).clamp(0.0, 1.0));
      if (p.isRect) {
        canvas.save();
        canvas.translate(p.position.dx, p.position.dy);
        canvas.rotate(p.rotation);
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: p.radius * 1.8, height: p.radius),
          paint,
        );
        canvas.restore();
      } else {
        canvas.drawCircle(p.position, math.max(0.5, p.radius), paint);
      }
    }

    // Cars (draw player last so it sits cleanly above overlapping shadows).
    final orderedCars = List.of(engine.cars)
      ..sort((a, b) => (a.isPlayer ? 1 : 0).compareTo(b.isPlayer ? 1 : 0));
    for (final car in orderedCars) {
      // Subtle focus ring under player car for instant tracking in tight packs.
      if (car.isPlayer && !engine.demoMode) {
        final ringColor = car.isNitroActive
            ? const Color(0xFF38BDF8)
            : (car.isDrafting ? const Color(0xFFF59E0B) : Colors.white);
        canvas.drawCircle(
          car.position,
          car.spec.length * 0.62,
          Paint()
            ..color = ringColor.withValues(alpha: 0.28)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      }

      canvas.save();
      canvas.translate(car.position.dx, car.position.dy);
      canvas.rotate(car.heading);
      drawTopDownCar(
        canvas,
        spec: car.spec,
        livery: car.livery,
        steerAngle: car.steerAngle,
        isBraking: car.isBraking,
        isNitroActive: car.isNitroActive,
        miniTurboTier: car.miniTurboRemaining > 0
            ? (car.miniTurboPower >= 1.18 ? 2 : 1)
            : 0,
        hitFlash: car.hitFlash > 0,
        carNumber: car.carNumber,
        headlightsOn: theme.isNight,
      );
      canvas.restore();

      // Subtle floating position tag on nearby AI cars (kept upright in chaseUp mode).
      if (!engine.demoMode && !car.isPlayer && (car.position - engine.playerCar.position).distance < 520) {
        final offsetWorld = isChaseUp
            ? Offset(math.sin(camRotation) * 34, -math.cos(camRotation) * 34)
            : const Offset(0, -34);
        _drawMiniTag(
          canvas,
          car.position + offsetWorld,
          car.name,
          Colors.white70,
          counterRotation: isChaseUp ? -camRotation : 0.0,
        );
      }
    }

    // Night atmosphere ambient floodlight pools.
    if (theme.isNight) {
      for (final prop in track.props) {
        if (prop.kind != TrackPropKind.lightPole) continue;
        canvas.drawCircle(
          prop.position,
          178,
          Paint()
            ..shader = RadialGradient(
              colors: [
                const Color(0xFFFFE4A3).withValues(alpha: 0.18),
                const Color(0xFFFFE4A3).withValues(alpha: 0.0),
              ],
            ).createShader(Rect.fromCircle(center: prop.position, radius: 178)),
        );
      }
    }

    canvas.restore();

    // Speed-lines & vignette during nitro, mini-turbo, or very high speed.
    if (!engine.demoMode) {
      final p = engine.playerCar;
      final boostActive = p.isNitroActive || p.miniTurboRemaining > 0;
      if (boostActive || p.speed > p.spec.maxSpeed * 0.9) {
        final isCyan = p.isNitroActive || p.miniTurboPower >= 1.18;
        final accent = isCyan ? const Color(0xFF38BDF8) : const Color(0xFFF59E0B);
        final vigAlpha = boostActive ? 0.18 : 0.08;
        final vig = Paint()
          ..shader = RadialGradient(
            radius: 0.86,
            colors: [Colors.transparent, accent.withValues(alpha: vigAlpha)],
          ).createShader(Offset.zero & size);
        canvas.drawRect(Offset.zero & size, vig);

        // Crisp radial speed streaks near screen perimeter.
        final cx = size.width * 0.5;
        final cy = size.height * 0.5;
        final maxR = math.sqrt(cx * cx + cy * cy);
        final linePaint = Paint()
          ..color = (boostActive ? accent : Colors.white)
              .withValues(alpha: boostActive ? 0.28 : 0.12)
          ..strokeWidth = boostActive ? 2.0 : 1.2
          ..strokeCap = StrokeCap.round;
        final lineRng = math.Random((repaintTick * 24).toInt());
        final count = boostActive ? 14 : 6;
        for (int i = 0; i < count; i++) {
          final a = lineRng.nextDouble() * math.pi * 2;
          final r0 = maxR * (0.64 + lineRng.nextDouble() * 0.16);
          final r1 = maxR * 1.04;
          canvas.drawLine(
            Offset(cx + math.cos(a) * r0, cy + math.sin(a) * r0),
            Offset(cx + math.cos(a) * r1, cy + math.sin(a) * r1),
            linePaint,
          );
        }
      }
    }
  }

  Path _buildTrackPath(TrackGeometry track) {
    final p = Path();
    if (track.samples.isEmpty) return p;
    p.moveTo(track.samples.first.position.dx, track.samples.first.position.dy);
    for (int i = 1; i < track.samples.length; i++) {
      final pt = track.samples[i].position;
      p.lineTo(pt.dx, pt.dy);
    }
    p.close();
    return p;
  }

  void _drawTerrainTexture(Canvas canvas, TrackGeometry track, Color stripeColor) {
    final b = track.bounds;
    final paint = Paint()..color = stripeColor.withValues(alpha: 0.32);
    const band = 140.0;
    for (double x = b.left - 900; x < b.right + 900; x += band * 2) {
      canvas.drawRect(Rect.fromLTRB(x, b.top - 900, x + band, b.bottom + 900), paint);
    }
  }

  void _drawCurbs(Canvas canvas, TrackGeometry track, Color curbA, Color curbB) {
    final n = track.samples.length;
    final outerOffset = track.roadHalfWidth + track.curbWidth * 0.5;
    for (int i = 0; i < n; i++) {
      final a = track.samples[i];
      final b = track.samples[(i + 1) % n];
      final paint = Paint()
        ..color = (i ~/ 2).isEven ? curbA : curbB
        ..strokeWidth = track.curbWidth
        ..strokeCap = StrokeCap.square;

      // Highlight tighter apexes more strongly; gentle edges still show clean FIA strips.
      canvas.drawLine(
        a.position + a.normal * outerOffset,
        b.position + b.normal * outerOffset,
        paint,
      );
      canvas.drawLine(
        a.position - a.normal * outerOffset,
        b.position - b.normal * outerOffset,
        paint,
      );
    }
  }

  void _drawEdgeLines(Canvas canvas, TrackGeometry track, Color color) {
    final n = track.samples.length;
    final edge = track.roadHalfWidth - 3.5;
    final pL = Path();
    final pR = Path();
    for (int i = 0; i < n; i++) {
      final sp = track.samples[i];
      final left = sp.position - sp.normal * edge;
      final right = sp.position + sp.normal * edge;
      if (i == 0) {
        pL.moveTo(left.dx, left.dy);
        pR.moveTo(right.dx, right.dy);
      } else {
        pL.lineTo(left.dx, left.dy);
        pR.lineTo(right.dx, right.dy);
      }
    }
    pL.close();
    pR.close();
    final paint = Paint()
      ..color = color.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2;
    canvas.drawPath(pL, paint);
    canvas.drawPath(pR, paint);
  }

  void _drawCenterDashes(Canvas canvas, TrackGeometry track, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < track.samples.length; i += 4) {
      final a = track.samples[i];
      final b = track.samples[(i + 2) % track.samples.length];
      canvas.drawLine(a.position, b.position, paint);
    }
  }

  void _drawStartFinish(Canvas canvas, TrackGeometry track) {
    final sp = track.samples.first;
    final angle = math.atan2(sp.tangent.dy, sp.tangent.dx);

    // Painted starting grid brackets behind line.
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    for (int slot = 0; slot < engine.cars.length; slot++) {
      final row = slot ~/ 2;
      final col = slot.isEven ? -1.0 : 1.0;
      final gs = track.wrapDistance(-72.0 - row * 68.0);
      final gsp = track.sampleAtDistance(gs);
      final gAngle = math.atan2(gsp.tangent.dy, gsp.tangent.dx);
      final center = gsp.position + gsp.normal * (col * 36.0);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(gAngle);
      final bracket = Path()
        ..moveTo(14, -15)
        ..lineTo(24, -15)
        ..lineTo(24, 15)
        ..lineTo(14, 15);
      canvas.drawPath(bracket, gridPaint);
      canvas.restore();
    }

    // Checkered line.
    canvas.save();
    canvas.translate(sp.position.dx, sp.position.dy);
    canvas.rotate(angle);
    const cols = 2;
    final rows = (track.roadHalfWidth * 2 / 14).floor();
    final cellH = (track.roadHalfWidth * 2) / rows;
    for (int c = 0; c < cols; c++) {
      for (int r = 0; r < rows; r++) {
        final isWhite = (c + r).isEven;
        canvas.drawRect(
          Rect.fromLTWH(
            -12.0 + c * 12.0,
            -track.roadHalfWidth + r * cellH,
            12.0,
            cellH,
          ),
          Paint()..color = isWhite ? const Color(0xFFF8FAFC) : const Color(0xFF14181F),
        );
      }
    }
    // Overhead truss gantry bar shadow & posts.
    canvas.drawRect(
      Rect.fromCenter(center: const Offset(0, -1), width: 10, height: track.roadHalfWidth * 2 + 30),
      Paint()..color = const Color(0xFF1E293B).withValues(alpha: 0.28),
    );
    canvas.drawCircle(Offset(0, -track.roadHalfWidth - 18), 8, Paint()..color = const Color(0xFFE53935));
    canvas.drawCircle(Offset(0, track.roadHalfWidth + 18), 8, Paint()..color = const Color(0xFFE53935));
    canvas.restore();
  }

  void _drawProps(
    Canvas canvas,
    TrackGeometry track,
    Color primary,
    Color secondary,
    bool isNight,
  ) {
    final shadowPaint = Paint()..color = Colors.black.withValues(alpha: 0.22);

    for (final prop in track.props) {
      canvas.save();
      canvas.translate(prop.position.dx, prop.position.dy);
      canvas.scale(prop.scale);

      switch (prop.kind) {
        case TrackPropKind.treeRound:
          canvas.drawCircle(const Offset(5, 6), 22, shadowPaint);
          canvas.drawCircle(Offset.zero, 22, Paint()..color = primary);
          canvas.drawCircle(const Offset(-5, -5), 14, Paint()..color = Color.lerp(primary, Colors.white, 0.16)!);
          break;
        case TrackPropKind.treePine:
          canvas.rotate(prop.rotation);
          canvas.drawCircle(const Offset(4, 5), 20, shadowPaint);
          for (int k = 0; k < 2; k++) {
            final r = k == 0 ? 22.0 : 14.0;
            final path = Path();
            for (int i = 0; i < 6; i++) {
              final a = (i / 6) * math.pi * 2 + k * 0.5;
              final rad = i.isEven ? r : r * 0.62;
              final pt = Offset(math.cos(a) * rad, math.sin(a) * rad);
              if (i == 0) {
                path.moveTo(pt.dx, pt.dy);
              } else {
                path.lineTo(pt.dx, pt.dy);
              }
            }
            path.close();
            canvas.drawPath(
              path,
              Paint()..color = k == 0 ? primary : Color.lerp(primary, Colors.white, 0.18)!,
            );
          }
          break;
        case TrackPropKind.palm:
          canvas.rotate(prop.rotation);
          canvas.drawCircle(const Offset(4, 5), 18, shadowPaint);
          for (int i = 0; i < 6; i++) {
            final a = (i / 6) * math.pi * 2;
            canvas.save();
            canvas.rotate(a);
            canvas.drawOval(
              Rect.fromCenter(center: const Offset(13, 0), width: 24, height: 8),
              Paint()..color = i.isEven ? primary : Color.lerp(primary, const Color(0xFFA3E635), 0.18)!,
            );
            canvas.restore();
          }
          canvas.drawCircle(Offset.zero, 4.5, Paint()..color = const Color(0xFF78350F));
          break;
        case TrackPropKind.rock:
          canvas.rotate(prop.rotation);
          canvas.drawOval(
            Rect.fromCenter(center: const Offset(3, 4), width: 28, height: 22),
            shadowPaint,
          );
          canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: 28, height: 22),
            Paint()..color = secondary,
          );
          canvas.drawOval(
            Rect.fromCenter(center: const Offset(-4, -3), width: 16, height: 11),
            Paint()..color = Color.lerp(secondary, Colors.white, 0.15)!,
          );
          break;
        case TrackPropKind.grandstand:
          canvas.rotate(prop.rotation);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: const Offset(4, 6), width: 190, height: 58),
              const Radius.circular(6),
            ),
            shadowPaint,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: 190, height: 58),
              const Radius.circular(6),
            ),
            Paint()..color = const Color(0xFF1E293B),
          );
          for (int row = 0; row < 4; row++) {
            canvas.drawRect(
              Rect.fromLTWH(-86, -22 + row * 12.0, 172, 6),
              Paint()
                ..color = row.isEven
                    ? const Color(0xFFE53935).withValues(alpha: 0.78)
                    : const Color(0xFFF8FAFC).withValues(alpha: 0.65),
            );
          }
          break;
        case TrackPropKind.lightPole:
          canvas.drawCircle(Offset.zero, 6, Paint()..color = const Color(0xFF334155));
          canvas.drawCircle(
            Offset.zero,
            3.5,
            Paint()..color = isNight ? const Color(0xFFFFFBEB) : const Color(0xFF94A3B8),
          );
          break;
        case TrackPropKind.boat:
          break;
      }

      canvas.restore();
    }
  }

  void _drawSectorLines(Canvas canvas, TrackGeometry track, Color color) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.28)
      ..strokeWidth = 3.0;
    for (final frac in const [0.25, 0.50, 0.75]) {
      final sp = track.sampleAtDistance(track.totalLength * frac);
      final left = sp.position - sp.normal * (track.roadHalfWidth - 5);
      final right = sp.position + sp.normal * (track.roadHalfWidth - 5);
      canvas.drawLine(left, right, paint);
    }
  }

  void _drawStartArrows(Canvas canvas, TrackGeometry track, Color color) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final dist in const [75.0, 145.0, 215.0]) {
      final sp = track.sampleAtDistance(dist);
      final angle = math.atan2(sp.tangent.dy, sp.tangent.dx);
      canvas.save();
      canvas.translate(sp.position.dx, sp.position.dy);
      canvas.rotate(angle);
      final path = Path()
        ..moveTo(-12, -22)
        ..lineTo(12, 0)
        ..lineTo(-12, 22);
      canvas.drawPath(path, paint);
      canvas.restore();
    }
  }

  void _drawAsphaltTexture(Canvas canvas, TrackGeometry track) {
    final rng = math.Random(engine.trackSpec.propSeed + 99);
    final lightPaint = Paint()..color = Colors.white.withValues(alpha: 0.05);
    final darkPaint = Paint()..color = Colors.black.withValues(alpha: 0.08);
    for (int i = 0; i < track.samples.length; i++) {
      final sp = track.samples[i];
      for (int k = 0; k < 2; k++) {
        final lat = (rng.nextDouble() - 0.5) * track.roadHalfWidth * 1.75;
        final pos = sp.position + sp.normal * lat;
        canvas.drawCircle(
          pos,
          1.4 + rng.nextDouble() * 1.6,
          k.isEven ? lightPaint : darkPaint,
        );
      }
    }
  }

  void _drawApexChevrons(Canvas canvas, TrackGeometry track, Color accent) {
    final n = track.samples.length;
    final boardDist = track.roadHalfWidth + track.curbWidth + 24;
    for (int i = 0; i < n; i += 3) {
      final sp = track.samples[i];
      if (sp.curvature.abs() < 0.0028) continue;
      // Place chevron on the OUTSIDE of the turn to guide the driver's eye.
      final outsideSide = sp.curvature > 0 ? -1.0 : 1.0;
      final pos = sp.position + sp.normal * (outsideSide * boardDist);
      final angle = math.atan2(sp.tangent.dy, sp.tangent.dx);

      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(angle);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 22, height: 11),
          const Radius.circular(2),
        ),
        Paint()..color = const Color(0xFF0F172A),
      );
      final chev = Path()
        ..moveTo(-5, -3.5)
        ..lineTo(3, 0)
        ..lineTo(-5, 3.5);
      canvas.drawPath(
        chev,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.restore();
    }
  }

  void _drawMiniTag(
    Canvas canvas,
    Offset pos,
    String text,
    Color color, {
    double counterRotation = 0.0,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          shadows: const [Shadow(blurRadius: 3, color: Colors.black)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    if (counterRotation != 0.0) {
      canvas.rotate(counterRotation);
    }
    tp.paint(canvas, Offset(-tp.width * 0.5, -tp.height * 0.5));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant TrackRenderer oldDelegate) =>
      oldDelegate.repaintTick != repaintTick || oldDelegate.engine != engine;
}
