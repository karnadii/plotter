import 'dart:math' as math;
import 'dart:ui';

import '../../config/scale_spec.dart';
import '../../config/viewport_spec.dart';
import '../../core/enums.dart';
import '../../frame/plot_frame.dart';
import '../../series/plot_series.dart';
import 'aspect_policy.dart';
import 'curve_range.dart';
import 'fit_box.dart';
import 'series_bounds.dart';

/// A curve that runs along the x axis, for [fitViewport].
final class FitCurve {
  /// Creates a curve that is evaluated by [valuesAt].
  FitCurve(this.valuesAt, {this.from, this.to, this.onRightAxis = false})
    : points = const [];

  /// Creates a curve of which only [points] are known.
  FitCurve.sampled(this.points, {this.onRightAxis = false})
    : valuesAt = null,
      from = null,
      to = null;

  /// The values at some x, or null for a sampled curve.
  final List<double> Function(List<double> xs)? valuesAt;

  /// The points of a sampled curve.
  final List<Offset> points;

  /// Where the curve starts, or null when it has no end on the left.
  final double? from;

  /// Where the curve stops, or null when it has no end on the right.
  final double? to;

  /// Whether the right axis measures it.
  final bool onRightAxis;
}

/// A series with a place of its own, and points that together hold it. It has
/// none when it fills whatever view it gets.
typedef FitShape = ({PlotSeries source, Iterable<Offset> points});

/// How much room is left around the content, as a share of its size.
const double _room = 0.1;

/// Fills in the bounds that [viewport] leaves out, so that the view shows the
/// series well.
///
/// * [shapes], such as data and circles, are shown whole.
/// * [curves] follow along the x axis. On their own they get the usual view
///   around the origin, with equal units on both axes, as long as they are
///   seen well there. Otherwise the y axis follows their values.
/// * [window] is the view where nothing says which one to take.
///
/// Null when [shapes] and [curves] are empty.
ViewportSpec? fitViewport({
  required List<FitShape> shapes,
  required List<FitCurve> curves,
  required ViewportSpec viewport,
  required ViewportSpec window,
  ScaleSpec scale = const ScaleSpec(),
}) {
  if (shapes.isEmpty && curves.isEmpty) return null;
  final isLogX = scale.xScale == ScaleType.logarithmic;
  final isLogY = scale.yScale == ScaleType.logarithmic;
  final x = FitSpan(isLog: isLogX);
  final y = FitSpan(isLog: isLogY);
  for (final shape in shapes) {
    for (final point in shape.points) {
      x.add(point.dx);
      if (shape.source.yAxis == YAxisSide.left) y.add(point.dy);
    }
  }

  final sources = [for (final shape in shapes) shape.source];
  final hasChart = sources.any(isChart) && !x.isEmpty;
  final keepsShape = sources.any(hasShape);
  final hasOpenCurve = curves.any((c) => c.from == null || c.to == null);
  final fills = hasOpenCurve || sources.any(fillsView);

  // The x axis. Functions are shown from end to end, and shapes that reach
  // further with some room next to them.
  final ends = FitSpan(isLog: isLogX);
  for (final curve in curves) {
    if (curve.from case final from?) ends.add(from);
    if (curve.to case final to?) ends.add(to);
  }
  final windowX = _windowSpan(window.xMin, window.xMax, isLog: isLogX);
  // `hasChart` is false for a chart without a single x.
  if (!hasChart && (fills || x.joined(ends).isFlat)) {
    ends.addSpan(windowX);
  }
  final all = x.joined(ends);
  final shownX = _merge(
    all.padded(
      hasChart || all.startsBefore(ends) ? _room : 0,
      hasChart || all.endsAfter(ends) ? _room : 0,
    ),
    viewport.fitsXMin ? null : viewport.xMin,
    viewport.fitsXMax ? null : viewport.xMax,
  );

  // The y axis.
  final values = FitSpan(isLog: isLogY);
  var usesOriginView = false;
  final left = [
    for (final c in curves)
      if (!c.onRightAxis) c,
  ];
  if (left.isNotEmpty) {
    final samples = [
      for (final c in left) _samplesOf(c, shownX.min, shownX.max, isLogX),
    ];
    final half = (shownX.max - shownX.min) / 2;
    usesOriginView =
        !isLogX &&
        !isLogY &&
        !hasChart &&
        viewport.lockAspectRatio != false &&
        (keepsShape ||
            (viewport.fitsX &&
                _areSeenAround0([for (final s in samples) s.ys], half)));
    if (usesOriginView) {
      var reach = 0.0;
      for (final s in samples) {
        for (final v in s.ys) {
          if (v.abs() <= half) reach = math.max(reach, v.abs());
        }
      }
      reach = math.max(reach, half / 5);
      values
        ..add(-reach)
        ..add(reach);
    } else {
      for (final (i, s) in samples.indexed) {
        addCurveRange(values, s.xs, s.ys, refine: left[i].valuesAt);
      }
      // The axis is worth seeing when it is close by.
      final range = values.isEmpty ? null : values.range;
      if (!isLogY && range != null) {
        if (range.min > 0 && range.min < range.max / 4) values.add(0);
        if (range.max < 0 && range.max > range.min / 4) values.add(0);
      }
      if (hasChart) values.limitTo(y);
    }
  }
  if (!values.isEmpty) y.addSpan(values);
  final fillsBoth = sources.any((s) => fillsView(s) && s is! FunctionSeries);
  if (y.isEmpty || (!hasChart && fillsBoth)) {
    y.addSpan(_windowSpan(window.yMin, window.yMax, isLog: isLogY));
  }
  final shownY = _merge(
    y.padded(_room, _room),
    viewport.fitsYMin ? null : viewport.yMin,
    viewport.fitsYMax ? null : viewport.yMax,
  );

  return ViewportSpec(
    xMin: shownX.min,
    xMax: shownX.max,
    yMin: shownY.min,
    yMax: shownY.max,
    lockAspectRatio:
        viewport.lockAspectRatio ??
        (keepsShape || !hasChart && (left.isEmpty || usesOriginView)),
  );
}

/// The part of an axis from [min] to [max]. A log axis has no place for the
/// usual -10 to 10 and shows 0.1 to 100 then.
FitSpan _windowSpan(double min, double max, {required bool isLog}) =>
    isLog && min <= 0
    ? (FitSpan(isLog: true)
        ..add(0.1)
        ..add(math.max(max, 100)))
    : (FitSpan(isLog: isLog)
        ..add(min)
        ..add(max));

/// [fitted] with the bounds that were given in its place. A fitted bound on the
/// wrong side of a given one moves away from it.
({double min, double max}) _merge(
  ({double min, double max}) fitted,
  double? min,
  double? max,
) {
  final low = min ?? fitted.min;
  final high = max ?? fitted.max;
  if (low < high) return (min: low, max: high);
  final length = math.max(fitted.max - fitted.min, low.abs() * 1e-6);
  return min != null
      ? (min: min, max: min + length)
      : (min: high - length, max: high);
}

({List<double> xs, List<double> ys}) _samplesOf(
  FitCurve curve,
  double min,
  double max,
  bool isLogX,
) {
  final valuesAt = curve.valuesAt;
  if (valuesAt == null) {
    final shown = curve.points.where((p) => p.dx >= min && p.dx <= max);
    return (
      xs: [for (final p in shown) p.dx],
      ys: [for (final p in shown) p.dy],
    );
  }
  final axis = FitSpan(isLog: isLogX)
    ..add(math.max(min, curve.from ?? min))
    ..add(math.min(max, curve.to ?? max));
  final range = axis.isEmpty ? (min: min, max: max) : axis.range;
  final from = axis.position(range.min);
  final to = axis.position(range.max);
  const count = 200;
  final xs = [
    for (var i = 0; i <= count; i++)
      axis.valueAt(from + (to - from) * i / count),
  ];
  return (xs: xs, ys: valuesAt(xs));
}

/// Whether the curves with these [values] fill a good part of the view from
/// -[half] to [half], and none of them is out of sight.
bool _areSeenAround0(List<List<double>> values, double half) {
  var tallest = 0.0;
  var hasSlope = false;
  for (final ys in values) {
    final finite = ys.where((y) => y.isFinite);
    if (finite.isEmpty) continue;
    final seen = finite.where((y) => y.abs() <= half);
    if (seen.length < 0.15 * finite.length) return false;
    final height = seen.reduce(math.max) - seen.reduce(math.min);
    tallest = math.max(tallest, height);
    if (height > 0) hasSlope = true;
  }
  // A constant is a line, wherever it is.
  return !hasSlope || tallest >= 0.05 * 2 * half;
}

/// [fitViewport] for a [frame] whose formulas are not known, because an engine
/// of the host's own made it.
ViewportSpec? fitFrame(
  PlotFrame frame, {
  required ViewportSpec viewport,
  required ViewportSpec window,
  ScaleSpec scale = const ScaleSpec(),
}) {
  final shapes = <FitShape>[];
  final curves = <FitCurve>[];
  final center = Offset(
    (window.xMin + window.xMax) / 2,
    (window.yMin + window.yMax) / 2,
  );
  for (final sampled in frame.series) {
    final source = sampled.source;
    if (!source.visible) continue;
    final onRightAxis = source.yAxis == YAxisSide.right;
    if (sampled is SampledCurveSeries && source is FunctionSeries) {
      curves.add(
        FitCurve.sampled([...boundsOf(sampled)], onRightAxis: onRightAxis),
      );
    } else if (sampled is SampledRegionBetweenSeries) {
      for (final isUpper in const [true, false]) {
        curves.add(
          FitCurve.sampled([
            for (final s in sampled.samples)
              Offset(s.x, isUpper ? s.upper : s.lower),
          ], onRightAxis: onRightAxis),
        );
      }
    } else {
      shapes.add((source: source, points: boundsOf(sampled, center: center)));
    }
  }
  return fitViewport(
    shapes: shapes,
    curves: curves,
    viewport: viewport,
    window: window,
    scale: scale,
  );
}
