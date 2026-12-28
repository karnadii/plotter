part of 'sync_expression_sampler.dart';

extension _SyncExpressionSamplerFit on SyncExpressionSampler {
  vp.ViewportSpec? _fit(PlotSampleRequest request, vp.ViewportSpec viewport) {
    final ctx = PlotRenderContext(
      request.config,
      request.panZoom,
      request.size,
    );
    final shapes = <FitShape>[];
    final curves = <FitCurve>[];
    final center = _centerOf(request.config.viewport);
    for (final series in request.spec.series) {
      if (!series.visible ||
          request.config.renderers.rendererFor(series) == null) {
        continue;
      }
      // A type of the host's own gives its place through the renderer. It is
      // read before the view is known, so it must not depend on the view.
      if (SeriesRendererRegistry.rendererFor(series) == null) {
        final sampled = _trySampleHostSeries(
          ctx,
          series,
          request.parameters,
          (_) {},
          interactive: false,
        );
        if (sampled != null) {
          shapes.add((source: series, points: boundsOf(sampled)));
          continue;
        }
      }
      switch (series) {
        case FunctionSeries s:
          for (final expression in s.expressions) {
            curves.add(
              _fitCurve(
                s,
                expression,
                request.parameters,
                variable: s.variable,
                from: s.xMin,
                to: s.xMax,
                predicate: s.domainPredicate,
              ),
            );
          }
        case RegionBetweenSeries s:
          for (final expression in [s.upperExpression, s.lowerExpression]) {
            curves.add(
              _fitCurve(
                s,
                expression,
                request.parameters,
                from: s.xMin,
                to: s.xMax,
                predicate: s.domainPredicate,
              ),
            );
          }
        case ParametricSeries s:
          for (var i = 0; i < s.xExpressions.length; i++) {
            shapes.add((
              source: s,
              points: _fitPath(
                (x: s.xExpressions[i], y: s.yExpressions[i], isPolar: false),
                s.variable,
                (from: s.tMin, to: s.tMax, predicate: s.domainPredicate),
                request.parameters,
              ),
            ));
          }
        case PolarSeries(:final rExpressions?):
          for (final r in rExpressions) {
            shapes.add((
              source: series,
              points: _fitPath(
                (x: r, y: r, isPolar: true),
                'theta',
                (
                  from: series.thetaMin,
                  to: series.thetaMax,
                  predicate: series.domainPredicate,
                ),
                request.parameters,
              ),
            ));
          }
        case ImplicitSeries() ||
            ContourSeries() ||
            HeatmapSeries() ||
            VectorFieldSeries() ||
            SlopeFieldSeries():
          shapes.add((source: series, points: const []));
        default:
          final samples = _applyDomainPredicate(
            _sampleSeries(ctx, series, request.parameters, (_) {}),
            series,
            request.parameters,
          );
          for (final sampled in samples) {
            shapes.add((
              source: series,
              points: boundsOf(sampled, center: center),
            ));
          }
      }
    }
    return fitViewport(
      shapes: shapes,
      curves: curves,
      viewport: viewport,
      window: request.config.viewport,
      scale: request.config.scale,
    );
  }

  static Offset _centerOf(vp.ViewportSpec view) =>
      Offset((view.xMin + view.xMax) / 2, (view.yMin + view.yMax) / 2);

  /// The values of [expression] at [xs], and nothing where [predicate] fails.
  List<double> Function(List<double> xs) _valuesWhere(
    String expression,
    String? predicate,
    String variable,
    PlotParameters parameters,
  ) {
    final formula = rewriteSweepVariable(expression, variable);
    final condition = rewriteNullableSweepVariable(predicate, variable);
    final values = withoutSweep(parameters, variable).values;
    return (xs) {
      final ys = _parser.valuesAt(formula, xs, values);
      if (condition == null) return ys;
      final inside = _parser.valuesAt(condition, xs, values);
      return [
        for (final (i, y) in ys.indexed)
          inside[i].isFinite && inside[i] != 0 ? y : double.nan,
      ];
    };
  }

  double? _bound(String? expression, PlotParameters parameters) {
    if (expression == null) return null;
    final value = _parser.valueAt(expression, 0, parameters.values);
    return value.isFinite ? value : null;
  }

  FitCurve _fitCurve(
    PlotSeries source,
    String expression,
    PlotParameters parameters, {
    String variable = 'x',
    String? from,
    String? to,
    String? predicate,
  }) => FitCurve(
    _valuesWhere(expression, predicate, variable, parameters),
    from: _bound(from, parameters),
    to: _bound(to, parameters),
    onRightAxis: source.yAxis == YAxisSide.right,
  );

  /// Corners of the box around a parametric or polar curve. Parts that run off
  /// to infinity are left out.
  List<Offset> _fitPath(
    ({String x, String y, bool isPolar}) curve,
    String variable,
    ({String from, String to, String? predicate}) range,
    PlotParameters parameters,
  ) {
    final from = _bound(range.from, parameters);
    final to = _bound(range.to, parameters);
    if (from == null || to == null || from >= to) return const [];
    final x = _valuesWhere(curve.x, range.predicate, variable, parameters);
    final y = _valuesWhere(curve.y, range.predicate, variable, parameters);
    List<double> xAt(List<double> ts) => !curve.isPolar
        ? x(ts)
        : [for (final (i, r) in x(ts).indexed) r * math.cos(ts[i])];
    List<double> yAt(List<double> ts) => !curve.isPolar
        ? y(ts)
        : [for (final (i, r) in y(ts).indexed) r * math.sin(ts[i])];
    const steps = 200;
    final ts = [
      for (var i = 0; i <= steps; i++) from + (to - from) * i / steps,
    ];
    final spanX = FitSpan(isLog: false);
    final spanY = FitSpan(isLog: false);
    addCurveRange(spanX, ts, xAt(ts), refine: xAt);
    addCurveRange(spanY, ts, yAt(ts), refine: yAt);
    if (spanX.isEmpty || spanY.isEmpty) return const [];
    final boxX = spanX.range;
    final boxY = spanY.range;
    return [Offset(boxX.min, boxY.min), Offset(boxX.max, boxY.max)];
  }
}
