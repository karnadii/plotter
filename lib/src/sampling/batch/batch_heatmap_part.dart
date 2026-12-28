// Part of the same library; private helpers stay in scope.
part of 'batch_curve_sampler.dart';

/// Visible window of [series], which its cells divide evenly on the canvas.
({AxisSpan x, AxisSpan y}) _heatmapSpans(
  PlotRenderContext ctx,
  HeatmapSeries series,
) {
  final yRange = ctx.yRangeFor(series.yAxis);
  final scale = ctx.config.scale;
  return (
    x: AxisSpan(ctx.xRange.min, ctx.xRange.max, scale: scale.xScale),
    y: AxisSpan(yRange.min, yRange.max, scale: scale.yScale),
  );
}

/// How many cells [series] has across and up.
({int columns, int rows}) _heatmapCells(
  PlotRenderContext ctx,
  HeatmapSeries series,
  double stepScale,
) {
  if (series.resolution case final count?) return (columns: count, rows: count);
  // A step scale is a share of the samples, which are spread over two axes.
  final perPixel = math.sqrt(stepScale.clamp(0.01, 1)) / 6;
  int cells(double length) =>
      (length * perPixel).round().clamp(1, HeatmapSeries.maxResolution);
  return (columns: cells(ctx.dataRect.width), rows: cells(ctx.dataRect.height));
}

Future<BatchGridResult<SampledHeatmapSeries>> _buildHeatmap(
  PlotRenderContext ctx,
  HeatmapSeries series,
  Map<String, double> baseParams,
  Future<BatchEvaluationResult> Function(
    String expression,
    List<double> xs,
    Map<String, double> parameters,
  )
  evalGrid,
  double stepScale,
) async {
  final zValues = <double>[];
  final (:x, :y) = _heatmapSpans(ctx, series);
  final (:columns, :rows) = _heatmapCells(ctx, series, stepScale);
  final xs = [for (var i = 0; i < columns; i++) x.at((i + 0.5) / columns)];
  PlotFrameDiagnostic? diagnostic;

  for (var row = 0; row < rows; row++) {
    final result = await evalGrid(series.expression, xs, {
      ...baseParams,
      'y': y.at((row + 0.5) / rows),
    });
    diagnostic ??= result.diagnostic;
    final values = result.values;
    for (var i = 0; i < columns; i++) {
      // A short answer leaves a gap instead of shifting the next row.
      zValues.add(i < values.length ? values[i] : double.nan);
    }
  }

  return BatchGridResult(
    _sampledHeatmap(series, zValues, x, y, columns),
    diagnostic: diagnostic,
  );
}

BatchGridResult<SampledHeatmapSeries> _buildHeatmapSync(
  PlotRenderContext ctx,
  HeatmapSeries series,
  Map<String, double> baseParams,
  BatchEvaluationResult Function(
    String expression,
    List<double> xs,
    Map<String, double> parameters,
  )
  evalGrid,
  double stepScale,
) {
  final zValues = <double>[];
  final (:x, :y) = _heatmapSpans(ctx, series);
  final (:columns, :rows) = _heatmapCells(ctx, series, stepScale);
  final xs = [for (var i = 0; i < columns; i++) x.at((i + 0.5) / columns)];
  PlotFrameDiagnostic? diagnostic;

  for (var row = 0; row < rows; row++) {
    final result = evalGrid(series.expression, xs, {
      ...baseParams,
      'y': y.at((row + 0.5) / rows),
    });
    diagnostic ??= result.diagnostic;
    final values = result.values;
    for (var i = 0; i < columns; i++) {
      // A short answer leaves a gap instead of shifting the next row.
      zValues.add(i < values.length ? values[i] : double.nan);
    }
  }

  return BatchGridResult(
    _sampledHeatmap(series, zValues, x, y, columns),
    diagnostic: diagnostic,
  );
}

SampledHeatmapSeries _sampledHeatmap(
  HeatmapSeries series,
  List<double> zValues,
  AxisSpan x,
  AxisSpan y,
  int columns,
) {
  final found = sample_math.finiteMinMax(zValues);
  final minZ = series.minZ ?? found.min ?? 0.0;
  // A flat field, or one that lies below a fixed lower bound, still needs a
  // domain in the right order.
  final maxZ = series.maxZ ?? math.max(minZ, found.max ?? minZ);
  return SampledHeatmapSeries(
    series,
    SampledGrid(
      zValues,
      columns: columns,
      rows: zValues.length ~/ columns,
      x: x,
      y: y,
    ),
    minZ: math.min(minZ, maxZ),
    maxZ: maxZ,
  );
}
