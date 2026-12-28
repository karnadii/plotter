import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

import '../support/shapes.dart';

final _transforms = <String, PlotTransform>{
  'moved': const PlotTransform.translation(Offset(1, -0.5)),
  'turned': PlotTransform.rotation(0.7, center: const Offset(1, 0)),
  'mirrored': PlotTransform.reflection((
    const Offset(0, 0.5),
    const Offset(2, 1),
  )),
  'made larger': PlotTransform.dilation(1.4, center: const Offset(0, 1)),
  'taken to the other side': PlotTransform.dilation(-0.8),
  'moved in several ways': PlotTransform.reflection((
    Offset.zero,
    const Offset(1, 3),
  )).then(PlotTransform.dilation(0.7)).then(PlotTransform.rotation(-2)),
};

/// Every shape, in numbers or with the same size from [_parameters].
List<PlotSeries> _shapes({required bool inNumbers}) {
  final a = inNumbers ? '1' : 'a';
  final b = inNumbers ? '2' : 'b';
  final p = PlotPoint(a, a);
  final q = PlotPoint('0 - $b', a);
  final r = PlotPoint(a, '0 - $b');
  return [
    SegmentSeries(start: p, end: q, id: 1),
    LineSeries(point1: p, point2: q, id: 1),
    RaySeries(origin: p, through: r, id: 1),
    CircleSeries(center: p, radius: b, id: 1),
    EllipseSeries(center: p, radiusX: b, radiusY: a, rotation: a, id: 1),
    RectangleSeries(center: p, width: b, height: a, rotation: a, id: 1),
    ArcSeries(center: p, radius: b, startAngle: '0', endAngle: b, id: 1),
    PolygonSeries(vertices: [p, q, r], id: 1),
    BezierSeries(points: [p, q, r, PlotPoint.zero], id: 1),
    AngleSeries(point1: q, vertex: p, point2: r, radius: a, id: 1),
    ConicSeries(a: a, b: a, c: b, d: a, e: '1', f: '-3', id: 1),
  ];
}

const _parameters = PlotParameters({'a': 1, 'b': 2});

/// Points of [series] on the canvas, next to pointers all around.
Iterable<SnapResult> _pointsOf(PlotSeries series) sync* {
  for (var x = -4.5; x < 5; x += 1.5) {
    for (var y = -4.5; y < 5; y += 1.5) {
      final hit = snapShape(series, Offset(x, y), parameters: _parameters);
      yield hit;
    }
  }
}

void main() {
  final inNumbers = _shapes(inNumbers: true);
  final inFormulas = _shapes(inNumbers: false);
  for (final (i, shape) in inNumbers.indexed) {
    for (final MapEntry(key: name, value: transform) in _transforms.entries) {
      test('a ${shape.runtimeType} is $name as its points are', () {
        final results = [
          shape.transformedBy(transform)!,
          inFormulas[i].transformedBy(transform)!,
        ];
        for (final result in results) {
          expect(result.runtimeType, shape.runtimeType);
          expect(result.id, 1);
        }
        for (final hit in _pointsOf(shape)) {
          final goal = transform.apply(Offset(hit.x, hit.y));
          if (goal.dx.abs() > 4.9 || goal.dy.abs() > 4.9) continue;
          for (final result in results) {
            final found = snapShape(result, goal, parameters: _parameters);
            expect(found.pixelDistance, lessThan(0.01), reason: '$goal');
          }
        }
      });
    }
  }

  test('data, points, vectors, texts and pictures go along', () {
    // A quarter turn, twice as large.
    final transform = PlotTransform.dilation(2)
        .then(PlotTransform.rotation(1.5707963267948966));
    T moved<T extends PlotSeries>(T series) =>
        series.transformedBy(transform)! as T;

    final data = moved(
      DataSeries(
        data: const [Offset(1, 0), Offset(double.nan, 2)],
        transform: const DataSeriesTransform(translation: Offset(0, 1)),
      ),
    );
    expect(data.data.first, const Offset(-2, 2));
    expect(data.data.last.dx.isNaN, isTrue, reason: 'still missing');
    expect(data.transform.isIdentity, isTrue);

    expect(
      moved(PointSeries(position: const PlotPoint('a', '1'))).position,
      const PlotPoint('-2.0', '2.0 * (a)'),
    );
    final vector = moved(
      VectorSeries(vectors: [VectorItem.at(x: 1, y: 0, dx: 1, dy: 1)]),
    ).vectors.single;
    expect(vector.origin, const PlotPoint.at(0, 2));
    expect(vector.literalDelta, const Offset(-2, 2));
    expect(
      moved(TextSeries(text: 'A', position: const PlotPoint.at(3, 0))).position,
      const PlotPoint.at(0, 6),
    );
    final picture = moved(
      ImageSeries(center: const PlotPoint.at(1, 1), width: 3, height: 1),
    );
    expect(picture.center, const PlotPoint.at(-2, 2));
    expect((picture.width, picture.height), (6, 2));
    expect(picture.rotation, closeTo(-1.5707963267948966, 1e-12));
  });

  test('a curve that a formula describes stays', () {
    expect(
      FunctionSeries(expression: 'x')
          .transformedBy(const PlotTransform.translation(Offset(1, 0))),
      isNull,
    );
  });

  test('a copy gets an id of its own', () {
    final circle = CircleSeries(center: PlotPoint.zero, radius: '1', id: 1);
    const right = PlotTransform.translation(Offset(3, 0));
    expect(circle.transformedBy(right).id, 1);
    final copy = circle.transformedBy(right, id: 2);
    expect(copy.id, 2);
    expect(copy.center, const PlotPoint.at(3, 0));
    expect(copy.sameSeriesAs(circle), isFalse);
  });
}
