part of 'sync_expression_sampler.dart';

extension _SyncExpressionSamplerSeries on SyncExpressionSampler {
  /// Sample [series] into a list of [SampledSeries] entries,
  /// reporting the first lane diagnostic (if any) through
  /// [onDiagnostic].
  ///
  /// Curve lanes (function / parametric / polar) synthesize a
  /// `rangeDegenerate` diagnostic when they produce no renderable
  /// points from a degenerate range (see
  /// [CurveSampling.degenerateDiagnostic]); grid lanes (implicit /
  /// contour) never do — an empty grid is a clean empty. Field lanes
  /// (heatmap / slope / vector) forward the [BatchGridResult]
  /// diagnostic they already carry.
  ///
  /// When the series declares an `expressions` /
  /// `xExpressions` / `rExpressions` list (a list plot), this
  /// expands the host's pre-expanded list into N synthetic
  /// single-expression series and samples each in turn. The
  /// per-element synthetic series carries the original
  /// series' style (and label) so the renderer draws each
  /// sub-curve with the inherited color, line width, and dash
  /// pattern. Each synthetic series' `style.color` is rewritten
  /// to `listColors[i]` when the original style provides a
  /// palette, so the painter naturally colors the N sub-curves
  /// distinctly.
  List<SampledSeries> _sampleComplex(
    ComplexPointSeries series,
    PlotParameters parameters,
  ) {
    final points = <Offset>[];
    for (var i = 0; i < series.realExpressions.length; i++) {
      final re = _geoEval(series.realExpressions[i], parameters);
      final im = _geoEval(series.imaginaryExpressions[i], parameters);
      if (re.isFinite && im.isFinite) points.add(Offset(re, im));
    }
    return [SampledComplexPointSeries(series, points)];
  }

  List<SampledSeries> _sampleTable(
    TableSeries series,
    PlotParameters parameters,
  ) {
    // Row count comes from the first literal column; computed columns use it.
    final rowCount = series.columns
        .where((c) => c.values != null)
        .map((c) => c.values!.length)
        .fold(0, math.max);
    final resolved = <({TableColumn column, List<double> values})>[];
    for (final column in series.columns) {
      final literal = column.values;
      if (literal != null) {
        resolved.add((column: column, values: literal));
        continue;
      }
      final expression = column.expression!;
      final values = _parser.valuesAt(expression, [
        for (var row = 0; row < rowCount; row++) row.toDouble(),
      ], parameters.values);
      resolved.add((column: column, values: values));
    }

    final sampledColumns = <SampledTableColumn>[
      for (final entry in resolved)
        SampledTableColumn(
          entry.column.name,
          entry.values,
          showPoints: entry.column.showPoints,
          showLines: entry.column.showLines,
          color: entry.column.color,
        ),
    ];
    final out = <SampledSeries>[SampledTableSeries(series, sampledColumns)];

    // Columns that request a regression emit an extra fitted series. This
    // reuses the existing regression renderer (line + optional residuals)
    // instead of adding a table-specific fitting path.
    for (final entry in resolved) {
      final fitSeries = entry.column.toRegressionSeries(entry.values);
      if (fitSeries == null) {
        // A requested but undefined fit reserves its palette slot, just as
        // a hidden table does. It must not paint or participate in fitting.
        if (entry.column.regressionModel != null) {
          out.add(SampledRawSeries(series.copyWith(visible: false)));
        }
        continue;
      }
      final styled = fitSeries.copyWith(
        style: series.style,
        color: entry.column.color ?? series.style?.color,
        yAxis: series.yAxis,
        visible: series.visible,
      );
      final fit = fitRegression(styled);
      out.add(SampledRegressionSeries(styled, fit.fitted, fit.samples));
    }
    return out;
  }

  List<SampledSeries> _sampleRegression(RegressionSeries series) {
    final fit = fitRegression(series);
    return [SampledRegressionSeries(series, fit.fitted, fit.samples)];
  }

  /// Applies a universal [PlotSeries.domainPredicate] to the discrete sampled
  /// types that do not filter during their own sampling. Curve and implicit
  /// lanes already honor the predicate with their sweep variable, so they are
  /// deliberately left untouched here. The predicate is evaluated with the
  /// sample's x bound to `x`.
  List<SampledSeries> _applyDomainPredicate(
    List<SampledSeries> samples,
    PlotSeries source,
    PlotParameters parameters,
  ) {
    final predicate = switch (source) {
      PointSeries(:final domainPredicate) => domainPredicate,
      DataSeries(:final domainPredicate) => domainPredicate,
      TextSeries(:final domainPredicate) => domainPredicate,
      _ => null,
    };
    if (predicate == null || samples.isEmpty) return samples;

    bool inside(double x) {
      final value = _parser.valueAt(predicate, x, parameters.values);
      return value.isFinite && value != 0;
    }

    final result = <SampledSeries>[];
    for (final sample in samples) {
      switch (sample) {
        case SampledPointSeries(:final x):
          if (inside(x)) result.add(sample);
        case SampledDataSeries(:final data):
          // A gap in place of a point, or the line would bridge it.
          final kept = [
            for (final point in data)
              inside(point.dx) ? point : Offset(point.dx, double.nan),
          ];
          if (kept.any((point) => point.isFinite)) {
            result.add(SampledDataSeries(source, kept));
          }
        case SampledTextSeries(:final x):
          if (inside(x)) result.add(sample);
        default:
          result.add(sample);
      }
    }
    return result;
  }

  // Keep nominal palette slots without evaluating hidden geometry. List
  // series have one slot per expression (and each configured table fit).
  List<SampledSeries> _hiddenSlots(PlotSeries series) {
    final count = switch (series) {
      FunctionSeries(:final expressions) => expressions.length,
      ParametricSeries(:final xExpressions) => xExpressions.length,
      PolarSeries(:final rExpressions) => math.max(
        1,
        rExpressions?.length ?? 0,
      ),
      TableSeries(:final columns) =>
        1 + columns.where((c) => c.regressionModel != null).length,
      _ => 1,
    };
    return List.filled(count, SampledHiddenSeries(series));
  }

  List<SampledSeries> _sampleSeries(
    PlotRenderContext ctx,
    PlotSeries series,
    PlotParameters parameters,
    void Function(PlotFrameDiagnostic?) onDiagnostic, {
    double stepScale = 1.0,
    bool buildPois = true,
  }) {
    if (SeriesRendererRegistry.rendererFor(series) == null) {
      final custom = _trySampleHostSeries(
        ctx,
        series,
        parameters,
        onDiagnostic,
        interactive: !buildPois,
      );
      if (custom != null) return [custom];
    }
    return switch (series) {
      FunctionSeries(:final expressions) when expressions.length > 1 => [
        for (int i = 0; i < expressions.length; i++)
          _sampleFunctionElement(
            ctx,
            series,
            expressions[i],
            i,
            parameters,
            onDiagnostic,
            stepScale: stepScale,
            buildPois: buildPois,
          ),
      ],
      FunctionSeries(:final expressions) => [
        _sampleFunctionElement(
          ctx,
          series,
          expressions.first,
          0,
          parameters,
          onDiagnostic,
          stepScale: stepScale,
          buildPois: buildPois,
        ),
      ],
      RegionBetweenSeries() => [
        _sampleRegionBetween(ctx, series, parameters, stepScale: stepScale),
      ],
      ParametricSeries s => _sampleParametricList(
        ctx,
        s,
        parameters,
        onDiagnostic,
        stepScale: stepScale,
      ),
      PolarSeries(:final rExpressions?) when rExpressions.isNotEmpty => [
        for (int i = 0; i < rExpressions.length; i++)
          _samplePolarElement(
            ctx,
            series,
            rExpressions[i],
            i,
            parameters,
            onDiagnostic,
            stepScale: stepScale,
            buildPois: buildPois,
          ),
      ],
      PolarSeries() => [_emptyPolar(series, ctx, parameters, onDiagnostic)],
      ImplicitSeries() => [
        CurveSampling.sampleImplicit(
          ctx,
          series,
          _parser,
          parameters,
          holder: _holder,
          stepScale: stepScale,
        ),
      ],
      ContourSeries() => [
        CurveSampling.sampleContour(
          ctx,
          series,
          _parser,
          parameters,
          holder: _holder,
          stepScale: stepScale,
        ),
      ],

      VectorFieldSeries() => _sampleVectorField(
        series,
        ctx,
        parameters,
        onDiagnostic,
      ),
      HeatmapSeries() => _sampleHeatmap(
        series,
        ctx,
        parameters,
        onDiagnostic,
        stepScale,
      ),
      BoxPlotSeries() => [SampledBoxPlotSeries(series, series.boxes)],
      BarChartSeries() => [SampledBarChartSeries(series, series.bars)],
      VectorSeries(:final vectors) => [
        SampledVectorSeries(series, [
          for (final v in vectors)
            SampledVector(
              _geoPoint(v.origin, parameters),
              Offset(
                _geoScalar(v.dx, parameters),
                _geoScalar(v.dy, parameters),
              ),
            ),
        ]),
      ],
      HistogramSeries() => [SampledHistogramSeries(series, series.bins)],
      FrequencyPolygonSeries() => [
        SampledFrequencyPolygonSeries(series, series.points),
      ],
      DotPlotSeries() => [SampledDotPlotSeries(series, series.dots)],
      RegressionSeries() => _sampleRegression(series),
      TableSeries() => _sampleTable(series, parameters),
      ComplexPointSeries() => _sampleComplex(series, parameters),
      SlopeFieldSeries() => _sampleSlopeField(
        series,
        ctx,
        parameters,
        onDiagnostic,
      ),

      ImageSeries(:final center) => () {
        final pt = _geoPoint(center, parameters);
        return [SampledImageSeries(series, center: pt, isDefined: pt.isFinite)];
      }(),

      NumberLineSeries(
        :final min,
        :final minInclusive,
        :final max,
        :final maxInclusive,
        :final yLevel,
      ) =>
        [
          SampledNumberLineSeries(
            series,
            min: min != null ? _geoEval(min, parameters) : null,
            minInclusive: minInclusive,
            max: max != null ? _geoEval(max, parameters) : null,
            maxInclusive: maxInclusive,
            yLevel: _parser.valueAt(yLevel, 0, parameters.values),
          ),
        ],

      PointSeries(:final position) => () {
        final pt = _geoPoint(position, parameters);
        return [SampledPointSeries(series, pt.dx, pt.dy)];
      }(),
      TextSeries(:final position) => () {
        final pt = _geoPoint(position, parameters);
        return [SampledTextSeries(series, x: pt.dx, y: pt.dy)];
      }(),
      DataSeries(:final data, :final transform) => [
        SampledDataSeries(series, transform.applyAll(data)),
      ],
      // Analytical geometry series carry their own coordinates — no
      // expression evaluation is needed, so sampling is a pass-through
      // exactly like DataSeries.
      SegmentSeries(:final start, :final end) => [
        SampledSegmentSeries(
          series,
          _geoPoint(start, parameters),
          _geoPoint(end, parameters),
        ),
      ],
      LineSeries(:final point1, :final point2) => [
        SampledLineSeries(
          series,
          _geoPoint(point1, parameters),
          _geoPoint(point2, parameters),
        ),
      ],
      RaySeries(:final origin, :final through) => () {
        final start = _geoPoint(origin, parameters);
        return [
          SampledRaySeries(
            series,
            start,
            _geoPoint(through, parameters) - start,
          ),
        ];
      }(),
      CircleSeries(:final center, :final radius) => [
        SampledCircleSeries(
          series,
          _geoPoint(center, parameters),
          _geoScalar(radius, parameters),
        ),
      ],
      EllipseSeries(
        :final center,
        :final radiusX,
        :final radiusY,
        :final rotation,
      ) =>
        [
          SampledEllipseSeries(
            series,
            _geoPoint(center, parameters),
            _geoScalar(radiusX, parameters),
            _geoScalar(radiusY, parameters),
            rotation: _geoScalar(rotation, parameters),
          ),
        ],
      ConicSeries(:final a, :final b, :final c, :final d, :final e, :final f) =>
        [
          SampledConicSeries(
            series,
            PlotConic(
              a: _geoScalar(a, parameters),
              b: _geoScalar(b, parameters),
              c: _geoScalar(c, parameters),
              d: _geoScalar(d, parameters),
              e: _geoScalar(e, parameters),
              f: _geoScalar(f, parameters),
            ),
          ),
        ],
      RectangleSeries(
        :final center,
        :final width,
        :final height,
        :final rotation,
      ) =>
        [
          SampledRectangleSeries(
            series,
            _geoPoint(center, parameters),
            _geoScalar(width, parameters),
            _geoScalar(height, parameters),
            rotation: _geoScalar(rotation, parameters),
          ),
        ],
      ArcSeries(
        :final center,
        :final radius,
        :final startAngle,
        :final endAngle,
      ) =>
        [
          SampledArcSeries(
            series,
            _geoPoint(center, parameters),
            _geoScalar(radius, parameters),
            _geoScalar(startAngle, parameters),
            _geoScalar(endAngle, parameters),
          ),
        ],
      PolygonSeries(:final vertices) => [
        SampledPolygonSeries(series, [
          for (final v in vertices) _geoPoint(v, parameters),
        ]),
      ],
      BezierSeries(:final points, :final degree) => [
        SampledBezierSeries(series, [
          for (final p in points) _geoPoint(p, parameters),
        ], degree),
      ],
      AngleSeries(:final point1, :final vertex, :final point2, :final radius) =>
        [
          SampledAngleSeries(
            series,
            _geoPoint(point1, parameters),
            _geoPoint(vertex, parameters),
            _geoPoint(point2, parameters),
            _geoScalar(radius, parameters),
          ),
        ],
      // Host-defined series are passed through unrendered; their sampler or
      // renderer (registered via SeriesRendererRegistry) owns their behavior.
      _ => [SampledRawSeries(series)],
    };
  }

  /// A geometry point resolved against [parameters]; a fixed coordinate is
  /// used as is, an expression is evaluated (`x` is unused, so 0). Non-numeric
  /// results stay `NaN`: the figure is then undefined and draws nothing.
  Offset _geoPoint(PlotPoint point, PlotParameters parameters) =>
      point.resolve((expression) => _geoEval(expression, parameters));

  /// A geometry scalar (radius, angle) resolved against [parameters].
  double _geoScalar(String expression, PlotParameters parameters) =>
      PlotPoint.resolveScalar(
        expression,
        (expression) => _geoEval(expression, parameters),
      );

  double _geoEval(String expression, PlotParameters parameters) =>
      _parser.valueAt(expression, 0, parameters.values);

  /// A series type the sampler has no built-in handling for: ask its renderer
  /// (see `SeriesRenderer.sample`), falling back to a plain wrapper.
  SampledSeries? _trySampleHostSeries(
    PlotRenderContext ctx,
    PlotSeries series,
    PlotParameters parameters,
    void Function(PlotFrameDiagnostic?) onDiagnostic, {
    required bool interactive,
  }) {
    final renderer = ctx.config.renderers.rendererFor(series);
    if (renderer == null) return null;
    try {
      return renderer.sample(
        series,
        SeriesSampleContext(
          render: ctx,
          parameters: parameters,
          parser: _parser,
          interactive: interactive,
        ),
      );
    } catch (error) {
      onDiagnostic(
        PlotFrameDiagnostic(
          cause: PlotFrameFailureCause.engineFault,
          message: '${series.runtimeType} sample() threw: $error',
        ),
      );
      return SampledRawSeries(series);
    }
  }
}
