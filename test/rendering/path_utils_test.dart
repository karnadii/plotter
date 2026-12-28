// Coverage for pure path helpers and analytic geometry model branches.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/src/rendering/drawing/path_utils.dart';

void main() {
  final source = Path()
    ..moveTo(0, 0)
    ..lineTo(120, 0)
    ..lineTo(120, 80);

  for (var i = 0; i < 40; i++) {
    final pattern = <double>[1 + i * 0.5, 2 + (i % 7) * 0.25];
    test('dashPath variant $i', () {
      final dashed = dashPath(
        source,
        pattern,
        phase: i.isEven ? i * 1.5 : -i * 0.5,
        scale: i == 0 ? double.nan : 1 + (i % 5) * 0.2,
      );
      expect(dashed, isNotNull);
      expect(dashed.computeMetrics().isNotEmpty, isTrue);
    });
  }

  test('dashPath with degenerate pattern returns source', () {
    expect(dashPath(source, const [0, 0]), same(source));
    expect(dashPath(source, const []), same(source));
  });

  test('dashes outside the visible part are left out, the others stay', () {
    // A circle of a million pixels around, that passes through the view.
    final circle = Path()
      ..addOval(
        Rect.fromCircle(center: const Offset(160050, 50), radius: 160000),
      );
    const view = Rect.fromLTWH(0, 0, 100, 100);
    List<Rect> dashesIn(Path path) => [
      for (final dash in path.computeMetrics())
        if (dash.extractPath(0, dash.length).getBounds() case final bounds
            when bounds.overlaps(view))
          bounds,
    ];

    final dashed = dashPath(circle, const [6, 4], visible: view);
    expect(dashed.computeMetrics().length, lessThan(40));
    final dashes = dashesIn(dashed);
    expect(dashes, hasLength(inInclusiveRange(10, 11)));

    // On a shorter line, all of them can be compared.
    final line = Path()
      ..moveTo(-9000, 40)
      ..lineTo(9000, 60);
    final wanted = dashesIn(dashPath(line, const [6, 4, 1, 4]));
    final found = dashesIn(dashPath(line, const [6, 4, 1, 4], visible: view));
    expect(found, hasLength(wanted.length));
    for (final (i, dash) in found.indexed) {
      expect(dash.left, closeTo(wanted[i].left, 0.05));
      expect(dash.right, closeTo(wanted[i].right, 0.05));
    }
  });

  test('dashPath with non-finite phase stays finite', () {
    final dashed = dashPath(source, const [4, 3], phase: double.infinity);
    expect(dashed.computeMetrics().isNotEmpty, isTrue);
  });

  for (var i = 0; i < 30; i++) {
    test('circularRingPath variant $i', () {
      final ring = circularRingPath(
        Offset(20.0 + i, 20.0 + i),
        2 + i.toDouble(),
        dashPattern: i.isEven ? [3, 2] : null,
      );
      expect(ring, isNotNull);
    });
  }

  for (var i = 0; i < 30; i++) {
    test('defaultPointMarkerRadius variant $i', () {
      final explicit = defaultPointMarkerRadius(
        pointRadius: i % 3 == 0 ? i.toDouble() : null,
        styleLineWidth: i % 3 == 1 ? i * 0.5 : null,
        fallbackLineWidth: 2.0,
      );
      expect(explicit.isFinite, isTrue);
      expect(explicit, greaterThanOrEqualTo(0));
    });
  }
}
