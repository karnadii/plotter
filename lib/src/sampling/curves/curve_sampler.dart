// Library split: cache key/entry/holder live in `curve_cache.dart`.
// `CurveCacheHolder` is intentionally public so a parser can own one
// instance, but its fields reference the library-private `_CacheKey` /
// `_CacheEntry` types. The holder is a construction-only contract —
// callers never see those fields directly.
library;

import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../config/secondary_axis_spec.dart';
import '../../config/scale_spec.dart';
import '../../core/axis_span.dart';
import '../../core/constants.dart';
import '../../core/enums.dart';
import '../../core/guards.dart';
import '../../core/plot_math.dart';
import '../../core/viewport_range.dart';
import '../../parsing/expression_parser.dart';
import '../../parsing/implicit_resolution.dart';
import '../../parsing/safe_evaluation.dart';
import '../../parsing/sweep_variable.dart';
import '../../series/plot_parameters.dart';
import '../../frame/plot_frame.dart';
import '../formula_check.dart';
import 'polar_domain_resolver.dart';
import '../../core/math/contour_levels.dart';
import '../../core/math/curve_breaks.dart';
import '../../core/math/sample_math.dart' as sample_math;
import '../../frame/sampled_curve.dart';
import '../../series/plot_series.dart';
import '../../series/poi_kind.dart';
import '../../rendering/plot_render_context.dart';
import '../../core/math/function_sampler_kernel.dart' as fn_kernel;
import '../../core/math/implicit_contour_grid_kernel.dart' as grid_kernel;
import '../../core/math/scalar_solvers.dart' as poi_kernel;
import '../../frame/curve_intersection_kernel.dart' as curve_ix_kernel;

part 'curve_cache.dart';
part 'sampler_cache_part.dart';
part 'sampler_function_part.dart';
part 'sampler_batch_async_part.dart';
part 'sampler_batch_sync_part.dart';
part 'sampler_points_part.dart';
part 'sampler_parametric_part.dart';
part 'sampler_parametric_refine_part.dart';
part 'sampler_polar_part.dart';
part 'sampler_eval_part.dart';
part 'sampler_implicit_part.dart';

/// The part of [parameters] that [expressions] depend on, for a cache key: a
/// parameter that only another series uses must not throw their curve away.
PlotParameters _parametersOf(
  Iterable<String?> expressions,
  PlotParameters parameters,
  ExpressionParser parser,
) {
  if (parameters.isEmpty) return parameters;
  final used = <String, double>{};
  for (final expression in expressions.nonNulls) {
    final names = switch (parser.inspect(expression)) {
      ValidExpression(:final variables) => variables,
      InvalidExpression() => const <String>[],
      null => _word.allMatches(expression).map((m) => m[0]!),
    };
    for (final name in names) {
      if (parameters.values[name] case final value?) used[name] = value;
    }
  }
  return used.isEmpty ? PlotParameters.empty : PlotParameters(used);
}

final RegExp _word = RegExp('[A-Za-z_][A-Za-z0-9_]*');

/// Samples a mathematical expression into a list of
/// (canvasX, canvasY) points ready to be stroked.
///
/// Samples function, parametric and polar series into a [SampledCurve]: world
/// points, with [SampledPoint.invalid] where the path breaks, such as at an
/// asymptote.
///
/// Every method takes the [CurveCacheHolder] of its sampler, so that two plots
/// never push each other's curves out of a shared cache.
abstract final class CurveSampling {
  /// Picks a base sample count for a 1D walk over [range] (world units)
  /// at [canvasWidth] (device pixels); denser for narrow ranges, sparser for wide.
  ///
  /// Delegates to the shared function kernel so the sync and batch lanes use
  /// one sample-count policy.
  static int calculateSteps(
    double range,
    double canvasWidth, {
    bool parameterSpace = false,
    double stepScale = 1.0,
  }) => fn_kernel.calculateSteps(
    range,
    canvasWidth,
    parameterSpace: parameterSpace,
    stepScale: stepScale,
  );

  /// Samples a [FunctionSeries] into a stroked curve; uses [holder]'s
  /// function-cache and only commits the result once [ExpressionParser.isReady].
  /// Degenerate input yields an empty curve with no diagnostic (unlike
  /// the batch lane's `rangeDegenerate`): sync callers detect it via
  /// empty points.
  static SampledCurve sampleFunction(
    PlotRenderContext ctx,
    FunctionSeries series,
    ExpressionParser parser,
    PlotParameters parameters, {
    required CurveCacheHolder holder,
    double stepScale = 1.0,
    bool buildPois = true,
  }) => _sampleFunctionImpl(
    ctx,
    series,
    parser,
    parameters,
    holder: holder,
    stepScale: stepScale,
    buildPois: buildPois,
  );

  /// Asynchronously adaptively sample a function using a batched expression evaluator.
  /// Extends package:plotter with an async/batch evaluation entry point.
  static Future<SampledCurve> sampleFunctionBatchAsync({
    required PlotRenderContext ctx,
    required FunctionSeries series,
    required Future<List<double>> Function(String expression, List<double> xs)
    evalBatch,
    Future<List<double>> Function(String expression, List<double> xs)?
    evalPredicate,
    int? sampleCount,
    bool buildPois = true,
  }) => _sampleFunctionBatchAsyncImpl(
    ctx: ctx,
    series: series,
    evalBatch: evalBatch,
    evalPredicate: evalPredicate,
    sampleCount: sampleCount,
    buildPois: buildPois,
  );

  /// Synchronously adaptively samples a function using a batched evaluator.
  ///
  /// This is the synchronous counterpart to
  /// [sampleFunctionBatchAsync]. Keeping both entry points in the package
  /// prevents host samplers from reimplementing midpoint refinement,
  /// asymptote handling, and domain clipping.
  static SampledCurve sampleFunctionBatchSync({
    required PlotRenderContext ctx,
    required FunctionSeries series,
    required List<double> Function(String expression, List<double> xs)
    evalBatch,
    List<double> Function(String expression, List<double> xs)? evalPredicate,
    int? sampleCount,
    bool buildPois = true,
  }) => _sampleFunctionBatchSyncImpl(
    ctx: ctx,
    series: series,
    evalBatch: evalBatch,
    evalPredicate: evalPredicate,
    sampleCount: sampleCount,
    buildPois: buildPois,
  );

  /// Samples a [ParametricSeries] (x(t), y(t)) across its t-range into
  /// a stroked curve; cached in [holder] once the parser reports ready.
  /// Degenerate ranges yield an empty curve with no diagnostic (see
  /// [sampleFunction]).
  static SampledCurve sampleParametric(
    PlotRenderContext ctx,
    ParametricSeries series,
    ExpressionParser parser,
    PlotParameters parameters, {
    required CurveCacheHolder holder,
    double stepScale = 1.0,
  }) => _sampleParametricImpl(
    ctx,
    series,
    parser,
    parameters,
    holder: holder,
    stepScale: stepScale,
  );

  /// Samples a [PolarSeries] (r(θ)) across its θ-range into a stroked
  /// curve; cached in [holder] once the parser reports ready.
  /// Degenerate ranges yield an empty curve with no diagnostic (see
  /// [sampleFunction]).
  static SampledCurve samplePolar(
    PlotRenderContext ctx,
    PolarSeries series,
    ExpressionParser parser,
    PlotParameters parameters, {
    required CurveCacheHolder holder,
    double stepScale = 1.0,
  }) => _samplePolarImpl(
    ctx,
    series,
    parser,
    parameters,
    holder: holder,
    stepScale: stepScale,
  );

  /// Returns a `rangeDegenerate` diagnostic when [series] samples to an
  /// empty degenerate frame under [ctx] / [parameters] — the exact
  /// early-return conditions of the direct lanes below — else null.
  ///
  /// The direct lanes return bare curves/grids with no diagnostic slot,
  /// so sync callers invoke this when the sampled result has no
  /// renderable points to surface the typed cause on the [PlotFrame]
  /// instead of reporting a silently-complete frame. [ImplicitSeries]
  /// and [ContourSeries] grids have no range and never produce this
  /// diagnostic: an empty grid stays a clean empty.
  static PlotFrameDiagnostic? degenerateDiagnostic({
    required PlotRenderContext ctx,
    required PlotSeries series,
    required ExpressionParser parser,
    required PlotParameters parameters,
  }) => _degenerateDiagnosticImpl(
    ctx: ctx,
    series: series,
    parser: parser,
    parameters: parameters,
  );

  /// Grid-samples an [ImplicitSeries] over the viewport and packages
  /// it as a [SampledImplicitSeries] for the contour renderer;
  /// cached in [holder] once the parser reports ready.
  static SampledImplicitSeries sampleImplicit(
    PlotRenderContext ctx,
    ImplicitSeries series,
    ExpressionParser parser,
    PlotParameters parameters, {
    required CurveCacheHolder holder,
    double stepScale = 1.0,
  }) => _sampleImplicitImpl(
    ctx,
    series,
    parser,
    parameters,
    holder: holder,
    stepScale: stepScale,
  );

  /// Find the x-coordinates at which two already-sampled
  /// curves cross. The y-values of `a` and `b` are interpolated
  /// linearly between matched sample pairs; whenever the y-gap
  /// `a.y - b.y` changes sign, a [SampledPoint] stamped with
  /// [PoiKind.intersection] is emitted at the linearly-interpolated
  /// crossing x. The result is in sampling order; callers that need
  /// a stable order must sort by `mathX`.
  ///
  /// Operates entirely on the existing sampled geometry — no engine
  /// call, no re-evaluation. If either curve's `points` is empty
  /// (or the requested x-domain is empty) the result is empty.
  static List<SampledPoint> sampleIntersections(
    SampledCurve a,
    SampledCurve b, {
    required double xMin,
    required double xMax,
  }) => _sampleIntersectionsImpl(a, b, xMin: xMin, xMax: xMax);

  /// Grid-samples a [ContourSeries] over the viewport and packages
  /// it as a [SampledContourSeries] for contour-line extraction;
  /// cached in [holder] once the parser reports ready.
  static SampledContourSeries sampleContour(
    PlotRenderContext ctx,
    ContourSeries series,
    ExpressionParser parser,
    PlotParameters parameters, {
    required CurveCacheHolder holder,
    double stepScale = 1.0,
  }) => _sampleContourImpl(
    ctx,
    series,
    parser,
    parameters,
    holder: holder,
    stepScale: stepScale,
  );
}
