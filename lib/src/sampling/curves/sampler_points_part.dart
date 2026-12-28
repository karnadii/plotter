// Turns the samples of a function into a drawable curve with its points of
// interest. Part of the `curve_sampler.dart` library.
part of 'curve_sampler.dart';

/// Drives a [CurveBreakSearch] with a synchronous evaluator.
CurvePieces _findPieces(
  List<SampledPoint> points,
  double Function(double y) mapY,
  List<double> Function(List<double> xs) evaluate,
) {
  final search = CurveBreakSearch(_samplesOf(points), mapY: mapY);
  while (search.pending.isNotEmpty) {
    search.supply(evaluate(search.pending));
  }
  return search.finish();
}

/// Drives a [CurveBreakSearch] with an asynchronous evaluator.
Future<CurvePieces> _findPiecesAsync(
  List<SampledPoint> points,
  double Function(double y) mapY,
  Future<List<double>> Function(List<double> xs) evaluate,
) async {
  final search = CurveBreakSearch(_samplesOf(points), mapY: mapY);
  while (search.pending.isNotEmpty) {
    search.supply(await evaluate(search.pending));
  }
  return search.finish();
}

/// Samples at [xs]; a NaN in [ys] makes a sample invalid.
List<SampledPoint> _pointsAt(List<double> xs, List<double> ys) => [
  for (final (i, x) in xs.indexed)
    SampledPoint(x: x, y: ys[i], valid: ys[i].isFinite),
];

/// Replaces every value that cannot be drawn by NaN.
///
/// That is a value outside the domain given by [allowed], one with no place on
/// a logarithmic axis, or one that is missing from a short answer.
List<double> _drawableValues(
  List<double> xs,
  List<double> ys,
  List<double>? allowed, {
  required bool logX,
  required bool logY,
}) => [
  for (final (i, x) in xs.indexed)
    if (i < ys.length &&
        (allowed == null ||
            i < allowed.length && allowed[i].isFinite && allowed[i] != 0))
      _representableOr(ys[i], x, logX: logX, logY: logY)
    else
      double.nan,
];

/// Middles between neighbouring valid points, with the index of the left one.
List<({int index, double x})> _middlesOf(
  List<SampledPoint> points, {
  required bool logX,
}) => [
  for (var i = 0; i < points.length - 1; i++)
    if (points[i].valid && points[i + 1].valid)
      (
        index: i,
        x: logX
            ? geometricLerp(points[i].x, points[i + 1].x, 0.5)
            : (points[i].x + points[i + 1].x) / 2,
      ),
];

/// Adds those [middles] to [points] at which the curve visibly leaves the
/// straight line between its neighbours.
List<SampledPoint> _withMiddles(
  PlotRenderContext ctx,
  YAxisSide yAxis,
  List<SampledPoint> points,
  List<({int index, double x})> middles,
  List<double> ys,
) {
  final kept = <int, SampledPoint>{};
  for (final (k, (:index, :x)) in middles.indexed) {
    final y = ys[k];
    if (!y.isFinite) continue;
    final left = points[index];
    final right = points[index + 1];
    final distance = sample_math.chordDeviation(
      ctx.mapX(left.x),
      ctx.mapYForAxis(left.y, yAxis),
      ctx.mapX(right.x),
      ctx.mapYForAxis(right.y, yAxis),
      ctx.mapX(x),
      ctx.mapYForAxis(y, yAxis),
    );
    if (distance > 0.5 ||
        sample_math.hasSlopeMismatch(left.y, y, right.y, x - left.x)) {
      kept[index] = SampledPoint(x: x, y: y, valid: true);
    }
  }
  return [
    for (final (i, point) in points.indexed) ...[point, ?kept[i]],
  ];
}

List<CurveSample> _samplesOf(List<SampledPoint> points) => [
  for (final p in points) (x: p.x, y: p.valid ? p.y : double.nan),
];

/// Builds the curve of [series] from its connected [pieces].
///
/// A piece that leaves the window far behind is cut off there: the canvas
/// cannot place the huge values next to a pole. The cut runs along the line
/// between two samples, so a steep line still crosses the window in the right
/// place.
SampledCurve _buildFunctionCurve({
  required PlotRenderContext ctx,
  required FunctionSeries series,
  required CurvePieces pieces,
  bool buildPois = true,
}) {
  final range = ctx.yRangeFor(series.yAxis);
  final margin = 4 * range.range;
  final log = ctx.config.scale.yScale == ScaleType.logarithmic;
  // On a log axis the same margin is four times the visible decades.
  final reach = log ? math.pow(range.max / range.min, 4).toDouble() : 0.0;
  final low = log ? range.min / reach : range.min - margin;
  final high = log ? range.max * reach : range.max + margin;

  final points = <SampledPoint>[];
  final segmentStarts = <int>[];
  final pois = <SampledPoint>[];
  for (final piece in pieces.pieces) {
    _clipToBand(
      piece,
      low,
      high,
      log: log,
      startRun: () => segmentStarts.add(points.length),
      add: (x, y) => points.add(SampledPoint(x: x, y: y, valid: true)),
    );
    if (buildPois) _addPois(piece, low, high, pois);
  }
  if (buildPois) {
    for (final x in pieces.poles) {
      pois.add(
        SampledPoint(x: x, y: high, valid: true, poiKind: PoiKind.asymptote),
      );
    }
  }
  return SampledCurve(points, segmentStarts, pois: pois);
}

void _clipToBand(
  List<CurveSample> piece,
  double low,
  double high, {
  required bool log,
  required void Function() startRun,
  required void Function(double x, double y) add,
}) {
  double level(double y) => log ? math.log(y) : y;
  CurveSample cut(CurveSample a, CurveSample b, double y) {
    // Halving first keeps the difference of two huge values finite.
    final from = level(a.y) / 2;
    final t = (level(y) / 2 - from) / (level(b.y) / 2 - from);
    return (x: a.x + t.clamp(0.0, 1.0) * (b.x - a.x), y: y);
  }

  int side(double y) => y < low
      ? -1
      : y > high
      ? 1
      : 0;
  if (piece.length == 1) {
    if (side(piece.first.y) == 0) {
      startRun();
      add(piece.first.x, piece.first.y);
    }
    return;
  }
  var connected = false;
  for (var i = 1; i < piece.length; i++) {
    final a = piece[i - 1];
    final b = piece[i];
    final sideA = side(a.y);
    final sideB = side(b.y);
    if (sideA != 0 && sideA == sideB) {
      connected = false;
      continue;
    }
    if (!connected) {
      startRun();
      final start = sideA == 0 ? a : cut(a, b, sideA < 0 ? low : high);
      add(start.x, start.y);
    }
    final end = sideB == 0 ? b : cut(a, b, sideB < 0 ? low : high);
    add(end.x, end.y);
    connected = sideB == 0;
  }
}

/// Finds roots, the y-intercept, extrema and inflections of one connected
/// [piece] and adds those between [low] and [high] to [pois].
void _addPois(
  List<CurveSample> piece,
  double low,
  double high,
  List<SampledPoint> pois,
) {
  // What is left of a zero after rounding should read as zero.
  final xNoise = 1e-12 * (piece.last.x - piece.first.x);
  final yNoise = 1e-12 * (high - low);
  void add(PoiKind kind, double x, double y) {
    if (y < low || y > high) return;
    pois.add(
      SampledPoint(
        x: x.abs() < xNoise ? 0 : x,
        y: y.abs() < yNoise ? 0 : y,
        valid: true,
        poiKind: kind,
      ),
    );
  }

  // The last slope that was not flat, and where a flat stretch began.
  double? trend;
  CurveSample? plateau;
  for (var i = 0; i < piece.length; i++) {
    final b = piece[i];
    if (i == 0) {
      if (b.y == 0 && piece.length > 1 && piece[1].y != 0) {
        add(PoiKind.root, b.x, 0);
      }
      if (b.x == 0) add(PoiKind.yIntercept, 0, b.y);
      continue;
    }
    final a = piece[i - 1];
    if (a.y != 0 && (b.y == 0 || (a.y < 0) != (b.y < 0))) {
      final x = b.y == 0 ? b.x : b.x - b.y * (b.x - a.x) / (b.y - a.y);
      add(PoiKind.root, x, 0);
    }
    if (a.x < 0 && b.x >= 0) {
      final y = b.x == 0 ? b.y : b.y - b.x * (b.y - a.y) / (b.x - a.x);
      add(PoiKind.yIntercept, 0, y);
    }

    final rise = _riseBetween(a, b);
    if (rise == 0) {
      plateau ??= a;
      continue;
    }
    if (trend != null && (trend < 0) != (rise < 0)) {
      final kind = rise > 0 ? PoiKind.minimum : PoiKind.maximum;
      if (plateau != null) {
        add(kind, (plateau.x + a.x) / 2, plateau.y);
      } else {
        final before = piece[i - 2];
        final vertex = poi_kernel.parabolicVertex(
          before.x,
          before.y,
          a.x,
          a.y,
          b.x,
          b.y,
        );
        add(kind, vertex.x, vertex.y);
      }
    }
    trend = rise;
    plateau = null;
  }
  _addInflections(piece, add);
}

/// Difference between two neighbouring values, or zero when it is no more than
/// rounding: `sin(x)^2 + cos(x)^2` is a constant and has no extrema.
double _riseBetween(CurveSample a, CurveSample b) {
  final rise = b.y - a.y;
  return rise.abs() <= 1e-14 * math.max(a.y.abs(), b.y.abs()) ? 0 : rise;
}

/// Adds the places where the curvature of [piece] changes its sign.
void _addInflections(
  List<CurveSample> piece,
  void Function(PoiKind kind, double x, double y) add,
) {
  CurveSample? lastBend;
  for (var i = 1; i < piece.length - 1; i++) {
    final a = piece[i - 1];
    final b = piece[i];
    final c = piece[i + 1];
    final before = _riseBetween(a, b) / (b.x - a.x);
    final after = _riseBetween(b, c) / (c.x - b.x);
    final change = after - before;
    if (!change.isFinite) continue;
    // Below this, the slope only changes by the rounding of its two values.
    final noise =
        1e-13 *
        (a.y.abs() + 2 * b.y.abs() + c.y.abs()) /
        math.min(b.x - a.x, c.x - b.x);
    final bend = change.abs() <= noise + 1e-9 * (before.abs() + after.abs())
        ? 0.0
        : change / (c.x - a.x);
    if (bend == 0) continue;
    final last = lastBend;
    lastBend = (x: b.x, y: bend);
    if (last == null || (last.y < 0) == (bend < 0)) continue;
    final t = last.y / (last.y - bend);
    final x = last.x + t * (b.x - last.x);
    // The bend belongs to the sample in the middle; the curve is close to a
    // straight line around the place where it vanishes.
    final from = x < b.x ? a : b;
    final to = x < b.x ? b : c;
    final y = from.y + (x - from.x) / (to.x - from.x) * (to.y - from.y);
    // A corner bends one way in a single place. An inflection has a smooth
    // change on both sides.
    if (t.isFinite) add(PoiKind.inflection, x, y);
  }
}
