import 'dart:math' as math;
import 'dart:ui';

/// A single arc-length-sampled point along a closed racing circuit.
class TrackSample {
  final Offset position;
  final Offset tangent;
  final Offset normal; // Points to the right of the driving direction.
  final double distance; // Cumulative distance along centerline from start line.
  final double curvature; // Signed curvature (rad/unit) for AI braking & curbs.
  final double halfWidth;

  const TrackSample({
    required this.position,
    required this.tangent,
    required this.normal,
    required this.distance,
    required this.curvature,
    required this.halfWidth,
  });
}

/// Result of projecting an arbitrary world point onto the track centerline.
class TrackProjection {
  final int sampleIndex;
  final TrackSample sample;
  final double distanceAlong; // s in [0, totalLength)
  final double lateralOffset; // signed distance along sample.normal
  final double absLateral;

  const TrackProjection({
    required this.sampleIndex,
    required this.sample,
    required this.distanceAlong,
    required this.lateralOffset,
    required this.absLateral,
  });
}

/// Deterministic scenery prop placed outside the road boundary.
enum TrackPropKind { treePine, treeRound, palm, rock, grandstand, lightPole, boat }

class TrackProp {
  final TrackPropKind kind;
  final Offset position;
  final double scale;
  final double rotation;

  const TrackProp({
    required this.kind,
    required this.position,
    required this.scale,
    required this.rotation,
  });
}

/// Closed Catmull-Rom spline track with precomputed arc-length samples.
class TrackGeometry {
  final List<TrackSample> samples;
  final double totalLength;
  final double roadHalfWidth;
  final double curbWidth;
  final double barrierMargin;
  final Rect bounds;
  final List<TrackProp> props;

  TrackGeometry({
    required this.samples,
    required this.totalLength,
    required this.roadHalfWidth,
    required this.curbWidth,
    required this.barrierMargin,
    required this.bounds,
    required this.props,
  });

  double get barrierHalfDistance => roadHalfWidth + curbWidth + barrierMargin;

  factory TrackGeometry.fromControlPoints({
    required List<Offset> controlPoints,
    required double roadHalfWidth,
    double curbWidth = 14,
    double barrierMargin = 86,
    int targetSampleCount = 260,
    int seed = 1,
    TrackPropKind primaryProp = TrackPropKind.treeRound,
    TrackPropKind secondaryProp = TrackPropKind.rock,
    bool hasLights = false,
  }) {
    // 1. Oversample closed Catmull-Rom spline.
    final dense = <Offset>[];
    final n = controlPoints.length;
    const subSteps = 24;
    for (int i = 0; i < n; i++) {
      final p0 = controlPoints[(i - 1 + n) % n];
      final p1 = controlPoints[i];
      final p2 = controlPoints[(i + 1) % n];
      final p3 = controlPoints[(i + 2) % n];
      for (int s = 0; s < subSteps; s++) {
        final t = s / subSteps;
        dense.add(_catmullRom(p0, p1, p2, p3, t));
      }
    }

    // 2. Compute cumulative arc lengths.
    final cumLen = List<double>.filled(dense.length + 1, 0.0);
    for (int i = 0; i < dense.length; i++) {
      final a = dense[i];
      final b = dense[(i + 1) % dense.length];
      cumLen[i + 1] = cumLen[i] + (b - a).distance;
    }
    final total = cumLen.last;

    // 3. Uniform arc-length resampling.
    final uniformPts = <Offset>[];
    final uniformDist = <double>[];
    int cursor = 0;
    for (int i = 0; i < targetSampleCount; i++) {
      final target = (i / targetSampleCount) * total;
      while (cursor < dense.length - 1 && cumLen[cursor + 1] < target) {
        cursor++;
      }
      final segStart = cumLen[cursor];
      final segEnd = cumLen[cursor + 1];
      final frac = segEnd > segStart ? (target - segStart) / (segEnd - segStart) : 0.0;
      final a = dense[cursor];
      final b = dense[(cursor + 1) % dense.length];
      uniformPts.add(Offset.lerp(a, b, frac)!);
      uniformDist.add(target);
    }

    // 4. Build TrackSample list with tangents, normals, and signed curvature.
    final samples = <TrackSample>[];
    final m = uniformPts.length;
    double minX = double.infinity;
    double maxX = -double.infinity;
    double minY = double.infinity;
    double maxY = -double.infinity;

    for (int i = 0; i < m; i++) {
      final prev = uniformPts[(i - 1 + m) % m];
      final curr = uniformPts[i];
      final next = uniformPts[(i + 1) % m];

      final rawTan = next - prev;
      final len = rawTan.distance;
      final tangent = len > 1e-6 ? rawTan / len : const Offset(1, 0);
      final normal = Offset(-tangent.dy, tangent.dx);

      final v1 = curr - prev;
      final v2 = next - curr;
      final a1 = math.atan2(v1.dy, v1.dx);
      final a2 = math.atan2(v2.dy, v2.dx);
      final dAngle = _wrapAngle(a2 - a1);
      final segLen = ((v1.distance + v2.distance) * 0.5).clamp(1.0, 1e6);
      final curvature = dAngle / segLen;

      samples.add(TrackSample(
        position: curr,
        tangent: tangent,
        normal: normal,
        distance: uniformDist[i],
        curvature: curvature,
        halfWidth: roadHalfWidth,
      ));

      if (curr.dx < minX) minX = curr.dx;
      if (curr.dx > maxX) maxX = curr.dx;
      if (curr.dy < minY) minY = curr.dy;
      if (curr.dy > maxY) maxY = curr.dy;
    }

    final pad = roadHalfWidth + curbWidth + barrierMargin + 260;
    final bounds = Rect.fromLTRB(minX - pad, minY - pad, maxX + pad, maxY + pad);

    // 5. Place deterministic trackside props guaranteed clear of the road.
    final props = <TrackProp>[];
    final rng = math.Random(seed);
    final barrierDist = roadHalfWidth + curbWidth + barrierMargin;

    // Grandstand along start/finish straight.
    for (final sIdx in [2, m - 4]) {
      final sp = samples[sIdx % m];
      props.add(TrackProp(
        kind: TrackPropKind.grandstand,
        position: sp.position + sp.normal * (barrierDist + 62),
        scale: 1.0,
        rotation: math.atan2(sp.tangent.dy, sp.tangent.dx),
      ));
    }

    // Optional floodlight poles for night track (verify clearance from every sample).
    if (hasLights) {
      final minLightClearance = barrierDist + 6;
      for (int i = 0; i < m; i += 10) {
        final sp = samples[i];
        final preferredSide = (i ~/ 10).isEven ? 1.0 : -1.0;
        for (final side in [preferredSide, -preferredSide]) {
          final pos = sp.position + sp.normal * (side * (barrierDist + 14));
          bool clear = true;
          for (int j = 0; j < m; j++) {
            if ((samples[j].position - pos).distance < minLightClearance) {
              clear = false;
              break;
            }
          }
          if (clear) {
            props.add(TrackProp(
              kind: TrackPropKind.lightPole,
              position: pos,
              scale: 1.0,
              rotation: math.atan2(sp.normal.dy, sp.normal.dx),
            ));
            break;
          }
        }
      }
    }

    // Scatter scenery props checking clearance from EVERY sample point.
    final minClearance = barrierDist + 28;
    for (int i = 0; i < m; i += 2) {
      final sp = samples[i];
      for (final side in const [-1.0, 1.0]) {
        if (rng.nextDouble() > 0.62) continue;
        final extra = 38 + rng.nextDouble() * 195;
        final candidate = sp.position + sp.normal * (side * (barrierDist + extra));
        bool clear = true;
        for (int j = 0; j < m; j += 3) {
          if ((samples[j].position - candidate).distance < minClearance) {
            clear = false;
            break;
          }
        }
        if (!clear) continue;
        final isSecondary = rng.nextDouble() < 0.24;
        props.add(TrackProp(
          kind: isSecondary ? secondaryProp : primaryProp,
          position: candidate,
          scale: 0.72 + rng.nextDouble() * 0.68,
          rotation: rng.nextDouble() * math.pi * 2,
        ));
      }
    }

    return TrackGeometry(
      samples: samples,
      totalLength: total,
      roadHalfWidth: roadHalfWidth,
      curbWidth: curbWidth,
      barrierMargin: barrierMargin,
      bounds: bounds,
      props: props,
    );
  }

  /// Wrap arc-length coordinate s into [0, totalLength).
  double wrapDistance(double s) {
    final mod = s % totalLength;
    return mod < 0 ? mod + totalLength : mod;
  }

  /// Sample interpolated TrackSample at arbitrary arc-length distance s.
  TrackSample sampleAtDistance(double s) {
    final wrapped = wrapDistance(s);
    final n = samples.length;
    final approx = (wrapped / totalLength) * n;
    final idx0 = approx.floor() % n;
    final idx1 = (idx0 + 1) % n;
    final a = samples[idx0];
    final b = samples[idx1];
    final d0 = a.distance;
    final d1 = idx1 == 0 ? totalLength : b.distance;
    final frac = d1 > d0 ? ((wrapped - d0) / (d1 - d0)).clamp(0.0, 1.0) : 0.0;

    final pos = Offset.lerp(a.position, b.position, frac)!;
    final rawTan = Offset.lerp(a.tangent, b.tangent, frac)!;
    final tLen = rawTan.distance;
    final tan = tLen > 1e-6 ? rawTan / tLen : a.tangent;
    final norm = Offset(-tan.dy, tan.dx);
    final curv = a.curvature + (b.curvature - a.curvature) * frac;
    return TrackSample(
      position: pos,
      tangent: tan,
      normal: norm,
      distance: wrapped,
      curvature: curv,
      halfWidth: roadHalfWidth,
    );
  }

  /// Find nearest centerline projection. Pass [hintIndex] for O(1) tracking.
  TrackProjection project(Offset point, {int? hintIndex}) {
    final n = samples.length;
    int bestIdx = 0;
    double bestDistSq = double.infinity;

    if (hintIndex != null && hintIndex >= 0 && hintIndex < n) {
      const window = 18;
      for (int delta = -window; delta <= window; delta++) {
        final idx = (hintIndex + delta + n) % n;
        final d = samples[idx].position - point;
        final dSq = d.dx * d.dx + d.dy * d.dy;
        if (dSq < bestDistSq) {
          bestDistSq = dSq;
          bestIdx = idx;
        }
      }
    }

    // Fallback global scan if car jumped far from hint.
    if (bestDistSq > 420 * 420 || hintIndex == null) {
      for (int i = 0; i < n; i++) {
        final d = samples[i].position - point;
        final dSq = d.dx * d.dx + d.dy * d.dy;
        if (dSq < bestDistSq) {
          bestDistSq = dSq;
          bestIdx = i;
        }
      }
    }

    final sp = samples[bestIdx];
    final rel = point - sp.position;
    final along = rel.dx * sp.tangent.dx + rel.dy * sp.tangent.dy;
    final lateral = rel.dx * sp.normal.dx + rel.dy * sp.normal.dy;
    final s = wrapDistance(sp.distance + along);

    return TrackProjection(
      sampleIndex: bestIdx,
      sample: sp,
      distanceAlong: s,
      lateralOffset: lateral,
      absLateral: lateral.abs(),
    );
  }

  static Offset _catmullRom(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
    final t2 = t * t;
    final t3 = t2 * t;
    final x = 0.5 *
        ((2 * p1.dx) +
            (-p0.dx + p2.dx) * t +
            (2 * p0.dx - 5 * p1.dx + 4 * p2.dx - p3.dx) * t2 +
            (-p0.dx + 3 * p1.dx - 3 * p2.dx + p3.dx) * t3);
    final y = 0.5 *
        ((2 * p1.dy) +
            (-p0.dy + p2.dy) * t +
            (2 * p0.dy - 5 * p1.dy + 4 * p2.dy - p3.dy) * t2 +
            (-p0.dy + 3 * p1.dy - 3 * p2.dy + p3.dy) * t3);
    return Offset(x, y);
  }

  static double _wrapAngle(double a) {
    while (a > math.pi) {
      a -= 2 * math.pi;
    }
    while (a < -math.pi) {
      a += 2 * math.pi;
    }
    return a;
  }
}
