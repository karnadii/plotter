// Shared, engine-agnostic math for the function sampling lanes.
//
// Both the synchronous (`CurveSampling` / `SyncExpressionSampler`) and the
// batch (`BatchSampling`, async + sync) lanes call into these helpers so
// sample-count selection, clip resolution and asymptote predicates can never
// drift between them. Everything here is pure: no parser, no Flutter types,
// only numeric inputs and evaluator-shaped function parameters.

import 'dart:math' as math;

import '../constants.dart';
import '../transforms.dart';

/// Resolves the world-space x walk domain for a 1D sample pass.
///
/// On a log axis [logMin]/[logRange] are the context's log10-space bounds;
/// overdraw is applied in decades so zooming out across many decades never
/// collapses the walk to a fixed six-decade window (the old
/// `walkLo = xMax * 1e-6` fallback). Returns NaN bounds for a degenerate
/// domain, which every caller already treats as an empty curve.
({double lo, double hi}) resolveWalkDomain({
  required double worldMin,
  required double worldMax,
  required bool logX,
  required double logMin,
  required double logRange,
  double userMin = double.negativeInfinity,
  double userMax = double.infinity,
}) {
  if (!logX) {
    final margin = (worldMax - worldMin) * PlotConstants.overdrawRatio;
    var lo = worldMin - margin;
    var hi = worldMax + margin;
    if (userMin.isFinite && lo < userMin) lo = userMin;
    if (userMax.isFinite && hi > userMax) hi = userMax;
    return (lo: lo, hi: hi);
  }

  final decades = logRange.isFinite ? logRange.abs() : 0.0;
  // Cap overdraw at one decade: a malformed bound (logSafe sentinel -230)
  // must not expand the walk into hundreds of meaningless decades.
  final pad = decades > 0
      ? math.min(decades * PlotConstants.overdrawRatio, 1.0)
      : PlotConstants.overdrawRatio;
  var logLo = logMin - pad;
  var logHi = logMin + logRange + pad;
  if (userMin.isFinite && userMin > 0) {
    final u = Transforms.log10(userMin);
    if (u > logLo) logLo = u;
  }
  if (userMax.isFinite && userMax > 0) {
    final u = Transforms.log10(userMax);
    if (u < logHi) logHi = u;
  }
  if (logLo >= logHi || !logLo.isFinite || !logHi.isFinite) {
    return (lo: double.nan, hi: double.nan);
  }
  return (lo: Transforms.pow10(logLo), hi: Transforms.pow10(logHi));
}

/// Resolves a clip bound (`xMin`/`xMax`) through a synchronous batch
/// evaluator so parameter-dependent clips (e.g. `xMin: 'a'`) behave like the
/// direct lane, which evaluates bounds as expressions. Numeric literals
/// short-circuit via `tryParse`; unparseable bounds fall back to [orElse],
/// preserving the historic fail-soft behavior.
double resolveClipBoundSync(
  List<double> Function(String expression, List<double> xs) evalBatch,
  String? bound,
  double orElse,
) {
  if (bound == null) return orElse;
  final literal = double.tryParse(bound);
  if (literal != null) return literal;
  try {
    final vs = evalBatch(bound, const [0]);
    if (vs.isEmpty) return orElse;
    return vs.first;
  } catch (_) {
    return orElse;
  }
}

/// Asynchronous variant of [resolveClipBoundSync].
Future<double> resolveClipBoundAsync(
  Future<List<double>> Function(String expression, List<double> xs) evalBatch,
  String? bound,
  double orElse,
) async {
  if (bound == null) return orElse;
  final literal = double.tryParse(bound);
  if (literal != null) return literal;
  try {
    final vs = await evalBatch(bound, const [0]);
    if (vs.isEmpty) return orElse;
    return vs.first;
  } catch (_) {
    return orElse;
  }
}

/// Picks a base sample count for a 1D walk over [range] (world units) at
/// [canvasWidth] (device pixels); denser for narrow ranges, sparser for wide.
///
/// Parameter space ([parameterSpace]) spans angular cycles, so it uses a
/// separate cycle-scaled density bounded for the frame budget instead of the
/// function-ratio heuristics.
int calculateSteps(
  double range,
  double canvasWidth, {
  bool parameterSpace = false,
  double stepScale = 1.0,
}) {
  // Progressive frames use a coarser base grid; screen-space refinement
  // restores detail only where the projected curve actually needs it.
  // The floor keeps a small canvas from collapsing while animating.
  final scale = stepScale.isFinite && stepScale > 0 ? stepScale : 1.0;
  final scaledWidth = scale == 1.0
      ? canvasWidth
      : math.max(
          canvasWidth * scale,
          PlotConstants.minInteractiveSamplingPoints /
              PlotConstants.baseSamplingRate,
        );
  final baseSteps = (scaledWidth * PlotConstants.baseSamplingRate).round();
  if (parameterSpace) {
    final cycles = (range.abs() / (2 * math.pi)).clamp(1.0, 2.0);
    return (baseSteps * cycles).round().clamp(
      1,
      PlotConstants.maxParameterSpaceSamplingPoints,
    );
  }
  if (range.abs() < 1.0) {
    return (baseSteps * 2).clamp(1, PlotConstants.maxSamplingPoints);
  }
  if (range.abs() > 100.0) {
    return (baseSteps ~/ 2).clamp(1, PlotConstants.maxSamplingPoints);
  }
  return baseSteps.clamp(1, PlotConstants.maxSamplingPoints);
}

/// Interactive function samples use a smaller starting grid than settled
/// plots to protect frame time. An eight-times overscan keeps the one batch
/// animation path above the aliasing threshold for fast oscillations without
/// adding several awaited refinement round-trips to every frame.
int interactiveFunctionBaseCount(int requested) {
  final count = requested.clamp(1, PlotConstants.maxSamplingPoints);
  return math.min(PlotConstants.maxSamplingPoints, count * 8);
}
