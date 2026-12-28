import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/plotter.dart';

Matcher _near(Offset expected) => predicate<Offset>(
  (p) => (p - expected).distance < 1e-12,
  'is close to $expected',
);

void main() {
  const p = Offset(3, 1);
  const center = Offset(1, 1);
  const line = (Offset(0, 1), Offset(2, 2));

  test('does what the constructions of PlotGeometry do', () {
    expect(
      const PlotTransform.translation(Offset(1, 2)).apply(p),
      const Offset(4, 3),
    );
    expect(
      PlotTransform.rotation(0.4, center: center).apply(p),
      _near(PlotGeometry.rotate(p, 0.4, center: center)),
    );
    expect(
      PlotTransform.dilation(-3, center: center).apply(p),
      _near(PlotGeometry.dilate(p, -3, center: center)),
    );
    expect(
      PlotTransform.reflection(line).apply(p),
      _near(PlotGeometry.reflectInLine(p, line)),
    );
  });

  test('a quarter turn leaves whole numbers whole', () {
    expect(
      PlotTransform.rotation(math.pi / 2).apply(const Offset(3, 0)),
      const Offset(0, 3),
    );
  });

  test('several of them are one', () {
    final parts = [
      PlotTransform.reflection(line),
      PlotTransform.rotation(2, center: center),
      PlotTransform.dilation(0.5),
      PlotTransform.reflection((p, center)),
      const PlotTransform.translation(Offset(-1, 4)),
      PlotTransform.reflection((p, Offset.zero)),
    ];
    var all = const PlotTransform.translation(Offset.zero);
    var expected = p;
    for (final part in parts) {
      all = all.then(part);
      expected = part.apply(expected);
      expect(all.apply(p), _near(expected));
      expect(all.inverse.apply(expected), _near(p));
      expect(all.then(all.inverse).apply(p), _near(p));
    }
    expect(all.mirrors, isTrue);
    expect(all.scale, closeTo(0.5, 1e-12));
  });

  test('knows its scale and its angle', () {
    final turn = PlotTransform.rotation(0.4).then(PlotTransform.dilation(3));
    expect(turn.scale, closeTo(3, 1e-12));
    expect(turn.angle, closeTo(0.4, 1e-12));
    expect(turn.mirrors, isFalse);
    expect(PlotTransform.dilation(-2).scale, 2);
    expect(PlotTransform.dilation(-2).angle, closeTo(math.pi, 1e-12));
  });

  test('refuses what has no way back', () {
    expect(() => PlotTransform.dilation(0), throwsArgumentError);
    expect(() => PlotTransform.dilation(double.nan), throwsArgumentError);
    expect(() => PlotTransform.reflection((p, p)), throwsArgumentError);
  });
}
