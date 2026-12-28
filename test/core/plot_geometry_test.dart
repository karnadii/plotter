import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';
import 'package:plotter/src/core/math/bezier_kernel.dart';

Matcher _near(Offset expected) => predicate<Offset>(
  (p) => (p - expected).distance < 1e-9,
  'is close to $expected',
);

void main() {
  const a = Offset(0, 0);
  const b = Offset(4, 0);
  const c = Offset(1, 3);

  group('constructions', () {
    test('the heights of a triangle meet in one point', () {
      final fromA = PlotGeometry.perpendicularLine((b, c), a);
      final fromB = PlotGeometry.perpendicularLine((a, c), b);
      final fromC = PlotGeometry.perpendicularLine((a, b), c);
      final meet = PlotGeometry.intersectLines(fromA, fromB)!;
      expect(PlotGeometry.projectOnLine(meet, fromC), _near(meet));
      expect(PlotGeometry.projectOnLine(c, (a, b)), _near(const Offset(1, 0)));
    });

    test('a parallel line never meets the first', () {
      final line = PlotGeometry.parallelLine((a, c), b);
      expect(line.$1, b);
      expect(PlotGeometry.intersectLines((a, c), line), isNull);
      expect(PlotGeometry.areParallel((a, c), line), isTrue);
    });

    test('the circumcircle goes through all three points', () {
      final (:center, :radius) = PlotGeometry.circumcircle(a, b, c)!;
      for (final p in [a, b, c]) {
        expect((p - center).distance, closeTo(radius, 1e-12));
      }
      expect(PlotGeometry.circumcircle(a, b, const Offset(9, 0)), isNull);
    });

    test('the bisector makes two equal angles', () {
      final (_, on) = PlotGeometry.angleBisector(b, a, c);
      expect(
        PlotGeometry.angle(b, a, on),
        closeTo(PlotGeometry.angle(on, a, c), 1e-12),
      );
      // Half of a straight angle.
      final (_, up) = PlotGeometry.angleBisector(b, a, -b);
      expect(PlotGeometry.angle(b, a, up), closeTo(math.pi / 2, 1e-12));
    });

    test('tangents touch the circle at a right angle to the radius', () {
      const circle = (center: Offset(1, 2), radius: 2.0);
      final tangents = PlotGeometry.tangents(circle, const Offset(6, 3));
      expect(tangents, hasLength(2));
      for (final (from, touch) in tangents) {
        expect(from, const Offset(6, 3));
        expect((touch - circle.center).distance, closeTo(2, 1e-12));
        expect(
          PlotGeometry.arePerpendicular((from, touch), (circle.center, touch)),
          isTrue,
        );
      }
      expect(PlotGeometry.tangents(circle, const Offset(3, 2)), hasLength(1));
      expect(PlotGeometry.tangents(circle, const Offset(1, 1)), isEmpty);
    });
  });

  group('transformations', () {
    test('two mirror images give the point back', () {
      final image = PlotGeometry.reflectInLine(b, (a, c));
      expect(PlotGeometry.reflectInLine(image, (a, c)), _near(b));
      expect(
        PlotGeometry.reflectInLine(const Offset(2, 5), (a, b)),
        _near(const Offset(2, -5)),
      );
      expect(PlotGeometry.reflectInPoint(b, a), -b);
    });

    test('turning goes counter-clockwise', () {
      expect(PlotGeometry.rotate(b, math.pi / 2), _near(const Offset(0, 4)));
      expect(
        PlotGeometry.rotate(a, math.pi, center: b),
        _near(const Offset(8, 0)),
      );
    });

    test('scaling and inverting go from the center', () {
      expect(PlotGeometry.dilate(b, 3, center: const Offset(1, 0)).dx, 10);
      const circle = (center: Offset(1, 0), radius: 3.0);
      expect(PlotGeometry.invert(b, circle), _near(b));
      expect(
        PlotGeometry.invert(const Offset(2, 0), circle),
        _near(const Offset(10, 0)),
      );
      expect(PlotGeometry.invert(circle.center, circle), isNull);
    });
  });

  group('measurements', () {
    test('areas, slopes and angles', () {
      expect(PlotGeometry.polygonArea([a, b, c]), closeTo(6, 1e-12));
      const far = Offset(1e9, 1e9);
      expect(PlotGeometry.polygonArea([a + far, b + far, c + far]), 6);
      expect(PlotGeometry.polygonArea(const []), 0);
      expect(
        PlotGeometry.circleArea((center: a, radius: 2)),
        closeTo(4 * math.pi, 1e-12),
      );
      expect(PlotGeometry.slope((a, c)), 3);
      expect(PlotGeometry.slope((a, const Offset(0, 5))), double.infinity);
      expect(PlotGeometry.angle(b, a, -b), closeTo(math.pi, 1e-12));
    });

    test('collinear points, near and far apart', () {
      expect(
        PlotGeometry.areCollinear(a, const Offset(1, 2), const Offset(5, 10)),
        isTrue,
      );
      expect(PlotGeometry.areCollinear(a, b, c), isFalse);
      expect(PlotGeometry.areCollinear(a, a, c), isTrue);
    });
  });

  group('PlotConic', () {
    test('the vertex of a parabola is halfway to its directrix', () {
      const focus = Offset(1, 2);
      const directrix = (Offset(0, -1), Offset(3, 0));
      final conic = PlotConic.parabola(focus: focus, directrix: directrix);
      final foot = PlotGeometry.projectOnLine(focus, directrix);
      expect(
        conic.valueAt(PlotGeometry.midpoint(focus, foot)),
        closeTo(0, 1e-12),
      );
      expect(conic.b * conic.b - 4 * conic.a * conic.c, closeTo(0, 1e-12));
    });

    test('an ellipse and a hyperbola go through their point', () {
      const f1 = Offset(-2, 1);
      const f2 = Offset(3, 0);
      const point = Offset(4, 4);
      final sum = (point - f1).distance + (point - f2).distance;
      final ellipse = PlotConic.ellipse(focus1: f1, focus2: f2, point: point);
      expect(ellipse.valueAt(point), closeTo(0, 1e-9));
      // The end of the long axis.
      final middle = PlotGeometry.midpoint(f1, f2);
      final end = middle + (f2 - f1) / (f2 - f1).distance * (sum / 2);
      expect(ellipse.valueAt(end), closeTo(0, 1e-9));

      final hyperbola = PlotConic.hyperbola(
        focus1: f1,
        focus2: f2,
        point: point,
      );
      expect(hyperbola.valueAt(point), closeTo(0, 1e-9));
      expect(
        hyperbola.b * hyperbola.b - 4 * hyperbola.a * hyperbola.c,
        greaterThan(0),
      );
    });

    test('five points give the one conic through them', () {
      const points = [
        Offset(3, 0),
        Offset(-3, 0),
        Offset(0, 2),
        Offset(0, -2),
        Offset(1.8, 1.6),
      ];
      final conic = PlotConic.through(points)!;
      // x^2/9 + y^2/4 = 1, whatever the common factor is.
      expect(conic.a / conic.f, closeTo(-1 / 9, 1e-12));
      expect(conic.c / conic.f, closeTo(-1 / 4, 1e-12));
      expect(conic.b / conic.f, closeTo(0, 1e-12));

      const far = Offset(5000, -3000);
      final moved = PlotConic.through([for (final p in points) p + far])!;
      for (final p in points) {
        expect(moved.valueAt(p + far) / moved.f, closeTo(0, 1e-9));
      }
    });

    test('four points on a line leave the conic open', () {
      expect(
        PlotConic.through([
          for (var i = 0.0; i < 4; i++) Offset(i, i),
          const Offset(5, 0),
        ]),
        isNull,
      );
      expect(PlotConic.through(const [a, b, c]), isNull);
    });

    test('the polar line of a point on the conic is its tangent', () {
      const circle = PlotConic(a: 1, c: 1, f: -25);
      final tangent = circle.polarLine(const Offset(3, 4))!;
      expect(
        PlotGeometry.projectOnLine(const Offset(3, 4), tangent),
        _near(const Offset(3, 4)),
      );
      expect(
        PlotGeometry.arePerpendicular(tangent, (a, const Offset(3, 4))),
        isTrue,
      );
      expect(circle.polarLine(a), isNull);
    });
  });

  group('smoothCurve', () {
    /// Points on the curve that the control points describe.
    List<Offset> along(List<Offset> points, {int steps = 40}) => [
      for (var i = 0; i < points.length - 1; i += 3)
        for (var j = 0; j <= steps; j++) bezierPoint(points, i, 3, j / steps),
    ];
    double toLine(Offset p, List<Offset> line) => [
      for (var i = 1; i < line.length; i++)
        PlotGeometry.distanceToSegment(p, (line[i - 1], line[i])),
    ].reduce(math.min);

    /// A line drawn by hand: [at] with wobbles of up to half a pixel.
    List<Offset> drawn(Offset Function(double t) at, {int count = 120}) {
      final hand = math.Random(7);
      double wobble() => hand.nextDouble() - 0.5;
      return [
        for (var i = 0; i <= count; i++)
          at(i / count) + Offset(wobble(), wobble()),
      ];
    }

    final shapes = <String, (Offset Function(double t), int)>{
      'a straight line': ((t) => Offset(300 * t, 120 * t), 1),
      'an arch': ((t) => Offset(300 * t, 200 * math.sin(math.pi * t)), 3),
      'a wave': ((t) => Offset(400 * t, 60 * math.sin(4 * math.pi * t)), 6),
      'a loop': ((t) => Offset.fromDirection(2 * math.pi * t, 90), 5),
      'a spiral': ((t) => Offset.fromDirection(15 * t, 20 + 120 * t), 10),
    };
    for (final MapEntry(key: name, value: (at, most)) in shapes.entries) {
      test('follows $name', () {
        final line = drawn(at);
        final points = PlotGeometry.smoothCurve(line, tolerance: 3);
        expect(points.first, line.first);
        expect(points.last, line.last);
        expect(points.length % 3, 1);
        expect((points.length - 1) ~/ 3, lessThanOrEqualTo(most));
        final curve = along(points);
        for (final p in line) {
          expect(toLine(p, curve), lessThan(3.2));
        }
        // And it goes nowhere else.
        for (final p in curve) {
          expect(toLine(p, line), lessThan(4));
        }
        // One piece leaves in the direction in which the last one arrived.
        for (var i = 3; i < points.length - 1; i += 3) {
          final arrives = points[i] - points[i - 1];
          final leaves = points[i + 1] - points[i];
          expect((arrives.direction - leaves.direction).abs(), lessThan(1e-6));
        }
      });
    }

    test('keeps a corner', () {
      final line = drawn(
        (t) =>
            t < 0.5 ? Offset(200 * t, 200 * t) : Offset(200 * t, 200 - 200 * t),
      );
      final points = PlotGeometry.smoothCurve(line, tolerance: 3);
      expect(points, hasLength(7));
      expect((points[3] - const Offset(100, 100)).distance, lessThan(2));
      expect((points[3] - points[2]).direction, closeTo(math.pi / 4, 0.1));
      expect((points[4] - points[3]).direction, closeTo(-math.pi / 4, 0.1));
    });

    test('takes a tap, a short line and points that repeat', () {
      List<Offset> smooth(List<Offset> line) =>
          PlotGeometry.smoothCurve(line, tolerance: 1);
      expect(smooth(const []), isEmpty);
      expect(smooth(const [a, a, a]), isEmpty);
      expect(smooth(const [a, Offset(double.nan, 0)]), isEmpty);
      expect(smooth(const [a, a, Offset(3, 0), Offset(3, 0)]), const [
        a,
        Offset(1, 0),
        Offset(2, 0),
        Offset(3, 0),
      ]);
      expect(
        () => PlotGeometry.smoothCurve(const [a, b], tolerance: 0),
        throwsArgumentError,
      );
    });
  });
}
