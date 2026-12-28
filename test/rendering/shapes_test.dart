import 'dart:math' as math;

import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/math/conic_kernel.dart';
import 'package:plotter/src/rendering/drawing/ellipse_arc.dart';

import '../support/shapes.dart';

void main() {
  group('ellipses', () {
    test('the outline has exactly the size of the shape', () {
      final ctx = shapeContext();
      final bounds = EllipseArc(
        const Offset(1, 1),
        2,
        1,
      ).path(ctx, YAxisSide.left).getBounds();
      expect(bounds.left, closeTo(ctx.mapX(-1), 0.01));
      expect(bounds.right, closeTo(ctx.mapX(3), 0.01));
      expect(bounds.top, closeTo(ctx.mapY(2), 0.01));
      expect(bounds.bottom, closeTo(ctx.mapY(0), 0.01));
    });

    test('a turned ellipse is found where it is', () {
      final series = EllipseSeries(
        center: const PlotPoint.at(1, 0),
        radiusX: '3',
        radiusY: '1',
        rotation: 'pi/2',
      );
      final top = snapShape(series, const Offset(1, 3.4));
      expect(top.x, closeTo(1, 1e-6));
      expect(top.y, closeTo(3, 1e-6));
      final bounds = shapeBounds(series);
      expect(bounds.bottom, closeTo(3, 1e-9));
      expect(bounds.right, closeTo(2, 1e-9));
    });

    test('the nearest point is the nearest, not one in some direction', () {
      final series = EllipseSeries(
        center: PlotPoint.zero,
        radiusX: '4',
        radiusY: '1',
      );
      const pointer = Offset(2, 1.5);
      final hit = snapShape(series, pointer);
      expect(hit.x * hit.x / 16 + hit.y * hit.y, closeTo(1, 1e-9));
      // The way there is at a right angle to the ellipse.
      final way = pointer - Offset(hit.x, hit.y);
      expect(way.dx * hit.y - way.dy * hit.x / 16, closeTo(0, 1e-3));
    });

    test('a pointer finds the points just before the start as well', () {
      final circle = CircleSeries(center: PlotPoint.zero, radius: '2');
      for (final angle in [-0.03, -0.01, 0.01]) {
        final hit = snapShape(circle, Offset.fromDirection(angle, 2.2));
        expect(hit.y, closeTo(2 * math.sin(angle), 1e-6));
      }
    });

    test('a logarithmic axis bends the shape and keeps its points', () {
      final hit = snapShape(
        CircleSeries(center: const PlotPoint.at(3, 3), radius: '1'),
        const Offset(4.5, 3),
        on: shapeContext(
          min: 1,
          scale: const ScaleSpec(xScale: ScaleType.logarithmic),
        ),
      );
      expect(hit.x, closeTo(4, 1e-6));
      expect(hit.y, closeTo(3, 1e-3));
    });
  });

  test('rectangles turn around their center', () {
    final sampled = sampleShape(
      RectangleSeries(
        center: const PlotPoint.at(1, 1),
        width: '4',
        height: '2',
        rotation: 'pi/2',
      ),
    ) as SampledRectangleSeries;
    expect(sampled.corners.first.dx, closeTo(2, 1e-9));
    expect(sampled.corners.first.dy, closeTo(-1, 1e-9));
  });

  test('a filled arc covers the area up to its center', () async {
    ArcSeries arc({required bool filled}) => ArcSeries(
      center: PlotPoint.zero,
      radius: '4',
      startAngle: '0',
      endAngle: 'pi/2',
      filled: filled,
      style: const SeriesStyle(fillOpacity: 1),
    );
    const inside = Offset(1.5, 1.5);
    expect(await inkAt(arc(filled: true), inside), 25);
    expect(await inkAt(arc(filled: false), inside), 0);
    expect(await inkAt(arc(filled: true), const Offset(-1, 1)), 0);
  });

  test('regular polygons follow parameters like every other shape', () {
    final sampled = sampleShape(
      PolygonSeries.regular(
        center: const PlotPoint('a', '0'),
        radius: 'r',
        sides: 4,
        rotation: 'turn',
      ),
      const PlotParameters({'a': 1, 'r': 2, 'turn': math.pi / 2}),
    ) as SampledPolygonSeries;
    expect(sampled.vertices.first.dx, closeTo(1, 1e-9));
    expect(sampled.vertices.first.dy, closeTo(2, 1e-9));
    expect(sampled.vertices[1].dx, closeTo(-1, 1e-9));
  });

  group('conics', () {
    const view = Rect.fromLTRB(-5, -5, 5, 5);

    /// The parts of the conic between the edges of the view, as points.
    List<List<Offset>> visible(PlotConic conic) => [
      for (final branch in conicBranches(conic))
        for (final (from, to) in branch.within(conic, view))
          [
            for (var i = 0; i <= 40; i++)
              branch.at(from + (to - from) * i / 40),
          ],
    ];

    void check(String name, PlotConic conic, int parts) => test(name, () {
      final curves = visible(conic);
      expect(curves, hasLength(parts));
      for (final p in curves.expand((points) => points)) {
        expect(conic.valueAt(p), closeTo(0, 1e-9));
        expect(view.inflate(1e-9).contains(p), isTrue, reason: '$p');
      }
    });

    check('a circle', const PlotConic(a: 1, c: 1, f: -4), 1);
    check('a turned ellipse', const PlotConic(a: 2, b: 1, c: 1, f: -4), 1);
    check('an ellipse cut by the view', const PlotConic(a: 1, c: 8, f: -36), 2);
    check('a hyperbola', const PlotConic(a: 1, c: -1, f: -1), 2);
    check('the hyperbola y = 1/x', const PlotConic(b: 1, f: -1), 2);
    check('a parabola', const PlotConic(a: 1, e: -1), 1);
    check('a parabola on its side', const PlotConic(c: 1, d: 1, f: -2), 1);
    check('two lines', const PlotConic(a: 1, c: -4), 2);
    check('two parallel lines', const PlotConic(a: 1, f: -4), 2);
    check('one line, twice', const PlotConic(a: 1), 1);
    check('one line', const PlotConic(d: 1, e: 1, f: -1), 1);
    check('a point', const PlotConic(a: 1, c: 1), 0);
    check('nothing', const PlotConic(a: 1, c: 1, f: 1), 0);
    check('no condition at all', const PlotConic(), 0);

    test('stay exact far away from their vertex', () {
      // y = x^2 around x = 1000, in a view that is one unit wide.
      const conic = PlotConic(a: 1, e: -1);
      const far = Rect.fromLTRB(1000, 1000000, 1001, 1002001);
      final branch = conicBranches(conic).single;
      final [(from, to)] = branch.within(conic, far);
      final ends = [branch.at(from).dx, branch.at(to).dx]..sort();
      expect(ends.first, closeTo(1000, 1e-6));
      expect(ends.last, closeTo(1001, 1e-6));
    });

    test('go from an ellipse to a hyperbola with a parameter', () {
      final series = ConicSeries(a: '1', c: 'k', f: '-4');
      for (final (k, parts) in [(1.0, 1), (0.0, 2), (-1.0, 2)]) {
        final sampled =
            sampleShape(series, PlotParameters({'k': k})) as SampledConicSeries;
        expect(visible(sampled.conic), hasLength(parts), reason: 'k = $k');
      }
      expect(sampleShape(series).isDefined, isFalse, reason: 'k is unknown');
    });

    test('snap to the curve itself, and fit their bend', () {
      final parabola = ConicSeries(a: '1', e: '-1');
      final hit = snapShape(parabola, const Offset(1.2, 1));
      expect(hit.y, closeTo(hit.x * hit.x, 1e-9));
      expect(shapeBounds(parabola), const Rect.fromLTRB(-1, 0, 1, 1));
    });

    test('draw one drawn from its foci', () async {
      final hyperbola = ConicSeries.of(
        PlotConic.hyperbola(
          focus1: const Offset(-3, 0),
          focus2: const Offset(3, 0),
          point: const Offset(2, 0),
        ),
      );
      expect(await inkAt(hyperbola, const Offset(2, 0)), greaterThan(0));
      expect(await inkAt(hyperbola, const Offset(-2, 0)), greaterThan(0));
      expect(await inkAt(hyperbola, Offset.zero), 0);
    });
  });

  group('Bézier curves', () {
    const arch = [
      PlotPoint.at(-3, -2),
      PlotPoint.at(-3, 4),
      PlotPoint.at(3, 4),
      PlotPoint.at(3, -2),
    ];
    // At its top, in the middle, the arch is at -2 + 6 * 3/4.
    const top = Offset(0, 2.5);

    test('need as many points as their pieces take', () {
      for (final (count, degree, fits) in [
        (4, 3, true),
        (7, 3, true),
        (3, 2, true),
        (6, 5, true),
        (1, 3, false),
        (3, 3, false),
        (5, 3, false),
        (4, 2, false),
        (2, 0, false),
      ]) {
        BezierSeries build() => BezierSeries(
          points: [for (var i = 0; i < count; i++) PlotPoint.at(i * 1.0, 0)],
          degree: degree,
        );
        expect(
          build,
          fits ? returnsNormally : throwsArgumentError,
          reason: '$count points of degree $degree',
        );
      }
    });

    test('pass through their ends and near the points in between', () async {
      final series = BezierSeries(points: arch);
      for (final at in const [Offset(-3, -2), top, Offset(3, -2)]) {
        expect(await inkAt(series, at), greaterThan(4));
      }
      expect(await inkAt(series, const Offset(-3, 4)), 0);
    });

    test('are the same curve in every degree', () async {
      // The parabola y = x^2 / 2 - 2, written with more and more points.
      final wanted = [for (var x = -3.0; x <= 3; x++) Offset(x, x * x / 2 - 2)];
      for (final (degree, points) in [
        (2, const [Offset(-3, 2.5), Offset(0, -6.5), Offset(3, 2.5)]),
        (
          3,
          const [
            Offset(-3, 2.5),
            Offset(-1, -3.5),
            Offset(1, -3.5),
            Offset(3, 2.5),
          ],
        ),
        (
          4,
          const [
            Offset(-3, 2.5),
            Offset(-1.5, -2),
            Offset(0, -3.5),
            Offset(1.5, -2),
            Offset(3, 2.5),
          ],
        ),
      ]) {
        final series = BezierSeries(
          points: [for (final p in points) PlotPoint.fromOffset(p)],
          degree: degree,
        );
        for (final p in wanted) {
          expect(await inkAt(series, p, reach: 1), greaterThan(2));
          final hit = snapShape(series, p + const Offset(0.1, -0.1));
          expect(hit.y, closeTo(hit.x * hit.x / 2 - 2, 1e-9));
        }
        final bounds = shapeBounds(series);
        expect(bounds.top, closeTo(-2, 1e-9), reason: 'degree $degree');
        expect(bounds.bottom, 2.5);
      }
    });

    test('go on from one piece to the next', () async {
      final chain = BezierSeries(
        points: const [
          PlotPoint.at(-4, 0),
          PlotPoint.at(-2, 3),
          PlotPoint.at(0, 0),
          PlotPoint.at(2, -3),
          PlotPoint.at(4, 0),
        ],
        degree: 2,
      );
      final bounds = shapeBounds(chain);
      expect(bounds.topLeft, const Offset(-4, -1.5));
      expect(bounds.bottom, closeTo(1.5, 1e-9));
      expect(await inkAt(chain, Offset.zero), greaterThan(4));
      for (final (pointer, wanted) in const [
        (Offset(-2, 1.8), Offset(-2, 1.5)),
        (Offset(2, -1.8), Offset(2, -1.5)),
      ]) {
        final hit = snapShape(chain, pointer);
        expect(hit.x, closeTo(wanted.dx, 1e-4));
        expect(hit.y, closeTo(wanted.dy, 1e-6));
      }
    });

    test('are bent by a logarithmic axis and keep their points', () {
      final hit = snapShape(
        BezierSeries(
          points: const [
            PlotPoint.at(1, 1),
            PlotPoint.at(2.5, 6),
            PlotPoint.at(4, 1),
          ],
          degree: 2,
        ),
        const Offset(2.5, 4),
        on: shapeContext(
          min: 1,
          scale: const ScaleSpec(yScale: ScaleType.logarithmic),
        ),
      );
      expect(hit.x, closeTo(2.5, 1e-4));
      expect(hit.y, closeTo(3.5, 1e-6));
    });

    test('fill the area up to the line between their ends', () async {
      BezierSeries series({required bool filled}) => BezierSeries(
        points: arch,
        filled: filled,
        style: const SeriesStyle(fillOpacity: 1),
      );
      expect(await inkAt(series(filled: true), Offset.zero), 25);
      expect(await inkAt(series(filled: false), Offset.zero), 0);
      expect(await inkAt(series(filled: true), const Offset(0, -2.2)), 0);
    });

    test('follow parameters', () {
      final series = BezierSeries(
        points: const [PlotPoint.zero, PlotPoint('a', 'a'), PlotPoint.at(4, 0)],
        degree: 2,
      );
      final sampled = sampleShape(series, const PlotParameters({'a': 2}));
      expect((sampled as SampledBezierSeries).points[1], const Offset(2, 2));
      expect(sampleShape(series).isDefined, isFalse, reason: 'a is unknown');
    });
  });

  group('angles', () {
    AngleSeries angle(PlotPoint second, {AngleUnit? measure}) => AngleSeries(
      point1: const PlotPoint.at(4, 0),
      vertex: PlotPoint.zero,
      point2: second,
      radius: '2',
      showArms: false,
      measure: measure,
    );

    test('a right angle gets a square', () {
      final corner = 2 * math.sqrt1_2;
      final hit = snapShape(
        angle(const PlotPoint.at(0, 4)),
        const Offset(1.6, 1.6),
      );
      expect(hit.x, closeTo(corner, 0.01));
      expect(hit.y, closeTo(corner, 0.01));
      final arc = snapShape(
        angle(const PlotPoint.at(1, 4)),
        const Offset(1.6, 1.6),
      );
      expect(Offset(arc.x, arc.y).distance, closeTo(2, 1e-6));
    });

    test('write their size between the arms', () async {
      final at = Offset.fromDirection(math.pi / 8, 2.45);
      const second = PlotPoint.at(4, 4);
      expect(await inkAt(angle(second), at, reach: 8), 0);
      for (final unit in AngleUnit.values) {
        expect(
          await inkAt(angle(second, measure: unit), at, reach: 8),
          greaterThan(20),
        );
      }
    });
  });

  group('labels', () {
    final shapes = <String, (ShapeSeries Function({required bool on}), Offset)>{
      'a circle, at its upper right': (
        ({required on}) => CircleSeries(
          center: PlotPoint.zero,
          radius: '2',
          label: 'c',
          showLabel: on,
        ),
        Offset.fromDirection(math.pi / 4, 2.35),
      ),
      'a segment, above its middle': (
        ({required on}) => SegmentSeries(
          start: const PlotPoint.at(-3, 1),
          end: const PlotPoint.at(3, 1),
          label: 'AB',
          showLabel: on,
        ),
        const Offset(0, 1.3),
      ),
      'a line, near its right end': (
        ({required on}) => LineSeries(
          point1: const PlotPoint.at(1, 0),
          point2: PlotPoint.zero,
          label: 'g',
          showLabel: on,
        ),
        Offset(shapeContext().canvasToWorld(Offset(400 * 0.85, 0)).dx, 0.3),
      ),
      'a Bézier curve, above its middle': (
        ({required on}) => BezierSeries(
          points: const [
            PlotPoint.at(-2, 0),
            PlotPoint.at(0, 4),
            PlotPoint.at(2, 0),
          ],
          degree: 2,
          label: 'B',
          showLabel: on,
        ),
        const Offset(0, 2.35),
      ),
      'a polygon, at its upper right corner': (
        ({required on}) => PolygonSeries(
          vertices: const [
            PlotPoint.at(-2, -2),
            PlotPoint.at(2, -2),
            PlotPoint.at(2, 2),
          ],
          label: 'T',
          showLabel: on,
        ),
        const Offset(2.2, 2.35),
      ),
    };
    for (final MapEntry(key: name, value: (build, at)) in shapes.entries) {
      test('next to $name', () async {
        expect(await inkAt(build(on: false), at, reach: 6), 0);
        expect(await inkAt(build(on: true), at, reach: 6), greaterThan(10));
      });
    }

    test('stay inside the plot', () async {
      final circle = CircleSeries(
        center: const PlotPoint.at(3, 3),
        radius: '2',
        label: 'near the corner',
        showLabel: true,
      );
      expect(
        await inkAt(circle, const Offset(4, 4.4), reach: 12),
        greaterThan(60),
      );
    });
  });

  test('a slope triangle shows the run and the rise', () async {
    SegmentSeries line({required bool showSlope}) => SegmentSeries(
      start: const PlotPoint.at(-2, -1),
      end: const PlotPoint.at(2, 2),
      showSlope: showSlope,
    );
    for (final at in const [
      Offset(1, 0), // inside
      Offset(0, -1.3), // the run
      Offset(2.3, 0.5), // the rise
    ]) {
      expect(await inkAt(line(showSlope: false), at, reach: 5), 0);
      expect(await inkAt(line(showSlope: true), at, reach: 5), greaterThan(10));
    }
  });

  test('a ray keeps its direction when its start moves', () {
    final ray = sampleShape(
      RaySeries.fromDirection(
        origin: const PlotPoint('a', '1'),
        direction: const Offset(2, -1),
      ),
      const PlotParameters({'a': 3}),
    ) as SampledRaySeries;
    expect(ray.origin, const Offset(3, 1));
    expect(ray.direction, const Offset(2, -1));
  });
}
