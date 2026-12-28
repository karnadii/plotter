// Part of the same library; private helpers stay in scope.
part of 'batch_curve_sampler.dart';

Future<BatchGridResult<SampledVectorFieldSeries>> _buildVectorField(
  PlotRenderContext ctx,
  VectorFieldSeries series,
  Map<String, double> baseParams,
  Future<BatchEvaluationResult> Function(
    String expression,
    List<double> xs,
    Map<String, double> parameters,
  )
  evalGrid,
) async {
  final samples = <VectorFieldSample>[];
  final grid = FieldGrid.of(
    ctx,
    yAxis: series.yAxis,
    resolution: series.resolution,
  );
  final rowXs = grid.xs;
  PlotFrameDiagnostic? diagnostic;

  for (final y in rowXs.isEmpty ? const <double>[] : grid.ys) {
    final rowParams = {...baseParams, 'y': y};
    final dxResult = await evalGrid(series.dxExpression, rowXs, rowParams);
    final dyResult = await evalGrid(series.dyExpression, rowXs, rowParams);
    diagnostic ??= dxResult.diagnostic ?? dyResult.diagnostic;
    samples.addAll(
      field_kernel.assembleVectorSamples(
        rowXs,
        y,
        dxResult.values,
        dyResult.values,
      ),
    );
  }

  final range = series.magnitudeColors != null
      ? field_kernel.magnitudeRange(samples)
      : (min: null, max: null);
  return BatchGridResult(
    SampledVectorFieldSeries(
      series,
      samples,
      computedMinMagnitude: range.min,
      computedMaxMagnitude: range.max,
    ),
    diagnostic: diagnostic,
  );
}

BatchGridResult<SampledVectorFieldSeries> _buildVectorFieldSync(
  PlotRenderContext ctx,
  VectorFieldSeries series,
  Map<String, double> baseParams,
  BatchEvaluationResult Function(
    String expression,
    List<double> xs,
    Map<String, double> parameters,
  )
  evalGrid,
) {
  final samples = <VectorFieldSample>[];
  final grid = FieldGrid.of(
    ctx,
    yAxis: series.yAxis,
    resolution: series.resolution,
  );
  final rowXs = grid.xs;
  PlotFrameDiagnostic? diagnostic;

  for (final y in rowXs.isEmpty ? const <double>[] : grid.ys) {
    final rowParams = {...baseParams, 'y': y};
    final dxResult = evalGrid(series.dxExpression, rowXs, rowParams);
    final dyResult = evalGrid(series.dyExpression, rowXs, rowParams);
    diagnostic ??= dxResult.diagnostic ?? dyResult.diagnostic;
    samples.addAll(
      field_kernel.assembleVectorSamples(
        rowXs,
        y,
        dxResult.values,
        dyResult.values,
      ),
    );
  }

  final range = series.magnitudeColors != null
      ? field_kernel.magnitudeRange(samples)
      : (min: null, max: null);
  return BatchGridResult(
    SampledVectorFieldSeries(
      series,
      samples,
      computedMinMagnitude: range.min,
      computedMaxMagnitude: range.max,
    ),
    diagnostic: diagnostic,
  );
}

Future<BatchGridResult<SampledSlopeFieldSeries>> _buildSlopeField(
  PlotRenderContext ctx,
  SlopeFieldSeries series,
  Map<String, double> baseParams,
  Future<BatchEvaluationResult> Function(
    String expression,
    List<double> xs,
    Map<String, double> parameters,
  )
  evalGrid, {
  int? maxTrajectoryEvals,
}) async {
  PlotFrameDiagnostic? diagnostic;
  var trajectoryEvals = 0;
  var trajectoryTruncated = false;
  Future<double> evalScalar(
    String expression,
    double x,
    Map<String, double> params,
  ) async {
    // Budget guard: each scalar eval is a host round-trip, so stop
    // spending them once the cap is hit. NaN feeds the integrator's
    // existing non-finite checks, which break the trajectory cleanly
    // with its points so far (partial, not gap). Shared kernel
    // (sample_math.trajectoryBudgetAllows); the sync lane is uncapped
    // by contract, matching a null cap here.
    if (!sample_math.trajectoryBudgetAllows(
      maxEvals: maxTrajectoryEvals,
      evals: trajectoryEvals,
    )) {
      trajectoryTruncated = true;
      return double.nan;
    }
    trajectoryEvals++;
    final result = await evalGrid(expression, [x], params);
    diagnostic ??= result.diagnostic;
    return result.values.isEmpty ? double.nan : result.values.first;
  }

  final field = await _slopeDirectionField(
    ctx,
    series,
    baseParams,
    evalGrid,
    (BatchEvaluationResult result) => diagnostic ??= result.diagnostic,
  );
  final trajectories = await _slopeTrajectories(
    ctx,
    series,
    baseParams,
    evalScalar,
  );
  diagnostic ??= trajectoryTruncated
      ? const PlotFrameDiagnostic(
          cause: PlotFrameFailureCause.trajectoryBudgetExhausted,
          message:
              'async trajectory evaluation budget exhausted '
              '(partial trajectory)',
        )
      : null;
  return BatchGridResult(
    SampledSlopeFieldSeries(series, field, trajectories),
    diagnostic: diagnostic,
  );
}

BatchGridResult<SampledSlopeFieldSeries> _buildSlopeFieldSync(
  PlotRenderContext ctx,
  SlopeFieldSeries series,
  Map<String, double> baseParams,
  BatchEvaluationResult Function(
    String expression,
    List<double> xs,
    Map<String, double> parameters,
  )
  evalGrid,
) {
  PlotFrameDiagnostic? diagnostic;
  double evalScalar(String expression, double x, Map<String, double> params) {
    final result = evalGrid(expression, [x], params);
    diagnostic ??= result.diagnostic;
    return result.values.isEmpty ? double.nan : result.values.first;
  }

  final field = _slopeDirectionFieldSync(
    ctx,
    series,
    baseParams,
    evalGrid,
    (BatchEvaluationResult result) => diagnostic ??= result.diagnostic,
  );
  final trajectories = _slopeTrajectoriesSync(
    ctx,
    series,
    baseParams,
    evalScalar,
  );
  return BatchGridResult(
    SampledSlopeFieldSeries(series, field, trajectories),
    diagnostic: diagnostic,
  );
}

Future<List<SlopeFieldSample>> _slopeDirectionField(
  PlotRenderContext ctx,
  SlopeFieldSeries series,
  Map<String, double> baseParams,
  Future<BatchEvaluationResult> Function(
    String expression,
    List<double> xs,
    Map<String, double> parameters,
  )
  evalGrid,
  void Function(BatchEvaluationResult result) onResult,
) async {
  final field = <SlopeFieldSample>[];
  final grid = FieldGrid.of(
    ctx,
    yAxis: series.yAxis,
    resolution: series.resolution,
  );
  final rowXs = grid.xs;

  for (final y in rowXs.isEmpty ? const <double>[] : grid.ys) {
    final result = await evalGrid(series.expression, rowXs, {
      ...baseParams,
      'y': y,
    });
    onResult(result);
    field.addAll(
      field_kernel.assembleSlopeDirectionSamples(rowXs, y, result.values),
    );
  }
  return field;
}

List<SlopeFieldSample> _slopeDirectionFieldSync(
  PlotRenderContext ctx,
  SlopeFieldSeries series,
  Map<String, double> baseParams,
  BatchEvaluationResult Function(
    String expression,
    List<double> xs,
    Map<String, double> parameters,
  )
  evalGrid,
  void Function(BatchEvaluationResult result) onResult,
) {
  final field = <SlopeFieldSample>[];
  final grid = FieldGrid.of(
    ctx,
    yAxis: series.yAxis,
    resolution: series.resolution,
  );
  final rowXs = grid.xs;

  for (final y in rowXs.isEmpty ? const <double>[] : grid.ys) {
    final result = evalGrid(series.expression, rowXs, {...baseParams, 'y': y});
    onResult(result);
    field.addAll(
      field_kernel.assembleSlopeDirectionSamples(rowXs, y, result.values),
    );
  }
  return field;
}
