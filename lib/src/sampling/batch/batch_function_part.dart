// Part of the same library; private helpers stay in scope.
part of 'batch_curve_sampler.dart';

/// Samples a function asynchronously using plotter's adaptive sampler.
Future<BatchCurveResult> _sampleFunctionAsyncImpl({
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
}) async {
  PlotFrameDiagnostic? diagnostic;
  final curve = await CurveSampling.sampleFunctionBatchAsync(
    ctx: ctx,
    series: series,
    evalBatch: (expression, xs) async {
      final result = await evalBatch(expression, xs);
      diagnostic ??= result.diagnostic;
      return result.values;
    },
    evalPredicate: series.domainPredicate == null
        ? null
        : (expression, xs) async {
            final result = await evalBatch(expression, xs);
            diagnostic ??= result.diagnostic;
            return result.values;
          },
    sampleCount: sampleCount,
    buildPois: buildPois,
  );
  return BatchCurveResult(curve, diagnostic: diagnostic);
}

/// Samples a function synchronously through the same adaptive geometry path.
BatchCurveResult _sampleFunctionSyncImpl({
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
}) {
  PlotFrameDiagnostic? diagnostic;
  final curve = CurveSampling.sampleFunctionBatchSync(
    ctx: ctx,
    series: series,
    evalBatch: (expression, values) {
      final result = evalBatch(expression, values);
      diagnostic ??= result.diagnostic;
      return result.values;
    },
    evalPredicate: series.domainPredicate == null
        ? null
        : (expression, values) {
            final result = evalBatch(expression, values);
            diagnostic ??= result.diagnostic;
            return result.values;
          },
    sampleCount: sampleCount,
    buildPois: buildPois,
  );
  return BatchCurveResult(curve, diagnostic: diagnostic);
}
