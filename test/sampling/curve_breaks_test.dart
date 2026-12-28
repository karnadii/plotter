import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/math/curve_breaks.dart';
import 'package:plotter/src/sampling/curves/curve_sampler.dart';

double _raise(double x, double y) => math.pow(x, y).toDouble();

/// Runs the search on [f], sampled at [count] places from [from] to [to].
({CurvePieces result, int evaluations}) _search(
  double Function(double x) f, {
  double from = -5.03,
  double to = 5,
  int count = 201,
  double pixelsPerUnit = 40,
}) {
  final samples = [
    for (var i = 0; i < count; i++)
      () {
        final x = from + (to - from) * i / (count - 1);
        return (x: x, y: f(x));
      }(),
  ];
  final search = CurveBreakSearch(samples, mapY: (y) => -y * pixelsPerUnit);
  var evaluations = 0;
  while (search.pending.isNotEmpty) {
    evaluations += search.pending.length;
    search.supply([for (final x in search.pending) f(x)]);
  }
  return (result: search.finish(), evaluations: evaluations);
}

Future<SampledCurve> _curve(
  String expression, {
  double yMin = -4,
  double yMax = 4,
  double xMin = -5,
  double xMax = 5,
  ScaleSpec scale = const ScaleSpec(),
}) async {
  final frame = await SyncExpressionSampler().sample(
    PlotSampleRequest(
      spec: PlotSpec(series: [FunctionSeries(expression: expression)]),
      config: ResolvedConfig(
        viewport: ViewportSpec(
          xMin: xMin,
          xMax: xMax,
          yMin: yMin,
          yMax: yMax,
          lockAspectRatio: false,
        ),
        scale: scale,
      ),
      panZoom: const PanZoom(),
      size: const Size(400, 320),
      revision: 1,
    ),
  );
  return (frame.series.single as SampledCurveSeries).curve;
}

List<SampledPoint> _pois(SampledCurve curve, PoiKind kind) => [
  for (final p in curve.pois)
    if (p.poiKind == kind) p,
];

Matcher _at(double x, double y) =>
    isA<SampledPoint>().having((p) => (p.x, p.y), 'position', (x, y));

void main() {
  group('break search', () {
    test('a smooth function stays in one piece and costs nothing', () {
      for (final f in <double Function(double)>[
        math.sin,
        math.exp,
        (x) => x * x * x - 4 * x,
        (x) => 1000 * x,
        (x) => (x - 1).abs(),
        (x) => _raise(x, 9),
      ]) {
        final (:result, :evaluations) = _search(f);
        expect(result.pieces, hasLength(1));
        expect(result.poles, isEmpty);
        expect(evaluations, lessThan(200));
      }
    });

    test('a steep but connected step stays connected', () {
      final (:result, evaluations: _) = _search((x) => math.atan(1e6 * x));
      expect(result.pieces, hasLength(1));
      expect(result.poles, isEmpty);
    });

    test('steps end exactly at the jump', () {
      final (:result, evaluations: _) = _search((x) => x.floorToDouble());
      // From -6 on the left edge to a single point at 5.
      expect(result.pieces, hasLength(12));
      expect(result.poles, isEmpty);
      for (final piece in result.pieces.skip(1)) {
        expect(piece.first.x, closeTo(piece.first.y, 1e-9));
        expect(piece.map((s) => s.y).toSet(), hasLength(1));
      }
    });

    test('poles are found where they are', () {
      expect(_search((x) => 1 / x).result.poles, [0]);
      expect(_search((x) => 1 / x, from: -5).result.poles, [0]);
      expect(
        _search((x) => 1 / (x - 1.234567)).result.poles.single,
        closeTo(1.234567, 1e-9),
      );
      final tan = _search(math.tan).result;
      expect(tan.pieces, hasLength(5));
      for (final (i, x) in tan.poles.indexed) {
        expect(x, closeTo(math.pi * (i - 1.5), 1e-9));
      }
      expect(_search((x) => math.log(x)).result.poles, [0]);
    });

    test('a domain ends exactly at its edge', () {
      final (:result, evaluations: _) = _search((x) => math.sqrt(x * x - 1));
      expect(result.pieces, hasLength(2));
      expect(result.pieces.first.last.x, closeTo(-1, 1e-9));
      expect(result.pieces.last.first.x, closeTo(1, 1e-9));
      expect(result.pieces.last.first.y, closeTo(0, 1e-4));
      expect(result.poles, isEmpty);
    });

    test('the work stays bounded for a hopeless function', () {
      final random = math.Random(3);
      final (:result, :evaluations) = _search(
        (x) => random.nextBool() ? double.nan : random.nextDouble() * 100,
        count: 3000,
      );
      expect(result.pieces, isNotEmpty);
      expect(evaluations, lessThan(400 * (6 * 7 + 8) + 1));
      expect(_search((x) => double.nan).result.pieces, isEmpty);
    });

    test('without an evaluator every suspicious place is a break', () {
      final samples = [
        for (var i = 0; i < 100; i++) (x: i / 10, y: i < 50 ? 0.0 : 1.0),
      ];
      final result = CurveBreakSearch(samples, mapY: (y) => y * 50).finish();
      expect(result.pieces, hasLength(2));
    });
  });

  group('function curves', () {
    test('a steep line through a small window is drawn', () async {
      final curve = await _curve('100000 * x');
      expect(curve.segmentStarts, hasLength(1));
      expect(_pois(curve, PoiKind.asymptote), isEmpty);
      expect(_pois(curve, PoiKind.root).single.x, closeTo(0, 1e-9));
      for (final p in curve.points) {
        expect(p.x, closeTo(p.y / 100000, 1e-6));
      }
    });

    test('a pole is one asymptote and no root', () async {
      final curve = await _curve('1/(x-1)');
      expect(_pois(curve, PoiKind.asymptote).single.x, closeTo(1, 1e-9));
      expect(_pois(curve, PoiKind.root), isEmpty);
      expect(_pois(curve, PoiKind.inflection), isEmpty);
    });

    test('inflections sit where the curvature vanishes', () async {
      final curve = await _curve('x^4 - x^2');
      final xs = _pois(curve, PoiKind.inflection).map((p) => p.x).toList();
      expect(xs, hasLength(2));
      expect(xs.first, closeTo(-1 / math.sqrt(6), 1e-3));
      expect(xs.last, closeTo(1 / math.sqrt(6), 1e-3));
      expect(_pois(await _curve('x/3 + 0.1'), PoiKind.inflection), isEmpty);
    });

    test('roots and extrema read as the numbers they are', () async {
      final line = await _curve('3*x - 6');
      expect(_pois(line, PoiKind.root).single, _at(2, 0));
      final parabola = await _curve('(x-0.5)^2 - 1');
      expect(_pois(parabola, PoiKind.minimum).single, _at(0.5, -1));
      expect(_pois(parabola, PoiKind.root).map((p) => p.x), [-0.5, 1.5]);
      expect(_pois(await _curve('x^2'), PoiKind.minimum).single, _at(0, 0));
      final sine = _pois(await _curve('sin(x)'), PoiKind.root);
      expect(sine.map((p) => p.x).where((x) => x.abs() < 5), [
        closeTo(-math.pi, 1e-12),
        0,
        closeTo(math.pi, 1e-12),
      ]);
      final irrational = _pois(await _curve('x^2 - 2'), PoiKind.root);
      expect(irrational.last.x, closeTo(math.sqrt2, 1e-12));
    });

    test('a root next to a pole stays a root', () async {
      final curve = await _curve('1/x - 30', yMin: -40, yMax: 40);
      expect(_pois(curve, PoiKind.root).single.x, closeTo(1 / 30, 1e-9));
    });

    test('rounding noise makes no extrema', () async {
      final curve = await _curve('sin(x)^2 + cos(x)^2');
      expect(_pois(curve, PoiKind.maximum), isEmpty);
      expect(_pois(curve, PoiKind.minimum), isEmpty);
    });

    test('a graph that leaves a log axis is cut off there', () async {
      final curve = await _curve(
        'x^3',
        xMin: 0.01,
        xMax: 100,
        yMin: 0.1,
        yMax: 100,
        scale: ScaleSpec.logLog,
      );
      expect(curve.segmentStarts, hasLength(1));
      for (final p in curve.points) {
        expect(math.log(p.y), closeTo(3 * math.log(p.x), 0.05));
      }
    });
  });

  group('intersections', () {
    Future<List<SampledPoint>> meet(String a, String b) async =>
        sampleIntersectionsOf(await _curve(a), await _curve(b));

    test('curves do not meet inside a pole or a jump', () async {
      final hits = await meet('1/x', 'x');
      expect(hits.map((h) => h.x.round()), [-1, 1]);
      expect(await meet('1/x', '0.5'), hasLength(1));
      expect((await meet('floor(x)', 'x/2+0.25')).single.x, closeTo(1.5, 1e-3));
    });

    test('meeting on a sample counts once', () async {
      expect(await meet('x', 'x^3'), hasLength(3));
      expect(await meet('abs(x)', '0'), hasLength(1));
      expect(await meet('x', 'x'), isEmpty);
    });

    test('a circle and a line meet twice', () async {
      final circle = SampledCurve(
        [
          for (var i = 0; i <= 720; i++)
            SampledPoint(
              x: 2 * math.cos(i * math.pi / 360),
              y: 2 * math.sin(i * math.pi / 360),
              valid: true,
            ),
        ],
        const [0],
      );
      final hits = sampleIntersectionsOf(circle, await _curve('x'));
      expect(hits, hasLength(2));
      for (final h in hits) {
        expect(h.x.abs(), closeTo(math.sqrt2, 1e-3));
        expect(h.y, closeTo(h.x, 1e-9));
      }
      expect(sampleIntersectionsOf(circle, await _curve('3')), isEmpty);
    });
  });
}

List<SampledPoint> sampleIntersectionsOf(SampledCurve a, SampledCurve b) =>
    CurveSampling.sampleIntersections(a, b, xMin: -5, xMax: 5);
