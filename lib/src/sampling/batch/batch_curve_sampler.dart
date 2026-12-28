import 'dart:math' as math;

import 'package:equatable/equatable.dart';

import '../../core/axis_span.dart';
import '../../core/constants.dart';
import '../../core/enums.dart';
import '../../core/guards.dart';
import '../../parsing/sweep_variable.dart';
import '../../rendering/plot_render_context.dart';
import '../../rendering/drawing/field_grid.dart';
import '../../series/plot_series.dart';
import '../curves/curve_sampler.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_parameters.dart';
import '../curves/polar_domain_resolver.dart';
import '../../core/math/sample_math.dart' as sample_math;
import '../../frame/sampled_curve.dart';
import '../kernels/field_trajectory_kernel.dart' as field_kernel;
import '../../core/math/function_sampler_kernel.dart' as fn_kernel;
import '../../core/math/parametric_polar_sampler_kernel.dart' as pp_kernel;

part 'batch_function_part.dart';
part 'batch_parametric_part.dart';
part 'batch_parametric_tail_part.dart';
part 'batch_polar_part.dart';
part 'batch_polar_refine_part.dart';
part 'batch_heatmap_part.dart';
part 'batch_field_part.dart';
part 'batch_trajectory_part.dart';

/// Backend-neutral result returned by an expression batch evaluator.
sealed class BatchEvaluationResult extends Equatable {
  const BatchEvaluationResult();

  /// Values available for geometry construction, including partial values.
  List<double> get values;

  /// Optional diagnostic captured while evaluating the batch.
  PlotFrameDiagnostic? get diagnostic;
}

/// A completely successful batch evaluation.
final class BatchEvaluationSuccess extends BatchEvaluationResult {
  /// Creates a successful result with [values].
  const BatchEvaluationSuccess(this.values);

  @override
  final List<double> values;

  @override
  PlotFrameDiagnostic? get diagnostic => null;

  @override
  List<Object?> get props => [values];
}

/// A batch with usable values and a diagnostic explaining dropped samples.
final class BatchEvaluationPartial extends BatchEvaluationResult {
  /// Creates a partial result with [values] and [diagnostic].
  const BatchEvaluationPartial(this.values, this.diagnostic);

  @override
  final List<double> values;

  @override
  final PlotFrameDiagnostic diagnostic;

  @override
  List<Object?> get props => [values, diagnostic];
}

/// A failed batch. [values] may contain a partial or NaN-filled result.
final class BatchEvaluationFailure extends BatchEvaluationResult {
  /// Creates a failed result with an optional partial [values] list.
  const BatchEvaluationFailure(this.diagnostic, [this.values = const []]);

  @override
  final List<double> values;

  @override
  final PlotFrameDiagnostic diagnostic;

  @override
  List<Object?> get props => [diagnostic, values];
}

/// Result of package-owned async or sync field/grid geometry
/// construction (heatmap, vector field, slope field).
///
/// The curve twin is [BatchCurveResult]; fields need their own wrapper
/// because the payload is a grid series, not a stroked curve.
final class BatchGridResult<T extends SampledSeries> extends Equatable {
  /// Creates sampled grid [series] geometry and an optional evaluation
  /// diagnostic.
  const BatchGridResult(this.series, {this.diagnostic});

  /// Grid geometry ready for its sampled wrapper
  /// ([SampledHeatmapSeries], [SampledVectorFieldSeries],
  /// [SampledSlopeFieldSeries]).
  final T series;

  /// First evaluation diagnostic observed while constructing the grid.
  final PlotFrameDiagnostic? diagnostic;

  @override
  List<Object?> get props => [series, diagnostic];
}

/// Result of package-owned async or sync curve geometry construction.
final class BatchCurveResult extends Equatable {
  /// Creates sampled [curve] geometry and an optional evaluation diagnostic.
  const BatchCurveResult(this.curve, {this.diagnostic});

  /// Curve geometry ready for a [SampledCurveSeries].
  final SampledCurve curve;

  /// First evaluation diagnostic observed while constructing the curve.
  final PlotFrameDiagnostic? diagnostic;

  @override
  List<Object?> get props => [curve, diagnostic];
}

typedef _ParametricSample = ({double t, double x, double y, bool valid});

final class _ParametricRefinement {
  const _ParametricRefinement(this.points, this.diagnostic);

  final List<_ParametricSample> points;
  final PlotFrameDiagnostic? diagnostic;
}

typedef _PolarSample = ({double theta, double x, double y, bool valid});

final class _PolarRefinement {
  const _PolarRefinement(this.points, this.diagnostic);

  final List<_PolarSample> points;
  final PlotFrameDiagnostic? diagnostic;
}

/// Owns geometry construction for expression-backed batch samplers.
///
/// Host samplers supply only expression evaluation and scope adaptation. This
/// class deliberately knows nothing about parsers, sessions, or engine
/// failures, which keeps sync and async paths on one geometry contract.
/// Batch/async sampling entry points. Implementations live in the
/// `batch_*_part.dart` parts; the static API below delegates to them.
abstract final class BatchSampling {
  /// Samples a heatmap synchronously through the same geometry path.
  ///
  /// A [stepScale] below 1 gives fewer cells while something moves.
  static BatchGridResult<SampledHeatmapSeries> sampleHeatmapSync({
    required PlotRenderContext ctx,
    required HeatmapSeries series,
    required PlotParameters parameters,
    required BatchEvaluationResult Function(
      String expression,
      List<double> xs,
      Map<String, double> parameters,
    )
    evalGrid,
    double stepScale = 1,
  }) => _buildHeatmapSync(ctx, series, parameters.values, evalGrid, stepScale);

  /// Samples a vector field asynchronously, two batches per grid row.
  static Future<BatchGridResult<SampledVectorFieldSeries>>
  sampleVectorFieldAsync({
    required PlotRenderContext ctx,
    required VectorFieldSeries series,
    required PlotParameters parameters,
    required Future<BatchEvaluationResult> Function(
      String expression,
      List<double> xs,
      Map<String, double> parameters,
    )
    evalGrid,
  }) => _buildVectorField(ctx, series, parameters.values, evalGrid);

  /// Samples a parametric curve synchronously through the same geometry path.
  static BatchCurveResult sampleParametricSync({
    required PlotRenderContext ctx,
    required ParametricSeries series,
    PlotParameters parameters = PlotParameters.empty,
    int? sampleCount,
    required BatchEvaluationResult Function(
      String expression,
      List<double> values,
    )
    evalBatch,
  }) => _sampleParametricSync(
    ctx: ctx,
    series: series,
    evalBatch: evalBatch,
    sampleCount: sampleCount,
  );

  /// Samples a slope field synchronously through the same geometry path.
  static BatchGridResult<SampledSlopeFieldSeries> sampleSlopeFieldSync({
    required PlotRenderContext ctx,
    required SlopeFieldSeries series,
    required PlotParameters parameters,
    required BatchEvaluationResult Function(
      String expression,
      List<double> xs,
      Map<String, double> parameters,
    )
    evalGrid,
  }) => _buildSlopeFieldSync(ctx, series, parameters.values, evalGrid);

  /// Samples a vector field synchronously through the same geometry path.
  static BatchGridResult<SampledVectorFieldSeries> sampleVectorFieldSync({
    required PlotRenderContext ctx,
    required VectorFieldSeries series,
    required PlotParameters parameters,
    required BatchEvaluationResult Function(
      String expression,
      List<double> xs,
      Map<String, double> parameters,
    )
    evalGrid,
  }) => _buildVectorFieldSync(ctx, series, parameters.values, evalGrid);

  /// Samples a slope field asynchronously: the direction grid costs one
  /// batch per row; trajectories integrate via sequential scalar
  /// evaluations (RK stage dependence is inherent — same eval budget
  /// as the sync lane). Suited to settled frames; interactive frames
  /// prefer sync admission where the fast lane applies.
  ///
  /// [maxTrajectoryEvals] caps scalar deriv evaluations across all
  /// trajectories (null = uncapped, exactly the sync lane's budget).
  /// Each eval is a host round-trip on async backends, so an uncapped
  /// closed orbit can stall a settled frame for seconds — cap it and
  /// the lane stops early with a partial trajectory plus a
  /// `trajectoryBudgetExhausted` diagnostic instead of hanging.
  static Future<BatchGridResult<SampledSlopeFieldSeries>>
  sampleSlopeFieldAsync({
    required PlotRenderContext ctx,
    required SlopeFieldSeries series,
    required PlotParameters parameters,
    required Future<BatchEvaluationResult> Function(
      String expression,
      List<double> xs,
      Map<String, double> parameters,
    )
    evalGrid,
    int? maxTrajectoryEvals,
  }) => _buildSlopeField(
    ctx,
    series,
    parameters.values,
    evalGrid,
    maxTrajectoryEvals: maxTrajectoryEvals,
  );

  /// Samples a polar curve asynchronously.
  static Future<BatchCurveResult> samplePolarAsync({
    required PlotRenderContext ctx,
    required PolarSeries series,
    PlotParameters parameters = PlotParameters.empty,
    int? sampleCount,
    required Future<BatchEvaluationResult> Function(
      String expression,
      List<double> values,
    )
    evalBatch,
  }) => _samplePolar(
    ctx: ctx,
    series: series,
    evalBatch: evalBatch,
    sampleCount: sampleCount,
  );

  // --- Field / grid lanes ---
  //
  // Heatmap, vector-field, and slope-field sampling on the batch
  // contract. The swept variable is `x` (one row of cell centers per
  // batch); each row's `y` rides in [parameters] alongside the host's
  // merged snapshot, so the host's single-snapshot `_evalBatch` needs
  // no shape change — fields cost one batch per row (vector: two).
  // Log representability, NaN policies, and integrator budgets match
  // the sync lane exactly; `SyncExpressionSampler` delegates to the
  // sync variants below, so the two lanes share one geometry
  // implementation.

  /// Samples a heatmap asynchronously, one batch per grid row.
  ///
  /// A [stepScale] below 1 gives fewer cells while something moves.
  static Future<BatchGridResult<SampledHeatmapSeries>> sampleHeatmapAsync({
    required PlotRenderContext ctx,
    required HeatmapSeries series,
    required PlotParameters parameters,
    required Future<BatchEvaluationResult> Function(
      String expression,
      List<double> xs,
      Map<String, double> parameters,
    )
    evalGrid,
    double stepScale = 1,
  }) => _buildHeatmap(ctx, series, parameters.values, evalGrid, stepScale);

  /// Samples a parametric curve asynchronously.
  static Future<BatchCurveResult> sampleParametricAsync({
    required PlotRenderContext ctx,
    required ParametricSeries series,
    PlotParameters parameters = PlotParameters.empty,
    int? sampleCount,
    required Future<BatchEvaluationResult> Function(
      String expression,
      List<double> values,
    )
    evalBatch,
  }) => _sampleParametric(
    ctx: ctx,
    series: series,
    evalBatch: evalBatch,
    sampleCount: sampleCount,
  );

  /// Samples a polar curve synchronously through the same geometry path.
  static BatchCurveResult samplePolarSync({
    required PlotRenderContext ctx,
    required PolarSeries series,
    PlotParameters parameters = PlotParameters.empty,
    int? sampleCount,
    required BatchEvaluationResult Function(
      String expression,
      List<double> values,
    )
    evalBatch,
  }) => _samplePolarSync(
    ctx: ctx,
    series: series,
    evalBatch: evalBatch,
    sampleCount: sampleCount,
  );

  /// Samples a function asynchronously using plotter's adaptive sampler.
  static Future<BatchCurveResult> sampleFunctionAsync({
    required PlotRenderContext ctx,
    required FunctionSeries series,
    required PlotParameters parameters,
    required Future<BatchEvaluationResult> Function(
      String expression,
      List<double> xs,
    )
    evalBatch,
    int? sampleCount,
    bool buildPois = true,
  }) => _sampleFunctionAsyncImpl(
    ctx: ctx,
    series: series,
    parameters: parameters,
    evalBatch: evalBatch,
    sampleCount: sampleCount,
    buildPois: buildPois,
  );

  /// Samples a function synchronously through the same adaptive geometry path.
  static BatchCurveResult sampleFunctionSync({
    required PlotRenderContext ctx,
    required FunctionSeries series,
    required PlotParameters parameters,
    required BatchEvaluationResult Function(
      String expression,
      List<double> values,
    )
    evalBatch,
    int? sampleCount,
    bool buildPois = true,
  }) => _sampleFunctionSyncImpl(
    ctx: ctx,
    series: series,
    parameters: parameters,
    evalBatch: evalBatch,
    sampleCount: sampleCount,
    buildPois: buildPois,
  );
}
