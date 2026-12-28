part of 'sync_expression_sampler.dart';

extension _SyncExpressionSamplerFields on SyncExpressionSampler {
  List<SampledCurveSeries> _sampleParametricList(
    PlotRenderContext ctx,
    ParametricSeries template,
    PlotParameters parameters,
    void Function(PlotFrameDiagnostic?) onDiagnostic, {
    double stepScale = 1.0,
  }) {
    final xExprs = template.xExpressions;
    final yExprs = template.yExpressions;
    return [
      for (int i = 0; i < xExprs.length; i++)
        _sampleParametricElement(
          ctx,
          template,
          xExprs[i],
          yExprs[i],
          i,
          parameters,
          onDiagnostic,
          stepScale: stepScale,
        ),
    ];
  }

  /// Build a synthetic [FunctionSeries] for the [i]-th element
  /// of a list plot, sample it, and wrap the result in a
  /// [SampledCurveSeries]. The synthetic series carries the
  /// original series' label and (possibly list-override-tinted)
  /// style. Each sub-curve ends up in its own [SampledCurve]
  /// cache slot keyed on the unique expression string.

  /// Lets the field samplers, which work a row at a time, use [_parser].
  BatchEvaluationResult _parserGridBatch(
    String expression,
    List<double> xs,
    Map<String, double> params,
  ) => BatchEvaluationSuccess(_parser.valuesAt(expression, xs, params));

  List<SampledSeries> _sampleHeatmap(
    HeatmapSeries series,
    PlotRenderContext ctx,
    PlotParameters parameters,
    void Function(PlotFrameDiagnostic?) onDiagnostic,
    double stepScale,
  ) {
    final sample = BatchSampling.sampleHeatmapSync(
      ctx: ctx,
      series: series,
      parameters: parameters,
      evalGrid: _parserGridBatch,
      stepScale: stepScale,
    );
    onDiagnostic(sample.diagnostic);
    return [sample.series];
  }

  List<SampledSeries> _sampleSlopeField(
    SlopeFieldSeries series,
    PlotRenderContext ctx,
    PlotParameters parameters,
    void Function(PlotFrameDiagnostic?) onDiagnostic,
  ) {
    final sample = BatchSampling.sampleSlopeFieldSync(
      ctx: ctx,
      series: series,
      parameters: parameters,
      evalGrid: _parserGridBatch,
    );
    onDiagnostic(sample.diagnostic);
    return [sample.series];
  }

  List<SampledSeries> _sampleVectorField(
    VectorFieldSeries series,
    PlotRenderContext ctx,
    PlotParameters parameters,
    void Function(PlotFrameDiagnostic?) onDiagnostic,
  ) {
    final sample = BatchSampling.sampleVectorFieldSync(
      ctx: ctx,
      series: series,
      parameters: parameters,
      evalGrid: _parserGridBatch,
    );
    onDiagnostic(sample.diagnostic);
    return [sample.series];
  }

  /// Samples a [RegionBetweenSeries] into an x-sorted band.
  ///
  /// Both bound expressions are evaluated over a dense x grid spanning the
  /// viewport (clipped by the optional [RegionBetweenSeries.xMin] /
  /// [RegionBetweenSeries.xMax]). Rows where the domain predicate rejects the
  /// column or either bound is non-finite / log-unrepresentable are dropped.
  /// The walk is monotonic in x and the result is sorted defensively before it
  /// is handed to the renderer. Sample count is capped at
  /// [PlotConstants.maxSamplingPoints].
  SampledRegionBetweenSeries _sampleRegionBetween(
    PlotRenderContext ctx,
    RegionBetweenSeries series,
    PlotParameters parameters, {
    double stepScale = 1.0,
  }) {
    final numericParameters = parameters.values;
    final logX = ctx.config.scale.xScale == ScaleType.logarithmic;
    final logY = ctx.config.scale.yScale == ScaleType.logarithmic;

    // Resolve an optional clip bound: literals short-circuit, expressions
    // are evaluated.
    double resolveBound(String? bound, double orElse) {
      if (bound == null) return orElse;
      final literal = double.tryParse(bound);
      if (literal != null) return literal;
      final value = _parser.valueAt(bound, 0.0, numericParameters);
      return value.isFinite ? value : orElse;
    }

    final userMin = resolveBound(series.xMin, double.negativeInfinity);
    final userMax = resolveBound(series.xMax, double.infinity);
    final domain = fn_kernel.resolveWalkDomain(
      worldMin: ctx.xRange.min,
      worldMax: ctx.xRange.max,
      logX: logX,
      logMin: ctx.projectionXMin,
      logRange: ctx.projectionXRange,
      userMin: userMin,
      userMax: userMax,
    );
    if (domain.lo.isNaN || domain.hi.isNaN || domain.lo >= domain.hi) {
      return SampledRegionBetweenSeries(series, const []);
    }

    final evalRange = domain.hi - domain.lo;
    final steps = fn_kernel
        .calculateSteps(
          evalRange,
          ctx.size.width * (1.0 + 2 * PlotConstants.overdrawRatio),
          stepScale: stepScale,
        )
        .clamp(1, PlotConstants.maxSamplingPoints);

    // Resolve the x grid once, then evaluate both bounds as compiled bulk
    // lanes. The old per-column parser calls were the dominant cost of the
    // region fill (~8.8 ms/frame at 640x480); the batch lane keeps one bound
    // expression compiled across every column. A fail-soft fallback keeps the
    // never-throw contract for host parsers that reject the bulk hook.
    final columns = <({double x, bool inDomain})>[];
    final predicate = series.domainPredicate;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = logX
          ? geometricLerp(domain.lo, domain.hi, t)
          : domain.lo + t * evalRange;
      final inDomain = predicate == null
          ? 1.0
          : _parser.valueAt(predicate, x, numericParameters);
      columns.add((x: x, inDomain: inDomain.isFinite && inDomain != 0));
    }
    final allXs = [for (final column in columns) column.x];
    final upperValues = _parser.valuesAt(
      series.upperExpression,
      allXs,
      parameters.values,
    );
    final lowerValues = _parser.valuesAt(
      series.lowerExpression,
      allXs,
      parameters.values,
    );

    final samples = <RegionBetweenSample>[];
    for (var i = 0; i < columns.length; i++) {
      if (!columns[i].inDomain) continue;
      final x = columns[i].x;
      final upper = upperValues[i];
      final lower = lowerValues[i];
      if (!upper.isFinite || !lower.isFinite) continue;
      if (!isLogRepresentable(logX: logX, logY: logY, x: x, y: upper) ||
          !isLogRepresentable(logX: logX, logY: logY, x: x, y: lower)) {
        continue;
      }
      samples.add(RegionBetweenSample(x, upper, lower));
    }
    // The grid walk is monotonic; sort defensively so the sampled-type
    // contract ("x-sorted") holds even for a host parser with odd bounds.
    samples.sort((a, b) => a.x.compareTo(b.x));
    return SampledRegionBetweenSeries(series, samples);
  }

  SampledCurveSeries _sampleFunctionElement(
    PlotRenderContext ctx,
    FunctionSeries template,
    String expression,
    int i,
    PlotParameters parameters,
    void Function(PlotFrameDiagnostic?) onDiagnostic, {
    double stepScale = 1.0,
    bool buildPois = true,
  }) {
    final colors = template.style?.listColors ?? const [];
    // A series with one curve is its own source, so the cache recognizes it
    // from frame to frame.
    final source = template.expressions.length == 1 && colors.isEmpty
        ? template
        : template.copyWith(
            expressions: [expression],
            style: colors.isEmpty
                ? template.style
                : template.style!.copyWith(color: colors[i % colors.length]),
            showInLegend: template.showInLegend && i == 0,
            clearId: true,
          );
    final curve = CurveSampling.sampleFunction(
      ctx,
      source,
      _parser,
      parameters,
      holder: _holder,
      stepScale: stepScale,
      buildPois: buildPois,
    );
    onDiagnostic(_curveDiagnostic(ctx, source, parameters, curve));
    return SampledCurveSeries(source, curve);
  }

  SampledCurveSeries _sampleParametricElement(
    PlotRenderContext ctx,
    ParametricSeries template,
    String xExpression,
    String yExpression,
    int i,
    PlotParameters parameters,
    void Function(PlotFrameDiagnostic?) onDiagnostic, {
    double stepScale = 1.0,
  }) {
    final colors = template.style?.listColors ?? const [];
    // A series with one curve is its own source, so the cache recognizes it
    // from frame to frame.
    final source = template.xExpressions.length == 1 && colors.isEmpty
        ? template
        : template.copyWith(
            xExpressions: [xExpression],
            yExpressions: [yExpression],
            style: colors.isEmpty
                ? template.style
                : template.style!.copyWith(color: colors[i % colors.length]),
            showInLegend: template.showInLegend && i == 0,
            clearId: true,
          );
    final curve = CurveSampling.sampleParametric(
      ctx,
      source,
      _parser,
      parameters,
      holder: _holder,
      stepScale: stepScale,
    );
    onDiagnostic(_curveDiagnostic(ctx, source, parameters, curve));
    return SampledCurveSeries(source, curve);
  }

  SampledCurveSeries _samplePolarElement(
    PlotRenderContext ctx,
    PolarSeries template,
    String rExpression,
    int i,
    PlotParameters parameters,
    void Function(PlotFrameDiagnostic?) onDiagnostic, {
    double stepScale = 1.0,
    bool buildPois = true,
  }) {
    final colors = template.style?.listColors ?? const [];
    // A series with one curve is its own source, so the cache recognizes it
    // from frame to frame.
    final source = template.rExpressions!.length == 1 && colors.isEmpty
        ? template
        : template.copyWith(
            rExpressions: [rExpression],
            style: colors.isEmpty
                ? template.style
                : template.style!.copyWith(color: colors[i % colors.length]),
            showInLegend: template.showInLegend && i == 0,
            clearId: true,
          );
    final curve = CurveSampling.samplePolar(
      ctx,
      source,
      _parser,
      parameters,
      holder: _holder,
      stepScale: stepScale,
    );
    onDiagnostic(_curveDiagnostic(ctx, source, parameters, curve));
    return SampledCurveSeries(source, curve);
  }

  /// Points-form polar series carry no expression to sample; the frame
  /// still reports a degenerate range when the θ bounds are unusable
  /// so the empty render is not silently `complete`.
  SampledCurveSeries _emptyPolar(
    PolarSeries series,
    PlotRenderContext ctx,
    PlotParameters parameters,
    void Function(PlotFrameDiagnostic?) onDiagnostic,
  ) {
    onDiagnostic(
      CurveSampling.degenerateDiagnostic(
        ctx: ctx,
        series: series,
        parser: _parser,
        parameters: parameters,
      ),
    );
    return SampledCurveSeries(series, SampledCurve(const [], const []));
  }

  /// Synthesizes the direct-lane diagnostic for an empty curve: null
  /// when the curve has renderable points (or the range is healthy —
  /// e.g. an all-NaN evaluation stays a clean empty), else the
  /// lane's `rangeDegenerate` cause from [CurveSampling].
  PlotFrameDiagnostic? _curveDiagnostic(
    PlotRenderContext ctx,
    PlotSeries series,
    PlotParameters parameters,
    SampledCurve curve,
  ) {
    if (curve.points.any((p) => p.valid)) return null;
    return CurveSampling.degenerateDiagnostic(
      ctx: ctx,
      series: series,
      parser: _parser,
      parameters: parameters,
    );
  }
}
