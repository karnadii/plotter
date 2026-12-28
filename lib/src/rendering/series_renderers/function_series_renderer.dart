import 'package:material_ui/material_ui.dart';

import '../../series/plot_series.dart';
import '../../core/constants.dart';
import '../../core/enums.dart';
import '../../frame/plot_frame.dart';
import '../../frame/sampled_curve.dart';
import '../interfaces/series_renderer.dart';
import '../drawing/curve_path_cache.dart';
import '../painters/poi_visibility.dart';
import '../drawing/path_utils.dart';
import '../plot_render_context.dart';
import '../drawing/series_render_helpers.dart';

/// Renders a sampled [FunctionSeries] by stroking its curve data.
class FunctionSeriesRenderer extends SeriesRenderer {
  // Cached Paint objects — safe to mutate because renderers are singletons
  // and Flutter's render pipeline is single-threaded and synchronous.
  final _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final _fillPaint = Paint()..style = PaintingStyle.fill;
  final _interestPaint = Paint()
    ..style = PaintingStyle.fill
    ..color = Colors.grey.withAlpha(153);

  @override
  void render(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledSeries sampled,
    Color color,
  ) {
    if (sampled is! SampledCurveSeries) {
      assert(
        false,
        'FunctionSeriesRenderer received non-SampledCurveSeries: $sampled',
      );
      return;
    }
    final series = sampled.source as FunctionSeries;
    final style = series.style;
    final opacity = style?.opacity ?? 1.0;
    final lineWidth = style?.lineWidth ?? ctx.config.theme.lineWidth;
    final dashPattern = style?.dashPattern;

    _paint
      ..strokeWidth = lineWidth
      ..color = PlotConstants.applyOpacity(color, opacity);

    final sampler = sampled.curve;

    if (series.areaFill != null) {
      _drawAreaFill(canvas, ctx, sampler, series, color, opacity);
    }

    if (dashPattern != null && dashPattern.isNotEmpty) {
      drawDashes(
        canvas,
        cachedCurvePath(
          sampler,
          ctx,
          series.yAxis,
          dashPattern: dashPattern,
          phase: sampler.dashPhaseForX(ctx, series.yAxis, 0),
        ),
        _paint,
      );
    } else {
      canvas.drawPath(cachedCurvePath(sampler, ctx, series.yAxis), _paint);
    }

    if (ctx.config.interaction.enableSnapToCurve &&
        isPoiVisible(
          series,
          ctx.config.interaction.poiVisibility,
          ctx.config.selectedSeries,
        )) {
      for (final point in sampler.pois) {
        if (!point.valid) continue;
        final cx = ctx.mapX(point.x);
        final cy = ctx.mapYForAxis(point.y, series.yAxis);
        canvas.drawCircle(Offset(cx, cy), 4.0, _interestPaint);
      }
    }
  }

  void _drawAreaFill(
    Canvas canvas,
    PlotRenderContext ctx,
    SampledCurve sampler,
    FunctionSeries series,
    Color seriesColor,
    double opacity,
  ) {
    final fill = series.areaFill!;
    // Apply the series opacity and the configured fillOpacity to
    // whichever color was chosen — a custom fillColor must honor both.
    // With the default fill, seriesColor already carries the selection
    // dimming baked in by the painter.
    final fillColor = PlotConstants.applyOpacity(
      fill.fillColor ?? seriesColor,
      fill.fillOpacity * opacity,
    );

    final baselineY = ctx.mapYForAxis(fill.baseline, series.yAxis);
    final path = cachedAreaFillPath(sampler, ctx, series.yAxis, baselineY);

    _fillPaint.color = fillColor;
    canvas.drawPath(path, _fillPaint);
  }

  @override
  SnapResult? snapTo(
    Offset canvasPosition,
    PlotRenderContext ctx,
    SampledSeries sampled,
  ) {
    if (sampled is! SampledCurveSeries) return null;
    final series = sampled.source as FunctionSeries;
    return snapSampledCurve(
      canvasPosition: canvasPosition,
      curve: sampled.curve,
      ctx: ctx,
      series: series,
      yAxis: series.yAxis,
    );
  }
}

/// Weakly-keyed cache for area-fill paths, mirroring [cachedCurvePath].
/// The fill path is rebuilt only when the projection (context, axis,
/// baseline) changes for a given [SampledCurve] identity — not on every
/// paint of an otherwise unchanged curve.
final Expando<_AreaFillPathEntry> _areaFillPathCache =
    Expando<_AreaFillPathEntry>();

/// Returns the projected area-fill [Path] for [curve], reusing the
/// previous equivalent projection when available. Renderer-owned: do
/// not mutate the returned path.
Path cachedAreaFillPath(
  SampledCurve curve,
  PlotRenderContext context,
  YAxisSide yAxis,
  double baselineY,
) {
  final cached = _areaFillPathCache[curve];
  if (cached != null && cached.matches(context, yAxis, baselineY)) {
    return cached.path;
  }
  final path = curve.buildAreaFillPath(context, yAxis, baselineY);
  _areaFillPathCache[curve] = _AreaFillPathEntry(
    context: context,
    yAxis: yAxis,
    baselineY: baselineY,
    path: path,
  );
  return path;
}

final class _AreaFillPathEntry {
  _AreaFillPathEntry({
    required this.context,
    required this.yAxis,
    required this.baselineY,
    required this.path,
  });

  final PlotRenderContext context;
  final YAxisSide yAxis;
  final double baselineY;
  final Path path;

  bool matches(
    PlotRenderContext nextContext,
    YAxisSide nextYAxis,
    double nextBaselineY,
  ) =>
      context == nextContext &&
      yAxis == nextYAxis &&
      (baselineY - nextBaselineY).abs() < 1e-9;
}
