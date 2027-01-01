import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/car_spec.dart';

/// Shared top-down car drawing routine used on track and inside the Garage preview.
void drawTopDownCar(
  Canvas canvas, {
  required CarSpec spec,
  required CarLivery livery,
  double steerAngle = 0,
  bool isBraking = false,
  bool isNitroActive = false,
  int miniTurboTier = 0, // 0 = off, 1 = amber, 2 = cyan
  bool hitFlash = false,
  int? carNumber,
  bool headlightsOn = false,
  bool showShadow = true,
}) {
  final l = spec.length;
  final w = spec.width;
  final halfL = l * 0.5;
  final halfW = w * 0.5;

  // Optional night headlight cones drawn beneath body.
  if (headlightsOn) {
    final conePath = Path()
      ..moveTo(halfL - 2, -halfW * 0.58)
      ..lineTo(halfL + 165, -78)
      ..lineTo(halfL + 165, 78)
      ..lineTo(halfL - 2, halfW * 0.58)
      ..close();
    final conePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          const Color(0xFFFFF8DC).withValues(alpha: 0.34),
          const Color(0xFFFFF8DC).withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(halfL - 2, -78, 168, 156));
    canvas.drawPath(conePath, conePaint);
  }

  // Drop shadow offset south-east for crisp altitude feel.
  if (showShadow) {
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.36)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(2.5, 4.0), width: l * 0.96, height: w * 0.96),
        Radius.circular(spec.isOpenWheel ? 5 : 7),
      ),
      shadowPaint,
    );
  }

  // Helper to draw a wheel.
  void drawWheel(Offset center, double wLen, double wThick, double angle) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: wLen, height: wThick),
        const Radius.circular(2.0),
      ),
      Paint()..color = const Color(0xFF12151B),
    );
    // Subtle sidewall highlight.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: wLen * 0.6, height: wThick * 0.35),
        const Radius.circular(1.0),
      ),
      Paint()..color = const Color(0xFF334155),
    );
    canvas.restore();
  }

  // Wheels (drawn under GT body, protruding on open-wheel formula car).
  final wheelY = spec.isOpenWheel ? halfW * 1.02 : halfW * 0.86;
  drawWheel(Offset(halfL * 0.56, -wheelY), spec.isOpenWheel ? 11 : 10, spec.isOpenWheel ? 5.6 : 4.4, steerAngle);
  drawWheel(Offset(halfL * 0.56, wheelY), spec.isOpenWheel ? 11 : 10, spec.isOpenWheel ? 5.6 : 4.4, steerAngle);
  drawWheel(Offset(-halfL * 0.58, -wheelY), spec.isOpenWheel ? 12 : 10.5, spec.isOpenWheel ? 6.4 : 4.8, 0);
  drawWheel(Offset(-halfL * 0.58, wheelY), spec.isOpenWheel ? 12 : 10.5, spec.isOpenWheel ? 6.4 : 4.8, 0);

  if (spec.isOpenWheel) {
    _drawOpenWheelBody(canvas, l, w, livery);
  } else {
    _drawGtBody(canvas, l, w, spec.hasLargeWing, livery);
  }

  // Subtle metallic specular sheen across body.
  canvas.drawLine(
    Offset(-halfL * 0.48, -halfW * 0.56),
    Offset(halfL * 0.52, -halfW * 0.56),
    Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round,
  );

  // Brief white impact flash on hard bump.
  if (hitFlash) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: l, height: w),
        const Radius.circular(7),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.48),
    );
  }

  // Optional racing number decal on roof/nose.
  if (carNumber != null && !spec.isOpenWheel) {
    final cx = -halfL * 0.14;
    canvas.drawCircle(
      Offset(cx, 0),
      5.2,
      Paint()..color = Colors.white.withValues(alpha: 0.92),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: '$carNumber',
        style: const TextStyle(
          color: Color(0xFF0F172A),
          fontSize: 6.4,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(cx - tp.width * 0.5, -tp.height * 0.5));
  }

  // Brake lights glow when braking.
  if (isBraking) {
    final glow = Paint()
      ..color = const Color(0xFFFF1E1E).withValues(alpha: 0.78)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.5);
    canvas.drawCircle(Offset(-halfL + 1, -halfW * 0.55), 5.2, glow);
    canvas.drawCircle(Offset(-halfL + 1, halfW * 0.55), 5.2, glow);
  }

  // Bright tail lamps.
  final tailPaint = Paint()
    ..color = isBraking ? const Color(0xFFFF4D4D) : const Color(0xFF991B1B);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(-halfL + 1.6, -halfW * 0.54), width: 2.5, height: 5.0),
      const Radius.circular(1),
    ),
    tailPaint,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(-halfL + 1.6, halfW * 0.54), width: 2.5, height: 5.0),
      const Radius.circular(1),
    ),
    tailPaint,
  );

  // Twin headlights.
  final headPaint = Paint()
    ..color = headlightsOn ? const Color(0xFFFFFBEB) : const Color(0xFFE2E8F0);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(halfL - 2.2, -halfW * 0.52), width: 3.0, height: 4.5),
      const Radius.circular(1.2),
    ),
    headPaint,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(halfL - 2.2, halfW * 0.52), width: 3.0, height: 4.5),
      const Radius.circular(1.2),
    ),
    headPaint,
  );

  // Live nitro / mini-turbo exhaust flames from rear pipes.
  if (isNitroActive || miniTurboTier > 0) {
    final isCyan = isNitroActive || miniTurboTier == 2;
    final flameLen = isNitroActive ? 17.5 : (miniTurboTier == 2 ? 13.5 : 9.5);
    final flamePaintOuter = Paint()
      ..color = isCyan ? const Color(0xFF38BDF8) : const Color(0xFFF59E0B);
    final flamePaintInner = Paint()..color = const Color(0xFFFDE047);
    final flameY = spec.isOpenWheel ? 3.5 : 5.5;
    for (final side in const [-1.0, 1.0]) {
      final path = Path()
        ..moveTo(-halfL, side * flameY - 2.6)
        ..lineTo(-halfL - flameLen, side * flameY)
        ..lineTo(-halfL, side * flameY + 2.6)
        ..close();
      canvas.drawPath(path, flamePaintOuter);

      final inner = Path()
        ..moveTo(-halfL, side * flameY - 1.4)
        ..lineTo(-halfL - flameLen * 0.56, side * flameY)
        ..lineTo(-halfL, side * flameY + 1.4)
        ..close();
      canvas.drawPath(inner, flamePaintInner);
    }
  }
}

void _drawGtBody(Canvas canvas, double l, double w, bool hasLargeWing, CarLivery livery) {
  final halfL = l * 0.5;
  final halfW = w * 0.5;

  final bodyRect = RRect.fromRectAndCorners(
    Rect.fromCenter(center: Offset.zero, width: l, height: w),
    topLeft: const Radius.circular(6),
    bottomLeft: const Radius.circular(6),
    topRight: const Radius.circular(9),
    bottomRight: const Radius.circular(9),
  );

  // Gradient body coat.
  final bodyPaint = Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [livery.primary, livery.secondary],
    ).createShader(bodyRect.outerRect);
  canvas.drawRRect(bodyRect, bodyPaint);

  // Subtle dark chassis trim outline.
  canvas.drawRRect(
    bodyRect,
    Paint()
      ..color = Colors.black.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0,
  );

  // Center racing stripe.
  canvas.drawRect(
    Rect.fromCenter(center: const Offset(2, 0), width: l - 6, height: w * 0.22),
    Paint()..color = livery.stripe.withValues(alpha: 0.92),
  );

  // Hood vents.
  final ventPaint = Paint()..color = const Color(0xFF14181F).withValues(alpha: 0.6);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(halfL * 0.58, -halfW * 0.38), width: 6, height: 3),
      const Radius.circular(1),
    ),
    ventPaint,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(halfL * 0.58, halfW * 0.38), width: 6, height: 3),
      const Radius.circular(1),
    ),
    ventPaint,
  );

  // Windshield & cabin glass.
  final glassPaint = Paint()
    ..shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF334155), Color(0xFF0F172A)],
    ).createShader(Rect.fromCenter(center: Offset.zero, width: 22, height: 18));

  // Front windshield.
  final frontGlass = Path()
    ..moveTo(halfL * 0.34, -halfW * 0.58)
    ..lineTo(halfL * 0.34, halfW * 0.58)
    ..lineTo(halfL * 0.04, halfW * 0.66)
    ..lineTo(halfL * 0.04, -halfW * 0.66)
    ..close();
  canvas.drawPath(frontGlass, glassPaint);

  // Glass glare streak.
  canvas.drawLine(
    Offset(halfL * 0.24, -halfW * 0.42),
    Offset(halfL * 0.12, -halfW * 0.10),
    Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 1.6,
  );

  // Rear window.
  final rearGlass = Path()
    ..moveTo(-halfL * 0.32, -halfW * 0.52)
    ..lineTo(-halfL * 0.32, halfW * 0.52)
    ..lineTo(-halfL * 0.58, halfW * 0.46)
    ..lineTo(-halfL * 0.58, -halfW * 0.46)
    ..close();
  canvas.drawPath(rearGlass, glassPaint);

  // Roof panel.
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(-halfL * 0.14, 0), width: l * 0.28, height: w * 0.56),
      const Radius.circular(3),
    ),
    Paint()..color = livery.primary,
  );

  // Side mirrors.
  canvas.drawCircle(Offset(halfL * 0.18, -halfW - 1.0), 2.1, Paint()..color = livery.secondary);
  canvas.drawCircle(Offset(halfL * 0.18, halfW + 1.0), 2.1, Paint()..color = livery.secondary);

  // Rear spoiler wing.
  if (hasLargeWing) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(-halfL + 3.2, 0), width: 6.0, height: w * 1.06),
        const Radius.circular(1.5),
      ),
      Paint()..color = const Color(0xFF14181F),
    );
    // Wing endplate stripes.
    canvas.drawRect(
      Rect.fromCenter(center: Offset(-halfL + 3.2, -halfW * 0.52), width: 6.0, height: 1.8),
      Paint()..color = livery.stripe,
    );
    canvas.drawRect(
      Rect.fromCenter(center: Offset(-halfL + 3.2, halfW * 0.52), width: 6.0, height: 1.8),
      Paint()..color = livery.stripe,
    );
  }
}

void _drawOpenWheelBody(Canvas canvas, double l, double w, CarLivery livery) {
  final halfL = l * 0.5;
  final halfW = w * 0.5;

  // Front wing.
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(halfL - 3.5, 0), width: 6.5, height: w * 1.12),
      const Radius.circular(1.5),
    ),
    Paint()..color = const Color(0xFF1E293B),
  );
  canvas.drawRect(
    Rect.fromCenter(center: Offset(halfL - 3.5, 0), width: 2.0, height: w * 1.08),
    Paint()..color = livery.stripe,
  );

  // Suspension arms.
  final armPaint = Paint()
    ..color = const Color(0xFF0F172A)
    ..strokeWidth = 2.0;
  canvas.drawLine(Offset(halfL * 0.56, -halfW), Offset(halfL * 0.56, halfW), armPaint);
  canvas.drawLine(Offset(-halfL * 0.58, -halfW), Offset(-halfL * 0.58, halfW), armPaint);

  // Tapered nose & sidepods.
  final fuselage = Path()
    ..moveTo(halfL, 0)
    ..quadraticBezierTo(halfL * 0.65, -halfW * 0.34, halfL * 0.18, -halfW * 0.68)
    ..lineTo(-halfL * 0.42, -halfW * 0.70)
    ..lineTo(-halfL * 0.85, -halfW * 0.32)
    ..lineTo(-halfL * 0.85, halfW * 0.32)
    ..lineTo(-halfL * 0.42, halfW * 0.70)
    ..lineTo(halfL * 0.18, halfW * 0.68)
    ..quadraticBezierTo(halfL * 0.65, halfW * 0.34, halfL, 0)
    ..close();

  canvas.drawPath(
    fuselage,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [livery.primary, livery.secondary],
      ).createShader(Rect.fromCenter(center: Offset.zero, width: l, height: w)),
  );
  canvas.drawPath(
    fuselage,
    Paint()
      ..color = Colors.black.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0,
  );

  // Stripe along spine.
  canvas.drawRect(
    Rect.fromCenter(center: Offset(halfL * 0.1, 0), width: l * 0.65, height: 3.4),
    Paint()..color = livery.stripe,
  );

  // Cockpit opening & helmet.
  canvas.drawOval(
    Rect.fromCenter(center: Offset(-halfL * 0.08, 0), width: 12, height: 8.5),
    Paint()..color = const Color(0xFF0F172A),
  );
  canvas.drawCircle(
    Offset(-halfL * 0.08, 0),
    3.6,
    Paint()..color = const Color(0xFFF8FAFC),
  );
  canvas.drawArc(
    Rect.fromCircle(center: Offset(-halfL * 0.08, 0), radius: 3.6),
    -math.pi * 0.42,
    math.pi * 0.84,
    false,
    Paint()
      ..color = const Color(0xFF0F172A)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke,
  );

  // Rear wing.
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(-halfL + 3.0, 0), width: 6.5, height: w * 1.04),
      const Radius.circular(1.5),
    ),
    Paint()..color = const Color(0xFF0F172A),
  );
  canvas.drawRect(
    Rect.fromCenter(center: Offset(-halfL + 3.0, 0), width: 2.2, height: w * 0.96),
    Paint()..color = livery.stripe,
  );
}

/// Reusable Flutter widget for previewing a car inside Garage or Setup cards.
class CarPreviewWidget extends StatelessWidget {
  final CarSpec spec;
  final int liveryIndex;
  final double scale;
  final double angle;

  const CarPreviewWidget({
    super.key,
    required this.spec,
    this.liveryIndex = 0,
    this.scale = 2.6,
    this.angle = -math.pi * 0.16,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _CarPreviewPainter(
        spec: spec,
        livery: spec.liveryAt(liveryIndex),
        scale: scale,
        angle: angle,
      ),
    );
  }
}

class _CarPreviewPainter extends CustomPainter {
  final CarSpec spec;
  final CarLivery livery;
  final double scale;
  final double angle;

  _CarPreviewPainter({
    required this.spec,
    required this.livery,
    required this.scale,
    required this.angle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width * 0.5, size.height * 0.5);
    canvas.scale(scale);
    canvas.rotate(angle);
    drawTopDownCar(canvas, spec: spec, livery: livery, steerAngle: 0.18);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CarPreviewPainter old) =>
      old.spec.id != spec.id ||
      old.livery.primary != livery.primary ||
      old.angle != angle ||
      old.scale != scale;
}
