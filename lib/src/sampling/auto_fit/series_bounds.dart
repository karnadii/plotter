import 'dart:math' as math;
import 'dart:ui';

import '../../core/math/bezier_kernel.dart';
import '../../core/math/conic_kernel.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';

/// Points that together hold everything [sampled] draws.
///
/// Empty when it draws nothing, or fills whatever view it gets, as a heatmap
/// does. An endless line is shown where it comes next to [center].
Iterable<Offset> boundsOf(
  SampledSeries sampled, {
  Offset center = Offset.zero,
}) {
  if (!sampled.isDefined) return const [];
  final source = sampled.source;
  return switch (sampled) {
    _ when source is PolarSeries && source.points != null => [
      for (final p in source.points!) Offset.fromDirection(p.x, p.y),
    ],
    SampledCurveSeries(:final curve) => [
      for (final p in curve.points)
        if (p.valid) Offset(p.x, p.y),
    ],
    SampledPointSeries(:final x, :final y) ||
    SampledTextSeries(:final x, :final y) => [Offset(x, y)],
    SampledDataSeries(:final data) => [
      for (final point in data)
        if (point.isFinite) point,
    ],
    SampledSegmentSeries(:final start, :final end) => [start, end],
    SampledLineSeries(:final point1, :final point2) => _lineNear(
      center,
      point1,
      point2 - point1,
    ),
    SampledRaySeries(:final origin, :final direction) => _lineNear(
      center,
      origin,
      direction,
      isRay: true,
    ),
    SampledCircleSeries(:final center, :final radius) => _box(
      center,
      radius,
      radius,
    ),
    SampledEllipseSeries s => _box(
      s.center,
      Offset(
        s.radiusX * math.cos(s.rotation),
        s.radiusY * math.sin(s.rotation),
      ).distance,
      Offset(
        s.radiusX * math.sin(s.rotation),
        s.radiusY * math.cos(s.rotation),
      ).distance,
    ),
    SampledRectangleSeries(:final corners) => corners,
    // A branch without a bend is a line.
    SampledConicSeries(:final conic) => [
      for (final branch in conicBranches(conic))
        if (branch.extent.length == 1)
          ..._lineNear(center, branch.at(0), branch.at(1) - branch.at(0))
        else
          for (final t in branch.extent) branch.at(t),
    ],
    SampledImageSeries(:final center) when source is ImageSeries => _box(
      center,
      source.width / 2,
      source.height / 2,
    ),
    SampledArcSeries s => [
      if (source is ArcSeries && source.filled) s.center,
      ..._arc(s.center, s.radius, s.startAngle, s.endAngle),
    ],
    SampledAngleSeries s => _angle(s),
    SampledPolygonSeries(:final vertices) => vertices,
    SampledBezierSeries(:final points, :final degree) => [
      for (var i = 0; i < points.length - 1; i += degree) ...[
        points[i],
        for (final t in bezierTurns(points, i, degree))
          bezierPoint(points, i, degree, t),
      ],
      points.last,
    ],
    SampledNumberLineSeries(:final min, :final max, :final yLevel) => [
      for (final dy in const [-1.0, 1.0])
        ...switch ((min, max)) {
          (null, null) => [Offset(center.dx, yLevel + dy)],
          (final from?, null) => _lineNear(
            Offset(center.dx, yLevel + dy),
            Offset(from, yLevel + dy),
            const Offset(1, 0),
            isRay: true,
          ),
          (null, final to?) => _lineNear(
            Offset(center.dx, yLevel + dy),
            Offset(to, yLevel + dy),
            const Offset(-1, 0),
            isRay: true,
          ),
          (final from?, final to?) => [
            Offset(from, yLevel + dy),
            Offset(to, yLevel + dy),
          ],
        },
    ],
    SampledComplexPointSeries(:final points) => points,
    SampledVectorSeries(:final vectors) => [
      for (final v in vectors)
        if (v.isDefined) ...[v.origin, v.tip],
    ],
    SampledTableSeries(:final columns) => [
      for (final column in columns)
        for (final (row, value) in column.values.indexed)
          Offset(row.toDouble(), value),
    ],
    SampledRegressionSeries(:final fitted, :final samples) => [
      ...fitted,
      for (final s in samples) Offset(s.x, s.observed),
    ],
    SampledBarChartSeries(:final bars) => _upright(
      source is! BarChartSeries || source.vertical,
      [
        for (final bar in bars)
          for (final side in const [-0.5, 0.5]) ...[
            Offset(bar.position + side * _barWidth(source), 0),
            Offset(bar.position + side * _barWidth(source), bar.length),
          ],
      ],
    ),
    SampledHistogramSeries(:final bins) => _upright(
      source is! HistogramSeries || source.vertical,
      [
        for (final bin in bins) ...[
          Offset(bin.min, 0),
          Offset(bin.max, bin.height),
        ],
      ],
    ),
    SampledBoxPlotSeries(:final boxes) => _upright(
      source is! BoxPlotSeries || source.vertical,
      [
        for (final box in boxes)
          for (final side in const [-0.5, 0.5])
            for (final value in [box.min, box.max, ...box.outliers])
              Offset(box.position + side * _barWidth(source), value),
      ],
    ),
    SampledFrequencyPolygonSeries(:final points) => [
      for (final p in points) Offset(p.x, p.y),
      if (source is FrequencyPolygonSeries && source.closeAtBaseline)
        for (final p in points) Offset(p.x, source.baseline),
    ],
    SampledDotPlotSeries(:final dots) => [
      for (final dot in dots)
        Offset(
          dot.value,
          dot.stack * (source is DotPlotSeries ? source.stackSpacing : 1),
        ),
    ],
    // A type of the host's own says where it is.
    _ => [
      if (sampled.xExtent case final x?) ...[
        Offset(x.min, double.nan),
        Offset(x.max, double.nan),
      ],
      if (sampled.yExtent case final y?) ...[
        Offset(double.nan, y.min),
        Offset(double.nan, y.max),
      ],
    ],
  };
}

/// The part of the line through [start] along [direction] that a view around
/// [target] has to reach: the point next to it, and a little on both sides, so
/// that a line far away does not only touch a corner.
List<Offset> _lineNear(
  Offset target,
  Offset start,
  Offset direction, {
  bool isRay = false,
}) {
  final way = target - start;
  final length = direction.distance;
  var along =
      (way.dx * direction.dx + way.dy * direction.dy) / (length * length);
  if (isRay) along = math.max(0, along);
  final next = start + direction * along;
  final part = direction * ((next - target).distance / length / 4);
  return [if (!isRay || along > 0) next - part else next, next + part];
}

double _barWidth(PlotSeries source) => switch (source) {
  BarChartSeries(:final barWidth) => barWidth,
  BoxPlotSeries(:final boxWidth) => boxWidth,
  _ => 1,
};

/// Swaps the axes of [points] when the chart lies on its side.
Iterable<Offset> _upright(bool vertical, List<Offset> points) =>
    vertical ? points : points.map((p) => Offset(p.dy, p.dx));

List<Offset> _box(Offset center, double x, double y) => [
  center + Offset(x, y),
  center - Offset(x, y),
];

List<Offset> _arc(Offset center, double radius, double from, double to) => [
  for (var i = 0; i <= 32; i++)
    center + Offset.fromDirection(from + (to - from) * i / 32, radius),
];

List<Offset> _angle(SampledAngleSeries s) {
  final from = (s.point1 - s.vertex).direction;
  var sweep = (s.point2 - s.vertex).direction - from;
  if (sweep > math.pi) sweep -= 2 * math.pi;
  if (sweep < -math.pi) sweep += 2 * math.pi;
  return [
    s.point1,
    s.vertex,
    s.point2,
    ..._arc(s.vertex, s.radius, from, from + sweep),
  ];
}
