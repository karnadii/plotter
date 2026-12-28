library;

import 'dart:math' as math;

/// Shared pure math kernels for the sampling lanes, so the sync and
/// batch lanes cannot drift apart.
///
/// Every function here is side-effect free: doubles in, doubles out, no
/// engine calls, no canvas mapping, no cache access. The direct
/// ([CurveSampling]), batch-async, and batch-sync lanes all delegate to
/// these kernels so numeric policy (thresholds, tableau coefficients,
/// step-size adaptation, log representability) exists exactly once. What
/// stays per-lane is only the evaluation plumbing (`await` vs direct),
/// which Dart's type system cannot abstract over.
///
/// Deliberately NOT exported from the package barrel: these are internal
/// sampling details. Tests reach them via the `src` import path.

/// Perpendicular distance from canvas point (px, py) to the segment
/// a→b, in canvas pixels.
///
/// The callers set the threshold: 0.5 pixels for functions, 0.75 for parametric
/// and polar curves.
double chordDeviation(
  double ax,
  double ay,
  double bx,
  double by,
  double px,
  double py,
) {
  final dx = bx - ax;
  final dy = by - ay;
  final l2 = dx * dx + dy * dy;
  if (l2 == 0.0) {
    final diffX = px - ax;
    final diffY = py - ay;
    return math.sqrt(diffX * diffX + diffY * diffY);
  }
  var t = ((px - ax) * dx + (py - ay) * dy) / l2;
  t = t.clamp(0.0, 1.0);
  final projX = ax + t * dx;
  final projY = ay + t * dy;
  final diffX = px - projX;
  final diffY = py - projY;
  return math.sqrt(diffX * diffX + diffY * diffY);
}

/// Whether a parametric/polar segment needs a midpoint in screen space.
///
/// [ax]/[ay] and [bx]/[by] are the canvas positions of the segment ends,
/// [mx]/[my] the candidate midpoint; [width]/[height] the canvas size.
/// Segments whose combined bounding box is entirely off-canvas (plus
/// [margin] px) return false so refinement budget is never spent on
/// pixels nobody can see — this is what keeps zoomed-in multi-cycle
/// sweeps affordable. On-canvas segments return true only when the
/// midpoint departs from the chord by more than [threshold] px.
bool segmentNeedsRefinement({
  required double ax,
  required double ay,
  required double bx,
  required double by,
  required double mx,
  required double my,
  required double width,
  required double height,
  double margin = 32,
  double threshold = 0.75,
}) {
  final minX = math.min(ax, math.min(bx, mx));
  final maxX = math.max(ax, math.max(bx, mx));
  final minY = math.min(ay, math.min(by, my));
  final maxY = math.max(ay, math.max(by, my));
  if (maxX < -margin || minX > width + margin) return false;
  if (maxY < -margin || minY > height + margin) return false;
  return chordDeviation(ax, ay, bx, by, mx, my) > threshold;
}

/// Relative slope-divergence test for adaptive function refinement.
///
/// Compares the left-half slope (y0→y1) against the right-half slope
/// (y1→y2) over a half-interval of [dxHalf]. Returns true when the
/// relative divergence exceeds 0.5 — the asymptote-spike signal the
/// chord test alone misses (f rockets up and back down inside one
/// base interval, landing back on the chord). Returns false for
/// non-positive [dxHalf] (degenerate interval, e.g. log-axis folds).
bool hasSlopeMismatch(double y0, double y1, double y2, double dxHalf) {
  if (dxHalf <= 0) return false;
  final leftSlope = (y1 - y0) / dxHalf;
  final rightSlope = (y2 - y1) / dxHalf;
  final slopeMag = math.max(leftSlope.abs(), rightSlope.abs());
  final slopeDelta = (leftSlope - rightSlope).abs();
  return slopeMag > 0 && slopeDelta / slopeMag > 0.5;
}

/// Finite-only min/max over grid [values] for heatmap autoscaling.
///
/// Non-finite cells (gaps) never contribute; an all-gap grid yields
/// nulls and the renderer falls back to its fixed ramp.
({double? min, double? max}) finiteMinMax(Iterable<double> values) {
  double? min;
  double? max;
  for (final z in values) {
    if (!z.isFinite) continue;
    if (min == null || z < min) min = z;
    if (max == null || z > max) max = z;
  }
  return (min: min, max: max);
}

/// Absolute error floor for the Dormand-Prince trajectory integrator.
///
/// Shared by the async and sync slope-trajectory lanes so both accept
/// and reject exactly the same steps.
const double dp45AbsTolerance = 1e-4;

/// Relative error tolerance for the Dormand-Prince trajectory
/// integrator. See [dp45AbsTolerance].
const double dp45RelTolerance = 1e-3;

/// Fifth-order Dormand-Prince estimate from the non-zero stages.
///
/// Pure combination of already-evaluated stages: the per-lane 7-line
/// evaluators (async `await` vs sync direct) feed this single tableau,
/// so the coefficients exist once. k2/k7 carry zero fifth-order
/// weights (FSAL tableau) and are not parameters.
double dp45Estimate5(
  double y0,
  double h,
  double k1,
  double k3,
  double k4,
  double k5,
  double k6,
) {
  return y0 +
      h *
          ((35.0 / 384.0) * k1 +
              (500.0 / 1113.0) * k3 +
              (125.0 / 192.0) * k4 +
              (-2187.0 / 6784.0) * k5 +
              (11.0 / 84.0) * k6);
}

/// Fourth-order embedded Dormand-Prince estimate from stages k1..k7.
///
/// k2 again carries a zero weight; k7 is the FSAL evaluation at the
/// fifth-order endpoint.
double dp45Estimate4(
  double y0,
  double h,
  double k1,
  double k3,
  double k4,
  double k5,
  double k6,
  double k7,
) {
  return y0 +
      h *
          ((5179.0 / 57600.0) * k1 +
              (7571.0 / 16695.0) * k3 +
              (393.0 / 640.0) * k4 +
              (-92097.0 / 339200.0) * k5 +
              (187.0 / 2100.0) * k6 +
              (1.0 / 40.0) * k7);
}

/// Normalized error of the Dormand-Prince pair (fifth vs fourth).
///
/// Mixed absolute/relative control; the caller accepts the step when
/// the result is ≤ 1.
double dp45ErrorNorm(double y0, double y5, double y4) {
  final err = (y5 - y4).abs();
  return err /
      (dp45AbsTolerance + dp45RelTolerance * math.max(y0.abs(), y5.abs()));
}

/// Dormand-Prince rejected-step shrink, preserving the sign of [h].
///
/// Encodes the `max(0.2, 0.9·errN^-0.2)` floor and the 1e-6 step clamp
/// once for the forward (h > 0) and backward (h < 0) integrators.
double dp45ShrinkStep(double h, double errN) {
  final shrunk = math.max(
    h.abs() * math.max(0.2, 0.9 * math.pow(1.0 / errN, 0.2)),
    1e-6,
  );
  return h < 0 ? -shrunk : shrunk;
}

/// Dormand-Prince accepted-step growth toward [maxAbsStep], preserving
/// the sign of [h]. See [dp45ShrinkStep] for the shared constants.
double dp45GrowStep(double h, double errN, double maxAbsStep) {
  final factor = 0.9 * math.pow(1.0 / errN, 0.2);
  final grown = math.min(h.abs() * factor, maxAbsStep);
  return h < 0 ? -grown : grown;
}

/// Trajectory evaluation budget guard shared by the slope lanes.
///
/// Returns true while another scalar derivative evaluation may be
/// spent: uncapped ([maxEvals] null) always allows, which is exactly
/// the sync lane's contract — the sync lane never truncates, and the
/// async lane with `maxTrajectoryEvals: null` matches it. A capped
/// async lane stops spending past the cap and surfaces
/// `trajectoryBudgetExhausted` with its points so far.
bool trajectoryBudgetAllows({required int? maxEvals, required int evals}) =>
    maxEvals == null || evals < maxEvals;
