// Large analytical-geometry test suite for the shared intersection kernel.
//
// Every case asserts a closed-form result (constructed so the answer is known
// exactly), with loops registering one `test(...)` per case. Adversarial
// geometry (NaN / Infinity, coincident / tangent / disjoint objects) and
// extreme magnitudes from 1e-12 to 1e12 are covered throughout.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

/// Tolerance helper that stays meaningful from 1e-12 up to 1e12 magnitudes.
void expectPoint(Offset actual, Offset expected) {
  final scale = math.max(expected.dx.abs(), expected.dy.abs());
  final tol = math.max(1e-12, scale * 1e-12);
  expect(
    actual.dx,
    closeTo(expected.dx, tol),
    reason: 'x: $actual vs $expected',
  );
  expect(
    actual.dy,
    closeTo(expected.dy, tol),
    reason: 'y: $actual vs $expected',
  );
}

/// Returns two points sorted by x then y (the kernel's documented order).
List<Offset> sorted2(Offset a, Offset b) {
  final result = <Offset>[a, b];
  result.sort((p, q) {
    final byX = p.dx.compareTo(q.dx);
    return byX != 0 ? byX : p.dy.compareTo(q.dy);
  });
  return result;
}

void main() {
  // Direction vectors with pairwise distinct slopes — none are parallel.
  const directions = <Offset>[
    Offset(1, 0),
    Offset(0, 1),
    Offset(1, 1),
    Offset(1, -1),
    Offset(2, 1),
    Offset(1, 2),
    Offset(-1, 3),
    Offset(3, -1),
    Offset(5, 2),
    Offset(-2, 5),
  ];

  group('intersectLines — constructed crossings', () {
    var count = 0;
    for (var i = 0; i < directions.length && count < 80; i++) {
      for (var j = 0; j < directions.length && count < 80; j++) {
        if (i == j) continue;
        final caseIndex = count++;
        final d1 = directions[i];
        final d2 = directions[j];
        final x = Offset((i * 3 - j * 2).toDouble(), (i * 2 + j).toDouble());
        final s1 = (i + 1).toDouble();
        final e1 = (j + 2).toDouble();
        final s2 = (i + 3).toDouble();
        final e2 = (j + 4).toDouble();
        final p1 = x - d1 * s1;
        final p2 = x + d1 * e1;
        final p3 = x - d2 * s2;
        final p4 = x + d2 * e2;
        test('line/line crossing case $caseIndex (dirs $i,$j)', () {
          expectPoint(PlotGeometry.intersectLines((p1, p2), (p3, p4))!, x);
        });
      }
    }
  });

  group('intersectLines — extreme magnitudes', () {
    const factors = <double>[1e-12, 1e-6, 1e6, 1e12];
    var count = 0;
    for (final f in factors) {
      for (var k = 0; k < 4; k++) {
        final caseIndex = count++;
        final d1 = directions[k];
        final d2 = directions[k + 3];
        final x = Offset((3 - k).toDouble(), (k + 1).toDouble()) * f;
        final p1 = x - d1 * ((k + 1) * f);
        final p2 = x + d1 * ((k + 2) * f);
        final p3 = x - d2 * ((k + 3) * f);
        final p4 = x + d2 * ((k + 4) * f);
        test('line/line extreme case $caseIndex (f=$f)', () {
          expectPoint(PlotGeometry.intersectLines((p1, p2), (p3, p4))!, x);
        });
      }
    }
  });

  group('intersectLines — degenerate / fail-soft', () {
    test('parallel lines return null', () {
      expect(
        PlotGeometry.intersectLines(
          (Offset(0, 0), Offset(1, 1)),
          (Offset(0, 5), Offset(2, 7)),
        ),
        isNull,
      );
    });

    test('coincident lines return null', () {
      expect(
        PlotGeometry.intersectLines(
          (Offset(0, 0), Offset(4, 2)),
          (Offset(0, 0), Offset(4, 2)),
        ),
        isNull,
      );
    });

    test('zero-length first segment returns null', () {
      expect(
        PlotGeometry.intersectLines(
          (const Offset(2, 2), const Offset(2, 2)),
          (const Offset(0, 0), const Offset(1, 0)),
        ),
        isNull,
      );
    });

    test('zero-length second segment returns null', () {
      expect(
        PlotGeometry.intersectLines(
          (const Offset(0, 0), const Offset(1, 0)),
          (const Offset(3, 3), const Offset(3, 3)),
        ),
        isNull,
      );
    });

    test('NaN coordinate returns null', () {
      expect(
        PlotGeometry.intersectLines(
          (Offset(double.nan, 0), const Offset(1, 1)),
          (const Offset(0, 0), const Offset(1, 0)),
        ),
        isNull,
      );
    });

    test('Infinity coordinate returns null', () {
      expect(
        PlotGeometry.intersectLines(
          (const Offset(0, 0), const Offset(1, 0)),
          (Offset(double.infinity, 0), const Offset(1, 1)),
        ),
        isNull,
      );
    });
  });

  group('intersectLineCircle — secants', () {
    var count = 0;
    for (var i = 0; i < 8; i++) {
      for (var j = 0; j < 5; j++) {
        final caseIndex = count++;
        final t1 = 2 * math.pi * i / 8;
        final t2 = 2 * math.pi * j / 8 + math.pi / 16;
        final p1 = Offset(5 * math.cos(t1), 5 * math.sin(t1));
        final p2 = Offset(5 * math.cos(t2), 5 * math.sin(t2));
        final expected = sorted2(p1, p2);
        test('line/circle secant case $caseIndex', () {
          final hits = PlotGeometry.intersectLineCircle(
            (p1, p2),
            (center: Offset.zero, radius: 5),
          );
          expect(hits.length, 2);
          expectPoint(hits[0], expected[0]);
          expectPoint(hits[1], expected[1]);
        });
      }
    }
  });

  group('intersectLineCircle — tangents', () {
    for (var i = 0; i < 8; i++) {
      final angle = 2 * math.pi * i / 8;
      final point = Offset(5 * math.cos(angle), 5 * math.sin(angle));
      final direction = Offset(-math.sin(angle), math.cos(angle));
      final a = point;
      final b = point + direction * 3;
      test('line/circle tangent case $i', () {
        final hits = PlotGeometry.intersectLineCircle(
          (a, b),
          (center: Offset.zero, radius: 5),
        );
        expect(hits.length, 1);
        expectPoint(hits.single, point);
      });
    }
  });

  group('intersectLineCircle — disjoint / fail-soft', () {
    test('horizontal line beyond circle is disjoint', () {
      expect(
        PlotGeometry.intersectLineCircle(
          (const Offset(-10, 9), const Offset(10, 9)),
          (center: Offset.zero, radius: 5),
        ),
        isEmpty,
      );
    });

    test('vertical line beyond circle is disjoint', () {
      expect(
        PlotGeometry.intersectLineCircle(
          (const Offset(9, -10), const Offset(9, 10)),
          (center: Offset.zero, radius: 5),
        ),
        isEmpty,
      );
    });

    test('parallel-offset line inside radius still has two hits', () {
      final hits = PlotGeometry.intersectLineCircle(
        (const Offset(-10, 3), const Offset(10, 3)),
        (center: Offset.zero, radius: 5),
      );
      expect(hits.length, 2);
      expectPoint(hits[0], const Offset(-4, 3));
      expectPoint(hits[1], const Offset(4, 3));
    });

    test('degenerate line (a == b) returns empty', () {
      expect(
        PlotGeometry.intersectLineCircle(
          (const Offset(1, 1), const Offset(1, 1)),
          (center: Offset.zero, radius: 5),
        ),
        isEmpty,
      );
    });

    test('NaN point returns empty', () {
      expect(
        PlotGeometry.intersectLineCircle(
          (Offset(double.nan, 0), const Offset(1, 1)),
          (center: Offset.zero, radius: 5),
        ),
        isEmpty,
      );
    });

    test('Infinity point returns empty', () {
      expect(
        PlotGeometry.intersectLineCircle(
          (const Offset(0, 0), Offset(double.infinity, 1)),
          (center: Offset.zero, radius: 5),
        ),
        isEmpty,
      );
    });

    test('NaN radius returns empty', () {
      expect(
        PlotGeometry.intersectLineCircle(
          (const Offset(-10, 0), const Offset(10, 0)),
          (center: Offset.zero, radius: double.nan),
        ),
        isEmpty,
      );
    });

    test('Infinity radius returns empty', () {
      expect(
        PlotGeometry.intersectLineCircle(
          (const Offset(-10, 0), const Offset(10, 0)),
          (center: Offset.zero, radius: double.infinity),
        ),
        isEmpty,
      );
    });
  });

  group('intersectLineCircle — extreme magnitudes', () {
    const factors = <double>[1e-12, 1e6, 1e12];
    var count = 0;
    for (final f in factors) {
      for (var k = 0; k < 2; k++) {
        final caseIndex = count++;
        final t1 = 0.3 + k * 1.4;
        final t2 = 2.1 + k * 0.6;
        final p1 = Offset(5 * math.cos(t1), 5 * math.sin(t1)) * f;
        final p2 = Offset(5 * math.cos(t2), 5 * math.sin(t2)) * f;
        final expected = sorted2(p1, p2);
        test('line/circle extreme case $caseIndex (f=$f)', () {
          final hits = PlotGeometry.intersectLineCircle(
            (p1, p2),
            (center: Offset.zero, radius: 5 * f),
          );
          expect(hits.length, 2);
          expectPoint(hits[0], expected[0]);
          expectPoint(hits[1], expected[1]);
        });
      }
    }
  });

  group('intersectCircles — two intersections', () {
    const x1 = Offset(-3, 4);
    const x2 = Offset(3, 4);
    var count = 0;
    for (var i = 0; i < 7; i++) {
      for (var j = 0; j < 7; j++) {
        final caseIndex = count++;
        final midpoint = (x1 + x2) / 2;
        final chord = x2 - x1;
        final unit = chord / math.sqrt(chord.distanceSquared);
        final normal = Offset(-unit.dy, unit.dx);
        final t1 = (i + 1).toDouble();
        final t2 = -(j + 1).toDouble();
        final c1 = midpoint + normal * t1;
        final c2 = midpoint + normal * t2;
        final half = chord.distance / 2;
        final r1 = math.sqrt(half * half + t1 * t1);
        final r2 = math.sqrt(half * half + t2 * t2);
        final expected = sorted2(x1, x2);
        test('circle/circle two-point case $caseIndex', () {
          final hits = PlotGeometry.intersectCircles(
            (center: c1, radius: r1),
            (center: c2, radius: r2),
          );
          expect(hits.length, 2);
          expectPoint(hits[0], expected[0]);
          expectPoint(hits[1], expected[1]);
        });
      }
    }
  });

  group('intersectCircles — tangency', () {
    test('external tangency on +x axis', () {
      final hits = PlotGeometry.intersectCircles(
        (center: const Offset(1, 0), radius: 3),
        (center: const Offset(6, 0), radius: 2),
      );
      expect(hits.length, 1);
      expectPoint(hits.single, const Offset(4, 0));
    });

    test('external tangency on -x axis', () {
      final hits = PlotGeometry.intersectCircles(
        (center: const Offset(-1, 0), radius: 3),
        (center: const Offset(-6, 0), radius: 2),
      );
      expect(hits.length, 1);
      expectPoint(hits.single, const Offset(-4, 0));
    });

    test('external tangency on +y axis', () {
      final hits = PlotGeometry.intersectCircles(
        (center: const Offset(0, 2), radius: 4),
        (center: const Offset(0, 7), radius: 1),
      );
      expect(hits.length, 1);
      expectPoint(hits.single, const Offset(0, 6));
    });

    test('external tangency at shifted center', () {
      final hits = PlotGeometry.intersectCircles(
        (center: const Offset(10, -5), radius: 2),
        (center: const Offset(14, -5), radius: 2),
      );
      expect(hits.length, 1);
      expectPoint(hits.single, const Offset(12, -5));
    });

    test('internal tangency', () {
      final hits = PlotGeometry.intersectCircles(
        (center: const Offset(0, 0), radius: 5),
        (center: const Offset(3, 0), radius: 2),
      );
      expect(hits.length, 1);
      expectPoint(hits.single, const Offset(5, 0));
    });
  });

  group('intersectCircles — degenerate / fail-soft', () {
    test('disjoint circles return empty', () {
      expect(
        PlotGeometry.intersectCircles(
          (center: Offset.zero, radius: 2),
          (center: const Offset(10, 0), radius: 3),
        ),
        isEmpty,
      );
    });

    test('one circle inside another returns empty', () {
      expect(
        PlotGeometry.intersectCircles(
          (center: Offset.zero, radius: 10),
          (center: const Offset(1, 0), radius: 2),
        ),
        isEmpty,
      );
    });

    test('coincident equal circles return empty', () {
      expect(
        PlotGeometry.intersectCircles(
          (center: Offset.zero, radius: 4),
          (center: Offset.zero, radius: 4),
        ),
        isEmpty,
      );
    });

    test('coincident unequal circles return empty', () {
      expect(
        PlotGeometry.intersectCircles(
          (center: Offset.zero, radius: 4),
          (center: Offset.zero, radius: 2),
        ),
        isEmpty,
      );
    });

    test('NaN center returns empty', () {
      expect(
        PlotGeometry.intersectCircles(
          (center: Offset(double.nan, 0), radius: 4),
          (center: const Offset(1, 0), radius: 2),
        ),
        isEmpty,
      );
    });

    test('Infinity radius returns empty', () {
      expect(
        PlotGeometry.intersectCircles(
          (center: Offset.zero, radius: double.infinity),
          (center: const Offset(1, 0), radius: 2),
        ),
        isEmpty,
      );
    });

    test('NaN radius returns empty', () {
      expect(
        PlotGeometry.intersectCircles(
          (center: Offset.zero, radius: double.nan),
          (center: const Offset(1, 0), radius: 2),
        ),
        isEmpty,
      );
    });

    test('Infinity center returns empty', () {
      expect(
        PlotGeometry.intersectCircles(
          (center: Offset.zero, radius: 4),
          (center: Offset(0, double.infinity), radius: 2),
        ),
        isEmpty,
      );
    });
  });

  group('intersectCircles — extreme magnitudes', () {
    const factors = <double>[1e-12, 1e6, 1e12];
    var count = 0;
    for (final f in factors) {
      for (var k = 0; k < 2; k++) {
        final caseIndex = count++;
        const x1 = Offset(-3, 4);
        const x2 = Offset(3, 4);
        final midpoint = (x1 + x2) / 2 * f;
        final chord = (x2 - x1) * f;
        final unit = chord / math.sqrt(chord.distanceSquared);
        final normal = Offset(-unit.dy, unit.dx);
        final t1 = (k + 1) * f;
        final t2 = -(k + 2) * f;
        final c1 = midpoint + normal * t1;
        final c2 = midpoint + normal * t2;
        final half = chord.distance / 2;
        final r1 = math.sqrt(half * half + t1 * t1);
        final r2 = math.sqrt(half * half + t2 * t2);
        final expected = sorted2(x1 * f, x2 * f);
        test('circle/circle extreme case $caseIndex (f=$f)', () {
          final hits = PlotGeometry.intersectCircles(
            (center: c1, radius: r1),
            (center: c2, radius: r2),
          );
          expect(hits.length, 2);
          expectPoint(hits[0], expected[0]);
          expectPoint(hits[1], expected[1]);
        });
      }
    }
  });

  group('projectOnSegment', () {
    final cases = <List<Object>>[
      [
        const Offset(5, 5),
        const Offset(0, 0),
        const Offset(10, 0),
        const Offset(5, 0),
      ],
      [
        const Offset(15, 3),
        const Offset(0, 0),
        const Offset(10, 0),
        const Offset(10, 0),
      ],
      [
        const Offset(-4, 2),
        const Offset(0, 0),
        const Offset(10, 0),
        const Offset(0, 0),
      ],
      [
        const Offset(2, 0),
        const Offset(0, 0),
        const Offset(10, 0),
        const Offset(2, 0),
      ],
      [
        const Offset(10, 0),
        const Offset(0, 0),
        const Offset(10, 10),
        const Offset(5, 5),
      ],
      [
        const Offset(0, 10),
        const Offset(0, 0),
        const Offset(10, 10),
        const Offset(5, 5),
      ],
      [
        const Offset(3, 4),
        const Offset(0, 0),
        const Offset(6, 8),
        const Offset(3, 4),
      ],
      [
        const Offset(6, 8),
        const Offset(0, 0),
        const Offset(6, 8),
        const Offset(6, 8),
      ],
      [
        const Offset(-1, -1),
        const Offset(0, 0),
        const Offset(6, 8),
        Offset.zero,
      ],
      [
        const Offset(20, 30),
        const Offset(0, 0),
        const Offset(6, 8),
        const Offset(6, 8),
      ],
      [
        const Offset(5, -7),
        const Offset(0, 0),
        const Offset(10, 0),
        const Offset(5, 0),
      ],
      [
        const Offset(-5, 7),
        const Offset(0, 0),
        const Offset(-10, 0),
        const Offset(-5, 0),
      ],
    ];
    for (var i = 0; i < cases.length; i++) {
      final p = cases[i][0] as Offset;
      final a = cases[i][1] as Offset;
      final b = cases[i][2] as Offset;
      final expected = cases[i][3] as Offset;
      test('projectOnSegment case $i', () {
        expectPoint(PlotGeometry.projectOnSegment(p, (a, b)), expected);
      });
    }
  });

  group('distanceToSegment', () {
    final cases = <List<Object>>[
      [const Offset(5, 5), const Offset(0, 0), const Offset(10, 0), 5.0],
      [const Offset(5, -3), const Offset(0, 0), const Offset(10, 0), 3.0],
      [const Offset(15, 0), const Offset(0, 0), const Offset(10, 0), 5.0],
      [const Offset(-4, 0), const Offset(0, 0), const Offset(10, 0), 4.0],
      [
        const Offset(10, 0),
        const Offset(0, 0),
        const Offset(10, 10),
        math.sqrt(50),
      ],
      [const Offset(3, 4), const Offset(0, 0), const Offset(6, 8), 0.0],
      [const Offset(0, 0), const Offset(0, 0), const Offset(0, 0), 0.0],
      [const Offset(13, 0), const Offset(0, 0), const Offset(5, 12), 12.0],
      [
        const Offset(1, 1),
        const Offset(2, 2),
        const Offset(2, 2),
        math.sqrt(2),
      ],
      [const Offset(5, 12), const Offset(0, 0), const Offset(10, 0), 12.0],
    ];
    for (var i = 0; i < cases.length; i++) {
      final p = cases[i][0] as Offset;
      final a = cases[i][1] as Offset;
      final b = cases[i][2] as Offset;
      final expected = cases[i][3] as double;
      test('distanceToSegment case $i', () {
        expect(
          PlotGeometry.distanceToSegment(p, (a, b)),
          closeTo(expected, math.max(1e-12, expected.abs() * 1e-12)),
        );
      });
    }
  });

  group('pointInPolygon', () {
    const square = <Offset>[
      Offset(0, 0),
      Offset(10, 0),
      Offset(10, 10),
      Offset(0, 10),
    ];
    final cases = <List<Object>>[
      [const Offset(5, 5), square, true],
      [const Offset(1, 1), square, true],
      [const Offset(9.9, 9.9), square, true],
      [const Offset(15, 5), square, false],
      [const Offset(-1, 5), square, false],
      [const Offset(5, 15), square, false],
      [const Offset(0, 5), square, true],
      [const Offset(10, 5), square, true],
      [const Offset(5, 0), square, true],
      [Offset.zero, square, true],
    ];
    for (var i = 0; i < cases.length; i++) {
      final p = cases[i][0] as Offset;
      final poly = cases[i][1] as List<Offset>;
      final expected = cases[i][2] as bool;
      test('pointInPolygon square case $i', () {
        expect(PlotGeometry.pointInPolygon(p, poly), expected);
      });
    }

    const concave = <Offset>[
      Offset(0, 0),
      Offset(8, 0),
      Offset(8, 3),
      Offset(3, 3),
      Offset(3, 8),
      Offset(0, 8),
    ];
    final concaveCases = <List<Object>>[
      [const Offset(1, 1), true],
      [const Offset(2, 6), true],
      [const Offset(5, 1), true],
      [const Offset(5, 5), false],
      [const Offset(9, 1), false],
      [const Offset(1, 9), false],
    ];
    for (var i = 0; i < concaveCases.length; i++) {
      final p = concaveCases[i][0] as Offset;
      final expected = concaveCases[i][1] as bool;
      test('pointInPolygon concave case $i', () {
        expect(PlotGeometry.pointInPolygon(p, concave), expected);
      });
    }

    const factors = <double>[1e-12, 1e-6, 1e6, 1e12];
    var count = 0;
    for (final f in factors) {
      for (var k = 0; k < 2; k++) {
        final caseIndex = count++;
        final poly = <Offset>[
          Offset.zero,
          Offset(10 * f, 0),
          Offset(10 * f, 10 * f),
          Offset(0, 10 * f),
        ];
        final p = k == 0 ? Offset(5 * f, 5 * f) : Offset(15 * f, 5 * f);
        final expected = k == 0;
        test('pointInPolygon extreme case $caseIndex (f=$f)', () {
          expect(PlotGeometry.pointInPolygon(p, poly), expected);
        });
      }
    }
  });

  group('fail-soft fallbacks', () {
    test('projectOnSegment with NaN point falls back to a', () {
      expect(
        PlotGeometry.projectOnSegment(Offset(double.nan, 0), (
          const Offset(1, 2),
          const Offset(3, 4),
        )),
        const Offset(1, 2),
      );
    });

    test('projectOnSegment with NaN start returns zero', () {
      expect(
        PlotGeometry.projectOnSegment(const Offset(1, 1), (
          Offset(double.nan, 0),
          const Offset(3, 4),
        )),
        Offset.zero,
      );
    });

    test('projectOnSegment with degenerate segment returns a', () {
      expect(
        PlotGeometry.projectOnSegment(const Offset(5, 5), (
          const Offset(2, 2),
          const Offset(2, 2),
        )),
        const Offset(2, 2),
      );
    });

    test('distanceToSegment with Infinity returns zero', () {
      expect(
        PlotGeometry.distanceToSegment(const Offset(0, 0), (
          const Offset(0, 0),
          Offset(double.infinity, 0),
        )),
        0.0,
      );
    });

    test('pointInPolygon with fewer than 3 vertices returns false', () {
      expect(
        PlotGeometry.pointInPolygon(const Offset(0, 0), const [
          Offset(0, 0),
          Offset(1, 1),
        ]),
        isFalse,
      );
    });

    test('pointInPolygon with NaN point returns false', () {
      expect(
        PlotGeometry.pointInPolygon(Offset(double.nan, 0), const [
          Offset(0, 0),
          Offset(10, 0),
          Offset(10, 10),
        ]),
        isFalse,
      );
    });
  });
}
